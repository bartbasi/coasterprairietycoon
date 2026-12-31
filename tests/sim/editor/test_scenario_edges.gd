# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Edge pieces and roofs on walls in scenario files (DESIGN 18.1a, 18.1b):
## a house built in the editor comes out the same in the park, a map entry
## keeps its side and level, the "side" key of a starting scenery entry and
## of a scatter entry, old six value entries, and bad values.

const WALL: String = "wall_brick"
const ROOF: String = "candy_roof_gumdrop"
const HOUSE: Vector2i = Vector2i(10, 10)

static var _lib: DefLibrary
static var _base: Dictionary = {}


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## A new 48 by 48 session with land, a gate, a road and the arrival point,
## as in test_scenario_editor.gd.
func _ready_session() -> Park:
	var p: Park = ScenarioEditor.new_session(_defs(), 48, 48)
	assert_true(p.execute(ScenarioEditArea.land(Rect2i(4, 4, 40, 27), "owned")).ok, "land")
	assert_true(p.execute(ScenarioEditArea.gate(24, 30, 2)).ok, "gate")
	var tiles: Array = []
	for y: int in range(47, 30, -1):
		tiles.append([24, y, 12, -1])
	assert_true(p.execute(ScenarioEditArea.road(tiles)).ok, "road")
	assert_true(p.execute(ScenarioEditArea.arrival(24, 47)).ok, "arrival")
	return p


## Edge pieces as [def, x, y, edge, level, rot, z, to] and roofs on walls as
## [def, x, y, roof, z, to], sorted, without ids.
func _edge_facts(p: Park) -> Array:
	var out: Array = []
	for id: int in p.world.scenery_ids:
		var s: Dictionary = p.world.scenery[id]
		var t: Vector2i = s["tile"]
		if s.has("edge"):
			out.append([s["def"], t.x, t.y, int(s["edge"]), int(s["level"]), int(s["rot"]), int(s["z"]), int(s["to"])])
		elif s.has("roof"):
			out.append([s["def"], t.x, t.y, int(s["roof"]), int(s["z"]), int(s["to"])])
	out.sort()
	return out


func _place(p: Park, command: Dictionary) -> void:
	var r: CommandResult = p.execute(command)
	assert_true(r.ok, "%s: %s" % [str(command), r.error])


## Four walls two levels high on HOUSE, a roof on them, and a hedge row.
func _build_house(p: Park) -> void:
	for level: int in 2:
		for side: int in 4:
			_place(p, WorldArea.scenery_place_edge(WALL, HOUSE.x, HOUSE.y, side, level))
	_place(p, WorldArea.scenery_place(ROOF, HOUSE.x, HOUSE.y, 0))
	for x: int in range(14, 20):
		_place(p, WorldArea.scenery_place_edge("hedge", x, 12, 2))


func test_a_house_built_in_the_editor_is_the_same_in_the_park() -> void:
	var session: Park = _ready_session()
	_build_house(session)
	var built: Array = _edge_facts(session)
	assert_eq(built.size(), 8 + 1 + 6, "8 walls, a roof and 6 hedges")
	var roof_found: bool = false
	for e: Array in built:
		roof_found = roof_found or (e[0] == ROOF and int(e[3]) == 2)
	assert_true(roof_found, "the roof stands on two wall levels")
	var played: Dictionary = ScenarioEditor.test_play(session)
	var p: Park = played["park"]
	assert_not_null(p, str(played["errors"]))
	if p == null:
		return
	assert_eq(Array(played["errors"]), [], "it places cleanly")
	assert_eq(JSON.stringify(_edge_facts(p)), JSON.stringify(built), "the same house in the park")
	# Saved and loaded as a session, it is the same house too.
	var back: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(session))), _defs())
	assert_not_null(back, SaveStore.last_error)
	if back != null:
		assert_eq(JSON.stringify(_edge_facts(back)), JSON.stringify(built), "the same house after a session load")


func test_map_entries_carry_side_level_and_roof() -> void:
	var session: Park = _ready_session()
	_build_house(session)
	var map: Dictionary = ScenarioEditor.map_data(session)
	var walls: int = 0
	var roofs: int = 0
	for chunk: Array in map["scenery"]:
		for entry: Array in chunk:
			if entry.size() == 7 and (entry[6] as Dictionary).has("side"):
				walls += 1
			elif entry.size() == 7 and (entry[6] as Dictionary).has("roof"):
				roofs += 1
				assert_eq(int(entry[6]["roof"]), 2)
	assert_eq(walls, 14, "every wall and hedge keeps its side and level")
	assert_eq(roofs, 1, "the roof keeps its wall level")


func test_an_old_six_value_wall_is_a_whole_tile_wall() -> void:
	var session: Park = _ready_session()
	var data: Dictionary = JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(session)))
	data["id"] = "my_old_wall"
	data["map"]["scenery"] = [[[WALL, 12, 12, 1, 12, 15], [WALL, 13, 12, 1, 12, 15]]]
	var played: Dictionary = ScenarioEditor.play_data(data, _defs())
	var p: Park = played["park"]
	assert_not_null(p, str(played["errors"]))
	if p == null:
		return
	assert_eq(Array(played["errors"]), [])
	assert_eq(p.world.scenery_ids.size(), 2)
	for id: int in p.world.scenery_ids:
		var s: Dictionary = p.world.scenery[id]
		assert_false(s.has("edge"), "no side: a whole tile wall, as before")
		assert_true(p.world.has_elements(s["tile"]), "it takes its tile")


func test_bad_extra_values_are_refused() -> void:
	var good: Array = StartingPark.map_scenery([WALL, 1, 2, 0, 12, 15, {"side": 1, "level": 3}])
	assert_eq(good, [WALL, 1, 2, 0, 12, 15, 1, 3, 0, -1])
	assert_eq(StartingPark.map_scenery([ROOF, 1, 2, 0, 15, 18, {"roof": 4}]), [ROOF, 1, 2, 0, 15, 18, -1, 0, 4, -1])
	assert_eq(StartingPark.map_scenery([WALL, 1, 2, 0, 12, 15]), [WALL, 1, 2, 0, 12, 15, -1, 0, 0, -1], "six values as before")
	assert_eq(StartingPark.map_scenery(["poster_fair", 1, 2, 0, 12, 15, {"side": 1, "level": 0, "face": 1}]), ["poster_fair", 1, 2, 0, 12, 15, 1, 0, 0, 1], "a face piece")
	assert_eq(StartingPark.map_scenery(["poster_fair", 1, 2, 0, 12, 15, {"side": 1, "level": 0, "face": 2}]), [], "face 0 or 1")
	for extra: Variant in [{"side": 4, "level": 0}, {"side": 0, "level": 4}, {"side": 0}, {"level": 0}, {"roof": 0},
			{"roof": 5}, {"side": 0, "level": 0, "x": 1}, {"roof": 1, "edge": 0}, {"side": 1.5, "level": 0}, "edge", [1, 0], null]:
		assert_eq(StartingPark.map_scenery([WALL, 1, 2, 0, 12, 15, extra]), [], "refused: %s" % str(extra))
	assert_eq(StartingPark.map_scenery([WALL, 1, 2, 0, 12, 15, {"side": 1, "level": 0}, 9]), [], "eight values")
	var map: Dictionary = {"corners": [], "scenery": [[[WALL, 1, 2, 0, 12, 15, {"side": 9, "level": 0}]]]}
	var lines: String = "\n".join(StartingPark.explicit_map_problems(map, Vector2i(48, 48)))
	assert_true(lines.contains("map scenery[0] items"), lines)


func test_a_map_edge_piece_that_cannot_stand_says_why() -> void:
	var session: Park = _ready_session()
	var data: Dictionary = JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(session)))
	data["id"] = "my_bad_walls"
	data["map"]["scenery"] = [[
		[WALL, 12, 12, 0, 12, 15, {"side": 0, "level": 0}],
		[WALL, 12, 11, 2, 12, 15, {"side": 2, "level": 0}],
		[WALL, 14, 12, 0, 15, 18, {"side": 0, "level": 1}],
		[ROOF, 18, 12, 0, 15, 18, {"roof": 1}],
	]]
	var played: Dictionary = ScenarioEditor.play_data(data, _defs())
	var errors: PackedStringArray = played["errors"]
	var text: String = "\n".join(errors)
	assert_eq(errors.size(), 3, text)
	assert_true(text.contains("(12, 11) side 2 level 0: that place is taken"), "one piece per edge, from either tile: " + text)
	assert_true(text.contains("nothing under it"), text)
	assert_true(text.contains("no walls carry a roof"), text)


func _scenario(existing: Dictionary, map_extra: Dictionary = {}) -> Dictionary:
	if _base.is_empty():
		var session: Park = ScenarioEditor.open(_defs(), _defs().scenario("s02_brookside_commons"))
		_base = JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(session)))
	var data: Dictionary = _base.duplicate(true)
	data["id"] = "my_edges"
	data["existing"] = existing
	data["available"] = []
	data["map_size"] = [48, 48]
	var map: Dictionary = {"base": 12, "owned": [4, 4, 43, 43], "gate": {"x": 24, "y": 43, "dir": 2},
		"road_from": [24, 47], "start_path": [[24, 42], [24, 41], [24, 40]]}
	for key: String in map_extra:
		map[key] = map_extra[key]
	data["map"] = map
	return data


func test_side_on_a_starting_scenery_entry() -> void:
	var data: Dictionary = _scenario({"scenery": [
		{"def": "fence_plain", "x": 10, "y": 10, "rot": 0, "side": 1},
		{"def": "fence_plain", "x": 10, "y": 10, "side": 1},
		{"def": "fence_plain", "x": 12, "y": 10, "rot": 1},
	]})
	var played: Dictionary = ScenarioEditor.play_data(data, _defs())
	var p: Park = played["park"]
	assert_not_null(p, str(played["errors"]))
	if p == null:
		return
	assert_eq(Array(played["errors"]), [])
	var w: World = p.world
	assert_ne(w.edge_piece(Vector2i(10, 10), 1, 0), 0, "on the east side")
	assert_ne(w.edge_piece(Vector2i(10, 10), 1, 1), 0, "a second one stacks on it")
	assert_ne(w.edge_piece(Vector2i(12, 10), 3, 0), 0, "no side: the side its rot faces, as before")
	assert_true(bool(w.scenery_item(w.edge_piece(Vector2i(10, 10), 1, 0))["scen"]), "the scenario's")
	var bad: PackedStringArray = StartingPark.problems({"scenery": [{"def": "fence_plain", "x": 1, "y": 1, "side": 4}]})
	assert_eq(bad.size(), 1)
	assert_true(bad.size() == 1 and bad[0].contains("side"), str(bad))


func _edge_items(p: Park, def_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in p.world.scenery_ids:
		if str(p.world.scenery[id]["def"]) == def_id:
			out.append(p.world.scenery[id])
	return out


func test_a_scatter_row_with_a_side_lines_up() -> void:
	var row: Dictionary = {"def": "fence_picket", "area": [6, 20, 15, 20], "density": 100, "side": 2}
	var played: Dictionary = ScenarioEditor.play_data(_scenario({}, {"scatter": [row]}), _defs())
	var p: Park = played["park"]
	assert_not_null(p, str(played["errors"]))
	if p == null:
		return
	assert_eq(Array(played["errors"]), [])
	var fences: Array[Dictionary] = _edge_items(p, "fence_picket")
	assert_eq(fences.size(), 10, "one on every tile of the row")
	for s: Dictionary in fences:
		assert_eq(int(s.get("edge", -1)), 2, "all on the south side")
		assert_eq(int(s.get("level", -1)), 0)
		assert_eq(int(s["rot"]), World.edge_rot(2), "all facing the same way")
	# Without a side: whole tile items turned at random, as before.
	var old: Dictionary = row.duplicate()
	old.erase("side")
	var q: Park = ScenarioEditor.play_data(_scenario({}, {"scatter": [old]}), _defs())["park"]
	var whole: Array[Dictionary] = _edge_items(q, "fence_picket")
	assert_eq(whole.size(), 10)
	for s: Dictionary in whole:
		assert_false(s.has("edge"), "a whole tile item")
	# The same row twice: the second finds every place taken and says so.
	var twice: Dictionary = ScenarioEditor.play_data(_scenario({}, {"scatter": [row, row]}), _defs())
	var lines: PackedStringArray = twice["errors"]
	assert_eq(lines.size(), 10, "\n".join(lines))
	assert_true(lines.size() > 0 and lines[0].begins_with("map scatter[1] fence_picket at (6, 20) side 2: in the way (occupied)"), str(lines))
	# A mix keeps its other kinds where they were.
	var mix: Dictionary = {"mix": [["hedge", 1], ["tree_oak", 1]], "area": [6, 20, 15, 22], "density": 100, "seed": 5}
	var with_side: Dictionary = mix.duplicate()
	with_side["side"] = 0
	var m1: Park = ScenarioEditor.play_data(_scenario({}, {"scatter": [mix]}), _defs())["park"]
	var m2: Park = ScenarioEditor.play_data(_scenario({}, {"scatter": [with_side]}), _defs())["park"]
	var oaks1: Array = []
	var oaks2: Array = []
	for s: Dictionary in _edge_items(m1, "tree_oak"):
		oaks1.append([s["tile"], s["rot"]])
	for s: Dictionary in _edge_items(m2, "tree_oak"):
		oaks2.append([s["tile"], s["rot"]])
	assert_true(oaks1.size() > 0, "some oaks")
	assert_eq(oaks2, oaks1, "the same oaks, turned the same")
	assert_eq(_edge_items(m2, "hedge").size(), _edge_items(m1, "hedge").size(), "as many hedges")
	var bad: PackedStringArray = StartingPark.recipe_problems({"scatter": [{"def": "hedge", "area": [1, 1, 2, 2], "side": 5}]}, Vector2i(48, 48))
	assert_eq(bad.size(), 1, str(bad))
	# The editor carries the row over as edge pieces.
	var session: Park = ScenarioEditor.open(_defs(), p.scenario.def)
	var data: Dictionary = JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(session)))
	data["id"] = "my_row_again"
	var again: Dictionary = ScenarioEditor.play_data(data, _defs())
	assert_not_null(again["park"], str(again["errors"]))
	if again["park"] != null:
		assert_eq(JSON.stringify(_edge_facts(again["park"])), JSON.stringify(_edge_facts(p)), "the same row after the editor")


## The loader refuses a side on anything but a wall, fence or hedge, and in
## our own files a row of one edge def without a side. A player's older
## scenario without sides still loads.
func test_the_loader_checks_sides_against_the_definitions() -> void:
	for wrong: Dictionary in [
			_scenario({"scenery": [{"def": "tree_oak", "x": 14, "y": 10, "side": 0}]}),
			_scenario({}, {"scatter": [{"def": "tree_oak", "area": [6, 20, 15, 20], "side": 2}]}),
			_scenario({}, {"scatter": [{"mix": [["tree_oak", 1], ["bush_round", 1]], "area": [6, 20, 15, 20], "side": 2}]})]:
		var made: Dictionary = ScenarioEditor.play_data(wrong, _defs())
		assert_null(made["park"], "refused")
		assert_true("\n".join(made["errors"]).contains("side is only for walls, fences and hedges"), str(made["errors"]))
	var session: Park = _ready_session()
	var data: Dictionary = JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(session)))
	data["id"] = "my_tree_side"
	data["map"]["scenery"] = [[["tree_oak", 16, 12, 0, 12, 20, {"side": 0, "level": 0}]]]
	var tree: Dictionary = ScenarioEditor.play_data(data, _defs())
	assert_null(tree["park"], "a drawn map tree with a side is refused")
	assert_true("\n".join(tree["errors"]).contains("not tree_oak"), str(tree["errors"]))
	# A row of one fence without a side: refused in our files, loaded in a player's.
	var row: Dictionary = {"scatter": [{"def": "fence_picket", "area": [6, 20, 15, 20], "density": 100}]}
	var shipped: PackedStringArray = StartingPark.side_problems({}, row, _defs(), true)
	assert_eq(shipped.size(), 1, str(shipped))
	assert_true(shipped.size() == 1 and shipped[0].contains("needs a side"), str(shipped))
	assert_eq(StartingPark.side_problems({}, row, _defs(), false), PackedStringArray(), "a player's file")
	assert_not_null(ScenarioEditor.play_data(_scenario({}, row), _defs())["park"], "and it loads")
	var mix: Dictionary = {"scatter": [{"mix": [["hedge", 1], ["tree_oak", 1]], "area": [6, 20, 15, 20]}]}
	assert_eq(StartingPark.side_problems({}, mix, _defs(), true).size(), 1, "a mix needs it too in our files")
	assert_eq(StartingPark.side_problems({}, mix, _defs(), false), PackedStringArray(), "not in a player's")


func test_our_files_have_no_side_problem() -> void:
	var ids: Array = _defs().scenarios.keys()
	ids.sort()
	for id: String in ids:
		var def: ScenarioDef = _defs().scenario(id)
		assert_eq(StartingPark.side_problems(def.existing, def.map, _defs(), true), PackedStringArray(), id)


## A roof whose walls were partly built after it (review M2): walls north
## and south carry it, east and west come later, then the south wall goes.
## The roof now stands on three walls that are all newer or older than it in
## any order; the draft must come back with every piece.
func test_a_roof_older_than_its_walls_comes_back() -> void:
	var session: Park = _ready_session()
	var walls: Array[int] = []
	for side: int in [0, 2]:
		var r: CommandResult = session.execute(WorldArea.scenery_place_edge(WALL, HOUSE.x, HOUSE.y, side, 0))
		walls.append(int(r.data.get("id", 0)))
	_place(session, WorldArea.scenery_place(ROOF, HOUSE.x, HOUSE.y, 0))
	for side: int in [1, 3]:
		_place(session, WorldArea.scenery_place_edge(WALL, HOUSE.x, HOUSE.y, side, 0))
	var gone: CommandResult = session.execute(WorldArea.scenery_remove(walls[1]))
	assert_true(gone.ok, "three walls still carry it: %s" % gone.error)
	var built: Array = _edge_facts(session)
	assert_eq(built.size(), 4, "3 walls and the roof")
	var played: Dictionary = ScenarioEditor.test_play(session)
	var p: Park = played["park"]
	assert_not_null(p, str(played["errors"]))
	if p == null:
		return
	assert_eq(Array(played["errors"]), [], "no piece lost")
	assert_eq(JSON.stringify(_edge_facts(p)), JSON.stringify(built), "the same house")
	# Ids keep the file's order: the roof is older than two of its walls.
	var roof_id: int = 0
	var newest_wall: int = 0
	for id: int in p.world.scenery_ids:
		if str(p.world.scenery[id]["def"]) == ROOF:
			roof_id = id
		elif p.world.scenery[id].has("edge"):
			newest_wall = maxi(newest_wall, id)
	assert_true(roof_id > 0 and roof_id < newest_wall, "ids in the file's order: roof %d, newest wall %d" % [roof_id, newest_wall])


func test_face_pieces_come_back_from_a_draft_with_their_walls() -> void:
	var session: Park = _ready_session()
	var tile: Vector2i = Vector2i(12, 12)
	assert_true(session.execute(WorldArea.scenery_place_edge(WALL, tile.x, tile.y, 0, 0)).ok)
	assert_true(session.execute(WorldArea.scenery_place_face("poster_fair", tile.x, tile.y, 0, 0, 0)).ok)
	assert_true(session.execute(WorldArea.scenery_place_face("neon_star", tile.x, tile.y - 1, 2, 0, 0)).ok, "from across: face 1")
	var data: Dictionary = JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(session)))
	data["id"] = "my_faces"
	var played: Dictionary = ScenarioEditor.play_data(data, _defs())
	var errors: PackedStringArray = played["errors"]
	assert_true(errors.is_empty(), "\n".join(errors))
	var p: Park = played["park"]
	var poster: int = p.world.face_piece(tile, 0, 0, 0)
	var neon: int = p.world.face_piece(tile, 0, 0, 1)
	assert_true(poster != 0 and neon != 0)
	assert_eq(str(p.world.scenery_item(poster)["def"]), "poster_fair")
	assert_eq(str(p.world.scenery_item(neon)["def"]), "neon_star")
	assert_true(bool(p.world.scenery_item(neon)["scen"]), "the scenario's")
