//! Checks the claim that one corner input gives the largest value everywhere.
use damage_model::{Inputs, calculate, widths::*};

#[test]
fn widths_fit_exactly() {
    for (signal, max) in SIGNALS.iter().zip(maxima()) {
        assert_eq!(signal.bits, bits_for(max), "{}", signal.name);
    }
}

/// Every level, critical, power and one-byte attack, with defence 1. A larger defence can
/// only make the later values smaller. The steps after the cap are covered by
/// every_final_stage in exhaustive.rs, which finds the same maximum of 5992.
#[test]
fn nothing_beats_the_corner() {
    let max = maxima();
    for level in 1..=100 {
        for critical in [false, true] {
            for power in 1..=255 {
                for attack in 1..=255 {
                    let i = Inputs { level, critical, power, attack, ..LARGEST };
                    let t = calculate(&i).unwrap();
                    for (signal, max) in SIGNALS.iter().zip(&max) {
                        assert!((signal.read)(&t) <= *max, "{} at {i:?}", signal.name);
                    }
                }
            }
        }
    }
}
