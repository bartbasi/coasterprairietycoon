# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Why does a park left alone get fewer arrivals? Plays a campaign park with a bot, samples every game
## day the numbers that make the arrival rate (GuestStore._compute_rate) and prints one line a month with
## their means, plus the rating parts and the rides. Lines start with "DK|".
##
##   BATCH_OFF=1 bash scripts/cpu.sh 900 --headless --path . --script res://tools/soak/ninth_decay.gd -- --scenario=s02_brookside --bot=sensible --seed=1 [--months=12]
##
## Columns: came (arrivals last month), in_park, cap (park_capacity), then the factors in thousandths as the
## means of the days of the month: f_rating, f_season, f_weather, f_market, f_awards, f_crash, f_night,
## the crowd multiplier (1000, 500 when in_park > cap, 200 when above 1.5 cap) and the rate.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const GoalBot: GDScript = preload("res://tools/bot/goal_bot.gd")
const ThriftyBot: GDScript = preload("res://tools/bot/thrifty_bot.gd")
const CareBot: GDScript = preload("res://tools/bot/care_bot.gd")
const SensibleBot: GDScript = preload("res://tools/bot/sensible_bot.gd")
const MONTH: int = SimClock.TICKS_PER_MONTH
const DAY: int = SimClock.TICKS_PER_DAY

var _sum: Dictionary = {}
var _days: int = 0
## The events of the month by kind: what the game said (toasts and news come from these).
var _kinds: Dictionary = {}


func _init() -> void:
	var scenario: String = "s02_brookside"
	var seed_value: int = 1
	var months: int = 12
	var bot_name: String = "sensible"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
		elif arg.begins_with("--months="):
			months = int(arg.get_slice("=", 1))
		elif arg.begins_with("--bot="):
			bot_name = arg.get_slice("=", 1)
	SaveStore.use_dev_folder("qa_decay_%s_%d_%s" % [scenario.left(12), seed_value, bot_name])
	var park: Park = ParkSetup.new_park(seed_value, scenario)
	if park == null:
		print("DK| could not start")
		quit(2)
		return
	var bot: RefCounted
	match bot_name:
		"care":
			bot = CareBot.new()
		"sensible":
			bot = SensibleBot.new()
		"thrifty":
			bot = ThriftyBot.new()
		_:
			bot = GoalBot.new()
	bot.park_seed = seed_value
	print("DK| %s seed %d bot %s" % [scenario, seed_value, bot_name])
	var end: int = park.clock.tick + months * MONTH
	while park.clock.tick < end:
		bot.act(park)
		park.tick()
		if park.clock.tick % DAY == 0:
			for e: Dictionary in park.events.drain():
				var kind: String = str(e.get("kind", ""))
				_kinds[kind] = int(_kinds.get(kind, 0)) + 1
			_sample(park)
		if park.clock.tick % MONTH == 0:
			_month(park)
		if park.scenario.outcome != ScenarioState.Outcome.PLAYING:
			print("DK| outcome %d at month %d" % [int(park.scenario.outcome), park.clock.month_count()])
			break
	quit(0)


func _add(key: String, value: int) -> void:
	_sum[key] = int(_sum.get(key, 0)) + value


func _sample(park: Park) -> void:
	var g: GuestStore = park.guests
	var cap: int = g.park_capacity(park)
	_days += 1
	_add("cap", cap)
	_add("in_park", g.in_park)
	_add("f_rating", park.rating.f_rating())
	_add("f_season", park.weather.f_season(park))
	_add("f_weather", park.weather.f_weather())
	_add("f_market", park.marketing.f_market())
	_add("f_awards", park.rating.f_awards())
	_add("f_crash", park.rating.f_crash(park))
	_add("f_night", park.day_night.f_night(park))
	var crowd: int = 1000
	if g.in_park * 2 > cap * 3:
		crowd = 200
	elif g.in_park > cap:
		crowd = 500
	_add("crowd", crowd)
	_add("rate", g.arrival_rate)
	var open_n: int = 0
	var broken: int = 0
	var young: int = 0
	var age: int = 0
	var exc: int = 0
	var appeal: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		age += r.age_months(park.clock.tick)
		if r.state == Ride.State.OPEN:
			open_n += 1
			exc += r.excitement
			appeal += park.rides.appeal(park, r)
			if r.age_months(park.clock.tick) < 3:
				young += 1
		elif r.state == Ride.State.BROKEN:
			broken += 1
	_add("open", open_n)
	_add("broken", broken)
	_add("young", young)
	_add("exc", exc)
	_add("appeal", appeal)
	_add("age", age)
	_add("rides", park.rides.ids.size())
	_add("happy", _mean_happiness(g))
	_add("temp", park.weather.temperature)


func _mean_happiness(g: GuestStore) -> int:
	var sum: int = 0
	var n: int = 0
	for id: int in g.ids:
		var guest: Guest = g.by_id.get(id)
		if guest != null:
			sum += guest.happiness
			n += 1
	return sum / maxi(1, n) / GuestStore.K


func _awards(park: Park) -> String:
	var names: PackedStringArray = PackedStringArray()
	for a: Dictionary in park.rating.held():
		names.append(str(a["name"]))
	return ",".join(names) if not names.is_empty() else "none"


func _mean(key: String) -> int:
	return int(_sum.get(key, 0)) / maxi(1, _days)


func _month(park: Park) -> void:
	var p: PackedInt32Array = park.rating.parts
	var rides_n: int = maxi(1, _mean("rides"))
	print("DK| m%d cal%d came %d in_park %d cap %d | f_rating %d f_season %d f_weather %d f_market %d f_awards %d f_crash %d f_night %d crowd %d | rate %d | rating %d parts H%d Q%d V%d C%d R%d S%d F%d | rides %d open %d broken %d young %d avg_age %d mo, mean excitement %.2f appeal %.2f | happy %d temp %d | staff %d | awards %s | cash $%d" % [
		park.clock.month_count(), park.clock.month() + 1, park.guests.arrivals_last_month, park.guests.in_park, _mean("cap"),
		_mean("f_rating"), _mean("f_season"), _mean("f_weather"), _mean("f_market"), _mean("f_awards"), _mean("f_crash"), _mean("f_night"), _mean("crowd"),
		_mean("rate"), park.rating.value, p[0], p[1], p[2], p[3], p[4], p[5], p[6],
		_mean("rides"), _mean("open"), _mean("broken"), _mean("young"), _mean("age") / rides_n,
		float(_mean("exc")) / float(maxi(1, _mean("open"))) / 100.0, float(_mean("appeal")) / float(maxi(1, _mean("open"))) / 100.0,
		_mean("happy"), _mean("temp"), park.staff.ids.size(), _awards(park), park.finance.cash / 100])
	var said: PackedStringArray = PackedStringArray()
	var keys: Array = _kinds.keys()
	keys.sort()
	for k: String in keys:
		if not (k.begins_with("guest.") or k.begins_with("core.") or k.begins_with("ride.breakdown") or k.begins_with("ride.fixed")):
			said.append("%s x%d" % [k, int(_kinds[k])])
	var thoughts: PackedStringArray = PackedStringArray()
	for row: Dictionary in park.guests.thought_summary(park).slice(0, 4):
		thoughts.append("%s (%d)" % [str(row["text"]), int(row["count"])])
	print("DK|   m%d events: %s | guests think: %s" % [park.clock.month_count(), ", ".join(said), " / ".join(thoughts)])
	_kinds.clear()
	_sum.clear()
	_days = 0
