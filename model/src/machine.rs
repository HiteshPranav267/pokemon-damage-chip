//! The small version of the chip, one clock cycle at a time.
//!
//! It has one multiplier that handles 1 bit per cycle and one divider that produces
//! 1 bit per cycle. Seven operations take turns on them. This file has the same
//! registers as rtl/damage_small.sv and is compared with it cycle by cycle.

use crate::Inputs;

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum State {
    Idle,
    Mul,
    Div,
    Load,
    Finish,
    Done,
}

/// What each step does. The number is the step counter in the RTL.
pub const STEPS: [&str; 7] = [
    "2 x level / 5", "x power", "x attack", "/ defence", "/ 50", "x random", "/ 255",
];

/// Every register in the design. Vec-free and Copy, so one assignment copies the lot.
#[derive(Clone, Copy, Debug)]
pub struct Machine {
    pub state: State,
    pub step: u32,  // 3 bits
    pub count: u32, // 5 bits, counts down
    pub x: u32,     // 23 bits: the value being worked on
    pub prod: u32,  // 23 bits: the product being built
    pub rem: u32,   // 8 bits: the running remainder
    pub op: u32,    // 8 bits: what we multiply or divide by
}

impl Machine {
    /// The registers just after the inputs are accepted.
    pub fn start(i: &Inputs) -> Machine {
        let level = if i.critical { 2 * i.level } else { i.level };
        Machine { state: State::Div, step: 0, count: 22, x: 2 * level, prod: 0, rem: 0, op: 5 }
    }

    /// One rising clock edge. `self` is the old state, the return value is the new one,
    /// just like `<=` in SystemVerilog: everything on the right is the old value.
    pub fn clock(self, i: &Inputs) -> Machine {
        let mut n = self;
        match self.state {
            // Long division in binary: bring down a bit, subtract if it fits.
            State::Div => {
                let (brought_down, fits) = self.division_line();
                n.rem = if fits { brought_down - self.op } else { brought_down };
                n.x = ((self.x << 1) & 0x7F_FFFF) | fits as u32;
                self.count_down(&mut n);
            }
            // Long multiplication in binary, top bit first: double, add x if the bit is 1.
            State::Mul => {
                let add = if self.op & 0x80 != 0 { self.x } else { 0 };
                n.prod = (self.prod << 1) + add;
                n.op = (self.op << 1) & 0xFF;
                self.count_down(&mut n);
            }
            State::Load => self.load_next(&mut n, i),
            State::Finish => {
                let damage = crate::finish(self.x, i);
                n.step = 5;
                n.x = damage;
                n.op = if damage > 1 { i.random } else { 255 };
                n.count = 7;
                n.state = State::Mul;
            }
            State::Idle | State::Done => {}
        }
        n
    }

    /// One line of the long division: the number after bringing down a bit, and whether
    /// the divisor fits into it. That "fits" is the next bit of the answer.
    pub fn division_line(self) -> (u32, bool) {
        let brought_down = (self.rem << 1) | (self.x >> 22);
        (brought_down, brought_down >= self.op)
    }

    fn count_down(self, n: &mut Machine) {
        if self.count == 0 {
            n.state = if self.step == 6 { State::Done } else { State::Load };
        } else {
            n.count = self.count - 1;
        }
    }

    /// Between operations: tidy up the last result and set up the next one.
    fn load_next(self, n: &mut Machine, i: &Inputs) {
        let (attack, defence) = crate::stats_in_a_byte(i.attack, i.defence);
        n.prod = 0;
        n.rem = 0;
        n.count = 22;
        if self.step == 4 {
            // The cap gets a cycle of its own, to keep the longest path short.
            n.state = State::Finish;
            n.x = self.x.min(crate::CAP);
            return;
        }
        n.step = self.step + 1;
        (n.state, n.x, n.op) = match self.step {
            0 => (State::Mul, self.x + 2, i.power),
            1 => (State::Mul, self.prod, attack),
            2 => (State::Div, self.prod, defence),
            3 => (State::Div, self.x, 50),
            _ => (State::Div, self.prod, 255),
        };
        if n.state == State::Mul {
            n.count = 7;
        }
    }

    /// The answer, valid when `state` is Done.
    pub fn damage(self) -> u32 {
        self.x
    }
}
