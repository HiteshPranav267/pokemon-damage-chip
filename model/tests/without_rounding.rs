//! The "keep every fraction" version, used by the page to show what rounding changed.
use damage_model::{Inputs, Outcome, calculate, without_rounding};

const START: Inputs = Inputs {
    level: 50, power: 80, attack: 120, defence: 100,
    critical: false, same_type: true, effect: [20, 10], random: 236,
};

fn close(a: f64, b: f64) -> bool {
    (a - b).abs() < 0.001
}

/// 22 x 80 x 120 / 100 / 50 = 42.24, + 2 = 44.24, x 1.5 = 66.36, x 2 = 132.72,
/// x 236 / 255 = 122.8311. The real answer is 122.
#[test]
fn worked_example() {
    assert!(close(without_rounding(&START).unwrap(), 122.8311));
}

/// Rounding does not always cost damage. Dropping a remainder from defence adds some.
/// 22 x 80 x 256 / 103 / 50 + 2 = 89.4874, and the real answer is 92.
#[test]
fn rounding_defence_can_add_damage() {
    let i = Inputs { attack: 256, defence: 103, same_type: false, effect: [10, 10], random: 255, ..START };
    assert!(close(without_rounding(&i).unwrap(), 89.4874));
    assert_eq!(calculate(&i).unwrap().outcome, Outcome::Hit(92));
}

/// Without the division by 4, every other step only drops something.
#[test]
fn small_stats_never_gain() {
    for attack in 1..=255 {
        for defence in 1..=255 {
            for random in [217, 236, 255] {
                let i = Inputs { attack, defence, random, ..START };
                let real = calculate(&i).unwrap().after_random.quotient as f64;
                assert!(real <= without_rounding(&i).unwrap() + 1e-9);
            }
        }
    }
}

#[test]
fn zero_power_and_refused_inputs() {
    assert_eq!(without_rounding(&Inputs { power: 0, ..START }), Ok(0.0));
    assert!(without_rounding(&Inputs { level: 0, ..START }).is_err());
}
