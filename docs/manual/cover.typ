#import "style.typ": *

// Both creatures are drawn at one scale. Tick is 18 squares wide and Brigade 53, which is
// the ratio of the two real layouts: 159 and 471 micrometres.
#let halftone(from, rows, colour) = {
  for r in range(rows) {
    let size = 2.2mm - r * 0.24mm
    for c in range(34) {
      place(top + left, dx: (c * 5 + calc.rem(r, 2) * 2.5) * 1mm, dy: from - r * 4.2mm, square(size: size, fill: colour))
    }
  }
}

#let front = page(margin: 0mm, footer: none, fill: yellow, {
  halftone(140mm, 9, white)
  place(bottom + left, rect(width: 100%, height: 35mm, fill: magenta))
  place(bottom + left, dy: -33mm, stack(dir: ltr, ..range(42).map(n => square(size: 2mm, fill: if calc.odd(n) { ink } else { magenta })), ..range(42).map(n => square(size: 2mm, fill: if calc.odd(n) { ink } else { magenta }))))
  place(top + left, dx: 13mm, dy: 12mm, words("Damage", 2.05mm))
  place(top + left, dx: 13mm, dy: 30mm, words("Chip", 2.05mm, colour: magenta))
  place(top + left, dx: 64mm, dy: 31mm, text(size: 12pt, weight: "bold")[The unofficial guide to a battle\ formula that became a chip layout])
  let u = 1.42mm
  place(bottom + right, dx: -7mm, dy: -30.5mm, brigade(u))
  place(bottom + left, dx: 17mm, dy: -30.5mm, tick(u))
  // What they have to say
  place(top + left, dx: 12mm, dy: 55mm, box(fill: white, stroke: 0.9mm + ink, inset: 2.6mm, stack(spacing: 1.9mm,
    words("We have 37 stages", 0.4mm), words("and 16538 cells.", 0.4mm), words("And you?", 0.4mm))))
  place(top + left, dx: 12mm, dy: 92mm, box(fill: white, stroke: 0.9mm + ink, inset: 2.6mm, stack(spacing: 1.9mm,
    words("One bit.", 0.4mm, colour: magenta), words("Please hold.", 0.4mm, colour: magenta))))
  place(bottom + left, dx: 13mm, dy: -15mm, text(size: 13pt, weight: "bold", fill: white)[Hitesh Pranav Reddy])
  place(bottom + left, dx: 13mm, dy: -8.5mm, text(size: 8pt, fill: white)[Tick and Brigade are drawn to scale: the layouts are 159 and 471 µm wide.])
})

#let back = page(margin: 0mm, footer: none, fill: ink, {
  place(bottom + left, rect(width: 100%, height: 20mm, fill: magenta))
  let line(y, who, what, colour, x) = place(top + left, dx: x, dy: y, box(fill: white, stroke: 0.9mm + yellow, inset: 2.6mm, words(what, 0.42mm, colour: colour)))
  place(top + left, dx: 14mm, dy: 13mm, words("124 clock cycles later", 0.62mm, colour: yellow))
  line(27mm, "tick", "Done! It is 122.", magenta, 14mm)
  line(41mm, "brigade", "We have 86 answers already.", ink, 76mm)
  line(55mm, "tick", "How many did they ask for?", magenta, 14mm)
  line(69mm, "brigade", "...One.", ink, 126.5mm)
  let u = 1mm
  place(bottom + right, dx: -13mm, dy: -16mm, brigade(u, mood: "one"))
  place(bottom + left, dx: 16mm, dy: -16mm, tick(u, mood: "happy"))
  place(top + left, dx: 14mm, dy: 87mm, box(width: 74mm, text(fill: white, size: 9.4pt)[
    One formula from a 1990s video game, built twice as a chip: once as small as possible, once as fast as possible.
    This book shows how a hit is worked out, how to play with it in your browser, what the hardware does on every clock cycle,
    and how far the results can be trusted.]))
  place(bottom + left, dx: 14mm, dy: -5mm, text(fill: white, size: 7.6pt)[Unofficial fan project. Not affiliated with or endorsed by Nintendo, Game Freak or The Pokémon Company.])
})
