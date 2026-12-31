#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Looks inside every file under a folder (an unpacked APK, the Windows build folder, or
# a source tree) for a path under a Users folder (a Windows home folder), in plain text and
# in UTF-16 text, which is where a Windows account name leaks. The bare account name is not
# searched for: here it is also the author's name, which the NOTICE and About text show.
# Prints the files that hold such a path, never the path.
# Exit 0 when nothing was found, 1 when something was, 2 on a usage error.
#   scripts/check_private.sh <folder> [<folder or file> ...]
# For a single big file (the Windows exe) pass the file.

set -uo pipefail

[ "$#" -ge 1 ] || { echo "Usage: scripts/check_private.sh <folder or file> ..."; exit 2; }

# UTF-16 text has a zero byte after
# every character, so each character is followed by \x00 in the second pattern.
wide() { printf '%s' "$1" | sed 's/./&\\x00/g'; }
drive_utf8='[A-Za-z]:[\\/]+[Uu]sers[\\/]|/[a-z]/[Uu]sers/|/mnt/[a-z]/[Uu]sers/'
drive_utf16="$(wide 'Users')[\\\\/]\\x00"
hits=0
for target in "$@"; do
	if [ ! -e "$target" ]; then echo "Not found: $target"; exit 2; fi
	found="$( { grep -rlaE -- "$drive_utf8" "$target" 2> /dev/null; grep -rlaP -- "$drive_utf16" "$target" 2> /dev/null; } | sort -u)"
	while IFS= read -r f; do
		[ -n "$f" ] || continue
		echo "FAIL: ${f#"$target"/}: path under Users"
		hits=$((hits + 1))
	done <<< "$found"
done
if [ "$hits" -gt 0 ]; then
	echo "FAIL: $hits file(s) hold a path under Users."
	exit 1
fi
echo "OK: no path under a Users folder in any file checked."
exit 0
