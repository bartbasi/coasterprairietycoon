#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Carries the saved parks, designs and settings from the debug app of the old package name to the
# debug app of the new one, on the phone, through run-as (which only works for a debuggable build).
#   scripts/carry_saves.sh <old package> <new package>            dry run: lists what would be copied
#   scripts/carry_saves.sh <old package> <new package> --go       copies
#   scripts/carry_saves.sh <old package> <new package> --go --overwrite
# After a rename the package changes, and Android keeps the old app's files apart from the new
# app's, so the new app starts with no saves. This copies the whole "files" folder (the game's
# user:// folder: parks, settings, campaign progress, designs, scenarios, the sound cache).
#
# What it does, in order:
#   1. needs exactly one ready phone, both packages installed, both debuggable (run-as works);
#   2. refuses when the new app already holds saves, unless --overwrite (then the same file names
#      are replaced, nothing else is touched);
#   3. stops both apps (am force-stop: this closes them, it deletes nothing);
#   4. tar out of the old app to a file on this PC, push it to /data/local/tmp, tar in to the new app;
#   5. lists every file with its md5 on both sides and compares the two lists.
# It never deletes, moves or changes anything in the old app. The only thing it removes is its own
# temporary tar in /data/local/tmp. It does not start the adb server, and never uninstalls.
# The phone's serial number is not written anywhere. Run in Git Bash with the phone plugged in and
# unlocked. Set ADB for another adb, or ANDROID_SERIAL when more than one device is connected.
# ADB_SHELL_ROOT is for the self test only (a fake adb in a temp folder).

set -uo pipefail
# Git Bash would turn "/data/local/tmp/..." into a Windows path before adb sees it.
export MSYS_NO_PATHCONV=1

adb="${ADB:-C:/Android/Sdk/platform-tools/adb.exe}"
old=""
new=""
go=0
overwrite=0

fail() {
	echo "STOP: $1"
	exit 1
}

for arg in "$@"; do
	case "$arg" in
		--go) go=1 ;;
		--overwrite) overwrite=1 ;;
		-*) fail "unknown option '$arg'." ;;
		*) if [ -z "$old" ]; then old="$arg"; elif [ -z "$new" ]; then new="$arg"; else fail "too many arguments."; fi ;;
	esac
done
[ -n "$old" ] && [ -n "$new" ] || fail "usage: scripts/carry_saves.sh <old package> <new package> [--go] [--overwrite]"
valid() { printf '%s' "$1" | grep -qE '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$'; }
valid "$old" && valid "$new" || fail "a package name looks like io.github.name.app (lower case letters, digits, dots)."
[ "$old" != "$new" ] || fail "the two packages are the same."
[ -f "$adb" ] || command -v "$adb" > /dev/null 2>&1 || fail "adb was not found at $adb. Set ADB to the full path of adb.exe."

if [ -z "${ADB_FAKE:-}" ]; then
	# The server must already run: one started here would end with this script and the phone would
	# ask for USB debugging approval again.
	(exec 3<> /dev/tcp/127.0.0.1/5037) 2> /dev/null || fail "the adb server is not running. Start it once in its own window: $adb start-server"
fi

listing="$("$adb" devices | tr -d '\r' | tail -n +2 | awk 'NF >= 2 { print $1, $2 }')"
if [ -n "${ANDROID_SERIAL:-}" ]; then
	listing="$(printf '%s\n' "$listing" | awk -v s="$ANDROID_SERIAL" '$1 == s')"
fi
ready="$(printf '%s\n' "$listing" | awk '$2 == "device" { print $1 }')"
[ -n "$ready" ] || fail "no ready phone. Plug it in, unlock it, allow USB debugging."
[ "$(printf '%s\n' "$ready" | wc -l)" -eq 1 ] || fail "more than one device is ready. Unplug the others or set ANDROID_SERIAL."

A() { "$adb" "$@"; }
# Everything inside a run-as shell: the app's own folder is the current folder.
RA() { # package, command text
	A shell "run-as $1 sh -c '$2'" | tr -d '\r'
}

for p in "$old" "$new"; do
	A shell pm list packages "$p" | tr -d '\r' | grep -qx "package:$p" || fail "$p is not installed on the phone."
	RA "$p" 'cd files && pwd' > /dev/null 2>&1 || fail "run-as does not work for $p. It must be a debug build (debuggable), and it must have been started once."
done

# What the old app holds, as "md5  path", sorted. Both sides use the same command.
LISTCMD='cd files && find . -type f | sort | while read -r f; do md5sum "$f"; done'
LIST() { RA "$1" "$LISTCMD" | awk '{ p = $2; sub(/^\*/, "", p); print $1 "  " p }' | sort -k2; }
old_list="$(LIST "$old")"
new_list="$(LIST "$new")"
old_n="$(printf '%s\n' "$old_list" | grep -c .)"
new_n="$(printf '%s\n' "$new_list" | grep -c .)"
echo "Old app $old: $old_n file(s) in its files folder."
printf '%s\n' "$old_list" | awk '{ print "  " $2 }' | sed 's|^  \./|  |' | head -n 40
[ "$old_n" -le 40 ] || echo "  ... and $(( old_n - 40 )) more."
echo "New app $new: $new_n file(s) in its files folder."
[ "$old_n" -gt 0 ] || fail "the old app has no files to carry."

# The new app's own files that the copy would replace. The sound cache and the engine's own files
# are made again by the game, so only parks, settings and the like count as saves.
clash="$(comm -12 <(printf '%s\n' "$old_list" | awk '{ print $2 }' | sort) <(printf '%s\n' "$new_list" | awk '{ print $2 }' | sort) | grep -v '^\./cache/' || true)"
if [ -n "$clash" ] && [ "$overwrite" -ne 1 ]; then
	printf '%s\n' "$clash" | sed 's/^/  /' | head -n 20
	fail "the new app already has files with these names. Nothing was copied. Add --overwrite to replace them."
fi
[ -z "$clash" ] || echo "Note: --overwrite replaces $(printf '%s\n' "$clash" | grep -c .) file(s) of the new app."

if [ "$go" -ne 1 ]; then
	echo "Dry run. Nothing was changed. Add --go to copy."
	exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
work_native="$(cygpath -m "$work" 2> /dev/null || echo "$work")"
tmp_remote="/data/local/tmp/carry_saves_$$.tar"

A shell am force-stop "$old" > /dev/null
A shell am force-stop "$new" > /dev/null

echo "Copying out of $old..."
A exec-out "run-as $old tar -cf - -C files ." > "$work/saves.tar" || fail "tar out of the old app failed. The old app was not changed."
[ -s "$work/saves.tar" ] || fail "the tar from the old app is empty. The old app was not changed."
echo "  $(( $(wc -c < "$work/saves.tar") / 1024 )) KB"

echo "Copying into $new..."
A push "$work_native/saves.tar" "$tmp_remote" > /dev/null || fail "adb push failed. Nothing was changed on the phone."
A shell chmod 644 "$tmp_remote"
if ! A shell "run-as $new tar -xf $tmp_remote -C files"; then
	A shell rm -f "$tmp_remote"
	fail "tar into the new app failed. The old app was not changed."
fi
A shell rm -f "$tmp_remote"

echo "Comparing the file lists (md5 and path)..."
after_old="$(LIST "$old")"
after_new="$(LIST "$new")"
missing="$(comm -23 <(printf '%s\n' "$old_list" | sort) <(printf '%s\n' "$after_new" | sort) || true)"
if [ -n "$missing" ]; then
	printf '%s\n' "$missing" | head -n 20 | sed 's/^/  /'
	fail "these files of the old app are missing or differ in the new app."
fi
if [ "$after_old" != "$old_list" ]; then
	fail "the old app's file list changed while copying (it was not changed by this script). Run it again."
fi
echo "OK: all $old_n file(s) of $old are in $new with the same md5. The old app is untouched."
