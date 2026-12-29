// Six small missions. Each one notices when you really did it.

const PLAIN = { level: 50, power: 80, defence: 103, random: 255, same: false, critical: false, effect1: 10, effect2: 10 };
const MISSIONS = [
  { ask: "Hit Brigade once.", tab: "battle", at: "#moves",
    done: (what, d) => what === "hit" && d.who === d.me && d.damage > 0,
    learnt: "The number on each card is a range, because every hit gets a luck roll." },
  { ask: "Tap a damage number and follow it to the end.", tab: "battle", at: "#body1",
    done: what => what === "xray-end",
    learnt: "Every division drops a remainder. The chip has no fractions, just like the game." },
  { ask: "Win a battle as Tick, the weaker one.", tab: "battle", at: "#moves", start: () => { if (me !== 0) { me = 0; newBattle(); } },
    done: (what, d) => what === "win" && d.me === 0,
    learnt: "A strong move doubles the damage. That beats a better level." },
  { ask: "Find an attack that does at least 3 more damage than the attack just below it.", tab: "bench", at: "#chart",
    start: () => { setHit({ ...PLAIN, attack: 200 }, "the numbers of a mission"); $("axis").value = "attack"; $("near").checked = true; fillBench(); showView("chart"); },
    hint: "Look for the tallest step in the staircase.",
    done: (what, d) => what === "bench" && d.i.attack > 1 && !d.i.same && !d.i.critical && d.i.effect1 === 10 && d.i.effect2 === 10
      && ask("final", d.i) - ask("final", { ...d.i, attack: d.i.attack - 1 }) >= 3,
    learnt: "Above 255 both stats are divided by 4 to fit in 8 wires. Defence loses its remainder, so the hit gets stronger." },
  { ask: "Find a defence that would freeze the original game.", tab: "bench", at: "#defence",
    start: () => { setHit({ ...PLAIN, attack: 300, defence: 40 }, "the numbers of a mission"); $("axis").value = "defence"; fillBench(); showView("steps"); },
    hint: "Both stats are being divided by 4 here. What if there is nothing left?",
    done: (what, d) => what === "bench" && d.v.defence === 0 && d.v.outcome !== NO_POWER,
    learnt: "Dividing by zero hangs the game. This chip treats that 0 as 1, the one place where it differs on purpose." },
  { ask: "Make Brigade more than 100 times quicker than Tick.", tab: "race", at: "#jobs",
    hint: "With one calculation it is only about 3 times quicker. Give them more.",
    done: (what, d) => what === "race" && d.ratio > 100,
    learnt: "A pipeline is no quicker at one job. It wins when there is always another one waiting." },
];

// A page opened as a file may not be allowed to remember anything. Then it just starts fresh.
const memory = {
  get() { try { return Number(localStorage.getItem("damage-chip-mission") ?? 0); } catch { return 0; } },
  set(n) { try { localStorage.setItem("damage-chip-mission", n); } catch { /* nothing to do */ } },
};
let mission = memory.get(), finished = false, away = false; // away: closed by the user

function drawMission() {
  const place = $("mission"), m = MISSIONS[mission];
  place.classList.toggle("won", finished);
  if (away || !m) {
    place.innerHTML = `<button type="button" class="link" data-do="reopen">${m ? "Show the missions" : "All six missions done. Do them again?"}</button>`;
    return;
  }
  place.innerHTML = `<p><b>${finished ? "Done!" : `Mission ${mission + 1} of ${MISSIONS.length}:`}</b>
    <span role="status">${finished ? m.learnt : m.ask}</span></p>
    <p class="row">${finished
      ? `<button type="button" class="main" data-do="next">${mission + 1 < MISSIONS.length ? "Next mission" : "Finish"}</button>`
      : `<button type="button" data-do="show">Show me where</button><button type="button" class="link" data-do="next">Skip</button>`}
      <button type="button" class="link" data-do="close">Hide</button></p>`;
}

function beginMission() {
  const m = MISSIONS[mission];
  if (!m) return;
  goTo(m.tab);
  // The tab opens on the hashchange event, which comes a moment later.
  setTimeout(() => {
    m.start?.();
    if (m.hint) $("mission").querySelector("[role=status]").textContent = `${m.ask} ${m.hint}`;
    const at = document.querySelector(m.at);
    at.scrollIntoView({ block: "center", behavior: calm.matches ? "auto" : "smooth" });
    at.classList.add("point");
    setTimeout(() => at.classList.remove("point"), 2500);
  }, 60);
}

$("mission").addEventListener("click", event => {
  const what = event.target.dataset.do;
  if (what === "show") beginMission();
  if (what === "next") { mission++; finished = false; memory.set(mission); drawMission(); if (mission >= 3 && mission < MISSIONS.length) beginMission(); }
  if (what === "close") { away = true; drawMission(); }
  if (what === "reopen") { away = false; if (mission >= MISSIONS.length) { mission = 0; memory.set(0); } drawMission(); }
});

tellMission = (what, data) => {
  if (away) return;
  // Somebody who plays on without pressing "Next mission" still gets the credit.
  if (finished && MISSIONS[mission + 1]?.done(what, data)) memory.set(++mission);
  else if (finished || !MISSIONS[mission]?.done(what, data)) return;
  finished = true;
  drawMission();
};
drawMission();
