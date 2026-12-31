#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Sets the version in every place it lives, so they cannot disagree:
#   scripts/set_version.sh 1.1 2              dry run: lists what it would change
#   scripts/set_version.sh 1.1 2 --apply      changes the files
# The places: version/name and version/code in each Android preset of export_presets.cfg, and
# config/version in project.godot (the About screen shows it). The version code must go up by at
# least 1 for every upload to Google Play: Play refuses a code it has seen. This script refuses a
# code lower than the current one. It never runs git. Review the change with git diff.
# Run in Git Bash, from any folder.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$root/scripts/lib_release.sh"
presets="$root/export_presets.cfg"
project="$root/project.godot"
apply=0
name=""
code=""

fail() {
	echo "STOP: $1"
	exit 1
}

for arg in "$@"; do
	case "$arg" in
		--apply) apply=1 ;;
		-*) fail "unknown option '$arg'." ;;
		*) if [ -z "$name" ]; then name="$arg"; elif [ -z "$code" ]; then code="$arg"; else fail "too many arguments."; fi ;;
	esac
done
[ -n "$name" ] && [ -n "$code" ] || fail "usage: scripts/set_version.sh <version name, like 1.1> <version code, a whole number> [--apply]"
printf '%s' "$name" | grep -qE '^[0-9]+([.][0-9]+){0,2}$' || fail "the version name '$name' must be digits and dots, like 1.0 or 1.2.3."
printf '%s' "$code" | grep -qE '^[1-9][0-9]{0,8}$' || fail "the version code '$code' must be a whole number from 1 to 999999999."

cur_name="$(preset_value "$presets" "$PRESET_AAB" version/name)"
cur_code="$(preset_value "$presets" "$PRESET_AAB" version/code)"
cur_project="$(project_value "$project" config/version)"
[ -n "$cur_code" ] || fail "no version code found in the '$PRESET_AAB' preset."
[ "$code" -ge "$cur_code" ] || fail "the new version code $code is lower than the current $cur_code. Play would refuse it."

echo "Version name: $cur_name -> $name"
echo "Version code: $cur_code -> $code"
echo "project.godot config/version: $cur_project -> $name"
echo "export_presets.cfg: $(grep -c '^version/name=' "$presets") preset(s) get the new name and code."
[ "$code" -gt "$cur_code" ] || echo "Note: the version code is unchanged. Play needs a higher one for every new upload."
if [ "$apply" -ne 1 ]; then
	echo "Dry run. Nothing was changed. Add --apply to change the files."
	exit 0
fi

sed -i "s|^version/name=\".*\"\r\?\$|version/name=\"$name\"|; s|^version/code=[0-9]*\r\?\$|version/code=$code|" "$presets"
sed -i "s|^config/version=\".*\"\r\?\$|config/version=\"$name\"|" "$project"
echo "Changed. Check: scripts/check_release.sh compares the presets and project.godot."
echo "Review with: git diff export_presets.cfg project.godot"
