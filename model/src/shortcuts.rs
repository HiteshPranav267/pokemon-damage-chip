//! Dividing by a fixed number without a divider.
//!
//! A divider is slow or big. But when the divisor never changes, multiplying by
//! "one over it" and dropping low bits gives the same answer, for a limited range.
//! Each function here is what the RTL does. tests/shortcuts.rs tries every input the
//! chip can produce, so the range is checked and not assumed.

/// x / 5 for x up to 400. 205 / 1024 is 0.20020, just above one fifth.
pub fn fifth(x: u32) -> u32 {
    (x * 205) >> 10
}

/// min(x / 50, 997) for any 23-bit x.
/// Anything above 16 bits is far over the cap (997 * 50 = 49,850), so it can be cut to
/// 65535 first. Then halve, and multiply by 5243 / 131072, just above 1 / 25.
pub fn fiftieth_capped(x: u32) -> u32 {
    let small = x.min(65_535);
    (((small >> 1) * 5243) >> 17).min(997)
}

/// n / 255 for n up to 5992 * 255. Since 1/255 = 1/256 + 1/256^2 + 1/256^3 + ..., two
/// additions of shifted copies are enough. The inner sum keeps its carry; the simpler
/// (m + (m >> 8) + (m >> 16)) >> 8 is wrong for 253 values in this range.
pub fn over_255(n: u32) -> u32 {
    let m = n + 1;
    let inner = m + (m >> 8);
    (m + (inner >> 8)) >> 8
}

/// x * effect / 10. The effects are 0, 5, 10 and 20, so this is only a shift.
pub fn type_effect(x: u32, effect: u32) -> u32 {
    match effect {
        0 => 0,
        5 => x >> 1,
        20 => x << 1,
        _ => x,
    }
}
