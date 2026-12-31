# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Scenario data made by the editor (DESIGN 4.3): every one of our scenarios
## goes to an editing session and back without a difference a player could
## meet, and a damaged or forged file is refused with a sentence, never a
## crash.

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


# The round trip ------------------------------------------------------------------

func _land_of(p: Park) -> Array:
	var owned: Array = []
	var sale: Array = []
	for i: int in p.world.width * p.world.height:
		owned.append(int(p.world.owned[i]))
		sale.append(0 if p.world.owned[i] == 1 else p.world.sale[i])
	return [owned, sale]


## Everything a player meets at the start, without ids. Not the path
## pieces' scenario flag: a data file's start path comes back as a
## pre-built path, which counts at list cost in park value (DESIGN 4.3).
func _park_facts(p: Park) -> Dictionary:
	var w: World = p.world
	var nodes: Array = []
	var litter: int = 0
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		var links: Array = []
		for dir: int in 4:
			var m: PathNode = w.paths.node(n.links[dir])
			links.append("" if m == null else "%d,%d,%d" % [m.tile.x, m.tile.y, m.z])
		nodes.append([n.tile.x, n.tile.y, n.z, n.slope, n.kind, n.style, Array(n.items), Array(n.item_broken), links])
		litter += n.litter
	nodes.sort()
	var scenery: Array = []
	for id: int in w.scenery_ids:
		var s: Dictionary = w.scenery[id]
		scenery.append([s["def"], (s["tile"] as Vector2i).x, (s["tile"] as Vector2i).y, s["rot"], s["z"], s["to"], s["scen"],
			int(s.get("edge", -1)), int(s.get("level", -1)), int(s.get("roof", 0))])
	scenery.sort()
	var rides: Array = []
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		var e: Array = [r.def.id, r.name, int(r.state), r.price, r.condition, r.age_start, r.tile.x, r.tile.y, r.rot,
			r.entrance.x, r.entrance.y, r.exit.x, r.exit.y, r.laps, r.min_wait_s, r.max_wait_s, r.load_rule, r.inspect_days,
			r.duration_s, r.power, r.needs_test]
		if r.track != null:
			var pieces: Array = []
			for seg: TrackSegment in r.track.segments:
				pieces.append(seg.piece)
			e.append_array([r.track.station_tile.x, r.track.station_tile.y, r.track.station_z, r.track.station_dir, pieces,
				r.track.train_count, r.track.cars, r.track.excitement, r.track.intensity, r.track.nausea])
		rides.append(e)
	rides.sort()
	var stalls: Array = []
	for id: int in p.stalls.ids:
		var st: Stall = p.stalls.stall(id)
		stalls.append([st.def.id, st.tile.x, st.tile.y, st.rot, st.price, st.open])
	stalls.sort()
	var team: Array = []
	for id: int in p.staff.ids:
		var m: StaffMember = p.staff.member(id)
		team.append([m.kind, m.level, Array(m.zone), m.duties])
	team.sort()
	var gate: PathNode = w.paths.node(w.gate_node)
	var arrival: PathNode = w.paths.node(w.arrival_node)
	var f: Finance = p.finance
	return {
		"size": [w.width, w.height], "corners": Array(w.corners), "water": Array(w.water), "paint": Array(w.paint),
		"gate": [w.gate_tile.x, w.gate_tile.y, w.gate_dir, gate.z if gate != null else -1],
		"arrival": [arrival.tile.x, arrival.tile.y] if arrival != null else [],
		"nodes": nodes, "litter": litter, "scenery": scenery, "rides": rides, "stalls": stalls, "staff": team,
		"money": [f.cash, f.loan, f.max_loan, f.loan_rate, f.admission, f.entrance_fee],
		"value": p.rides.entry_value,
	}


func _def_facts(d: ScenarioDef) -> Dictionary:
	var out: Dictionary = {}
	for key: String in ["name", "blurb", "difficulty", "start_month", "cash", "guest_cash_min", "guest_cash_max", "guest_limit",
			"park_rating", "loan", "max_loan", "loan_rate", "admission", "objective", "milestones", "available", "research",
			"live_rating", "vandalism", "night", "gardens", "no_loss", "vip", "map_size"]:
		out[key] = d.get(key)
	out["climate"] = d.climate if d.climate != "" else "temperate"
	return out


## A campaign scenario as a player starts it, against the same scenario
## opened in the editor, saved as data and started again.
func _round_trip(id: String) -> void:
	var def: ScenarioDef = _defs().scenario(id)
	var a: Park = Park.new(_defs(), 1)
	a.scenario.start(a, def)
	var session: Park = ScenarioEditor.open(_defs(), def)
	var data: Dictionary = ScenarioEditor.to_scenario(session)
	data["id"] = "my_round_trip"
	var played: Dictionary = ScenarioEditor.play_data(JSON.parse_string(JSON.stringify(data)), _defs())
	var b: Park = played["park"]
	assert_not_null(b, "%s loads back: %s" % [id, str(played["errors"])])
	if b == null:
		return
	assert_eq(played["errors"], a.scenario.start_errors, "%s places as cleanly" % id)
	_same_parks(id, a, b)
	var da: Dictionary = _def_facts(def)
	var db: Dictionary = _def_facts(b.scenario.def)
	var dk: Array = da.keys()
	dk.sort()
	for key: String in dk:
		assert_eq(JSON.stringify(db[key]), JSON.stringify(da[key]), "%s: %s" % [id, key])
	# The milestones and the goal read the same in both parks.
	assert_eq(b.scenario.milestones_done.size(), a.scenario.milestones_done.size())


func _same_parks(id: String, a: Park, b: Park) -> void:
	var a_facts: Dictionary = _park_facts(a)
	var b_facts: Dictionary = _park_facts(b)
	var keys: Array = a_facts.keys()
	keys.sort()
	for key: String in keys:
		var same: bool = JSON.stringify(b_facts[key]) == JSON.stringify(a_facts[key])
		assert_true(same, "%s: %s" % [id, key])
		if not same and (a_facts[key] is Array):
			_first_difference(id + " " + key, a_facts[key], b_facts[key])
	var land_a: Array = _land_of(a)
	var land_b: Array = _land_of(b)
	assert_true(land_a[0] == land_b[0], "%s: owned land" % id)
	assert_true(land_a[1] == land_b[1], "%s: land for sale" % id)


func _first_difference(where: String, a: Array, b: Array) -> void:
	if a.size() != b.size():
		fail("%s: %d entries against %d" % [where, a.size(), b.size()])
	for i: int in mini(a.size(), b.size()):
		if JSON.stringify(a[i]) != JSON.stringify(b[i]):
			fail("%s[%d]: %s against %s" % [where, i, JSON.stringify(a[i]).left(300), JSON.stringify(b[i]).left(300)])
			return


func test_every_scenario_goes_to_a_draft_and_back() -> void:
	var ids: Array = _defs().scenarios.keys()
	ids.sort()
	assert_true(ids.size() >= 21, "all our scenarios")
	for id: String in ids:
		_round_trip(id)


## No wall, fence or hedge of a scenario file goes missing without a line:
## every edge piece entry of a starting park stands where it asks, on the
## side it asks for, every park starts with no error, and the editor keeps
## each edge piece's side and level.
func test_no_edge_piece_in_a_scenario_file_is_dropped() -> void:
	var ids: Array = _defs().scenarios.keys()
	ids.sort()
	var entries: int = 0
	var found: int = 0
	var parks: int = 0
	for id: String in ids:
		var def: ScenarioDef = _defs().scenario(id)
		if def.designer or def.editor:
			continue
		parks += 1
		var p: Park = Park.new(_defs(), 1)
		p.scenario.start(p, def)
		assert_eq(Array(p.scenario.start_errors), [], "%s starts with no error" % id)
		var w: World = p.world
		for item: Variant in SimRead.array_at(def.existing, "scenery", StartingPark.MAX_ITEMS):
			if not (item is Dictionary):
				continue
			var d: Dictionary = item
			var sd: SceneryDef = _defs().scenery_item(SimRead.text_at(d, "def", ""))
			if not WorldArea.is_edge_def(sd):
				continue
			entries += 1
			var tile: Vector2i = Vector2i(int(d["x"]), int(d["y"]))
			var side: int = int(d["side"]) if d.has("side") else posmod(4 - int(d.get("rot", 0)), 4)
			var here: bool = false
			for piece: int in w.edge_pieces(tile, side):
				here = here or (piece != 0 and str(w.scenery_item(piece)["def"]) == sd.id)
			assert_true(here, "%s: %s at %s side %d stands" % [id, sd.id, str(tile), side])
			found += 1 if here else 0
		# Every scatter entry with a side gives edge pieces, never whole tile ones.
		for entry: Variant in SimRead.array_at(def.map, "scatter", StartingPark.MAX_SCATTER):
			if not (entry is Dictionary and (entry as Dictionary).has("side")):
				continue
			for pair: Array in StartingPark.scatter_mix(entry):
				for sid: int in w.scenery_ids:
					var s: Dictionary = w.scenery[sid]
					if str(s["def"]) == str(pair[0]) and WorldArea.is_edge_def(_defs().scenery_item(str(pair[0]))):
						assert_true(s.has("edge"), "%s: %s at %s from a scatter with a side is an edge piece" % [id, s["def"], str(s["tile"])])
	assert_true(parks >= 21, "all our parks")
	assert_true(entries > 40, "the files hold edge pieces: %d" % entries)
	assert_eq(found, entries, "every one stands")


func test_a_campaign_scenario_opens_as_a_copy() -> void:
	var session: Park = ScenarioEditor.open(_defs(), _defs().scenario("s02_brookside_commons"))
	assert_eq(session.scenario.draft.id, "", "saving makes a new scenario")
	var data: Dictionary = ScenarioEditor.to_scenario(session)
	assert_true(str(data["id"]).begins_with(ScenarioDef.PLAYER_PREFIX))


func test_a_scenario_file_reads_back_into_the_editor() -> void:
	var session: Park = ScenarioEditor.open(_defs(), _defs().scenario("s05_old_gristmill_fair"))
	var data: Dictionary = ScenarioEditor.to_scenario(session)
	data["id"] = "my_again"
	var def: ScenarioDef = DefLoader.new().read_scenario(JSON.parse_string(JSON.stringify(data)), _defs())
	assert_not_null(def)
	var again: Park = ScenarioEditor.open(_defs(), def)
	assert_eq(again.scenario.draft.id, "my_again", "a player's scenario keeps its id")
	var data2: Dictionary = ScenarioEditor.to_scenario(again)
	var first: Park = ScenarioEditor.play_data(JSON.parse_string(JSON.stringify(data)), _defs())["park"]
	var second: Park = ScenarioEditor.play_data(JSON.parse_string(JSON.stringify(data2)), _defs())["park"]
	assert_not_null(second)
	if first != null and second != null:
		_same_parks("read back", first, second)


# Damaged and forged files ---------------------------------------------------------

func _good_data() -> Dictionary:
	var session: Park = ScenarioEditor.open(_defs(), _defs().scenario("s05_old_gristmill_fair"))
	var data: Dictionary = ScenarioEditor.to_scenario(session)
	data["id"] = "my_hostile"
	return JSON.parse_string(JSON.stringify(data))


func _refused(text: String, why: String) -> void:
	var got: Dictionary = ScenarioStore.read_text(text, "hostile", _defs())
	assert_null(got["def"], why)
	assert_true(str(got["problem"]).length() > 10, "%s says why" % why)


func _refused_data(data: Variant, why: String) -> void:
	_refused(JSON.stringify(data), why)


func test_the_good_file_reads() -> void:
	var got: Dictionary = ScenarioStore.read_text(JSON.stringify(_good_data()), "hostile", _defs())
	assert_not_null(got["def"], str(got["problem"]))


func test_files_that_are_not_scenarios() -> void:
	_refused("", "empty")
	_refused("not json at all", "not JSON")
	_refused("[1, 2, 3]", "a list")
	_refused("{}", "no id")
	_refused("{\"id\": \"my_hostile\"", "cut off")
	var data: Dictionary = _good_data()
	data["id"] = "my_someone_else"
	_refused_data(data, "an id that is not its own")


func test_ids_that_are_not_a_players() -> void:
	var data: Dictionary = _good_data()
	for id: Variant in ["s02_brookside_commons", "../../parks/x", "MY_CAPS", "", 5, null, "my_" + "a".repeat(80)]:
		data["id"] = id
		var loader: DefLoader = DefLoader.new()
		assert_null(loader.read_scenario(data, _defs()), str(id))
		assert_false(loader.errors.is_empty())


func test_keys_only_code_may_set() -> void:
	for key: String in ["editor", "custom", "custom_data", "designer", "bogus_key"]:
		var data: Dictionary = _good_data()
		data[key] = true
		_refused_data(data, key)


func test_numbers_out_of_range_or_of_the_wrong_kind() -> void:
	var cases: Array = [
		["cash", -5], ["cash", 1.5], ["cash", "100"], ["cash", 1e300], ["guest_limit", 5000], ["start_month", 12],
		["difficulty", 0], ["loan_rate", -1], ["map_size", [10000, 10000]], ["map_size", [8]], ["admission", "free"],
		["objective", {"kind": "guests", "target": 5000}], ["objective", {"kind": "fly"}], ["name", 7],
		["available", ["no_such_ride"]], ["research", [5]], ["night", "yes"],
	]
	for c: Array in cases:
		var data: Dictionary = _good_data()
		data[c[0]] = c[1]
		_refused_data(data, "%s = %s" % [c[0], str(c[1])])


func test_damaged_maps() -> void:
	var size: Array = _good_data()["map_size"]
	var w: int = int(size[0])
	var h: int = int(size[1])
	var cases: Array = [
		["corners", []], ["corners", "flat"], ["corners", [[12, (w + 1) * (h + 1)]]],
		["corners", _flat_rows(h + 1, w + 1, 999)], ["corners", _flat_rows(h, w + 1, 12)], ["corners", _flat_rows(h + 1, w, 12)],
		["water_tiles", _flat_rows(h, w, -1)], ["paint_tiles", _flat_rows(h, w, 99)], ["owned_tiles", _flat_rows(h, w, 2)],
		["sale_tiles", _flat_rows(h, w, 1000000000000)], ["gate", {"x": w + 5, "y": 1, "dir": 0}], ["gate", "here"],
		["road", [[[1, 1, 999, -1]]]], ["road", "a road"], ["road", [[]]], ["arrival", [1]],
		["scenery", [[["tree", 1, 1, 0, 5, 2]]]], ["scenery", [[["tree", 1, 1]]]], ["scenery", "trees"],
	]
	for c: Array in cases:
		var data: Dictionary = _good_data()
		data["map"][c[0]] = c[1]
		_refused_data(data, "map %s" % c[0])


func test_a_recipe_map_that_would_be_skipped_is_refused() -> void:
	var data: Dictionary = _good_data()
	var hills: Array = []
	for i: int in 300:
		hills.append({"x": 5, "y": 5, "r": 3, "h": 2})
	data["map"] = {"base": 12, "hills": hills, "owned": [2, 2, 30, 30], "gate": {"x": 10, "y": 40, "dir": 2}}
	_refused_data(data, "too many hills")
	data["map"]["hills"] = [{"x": 5, "y": 5, "r": 500, "h": 2}]
	_refused_data(data, "a hill out of range")
	data["map"]["hills"] = [{"x": 5, "y": 5, "r": 5, "h": 2}]
	data["map"]["lakes"] = []
	_refused_data(data, "an unknown map key")


func test_stacked_road_pieces_are_refused() -> void:
	var data: Dictionary = _good_data()
	var road: Array = data["map"]["road"]
	assert_false(road.is_empty())
	data["map"]["road"] = road + [[road[0][0]]]
	_refused_data(data, "a road stroke twice")
	data = _good_data()
	var gate: Dictionary = data["map"]["gate"]
	data["map"]["road"] = (data["map"]["road"] as Array) + [[[gate["x"], gate["y"], gate["z"], -1]]]
	_refused_data(data, "a road piece on the gate")
	assert_eq(StartingPark._road_overlap([[[3, 3, 12, -1]], [[3, 3, 20, -1]]], null), "", "one above the other is fine")


func _flat_rows(rows: int, cols: int, value: int) -> Array:
	var out: Array = []
	for i: int in rows:
		out.append([value, cols])
	return out


func test_lists_too_long_or_too_deep() -> void:
	var data: Dictionary = _good_data()
	var many: Array = []
	for i: int in 5000:
		many.append("carousel")
	data["available"] = many
	_refused_data(data, "a long list")
	data = _good_data()
	var deep: Dictionary = {}
	var at: Dictionary = deep
	for i: int in 40:
		at["x"] = {}
		at = at["x"]
	data["vip"] = deep
	_refused_data(data, "deep nesting")
	data = _good_data()
	var pieces: Array = []
	for i: int in 3000:
		pieces.append("straight")
	data["existing"]["coasters"] = [{"def": "junior_coaster", "x": 5, "y": 5, "dir": 0, "pieces": pieces}]
	_refused_data(data, "a coaster too long")
	_refused(" ".repeat(ScenarioStore.MAX_SCENARIO_BYTES + 1), "a huge file")


func test_a_file_that_reads_but_does_not_fit_is_played_with_its_problems() -> void:
	var data: Dictionary = _good_data()
	# A scenery item from a later version: the file reads, the item is skipped.
	data["map"]["scenery"] = [[["a_tree_from_the_future", 2, 2, 0, 12, 20]]]
	var played: Dictionary = ScenarioEditor.play_data(data, _defs())
	assert_not_null(played["park"])
	assert_false((played["errors"] as PackedStringArray).is_empty())


func test_bad_text_never_crashes() -> void:
	var good: String = JSON.stringify(_good_data())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	for i: int in 30:
		var cut: String = good.left(rng.randi_range(0, good.length()))
		var at: int = rng.randi_range(0, maxi(0, cut.length() - 1))
		var broken: String = cut.substr(0, at) + "9" + cut.substr(at + 1)
		var got: Dictionary = ScenarioStore.read_text(broken, "hostile", _defs())
		assert_true(got["def"] == null or str(got["problem"]) == "", "a result either way")
