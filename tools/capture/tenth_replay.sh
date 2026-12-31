#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# Runs the tenth QA round replay bot (tools/capture/tenth_replay.gd) on a fresh install:
# the user folder is a new empty one. Usage, from the repo root (or a copy of a commit):
#   bash tools/capture/tenth_replay.sh window 900 --park=s00 --part=tutorial
# The log goes to FR_LOG (default tenth_replay.log in the temp folder).
set -u
mode="${1:-window}"; limit="${2:-900}"; shift 2 2>/dev/null || true
home="${FR_HOME:-${TEMP:-/tmp}/coaster_tenth_replay}"
rm -rf "${home:?}/appdata"
mkdir -p "$home/appdata"
export APPDATA="$(cygpath -w "$home/appdata" 2>/dev/null || echo "$home/appdata")"
log="${FR_LOG:-$home/tenth_replay.log}"
for try in 1 2 3 4 5 6; do
	if [ "$mode" = "headless" ]; then
		BATCH_OFF=1 bash scripts/cpu.sh "$limit" --path . --script res://tools/capture/tenth_replay.gd -- "$@" > "$log" 2>&1
	else
		bash scripts/gpu.sh "$limit" --path . --resolution ${FR_RES:-1088x906} --script res://tools/capture/tenth_replay.gd -- "$@" > "$log" 2>&1
	fi
	code=$?
	[ "$code" -ne 75 ] && break
done
echo "tenth_replay: exit $code, log $log"
grep -E "^(FINDING|STEP|R7|R8|R9|TASK|FH)\|" "$log" | tail -n 400 > "${log%.log}.lines"
grep -E "SCRIPT ERROR|^ERROR|Parse Error" "$log" | sort | uniq -c | sort -rn | head -20 > "${log%.log}.errors"
grep -E "long frame" "$log" | tail -n 60 > "${log%.log}.frames"
exit $code
