#import "style.typ": *
#import "cover.typ": front, back
#show: setup
#set page(width: paper.w, height: paper.h, margin: (left: 16mm, right: 16mm, top: 14mm, bottom: 16mm), footer: foot, footer-descent: 5mm)

#front

// ------------------------------------------------------------------ About this book
#v(1fr)
#words("Damage Chip", 0.95mm, colour: magenta)
#v(1mm)
#text(size: 12pt, weight: "bold")[The unofficial guide]

First edition, December 2026.

#grid(columns: (24mm, 1fr), row-gutter: 2.6mm,
  [*Made by*], [Hitesh Pranav Reddy],
  [*Play it*], link("https://hiteshpranav267.github.io/pokemon-damage-chip/")[hiteshpranav267.github.io/pokemon-damage-chip],
  [*The code*], link("https://github.com/HiteshPranav267/pokemon-damage-chip")[github.com/HiteshPranav267/pokemon-damage-chip])

#says("tick")[Tap a line on the next page, or an underlined word, to jump there. "Stages" at the foot of every page brings you back.
  The bar beside the page number is our health. It runs out when the book does.]

#text(size: 8.4pt)[This is a fan project for learning chip design. It is not affiliated with or endorsed by Nintendo, Game Freak or
  The Pokémon Company, and those names belong to their owners. Tick, Brigade and their moves were made up for this project, and no official artwork,
  sprites, sounds or logos are used. Nothing described here has been manufactured.]
#pagebreak()

// ------------------------------------------------------------------ Contents
#place(hide(heading(level: 1, numbering: none, outlined: false, bookmarked: true)[Choose a stage])) <contents>
#words("Choose a stage", 1.15mm)
#v(4mm)
#context {
  let all = query(heading.where(level: 1)).filter(h => h.numbering != none)
  let inks = (magenta, blue, dark, ink, magenta, blue, dark, ink)
  let tile(n, h) = {
    let page = counter(page).at(h.location()).first()
    let next = if n + 1 < all.len() { all.at(n + 1).location() } else { none }
    let inside = query(selector(heading.where(level: 2)).after(h.location())).filter(s => next == none or s.location().page() < next.page())
    link(h.location(), block(width: 100%, height: 29.8mm, breakable: false, fill: lilac, clip: true, {
      place(top + left, block(width: 100%, height: 8.6mm, fill: inks.at(n), inset: (x: 2.5mm), align(horizon, stack(dir: ltr, spacing: 2.5mm,
        words(if n < 8 { str(n + 1) } else { "+" }, 0.62mm, colour: yellow), text(fill: white, weight: "bold", size: 10.5pt, h.body), 1fr,
        text(fill: white, weight: "bold", size: 10.5pt, str(page))))))
      place(top + left, dx: 2.5mm, dy: 10.8mm, block(width: 59mm, { set text(size: 8.5pt); set par(leading: 0.55em)
        inside.map(s => s.body).join([ #box(baseline: -0.6mm, square(size: 1.1mm, fill: magenta)) ]) }))
    }))
  }
  grid(columns: (1fr, 1fr), column-gutter: 4mm, row-gutter: 3mm, ..all.enumerate().map(((n, h)) => tile(n, h)))
}

// ------------------------------------------------------------------ 1
#chapter("Meet the chips", magenta, {
  place(bottom + left, dx: 22mm, dy: -3.5mm, tick(1.15mm, mood: "happy"))
  place(bottom + right, dx: 12mm, dy: 16mm, brigade(1mm))
  bubble(("Hello! I am Tick.",), 50mm, 30mm)
}, "meet")

This is a *calculator for one formula*, built as a computer chip design. You give it an attack, a defence and a few other numbers. It tells you how much
damage the hit does, exactly as a well-known 1990s video game would have worked it out.

It exists in two versions that always give the same answers. *Tick* is as small as possible and works on one bit at a time. *Brigade* is as fast
as possible and has 37 stations in a row, like people passing buckets.

== Why build this?

The formula is short enough to do on paper, so there is room to look at everything else: how a calculation becomes wires, what makes a circuit
quick, and what the tools do between code and a finished layout. It also has a catch. The game had no fractions, so every division drops a
remainder, and *the order of the steps changes the answer*. A chip that is "nearly right" is wrong.

== What is in the box

#data((29mm, 1fr),
  [Part], [What it is],
  [A model in Rust], [The formula in software. Everything else is compared with it],
  [Two chip designs], [Tick and Brigade, written in SystemVerilog],
  [Two layouts], [The finished drawings, made with open-source tools for SKY130, a 130~nm process],
  [A web page], [A small battle where you can take any hit apart. No installation])

== Two chips, one question

#grid(columns: (60mm, 1fr), column-gutter: 6mm, align: horizon,
  {
    let u = 58mm / 471.3
    grid(columns: 1, row-gutter: 2mm,
      box({ image("../../reports/fast/layout.png", width: 58mm, alt: "Layout of Brigade")
        place(bottom + left, dx: 3mm, dy: -3mm, box(stroke: 0.8mm + yellow, image("../../reports/small/layout.png", width: 159.37 * u, alt: "Layout of Tick"))) }),
      text(size: 8.3pt)[The real layouts at one scale: Tick, in the yellow frame, on top of Brigade.])
  },
  [
    #data((1fr, auto, auto), [], [Tick], [Brigade],
      [Width of the layout], [159 µm], [471 µm],
      [Building blocks], [1,526], [16,538],
      [Clock], [100 MHz], [100 MHz],
      [Time for one hit], [1.24 µs], [0.39 µs],
      [Hits per second], [0.8 million], [100 million])
    Which one is better? It depends on how many hits are waiting. #go(<two>)[Stage 4] works it out.
  ])

== Where to start

#data((1fr, 58mm), [If you want to], [Go to],
  [Play first and read later], [#go(<play>)[Stage 3], with the page open],
  [Understand one hit completely], [#go(<hit>)[Stage 2], with a pencil],
  [See how a formula turns into hardware], [#go(<two>)[Stage 4]],
  [Read the Rust, coming from C++], [#go(<rust>)[Stage 5]],
  [Know how far to trust the results], [#go(<sure>)[Stage 7]],
  [Have everything on one page], [#go(<quick>)[Quick guide]])

// ------------------------------------------------------------------ 2
#chapter("How a hit works", blue, {
  for (n, (x, y, s)) in ((112mm, 7mm, "211200"), (128mm, 17mm, "÷ 100"), (112mm, 28mm, "2112"), (135mm, 35mm, "42"), (112mm, 40mm, "122")).enumerate() {
    place(top + left, dx: x, dy: y, words(s, (0.75mm, 0.5mm, 0.62mm, 0.9mm, 0.5mm).at(n), colour: if calc.odd(n) { yellow } else { rgb("#8f9bff") }))
  }
  place(bottom + left, dx: 20mm, dy: -3.5mm, tick(1.1mm))
  bubble(("Who dropped", "all these crumbs?"), 46mm, 29mm)
}, "hit")

One hit needs nine inputs: the attacker's level, the move's power, the attack and defence stats, two yes-or-no bonuses, two type effects, and a random number.

== The formula in five moves

+ *Level.* Take two fifths of the level and add 2. A critical hit counts the level twice here.
+ *Strength.* Multiply by the move's power and the attack, then divide by the defence.
+ *Size.* Divide by 50, cut the result to 997 if it is larger, and add 2.
+ *Bonuses.* Add half if the move is the attacker's own kind. Then multiply by the effect on the target, twice: ×0, ×0.5, ×1 or ×2 each time.
+ *Luck.* Multiply by a random number from 217 to 255 and divide by 255.

After *every* division the remainder is thrown away. 17 ÷ 5 is 3, never 3.4.

#pagebreak()
== One hit, worked by hand

Level 50, power 80, attack 120, defence 100. The move is the attacker's own kind, it is strong against the target (×2, then ×1), and the random number is 236.

#data((1fr, auto, auto, auto), [Step], [Working], [Kept], [Dropped],
  [Two fifths of the level], [2 × 50 ÷ 5], [20], [0],
  [Add 2], [20 + 2], [22], [],
  [Times power], [22 × 80], [1,760], [],
  [Times attack], [1,760 × 120], [211,200], [],
  [Divide by defence], [211,200 ÷ 100], [2,112], [0 of 100],
  [Divide by 50], [2,112 ÷ 50], [42], [#crumbs(12, 50) 12 of 50],
  [Limit to 997, add 2], [42 + 2], [44], [],
  [Own kind: add half], [44 + 22], [66], [0 of 2],
  [First effect, ×2], [66 × 20 ÷ 10], [132], [0 of 10],
  [Second effect, ×1], [132 × 10 ÷ 10], [132], [0 of 10],
  [Luck], [132 × 236 ÷ 255], [*122*], [#crumbs(42, 255) 42 of 255])

*The hit does 122 damage.* With every fraction kept it would be 122.83. The two crumbs in the last column are all that was lost.

#says("tick")[Try it: open the page, choose *Workbench*, and load "The worked example". You get the same eleven numbers, plus the two stats on their way in.]

#pagebreak()
== Three surprises

*Order matters.* Take 3 damage. Doubled and then halved it is 6, then 3 again. Halved first, it is 1, because the half is dropped, and doubling gives 2.
Same two effects, different answer.

*One more attack can add three damage.* Each stat gets 8 wires, which count up to 255. If either stat is larger, *both* are divided by 4. With
defence 103, attack 255 does 89 damage. Attack 256 does 92, because defence became 25 and lost its remainder of 3 (level 50, power 80, no bonuses, best luck).

*The game can freeze.* Attack 300 and defence 3: both are divided by 4, defence becomes 0, and the original game divides by it and hangs.

#says("brigade")[A chip must never hang, so we use 1 when the defence comes out as 0. It is the only place where we differ from the game on purpose.]

== Where the formula came from

It was read from pret/pokered, a community project that turned the original game back into readable code. The exact version and routine
names are in the project's notes. No code was copied from it. The model was then compared once with an independent calculator, `@smogon/calc` 0.12.0, on
60,000 random hits, and every answer matched.

// ------------------------------------------------------------------ 3
#chapter("Play with the page", yellow, {
  place(bottom + left, dx: 20mm, dy: -3.5mm, tick(1.2mm, mood: "happy"))
  place(bottom + right, dx: -16mm, dy: -3.5mm, brigade(0.4mm, mood: "hurt"))
  bubble(("Go on.", "Press something."), 50mm, 29mm)
}, "play")

Open #link("https://hiteshpranav267.github.io/pokemon-damage-chip/")[hiteshpranav267.github.io/pokemon-damage-chip]. It works on a phone too, and
there is nothing to install. Every damage number comes from the Rust model, which runs inside the page.

== What the six tabs are for

#data((28mm, 1fr), [Tab], [Go there to],
  [Battle], [Fight, and take any hit apart],
  [Workbench], [Change any input and see what happens],
  [Inside the chip], [Follow Tick through one hit, clock by clock],
  [Race], [See when the large chip is worth it],
  [Layouts], [Look at the real drawings and their numbers],
  [Checks], [Read what was tested and what is still wrong])

Six *missions* at the top of the page lead you through the best parts. The page notices when you have done one. Press *Skip* or *Hide* if you
would rather explore.

#says("tick")[A word with a dotted line under it can be tapped. You get a short explanation, and Esc or another tap closes it.]

#pagebreak()
== Battle

#shot("battle", 92mm, beside: true,
  [*The mission.* "Show me where" takes you to the right spot],
  [*Health.* It falls by exactly the damage],
  [*The damage.* Tap it to see how it was worked out],
  [*Why?* opens the same explanation],
  [*A move.* The range is worst to best luck. Some moves run out],
  [*Swap sides* or start again])

#says("tick")[I have the lower level, attack and defence. But Brigade hates heat, so *Hot Solder* does double damage. Start with that.]

#pagebreak()
== Take a hit apart

#shot("xray", 68mm, beside: true,
  [*How far you are.* One block for each step],
  [*What is kept* after this step],
  [*What is dropped.* The fuller the bar, the closer it was to one more],
  [*Next* leads to the end, where you see what the rounding changed])

This is the 29 from the battle: 16 after "add 2", doubled to 32, and a luck roll of 236 leaves 29.

== Workbench

#shot("bench", 86mm, beside: true,
  [*Five inputs.* Slide, or type a number],
  [*Bonuses* open here: own kind, critical, effects],
  [*Examples*, including the freeze],
  [*The damage*, right away],
  [*Three views*: every step, a chart, or all 39 luck rolls],
  [*Show the wires* as ones and zeros],
  [*Dropped* remainders. A yellow number just changed])

#pagebreak()
== The chart

#shot("chart", 62mm, beside: true,
  [*Choose* which input runs along the bottom],
  [*Close up* shows 100 values, so single steps are visible],
  [*You are here.* Drag along the line],
  [*One down, one up.* The sentence next to it says how much changed])

The picture shows the second surprise from #go(<hit>)[Stage 2]. Attack climbs a small staircase, and at 256 there is one tall step.

== Inside the chip

#shot("chip", 86mm, beside: true,
  [*Seven jobs.* Tap one to jump to it],
  [*What happens now*, in one or two sentences],
  [*Guess the next bit.* You are the divider],
  [*Play* runs four cycles a second],
  [*Register x.* The underlined bits on the right are the answer, growing])

#pagebreak()
== Race

#shot("race", 86mm, beside: true,
  [*How many* calculations are waiting],
  [*Go.* The race is slowed down, but fair],
  [*Answers so far*],
  [*The result.* Try 1, 10 and 1000])

== Layouts

#shot("layouts", 86mm, beside: true,
  [*Tick's layout.* Drag it over Brigade, or use the arrow keys],
  [*Look closer.* Then drag the picture around],
  [*The main numbers.* All 21 are under "Every number"])


// ------------------------------------------------------------------ 4
#chapter("Inside both chips", ink, {
  place(top + left, dx: 16mm, dy: 29mm, {
    let bits = "0101011010100101010101101010"
    stack(dir: ltr, spacing: 0.9mm, ..bits.clusters().map(b => words(b, 0.52mm, colour: if b == "1" { yellow } else { rgb("#5d58a0") })))
  })
  place(bottom + right, dx: -8mm, dy: -3.5mm, brigade(0.42mm, mood: "one"))
  place(bottom + left, dx: 22mm, dy: -3.5mm, tick(0.78mm))
}, "two")

A chip has no numbers, only wires that are 0 or 1. So the first question is how many wires each step needs, and the second is how much work to do per clock cycle.

== Counting the wires

Find the largest value a step can ever have, then count its binary digits. One set of inputs gives the largest value nearly everywhere: level 100, critical,
power 255, attack 255, defence 1.

#data((1fr, auto, auto, 6mm, 1fr, auto, auto),
  [Value], [Largest], [Wires], [], [Value], [Largest], [Wires],
  [Stats, scaled], [255], [8], [], [Limited], [997], [10],
  [Level term], [82], [7], [], [Plus 2], [999], [10],
  [Times power], [20,910], [15], [], [Own kind], [1,498], [11],
  [Times attack], [5,332,050], [23], [], [Both effects], [5,992], [13],
  [Divided by 50], [106,641], [17], [], [Damage], [5,992], [13], size: 8.4pt)

Why attack 255 and not 999? Because 999 is divided by 4 first, and becomes 249.

== Tick: one bit at a time

Tick has one multiplier and one divider. Seven jobs take turns on them. Its divider does long division, as at school, but in binary each digit is only 0~or~1.
The only question is: *does it fit?* Here is 13 ÷ 5, or 1101 ÷ 101:

#data((auto, auto, 1fr, auto), [Bring down], [Remainder becomes], [Does 5 fit?], [Answer so far],
  [1], [1], [No], [0],
  [1], [11, which is 3], [No], [00],
  [0], [110, which is 6], [Yes, 1 is left], [001],
  [1], [11, which is 3], [No], [0010])

The answer is 10 in binary, which is 2, with a remainder of 3. Each row takes one clock cycle. For a full hit that adds up to:

#data((1fr, auto), [Work], [Cycles],
  [4 divisions, 23 bits each], [92],
  [3 multiplications, 8 bits each], [24],
  [Loading the next job, 6 times], [6],
  [Add 2, own-kind bonus and both effects, all at once], [1],
  [Handing over the answer], [1],
  [*Total*], [*124*])

== Brigade: 37 stations

Brigade is an assembly line. The first hit still has to pass every station, so it takes 39 cycles. But the next hit is right behind it, and after that one
finished answer comes out *every* cycle.

The line cannot stop. If nobody takes the answers, they go into a waiting room with 40 places, and a counter closes the front door before it is full.
The first design did stop the line, with one "stop" wire to about 1,600 registers. That wire was too slow for the clock.

== Dividing without a divider

A divider is large. When the number to divide by never changes, there is a cheaper way:

#data((auto, 1fr, auto), [Divide by], [Trick], [Needs],
  [2], [Drop the last bit], [Wires],
  [5], [Multiply by 205, drop 10 bits, because 205 ÷ 1024 is just above one fifth], [A small multiplier],
  [50], [Halve, multiply by 5243, drop 17 bits], [Two multipliers],
  [255], [Add shifted copies of the number], [Two adders],
  [Defence], [None: it is different every time], [A real divider])

Each trick only works up to some limit, so every input that can occur was tried. That was worth it: a shorter version of the 255 trick gave 253 wrong answers.

== So which one?

#data((1fr, auto, auto, auto), [], [Tick], [Brigade], [Brigade is],
  [Cell area], [12,167 µm²], [136,432 µm²], [11.2 times larger],
  [One hit], [124 cycles], [39 cycles], [3.2 times quicker],
  [Hits per second], [0.8 million], [100 million], [125 times more],
  [Hits per second per µm²], [66], [733], [11.1 times better])

*For a game, Tick.* A battle needs a few answers per turn, and nobody will notice the 0.85 µs that Brigade saves. *For a program that tries millions
of possible moves, Brigade*, because there is always a next hit waiting.

// ------------------------------------------------------------------ 5
#chapter("Why Rust", magenta, {
  let rusty = (M: "#b5501f", D: "#7d3411", P: "#e89a63")
  place(bottom + left, dx: 22mm, dy: -3.5mm, tick(1.2mm, recolour: rusty))
  place(bottom + right, dx: -10mm, dy: -3.5mm, brigade(0.72mm))
  place(top + left, dx: 60mm, dy: 28mm, box(fill: white, stroke: 0.7mm + ink, inset: 2.2mm, stack(spacing: 1.6mm, words("You look a bit", 0.38mm), words("rusty today.", 0.38mm))))
}, "rust")

Many student chip projects have a software model that is run once and forgotten. Here the Rust model is *the reference for everything*, and the same
source code does four jobs.

#block(above: 4mm, below: 4mm, {
  let part(title, body, colour) = block(width: 100%, height: 25mm, fill: colour, inset: 2.6mm, { set text(fill: white, size: 8.6pt); text(weight: "bold", size: 10pt, title); linebreak(); body })
  block(width: 100%, fill: yellow, inset: 2.6mm, below: 1.6mm, align(center, text(weight: "bold", size: 10.5pt)[One Rust model: model/src/lib.rs]))
  grid(columns: (1fr,) * 4, column-gutter: 1.6mm,
    part([1 #h(1mm) Tests], [25 tests, some over every possible value], blue),
    part([2 #h(1mm) Hardware], [Writes the test cases for the chips], blue),
    part([3 #h(1mm) Clock steps], [Copies Tick's registers, one cycle at a time], blue),
    part([4 #h(1mm) The page], [Runs in your browser as WebAssembly], blue))
})

So the number you see in the battle, the number the tests check and the number the hardware must match come from the same lines of code.

== The compiler asks "what about the other case?"

#code("model/src/lib.rs", "pub enum Outcome {", "NoDamage,")
#code("model/src/lib.rs", "t.outcome = match t.after_random.quotient {", "};")

An `enum` in Rust can carry data: a `Hit` has a number inside it, a `Miss` does not. In C++ this would be a `std::variant`. The `match`
must cover every possible value. Take away the last arm and the program does not compile. In C++ a forgotten `case` in a `switch` is at best a warning.

Inputs work the same way. `calculate` returns a `Result`: either the answer or an error. You cannot get at the answer without saying what happens
to the error, so a level of 101 can never slip through unnoticed.

== A clock edge is a function

This is the heart of Tick, in Rust and in hardware. First the Rust:

#code("model/src/machine.rs", "pub fn clock(self, i: &Inputs)", "self.count_down(&mut n);")

- *Line 1.* `self` is the old state of all registers. The function returns the new state. The old one is not changed.
- *Line 2.* `n`, the new state, starts as a copy, so a register that is not mentioned keeps its value.
- *Line 6.* Bring down a bit and ask whether the divisor fits.
- *Line 7.* If it fits, subtract. Otherwise keep the number.
- *Line 8.* Move `x` one place left and put the new answer bit on the right.

#block(sticky: true)[Now the same step in SystemVerilog:]

#code("rtl/damage_small.sv", "DIV: begin", "if (count != 5'd0) count")

`<=` in SystemVerilog also means "work out everything from the old values, then change all registers at once". Rust has no such operator, but a function from old state to new
state behaves the same. In C++ it is easy to update a member by accident and then read the new value one line later.

The two were compared on *all registers, on every clock cycle, for 248,000 cycles*, with no difference. That is why the clock-by-clock view on the page can be trusted.

== Bit widths live next to the formula

#code("model/src/widths.rs", "Signal { name: \"times power\"", "Signal { name: \"after the cap\"")

Each line has a name, the number of wires, and a small function that reads that value from a finished calculation. `|t| t.times_power` is a closure. C++ would write
`[](const Trace& t) { return t.times_power; }`.

One test checks that every width is *exactly* enough for the largest value. Another tries every level, critical, power and one-byte attack to see whether anything is larger. That is 13
million calculations, and it took about half a second on my laptop.

#says("brigade")[Rust has no 23-bit number. The model uses 32 bits and cuts the extra ones off by hand, and a test checks that no register outgrows its size.
  The width table also does not write the SystemVerilog for you. A person did that.]

== Test cases for the hardware

#code("model/src/bin/vectors.rs", "let packed = fields.iter()", "format!(\"{packed:013x}")

`fields` is a list of values and their widths. `fold` glues them together from the top bit down, as `{a, b, c}` does in SystemVerilog. The last line prints
the packed inputs and the right answer in hexadecimal. The hardware testbench reads such a file and compares.

== The same code in the browser

#code("model/src/wasm.rs", "/// How many answers have come out", "if cycle < first")

`extern "C"` and `no_mangle` keep the plain name, so JavaScript can call the function. The compiled model is 27,770 bytes, stored as text inside a script file. That is why
the page still works when you open it by double-clicking.

== What Rust does not do

It does not prove the formula right, and it does not know whether the chip is right. A wrong rule written in Rust compiles happily. It removes some kinds of mistakes and makes the
large tests quick enough to run every time. The rest is testing, and #go(<sure>)[Stage 7] says how much was done.

// ------------------------------------------------------------------ 6
#chapter("Run it yourself", blue, {
  place(top + left, dx: 16mm, dy: 29mm, box(fill: ink, inset: 3mm, stack(dir: ltr, spacing: 3mm, words("cargo test", 0.55mm, colour: white), rect(width: 2.7mm, height: 3.85mm, fill: yellow))))
  place(bottom + right, dx: -18mm, dy: -3.5mm, tick(1.2mm))
}, "run")

You only need this if you want to change something. The page itself needs no installation.

== The page and the model

You need #link("https://rustup.rs")[Rust] and Git. In a terminal:

#cmd[```
git clone https://github.com/HiteshPranav267/pokemon-damage-chip
cd pokemon-damage-chip/model
rustup target add wasm32-unknown-unknown
cargo test --release
cargo run --bin build_ui
```]

The fourth line runs the 25 tests. The last one writes `ui/model.js`. Then open #box[`ui/index.html`] with a double-click.

To work out one hit without the page, still in the `model` folder:

#cmd[```
cargo run --bin damage -- 50 80 120 100 0 1 20 10 236
```]

It prints `122`. The order is level, power, attack, defence, critical, own kind, first effect, second effect, luck. Effects are written times ten, so 20 means ×2.

== Checking the hardware

This needs Linux or WSL with Verilator, Yosys and Icarus Verilog. All three are in #link("https://github.com/YosysHQ/oss-cad-suite-build")[OSS CAD Suite]. From the project folder:

#data((auto, 1fr), [Type], [What it does],
  [`bash scripts/sim.sh`], [Runs both chips on the test cases from Rust, and compares Tick's registers cycle by cycle],
  [`bash scripts/break.sh`], [Plants 11 mistakes, one at a time. Every one must be caught],
  [`bash scripts/gates.sh`], [Turns both designs into logic gates and runs the tests again on those])

Run them in this order. The third one uses files made by the first.

== Making the layouts

This needs Docker. LibreLane then runs the whole chain of open-source tools. `runs` can be any folder outside the project.

#cmd[```
bash flow/run.sh small runs
bash flow/run.sh fast runs
bash flow/collect.sh runs
```]

The last line copies the reports and pictures into the project. The drawings themselves (GDS files) are large, so they are not in the repository. Only one layout runs at a
time. A step that repairs slow signals can run forever, so `run.sh` gives up after 40 minutes.

=== What happens on the way

#data((27mm, 1fr, 34mm), [Step], [What it does], [Tool],
  [Synthesis], [Turns the code into standard cells], [Yosys],
  [Floorplan], [Sets the size, the rows and the pins], [OpenROAD],
  [Placement], [Puts every cell in a row, near its neighbours], [OpenROAD],
  [Clock tree], [Brings the clock to every register at nearly the same moment], [OpenROAD],
  [Routing], [Draws the metal wires], [OpenROAD],
  [Timing], [Checks nine mixes of speed, heat and voltage], [OpenSTA],
  [DRC], [Checks the drawing against the factory's rules], [Magic, KLayout],
  [LVS], [Reads the circuit back from the drawing and compares], [Magic, Netgen])

// ------------------------------------------------------------------ 7
#chapter("How sure is it?", yellow, {
  place(bottom + right, dx: -16mm, dy: -3.5mm, brigade(0.5mm))
  place(bottom + left, dx: 22mm, dy: -3.5mm, tick(1.2mm, mood: "hurt"))
  bubble(("Proved?",), 98mm, 29mm)
  bubble(("Um. Tested.", "A lot."), 50mm, 29mm, colour: dark)
}, "sure")

*Nothing in this project is proved.* A proof would cover every possible input. There are about 64 trillion combinations, too many to try, so here is exactly what was tried.

== Every case

These were tested completely, in Rust:

- All 998,001 pairs of attack and defence, at one level and one power.
- Every base damage from 2 to 999, with every bonus, every pair of effects and every luck roll.
- Every input that can reach the tricks for dividing by 5, 50 and 255.

== Chosen and random cases

#data((1fr, auto, auto), [What was compared with the Rust model], [Tick], [Brigade],
  [Chosen corner cases, where something changes], [138,240], [138,240],
  [Random hits, with random pauses], [300,000], [3,000,000],
  [The same tests on plain logic gates: corner cases], [138,240], [138,240],
  [The same on plain logic gates: random], [20,000], [20,000],
  [On the finished netlist after layout: corner cases], [4,065], [23,040],
  [On the finished netlist after layout: random], [4,000], [20,000],
  [*Wrong answers*], [*0*], [*0*])

The netlist tests do not include the real delays of the cells. Timing was checked separately.

== Testing the tests

A test that always says "pass" is useless. So 11 mistakes were planted, one at a time, and all 11 were caught. One of them is a warning: 20,000
random hits *missed* it, and only a corner case chosen by hand found it.

== The finished layouts

#data((1fr, auto, auto), [At a 100 MHz clock, worst of nine conditions], [Tick], [Brigade],
  [Time to spare before the clock edge (setup slack)], [0.758 ns], [0.113 ns],
  [Time to spare after it (hold slack)], [0.106 ns], [0.099 ns],
  [Setup and hold violations], [0], [0],
  [Factory rule errors, in two programs], [0], [0],
  [Differences between drawing and circuit], [0], [0],
  [Antenna violations], [0], [0],
  [*Slew:* signals that rise too slowly], [*3*], [*15*],
  [*Fanout:* cells that feed more than 10 others], [*1*], [*125*],
  [*Capacitance:* overloaded cells], [*0*], [*1*],
  [Estimated power], [1.7 mW], [42.4 mW])

#says("brigade")[The three lines in bold are *not fixed*. The slow signals appear only in the slow conditions. The worst takes 1.14 ns: over the flow's limit of 0.75, under the cell library's 1.5.
  All but one of the fanout cases are clock buffers. We did not raise the limits to make the list empty.]

#pagebreak()
== What it does not do

- It does not know which kind of move beats which, or how often a hit is critical. Those are inputs.
- Shields that double defence, moves that halve it, and other special moves are left out.
- The layouts are blocks without the pads that would connect them to the outside. Nothing has been manufactured.
- Power is the tool's estimate with default activity, not a measurement.
- Voltage drop in the power wires was not properly checked.

== Three things that went wrong

*57 cells.* All simulations passed, but Yosys read one line of the code differently from Verilator and removed almost all of Brigade. The factory checks would not have
noticed, because they never ask whether the circuit is the right one. Since then the tests also run on the gates.

*1.56 ns too late.* The first layout of Tick missed its clock. The timing report showed the path: limit, add, bonus, effects and a comparison, all in one cycle. Giving the limit
a cycle of its own was part of the repair. The other part was to stop the tool from using delay cells as ordinary buffers. Slowing the clock would have hidden both.

*Correct inputs, too early.* Brigade once had 17 hold violations, and none of them were in the pipeline. They were all at the input pins, where a new value arrived before the clock did.

// ------------------------------------------------------------------ 8
#chapter("When it goes wrong", ink, {
  place(bottom + left, dx: 22mm, dy: -3.5mm, tick(1.2mm, mood: "out"))
  place(bottom + right, dx: -10mm, dy: -3.5mm, brigade(0.37mm, mood: "out"))
  bubble(("Have you tried", "a soft reset?"), 50mm, 29mm)
}, "wrong")

== With the page

#data((50mm, 1fr), [What you see], [What to do],
  ["ui/model.js is missing"], [In the folder `model`, run `cargo run --bin build_ui`],
  [The missions are gone], [Press "Show the missions" in the yellow bar],
  [The missions start over each time], [Your browser does not save anything. The rest works],
  [The moves are grey], [Wait for the other creature, or close the open window],
  [A box turns pink], [The number is out of range. The page tells you the limits],
  [The race jumps to the end], [Your system asks for less animation])

== With the tools

#data((50mm, 1fr), [What you see], [What to do],
  [`target may not be installed`], [Run `rustup target add wasm32-unknown-unknown`],
  ["wasm file not found"], [Wrong folder. Go to `model` and try again],
  [`verilator` or `yosys` not found], [In the OSS CAD Suite folder, run `source environment`],
  [`gates.sh` cannot find `corners.txt`], [Run `sim.sh` first. It makes the test cases],
  [The layout stops after 40 minutes], [Undo your last change to the slew margin in `flow/*.yaml`],
  [Your layout is different], [Compare the code: `sha256sum -c reports/rtl.sha256`])

#pagebreak()

// ------------------------------------------------------------------ Quick guide and words
#place(hide(heading(level: 1, numbering: none)[Quick guide])) <quick>
#words("Quick guide", 1.05mm, colour: magenta)
#v(3mm)
#frame[
  *The formula*
  #set text(size: 9.2pt)
  #v(0.5mm)
  #grid(columns: (31mm, 1fr), row-gutter: 2.2mm,
    [Base], [2 × level ÷ 5 + 2, × power, × attack, ÷ defence, ÷ 50, \ at most 997, + 2],
    [Own kind], [Add half],
    [Effect, twice], [× 0, 0.5, 1 or 2],
    [Luck], [× (217 to 255) ÷ 255, skipped if the damage is 0 or 1],
    [Always], [Drop the remainder after every division],
    [Critical], [The level counts twice],
    [A stat above 255], [Divide both stats by 4. A 0 becomes 1])
]
#v(1mm)
#grid(columns: (1fr, 1fr), column-gutter: 5mm,
  data((1fr, auto), [I want to], [Tab], [Fight], [Battle], [Try my own numbers], [Workbench], [See the freeze], [Workbench, examples], [Be the divider], [Inside the chip], [See the drawings], [Layouts], size: 8.6pt),
  data((1fr, auto), [In numbers], [], [Tick, one hit], [124 cycles], [Brigade, one hit], [39 cycles], [Brigade, after that], [1 per cycle], [Clock], [100 MHz], [Process], [SKY130, 130 nm], size: 8.6pt))
#cmd[```
cd model
cargo test --release         # all tests
cargo run --bin build_ui     # build the page, then open ui/index.html
cargo run --bin damage -- 50 80 120 100 0 1 20 10 236
```]

#pagebreak()
#place(hide(heading(level: 1, numbering: none)[Words]))
#words("Words", 1.05mm, colour: magenta)
#v(3mm)
#{
  set text(size: 8.4pt)
  set par(leading: 0.5em)
  let entries = (
    ([Bit], [A 0 or a 1. One wire carries one bit.]),
    ([Byte], [8 bits. It can count from 0 to 255.]),
    ([Cell], [A small ready-made circuit, such as a gate or a flip-flop.]),
    ([Clock cycle], [The time between two ticks of the chip's clock. Here 10 ns.]),
    ([Corner case], [An input chosen because something changes there, such as 255 and 256.]),
    ([DRC], [Design rule check: can the factory make this drawing?]),
    ([FIFO], [A waiting line: first in, first out.]),
    ([Flip-flop], [A cell that remembers one bit from one clock edge to the next.]),
    ([GDS], [The file with the final drawing of a chip.]),
    ([Hold], [A value must stay a moment *after* the clock edge.]),
    ([LVS], [Layout versus schematic: is the drawing the right circuit?]),
    ([Netlist], [The list of all cells and the wires between them.]),
    ([Pipeline], [Work split into stations, so that many jobs are on the way at once.]),
    ([Register], [A group of flip-flops that holds one number.]),
    ([Remainder], [What is left over when a division does not come out even.]),
    ([RTL], [Hardware described as registers and the logic between them.]),
    ([Setup], [A value must arrive *before* the clock edge.]),
    ([SKY130], [An open 130 nm chip process from SkyWater.]),
    ([Slack], [Time to spare. Below zero means too late.]),
    ([Slew], [How long a signal takes to change from 0 to 1.]),
    ([SystemVerilog], [The language both chips are written in.]),
    ([WebAssembly], [A format that lets a browser run compiled code.]))
  grid(columns: (1fr, 1fr), column-gutter: 7mm, row-gutter: 2.1mm, ..{
    let half = calc.ceil(entries.len() / 2)
    range(half).map(n => (n, n + half)).flatten().map(k => { let (w, t) = entries.at(k); [#text(weight: "bold", fill: dark, w) \ #t] })
  })
}

#back
