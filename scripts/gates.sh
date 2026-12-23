#!/usr/bin/env bash
# Synthesises both versions to plain gates with Yosys and runs the same testbench on the
# result. This checks that Yosys understood the SystemVerilog the way Verilator did.
# Run scripts/sim.sh first, it makes the vectors.
# Usage: bash scripts/gates.sh [the same build folder as sim.sh]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$(realpath -m "${1:-build/sim}")
source scripts/build_tb.sh
for v in small fast; do
  mkdir -p "$OUT/gates_$v"
  yosys -q -l "$OUT/gates_$v.yosys.log" -p "
    read_verilog -sv rtl/prepare.sv rtl/finish.sv rtl/div_step.sv rtl/answer_fifo.sv rtl/damage_$v.sv
    synth -flatten -top damage_$v
    check -assert
    select -assert-none t:\$_DLATCH*
    tee -o $OUT/gates_$v.stat stat
    write_verilog -noattr $OUT/gates_$v/netlist.sv"
  if grep -i 'out of bounds' "$OUT/gates_$v.yosys.log"; then exit 1; fi
  build_tb "$OUT/gates_$v" "$v" "$OUT/gates_${v}_obj" "+define+GATES"
  echo "== $v: $(grep -E '^ +[0-9]+ +cells' "$OUT/gates_$v.stat" | tail -1) before mapping to SKY130"
  for set in corners random_short; do
    "$OUT/gates_${v}_obj/tb" +vectors="$OUT/$set.txt" +seed=6 +stall=30 > "$OUT/gates_$v.log" 2>&1 \
      || { cat "$OUT/gates_$v.log"; exit 1; }
    grep -E 'sent|PASS' "$OUT/gates_$v.log"
  done
done
