//! Examples worked out on paper in docs/notes.md, plus the odd cases.
use damage_model::{Inputs, Outcome, calculate};

const START: Inputs = Inputs {
    level: 50, power: 80, attack: 120, defence: 100,
    critical: false, same_type: true, effect: [20, 10], random: 236,
};

fn outcome(i: Inputs) -> Outcome {
    calculate(&i).unwrap().outcome
}

#[test]
fn worked_example_step_by_step() {
    let t = calculate(&START).unwrap();
    assert_eq!(t.level_term, 22); // 100/5 + 2
    assert_eq!(t.times_power, 1760);
    assert_eq!(t.times_attack, 211_200);
    assert_eq!((t.over_defence.quotient, t.over_defence.remainder), (2112, 0));
    assert_eq!((t.over_fifty.quotient, t.over_fifty.remainder), (42, 12));
    assert_eq!(t.base, 44);
    assert_eq!(t.after_bonus, 66);
    assert_eq!(t.after_type[0].quotient, 132);
    assert_eq!(t.after_type[1].quotient, 132);
    // 132 * 236 = 31152 = 122 * 255 + 42
    assert_eq!((t.after_random.quotient, t.after_random.remainder), (122, 42));
    assert_eq!(t.outcome, Outcome::Hit(122));
}

#[test]
fn critical_doubles_level_not_damage() {
    let t = calculate(&Inputs { critical: true, ..START }).unwrap(); // ..START = copy the rest
    assert_eq!(t.level_term, 42); // 200/5 + 2, a bit less than twice 22
}

#[test]
fn cap_comes_before_plus_two() {
    let big = Inputs {
        level: 100, power: 255, attack: 255, defence: 1,
        same_type: false, effect: [10, 10], random: 255, ..START
    };
    let t = calculate(&big).unwrap();
    assert!(t.over_fifty.quotient > 997);
    assert_eq!((t.capped, t.base), (997, 999));
    assert_eq!(t.outcome, Outcome::Hit(999));
}

#[test]
fn both_stats_shrink_when_one_passes_255() {
    let t = calculate(&Inputs { attack: 255, defence: 255, ..START }).unwrap();
    assert!(!t.scaled);
    let t = calculate(&Inputs { attack: 256, defence: 103, ..START }).unwrap();
    assert_eq!((t.attack.quotient, t.defence.quotient), (64, 25));
    assert_eq!(t.defence.remainder, 3);
}

#[test]
fn tiny_stats_after_shrinking() {
    // The game bumps attack from 0 to 1. It does not do that for defence and hangs, so
    // the second half checks our own rule, not the game's behaviour.
    let t = calculate(&Inputs { attack: 3, defence: 300, ..START }).unwrap();
    assert_eq!((t.attack.quotient, t.attack_used), (0, 1));
    let t = calculate(&Inputs { attack: 300, defence: 3, ..START }).unwrap();
    assert_eq!((t.defence.quotient, t.defence_used), (0, 1));
}

#[test]
fn type_order_changes_the_answer() {
    // Level 5, power 20: (4 * 20 * 49 / 49) / 50 + 2 = 3, an odd number.
    let small = Inputs {
        level: 5, power: 20, attack: 49, defence: 49, same_type: false, random: 255, ..START
    };
    assert_eq!(outcome(Inputs { effect: [20, 5], ..small }), Outcome::Hit(3)); // 3, 6, 3
    assert_eq!(outcome(Inputs { effect: [5, 20], ..small }), Outcome::Hit(2)); // 3, 1, 2
}

#[test]
fn zero_damage_cases() {
    assert_eq!(outcome(Inputs { effect: [0, 20], ..START }), Outcome::Miss);
    assert_eq!(outcome(Inputs { power: 0, ..START }), Outcome::NoDamage);
    // Smallest base is 2. Halved twice: 2, 1, 0. That is a miss.
    let weak = Inputs {
        level: 1, power: 1, attack: 1, defence: 255, same_type: false, random: 217, ..START
    };
    assert_eq!(outcome(Inputs { effect: [5, 5], ..weak }), Outcome::Miss);
    // Damage 1 skips the random step. Otherwise 217/255 would round to 0.
    assert_eq!(outcome(Inputs { effect: [5, 10], ..weak }), Outcome::Hit(1));
}

#[test]
fn out_of_range_inputs_are_refused() {
    for bad in [
        Inputs { level: 0, ..START },
        Inputs { level: 101, ..START },
        Inputs { power: 256, ..START },
        Inputs { attack: 0, ..START },
        Inputs { defence: 1000, ..START },
        Inputs { effect: [20, 7], ..START },
        Inputs { random: 216, ..START },
        Inputs { random: 256, ..START },
    ] {
        assert!(calculate(&bad).is_err(), "accepted {bad:?}");
    }
}

/// The web page makes this claim in one of its examples.
#[test]
fn one_point_of_attack_can_add_three_damage() {
    let i = Inputs { defence: 103, same_type: false, effect: [10, 10], random: 255, ..START };
    assert_eq!(outcome(Inputs { attack: 255, ..i }), Outcome::Hit(89));
    assert_eq!(outcome(Inputs { attack: 256, ..i }), Outcome::Hit(92));
}
