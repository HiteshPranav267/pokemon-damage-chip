# pokemon-damage-chip

![The step-by-step page, with the values that just changed on a dark background](docs/screenshot.png)

The Gen 1 Pokémon damage formula as a digital block. The plan is to take it from RTL to GDS.
So far it is a Rust reference model and a page that shows every rounding step.

Unofficial fan project for learning. Not affiliated with or endorsed by Nintendo, Game Freak or
The Pokémon Company. It contains no official artwork, sprites or logos.

## Run it
You need Rust. In the `model` folder:

    rustup target add wasm32-unknown-unknown
    cargo run --bin build_ui

Then double-click `ui/index.html`. For one answer on the command line:

    cargo run --bin damage -- 50 80 120 100 0 1 20 10 236

The order is level, power, attack, defence, critical, same-type, first effect x10, second effect
x10, random.

## Checks
Run them with `cargo test --release`.

| Kind | What |
|---|---|
| Proved | Nothing yet |
| Exhaustively tested | All 998,001 stat pairs at one level and power. Every base value (2 to 999) with every bonus, effect pair and random value |
| Randomly tested | 60,000 inputs against `@smogon/calc` 0.12.0. No differences, apart from 56 where the real game hangs. One-time check, not part of `cargo test` |
| By hand | A full worked example and the odd cases |

The formula was read from the [pret/pokered](https://github.com/pret/pokered) disassembly. The
commit, the routines and the corrections are in [docs/notes.md](docs/notes.md).

## What I learned
See [docs/notes.md](docs/notes.md).

## Known limits
- No hardware yet, so there are no area or timing numbers.
- The type table and the critical hit chance are inputs, not part of the model.
- Reflect, Light Screen, Explosion and special-case moves are left out.
- The model says "freeze" when scaled defence is 0. What the chip should do is not decided.
