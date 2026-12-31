#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# Runs tools/bench/win_drive.ps1 while holding the same lock as scripts/gpu.sh, so only one
# window of Godot is open on this machine at a time. Usage:
#   bash tools/bench/win_drive.sh <exe> <output folder> <step> [<step> ...]
# Steps are described in win_drive.ps1 (wait:2 shot:front_door click:0.5,0.6 timeline:front_door:15).
# Set STEP_LIMIT (seconds, default 300) for the whole run, and LOCK_WAIT (seconds, default 540)
# for how long to wait for the lock. LOG_FILE=<file> passes --log-file to the exe, so its print()
# lines (the "coaster: " timing lines) land in that file.
set -u
[ "$#" -ge 3 ] || { echo "Usage: win_drive.sh <exe> <output folder> <step> ..."; exit 2; }
exe="$1"; out="$2"; shift 2
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
here_root="$(cd "$here/../.." && pwd)"
# The same waiting line and the same main place as scripts/gpu.sh, so a window of ours never
# opens while another run's window is open, and a place whose owner is gone is taken over.
. "$here_root/scripts/line.sh"
root="${TEMP:-/tmp}"
trap line_leave EXIT
line_enter "$root/coaster_gpu" 0
waited=0
until line_first all && line_take "$root/coaster_gpu_lock"; do
	sleep 4; waited=$((waited + 4))
	if [ "$waited" -ge "${LOCK_WAIT:-540}" ]; then echo "win_drive.sh: another window is still open, try again"; exit 75; fi
done
rm -f "$line_ticket"; line_ticket=""
[ "$waited" -eq 0 ] || echo "Waited $waited s for the window lock."
timeout "${STEP_LIMIT:-300}" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$here/win_drive.ps1")" \
	-Exe "$(cygpath -w "$exe")" -OutDir "$(cygpath -w "$out")" -Steps "$(IFS="|"; echo "$*")" ${LOG_FILE:+-LogFile "$(cygpath -w "$LOG_FILE")"} | tr -d '\r'
