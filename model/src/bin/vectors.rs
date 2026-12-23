//! Writes test vectors for the hardware: cargo run --release --bin vectors -- <seed> <count>
//! Count 0 gives only the corner cases. Each line is "inputs answer" in hexadecimal.
//! The bit order matches request_t and answer_t in tb/tb_damage.sv.

use damage_model::{Inputs, Outcome, calculate};
use std::{env, io::{self, BufWriter, Write}};

const EFFECTS: [u32; 4] = [0, 5, 10, 20]; // the position is the 2-bit code in hardware

fn line(i: &Inputs) -> String {
    let code = |e: u32| EFFECTS.iter().position(|x| *x == e).unwrap() as u64;
    // (value, width) pairs, glued together from the top bit down like {a, b, c} in SystemVerilog.
    let fields = [
        (i.level as u64, 7), (i.power as u64, 8), (i.attack as u64, 10), (i.defence as u64, 10),
        (i.critical as u64, 1), (i.same_type as u64, 1),
        (code(i.effect[0]), 2), (code(i.effect[1]), 2), (i.random as u64, 8),
    ];
    let packed = fields.iter().fold(0u64, |all, (value, width)| all << width | value);
    let t = calculate(i).expect("vectors must be in range");
    let miss = (t.outcome == Outcome::Miss) as u32;
    format!("{packed:013x} {:04x}", miss << 13 | t.after_random.quotient)
}

/// Every combination of the values where something changes.
fn corners(out: &mut impl Write) -> io::Result<()> {
    for level in [1, 2, 50, 99, 100] {
        for power in [0, 1, 2, 255] {
            for attack in [1, 3, 4, 255, 256, 999] {
                for defence in [1, 3, 4, 255, 256, 999] {
                    for flags in 0..4 {
                        for effects in 0..16 {
                            for random in [217, 254, 255] {
                                let i = Inputs {
                                    level, power, attack, defence, random,
                                    critical: flags & 1 == 1,
                                    same_type: flags & 2 == 2,
                                    effect: [EFFECTS[effects & 3], EFFECTS[effects >> 2]],
                                };
                                writeln!(out, "{}", line(&i))?;
                            }
                        }
                    }
                }
            }
        }
    }
    Ok(())
}

fn main() -> io::Result<()> {
    let args: Vec<u32> = env::args().skip(1).map(|a| a.parse().expect("not a number")).collect();
    let &[seed, count] = args.as_slice() else {
        panic!("usage: vectors <seed, not 0> <count>");
    };
    let mut out = BufWriter::new(io::stdout().lock());
    if count == 0 {
        return corners(&mut out);
    }
    let mut state = seed;
    // xorshift: a simple random number generator. The same seed gives the same list.
    let mut pick = |low: u32, high: u32| {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        low + state % (high - low + 1)
    };
    for _ in 0..count {
        // Half the time keep both stats under 256, so both sides of the scaling get used.
        let top = if pick(0, 1) == 0 { 255 } else { 999 };
        let i = Inputs {
            level: pick(1, 100),
            power: pick(0, 255),
            attack: pick(1, top),
            defence: pick(1, top),
            critical: pick(0, 1) == 1,
            same_type: pick(0, 1) == 1,
            effect: [EFFECTS[pick(0, 3) as usize], EFFECTS[pick(0, 3) as usize]],
            random: pick(217, 255),
        };
        writeln!(out, "{}", line(&i))?;
    }
    Ok(())
}
