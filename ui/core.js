// Shared by every part of the page: the Rust model, the tabs and the explanations.
// There is no damage arithmetic in any of these files. Every number comes from the Rust
// model through ui_value() and friends. See model/src/wasm.rs for the matching list.

const FIELDS = ["outcome", "scaled", "attack", "attackLost", "attackUsed", "defence", "defenceLost",
  "levelUsed", "fifth", "fifthLost", "levelTerm", "timesPower", "timesAttack", "overDefence",
  "overDefenceLost", "overFifty", "overFiftyLost", "capped", "base", "bonus", "bonusLost", "afterBonus",
  "type1", "type1Lost", "type2", "type2Lost", "final", "finalLost", "defenceUsed"];
const REFUSED = 0xffffffff;
const HIT = 0, MISS = 1, NO_POWER = 2;

const $ = id => document.getElementById(id);
const calm = matchMedia("(prefers-reduced-motion: reduce)");
let model; // the WebAssembly functions

const list = i => [i.level, i.power, i.attack, i.defence, i.critical, i.same, i.effect1, i.effect2, i.random];

/** Asks the model for one number. ">>> 0" makes JavaScript read it as unsigned. */
const ask = (field, i) => model.ui_value(FIELDS.indexOf(field), ...list(i)) >>> 0;
const askAll = i => Object.fromEntries(FIELDS.map(f => [f, ask(f, i)]));
const askExact = i => model.ui_without_rounding(...list(i));

// The hit being looked at. The battle, the workbench and the chip view all share it.
let hit = { level: 50, power: 80, attack: 120, defence: 100, random: 236, same: true, critical: false, effect1: 20, effect2: 10 };
let hitName = "the worked example from the manual";
const watchers = [];
function setHit(next, name) {
  hit = { ...next };
  if (name) hitName = name;
  watchers.forEach(draw => draw());
}

// ---- Pixel lettering for headings. The real text stays there for screen readers.
for (const place of document.querySelectorAll("[data-px]")) {
  place.innerHTML = `<span class="quiet">${place.dataset.px}</span>` + place.dataset.px.split(" ").map(word =>
    svg(letters(word, place.dataset.colour ?? "K"), "", 0.35)).join(" ");
}
const pixels = (text, colour) => svg(letters(text, colour), "", 0.35);

// ---- Tabs
const TABS = [...document.querySelectorAll("nav a")].map(a => a.hash.slice(1));
const opened = {}; // what to run when a tab is shown
function showTab() {
  const wanted = TABS.includes(location.hash.slice(1)) ? location.hash.slice(1) : "battle";
  for (const id of TABS) $(id).hidden = id !== wanted;
  for (const a of document.querySelectorAll("nav a")) {
    if (a.hash === "#" + wanted) a.setAttribute("aria-current", "page"); else a.removeAttribute("aria-current");
  }
  closeTip();
  if (model) opened[wanted]?.();
  window.scrollTo(0, 0);
}
addEventListener("hashchange", showTab);
const goTo = id => { if (location.hash === "#" + id) showTab(); else location.hash = id; };

// ---- Tap a word to see what it means
const WORDS = {
  cycle: "One tick of the chip's clock. At 100 MHz there are 100 million of them every second.",
  pipeline: "An assembly line. 37 stations each do a small part, so 37 calculations are on the way at once and one comes out every cycle.",
  wasm: "A format that lets a browser run code written in Rust, C++ and other languages at close to full speed.",
  remainder: "What is left over when a division does not come out even. 17 ÷ 5 is 3 with a remainder of 2. The formula throws it away.",
  luck: "A random number from 217 to 255. The damage is multiplied by it and divided by 255, so a hit keeps between 85% and 100%.",
  same: "A move of the attacker's own kind does half as much again.",
  critical: "A lucky hit. It doubles the level inside the formula, not the damage. On this page 1 hit in 16 is critical; the chip is simply told.",
  effect: "How well a kind of move works on a target: ×2 is strong, ×0.5 is weak, ×0 does nothing. A target has two of these, applied one after the other.",
  power: "How strong the move itself is, from 0 to 255.",
  "Cell area (µm²)": "The silicon taken up by the logic itself. A µm² is a square one thousandth of a millimetre wide.",
  "Cells": "How many standard building blocks (logic gates, flip-flops, buffers) the design uses.",
  "Chip area with margin (µm²)": "The full rectangle, with the empty border and the space between the cells.",
  "Core area (µm²)": "The part of the rectangle where cells may stand.",
  "Final core utilisation": "How much of the core is filled with cells. 0.6 means 60%. The rest is room for wires.",
  "Wire length (µm)": "All the metal wires laid end to end. Brigade's reach 27 centimetres.",
  "Setup slack, worst corner (ns)": "Time to spare before the clock edge, in the worst of nine conditions. Below zero would mean the chip is too slow for its clock.",
  "Setup slack, slow (100C, 1.60 V) (ns)": "Time to spare with slow silicon, hot and on low voltage.",
  "Setup slack, typical (25C, 1.80 V) (ns)": "Time to spare in ordinary conditions.",
  "Setup slack, quick (-40C, 1.95 V) (ns)": "Time to spare with quick silicon, cold and on high voltage.",
  "Hold slack, worst corner (ns)": "How long a value stays put after the clock edge, beyond what is needed. A slower clock cannot repair this one.",
  "Setup violations": "Paths that are too slow for the clock.",
  "Hold violations": "Paths where a value changes too soon after the clock edge.",
  "Max slew violations": "Signals that rise or fall too slowly. These are still open. They only happen in the slow conditions.",
  "Max capacitance violations": "Cells driving more load than they should. The one here is the first clock buffer.",
  "Max fanout violations": "Cells feeding more than 10 others. All but one are clock buffers.",
  "DRC errors, Magic": "Places where the drawing breaks the factory's rules on widths and gaps, checked with the program Magic.",
  "DRC errors, KLayout": "The same factory rules, checked again with a second program.",
  "LVS errors": "Differences between the drawing and the circuit it is supposed to be.",
  "Antenna violating nets": "Long wires that could collect enough charge in the factory to damage a gate.",
  "Estimated power (W)": "The tool's estimate with default activity. Not measured.",
};
let tipFor = null;
function closeTip() { $("tip").hidden = true; tipFor?.setAttribute("aria-expanded", "false"); tipFor = null; }
document.addEventListener("click", event => {
  const term = event.target.closest("[data-term]");
  if (!term || term === tipFor) { closeTip(); return; }
  closeTip();
  tipFor = term;
  term.setAttribute("aria-expanded", "true");
  const tip = $("tip"), at = term.getBoundingClientRect();
  (term.closest("dialog") ?? document.body).append(tip);
  tip.textContent = WORDS[term.dataset.term];
  tip.hidden = false;
  // Fixed to the window, under the word, or above it when there is no room.
  tip.style.left = Math.max(8, Math.min(at.left, innerWidth - tip.offsetWidth - 8)) + "px";
  tip.style.top = (at.bottom + tip.offsetHeight + 12 < innerHeight ? at.bottom + 6 : at.top - tip.offsetHeight - 6) + "px";
});
addEventListener("keydown", event => { if (event.key === "Escape") closeTip(); });
addEventListener("scroll", closeTip, { passive: true });
const term = (key, text) => `<button type="button" class="term" data-term="${key}" aria-expanded="false">${text}</button>`;

/** Told about everything the user does, so a mission can notice. Filled in by missions.js. */
let tellMission = () => {};

const ready = []; // functions to run once the model is loaded
addEventListener("load", () => {
  if (typeof MODEL_WASM === "undefined") {
    $("problem").hidden = false;
    $("problem").textContent = "ui/model.js is missing. In the model folder, run: cargo run --bin build_ui";
    return;
  }
  const bytes = Uint8Array.from(atob(MODEL_WASM), c => c.charCodeAt(0));
  WebAssembly.instantiate(bytes).then(({ instance }) => {
    model = instance.exports;
    ready.forEach(f => f());
    showTab();
  });
});
