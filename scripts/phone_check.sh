#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Puts the debug build on the one connected phone over the old copy, starts it, and reads
# frame times, memory and warnings while someone plays. Run from any folder, in Git Bash:
#   scripts/phone_check.sh                       install, start, settle 25 s, measure 40 s
#   scripts/phone_check.sh --label fold_open_far measure what is on screen now (no install,
#                                                no restart): use it once per row of the plan
#                                                in docs/bench/phone-plan.md
#   scripts/phone_check.sh --self-check          no phone needed: check the APK key and the
#                                                parsers
# Options (all optional):
#   --label NAME     part of the output folder name and the report title (default "run")
#   --settle N       seconds to wait after the start, before measuring (default 25)
#   --measure N      seconds to measure (default 40)
#   --measure-only   do not install and do not restart, measure the running app
#   --cold           stop a running copy first (the app is sent to the background first, so it
#                    saves, then stopped by its package name) so the start is a cold start
#   --no-shot        skip the screenshot
#   --push-save BASE put a test park on the phone before the start: BASE.json and
#                    BASE.meta.json (a park saved by the bot or a tool, in the dev saves
#                    folder), copied into the app's own parks folder under the same name. It
#                    refuses to overwrite a save that is there. This puts a file on the phone,
#                    it copies nothing off it. The file names are not checked for the game's
#                    slot rules here: use a name such as busy_128 (letters, digits, _).
#
# What it does, in order:
#   1. Needs exactly one ready phone (ANDROID_SERIAL picks one when several are connected).
#   2. Compares the new APK with the installed copy: package, version code, and the signing
#      certificate (the installed APK is pulled and read, nothing else is pulled). An update
#      keeps the saved parks only when the key matches. A different key stops the run. It
#      never uninstalls anything.
#   3. Lists the app's save files (names and sizes only, through run-as, which works because
#      the debug build is debuggable), installs with "adb install -r", lists them again, and
#      says whether every file is still there with the same size.
#   4. Starts the app (am start -W gives the start time) and waits for its process.
#   5. After the settle time it samples SurfaceFlinger frame times and "dumpsys meminfo"
#      for the measure time, then reads this app's logcat (its own process id only, never
#      the whole device log) and takes a screenshot.
# Frame times come three ways, because Android 17 may give nothing for the first: SurfaceFlinger
# --latency of the SurfaceView layer, the compositor statistics (--timestats), and the line a
# debug build of the game prints every 10 s ("coaster: frames mean ... ms", src/app/frame_log.gd),
# which is the most reliable. The adb server must be running already: start it yourself with
# "adb start-server" in its own window. The script never starts it, because a server started by a
# script ends with it and the phone then asks for USB debugging approval again.
# Output goes to build/phone/<date-time>-<label>/ (git ignores build/): report.txt,
# frames.txt, meminfo-*.txt, logcat.txt and screen.png. Nothing is copied from the phone
# except the app's own APK, the screenshot, and this app's log and memory figures. The phone's
# serial number and account names are not written to any file.
#
# Needs adb (C:\Android\Sdk\platform-tools, or set ADB), aapt2 and apksigner from the SDK
# build-tools, keytool from the JDK, and gawk.

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
adb="${ADB:-C:/Android/Sdk/platform-tools/adb.exe}"
sdk="${ANDROID_SDK:-C:/Android/Sdk}"
apk="${APK:-$root/build/coasterprairietycoon-debug.apk}"
keystore="${DEBUG_KEYSTORE:-${APPDATA:-}/Godot/keystores/debug.keystore}"
package="$(sed -n 's/^package\/unique_name="\(.*\)"$/\1/p' "$root/export_presets.cfg" | head -n 1 | tr -d '\r')"
label="run"
settle=25
measure=40
do_install=1
do_start=1
cold=0
shot=1
self_check=0
push_base=""

while [ "$#" -gt 0 ]; do
	case "$1" in
		--label) label="${2:-}"; shift ;;
		--settle) settle="${2:-}"; shift ;;
		--measure) measure="${2:-}"; shift ;;
		--measure-only) do_install=0; do_start=0 ;;
		--cold) cold=1 ;;
		--no-shot) shot=0 ;;
		--push-save) push_base="${2:-}"; shift ;;
		--self-check) self_check=1 ;;
		*) echo "Unknown option: $1"; exit 1 ;;
	esac
	shift
done
case "$label" in ''|*[!A-Za-z0-9_-]*) echo "The label may hold letters, digits, - and _ only."; exit 1 ;; esac
case "$settle$measure" in ''|*[!0-9]*) echo "--settle and --measure need whole numbers of seconds."; exit 1 ;; esac

tools_dir="$(ls -d "$sdk"/build-tools/*/ 2> /dev/null | sort -V | tail -n 1)"
tools_dir="${tools_dir%/}"
aapt2="$tools_dir/aapt2.exe"
apksigner="$tools_dir/apksigner.bat"
[ -f "$aapt2" ] || aapt2="$tools_dir/aapt2"
[ -f "$apksigner" ] || apksigner="$tools_dir/apksigner"

fail() { echo "STOP: $1"; exit 1; }
need() { [ -f "$1" ] || fail "$2 was not found at $1."; }
command -v awk > /dev/null && awk 'BEGIN { exit !(PROCINFO["version"] != "") }' 2> /dev/null || fail "gawk is needed (it comes with Git Bash)."
need "$aapt2" "aapt2"
need "$apksigner" "apksigner"
need "$apk" "The APK (build it first: scripts/build.sh android)"
[ -n "$package" ] || fail "no package name in export_presets.cfg."

# SHA-256 of the signing certificate of an APK.
apk_cert() {
	"$apksigner" verify --print-certs "$1" < /dev/null 2> /dev/null | tr -d '\r' | sed -n 's/^Signer #1 certificate SHA-256 digest: //p' | head -n 1
}
# SHA-256 of the debug keystore's certificate (the keystore password is the public Android debug
# one; the keystore holds one key).
keystore_cert() {
	keytool -list -v -keystore "$keystore" -storepass android 2> /dev/null | tr -d '\r' | sed -n 's/^[[:space:]]*SHA256:[[:space:]]*//p' | head -n 1 | tr -d ':' | tr 'A-F' 'a-f'
}

# Frame times from lines of "desiredPresent actualPresent frameReady" (nanoseconds), as
# "dumpsys SurfaceFlinger --latency" prints them. Reads stdin, prints one summary line.
frame_stats() {
	awk 'NF == 3 && $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ && $2 > 0 && $2 < 9000000000000000000 { printf "%s\n", $2 }' | sort -n -u | awk '
		NR > 1 { d[++n] = ($1 - prev) / 1000000 }
		{ prev = $1 }
		END {
			if (n < 10) { print "frames=" n " (too few to judge)"; exit }
			total = 0; hitch = 0; slow = 0; over = 0
			for (i = 1; i <= n; i++) {
				# A gap over 250 ms is a hitch (or a missed poll), not a frame time.
				if (d[i] > 250) { hitch++; continue }
				m++; v[m] = d[i]; total += d[i]
				if (d[i] > 33.4) slow++
				if (d[i] > 16.8) over++
			}
			asort(v)
			printf "frames=%d mean_ms=%.2f p50_ms=%.2f p95_ms=%.2f p99_ms=%.2f worst_ms=%.2f fps_mean=%.1f over_16.7ms=%d over_33.3ms=%d hitches_over_250ms=%d\n", m, total / m, v[int(m * 0.5) + 1], v[int(m * 0.95) + 1], v[int(m * 0.99) + 1], v[m], 1000 / (total / m), over, slow, hitch
		}'
}

# Total PSS in MB and the graphics figure in MB from "dumpsys meminfo <package>" text on stdin.
mem_summary() {
	awk '
		/TOTAL PSS:/ { for (i = 1; i <= NF; i++) if ($i == "PSS:") { tot = $(i + 1); break } }
		/^ *TOTAL +[0-9]/ && tot == "" { tot = $2 }
		/^ *Graphics:/ { gfx = $2 }
		/^ *Native Heap:/ { nat = $3 }
		/^ *Java Heap:/ { jav = $3 }
		END { printf "total_pss_mb=%.0f graphics_mb=%.0f native_heap_mb=%.0f java_heap_mb=%.0f\n", tot / 1024, gfx / 1024, nat / 1024, jav / 1024 }'
}

# The name of the layer the game draws into, from the text of "dumpsys SurfaceFlinger --list".
# Android 17 prints each layer as "RequestedLayerState{... name ...}", older versions print the
# bare name, so the name is cut out by its shape: SurfaceView[<package>/<activity>](BLAST)#<id>.
# The input sink and background layers of the same app have no frames and are skipped.
find_layer() {
	grep -F "$package" | grep -v 'Background for' | grep -oE 'SurfaceView\[[^]]*\](\(BLAST\))?(#[0-9]+)?' | grep BLAST | tail -n 1
}

# Cuts everything before the PNG signature off a file (the screencap tool can print a warning
# first) and says whether a PNG is left.
cut_png() {
	local f="$1" off
	off="$(LC_ALL=C grep -obUaP '\x89PNG' "$f" 2> /dev/null | head -n 1 | cut -d: -f1)"
	[ -n "$off" ] || return 1
	if [ "$off" -gt 0 ]; then
		tail -c +$((off + 1)) "$f" > "$f.cut" && mv "$f.cut" "$f"
	fi
	return 0
}

# The lines the debug build prints every 10 s ("coaster: frames mean ... ms"), summed up.
game_frames_summary() {
	grep -E ': coaster: frames ' | sed -E 's/.*coaster: frames //' | awk '
		{
			n++
			for (i = 1; i <= NF; i++) {
				if ($i == "mean") mean = $(i + 1)
				if ($i == "p95") p95 = $(i + 1)
				if ($i == "worst") worst = $(i + 1)
				if ($i == "draws") draws = $(i + 1)
				if ($i == "guests") guests = $(i + 1)
			}
			sm += mean; if (mean > mm) mm = mean
			if (p95 > mp) mp = p95
			if (worst > mw) mw = worst
			if (draws > md) md = draws
			if (guests > mg) mg = guests
		}
		END {
			if (n == 0) { print "no frame lines from the game"; exit }
			printf "windows=%d mean_of_means_ms=%.2f worst_mean_ms=%.2f worst_p95_ms=%.2f worst_frame_ms=%.1f max_draws=%d max_guests=%d\n", n, sm / n, mm, mp, mw, md, mg
		}'
}

if [ "$self_check" -eq 1 ]; then
	echo "== Self check, no phone needed =="
	bad=0
	echo "Package from export_presets.cfg: $package"
	got="$("$aapt2" dump badging "$apk" 2> /dev/null | tr -d '\r' | sed -n "s/^package: name='\([^']*\)'.*/\1/p")"
	[ "$got" = "$package" ] && echo "OK: the APK is $got." || { echo "FAIL: the APK is '$got'."; bad=1; }
	a="$(apk_cert "$apk")"
	k="$(keystore_cert)"
	echo "APK certificate SHA-256:      $a"
	echo "Debug keystore SHA-256:       $k"
	if [ -n "$a" ] && [ "$a" = "$k" ]; then echo "OK: the APK is signed with the debug keystore, so it updates any copy signed by it."; else echo "FAIL: the APK key and the debug keystore differ (or one could not be read)."; bad=1; fi
	if [ -f "$root/build/previous.apk" ]; then
		p="$(apk_cert "$root/build/previous.apk")"
		[ "$p" = "$a" ] && echo "OK: the same key as build/previous.apk." || { echo "FAIL: build/previous.apk has another key."; bad=1; }
	fi
	# A made-up latency dump: 60 fps with one 80 ms stall, plus the refresh line SurfaceFlinger puts first.
	fake="$(awk 'BEGIN { print 16666666; t = 1000000000000; for (i = 0; i < 200; i++) { t += (i == 100 ? 80000000 : 16666667); printf "%d %d %d\n", t, t, t - 2000000 } }')"
	echo "Frame stats on made-up data (expect about 60 fps, one frame near 80 ms):"
	echo "  $(printf '%s\n' "$fake" | frame_stats)"
	printf '%s\n' "$fake" | frame_stats | grep -q "over_33.3ms=1" || { echo "FAIL: frame_stats did not find the 80 ms frame."; bad=1; }
	echo "Memory parser on made-up data (expect total 500, graphics 100, native 200, java 20):"
	fakemem="$(printf '%s\n' ' App Summary' '           Java Heap:    20480                          30000' '         Native Heap:   204800                         300000' '            Graphics:   102400                         102400' '           TOTAL PSS:   512000            TOTAL RSS:   700000      TOTAL SWAP PSS:        0')"
	echo "  $(printf '%s\n' "$fakemem" | mem_summary)"
	echo "Layer finder on made-up Android 17 text (expect the SurfaceView layer, not the input sink):"
	fakelist="$(printf '%s\n' "RequestedLayerState{63893f0 ActivityRecordInputSink $package/com.godot.game.GodotApp#1 parentId=2}" "RequestedLayerState{1 Background for SurfaceView[$package/com.godot.game.GodotAppLauncher](BLAST)#7 parentId=3}" "RequestedLayerState{2 SurfaceView[$package/com.godot.game.GodotAppLauncher](BLAST)#9 parentId=3}")"
	got="$(printf '%s\n' "$fakelist" | find_layer)"
	echo "  $got"
	[ "$got" = "SurfaceView[$package/com.godot.game.GodotAppLauncher](BLAST)#9" ] || { echo "FAIL: find_layer picked the wrong layer."; bad=1; }
	echo "PNG cutter on a file with a warning before the signature:"
	tmpng="$(mktemp)"
	printf '[Warning] Multiple displays were found\n\x89PNG\r\n\x1a\nDATA' > "$tmpng"
	cut_png "$tmpng" && [ "$(head -c 4 "$tmpng" | tail -c 3)" = "PNG" ] && echo "  OK: the file starts with the PNG signature now." || { echo "FAIL: cut_png."; bad=1; }
	rm -f "$tmpng"
	echo "Game frame lines on made-up logcat text:"
	fakeg="$(printf '%s\n' '12-23 19:55:01.000 1 1 I godot   : coaster: frames mean 16.80 ms p95 20.10 ms worst 45.0 ms 59.5 fps draws 812 guests 1203 screen PARK' '12-23 19:55:11.000 1 1 I godot   : coaster: frames mean 18.00 ms p95 25.00 ms worst 90.0 ms 55.5 fps draws 900 guests 1250 screen PARK' '12-23 19:55:12.000 1 1 I artbasi.coaster: Late-enabling -Xcheck:jni')"
	echo "  $(printf '%s\n' "$fakeg" | game_frames_summary)"
	printf '%s\n' "$fakeg" | game_frames_summary | grep -q "windows=2 .*worst_frame_ms=90.0 max_draws=900 max_guests=1250" || { echo "FAIL: game_frames_summary."; bad=1; }
	[ "$bad" -eq 0 ] && echo "SELF CHECK OK." || echo "SELF CHECK FAILED."
	exit "$bad"
fi

[ -f "$adb" ] || fail "adb was not found at $adb. Set ADB to the full path of adb.exe."
command -v keytool > /dev/null || fail "keytool (JDK 17) was not found on PATH."

# The adb server must already be running. A server started by this script would be its child,
# end with it, and the phone would ask for USB debugging approval again on the next start.
if ! (exec 3<> /dev/tcp/127.0.0.1/5037) 2> /dev/null; then
	fail "the adb server is not running. Start it once in its own window: \"$adb\" start-server. Then run this again. This script does not start it."
fi

# Exactly one ready phone.
listing="$("$adb" devices | tr -d '\r')" || fail "adb could not list devices."
devices="$(printf '%s\n' "$listing" | tail -n +2 | awk 'NF >= 2 { print $1, $2 }')"
if [ -n "${ANDROID_SERIAL:-}" ]; then devices="$(printf '%s\n' "$devices" | awk -v s="$ANDROID_SERIAL" '$1 == s')"; fi
ready="$(printf '%s\n' "$devices" | awk '$2 == "device" { print $1 }')"
[ -n "$devices" ] || fail "no Android device is connected. Plug the phone in, unlock it, allow USB debugging."
[ -n "$ready" ] || fail "a device is connected but not ready (unauthorized or offline). Unlock it and tap Allow."
[ "$(printf '%s\n' "$ready" | wc -l)" -le 1 ] || fail "more than one device is ready. Unplug the others or set ANDROID_SERIAL."
dev="$ready"
A() { "$adb" -s "$dev" "$@" | tr -d '\r'; }
export ANDROID_SERIAL="$dev"

out="$root/build/phone/$(date +%Y%m%d-%H%M%S)-$label"
mkdir -p "$out"
report="$out/report.txt"
say() { echo "$*" | tee -a "$report"; }

model="$(A shell getprop ro.product.model)"
release="$(A shell getprop ro.build.version.release)"
sdkint="$(A shell getprop ro.build.version.sdk)"
say "Coaster Prairie Tycoon phone check: $label, $(date '+%Y-%m-%d %H:%M')"
say "Phone: $model, Android $release (API $sdkint)"
say "Build: $(wc -c < "$apk" | awk '{ printf "%.1f MB", $1 / 1048576 }'), APK made $(date -r "$apk" '+%Y-%m-%d %H:%M'), commit $(git -C "$root" rev-parse --short HEAD 2> /dev/null || echo unknown)"
say "Refresh rate: $(A shell dumpsys display | grep -m1 -oE 'fps=[0-9.]+' | head -n 1)"

list_saves() { # name and size of every file in the app's own folder, no contents
	"$adb" -s "$dev" shell "run-as $package find files -type f -exec ls -l {} +" 2> /dev/null | tr -d '\r' | awk 'NF >= 8 { print $NF, $5 }' | sort
}

if [ "$do_install" -eq 1 ]; then
	say ""
	say "== Update check =="
	installed="$(A shell pm path "$package" | sed -n 's/^package://p' | head -n 1)"
	new_cert="$(apk_cert "$apk")"
	if [ -z "$installed" ]; then
		say "No copy of $package is installed, so this is a fresh install."
	else
		say "A copy is installed. Reading its signing key."
		"$adb" -s "$dev" pull "$installed" "$out/installed.apk" > /dev/null 2>&1 || fail "could not pull the installed APK to compare keys."
		old_cert="$(apk_cert "$out/installed.apk")"
		rm -f "$out/installed.apk"
		say "Installed key: $old_cert"
		say "New key:       $new_cert"
		if [ -z "$old_cert" ] || [ "$old_cert" != "$new_cert" ]; then
			say "The keys differ. An update would fail, and the only way in is to uninstall, which deletes the saved parks. Nothing was changed. Ask Bart before doing that."
			exit 1
		fi
		say "OK: same key, so the update keeps the saved parks."
		old_code="$(A shell dumpsys package "$package" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -n 1)"
		say "Installed version code: ${old_code:-unknown}"
	fi
	before="$(list_saves)"
	say "Save files before: $(printf '%s\n' "$before" | grep -c .) (names and sizes only)"
	say ""
	say "== Install =="
	if ! "$adb" -s "$dev" install -r "$apk" 2>&1 | tr -d '\r' | tee -a "$report"; then fail "the install failed. Read the line above."; fi
	after="$(list_saves)"
	if [ -z "$before" ] && [ -z "$after" ]; then
		say "No save files could be listed before or after (a fresh install, or run-as is not allowed)."
	elif [ "$before" = "$after" ]; then
		say "OK: every save file is still there with the same size ($(printf '%s\n' "$after" | grep -c .) files)."
	else
		say "CHECK: the save files differ after the install. Before and after:"
		diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") | tee -a "$report"
	fi
fi

if [ -n "$push_base" ]; then
	say ""
	say "== Push a test park =="
	slot="$(basename "$push_base")"
	case "$slot" in ''|*[!A-Za-z0-9_]*) fail "the save name '$slot' may hold letters, digits and _ only." ;; esac
	[ -f "$push_base.json" ] && [ -f "$push_base.meta.json" ] || fail "$push_base.json and $push_base.meta.json must both exist."
	A shell am force-stop "$package" > /dev/null
	if A shell "run-as $package ls files/parks/$slot.json" 2> /dev/null | grep -q "$slot.json"; then
		fail "files/parks/$slot.json is already on the phone. Pick another name. Nothing was changed."
	fi
	for ext in json meta.json; do
		A push "$push_base.$ext" "/data/local/tmp/coaster_push_$slot.$ext" > /dev/null || fail "adb push failed."
		A shell "run-as $package sh -c 'mkdir -p files/parks && cp /data/local/tmp/coaster_push_$slot.$ext files/parks/$slot.$ext'" || fail "run-as copy failed."
		A shell rm -f "/data/local/tmp/coaster_push_$slot.$ext" > /dev/null
	done
	say "Copied $slot.json and $slot.meta.json into the app's parks folder. Open Play, then Continue or the park's card."
fi

pid=""
if [ "$do_start" -eq 1 ]; then
	say ""
	say "== Start =="
	activity="$("$aapt2" dump badging "$apk" 2> /dev/null | tr -d '\r' | sed -n "s/^launchable-activity: name='\([^']*\)'.*/\1/p" | head -n 1)"
	[ -n "$activity" ] || activity="com.godot.game.GodotApp"
	if [ "$cold" -eq 1 ]; then
		A shell input keyevent KEYCODE_HOME > /dev/null
		sleep 3
		A shell am force-stop "$package" > /dev/null
		sleep 1
	fi
	A logcat -c > /dev/null 2>&1
	A shell am start -W -n "$package/$activity" > "$out/start.txt" 2>&1
	grep -E "Status|LaunchState|ThisTime|TotalTime|WaitTime|Error|Warning" "$out/start.txt" | tee -a "$report"
	if ! grep -q "TotalTime" "$out/start.txt"; then
		say "No TotalTime in the output of am start -W. The raw output is in start.txt. The system's own line follows, if there is one:"
		A logcat -d -b all -s ActivityTaskManager:I ActivityManager:I 2> /dev/null | grep "Displayed $package" | tail -n 1 | tee -a "$report"
	fi
	say "TotalTime is until the first frame of the activity (the boot picture). The front door follows it: see the lines holding \"coaster: front door\" below."
fi
for _ in $(seq 1 30); do
	pid="$(A shell pidof "$package" | awk '{ print $1 }')"
	[ -n "$pid" ] && break
	sleep 1
done
[ -n "$pid" ] || fail "the app is not running. Start it on the phone and run this with --measure-only."
say "Process id $pid"

if [ "$do_start" -eq 1 ] && [ "$settle" -gt 0 ]; then
	say "Settling for $settle s. Open the park you want measured now."
	sleep "$settle"
fi

say ""
say "== Measure for $measure s. Play the plan row now: pan, rotate, zoom. =="
A shell dumpsys SurfaceFlinger --list > "$out/layers.txt" 2> /dev/null
layer="$(find_layer < "$out/layers.txt")"
say "Layer: ${layer:-not found (see layers.txt)}"
# Second way: the compositor's own statistics for this run, read at the end.
A shell dumpsys SurfaceFlinger --timestats -clear -enable > /dev/null 2>&1
batt_before="$(A shell dumpsys battery | sed -n 's/^ *temperature: *//p' | head -n 1)"
: > "$out/frames.txt"
: > "$out/meminfo-start.txt"
A shell dumpsys meminfo "$package" > "$out/meminfo-start.txt" 2> /dev/null
end=$(( $(date +%s) + measure ))
mid_done=0
while [ "$(date +%s)" -lt "$end" ]; do
	if [ -n "$layer" ]; then
		A shell dumpsys SurfaceFlinger --latency "\"$layer\"" 2> /dev/null | tail -n +2 >> "$out/frames.txt"
	fi
	if [ "$mid_done" -eq 0 ] && [ "$(date +%s)" -ge $(( end - measure / 2 )) ]; then
		A shell dumpsys meminfo "$package" > "$out/meminfo-mid.txt" 2> /dev/null
		mid_done=1
	fi
	sleep 0.4
done
A shell dumpsys meminfo "$package" > "$out/meminfo-end.txt" 2> /dev/null
batt_after="$(A shell dumpsys battery | sed -n 's/^ *temperature: *//p' | head -n 1)"
pid_after="$(A shell pidof "$package" | awk '{ print $1 }')"

say ""
say "== Frame times =="
if [ -s "$out/frames.txt" ]; then
	say "$(frame_stats < "$out/frames.txt")"
	say "Targets (brief section 6): Fold5 60 fps, mid-range phone 30 fps. Good: mean at or under 16.7 ms (Fold5) or 33.3 ms (mid-range), p95 under 20 ms or 40 ms, no hitch over 250 ms."
else
	say "No frame data from --latency (Android 17 may give none). Use the game's own frame lines and the compositor statistics below."
fi
A shell dumpsys SurfaceFlinger --timestats -dump -maxlayers 30 > "$out/timestats.txt" 2> /dev/null
A shell dumpsys SurfaceFlinger --timestats -disable > /dev/null 2>&1
if grep -qF "$package" "$out/timestats.txt" 2> /dev/null; then
	say "Compositor statistics for this app (frames, dropped frames, average fps, present to present times):"
	grep -F -A14 "$package" "$out/timestats.txt" | head -n 30 | tee -a "$report"
else
	say "No compositor statistics for this app (timestats.txt)."
fi

say ""
say "== Memory (MB, from dumpsys meminfo) =="
for part in start mid end; do
	[ -s "$out/meminfo-$part.txt" ] && say "$part: $(mem_summary < "$out/meminfo-$part.txt")"
done
say "Battery temperature before and after, in tenths of a degree: ${batt_before:-?} and ${batt_after:-?}. A rise of 30 or more in one run means the phone may have slowed itself down."

say ""
say "== The app's log (its own process only) =="
if [ -n "$pid" ]; then
	"$adb" -s "$dev" logcat -d --pid="$pid" -v threadtime 2> /dev/null | tr -d '\r' > "$out/logcat.txt"
	lines="$(wc -l < "$out/logcat.txt" | tr -d ' ')"
	say "$lines log lines. Warnings: $(grep -cE ' W ' "$out/logcat.txt"), errors: $(grep -cE ' [EF] ' "$out/logcat.txt")."
	say "Skipped-frame lines: $(grep -c 'Skipped [0-9]* frames' "$out/logcat.txt"). Script errors: $(grep -ci 'SCRIPT ERROR\|USER ERROR' "$out/logcat.txt"). Crash lines: $(grep -c 'FATAL\|signal 11\|SIGSEGV' "$out/logcat.txt")."
	say "Timing lines the game prints (coaster: front door, shell ready, park, and a frame line every 10 s in a debug build):"
	grep -E ': coaster: ' "$out/logcat.txt" | sed -E "s/^[0-9-]+ [0-9:.]+ +[0-9]+ +[0-9]+ //" | head -n 40 | tee -a "$report"
	say "Frame lines from the game: $(game_frames_summary < "$out/logcat.txt")"
	say "Distinct warnings and errors, most frequent first (time and process id removed, 30 at most):"
	grep -E ' [WEF] ' "$out/logcat.txt" | sed -E 's/^[0-9-]+ [0-9:.]+ +[0-9]+ +[0-9]+ //' | sed -E 's/[0-9]+/N/g' | sort | uniq -c | sort -rn | head -n 30 | tee -a "$report"
fi
if [ -n "$pid_after" ] && [ "$pid_after" != "$pid" ]; then
	say "WARNING: the app restarted during the run (process $pid became $pid_after). It crashed or was killed."
elif [ -z "$pid_after" ]; then
	say "WARNING: the app is not running at the end. It crashed, was killed, or was closed."
fi

if [ "$shot" -eq 1 ]; then
	# A foldable has two displays and screencap warns and takes the first one unless it is told
	# which. Take each and keep the biggest picture: a display that is off gives a tiny one.
	best=0
	for id in $(A shell dumpsys SurfaceFlinger --display-id 2> /dev/null | sed -n 's/^Display \([0-9][0-9]*\).*/\1/p'); do
		"$adb" -s "$dev" exec-out screencap -p -d "$id" > "$out/screen.try" 2> /dev/null
		if cut_png "$out/screen.try" && [ "$(wc -c < "$out/screen.try")" -gt "$best" ]; then
			best="$(wc -c < "$out/screen.try")"
			mv "$out/screen.try" "$out/screen.png"
		fi
	done
	rm -f "$out/screen.try"
	if [ "$best" -eq 0 ]; then
		"$adb" -s "$dev" exec-out screencap -p > "$out/screen.png" 2> /dev/null
		cut_png "$out/screen.png" || say "The screenshot is not a PNG."
	fi
	say ""
	say "Screenshot: $out/screen.png ($(wc -c < "$out/screen.png" | tr -d ' ') bytes)"
fi
say "Report: $report"
