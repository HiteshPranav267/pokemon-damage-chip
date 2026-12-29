// Turns the drawings of the page (ui/art.js) into JSON for the manual.
//   node docs/manual/art.mjs
import fs from "node:fs";
const at = name => new URL(name, import.meta.url);
const { tick, brigade, GLYPHS, COLOURS } =
  new Function(fs.readFileSync(at("../../ui/art.js"), "utf8") + "; return { tick, brigade, GLYPHS, COLOURS }")();
const moods = ["open", "happy", "hurt", "out"];
fs.writeFileSync(at("art.json"), JSON.stringify({
  colours: COLOURS,
  glyphs: Object.fromEntries(Object.entries(GLYPHS).map(([char, hex]) =>
    [char, hex.match(/../g).map(row => parseInt(row, 16).toString(2).padStart(5, "0"))])),
  tick: Object.fromEntries(moods.map(m => [m, tick(m)])),
  brigade: { ...Object.fromEntries(moods.map(m => [m, brigade(m)])), one: brigade("open", 17) },
}) + "\n");
