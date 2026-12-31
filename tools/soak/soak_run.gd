# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The soak runner for every park. The PlayBot plays a scenario for some game
## months at full tick rate, headless, and the checks of SoakWatch run every
## game day. Every game month it records memory, tick time and the size of a
## save. At random days it saves, loads, compares the hash, and runs the loaded
## copy next to the original for two days.
##
##   timeout 900 godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario=s05_old_gristmill_fair --seed=1 --months=3
##
## Options (after the two dashes):
##   --scenario=ID    a file name in data/scenarios/ without .json (required)
##   --seed=N         the park seed and the bot's seed (default 1)
##   --months=N       game months to play in this run (default 3)
##   --load=SLOT      go on from a park a run before saved with --save
##   --save=SLOT      save the park at the end (so the next run can go on)
##   --stop-tick=T    play from the start to exactly tick T, then print the
##                    objects named by --inspect, and stop
##   --inspect=LIST   guest:12,ride:3,staff:2,stall:1 (with --stop-tick)
##   --drop-load      delete the --load slot at the end (the last run of a long soak)
##   --prosper        play with the prospering bot (tools/bot/prosper_bot.gd)
##   --care           play with the careful bot (tools/bot/care_bot.gd), for long runs of a park that does well
##   --tag=NAME       keeps this run's save folder apart, so two runs of one park and seed can go at once
##   --hashes         print a HASH line at every month end (state hash, guests, rides) for comparing two runs
##   --probe          time the parts of a tick (Park.probe): a line a month with the share of each part, and the parts of the slowest tick
##   --no-resume      skip the random save, load and compare checks
##   --quiet          print only problems and the last line
##
## The last line is "RESULT ..." with the park, the seed, the ticks and the
## number of problems. Exit code 0: no problems. 1: problems. 2: no such park.
## A report goes to docs/soak/.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const ProsperBot: GDScript = preload("res://tools/bot/prosper_bot.gd")
const CareBot: GDScript = preload("res://tools/bot/care_bot.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")
const SoakWatch: GDScript = preload("res://tools/soak/soak_watch.gd")
const Report: GDScript = preload("res://tools/soak/soak_report.gd")

const DAY: int = SimClock.TICKS_PER_DAY
const MONTH: int = SimClock.TICKS_PER_MONTH
## Budgets. ARCHITECTURE 16 gives the simulation 2 ms a frame on the phone.
const TICK_MS_BUDGET: float = 2.0
const TICK_MS_SPIKE: float = 60.0
const MEMORY_GROWTH_MB: float = 40.0
const SAVE_GROWTH_PERCENT: int = 50
const SAVE_SECONDS: float = 3.0
const RESUME_DAYS: int = 2
## Month ends in a row with cash below zero that count as a problem (the game loses the park at 3).
const NEGATIVE_MONTHS: int = 6

var _scenario: String = ""
var _seed: int = 1
var _months: int = 3
var _load_slot: String = ""
var _save_slot: String = ""
var _stop_tick: int = -1
var _inspect: PackedStringArray = PackedStringArray()
var _resume_checks: bool = true
var _quiet: bool = false
var _drop_load: bool = false
var _prosper: bool = false
var _probe: bool = false
var _care: bool = false
var _hashes: bool = false
var _tag: String = ""
var _parts: PackedInt64Array = PackedInt64Array()
var _tick_parts: PackedInt64Array = PackedInt64Array()
var _worst_parts: PackedInt64Array = PackedInt64Array()
var _last: int = 0

var _watch: RefCounted = SoakWatch.new()
var _bot: RefCounted
var _other: RefCounted = null
var _other_park: Park = null
var _other_until: int = -1
var _problems: Array[Dictionary] = []
var _rows: Array[Dictionary] = []
var _event_counts: Dictionary[String, int] = {}
var _script_errors: PackedStringArray = PackedStringArray()
var _other_errors: int = 0
var _resumes: Array[String] = []
var _start_tick: int = 0
var _month_ms: float = 0.0
var _month_bot_ms: float = 0.0
var _month_ticks: int = 0
var _max_tick_ms: float = 0.0
var _max_tick_at: int = 0
var _spikes: int = 0
var _seconds_total: float = 0.0
var _slot: String = ""
var _logger: Logger = null


## Collects the errors the engine logs while the soak runs.
class ErrorCatcher extends Logger:
	var _mutex: Mutex = Mutex.new()
	var script_errors: PackedStringArray = PackedStringArray()
	var other_errors: int = 0
	var other_lines: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		var text: String = "%s() at %s:%d: %s" % [function, file, line, rationale if not rationale.is_empty() else code]
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			if script_errors.size() < 40:
				script_errors.append(text)
		else:
			other_errors += 1
			if other_lines.size() < 20:
				other_lines.append(text)
		_mutex.unlock()


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			_scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--seed="):
			_seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--months="):
			_months = clampi(int(arg.get_slice("=", 1)), 1, 1200)
		elif arg.begins_with("--load="):
			_load_slot = arg.get_slice("=", 1)
		elif arg.begins_with("--save="):
			_save_slot = arg.get_slice("=", 1)
		elif arg.begins_with("--stop-tick="):
			_stop_tick = int(arg.get_slice("=", 1))
		elif arg.begins_with("--inspect="):
			_inspect = arg.get_slice("=", 1).split(",", false)
		elif arg == "--no-resume":
			_resume_checks = false
		elif arg == "--quiet":
			_quiet = true
		elif arg == "--probe":
			_probe = true
		elif arg == "--care":
			_care = true
		elif arg.begins_with("--tag="):
			_tag = arg.get_slice("=", 1)
		elif arg == "--hashes":
			_hashes = true
		elif arg == "--prosper":
			_prosper = true
		elif arg == "--drop-load":
			_drop_load = true
	var catcher: ErrorCatcher = ErrorCatcher.new()
	_logger = catcher
	OS.add_logger(catcher)
	var code: int = _run()
	OS.remove_logger(catcher)
	_script_errors = catcher.script_errors
	_other_errors = catcher.other_errors
	if not catcher.other_lines.is_empty() and not _quiet:
		for line: String in catcher.other_lines:
			print("engine error: " + line)
	SaveStore.delete_park(_slot)
	if _drop_load and _load_slot != "":
		SaveStore.delete_park(_load_slot)
	quit(code)


func _repro(tick: int, ids: String) -> String:
	var inspect: String = ""
	if ids.begins_with("guest:") or ids.begins_with("ride:") or ids.begins_with("staff:") or ids.begins_with("stall:"):
		inspect = " --inspect=%s" % ids.get_slice(":", 0) + ":" + ids.get_slice(":", 1)
	# The bot is part of the park: a replay with another bot shows another park.
	var bot: String = " --care" if _care else (" --prosper" if _prosper else "")
	return "godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario=%s --seed=%d%s --stop-tick=%d --no-resume%s" % [_scenario, _seed, bot, tick, inspect]


func _run() -> int:
	var lib: DefLibrary = ParkSetup.library()
	if not lib.scenarios.has(_scenario):
		print("No scenario named %s" % _scenario)
		return 2
	_slot = "qa_%s_%d" % [_scenario.left(12), _seed]
	SaveStore.use_dev_folder("qa_soak_%s_%d%s" % [_scenario.left(20), _seed, _tag])
	var park: Park = null
	if _load_slot != "":
		park = SaveStore.load_park(_load_slot, lib)
		if park == null:
			print("Could not load slot %s: %s" % [_load_slot, SaveStore.last_error])
			return 2
	else:
		park = ParkSetup.new_park(_seed, _scenario)
		for line: String in park.scenario.start_errors:
			_add_problem("scenario_start", 0, "scenario:%s" % _scenario, "the scenario loader said: " + line)
	_bot = _new_bot()
	_start_tick = park.clock.tick
	var end_tick: int = park.clock.tick + _months * MONTH
	if _stop_tick >= 0:
		end_tick = _stop_tick
	var started: int = Time.get_ticks_msec()
	var month_mark: int = park.clock.tick
	while park.clock.tick < end_tick:
		var chunk: int = mini(DAY, end_tick - park.clock.tick)
		_step(park, chunk)
		if park.clock.tick % MONTH == 0 and park.clock.tick != month_mark:
			_on_month(park)
			month_mark = park.clock.tick
		_maybe_resume(park)
	_seconds_total = float(Time.get_ticks_msec() - started) / 1000.0
	if _stop_tick >= 0:
		_print_inspect(park)
	_finish_checks(park)
	if _save_slot != "":
		var problem: String = SaveStore.save_park(park, _save_slot)
		if problem != "":
			_add_problem("save", park.clock.tick, "save", "saving the park at the end failed: " + problem)
	return _report(park)


func _new_bot() -> RefCounted:
	var bot: RefCounted = CareBot.new() if _care else (ProsperBot.new() if _prosper else PlayBot.new())
	bot.park_seed = _seed
	return bot


## Plays count ticks: the bot acts at the start of every game day, then the tick.
func _step(park: Park, count: int) -> void:
	for i: int in count:
		var t: int = park.clock.tick
		if t % DAY == 0:
			var a: int = Time.get_ticks_usec()
			_bot.act(park)
			_month_bot_ms += float(Time.get_ticks_usec() - a) / 1000.0
		if _probe and not park.probe.is_valid():
			_parts.resize(Park.PROBE_PARTS.size())
			_tick_parts.resize(Park.PROBE_PARTS.size())
			_worst_parts.resize(Park.PROBE_PARTS.size())
			park.probe = _lap
		var b: int = Time.get_ticks_usec()
		_last = b
		park.tick()
		var ms: float = float(Time.get_ticks_usec() - b) / 1000.0
		_month_ms += ms
		_month_ticks += 1
		if ms > _max_tick_ms:
			_max_tick_ms = ms
			_max_tick_at = park.clock.tick
			_worst_parts = _tick_parts.duplicate()
		if ms > TICK_MS_SPIKE:
			_spikes += 1
		if _other_park != null:
			if _other_park.clock.tick % DAY == 0:
				_other.act(_other_park)
			_other_park.tick()
		if park.clock.tick % DAY == 0:
			_day_end(park)


func _day_end(park: Park) -> void:
	for event: Dictionary in park.events.drain():
		var kind: String = str(event.get("kind", "?"))
		_event_counts[kind] = _event_counts.get(kind, 0) + 1
	if _other_park != null:
		_other_park.events.drain()
	_watch.sample(park)
	if _other_park != null and park.clock.tick >= _other_until:
		_compare_copy(park)


# Save, load and go on --------------------------------------------------------------------

## On a few days, chosen from the seed and the month, saves the park to a file,
## loads it, and runs the loaded copy beside the original for two game days.
func _maybe_resume(park: Park) -> void:
	if not _resume_checks or _other_park != null or park.clock.tick % DAY != 0:
		return
	var d: int = park.clock.day_count()
	if _bot._h(d, 7, 991) % 40 != 0 and not (d == 3 and _stop_tick < 0):
		return
	var problem: String = SaveStore.save_park(park, _slot)
	if problem != "":
		_add_problem("save", park.clock.tick, "save", "save_park said: " + problem)
		return
	var size: int = FileAccess.get_file_as_bytes(SaveStore.PARKS_DIR.path_join(_slot + ".json")).size()
	var loaded: Park = SaveStore.load_park(_slot, ParkSetup.library())
	if loaded == null:
		_add_problem("load", park.clock.tick, "load", "load_park failed on a save of tick %d: %s" % [park.clock.tick, SaveStore.last_error])
		return
	var a: String = SaveStore.state_hash(park)
	var b: String = SaveStore.state_hash(loaded)
	if a != b:
		_add_problem("hash_after_load", park.clock.tick, "load", "the loaded park hashes differently right after load (first difference: %s)" % _first_difference(park, loaded))
		return
	_other_park = loaded
	_other = _new_bot()
	_other_until = park.clock.tick + RESUME_DAYS * DAY
	_resumes.append("tick %d (%d KB)" % [park.clock.tick, size / 1024])


func _compare_copy(park: Park) -> void:
	var a: String = SaveStore.state_hash(park)
	var b: String = SaveStore.state_hash(_other_park)
	if a != b:
		_add_problem("hash_after_play", park.clock.tick, "continuation", "saved at tick %d, loaded, and both played %d days: the loaded park drifted (first difference: %s)" % [_other_until - RESUME_DAYS * DAY, RESUME_DAYS, _first_difference(park, _other_park)])
	_other_park = null
	_other = null
	_other_until = -1


## Names the top level parts of the save that differ.
func _first_difference(a: Park, b: Park) -> String:
	var da: Dictionary = SaveStore.park_to_dict(a)
	var db: Dictionary = SaveStore.park_to_dict(b)
	var keys: Array = da.keys()
	keys.sort()
	var out: PackedStringArray = PackedStringArray()
	for key: String in keys:
		if JSON.stringify(da[key], "", true, true) != JSON.stringify(db.get(key), "", true, true):
			out.append(key)
	return ", ".join(out)


# Every month ------------------------------------------------------------------------------

func _on_month(park: Park) -> void:
	var mem: float = float(OS.get_static_memory_usage()) / 1048576.0
	var t0: int = Time.get_ticks_usec()
	var problem: String = SaveStore.save_park(park, _slot)
	var save_s: float = float(Time.get_ticks_usec() - t0) / 1000000.0
	var save_kb: int = 0
	if problem == "":
		save_kb = FileAccess.get_file_as_bytes(SaveStore.PARKS_DIR.path_join(_slot + ".json")).size() / 1024
	else:
		_add_problem("save", park.clock.tick, "save", "save_park said: " + problem)
	# Load what was just saved: the loaded park must hash like the one in play.
	var load_s: float = 0.0
	var state_hash: String = SaveStore.state_hash(park)
	if problem == "":
		var t1: int = Time.get_ticks_usec()
		var again: Park = SaveStore.load_park(_slot, ParkSetup.library())
		load_s = float(Time.get_ticks_usec() - t1) / 1000000.0
		if again == null:
			_add_problem("load", park.clock.tick, "load", "load_park failed on the save of the month end: " + SaveStore.last_error)
		elif SaveStore.state_hash(again) != state_hash:
			_add_problem("hash_after_load", park.clock.tick, "month_load:%d" % park.clock.tick, "the park loaded from the save of this month end hashes differently (first difference: %s)" % _first_difference(park, again))
		if load_s > SAVE_SECONDS:
			_add_problem("slow_load", park.clock.tick, "load", "loading took %.2f s (budget %.0f s)" % [load_s, SAVE_SECONDS])
	if _hashes:
		print("HASH tick=%d hash=%s guests=%d rides=%d cash=%d save_s=%.2f load_s=%.2f" % [park.clock.tick, state_hash, park.guests.in_park, park.rides.ids.size(), park.finance.cash, save_s, load_s])
	if save_s > SAVE_SECONDS:
		_add_problem("slow_save", park.clock.tick, "save", "saving took %.2f s (budget %.0f s)" % [save_s, SAVE_SECONDS])
	var ticks: int = maxi(1, _month_ticks)
	var avg: float = _month_ms / float(ticks)
	var open_rides: int = 0
	var tracked: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.state == Ride.State.OPEN:
			open_rides += 1
		if r.is_tracked():
			tracked += 1
	var row: Dictionary = {
		"date": "y%d m%d" % [park.clock.year(), park.clock.month() + 1], "tick": park.clock.tick,
		"guests": park.guests.in_park, "cash": park.finance.cash, "loan": park.finance.loan,
		"rides": park.rides.ids.size(), "open": open_rides, "tracked": tracked, "stalls": park.stalls.ids.size(),
		"staff": park.staff.ids.size(), "paths": park.world.paths.ids.size(), "rating": park.rating.value,
		"mem": mem, "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "save_kb": save_kb, "save_s": save_s, "load_s": load_s,
		"ms": avg, "bot_ms": _month_bot_ms / float(ticks) * float(DAY), "log": park.command_log.size(),
	}
	_rows.append(row)
	# A park whose cash stays below zero is a problem even when no rule ends the game (the park is lost
	# after three months, and a soak goes on playing). Six month ends in a row is a long time.
	if park.finance.enabled and park.finance.negative_month_ends >= NEGATIVE_MONTHS:
		_add_problem("cash_below_zero", park.clock.tick, "cash", "cash was below zero at the end of %d months in a row (now $%d, loan $%d, %d rides, %d guests)" % [park.finance.negative_month_ends, park.finance.cash / 100, park.finance.loan / 100, park.rides.ids.size(), park.guests.in_park])
	if avg > TICK_MS_BUDGET:
		_add_problem("slow_tick", park.clock.tick, "tick_time:%d" % _rows.size(), "the month ended at %s averaged %.2f ms a tick (budget %.1f ms), the slowest tick %.1f ms at tick %d" % [row["date"], avg, TICK_MS_BUDGET, _max_tick_ms, _max_tick_at])
	if _probe and not _quiet:
		print("    parts of a tick, mean ms: ", _parts_line(ticks), " | slowest tick so far (%.1f ms at tick %d): %s" % [_max_tick_ms, _max_tick_at, _worst_line()])
	_month_ms = 0.0
	_month_bot_ms = 0.0
	_month_ticks = 0
	if _rows.size() % 3 == 0:
		var bad: String = SaveStore.find_bad_value(SaveStore.park_to_dict(park), "")
		if bad != "":
			_add_problem("nan", park.clock.tick, "save_scan", "the saved form holds a value that is not allowed: " + bad)
	if not _quiet:
		print("%s: guests %d, cash %s, rides %d (%d open), memory %.1f MB, save %d KB, %.2f ms a tick, bot %.0f ms a day" % [
			row["date"], row["guests"], PlayBot.money(int(row["cash"])), row["rides"], row["open"], mem, save_kb, avg, row["bot_ms"]])


## Called by Park.probe after part i of a tick.
func _lap(i: int) -> void:
	var t: int = Time.get_ticks_usec()
	_tick_parts[i] = t - _last
	_parts[i] += t - _last
	_last = t


## One line: the mean of each part of a tick this month, in ms.
func _parts_line(ticks: int) -> String:
	var out: PackedStringArray = PackedStringArray()
	for i: int in _parts.size():
		out.append("%s %.2f" % [Park.PROBE_PARTS[i], float(_parts[i]) / 1000.0 / float(ticks)])
		_parts[i] = 0
	return ", ".join(out)


func _worst_line() -> String:
	var out: PackedStringArray = PackedStringArray()
	for i: int in _worst_parts.size():
		out.append("%s %.1f" % [Park.PROBE_PARTS[i], float(_worst_parts[i]) / 1000.0])
	return ", ".join(out)


## Compares memory and file size over the run, once it is over.
func _finish_checks(park: Park) -> void:
	if _rows.size() >= 6:
		var third: int = _rows.size() / 3
		var early: Dictionary = _rows[_rows.size() - 1 - third * 2]
		var mid: Dictionary = _rows[_rows.size() - 1 - third]
		var last: Dictionary = _rows[_rows.size() - 1]
		var grew_a: float = float(mid["mem"]) - float(early["mem"])
		var grew_b: float = float(last["mem"]) - float(mid["mem"])
		if grew_a > 5.0 and grew_b > 5.0 and float(last["mem"]) - float(early["mem"]) > MEMORY_GROWTH_MB and float(last["guests"]) < float(early["guests"]) * 1.5:
			_add_problem("memory", park.clock.tick, "memory", "memory grew %.1f MB then %.1f MB over the last two thirds of the run while guests went from %d to %d" % [grew_a, grew_b, early["guests"], last["guests"]])
		var kb_early: int = int(mid["save_kb"])
		var kb_last: int = int(last["save_kb"])
		if kb_early > 0 and kb_last * 100 > kb_early * (100 + SAVE_GROWTH_PERCENT) and int(last["guests"]) <= int(mid["guests"]) + 20 and int(last["rides"]) <= int(mid["rides"]) + 1:
			_add_problem("save_size", park.clock.tick, "save_size", "the save grew from %d KB to %d KB over the last third of the run with no more guests or rides" % [kb_early, kb_last])
	_watch.sample(park)


func _add_problem(kind: String, tick: int, ids: String, text: String) -> void:
	_watch.add(kind, tick, ids, text)


# The end ---------------------------------------------------------------------------------------

func _print_inspect(park: Park) -> void:
	for item: String in _inspect:
		var kind: String = item.get_slice(":", 0)
		var id: int = int(item.get_slice(":", 1))
		var obj: Object = null
		match kind:
			"guest":
				obj = park.guests.guest(id)
			"ride":
				obj = park.rides.ride(id)
			"staff":
				obj = park.staff.member(id)
			"stall":
				obj = park.stalls.stall(id)
		if obj == null:
			print("%s %d: not there at tick %d" % [kind, id, park.clock.tick])
			continue
		print("%s %d at tick %d:" % [kind, id, park.clock.tick])
		for prop: Dictionary in obj.get_property_list():
			if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
				var value: String = str(obj.get(str(prop["name"])))
				print("  %s = %s" % [prop["name"], value.left(160)])


func _report(park: Park) -> int:
	_problems = _watch.problems.duplicate()
	for line: String in _script_errors:
		_problems.append({"kind": "script_error", "tick": park.clock.tick, "ids": "script", "text": line})
	var outcome: String = ["playing", "won", "lost"][int(park.scenario.outcome)]
	var fails: int = _problems.size()
	var info: Dictionary = {
		"scenario": _scenario, "seed": _seed, "months": _months, "start_tick": _start_tick, "end_tick": park.clock.tick,
		"seconds": _seconds_total, "problems": _problems, "repeats": _watch.repeats, "rows": _rows,
		"events": _event_counts, "resumes": _resumes, "bot": _bot, "outcome": outcome,
		"watch": _watch, "max_tick_ms": _max_tick_ms, "max_tick_at": _max_tick_at, "spikes": _spikes,
		"other_errors": _other_errors, "final": ParkSetup.line(park), "load": _load_slot != "",
	}
	for p: Dictionary in _problems:
		print("PROBLEM [%s] park=%s seed=%d tick=%d ids=%s: %s" % [p["kind"], _scenario, _seed, int(p["tick"]), p["ids"], p["text"]])
		print("  again: " + _repro(int(p["tick"]), str(p["ids"])))
	if _stop_tick < 0:
		var path: String = Report.write(info, _repro(park.clock.tick, ""))
		if path != "":
			print("report: " + path)
	print("RESULT park=%s seed=%d ticks=%d..%d (%.0f s, %.2f ms a tick) problems=%d outcome=%s guests=%d cash=%d rides=%d" % [
		_scenario, _seed, _start_tick, park.clock.tick, _seconds_total, _month_avg_ms(), fails, outcome, park.guests.in_park, park.finance.cash, park.rides.ids.size()])
	return 0 if fails == 0 else 1


func _month_avg_ms() -> float:
	if _rows.is_empty():
		return 0.0
	var sum: float = 0.0
	for row: Dictionary in _rows:
		sum += float(row["ms"])
	return sum / float(_rows.size())
