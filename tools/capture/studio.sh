#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# The photo studio, caller side. One Godot start serves many callers.
#
#   bash tools/capture/studio.sh <out folder> <ride id | design:<design id>> [more ids] [--single] [--idle]
# track:<type id> draws a small oval
# lift:<type id> is the same with a lift hill and a closing route. facade_<theme>[_tight|_gate] draws a station with the themed front.
# for a track type that has no ready-made design.
#   bash tools/capture/studio.sh --contact <out.png> <ride id> [more ids]
#   bash tools/capture/studio.sh --gallery <out folder>      (see gallery.sh)
#
# --idle adds <id>_idle.png to a ride sheet: the ride open and waiting, two
# pictures a second apart.
#
# It writes a request file under %TEMP%/coaster_studio, then waits in a line of
# its own (%TEMP%/coaster_studio/line) for a place of its own
# (%TEMP%/coaster_gpu_studio). scripts/gpu.sh with GPU_ALONE=1 waits for that
# place too, so a measurement still has the machine alone. Whoever gets the
# place starts the studio (studio.gd) when Windows can still hand out 1.8 GB
# (the same test as roomy() in scripts/gpu.sh). The studio serves every request
# that waits, not only its own, for at most about 4 minutes or 12 items, and
# then the next in line takes over. A caller whose items were done by someone
# else leaves the line at once. The answers are
# printed as they arrive. Exit code: 0 all fine, 1 an item failed or had
# script errors, 75 gave up waiting. See tools/capture/STUDIO.md.
set -u
# main block: bash reads the whole block before running it, so an edit of this
# file while a caller runs cannot break that caller.
{
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
tmp="${TEMP:-/tmp}"
root="${STUDIO_ROOT:-$tmp/coaster_studio}"
gpu="$root"  # a waiting line of its own: one start serves everybody
main="$tmp/coaster_gpu_studio"
max_wait="${STUDIO_MAX_WAIT:-3000}"

# At least 1.8 GB that Windows can still hand out, asked at most every 15
# seconds for everyone (the note is shared with scripts/gpu.sh).
roomy() {
	local note="$tmp/coaster_commit_kb" kb
	if [ -z "$(find "$note" -newermt '-15 seconds' 2>/dev/null)" ]; then
		kb="$(powershell.exe -NoProfile -Command '(Get-CimInstance Win32_OperatingSystem).FreeVirtualMemory' 2>/dev/null | tr -cd '0-9')"
		echo "${kb:-0}" > "$note"
	fi
	kb="$(tr -cd '0-9' < "$note" 2>/dev/null)"
	[ "${kb:-0}" -ge 1800000 ]
}

usage() {
	echo "usage: bash tools/capture/studio.sh <out folder> <ride id | design:<design id>>... [--single] [--idle]"
	echo "       bash tools/capture/studio.sh --contact <out.png> <ride id>..."
	echo "       bash tools/capture/studio.sh --gallery <out folder>"
	exit 64
}

mode=sheet
single=0
idle=0
[ "$#" -ge 2 ] || usage
if [ "$1" = "--contact" ]; then
	mode=contact
	out="$2"
	shift 2
elif [ "$1" = "--gallery" ]; then
	mode=gallery
	out="$2"
	shift 2
	max_wait="${STUDIO_MAX_WAIT:-10800}"
else
	out="$1"
	shift
fi
items=()
for a in "$@"; do
	if [ "$a" = "--single" ]; then single=1; continue; fi
	if [ "$a" = "--idle" ]; then idle=1; continue; fi
	if ! [[ "$a" =~ ^(design:|track:|lift:)?[a-z0-9_]{1,64}$ ]]; then
		echo "studio.sh: '$a' is not a ride id (lower case letters, digits and _) or design:<id>"
		exit 64
	fi
	items+=("$a")
done
if [ "$mode" = gallery ]; then
	[ "${#items[@]}" -eq 0 ] || usage
else
	[ "${#items[@]}" -ge 1 ] || usage
fi
if [ "$mode" != sheet ] && { [ "$single" = 1 ] || [ "$idle" = 1 ]; }; then echo "studio.sh: --single and --idle go with ride sheets only"; exit 64; fi
case "$out" in *$'\n'*) echo "studio.sh: bad path"; exit 64;; esac

if [ "$mode" = "contact" ]; then
	mkdir -p "$(dirname "$out")" || exit 64
	out_abs="$(cygpath -m "$(cd "$(dirname "$out")" && pwd)")/$(basename "$out")"
else
	mkdir -p "$out" || exit 64
	out_abs="$(cygpath -m "$(cd "$out" && pwd)")"
fi

mkdir -p "$root/req" "$root/ans" "$root/log"
# Old leftovers of callers that were killed.
find "$root/req" -name '*.req*' -mmin +60 -delete 2>/dev/null
find "$root/ans" -mindepth 1 -maxdepth 1 -mmin +180 -exec rm -rf {} + 2>/dev/null
find "$root/log" -type f -mmin +120 -delete 2>/dev/null

name="${EPOCHREALTIME//[!0-9]/}-$$"
req="$root/req/$name.req"
ans="$root/ans/$name"
log="$root/log/$name.log"
mkdir -p "$ans"
{
	echo v1
	echo "mode=$mode"
	echo "out=$out_abs"
	echo "single=$single"
	echo "idle=$idle"
	for i in "${items[@]}"; do echo "item=$i"; done
} > "$req.tmp"
mv "$req.tmp" "$req"

. "$repo/scripts/line.sh"
cleanup() {
	rm -f "$req" "$req.tmp" "$log"
	rm -rf "$ans"
	line_leave
}
trap cleanup EXIT
trap 'exit 130' INT TERM

n="${#items[@]}"
printed=0
status=0
contact_shown=0
last_progress=0
last_drawn=x

# A gallery names no items: the studio lists the rides itself. A progress line
# every 30 seconds, then the summary.
show_gallery() {
	local total drawn
	if [ -f "$ans/items.txt" ]; then
		total="$(grep -vc '^#' "$ans/items.txt")"
		drawn="$(ls "$ans" 2>/dev/null | grep -c '^[0-9]*\.res$')"
		if [ "$((SECONDS - last_progress))" -ge 30 ] && [ "$drawn" != "$last_drawn" ] && [ ! -f "$ans/gallery.res" ]; then
			echo "gallery: $drawn of $total rides drawn"
			last_progress=$SECONDS
			last_drawn=$drawn
		fi
	fi
	if [ "$contact_shown" = 0 ] && [ -f "$ans/gallery.res" ]; then
		contact_shown=1
		tail -n +2 "$ans/gallery.res"
		[ "$(head -n 1 "$ans/gallery.res")" = "OK" ] || status=1
	fi
}

# Prints every answer that arrived since the last call, in item order.
show() {
	local f first
	if [ "$mode" = gallery ]; then show_gallery; return; fi
	while [ "$printed" -lt "$n" ] && [ -f "$ans/$printed.res" ]; do
		f="$ans/$printed.res"
		first="$(head -n 1 "$f")"
		echo "[${items[$printed]}] $first"
		tail -n +2 "$f" | sed 's/^/  /'
		[ "$first" = "OK" ] || status=1
		printed=$((printed + 1))
	done
	if [ "$mode" = contact ] && [ "$contact_shown" = 0 ] && [ -f "$ans/contact.res" ]; then
		contact_shown=1
		head -n 1 "$ans/contact.res" | sed 's/^/contact: /'
		tail -n +2 "$ans/contact.res" | sed 's/^/  /'
		[ "$(head -n 1 "$ans/contact.res")" = "OK" ] || status=1
	fi
}

# The studio could not start twice: tell every item what the log said.
fail_all() {
	local k text own own_fault=0
	text="$(grep -E 'SCRIPT ERROR|Parse Error|ERROR:|res://' "$log" 2>/dev/null | head -n 12)"
	[ -n "$text" ] || text="$(tail -n 5 "$log" 2>/dev/null)"
	# A fault in the studio script itself is not the fault of any ride.
	own="$(grep -A1 'Parse Error' "$log" 2>/dev/null | grep 'tools/capture/studio\.gd' | head -n 1)"
	[ -n "$own" ] || own="$(grep 'Failed to load script.*tools/capture/studio\.gd' "$log" 2>/dev/null | head -n 1)"
	if [ -n "$own" ]; then
		text="the studio script itself does not load: $(grep 'Parse Error' "$log" | head -n 1) $own"
		own_fault=1
	fi
	if [ "$mode" = gallery ]; then
		printf 'ERROR\nThe studio could not start. The log says:\n%s\n' "$text" > "$ans/gallery.res"
		: > "$ans/done"
		return
	fi
	for ((k = 0; k < n; k++)); do
		if [ "$own_fault" = 1 ]; then
			[ -f "$ans/$k.res" ] || printf 'ERROR\n%s\nThis is not a fault of the ride. Tell the QA tester or the lead.\n' "$text" > "$ans/$k.res"
		else
			[ -f "$ans/$k.res" ] || printf 'ERROR\nThe studio could not start. Probably a script of the game does not compile (a model file with a parse error breaks every ride in the game). The log says:\n%s\n' "$text" > "$ans/$k.res"
		fi
	done
	: > "$ans/done"
}

run_studio() {
	timeout 330 godot --path "$repo" --resolution 640x400 --disable-vsync --audio-driver Dummy -s res://tools/capture/studio.gd -- "dir=$(cygpath -m "$root")" limit=240 max=12 "lease=$name" > "$log" 2>&1 &
	local gp=$!
	while kill -0 "$gp" 2>/dev/null; do
		touch "$req"
		show
		sleep 2
	done
	wait "$gp"
}

line_enter "$gpu" 0
SECONDS=0
fails=0
while true; do
	touch "$req"
	show
	[ -f "$ans/done" ] && break
	if [ "$SECONDS" -ge "$max_wait" ]; then
		echo "studio.sh: gave up after $SECONDS s, the graphics card stayed busy"
		status=75
		break
	fi
	if line_first all && roomy && line_take "$main"; then
		if [ -f "$ans/done" ]; then break; fi
		run_studio
		if grep -q '^STUDIO ready' "$log" 2>/dev/null; then fails=0; else fails=$((fails + 1)); fi
		line_leave
		line_held=()
		line_ticket=""
		show
		[ -f "$ans/done" ] && break
		if [ "$fails" -ge 2 ]; then fail_all; show; break; fi
		line_enter "$gpu" 0
		continue
	fi
	sleep 2
done
show
exit "$status"
}
exit 0
