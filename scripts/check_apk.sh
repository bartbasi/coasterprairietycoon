#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Checks a built APK. Run from any folder, in Git Bash:
#   scripts/check_apk.sh [path-to-apk]              (default: build/coasterprairietycoon-debug.apk)
#   scripts/check_apk.sh --release [path-to-apk]    (default: build/coasterprairietycoon-release.apk)
#
# It prints everything the APK bundles, the permissions, the exported components, the
# manifest values (package, version, backup, debuggable, orientation, target SDK), the
# native libraries and the Java packages. It fails (exit 1) when:
#   1. the manifest requests any permission at all (INTERNET included);
#   2. native code for any architecture but arm64-v8a is inside;
#   3. a file from tools/, tests/, docs/, prototypes/ or scripts/ is inside (src/tools/
#      is game code and is fine);
#   4. LICENSE, NOTICE or the font license is missing, or a data/*.json file is missing;
#   5. allowBackup is not false, or the package, version code or version name do not match
#      export_presets.cfg;
#   6. an exported service or provider exists, or an exported receiver has no permission
#      guarding it, or the main activity is not landscape;
#   7. the activity is not resizable (a foldable needs resizeableActivity), or the target SDK
#      is below 35 (the Google Play rule), or a path under a Users folder is inside
#      any file of the APK;
#   8. with --release: the manifest is debuggable, or the APK is signed with the Android
#      debug certificate. In the default debug mode a debuggable, debug-signed APK is
#      expected, and the script only says so.
# Exit 2 means every check passed but a bundled part is not credited in NOTICE.
#
# Needs aapt2 and dexdump from the Android SDK build-tools (C:\Android\Sdk, or set
# ANDROID_SDK), and unzip.

set -uo pipefail
# No grep -q behind a pipe here: it stops at the first hit, the writer before it then
# dies on a long list, and pipefail turns the hit into a miss (2026-12-30).

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
release=0
apk_arg=""
for arg in "$@"; do
	case "$arg" in
		--release) release=1 ;;
		-*) echo "Unknown option: $arg"; exit 1 ;;
		*) apk_arg="$arg" ;;
	esac
done
if [ "$release" -eq 1 ]; then
	apk="${apk_arg:-$root/build/coasterprairietycoon-release.apk}"
else
	apk="${apk_arg:-$root/build/coasterprairietycoon-debug.apk}"
fi
sdk="${ANDROID_SDK:-C:/Android/Sdk}"
failed=0
uncredited=0

if [ ! -f "$apk" ]; then
	echo "There is no APK at $apk. Build it first (scripts/build.sh android)."
	exit 1
fi
apk="$(cd "$(dirname "$apk")" && pwd)/$(basename "$apk")"
tools_dir="$(ls -d "$sdk"/build-tools/*/ 2> /dev/null | sort -V | tail -n 1)"
tools_dir="${tools_dir%/}"
aapt2="$tools_dir/aapt2.exe"
dexdump="$tools_dir/dexdump.exe"
[ -f "$aapt2" ] || aapt2="$tools_dir/aapt2"
[ -f "$dexdump" ] || dexdump="$tools_dir/dexdump"
if [ -z "$tools_dir" ] || [ ! -f "$aapt2" ] || [ ! -f "$dexdump" ]; then
	echo "aapt2 and dexdump were not found in $sdk/build-tools. Install Android SDK Build-Tools, or set ANDROID_SDK."
	exit 1
fi
if ! command -v unzip > /dev/null 2>&1; then
	echo "unzip was not found. Run this in Git Bash."
	exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

echo "APK: $apk ($(( $(wc -c < "$apk") / 1024 )) KB)"
echo
echo "== Everything the APK bundles (unzip -l) =="
unzip -l "$apk"
entries="$(unzip -Z1 "$apk")"

echo
echo "== Native libraries =="
libs="$(printf '%s\n' "$entries" | grep '^lib/' || true)"
printf '%s\n' "$libs"
if printf '%s\n' "$libs" | grep -v '^lib/arm64-v8a/' | grep . > /dev/null; then
	echo "FAIL: native code for another architecture is inside. Only arm64-v8a is allowed."
	failed=1
fi

echo
echo "== Folders that must not be inside the pack =="
leaked="$(printf '%s\n' "$entries" | grep -E '^assets/(tools|tests|docs|prototypes|scripts)/' || true)"
if [ -n "$leaked" ]; then
	printf '%s\n' "$leaked"
	echo "FAIL: left-out folders are inside the APK."
	failed=1
else
	echo "None of tools/, tests/, docs/, prototypes/, scripts/ is inside."
fi
for f in assets/LICENSE assets/NOTICE assets/src/theme/fonts/OFL.txt; do
	if grep -qxF "$f" <<< "$entries"; then
		echo "$f is inside."
	else
		echo "FAIL: $f is missing from the APK."
		failed=1
	fi
done

echo
echo "== Files under data/ =="
data_files="$(cd "$root" 2> /dev/null && find data -type f -name '*.json' 2> /dev/null | sort || true)"
if [ -z "$data_files" ]; then
	echo "Note: data/ has no JSON files yet, so there is nothing to check."
else
	data_count=0
	data_missing=0
	while IFS= read -r f; do
		[ -n "$f" ] || continue
		data_count=$((data_count + 1))
		if ! grep -qxF "assets/$f" <<< "$entries"; then
			echo "FAIL: assets/$f is missing from the APK."
			data_missing=1
			failed=1
		fi
	done <<< "$data_files"
	echo "$data_count JSON file(s) under data/ checked."
	[ "$data_missing" -eq 0 ] && echo "Every data/*.json file is inside."
fi

echo
echo "== Permissions in the manifest =="
manifest="$("$aapt2" dump xmltree --file AndroidManifest.xml "$apk" 2> /dev/null | tr -d '\r')"
perm_out="$("$aapt2" dump permissions "$apk" 2> /dev/null | tr -d '\r')"
perm_rc=$?
perm_lines="$(printf '%s\n' "$perm_out" | grep -v '^package:' | grep -v '^warn:' | grep -v '^$' || true)"
manifest_perms="$(printf '%s\n' "$manifest" | grep -E 'E: (uses-permission|uses-permission-sdk-23|permission)' || true)"
if [ -z "$manifest" ] || [ "$perm_rc" -ne 0 ]; then
	echo "FAIL: aapt2 could not read the manifest."
	failed=1
elif [ -n "$perm_lines" ] || [ -n "$manifest_perms" ]; then
	printf '%s\n' "$perm_lines"
	printf '%s\n' "$manifest_perms"
	echo "FAIL: the APK requests permissions. Coaster Prairie Tycoon must request none."
	failed=1
else
	echo "None. The APK requests no permissions."
fi

echo
echo "== Exported components =="
# Lists every activity, alias, service, receiver and provider with exported=true and the
# permission that guards it, read from the aapt2 text tree.
exported="$(printf '%s\n' "$manifest" | awk '
	function flush() {
		if (kind != "" && isexp == "true") { print kind " " name " (permission: " (perm == "" ? "none" : perm) ")" }
		kind = ""; name = ""; isexp = ""; perm = ""
	}
	/^ *E: / {
		flush()
		if ($2 ~ /^(activity|activity-alias|service|receiver|provider)$/) { kind = $2 }
		next
	}
	/^ *A: / && kind != "" {
		line = $0
		val = line; sub(/^[^=]*=/, "", val); sub(/ \(Raw:.*$/, "", val); gsub(/"/, "", val)
		if (line ~ /android:name\(/) name = val
		if (line ~ /android:exported\(/) isexp = val
		if (line ~ /android:permission\(/) perm = val
	}
	END { flush() }')"
printf '%s\n' "$exported"
if printf '%s\n' "$exported" | grep -E '^(service|provider) ' | grep . > /dev/null; then
	echo "FAIL: an exported service or provider is in the manifest."
	failed=1
fi
if printf '%s\n' "$exported" | grep -E '^receiver .*permission: none' | grep . > /dev/null; then
	echo "FAIL: an exported receiver has no permission guarding it."
	failed=1
fi
if printf '%s\n' "$exported" | grep -E '^receiver ' | grep . > /dev/null; then
	echo "Note: an exported receiver guarded by a system permission is the AndroidX profile installer (a Godot library part). Only the system can send to it."
fi

echo
echo "== Manifest values =="
manifest_value() { # attribute name: prints the value of the first manifest attribute
	printf '%s\n' "$manifest" | grep -m1 -E "android:$1\(" | sed 's/.*)=//; s/ (Raw:.*//; s/"//g'
}
printf '%s\n' "$manifest" | grep -E 'android:(icon|appCategory|isGame|allowBackup|debuggable|targetSdkVersion|minSdkVersion|screenOrientation|resizeableActivity|configChanges|usesCleartextTraffic)\(' | sed 's/^ *//; s|http://schemas.android.com/apk/res/android:||'
backup="$(manifest_value allowBackup)"
if [ "$backup" = "false" ]; then
	echo "OK: allowBackup is false (saves are never copied to a cloud account)."
else
	echo "FAIL: allowBackup is '$backup', expected false."
	failed=1
fi
debuggable="$(manifest_value debuggable)"
case "$debuggable" in
	""|false|"(type 0x12)0x0") echo "OK: not debuggable." ;;
	*)
		if [ "$release" -eq 1 ]; then
			echo "FAIL: the manifest has android:debuggable=$debuggable. A release APK must not be debuggable."
			failed=1
		else
			echo "Note: this debug APK is debuggable ($debuggable), as expected. Do not publish it."
		fi
		;;
esac
if [ -n "$(manifest_value usesCleartextTraffic)" ]; then
	echo "FAIL: usesCleartextTraffic is set in the manifest."
	failed=1
fi
min_sdk="$(manifest_value minSdkVersion)"
target_sdk="$(manifest_value targetSdkVersion)"
echo "SDK: minimum $min_sdk, target $target_sdk."
case "$target_sdk" in
	''|*[!0-9]*) echo "FAIL: the target SDK could not be read."; failed=1 ;;
	*) if [ "$target_sdk" -lt 35 ]; then echo "FAIL: the target SDK is $target_sdk. Google Play needs 35 or higher."; failed=1; fi ;;
esac
case "$min_sdk" in
	''|*[!0-9]*) echo "FAIL: the minimum SDK could not be read."; failed=1 ;;
esac
resizable="$(manifest_value resizeableActivity)"
if [ "$resizable" = "true" ]; then
	echo "OK: the activity is resizable (a foldable can change size)."
else
	echo "FAIL: resizeableActivity is '$resizable', expected true."
	failed=1
fi
orient="$(manifest_value screenOrientation)"
case "$orient" in
	0|6|8|11) echo "OK: screenOrientation is $orient (landscape)." ;;
	*) echo "FAIL: screenOrientation is '$orient', expected a landscape value (0, 6, 8 or 11)."; failed=1 ;;
esac

echo
echo "== Package and version =="
want_package="$(sed -n 's/^package\/unique_name="\(.*\)"$/\1/p' "$root/export_presets.cfg" | head -n 1 | tr -d '\r')"
want_code="$(sed -n 's/^version\/code=//p' "$root/export_presets.cfg" | head -n 1 | tr -d '\r')"
want_name="$(sed -n 's/^version\/name="\(.*\)"$/\1/p' "$root/export_presets.cfg" | head -n 1 | tr -d '\r')"
badge="$("$aapt2" dump badging "$apk" 2> /dev/null | tr -d '\r' | grep -m1 '^package:' || true)"
got_package="$(printf '%s\n' "$badge" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")"
got_code="$(printf '%s\n' "$badge" | sed -n "s/.*versionCode='\([^']*\)'.*/\1/p")"
got_name="$(printf '%s\n' "$badge" | sed -n "s/.*versionName='\([^']*\)'.*/\1/p")"
echo "package $got_package, version code $got_code, version name $got_name"
if [ -n "$want_package" ] && [ "$got_package" = "$want_package" ] && [ "$got_code" = "$want_code" ] && [ "$got_name" = "$want_name" ]; then
	echo "OK: matches export_presets.cfg."
else
	echo "FAIL: expected $want_package, code '$want_code', name '$want_name' (from export_presets.cfg)."
	failed=1
fi

echo
echo "== Signing certificate =="
if [ "$release" -ne 1 ]; then
	echo "Note: not checked in debug mode. Debug builds are signed with the Android debug certificate on purpose. --release fails on it."
else
	apksigner="$tools_dir/apksigner.bat"
	[ -f "$apksigner" ] || apksigner="$tools_dir/apksigner"
	if [ ! -f "$apksigner" ]; then
		echo "FAIL: apksigner was not found in the build-tools, so the signing certificate cannot be checked."
		failed=1
	else
		certs="$("$apksigner" verify --print-certs "$apk" < /dev/null 2>&1 | tr -d '\r')"
		if printf '%s\n' "$certs" | grep -qi 'CN=Android Debug'; then
			echo "FAIL: the APK is signed with the Android debug certificate. A release APK needs the release key."
			failed=1
		elif printf '%s\n' "$certs" | grep -q 'certificate DN'; then
			echo "OK: the APK is not signed with the Android debug certificate."
		else
			echo "FAIL: no signing certificate could be read from the APK."
			failed=1
		fi
	fi
fi

echo
echo "== Size by part (kilobytes: stored in the APK, and unpacked) =="
unzip -v "$apk" | awk '
	NF >= 8 && $1 ~ /^[0-9]+$/ && $2 ~ /^(Defl|Stored)/ {
		name = $NF; raw = $1; packed = $3
		if (name ~ /^lib\//) part = "native library " name
		else if (name ~ /^classes[0-9]*\.dex$/) part = "Java code (dex)"
		else if (name ~ /^assets\/.*\.gdc$/) part = "game scripts (compiled)"
		else if (name ~ /^assets\/shaders\//) part = "shaders"
		else if (name ~ /^assets\/data\//) part = "data JSON"
		else if (name ~ /^assets\/\.godot\/imported\//) part = "imported fonts and icons"
		else if (name ~ /^assets\//) part = "other game files"
		else if (name ~ /^META-INF\//) part = "signature"
		else part = "manifest, resources, other"
		r[part] += raw; p[part] += packed; total_r += raw; total_p += packed
	}
	END {
		for (k in r) printf "%10.0f %10.0f  %s\n", p[k] / 1024, r[k] / 1024, k | "sort -rn"
		close("sort -rn")
		printf "%10.0f %10.0f  TOTAL\n", total_p / 1024, total_r / 1024
	}'

echo
echo "== Personal paths inside the APK =="
all="$work/all"
mkdir -p "$all"
unzip -oq "$apk" -d "$all"
if ! "$root/scripts/check_private.sh" "$all"; then
	failed=1
fi

echo
echo "== Java packages defined in classes*.dex (class count, package) =="
mkdir -p "$work/dex"
if ! unzip -oq "$apk" 'classes*.dex' -d "$work/dex" || ! ls "$work"/dex/classes*.dex > /dev/null 2>&1; then
	echo "FAIL: no classes*.dex could be extracted from the APK."
	exit 1
fi
descriptors="$("$dexdump" -f "$work"/dex/classes*.dex | tr -d '\r' | grep 'Class descriptor' | sed "s/.*'L\(.*\);'.*/\1/")"
if [ -z "$descriptors" ]; then
	echo "FAIL: dexdump read no classes from the APK."
	exit 1
fi
roots="$(printf '%s\n' "$descriptors" | awk -F/ '
	{ if ($1 == "org" || $1 == "com" || $1 == "net" || $1 == "io" || $1 == "android") { print $1 "/" $2 } else { print $1 } }' | sort | uniq -c | sort -rn)"
printf '%s\n' "$roots"

echo
echo "== Bundled third party parts, compared with NOTICE and README.md =="
credit_word() {
	case "$1" in
		org/godotengine|com/godot|libgodot_android.so) echo "Godot Engine" ;;
		androidx|android/support) echo "AndroidX" ;;
		kotlin) echo "Kotlin" ;;
		kotlinx) echo "kotlinx.coroutines" ;;
		org/jetbrains|org/intellij) echo "JetBrains" ;;
		org/jspecify) echo "JSpecify" ;;
		com/google) echo "Guava" ;;
		libc++_shared.so) echo "libc++" ;;
		*) echo "" ;;
	esac
}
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
if [ "$failed" -ne 0 ]; then
	echo "RESULT: FAILED. Read the FAIL lines above."
	exit 1
fi
if [ "$uncredited" -ne 0 ]; then
	echo "RESULT: a bundled part is not credited in NOTICE and README.md (see the table). Tell the lead."
	exit 2
fi
echo "RESULT: OK. No permissions, arm64-v8a only, no tools/tests/docs/prototypes/scripts files, backup off, every bundled part is credited."
