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
| Defence becomes 0 | Not changed, so the game divides by zero and hangs |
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

With defence 3 the result is 3 / 4 = 0. That is the freeze. The model reports `Freeze` and
does not guess a number. **The chip will need its own rule for this case. That is a decision for
stage 2.**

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
  `@smogon/calc` 0.12.0. 59,944 matched. The other 56 are the freeze case, where that calculator
  uses defence 1 instead. This was a one-time check with a script that is not in the repo, because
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
