#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Puts the approved game name into every place that holds it (CLAUDE.md, "Renaming"):
#   scripts/rename.sh "New Name"                       dry run: lists every change it would make
#   scripts/rename.sh "New Name" --apply               makes the changes
#   scripts/rename.sh "New Name" --keep-package ...    leaves the package name (and so the file
#                                                      names built from it) as it is
# The old name is config/name in project.godot, the old file name is the last part of the package.
# The new file name is the new name in lower case without spaces. It changes:
#   project.godot            config/name
#   every .gd, .gdshader, .sh, .ps1 and .js file (outside docs/, .godot/, build/, android/)
#                            the first header line "<name>. Copyright 2026 Play, Inc."
#   NOTICE, README.md        the name as a word, and the source address
#   src/app/links.gd         the source address (SOURCE_URL and SOURCE_SHOWN)
#   export_presets.cfg       package/unique_name (in every Android preset), package/name, the
#                            Windows product name and description, and the output file names
#   scripts/, tools/ (.sh .ps1 .js), docs/release.md
#                            the name as a word, the file names of the builds and the exe
# It never runs git, never renames a folder and never touches a key. After the apply it lists what
# is left to do by hand (the package can never change once the app is on Google Play, and the key
# files need the new name too). Run in Git Bash, from any folder.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$root/scripts/lib_release.sh"
presets="$root/export_presets.cfg"
apply=0
keep_package=0
new_name=""

fail() {
	echo "STOP: $1"
	exit 1
}

for arg in "$@"; do
	case "$arg" in
		--apply) apply=1 ;;
		--keep-package) keep_package=1 ;;
		-*) fail "unknown option '$arg'." ;;
		*) [ -z "$new_name" ] || fail "give the new name once, in quotes."; new_name="$arg" ;;
	esac
done
[ -n "$new_name" ] || fail "usage: scripts/rename.sh \"New Name\" [--keep-package] [--apply]"
printf '%s' "$new_name" | grep -qE '^[A-Za-z][A-Za-z0-9 ]*[A-Za-z0-9]$' || fail "the name '$new_name' must be letters, digits and single spaces, starting with a letter."
case "$new_name" in *"  "*) fail "the name has two spaces in a row." ;; esac

old_name="$(project_value "$root/project.godot" config/name)"
old_slug="$(app_slug "$presets")"
old_pkg="$(preset_value "$presets" "$PRESET_AAB" package/unique_name)"
old_exe="$(tr -d '\r' < "$presets" | sed -n 's|^export_path="build/windows/\(.*\)"$|\1|p' | head -n 1)"
[ -n "$old_name" ] && [ -n "$old_slug" ] && [ -n "$old_exe" ] || fail "could not read the old name, package or exe name from project.godot and export_presets.cfg."
new_nospace="$(printf '%s' "$new_name" | tr -d ' ')"
new_slug="$(printf '%s' "$new_nospace" | tr 'A-Z' 'a-z')"
new_exe="$new_nospace.exe"
new_pkg="${old_pkg%.*}.$new_slug"
if [ "$keep_package" -eq 1 ]; then
	new_slug="$old_slug"
	new_pkg="$old_pkg"
fi
[ "$new_name" != "$old_name" ] || [ "$new_slug" != "$old_slug" ] || fail "the new name is the old one."

echo "Name:       $old_name -> $new_name"
echo "File name:  $old_slug -> $new_slug (builds are $new_slug-debug.apk and so on)"
echo "Package:    $old_pkg -> $new_pkg$([ "$keep_package" -eq 1 ] && echo ' (kept, --keep-package)')"
echo "Windows exe: $old_exe -> $new_exe"
[ "$new_pkg" = "$old_pkg" ] || echo "WARNING: the package name can never change once the app is on Google Play. Only do this before the first upload."
echo

# The files each rule looks at. Folders that are not ours are skipped.
skip_dirs=(--exclude-dir=.git --exclude-dir=.godot --exclude-dir=build --exclude-dir=android --exclude-dir=docs --exclude-dir=node_modules)
code_files() { # files whose first lines hold the header
	cd "$root" && grep -rlE "^(#|//) ${old_name//./\\.}\\. Copyright 2026 Play, Inc\\." "${skip_dirs[@]}" --include='*.gd' --include='*.gdshader' --include='*.sh' --include='*.ps1' --include='*.js' . | sed 's|^\./||' | sort
}
script_files() { # scripts, tools and the release notes: the name as a word and the file names
	cd "$root" && { find scripts tools -type f \( -name '*.sh' -o -name '*.ps1' -o -name '*.js' \) 2> /dev/null; echo docs/release.md; } | sort
}

total_files=0
# change FILE LABEL ERE REPLACEMENT: counts the lines the rule matches, and changes them with --apply.
change() {
	local file="$1" label="$2" ere="$3" repl="$4" n skip="^(#|//) (${old_name//./\\.}|${new_name//./\\.})\\. Copyright"
	[ -f "$root/$file" ] || return 0
	# The header line is the header rule's business: not counted twice, and not changed twice when the new name holds the old one.
	n="$(grep -vE -- "$skip" "$root/$file" 2> /dev/null | grep -cE -- "$ere")"
	[ "${n:-0}" -gt 0 ] || return 0
	if [ "$apply" -eq 1 ]; then
		sed -i -E "\\@$skip@!s@$ere@$repl@g" "$root/$file"
	fi
	printf '  %-44s %3d line(s)  %s\n' "$file" "$n" "$label"
	total_files=$((total_files + 1))
}

esc() { printf '%s' "$1" | sed 's/[.[\*^$/&]/\\&/g'; }
o="$(esc "$old_name")"
oslug="$(esc "$old_slug")"
oexe="$(esc "$old_exe")"
opkg="$(esc "$old_pkg")"

echo "Changes$([ "$apply" -eq 1 ] || echo ' (dry run, nothing is written)'):"
change project.godot "config/name" "^config/name=\"$o\"" "config/name=\"$new_name\""
while IFS= read -r f; do
	[ -n "$f" ] || continue
	if [ "$apply" -eq 1 ]; then
		sed -i -E "1,3s@^(#|//) $o\\. Copyright@\\1 $new_name. Copyright@" "$root/$f"
	fi
	total_files=$((total_files + 1))
	headers=$((${headers:-0} + 1))
done < <(code_files)
printf '  %-44s %3d file(s)  first header line\n' "(every .gd .gdshader .sh .ps1 .js file)" "${headers:-0}"
for f in NOTICE README.md; do
	change "$f" "the name as a word" "\\b$o\\b" "$new_name"
	change "$f" "the source address" "bartbasi/$oslug\\b" "bartbasi/$new_slug"
done
change src/app/links.gd "the source address" "bartbasi/$oslug\\b" "bartbasi/$new_slug"
if [ "$keep_package" -eq 0 ]; then
	change export_presets.cfg "package name" "^package/unique_name=\"$opkg\"" "package/unique_name=\"$new_pkg\""
fi
change export_presets.cfg "app name" "^package/name=\"$o\"" "package/name=\"$new_name\""
change export_presets.cfg "Windows product name" "^application/(product_name|file_description)=\"$o\"" "application/\\1=\"$new_name\""
change export_presets.cfg "Windows exe" "build/windows/$oexe" "build/windows/$new_exe"
change export_presets.cfg "build file names" "build/$oslug-" "build/$new_slug-"
while IFS= read -r f; do
	[ -n "$f" ] || continue
	change "$f" "the exe name" "\\b$oexe\\b" "$new_exe"
	change "$f" "the file names" "\\b$oslug-(debug|release)" "$new_slug-\\1"
	change "$f" "the name as a word" "\\b$o\\b" "$new_name"
done < <(script_files)
# The living documents: CLAUDE.md, the agents' files and the design and art notes. Dated records
# (docs/reviews, soak, stops, bench, names, PROGRESS.md and the brief) keep the name they were
# written under, because they say what was built then.
living_docs() {
	cd "$root" && { echo CLAUDE.md; ls .claude/agents/*.md docs/*.md docs/design/*.md docs/art/*.md 2> /dev/null; } | grep -vE '^docs/(BRIEF|release|PROGRESS)\.md$' | sort -u
}
echo "  Only places where the word is plainly the game's name. A roller coaster is never touched:"
while IFS= read -r f; do
	[ -n "$f" ] || continue
	change "$f" "title line" "^# $o( \\(working title\\))?:" "# $new_name:"
	change "$f" "(working title ...)" "\\(working title $o\\)" "(called $new_name)"
	change "$f" "header example" "# $o\\. Copyright" "# $new_name. Copyright"
	change "$f" "the source address" "bartbasi([./])$oslug\\b" "bartbasi\\1$new_slug"
done < <(living_docs)
echo "  ($total_files file(s) in all.)"

# Lines that still hold the old name as a word and do not look like a ride (a name before it, like
# "Looping Coaster Prairie Tycoon", or a word after it, like "types"). The lead reads each one. Dated records,
# data files and the brief are not looked at.
doubtful_lines() {
	cd "$root" && grep -rInw --exclude='*.json' --exclude-dir=fixtures --exclude-dir=coasters -- "$old_name" \
		CLAUDE.md .claude src tests tools shaders prototypes scenes docs/*.md docs/design docs/art docs/store 2> /dev/null \
		| grep -vE '^docs/(BRIEF|PROGRESS|release)\.md:' \
		| grep -vE ":[0-9]+:[[:space:]]*(#|//) $o\\. Copyright" \
		| grep -vE "^[^:]+:[0-9]+:# $o( \\(working title\\))?:|\\(working title $o\\)|# $o\\. Copyright|\\b$oexe\\b" \
		| grep -vE "[A-Z][A-Za-z-]+ $o\\b|\\b$o (types?|pieces?|extras|goals?|cars|physics|supports|track|riders|stations?|[0-9])" \
		| grep -vF -- "$new_name" | cut -c1-210
}

echo
echo "Doubtful lines, the old name as a word that is not plainly a ride (the lead decides each one):"
doubtful_lines | sed 's/^/  /'
echo
echo "By hand, in this order:"
echo "  1. Run: godot --headless --path . --import, then the tests (tests/project/ checks headers, NOTICE and the presets)."
echo "  2. The log prefix \"$(printf '%s' "$old_slug"): \" printed by the debug build (src/app/frame_log.gd and others) is what scripts/phone_check.sh"
echo "     and the bench scripts search for. They are lower case words in code, so this script leaves them. Change both together or neither."
echo "  3. The key files need the new file name too: copy $old_slug-release.keystore and $old_slug-release-password.txt in"
echo "     %APPDATA%\\Godot\\keystores to $new_slug-... (or set KEY_NAME=$old_slug when running scripts/release.sh). The alias stays as it is:"
echo "     put 'alias: <name>' in the password file if it is not $new_slug."
echo "  4. Godot's user data folder on Windows follows config/name, so saves of a dev run do not move with it."
echo "  5. Rename the repo folder, update CLAUDE.md and docs/, set the app name in the store, and redo the store text (docs/store/)."
echo "  6. Run scripts/check_release.sh after the next release build."
if [ "$apply" -ne 1 ]; then
	echo
	echo "Dry run. Nothing was changed. Add --apply to make the changes."
fi
