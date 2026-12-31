# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A running park keeps the rules it started with, unless the new ones only
## help (ScenarioRules, BetaRules).

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _goal(target: int, deadline: int = 20) -> Dictionary:
	return {"kind": "guests", "target": target, "deadline_months": deadline, "text": "Guests."}


func _def(goal: Dictionary) -> ScenarioDef:
	var d: ScenarioDef = ScenarioDef.new()
	d.id = "test"
	d.objective = goal
	d.available = PackedStringArray(["carousel", "burger_stall"])
	d.research = PackedStringArray(["big_wheel"])
	return d


func test_a_goal_only_gets_easier() -> void:
	assert_true(ScenarioRules.objective_helps(_goal(450), _goal(400)), "a lower target")
	assert_true(ScenarioRules.objective_helps(_goal(450), _goal(450)), "the same")
	assert_false(ScenarioRules.objective_helps(_goal(400), _goal(450)), "a higher target")
	assert_true(ScenarioRules.objective_helps(_goal(450, 20), _goal(450, 30)), "a later deadline")
	assert_false(ScenarioRules.objective_helps(_goal(450, 20), _goal(450, 10)), "an earlier deadline")
	assert_true(ScenarioRules.objective_helps(_goal(450, 20), _goal(450, 0)), "no deadline")
	assert_false(ScenarioRules.objective_helps(_goal(450, 0), _goal(450, 20)), "a deadline where there was none")
	var with_rating: Dictionary = _goal(400)
	with_rating["rating"] = 600
	assert_false(ScenarioRules.objective_helps(_goal(450), with_rating), "a new condition")
	assert_true(ScenarioRules.objective_helps(with_rating, _goal(400)), "a condition dropped")
	assert_false(ScenarioRules.objective_helps(_goal(450), {"kind": "park_value", "target": 100}), "another kind")
	assert_false(ScenarioRules.objective_helps({}, _goal(10)), "a goal where there was none")
	var different: Dictionary = {"kind": "coasters", "target": 2, "different": true}
	assert_false(ScenarioRules.objective_helps({"kind": "coasters", "target": 2}, different), "all different types")
	assert_true(ScenarioRules.objective_helps(different, {"kind": "coasters", "target": 2}))


func test_merge_keeps_what_was_promised_and_takes_what_helps() -> void:
	var today: ScenarioDef = _def(_goal(400))
	today.groups = true
	today.guest_limit = 1500
	today.available = PackedStringArray(["carousel", "theme_fairground"])
	today.research = PackedStringArray(["burger_stall", "big_wheel", "monorail"])
	today.milestones.assign([{"kind": "open_rides", "target": 3, "text": "Open 3 rides."}])
	var saved: Dictionary = ScenarioRules.snapshot(_def(_goal(450)))
	saved["guest_limit"] = 1200
	saved["milestones"] = [{"kind": "open_rides", "target": 2.0, "text": "Open 2 rides."}]
	var m: ScenarioDef = ScenarioRules.merged(today, saved)
	assert_eq(int(m.objective["target"]), 400, "the easier goal of today")
	assert_false(m.groups, "groups stay as the park started")
	assert_eq(m.guest_limit, 1500, "the higher limit")
	assert_eq(Array(m.available), ["carousel", "burger_stall", "theme_fairground"], "nothing open is locked again")
	assert_eq(Array(m.research), ["big_wheel", "burger_stall", "monorail"], "new research is added")
	assert_eq(m.milestones.size(), 1)
	assert_eq(int(m.milestones[0]["target"]), 2, "the saved milestones, so the saved ticks match")
	assert_true(today.groups, "the file's definition is not changed")
	saved["objective"] = _goal(350)
	assert_eq(int(ScenarioRules.merged(today, saved).objective["target"]), 350, "a harder goal of today is not taken")


func test_hostile_saved_rules_fall_back_to_the_file() -> void:
	var today: ScenarioDef = _def(_goal(400))
	var bad: Dictionary = {"objective": {"kind": "nonsense"}, "milestones": [{"kind": "open_rides"}, 5], "available": "x",
		"guest_limit": 99999, "guest_cash_min": -5, "groups": "yes", "vip": {"months": "soon"}, "no_loss": 1}
	var m: ScenarioDef = ScenarioRules.merged(today, bad)
	assert_eq(int(m.objective["target"]), 400)
	assert_eq(Array(m.available), Array(today.available))
	assert_eq(m.guest_limit, today.guest_limit)
	assert_false(m.groups)
	assert_false(m.no_loss)


func test_a_new_park_hashes_the_same_after_a_load_and_keeps_its_rules() -> void:
	var p: Park = Park.new(_defs(), 4)
	p.scenario.start(p, _defs().scenario("s08_twin_ponds_estate"))
	for i: int in 300:
		p.tick()
	var data: Dictionary = SaveStore.park_to_dict(p)
	assert_true((data["scenario"] as Dictionary).has("rules"))
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(data)), _defs())
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_eq(JSON.stringify(q.scenario.def.objective), JSON.stringify(p.scenario.def.objective))
	for i: int in 300:
		p.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "and goes on the same")


func test_a_beta_park_of_park_8_keeps_its_beta_goal_and_plays_alone() -> void:
	var today: ScenarioDef = _defs().scenario("s08_twin_ponds_estate")
	var p: Park = Park.new(_defs(), 4)
	p.scenario.start(p, today)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	# A beta save holds no rules of its own: the migration writes them in.
	(data["scenario"] as Dictionary).erase("rules")
	data["format"] = 4
	data = SaveStore.migrate(data, 4)
	assert_true((data["scenario"] as Dictionary).get("rules") is Dictionary, "the beta rules are written in")
	var q: Park = SaveStore.park_from_dict(data, _defs())
	assert_not_null(q, SaveStore.last_error)
	var beta: Dictionary = BetaRules.RULES["s08_twin_ponds_estate"]
	var expect: Variant = SaveCodec.whole_numbers(beta["objective"])
	if ScenarioRules.objective_helps(expect, SaveCodec.whole_numbers(today.objective)):
		expect = SaveCodec.whole_numbers(today.objective)
	assert_eq(JSON.stringify(SaveCodec.whole_numbers(q.scenario.def.objective)), JSON.stringify(expect), "the goal it started with")
	assert_false(q.scenario.def.groups, "no groups in a beta park")
	assert_eq(q.scenario.def.milestones.size(), (beta["milestones"] as Array).size(), "its own milestones")
	for id: Variant in beta["available"]:
		assert_true(q.scenario.def.available.has(id), "%s stays open" % id)
	assert_true(today.groups, "today's file is untouched")


func test_a_format_5_save_without_rules_plays_todays_file() -> void:
	var today: ScenarioDef = _defs().scenario("s08_twin_ponds_estate")
	var p: Park = Park.new(_defs(), 4)
	p.scenario.start(p, today)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	for bad: Variant in [null, "rules", 5, []]:
		if bad == null:
			(data["scenario"] as Dictionary).erase("rules")
		else:
			(data["scenario"] as Dictionary)["rules"] = bad
		var q: Park = SaveStore.park_from_dict(data.duplicate(true), _defs())
		assert_not_null(q, SaveStore.last_error)
		if q == null:
			return
		assert_eq(JSON.stringify(q.scenario.def.objective), JSON.stringify(today.objective), "today's goal, %s" % str(bad))
		assert_eq(q.scenario.def.groups, today.groups)


func test_an_empty_list_opens_everything_on_either_side() -> void:
	var today: ScenarioDef = _def(_goal(400))
	var open_all: Dictionary = ScenarioRules.snapshot(_def(_goal(400)))
	open_all["available"] = []
	assert_eq(ScenarioRules.merged(today, open_all).available.size(), 0, "the park had everything open")
	var listed: Dictionary = ScenarioRules.snapshot(_def(_goal(400)))
	var free: ScenarioDef = _def(_goal(400))
	free.available = PackedStringArray()
	var m: ScenarioDef = ScenarioRules.merged(free, listed)
	assert_eq(m.available.size(), 0, "today opens everything")
	assert_true(m.research.has("big_wheel"))


func test_guest_cash_has_a_far_ceiling() -> void:
	var today: ScenarioDef = _def(_goal(400))
	var rules: Dictionary = ScenarioRules.snapshot(_def(_goal(400)))
	for big: int in [1000000001, 400000000000, 900000000000000]:
		rules["guest_cash_min"] = big
		rules["guest_cash_max"] = big
		var m: ScenarioDef = ScenarioRules.merged(today, rules)
		assert_eq(m.guest_cash_min, today.guest_cash_min, str(big))
		assert_eq(m.guest_cash_max, today.guest_cash_max, str(big))
	rules["guest_cash_min"] = 1000000000
	rules["guest_cash_max"] = 1000000000
	assert_eq(ScenarioRules.merged(today, rules).guest_cash_max, 1000000000, "the ceiling itself is fine")
	var loader: DefLoader = DefLoader.new()
	var d: Dictionary = {"id": "my_cash", "name": "Cash", "guest_cash_min": 6000, "guest_cash_max": 400000000000}
	loader.read_scenario(d, _defs())
	assert_true(" ".join(loader.errors).contains("guest_cash_max"), "a player file can not ask for more")


## Every field of a ScenarioDef is copied, and nothing is shared.
func test_copy_copies_every_field_and_shares_nothing() -> void:
	var d: ScenarioDef = ScenarioDef.new()
	var fields: Array[StringName] = []
	for prop: Dictionary in d.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var key: StringName = prop["name"]
		fields.append(key)
		var v: Variant = d.get(key)
		match typeof(v):
			TYPE_BOOL:
				d.set(key, not bool(v))
			TYPE_INT:
				d.set(key, int(v) + 7)
			TYPE_STRING:
				d.set(key, str(v) + "x")
			TYPE_VECTOR2I:
				d.set(key, (v as Vector2i) + Vector2i(3, 5))
			TYPE_DICTIONARY:
				d.set(key, {"a": {"b": [1, 2]}})
			TYPE_ARRAY:
				(v as Array).append({"kind": "open_rides", "target": 2})
			TYPE_PACKED_STRING_ARRAY:
				d.set(key, PackedStringArray(["p", "q"]))
			_:
				fail("field %s has a type copy() may not handle: %d" % [key, typeof(v)])
	assert_true(fields.size() > 30, "the list of fields was read")
	var c: ScenarioDef = d.copy()
	for key: StringName in fields:
		assert_eq(JSON.stringify(c.get(key)), JSON.stringify(d.get(key)), "copied: %s" % key)
	for key: StringName in fields:
		var v: Variant = c.get(key)
		match typeof(v):
			TYPE_DICTIONARY:
				(((v as Dictionary)["a"] as Dictionary)["b"] as Array).append(3)
			TYPE_ARRAY:
				((v as Array)[0] as Dictionary)["target"] = 99
			TYPE_PACKED_STRING_ARRAY:
				c.set(key, PackedStringArray())
	for key: StringName in fields:
		var w: Variant = d.get(key)
		match typeof(w):
			TYPE_DICTIONARY:
				assert_eq(((w as Dictionary)["a"] as Dictionary)["b"], [1, 2], "not shared: %s" % key)
			TYPE_ARRAY:
				assert_eq(int(((w as Array)[0] as Dictionary)["target"]), 2, "not shared: %s" % key)
			TYPE_PACKED_STRING_ARRAY:
				assert_eq((w as PackedStringArray).size(), 2, "not shared: %s" % key)


## A scenario's research list may grow in a later version of the game
## (decided 2026-12-25): new things to find out only help, as long as
## nothing that was open gets locked. A park saved before the list grew
## loads, everything it could build it still can, and the new items appear
## as research.
func test_a_research_list_that_grew_adds_research_and_locks_nothing() -> void:
	var lib: DefLibrary = _defs()
	var d: ScenarioDef = lib.scenarios["clover_meadow_slice"].copy()
	d.id = "t_grown_research"
	d.research = PackedStringArray()
	d.research_funding = ""
	lib.scenarios[d.id] = d.copy()
	var p: Park = Park.new(lib, 6)
	p.scenario.start(p, d)
	var open: PackedStringArray = PackedStringArray()
	for id: String in d.available:
		if not p.research.is_locked(p, id):
			open.append(id)
	assert_eq(open.size(), d.available.size(), "everything listed is open")
	assert_true(open.has("carousel"))
	assert_eq(p.research.remaining(p).size(), 0, "nothing to research yet")
	var text: String = JSON.stringify(SaveStore.park_to_dict(p))
	# The next version's file researches two new things, and the carousel.
	(lib.scenarios[d.id] as ScenarioDef).research = PackedStringArray(["bumper_cars", "pizza_stall", "carousel"])
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), lib)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	for id: String in open:
		assert_false(q.research.is_locked(q, id), "still open: %s" % id)
	assert_true(q.research.is_locked(q, "bumper_cars"), "new research")
	assert_true(q.research.is_locked(q, "pizza_stall"), "new research")
	var ids: PackedStringArray = PackedStringArray()
	for row: Dictionary in q.research.remaining(q):
		ids.append(str(row["id"]))
	assert_true(ids.has("bumper_cars") and ids.has("pizza_stall"), "shown as research: %s" % str(ids))
	assert_false(ids.has("carousel"), "an open item is not research again")
	assert_ne(q.research.current(q), "", "something to work on")
