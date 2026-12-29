//! Functions the web page can call. Only plain numbers cross the boundary.
//! `extern "C"` and `no_mangle` do the same job as extern "C" in C++: the function
//! keeps its plain name, so JavaScript can find it.
//!
//! The page asks for one number at a time. Each call runs the whole model again,
//! which is wasteful but means there is no stored state to go wrong.

use crate::machine::Machine;
use crate::widths::SIGNALS;
use crate::{Div, Inputs, Outcome, Trace, calculate, without_rounding};

/// `field` picks which number to return. The page has the same list, in the same order.
fn pick(t: &Trace, field: u32) -> u32 {
    let q = |d: Div| d.quotient;
    let r = |d: Div| d.remainder;
    match field {
        0 => match t.outcome {
            Outcome::Hit(_) => 0,
            Outcome::Miss => 1,
            Outcome::NoDamage => 2,
        },
        1 => t.scaled as u32,
        2 => q(t.attack),
        3 => r(t.attack),
        4 => t.attack_used,
        5 => q(t.defence),
        6 => r(t.defence),
        7 => t.level_used,
        8 => q(t.level_fifth),
        9 => r(t.level_fifth),
        10 => t.level_term,
        11 => t.times_power,
        12 => t.times_attack,
        13 => q(t.over_defence),
        14 => r(t.over_defence),
        15 => q(t.over_fifty),
        16 => r(t.over_fifty),
        17 => t.capped,
        18 => t.base,
        19 => q(t.bonus),
        20 => r(t.bonus),
        21 => t.after_bonus,
        22 => q(t.after_type[0]),
        23 => r(t.after_type[0]),
        24 => q(t.after_type[1]),
        25 => r(t.after_type[1]),
        26 => q(t.after_random),
        27 => r(t.after_random),
        28 => t.defence_used,
        _ => u32::MAX,
    }
}

/// Returns u32::MAX if the inputs or the field number are out of range.
#[unsafe(no_mangle)]
pub extern "C" fn ui_value(
    field: u32,
    level: u32,
    power: u32,
    attack: u32,
    defence: u32,
    critical: u32,
    same_type: u32,
    effect1: u32,
    effect2: u32,
    random: u32,
) -> u32 {
    let inputs = Inputs {
        level,
        power,
        attack,
        defence,
        critical: critical != 0,
        same_type: same_type != 0,
        effect: [effect1, effect2],
        random,
    };
    match calculate(&inputs) {
        Ok(trace) => pick(&trace, field),
        Err(_) => u32::MAX,
    }
}

/// How many bits the hardware gives to row `row` of the table.
#[unsafe(no_mangle)]
pub extern "C" fn ui_width(row: u32) -> u32 {
    SIGNALS[row as usize].bits
}

/// A register of the small chip after `cycle` clock cycles. Same inputs as ui_value.
#[unsafe(no_mangle)]
pub extern "C" fn ui_machine(
    register: u32,
    cycle: u32,
    level: u32,
    power: u32,
    attack: u32,
    defence: u32,
    critical: u32,
    same_type: u32,
    effect1: u32,
    effect2: u32,
    random: u32,
) -> u32 {
    let inputs = Inputs {
        level,
        power,
        attack,
        defence,
        critical: critical != 0,
        same_type: same_type != 0,
        effect: [effect1, effect2],
        random,
    };
    if calculate(&inputs).is_err() {
        return u32::MAX;
    }
    // Always replay from the start. 123 cycles take no noticeable time.
    let mut m = Machine::start(&inputs);
    for _ in 0..cycle {
        m = m.clock(&inputs);
    }
    match register {
        0 => m.state as u32,
        1 => m.step,
        2 => m.count,
        3 => m.x,
        4 => m.prod,
        5 => m.rem,
        6 => m.op,
        7 => m.division_line().0,
        8 => m.division_line().1 as u32,
        _ => u32::MAX,
    }
}

/// Clock cycles to finish `n` calculations, one after the other with no gaps.
/// The four numbers were measured in simulation (docs/notes.md, stage 4).
#[unsafe(no_mangle)]
pub extern "C" fn ui_cycles(fast: u32, n: u32) -> u32 {
    let (first, spacing) = if fast != 0 { (39, 1) } else { (124, 125) };
    first + spacing * (n - 1)
}

/// How many answers have come out by clock cycle `cycle`, if work is always waiting.
/// The other way round from ui_cycles, for drawing the race.
#[unsafe(no_mangle)]
pub extern "C" fn ui_done(fast: u32, cycle: u32) -> u32 {
    let (first, spacing) = if fast != 0 { (39, 1) } else { (124, 125) };
    if cycle < first { 0 } else { (cycle - first) / spacing + 1 }
}

/// The damage if no fraction was ever dropped. Not a number (NaN) if the inputs are refused.
#[unsafe(no_mangle)]
pub extern "C" fn ui_without_rounding(
    level: u32,
    power: u32,
    attack: u32,
    defence: u32,
    critical: u32,
    same_type: u32,
    effect1: u32,
    effect2: u32,
    random: u32,
) -> f64 {
    let inputs = Inputs {
        level,
        power,
        attack,
        defence,
        critical: critical != 0,
        same_type: same_type != 0,
        effect: [effect1, effect2],
        random,
    };
    without_rounding(&inputs).unwrap_or(f64::NAN)
}

#[cfg(test)]
mod tests {
    use super::{ui_cycles, ui_done};

    #[test]
    fn race_functions_agree() {
        for fast in [0, 1] {
            assert_eq!(ui_done(fast, 0), 0);
            for n in 1..=1000 {
                let end = ui_cycles(fast, n);
                assert_eq!((ui_done(fast, end - 1), ui_done(fast, end)), (n - 1, n));
            }
        }
    }
}
