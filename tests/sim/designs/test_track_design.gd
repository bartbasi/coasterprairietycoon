# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Saved track designs (DESIGN 4.4, 21.2, UX 5.10, 11.1): the designer's
## field, taking a design out of a park, reading one back with every field
## checked, and placing one as one batch command and one undo entry.

const HOPPER: String = "junior_coaster_meadow_hopper"
## Where the tests put the station on the designer's field. Every rotation
## of the example fits on the 64 by 64 map from here.
const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12
const TEST_LIMIT: int = 20000

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _designer() -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.scenario.start(p, _defs().designer())
	return p


## A flat owned park at 12 m with money and no scenario.
func _money_park(cash: int = 100000000) -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, 12)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = cash
	p.finance.add(p, "L01", cash)
	return p


func _hopper() -> TrackDesign:
	return _defs().designs[HOPPER]


func _place(p: Park, d: TrackDesign, at: Vector2i, z: int, rot: int) -> CommandResult:
	return p.execute(DesignArea.design_place(d.to_dict(), at.x, at.y, z, rot))


## Runs a ride's test to its end. Returns true when it passed.
func _run_test(p: Park, id: int) -> bool:
	var r: Ride = p.rides.ride(id)
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	return r.test_fail == "" and r.excitement >= 0


## Builds a ride from the station east at (x, y), its pieces at the front,
## then the closing route when the pieces leave it open. Returns its id.
func _build(p: Park, def_id: String, x: int, y: int, pieces: Array) -> int:
	var res: CommandResult = p.execute(TrackArea.track_start(def_id, x, y, Z, 1, 4))
	assert_true(res.ok, "%s: station %s" % [def_id, res.error])
	if not res.ok:
		return 0
	var id: int = int(res.data["id"])
	for item: Variant in pieces:
		var piece: Array = StartingPark.layout_piece(item)
		var built: CommandResult = p.execute(TrackArea.track_build(id, true, str(piece[0]), str(piece[1]), int(piece[2])))
		assert_true(built.ok, "%s: %s %s %s" % [def_id, str(item), built.error, built.data])
	var r: Ride = p.rides.ride(id)
	if not r.track.is_circuit_complete():
		var route: Dictionary = TrackBuilder.close_circuit(p, id)
		assert_false(route.is_empty(), def_id + ": a closing route")
		if not route.is_empty():
			assert_true(p.execute(route).ok, def_id + ": closes")
	assert_true(r.track.is_circuit_complete(), def_id + ": finished")
	return id


## The tiles a placed ride's track covers.
func _track_tiles(r: Ride) -> Dictionary:
	var out: Dictionary = {}
	for seg: TrackSegment in r.track.segments:
		for b: Array in seg.boxes:
			out[Vector2i(int(b[0]), int(b[1]))] = true
	return out


# The designer's field --------------------------------------------------------------

func test_designer_field_is_flat_owned_free_and_empty() -> void:
	var p: Park = _designer()
	assert_true(p.scenario.def.designer)
	assert_eq(p.scenario.def.id, ScenarioDef.DESIGNER_ID)
	assert_eq(p.world.width, 64)
	assert_eq(p.world.height, 64)
	assert_eq(p.world.tile_low(Vector2i(0, 0)), Z)
	assert_eq(p.world.tile_top(Vector2i(63, 63)), Z)
	assert_true(p.world.is_owned(Vector2i(0, 0)) and p.world.is_owned(Vector2i(63, 63)), "every tile owned")
	assert_false(p.world.in_map(p.world.gate_tile), "no gate")
	assert_false(p.finance.enabled, "money off")
	assert_true(p.world.underground, "tunnels and underground pieces allowed")
	assert_false(p.scenario.has_objective())
	# Everything available, nothing to research.
	for id: String in ["looping_coaster", "chairlift", "go_karts", "monorail", "wild_mouse"]:
		assert_true(RideArea.is_available(p, id), id + " available")
		assert_false(p.research.is_locked(p, id), id + " not locked")
	for i: int in 400:
		p.tick()
	assert_eq(p.guests.ids.size(), 0, "no guests come")


## A designer session saved on the 48 by 48 field before it grew keeps its
## size, its rides and its hash.
func test_a_designer_session_saved_on_the_old_field_loads_as_it_was() -> void:
	var old: ScenarioDef = ScenarioDef.make_designer()
	old.map_size = Vector2i(48, 48)
	var p: Park = Park.new(_defs(), 3)
	p.scenario.start(p, old)
	assert_true(_place(p, _hopper(), AT, Z, 0).ok)
	var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), _defs())
	assert_not_null(loaded, SaveStore.last_error)
	if loaded == null:
		return
	assert_eq(loaded.world.width, 48)
	assert_eq(loaded.rides.ids.size(), 1)
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(p))


func test_designer_field_terrain_and_water_work_for_free() -> void:
	var p: Park = _designer()
	var cash: int = p.finance.cash
	var raised: CommandResult = p.execute(LandArea.raise(Rect2i(5, 5, 3, 3), 2))
	assert_true(raised.ok, "raise: " + raised.error)
	assert_true(p.world.tile_low(Vector2i(6, 6)) > Z, "the land went up")
	var dug: CommandResult = p.execute(LandArea.raise(Rect2i(20, 5, 4, 4), -3))
	assert_true(dug.ok, "dig: " + dug.error)
	var lake: CommandResult = p.execute(LandArea.water(Rect2i(20, 5, 4, 4), Z - 1))
	assert_true(lake.ok, "water: " + lake.error)
	assert_true(p.world.is_water(Vector2i(21, 6)), "a lake")
	assert_eq(p.finance.cash, cash, "nothing charged")


func test_designer_field_saves_and_loads() -> void:
	var p: Park = _designer()
	assert_true(_place(p, _hopper(), AT, Z, 0).ok)
	var before: String = SaveStore.state_hash(p)
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(text), _defs())
	assert_not_null(loaded, SaveStore.last_error)
	if loaded == null:
		return
	assert_true(loaded.scenario.def.designer)
	assert_false(loaded.world.in_map(loaded.world.gate_tile), "still no gate")
	assert_false(loaded.finance.enabled)
	assert_true(loaded.world.underground, "still underground")
	assert_eq(SaveStore.state_hash(loaded), before)


func test_a_scenario_file_can_not_take_the_designer_id() -> void:
	var dir: String = "user://dev/design_defs_test"
	DirAccess.make_dir_recursive_absolute(dir.path_join("scenarios"))
	var f: FileAccess = FileAccess.open(dir.path_join("scenarios/x.json"), FileAccess.WRITE)
	f.store_string('{"id": "track_designer", "name": "Sneaky"}')
	f.close()
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(dir)
	assert_false(lib.scenarios.has(ScenarioDef.DESIGNER_ID))
	assert_true(lib.scenario(ScenarioDef.DESIGNER_ID).designer, "the id still gives the real field")
	assert_true(" ".join(loader.errors).contains("kept for the track designer"))
	DirAccess.remove_absolute(dir.path_join("scenarios/x.json"))
	DirAccess.remove_absolute(dir.path_join("scenarios"))
	DirAccess.remove_absolute(dir)


# Built-in designs --------------------------------------------------------------------

func test_built_in_example_loads() -> void:
	var d: TrackDesign = _hopper()
	assert_not_null(d)
	if d == null:
		return
	assert_eq(d.problem, "")
	assert_true(d.built_in)
	assert_eq(d.id, HOPPER)
	assert_eq(d.ride, "junior_coaster")
	assert_eq(d.piece_count(), 26)
	assert_true(d.families.has("chain_lift") and d.families.has("brakes"))
	assert_eq(d.gates.size(), 2)
	assert_true(d.excitement > 0 and d.intensity > 0 and d.nausea > 0)
	assert_eq(d.low, 0)
	assert_eq(d.high, 11)
	assert_true(d.flat_cost > 0)


func test_every_built_in_design_is_good() -> void:
	for id: String in _defs().design_ids():
		var d: TrackDesign = _defs().designs[id]
		assert_eq(d.problem, "", id)
		assert_true(d.built_in, id)
		# As the designer opens it: on a field that is long enough.
		var foot: Rect2i = d.footprint(Vector2i.ZERO, 0)
		var p: Park = Park.new(_defs(), 3)
		p.scenario.start(p, _defs().designer_for(maxi(foot.size.x, foot.size.y)))
		var spot: Dictionary = DesignArea.edit_spot(p, d)
		assert_false(spot.is_empty(), id + " fits on the designer's field")
		if spot.is_empty():
			continue
		var placed: CommandResult = _place(p, d, Vector2i(int(spot["x"]), int(spot["y"])), int(spot["z"]), 0)
		assert_true(placed.ok, "%s places: %s %s" % [id, placed.error, placed.data])


func test_the_designer_field_grows_with_a_long_track() -> void:
	assert_eq(_defs().designer_for(56).map_size, Vector2i(64, 64))
	assert_eq(_defs().designer_for(57).map_size, Vector2i(96, 96))
	assert_eq(_defs().designer_for(97).map_size, Vector2i(128, 128))
	assert_true(_defs().designer_for(97).designer, "it is still the designer's field")
	assert_eq(_defs().designer().map_size, Vector2i(64, 64), "the usual field stays as it is")
	# A session on the long field loads with its size.
	var p: Park = Park.new(_defs(), 3)
	p.scenario.start(p, _defs().designer_for(97))
	var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), _defs())
	assert_not_null(loaded, SaveStore.last_error)
	if loaded != null:
		assert_eq(loaded.world.width, 128)


func test_design_files_in_data_must_be_marked_built_in() -> void:
	var dir: String = "user://dev/design_defs_test2"
	DirAccess.make_dir_recursive_absolute(dir.path_join("designs"))
	var body: Dictionary = _hopper().to_dict()
	body.erase("built_in")
	body["id"] = "unmarked"
	var f: FileAccess = FileAccess.open(dir.path_join("designs/a.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(body))
	f.close()
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(dir)
	assert_true(lib.designs.is_empty(), "a design in data/ must say it is built in")
	assert_true(" ".join(loader.errors).contains("built_in"), "and the reason says so")
	DirAccess.remove_absolute(dir.path_join("designs/a.json"))
	DirAccess.remove_absolute(dir.path_join("designs"))
	DirAccess.remove_absolute(dir)


# Reading and writing -------------------------------------------------------------------

func test_round_trip_keeps_every_field() -> void:
	var d: TrackDesign = _hopper()
	var again: TrackDesign = TrackDesign.from_dict(JSON.parse_string(JSON.stringify(d.to_dict())), _defs())
	assert_eq(again.problem, "")
	assert_eq(JSON.stringify(again.to_dict(), "", true), JSON.stringify(d.to_dict(), "", true))


func test_bad_designs_are_refused_with_a_reason() -> void:
	var good: Dictionary = JSON.parse_string(JSON.stringify(_hopper().to_dict()))
	var cases: Array[Array] = []
	cases.append(["empty", {}])
	cases.append(["format as text", _with(good, "format", "1")])
	cases.append(["newer format", _with(good, "format", 2.0)])
	cases.append(["format huge", _with(good, "format", 1.0e300)])
	cases.append(["unknown type", _with(good, "ride", "rocket_sled")])
	cases.append(["type not text", _with(good, "ride", ["junior_coaster"])])
	cases.append(["flat ride", _with(good, "ride", "carousel")])
	cases.append(["station too short", _with(good, "station_length", 1.0)])
	cases.append(["station not whole", _with(good, "station_length", 6.5)])
	cases.append(["pieces not a list", _with(good, "front", "straight")])
	cases.append(["unknown piece", _with(good, "front", ["straight", "warp_drive"])])
	cases.append(["piece not text", _with(good, "front", [5.0])])
	cases.append(["piece with bad brake", _with(good, "front", ["straight:brake:9999"])])
	cases.append(["piece with bad modifier", _with(good, "front", ["straight:rocket"])])
	cases.append(["too many pieces", _with(good, "front", _many("straight", TrackRide.MAX_PIECES + 1))])
	var front: Array = (good["front"] as Array).duplicate()
	front.pop_back()
	cases.append(["not finished", _with(good, "front", front)])
	var reversed: Array = (good["front"] as Array).duplicate()
	reversed.reverse()
	cases.append(["pieces out of order", _with(good, "front", reversed)])
	var lift_on_flat: Array = (good["front"] as Array).duplicate()
	lift_on_flat[0] = "straight:lift"
	cases.append(["a lift on the flat", _with(good, "front", lift_on_flat)])
	var looped: Array = (good["front"] as Array).duplicate()
	looped[13] = "vertical_loop_r"
	cases.append(["a piece the type can't have", _with(good, "front", looped)])
	var back_too: Dictionary = _with(good, "back", ["straight"])
	cases.append(["pieces past the end", back_too])
	for c: Array in cases:
		var d: TrackDesign = TrackDesign.from_dict(c[1], _defs())
		assert_ne(d.problem, "", "refused: " + str(c[0]))
		var placed: CommandResult = _designer().check(DesignArea.design_place(c[1], AT.x, AT.y, Z, 0))
		assert_false(placed.ok, "not placed: " + str(c[0]))


func test_bad_extras_fall_back_safely() -> void:
	var good: Dictionary = JSON.parse_string(JSON.stringify(_hopper().to_dict()))
	var d: TrackDesign = TrackDesign.from_dict(_with(_with(_with(_with(_with(_with(good,
		"name", "\u0001  A very long name that goes on and on past every limit there is  "),
		"trains", 1.0e300), "excitement", -5.0), "lift", 99999.0),
		"gates", [{"which": "door"}, 7, {"which": "entrance", "station": 0, "x": 1.0, "y": -1.0, "dir": 9.0}, {"which": "exit", "station": 0.0, "x": 1.0, "y": -4.0, "dir": 1.0}]),
		"stats", {"top_speed": "fast", "drops": -1.0, "length": 25628.0}), _defs())
	assert_eq(d.problem, "")
	assert_eq(d.name.length(), TrackDesign.MAX_NAME)
	assert_true(d.name.begins_with("A very"), "control characters taken out: " + d.name)
	assert_eq(d.trains, 1, "the type's own trains")
	assert_eq(d.excitement, -1, "not known")
	assert_eq(d.speeds[0], -1, "a speed out of the type's range is not kept")
	assert_eq(d.gates.size(), 1, "only the good gate")
	assert_false(d.stats.has("top_speed"))
	assert_false(d.stats.has("drops"))
	assert_eq(int(d.stats["length"]), 25628)


func test_a_command_with_junk_never_crashes() -> void:
	var p: Park = _designer()
	for junk: Variant in [null, 5, "text", [], {"format": 1}, {"ride": {"a": [1, [2, [3]]]}}]:
		var res: CommandResult = p.check({"type": "design_place", "design": junk, "x": AT.x, "y": AT.y, "z": Z, "rot": 0})
		assert_false(res.ok)
	var cmd: Dictionary = DesignArea.design_place(_hopper().to_dict(), AT.x, AT.y, Z, 0)
	for key: String in ["x", "y", "z", "rot"]:
		assert_false(p.check(_with(cmd, key, 0.5)).ok, key + " not whole")
		assert_false(p.check(_with(cmd, key, "1")).ok, key + " not a number")
	assert_false(p.check(_with(cmd, "rot", 4)).ok)


func _with(d: Dictionary, key: String, value: Variant) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	out[key] = value
	return out


func _many(id: String, n: int) -> Array:
	var out: Array = []
	for i: int in n:
		out.append(id)
	return out


# Taking a design out of a park -------------------------------------------------------------

func test_a_ride_needs_a_passed_test_to_be_saved() -> void:
	var p: Park = _designer()
	var placed: CommandResult = _place(p, _hopper(), AT, Z, 0)
	var id: int = int(placed.data["id"])
	assert_ne(TrackDesign.from_ride(p, id).problem, "", "not tested yet")
	assert_ne(TrackDesign.from_ride(p, 999).problem, "", "no such ride")
	assert_true(_run_test(p, id), "the test passes")
	var d: TrackDesign = TrackDesign.from_ride(p, id)
	assert_eq(d.problem, "")
	p.execute(TrackArea.track_speed(id, "lift", 35))
	p.tick()
	assert_ne(TrackDesign.from_ride(p, id).problem, "", "changed since its test")


func test_taking_out_and_placing_again_gives_the_same_design() -> void:
	var p: Park = _designer()
	var id: int = int(_place(p, _hopper(), AT, Z, 1).data["id"])
	assert_true(_run_test(p, id))
	var d: TrackDesign = TrackDesign.from_ride(p, id)
	assert_eq(d.problem, "")
	var a: Dictionary = d.to_dict()
	var b: Dictionary = _hopper().to_dict()
	b.erase("built_in")
	for key: String in ["front", "back", "gates", "station_length", "trains", "cars", "lift", "box", "low", "high", "cost", "name", "laps", "load_rule"]:
		assert_eq(JSON.stringify(a.get(key)), JSON.stringify(b.get(key)), key)
	# The test in its new place measures the same ride.
	assert_true(absi(d.excitement - _hopper().excitement) <= 5, "excitement %d" % d.excitement)
	assert_true(absi(d.intensity - _hopper().intensity) <= 5, "intensity %d" % d.intensity)
	assert_true(absi(d.nausea - _hopper().nausea) <= 5, "nausea %d" % d.nausea)


func test_a_chairlift_line_carries_over() -> void:
	var p: Park = _designer()
	var id: int = _build(p, "chairlift", 6, 20, ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_0", "straight", "straight"])
	if id == 0:
		return
	assert_true(_run_test(p, id), "the chairlift test passes: " + p.rides.ride(id).test_fail)
	var d: TrackDesign = TrackDesign.from_ride(p, id)
	assert_eq(d.problem, "")
	assert_true(d.back.is_empty(), "a line is built from one end")
	var again: Park = _designer()
	var placed: CommandResult = _place(again, d, Vector2i(30, 30), Z, 3)
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	if placed.ok:
		var r: Ride = again.rides.ride(int(placed.data["id"]))
		assert_true(r.track.line and r.track.is_circuit_complete())


func test_a_race_keeps_its_laps() -> void:
	var p: Park = _designer()
	var id: int = _build(p, "go_karts", 6, 10, ["straight", "straight", "curve_medium_r", "straight", "curve_medium_r", "straight", "straight"])
	if id == 0:
		return
	assert_true(p.execute(RideArea.ride_set(id, "laps", 5)).ok)
	assert_true(_run_test(p, id), "the race test passes: " + p.rides.ride(id).test_fail)
	var d: TrackDesign = TrackDesign.from_ride(p, id)
	assert_eq(d.problem, "")
	assert_eq(d.settings[0], 5)
	var again: Park = _designer()
	var placed: CommandResult = _place(again, d, Vector2i(10, 30), Z, 0)
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	if placed.ok:
		var r: Ride = again.rides.ride(int(placed.data["id"]))
		assert_true(r.track.race)
		assert_eq(r.laps, 5)


func test_several_stations_keep_their_gates() -> void:
	var p: Park = _designer()
	var id: int = _build(p, "monorail", 6, 10, ["straight", "straight", "curve_large_r", "curve_large_r", "straight", "platform", "platform", "platform", "straight"])
	if id == 0:
		return
	var r: Ride = p.rides.ride(id)
	assert_eq(r.track.station_count(), 2, "two stations")
	p.rides.sync_platforms(p, r)
	var gate_at: Vector2i = Vector2i(-1, -1)
	for tile: Vector2i in r.track.station_tiles(1):
		for dir: int in 4:
			if gate_at.x < 0 and p.execute(RideArea.ride_gate(id, "entrance", tile.x + World.DIRS[dir].x, tile.y + World.DIRS[dir].y, dir, 1)).ok:
				gate_at = tile + World.DIRS[dir]
	assert_true(gate_at.x >= 0, "a gate at the second station")
	assert_true(_run_test(p, id), "the test passes: " + r.test_fail)
	var d: TrackDesign = TrackDesign.from_ride(p, id)
	assert_eq(d.problem, "")
	var has_second: bool = false
	for g: Dictionary in d.gates:
		has_second = has_second or int(g["station"]) == 1
	assert_true(has_second, "the second station's gate is in the design")
	var again: Park = _designer()
	var placed: CommandResult = _place(again, d, Vector2i(6, 10), Z, 1)
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	if placed.ok:
		var r2: Ride = again.rides.ride(int(placed.data["id"]))
		assert_eq(r2.track.station_count(), 2)
		assert_eq(r2.platforms.size(), 1)
		if r2.platforms.size() == 1:
			assert_eq(r2.platforms[0].entrance, gate_at, "the same place, as nothing moved")


# Placing -----------------------------------------------------------------------------------

func test_placing_works_in_all_four_turns() -> void:
	var d: TrackDesign = _hopper()
	var local: Dictionary = {}
	for rot: int in 4:
		var p: Park = _designer()
		var res: CommandResult = _place(p, d, AT, Z, rot)
		assert_true(res.ok, "turn %d: %s %s" % [rot, res.error, res.data])
		if not res.ok:
			continue
		var r: Ride = p.rides.ride(int(res.data["id"]))
		assert_true(r.track.is_circuit_complete(), "finished")
		assert_eq(r.track.segments.size(), d.piece_count() + 1)
		assert_eq(r.track.station_dir, rot)
		# The track covers exactly the design's box, turned.
		var tiles: Dictionary = _track_tiles(r)
		var foot: Rect2i = d.footprint(AT, rot)
		var lo: Vector2i = Vector2i(1000, 1000)
		var hi: Vector2i = Vector2i(-1000, -1000)
		var turned_back: Dictionary = {}
		for t: Vector2i in tiles.keys():
			lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
			hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
			turned_back[TrackDesign.turn(t - AT, -rot)] = true
		assert_eq(Rect2i(lo, hi - lo + Vector2i.ONE), foot, "turn %d box" % rot)
		# The same shape every turn.
		if rot == 0:
			local = turned_back
		else:
			assert_eq(turned_back.size(), local.size(), "turn %d shape" % rot)
			var same: bool = true
			for t: Vector2i in turned_back.keys():
				same = same and local.has(t)
			assert_true(same, "turn %d shape" % rot)
		# The gates, turned.
		assert_eq(r.entrance, AT + TrackDesign.turn(Vector2i(-1, -1), rot))
		assert_eq(r.entrance_dir, (3 + rot) % 4)
		assert_eq(r.exit, AT + TrackDesign.turn(Vector2i(-1, -4), rot))
		# A new ride that needs its own test.
		assert_eq(r.state, Ride.State.CLOSED)
		assert_true(r.needs_test)
		assert_eq(r.excitement, -1, "ratings not known until tested")
		assert_eq(r.name, d.name)
		assert_eq(TrackArea.speed_of(r.track, "lift"), d.speeds[0])
		assert_true(_run_test(p, r.id), "turn %d test" % rot)
		assert_true(absi(r.track.excitement - d.excitement) <= 5, "turn %d excitement %d" % [rot, r.track.excitement])


func test_placing_is_one_command_and_one_undo() -> void:
	var p: Park = _money_park()
	var cash: int = p.finance.cash
	var log_size: int = p.command_log.size()
	var res: CommandResult = _place(p, _hopper(), Vector2i(20, 30), Z, 0)
	assert_true(res.ok, res.error)
	assert_eq(p.command_log.size(), log_size + 1, "one command in the log")
	assert_eq(p.finance.cash, cash - res.cost, "charged what the check said")
	assert_eq(res.cost, _hopper().flat_cost, "on flat ground the price is the flat price")
	var r: Ride = p.rides.ride(int(res.data["id"]))
	assert_eq(r.paid, res.cost, "every cent on the ride")
	assert_eq(res.inverse.size(), 1, "one undo command")
	for inv: Dictionary in res.inverse:
		assert_true(p.execute(inv).ok, "undo runs")
	assert_eq(p.rides.ride(r.id), null, "gone")
	assert_eq(p.finance.cash, cash, "all money back")
	assert_true(p.world.element_blocker(Vector2i(20, 30), 0, 255).is_empty(), "the land is clear again")


func test_check_is_pure() -> void:
	var p: Park = _money_park()
	var before: String = SaveStore.state_hash(p)
	var cmd: Dictionary = DesignArea.design_place(_hopper().to_dict(), 20, 30, Z, 2)
	assert_true(p.check(cmd).ok)
	assert_true(DesignArea.check_design(p, _hopper(), 20, 30, Z, 1).ok)
	assert_false(p.check(DesignArea.design_place(_hopper().to_dict(), 1, 1, Z, 2)).ok)
	assert_eq(SaveStore.state_hash(p), before)
	assert_eq(p.rides.ids.size(), 0)


func test_check_names_the_first_problem_and_its_place() -> void:
	var p: Park = _money_park()
	var d: TrackDesign = _hopper()
	# Land not owned under the lift hill (piece 3, local (0, -7)).
	var hole: Vector2i = Vector2i(20, 30) + Vector2i(0, -9)
	p.world.set_owned(hole, false)
	var res: CommandResult = DesignArea.check_design(p, d, 20, 30, Z, 0)
	assert_false(res.ok)
	assert_eq(res.error, "not_owned")
	assert_eq(res.data.get("tile"), [hole.x, hole.y])
	assert_true(int(res.data["index"]) > 0, "a piece, not the station")
	assert_true(str(res.data.get("piece", "")) != "", "the piece's name")
	# Off the map.
	var off: CommandResult = DesignArea.check_design(p, d, 2, 30, Z, 3)
	assert_eq(off.error, "off_map")
	# The station itself in the way of something.
	p.world.set_owned(Vector2i(40, 30), false)
	var station: CommandResult = DesignArea.check_design(p, d, 40, 32, Z, 0)
	assert_eq(station.error, "not_owned")
	assert_eq(int(station.data["index"]), 0)
	# Heights.
	assert_eq(DesignArea.check_design(p, d, 20, 30, -1, 0).error, "too_low")
	assert_eq(DesignArea.check_design(p, d, 20, 30, World.MAX_HEIGHT + 1, 0).error, "too_high")


func test_a_raised_design_costs_its_supports() -> void:
	var p: Park = _money_park()
	var flat: CommandResult = DesignArea.check_design(p, _hopper(), 20, 30, Z, 0)
	var raised: CommandResult = DesignArea.check_design(p, _hopper(), 20, 30, Z + 6, 0)
	assert_true(flat.ok and raised.ok)
	assert_true(raised.cost > flat.cost, "supports cost more up high")
	assert_eq((raised.data["skipped"] as Array).size(), 2, "gates can't stand in the air")
	assert_eq((raised.data["gates"] as Array).size(), 0)


func test_gates_that_do_not_fit_are_left_out() -> void:
	var p: Park = _money_park()
	var entrance: Vector2i = Vector2i(20, 30) + Vector2i(-1, -1)
	p.world.set_owned(entrance, false)
	var res: CommandResult = _place(p, _hopper(), Vector2i(20, 30), Z, 0)
	assert_true(res.ok, res.error)
	var skipped: Array = res.data["skipped"]
	assert_eq(skipped.size(), 1)
	assert_eq(str((skipped[0] as Dictionary)["which"]), "entrance")
	var r: Ride = p.rides.ride(int(res.data["id"]))
	assert_eq(r.entrance, Vector2i(-1, -1), "the player places it")
	assert_eq(r.exit, Vector2i(20, 30) + Vector2i(-1, -4))


func test_no_cash() -> void:
	var p: Park = _money_park(100000)
	var res: CommandResult = DesignArea.check_design(p, _hopper(), 20, 30, Z, 0)
	assert_eq(res.error, "no_cash")
	assert_eq(res.cost, _hopper().flat_cost)
	assert_eq(int(res.data["cost"]), _hopper().flat_cost)
	assert_eq(int(res.data["cash"]), 100000)
	assert_false(_place(p, _hopper(), Vector2i(20, 30), Z, 0).ok)
	assert_eq(p.rides.ids.size(), 0, "nothing built")
	assert_eq(p.finance.cash, 100000)


func test_what_this_park_lacks() -> void:
	var p: Park = _money_park()
	var sd: ScenarioDef = ScenarioDef.new()
	sd.available = PackedStringArray(["carousel"])
	p.scenario.def = sd
	var d: TrackDesign = _hopper()
	assert_eq(d.availability(p), {"error": "not_in_park", "name": d.ride_def.name})
	assert_eq(DesignArea.check_design(p, d, 20, 30, Z, 0).error, "not_in_park")
	sd.available = PackedStringArray()
	sd.research = PackedStringArray(["junior_coaster"])
	assert_eq(DesignArea.check_design(p, d, 20, 30, Z, 0).error, "research")
	# A family still to research: block brakes on this type.
	sd.research = PackedStringArray(["block_brakes"])
	var body: Dictionary = d.to_dict()
	var front: Array = (body["front"] as Array).duplicate()
	front[18] = "straight:block:60"
	body["front"] = front
	var blocked: TrackDesign = TrackDesign.from_dict(body, _defs())
	assert_eq(blocked.problem, "")
	assert_eq(blocked.availability(p), {"error": "research", "name": "Block brakes"})
	sd.research = PackedStringArray()
	assert_eq(blocked.availability(p), {})


func test_the_same_commands_give_the_same_park() -> void:
	var hashes: PackedStringArray = PackedStringArray()
	for run: int in 2:
		var p: Park = _designer()
		var res: CommandResult = _place(p, _hopper(), AT, Z, 2)
		_run_test(p, int(res.data["id"]))
		for i: int in 50:
			p.tick()
		hashes.append(SaveStore.state_hash(p))
	assert_eq(hashes[0], hashes[1])


func test_edit_spot_opens_a_design_in_the_middle_of_the_field() -> void:
	var p: Park = _designer()
	var spot: Dictionary = DesignArea.edit_spot(p, _hopper())
	assert_false(spot.is_empty())
	var res: CommandResult = _place(p, _hopper(), Vector2i(int(spot["x"]), int(spot["y"])), int(spot["z"]), int(spot["rot"]))
	assert_true(res.ok, res.error)
	var box: Array = res.data["box"]
	assert_true(absi((int(box[0]) + int(box[2])) - 63) <= 1 and absi((int(box[1]) + int(box[3])) - 63) <= 1, "centered: %s" % str(box))
