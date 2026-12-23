//! Prints the bit-width table used in docs/notes.md: cargo run --bin widths
use damage_model::widths::{SIGNALS, bits_for, maxima};

fn main() {
    println!("| Value | Largest | Bits needed | Bits used |\n|---|---|---|---|");
    for (signal, max) in SIGNALS.iter().zip(maxima()) {
        println!("| {} | {} | {} | {} |", signal.name, max, bits_for(max), signal.bits);
    }
}
