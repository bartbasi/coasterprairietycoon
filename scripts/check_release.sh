#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Checks the two signed release files. Run from any folder, in Git Bash:
#   scripts/check_release.sh [apk] [aab]     (default: build/release/<name>-<version>-<code>.apk and .aab)
# scripts/release.sh runs it after the build, on the copy it built from.
#
# The package, version and file names are read from export_presets.cfg and project.godot, so a
# new name needs no change here. For the presets it checks that the three Android presets agree
# on package and version, that the two release presets are the debug preset except for the
# output file and the Gradle switches, that no preset asks for a permission, and that
# project.godot's config/version is the version name.
# For the APK and the AAB alike it checks that:
#   1. package, version code, version name and target SDK 36 are right;
#   2. the file is not debuggable, has allowBackup false, a landscape and resizable activity and
#      the configChanges a foldable needs;
#   3. the manifest requests no permission (INTERNET and everything Gradle might add included),
#      has no queries, no service and no component beyond the ones Godot's template has, and
#      exports nothing but the launcher and the profile installer's receiver;
#   4. the file is signed by the recorded release key (SHA-256 printed), not by the debug key,
#      and the certificate is valid past 2033 (Google Play's rule);
#   5. only arm64-v8a native code is inside, and each library's segments are aligned to 16 KB;
#   6. no file from tools/, tests/, docs/, prototypes/ or scripts/ is inside, no key or
#      password file, LICENSE, NOTICE and the font license are inside and equal to the repo's,
#      and the files under data/ are the same set as in the repo;
#   7. no path under a Users folder and no key folder path is inside any file;
#   8. the three launcher icon layers are inside;
#   9. every bundled part (Java package, native library) is credited in NOTICE and README.md.
# The size is printed by part. An AAB's manifest is protobuf, so its manifest and resource table
# are copied into a small zip that aapt2 can read.
#
# The recorded key is the one in scripts/release_cert.sha256 (RELEASE_CERT_SHA256 in the
# environment replaces it, for a test with a throwaway key only).
#
# Exit code 0: every check passed. 1: a check failed or a tool is missing. 2: only a bundled part
# is not credited.
#
# Needs the Android SDK build-tools (C:\Android\Sdk, or set ANDROID_SDK), the JDK (keytool,
# jarsigner, jar) and unzip, all on PATH in Git Bash.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$root/scripts/lib_release.sh"
presets="$root/export_presets.cfg"
sdk="${ANDROID_SDK:-C:/Android/Sdk}"
want_target_sdk="36"
page_align=16384
base="$(release_base "$presets")"
apk="${1:-$root/build/release/$base.apk}"
aab="${2:-$root/build/release/$base.aab}"
# The only components the manifest may hold. Godot's template has these. Anything else came from
# a library Gradle added: stop and look.
allowed_components="activity com.godot.game.GodotApp
activity org.godotengine.godot.utils.ProcessPhoenix
activity-alias com.godot.game.GodotAppLauncher
provider androidx.core.content.FileProvider
provider androidx.startup.InitializationProvider
receiver androidx.profileinstaller.ProfileInstallReceiver"
failed=0
uncredited=0

fail() {
	echo "FAIL: $1"
	failed=1
}

for f in "$apk" "$aab"; do
	if [ ! -f "$f" ]; then
		echo "There is no file at $f. Build it first (scripts/release.sh)."
		exit 1
	fi
done
apk="$(cd "$(dirname "$apk")" && pwd)/$(basename "$apk")"
aab="$(cd "$(dirname "$aab")" && pwd)/$(basename "$aab")"
tools_dir="$(ls -d "$sdk"/build-tools/*/ 2> /dev/null | sort -V | tail -n 1)"
tools_dir="${tools_dir%/}"
pick() { # a build tool: .exe, .bat or plain
	local n
	for n in "$tools_dir/$1.exe" "$tools_dir/$1.bat" "$tools_dir/$1"; do
		[ -f "$n" ] && { echo "$n"; return; }
	done
}
aapt2="$(pick aapt2)"
apksigner="$(pick apksigner)"
dexdump="$(pick dexdump)"
zipalign="$(pick zipalign)"
if [ -z "$tools_dir" ] || [ -z "$aapt2" ] || [ -z "$apksigner" ] || [ -z "$dexdump" ]; then
	echo "aapt2, apksigner and dexdump were not found in $sdk/build-tools. Install Android SDK Build-Tools, or set ANDROID_SDK."
	exit 1
fi
for tool in unzip keytool jarsigner jar od; do
	command -v "$tool" > /dev/null 2>&1 || { echo "'$tool' was not found. Run this in Git Bash with the JDK on PATH."; exit 1; }
done

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# The presets -----------------------------------------------------------------

echo "== Presets =="
for key in package/unique_name version/code version/name; do
	d="$(preset_value "$presets" "$PRESET_DEBUG" "$key")"
	a="$(preset_value "$presets" "$PRESET_APK" "$key")"
	b="$(preset_value "$presets" "$PRESET_AAB" "$key")"
	if [ -n "$d" ] && [ "$d" = "$a" ] && [ "$d" = "$b" ]; then
		echo "OK: $key is $d in the debug, APK and AAB presets."
	else
		fail "$key differs between the presets (debug '$d', APK '$a', AAB '$b'). They must agree (scripts/set_version.sh)."
	fi
done
want_package="$(preset_value "$presets" "$PRESET_AAB" package/unique_name)"
want_code="$(preset_value "$presets" "$PRESET_AAB" version/code)"
want_name="$(preset_value "$presets" "$PRESET_AAB" version/name)"
echo "Expected: package $want_package, version code $want_code, version name $want_name, target SDK $want_target_sdk."
project_version="$(project_value "$root/project.godot" config/version)"
if [ "$project_version" = "$want_name" ]; then
	echo "OK: project.godot config/version is $project_version, the version name."
else
	fail "project.godot config/version is '$project_version', the presets say '$want_name'. The About screen shows config/version."
fi
case "$want_code" in
	''|*[!0-9]*) fail "the version code '$want_code' is not a whole number." ;;
esac
if [ "$(tr -d '\r' < "$presets" | grep -c '^permissions/.*=true')" -ne 0 ] || \
	[ "$(tr -d '\r' < "$presets" | grep '^permissions/custom_permissions=' | grep -vc 'PackedStringArray()')" -ne 0 ]; then
	fail "export_presets.cfg asks for a permission."
else
	echo "OK: no preset asks for any permission."
fi
# A preset's lines, without the headers and the keys that may differ between the three.
preset_body() {
	tr -d '\r' < "$presets" | awk -v want="$1" '
		/^\[preset\.[0-9]+\]$/ { sec = $0; sub(/^\[preset\./, "", sec); sub(/\]$/, "", sec); inside = 0; next }
		/^\[preset\.[0-9]+\.options\]$/ { o = $0; sub(/^\[preset\./, "", o); sub(/\.options\]$/, "", o); inside = (o == idx); next }
		/^name="/ { v = $0; sub(/^name="/, "", v); sub(/"$/, "", v); if (v == want) { idx = sec; inside = 1 } ; next }
		inside && !/^(runnable|export_path|gradle_build\/use_gradle_build|gradle_build\/export_format|gradle_build\/target_sdk)=/ { print }'
}
debug_body="$(preset_body "$PRESET_DEBUG")"
for p in "$PRESET_APK" "$PRESET_AAB"; do
	body="$(preset_body "$p")"
	if [ -z "$body" ]; then
		fail "there is no preset named '$p' in export_presets.cfg."
	elif [ "$body" = "$debug_body" ]; then
		echo "OK: the '$p' preset is the debug preset in every setting but the output file and the Gradle switches."
	else
		diff <(printf '%s\n' "$debug_body") <(printf '%s\n' "$body") | head -n 20
		fail "the '$p' preset differs from the debug preset (see above). Icons, filters, screen and permission settings must be the same."
	fi
done
[ "$(preset_value "$presets" "$PRESET_APK" gradle_build/use_gradle_build)" = "false" ] || fail "the APK preset uses Gradle. Only the AAB preset may."
[ "$(preset_value "$presets" "$PRESET_AAB" gradle_build/use_gradle_build)" = "true" ] || fail "the AAB preset does not use Gradle."
[ "$(preset_value "$presets" "$PRESET_AAB" gradle_build/export_format)" = "1" ] || fail "the AAB preset does not export a bundle (export_format must be 1)."
[ "$(preset_value "$presets" "$PRESET_AAB" gradle_build/target_sdk)" = "$want_target_sdk" ] || fail "the AAB preset's target SDK is not $want_target_sdk."
for p in "$PRESET_APK" "$PRESET_AAB"; do
	if [ "$(preset_value "$presets" "$p" architectures/arm64-v8a)" = "true" ] && \
		[ "$(preset_value "$presets" "$p" architectures/armeabi-v7a)$(preset_value "$presets" "$p" architectures/x86)$(preset_value "$presets" "$p" architectures/x86_64)" = "falsefalsefalse" ]; then
		echo "OK: the '$p' preset builds arm64-v8a only."
	else
		fail "the '$p' preset does not build arm64-v8a only."
	fi
done

pin="$(pinned_cert "$root" || true)"
if [ -n "$pin" ]; then
	echo "Recorded release key SHA-256: $pin"
else
	fail "no release key SHA-256 is recorded (scripts/release_cert.sha256), so the signature cannot be checked."
fi

# The manifest ----------------------------------------------------------------

# check_manifest LABEL SOURCE: SOURCE is an APK, or a zip with AndroidManifest.xml.
check_manifest() {
	local label="$1" src="$2" manifest got changes perm_out perm_lines bad comps elem name exp auth dup dval n_comp n_allowed
	manifest="$("$aapt2" dump xmltree --file AndroidManifest.xml "$src" 2> /dev/null | tr -d '\r' | sed 's|http://schemas.android.com/apk/res/android:||')"
	if [ -z "$manifest" ]; then
		fail "aapt2 could not read the manifest of the $label."
		return
	fi
	mval() { grep -m1 -E "A: $1[(=]" <<< "$manifest" | sed 's/^[^=]*=//; s/ (Raw:.*//; s/^"//; s/"$//'; }
	expect() { # attribute, expected value, meaning
		got="$(mval "$1")"
		if [ "$got" = "$2" ]; then
			echo "OK: $1 is $got ($3)."
		else
			fail "$1 is '$got' in the $label, expected $2 ($3)."
		fi
	}
	got="$(mval package)"
	[ "$got" = "$want_package" ] && echo "OK: package is $got." || fail "package is '$got' in the $label, expected '$want_package'."
	got="$(mval versionCode)"
	[ "$got" = "$want_code" ] && echo "OK: version code is $got." || fail "version code is '$got' in the $label, expected '$want_code'."
	got="$(mval versionName)"
	[ "$got" = "$want_name" ] && echo "OK: version name is $got." || fail "version name is '$got' in the $label, expected '$want_name'."
	expect targetSdkVersion "$want_target_sdk" "Google Play's target"
	echo "Info: minSdkVersion is $(mval minSdkVersion), compileSdkVersion is $(mval compileSdkVersion)."
	expect allowBackup false "no backup of saves"
	expect resizeableActivity true "a foldable can resize it"
	expect appCategory 0 "game"
	got="$(mval screenOrientation)"
	case "$got" in
		0|6|8|11) echo "OK: screenOrientation is $got (landscape)." ;;
		*) fail "screenOrientation is '$got' in the $label, expected a landscape value (0, 6, 8 or 11)." ;;
	esac
	changes="$(mval configChanges)"
	if [ -n "$changes" ] && [ $(( changes & 0x1d80 )) -eq $(( 0x1d80 )) ]; then
		echo "OK: configChanges is $changes, it includes 0x1d80 (what a foldable needs)."
	else
		fail "configChanges is '$changes' in the $label, it must include 0x1d80."
	fi
	dval="$(mval debuggable)"
	case "$dval" in
		""|false|"(type 0x12)0x0") echo "OK: the $label is not debuggable." ;;
		*) fail "the $label sets debuggable ($dval). A release must not." ;;
	esac
	if [ -n "$(mval usesCleartextTraffic)" ]; then
		fail "usesCleartextTraffic is set in the $label."
	fi
	# Permissions: aapt2's list, and any permission element anywhere in the manifest.
	perm_out="$("$aapt2" dump permissions "$src" 2> /dev/null | tr -d '\r' | grep -v '^package' | grep -v '^warn' | grep -v '^$' || true)"
	perm_lines="$(printf '%s\n' "$manifest" | grep -E 'E: (uses-permission|uses-permission-sdk-23|permission|permission-group|permission-tree) ' || true)"
	if [ -n "$perm_out" ] || [ -n "$perm_lines" ]; then
		printf '%s\n%s\n' "$perm_out" "$perm_lines"
		printf '%s\n' "$manifest" | grep -E -A3 'E: (uses-permission|uses-permission-sdk-23|permission) ' | grep 'name(' | sed 's/^ */  /'
		fail "the $label requests or defines permissions. It must have none, not even INTERNET."
	else
		echo "OK: the $label requests no permissions."
	fi
	bad="$(printf '%s\n' "$manifest" | grep -E 'E: (queries|service|uses-library|uses-native-library|uses-configuration) ' || true)"
	if [ -n "$bad" ]; then
		printf '%s\n' "$bad"
		fail "the manifest of the $label has an element the template does not (queries, service, uses-library). Look at it."
	fi
	if printf '%s\n' "$manifest" | grep "E: profileable" > /dev/null; then
		echo "Note: the manifest has <profileable shell=true>. It is Godot's template. It lets the phone's shell tool, not other apps, take a profile."
	fi
	# Components: element, name, exported, authority.
	comps="$(printf '%s\n' "$manifest" | awk '
		function flush() { if (elem != "") print elem "|" name "|" exported "|" auth; elem = ""; name = ""; exported = "unset"; auth = "" }
		/E: / {
			flush()
			if ($0 ~ /E: (activity|activity-alias|provider|receiver|service) /) { elem = $2; exported = "unset" }
			next
		}
		elem != "" && /A: name\(/ && name == "" { name = $0; sub(/^[^"]*"/, "", name); sub(/".*$/, "", name) }
		elem != "" && /A: exported\(/ { exported = $0; sub(/.*\)=/, "", exported); sub(/ .*$/, "", exported) }
		elem != "" && /A: authorities\(/ { auth = $0; sub(/^[^"]*"/, "", auth); sub(/".*$/, "", auth) }
		END { flush() }')"
	echo "Components of the $label (kind, name, exported, authority):"
	printf '%s\n' "$comps" | sed 's/^/  /'
	while IFS='|' read -r elem name exp auth; do
		[ -n "$elem" ] || continue
		if ! printf '%s\n' "$allowed_components" | grep -qxF "$elem $name"; then
			fail "the $label has the component $elem $name, which Godot's template does not. Look at it."
		fi
		# Only the launcher alias and the profile installer's receiver (guarded by the DUMP
		# permission, which only the system shell holds) may be open.
		if [ "$exp" = "true" ] && [ "$name" != "com.godot.game.GodotAppLauncher" ] && [ "$name" != "androidx.profileinstaller.ProfileInstallReceiver" ]; then
			fail "the $label exports $elem $name. Only the launcher alias may be open."
		fi
	done <<< "$comps"
	n_comp="$(printf '%s\n' "$comps" | grep -c .)"
	n_allowed="$(printf '%s\n' "$allowed_components" | grep -c .)"
	[ "$n_comp" -eq "$n_allowed" ] || fail "the $label has $n_comp components, Godot's template has $n_allowed."
	dup="$(printf '%s\n' "$comps" | awk -F'|' '$4 != "" { print $4 }' | sort | uniq -d)"
	if [ -n "$dup" ]; then
		echo "Note: two providers in the $label share the authority $dup. Android registers one of them. It is known and harmless: nothing is exported."
	fi
}

# The signature ---------------------------------------------------------------

# check_valid_until LABEL FILE: Google Play needs a certificate valid past 22 October 2033.
check_valid_until() {
	local label="$1" f="$2" line year
	line="$(keytool -printcert -jarfile "$f" 2> /dev/null | tr -d '\r' | grep -m1 'Valid from' || true)"
	if [ -z "$line" ]; then
		echo "Note: the validity of the $label's certificate could not be read with keytool."
		return
	fi
	year="$(printf '%s\n' "$line" | sed 's/.*until: //' | grep -oE '[0-9]{4}' | tail -n 1)"
	echo "Certificate: ${line#Valid from: }"
	if [ -n "$year" ] && [ "$year" -ge 2034 ]; then
		echo "OK: the certificate is valid past 2033."
	else
		fail "the $label's certificate ends in '$year'. Google Play needs one that is valid past 22 October 2033."
	fi
}

# The files -------------------------------------------------------------------

# elf_min_align FILE: the smallest alignment of the loadable segments of a 64 bit ELF file, or 0.
elf_min_align() {
	local f="$1" magic phoff phsz phnum i off t a min=0
	magic="$(od -An -tx1 -N5 "$f" | tr -d ' \n')"
	[ "$magic" = "7f454c4602" ] || { echo 0; return; }
	phoff="$(od -An -tu8 -j32 -N8 "$f" | tr -d ' ')"
	phsz="$(od -An -tu2 -j54 -N2 "$f" | tr -d ' ')"
	phnum="$(od -An -tu2 -j56 -N2 "$f" | tr -d ' ')"
	for ((i = 0; i < phnum; i++)); do
		off=$((phoff + i * phsz))
		t="$(od -An -tu4 -j"$off" -N4 "$f" | tr -d ' ')"
		[ "$t" = "1" ] || continue
		a="$(od -An -tu8 -j$((off + 48)) -N8 "$f" | tr -d ' ')"
		if [ "$min" -eq 0 ] || [ "$a" -lt "$min" ]; then min="$a"; fi
	done
	echo "$min"
}

# check_common KIND FILE: everything that is the same for the APK and the AAB.
# KIND is apk or aab. It finds where the game's own files, the libraries and the code sit.
check_common() {
	local kind="$1" f="$2" entries libs assets lib_prefix dex_glob leaked bad n_all libentry local_so a w
	local repo_data file_data stray only_repo only_file m descriptors roots parts part word in_notice in_readme
	local stored sz ex
	entries="$(unzip -Z1 "$f")"
	n_all="$(printf '%s\n' "$entries" | grep -c .)"
	echo
	echo "== Everything the $kind bundles, except res/ and the game's own files ($n_all entries in all) =="
	unzip -l "$f" | grep -v -E "[[:space:]](base/)?res/" | grep -v -E "[[:space:]][A-Za-z]+/assets/|[[:space:]]assets/"
	assets="$(printf '%s\n' "$entries" | grep -E '(^|/)assets/NOTICE$' | head -n 1 | sed 's|NOTICE$||')"
	if [ -z "$assets" ]; then
		fail "the $kind holds no assets/NOTICE, so the game's files cannot be found."
		assets="assets/"
	fi
	echo "The game's files sit under $assets ($(printf '%s\n' "$entries" | grep -c "^$assets") entries, by folder:)"
	printf '%s\n' "$entries" | grep "^$assets" | sed "s|^$assets||" | awk -F/ 'NF > 1 { print $1 }' | sort | uniq -c | sort -rn | head -n 12 | sed 's/^/  /'
	if [ "$kind" = "apk" ]; then lib_prefix="lib/"; dex_glob="classes*.dex"; else lib_prefix="base/lib/"; dex_glob="base/dex/classes*.dex"; fi

	echo
	echo "== Native libraries ($kind) =="
	libs="$(printf '%s\n' "$entries" | grep -E "^${lib_prefix}" || true)"
	printf '%s\n' "$libs"
	if [ -z "$libs" ]; then
		fail "the $kind holds no native libraries."
	elif printf '%s\n' "$libs" | grep -v "^${lib_prefix}arm64-v8a/" | grep . > /dev/null; then
		fail "native code for another architecture is inside the $kind. Only arm64-v8a is allowed."
	else
		echo "OK: only arm64-v8a native code."
	fi
	# 16 KB pages: Google Play needs every library's loadable segments aligned to 16384 bytes.
	mkdir -p "$work/so"
	for libentry in $(printf '%s\n' "$libs" | grep '[.]so$'); do
		local_so="$work/so/lib.so"
		unzip -p "$f" "$libentry" > "$local_so" 2> /dev/null
		a="$(elf_min_align "$local_so")"
		if [ "$a" -ge "$page_align" ]; then
			echo "OK: ${libentry##*/} is aligned to $a bytes (16 KB pages work)."
		else
			fail "${libentry##*/} has segments aligned to '$a' bytes. Google Play needs $page_align (16 KB pages)."
		fi
		rm -f "$local_so"
	done
	# Stored (uncompressed) libraries must also start on a 16 KB boundary in the file. Compressed
	# ones are unpacked when the app is installed, and then the zip does not matter.
	stored="$(unzip -v "$f" | awk -v p="$lib_prefix" '$2 == "Stored" && index($NF, p) == 1 && $NF ~ /[.]so$/ { n++ } END { print n + 0 }')"
	if [ "$stored" -eq 0 ]; then
		echo "Note: the libraries are stored compressed in the $kind (unpacked at install), so the zip's own alignment does not apply."
	elif [ "$kind" = "apk" ] && [ -n "$zipalign" ]; then
		if "$zipalign" -c -P 16 4 "$f" > /dev/null 2>&1; then
			echo "OK: the $stored stored libraries start on 16 KB boundaries (zipalign -c -P 16)."
		else
			fail "stored libraries are not aligned to 16 KB in the APK (zipalign -c -P 16 4 failed)."
		fi
	else
		echo "Note: $stored libraries are stored uncompressed. For a bundle, Google Play's tooling does the zip alignment of what it makes. Its upload page is the last word."
	fi

	echo
	echo "== Files that must not be inside the $kind =="
	leaked="$(printf '%s\n' "$entries" | grep -E '(^|/)assets/(tools|tests|docs|prototypes|scripts)/' || true)"
	if [ -n "$leaked" ]; then
		printf '%s\n' "$leaked" | head -n 20
		fail "left-out folders are inside the $kind."
	else
		echo "OK: none of tools/, tests/, docs/, prototypes/, scripts/ is inside."
	fi
	bad="$(printf '%s\n' "$entries" | grep -E '[.]keystore$|[.]jks$|[.]p12$|[.]pfx$|[.]pem$|password|export_presets[.]cfg$|(^|/)[.]git(/|$)|[.](sh|ps1|bat|md|log|tmp)$' || true)"
	if [ -n "$bad" ]; then
		printf '%s\n' "$bad" | head -n 20
		fail "the $kind holds key, password, script, document or log files."
	else
		echo "OK: no key, password, script, document or log file is inside."
	fi
	for part in LICENSE NOTICE src/theme/fonts/OFL.txt; do
		if printf '%s\n' "$entries" | grep -xF -- "$assets$part" > /dev/null; then
			if unzip -p "$f" "$assets$part" 2> /dev/null | cmp -s - "$root/$part"; then
				echo "OK: $part is inside and equal to the file in the repo."
			else
				fail "$part in the $kind differs from the file in the repo."
			fi
		else
			fail "$part is missing from the $kind."
		fi
	done

	echo
	echo "== Files under data/ ($kind) =="
	repo_data="$(cd "$root" && find data -type f -name '*.json' | sort)"
	file_data="$(printf '%s\n' "$entries" | grep "^${assets}data/" | sed "s|^$assets||" | sort)"
	stray="$(printf '%s\n' "$file_data" | grep -v '^$' | grep -v '[.]json$' || true)"
	only_repo="$(comm -23 <(printf '%s\n' "$repo_data") <(printf '%s\n' "$file_data" | grep -v '^$') || true)"
	only_file="$(comm -13 <(printf '%s\n' "$repo_data") <(printf '%s\n' "$file_data" | grep -v '^$') || true)"
	[ -z "$stray" ] || { printf '%s\n' "$stray" | head -n 10 | sed 's/^/  /'; fail "the $kind holds files under data/ that are not .json."; }
	[ -z "$only_repo" ] || { printf '%s\n' "$only_repo" | head -n 10 | sed 's/^/  /'; fail "these data files are in the repo but not in the $kind."; }
	[ -z "$only_file" ] || { printf '%s\n' "$only_file" | head -n 10 | sed 's/^/  /'; fail "these data files are in the $kind but not in the repo."; }
	if [ -z "$stray" ] && [ -z "$only_repo" ] && [ -z "$only_file" ]; then
		echo "OK: $(printf '%s\n' "$repo_data" | grep -c .) data files, the same set in the repo and the $kind."
	fi

	echo
	echo "== Launcher icon layers ($kind) =="
	for part in icon_background icon_foreground icon_monochrome; do
		if printf '%s\n' "$entries" | grep -E "(^|/)res/mipmap-[^/]*/$part[.]webp\$" > /dev/null; then
			echo "OK: $part is inside."
		else
			fail "the launcher icon layer $part is missing from the $kind."
		fi
	done

	echo
	echo "== Personal paths inside the $kind =="
	ex="$work/files_$kind"
	mkdir -p "$ex"
	unzip -oq "$f" -d "$ex" 2> /dev/null
	if ! bash "$root/scripts/check_private.sh" "$ex"; then
		failed=1
	fi
	# A key folder, the build folders and the project folder must not be in any file either.
	local hits
	hits="$( { grep -rlaE -- 'AppData|Godot[\\/]keystores|[A-Za-z]:[\\/]+bart[\\/]|/[a-z]/bart/|release-password|[.]keystore' "$ex" 2> /dev/null || true; } | sed "s|^$ex/||")"
	if [ -n "$hits" ]; then
		printf '%s\n' "$hits" | head -n 10 | sed 's/^/  /'
		fail "these files in the $kind name a key, a key folder or a project folder."
	else
		echo "OK: no key folder or project folder name in any file."
	fi

	echo
	echo "== Java packages in the $kind's dex files (class count, package) =="
	mkdir -p "$work/dex_$kind"
	unzip -oq "$f" "$dex_glob" -d "$work/dex_$kind" 2> /dev/null
	if ! find "$work/dex_$kind" -name "classes*.dex" | grep . > /dev/null; then
		fail "no dex file could be extracted from the $kind, so its Java packages cannot be checked."
		return
	fi
	descriptors="$("$dexdump" -f $(find "$work/dex_$kind" -name 'classes*.dex') | tr -d '\r' | grep 'Class descriptor' | sed "s/.*'L\(.*\);'.*/\1/")"
	if [ -z "$descriptors" ]; then
		fail "dexdump read no classes from the $kind."
		return
	fi
	roots="$(printf '%s\n' "$descriptors" | awk -F/ '
		{ if ($1 == "org" || $1 == "com" || $1 == "net" || $1 == "io" || $1 == "android") { print $1 "/" $2 } else { print $1 } }' | sort | uniq -c | sort -rn)"
	printf '%s\n' "$roots"
	echo
	echo "== Bundled third party parts in the $kind, compared with NOTICE and README.md =="
	parts="$(printf '%s\n' "$roots" | awk '{ print $2 }'; printf '%s\n' "$libs" | sed 's|.*/||' | grep .)"
	printf '%-26s %-20s %-8s %s\n' "package or file" "credit word" "NOTICE" "README.md"
	while IFS= read -r part; do
		[ -n "$part" ] || continue
		word="$(credit_word "$part")"
		in_notice="no"
		in_readme="no"
		if [ -n "$word" ]; then
			grep -qi -- "$word" "$root/NOTICE" 2> /dev/null && in_notice="yes"
			grep -qi -- "$word" "$root/README.md" 2> /dev/null && in_readme="yes"
		fi
		printf '%-26s %-20s %-8s %s\n' "$part" "${word:-UNKNOWN}" "$in_notice" "$in_readme"
		if [ "$in_notice" != "yes" ] || [ "$in_readme" != "yes" ]; then
			uncredited=1
		fi
	done <<< "$parts"

	echo
	echo "== Size of the $kind (kilobytes: stored in the file, and unpacked) =="
	unzip -v "$f" | awk '
		NF >= 8 && $1 ~ /^[0-9]+$/ && $2 ~ /^(Defl|Stored)/ {
			name = $NF; raw = $1; packed = $3
			if (name ~ /(^|\/)lib\//) part = "native library " name
			else if (name ~ /[.]dex$/) part = "Java code (dex)"
			else if (name ~ /assets\/.*[.]gdc$/) part = "game scripts (compiled)"
			else if (name ~ /assets\/shaders\//) part = "shaders"
			else if (name ~ /assets\/data\//) part = "data JSON"
			else if (name ~ /assets\//) part = "other game files"
			else if (name ~ /META-INF\//) part = "signature"
			else part = "manifest, resources, other"
			r[part] += raw; p[part] += packed; total_r += raw; total_p += packed
		}
		END {
			for (k in r) printf "%10.0f %10.0f  %s\n", p[k] / 1024, r[k] / 1024, k | "sort -rn"
			close("sort -rn")
			printf "%10.0f %10.0f  TOTAL\n", total_p / 1024, total_r / 1024
		}'
	sz="$(wc -c < "$f")"
	echo "The $kind file is $(( sz / 1048576 )) MB ($sz bytes)."
	if [ "$sz" -gt $(( 150 * 1048576 )) ]; then
		echo "Note: over 150 MB. Look at the size table above."
	fi
}

# The APK ---------------------------------------------------------------------

echo
echo "================ The signed APK: $apk ================"
check_common apk "$apk"

echo
echo "== The APK's manifest =="
check_manifest "release APK" "$apk"

echo
echo "== The APK's signature =="
certs="$("$apksigner" verify --verbose --print-certs "$apk" < /dev/null 2>&1 | tr -d '\r')" || fail "the APK signature does not verify: $(printf '%s\n' "$certs" | head -n 3)"
printf '%s\n' "$certs" | grep -E '^Verified using|^Number of signers' | sed 's/^/  /'
if printf '%s\n' "$certs" | grep -qE 'Verified using v[234][^:]*: true'; then
	echo "OK: the APK has a v2 or newer signature (Android 11 and newer need one)."
else
	fail "the APK has no v2 or v3 signature."
fi
apk_dn="$(printf '%s\n' "$certs" | sed -n 's/^Signer #1 certificate DN: //p' | head -n 1)"
apk_sha="$(printf '%s\n' "$certs" | sed -n 's/^Signer #1 certificate SHA-256 digest: //p' | head -n 1 | colon_upper)"
echo "Signer: $apk_dn"
echo "Certificate SHA-256: $apk_sha"
if [ -n "$pin" ] && [ "$apk_sha" = "$pin" ]; then
	echo "OK: the APK is signed with the recorded release key."
else
	fail "the APK is not signed with the recorded release key (recorded '${pin:-none}')."
fi
case "$apk_dn" in
	*"Android Debug"*) fail "the APK is signed with the debug key." ;;
esac
[ "$(printf '%s\n' "$certs" | grep -c '^Signer #[0-9]* certificate DN')" = "1" ] || fail "the APK does not have exactly one signer."
check_valid_until "APK" "$apk"

# The AAB ---------------------------------------------------------------------

echo
echo "================ The AAB: $aab ================"
check_common aab "$aab"

echo
echo "== The AAB's manifest =="
mkdir -p "$work/aabm"
unzip -p "$aab" base/manifest/AndroidManifest.xml > "$work/aabm/AndroidManifest.xml"
unzip -p "$aab" base/resources.pb > "$work/aabm/resources.pb"
work_native="$(cygpath -w "$work" 2> /dev/null || echo "$work")"
if ( cd "$work/aabm" && jar --create --no-manifest --file "$work_native/aab_manifest.zip" AndroidManifest.xml resources.pb ); then
	check_manifest "AAB" "$work/aab_manifest.zip"
else
	fail "could not make the small zip that holds the AAB's manifest."
fi

echo
echo "== The AAB's signature =="
jar_out="$(jarsigner -verify "$aab" 2>&1 | tr -d '\r')"
case "$jar_out" in
	*"jar verified."*) echo "OK: the AAB signature verifies." ;;
	*) fail "the AAB signature does not verify: $(printf '%s\n' "$jar_out" | head -n 3)" ;;
esac
aab_cert="$(keytool -printcert -jarfile "$aab" 2> /dev/null | tr -d '\r')"
aab_sha="$(printf '%s\n' "$aab_cert" | sed -n 's/^[[:space:]]*SHA256: //p' | head -n 1 | colon_upper)"
aab_owner="$(printf '%s\n' "$aab_cert" | sed -n 's/^Owner: //p' | head -n 1)"
echo "Signer: $aab_owner"
echo "Certificate SHA-256: $aab_sha"
if [ -n "$pin" ] && [ "$aab_sha" = "$pin" ]; then
	echo "OK: the AAB is signed with the recorded release key."
else
	fail "the AAB is not signed with the recorded release key (recorded '${pin:-none}')."
fi
case "$aab_owner" in
	*"Android Debug"*) fail "the AAB is signed with the debug key." ;;
esac
check_valid_until "AAB" "$aab"

echo
if [ "$failed" -ne 0 ]; then
	echo "RESULT: FAILED. Read the FAIL lines above."
	exit 1
fi
if [ "$uncredited" -ne 0 ]; then
	echo "RESULT: a bundled part is not credited in NOTICE and README.md (see the tables). Tell the lead."
	exit 2
fi
echo "RESULT: OK. APK and AAB: package, version, not debuggable, no permissions, recorded release key, arm64-v8a only, 16 KB aligned, no left-out folder, every bundled part credited."
