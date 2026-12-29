// The two creatures and the pixel lettering, drawn in code. Nothing here is copied from a game.
// The manual uses the same drawings: docs/manual/art.mjs turns them into JSON.
//
// A picture is a list of rows. Each character is one square, "." is empty.

const COLOURS = {
  K: "#1b1464", // ink
  B: "#2f3fd0", // blue
  L: "#8f9bff", // light blue
  M: "#e4007c", // magenta
  D: "#a80060", // dark magenta
  P: "#ff8cc6", // pink
  Y: "#ffd900", // yellow
  S: "#a9aed6", // solder
  W: "#ffffff",
};

/** An empty picture and a way to fill boxes in it. */
function canvas(wide, high) {
  const squares = Array.from({ length: high }, () => Array(wide).fill("."));
  const box = (x, y, w, h, colour) => {
    for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) squares[j][i] = colour;
  };
  return { box, rows: () => squares.map(row => row.join("")) };
}

// ---- Tick: one eye, one bit at a time. 18 squares wide.

const TICK_EYES = { // 8 wide, 6 high
  open: [".WWWWWW.", "WWWWWWWW", "WWWWWKKW", "WWWWWKKW", "WWWWWKKW", ".WWWWWW."], // looking right, at Brigade
  happy: ["........", "..WWWW..", ".W....W.", "W......W", "........", "........"],
  hurt: [".WW.....", "...WW...", ".....WW.", ".....WW.", "...WW...", ".WW....."],
  out: ["WW....WW", ".WW..WW.", "..WWWW..", "..WWWW..", ".WW..WW.", "WW....WW"],
};
const TICK_MOUTHS = {
  open: [".K....K.", "..KKKK.."], happy: ["KKKKKKKK", ".KKKKKK."],
  hurt: ["..KKKK..", ".K....K."], out: ["........", "..KKKK.."],
};

function tick(mood = "open") {
  const { box, rows } = canvas(18, 17);
  for (const y of [4, 7, 10]) box(0, y, 18, 1, "S"); // pins
  box(3, 0, 12, 14, "K"); box(2, 1, 14, 12, "K");
  box(3, 1, 12, 12, "M"); box(3, 12, 12, 1, "D");
  box(4, 2, 2, 1, "P"); box(4, 3, 1, 1, "P");
  const stamp = (picture, x, y) => picture.forEach((row, j) =>
    [...row].forEach((colour, i) => { if (colour !== ".") box(x + i, y + j, 1, 1, colour); }));
  stamp(TICK_EYES[mood], 5, 3);
  stamp(TICK_MOUTHS[mood], 5, 10);
  for (const x of [4, 11]) { box(x, 14, 3, 1, "K"); box(x, 15, 2, 1, "K"); box(x, 16, 4, 1, "K"); }
  return rows();
}

// ---- Brigade: 37 lights, one for each stage of the pipeline. 53 squares wide.
// Two of the lights are its eyes and the other 35 are on its chest.

const BRIGADE_WIDE = 53;

/** `lit` is the stage a calculation is passing through right now, or -1 to light them all. */
function brigade(mood = "open", lit = -1) {
  const { box, rows } = canvas(BRIGADE_WIDE, 58);
  for (let y = 7; y < 50; y += 5) { box(0, y, 4, 2, "S"); box(49, y, 4, 2, "S"); } // pins
  box(4, 0, 45, 54, "K");
  box(3, 1, 47, 52, "K");
  box(4, 1, 45, 51, "B");
  box(4, 2, 1, 49, "L"); box(5, 1, 43, 1, "L");
  box(9, 54, 8, 4, "K"); box(36, 54, 8, 4, "K"); // feet
  // Brows, eyes and mouth
  for (const [x, inward] of [[10, 1], [32, -1]]) {
    box(x, 7, 11, 9, "K");
    if (mood === "out") {
      for (let n = 0; n < 7; n++) { box(x + 2 + n, 8 + n, 1, 1, "Y"); box(x + 8 - n, 8 + n, 1, 1, "Y"); }
    } else if (mood === "hurt") {
      box(x + 1, 11, 9, 2, "Y");
    } else {
      box(x + 1, 8, 9, 7, "W");
      box(x + (mood === "happy" ? 4 : 2), 10, 3, 4, "K"); // looking left, at Tick
    }
    if (mood === "open") for (let n = 0; n < 11; n++) {
      const down = Math.round((inward > 0 ? n : 10 - n) * 0.35);
      box(x + n, 4 + down, 1, 2, "K");
    }
  }
  if (mood === "hurt" || mood === "out") {
    box(18, 20, 17, 2, "K"); box(17, 21, 1, 2, "K"); box(35, 21, 1, 2, "K");
  } else {
    box(14, 18, 25, 5, "K");
    for (let n = 0; n < 6; n++) box(15 + n * 4, 19, 3, mood === "happy" ? 3 : 2, "W");
    if (mood === "open") box(15, 21, 23, 1, "M");
  }
  // Chest: 5 rows of 7 lights. The path snakes down, like the wires would.
  for (let n = 0; n < 35; n++) {
    const row = Math.floor(n / 7), col = row % 2 ? 6 - n % 7 : n % 7;
    const x = 7 + col * 6, y = 26 + row * 5;
    const on = mood !== "out" && (lit < 0 || lit === n);
    box(x, y, 4, 3, on ? "Y" : "K");
    if (on) box(x, y, 1, 1, "W");
  }
  return rows();
}

// ---- Letters, 5 squares wide and 7 high. Each pair of hex digits is one row.

const GLYPHS = {
  A: "0E11111F111111", B: "1E11111E11111E", C: "0E11101010110E", D: "1E11111111111E", E: "1F10101E10101F",
  F: "1F10101E101010", G: "0E11101711110F", H: "1111111F111111", I: "0E04040404040E", J: "0702020202120C",
  K: "11121418141211", L: "1010101010101F", M: "111B1515111111", N: "11191513111111", O: "0E11111111110E",
  P: "1E11111E101010", Q: "0E11111115120D", R: "1E11111E141211", S: "0F10100E01011E", T: "1F040404040404",
  U: "1111111111110E", V: "11111111110A04", W: "1111111515150A", X: "11110A040A1111", Y: "11110A04040404",
  Z: "1F01020408101F", 0: "0E11131519110E", 1: "040C040404040E", 2: "0E11010204081F", 3: "1F02040201110E",
  4: "02060A121F0202", 5: "1F101E0101110E", 6: "0608101E11110E", 7: "1F010204080808", 8: "0E11110E11110E",
  9: "0E11110F01020C", ".": "00000000000C0C", ",": "000000000C0408", "!": "04040404040004", "?": "0E110102040004",
  "-": "0000001F000000", "+": "0004041F040400", "×": "00110A040A1100", "÷": "0004001F000400",
  ":": "000C0C000C0C00", "'": "0C040800000000", "/": "00010204081000", "=": "00001F001F0000", " ": "00000000000000",
};

/** Text as a picture in one colour. Unknown characters become a space. */
function letters(text, colour = "K") {
  const rows = Array(7).fill("");
  for (const char of String(text).toUpperCase()) {
    const glyph = GLYPHS[char] ?? GLYPHS[" "];
    for (let y = 0; y < 7; y++) {
      const bits = parseInt(glyph.slice(2 * y, 2 * y + 2), 16).toString(2).padStart(5, "0");
      rows[y] += bits.replaceAll("0", ".").replaceAll("1", colour) + ".";
    }
  }
  return rows.map(row => row.slice(0, -1));
}

/** A picture as SVG. Neighbouring squares of one colour become one rectangle. */
/** `bold` makes every square a little larger, which suits lettering. */
function svg(rows, label = "", bold = 0) {
  let out = "";
  rows.forEach((row, y) => {
    for (const run of row.matchAll(/([A-Z])\1*/g)) {
      out += `<rect x="${run.index}" y="${y}" width="${run[0].length + bold}" height="${1 + bold}" fill="${COLOURS[run[1]]}"/>`;
    }
  });
  const name = label ? `role="img" aria-label="${label}"` : `aria-hidden="true"`;
  return `<svg viewBox="0 0 ${rows[0].length + bold} ${rows.length + bold}" shape-rendering="${bold ? "auto" : "crispEdges"}" ${name}>${out}</svg>`;
}
