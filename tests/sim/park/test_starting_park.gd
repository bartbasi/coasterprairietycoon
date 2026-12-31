# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Starting parks (SCENARIOS 26): a park that is already there when the
## player takes over, placed with the real commands and rules.

var _lib: DefLibrary


func before_each() -> void:
	_lib = DefLoader.new().load_all()


## A copy of Clover Meadow's settings under a new id, with this park on it.
func _def(id: String, existing: Dictionary) -> ScenarioDef:
	var base: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	var d: ScenarioDef = ScenarioDef.new()
	for prop: Dictionary in base.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value: Variant = base.get(str(prop["name"]))
			d.set(str(prop["name"]), value.duplicate(true) if value is Dictionary or value is Array else value)
	d.id = id
	d.existing = existing
	assert_eq(Array(StartingPark.problems(existing)), [], "the test park has a valid shape")
	_lib.scenarios[id] = d
	return d


## The reference coaster's pieces, as the file lists them.
func _pieces() -> Array:
	var ref: Dictionary = _lib.balance["reference_coaster"]
	return (ref["pieces"] as Array).duplicate(true)


## The test park: the reference coaster with its queue and paths, an old
## carousel that has broken down, a stall, broken benches, a bin, a tree,
## two staff and litter on the paths.
func _existing() -> Dictionary:
	var ref: Dictionary = _lib.balance["reference_coaster"]
	var place: Dictionary = ref["clover_meadow_slice"]
	var paths: Array = []
	for stroke: Variant in place["paths"]:
		paths.append({"kind": str(stroke["kind"]), "tiles": stroke["tiles"]})
	# The carousel's line and exit path, joining the start path at y 30.
	paths.append({"kind": "queue", "tiles": [[20, 29]]})
	paths.append({"kind": "path", "tiles": [[17, 26], [17, 27], [17, 28], [17, 29], [17, 30]]})
	return {
		"coasters": [{
			"def": "looping_coaster", "layout": "test_loop", "name": "Old Looper",
			"x": int(place["station"]["x"]), "y": int(place["station"]["y"]), "dir": int(place["station"]["dir"]),
			"station_length": int(ref["station_length"]), "pieces": _pieces(), "close": true,
			"trains": int(ref["trains"]), "cars": int(ref["cars"]),
			"entrance": [37, 22, 2], "exit": [40, 22, 2],
			"age_months": 18, "condition": 80, "price_factor": 120}],
		"rides": [{"def": "carousel", "x": 19, "y": 25, "rot": 0, "entrance": [20, 28, 2], "exit": [18, 26, 3],
			"state": "broken", "age_months": 30}],
		"paths": paths,
		"items": [{"x": 24, "y": 35, "edge": 1, "def": "bench", "broken": true},
			{"x": 24, "y": 36, "edge": 3, "def": "bench", "broken": true},
			{"x": 24, "y": 33, "edge": 1, "def": "litter_bin"}],
		"stalls": [{"def": "burger_stall", "x": 26, "y": 29, "rot": 2, "price_factor": 150}],
		"scenery": [{"def": "tree_oak", "x": 10, "y": 10}],
		"staff": [{"kind": "handyman", "zone": [[16, 24, 31, 40]], "duties": ["sweep_litter", "empty_bins", "repair_items"]},
			{"kind": "mechanic", "level": 2}],
		"litter": {"count": 40, "seed": 7},
	}


func _start(d: ScenarioDef) -> Park:
	var p: Park = Park.new(_lib, 11)
	p.scenario.start(p, d)
	return p


func _coaster(p: Park) -> Ride:
	for id: int in p.rides.ids:
		if p.rides.ride(id).def.kind == "tracked":
			return p.rides.ride(id)
	return null


func _by_def(p: Park, def_id: String) -> Ride:
	for id: int in p.rides.ids:
		if p.rides.ride(id).def.id == def_id:
			return p.rides.ride(id)
	return null


func _litter(p: Park) -> int:
	var total: int = 0
	for id: int in p.world.paths.ids:
		total += p.world.paths.node(id).litter
	return total


func test_a_starting_park_is_placed_by_the_rules() -> void:
	var d: ScenarioDef = _def("t_start", _existing())
	var p: Park = _start(d)
	assert_eq(Array(p.scenario.start_errors), [], "placed without a problem")
	var coaster: Ride = _coaster(p)
	assert_not_null(coaster, "the coaster is there")
	assert_eq(coaster.state, Ride.State.OPEN, "the coaster passed its test and opened")
	assert_true(coaster.excitement > 0, "it has ratings")
	assert_eq(coaster.name, "Old Looper")
	assert_true(coaster.scenario_placed)
	assert_eq(coaster.age_months(p.clock.tick), 18)
	assert_eq(coaster.condition, 80)
	assert_eq(coaster.price, mini(p.rides.fair_price(p, coaster) * 120 / 100 / 10 * 10, RideArea.RIDE_PRICE_MAX))
	var carousel: Ride = _by_def(p, "carousel")
	assert_not_null(carousel)
	assert_eq(carousel.state, Ride.State.BROKEN, "the carousel starts broken down")
	assert_eq(carousel.age_months(p.clock.tick), 30)
	assert_eq(p.stalls.ids.size(), 1)
	assert_true(p.stalls.stall(p.stalls.ids[0]).scenario_placed)
	assert_eq(p.staff.ids.size(), 2)
	assert_eq(p.staff.member(p.staff.ids[1]).level, 2)
	assert_eq(_litter(p), 40, "every piece of litter is on a path")
	var broken: int = 0
	for id: int in p.world.paths.ids:
		for edge: int in 4:
			if p.world.item_broken(id, edge):
				broken += 1
	assert_eq(broken, 2, "two broken benches")
	# Nothing was charged and nothing is in the ledger or the command log.
	assert_eq(p.finance.cash, d.cash)
	assert_eq(p.finance.totals_of(0).get("L20", 0), 0, "no ride spending booked")
	assert_eq(p.command_log.size(), 0, "placing is not in the command log")
	assert_true(ParkHistory.park_value(p) > 0, "the park is worth something")


func test_a_starting_park_plays_a_month_and_survives_a_load() -> void:
	var d: ScenarioDef = _def("t_month", _existing())
	var p: Park = _start(d)
	assert_eq(Array(p.scenario.start_errors), [])
	var half: int = SimClock.TICKS_PER_MONTH / 2
	while p.clock.tick < half:
		p.tick()
	p.events.drain()
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), _lib)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "the same park after a load")
	while p.clock.tick < SimClock.TICKS_PER_MONTH + 10:
		p.tick()
		q.tick()
		p.events.drain()
		q.events.drain()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "the loaded park played on the same")
	assert_true(p.guests.in_park > 0, "guests came")
	var coaster: Ride = _coaster(p)
	assert_true(coaster.riders_total > 0, "guests rode the old coaster")
	assert_true(_litter(p) < 40 or p.staff.member(p.staff.ids[0]).jobs_done > 0, "the handyman swept")
	assert_ne(_by_def(p, "carousel").state, Ride.State.BROKEN, "the mechanic fixed the carousel")


func test_the_same_scenario_gives_the_same_park() -> void:
	var a: Park = _start(_def("t_same_a", _existing()))
	var b: Park = _start(_def("t_same_a", _existing()))
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))


func test_an_illegal_starting_park_fails_with_clear_lines() -> void:
	var bad: Dictionary = _existing()
	# A stall outside the owned land, a ride on top of the start path, a
	# bench where there is no path, a coaster that does not close.
	bad["stalls"] = [{"def": "burger_stall", "x": 1, "y": 45, "rot": 2}]
	bad["rides"] = [{"def": "carousel", "x": 23, "y": 32, "rot": 0, "state": "closed"}]
	bad["items"] = [{"x": 50, "y": 10, "edge": 0, "def": "bench"}]
	var pieces: Array = _pieces()
	pieces.resize(10)
	bad["coasters"][0]["pieces"] = pieces
	bad["coasters"][0]["close"] = false
	var p: Park = _start(_def("t_bad", bad))
	var lines: String = "\n".join(p.scenario.start_errors)
	assert_eq(p.scenario.start_errors.size(), 4, lines)
	assert_true(lines.contains("stalls[0] (burger_stall): stall_place refused"), lines)
	assert_true(lines.contains("rides[0] (carousel): ride_place refused"), lines)
	assert_true(lines.contains("items[0] (bench): no path piece at (50, 10)"), lines)
	assert_true(lines.contains("coasters[0] (test_loop): the circuit is not closed"), lines)


func test_a_ride_not_on_the_list_is_refused() -> void:
	var bad: Dictionary = {"rides": [{"def": "twisting_arm", "x": 40, "y": 10}]}
	var p: Park = _start(_def("t_locked", bad))
	assert_eq(p.scenario.start_errors.size(), 1)
	assert_true(p.scenario.start_errors[0].begins_with("rides[0] (twisting_arm): ride_place refused"), str(p.scenario.start_errors))


func test_bad_shapes_are_named() -> void:
	var lines: PackedStringArray = StartingPark.problems({
		"rides": [{"def": "carousel", "x": 1}, "not an object", {"def": "carousel", "x": 1, "y": 1, "state": "melted"}],
		"coasters": [{"def": "looping_coaster", "x": 1, "y": 1, "dir": 0, "pieces": ["straight", "Bad Piece!"]}],
		"paths": [{"tiles": [[1, 2, 3]]}],
		"staff": [{"kind": "handyman", "duties": ["juggling"]}, {"kind": "clown"}],
		"litter": {"count": -1},
		"fee_factor": 0,
		"guests": 5,
		"visitors": 5,
	})
	var all: String = "\n".join(lines)
	assert_true(all.contains("unknown key visitors"), all)
	assert_true(all.contains("guests must be {count, lost, seed}"), all)
	assert_true(all.contains("rides[0]: y is missing"), all)
	assert_true(all.contains("rides[1] must be an object"), all)
	assert_true(all.contains("rides[2]: state must be one of"), all)
	assert_true(all.contains("coasters[0]: pieces[1] must be"), all)
	assert_true(all.contains("paths[0]: tiles[0] must be [x, y] or [x, y, z, slope]"), all)
	assert_true(all.contains("staff[0]: duties must be a list of"), all)
	assert_true(all.contains("staff[1]: kind must be one of"), all)
	assert_true(all.contains("litter: count must be a whole number from 0"), all)
	assert_true(all.contains("fee_factor must be a whole number from 1 to 1000"), all)
	assert_eq(lines.size(), 11, all)
	var map_lines: PackedStringArray = StartingPark.map_problems({"owned": [[5, 5, 1, 1]], "paint": [{"paint": "lava", "area": [0, 0, 1, 1]}]})
	assert_eq(map_lines.size(), 2, "\n".join(map_lines))


func test_owned_rectangles_and_paint() -> void:
	var d: ScenarioDef = _def("t_land", {})
	d.map["owned"] = [[4, 2, 59, 41], [0, 44, 2, 46]]
	d.map["paint"] = [{"paint": "sand", "area": [10, 10, 12, 11]}, {"paint": "rock", "area": [12, 11, 12, 11]}]
	var p: Park = _start(d)
	assert_true(p.world.is_owned(Vector2i(4, 2)))
	assert_true(p.world.is_owned(Vector2i(1, 45)), "the second rectangle is owned")
	assert_false(p.world.is_owned(Vector2i(3, 45)))
	assert_eq(p.world.paint[10 * p.world.width + 10], StartingPark.PAINTS.find("sand"))
	assert_eq(p.world.paint[11 * p.world.width + 12], StartingPark.PAINTS.find("rock"), "later paint goes on top")
	assert_eq(p.world.paint[9 * p.world.width + 10], 0)


func test_fee_factor_sets_the_entrance_fee() -> void:
	var d: ScenarioDef = _def("t_fee", {"fee_factor": 150})
	d.admission = "entrance"
	var p: Park = _start(d)
	assert_true(p.finance.entrance_fee > 0)
	assert_eq(p.finance.entrance_fee % 50, 0, "rounded to $0.50")


func test_every_campaign_park_places_cleanly() -> void:
	var ids: Array = _lib.scenarios.keys()
	ids.sort()
	for id: Variant in ids:
		var d: ScenarioDef = _lib.scenarios[id]
		if d.existing.is_empty():
			continue
		var p: Park = _start(d)
		assert_eq(Array(p.scenario.start_errors), [], "%s places its starting park" % str(id))
		for entry: Variant in SimRead.array_at(d.existing, "coasters", StartingPark.MAX_RIDES):
			if not (entry is Dictionary) or not (entry as Dictionary).has("excitement"):
				continue
			var name: String = SimRead.text_at(entry, "name", SimRead.text_at(entry, "layout", ""))
			for rid: int in p.rides.ids:
				var r: Ride = p.rides.ride(rid)
				if r.def.kind == "tracked" and (name.is_empty() or r.name == name):
					assert_true(absi(r.excitement - int(entry["excitement"])) <= 30, "%s %s excitement %d near %d" % [str(id), name, r.excitement, int(entry["excitement"])])
					break
