//! Every reachable input of every shortcut, compared with real division.
use damage_model::shortcuts::*;

#[test]
fn fifth_is_exact() {
    for x in 0..=400 {
        assert_eq!(fifth(x), x / 5);
    }
}

#[test]
fn fiftieth_is_exact_for_all_23_bit_values() {
    for x in 0..1 << 23 {
        assert_eq!(fiftieth_capped(x), (x / 50).min(997));
    }
}

#[test]
fn over_255_is_exact() {
    for n in 0..=5992 * 255 {
        assert_eq!(over_255(n), n / 255, "n = {n}");
    }
}

#[test]
fn type_effect_is_only_a_shift() {
    for x in 0..=2996 {
        for effect in [0, 5, 10, 20] {
            assert_eq!(type_effect(x, effect), x * effect / 10);
        }
    }
}

/// Multiplying by 255 and dividing by 255 changes nothing. The chip uses this to "skip"
/// the random step for damage 0 and 1 without needing a separate path.
#[test]
fn random_255_is_a_skip() {
    for x in 0..=1 {
        assert_eq!(over_255(x * 255), x);
    }
}
