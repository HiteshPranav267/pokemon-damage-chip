//! Generation 1 damage formula, with the same integer rounding as the original game.
//!
//! Checked against the pret/pokered disassembly, commit 1982c0c7c5fee5ce28c6e3406cca1f4dc6b2b9c7,
//! file engine/battle/core.asm. The routine names are given next to each step.
//! No code is copied from there: this is a fresh description of the same arithmetic.

pub mod wasm;

/// The largest value allowed before the final "+ 2".
pub const CAP: u32 = 997;

/// What a hardware divider gives back: the answer and what was left over.
/// `derive` asks the compiler to write common functions for us. In C++ terms:
/// Clone/Copy = copy constructor, PartialEq = operator==, Debug = printable,
/// Default = every field starts at 0.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Div {
    pub quotient: u32,
    pub remainder: u32,
}

/// Whole-number division. The remainder is what the rounding throws away.
fn divide(n: u32, d: u32) -> Div {
    Div { quotient: n / d, remainder: n % d }
}

/// Everything the block needs to work out one hit.
#[derive(Clone, Copy, Debug)]
pub struct Inputs {
    pub level: u32,   // 1 to 100
    pub power: u32,   // 0 to 255
    pub attack: u32,  // 1 to 999 (use Special for special moves)
    pub defence: u32, // 1 to 999 (use Special for special moves)
    pub critical: bool,
    pub same_type: bool,
    /// Effect on each of the target's types, times ten: 0, 5, 10 or 20.
    /// They are applied in this order, and the order can change the answer.
    pub effect: [u32; 2],
    pub random: u32, // 217 to 255
}

/// How the calculation ended. A Rust enum can carry data (here the damage),
/// like std::variant in C++.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Outcome {
    Hit(u32),
    /// Type effectiveness brought the damage to 0, which the game treats as a miss.
    Miss,
    /// The move has no power, so nothing is calculated.
    NoDamage,
    /// Scaling turned defence into 0. The real game divides by zero and hangs.
    Freeze,
}

/// The value after every step, so tests and the web page can look inside.
/// If the calculation stops early, the steps not reached stay at 0.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Trace {
    pub scaled: bool,
    pub attack: Div,
    pub attack_used: u32,
    pub defence: Div,
    pub level_used: u32,
    pub level_fifth: Div,
    pub level_term: u32,
    pub times_power: u32,
    pub times_attack: u32,
    pub over_defence: Div,
    pub over_fifty: Div,
    pub capped: u32,
    pub base: u32,
    pub bonus: Div,
    pub after_bonus: u32,
    pub after_type: [Div; 2],
    pub after_random: Div,
    pub outcome: Outcome,
}

/// Checks the ranges, then runs the formula.
/// `Result` is "a value or an error". C++ would throw an exception or return an
/// error code; here the caller cannot reach the value without handling the error.
/// `&Inputs` is like `const Inputs&` in C++.
pub fn calculate(i: &Inputs) -> Result<Trace, &'static str> {
    if !(1..=100).contains(&i.level) {
        return Err("level must be 1 to 100");
    }
    if i.power > 255 {
        return Err("power must be 0 to 255");
    }
    if !(1..=999).contains(&i.attack) || !(1..=999).contains(&i.defence) {
        return Err("attack and defence must be 1 to 999");
    }
    if !i.effect.iter().all(|e| [0, 5, 10, 20].contains(e)) {
        return Err("each type effect must be 0, 5, 10 or 20");
    }
    if !(217..=255).contains(&i.random) {
        return Err("random must be 217 to 255");
    }
    Ok(run(i))
}

fn run(i: &Inputs) -> Trace {
    let mut t = Trace {
        scaled: false,
        attack: Div::default(),
        attack_used: 0,
        defence: Div::default(),
        level_used: 0,
        level_fifth: Div::default(),
        level_term: 0,
        times_power: 0,
        times_attack: 0,
        over_defence: Div::default(),
        over_fifty: Div::default(),
        capped: 0,
        base: 0,
        bonus: Div::default(),
        after_bonus: 0,
        after_type: [Div::default(); 2],
        after_random: Div::default(),
        outcome: Outcome::NoDamage,
    };
    if i.power == 0 {
        return t;
    }

    // 1. Stats must fit in one byte (GetDamageVarsForPlayerAttack, .scaleStats).
    //    If EITHER is above 255, BOTH are divided by 4.
    t.scaled = i.attack > 255 || i.defence > 255;
    let shrink = if t.scaled { 4 } else { 1 };
    t.attack = divide(i.attack, shrink);
    t.defence = divide(i.defence, shrink);
    t.attack_used = t.attack.quotient.max(1); // attack is rescued from 0, defence is not

    // 2. Level part. A critical hit doubles the level (same routine, .next).
    t.level_used = if i.critical { 2 * i.level } else { i.level };
    t.level_fifth = divide(2 * t.level_used, 5);
    t.level_term = t.level_fifth.quotient + 2;

    // 3. The big product, then two divisions (CalculateDamage).
    t.times_power = t.level_term * i.power;
    t.times_attack = t.times_power * t.attack_used;
    if t.defence.quotient == 0 {
        t.outcome = Outcome::Freeze;
        return t;
    }
    t.over_defence = divide(t.times_attack, t.defence.quotient);
    t.over_fifty = divide(t.over_defence.quotient, 50);

    // 4. Cap first, then add 2. So the base is always 2 to 999.
    t.capped = t.over_fifty.quotient.min(CAP);
    t.base = t.capped + 2;

    // 5. Same-type bonus: add half, rounded down (AdjustDamageForMoveType).
    if i.same_type {
        t.bonus = divide(t.base, 2);
    }
    t.after_bonus = t.base + t.bonus.quotient;

    // 6. One multiply and one divide for EACH of the target's types.
    let mut damage = t.after_bonus;
    for n in 0..2 {
        t.after_type[n] = divide(damage * i.effect[n], 10);
        damage = t.after_type[n].quotient;
    }

    // 7. Random factor (RandomizeDamage). Damage of 0 or 1 skips this step.
    t.after_random = if damage > 1 {
        divide(damage * i.random, 255)
    } else {
        Div { quotient: damage, remainder: 0 }
    };

    t.outcome = match t.after_random.quotient {
        0 => Outcome::Miss,
        d => Outcome::Hit(d),
    };
    t
}
