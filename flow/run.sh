#!/usr/bin/env bash
# Takes one version from SystemVerilog to GDS with LibreLane, in Docker.
# Usage (Git Bash on Windows, or Linux):
#   bash flow/run.sh small|fast <run folder outside the repo> [extra librelane options]
#
# The SKY130 cell library and factory rules (the PDK) are kept in the Docker volume
# "ece-pdk". LibreLane downloads them by itself if the volume is empty.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=$1; mkdir -p "$2"; RUNS=$(cd "$2" && (pwd -W 2> /dev/null || pwd)); shift 2
# Remove the old run first, so stale results can never be read as new ones.
rm -rf "$RUNS/rtl" "$RUNS/flow" "$RUNS/runs/$VERSION"; cp -r rtl flow "$RUNS/"

export MSYS_NO_PATHCONV=1      # stops Git Bash from rewriting /work and /pdk
# The fixed container name works as a lock: Docker refuses to create a second one, so only
# one place-and-route job runs at a time.
until docker create --rm --name ece-heavy --memory 4g --cpus 4 \
  -v ece-pdk:/pdk -v "$RUNS:/work" -w /work ghcr.io/librelane/librelane:3.0.19 \
  librelane --pdk-root /pdk --pdk sky130A -j 4 --design-dir /work --run-tag "$VERSION" \
  --overwrite "$@" "flow/$VERSION.yaml" > /dev/null 2> "$RUNS/lock.log"
do
  grep -q 'already in use' "$RUNS/lock.log" || { cat "$RUNS/lock.log"; exit 1; }
  sleep 0.3
done
# A repair step can loop forever, so give up after 40 minutes. This container is ours.
timeout 40m docker start --attach ece-heavy || { docker stop ece-heavy > /dev/null 2>&1; exit 1; }
