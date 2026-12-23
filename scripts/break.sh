#!/usr/bin/env bash
# Tests the testbench: plants each mistake from broken_designs.txt in a copy of the RTL
# and expects the simulation to fail. Prints which vectors noticed it. One set is enough:
# some mistakes only show in the corner cases, and that is why there is a corner set.
# Run scripts/sim.sh first, it makes the vectors.
# Usage: bash scripts/break.sh [the same build folder as sim.sh]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$(realpath -m "${1:-build/sim}")
source scripts/build_tb.sh
head -n 20000 "$OUT/random_small.txt" > "$OUT/random_short.txt"

try() {   # number, name, file, version, old text, new text
  local dir="$OUT/broken/$1_$4" text
  rm -rf "$dir"; mkdir -p "$dir"; cp -r rtl "$dir/rtl"
  text=$(cat "rtl/$3")
  if [[ "$text" != *"$5"* ]]; then echo "PATTERN NOT FOUND: $2"; return 1; fi
  printf '%s\n' "${text/"$5"/"$6"}" > "$dir/rtl/$3"     # quotes make it literal text
  build_tb "$dir/rtl" "$4" "$dir/obj" || return 1
  local vectors caught="" missed=""
  for vectors in corners random_short; do
    if "$dir/obj/tb" +vectors="$OUT/$vectors.txt" +seed=5 +stall=30 > "$dir/$vectors.log" 2>&1
    then missed+=" $vectors"; else caught+=" $vectors"; fi
  done
  echo "$2 [$4]: caught by:${caught:- NOTHING}${missed:+, missed by:$missed}"
  [ -n "$caught" ]
}

number=0; pids=()
while IFS='~' read -r name file which old new; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  number=$((number + 1))
  versions=$which; [ "$which" = both ] && versions="small fast"
  for v in $versions; do
    try "$number" "$name" "$file" "$v" "$(printf '%b' "$old")" "$(printf '%b' "$new")" & pids+=($!)
    if (( ${#pids[@]} % 2 == 0 )); then wait "${pids[-1]}" "${pids[-2]}" || true; fi
  done
done < scripts/broken_designs.txt
bad=0; for p in "${pids[@]}"; do wait "$p" || bad=1; done
if [ $bad = 0 ]; then echo "every planted mistake was caught"; else echo "SOME WERE MISSED"; exit 1; fi
