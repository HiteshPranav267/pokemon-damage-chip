# pokemon-damage-chip

[![A battle between two chips. The small one has just done 29 damage to the large one](docs/screenshot.png)](https://hiteshpranav267.github.io/pokemon-damage-chip/)

The Gen 1 Pokémon damage formula as a digital block, taken from a Rust model to a finished chip layout
(GDS) with open-source tools, in a small and a fast version.

Unofficial fan project for learning. Not affiliated with or endorsed by Nintendo, Game Freak or
The Pokémon Company. It contains no official artwork, sprites or logos.

## How to use it

**Live page: [hiteshpranav267.github.io/pokemon-damage-chip](https://hiteshpranav267.github.io/pokemon-damage-chip/)**. Nothing to install, and it works on a phone.

1. Pick a move for Tick (the small chip), who fights Brigade (the fast one).
2. **Tap the damage number** to see how it was worked out, step by step.
3. Open **Workbench** and change any input. The answer and every rounding step follow at once.
4. Open **Race** to find out when the fast chip is worth its size.

Six short missions lead you around, and you can skip them.

**[Read the manual](docs/Damage_Chip_Manual.pdf)** (PDF, 29 pages) for the whole story.

<a href="docs/Damage_Chip_Manual.pdf"><img src="docs/manual/cover.png" width="260" alt="Cover of the manual: a tiny one-eyed chip looks up at a huge scowling one"></a>

| Tab | What you can do |
|---|---|
| Battle | Fight, and take any hit apart |
| Workbench | Change any input. See every rounding step, a chart, or all 39 luck rolls |
| Inside the chip | Follow the small chip clock by clock, and be its divider |
| Race | Find out when the fast chip is worth its size |
| Layouts | Drag one real layout over the other, zoom in, read the reports |
| Checks | What was tested, and what is still wrong |

All damage numbers come from the Rust model, compiled to WebAssembly. Nothing is sent anywhere, and it works
with a keyboard, by touch and offline. The browser runs the model, not the hardware.

![The two finished layouts at the same scale: the small version next to the much larger fast one](docs/layouts.png)

## Run it yourself
The page needs only Rust. In the `model` folder:

    rustup target add wasm32-unknown-unknown
    cargo run --bin build_ui

Then double-click `ui/index.html`.

The hardware needs Linux or WSL, with Verilator, Yosys and Icarus Verilog (all three are in OSS CAD Suite):

    bash scripts/sim.sh      # both versions against the Rust model
    bash scripts/break.sh    # plants 11 mistakes and expects each one to be caught
    bash scripts/gates.sh    # the same testbench on the synthesised gates

The layouts need Docker. The large files (GDS, netlists) are not in this repo; these commands make them
again. `runs` can be any folder outside the repo.

    bash flow/run.sh small runs
    bash flow/run.sh fast runs
    bash flow/collect.sh runs         # copies the reports and pictures into the repo
    bash flow/gate_sim.sh runs <PDK verilog folder> build/sim

## Small against fast

| | Small | Fast |
|---|---|---|
| How it works | One bit of one operation per cycle | 37-stage pipeline and a FIFO |
| Clock | 10 ns (100 MHz) | 10 ns (100 MHz) |
| Cycles to one answer | 124 | 39 |
| Answers | One every 125 cycles | One every cycle |
| Cell area (µm²) | 12167 | 136432 |
| Cells | 1526 | 16538 |
| Chip area with margin (µm²) | 27107 | 227176 |
| Final core utilisation | 0.559 | 0.645 |
| Wire length (µm) | 32334 | 270001 |
| Setup slack, worst corner (ns) | 0.758 | 0.113 |
| Hold slack, worst corner (ns) | 0.106 | 0.099 |
| Setup violations | 0 | 0 |
| Hold violations | 0 | 0 |
| Max slew violations | 3 | 15 |
| Max capacitance violations | 0 | 1 |
| Max fanout violations | 1 | 125 |
| DRC errors, Magic | 0 | 0 |
| DRC errors, KLayout | 0 | 0 |
| LVS errors | 0 | 0 |
| Antenna violating nets | 0 | 0 |
| Estimated power (W) | 0.0017 | 0.0424 |

Numbers from LibreLane 3.0.19 on SKY130 HD, same settings for both. The slew, capacitance and fanout violations are
explained under known limits. All reports are in [reports/](reports/).

**Which one?** The small one, for a game: a battle needs a few answers per turn, and 1.24 µs is plenty. The fast
one does 125 times the work in 11 times the area, so it wins when there is always a next calculation waiting.

## What is proved, and what is only tested

| Kind | What |
|---|---|
| Proved | Nothing |
| Exhaustively tested, in Rust | All 998,001 stat pairs at one level and power. Every base value (2 to 999) with every bonus, effect pair and random value. Every reachable input of the shortcuts that replace dividers |
| Randomly tested, in Rust | 60,000 inputs against `@smogon/calc` 0.12.0, no differences. One-time check, not part of `cargo test` |
| Corner cases, RTL and gates | 138,240 combinations of the values where something changes, with random stalls |
| Randomly tested, RTL | 300,000 inputs for the small version, 3,000,000 for the fast one. Seeds are in [docs/notes.md](docs/notes.md) |
| Routed netlist, SKY130 cells | 4,065 corner and 4,000 random cases for the small version, 23,040 and 20,000 for the fast one. Zero errors, cell delays not modelled |

The formula was read from the [pret/pokered](https://github.com/pret/pokered) disassembly. The commit, the
routines and the corrections are in the notes.

## What I learned
- **Rounding is part of the specification.** x2 then x0.5 is not the same as x0.5 then x2.
- **Look at each divisor before building a divider.** Of all the divisions in the formula, only the one by
  defence needs real division.
- **Passing simulation is not enough.** Yosys read one line differently from Verilator and shrank the
  fast version to 57 cells. DRC and LVS would not have noticed.
- **Read the timing report before touching the clock.** Both versions first missed 100 MHz in the slow
  corner. The report showed which path to split, and that delay cells were being used as buffers.

The full story, stage by stage, is in [docs/notes.md](docs/notes.md).

## Known limits
- **One difference from the game:** when scaled defence is 0 the original game divides by zero and hangs.
  This model and both chips use 1.
- The type table and the critical hit chance are inputs, not part of the block.
- Reflect, Light Screen, Explosion and special-case moves are left out.
- The layouts are blocks without pads. Nothing has been manufactured.
- Power is the tool's estimate with default activity, not a measurement.
- **Not every electrical limit is met.** Slew: 3 violations in the small version and 15 in the fast one, only in
  the slow corners (worst 1.14 ns, flow limit 0.75, cell library limit 1.5). Fanout: 1 and 125, all but one on clock
  buffers. Capacitance: 1, on the first clock buffer of the fast version. None of these were waived.
- Voltage drop in the power grid was not properly checked.

## Making the manual again
Needs [Typst](https://typst.app) 0.15, Node, and Python with Playwright (it uses Microsoft Edge). From the
project folder, after building the page:

    node docs/manual/art.mjs                 # the pixel art of the page
    python docs/manual/screenshots.py        # pictures of the page
    typst compile --root . docs/manual/manual.typ docs/Damage_Chip_Manual.pdf
    typst compile --root . --pages 1 --ppi 100 docs/manual/manual.typ docs/manual/cover.png
