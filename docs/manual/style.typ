// Look of the manual: a 1990s game guide, 165 x 175 mm. Pictures are drawn from art.json.

#let art = json("art.json")
#let ink = rgb("#1b1464")
#let blue = rgb("#2f3fd0")
#let magenta = rgb("#e4007c")
#let dark = rgb("#a80060")
#let yellow = rgb("#ffd900")
#let pale = rgb("#fff4b0")
#let lilac = rgb("#e9e8f8")
#let mid = rgb("#5d58a0")
#let paper = (w: 165mm, h: 175mm)

// ---- Pixel pictures, drawn as vector shapes, so they stay sharp at any size.
// Each colour is one path, on top of a silhouette in the most common colour. Separate squares would show
// thin lines between them in some viewers.
#let picture(rows, unit, bold: 0, alt: none, recolour: (:)) = {
  let wide = rows.first().len()
  let paths = (:)
  let count = (:)
  for (y, row) in rows.enumerate() {
    let x = 0
    while x < wide {
      let c = row.at(x)
      let run = 1
      while x + run < wide and row.at(x + run) == c { run += 1 }
      if c != "." {
        let w = str(run + bold)
        paths.insert(c, paths.at(c, default: "") + "M" + str(x) + " " + str(y) + "h" + w + "v" + str(1 + bold) + "h-" + w + "z")
        count.insert(c, count.at(c, default: 0) + run)
      }
      x += run
    }
  }
  let paint(c, d) = "<path fill='" + recolour.at(c, default: art.colours.at(c)) + "' d='" + d + "'/>"
  let most = count.pairs().sorted(key: p => -p.last()).first().first()
  let body = paint(most, paths.values().join()) + paths.pairs().filter(p => p.first() != most).map(p => paint(..p)).join()
  let w = str(wide + bold)
  let h = str(rows.len() + bold)
  image(bytes("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 " + w + " " + h + "'>" + body + "</svg>"),
    format: "svg", width: (wide + bold) * unit, alt: alt)
}
#let tick(unit, mood: "open", recolour: (:)) = picture(art.tick.at(mood), unit, alt: "Tick, the small chip", recolour: recolour)
#let brigade(unit, mood: "open", rows: none) = {
  let all = art.brigade.at(mood)
  picture(if rows == none { all } else { all.slice(..rows) }, unit, alt: "Brigade, the large chip")
}

#let words(text, unit, colour: ink) = {
  let rows = range(7).map(_ => "")
  for char in upper(text).clusters() {
    let glyph = art.glyphs.at(char, default: art.glyphs.at(" "))
    for y in range(7) { rows.at(y) += glyph.at(y).replace("0", ".").replace("1", "K") + "." }
  }
  picture(rows.map(r => r.slice(0, -1)), unit, bold: 0.3, alt: text, recolour: (K: colour.to-hex()))
}

// ---- A frame with stepped corners, one square thick
#let frame(body, unit: 0.7mm, fill: white, stroke: ink, inset: 3mm, width: 100%) = block(width: width, breakable: false, {
  layout(size => {
    let inner = block(width: size.width, inset: inset + unit, body)
    let h = measure(inner).height
    let w = size.width
    let u = unit
    let step(c, d) = polygon(fill: c,
      (d + 2 * u, d), (w - d - 2 * u, d), (w - d - 2 * u, d + u), (w - d - u, d + u), (w - d - u, d + 2 * u), (w - d, d + 2 * u),
      (w - d, h - d - 2 * u), (w - d - u, h - d - 2 * u), (w - d - u, h - d - u), (w - d - 2 * u, h - d - u), (w - d - 2 * u, h - d),
      (d + 2 * u, h - d), (d + 2 * u, h - d - u), (d + u, h - d - u), (d + u, h - d - 2 * u), (d, h - d - 2 * u),
      (d, d + 2 * u), (d + u, d + 2 * u), (d + u, d + u), (d + 2 * u, d + u))
    place(top + left, step(stroke, 0mm))
    place(top + left, step(fill, u))
    inner
  })
})

// Tick gives tips, Brigade gives warnings.
#let says(who, body) = {
  block(above: 4mm, below: 4.5mm, breakable: false, grid(columns: (15mm, 1fr), column-gutter: 2.5mm, align: (center + horizon, horizon),
    if who == "tick" { tick(0.72mm) } else { brigade(0.27mm, rows: (0, 25)) },
    frame(fill: if who == "tick" { pale } else { lilac }, text(size: 9pt, body))))
}

// ---- Numbered marks, and pictures of the page that carry them
#let mark(n) = box(width: 4.4mm, height: 4.4mm, fill: magenta, stroke: 0.6mm + white, align(center + horizon, text(font: "Trebuchet MS", fill: white, weight: "bold", size: 8pt, str(n))))
#let bullet(n) = box(baseline: 0.9mm, width: 4.1mm, height: 4.1mm, fill: magenta, align(center + horizon, text(fill: white, weight: "bold", size: 8pt, str(n))))
#let places = json("figures/places.json")
#let shot(name, width, ..legend, columns: 2, beside: false) = {
  let p = places.at(name)
  let pic = box(width: width, height: width * p.ratio, {
    image("figures/" + name + ".png", width: 100%, alt: "The page, part: " + name)
    place(top + left, rect(width: 100%, height: 100%, stroke: 0.3mm + ink))
    for (n, (x, y)) in p.marks.enumerate() {
      place(top + left, dx: x * width - 2.2mm, dy: y * width * p.ratio - 2.2mm, mark(n + 1))
    }
  })
  let items = legend.pos().enumerate().map(((n, t)) => grid(columns: (4.1mm, 1fr), column-gutter: 2mm, bullet(n + 1), text(size: 8.8pt, t)))
  assert(items.len() == p.marks.len(), message: name + ": marks and explanations do not match")
  block(breakable: false, above: 3mm, below: 3.5mm, if beside {
    grid(columns: (width, 1fr), column-gutter: 5mm, pic, stack(spacing: 2.6mm, ..items))
  } else {
    pic
    v(2.6mm, weak: true)
    grid(columns: (1fr,) * columns, column-gutter: 5mm, row-gutter: 2.4mm, ..items)
  })
}

// ---- Remainder as a little gauge, as on the page
#let crumbs(lost, of) = box(baseline: 0.3mm, width: 11mm, height: 2.6mm, stroke: 0.35mm + ink, align(left, rect(width: lost / of * 100%, height: 100%, fill: magenta)))

// ---- Real code, cut out of the repository when the book is made
#let source(file, from, to, keep-last: true) = {
  let all = read("../../" + file).replace("\r", "").split("\n")
  let a = all.position(l => l.contains(from))
  assert(a != none, message: "not found: " + from)
  let b = all.slice(a).position(l => l.contains(to)) + a
  all.slice(a, if keep-last { b + 1 } else { b })
}
#let code(file, from, to, numbers: true) = {
  let lines = source(file, from, to)
  let indent = calc.min(..lines.filter(l => l.trim() != "").map(l => l.len() - l.trim(at: start).len()))
  block(width: 100%, breakable: false, above: 3mm, below: 3mm, {
    block(fill: ink, inset: (x: 3mm, y: 1.3mm), below: 0mm, text(fill: white, size: 8pt, file))
    block(width: 100%, fill: lilac, inset: (x: 2.5mm, y: 2.2mm), {
      set text(size: 7.9pt)
      set par(leading: 0.5em, justify: false)
      grid(columns: (4mm, 1fr), column-gutter: 2mm, row-gutter: 1.35mm,
        ..lines.enumerate().map(((n, l)) => (
          if numbers { align(right, text(fill: dark, weight: "bold", font: "Consolas", str(n + 1))) },
          raw(l.slice(calc.min(indent, l.len())), lang: if file.ends-with(".sv") { "sv" } else { "rust" }))).flatten())
    })
  })
}
#let cmd(body) = block(width: 100%, breakable: false, fill: ink, inset: (x: 3mm, y: 2.4mm), above: 2.5mm, below: 3mm, {
  set text(fill: white, size: 8.4pt)
  set par(leading: 0.62em, justify: false)
  body
})

// ---- Tables: a thick rule on top, thin ones between
#let data(columns, ..cells, size: 8.8pt) = block(breakable: false, above: 3mm, below: 4mm, {
  set text(size: size)
  set par(justify: false, leading: 0.5em)
  show table.cell.where(y: 0): set text(weight: "bold")
  table(columns: columns, inset: (x: 1.5mm, y: 1.35mm), align: left + horizon,
    stroke: (x, y) => (bottom: if y == 0 { 0.5mm + ink } else { 0.15mm + ink.lighten(60%) }), ..cells)
})

// ---- Foot of the page: health runs out as the book goes on
#let foot = context {
  let n = counter(page).get().first()
  let total = counter(page).final().first()
  let left = 1 - (n - 1) / (total - 1)
  let gauge = box(width: 34mm, height: 3.4mm, stroke: 0.6mm + ink, fill: white, inset: 0mm, align(std.left, rect(width: left * 100%, height: 100%, fill: if left > 0.25 { magenta } else { yellow })))
  let number = words(str(n), 0.42mm)
  let home = link(<contents>, text(size: 8pt, fill: mid)[Stages])
  let row = (gauge, number, 1fr, home)
  if calc.odd(n) { row = row.rev() }
  stack(dir: ltr, spacing: 2.5mm, ..row)
}

// ---- First page of a chapter: a scene across the top of the page
#let chapter(title, colour, scene, label-name) = {
  pagebreak(weak: true)
  place(top + left, dx: -16mm, dy: -14mm, context {
    let n = counter(heading).get().first() + 1
    box(width: paper.w, height: 55mm, fill: colour, clip: true, {
      let c = if colour == yellow { ink } else { white }
      place(top + left, dx: 16mm, dy: 9mm, words("Stage " + str(n), 0.62mm, colour: if colour == yellow { dark } else { yellow }))
      place(top + left, dx: 16mm, dy: 15.5mm, words(title, 1.12mm, colour: c))
      place(bottom + left, rect(width: 100%, height: 6mm, fill: if colour == ink { blue } else { ink }))
      scene
    })
  })
  v(46mm)
  [#hide(place(heading(level: 1, title)))#label(label-name)]
}
#let bubble(body, x, y, unit: 0.4mm, colour: ink) = place(top + left, dx: x, dy: y,
  box(fill: white, stroke: 0.7mm + ink, inset: 2.2mm, stack(spacing: 1.6mm, ..body.map(l => words(l, unit, colour: colour)))))

#let setup(doc) = {
  set document(title: "Damage Chip: the unofficial guide", author: "Hitesh Pranav Reddy", keywords: ("RTL", "SKY130", "Rust", "SystemVerilog"))
  set text(font: "Trebuchet MS", size: 9.4pt, fill: ink, lang: "en", region: "GB")
  set par(leading: 0.62em, spacing: 0.92em, justify: false)
  set heading(numbering: "1.1")
  show heading.where(level: 2): it => block(above: 5mm, below: 2.5mm, sticky: true, text(size: 13pt, weight: "bold", fill: dark, it.body))
  show heading.where(level: 3): it => block(above: 4mm, below: 2mm, sticky: true, text(size: 10.5pt, weight: "bold", it.body))
  show raw: set text(font: "Consolas", size: 1.06em)
  set raw(theme: none)
  set list(marker: box(baseline: -0.55mm, square(size: 1.5mm, fill: magenta)), spacing: 0.75em, indent: 0mm, body-indent: 2mm)
  set enum(numbering: n => text(fill: dark, weight: "bold", str(n)), spacing: 0.75em, body-indent: 2mm)
  show link: it => if type(it.dest) == str { text(fill: dark, underline(it)) } else { it }
  doc
}
#let go(target, body) = link(target, text(fill: dark, underline(body)))
