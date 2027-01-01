#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Builds the signed release files from one commit, then checks them:
#   an Android App Bundle (.aab) to upload to Google Play, and a signed .apk to share.
#   scripts/release.sh                 build HEAD
#   scripts/release.sh --ref <ref>     build another commit, branch or tag
#   scripts/release.sh --key-info      show the release key's alias and SHA-256, build nothing
#
# The game is built from a copy of the commit (git archive, read only) inside build/, so a busy
# working tree can never get into a release, and no git command that changes anything runs.
# Files that are not committed are not in the release: commit first. The scripts that build and
# check the files are the ones of the commit, so a release is one commit and nothing else.
#
# The key lives outside the repo, in %APPDATA%\Godot\keystores\ (names come from the package):
#   <name>-release.keystore            the upload key
#   <name>-release-password.txt        a line "password: <text>", and optionally "alias: <name>"
# The password is read here and handed to Godot only through GODOT_ANDROID_KEYSTORE_RELEASE_*
# environment variables, for this run. It is never printed, never an argument and never written
# into the project. Everything Godot and Gradle print goes through a filter that hides it and the
# account's folders. The debug key is never used. The key must match the SHA-256 recorded in
# scripts/release_cert.sha256, or nothing is built.
#
# Environment (all optional):
#   KEY_NAME   use <KEY_NAME>-release.keystore instead of the name from the package
#   KEYS_DIR   another folder than %APPDATA%\Godot\keystores (for a test with a throwaway key;
#              it may not be inside the repo)
#   RELEASE_CERT_SHA256   replaces scripts/release_cert.sha256 (for the same test only)
#
# Godot 4.7.2 must be on PATH as "godot". Exit 0 only when both files are built and checked.
# Run in Git Bash, from any folder. Run one Godot at a time. Needs about 2.5 GB of free memory.

set -uo pipefail
set +x

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$root/scripts/lib_release.sh"
want_version="4.7.2.stable"
attempts=3
ref="HEAD"
key_info=0
started="$(date +%s)"

fail() {
	echo "RELEASE FAILED: $1"
	exit 1
}

while [ "$#" -gt 0 ]; do
	case "$1" in
		--ref) ref="${2:-}"; [ -n "$ref" ] || fail "--ref needs a commit, branch or tag."; shift ;;
		--key-info) key_info=1 ;;
		*) fail "unknown option '$1'. Options: --ref <ref>, --key-info." ;;
	esac
	shift
done

for tool in git tar timeout unzip keytool cygpath sha256sum; do
	command -v "$tool" > /dev/null 2>&1 || fail "'$tool' was not found. Run this script in Git Bash with the JDK on PATH."
done

# The key ---------------------------------------------------------------------

# load_key PRESETS_FILE: sets keystore, alias_name and the three GODOT_ANDROID_KEYSTORE_RELEASE_*
# variables. The password never leaves these variables.
load_key() {
	local presets="$1" base
	base="${KEY_NAME:-$(app_slug "$presets")}"
	[ -n "$base" ] || fail "no package name in export_presets.cfg."
	if [ -n "${KEYS_DIR:-}" ]; then
		keys_dir="$KEYS_DIR"
	else
		[ -n "${APPDATA:-}" ] || fail "APPDATA is not set. Run this script in Git Bash on Windows."
		keys_dir="$(cygpath -u "$APPDATA")/Godot/keystores"
	fi
	keys_dir="$(cd "$keys_dir" 2> /dev/null && pwd)" || fail "the key folder does not exist: ${KEYS_DIR:-%APPDATA%\\Godot\\keystores}."
	case "$keys_dir/" in
		"$root"/*) fail "the key folder is inside the repo. Keys live outside it." ;;
	esac
	keystore="$keys_dir/$base-release.keystore"
	password_file="$keys_dir/$base-release-password.txt"
	[ -f "$keystore" ] || fail "no release key. It must be $base-release.keystore in the keystores folder (see docs/release.md)."
	[ -f "$password_file" ] || fail "no password file. It must be $base-release-password.txt in the keystores folder (see docs/release.md)."
	GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(sed -n 's/^password: *//p' "$password_file" | tr -d '\r' | head -n 1)"
	[ -n "$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD" ] || fail "the password file has no 'password: ' line."
	alias_name="$(sed -n 's/^alias: *//p' "$password_file" | tr -d '\r' | head -n 1)"
	alias_name="${alias_name:-$base}"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
	GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$(cygpath -m "$keystore")"
	export GODOT_ANDROID_KEYSTORE_RELEASE_PATH
	export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$alias_name"
	# keytool reads the password from the environment variable named after -storepass:env, so it
	# is never an argument.
	cert_sha="$(keytool -list -v -keystore "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" -alias "$alias_name" -storepass:env GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD 2> /dev/null | tr -d '\r' | sed -n 's/^[[:space:]]*SHA256: //p' | head -n 1 | colon_upper || true)"
	[ -n "$cert_sha" ] || fail "keytool could not read alias '$alias_name' in the release key with that password. Nothing was built."
}

if [ "$key_info" -eq 1 ]; then
	load_key "$root/export_presets.cfg"
	echo "Alias: $alias_name"
	echo "Certificate SHA-256: $cert_sha"
	pin="$(pinned_cert "$root" || true)"
	if [ -z "$pin" ]; then
		echo "Nothing is recorded yet. Put that SHA-256 in scripts/release_cert.sha256 (see docs/release.md)."
	elif [ "$pin" = "$cert_sha" ]; then
		echo "It matches the recorded one."
	else
		echo "It does NOT match the recorded one: $pin"
		exit 1
	fi
	exit 0
fi

# The commit ------------------------------------------------------------------

command -v godot > /dev/null 2>&1 || fail "Godot was not found as 'godot'. Install Godot $want_version."
version="$(godot --version | tr -d '\r' | tail -n 1)"
case "$version" in
	"$want_version"*) echo "Godot $version" ;;
	*) fail "This project needs Godot $want_version, but 'godot' is version '$version'." ;;
esac
case "$root" in
	*" "*) fail "the repo's path has a space in it, and Gradle does not like that. Run it from a folder without one." ;;
esac
git -C "$root" rev-parse --verify --quiet "$ref^{commit}" > /dev/null || fail "'$ref' is not a commit, branch or tag here."
commit="$(git -C "$root" rev-parse "$ref^{commit}")"
echo "Commit: $commit ($ref)"
dirty="$(git -C "$root" status --porcelain 2> /dev/null | wc -l | tr -d ' ')"
if [ "$ref" = "HEAD" ] && [ "$dirty" != "0" ]; then
	echo "Note: the working tree has $dirty uncommitted change(s). They are NOT in this release. Only commit $commit is."
fi

mkdir -p "$root/build"
: > "$root/build/.gdignore"
work="$(mktemp -d "$root/build/r.XXXXXX")" || fail "no temporary folder in build/."
trap 'rm -rf "$work"' EXIT
git -C "$root" archive "$ref^{commit}" | tar -x -C "$work" || fail "the copy of the commit failed."
for f in scripts/check_release.sh scripts/lib_release.sh project.godot export_presets.cfg; do
	[ -f "$work/$f" ] || fail "the commit has no $f. Commit the release scripts and presets first."
done
presets="$work/export_presets.cfg"
slug="$(app_slug "$presets")"
vname="$(preset_value "$presets" "$PRESET_AAB" version/name)"
vcode="$(preset_value "$presets" "$PRESET_AAB" version/code)"
base="$(release_base "$presets")"
[ -n "$slug" ] && [ -n "$vname" ] && [ -n "$vcode" ] || fail "the commit's export_presets.cfg has no package or version in the '$PRESET_AAB' preset."
echo "App: $(project_value "$work/project.godot" config/name), package $(preset_value "$presets" "$PRESET_AAB" package/unique_name), version $vname, code $vcode."

# The pin and the key. The pin comes from the commit, so the recorded value is part of the release.
pin="$(pinned_cert "$work" || true)"
[ -n "$pin" ] || fail "no certificate SHA-256 is recorded in scripts/release_cert.sha256 in this commit. Run scripts/release.sh --key-info, record it, and commit."
load_key "$presets"
# The longest paths come first, so a path inside another one is hidden whole.
mask_setup "$keystore" "[keystore]" "$password_file" "[password file]" "$keys_dir" "[keystores]" \
	"${TEMP:-}" "%TEMP%" "${APPDATA:-}" "%APPDATA%" "${USERPROFILE:-}" "%USERPROFILE%"
[ "$cert_sha" = "$pin" ] || fail "the release key's SHA-256 ($cert_sha) is not the recorded one ($pin). Nothing was built."
echo "Release key: alias $alias_name, SHA-256 matches the recorded one."

# The Gradle build template, for the bundle -------------------------------------

appdata_u="$(cygpath -u "${APPDATA:-}")"
source_zip="$appdata_u/Godot/export_templates/$want_version/android_source.zip"
[ -f "$source_zip" ] || fail "the Android build template is missing: %APPDATA%\\Godot\\export_templates\\$want_version\\android_source.zip"
echo "Unpacking the Android build template..."
mkdir -p "$work/android/build"
unzip -q "$source_zip" -d "$work/android/build" || fail "the build template did not unpack."
printf '%s' "$want_version" > "$work/android/.build_version"
# Keep Godot's importer out of the template. Gradle runs without a daemon, because Godot waits
# for Gradle to close its output and a daemon keeps it open (this edits the copy only).
: > "$work/android/.gdignore"
: > "$work/android/build/.gdignore"
# The template lets Gradle take 4.5 GB. This game needs far less, and the PC has 12 GB for everything.
printf '\norg.gradle.daemon=false\norg.gradle.jvmargs=-Xmx1536m\norg.gradle.workers.max=2\n' >> "$work/android/build/gradle.properties"
export GRADLE_OPTS="${GRADLE_OPTS:-} -Dorg.gradle.daemon=false"

# Import and export -------------------------------------------------------------

# run_godot SECONDS ARGS...: one headless run through the waiting line (scripts/cpu.sh), filtered.
# Returns Godot's exit code.
run_godot() {
	local limit="$1" code
	shift
	bash "$work/scripts/cpu.sh" "$limit" "$@" 2>&1 | mask
	code="${PIPESTATUS[0]}"
	return "$code"
}

echo "Importing the project (a fresh copy, so this takes a minute or two)..."
imported=0
class_cache="$work/.godot/global_script_class_cache.cfg"
for n in $(seq 1 "$attempts"); do
	rm -f "$class_cache"
	code=0
	run_godot 900 --path "$work" --import || code=$?
	if [ "$code" -eq 0 ] && [ -s "$class_cache" ]; then
		imported=1
		break
	fi
	echo "Import attempt $n of $attempts did not finish (exit code $code)."
done
[ "$imported" -eq 1 ] || fail "the import did not finish after $attempts attempts. Read the output above."

mkdir -p "$work/build/out" "$work/build/tmp"
export_tmp="$(cygpath -w "$work/build/tmp")"
apk="$work/build/out/$base.apk"
aab="$work/build/out/$base.aab"

# export_one LABEL PRESET FILE: Godot can exit 0 when an export fails, so the file is checked too:
# it must be new, over 1 MB and a valid zip. Up to $attempts tries.
export_one() {
	local label="$1" preset="$2" out="$3" n code t0
	echo "Exporting the $label..."
	for n in $(seq 1 "$attempts"); do
		t0="$(date +%s)"
		rm -f "$out" "$out.idsig"
		code=0
		GODOT_TEMP="$export_tmp" run_godot 1800 --path "$work" --export-release "$preset" "$out" || code=$?
		if [ "$code" -eq 0 ] && [ -f "$out" ] && [ "$(stat -c %Y "$out")" -ge "$t0" ] \
			&& [ "$(wc -c < "$out")" -gt 1048576 ] && unzip -tq "$out" > /dev/null 2>&1; then
			rm -f "$out.idsig"
			echo "Built the $label: $(( $(wc -c < "$out") / 1048576 )) MB, $(( $(date +%s) - t0 )) s."
			return 0
		fi
		echo "Export attempt $n of $attempts failed (exit code $code)."
		rm -f "$out"
	done
	fail "the $label was not made after $attempts attempts. Read the output above."
}

export_one "signed APK" "$PRESET_APK" "$apk"
export_one "signed AAB (Gradle, this takes a few minutes)" "$PRESET_AAB" "$aab"

# Check ---------------------------------------------------------------------------

echo
code=0
bash "$work/scripts/check_release.sh" "$apk" "$aab" 2>&1 | mask
code="${PIPESTATUS[0]}"
[ "$code" -eq 0 ] || fail "the release check did not pass (exit code $code). Read the output above. Nothing was copied to build/release/."

# Keep the two files ----------------------------------------------------------------

dest="$root/build/release"
mkdir -p "$dest"
cp "$apk" "$dest/$base.apk" && cp "$aab" "$dest/$base.aab" || fail "could not copy the files to build/release/."
{
	echo "App: $(project_value "$work/project.godot" config/name)"
	echo "Package: $(preset_value "$presets" "$PRESET_AAB" package/unique_name)"
	echo "Version name: $vname"
	echo "Version code: $vcode"
	echo "Commit: $commit"
	echo "Built: $(date -u +%Y-%m-%dT%H:%MZ)"
	echo "Certificate SHA-256: $cert_sha"
	echo "SHA-256 of the files:"
	( cd "$dest" && sha256sum "$base.aab" "$base.apk" )
} > "$dest/$base.txt"
unset GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD

echo
echo "Release built in $(( $(date +%s) - started )) s, from commit $commit."
echo "  Upload to Google Play:  build/release/$base.aab"
echo "  Share directly:         build/release/$base.apk"
echo "  Record of this build:   build/release/$base.txt"
