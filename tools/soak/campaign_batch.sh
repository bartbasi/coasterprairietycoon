#!/bin/bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# Plays campaign parks one after the other with tools/soak/campaign_run.gd, each
# run through scripts/cpu.sh. A run cut short by its time limit goes on from
# the park it saved at the last year end.
#   COPY=<project folder> OUT=<log folder> [LIMIT=3000] [SECONDS_PER_RUN=95] [RESUME=1, go on from the saved park] [MONTHS=N, the month to play until] tools/soak/campaign_batch.sh BOT SEED park1 park2 ...
# Run it from the repo root. COPY is the folder to run in (a copy of a snapshot,
# so the working tree can change meanwhile). One log file per park:
#   OUT/campaign-<park>-s<seed>-<bot>.txt
BOT="$1"; SEED="$2"; shift 2
LIMIT="${LIMIT:-3000}"
for P in "$@"; do
  LOG="$OUT/campaign-$P-s$SEED-$BOT.txt"
  SLOT="qa_camp_${SEED}"
  : > "$LOG"
  ARGS="--scenario=$P --seed=$SEED --bot=$BOT --save=$SLOT"
  [ -n "$RESUME" ] && ARGS="$ARGS --load=$SLOT"
  [ -n "$SECONDS_PER_RUN" ] && ARGS="$ARGS --seconds=$SECONDS_PER_RUN"
  [ -n "$MONTHS" ] && ARGS="$ARGS --until=$MONTHS"
  TRY=0
  WAITS=0
  PAUSES=0
  while [ "$TRY" -lt 6 ]; do
    bash scripts/cpu.sh "$LIMIT" --path "$COPY" --script res://tools/soak/campaign_run.gd -- $ARGS >> "$LOG" 2>&1
    CODE=$?
    # 75: every place of scripts/cpu.sh stayed taken; ask again.
    # 3: the run paused itself (SECONDS_PER_RUN); go on from its save.
    if [ "$CODE" -eq 3 ]; then PAUSES=$((PAUSES + 1)); [ "$PAUSES" -lt 1000 ] && { ARGS="--scenario=$P --seed=$SEED --bot=$BOT --save=$SLOT --load=$SLOT --seconds=$SECONDS_PER_RUN"; [ -n "$MONTHS" ] && ARGS="$ARGS --until=$MONTHS"; continue; }; fi
    if [ "$CODE" -eq 75 ]; then WAITS=$((WAITS + 1)); [ "$WAITS" -lt 40 ] && continue; fi
    if grep -q "^END" "$LOG" || [ "$CODE" -ne 124 ]; then break; fi
    TRY=$((TRY + 1))
    echo "-- cut by the time limit, going on from the last save" >> "$LOG"
    ARGS="--scenario=$P --seed=$SEED --bot=$BOT --save=$SLOT --load=$SLOT"
    [ -n "$MONTHS" ] && ARGS="$ARGS --until=$MONTHS"
  done
  echo "exit $CODE" >> "$LOG"
done
