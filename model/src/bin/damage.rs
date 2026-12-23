//! Command-line version. Run from the model/ folder:
//!   cargo run --bin damage -- 50 80 120 100 0 1 20 10 236
//! Order: level power attack defence critical same_type effect1 effect2 random
//! With no arguments it reads one such line at a time from standard input and
//! prints one answer per line. That is how the cross-check in docs/notes.md runs.

use damage_model::{Inputs, Outcome, calculate};
use std::{env, io};

fn answer(numbers: &[u32]) -> String {
    let &[level, power, attack, defence, critical, same_type, e1, e2, random] = numbers else {
        return "need 9 whole numbers".to_string();
    };
    let inputs = Inputs {
        level, power, attack, defence,
        critical: critical != 0,
        same_type: same_type != 0,
        effect: [e1, e2],
        random,
    };
    match calculate(&inputs) {
        Ok(t) => match t.outcome {
            Outcome::Hit(d) => d.to_string(),
            Outcome::Miss => "0 (miss)".to_string(),
            Outcome::NoDamage => "0 (no power)".to_string(),
            Outcome::Freeze => "freeze".to_string(),
        },
        Err(message) => message.to_string(),
    }
}

fn main() {
    // Anything that is not a number is dropped, so the count check above catches it.
    let args: Vec<u32> = env::args().skip(1).filter_map(|a| a.parse().ok()).collect();
    if env::args().len() > 1 {
        println!("{}", answer(&args));
        return;
    }
    for line in io::stdin().lines() {
        let line = line.expect("could not read input");
        let numbers: Vec<u32> = line.split_whitespace().filter_map(|a| a.parse().ok()).collect();
        println!("{}", answer(&numbers));
    }
}
