#!/usr/bin/env bash
# Copies the reports worth keeping, and the layout pictures, from a run into the repo.
# Usage: bash flow/collect.sh <run folder>
set -euo pipefail
cd "$(dirname "$0")/.."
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
  cp "$run"/final/render/*.png "$out/layout.png"
  # Warnings without the endless repeats.
  sort "$run/warning.log" | uniq -c | sort -rn | head -40 > "$out/warnings.txt"
done
sha256sum rtl/*.sv > reports/rtl.sha256      # the exact RTL these reports belong to
