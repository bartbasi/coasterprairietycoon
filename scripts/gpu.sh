#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# Runs windowed Godot on the dev machine one at a time, so parallel agents do
# not fill its 4 GB of video memory. First come, first served. Usage:
#   bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/beta_capture.gd -- shots=day_mid
# The first argument is the time limit in seconds. A run of 120 seconds or
# less may also use a second, quick place, but only while memory is free. A
# lock older than 15 minutes was left behind by a run that was stopped, and is
# taken over. Measuring speed needs the machine alone: use GPU_ALONE=1, which
# waits for all places. The photo studio (tools/capture/studio.sh) has a place of
# its own, coaster_gpu_studio, since one start of it serves everybody.
# A run that printed a script error never counts as passed: it ends with 70.
set -u
limit="$1"; shift
root="${TEMP:-/tmp}"
main="$root/coaster_gpu_lock"
quick="$root/coaster_gpu_quick"
studio="$root/coaster_gpu_studio"
. "$(dirname "${BASH_SOURCE[0]}")/line.sh"
# True while Windows can still hand out about 1.8 GB. The page file's free
# space says nothing about that, so Windows is asked, at most every 15 seconds
# for everyone who waits.
roomy() {
	local note="$root/coaster_commit_kb" kb
	if [ -z "$(find "$note" -newermt '-15 seconds' 2>/dev/null)" ]; then
		kb="$(powershell.exe -NoProfile -Command '(Get-CimInstance Win32_OperatingSystem).FreeVirtualMemory' 2>/dev/null | tr -cd '0-9')"
		echo "${kb:-0}" > "$note"
	fi
	kb="$(tr -cd '0-9' < "$note" 2>/dev/null)"
	[ "${kb:-0}" -ge 1800000 ]
}

trap line_leave EXIT
short=0; [ "$limit" -le 120 ] && [ "${GPU_ALONE:-0}" != "1" ] && short=1
ticket_kind="$short"; [ "${GPU_ALONE:-0}" = "1" ] && ticket_kind=1
line_enter "$root/coaster_gpu" "$ticket_kind"
SECONDS=0
while true; do
	if [ "${GPU_ALONE:-0}" = "1" ]; then
		if line_first all; then
			if [ "${#line_held[@]}" -eq 0 ]; then line_take "$main" || true; fi
			if [ "${#line_held[@]}" -eq 1 ]; then line_take "$quick" || true; fi
			if [ "${#line_held[@]}" -eq 2 ]; then line_take "$studio" && break; fi
		fi
	else
		line_first all && line_take "$main" && break
		[ "$short" = 1 ] && line_first quick && [ ! -d "$quick" ] && roomy && line_take "$quick" && break
	fi
	sleep 4
	if [ "$SECONDS" -ge 3000 ]; then echo "gpu.sh: other captures are still running, try again"; exit 75; fi
done
rm -f "$line_ticket"; line_ticket=""
timeout "$limit" godot "$@" 2>&1 | awk '{ print; fflush() } /^SCRIPT ERROR/ { n++ } END { if (n) { print "gpu.sh: " n " script errors, this run does not count as passed"; exit 70 } }'
codes=("${PIPESTATUS[@]}")
[ "${codes[0]}" -ne 0 ] && exit "${codes[0]}"
exit "${codes[1]}"
