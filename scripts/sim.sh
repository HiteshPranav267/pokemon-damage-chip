#!/usr/bin/env bash
# Simulates both versions with Verilator against vectors from the Rust model.
# Usage (in Linux or WSL, from the project folder):  bash scripts/sim.sh [build folder]
# Needs verilator and cargo on the PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$(realpath -m "${1:-build/sim}")
mkdir -p "$OUT"
export CARGO_TARGET_DIR="$OUT/cargo"

(cd model && cargo build --release --quiet)
GEN="$CARGO_TARGET_DIR/release"
"$GEN/vectors" 1 0 > "$OUT/corners.txt"
"$GEN/vectors" 20261223 300000 > "$OUT/random_small.txt"
"$GEN/vectors" 424242 3000000 > "$OUT/random_fast.txt"

source scripts/build_tb.sh
build_tb rtl small "$OUT/small" & a=$!
build_tb rtl fast "$OUT/fast" & b=$!
wait $a; wait $b

run() {   # version, vector file, seed, stall percent
  "$OUT/$1/tb" +vectors="$OUT/$2.txt" +seed="$3" +stall="$4" > "$OUT/$1_$2_$3.log" 2>&1 \
    || { cat "$OUT/$1_$2_$3.log"; echo "FAILED: $*"; return 1; }
  echo "== $1, $2 vectors"; grep -vE '^- ' "$OUT/$1_$2_$3.log"
}
pids=()
run small corners 1 0 & pids+=($!)
run small corners 2 40 & pids+=($!)
run small random_small 4 30 & pids+=($!)
{ run fast corners 1 0; run fast corners 2 40; run fast random_fast 3 0; run fast random_fast 4 30; } & pids+=($!)
for p in "${pids[@]}"; do wait "$p"; done

echo "== small version, every register, every clock cycle, against model/src/machine.rs"
"$OUT/small/tb" +vectors="$OUT/random_small.txt" +trace=2000 > "$OUT/trace_all.txt"
grep "^T" "$OUT/trace_all.txt" > "$OUT/trace_rtl.txt"
"$GEN/machine_trace" "$OUT/random_small.txt" 2000 > "$OUT/trace_rust.txt"
cmp "$OUT/trace_rtl.txt" "$OUT/trace_rust.txt"
echo "$(wc -l < "$OUT/trace_rtl.txt") cycles are identical"
