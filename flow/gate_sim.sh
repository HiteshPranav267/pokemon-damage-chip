#!/usr/bin/env bash
# Simulates the finished, routed netlists with the real SKY130 cell models, in Icarus
# Verilog. Icarus also knows "unknown" (X) values, so it would show a register that is
# used before it has been loaded. Cell delays are not modelled: timing is OpenSTA's job.
#
# Usage, in Linux or WSL:  bash flow/gate_sim.sh <run folder> <cell model folder> <sim folder>
#   run folder         the one given to flow/run.sh
#   cell model folder  has primitives.v and sky130_fd_sc_hd.v from the PDK
#   sim folder         the one given to scripts/sim.sh, for its vectors
set -euo pipefail
cd "$(dirname "$0")/.."
RUNS=$1; CELLS=$2; SIM=$3
run() {   # version, vector file, how many (spread over the file), stall percent
  local netlist="$RUNS/runs/$1/final/nl/damage_$1.nl.v" out="$SIM/routed_$1_$2" define="" step
  if [ "$1" = fast ]; then define="-DFAST"; fi
  step=$(( $(wc -l < "$SIM/$2.txt") / $3 ))
  awk -v s="$step" 'NR % s == 0' "$SIM/$2.txt" > "$out.txt"
  iverilog -g2012 -DGATES -DFUNCTIONAL -DUNIT_DELAY='#1' $define -s tb_damage -o "$out.vvp" \
    "$CELLS/primitives.v" "$CELLS/sky130_fd_sc_hd.v" "$netlist" tb/tb_damage.sv
  vvp "$out.vvp" +vectors="$out.txt" +seed=8 +stall="$4" > "$out.log" || { cat "$out.log"; return 1; }
  grep -q '^PASS' "$out.log"
  echo "routed $1, $2: $(head -1 "$out.log"), PASS"
}
run small corners 4000 20 & a=$!
run small random_small 4000 20 & b=$!
wait $a; wait $b
run fast corners 20000 20 & a=$!
run fast random_fast 20000 20 & b=$!
wait $a; wait $b
