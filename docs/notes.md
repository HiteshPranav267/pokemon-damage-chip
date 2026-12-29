# Notes

## Stage 1: the formula and its rounding

### Where the formula comes from
I checked it against the pret/pokered disassembly, a community project that turned the original
game back into readable assembly.

- Repo: https://github.com/pret/pokered
- Commit: `1982c0c7c5fee5ce28c6e3406cca1f4dc6b2b9c7`
- File: `engine/battle/core.asm`
- Routines: `GetDamageVarsForPlayerAttack`, `CalculateDamage`, `AdjustDamageForMoveType`,
  `RandomizeDamage`

No code from it is in this repo.

### What the first version of the formula was missing
The core line in CLAUDE.md is right, including its rounding:

    base = floor(floor(floor(2 * level / 5 + 2) * power * A / D) / 50) + 2

The game also does these things around it:

| Detail | What the game does |
|---|---|
| Stats above 255 | If either stat is above 255, **both** are divided by 4 so they fit in one byte |
| Attack becomes 0 | Changed to 1 |
| Defence becomes 0 | Not changed, so the game divides by zero and hangs. **We use 1 instead, see below** |
| Cap | Limited to 997 **before** the + 2, so the base is 2 to 999 |
| Critical hit | Doubles the level, not the damage |
| Same-type bonus | Adds half of the damage, rounded down |
| Two target types | Two separate multiply-and-divide steps, each rounded down |
| Random factor | Skipped when the damage is 0 or 1 |
| Damage 0 after types | Counts as a miss |
| Power 0 | The whole calculation is skipped |

### Worked example by hand
Level 50, power 80, attack 120, defence 100, same-type bonus, effects x2 then x1, random 236.

| Step | Working | Kept | Thrown away |
|---|---|---|---|
| Level part | 2 * 50 / 5 = 20, then + 2 | 22 | 0 |
| Times power | 22 * 80 | 1760 | |
| Times attack | 1760 * 120 | 211200 | |
| Divide by defence | 211200 / 100 | 2112 | 0 |
| Divide by 50 | 2112 / 50 | 42 | 12 |
| Cap, then + 2 | min(42, 997) + 2 | 44 | |
| Same-type bonus | 44 + 22 | 66 | 0 |
| First type, x2 | 66 * 20 / 10 | 132 | 0 |
| Second type, x1 | 132 * 10 / 10 | 132 | 0 |
| Random | 132 * 236 / 255 = 31152 / 255 | **122** | 42 |

### Idea 1: rounding makes order matter
Take a damage of 3 against a target that is weak to the move with one type and resists it with
the other. On a calculator, x2 and x0.5 cancel.

- x2 first: 3 -> 6 -> 3
- x0.5 first: 3 -> 1 -> 2 (half of 3 is 1.5, and the 0.5 is gone for good)

In the game the order is the order of rows in its type table, not the order of the target's
types. This model does not hold that table. It takes the two effects in the order to apply them.

### Idea 2: squeezing a stat into one byte
Attack 256 and defence 103. Attack is too big for 8 bits, so both are divided by 4:
256 / 4 = 64 and 103 / 4 = 25, throwing away 3. The ratio goes from 2.49 to 2.56, so going from
attack 255 to 256 raises the damage from 89 to 92 (level 50, power 80, random 255).

With defence 3 the result is 3 / 4 = 0, and the game divides by it and hangs.

**Our own rule:** the model and the chip use 1 when scaled defence is 0. This is the one place where
they differ from the original game on purpose. A chip must not hang, and the game already does the
same for attack. To change it, edit one line in `run` in
`model/src/lib.rs`, one in `stats_in_a_byte`, and one in `rtl/prepare.sv`.

### Idea 3: quotient and remainder
A hardware divider gives both numbers. The model keeps both too: `Div { quotient, remainder }`.
The remainder is exactly what `floor` throws away, and it gives an easy check:
quotient * divisor + remainder must equal the number we started with.

### Rust compared with C++
| Rust | C++ | Difference |
|---|---|---|
| `struct` with `#[derive(...)]` | struct with `= default` members | You list what you want: copying, printing, comparing |
| `&Inputs` | `const Inputs&` | Read-only is the default. You write `&mut` to allow changes |
| `Result<Trace, &str>` | exception or error code | The caller must deal with the error to get the value |
| `enum Outcome { Hit(u32), Miss, ... }` | `std::variant` | `match` must cover every case or it will not compile |
| `Inputs { level: 5, ..START }` | copy, then change a field | Copies the fields you do not mention |
| `extern "C"` + `no_mangle` | `extern "C"` | Keeps the plain name so JavaScript can call it |

### How it was checked
- **By hand:** the example above and the odd cases (`model/tests/by_hand.rs`).
- **Exhaustively, in parts** (`model/tests/exhaustive.rs`):
  all 999 x 999 stat pairs at one level and power; and every base value 2 to 999 with every
  bonus, effect pair and random value.
- **Randomly, against someone else's code:** 60,000 random inputs compared with the Gen 1 part of
  `@smogon/calc` 0.12.0. All matched. In 56 of them the real game would hang; that calculator also
  uses defence 1 there. This was a one-time check with a script that is not in the repo, because
  it had to replace the calculator's stat inputs with ours.
- **Not proved.** The whole input space was not tried.

### Left out on purpose
- The type table, and deciding whether a hit is critical (including the Focus Energy bug).
  Both are inputs here.
- Reflect and Light Screen. They double defence without a limit, so a big stat can wrap around.
- Explosion and Self-Destruct, which halve defence.
- A critical hit also ignores stat changes. Whoever feeds the model must pass the right stats.
- Accuracy, fixed-damage moves, one-hit KO moves, multi-hit moves, confusion damage, Counter,
  Substitute, and stopping at the target's remaining HP.
- Levels above 100, which only glitches reach.

<details><summary>Three questions for stage 1</summary>

1. Why can x2 then x0.5 give a different answer from x0.5 then x2?
   *Halving an odd number first loses the remainder, and doubling cannot bring it back.*
2. Attack 300, defence 3. What does the game do, and what do we do?
   *Both are divided by 4, defence becomes 0, and the game hangs on the division. We use 1.*
3. How can the damage be 5992 when there is a cap of 997?
   *The cap comes before the + 2, the same-type bonus and the type effects.*
</details>

## Stage 2: how many wires, and two ways to build it

### Bit widths
A number up to N needs enough bits to count to N. Example: 20910 is above 16383 (14 bits) and
below 32768, so it needs 15 bits.

The question is what the *largest* value of each step is. Every step grows when its input grows,
except division by defence, which is largest when defence is 1. So one set of inputs gives every
maximum at once: level 100, critical, power 255, attack 255, defence 1.

Attack is 255 and not 999 because 999 is divided by 4 and becomes 249.

| Value | Largest | Bits |
|---|---|---|
| Attack and defence after scaling | 255 | 8 |
| Level (doubled by a critical) | 200 | 8 |
| Two fifths of the level | 80 | 7 |
| Level term (+ 2) | 82 | 7 |
| Times power | 20,910 | 15 |
| Times attack | 5,332,050 | 23 |
| Divided by defence | 5,332,050 | 23 |
| Divided by 50 | 106,641 | 17 |
| After the cap | 997 | 10 |
| Base (+ 2) | 999 | 10 |
| After the same-type bonus | 1,498 | 11 |
| After the first type effect | 2,996 | 12 |
| After both type effects | 5,992 | 13 |
| Damage | 5,992 | 13 |

`cargo run --bin widths` prints this table. `model/tests/widths.rs` tries every level, critical,
power and one-byte attack to check that nothing goes above it.

### Dividing without a divider
Division is the expensive part. Look at each divisor before building one:

| Divisor | Trick | Cost |
|---|---|---|
| Type effects, x 0.5, 1 or 2 | Shift | Wires and a multiplexer |
| Same-type bonus, half | Shift and add | One adder |
| 5 | x 205, then drop 10 bits | A small multiplier |
| 50 | Halve, x 5243, then drop 17 bits | Two small multipliers and a subtractor |
| 255 | Add shifted copies | Two adders and a + 1 |
| **Defence** | None. It changes every time | A real divider |

Worked example for 5: 205 / 1024 = 0.2002, just above one fifth. So 2 x 51 = 102 gives
102 * 205 = 20910, and 20910 / 1024 = 20.4, which drops to 20. Correct, since 102 / 5 = 20.4.

The error grows with the input, so each trick has a limit. `model/tests/shortcuts.rs` tries every
input that can occur. It earned its place: the first two versions of the 255 trick were wrong. One
overflowed 32 bits. A shorter one, `(m + (m >> 8) + (m >> 16)) >> 8`, gives 253 wrong answers.

### Two architectures

| | Small | Fast |
|---|---|---|
| Idea | One 1-bit multiplier and one 1-bit divider, used in turns | A pipeline where every step has its own hardware |
| Divisions by 5, 50, 255 | On the shared divider | By multiplication |
| Division by defence | 23 cycles on the shared divider | 23 copies of the divider step, in a row |
| Accepting edge to answer edge | 124 cycles | 39 cycles |
| New calculation | Every 125 cycles | Every cycle |

It is one worker doing seven jobs, against an assembly line with 37 stations. The line does not
finish the *first* item 125 times sooner. It is 3.2 times sooner for one, and 125 times faster
for a long queue.

The small one's cycle count: 4 divisions of 23, 3 multiplications of 8, and 6 cycles in between to
load the next operation, and 1 more for the bonus and type effects. 92 + 24 + 6 + 1 = 123 cycles of work,
plus the edge that hands it over. (Both cycle counts grew a little in stage 5, to meet the clock.)

Two choices that keep the small one simple:
- It always takes the same time. Damage 0 or 1 must skip the random step, so it multiplies by 255
  and divides by 255 there, which changes nothing.
- It divides even when it could stop early.

A possible saving in the fast one, not done: a quotient above 65535 always ends at the cap, so only
16 divider stages are really needed, plus a check for overflow.

<details><summary>Three questions for stage 2</summary>

1. Why is attack 255, not 999, the worst case for the multiplier?
   *Stats above 255 are divided by 4, so 999 becomes 249.*
2. Why does dividing by 50 not need a divider, while dividing by defence does?
   *50 never changes, so 1/50 can be worked out in advance. Defence is different every time.*
3. The fast version is not 125 times quicker for a single calculation. Why?
   *A pipeline improves throughput. One item still has to pass through all 37 stages.*
</details>

## Stage 3: the SystemVerilog

| File | What it is |
|---|---|
| `rtl/prepare.sv` | Stat scaling and level doubling. Shared |
| `rtl/finish.sv` | + 2, bonus and type effects. Shared |
| `rtl/div_step.sv` | One line of long division. Shared |
| `rtl/damage_small.sv` | State machine around one multiplier and one divider |
| `rtl/damage_fast.sv` | The 37-stage pipeline |
| `rtl/answer_fifo.sv` | The waiting room at the end of the pipeline |

### Long division in binary
The same as on paper, but each digit is only 0 or 1, so the only question is "does it fit?".
13 / 5, that is 1101 / 101:

| Bring down | Remainder becomes | Does 5 fit? | Answer so far |
|---|---|---|---|
| 1 | 1 | no | 0 |
| 1 | 11 (3) | no | 00 |
| 0 | 110 (6) | yes, 1 left | 001 |
| 1 | 11 (3) | no | 0010 |

Answer 2, remainder 3. `div_step.sv` does one row. In the small version, register `x` starts with the
number and ends with the answer: each cycle one bit leaves at the top and one answer bit enters at
the bottom.

### The valid/ready handshake
- `valid`: the sender has data. `ready`: the receiver can take it.
- The transfer happens on a clock edge where both are 1.
- Once `valid` is 1, the sender must hold it and the data until the transfer.

Example: the answer is ready in cycle 10 but the receiver is busy until cycle 13. The chip holds the
answer in cycles 10 to 13, and hands it over at the end of 13.

The fast version cannot simply pause. It has 37 calculations on the way, and pausing means one "stop"
wire to every register. That was the first design, and it was too slow (see stage 5). Now the pipeline
always runs, and a small FIFO at the end holds the answers nobody has taken yet. A counter makes sure
it never overflows:

- Someone goes in: count + 1. An answer is handed over: count - 1.
- Room for 40, so `in_ready` is 1 only while the count is below 40.

Example: the receiver stops. The 39 calculations inside keep moving and end up in the FIFO. One more may
go in, the count reaches 40, and `in_ready` goes to 0. Nothing is lost and nothing had to stop.
This is called credit-based flow control.

### Choices worth explaining in an interview
- Only the control registers are reset (`state`, `step`, `valid`). The data registers are always loaded
  before they are used.
- An input outside its range gives a meaningless answer but never a hang.
- Type effects use a 2-bit code (0: x0, 1: x0.5, 2: x1, 3: x2), so there is no illegal value.
- The lint warning "bits not used" is switched off, because dropping low bits is how we divide. All
  other lint checks are on.

<details><summary>Three questions for stage 3</summary>

1. Why does the subtraction in `div_step` need an extra bit?
   *The top bit becomes the borrow. It tells whether the divisor was too big to fit.*
2. Why are the data registers not reset?
   *They are always written before they are read. Leaving out the reset saves area and routing.*
3. Why is there room for 40 answers in the fast version, and what if there were 42 allowed in?
   *A calculation spends 39 cycles inside, so fewer places would cost speed. Letting in more than there
   is room for would overwrite an answer. That is one of the planted mistakes.*
</details>

## Stage 4: testing the hardware

### How the testbench works
The Rust model writes a file. Each line is one set of inputs and the right answer. The testbench
(`tb/tb_damage.sv`) then has four jobs, which are the usual parts of a layered testbench in one file:

| Part | Here |
|---|---|
| Driver | Puts inputs on the pins, with random gaps |
| Monitor | Watches both handshakes |
| Scoreboard | A queue of expected answers, oldest first |
| Checker | Compares, and also checks that a waiting answer never changes |

Example of why the queue is needed: in the fast version 40 calculations can be inside at once. When an
answer comes out, it belongs to the *oldest* one that went in.

### What was run
`bash scripts/sim.sh` in WSL, with Verilator 5.055 devel. The vector seed picks the inputs. The other seed picks
the gaps and stalls.

| Version | Vectors | Vector seed | Stall seed, chance | Wrong |
|---|---|---|---|---|
| Both | 138,240 corner cases | none, fixed list | 1, 0% and 2, 40% | 0 |
| Small | 300,000 random | 20261223 | 4, 30% | 0 |
| Fast | 3,000,000 random | 424242 | 3, 0% and 4, 30% | 0 |

The small one gets fewer because each answer takes 125 cycles.

The small version is also compared with the Rust machine model register by register: 248,000 clock
cycles (2,000 calculations), all identical. That is what makes the clock-by-clock view on the page
trustworthy.

This is random testing plus chosen corners. It is not exhaustive and not a proof: there are far too
many input combinations to try them all.

### Testing the tests
A testbench that always says PASS is useless, so `bash scripts/break.sh` plants 11 mistakes, one at a
time, and expects a failure. All 11 are caught.

The interesting one is "defence 0 stays 0". The 20,000 random vectors **miss it**; only the corner
cases catch it. Defence 1 after scaling gives such a big damage that it almost always hits the cap of
997, and dividing by 0 in this divider gives all ones, which hits the same cap. The two only differ for
a very weak move. Random testing rarely gets there, so corner cases have to be chosen by thinking.

### A bug in the testbench itself
The first version failed with "sent 20000, checked 19999" and no wrong answers. It decided pass or fail
in the same clock edge as the last answer. With `<=`, the counter only shows its new value one cycle
later. The fix was to wait until `checked` equals `sent`.

### The same code can mean different things to two tools
Verilator passed everything, but Yosys turned the fast version into **57 cells**. The pipeline used an
array of structs, `side_t [23:0] side`. Yosys gave the wrong meaning to its index, decided the value
was undefined, and removed almost everything. The warning was one line: "Range select out of bounds".

A 57-cell layout could still pass the factory checks, because they only ask "is the drawing legal and
does it match the netlist?", never "is the netlist right?".

The fix was to use plain bits for the array. `bash scripts/gates.sh` now synthesises both versions and
runs the same testbench on the resulting gates: 138,240 corners and 20,000 random inputs each, 0
wrong. The fast version has 7,065 generic cells and the small one 1,008.

<details><summary>Three questions for stage 4</summary>

1. Why does the testbench need a queue for the fast version?
   *Up to 40 calculations are inside at once, so the expected answers must wait in order.*
2. Random vectors missed one planted mistake. What does that teach?
   *Random inputs rarely reach special cases. Corner cases must be chosen on purpose.*
3. Why add random stalls?
   *Without them, bugs in holding data never show. The FIFO only fills up in a long stall, so the
   testbench also stops taking answers for 100 cycles now and then.*
</details>

## Stage 5: synthesis and timing

Target: SKY130 (130 nm), the high-density cell library, a 10 ns clock (100 MHz).

### Reading a timing report
The first layout of the small version missed the clock by 1.56 ns in the slow corner. The report lists
every cell on the worst path. Shortened:

| Time (ns) | Where the signal is |
|---|---|
| 0.8 | The clock edge arrives at the flip-flop (it has to travel through the clock tree) |
| 1.6 | Leaves register `x` |
| 2.7 | Through a buffer that turned out to be a *delay cell* |
| 5.7 | Compared with 997 |
| 8.8 | + 2 and the bonus added |
| 10.1 | Type effects done, then "is it more than 1?" |
| 11.7 | Arrives at register `op` |

The next edge comes at 10 ns, plus about 0.5 ns of clock travel, minus setup time. 11.7 is too late.

### What was wrong, and what fixed it
A slower clock would have made the numbers green without teaching anything, so the clock stayed at
10 ns and the design changed.

| Problem | Seen in | Fix |
|---|---|---|
| Cap, + 2, bonus, two type effects and a compare in one cycle | Small, -1.56 ns | One more state, `FINISH`. Costs 1 cycle out of 124 |
| Cut, multiply by 5243 and compare in one stage | Fast, -5.97 ns | Four stages, with the multiplication split as 82 x 64 - 5 |
| The two big multiplications, and both additions of the 255 trick, in one stage each | Fast, -1.26 ns | Two stages each. A multiplier is split into two halves of 4 bits |
| One wire stopped all 1,600 registers when the answer was not taken | Fast, -2.70 ns | The pipeline never stops. A FIFO holds the answers, and a counter limits what goes in |
| The tool used delay cells and the weakest buffers to drive 10 loads | Both | Those cells are forbidden in `flow/*.yaml` |
| Synthesis looked for the smallest area | Both | `SYNTH_STRATEGY: DELAY 0` |
| Signals too slow to rise in the slow corner | Both | The repair step aims for half the limit |
| Forbidding delay cells made hold repair harder: it hit its limit of 5,541 buffers | Fast | `HOLD_MAX_BUFFER_PCT: 90` instead of 50 |
| 17 paths from an input pin broke hold in the slow corner, worst -0.10 ns | Fast | A stricter input rule for the layout steps only, see stage 6 |

The buffer problem took three tries. After `clkdlybuf` was forbidden the tool took `buf_1`, then
`dlygate4sd3`, always the weakest cell still allowed. Small version, worst setup slack: -1.56 at the
start, -0.32 with the extra state, -0.84 with `dlygate4sd3` as a buffer, and +0.76 in the final layout with all of
them forbidden.

### Three surprises along the way
- **A repair that never ends.** With a slew margin of 50 or 40 percent the repair step kept working on the
  same nets for good. 30 percent finishes. `flow/run.sh` now gives up after 40 minutes.
- **An X in the routed netlist.** The step counter of the small version had no reset. It is always
  loaded before it is used, so nothing was wrong in silicon, but a 4-state simulator starts it as
  *unknown* (X), and the gates passed the X on where the RTL did not. Started with random values
  instead of X, the same netlist passed. The counter now has a reset, and the simulation is clean.
- **Two tools, two dialects.** I had a signal called `inside`. That is a SystemVerilog keyword: Yosys
  accepted it and Verilator refused. It is now `in_flight`.

### What the two versions are made of
Before layout, in generic gates (`scripts/gates.sh`): 1,008 cells for the small version and 7,065 for the
fast one. The difference is mostly storage. The small one has 113 flip-flops. The fast one
has 2,297: each of 37 stages must remember its own calculation, and the FIFO store alone is
40 x 14 = 560.

<details><summary>Three questions for stage 5</summary>

1. The path takes 11.7 ns and the clock is 10 ns. Name two ways to fix it.
   *Split the work over two cycles, or make the cells on the path faster. A slower clock also works,
   but gives up speed.*
2. Why is setup checked in the slow corner and hold in the quick one?
   *Setup fails when data is late, hold fails when data changes too early.*
3. Why does the fast version have so many more flip-flops?
   *It holds up to 40 calculations at once, and each one needs its own registers.*
</details>

## Stage 6: from gates to a layout

### What each step of the flow does
LibreLane runs open-source tools in order and hands each one's result to the next.

| Step | Tool | What it does | What can go wrong |
|---|---|---|---|
| Lint | Verilator | Reads the SystemVerilog and warns about suspicious code | Width mismatches, latches |
| Synthesis | Yosys, ABC | Turns the code into standard cells (NAND, flip-flop, ...) | Latches you did not ask for |
| Timing before layout | OpenSTA | Checks timing with no wires yet | Far too slow a design shows here |
| Floorplan | OpenROAD | Decides the chip size, makes the rows where cells sit, places the pins | Too small: no room for wires |
| Tap cells and power grid | OpenROAD | Ties the silicon to power and ground, draws the power stripes | Weak supply |
| Placement | OpenROAD | Puts every cell in a row, close to the cells it talks to | Crowded areas |
| Clock tree | OpenROAD (TritonCTS) | Builds a tree of buffers so the clock reaches every flip-flop at nearly the same time | Skew, which causes hold problems |
| Timing repair | OpenROAD | Makes cells stronger or adds buffers and delay cells | Grows the area |
| Routing | OpenROAD | Draws the metal wires, roughly first and then exactly | Shorts, spacing errors |
| Antenna repair | OpenROAD | Adds diodes or changes layer on long wires, which collect charge in the factory | Damaged gates |
| Fill | OpenROAD | Fills the empty places in the rows | |
| Extraction | OpenRCX | Measures the resistance and capacitance of the real wires | |
| Timing sign-off | OpenSTA | Timing with the real wires, at 9 corners | Setup or hold violations |
| GDS | Magic, KLayout | Writes the final drawing the factory would use | |
| DRC | Magic, KLayout | Checks the drawing against the factory's rules (width, spacing) | |
| LVS | Magic, Netgen | Reads the circuit back from the drawing and compares it with the netlist | Shorts, opens |

### Setup and hold, with numbers
- **Setup:** data must arrive *before* the clock edge. With a 10 ns clock, a path taking 8 ns and a
  flip-flop needing 0.1 ns, the slack is 10 - 8 - 0.1 = 1.9 ns. A slower clock fixes a setup problem.
- **Hold:** data must stay *after* the edge, long enough to be captured. It is worst on short paths in
  quick silicon. A slower clock does **not** fix it, so a chip with a hold violation is simply broken.

A **corner** is a combination of silicon speed, temperature and voltage. `ss_100C_1v60` is slow
silicon, hot, low voltage: the worst for setup. `ff_n40C_1v95` is quick silicon, cold, high voltage:
the worst for hold. `min`, `nom` and `max` in front are the wire resistance and capacitance. Three of
each gives nine.

### Results
Written by `cargo run --bin report` from `reports/*/metrics.json`. Worst means the worst of the nine corners.

| Result | Small | Fast |
|---|---|---|
| Cell area (µm²) | 12167 | 136432 |
| Cells | 1526 | 16538 |
| Chip area with margin (µm²) | 27107 | 227176 |
| Core area (µm²) | 21756 | 211453 |
| Final core utilisation | 0.559 | 0.645 |
| Wire length (µm) | 32334 | 270001 |
| Setup slack, worst corner (ns) | 0.758 | 0.113 |
| Setup slack, slow (100C, 1.60 V) (ns) | 0.937 | 0.198 |
| Setup slack, typical (25C, 1.80 V) (ns) | 4.644 | 5.083 |
| Setup slack, quick (-40C, 1.95 V) (ns) | 5.853 | 6.308 |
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

DRC, LVS, antenna, setup and hold pass in both. Three kinds of limit are still broken:

| Limit | Small | Fast | What it means |
|---|---|---|---|
| Slew, 0.75 ns | 3, worst 0.78 | 15, worst 1.14 | A few signals rise slowly, only in the slow corners. 0.75 ns is LibreLane's setting. The cell library itself allows 1.5 ns, so the delays are still inside the measured tables |
| Capacitance, 0.2 pF | 0 | 1, 0.236 | The first buffer of the clock tree drives 16 others |
| Fanout, 10 loads | 1 | 125, worst 16 | All but one are clock buffers. The clock tree tool groups flip-flops by its own rule, not by this limit |

I did not raise the limits to make the list empty. A stronger slew margin was the obvious fix, but the repair step
then never finished.

The tool also warns that it was not told where power enters, so its voltage drop numbers mean little.
They are left out here. The power row is an estimate with default activity.

### Worked example: the hold violation that was not in the pipeline
An earlier layout of the fast version had 17 hold violations, worst -0.10 ns. A first guess would be the short
paths from register to register. The report said otherwise: every one started at an input pin.
One of them, in the slow corner (from the next run, which had 20):

| | Time (ns) |
|---|---|
| The rule says the input may change | 2.00 after the clock edge |
| Pin and one buffer | + 0.16 = **2.16**, the new value arrives |
| Clock tree to that flip-flop | 2.08 |
| Safety margin for the clock | + 0.25 |
| Hold time of the flip-flop (negative here) | - 0.06 = **2.27**, the old value must stay until now |
| Slack | 2.16 - 2.27 = **-0.11** |

The new value arrives too early, because the clock itself needs 2.08 ns to arrive.
- Turning on an extra repair after rough routing did nothing. It worked with wire estimates, and there
  the paths looked fine.
- What worked: `flow/layout.sdc` tells only the layout tools that inputs may change after 1.6 ns. They
  added buffers. The final check uses the normal 2.0 ns rule in `flow/signoff.sdc`, and now gives
  +0.10 ns. In my first try the final check silently used the 1.6 ns file too. I found that by looking for
  the "input external delay" line in the report.

Hold is also why the fast version is bigger than its logic: 5,792 hold buffers against 128 in the small one.

### After the layout: does the routed netlist still work?
LVS says the drawing matches the netlist. It does not say the netlist computes damage. So
`flow/gate_sim.sh` runs the same testbench on the routed netlist with the SKY130 cell models, in a
simulator that knows about X. Stall seed 8, 20% stalls:

| Version | Corner cases | Random cases | Errors |
|---|---|---|---|
| Small | 4,065 | 4,000 | 0 |
| Fast | 23,040 | 20,000 | 0 |

The cells have no real delays in this simulation. Timing is what OpenSTA checked.

### Making it again
See "Run it" in the README. `reports/rtl.sha256` lists the exact RTL files behind the reports. To check:
`sha256sum -c reports/rtl.sha256`. The 1,000 "missing route to pin" lines (the tool stops printing there) in
`warnings.txt` come from a repair step that runs before the wires exist. The finished routing has 0
disconnected pins.

<details><summary>Three questions for stage 6</summary>

1. The chip has a hold violation of 0.1 ns. Does a 20 ns clock help?
   *No. Hold compares data with the same clock edge, so the period is not in the sum. The path needs more delay.*
2. DRC and LVS are both clean. What can still be wrong?
   *The logic itself. DRC checks that it can be made, LVS that it matches the netlist. Neither knows
   the formula.*
3. Why use one timing file for the layout and another for the final check?
   *The stricter one makes the tools leave a margin. The final check must use the real rules, or a
   pass would mean nothing.*
</details>

## Stage 7: small or fast?

### Worked example: comparing them fairly
Bigger and faster says little by itself, so divide.

| | Small | Fast | Ratio |
|---|---|---|---|
| Cell area | 12,167 µm² | 136,432 µm² | 11.2 times larger |
| Calculations per second at 100 MHz | 100 M / 125 = 0.8 M | 100 M | 125 times more |
| Calculations per second per µm² | 66 | 733 | 11.1 times better |
| Estimated energy per calculation, always busy | 1.71 mW / 0.8 M = 2.1 nJ | 42.5 mW / 100 M = 0.42 nJ | 5 times less |

The fast one wins per area and per calculation, but only when it is kept busy. A battle needs a few damage
values per turn. For that the small one is right: it answers in 1.24 µs, and nobody will notice the
0.85 µs that the fast one saves.

<details><summary>Three questions for stage 7</summary>

1. The fast version is 125 times faster at many calculations. How much faster is it at one?
   *About 3 times: 39 cycles against 124.*
2. When would you choose the fast one?
   *When a new calculation is waiting almost every cycle, such as a search over many possible moves.*
3. Why is the energy figure only an estimate?
   *The tool guesses how often each wire switches. It did not use the activity of a real simulation.*
</details>

## The page and the manual (December 2026)

**Two creatures.** Tick is the small version and Brigade the fast one. They were made up for this project. In
the pictures they are 18 and 53 squares wide, the same ratio as the two layouts (159 and 471 µm).

**Who calculates.** The browser code draws; it does not know the formula. Each hit goes to the Rust model with
the attacker's level, stats, move power, effects and a random number. The page calls that number the "luck
roll", from 217 to 255.

**What did rounding cost?** `without_rounding` in the model keeps every fraction, so the page can compare. For the
worked example that gives 122.83 against 122. It still applies the limit of 997. Dividing both
stats by 4 is left out, because without rounding it cancels. It is for the page, not for the hardware.

**Why the race can be drawn.** `ui_done` says how many answers are out after a number of cycles:

    small: first after 124, then one every 125     1,000 answers: 124 + 999 x 125 = 124,999 cycles
    fast:  first after 39, then one every cycle    1,000 answers:  39 + 999       =   1,038 cycles

That is 120.4 times quicker, and it gets closer to 125 the longer the queue is.

**Manual.** `docs/manual/` holds the source. The code excerpts are cut out of the real files when the book is made,
and the numbered marks on the pictures are measured in the browser, so rebuilding it brings both up to date.
