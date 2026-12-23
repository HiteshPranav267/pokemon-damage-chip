//! The cycle-by-cycle model must agree with the plain formula, and always take 122 cycles.
use damage_model::{Inputs, calculate, machine::*};

/// A tiny random number generator (xorshift), so the test needs no library.
struct Random(u32);
impl Random {
    fn range(&mut self, low: u32, high: u32) -> u32 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 17;
        self.0 ^= self.0 << 5;
        low + self.0 % (high - low + 1)
    }
}

#[test]
fn random_inputs_match_the_formula() {
    let mut r = Random(20_261_223);
    for _ in 0..500_000 {
        let top = if r.range(0, 1) == 0 { 255 } else { 999 };
        let i = Inputs {
            level: r.range(1, 100),
            power: r.range(0, 255),
            attack: r.range(1, top),
            defence: r.range(1, top),
            critical: r.range(0, 1) == 1,
            same_type: r.range(0, 1) == 1,
            effect: [[0, 5, 10, 20][r.range(0, 3) as usize], [5, 10, 20][r.range(0, 2) as usize]],
            random: r.range(217, 255),
        };
        let mut m = Machine::start(&i);
        let mut cycles = 0;
        while m.state != State::Done {
            m = m.clock(&i);
            cycles += 1;
            assert!(m.x < 1 << 23 && m.prod < 1 << 23 && m.rem < 256 && m.op < 256);
        }
        assert_eq!(cycles, 122);
        assert_eq!(m.damage(), calculate(&i).unwrap().after_random.quotient, "{i:?}");
    }
}
