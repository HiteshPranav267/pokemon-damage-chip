// Draws the page. There is no damage arithmetic here: every number comes from the
// Rust model through ui_value(). See model/src/wasm.rs for the matching list.
const FIELDS = ["outcome", "scaled", "attack", "attackLost", "attackUsed", "defence", "defenceLost",
  "levelUsed", "fifth", "fifthLost", "levelTerm", "timesPower", "timesAttack", "overDefence",
  "overDefenceLost", "overFifty", "overFiftyLost", "capped", "base", "bonus", "bonusLost", "afterBonus",
  "type1", "type1Lost", "type2", "type2Lost", "final", "finalLost", "defenceUsed"];
const REFUSED = 0xffffffff;
const HIT = 0, MISS = 1, NO_POWER = 2;
const LAST_CYCLE = 123;
const NUMBERS = ["level", "power", "attack", "defence", "random"];

const $ = id => document.getElementById(id);
let model;            // the WebAssembly functions
let before = {};      // values from the previous draw, to mark what moved

const EXAMPLES = [
  { name: "The worked example", set: { level: 50, power: 80, attack: 120, defence: 100, random: 236, same: true, critical: false, effect1: 20, effect2: 10 },
    why: "This is the one worked by hand in docs/notes.md." },
  { name: "Strong then weak", set: { level: 5, power: 20, attack: 49, defence: 49, random: 255, same: false, critical: false, effect1: 20, effect2: 5 },
    why: "×2 then ×0.5 gives back 3. Now try the next one." },
  { name: "Weak then strong", set: { level: 5, power: 20, attack: 49, defence: 49, random: 255, same: false, critical: false, effect1: 5, effect2: 20 },
    why: "Same two effects, other way round. Halving 3 drops the odd 1, and doubling cannot bring it back." },
  { name: "One point of attack, three damage", set: { level: 50, power: 80, attack: 256, defence: 103, random: 255, same: false, critical: false, effect1: 10, effect2: 10 },
    why: "At attack 256 both stats are divided by 4, and defence loses a remainder of 3. Set attack to 255 and the damage drops from 92 to 89." },
  { name: "Hit the cap", set: { level: 100, power: 255, attack: 255, defence: 1, random: 255, same: true, critical: false, effect1: 20, effect2: 20 },
    why: "The cap of 997 comes before the bonus and type steps, so the damage can still pass 999." },
  { name: "Where the game freezes", set: { level: 50, power: 80, attack: 300, defence: 3, random: 236, same: false, critical: false, effect1: 10, effect2: 10 },
    why: "Attack forces both stats to shrink and defence 3 becomes 0. The game divides by it and hangs. This chip uses 1 instead." },
];

function readInputs() {
  const n = id => $(id).valueAsNumber;
  return { level: n("level"), power: n("power"), attack: n("attack"), defence: n("defence"), random: n("random"),
    critical: $("critical").checked, same: $("same").checked,
    effect1: Number($("effect1").value), effect2: Number($("effect2").value) };
}

/** Asks the model for one number. ">>> 0" makes JavaScript read it as unsigned. */
function ask(field, i, random = i.random) {
  return model.ui_value(FIELDS.indexOf(field), i.level, i.power, i.attack, i.defence,
    i.critical, i.same, i.effect1, i.effect2, random) >>> 0;
}

/** One row per step: name, working, kept value, [remainder, divisor], note. */
function rows(i, v) {
  const four = v.scaled ? 4 : null;
  return [
    ["Attack, in one byte", v.scaled ? `${i.attack} ÷ 4` : `${i.attack}`, v.attackUsed, four && [v.attackLost, 4],
      v.attack !== v.attackUsed ? "Came out as 0, so the game bumps it up to 1."
        : v.scaled ? "A stat is above 255, so both are divided by 4." : ""],
    ["Defence, in one byte", v.scaled ? `${i.defence} ÷ 4` : `${i.defence}`, v.defenceUsed, four && [v.defenceLost, 4],
      v.defence !== v.defenceUsed ? "Came out as 0. The game would divide by zero and hang; this chip uses 1." : ""],
    ["Level", i.critical ? `${i.level} × 2` : `${i.level}`, v.levelUsed, null,
      i.critical ? "A critical hit doubles the level, not the damage." : ""],
    ["Two fifths of the level", `2 × ${v.levelUsed} ÷ 5`, v.fifth, [v.fifthLost, 5], ""],
    ["Add 2", `${v.fifth} + 2`, v.levelTerm, null, ""],
    ["Times move power", `${v.levelTerm} × ${i.power}`, v.timesPower, null, ""],
    ["Times attack", `${v.timesPower} × ${v.attackUsed}`, v.timesAttack, null, ""],
    ["Divide by defence", `${v.timesAttack} ÷ ${v.defenceUsed}`, v.overDefence, [v.overDefenceLost, v.defenceUsed], ""],
    ["Divide by 50", `${v.overDefence} ÷ 50`, v.overFifty, [v.overFiftyLost, 50], ""],
    ["Cap at 997", `min(${v.overFifty}, 997)`, v.capped, null, v.capped !== v.overFifty ? "Over the limit, so it is cut to 997." : ""],
    ["Add 2", `${v.capped} + 2`, v.base, null, ""],
    ["Same-type bonus", i.same ? `${v.base} + (${v.base} ÷ 2)` : "no bonus", v.afterBonus, i.same ? [v.bonusLost, 2] : null, ""],
    ["First type effect", `${v.afterBonus} × ${i.effect1} ÷ 10`, v.type1, [v.type1Lost, 10], ""],
    ["Second type effect", `${v.type1} × ${i.effect2} ÷ 10`, v.type2, [v.type2Lost, 10], ""],
    v.type2 <= 1
      ? ["Random factor", "skipped", v.final, null, "Damage of 0 or 1 skips this step."]
      : ["Random factor", `${v.type2} × ${i.random} ÷ 255`, v.final, [v.finalLost, 255], ""],
  ];
}

/** A number as binary digits, padded to its width in the chip. Leading zeros are pale. */
function wires(value, width) {
  const digits = value.toString(2);
  return `<span class="wires"><i>${"0".repeat(width - digits.length)}</i>${digits}</span>`;
}

function drawSteps(i, v) {
  // How many rows the model actually reached.
  const reached = v.outcome === NO_POWER ? 0 : 15;
  const html = rows(i, v).map(([name, working, kept, lost, note], n) => {
    if (n >= reached) {
      return `<tr class="unreached"><th scope="row">${name}</th><td></td><td class="kept">–</td><td class="lost"></td></tr>`;
    }
    const changed = n in before && before[n] !== kept;
    const bar = lost ? `<b>${lost[0]}</b> out of ${lost[1]}<span class="bar" style="--r:${lost[0]};--d:${lost[1]}"><i></i></span>` : "";
    return `<tr class="${changed ? "changed" : ""}"><th scope="row">${name}</th><td>${working}
      ${note ? `<span class="note">${note}</span>` : ""}</td><td class="kept"><b>${kept}</b>${$("bits").checked ? wires(kept, model.ui_width(n)) : ""}</td><td class="lost">${bar}</td></tr>`;
  });
  $("steps").innerHTML = html.join("");
  before = Object.fromEntries(rows(i, v).slice(0, reached).map((r, n) => [n, r[2]]));
}

function drawRange(i, v) {
  const works = v.outcome === HIT || v.outcome === MISS;
  $("cells").hidden = !works;
  if (!works) { $("range").textContent = "No range to show: the calculation never gets that far."; return; }
  const low = ask("final", i, 217), high = ask("final", i, 255);
  $("range").textContent = low === high ? `Always ${low}, whatever the random value is.`
    : `From ${low} to ${high}. The small number is the random value; click one to use it.`;
  let html = "";
  for (let r = 217; r <= 255; r++) {
    // tabindex -1: keyboard users already have the random slider, no need for 39 tab stops.
    html += `<button type="button" tabindex="-1" data-random="${r}" aria-pressed="${r === i.random}">${ask("final", i, r)}<small>${r}</small></button>`;
  }
  $("cells").innerHTML = html;
}

function draw() {
  for (const id of NUMBERS) document.querySelector(`[data-for=${id}]`).value = $(id).value;
  const i = readInputs();
  // A blank or fractional box would be rounded on the way into the model, so stop it here.
  const bad = NUMBERS.find(id => !$(id).checkValidity() || Number.isNaN(i[id]));
  if (bad || ask("outcome", i) === REFUSED) {
    const box = $(bad ?? "level");
    $("answer").textContent = `${document.querySelector(`label[for=${box.id}]`).textContent} takes a whole number from ${box.min} to ${box.max}.`;
    $("steps").innerHTML = $("cells").innerHTML = $("range").textContent = "";
    $("now").textContent = "Waiting for inputs in range.";
    $("registers").innerHTML = "";
    stop();
    return;
  }
  const v = Object.fromEntries(FIELDS.map(f => [f, ask(f, i)]));
  $("answer").textContent = {
    [HIT]: `Damage: ${v.final}`,
    [MISS]: "Damage: 0, which the game treats as a miss",
    [NO_POWER]: "No damage: a move with power 0 skips all of this",
  }[v.outcome];
  drawSteps(i, v);
  drawRange(i, v);
  drawMachine(i);
}

// ---- The small chip, clock by clock

const OPS = ["2 × level ÷ 5", "× power", "× attack", "÷ defence", "÷ 50", "× random", "÷ 255"];
const MUL = 1, DIV = 2, LOAD = 3, FINISH = 4;
let playing = null;

function drawMachine(i) {
  const cycle = Number($("cycle").value);
  const [state, step, count, x, prod, rem, op, broughtDown, fits] = [0, 1, 2, 3, 4, 5, 6, 7, 8].map(r =>
    model.ui_machine(r, cycle, i.level, i.power, i.attack, i.defence, i.critical, i.same, i.effect1, i.effect2, i.random) >>> 0);

  $("ops").innerHTML = OPS.map((name, n) =>
    `<span class="${name.startsWith("×") ? "short" : ""} ${n === step && cycle < LAST_CYCLE ? "active" : ""}">${name}</span>`).join("");

  let text;
  if (state === DIV) {
    text = `Dividing by ${op}. Bring down the top bit of x: the remainder becomes ${broughtDown}. ${op} ${fits
      ? "fits, so subtract it and shift a 1 into the answer" : "does not fit, so shift a 0 into the answer"}.`;
  } else if (state === MUL) {
    text = `Multiplying by the operand, top bit first. That bit is ${op >= 128 ? 1 : 0}, so double the product${op >= 128 ? " and add x" : ""}.`;
  } else if (state === LOAD) {
    text = step === 4 ? "Between operations: cap at 997." : "Between operations: load the next multiplier or divisor.";
  } else if (state === FINISH) {
    text = "Add 2, same-type bonus and both type effects, all in one cycle. They are only additions and shifts.";
  } else {
    text = `Done. The answer in x is ${x}.`;
  }
  $("now").innerHTML = `<b>Cycle ${cycle} of ${LAST_CYCLE}.</b> ${text}`;
  // The quotient fills x from the right while the dividend leaves on the left.
  const done = state === DIV ? 22 - count : 0;
  const registers = [["x", x, 23, "value being worked on", done], ["product", prod, 23, "built up by the multiplier", 0],
    ["remainder", rem, 8, "what is left so far", 0], ["operand", op, 8, "multiplier or divisor", 0]];
  $("registers").innerHTML = registers.map(([name, value, width, what, answerBits]) => {
    const digits = value.toString(2).padStart(width, "0");
    const split = width - answerBits;
    return `<div><dt>${name} <small>${what}</small></dt><dd><span class="reg">${digits.slice(0, split)}<em>${digits.slice(split)}</em></span> <span class="dec">${value}</span></dd></div>`;
  }).join("");
}

function stop() {
  clearInterval(playing);
  playing = null;
  $("play").textContent = "Play";
}

function moveTo(cycle) {
  $("cycle").value = cycle; // the slider keeps it between 0 and 123
  drawMachine(readInputs());
}

$("cycle").addEventListener("input", () => { stop(); drawMachine(readInputs()); });
$("back").onclick = () => { stop(); moveTo(Number($("cycle").value) - 1); };
$("forward").onclick = () => { stop(); moveTo(Number($("cycle").value) + 1); };
$("play").onclick = () => {
  if (playing) { stop(); return; }
  if (Number($("cycle").value) >= LAST_CYCLE) moveTo(0);
  $("play").textContent = "Pause";
  playing = setInterval(() => {
    moveTo(Number($("cycle").value) + 1);
    if (Number($("cycle").value) >= LAST_CYCLE) stop();
  }, 250);
};

// ---- Small against fast

function drawRace() {
  if (!$("jobs").checkValidity() || $("jobs").value === "") {
    $("race").textContent = "Pick a whole number from 1 to 10000.";
    return;
  }
  const n = $("jobs").valueAsNumber;
  const small = model.ui_cycles(0, n), fast = model.ui_cycles(1, n);
  $("race").innerHTML = [["Small", small], ["Fast", fast]].map(([name, cycles]) =>
    `<div class="lane"><span>${name}</span><span class="track"><i style="--r:${cycles};--d:${small}"></i></span><span>${cycles.toLocaleString("en")} cycles</span></div>`).join("");
}
$("jobs").addEventListener("input", drawRace);
$("bits").addEventListener("change", draw);

$("inputs").addEventListener("input", event => {
  const id = event.target.dataset.for;
  if (id) $(id).value = event.target.value; // slider moved: copy to its number box
  $("why").textContent = "";
  draw();
});
$("inputs").addEventListener("submit", event => event.preventDefault());
$("cells").addEventListener("click", event => {
  const cell = event.target.closest("button");
  if (cell) { $("random").value = cell.dataset.random; draw(); }
});
for (const example of EXAMPLES) {
  const button = document.createElement("button");
  button.type = "button";
  button.textContent = example.name;
  button.onclick = () => {
    for (const [id, value] of Object.entries(example.set)) {
      if (typeof value === "boolean") $(id).checked = value; else $(id).value = value;
    }
    $("why").textContent = example.why;
    draw();
  };
  $("examples").append(button);
}

// ---- The layouts. results.js is written by model/src/bin/report.rs from the real reports.
if (typeof RESULTS !== "undefined") {
  $("chip").hidden = false;
  document.querySelectorAll("#layouts figure").forEach((figure, n) => {
    figure.style.setProperty("--w", DIE_WIDTH_UM[n]);
    figure.querySelector("figcaption").textContent += `, ${Math.round(DIE_WIDTH_UM[n])} µm wide`;
  });
  document.querySelector("#results tbody").innerHTML = RESULTS.map(([name, small, fast]) =>
    `<tr><th scope="row">${name}</th><td>${small}</td><td>${fast}</td></tr>`).join("");
}

if (typeof MODEL_WASM === "undefined") {
  $("answer").textContent = "ui/model.js is missing. In the model folder, run: cargo run --bin build_ui";
} else {
  const bytes = Uint8Array.from(atob(MODEL_WASM), c => c.charCodeAt(0));
  WebAssembly.instantiate(bytes).then(({ instance }) => { model = instance.exports; draw(); drawRace(); });
}
