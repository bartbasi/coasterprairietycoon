# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The soak test: the bot plays for game years at the full tick rate, headless.
## Checks every game day: no script error, no guest stuck for more than a day
## (limits per state, see ParkWatch), cash equals the ledger, guest counts never
## negative and consistent, ride and stall lists agree with the guest list.
## Every game year: save, load, compare hashes, and time both. Every month:
## memory and speed, written to the report. At the end: memory flat.
##
##   timeout 3000 godot --headless --path . --script res://tools/soak/soak.gd -- --years=1
##   timeout 3000 godot --headless --path . --script res://tools/soak/soak.gd -- --years=10 --seed=3
##   --scenario=sandbox_meadow plays the Wide Meadow with the same bot, shifted to its start path.
##
## The report goes to docs/soak/. Exit code 0: every check held. 1: a check
## failed. 2: a part of the game is missing.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")
const SLOT: String = "qa_soak"
## Budgets from ARCHITECTURE 16.
const SAVE_SECONDS: float = 3.0
const MEMORY_GROWTH_PERCENT: int = 20
const MEMORY_GROWTH_MIN_MB: float = 20.0


## Collects errors the engine logs while the soak runs.
class ErrorCatcher extends Logger:
	var _mutex: Mutex = Mutex.new()
	var script_errors: PackedStringArray = PackedStringArray()
	var other_errors: int = 0

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			if script_errors.size() < 40:
				script_errors.append("%s() at %s:%d: %s" % [function, file, line, rationale if not rationale.is_empty() else code])
		else:
			other_errors += 1
		_mutex.unlock()


var _years: int = 1
var _seed: int = 1
var _scenario: String = ParkSetup.SLICE
var _catcher: ErrorCatcher = ErrorCatcher.new()
var _verdicts: PackedStringArray = PackedStringArray()
var _rows: PackedStringArray = PackedStringArray()
var _mem_by_month: PackedFloat32Array = PackedFloat32Array()
var _year_lines: PackedStringArray = PackedStringArray()
var _month_started_ms: int = 0
var _month_started_tick: int = 0
var _watch: RefCounted
var _round_trip_failed: bool = false


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--years="):
			_years = clampi(int(arg.get_slice("=", 1)), 1, 50)
		elif arg.begins_with("--seed="):
			_seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--scenario="):
			_scenario = arg.get_slice("=", 1)
	OS.add_logger(_catcher)
	var code: int = _run()
	OS.remove_logger(_catcher)
	SaveStore.delete_park(SLOT)
	quit(code)


func _run() -> int:
	var park: Park = ParkSetup.new_park(_seed, _scenario)
	var missing: PackedStringArray = ParkSetup.problems(park)
	if not missing.is_empty():
		print("Parts missing, the soak cannot run yet:")
		for line: String in missing:
			print("  - " + line)
		return 2
	var bot: RefCounted = Autopilot.new()
	_watch = ParkWatch.new()
	bot.day_hook = func(p: Park) -> void: _on_day(p)
	var started: int = Time.get_ticks_msec()
	_month_started_ms = started
	var months_total: int = _years * SimClock.MONTHS_PER_YEAR
	for m: int in months_total:
		bot.run(park, SimClock.TICKS_PER_MONTH)
		_on_month(park, m)
		if park.clock.ends_year() or (m + 1) % SimClock.MONTHS_PER_YEAR == 0:
			_on_year(park, (m + 1) / SimClock.MONTHS_PER_YEAR)
	var seconds: float = float(Time.get_ticks_msec() - started) / 1000.0
	return _finish(park, bot, seconds)


func _on_day(p: Park) -> void:
	_watch.sample(p)


func _on_month(park: Park, month_index: int) -> void:
	var now_ms: int = Time.get_ticks_msec()
	var ms: int = now_ms - _month_started_ms
	var ticks: int = park.clock.tick - _month_started_tick
	_month_started_ms = now_ms
	_month_started_tick = park.clock.tick
	var mem: float = float(OS.get_static_memory_usage()) / 1048576.0
	_mem_by_month.append(mem)
	_rows.append("| %d | y%d m%d | %d | %s | %d | %d | %.1f | %.2f | %d |" % [
		month_index + 1, park.clock.year(), park.clock.month() + 1, park.guests.in_park,
		Autopilot.money(park.finance.cash), park.rides.ids.size(), park.guests.ids.size(), mem,
		float(ms) / maxf(float(ticks), 1.0), int(Performance.get_monitor(Performance.OBJECT_COUNT))])
	print("month %d: guests %d, cash %s, memory %.1f MB, %.2f ms per tick" % [month_index + 1, park.guests.in_park, Autopilot.money(park.finance.cash), mem, float(ms) / maxf(float(ticks), 1.0)])


## Save, load, compare, and time both. Also checks that the loaded park runs.
func _on_year(park: Park, year: int) -> void:
	var t0: int = Time.get_ticks_msec()
	var problem: String = SaveStore.save_park(park, SLOT)
	var save_s: float = float(Time.get_ticks_msec() - t0) / 1000.0
	if problem != "":
		_verdicts.append("FAIL year %d: save_park said: %s" % [year, problem])
		return
	var path: String = "%s/%s.json" % [SaveStore.PARKS_DIR, SLOT]
	var size_kb: int = int(FileAccess.get_file_as_bytes(path).size() / 1024)
	var before: String = SaveStore.state_hash(park)
	t0 = Time.get_ticks_msec()
	var loaded: Park = SaveStore.load_park(SLOT, ParkSetup.library())
	var load_s: float = float(Time.get_ticks_msec() - t0) / 1000.0
	var same: bool = false
	if loaded == null:
		_verdicts.append("FAIL year %d: load_park failed: %s" % [year, SaveStore.last_error])
		_round_trip_failed = true
	else:
		same = SaveStore.state_hash(loaded) == before
		if not same:
			_verdicts.append("FAIL year %d: the loaded park hashes differently" % year)
			_round_trip_failed = true
	_year_lines.append("| %d | %d | %d KB | %.2f s | %.2f s | %s |" % [year, park.guests.in_park, size_kb, save_s, load_s, "same" if same else "DIFFERENT"])
	if save_s > SAVE_SECONDS or load_s > SAVE_SECONDS:
		_verdicts.append("FAIL year %d: save %.2f s or load %.2f s is over the %.0f s budget" % [year, save_s, load_s, SAVE_SECONDS])


func _finish(park: Park, bot: RefCounted, seconds: float) -> int:
	# Memory flat: from the end of the second year (or the middle of a one year run) to the end.
	var base_index: int = mini(_mem_by_month.size() - 1, 23 if _years >= 3 else _mem_by_month.size() / 2)
	var base: float = _mem_by_month[base_index]
	var last: float = _mem_by_month[_mem_by_month.size() - 1]
	var memory_ok: bool = not (last - base > MEMORY_GROWTH_MIN_MB and last > base * (1.0 + float(MEMORY_GROWTH_PERCENT) / 100.0))
	if not memory_ok:
		_verdicts.append("FAIL memory grew from %.1f MB (month %d) to %.1f MB" % [base, base_index + 1, last])
	for line: String in _watch.problems:
		_verdicts.append("FAIL " + line)
	if not _catcher.script_errors.is_empty():
		for line: String in _catcher.script_errors:
			_verdicts.append("FAIL script error: " + line)
	if not park.finance.ledger_ok:
		_verdicts.append("FAIL Finance.ledger_ok went false at a month end")
	var passed: bool = _verdicts.is_empty()
	var lines: PackedStringArray = PackedStringArray()
	lines.append("# Soak report, %d game years, seed %d, %s" % [_years, _seed, _scenario])
	lines.append("")
	lines.append("- Date: %s. Godot %s. %s, %s." % [Time.get_date_string_from_system(), Engine.get_version_info().get("string", "?"), OS.get_name(), OS.get_processor_name()])
	lines.append("- Ticks run: %d (%d game days). Wall time: %.1f s (%.2f ms per tick)." % [park.clock.tick, park.clock.tick / SimClock.TICKS_PER_DAY, seconds, seconds * 1000.0 / float(maxi(park.clock.tick, 1))])
	lines.append("- Result: **%s**." % ("every check held" if passed else "%d problem lines" % _verdicts.size()))
	lines.append("- Script errors: %d. Other engine errors logged: %d." % [_catcher.script_errors.size(), _catcher.other_errors])
	lines.append("- Guests: best %d inside, %d at the end. Stuck guests found: %d. Samples: %d." % [_watch.max_guests, park.guests.in_park, _watch.stuck_ids.size(), _watch.samples])
	lines.append("- Cash %s at the end. Ledger sum matches cash: %s. Scenario outcome: %d (0 playing, 1 won, 2 lost)." % [Autopilot.money(park.finance.cash), str(park.finance.ledger_matches()), int(park.scenario.outcome)])
	lines.append("- Memory: %.1f MB at month %d, %.1f MB at the end. Flat: %s." % [base, base_index + 1, last, str(memory_ok)])
	lines.append("- Coaster: %s. Commands sent: %d. Failed command kinds: %s." % [bot.coaster_state, bot.commands_sent, str(bot.failure_counts)])
	lines.append("")
	if not _verdicts.is_empty():
		lines.append("## Problems")
		lines.append("")
		for line: String in _verdicts:
			lines.append("- " + line)
		lines.append("")
	lines.append("## Save and load once a year")
	lines.append("")
	lines.append("| Year | Guests | File | Save | Load | Hash |")
	lines.append("|---|---|---|---|---|---|")
	lines.append_array(_year_lines)
	lines.append("")
	lines.append("## By month")
	lines.append("")
	lines.append("| # | Date | Guests | Cash | Rides | Guest objects | Memory MB | ms per tick | Objects |")
	lines.append("|---|---|---|---|---|---|---|---|---|")
	lines.append_array(_rows)
	lines.append("")
	lines.append("## What the bot did")
	lines.append("")
	for line: String in bot.notes:
		lines.append("- " + line)
	lines.append("")
	lines.append("## Events seen, by kind")
	lines.append("")
	var kinds: Array = bot.event_counts.keys()
	kinds.sort()
	for kind: String in kinds:
		lines.append("- %s: %d" % [kind, bot.event_counts[kind]])
	var path: String = "res://docs/soak/soak-%s-%dy-seed%d-%s.md" % [Time.get_date_string_from_system(), _years, _seed, _scenario]
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(lines) + "\n")
		file.close()
		print("report: " + path)
	for line: String in _verdicts:
		print(line)
	print("soak: %s" % ("every check held" if passed else "problems found"))
	return 0 if passed else 1
