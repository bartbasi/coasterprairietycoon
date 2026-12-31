#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Times how long exported Windows builds take to start, side by side. Each run starts the
# exe headless (no window, so no lock is needed, but a headless place is taken through
# scripts/cpu.sh like every other headless run), lets it show the front door for a few
# frames and quit, and measures the wall time of the exe itself (not the wait for a place).
# Runs are interleaved (exe A, exe B, exe A, exe B ...) so a busy PC hits both alike.
#   bash tools/bench/start_exe.sh <runs> <frames> <exe> [<exe> ...]
# EXE_ARGS="<arguments>" replaces the default "--quit-after <frames>". ENV_<name>="VAR=1" sets
# a variable for the exe whose file name (without .exe) is <name>.
# Prints one line per run and a table with the median, minimum and maximum in seconds.
# Headless has no window and no drawing, so the numbers are the load and script part of
# the start, which is where the time goes. A windowed check is tools/bench/win_drive.sh.
# It uses the exe's real user data folder only to read settings, as a normal start does.
set -u
[ "$#" -ge 3 ] || { echo "Usage: start_exe.sh <runs> <frames> <exe> ..."; exit 2; }
runs="$1"; frames="$2"; shift 2
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d "${TEMP:-/tmp}/coaster_startexe.XXXXXX")"
trap 'rm -rf "$work"' EXIT
times="$work/times.txt"
# A stand-in named godot, so scripts/cpu.sh runs the exe and times it.
cat > "$work/godot" <<'SHIM'
#!/usr/bin/env bash
s=$(date +%s%N)
env $START_ENV "$START_EXE" "$@" > /dev/null 2>&1
code=$?
e=$(date +%s%N)
echo "$START_TAG $(( (e - s) / 1000000 )) $code" >> "$START_TIMES"
exit $code
SHIM
chmod +x "$work/godot"
i=0
for exe in "$@"; do i=$((i + 1)); eval "tag_$i=\"$(basename "$exe" .exe)\""; done
for r in $(seq 1 "$runs"); do
	i=0
	for exe in "$@"; do
		i=$((i + 1))
		tag="$(eval echo "\$tag_$i")"
		log="$work/$tag.$r.log"
		START_EXE="$exe" START_ENV="$(eval echo "\${ENV_$tag:-}")" START_TAG="$tag" START_TIMES="$times" PATH="$work:$PATH" \
			bash "$here/scripts/cpu.sh" 180 --log-file "$(cygpath -w "$log")" --quit-after "$frames" > /dev/null 2>&1
		echo "run $r $tag: $(tail -n 1 "$times")"
		grep -h "coaster: " "$log" 2> /dev/null | sed 's/^/    /'
	done
done
echo
printf '%-24s %6s %8s %8s %8s\n' "exe" "runs" "median" "min" "max"
for t in $(awk '{ print $1 }' "$times" | awk '!s[$0]++'); do
	grep "^$t " "$times" | awk '{ print $2 / 1000 }' | sort -n | awk -v t="$t" '{ v[NR] = $1 } END { printf "%-24s %6d %7.2fs %7.2fs %7.2fs\n", t, NR, v[int((NR + 1) / 2)], v[1], v[NR] }'
done
