#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Shared by release.sh, check_release.sh, rename.sh and set_version.sh. Source it, do not run it.
# It holds the one way to read the app's name, package and version, and the output filter
# that hides the password and the account's folders. Nothing here is typed with the game's
# name: the name comes from project.godot and export_presets.cfg.

# preset_value FILE PRESET_NAME KEY: prints a value from the options of the preset with that name.
preset_value() {
	tr -d '\r' < "$1" | awk -v want="$2" -v key="$3" '
		/^\[preset\.[0-9]+\]$/ { sec = $0; sub(/^\[preset\./, "", sec); sub(/\]$/, "", sec); on = 0; next }
		/^name="/ { v = $0; sub(/^name="/, "", v); sub(/"$/, "", v); if (v == want) idx = sec; next }
		/^\[preset\.[0-9]+\.options\]$/ { o = $0; sub(/^\[preset\./, "", o); sub(/\.options\]$/, "", o); on = (idx != "" && o == idx); next }
		/^\[/ { on = 0; next }
		on && index($0, key "=") == 1 { v = substr($0, length(key) + 2); gsub(/^"|"$/, "", v); print v; exit }'
}

# The three Android presets and the name of each.
PRESET_DEBUG="Android"
PRESET_APK="Android release APK"
PRESET_AAB="Android release AAB"

# project_value FILE KEY: a quoted value from project.godot, for example config/name.
project_value() {
	tr -d '\r' < "$1" | sed -n "s|^$2=\"\\(.*\\)\"\$|\\1|p" | head -n 1
}

# app_slug PRESETS: the lower case name that file names are built from. It is the last part of
# the package name, so it follows a rename of the package and is never typed by hand.
app_slug() {
	local pkg
	pkg="$(preset_value "$1" "$PRESET_AAB" package/unique_name)"
	printf '%s' "${pkg##*.}"
}

# release_base PRESETS: the file name without its ending, for example name-1.0-1.
release_base() {
	printf '%s-%s-%s' "$(app_slug "$1")" "$(preset_value "$1" "$PRESET_AAB" version/name)" "$(preset_value "$1" "$PRESET_AAB" version/code)"
}

# colon_upper: reads a SHA-256 in any common spelling, prints it in upper case with colons.
colon_upper() {
	tr 'a-f' 'A-F' | tr -d ': \r' | sed 's/../&:/g; s/:$//'
}

# pinned_cert ROOT: the SHA-256 the release key must have. RELEASE_CERT_SHA256 in the environment
# wins (only for a test with a throwaway key). Otherwise it is the first line of
# scripts/release_cert.sha256 that is not a comment. Prints nothing when none is recorded.
pinned_cert() {
	local v="${RELEASE_CERT_SHA256:-}"
	if [ -z "$v" ] && [ -f "$1/scripts/release_cert.sha256" ]; then
		v="$(tr -d '\r' < "$1/scripts/release_cert.sha256" | grep -v '^[[:space:]]*#' | grep -v '^[[:space:]]*$' | head -n 1 || true)"
	fi
	[ -n "$v" ] && printf '%s' "$v" | colon_upper
}

# credit_word PART: the word NOTICE and README.md must hold for a bundled part, or nothing.
# PART is a package root of the Java classes or a native library file name.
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

# The output filter ---------------------------------------------------------------------------
# Godot and Gradle print paths with the account's name in them. mask_setup builds the list of
# paths to hide, mask reads lines and swaps them. The password and the paths reach awk through the
# environment, never through its arguments. mask_setup SECRET_PATH... : each argument is a path to
# hide as a placeholder named by the next argument (path, placeholder, path, placeholder...).
# The password itself comes from GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD.
mask_setup() {
	local rules="" p ph w m d s
	while [ "$#" -ge 2 ]; do
		p="$1"; ph="$2"; shift 2
		[ -n "$p" ] || continue
		w="$(cygpath -w "$p" 2> /dev/null || echo "$p")"
		m="$(cygpath -m "$p" 2> /dev/null || echo "$p")"
		d="$(printf '%s' "$w" | awk '{ gsub(/\\/, "\\\\"); print }')"
		s="$(cygpath -d "$p" 2> /dev/null || true)"
		rules="$rules$w"$'\t'"$ph"$'\n'"$m"$'\t'"$ph"$'\n'"$d"$'\t'"$ph"$'\n'"$p"$'\t'"$ph"$'\n'
		[ -z "$s" ] || rules="$rules$s"$'\t'"$ph"$'\n'
	done
	export MASK_RULES="$rules"
}

mask() {
	awk 'BEGIN {
		pw = ENVIRON["GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"]
		n = split(ENVIRON["MASK_RULES"], rules, "\n")
	}
	{
		line = $0
		if (pw != "") line = swap(line, pw, "[password]")
		for (r = 1; r <= n; r++) {
			if (rules[r] == "") continue
			split(rules[r], pair, "\t")
			if (pair[1] != "") line = swap(line, pair[1], pair[2])
		}
		print line
	}
	function swap(s, from, to,    out, i) {
		out = ""
		while ((i = index(s, from)) > 0) {
			out = out substr(s, 1, i - 1) to
			s = substr(s, i + length(from))
		}
		return out s
	}'
}
