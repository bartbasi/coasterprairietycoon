#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Builds the game into build/ (git ignores it).
#   scripts/build.sh android    build/coasterprairietycoon-debug.apk (debug APK, signed with the debug key)
#   scripts/build.sh windows    build/windows/CoasterPrairieTycoon.exe (one exe, pck embedded, debug template)
#   scripts/build.sh all        both (the default)
# Options:
#   --release        Windows only: use the release template (no console output, faster).
#                    An Android release build needs a release key, which is not for this script.
#   --require-clean  fail when the working tree has uncommitted changes. Without it, the
#                    script prints a warning and the commit it built from.
#
# Run from any folder, in Git Bash. Godot 4.7.2 must be on PATH as "godot", or set GODOT
# to the full path of the exe. The Android SDK, the JDK and the debug keystore come from
# Godot's Editor Settings, never from this repo. Any failure exits 1.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
godot="${GODOT:-godot}"
class_cache="$root/.godot/global_script_class_cache.cfg"
want_version="4.7.2.stable"
attempts=3
targets=""
release=0
require_clean=0

fail() {
	echo "BUILD FAILED: $1"
	exit 1
}

for arg in "$@"; do
	case "$arg" in
		android|windows|all) targets="$arg" ;;
		--release) release=1 ;;
		--require-clean) require_clean=1 ;;
		*) fail "unknown argument '$arg'. Use android, windows or all, with --release or --require-clean." ;;
	esac
done
[ -n "$targets" ] || targets="all"

for tool in timeout unzip; do
	command -v "$tool" > /dev/null 2>&1 || fail "'$tool' was not found. Run this script in Git Bash."
done
command -v "$godot" > /dev/null 2>&1 || fail "Godot was not found as '$godot'. Install Godot $want_version or set GODOT to the full path of its exe."

version="$("$godot" --version | tr -d '\r' | tail -n 1)"
case "$version" in
	"$want_version"*) echo "Godot $version" ;;
	*) fail "This project needs Godot $want_version, but '$godot' is version '$version'." ;;
esac

# Say which commit this is, and whether the tree is clean.
if [ -e "$root/.git" ] && command -v git > /dev/null 2>&1; then
	changes="$(git -C "$root" status --porcelain 2> /dev/null | wc -l | tr -d ' ')"
	echo "Commit: $(git -C "$root" rev-parse --short HEAD 2> /dev/null || echo unknown), $changes uncommitted change(s)."
	if [ "$changes" -gt 0 ]; then
		if [ "$require_clean" -eq 1 ]; then
			fail "the working tree is not clean (--require-clean)."
		fi
		echo "WARNING: this build includes uncommitted changes. Do not publish it."
	fi
fi

# Take one of the shared headless places for the whole build, the same way scripts/cpu.sh
# does (same folder, same pid files), so a build waits its turn like every other headless
# run on this machine. The place is freed when the script ends.
slots="${CPU_SLOTS:-4}"
slot_root="${TEMP:-/tmp}/coaster_cpu"
mkdir -p "$slot_root"
slot_waited=0
slot=""
while [ -z "$slot" ]; do
	for i in $(seq 1 "$slots"); do
		place="$slot_root/$i"
		if mkdir "$place" 2> /dev/null; then echo "$$" > "$place/pid"; slot="$place"; break; fi
		owner="$(cat "$place/pid" 2> /dev/null || true)"
		if [ -n "$owner" ] && ! kill -0 "$owner" 2> /dev/null; then rm -f "$place/pid"; rmdir "$place" 2> /dev/null || true; fi
		# A place with no pid file that is over a minute old was left by a run that died
		# between making the folder and writing its pid. cpu.sh never frees such a place.
		if [ -z "$owner" ] && [ -n "$(find "$place" -maxdepth 0 -mmin +1 2> /dev/null)" ]; then rmdir "$place" 2> /dev/null || true; fi
	done
	[ -n "$slot" ] && break
	sleep 2; slot_waited=$((slot_waited + 2))
	[ "$slot_waited" -lt 1200 ] || fail "every headless place is taken. Try again later."
done
export_tmp=""
cleanup() {
	[ -z "$export_tmp" ] || rm -rf "$export_tmp"
	rm -f "$slot/pid"
	rmdir "$slot" 2> /dev/null || true
}
trap cleanup EXIT
[ "$slot_waited" -eq 0 ] || echo "Waited $slot_waited s for a free place."
t_start="$(date +%s)"

# Import until Godot has written its class cache. The first import of a fresh project can
# crash or stop early, and a rerun finishes the job.
echo "Importing the project..."
imported=0
for n in $(seq 1 "$attempts"); do
	rm -f "$class_cache"
	code=0
	timeout 300 "$godot" --headless --path "$root" --import || code=$?
	if [ "$code" -eq 0 ] && [ -s "$class_cache" ]; then
		imported=1
		break
	fi
	echo "Import attempt $n of $attempts did not finish (exit code $code)."
done
[ "$imported" -eq 1 ] || fail "the import did not finish after $attempts attempts. Read the Godot output above."
t_import="$(date +%s)"
echo "Import took $(( t_import - t_start )) s."

# Godot names its temporary export files with the clock in whole seconds, in the shared
# temp folder. Two exports that start in the same second (another Godot project) overwrite
# each other's files. A private temp folder for this build stops that.
mkdir -p "$root/build"
export_tmp="$(mktemp -d "$root/build/tmp.XXXXXX")"
export_tmp_native="$(cygpath -w "$export_tmp" 2> /dev/null || echo "$export_tmp")"

# export_one <preset name> <output file> <--export-debug|--export-release> <min size in bytes> <kind>
export_one() {
	local preset="$1" out="$2" mode="$3" min="$4" kind="$5" started built=0 code n
	started="$(date +%s)"
	mkdir -p "$(dirname "$out")"
	echo "Exporting $preset ($mode)..."
	for n in $(seq 1 "$attempts"); do
		rm -f "$out" "$out.idsig"
		code=0
		TEMP="$export_tmp_native" TMP="$export_tmp_native" TMPDIR="$export_tmp" \
			timeout 900 "$godot" --headless --path "$root" "$mode" "$preset" "$out" || code=$?
		if [ "$code" -eq 0 ] && [ -f "$out" ] \
			&& [ "$(stat -c %Y "$out")" -ge "$started" ] \
			&& [ "$(wc -c < "$out")" -gt "$min" ]; then
			if [ "$kind" = "apk" ] && ! unzip -tq "$out" > /dev/null 2>&1; then
				echo "The file is not a valid zip."
			else
				built=1
				break
			fi
		fi
		echo "Export attempt $n of $attempts failed (exit code $code)."
		rm -f "$out"
	done
	[ "$built" -eq 1 ] || fail "the $preset export did not produce a good file after $attempts attempts. Read the Godot output above."
	echo "Built $out (about $(( $(wc -c < "$out") / 1048576 )) MB, export took $(( $(date +%s) - started )) s)"
}

mode="--export-debug"
[ "$release" -eq 1 ] && mode="--export-release"

if [ "$targets" = "android" ] || [ "$targets" = "all" ]; then
	export_one "Android" "$root/build/coasterprairietycoon-debug.apk" "--export-debug" 1048576 apk
	echo "Check it with: scripts/check_apk.sh"
	echo "Install it with: scripts/install.sh"
fi
if [ "$targets" = "windows" ] || [ "$targets" = "all" ]; then
	export_one "Windows Desktop" "$root/build/windows/CoasterPrairieTycoon.exe" "$mode" 20971520 exe
	echo "Run it: build/windows/CoasterPrairieTycoon.exe"
fi
