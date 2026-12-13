#!/bin/bash
# On-foot difficulty sweep with the playtest bot (godot/src/onfoot/foot_bot.gd).
# Reads one set of flags per line on stdin, runs them 4 at a time headless
# and appends one JSON line per run to the output file. Example:
#   echo "--derelict --g-type vault --g-foe guard --g-tier 1 --g-seed 3" | tools/foot_sweep.sh /tmp/runs.jsonl
# Set GD to run a copy of the project (so you can keep editing while it runs).
OUT=${1:-/tmp/foot_sweep.jsonl}
GD=${GD:-$(cd "$(dirname "$0")/../godot" && pwd)}
export OUT GD
run() { timeout 200 godot --headless --fixed-fps 60 --path "$GD" -- --fresh --no-loading $1 --foot-bot --foot-bot-quit --foot-bot-out "$OUT" > /dev/null 2>&1 || echo "FAIL $1" >> "$OUT.fail"; }
export -f run
xargs -P 4 -I{} bash -c 'run "{}"'
