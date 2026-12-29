// The small chip clock by clock, the race, and the two layouts.

const LAST_CYCLE = 123;
const OPS = ["2 × level ÷ 5", "× power", "× attack", "÷ defence", "÷ 50", "× luck", "÷ 255"];
const MUL = 1, DIV = 2, LOAD = 3, FINISH = 4;
let playing = null, score = [0, 0];

const reg = (r, cycle) => model.ui_machine(r, cycle, ...list(hit)) >>> 0;
const cycleNow = () => Number($("cycle").value);

function drawMachine() {
  const cycle = cycleNow();
  const [state, step, count, x, prod, rem, op, broughtDown, fits] = [0, 1, 2, 3, 4, 5, 6, 7, 8].map(r => reg(r, cycle));
  $("doing").innerHTML = `Working on ${hitName}. Pick another hit in the <a href="#battle">battle</a> or on the <a href="#bench">workbench</a>.`;
  $("ops").innerHTML = OPS.map((name, n) =>
    `<button type="button" data-op="${n}" ${n === step && cycle < LAST_CYCLE ? `aria-current="step"` : ""}>${name}</button>`).join("");

  let text;
  if (state === DIV) {
    text = `<b>Dividing by ${op}</b>, like long division on paper. Bring down the next bit: the remainder becomes ${broughtDown}. <b>Does ${op} fit into ${broughtDown}?</b>`;
  } else if (state === MUL) {
    const one = op >= 128;
    text = `<b>Multiplying.</b> The next bit is ${one ? 1 : 0}, so double the product${one ? " and add x" : " and add nothing"}.`;
  } else if (state === LOAD) {
    text = step === 4 ? "<b>Between jobs.</b> Limit the value to 997." : "<b>Between jobs.</b> Load the next number to multiply or divide by.";
  } else if (state === FINISH) {
    text = "<b>Three jobs at once.</b> Add 2, the same-type bonus and both type effects. They are only additions and shifts, so one cycle is enough.";
  } else {
    text = `<b>Done.</b> The answer is in x: ${x}.`;
  }
  $("now").innerHTML = `<span class="small">Cycle ${cycle} of ${LAST_CYCLE}</span><br>${text}`;
  $("guess").innerHTML = state === DIV && !playing ? `<button type="button" data-guess="1">Yes, write a 1</button>
    <button type="button" data-guess="0">No, write a 0</button><span class="small" role="status" id="verdict"></span>` : "";
  $("back").disabled = cycle === 0;
  $("forward").disabled = cycle === LAST_CYCLE;
  $("guess").dataset.fits = fits;

  // The quotient fills x from the right while the dividend leaves on the left.
  const done = state === DIV ? 22 - count : 0;
  const registers = [["x", x, 23, state === DIV ? "the number leaves on the left, the answer comes in on the right" : "the value being worked on", done],
    ["product", prod, 23, "built up by the multiplier", 0],
    ["remainder", rem, 8, "what is left so far", 0], ["operand", op, 8, "what to multiply or divide by", 0]];
  $("registers").innerHTML = registers.map(([name, value, width, what, answerBits]) => {
    const digits = value.toString(2).padStart(width, "0");
    const cells = [...digits].map((d, n) => `<i class="${d === "1" ? "on" : ""} ${n >= width - answerBits ? "new" : ""}">${d}</i>`).join("");
    return `<div><dt>${name} = ${value} <small>${what}</small></dt><dd><span class="quiet">${digits}</span><span class="reg" aria-hidden="true">${cells}</span></dd></div>`;
  }).join("");
}

function stopPlaying() { clearInterval(playing); playing = null; $("play").textContent = "Play"; }
function moveTo(cycle) {
  $("cycle").value = cycle; // the slider keeps it between 0 and 123
  drawMachine();
}
$("cycle").addEventListener("input", () => { stopPlaying(); drawMachine(); });
$("back").onclick = () => { stopPlaying(); moveTo(cycleNow() - 1); };
$("forward").onclick = () => { stopPlaying(); moveTo(cycleNow() + 1); };
$("play").onclick = () => {
  if (playing) { stopPlaying(); drawMachine(); return; }
  if (cycleNow() >= LAST_CYCLE) moveTo(0);
  $("play").textContent = "Pause";
  playing = setInterval(() => {
    if (cycleNow() >= LAST_CYCLE - 1) stopPlaying();
    moveTo(cycleNow() + 1);
  }, 250);
  drawMachine();
};
$("ops").addEventListener("click", event => {
  const op = event.target.closest("[data-op]");
  if (!op) return;
  stopPlaying();
  let cycle = 0;
  while (reg(1, cycle) < Number(op.dataset.op)) cycle++; // first cycle of that job
  moveTo(cycle);
});
$("guess").addEventListener("click", event => {
  const button = event.target.closest("[data-guess]");
  if (!button) return;
  const right = button.dataset.guess === $("guess").dataset.fits;
  const op = reg(6, cycleNow()), down = reg(7, cycleNow());
  score = [score[0] + right, score[1] + 1];
  moveTo(cycleNow() + 1);
  const says = `${right ? "Right" : "Not quite"}: ${op} ${down >= op ? "fits into" : "is more than"} ${down}. ${score[0]} of ${score[1]} so far.`;
  if ($("verdict")) $("verdict").textContent = says; else $("guess").textContent = says;
  $("guess").querySelector(`[data-guess="${button.dataset.guess}"]`)?.focus({ preventScroll: true });
  tellMission("guess", { right, streak: score[0] });
});
watchers.push(() => { stopPlaying(); $("cycle").value = 0; if (!$("chip").hidden) drawMachine(); });
opened.chip = drawMachine;

// ---- The race

let racing = 0;
const time = cycles => cycles >= 100000 ? `${(cycles / 100000).toLocaleString("en", { maximumFractionDigits: 2 })} ms` : `${(cycles / 100).toLocaleString("en")} µs`;

function drawLanes(cycle, n) {
  $("lanes").innerHTML = [0, 1].map(fast => {
    const done = Math.min(n, model.ui_done(fast, cycle)), end = model.ui_cycles(fast, n);
    return `<div class="lane"><span class="runner">${svg(fast ? brigade(done === n ? "happy" : "open", done === n ? -1 : cycle % 35) : tick(done === n ? "happy" : "open"), fast ? "Brigade" : "Tick")}</span>
      <div><b>${fast ? "Brigade" : "Tick"}</b> <span class="count">${done} of ${n}</span>
      <span class="gauge" style="--n:${done};--of:${n}"><i></i></span>
      <span class="small">${done === n ? `finished after ${end.toLocaleString("en")} cycles, ${time(end)}` : cycle ? "working…" : "ready"}</span></div></div>`;
  }).join("");
}

function jobs() {
  const box = $("jobs");
  if (box.checkValidity() && box.value !== "") return box.valueAsNumber;
  $("race-says").textContent = "Pick a whole number from 1 to 10000.";
  return 0;
}

function resetRace() {
  racing++;
  const n = jobs();
  if (!n) return;
  drawLanes(0, n);
  $("race-says").textContent = `Who finishes ${n === 1 ? "one calculation" : n + " calculations"} first, and by how much?`;
}

$("go").onclick = async () => {
  const n = jobs(), run = ++racing;
  if (!n) return;
  const slow = model.ui_cycles(0, n), quick = model.ui_cycles(1, n);
  const start = performance.now(), length = calm.matches ? 0 : 4000;
  for (let part = 0; part < 1;) {
    await new Promise(requestAnimationFrame);
    if (run !== racing) return;
    part = length ? Math.min(1, (performance.now() - start) / length) : 1;
    drawLanes(Math.floor(part * slow), n);
  }
  const ratio = slow / quick;
  $("race-says").innerHTML = `<b>Brigade is ${ratio.toFixed(1)} times quicker.</b> ` + (n === 1
    ? "For a single calculation the pipeline hardly helps: it still has to pass every station."
    : ratio < 100 ? "Give them more to do and the gap grows." : "Its long queue is what makes the difference. It never gets past 125.");
  tellMission("race", { n, ratio });
};
$("jobs").addEventListener("input", resetRace);
for (const button of document.querySelectorAll("[data-jobs]")) button.onclick = () => { $("jobs").value = button.dataset.jobs; resetRace(); };
opened.race = resetRace;

// ---- The layouts. results.js is written by model/src/bin/report.rs from the real reports.

const spot = { x: 0.06, y: 0.62 }; // where Tick lies on the table, as a part of its size
function placeTick() {
  $("little").style.left = spot.x * 100 + "%";
  $("little").style.top = spot.y * 100 + "%";
}
function moveTick(x, y) {
  const size = DIE_WIDTH_UM[0] / DIE_WIDTH_UM[1];
  spot.x = Math.max(0, Math.min(1 - size, x));
  spot.y = Math.max(0, Math.min(1 - size, y));
  placeTick();
}
let grab = null;
$("little").addEventListener("pointerdown", event => {
  const box = $("table-top").getBoundingClientRect();
  grab = { x: event.clientX / box.width - spot.x, y: event.clientY / box.height - spot.y };
  $("little").setPointerCapture(event.pointerId);
});
$("little").addEventListener("pointermove", event => {
  if (!grab) return;
  const box = $("table-top").getBoundingClientRect();
  moveTick(event.clientX / box.width - grab.x, event.clientY / box.height - grab.y);
});
for (const end of ["pointerup", "pointercancel"]) $("little").addEventListener(end, () => { grab = null; });
$("little").addEventListener("keydown", event => {
  const [dx, dy] = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[event.key] ?? [0, 0];
  if (!dx && !dy) return;
  event.preventDefault();
  moveTick(spot.x + dx * 0.03, spot.y + dy * 0.03);
});

$("zoom").addEventListener("input", () => {
  const z = Number($("zoom").value);
  $("little").hidden = z > 1; // from here on it is a magnifying glass over Brigade alone
  const picture = $("big").firstElementChild;
  picture.style.transform = `scale(${z})`;
  $("big").classList.toggle("near", z > 1);
  $("zoom-says").textContent = z > 1 ? `${z.toFixed(1)} times. Drag the picture to look around.` : "";
});
$("big").addEventListener("pointermove", event => {
  if (!$("big").classList.contains("near") || (event.pointerType !== "mouse" && !event.isPrimary)) return;
  if (event.pointerType === "mouse" && !event.buttons) return;
  const box = $("big").getBoundingClientRect();
  look.x = Math.max(0, Math.min(100, look.x - event.movementX / box.width * 100 / (Number($("zoom").value) - 1 || 1)));
  look.y = Math.max(0, Math.min(100, look.y - event.movementY / box.height * 100 / (Number($("zoom").value) - 1 || 1)));
  $("big").firstElementChild.style.transformOrigin = `${look.x}% ${look.y}%`;
});
const look = { x: 50, y: 50 };

if (typeof RESULTS !== "undefined") {
  const find = name => RESULTS.find(r => r[0] === name).slice(1).map(Number);
  const [smallWide, fastWide] = DIE_WIDTH_UM;
  $("little").style.width = smallWide / fastWide * 100 + "%";
  placeTick();
  const chip = find("Chip area with margin (µm²)"), cells = find("Cells");
  $("facts").innerHTML = [
    ["Width", `${Math.round(smallWide)} µm`, `${Math.round(fastWide)} µm`, "A µm is a thousandth of a millimetre, so Tick is about two hairs wide."],
    ["Building blocks", cells[0].toLocaleString("en"), cells[1].toLocaleString("en"), `Brigade's rectangle has the area of ${(chip[1] / chip[0]).toFixed(1)} Ticks.`],
  ].map(([what, a, b, say]) => `<p><b>${what}</b>Tick ${a}, Brigade ${b}. ${say}</p>`).join("")
    + "<p><b>Would it work?</b>Both pass the clock, factory-rule and circuit-match checks at 100 MHz. Some electrical limits are still broken; see the last tab. Neither has been manufactured.</p>";
  document.querySelector("#results tbody").innerHTML = RESULTS.map(([name, small, fast]) =>
    `<tr><th scope="row">${WORDS[name] ? term(name, name) : name}</th><td>${small}</td><td>${fast}</td></tr>`).join("");
}
