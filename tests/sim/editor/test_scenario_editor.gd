# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The scenario editor without screens (DESIGN 4.3, UX 11.2): editing
## sessions, the list of problems, undo of every editor command, test play
## and saving a session. The round trip of every scenario and hostile files
## are in test_scenario_files.gd.

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## A new 48 by 48 session with land, a gate at (24, 30) facing +y, a road
## from the bottom edge up to it, and the arrival point on the edge.
func _ready_session() -> Park:
	var p: Park = ScenarioEditor.new_session(_defs(), 48, 48)
	assert_true(p.execute(ScenarioEditArea.land(Rect2i(4, 4, 40, 27), "owned")).ok, "land")
	assert_true(p.execute(ScenarioEditArea.land(Rect2i(4, 31, 40, 4), "sale", 5000)).ok, "sale")
	assert_true(p.execute(ScenarioEditArea.land(Rect2i(23, 31, 3, 4), "none")).ok, "not for sale by the road")
	assert_true(p.execute(ScenarioEditArea.gate(24, 30, 2)).ok, "gate")
	var tiles: Array = []
	for y: int in range(47, 30, -1):
		tiles.append([24, y, 12, -1])
	var r: CommandResult = p.execute(ScenarioEditArea.road(tiles))
	assert_true(r.ok, "road %s" % r.error)
	assert_true(p.execute(ScenarioEditArea.arrival(24, 47)).ok, "arrival")
	return p


func _codes(p: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for item: Dictionary in ScenarioEditor.problems(p):
		out.append(str(item["code"]))
	return out


# Sessions -----------------------------------------------------------------------

func test_a_new_session_stands_still_and_builds_for_free() -> void:
	var p: Park = ScenarioEditor.new_session(_defs(), 64, 40)
	assert_eq(p.world.width, 64)
	assert_eq(p.world.height, 40)
	assert_true(ScenarioEditor.is_session(p))
	var tick_before: int = p.clock.tick
	for i: int in 50:
		p.tick()
	assert_eq(p.clock.tick, tick_before, "time stands still")
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(r.ok, "any ride can be placed: %s" % r.error)
	assert_true(p.execute(LandArea.raise(Rect2i(30, 30, 3, 3), 2)).ok, "terrain anywhere")
	assert_eq(p.finance.cash, cash, "building is free")


func test_a_coaster_test_runs_at_once_in_a_session() -> void:
	var session: Park = ScenarioEditor.open(_defs(), _defs().scenario("s05_old_gristmill_fair"))
	var tracked: Ride = null
	for id: int in session.rides.ids:
		if session.rides.ride(id).track != null:
			tracked = session.rides.ride(id)
	if tracked == null:
		fail("s05 has a coaster to test")
		return
	session.execute(RideArea.ride_close(tracked.id))
	assert_true(session.execute(RideArea.ride_test(tracked.id, false)).ok)
	session.tick()
	assert_ne(int(tracked.track.test_state), int(TrackRide.TestState.RUNNING), "the lap ran in one tick")


func test_editor_commands_refuse_outside_a_session() -> void:
	var p: Park = Park.new(_defs(), 1)
	p.scenario.start(p, _defs().scenario("clover_meadow_slice"))
	var r: CommandResult = p.execute(ScenarioEditArea.rule("cash", 5))
	assert_false(r.ok)
	assert_eq(r.error, "not_editing")


func test_a_finished_session_has_no_problems() -> void:
	var p: Park = _ready_session()
	assert_eq(_codes(p), PackedStringArray())


func test_problems_name_the_step_and_say_what_is_wrong() -> void:
	var p: Park = ScenarioEditor.new_session(_defs(), 48, 48)
	var codes: PackedStringArray = _codes(p)
	for code: String in ["no_gate", "no_land", "no_arrival"]:
		assert_true(codes.has(code), code)
	for item: Dictionary in ScenarioEditor.problems(p):
		assert_eq(int(item["step"]), 1)
		assert_true(str(item["text"]).length() > 10)
	assert_true(p.execute(ScenarioEditArea.info("", "", 1)).ok)
	assert_true(_codes(p).has("no_name"))


func test_problems_are_pure() -> void:
	var p: Park = _ready_session()
	p.execute(RideArea.ride_place("carousel", 40, 40, 0))
	var before: String = SaveStore.state_hash(p)
	ScenarioEditor.problems(p)
	ScenarioEditor.to_scenario(p)
	assert_eq(SaveStore.state_hash(p), before)


func test_gate_not_flat_is_a_problem() -> void:
	var p: Park = _ready_session()
	p.world.corners[30 * 49 + 26] += 1
	assert_true(_codes(p).has("gate_not_flat"))


func test_road_must_join_the_arrival_point_to_the_gate() -> void:
	var p: Park = _ready_session()
	assert_true(p.execute(ScenarioEditArea.road_remove([[24, 40, 12]])).ok)
	assert_true(_codes(p).has("road_not_joined"))


func test_road_stays_off_park_land() -> void:
	var p: Park = _ready_session()
	var r: CommandResult = p.execute(ScenarioEditArea.road([[10, 10, 12, -1]]))
	assert_false(r.ok)
	assert_eq(r.error, "road_inside")
	assert_true(p.execute(ScenarioEditArea.land(Rect2i(24, 40, 1, 1), "owned")).ok)
	assert_true(_codes(p).has("road_inside"))


func test_arrival_must_be_a_road_tile_on_the_edge() -> void:
	var p: Park = _ready_session()
	assert_eq(p.execute(ScenarioEditArea.arrival(24, 40)).error, "not_edge")
	assert_eq(p.execute(ScenarioEditArea.arrival(0, 10)).error, "no_road")


func test_no_ride_at_all_is_a_problem() -> void:
	var p: Park = _ready_session()
	var ride_ids: Array = _defs().rides.keys()
	ride_ids.sort()
	for id: String in ride_ids:
		assert_true(p.execute(ScenarioEditArea.content(id, "none")).ok, id)
	assert_true(_codes(p).has("no_ride"))
	assert_true(p.execute(ScenarioEditArea.content("carousel", "research", 0)).ok)
	assert_false(_codes(p).has("no_ride"), "researchable counts")


func test_impossible_goals_are_problems() -> void:
	var p: Park = _ready_session()
	assert_true(p.execute(ScenarioEditArea.rule("guest_limit", 500)).ok)
	assert_true(p.execute(ScenarioEditArea.goal({"kind": "guests", "target": 800, "rating": 600, "deadline_months": 24}, [])).ok)
	assert_true(_codes(p).has("goal_guests"))
	assert_true(p.execute(ScenarioEditArea.goal({"kind": "rescue", "rating": 600, "guests": 100, "months": 12, "deadline_months": 6}, [])).ok)
	assert_true(_codes(p).has("goal_months"))
	assert_true(p.execute(ScenarioEditArea.goal({"kind": "repay_loan", "value": 1000000, "guests": 100, "deadline_months": 24}, [])).ok)
	assert_true(_codes(p).has("goal_loan"))
	assert_true(p.execute(ScenarioEditArea.rule("loan", 500000)).ok)
	assert_true(_codes(p).has("loan"), "loan above the most the park may borrow")
	for item: Dictionary in ScenarioEditor.problems(p):
		assert_eq(int(item["step"]), 4, str(item["code"]))


func test_a_coaster_goal_needs_a_coaster_type() -> void:
	var p: Park = _ready_session()
	assert_true(p.execute(ScenarioEditArea.goal({"kind": "coasters", "target": 2, "excitement": 600, "deadline_months": 36}, [])).ok)
	assert_false(_codes(p).has("goal_coasters"))
	var ride_ids: Array = _defs().rides.keys()
	ride_ids.sort()
	for id: String in ride_ids:
		if _defs().rides[id].category == "coaster":
			p.execute(ScenarioEditArea.content(id, "none"))
	assert_true(_codes(p).has("goal_coasters"))


func test_objects_on_land_the_park_does_not_own_are_problems() -> void:
	var p: Park = _ready_session()
	assert_true(p.execute(RideArea.ride_place("carousel", 40, 40, 0)).ok)
	assert_true(_codes(p).has("outside"))


# Content -------------------------------------------------------------------------

func test_content_states_and_research_order() -> void:
	var p: Park = _ready_session()
	var d: ScenarioDraft = p.scenario.draft
	assert_eq(d.content_state("carousel"), "available")
	assert_true(p.execute(ScenarioEditArea.content("carousel", "research", 0)).ok)
	assert_true(p.execute(ScenarioEditArea.content("go_karts", "research", 0)).ok)
	assert_true(p.execute(ScenarioEditArea.content("big_wheel", "none")).ok)
	assert_eq(d.research, PackedStringArray(["go_karts", "carousel"]))
	assert_eq(d.content_state("carousel"), "research")
	assert_eq(d.content_state("big_wheel"), "none")
	assert_eq(d.content_state("swing_tower"), "available")
	assert_false(p.execute(ScenarioEditArea.content("no_such_thing", "none")).ok)


func test_scenery_themes_are_offered_as_one_item_each() -> void:
	var offered: PackedStringArray = ScenarioEditor.content_ids(_defs())
	var known: PackedStringArray = ScenarioEditor.known_content_ids(_defs())
	var themed: String = ""
	var ids: Array = _defs().scenery.keys()
	ids.sort()
	for id: String in ids:
		if Research.THEME_TIERS.has((_defs().scenery[id] as SceneryDef).theme):
			themed = id
			break
	if themed == "":
		fail("some scenery has a theme")
		return
	var theme_id: String = Research.THEME_PREFIX + (_defs().scenery[themed] as SceneryDef).theme
	assert_true(offered.has(theme_id))
	assert_false(offered.has(themed), "a themed piece is not offered on its own")
	assert_true(known.has(themed), "but a scenario that names one keeps it")
	var p: Park = _ready_session()
	assert_true(p.execute(ScenarioEditArea.content(theme_id, "research", 0)).ok)
	assert_eq(p.scenario.draft.content_state(theme_id), "research")
	assert_true(p.execute(ScenarioEditArea.content(themed, "available")).ok, "a piece on its own")
	var played: Dictionary = ScenarioEditor.test_play(p)
	var park: Park = played["park"]
	assert_true(park.scenario.def.research.has(theme_id))
	assert_true(park.scenario.def.available.has(themed))
	assert_eq(park.research.locked_theme(park, themed), "", "the piece named on its own stays open")


# Undo of every editor command ----------------------------------------------------

## What the editor commands change, without ids that a redo hands out anew.
func _snap(p: Park) -> String:
	var w: World = p.world
	var nodes: Array = []
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		var links: Array = []
		for dir: int in 4:
			var m: PathNode = w.paths.node(n.links[dir])
			links.append("" if m == null else "%d,%d,%d" % [m.tile.x, m.tile.y, m.z])
		nodes.append([n.tile.x, n.tile.y, n.z, n.slope, n.kind, n.style, Array(n.items), Array(n.item_broken), links])
	nodes.sort()
	var arrival: PathNode = w.paths.node(w.arrival_node)
	var gate: PathNode = w.paths.node(w.gate_node)
	return JSON.stringify({
		"draft": p.scenario.draft.to_dict(), "w": w.width, "h": w.height, "corners": Array(w.corners),
		"gate": [w.gate_tile.x, w.gate_tile.y, w.gate_dir, gate.z if gate != null else -1],
		"arrival": [arrival.tile.x, arrival.tile.y] if arrival != null else [], "nodes": nodes,
	}, "", true)


func _undo_ok(p: Park, command: Dictionary) -> void:
	var before: String = _snap(p)
	var r: CommandResult = p.execute(command)
	assert_true(r.ok, "%s: %s" % [command["type"], r.error])
	if not r.ok:
		return
	assert_ne(_snap(p), before, "%s changed something" % command["type"])
	assert_false(r.inverse.is_empty(), "%s has an undo" % command["type"])
	for i: int in range(r.inverse.size() - 1, -1, -1):
		var u: CommandResult = p.execute(r.inverse[i])
		assert_true(u.ok, "undo of %s: %s" % [command["type"], u.error])
	var after: String = _snap(p)
	assert_true(after == before, "undo of %s puts it back" % command["type"])


func test_undo_of_every_editor_command() -> void:
	var fresh: Park = ScenarioEditor.new_session(_defs(), 48, 48)
	_undo_ok(fresh, ScenarioEditArea.map_size(80, 64))
	var p: Park = _ready_session()
	_undo_ok(p, ScenarioEditArea.land(Rect2i(0, 0, 10, 10), "owned"))
	_undo_ok(p, ScenarioEditArea.land(Rect2i(2, 2, 20, 6), "sale", 12500))
	_undo_ok(p, ScenarioEditArea.land(Rect2i(5, 5, 30, 20), "none"))
	_undo_ok(p, ScenarioEditArea.gate(20, 20, 1))
	_undo_ok(p, ScenarioEditArea.gate_clear())
	_undo_ok(p, ScenarioEditArea.road([[2, 47, 12, -1], [3, 47, 12, -1], [4, 47, 12, -1]]))
	_undo_ok(p, ScenarioEditArea.road_remove([[24, 47, 12], [24, 46, 12]]))
	p.execute(ScenarioEditArea.road([[25, 47, 12, -1]]))
	_undo_ok(p, ScenarioEditArea.arrival(25, 47))
	_undo_ok(p, ScenarioEditArea.arrival(-1, -1))
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 10, 10, 0))
	var ride_id: int = int(placed.data["id"])
	_undo_ok(p, ScenarioEditArea.ride(ride_id, "state", "broken"))
	_undo_ok(p, ScenarioEditArea.ride(ride_id, "age_months", 30))
	_undo_ok(p, ScenarioEditArea.ride(ride_id, "condition", 55))
	_undo_ok(p, ScenarioEditArea.ride(ride_id, "price_factor", 120))
	var stall: CommandResult = p.execute(RideArea.stall_place(_first_stall(), 16, 10, 0))
	assert_true(stall.ok, stall.error)
	if stall.ok:
		_undo_ok(p, ScenarioEditArea.stall(int(stall.data["id"]), 90))
	var path: CommandResult = p.execute(WorldArea.path_place([WorldArea.ground_tile(p.world, Vector2i(20, 10)), WorldArea.ground_tile(p.world, Vector2i(21, 10))], PathNode.KIND_PATH, "paved"))
	assert_true(path.ok, path.error)
	if path.ok:
		var node_id: int = int(path.data["ids"][0])
		var item: CommandResult = p.execute(WorldArea.item_place(node_id, 1, _first_item()))
		assert_true(item.ok, "item %s" % item.error)
		_undo_ok(p, ScenarioEditArea.item(node_id, 1, true))
	_undo_ok(p, ScenarioEditArea.litter(300, 77))
	_undo_ok(p, ScenarioEditArea.content("carousel", "research", 0))
	_undo_ok(p, ScenarioEditArea.content("carousel", "none"))
	_undo_ok(p, ScenarioEditArea.rule("cash", 2500000))
	_undo_ok(p, ScenarioEditArea.rule("night", 1))
	_undo_ok(p, ScenarioEditArea.rule("admission", "both"))
	_undo_ok(p, ScenarioEditArea.rule("climate", "highland"))
	_undo_ok(p, ScenarioEditArea.goal({"kind": "guests", "target": 400, "rating": 600, "deadline_months": 24},
		[{"kind": "guests", "target": 100}]))
	_undo_ok(p, ScenarioEditArea.info("Hill Fair", "A small fair on a hill.", 3))


func _first_stall() -> String:
	var ids: Array = _defs().stalls.keys()
	ids.sort()
	for id: String in ids:
		if _defs().stalls[id].kind == "food":
			return id
	return str(ids[0])


func _first_item() -> String:
	var ids: Array = _defs().scenery.keys()
	ids.sort()
	for id: String in ids:
		if _defs().scenery[id].role == "bench":
			return id
	return ""


func test_map_size_only_while_the_map_is_untouched() -> void:
	var p: Park = ScenarioEditor.new_session(_defs(), 48, 48)
	assert_true(p.execute(ScenarioEditArea.map_size(100, 90)).ok)
	assert_eq(p.world.width, 100)
	assert_eq(p.scenario.draft.owned.size(), 100 * 90)
	assert_true(p.execute(ScenarioEditArea.land(Rect2i(0, 0, 2, 2), "owned")).ok)
	assert_eq(p.execute(ScenarioEditArea.map_size(60, 60)).error, "map_in_use")
	assert_eq(p.execute(ScenarioEditArea.map_size(8, 60)).error, "bad_value")


func test_bad_editor_commands_are_refused() -> void:
	var p: Park = _ready_session()
	for c: Dictionary in [
		ScenarioEditArea.land(Rect2i(-1, 0, 5, 5), "owned"), ScenarioEditArea.land(Rect2i(0, 0, 5, 5), "sale", 0),
		ScenarioEditArea.land(Rect2i(40, 40, 20, 20), "owned"), ScenarioEditArea.gate(0, 0, 1),
		ScenarioEditArea.rule("cash", -5), ScenarioEditArea.rule("guest_limit", 2001), ScenarioEditArea.rule("bogus", 1),
		ScenarioEditArea.rule("admission", "free"), ScenarioEditArea.ride(999, "state", "open"),
		ScenarioEditArea.goal({"kind": "guests"}, []), ScenarioEditArea.info("x", "y", 9),
		{"type": "editor_land_put", "x0": 0, "y0": 0, "x1": 1, "y1": 1, "owned": [1, 1], "sale": [0, 0, 0, 0]},
		{"type": "editor_content_put", "available": ["nothing_like_this"], "research": []},
		ScenarioEditArea.road([[24, 20, 12, -1]]), ScenarioEditArea.road([[1, 1, 99, -1]]),
	]:
		var before: String = _snap(p)
		assert_false(p.execute(c).ok, str(c))
		assert_true(_snap(p) == before, "a refused command changes nothing: %s" % str(c))


# Test play and saving --------------------------------------------------------------

func test_a_test_played_draft_matches_the_saved_scenario() -> void:
	var session: Park = ScenarioEditor.open(_defs(), _defs().scenario("s05_old_gristmill_fair"), 7)
	assert_true(session.execute(ScenarioEditArea.info("Gristmill Copy", "A copy to test with.", 2)).ok)
	var slot: String = ScenarioStore.save_session(session)
	assert_ne(slot, "", ScenarioStore.last_error)
	var played: Dictionary = ScenarioEditor.test_play(session, 9)
	var a: Park = played["park"]
	assert_not_null(a, str(played["errors"]))
	var got: Dictionary = ScenarioStore.load_scenario(slot, _defs())
	assert_not_null(got["def"], str(got["problem"]))
	if a == null or got["def"] == null:
		return
	var b: Park = Park.new(_defs(), 9)
	b.scenario.start(b, got["def"])
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
	for i: int in 200:
		a.tick()
		b.tick()
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b), "and they play the same")
	ScenarioStore.delete_scenario(slot)


func test_test_play_leaves_the_session_alone() -> void:
	var session: Park = _ready_session()
	var before: String = SaveStore.state_hash(session)
	var played: Dictionary = ScenarioEditor.test_play(session)
	assert_not_null(played["park"], str(played["errors"]))
	assert_eq(SaveStore.state_hash(session), before)
	var p: Park = played["park"]
	if p == null:
		return
	assert_true(p.scenario.def.custom)
	assert_eq(p.scenario.def.id, ScenarioEditor.DRAFT_ID)
	assert_true(p.scenario.park_open)
	assert_true(p.finance.enabled)


func test_a_session_saves_and_loads() -> void:
	var p: Park = _ready_session()
	p.execute(ScenarioEditArea.litter(250, 4))
	p.execute(ScenarioEditArea.content("carousel", "research", 0))
	p.execute(RideArea.ride_place("carousel", 10, 10, 0))
	var data: Variant = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var back: Park = SaveStore.park_from_dict(data, _defs())
	assert_not_null(back, SaveStore.last_error)
	if back == null:
		return
	assert_true(ScenarioEditor.is_session(back))
	assert_eq(SaveStore.state_hash(back), SaveStore.state_hash(p))
	assert_eq(back.scenario.draft.litter_count, 250)
	assert_eq(back.scenario.draft.research, PackedStringArray(["carousel"]))
	assert_false(back.finance.enabled, "money stays off")


func test_a_session_save_without_its_draft_is_refused() -> void:
	var p: Park = _ready_session()
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	data["scenario"]["draft"]["owned"] = [1, 3]
	assert_null(SaveStore.park_from_dict(data, _defs()))
	data["scenario"].erase("draft")
	assert_null(SaveStore.park_from_dict(data, _defs()))


func test_a_park_from_a_player_scenario_outlives_the_scenario() -> void:
	var session: Park = _ready_session()
	session.execute(ScenarioEditArea.info("Short Life", "", 1))
	var slot: String = ScenarioStore.save_session(session)
	assert_ne(slot, "", ScenarioStore.last_error)
	var got: Dictionary = ScenarioStore.load_scenario(slot, _defs())
	if got["def"] == null:
		fail(str(got["problem"]))
		return
	var park: Park = Park.new(_defs(), 5)
	park.scenario.start(park, got["def"])
	for i: int in 100:
		park.tick()
	var text: String = JSON.stringify(SaveStore.park_to_dict(park))
	var hash_before: String = SaveStore.state_hash(park)
	# Edit the scenario and save it again, then delete it.
	session.execute(ScenarioEditArea.rule("cash", 123400))
	session.execute(ScenarioEditArea.info("Short Life 2", "", 4))
	assert_eq(ScenarioStore.save_session(session), slot)
	var edited: Park = SaveStore.park_from_dict(JSON.parse_string(text), _defs())
	assert_not_null(edited, SaveStore.last_error)
	if edited != null:
		assert_eq(SaveStore.state_hash(edited), hash_before, "after an edit")
		assert_eq(edited.scenario.def.name, "Short Life")
	ScenarioStore.delete_scenario(slot)
	var gone: Park = SaveStore.park_from_dict(JSON.parse_string(text), _defs())
	assert_not_null(gone, SaveStore.last_error)
	if gone != null:
		assert_eq(SaveStore.state_hash(gone), hash_before, "after a delete")


func test_a_save_with_a_forged_player_scenario_is_refused() -> void:
	var session: Park = _ready_session()
	var played: Dictionary = ScenarioEditor.test_play(session)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(played["park"])))
	data["scenario"]["custom"]["cash"] = -5
	assert_null(SaveStore.park_from_dict(data, _defs()))
	data["scenario"]["custom"]["cash"] = 100
	data["scenario"]["custom"]["id"] = "my_other"
	assert_null(SaveStore.park_from_dict(data, _defs()), "the copy must be the scenario the save names")
	data["scenario"].erase("custom")
	assert_null(SaveStore.park_from_dict(data, _defs()))


func test_player_wins_never_count_for_the_campaign() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	assert_false(progress.record_win("my_hill_fair", 2, 3, 20, 100000, 1))
	assert_false(progress.record_milestones("my_hill_fair", 2))
	assert_false(progress.record_win(ScenarioDef.EDITOR_ID, 2, 3, 20, 100000, 1))
	assert_true(progress.record_win("s02_brookside_commons", 2, 3, 20, 100000, 1))


func test_map_data_is_the_map_of_the_scenario() -> void:
	var p: Park = _ready_session()
	var map: Dictionary = ScenarioEditor.map_data(p)
	assert_eq(JSON.stringify(map, "", true), JSON.stringify(ScenarioEditor.to_scenario(p)["map"], "", true))
	for key: String in ["corners", "water_tiles", "paint_tiles", "owned_tiles", "sale_tiles", "gate", "road", "arrival"]:
		assert_true(map.has(key), key)
	assert_eq(StartingPark.rows(map["owned_tiles"], 48, 48, 0, 1), p.scenario.draft.owned)
