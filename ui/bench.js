// The workbench: change any input, see every step, a chart, and all 39 luck rolls.

const NUMBERS = ["level", "power", "attack", "defence", "random"];
let settled;     // the timer that tells the missions
let before = {}; // values from the previous draw, to mark what moved

const EXAMPLES = [
  { name: "The worked example", set: { level: 50, power: 80, attack: 120, defence: 100, random: 236, same: true, critical: false, effect1: 20, effect2: 10 },
    why: "This is the one worked by hand in the manual." },
  { name: "Strong then weak", set: { level: 5, power: 20, attack: 49, defence: 49, random: 255, same: false, critical: false, effect1: 20, effect2: 5 },
    why: "×2 then ×0.5 gives back 3. Now try the next example." },
  { name: "Weak then strong", set: { level: 5, power: 20, attack: 49, defence: 49, random: 255, same: false, critical: false, effect1: 5, effect2: 20 },
    why: "Same two effects, other way round. Halving 3 drops the odd 1, and doubling cannot bring it back." },
  { name: "One point of attack, three damage", set: { level: 50, power: 80, attack: 256, defence: 103, random: 255, same: false, critical: false, effect1: 10, effect2: 10 },
    why: "At attack 256 both stats are divided by 4, and defence loses a remainder of 3. At attack 255 the damage is 89, not 92." },
  { name: "Hit the limit", set: { level: 100, power: 255, attack: 255, defence: 1, random: 255, same: true, critical: false, effect1: 20, effect2: 20 },
    why: "The limit of 997 comes before the bonus and type steps, so the damage can still pass 999." },
  { name: "Where the original game freezes", set: { level: 50, power: 80, attack: 300, defence: 3, random: 236, same: false, critical: false, effect1: 10, effect2: 10 },
    why: "Attack forces both stats to shrink, and defence 3 becomes 0." },
];

/** Puts the shared hit into the form, then draws. */
function fillBench() {
  for (const id of NUMBERS) $(id).value = hit[id];
  for (const id of ["same", "critical"]) $(id).checked = hit[id];
  for (const id of ["effect1", "effect2"]) $(id).value = hit[id];
  drawBench();
}

function readInputs() {
  const n = id => $(id).valueAsNumber;
  return { level: n("level"), power: n("power"), attack: n("attack"), defence: n("defence"), random: n("random"),
    critical: $("critical").checked, same: $("same").checked,
    effect1: Number($("effect1").value), effect2: Number($("effect2").value) };
}

/** One row per step: name, working, kept value, [remainder, divisor], note. */
function rows(i, v) {
  const four = v.scaled ? 4 : null;
  return [
    ["Attack, in one byte", v.scaled ? `${i.attack} ÷ 4` : `${i.attack}`, v.attackUsed, four && [v.attackLost, 4],
      v.attack !== v.attackUsed ? "Came out as 0, so the game bumps it up to 1."
        : v.scaled ? "A stat is above 255, so both are divided by 4." : ""],
    ["Defence, in one byte", v.scaled ? `${i.defence} ÷ 4` : `${i.defence}`, v.defenceUsed, four && [v.defenceLost, 4],
      v.defence !== v.defenceUsed ? "Came out as 0. This chip uses 1 instead." : ""],
    ["Level", i.critical ? `${i.level} × 2` : `${i.level}`, v.levelUsed, null,
      i.critical ? "A critical hit doubles the level, not the damage." : ""],
    ["Two fifths of the level", `2 × ${v.levelUsed} ÷ 5`, v.fifth, [v.fifthLost, 5], ""],
    ["Add 2", `${v.fifth} + 2`, v.levelTerm, null, ""],
    ["Times move power", `${v.levelTerm} × ${i.power}`, v.timesPower, null, ""],
    ["Times attack", `${v.timesPower} × ${v.attackUsed}`, v.timesAttack, null, ""],
    ["Divide by defence", `${v.timesAttack} ÷ ${v.defenceUsed}`, v.overDefence, [v.overDefenceLost, v.defenceUsed], ""],
    ["Divide by 50", `${v.overDefence} ÷ 50`, v.overFifty, [v.overFiftyLost, 50], ""],
    ["Limit to 997", `min(${v.overFifty}, 997)`, v.capped, null, v.capped !== v.overFifty ? "Over the limit, so it is cut to 997." : ""],
    ["Add 2", `${v.capped} + 2`, v.base, null, ""],
    ["Same-type bonus", i.same ? `${v.base} + (${v.base} ÷ 2)` : "no bonus", v.afterBonus, i.same ? [v.bonusLost, 2] : null, ""],
    ["First type effect", `${v.afterBonus} × ${i.effect1} ÷ 10`, v.type1, [v.type1Lost, 10], ""],
    ["Second type effect", `${v.type1} × ${i.effect2} ÷ 10`, v.type2, [v.type2Lost, 10], ""],
    v.type2 <= 1
      ? ["Luck roll", "skipped", v.final, null, "Damage of 0 or 1 skips this step."]
      : ["Luck roll", `${v.type2} × ${i.random} ÷ 255`, v.final, [v.finalLost, 255], ""],
  ];
}

/** A number as binary digits, padded to its width in the chip. Leading zeros are pale. */
function wires(value, width) {
  const digits = value.toString(2);
  return `<span class="wires"><i>${"0".repeat(width - digits.length)}</i>${digits}</span>`;
}

function drawSteps(i, v) {
  const reached = v.outcome === NO_POWER ? 0 : 15; // how many rows the model actually got to
  const all = rows(i, v);
  $("steps").innerHTML = all.map(([name, working, kept, lost, note], n) => {
    if (n >= reached) return `<tr class="unreached"><th scope="row">${name}</th><td></td><td>–</td><td></td></tr>`;
    const changed = n in before && before[n] !== kept;
    return `<tr class="${changed ? "changed" : ""}"><th scope="row">${name}</th><td>${working}
      ${note ? `<span class="note">${note}</span>` : ""}</td><td class="keep"><b>${kept}</b>${$("bits").checked ? wires(kept, model.ui_width(n)) : ""}</td>
      <td class="lost">${lost ? `${lost[0]}<small> of ${lost[1]}</small>${crumbs(...lost)}` : ""}</td></tr>`;
  }).join("");
  before = Object.fromEntries(all.slice(0, reached).map((r, n) => [n, r[2]]));
}

function drawLuck(i, v) {
  const works = v.outcome !== NO_POWER;
  $("cells").hidden = !works;
  if (!works) { $("range").textContent = "Nothing to show: the calculation never gets that far."; return; }
  const low = ask("final", { ...i, random: 217 }), high = ask("final", { ...i, random: 255 });
  $("range").textContent = low === high ? `Always ${low}, whatever the luck roll is.`
    : `The same hit can do ${low} to ${high}. The small number is the luck roll. Tap one to use it.`;
  let html = "";
  for (let r = 217; r <= 255; r++) {
    // tabindex -1: keyboard users already have the luck slider, no need for 39 tab stops.
    html += `<button type="button" tabindex="-1" data-random="${r}" aria-pressed="${r === i.random}">${ask("final", { ...i, random: r })}<small>${r}</small></button>`;
  }
  $("cells").innerHTML = html;
}

// ---- The chart. Every point is one call to the model.
const PLOT = { w: 600, h: 300, left: 44, right: 12, top: 26, bottom: 30 };
let plotted; // the scale of the chart on screen, for turning a tap back into a value

function drawChart(i, v) {
  const axis = $("axis").value, { min, max } = $(axis);
  let low = Number(min), high = Number(max);
  if ($("near").checked && high - low > 100) { // the hundred values around this one
    low = Math.max(low, Math.floor(i[axis] / 100) * 100);
    high = Math.min(high, low + 100);
  }
  const points = [];
  for (let n = low; n <= high; n++) points.push(ask("final", { ...i, [axis]: n }));
  const top = Math.max(4, ...points), floor = $("near").checked ? Math.max(0, Math.min(...points) - 2) : 0;
  const X = n => PLOT.left + (n - low) / (high - low) * (PLOT.w - PLOT.left - PLOT.right);
  const Y = d => PLOT.h - PLOT.bottom - (d - floor) / (top - floor) * (PLOT.h - PLOT.top - PLOT.bottom);
  plotted = { axis, low, high };
  const line = points.map((d, k) => `${k ? "H" + X(low + k).toFixed(1) : "M" + X(low).toFixed(1) + " " + Y(d).toFixed(1)}${k ? "V" + Y(d).toFixed(1) : ""}`).join("");
  const here = i[axis];
  const ticks = [floor, Math.round((floor + top) / 2), top];
  $("chart").innerHTML = `<svg viewBox="0 0 ${PLOT.w} ${PLOT.h}" role="img" aria-label="Damage against ${axis}">
    ${ticks.map(t => `<line x1="${PLOT.left}" x2="${PLOT.w - PLOT.right}" y1="${Y(t)}" y2="${Y(t)}" class="grid"/><text x="${PLOT.left - 6}" y="${Y(t) + 5}" text-anchor="end">${t}</text>`).join("")}
    <text x="${PLOT.left}" y="${PLOT.h - 6}">${low}</text><text x="${PLOT.w - PLOT.right}" y="${PLOT.h - 6}" text-anchor="end">${high}</text>
    <text x="${PLOT.left}" y="14">damage</text>
    <path d="${line}"/><line x1="${X(here)}" x2="${X(here)}" y1="${PLOT.top}" y2="${PLOT.h - PLOT.bottom}" class="here"/>
    <rect x="${X(here) - 6}" y="${Y(v.final) - 6}" width="12" height="12" class="dot"/></svg>`;
  const name = $("axis").selectedOptions[0].textContent;
  const first = here === Number(min);
  const change = first ? 0 : v.final - ask("final", { ...i, [axis]: here - 1 });
  $("chart-says").textContent = `At ${name} ${here} the damage is ${v.final}.`
    + (first ? "" : change === 0 ? ` One less gives the same.` : ` That is ${Math.abs(change)} ${change > 0 ? "more" : "less"} than at ${here - 1}.`);
}

function chartTo(event) {
  const box = $("chart").firstElementChild.getBoundingClientRect();
  const x = (event.clientX - box.left) / box.width * PLOT.w;
  const part = (x - PLOT.left) / (PLOT.w - PLOT.left - PLOT.right);
  const value = Math.round(plotted.low + part * (plotted.high - plotted.low));
  setBench(plotted.axis, Math.max(plotted.low, Math.min(plotted.high, value)));
}
$("chart").addEventListener("pointerdown", event => { $("chart").setPointerCapture(event.pointerId); chartTo(event); });
$("chart").addEventListener("pointermove", event => { if ($("chart").hasPointerCapture(event.pointerId)) chartTo(event); });
for (const [id, by] of [["less", -1], ["more", 1]]) $(id).onclick = () => {
  const box = $($("axis").value);
  setBench(box.id, Math.max(Number(box.min), Math.min(Number(box.max), box.valueAsNumber + by)));
};
$("axis").addEventListener("change", () => drawBench());
$("near").addEventListener("change", () => drawBench());

function setBench(id, value) { $(id).value = value; $("why").textContent = ""; drawBench(); }

function drawBench() {
  for (const id of NUMBERS) document.querySelector(`[data-for=${id}]`).value = $(id).value;
  const i = readInputs();
  // A blank or fractional box would be rounded on the way into the model, so stop it here.
  const bad = NUMBERS.find(id => !$(id).checkValidity() || Number.isNaN(i[id]));
  $("extras-now").textContent = [i.same && "same type", i.critical && "critical", `×${i.effect1 / 10}`, `×${i.effect2 / 10}`].filter(Boolean).join(", ");
  $("answer-side").classList.toggle("off", Boolean(bad));
  if (bad || ask("outcome", i) === REFUSED) {
    const box = $(bad ?? "level");
    $("answer").textContent = `${document.querySelector(`label[for=${box.id}]`).textContent} takes a whole number from ${box.min} to ${box.max}.`;
    $("freeze").hidden = true;
    return;
  }
  const v = askAll(i);
  if (list(i).some((value, n) => value !== list(hit)[n])) setHit(i, "your numbers from the workbench");
  $("answer").innerHTML = v.outcome === HIT ? `<span class="quiet">${v.final}</span>${pixels(v.final, "M")} damage`
    : v.outcome === MISS ? "0 damage, which the game treats as a miss" : "No damage: a move with power 0 skips all of this";
  const frozen = v.outcome !== NO_POWER && v.defence === 0;
  $("freeze").hidden = !frozen;
  $("freeze").innerHTML = frozen ? `<b>The original game freezes here.</b> ${i.defence} ÷ 4 rounds down to 0, and then it divides by 0. A chip must not hang, so this one uses 1.` : "";
  drawSteps(i, v);
  if (!$("view-chart").hidden) drawChart(i, v);
  if (!$("view-luck").hidden) drawLuck(i, v);
  // Sliding past the right value is not finding it, so wait until the user stops there.
  clearTimeout(settled);
  settled = setTimeout(() => tellMission("bench", { i, v }), 600);
}

function showView(name) {
  for (const button of document.querySelectorAll(".views button")) {
    button.setAttribute("aria-pressed", button.dataset.view === name);
    $("view-" + button.dataset.view).hidden = button.dataset.view !== name;
  }
  if (model) drawBench();
}
for (const button of document.querySelectorAll(".views button")) button.onclick = () => showView(button.dataset.view);

$("inputs").addEventListener("input", event => {
  if (event.target.id === "examples") return;
  const id = event.target.dataset.for;
  if (id) $(id).value = event.target.value; // slider moved: copy to its number box
  $("why").textContent = "";
  $("examples").value = "";
  drawBench();
});
$("inputs").addEventListener("submit", event => event.preventDefault());
$("bits").addEventListener("change", drawBench);
$("cells").addEventListener("click", event => {
  const cell = event.target.closest("button");
  if (cell) setBench("random", cell.dataset.random);
});
$("examples").insertAdjacentHTML("beforeend", EXAMPLES.map((e, n) => `<option value="${n}">${e.name}</option>`).join(""));
$("examples").addEventListener("change", event => {
  const example = EXAMPLES[event.target.value];
  if (!example) return;
  setHit(example.set, `the example "${example.name}"`);
  fillBench();
  $("why").textContent = example.why;
});
opened.bench = fillBench;
