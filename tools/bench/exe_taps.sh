#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Starts an exported debug exe in a window, waits for the app to be ready, taps Play, then taps the
# orange First Gates card, and keeps the "coaster: " lines of the exe's log. Those lines give the
# start and the two taps in the exe's own clock:
#   front door at N ms, definitions loaded in N ms, shell ready at N ms,
#   play list at N ms (the tap on Play was answered), park opened at N ms (the park is built),
#   long frame N ms at N ms (any frame of 250 ms or more, the stand stills).
# Usage (from anywhere, Git Bash):
#   bash tools/bench/exe_taps.sh <debug exe> <output folder> [ready seconds, default 75]
# The ready wait is a fixed time, because the script cannot see inside the app: on a busy PC the
# shell is ready after 30 to 40 s, so 75 s is safe; use less on a quiet one. Pass TAP_EARLY=1 to tap
# Play after 15 s instead, to see the note "Just a moment..." and the tap carried out at the hand-over.
# The exe gets a user data folder of its own (APPDATA) inside the output folder, fresh each run, so the
# shader cache is cold. The log is <output folder>/exe.log, screenshots are play.png and park.png.
# Button places are fractions of the 1280x720 window: Play 0.5,0.51 on the door, the First Gates
# card 0.5,0.15 on the Play screen. They are measured, not found by the script: if the screens
# change, take a shot first (win_drive.sh <exe> <out> wait:60 shot:door) and move them here.
set -u
[ "$#" -ge 2 ] || { echo "Usage: exe_taps.sh <debug exe> <output folder> [ready seconds]"; exit 2; }
exe="$1"; out="$2"; ready="${3:-75}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p "$out"
rm -rf "$out/appdata"; mkdir -p "$out/appdata"
if [ "${TAP_EARLY:-0}" = "1" ]; then
	steps=(wait:15 click:0.5,0.51 shot:early wait:"$ready" shot:play click:0.5,0.15 wait:12 shot:park)
else
	steps=(wait:"$ready" click:0.5,0.51 wait:4 shot:play click:0.5,0.15 wait:12 shot:park)
fi
LOG_FILE="$out/exe.log" STEP_LIMIT="$((ready + 90))" APPDATA="$(cygpath -w "$out/appdata")" \
	bash "$here/win_drive.sh" "$exe" "$out" "${steps[@]}"
echo "--- coaster lines of the exe"
grep -h "coaster: " "$out/exe.log" 2> /dev/null | grep -v "frames mean"
