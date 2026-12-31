#!/usr/bin/env bash
# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Tests one fixed state of the game completely, and says so only when it is true.
#   scripts/test_all.sh                 the last commit (HEAD)
#   scripts/test_all.sh --ref <ref>     a commit, branch or tag
#   scripts/test_all.sh --worktree      the working tree as it is now (tracked and new files,
#                                       not build/ or .git). For a try before committing;
#                                       the summary says so. A build for Bart tests a ref.
#   --from <folder>                     a folder of files as it is, like --worktree (to try this script)
#   --limit <seconds>                   the time limit of one part (default 15 to 60
#                                       minutes, by the times of the last run)
#   --parts <n>                         at most n workers at once (default 4, fewer when free
#                                       memory is low or the cpu places are taken)
#   --only <a,b>                        only the test folders tests/a and tests/b. Not a full run:
#                                       the result says so. For trying changes to this script.
#   --keep                              keep the copy and the logs (the folder is printed)
#
# What it does:
#   1. Copies the state with git archive (read only, no git command that changes anything)
#      into a temporary folder of its own, and imports it there.
#   2. Splits every tests/**/test_*.gd into parts of about equal time, using the times of the
#      last run (kept in %LOCALAPPDATA%/Coaster Prairie Tycoon/test_times.txt, outside the repo).
#   3. Runs the parts side by side through scripts/cpu.sh: a few workers, each holding a cpu
#      place and taking the next part, each part in its own godot process with its own user
#      data folder, so no two parts touch the same files. A worker starts only when memory
#      is free.
#   4. Checks every part against its own log, never against the exit code alone. It fails when
#      a part printed no summary, ran no tests, timed out, crashed, had a parse error, ran
#      a different number of files than it was given, or left out a test file that exists.
#   5. Prints the files that exist, ran, passed, failed and did not run, the names of the
#      failures, and exits with a code to match: 0 only when everything ran and passed,
#      1 when a test failed or something did not run, 2 when it could not start.
# It deletes its own copy at the end.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ref="HEAD"
worktree=0
from=""
limit_override=""
keep=0
only=""
maxpar=4
while [ "$#" -gt 0 ]; do
	case "$1" in
		--ref) ref="${2:-}"; shift ;;
		--worktree) worktree=1 ;;
		--from) from="${2:-}"; shift ;;
		--limit) limit_override="${2:-}"; shift ;;
		--parts) maxpar="${2:-4}"; shift ;;
		--keep) keep=1 ;;
		--only) only="${2:-}"; shift ;;
		*) echo "Unknown option: $1"; exit 2 ;;
	esac
	shift
done
[ "$maxpar" -ge 1 ] 2> /dev/null || { echo "STOP: --parts needs a number."; exit 2; }
# The scripts of this tree run, whatever the tested state is.
scripts_dir="$root/scripts"
# A part is started only when this much memory is free: its own need (a headless test run
# takes 0.4 to 1.2 GB, see the memory line at the end of a run) and a margin for the other agents.
part_mb="${PART_MB:-1000}"
margin_mb="${MARGIN_MB:-600}"
times_file="${TEST_TIMES_FILE:-${LOCALAPPDATA:-$HOME}/Coaster Prairie Tycoon/test_times.txt}"

started="$(date +%s)"
work="$(mktemp -d "${TEMP:-/tmp}/coaster_testall.XXXXXX")" || { echo "STOP: no temporary folder."; exit 2; }
# One spelling of the path everywhere (TEMP has backslashes, which awk would read as escapes).
work="$(cygpath -u "$work" 2> /dev/null || echo "$work")"
copy="$work/game"
logs="$work/logs"
mkdir -p "$copy" "$logs" "$work/stamp"
declare -a child_pids=()

stop_children() {
	local p
	for p in "${child_pids[@]:-}"; do
		[ -n "$p" ] && kill "$p" 2> /dev/null
	done
}
cleanup() {
	stop_children
	if [ "$keep" -eq 1 ]; then
		echo "Kept: $work"
	else
		rm -rf "${work:?}"
	fi
}
trap cleanup EXIT
trap 'echo "Stopped."; exit 130' INT TERM

fail_setup() { echo "STOP: $1"; exit 2; }
strip() { sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$1" | tr -d '\r'; }

# 1. The copy ---------------------------------------------------------------------------------
if [ -n "$from" ]; then
	[ -d "$from" ] || fail_setup "$from is not a folder."
	label="the folder $from (not a commit)"
	( cd "$from" && tar --exclude=./.git --exclude=./build --exclude=./.godot -cf - . ) | tar -x -C "$copy" || fail_setup "the copy failed."
elif [ "$worktree" -eq 1 ]; then
	label="the working tree (not a commit)"
	( cd "$root" && tar --exclude=./.git --exclude=./build --exclude=./.godot --exclude=./docs/art -cf - . ) | tar -x -C "$copy" || fail_setup "the copy failed."
else
	git -C "$root" rev-parse --verify --quiet "$ref^{commit}" > /dev/null || fail_setup "'$ref' is not a commit or branch here."
	label="$ref ($(git -C "$root" rev-parse --short "$ref^{commit}"))"
	git -C "$root" archive "$ref" | tar -x -C "$copy" || fail_setup "the copy failed."
fi
[ -f "$copy/project.godot" ] || fail_setup "the copy has no project.godot."
echo "Testing $label"
echo "Copy: $copy"

# 2. Import ---------------------------------------------------------------------------------------
echo "== Import =="
t0="$(date +%s)"
import_try=0
while :; do
	import_try=$((import_try + 1))
	( cd "$copy" && bash "$scripts_dir/cpu.sh" 900 --path . --import > "$logs/import.log" 2>&1 )
	import_code=$?
	# 75: every place stayed taken for 20 minutes. Nothing ran, so ask again a few times.
	[ "$import_code" -eq 75 ] && [ "$import_try" -lt 3 ] && continue
	break
done
echo "Import exit code $import_code, $(( $(date +%s) - t0 )) s"
[ "$import_code" -eq 0 ] || { strip "$logs/import.log" | tail -n 15; fail_setup "the import failed."; }
if strip "$logs/import.log" | grep -E 'Parse Error|SCRIPT ERROR|Failed to load script|Could not (parse|compile)' > /dev/null; then
	strip "$logs/import.log" | grep -E 'Parse Error|SCRIPT ERROR|Failed to load script|Could not (parse|compile)' | head -n 8
	fail_setup "the import shows script errors."
fi
[ -f "$copy/.godot/global_script_class_cache.cfg" ] || fail_setup "the import made no class cache."

# 3. The test files that exist ----------------------------------------------------------------
( cd "$copy" && find tests -type f -name 'test_*.gd' | LC_ALL=C sort ) | sed 's|^|res://|' > "$work/all_files.txt"
exist="$(wc -l < "$work/all_files.txt" | tr -d ' ')"
if [ -n "$only" ]; then
	: > "$work/picked.txt"
	for a in ${only//,/ }; do grep -E "^res://tests/$a/" "$work/all_files.txt" >> "$work/picked.txt"; done
	sort -u "$work/picked.txt" -o "$work/all_files.txt"
	label="$label, only tests/{$only}: NOT a full run"
	exist="$(wc -l < "$work/all_files.txt" | tr -d ' ')"
fi
[ "$exist" -gt 0 ] || fail_setup "no test file found under tests/."
echo "Test files that exist: $exist"

# 4. Split by the times of the last run -----------------------------------------------------
declare -A seen_time=()
if [ -f "$times_file" ]; then
	while read -r f s; do [ -n "${f:-}" ] && seen_time["$f"]="$s"; done < "$times_file"
fi
default_s=4
if [ "${#seen_time[@]}" -gt 0 ]; then
	sum=0; n=0
	for k in "${!seen_time[@]}"; do sum=$(( sum + ${seen_time[$k]%.*} )); n=$((n + 1)); done
	default_s=$(( sum / n + 1 ))
fi
known=0
: > "$work/weights.txt"
while read -r f; do
	w="${seen_time[$f]:-}"
	if [ -n "$w" ]; then known=$((known + 1)); else w="$default_s"; fi
	echo "$w $f" >> "$work/weights.txt"
done < "$work/all_files.txt"
echo "Times known for $known of $exist files (the rest count as ${default_s} s)."

free_mb() {
	local kb
	kb="$(powershell.exe -NoProfile -Command '(Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory' 2> /dev/null | tr -d '\r\n ')"
	if [ -n "$kb" ] && [ "$kb" -ge 0 ] 2> /dev/null; then echo $(( kb / 1024 )); else echo 99999; fi
}
start_free="$(free_mb)"
# The files are split into twice as many parts as workers, so a worker that finishes early,
# or one that never got a cpu place, leaves its share to the others. How many workers run at
# once is decided when each one starts, by the memory free at that moment.
nparts=$(( maxpar * 2 ))
[ "$nparts" -gt "$exist" ] && nparts="$exist"
echo "Free memory $start_free MB. Parts: $nparts, workers: up to $maxpar (one starts when $(( part_mb + margin_mb )) MB are free, or when none of mine is running)."

# Longest first into the lightest part.
sort -rn "$work/weights.txt" | awk -v n="$nparts" -v dir="$work" '
	{ best = 1; for (i = 2; i <= n; i++) if (load[i] < load[best]) best = i
	  load[best] += $1; print $2 >> (dir "/part_" best ".files") }
	END { for (i = 1; i <= n; i++) printf "%d %.0f\n", i, load[i] > (dir "/part_loads.txt") }'
for i in $(seq 1 "$nparts"); do LC_ALL=C sort -o "$work/part_$i.files" "$work/part_$i.files" 2> /dev/null || : > "$work/part_$i.files"; done
while read -r i l; do echo "  part $i: $(wc -l < "$work/part_$i.files" | tr -d ' ') files, about $l s"; done < "$work/part_loads.txt"

# 5. Run the parts ------------------------------------------------------------------------------
# The files are in nparts parts. A few workers (as many as memory and cpu places allow, up to
# maxpar) each take the next unclaimed part, longest first, and run it in its own godot
# process with its own user data folder (APPDATA moves Godot's user:// for that process
# only). A worker keeps its cpu place for as long as parts are left, so when one worker waits
# long for a place, the others take over its share. A part has its own time limit, so a
# hang costs that part only. The exit code of each part goes into a file.
real_godot="$(command -v godot)"
[ -n "$real_godot" ] || fail_setup "godot is not on the PATH."
sort -k2 -rn "$work/part_loads.txt" | awk '{ print $1 }' > "$work/part_order.txt"
for i in $(seq 1 "$nparts"); do
	est="$(awk -v i="$i" '$1 == i { print $2 }' "$work/part_loads.txt")"
	limit=$(( est * 4 + 600 ))
	[ "$limit" -lt 900 ] && limit=900
	[ "$limit" -gt 3600 ] && limit=3600
	[ -n "$limit_override" ] && limit="$limit_override"
	echo "$limit" > "$work/part_$i.limit"
done
mkdir -p "$work/shim"
# The stand-in godot that scripts/cpu.sh runs once it has a place.
cat > "$work/shim/godot" <<SHIM
#!/usr/bin/env bash
cd "$copy" || exit 97
for i in \$(cat "$work/part_order.txt"); do
	mkdir "$work/claim_\$i" 2> /dev/null || continue
	mkdir -p "$work/appdata_\$i"
	files="\$(paste -sd, "$work/part_\$i.files")"
	APPDATA="\$(cygpath -m "$work/appdata_\$i")" timeout "\$(cat "$work/part_\$i.limit")" "$real_godot" --headless --path . --script res://tests/run_tests.gd -- "--files=\$files" > "$logs/part_\$i.log" 2>&1
	echo \$? > "$work/part_\$i.code"
	rm -rf "$work/appdata_\$i"
done
exit 0
SHIM
chmod +x "$work/shim/godot"

run_worker() {
	local w="$1" code try=0
	while :; do
		try=$((try + 1))
		( cd "$copy" && PATH="$work/shim:$PATH" bash "$scripts_dir/cpu.sh" 7200 --path . > "$logs/worker_$w.log" 2>&1 )
		code=$?
		# 75: every place stayed taken. Nothing ran, so try again a few times.
		if [ "$code" -eq 75 ] && [ "$try" -lt 3 ]; then continue; fi
		break
	done
	echo "$code" > "$work/worker_$w.code"
}

# Notes when each file finished, to balance the next run. A line "ok path" or "FAIL path" in
# the log marks the end of a file. Polling is enough: the numbers only balance parts.
stamp_part() {
	local i="$1" done_lines=0 now total begun=0 log
	log="$logs/part_$i.log"
	while :; do
		if [ -f "$log" ]; then
			# The header line of the runner is the start; counting from it leaves out the engine start.
			if [ "$begun" -eq 0 ] && grep -q ' tests, Godot ' "$log" 2> /dev/null; then
				begun=1
				echo "$(date +%s.%N) 0" >> "$work/stamp/part_$i.txt"
			fi
			total="$(grep -cE '^(ok  |FAIL) res://[^ ]+ \([0-9]+ tests\)' "$log" 2> /dev/null || true)"
			total="${total:-0}"
			if [ "$begun" -eq 1 ] && [ "$total" -gt "$done_lines" ]; then
				now="$(date +%s.%N)"
				echo "$now $total" >> "$work/stamp/part_$i.txt"
				done_lines="$total"
			fi
		fi
		sleep 1
	done
}

declare -A pid_of=()
running=0
workers=0
peak_mb=0
for i in $(seq 1 "$nparts"); do stamp_part "$i" & child_pids+=("$!"); done
echo "== Tests =="
unclaimed() { local n=0 i; for i in $(seq 1 "$nparts"); do [ -d "$work/claim_$i" ] || n=$((n + 1)); done; echo "$n"; }
while [ "$running" -gt 0 ] || { [ "$workers" -lt "$maxpar" ] && [ "$(unclaimed)" -gt 0 ]; }; do
	if [ "$workers" -lt "$maxpar" ] && [ "$workers" -lt "$nparts" ] && [ "$(unclaimed)" -gt 0 ]; then
		free="$(free_mb)"
		if [ "$running" -eq 0 ] || [ "$free" -ge $(( part_mb + margin_mb )) ]; then
			workers=$((workers + 1))
			run_worker "$workers" &
			pid_of[$workers]=$!
			child_pids+=("$!")
			echo "  worker $workers started (free memory $free MB)"
			running=$((running + 1))
			sleep 3
			continue
		fi
	fi
	for i in "${!pid_of[@]}"; do
		if ! kill -0 "${pid_of[$i]}" 2> /dev/null; then
			wait "${pid_of[$i]}" 2> /dev/null
			echo "  worker $i finished (exit code $(cat "$work/worker_$i.code" 2> /dev/null || echo '?'), parts left: $(unclaimed))"
			unset 'pid_of[$i]'
			running=$((running - 1))
		fi
	done
	# The memory of the running parts (this run only: they are the processes with --files=).
	mem="$(powershell.exe -NoProfile -Command '(Get-CimInstance Win32_Process | Where-Object { $_.Name -like "godot*" -and $_.CommandLine -like "*--files=*" } | Measure-Object WorkingSetSize -Sum).Sum' 2> /dev/null | tr -d '\r\n ')"
	if [ -n "$mem" ] && [ "$mem" -gt 0 ] 2> /dev/null; then
		mem_mb=$(( mem / 1048576 )); [ "$mem_mb" -gt "$peak_mb" ] && peak_mb="$mem_mb"
	fi
	sleep 3
done
sleep 2
# 6. Check every part against its own log -------------------------------------------------
problems=()
total_ran=0; total_files_ran=0; total_pass_files=0; total_fail_files=0; total_tests=0; total_failed_tests=0
: > "$work/ran_files.txt"
: > "$work/failures.txt"
for i in $(seq 1 "$nparts"); do
	log="$logs/part_$i.log"
	given="$(wc -l < "$work/part_$i.files" | tr -d ' ')"
	code="$(cat "$work/part_$i.code" 2> /dev/null || echo missing)"
	strip "$log" > "$logs/part_$i.txt" 2> /dev/null
	txt="$logs/part_$i.txt"
	# Files the part reported: a summary line, or a failed load (which has no summary line).
	grep -E '^(ok  |FAIL) res://[^ ]+ \([0-9]+ tests\)$' "$txt" | awk '{ print $2 }' >> "$work/part_$i.reported" || true
	grep -E '^FAIL res://[^ ]+ :: \(load\)$' "$txt" | awk '{ print $2 }' >> "$work/part_$i.reported" || true
	sort -u "$work/part_$i.reported" -o "$work/part_$i.reported" 2> /dev/null || : > "$work/part_$i.reported"
	cat "$work/part_$i.reported" >> "$work/ran_files.txt"
	# Tests counted from the per-file lines, so a part that timed out still counts what it ran.
	total_tests=$(( total_tests + $(grep -E '^(ok  |FAIL) res://[^ ]+ \([0-9]+ tests\)$' "$txt" | sed -E 's/.*\(([0-9]+) tests\)$/\1/' | awk '{ n += $1 } END { print n + 0 }') ))
	summary="$(grep -E '^Ran [0-9]+ tests in [0-9]+ files: [0-9]+ passed, [0-9]+ failed\.$' "$txt" | tail -n 1)"
	if [ "$code" = "124" ]; then
		problems+=("part $i timed out. It never finished: $(comm -23 "$work/part_$i.files" "$work/part_$i.reported" | head -n 1 | sed 's|res://||') was probably the one that hung.")
	elif [ "$code" = "75" ]; then
		problems+=("part $i never got a place to run in (cpu.sh exit 75).")
	elif [ "$code" = "missing" ]; then
		problems+=("part $i left no exit code.")
	fi
	if [ -z "$summary" ]; then
		[ "$code" != "124" ] && [ "$code" != "75" ] && problems+=("part $i printed no 'Ran N tests' summary (exit code $code). Last lines: $(tail -n 3 "$txt" | tr '\n' '|')")
	else
		read -r _ n_tests _ _ n_files _ n_pass _ n_fail _ <<< "$summary"
		n_pass="${n_pass%,}"; n_fail="${n_fail%.}"
		n_fail="${n_fail:-0}"
		[ "$n_tests" -gt 0 ] || problems+=("part $i ran no tests.")
		[ "$n_files" -eq "$given" ] || problems+=("part $i was given $given files and says it ran $n_files.")
		if [ "$n_fail" -gt 0 ] && [ "$code" = "0" ]; then problems+=("part $i reports $n_fail failures but exited with 0."); fi
		if [ "$n_fail" -eq 0 ] && [ "$code" != "0" ] && [ "$code" != "124" ] && [ "$code" != "75" ]; then problems+=("part $i reports no failure but exited with $code."); fi
	fi
	if grep -E 'Parse Error|Compile Error|Failed to load script|Could not (parse|compile)' "$txt" > /dev/null; then
		problems+=("part $i shows a parse or compile error: $(grep -E 'Parse Error|Compile Error|Failed to load script|Could not (parse|compile)' "$txt" | head -n 2 | tr '\n' '|')")
	fi
	if grep -q '^No test file matches' "$txt"; then problems+=("part $i was given a file that does not exist: $(grep -m1 '^No test file matches' "$txt")"); fi
	# The failures, with the first line of what went wrong.
	awk '/^FAIL res:\/\/[^ ]+ :: / { if (name != "") print name; name = substr($0, 6); getline detail; sub(/^ +/, "", detail); name = name " -> " detail; next } END { if (name != "") print name }' "$txt" >> "$work/failures.txt"
done
sort -u "$work/ran_files.txt" -o "$work/ran_files.txt"
total_failed_tests="$(wc -l < "$work/failures.txt" | tr -d ' ')"
not_run="$(comm -23 "$work/all_files.txt" "$work/ran_files.txt")"
extra="$(comm -13 "$work/all_files.txt" "$work/ran_files.txt")"
ran="$(wc -l < "$work/ran_files.txt" | tr -d ' ')"
failed_files="$(sed -E 's/ :: .*//' "$work/failures.txt" | sort -u | wc -l | tr -d ' ')"
passed_files=$(( ran - failed_files ))
[ "$passed_files" -lt 0 ] && passed_files=0
not_run_n=0
[ -n "$not_run" ] && not_run_n="$(printf '%s\n' "$not_run" | wc -l | tr -d ' ')"
[ "$not_run_n" -gt 0 ] && problems+=("$not_run_n test file(s) that exist did not run.")
[ -n "$extra" ] && problems+=("a part reported a file that is not in the list: $(printf '%s' "$extra" | head -n 1)")

# 7. Remember the times of this run ------------------------------------------------------------
# From the moments each file finished, per part: the time between two finished files.
mkdir -p "$(dirname "$times_file")" 2> /dev/null
for i in $(seq 1 "$nparts"); do
	[ -f "$work/stamp/part_$i.txt" ] || continue
	# The lines of the log in order give the file names; the stamps give the finish times.
	grep -E '^(ok  |FAIL) res://[^ ]+ \([0-9]+ tests\)$' "$logs/part_$i.txt" | awk '{ print $2 }' > "$work/order_$i.txt"
done
# Stamps give how many files were done at each moment. Spread each step over the files it added.
update_times() {
	local i f
	cp -f "$times_file" "$work/times_new.txt" 2> /dev/null || : > "$work/times_new.txt"
	for i in $(seq 1 "$nparts"); do
		[ -f "$work/stamp/part_$i.txt" ] && [ -f "$work/order_$i.txt" ] || continue
		awk -v order="$work/order_$i.txt" -v out="$work/times_part_$i.txt" '
			BEGIN { while ((getline l < order) > 0) names[++n] = l }
			{ t = $1; c = $2; if (NR == 1) { prev_t = t - 0; prev_c = 0 }
			  step = (NR == 1) ? 0 : (t - prev_t)
			  add = c - prev_c
			  if (add > 0 && NR > 1) { for (k = prev_c + 1; k <= c; k++) printf "%s %.1f\n", names[k], step / add >> out }
			  prev_t = t; prev_c = c }' "$work/stamp/part_$i.txt"
		[ -f "$work/times_part_$i.txt" ] && cat "$work/times_part_$i.txt" >> "$work/times_fresh.txt"
	done
	[ -f "$work/times_fresh.txt" ] || return 0
	# Fresh numbers replace old ones. Files not seen this time keep their old number.
	awk 'NR == FNR { fresh[$1] = $2; next } { if (!($1 in fresh)) print }' "$work/times_fresh.txt" "$work/times_new.txt" > "$work/times_keep.txt"
	cat "$work/times_keep.txt" "$work/times_fresh.txt" | grep -E '^res://' | LC_ALL=C sort > "$work/times_out.txt"
	[ -s "$work/times_out.txt" ] && { cp "$work/times_out.txt" "$times_file.tmp" && mv -f "$times_file.tmp" "$times_file"; }
}
update_times 2> /dev/null || true

# 8. The result ------------------------------------------------------------------------------------
echo
echo "== Test result =="
echo "State:              $label"
echo "Files that exist:   $exist"
echo "Files that ran:     $ran"
echo "Files passed:       $passed_files"
echo "Files failed:       $failed_files"
echo "Files not run:      $not_run_n"
echo "Tests run:          $total_tests, failed $total_failed_tests"
if [ -s "$work/failures.txt" ]; then
	echo "Failures:"
	sed 's|^res://|  |' "$work/failures.txt" | cut -c1-220
fi
if [ "$not_run_n" -gt 0 ]; then
	echo "Not run:"
	printf '%s\n' "$not_run" | sed 's|^res://|  |' | head -n 30
fi
status=0
if [ "${#problems[@]}" -gt 0 ]; then
	echo "Problems:"
	for p in "${problems[@]}"; do echo "  - $p"; done
	status=1
fi
[ "$failed_files" -gt 0 ] && status=1
[ "$total_failed_tests" -gt 0 ] && status=1
[ "$ran" -eq "$exist" ] || status=1
echo "Memory of the parts, most seen at once: $peak_mb MB (the budget is $part_mb MB per part)."
echo "Took $(( $(date +%s) - started )) s."
if [ "$status" -eq 0 ]; then
	if [ -n "$only" ]; then echo "RESULT: OK for tests/{$only} only. This is not a full run."; else echo "RESULT: OK. All $exist test files ran and passed."; fi
else
	echo "RESULT: FAILED."
fi
exit "$status"
