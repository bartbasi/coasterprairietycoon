# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The rule for every goal line: a player who reads it and does it is better off, and
## every claim in it is true at that moment. A bot plays each of the 20 parks and the
## claims of each line it is shown are worked out again from the park.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Base: GDScript = preload("res://tests/tools/test_next_step.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Short: GDScript = preload("res://tests/tools/test_track_short_block.gd")

## Game days the bot plays in each park.
const DAYS: int = 70

var _defs: DefLibrary


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	GoalStep.reset()
	NextStep.reset_search()


## The claims of a line worked out again, each from the park alone. "" when all hold.
func recheck(park: Park, line: Dictionary) -> String:
	var held: String = GoalStep.holds(park, line)
	if not held.is_empty():
		return "holds: " + held
	var text: String = str(line["text"])
	if text.contains("%"):
		return "a format left in: " + text
	for fact: Variant in line.get("facts", []):
		var a: Array = fact as Array
		match str(a[0]):
			"price":
				var r: Ride = park.rides.ride(int(a[1]))
				if not text.contains(ToolText.money(r.price)) or not text.contains(ToolText.money(park.rides.suggested_price(park, r))):
					return "price words: " + text
				if r.price * 10 >= park.rides.suggested_price(park, r) * 8:
					return "the ride is not under what guests like: " + text
			"loan":
				var f: Finance = park.finance
				var earned: int = f.profit_of(f.current_month - 1)
				if not text.contains(ToolText.money(earned)) or not text.contains(ToolText.money(Finance.monthly_interest(int(a[1]), f.loan_rate))):
					return "loan words: " + text
				if f.cash >= int(a[5]) + GoalStep.SPARE_CENTS:
					return "the cash is there: " + text
			"best":
				var b: Ride = park.rides.ride(int(a[1]))
				if text.begins_with("Your best coaster is") and not text.contains("%.1f" % (b.excitement / 100.0)):
					return "excitement words: " + text
			"cash_below":
				if park.finance.cash >= int(a[1]):
					return "cash is not below: " + text
	return ""


func _bot_place(park: Park, base: Variant, def_id: String) -> void:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	if gate == null or not park.defs.rides.has(def_id):
		return
	for r: int in range(3, 12):
		for dy: int in range(-r, r + 1):
			for dx: int in [-r, r]:
				for at: Vector2i in [gate.tile + Vector2i(dx, dy), gate.tile + Vector2i(dy, dx)]:
					var made: Ride = base._try(def_id, at)
					if made != null:
						park.execute(RideArea.ride_open(made.id))
						return


func _play(scenario: String) -> Dictionary:
	var park: Park = Park.new(_defs, 5)
	park.scenario.start(park, _defs.scenarios.get(scenario))
	var rig: Variant = Rig.new(park)
	var base: Variant = Base.new()
	base.park = park
	base.host = rig.host
	GoalStep.reset()
	var shown: int = 0
	var bad: PackedStringArray = PackedStringArray()
	var ids: PackedStringArray = PackedStringArray()
	for day: int in DAYS:
		for i: int in SimClock.TICKS_PER_DAY:
			park.tick()
		var steps: Array[Dictionary] = NextStep.all(park)
		var line: Dictionary = GoalStep.step(park)
		if not line.is_empty():
			shown += 1
			if not ids.has(str(line["id"])):
				ids.append(str(line["id"]))
			var wrong: String = recheck(park, line)
			if not wrong.is_empty():
				bad.append("%s day %d: %s" % [scenario, day, wrong])
		# The bot does what the first lit step says.
		for step: Dictionary in steps:
			var action: String = str(step["action"])
			if action == "place_ride":
				_bot_place(park, base, str(step["def"]))
				break
			elif ["hire", "place", "place_item", "set_price", "open"].has(action):
				NextStep.act(step, rig.host)
				if not rig.host.tool_name().is_empty():
					rig.host.close_tool()
				break
	rig.free_all()
	return {"shown": shown, "bad": bad, "ids": ids}


func test_every_goal_line_a_bot_is_shown_in_twenty_parks_is_true() -> void:
	var ids: Array = _defs.scenarios.keys()
	ids.sort()
	var lines: int = 0
	var kinds: PackedStringArray = PackedStringArray()
	for id: Variant in ids:
		var got: Dictionary = _play(str(id))
		lines += int(got["shown"])
		for kind: String in got["ids"]:
			if not kinds.has(kind):
				kinds.append(kind)
		for message: String in got["bad"]:
			fail(message)
	print("CLAIMS goal lines shown %d, kinds %s" % [lines, str(kinds)])
	assert_true(lines > 0, "the bot saw goal lines")
