#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# The waiting line behind cpu.sh and gpu.sh. Not run by itself: they source it.
# Everybody draws a ticket and is served in that order. A waiting script uses
# almost nothing: the checks are bash builtins, once every few seconds.
#
#   line_enter <folder> <quick: 0 or 1>   draw a ticket
#   line_first <all or quick>             true when nobody alive is before us,
#                                         among all tickets or the quick ones
#   line_take <place>                     take a free place, or one whose owner is gone
#   line_leave                            give back the ticket and every place
#   line_roomy                            true while the machine has memory for one more run
#   line_started                          called after a start: the next one waits until
#                                         the memory was measured again

line_ticket=""
line_held=()

line_enter() {
	line_dir="$1/line"
	mkdir -p "$line_dir"
	line_ticket="$line_dir/${EPOCHREALTIME//[!0-9]/}-$$-$2"
	: > "$line_ticket"
}

line_first() {
	local t name pid
	for t in "$line_dir"/*; do
		[ "$t" = "$line_ticket" ] && return 0
		name="${t##*/}"
		[ "$1" = "quick" ] && [ "${name##*-}" != "1" ] && continue
		pid="${name#*-}"; pid="${pid%-*}"
		if kill -0 "$pid" 2>/dev/null; then return 1; fi
		rm -f "$t"
	done
	# Our own ticket was cleared away: draw it again.
	: > "$line_ticket"
	return 1
}

line_take() {
	local owner=""
	if [ -d "$1" ]; then
		[ -f "$1/pid" ] && read -r owner < "$1/pid" 2>/dev/null
		if [ -z "$owner" ]; then
			# No owner written down: stopped between two steps, or taken by an older script.
			[ -n "$(find "$1" -maxdepth 0 -mmin +15 2>/dev/null)" ] && rmdir "$1" 2>/dev/null
		elif ! kill -0 "$owner" 2>/dev/null; then
			rm -f "$1/pid"; rmdir "$1" 2>/dev/null
		fi
		[ -d "$1" ] && return 1
	fi
	mkdir "$1" 2>/dev/null || return 1
	echo $$ > "$1/pid"
	line_held+=("$1")
}

# At least 0.45 GB of real memory and 1.8 GB that Windows can still hand out.
# Measured at most every 8 seconds, for everyone who waits.
line_roomy() {
	local note="${TEMP:-/tmp}/coaster_memory" free=0 commit=0
	if [ -z "$(find "$note" -newermt '-8 seconds' 2>/dev/null)" ]; then
		: >> "$note"; touch "$note"
		powershell.exe -NoProfile -Command '$o = Get-CimInstance Win32_OperatingSystem; "$($o.FreePhysicalMemory) $($o.FreeVirtualMemory)"' 2>/dev/null | tr -d '\r' > "$note.$$"
		mv -f "$note.$$" "$note"
	fi
	read -r free commit < "$note" 2>/dev/null
	[ "${free:-0}" -ge 450000 ] 2>/dev/null && [ "${commit:-0}" -ge 1800000 ] 2>/dev/null
}

line_started() {
	echo "0 0" > "${TEMP:-/tmp}/coaster_memory"
}

line_leave() {
	local h
	[ -n "$line_ticket" ] && rm -f "$line_ticket"
	for h in ${line_held[@]+"${line_held[@]}"}; do rm -f "$h/pid"; rmdir "$h" 2>/dev/null; done
}
