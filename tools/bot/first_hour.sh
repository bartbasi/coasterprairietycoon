#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# Runs the first hour of a new player (tools/bot/first_hour.gd) on a fresh
# install: the user folder is a new empty one, so the real saves and settings
# are never touched. Usage:
#   bash tools/bot/first_hour.sh window 1700 --phase=gates   # windowed, with pictures, one at a time (scripts/gpu.sh)
#   bash tools/bot/first_hour.sh headless 900 --phase=gates  # no window, no pictures (scripts/cpu.sh)
# The log goes to the folder named in FH_LOG (default: first_hour.log in the temp folder).
# Pictures go to docs/soak/first-hour/ unless --out= says otherwise.
set -u
mode="${1:-window}"; limit="${2:-1700}"; shift 2 2>/dev/null || true
home="${TEMP:-/tmp}/coaster_first_hour"
rm -rf "${home:?}/appdata"
mkdir -p "$home/appdata"
export APPDATA="$(cygpath -w "$home/appdata" 2>/dev/null || echo "$home/appdata")"
log="${FH_LOG:-$home/first_hour.log}"
# The waiting lines give up after a while with 75: ask again, up to 6 times.
for try in 1 2 3 4 5 6; do
	if [ "$mode" = "headless" ]; then
		bash scripts/cpu.sh "$limit" --path . --script res://tools/bot/first_hour.gd -- "$@" > "$log" 2>&1
	else
		bash scripts/gpu.sh "$limit" --path . --resolution 1088x906 --script res://tools/bot/first_hour.gd -- "$@" > "$log" 2>&1
	fi
	code=$?
	[ "$code" -ne 75 ] && break
done
echo "first_hour: exit $code, log $log"
grep -E "^(FINDING|STEP|FH)\|" "$log" | tail -n 400 > "${log%.log}.lines"
exit $code
