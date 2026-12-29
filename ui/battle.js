// The battle, and the window that takes one hit apart.
// The creatures, their numbers and their moves are made up here. The damage is not: it
// comes from the Rust model. The only sum done here is health minus damage.

const FULL = 255; // the best luck roll
const FIGHTERS = [
  { name: "Tick", draw: tick, level: 36, attack: 68, defence: 62, health: 130, kind: "clock",
    takes: { heat: [10, 10], noise: [5, 20], cold: [5, 10], clock: [10, 10] },
    moves: [
      { name: "Hot Solder", kind: "heat", power: 52, uses: 4 },
      { name: "Crossed Wires", kind: "noise", power: 70, uses: 5 },
      { name: "Double Tick", kind: "clock", power: 45, uses: Infinity },
      { name: "Cold Start", kind: "cold", power: 95, uses: 5 },
    ] },
  { name: "Brigade", draw: brigade, level: 42, attack: 82, defence: 78, health: 125, kind: "heat",
    takes: { heat: [20, 10], noise: [20, 5], cold: [0, 10], clock: [10, 10] },
    moves: [
      { name: "Exhaust Fan", kind: "heat", power: 40, uses: Infinity },
      { name: "Bucket Drop", kind: "clock", power: 55, uses: Infinity },
      { name: "Crosstalk", kind: "noise", power: 65, uses: 5 },
      { name: "Cold Shoulder", kind: "cold", power: 85, uses: 4 },
    ] },
];

let me = 0;             // which one you play
let health, uses, busy, over, badges;
let game = 0;           // goes up on every restart, so an old timer cannot touch a new battle

const wait = ms => new Promise(done => setTimeout(done, ms));
const roll = (low, high) => low + Math.floor(Math.random() * (high - low + 1));

/** What the chip is told about one hit. */
function inputsFor(who, move, random, critical) {
  const from = FIGHTERS[who], to = FIGHTERS[1 - who];
  const [effect1, effect2] = to.takes[move.kind];
  return { level: from.level, power: move.power, attack: from.attack, defence: to.defence,
    critical, same: move.kind === from.kind, effect1, effect2, random };
}

function newBattle() {
  game++;
  health = FIGHTERS.map(f => f.health);
  uses = FIGHTERS.map(f => f.moves.map(m => m.uses));
  badges = [null, null];
  busy = over = false;
  $("mine").textContent = FIGHTERS[me].name;
  $("swap").textContent = `Play as ${FIGHTERS[1 - me].name} instead`;
  $("said").innerHTML = me === 0
    ? "Tick has the lower level, attack and defence. It can still win with the right moves."
    : "Brigade is stronger. This should be easy.";
  drawFighters(["open", "open"]);
  drawMoves();
}

function drawFighters(moods) {
  FIGHTERS.forEach((f, n) => {
    const left = Math.max(0, health[n]);
    $("health" + n).innerHTML = `<b>${f.name}</b> <span class="small">level ${f.level}</span>
      <span class="gauge" style="--n:${left};--of:${f.health}"><i></i></span><span class="count">${left} of ${f.health}</span>`;
    $("body" + n).innerHTML = svg(f.draw(moods[n]), `${f.name}, ${{ open: "ready", happy: "happy", hurt: "hurt", out: "knocked out" }[moods[n]]}`)
      + (badges[n] ? `<button type="button" class="badge" data-hit="${n}" aria-label="${badges[n].damage} damage to ${f.name}. See how">${pixels("-" + badges[n].damage, "W")}<small>how?</small></button>` : "");
  });
}

const SAYS = { 0: "does nothing", 5: "weak ×0.5", 10: "", 20: "strong ×2" };
function effectWords([a, b]) {
  if (a === 0 || b === 0) return SAYS[0];
  return [SAYS[a], SAYS[b]].filter(Boolean).join(", then ") || "normal";
}

function drawMoves() {
  const f = FIGHTERS[me];
  $("moves").innerHTML = f.moves.map((m, n) => {
    const low = ask("final", inputsFor(me, m, 217, false)), high = ask("final", inputsFor(me, m, FULL, false));
    const left = uses[me][n];
    return `<button type="button" class="move ${m.kind}" data-move="${n}" ${busy || over || !left ? "disabled" : ""}>
      <b>${m.name}</b>
      <span class="hits">${low === high ? low : `${low} to ${high}`}<small> damage</small></span>
      <span class="small">${m.kind}, ${effectWords(FIGHTERS[1 - me].takes[m.kind])}${m.kind === f.kind ? ", own kind" : ""}</span>
      <span class="small">${left === Infinity ? "any time" : left ? `${left} left` : "used up"}</span></button>`;
  }).join("");
}

/** One creature hits the other. Returns false if the battle was restarted meanwhile. */
async function strike(who, move) {
  const mine = game;
  const i = inputsFor(who, move, roll(217, 255), roll(1, 16) === 1);
  const damage = ask("final", i);
  const from = FIGHTERS[who], to = FIGHTERS[1 - who];
  badges = [null, null];
  $("said").innerHTML = `<b>${from.name}</b> uses ${move.name}…`;
  drawFighters(["open", "open"]);
  $("body" + who).classList.add("lunge");
  await wait(calm.matches ? 0 : 380);
  $("body" + who).classList.remove("lunge");
  if (mine !== game) return false;
  health[1 - who] -= damage;
  badges[1 - who] = { i, damage, name: `${from.name}'s ${move.name}` };
  setHit(i, badges[1 - who].name);
  const moods = ["open", "open"];
  moods[1 - who] = health[1 - who] <= 0 ? "out" : damage ? "hurt" : "happy";
  if (health[1 - who] <= 0) moods[who] = "happy";
  drawFighters(moods);
  if (damage) $("body" + (1 - who)).classList.add("shake");
  setTimeout(() => $("body" + (1 - who)).classList.remove("shake"), 400);

  const [a, b] = to.takes[move.kind];
  let why = damage === 0 ? `${to.name} does not feel ${move.kind}, so this counts as a miss.`
    : a === 20 && b === 5 ? "Doubled, then halved."
    : a === 5 && b === 20 ? "Halved, then doubled. If the number was odd, half a point went missing."
    : a === 20 ? `Doubled, because ${to.name} hates ${move.kind}.`
    : a === 5 ? `Halved, because ${to.name} shrugs off ${move.kind}.`
    : i.same ? "Half as much again, because it is its own kind of move." : "";
  if (i.critical && damage) why = "Critical! The level counted double. " + why;
  $("said").innerHTML = `<b>${from.name}'s ${move.name} does ${damage}.</b> ${why}
    <button type="button" class="link" data-hit="${1 - who}">Why ${damage}?</button>`;
  tellMission("hit", { who, me, damage });
  if (health[1 - who] <= 0) {
    over = true;
    const won = who === me;
    $("said").innerHTML += `<br><b>${won ? "You win!" : `${from.name} wins.`}</b> ${won ? "" : "Hint: check which moves are strong before you pick. "}
      <button type="button" class="main" id="again">Play again</button>`;
    if (won) tellMission("win", { me });
  }
  return true;
}

$("moves").addEventListener("click", async event => {
  const button = event.target.closest("[data-move]");
  if (!button || busy || over) return;
  const mine = game, n = Number(button.dataset.move);
  busy = true;
  uses[me][n]--;
  drawMoves();
  if (!await strike(me, FIGHTERS[me].moves[n])) return;
  if (!over) {
    await wait(2200); // time to read what happened
    while ($("xray").open) await wait(200); // never interrupt somebody who is reading
    if (mine !== game) return;
    const other = 1 - me;
    const left = FIGHTERS[other].moves.map((m, k) => k).filter(k => uses[other][k] > 0);
    const pick = left[roll(0, left.length - 1)];
    uses[other][pick]--;
    if (!await strike(other, FIGHTERS[other].moves[pick])) return;
  }
  busy = false;
  drawMoves();
  if (!over) $("moves").querySelector(`[data-move="${n}"]:not([disabled])`)?.focus({ preventScroll: true });
});
$("swap").onclick = () => { me = 1 - me; newBattle(); };
$("restart").onclick = newBattle;
$("battle").addEventListener("click", event => {
  if (event.target.id === "again") newBattle();
  const badge = event.target.closest("[data-hit]");
  if (badge && badges[badge.dataset.hit]) openXray(badges[badge.dataset.hit]);
});

// ---- Take one hit apart, one small step at a time

let page = 0, pages = [], shown;

/** Remainder drawn as crumbs: how full the box is shows how close it was to one more. */
const crumbs = (lost, of) => `<span class="crumbs" style="--n:${lost};--of:${of}"><i></i></span>`;

function explain(i, v) {
  const out = [];
  const step = (title, sum, kept, text, lost) => out.push({ title, sum, kept, text, lost });
  if (v.outcome === NO_POWER) return [{ title: "No power", sum: "", kept: 0, text: "A move with power 0 skips the whole calculation." }];
  if (v.scaled) step("Make the stats fit", `${i.attack} ÷ 4 and ${i.defence} ÷ 4`, `${v.attackUsed} and ${v.defenceUsed}`,
    "Each stat gets 8 wires, and 8 wires can only count to 255. One of these is larger, so both are divided by 4. Attack loses a remainder of " + v.attackLost + " and defence loses " + v.defenceLost + ".");
  step("Start with the level", `2 × ${v.levelUsed} ÷ 5, then + 2`, v.levelTerm,
    i.critical ? `A critical hit counts the level twice: ${i.level} becomes ${v.levelUsed}.` : "Two fifths of the level, plus 2. A higher level hits harder.", [v.fifthLost, 5]);
  step("Times the move's power", `${v.levelTerm} × ${i.power}`, v.timesPower, "A stronger move, a bigger number.");
  step("Times attack", `${v.timesPower} × ${v.attackUsed}`, v.timesAttack, "The attacker's own strength. This is the largest number in the calculation.");
  step("Divide by defence", `${v.timesAttack} ÷ ${v.defenceUsed}`, v.overDefence,
    "A tough target takes less. This is the only division that cannot be swapped for a cheaper trick, because defence is different every time.", [v.overDefenceLost, v.defenceUsed]);
  step("Divide by 50, add 2", `${v.overDefence} ÷ 50, then + 2`, v.base,
    v.capped !== v.overFifty ? "The result was above the limit of 997, so it was cut to 997 before adding 2." : "This brings it down to a sensible size. The + 2 means a hit is never worth nothing at this point.", [v.overFiftyLost, 50]);
  if (i.same) step("Its own kind of move", `${v.base} + half of ${v.base}`, v.afterBonus, "A creature is better at moves of its own kind.", [v.bonusLost, 2]);
  const effect = e => ({ 0: "It does nothing to this target.", 5: "The target shrugs it off: half.", 10: "", 20: "The target hates it: double." }[e]);
  if (i.effect1 !== 10) step("Effect on the target", `${v.afterBonus} × ${i.effect1 / 10}`, v.type1, effect(i.effect1), [v.type1Lost, 10]);
  if (i.effect2 !== 10 && v.type1) step("And a second effect", `${v.type1} × ${i.effect2 / 10}`, v.type2, effect(i.effect2) + " The order matters, because each step rounds down.", [v.type2Lost, 10]);
  if (v.type2 > 1) step("Luck", `${v.type2} × ${i.random} ÷ 255`, v.final, `The luck roll was ${i.random}. It is always between 217 and 255.`, [v.finalLost, 255]);
  return out;
}

function openXray(what) {
  shown = what;
  setHit(what.i, what.name);
  pages = explain(what.i, askAll(what.i));
  page = 0;
  drawXray();
  $("xray").showModal();
  tellMission("xray", {});
}

function drawXray() {
  const last = page === pages.length;
  const p = pages[page];
  const exact = askExact(shown.i);
  const dots = pages.map((_, n) => `<i class="${n < page ? "past" : n === page ? "here" : ""}"></i>`).join("") + `<i class="${last ? "here" : ""}"></i>`;
  const lost = p?.lost;
  $("xray-in").innerHTML = `
    <div class="top"><h2 id="xray-title">${shown.name}: ${shown.damage} damage</h2>
      <button type="button" class="link" id="xray-close">Close</button></div>
    <div class="dots" aria-hidden="true">${dots}</div>
    <div class="page" aria-live="polite">${last ? `
      <h3>That is the ${shown.damage}</h3>
      <p class="kept">${pixels(shown.damage, "M")}</p>
      <p>${exact === shown.damage ? "No fraction was lost on the way."
        : `If every fraction had been kept, it would be ${exact.toFixed(2)}. ${exact > shown.damage ? "The rounding took a little away." : "The rounding made this one stronger."}`}</p>
      <p class="row"><button type="button" class="link" data-go="bench">Change the numbers</button>
        <button type="button" class="link" data-go="chip">Watch the chip do it</button></p>` : `
      <h3>${p.title}</h3>
      <p class="sum">${p.sum}</p>
      <p class="kept">${pixels(p.kept, "M")}</p>
      <p>${p.text}</p>
      ${lost ? `<p class="small">${lost[0] ? `${crumbs(...lost)} Thrown away: a ${term("remainder", "remainder")} of ${lost[0]} out of ${lost[1]}.` : "It divides evenly. Nothing is thrown away."}</p>` : ""}`}
    </div>
    <div class="row"><button type="button" id="xray-back" ${page ? "" : "disabled"}>Back</button>
      <button type="button" class="main" id="xray-next">${last ? "Done" : "Next"}</button></div>`;
  if (last) tellMission("xray-end", {});
}

$("xray").addEventListener("click", event => {
  const id = event.target.id;
  if (id === "xray-close" || event.target === $("xray")) $("xray").close();
  if (id === "xray-back") { page--; drawXray(); (page ? $("xray-back") : $("xray-next")).focus(); }
  if (id === "xray-next") {
    if (page === pages.length) { $("xray").close(); return; }
    page++; drawXray(); $("xray-next").focus();
  }
  if (event.target.dataset.go) { $("xray").close(); goTo(event.target.dataset.go); }
});

ready.push(newBattle);
