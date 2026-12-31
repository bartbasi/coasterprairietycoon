#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# Runs a headless Godot when one of a few places is free, so many agents can
# work at once without filling the dev machine. First come, first served. Usage:
#   bash scripts/cpu.sh 300 --path . --script res://tests/run_tests.gd -- --only=sim
# The first argument is the time limit in seconds, counted from the start of
# the run, not from the wait. CPU_SLOTS sets how many long runs go at once
# (default 2). One more place is only for runs of 120 seconds or less, so
# short checks do not wait behind long ones: split what you can. A run starts
# only while the machine has memory for it, or when no other run is going.
# Windowed runs use scripts/gpu.sh.
set -u
limit="$1"; shift
# Plain test files go to the test clerk (scripts/batch.js) while it is alive: it
# runs up to ten waiting files in one start of the engine, which is far faster.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[ "${1:-}" = "--headless" ] && shift
if [ "$#" = 6 ] && [ "$1 $2 $3 $4 $5" = "--path . --script res://tests/run_tests.gd --" ] && [[ "$6" == --files=* ]] \
		&& [ "$PWD" = "$here" ] && [ -z "${BATCH_OFF:-}${PACK_F_ONLY:-}" ]; then
	batch="${TEMP:-/tmp}/coaster_batch"; seen=0
	alive() { # the clerk rewrites this file all the time, so an empty read says nothing yet
		local i
		for i in 1 2 3 4 5; do
			seen=0; { read -r seen < "$batch/alive"; } 2>/dev/null
			[ $((EPOCHSECONDS - ${seen:-0})) -lt 90 ] && return 0
			sleep 1
		done
		return 1
	}
	if alive; then
		name="${EPOCHREALTIME//[!0-9]/}-$$"
		trap 'rm -f "$batch/req/$name" "$batch/out/$name"' EXIT
		echo "$limit ${6#--files=}" > "$batch/req/$name"
		beat=0
		while [ ! -f "$batch/out/$name" ]; do
			sleep 2; beat=$((beat + 1))
			if [ $((beat % 10)) = 0 ]; then
				[ -f "$batch/out/$name" ] && break
				alive || { echo "cpu.sh: the test clerk stopped, run it again"; exit 75; }
				[ -f "$batch/req/$name" ] && echo "." >> "$batch/req/$name"
			fi
		done
		{ read -r code; cat; } < "$batch/out/$name"
		exit "$code"
	fi
fi
slots="${CPU_SLOTS:-2}"
# LEAD_LANE=1 is for the lead only: a line and places of its own, so the tests of a
# build do not wait behind the long runs of the agents. It still waits for memory.
root="${TEMP:-/tmp}/coaster_cpu${LEAD_LANE:+_lead}"
. "$(dirname "${BASH_SOURCE[0]}")/line.sh"
quick=0; [ "$limit" -le 120 ] && quick=1
trap line_leave EXIT
line_enter "$root" "$quick"
SECONDS=0
mine=0
# True when no place is taken at all: then a run may start however little memory is left.
nobody() {
	local d
	[ -n "${LEAD_LANE:-}" ] && return 1
	for d in "$root"/[0-9]* "$root/quick"; do [ -d "$d" ] && return 1; done
	return 0
}
while true; do
	if ! line_roomy && ! nobody; then
		sleep 4
		if [ "$SECONDS" -ge 3000 ]; then echo "cpu.sh: the machine had no memory left for another run, try again"; exit 75; fi
		continue
	fi
	if line_first all; then
		for ((i = 1; i <= slots; i++)); do line_take "$root/$i" && { mine=1; break; }; done
	fi
	[ "$mine" = 0 ] && [ "$quick" = 1 ] && line_first quick && line_take "$root/quick" && mine=1
	[ "$mine" = 1 ] && break
	sleep 4
	if [ "$SECONDS" -ge 3000 ]; then echo "cpu.sh: every place is still taken, try again"; exit 75; fi
done
line_started
rm -f "$line_ticket"; line_ticket=""
# GODOT_TEMP gives this one run a temp folder of its own (scripts/release.sh uses it, so another
# Godot project's export in the same second cannot overwrite its files). Set only now, after the
# waiting, because the waiting line keeps its notes in TEMP.
[ -z "${GODOT_TEMP:-}" ] || export TEMP="$GODOT_TEMP" TMP="$GODOT_TEMP" TMPDIR="$GODOT_TEMP"
timeout "$limit" godot --headless "$@"
