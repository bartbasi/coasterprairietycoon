#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Checks the Windows build. Run from any folder, in Git Bash:
#   scripts/check_windows.sh [path-to-exe]     (default: build/windows/CoasterPrairieTycoon.exe)
# It fails (exit 1) when:
#   1. the exe is missing, is not a 64 bit x86 Windows program, or has other files beside it
#      (the pck is embedded, so the folder holds the exe only);
#   2. a file from tools/, tests/, docs/, prototypes/ or scripts/ is in the embedded pack
#      (src/tools/ is game code and is fine);
#   3. a data/*.json file, LICENSE, NOTICE or the font license is missing from the pack;
#   4. a path under a Users folder is inside the exe (scripts/check_private.sh).
# It prints the size, the version resource, and the size of the pack by folder.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exe="${1:-$root/build/windows/CoasterPrairieTycoon.exe}"
failed=0

if [ ! -f "$exe" ]; then
	echo "There is no exe at $exe. Build it first (scripts/build.sh windows)."
	exit 1
fi
dir="$(cd "$(dirname "$exe")" && pwd)"
exe="$dir/$(basename "$exe")"
echo "EXE: $exe ($(( $(wc -c < "$exe") / 1048576 )) MB)"

echo
echo "== Folder =="
ls -l "$dir" | tail -n +2
others="$(find "$dir" -maxdepth 1 -type f ! -name "$(basename "$exe")" | head)"
if [ -n "$others" ]; then
	echo "FAIL: other files are beside the exe. The build is one exe with the pack inside."
	failed=1
else
	echo "OK: the folder holds the exe only."
fi

echo
echo "== Program type =="
# The PE header starts at the offset stored at byte 60. Machine 0x8664 is x86_64.
pe_off="$(od -An -t u4 -j 60 -N 4 "$exe" | tr -d ' ')"
machine="$(od -An -t x2 -j $((pe_off + 4)) -N 2 "$exe" | tr -d ' ')"
sig="$(od -An -c -j "$pe_off" -N 2 "$exe" | tr -d ' ')"
if [ "$sig" = "PE" ] && [ "$machine" = "8664" ]; then
	echo "OK: a 64 bit x86 Windows program."
else
	echo "FAIL: not a 64 bit x86 PE file (signature '$sig', machine '$machine')."
	failed=1
fi

echo
echo "== Version resource =="
if command -v powershell.exe > /dev/null 2>&1; then
	win_exe="$(cygpath -w "$exe" 2> /dev/null || echo "$exe")"
	EXE_PATH="$win_exe" powershell.exe -NoProfile -Command '$v = (Get-Item -LiteralPath $env:EXE_PATH).VersionInfo; "Product: " + $v.ProductName; "Company: " + $v.CompanyName; "Description: " + $v.FileDescription; "Copyright: " + $v.LegalCopyright' | tr -d '\r'
else
	echo "Note: powershell.exe was not found, so the version resource was not read."
fi

echo
echo "== Embedded pack =="
# Pack entries are stored as plain text paths after a zero byte, or with res:// in front.
for d in tools tests docs prototypes scripts; do
	n="$(grep -a -o -P "(?<=\x00|res://)$d/[A-Za-z0-9_./-]*" "$exe" | wc -l | tr -d ' ')"
	if [ "$n" -gt 0 ]; then
		echo "FAIL: $n entr(y/ies) from $d/ are inside the exe."
		failed=1
	fi
done
echo "Left-out folders checked: tools, tests, docs, prototypes, scripts."
data_total=0
data_missing=0
while IFS= read -r f; do
	[ -n "$f" ] || continue
	data_total=$((data_total + 1))
	if ! grep -aqF -- "$f" "$exe"; then
		echo "FAIL: $f is missing from the exe."
		data_missing=$((data_missing + 1))
		failed=1
	fi
done <<< "$(cd "$root" && find data -type f -name '*.json' | sort)"
echo "$data_total data/*.json file(s) checked, $data_missing missing."
for f in LICENSE NOTICE src/theme/fonts/OFL.txt; do
	if grep -aqP "(?<=\x00|res://)$f" "$exe"; then
		echo "$f is inside."
	else
		echo "FAIL: $f is missing from the exe."
		failed=1
	fi
done
echo "Script and shader files by folder (count):"
grep -a -o -P "res://(src|shaders|scenes|icons)/[A-Za-z0-9_]*" "$exe" | sort | uniq -c | sort -rn | head -20

echo
echo "== Personal paths inside the exe =="
"$root/scripts/check_private.sh" "$exe" || failed=1

echo
if [ "$failed" -ne 0 ]; then
	echo "RESULT: FAILED. Read the FAIL lines above."
	exit 1
fi
echo "RESULT: OK. One 64 bit exe, no tools/tests/docs/prototypes/scripts files, data and licenses inside, no personal paths."
