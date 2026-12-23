# pokemon-damage-chip

The Gen 1 damage formula as a digital block, taken from RTL to GDS with LibreLane
and SKY130. The point is to learn the full ASIC flow on something small and fun.

## Formula to confirm against a reliable source first
    base = floor(floor(floor(2 * level / 5 + 2) * power * A / D) / 50) + 2
Then same-type bonus, type effectiveness and a random factor (217 to 255) / 255.
The order of rounding matters. Document critical hits and stat limits, and list any
original game quirks we leave out.

## Stages
1. Rust reference model with exact integer rounding
2. Bit widths for every step, then compare a small and a fast architecture
3. SystemVerilog with a sequential divider and valid/ready handshake
4. Random and corner-case tests against the Rust model
5. Synthesis: read the area and timing reports together
6. Floorplan, placement, clock tree, routing, DRC and LVS, one step at a time
7. README with the layout image and a small-versus-fast table

## Rules
- No official artwork, sprites or logos. State that it is an unofficial fan project.
- Explain what each flow step does before running it.

## Status
Stages 1 to 4 done (2026-12-23): Rust model, bit widths, small and fast RTL, simulation of the RTL and of
the synthesised gates, and an interactive page in ui/. The formula above leaves out several steps;
see the table in docs/notes.md.
Default taken, not confirmed by Hitesh: a scaled defence of 0 is treated as 1. The game hangs there.
Next: stage 5.
