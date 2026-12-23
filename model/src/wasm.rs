//! Functions the web page can call. Only plain numbers cross the boundary.
//! `extern "C"` and `no_mangle` do the same job as extern "C" in C++: the function
//! keeps its plain name, so JavaScript can find it.
//!
//! The page asks for one number at a time. Each call runs the whole model again,
//! which is wasteful but means there is no stored state to go wrong.

use crate::{Div, Inputs, Outcome, Trace, calculate};

/// `field` picks which number to return. The page has the same list, in the same order.
fn pick(t: &Trace, field: u32) -> u32 {
    let q = |d: Div| d.quotient;
    let r = |d: Div| d.remainder;
    match field {
        0 => match t.outcome {
            Outcome::Hit(_) => 0,
            Outcome::Miss => 1,
            Outcome::NoDamage => 2,
            Outcome::Freeze => 3,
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
