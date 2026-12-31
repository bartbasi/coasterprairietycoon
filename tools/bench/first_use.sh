#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
# Runs the first-use bench (first_use_bench.gd) twice on a folder of the game: once on a fresh
# user data folder (the shader and pipeline caches start cold, like a first install) and once
# again on the same folder (warm), and part b (the ten parks in a row) once, one window at a time through
# scripts/gpu.sh. With an exe, it also times the start of the exported game with win_drive.
# From the repo root, or from a clean copy of it (which must be imported):
#   bash tools/bench/first_use.sh [<project folder>] [<exported CoasterPrairieTycoon.exe>]
# Logs go to <out>/cold_a.log, warm_a.log, warm_b.log, door_cold.log, door_warm.log.
# out is $FU_OUT, else a new folder under $TEMP. The scratch user folder is $FU_OUT/appdata.
# The report reads the "FU" lines. Prints a note on how busy the PC was at the start.
set -u
proj="${1:-.}"
exe="${2:-}"
out="${FU_OUT:-${TEMP:-/tmp}/coaster_first_use}"
mkdir -p "$out"
rm -rf "$out/appdata"; mkdir -p "$out/appdata"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
{
	echo "started $(date '+%Y-%m-%d %H:%M')"
	powershell.exe -NoProfile -Command '$o=Get-CimInstance Win32_OperatingSystem; "free memory MB " + [int]($o.FreePhysicalMemory/1024) + " of " + [int]($o.TotalVisibleMemorySize/1024); "godot processes " + @(Get-Process | ? { $_.Name -like "godot*" }).Count; "cpu load now " + [int](Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average + " percent"' | tr -d '\r'
} | tee "$out/busy.txt"
run() {
	local name="$1" part="$2"
	( cd "$proj" && APPDATA="$(cygpath -w "$out/appdata")" bash "$here/scripts/gpu.sh" 900 --path . --resolution 934x778 --audio-driver Dummy -s res://tools/bench/first_use_bench.gd -- part="$part" ) > "$out/${name}_$part.log" 2>&1
	echo "$name $part: exit $?, $(grep -c '^FU' "$out/${name}_$part.log") FU lines"
}
if [ -n "$exe" ]; then
	for kind in cold warm; do
		[ "$kind" = cold ] && { rm -rf "$out/appdata_exe"; mkdir -p "$out/appdata_exe"; }
		APPDATA="$(cygpath -w "$out/appdata_exe")" bash "$here/tools/bench/win_drive.sh" "$exe" "$out/door_$kind" timeline:door:40 shot:door > "$out/door_$kind.log" 2>&1
		echo "door $kind: $(grep '^TIME' "$out/door_$kind.log" | tr '\n' ' ')"
	done
fi
run cold a
run warm a; run warm b
echo "done $(date '+%H:%M')"
