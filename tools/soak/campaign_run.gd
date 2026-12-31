# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Plays campaign parks toward their goals with a bot and prints one line a
## month: guests, rating, cash, loan, rides, profit and the parts of the goal.
## A park stops at a win, a loss or the deadline plus two months, and ends with
## a line "END outcome=won|lost|playing month=N of D reason=...".
##
##   bash scripts/cpu.sh 5400 --path . --script res://tools/soak/campaign_run.gd -- --scenario=s09_windmill_ridge,s10_lantern_bay_boardwalk --seed=1 [--bot=goal|rush|thrifty|care|sensible] [--ledger] [--start-rides=N] [--log=PREFIX] [--months=N] [--until=N] [--load=SLOT] [--save=SLOT] [--seconds=N]
##
## --scenario takes one park or a comma list, played one after the other in one
## process (one place in the waiting line of scripts/cpu.sh for many parks).
## --log=PREFIX also writes every line to PREFIX-<park>-s<seed>-<bot>.txt and
## flushes it, so a run cut by its time limit leaves its lines.
## --until=N plays until N months have passed since the start of the park (the
## default is the deadline plus 2), and --months=N plays N months from here.
## --save=SLOT keeps the park at every year end and at the end; --load=SLOT goes
## on from it. --seconds=N stops after N seconds of real time, saves, prints
## PAUSED and exits with code 3, so one park can go on in pieces of under two
## minutes (tools/soak/campaign_batch.sh).
## The bot sees only what a player sees (the park through its commands and panels).

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const GoalBot: GDScript = preload("res://tools/bot/goal_bot.gd")
const ThriftyBot: GDScript = preload("res://tools/bot/thrifty_bot.gd")
const CareBot: GDScript = preload("res://tools/bot/care_bot.gd")
const SensibleBot: GDScript = preload("res://tools/bot/sensible_bot.gd")
const INCOME: PackedStringArray = ["L10", "L11", "L12", "L13", "L14"]
const COSTS: PackedStringArray = ["L25", "L26", "L27", "L28", "L29", "L30", "L31", "L32", "L33", "L34"]
const MONTH: int = SimClock.TICKS_PER_MONTH
const DAY: int = SimClock.TICKS_PER_DAY

var _file: FileAccess = null
## --ledger: a second line a month with every ledger line that moved.
var _ledger: bool = false
## What the park had at the last month: researched items and the coasters that stand (for the log lines).
var _seen_research: int = 0
var _seen_coasters: String = ""
## --start-rides=N: the thrifty bot builds N rides before it goes one at a time.
var _start_rides: int = 0


func _init() -> void:
	var scenarios: PackedStringArray = PackedStringArray(["clover_meadow_slice"])
	var seed_value: int = 1
	var months: int = -1
	var bot_name: String = "goal"
	var load_slot: String = ""
	var save_slot: String = ""
	var seconds: int = 0
	var until: int = -1
	var log_prefix: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenarios = arg.get_slice("=", 1).split(",", false)
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
		elif arg.begins_with("--months="):
			months = int(arg.get_slice("=", 1))
		elif arg.begins_with("--bot="):
			bot_name = arg.get_slice("=", 1)
		elif arg.begins_with("--load="):
			load_slot = arg.get_slice("=", 1)
		elif arg.begins_with("--save="):
			save_slot = arg.get_slice("=", 1)
		elif arg.begins_with("--until="):
			until = int(arg.get_slice("=", 1))
		elif arg.begins_with("--seconds="):
			seconds = int(arg.get_slice("=", 1))
		elif arg.begins_with("--start-rides="):
			_start_rides = int(arg.get_slice("=", 1))
		elif arg == "--ledger":
			_ledger = true
		elif arg.begins_with("--log="):
			log_prefix = arg.substr(6)
	var code: int = 0
	for scenario: String in scenarios:
		if log_prefix != "":
			_file = FileAccess.open("%s-%s-s%d-%s.txt" % [log_prefix, scenario, seed_value, bot_name], FileAccess.WRITE)
		SaveStore.use_dev_folder("qa_campaign_%s_%d_%s" % [scenario.left(24), seed_value, bot_name])
		code = _play(scenario, seed_value, bot_name, months, until, load_slot, save_slot, seconds)
		if _file != null:
			_file.close()
			_file = null
		if code == 3:
			break
	quit(code)


## Prints a line and writes it to the log file, flushed.
func _say(text: String) -> void:
	print(text)
	if _file != null:
		_file.store_line(text)
		_file.flush()


## Plays one park. Returns 0 at the end of the park, 2 when it cannot start, 3 when
## the run paused itself.
func _play(scenario: String, seed_value: int, bot_name: String, months_in: int, until: int, load_slot: String, save_slot: String, seconds: int) -> int:
	var months: int = months_in
	var park: Park
	if load_slot != "":
		park = SaveStore.load_park(load_slot, ParkSetup.library())
	else:
		park = ParkSetup.new_park(seed_value, scenario)
	if park == null:
		_say("could not start: " + SaveStore.last_error)
		return 2
	var bot: RefCounted
	match bot_name:
		"care":
			bot = CareBot.new()
		"sensible":
			bot = SensibleBot.new()
		"rush":
			bot = GoalBot.new()
			bot.rush = true
		"thrifty":
			bot = ThriftyBot.new()
		_:
			bot = GoalBot.new()
	bot.park_seed = seed_value
	if _start_rides > 0 and "start_rides" in bot:
		bot.start_rides = _start_rides
	var o: Dictionary = park.scenario.def.objective
	var deadline: int = int(o.get("deadline_months", 0))
	if until >= 0:
		months = until - park.clock.month_count()
	elif months < 0:
		months = (deadline if deadline > 0 else 60) + 2 - park.clock.month_count()
	if load_slot == "":
		_say("%s seed %d bot %s: cash $%d, loan $%d of $%d, goal %s" % [scenario, seed_value, bot_name, park.finance.cash / 100,
			park.finance.loan / 100, park.finance.max_loan / 100, JSON.stringify(o)])
	var end: int = park.clock.tick + months * MONTH
	var started: int = Time.get_ticks_msec()
	var cmds_day1: int = -1
	while park.clock.tick < end:
		bot.act(park)
		park.tick()
		if cmds_day1 < 0 and park.clock.tick >= DAY:
			cmds_day1 = int(bot.commands_sent)
		if park.clock.tick % DAY == 0:
			park.events.drain()
		if park.clock.tick % MONTH == 0:
			_month(park)
			_notes(park)
			if park.clock.month_count() % 6 == 0 and "gave_up_why" in bot:
				_say("   gave up: " + str(bot.gave_up_why))
			if park.clock.month_count() % 12 == 0 and save_slot != "" and park.scenario.outcome == ScenarioState.Outcome.PLAYING:
				SaveStore.save_park(park, save_slot)
		if park.scenario.outcome != ScenarioState.Outcome.PLAYING:
			break
		if seconds > 0 and park.clock.tick % DAY == 0 and Time.get_ticks_msec() - started > seconds * 1000 and save_slot != "":
			_say("PAUSED month=%d" % park.clock.month_count())
			SaveStore.save_park(park, save_slot)
			return 3
	if "gave_up_why" in bot:
		_say("gave up: %s built: %s" % [str(bot.gave_up_why), str(bot.built)])
	var out_name: String = ["playing", "won", "lost"][int(park.scenario.outcome)]
	_say("END outcome=%s month=%d of %d reason=%s cash=$%d guests=%d rating=%d rides=%d commands_day1=%d commands_after_day1=%d" % [out_name, park.clock.month_count(), deadline,
		park.scenario.lost_reason, park.finance.cash / 100, park.guests.in_park, park.rating.value, park.rides.ids.size(), maxi(cmds_day1, 0), int(bot.commands_sent) - maxi(cmds_day1, 0)])
	if save_slot != "" and park.scenario.outcome == ScenarioState.Outcome.PLAYING:
		SaveStore.save_park(park, save_slot)
	return 0


## One line when something new was researched, one when the coasters of the park change: the type and the design.
func _notes(park: Park) -> void:
	if park.research.done.size() > _seen_research:
		var fresh: PackedStringArray = PackedStringArray()
		for i: int in range(_seen_research, park.research.done.size()):
			fresh.append(park.research.done[i])
		_seen_research = park.research.done.size()
		_say("   research m%d: %s" % [park.clock.month_count(), ", ".join(fresh)])
	var names: PackedStringArray = PackedStringArray()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.is_tracked() and r.def != null and r.def.category == "coaster":
			names.append("%s (%s, E%.2f, %s, trains %d of %d, %d on the track, %d cars, %d cycles, laps %s)" % [r.def.id, r.name, float(r.excitement) / 100.0, "open" if r.state == Ride.State.OPEN else "not open", r.track.train_count, r.track.max_trains(), r.track.trains.size(), r.track.cars, r.cycles_total, _laps(r)])
	names.sort()
	var line: String = "; ".join(names)
	if line != _seen_coasters:
		_seen_coasters = line
		_say("   coasters m%d: %s" % [park.clock.month_count(), line])


## The laps each train of a tracked ride has run, like "12 and 11": proof that every train runs.
func _laps(r: Ride) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for t: TrackTrain in r.track.trains:
		parts.append(str(t.laps))
	return " and ".join(parts)


func _month(park: Park) -> void:
	var t: Dictionary = park.finance.month_totals(1)
	var income: int = 0
	for k: String in INCOME:
		income += int(t.get(k, 0))
	var costs: int = 0
	for k: String in COSTS:
		costs += -int(t.get(k, 0))
	var open_rides: int = 0
	var coasters: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.state == Ride.State.OPEN:
			open_rides += 1
			if r.def.category == "coaster":
				coasters += 1
	var parts: Array[Dictionary] = Objectives.objective_parts(park, park.scenario.def, park.scenario.def.objective, park.scenario.rescue_streak)
	var goal: PackedStringArray = PackedStringArray()
	for p: Dictionary in parts:
		var now: int = int(p["now"])
		var target: int = int(p["target"])
		if str(p["unit"]) == "money":
			goal.append("$%d/$%d" % [now / 100, target / 100])
		else:
			goal.append("%d/%d %s" % [now, target, str(p["unit"])])
	_say("m%d (y%d m%d): guests %d (came %d), rating %d, cash $%d, loan $%d, rides %d open of %d (%d coasters), stalls %d, staff %d, income $%d (ride tickets $%d), costs $%d, profit $%d, value $%d, goal %s" % [
		park.clock.month_count(), park.clock.year(), park.clock.month() + 1, park.guests.in_park, park.guests.arrivals_last_month, park.rating.value,
		park.finance.cash / 100, park.finance.loan / 100, open_rides, park.rides.ids.size(), coasters, park.stalls.ids.size(), park.staff.ids.size(),
		income / 100, int(t.get("L11", 0)) / 100, costs / 100, (income - costs) / 100, ParkHistory.park_value(park) / 100, " ".join(goal)])
	if _ledger:
		var lines: PackedStringArray = PackedStringArray()
		for category: String in Finance.CATEGORIES:
			var amount: int = int(t.get(category, 0))
			if amount != 0:
				lines.append("%s %d" % [category, amount / 100])
		_say("   ledger m%d: %s" % [park.clock.month_count(), ", ".join(lines)])
