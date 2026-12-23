#!/usr/bin/env bash
# Copies the reports worth keeping, and the layout pictures, from a run into the repo.
# Usage: bash flow/collect.sh <run folder>
set -euo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1; RUNS=$(cd "$1" && (pwd -W 2> /dev/null || pwd))
for v in small fast; do
  run="$1/runs/$v"; out="reports/$v"
  rm -rf "$out"; mkdir -p "$out" ui/img
  cp "$run/final/metrics.json" "$out/"
  cp "$run"/*-openroad-stapostpnr/summary.rpt "$out/timing_summary.rpt"
  cp "$run"/*-misc-reportmanufacturability/manufacturability.rpt "$out/"
  # The checks at the slowest corner: slew, capacitance and fanout limits.
  cp "$run"/*-openroad-stapostpnr/max_ss_100C_1v60/checks.rpt "$out/checks_max_ss.rpt"
  # Only the single worst path, the full list is several megabytes.
  awk '/^Startpoint/ {n++} n == 1' "$run"/*-openroad-stapostpnr/max_ss_100C_1v60/max.rpt \
    > "$out/worst_setup_path.rpt"
  # Our own picture of the GDS (see render.py for why), and the page shows the same one.
  cp "$run/final/gds/damage_$v.gds" flow/render.py "$1/"
  docker run --rm --memory 2g -v "$RUNS:/work" -w /work ghcr.io/librelane/librelane:3.0.19 \
    python3 render.py "damage_$v.gds" "$v.png" 1000 2> /dev/null
  cp "$1/$v.png" "$out/layout.png"; cp "$1/$v.png" "ui/img/$v.png"
  # Warnings without the endless repeats.
  sed -E "s/pin [^ ]+ in net [^ ]+/pin ... in net .../" "$run/warning.log" | sort | uniq -c | sort -rn > "$out/warnings.txt"
done
sha256sum rtl/*.sv > reports/rtl.sha256      # the exact RTL these reports belong to
