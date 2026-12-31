# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Sandbox choices (DESIGN 4.2, ScenarioDef.make_sandbox): checked choices,
## every terrain preset over many seeds, money off, research from scratch,
## and saved parks that load again.

const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _start(options: Dictionary, seed_value: int = 3) -> Park:
	var p: Park = Park.new(_defs(), seed_value)
	p.scenario.start(p, ScenarioDef.make_sandbox(options))
	return p


func test_choices_are_checked_and_clamped() -> void:
	var c: Dictionary = ScenarioDef.sandbox_choices({"size": 50, "terrain": "moon", "seed": -5, "climate": 3,
		"money": "no", "research": "scratch", "admission": "both", "cash": -100, "max_loan": 1.0e13, "extra": 1})
	assert_eq(int(c["size"]), 48, "the nearest size")
	assert_eq(c["terrain"], "hills", "an unknown preset is the default")
	assert_eq(int(c["seed"]), 0)
	assert_eq(c["climate"], "temperate")
	assert_eq(c["money"], true, "a non-bool is the default")
	assert_eq(c["research"], "scratch")
	assert_eq(c["admission"], "both")
	assert_eq(int(c["cash"]), 0)
	assert_eq(int(c["max_loan"]), ScenarioDef.SANDBOX_MAX_LOAN)
	assert_false(c.has("extra"))
	assert_eq(int(ScenarioDef.sandbox_choices({"size": 1000.0})["size"]), 128, "a whole float counts")
	assert_eq(int(ScenarioDef.sandbox_choices({"size": 64.5})["size"]), 64, "a fraction is the default")
	assert_eq(ScenarioDef.sandbox_choices({}), ScenarioDef.SANDBOX_DEFAULTS)
	var d: ScenarioDef = ScenarioDef.make_sandbox({"size": 32, "money": false, "cash": 500000, "max_loan": 100000})
	assert_true(d.sandbox and d.no_loss and d.objective.is_empty())
	assert_eq(d.cash, 0, "money off: no cash")
	assert_eq(d.max_loan, 0)
	assert_eq(d.map_size, Vector2i(32, 32))


func test_the_same_choices_give_the_same_park() -> void:
	var options: Dictionary = {"size": 48, "terrain": "lake", "seed": 77, "climate": "warm_coast"}
	var a: Park = _start(options)
	var b: Park = _start(options.duplicate())
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
	var other: Park = _start({"size": 48, "terrain": "lake", "seed": 78, "climate": "warm_coast"})
	assert_ne(a.world.corners, other.world.corners, "another seed, another map")


## Every preset gives a gate, a road and enough flat dry land to build on.
func test_every_preset_over_many_seeds_has_a_gate_a_road_and_flat_land() -> void:
	for terrain: String in ScenarioDef.SANDBOX_TERRAINS:
		for seed_value: int in [1, 2, 3, 4, 5, 6, 1000, 2147483647]:
			var size: int = 128 if seed_value == 1000 else 48
			var p: Park = _start({"size": size, "terrain": terrain, "seed": seed_value})
			var w: World = p.world
			var what: String = "%s seed %d size %d" % [terrain, seed_value, size]
			assert_eq(p.scenario.start_errors.size(), 0, "%s: %s" % [what, p.scenario.start_errors])
			assert_ne(w.gate_node, 0, "%s: a gate" % what)
			assert_ne(w.arrival_node, 0, "%s: a road" % what)
			assert_ne(w.arrival_node, w.gate_node, "%s: the road reaches the edge" % what)
			var owned: int = 0
			var flat: int = 0
			for y: int in w.height:
				for x: int in w.width:
					var t: Vector2i = Vector2i(x, y)
					if not w.is_owned(t):
						continue
					owned += 1
					if not w.is_water(t) and w.tile_low(t) == w.tile_top(t):
						flat += 1
			assert_true(flat * 100 >= owned * 20, "%s: flat dry land %d of %d" % [what, flat, owned])
			assert_true(owned >= (size - 2) * size, "%s: all land is owned" % what)


## The slice with a $100 entrance fee and $20 rides, money off and on: with
## money off nobody is turned away or refuses, nobody pays, and no money
## moves.
func _priced_park(money: bool) -> Park:
	var d: ScenarioDef = _defs().scenario("clover_meadow_slice").copy()
	d.money = money
	d.admission = "both"
	var p: Park = Park.new(_defs(), 9)
	p.scenario.start(p, d)
	var bot: RefCounted = Autopilot.new()
	bot.run(p, SimClock.TICKS_PER_DAY)
	p.finance.entrance_fee = 10000
	for id: int in p.rides.ids:
		p.execute(RideArea.ride_set(id, "price", 2000))
	for i: int in 3 * SimClock.TICKS_PER_DAY:
		p.tick()
		p.events.drain()
	return p


func test_money_off_costs_nothing_and_guests_never_refuse_for_price() -> void:
	var off: Park = _priced_park(false)
	var on: Park = _priced_park(true)
	assert_false(off.finance.enabled)
	assert_true(off.rides.ids.size() >= 3, "building costs nothing")
	assert_eq(off.finance.cash, 0, "no money moves")
	assert_eq(off.guests.turned_away_this_month, 0, "nobody is turned away at the gate")
	assert_true(on.guests.turned_away_this_month > 0, "with money on the fee turns guests away")
	var riders_off: int = 0
	var riders_on: int = 0
	for id: int in off.rides.ids:
		riders_off += off.rides.ride(id).riders_total
	for id: int in on.rides.ids:
		riders_on += on.rides.ride(id).riders_total
	assert_true(riders_off > riders_on, "more ride with money off: %d against %d" % [riders_off, riders_on])
	assert_true(off.guests.in_park > on.guests.in_park, "and more stay in")
	for id: int in off.guests.ids:
		assert_eq(off.guests.guest(id).spent, 0, "guests pay nothing")


func test_research_from_scratch() -> void:
	var p: Park = _start({"size": 32, "terrain": "flat", "research": "scratch"})
	var d: ScenarioDef = p.scenario.def
	assert_true(d.research.has("carousel"), "rides are research")
	assert_true(d.research.has("theme_pirate"))
	assert_true(d.research.has("vertical_loop"))
	assert_false(d.research.has("restroom"), "restrooms are always open")
	assert_true(d.available.has("restroom"))
	assert_true(p.research.is_locked(p, "carousel"))
	assert_false(p.research.is_locked(p, "restroom"))
	assert_true(Research.cost_of(p, d.research[0]) <= Research.cost_of(p, d.research[d.research.size() - 1]), "by tier")
	var open: Park = _start({"size": 32, "terrain": "flat"})
	assert_eq(open.scenario.def.research.size(), 0)
	assert_false(open.research.is_locked(open, "carousel"))


func test_a_sandbox_park_saves_and_loads_without_a_file() -> void:
	var p: Park = _start({"size": 48, "terrain": "island", "seed": 12, "money": false, "research": "scratch"})
	for i: int in 400:
		p.tick()
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var section: Dictionary = data["scenario"]
	assert_true(section.get("sandbox") is Dictionary, "the choices are saved")
	assert_true(section.get("rules") is Dictionary, "and its rules (review M2)")
	var q: Park = SaveStore.park_from_dict(data.duplicate(true), _defs())
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_false(q.finance.enabled)
	assert_eq(Array(q.scenario.def.research), Array(p.scenario.def.research))
	assert_eq(SaveStore.mode_of(q), "sandbox")
	for i: int in 400:
		p.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "and plays on the same")
	(data["scenario"] as Dictionary)["sandbox"] = "broken"
	assert_not_null(SaveStore.park_from_dict(data, _defs()), "bad choices load with the defaults")


func test_the_fixed_sandbox_goes_on_loading() -> void:
	var p: Park = Park.new(_defs(), 2)
	p.scenario.start(p, _defs().scenario("sandbox_meadow"))
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), _defs())
	assert_not_null(q, SaveStore.last_error)
	if q != null:
		assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
		assert_eq(SaveStore.mode_of(q), "sandbox")
	var slice: Park = Park.new(_defs(), 2)
	slice.scenario.start(slice, _defs().scenario("clover_meadow_slice"))
	assert_eq(SaveStore.mode_of(slice), "campaign")


## Review M2: a saved sandbox keeps its own rules, whatever a later version's
## make_sandbox sets, and its choices name the map generator.
func test_a_saved_sandbox_keeps_its_own_rules() -> void:
	var p: Park = _start({"size": 32, "terrain": "flat", "research": "scratch"})
	assert_eq(int(p.scenario.def.sandbox_options["generator"]), ScenarioDef.SANDBOX_GENERATOR)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var rules: Dictionary = data["scenario"]["rules"]
	assert_eq(int(rules["guest_limit"]), 2000)
	# A later version with other numbers: the saved ones stand.
	rules["guest_limit"] = 1500
	rules["night"] = false
	rules["loan_rate"] = 900
	rules["climate"] = "highland"
	var research: Array = rules["research"]
	research.reverse()
	var q: Park = SaveStore.park_from_dict(data, _defs())
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(q.scenario.def.guest_limit, 1500)
	assert_false(q.scenario.def.night)
	assert_eq(q.scenario.def.loan_rate, 900)
	assert_eq(q.scenario.def.climate, "highland")
	assert_eq(Array(q.scenario.def.research), research, "the research order as saved")
	# Choices saved before they had a generator number were made by 1.
	var old: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	(old["scenario"]["sandbox"] as Dictionary).erase("generator")
	var r: Park = SaveStore.park_from_dict(old, _defs())
	assert_eq(int(r.scenario.def.sandbox_options["generator"]), 1)
	assert_eq(int(ScenarioDef.sandbox_choices({"generator": 99})["generator"]), ScenarioDef.SANDBOX_GENERATOR, "an unknown one is today's")


## Handymen water and mow in the sandbox (BRIEF, DESIGN 11.8, 12.2).
func test_a_new_sandbox_plays_the_gardens_rule() -> void:
	assert_true(ScenarioDef.make_sandbox({}).gardens)
	var p: Park = _start({"size": 32, "terrain": "flat"})
	assert_true(p.grounds.enabled)
	assert_eq(Array(StaffStore.duties_for(p)), Array(StaffStore.DUTIES), "every duty has work")


## A sandbox saved before gardens came in stays without them: its own
## grounds record says off, whatever make_sandbox sets today.
func test_a_sandbox_saved_without_gardens_keeps_them_off() -> void:
	var def: ScenarioDef = ScenarioDef.make_sandbox({"size": 32, "terrain": "flat"})
	def.gardens = false
	var p: Park = Park.new(_defs(), 5)
	p.scenario.start(p, def)
	assert_false(p.grounds.enabled)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var q: Park = SaveStore.park_from_dict(data.duplicate(true), _defs())
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_false(q.grounds.enabled, "still off after the load")
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	# A save with no grounds record at all (older than the grounds) too.
	data.erase("grounds")
	var old: Park = SaveStore.park_from_dict(data, _defs())
	assert_not_null(old, SaveStore.last_error)
	if old != null:
		assert_false(old.grounds.enabled)
