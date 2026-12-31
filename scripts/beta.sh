#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# One step to the test builds: Android debug APK and Windows debug exe, built, then checked.
#   scripts/beta.sh                 build the working tree in place (build/), then check
#   scripts/beta.sh --ref <ref>     build a copy of a commit or branch (git archive, read only)
#                                   in a temporary folder, check it there, copy the results
#                                   to build/trial/<ref name>/ and delete the copy. Nothing in
#                                   build/ outside build/trial/ changes, and no git command that
#                                   changes anything runs.
#   scripts/beta.sh --require-clean pass --require-clean to build.sh (in place only)
# Only debug builds with the debug keystore from Godot's Editor Settings. It never makes or
# uses a release key, signs a release, uploads, or touches a store. Run in Git Bash.
# Exit 0 only when both builds exist and both checks pass.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ref=""
extra=""
while [ "$#" -gt 0 ]; do
	case "$1" in
		--ref) ref="${2:-}"; shift ;;
		--require-clean) extra="--require-clean" ;;
		*) echo "Unknown option: $1"; exit 1 ;;
	esac
	shift
done

work="$root"
copy=""
if [ -n "$ref" ]; then
	git -C "$root" rev-parse --verify --quiet "$ref^{commit}" > /dev/null || { echo "STOP: '$ref' is not a commit or branch here."; exit 1; }
	copy="$(mktemp -d "${TEMP:-/tmp}/coaster_trial.XXXXXX")"
	trap 'rm -rf "$copy"' EXIT
	echo "Copying $ref ($(git -C "$root" rev-parse --short "$ref^{commit}")) into a temporary folder..."
	git -C "$root" archive "$ref" | tar -x -C "$copy" || { echo "STOP: the copy failed."; exit 1; }
	# The scripts come from this tree, the game from the ref, so an old ref builds with the new checks.
	mkdir -p "$copy/scripts"
	cp -r "$root/scripts/." "$copy/scripts/"
	work="$copy"
fi

started="$(date +%s)"
status=0
echo "== Build =="
bash "$work/scripts/build.sh" all $extra || { echo "STOP: the build failed."; exit 1; }
echo
echo "== Check the APK =="
bash "$work/scripts/check_apk.sh" "$work/build/coasterprairietycoon-debug.apk" > "$work/build/check_apk.log" 2>&1
apk_code=$?
sed -n '/== Permissions in the manifest ==/,/== Exported components ==/p;/== Manifest values ==/,/== Signing certificate ==/p;/== Size by part/,/== Java packages/p' "$work/build/check_apk.log" | grep -v '^$' | grep -v '^== '
tail -n 1 "$work/build/check_apk.log"
# The permissions on a line of their own. Any permission fails the run, one the engine adds
# to the debug build included, and so does a manifest that could not be read.
perm_block="$(sed -n '/== Permissions in the manifest ==/,/^== /p' "$work/build/check_apk.log" | grep -v '^== ')"
if printf '%s\n' "$perm_block" | grep -q '^None. The APK requests no permissions\.'; then
	echo "PERMISSIONS in the manifest: none"
elif printf '%s\n' "$perm_block" | grep -q 'could not read the manifest' || [ -z "$perm_block" ]; then
	echo "PERMISSIONS in the manifest: UNKNOWN. The manifest could not be read. FAILED."
	status=1
else
	perm_names="$(printf '%s\n' "$perm_block" | grep -oE 'name\(0x[0-9a-f]+\)="[^"]+"' | sed 's/^[^=]*="//; s/"$//' | sort -u | paste -sd, -)"
	echo "PERMISSIONS in the manifest: ONLY NONE ALLOWED, FOUND: ${perm_names:-see the log}. FAILED."
	status=1
fi
[ "$apk_code" -eq 0 ] || { echo "The APK check exited with $apk_code. Full log: $work/build/check_apk.log"; status=1; }
echo
echo "== Check the Windows folder =="
bash "$work/scripts/check_windows.sh" "$work/build/windows/CoasterPrairieTycoon.exe" > "$work/build/check_windows.log" 2>&1
win_code=$?
grep -E '^(EXE|OK|FAIL|RESULT|Product|Company|Copyright)' "$work/build/check_windows.log"
[ "$win_code" -eq 0 ] || { echo "The Windows check exited with $win_code. Full log: $work/build/check_windows.log"; status=1; }
echo
echo "== Same key as the copy on the phone =="
bash "$work/scripts/phone_check.sh" --self-check 2>&1 | grep -E 'APK certificate|Debug keystore|^OK|^FAIL|SELF CHECK'

if [ -n "$ref" ]; then
	name="$(echo "$ref" | tr '/' '-')"
	dest="$root/build/trial/$name"
	rm -rf "$dest"
	mkdir -p "$dest"
	cp "$work/build/coasterprairietycoon-debug.apk" "$dest/"
	cp -r "$work/build/windows" "$dest/windows"
	cp "$work/build/check_apk.log" "$work/build/check_windows.log" "$dest/"
	echo
	echo "Results copied to $dest"
	echo "The APK there is not at build/coasterprairietycoon-debug.apk. Install it with: APK=$dest/coasterprairietycoon-debug.apk scripts/install.sh"
fi
echo
echo "Took $(( $(date +%s) - started )) s. $( [ "$status" -eq 0 ] && echo 'RESULT: OK.' || echo 'RESULT: FAILED.')"
exit "$status"
