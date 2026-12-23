//! Tests that try every value, for the parts small enough to allow it.
use damage_model::{Inputs, Outcome, calculate};

const PLAIN: Inputs = Inputs {
    level: 50, power: 80, attack: 100, defence: 100,
    critical: false, same_type: false, effect: [10, 10], random: 255,
};

/// All 999 x 999 pairs of stats.
#[test]
fn every_stat_pair() {
    let mut freezes = 0;
    for attack in 1..=999 {
        for defence in 1..=999 {
            let t = calculate(&Inputs { attack, defence, ..PLAIN }).unwrap();
            assert!((1..=255).contains(&t.attack_used)); // fits in one byte
            assert!(t.defence.quotient <= 255);
            // The game hangs exactly when defence is 1 to 3 and attack forces scaling.
            let expect_freeze = defence < 4 && attack > 255;
            assert_eq!(t.outcome == Outcome::Freeze, expect_freeze);
            freezes += expect_freeze as u32;
        }
    }
    assert_eq!(freezes, 3 * 744); // defence 1, 2, 3 with attack 256 to 999
}

/// Every setting of the steps after "+ 2", for every base value 2 to 999.
#[test]
fn every_final_stage() {
    let mut bases_seen = 0;
    let mut largest = 0;
    for base in 2..=999 {
        // Find some inputs that produce this base value.
        let start = inputs_giving(base);
        bases_seen += 1;
        for same_type in [false, true] {
            for e1 in [0, 5, 10, 20] {
                for e2 in [0, 5, 10, 20] {
                    let mut previous = 0;
                    for random in 217..=255 {
                        let i = Inputs { same_type, effect: [e1, e2], random, ..start };
                        let t = calculate(&i).unwrap();
                        assert_eq!(t.base, base);
                        // Rebuild each numerator from quotient and remainder.
                        let (a, b) = (t.after_type[0], t.after_type[1]);
                        assert_eq!(a.quotient * 10 + a.remainder, t.after_bonus * e1);
                        assert_eq!(b.quotient * 10 + b.remainder, a.quotient * e2);
                        let last = t.after_random;
                        if b.quotient > 1 {
                            assert_eq!(last.quotient * 255 + last.remainder, b.quotient * random);
                            assert!(last.remainder < 255);
                        } else {
                            assert_eq!(last.quotient, b.quotient);
                        }
                        // A bigger random value never does less damage.
                        assert!(last.quotient >= previous);
                        previous = last.quotient;
                        largest = largest.max(last.quotient);
                    }
                }
            }
        }
    }
    assert_eq!(bases_seen, 998);
    assert_eq!(largest, 5992); // (999 + 499) * 2 * 2, so 13 bits are enough
}

/// Finds inputs whose base damage is exactly `base`, by plain search.
/// Defence is the outer loop because 50 alone cannot reach every large base.
fn inputs_giving(base: u32) -> Inputs {
    for defence in (1..=50).rev() {
        for power in 1..=255 {
            for attack in 1..=255 {
                let i = Inputs { level: 100, power, attack, defence, ..PLAIN };
                if calculate(&i).unwrap().base == base {
                    return i;
                }
            }
        }
    }
    panic!("no inputs found for base {base}");
}
