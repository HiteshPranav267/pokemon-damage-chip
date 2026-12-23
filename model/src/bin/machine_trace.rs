//! Prints the registers of the small machine after every clock cycle, for the inputs in a
//! vector file. scripts/sim.sh compares this with the same print-out from the RTL.
//! Usage: cargo run --release --bin machine_trace -- <vector file> <how many inputs>

use damage_model::{Inputs, machine::*};
use std::{env, fs};

fn main() {
    let args: Vec<String> = env::args().collect();
    let text = fs::read_to_string(&args[1]).expect("cannot read the vector file");
    let how_many: usize = args[2].parse().expect("not a number");
    for line in text.lines().take(how_many) {
        let packed = u64::from_str_radix(&line[..13], 16).expect("bad line");
        // Take a field out: move it to the bottom, then keep `width` bits.
        let field = |low: u32, width: u32| (packed >> low) as u32 & ((1 << width) - 1);
        let effect = |code: u32| [0, 5, 10, 20][code as usize];
        let i = Inputs {
            level: field(42, 7), power: field(34, 8), attack: field(24, 10), defence: field(14, 10),
            critical: field(13, 1) == 1, same_type: field(12, 1) == 1,
            effect: [effect(field(10, 2)), effect(field(8, 2))], random: field(0, 8),
        };
        let mut m = Machine::start(&i);
        loop {
            // The numbers match the order of the enum in the RTL.
            println!("T {} {} {} {} {} {} {}", m.state as u32, m.step, m.count, m.x, m.prod, m.rem, m.op);
            if m.state == State::Done {
                break;
            }
            m = m.clock(&i);
        }
    }
}
