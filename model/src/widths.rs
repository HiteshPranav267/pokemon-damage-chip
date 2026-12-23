//! How many wires each value needs in hardware.
//!
//! Every step gets bigger when its input gets bigger, except the division by defence,
//! which is largest when defence is 1. So ONE set of inputs gives the largest value of
//! every step at once. tests/widths.rs checks that no other input beats it.

use crate::{Inputs, Trace, calculate};

/// Note attack is 255, not 999: 999 is divided by 4 and becomes only 249.
pub const LARGEST: Inputs = Inputs {
    level: 100, power: 255, attack: 255, defence: 1,
    critical: true, same_type: true, effect: [20, 20], random: 255,
};

/// A value inside the calculation, the number of bits the RTL gives it, and how to read it.
/// `fn(&Trace) -> u32` is a function pointer, the same idea as in C++.
pub struct Signal {
    pub name: &'static str,
    pub bits: u32,
    pub read: fn(&Trace) -> u32,
}

/// One entry per row of the table on the web page, in the same order.
/// `|t| t.x` is a closure: C++ would write `[](const Trace& t) { return t.x; }`.
pub const SIGNALS: [Signal; 15] = [
    Signal { name: "attack, one byte", bits: 8, read: |t| t.attack_used },
    Signal { name: "defence, one byte", bits: 8, read: |t| t.defence_used },
    Signal { name: "level", bits: 8, read: |t| t.level_used },
    Signal { name: "two fifths of level", bits: 7, read: |t| t.level_fifth.quotient },
    Signal { name: "level term", bits: 7, read: |t| t.level_term },
    Signal { name: "times power", bits: 15, read: |t| t.times_power },
    Signal { name: "times attack", bits: 23, read: |t| t.times_attack },
    Signal { name: "over defence", bits: 23, read: |t| t.over_defence.quotient },
    Signal { name: "over 50", bits: 17, read: |t| t.over_fifty.quotient },
    Signal { name: "after the cap", bits: 10, read: |t| t.capped },
    Signal { name: "base (+ 2)", bits: 10, read: |t| t.base },
    Signal { name: "after same-type bonus", bits: 11, read: |t| t.after_bonus },
    Signal { name: "after first type effect", bits: 12, read: |t| t.after_type[0].quotient },
    Signal { name: "after both type effects", bits: 13, read: |t| t.after_type[1].quotient },
    Signal { name: "damage", bits: 13, read: |t| t.after_random.quotient },
];

/// Smallest number of bits that can hold `value`. For example 5 is 101, so 3 bits.
pub fn bits_for(value: u32) -> u32 {
    32 - value.leading_zeros()
}

/// The largest value each signal reaches, in the same order as SIGNALS.
/// Defence is the one value that LARGEST makes small, so it gets its own input.
pub fn maxima() -> Vec<u32> {
    let top = calculate(&LARGEST).unwrap();
    let high_defence = calculate(&Inputs { defence: 255, ..LARGEST }).unwrap();
    SIGNALS
        .iter()
        .map(|s| (s.read)(&top).max((s.read)(&high_defence)))
        .collect()
}
