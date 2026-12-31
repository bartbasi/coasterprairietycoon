#!/bin/bash
# One long soak split into runs of a few game months each, one Godot at a time.
# Each run loads the park the run before saved, so each ends within minutes.
#   [LIMIT=118] [EXTRA=--prosper] tools/soak/run_long.sh SCENARIO SEED TOTAL_MONTHS [SEGMENT_MONTHS]
# LIMIT is the time limit of each run in seconds, passed to scripts/cpu.sh (118
# or less uses the quick place). EXTRA is added to every soak_run call.
# MONTH_LINES=1 also keeps the line of every month.
# NO_RESUME=1 leaves out the random save, load and play-on checks.
# KEEP=1 saves the park at the end too (so START can pick it up later).
# START=15 picks up an earlier run that stopped after 15 months (its saved park is
# in the same slot) and appends to its output file.
# Output: docs/soak/long-SCENARIO-sSEED-TOTALm.txt (the RESULT and PROBLEM lines
# of every run). Run it from the repo root (or the scratch copy).
SCEN="$1"
SEED="${2:-1}"
TOTAL="${3:-60}"
SEG="${4:-12}"
SLOT="qa_long_${SEED}"
OUT="docs/soak/long-${SCEN}-s${SEED}-${TOTAL}m.txt"
mkdir -p docs/soak
DONE="${START:-0}"
FIRST=1
if [ "$DONE" -gt 0 ]; then FIRST=0; else : > "$OUT"; fi
while [ "$DONE" -lt "$TOTAL" ]; do
  STEP=$SEG
  if [ $((DONE + STEP)) -gt "$TOTAL" ]; then STEP=$((TOTAL - DONE)); fi
  ARGS="--scenario=$SCEN --seed=$SEED --months=$STEP $EXTRA"
  if [ -n "$NO_RESUME" ]; then ARGS="$ARGS --no-resume"; fi
  if [ -z "$MONTH_LINES" ]; then ARGS="$ARGS --quiet"; fi
  if [ "$FIRST" -eq 0 ]; then ARGS="$ARGS --load=$SLOT"; fi
  if [ $((DONE + STEP)) -lt "$TOTAL" ]; then ARGS="$ARGS --save=$SLOT"; elif [ -n "$KEEP" ]; then ARGS="$ARGS --save=$SLOT"; else ARGS="$ARGS --drop-load"; fi
  echo "== months $DONE to $((DONE + STEP))" | tee -a "$OUT"
  bash scripts/cpu.sh "${LIMIT:-1700}" --path . --script res://tools/soak/soak_run.gd -- $ARGS 2>&1 \
    | grep -E "^(RESULT|PROBLEM|  again|engine error|SCRIPT ERROR|ERROR|No scenario|Could not|y[0-9]+ m[0-9]+:|    parts of a tick|HASH )" | tee -a "$OUT"
  CODE=${PIPESTATUS[0]}
  echo "exit $CODE" >> "$OUT"
  if [ "$CODE" -ge 2 ]; then echo "stopped: exit $CODE" | tee -a "$OUT"; break; fi
  DONE=$((DONE + STEP))
  FIRST=0
done
