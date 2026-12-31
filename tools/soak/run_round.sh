#!/bin/bash
# Runs the soak on a list of parks, one Godot at a time, and collects the
# RESULT and PROBLEM lines in one file.
#   tools/soak/run_round.sh MONTHS SEED [scenario ...]
# With no scenario, every file in data/scenarios/ is played. Run it from the
# repo root (or the scratch copy). Output: docs/soak/round-MONTHSm-sSEED.txt
MONTHS="${1:-3}"
SEED="${2:-1}"
shift 2
LIST="$@"
if [ -z "$LIST" ]; then
  LIST=$(ls data/scenarios/*.json | sed 's#.*/##; s#\.json$##')
fi
OUT="docs/soak/round-${MONTHS}m-s${SEED}.txt"
mkdir -p docs/soak
: > "$OUT"
for S in $LIST; do
  echo "== $S" | tee -a "$OUT"
  timeout 1500 godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario="$S" --seed="$SEED" --months="$MONTHS" --quiet 2>&1 \
    | grep -E "^(RESULT|PROBLEM|  again|engine error|SCRIPT ERROR|ERROR|No scenario|Could not)" | tee -a "$OUT"
  echo "exit ${PIPESTATUS[0]}" >> "$OUT"
done
