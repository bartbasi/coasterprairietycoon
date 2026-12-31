# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Soft shapes in the map recipe (SCENARIOS 27): ground paint in an ellipse
## or a band along a line with a wandering edge, scenery scattered in an
## area, terraces, and water along a line that runs off the map. A map
## without the new keys comes out as before (the start hashes of every
## scenario were compared before and after the change).

static var _lib: DefLibrary
static var _base: Dictionary = {}


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## A player's scenario of 48 by 48 tiles with no starting park, with this
## map recipe on top of a plain one.
func _data(extra: Dictionary) -> Dictionary:
	if _base.is_empty():
		var session: Park = ScenarioEditor.open(_defs(), _defs().scenario("s02_brookside_commons"))
		_base = JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(session)))
	var data: Dictionary = _base.duplicate(true)
	data["id"] = "my_shapes"
	data["existing"] = {}
	data["map_size"] = [48, 48]
	var map: Dictionary = {"base": 12, "owned": [4, 4, 43, 43], "gate": {"x": 24, "y": 43, "dir": 2},
		"road_from": [24, 47], "start_path": [[24, 42], [24, 41], [24, 40]]}
	for key: String in extra:
		map[key] = extra[key]
	data["map"] = map
	return data


func _park(extra: Dictionary, seed_value: int = 1) -> Park:
	var made: Dictionary = ScenarioEditor.play_data(_data(extra), _defs(), seed_value)
	assert_not_null(made["park"], "the recipe loads: %s" % str(made["errors"]))
	return made["park"]


func _shape(entry: Dictionary, map: Dictionary = {}) -> Dictionary:
	return MapShapes.read(entry, map)


func _count(mask: PackedByteArray) -> int:
	var n: int = 0
	for v: int in mask:
		n += v
	return n


# Shapes ---------------------------------------------------------------------

func test_an_area_without_wander_is_the_old_rectangle() -> void:
	for r: Array in [[3, 4, 9, 7], [0, 0, 0, 0], [40, 40, 60, 70], [10, 2, 10, 30]]:
		var mask: PackedByteArray = MapShapes.tile_mask(_shape({"area": r}), 48, 48)
		for y: int in 48:
			for x: int in 48:
				var inside: bool = x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]
				if (mask[y * 48 + x] == 1) != inside:
					fail("area %s at (%d, %d)" % [str(r), x, y])
					return


func test_an_ellipse_is_round_and_soft() -> void:
	var mask: PackedByteArray = MapShapes.tile_mask(_shape({"ellipse": [20, 20, 6, 3]}), 48, 48)
	assert_eq(mask[19 * 48 + 19], 1, "the middle")
	assert_eq(mask[20 * 48 + 25], 1, "near the end of the long axis")
	assert_eq(mask[20 * 48 + 26], 0, "past it")
	assert_eq(mask[22 * 48 + 20], 1, "near the end of the short axis")
	assert_eq(mask[23 * 48 + 20], 0, "past it")
	assert_eq(mask[17 * 48 + 25], 0, "a corner of its box is outside")
	var n: int = _count(mask)
	assert_true(n > 46 and n < 66, "about pi * 6 * 3 tiles: %d" % n)
	# Symmetric about its center.
	for y: int in range(14, 26):
		for x: int in range(10, 30):
			assert_eq(mask[y * 48 + x], mask[(39 - y) * 48 + (39 - x)])


func test_a_band_follows_its_line_widens_and_runs_off_the_map() -> void:
	var mask: PackedByteArray = MapShapes.tile_mask(_shape({"line": [[-2, 10, 2], [30, 10, 8]]}), 48, 48)
	assert_eq(mask[10 * 48 + 0], 1, "it reaches the west edge")
	assert_eq(mask[9 * 48 + 0], 1)
	assert_eq(mask[12 * 48 + 0], 0, "narrow at the start")
	assert_eq(mask[13 * 48 + 28], 1, "wide near the end")
	assert_eq(mask[14 * 48 + 28], 0)
	assert_eq(mask[10 * 48 + 33], 1, "the end is round")
	assert_eq(mask[10 * 48 + 34], 0)
	assert_eq(mask[13 * 48 + 33], 0, "round, not square")
	# A bend: both legs are covered and the corner has no gap.
	var bend: PackedByteArray = MapShapes.tile_mask(_shape({"line": [[5, 5, 3], [20, 5, 3], [20, 25, 3]]}), 48, 48)
	for t: Vector2i in [Vector2i(10, 4), Vector2i(19, 4), Vector2i(20, 5), Vector2i(19, 15), Vector2i(20, 24)]:
		assert_eq(bend[t.y * 48 + t.x], 1, "on the line at %s" % str(t))
	assert_eq(bend[15 * 48 + 10], 0, "not inside the bend")


func test_a_wandering_edge_is_no_ruler_line_and_repeats() -> void:
	var straight: PackedByteArray = MapShapes.tile_mask(_shape({"area": [10, 10, 30, 30]}), 48, 48)
	var a: PackedByteArray = MapShapes.tile_mask(_shape({"area": [10, 10, 30, 30], "wander": 2, "seed": 5}), 48, 48)
	var b: PackedByteArray = MapShapes.tile_mask(_shape({"area": [10, 10, 30, 30], "wander": 2, "seed": 5}), 48, 48)
	var c: PackedByteArray = MapShapes.tile_mask(_shape({"area": [10, 10, 30, 30], "wander": 2, "seed": 6}), 48, 48)
	var by_map: PackedByteArray = MapShapes.tile_mask(_shape({"area": [10, 10, 30, 30], "wander": 2}, {"seed": 5}), 48, 48)
	assert_eq(a, b, "the same seed, the same edge")
	assert_eq(by_map, a, "the map's seed when the entry has none")
	assert_ne(a, c, "another seed, another edge")
	assert_ne(a, straight, "the edge moved")
	var ends: Dictionary[int, bool] = {}
	for y: int in range(14, 27):
		var last: int = -1
		for x: int in 48:
			if a[y * 48 + x] == 1:
				last = x
		ends[last] = true
	assert_true(ends.size() > 1, "the east edge is not one straight column")
	# It never moves more than its wander.
	for y: int in 48:
		for x: int in 48:
			var out: int = maxi(maxi(10 - x, x - 30), maxi(10 - y, y - 30))
			if out > 2:
				assert_eq(a[y * 48 + x], 0, "far outside stays out")
			if out < -2:
				assert_eq(a[y * 48 + x], 1, "deep inside stays in")


func test_noise_is_within_one_and_repeats() -> void:
	for i: int in 200:
		var x: float = float(i) * 0.37
		var v: float = MapShapes.noise(11, x, x * 0.5 + 3.0)
		assert_true(v >= -1.0 and v <= 1.0, "noise %f" % v)
		assert_eq(MapShapes.noise(11, x, x * 0.5 + 3.0), v)


# Terraces -------------------------------------------------------------------

func test_a_terrace_is_a_level_shelf_with_a_slope_round_it() -> void:
	# A ramp rising 1 m per corner eastward.
	var corners: PackedInt32Array = PackedInt32Array()
	for y: int in 33:
		for x: int in 33:
			corners.append(10 + x)
	var shape: Dictionary = _shape({"ellipse": [16, 16, 5, 5]})
	var out: PackedInt32Array = MapShapes.terrace(corners, 32, 32, shape, 20, 4)
	assert_eq(out[16 * 33 + 16], 20, "the middle is at z")
	assert_eq(out[16 * 33 + 12], 20, "inside the shelf")
	assert_eq(out[16 * 33 + 20], 20)
	# Two corners out of the shelf's west edge (x 11): halfway from 20 back
	# to the ramp's 19.
	assert_true(out[16 * 33 + 9] >= 19 and out[16 * 33 + 9] <= 20, "19.5, rounded")
	assert_true(out[16 * 33 + 23] >= 26 and out[16 * 33 + 23] <= 27, "two out on the east side: halfway from 20 to 33")
	assert_eq(out[16 * 33 + 22], 23, "one out: three quarters of the way from 32 to 20")
	assert_eq(out[16 * 33 + 0], 10, "beyond the slope it keeps its height")
	assert_eq(out[16 * 33 + 30], 40)
	assert_eq(out[0], corners[0])
	assert_eq(corners[16 * 33 + 16], 26, "the input is not changed")


func test_a_terrace_in_a_recipe_survives_the_smoothing() -> void:
	var p: Park = _park({"hills": [{"x": 24, "y": 18, "r": 14, "h": 20}],
		"terraces": [{"z": 22, "ellipse": [24, 18, 4, 3], "slope": 6}]})
	var w: World = p.world
	for c: Vector2i in [Vector2i(24, 18), Vector2i(21, 18), Vector2i(27, 18), Vector2i(24, 16), Vector2i(24, 20)]:
		assert_eq(w.corner(c.x, c.y), 22, "on the shelf at %s" % str(c))
	assert_true(w.corner(24, 8) < 22, "the hill falls away past it")
	assert_true(w.corner(24, 18) != w.corner(24, 30), "the hill is still there")


# Water ----------------------------------------------------------------------

func test_a_stream_along_a_line_runs_off_the_map() -> void:
	var p: Park = _park({"hills": [{"x": 0, "y": 20, "r": 3, "h": -2}],
		"water": [{"level": 13, "line": [[-4, 20, 3], [16, 22, 3]]}]})
	var w: World = p.world
	assert_true(w.is_water(Vector2i(0, 20)), "wet at the west edge")
	assert_true(w.is_water(Vector2i(10, 21)), "wet along the line")
	assert_false(w.is_water(Vector2i(10, 26)), "dry beside it")
	assert_false(w.is_water(Vector2i(30, 22)), "dry past its end")


# Paint ----------------------------------------------------------------------

func test_paint_in_an_ellipse_and_a_band() -> void:
	var p: Park = _park({"seed": 3, "paint": [
		{"paint": "sand", "ellipse": [14, 14, 5, 4], "wander": 1},
		{"paint": "dirt", "line": [[30, 6, 2], [36, 20, 4], [30, 34, 2]]}]})
	var w: World = p.world
	var sand: int = StartingPark.PAINTS.find("sand")
	var dirt: int = StartingPark.PAINTS.find("dirt")
	assert_eq(w.paint[14 * 48 + 14], sand, "sand in the middle")
	assert_eq(w.paint[14 * 48 + 26], 0, "grass beside it")
	assert_eq(w.paint[20 * 48 + 36], dirt, "a dirt track along the line")
	assert_eq(w.paint[20 * 48 + 42], 0)


# Scatter --------------------------------------------------------------------

func _scenery_tiles(p: Park) -> Array[Array]:
	var out: Array[Array] = []
	for id: int in p.world.scenery_ids:
		var s: Dictionary = p.world.scenery[id]
		out.append([s["def"], s["tile"]])
	return out


func test_scatter_fills_an_area_with_a_weighted_mix() -> void:
	var p: Park = _park({"scatter": [{"mix": [["tree_oak", 3], ["tree_birch", 1]], "ellipse": [6, 12, 5, 5], "density": 100, "seed": 9}]})
	var placed: Array[Array] = _scenery_tiles(p)
	var oaks: int = 0
	var birches: int = 0
	var unowned: int = 0
	var shape: Dictionary = _shape({"ellipse": [6, 12, 5, 5]})
	for e: Array in placed:
		var t: Vector2i = e[1]
		assert_true(MapShapes.distance(shape, float(t.x) + 0.5, float(t.y) + 0.5) <= 0.0, "inside the area at %s" % str(t))
		oaks += 1 if e[0] == "tree_oak" else 0
		birches += 1 if e[0] == "tree_birch" else 0
		unowned += 0 if p.world.is_owned(t) else 1
	assert_true(placed.size() > 40, "dense: %d" % placed.size())
	assert_true(oaks > birches and birches > 0, "both kinds, more oaks: %d and %d" % [oaks, birches])
	assert_true(unowned > 0, "some stand off the owned land")
	assert_true(unowned < placed.size(), "and some on it")
	# Half the density, about half the trees.
	var half: Park = _park({"scatter": [{"mix": [["tree_oak", 3], ["tree_birch", 1]], "ellipse": [6, 12, 5, 5], "density": 50, "seed": 9}]})
	var n: int = _scenery_tiles(half).size()
	assert_true(n > placed.size() / 4 and n < placed.size() * 3 / 4, "about half: %d of %d" % [n, placed.size()])


func test_scatter_keeps_clear_of_paths_the_gate_and_water() -> void:
	var p: Park = _park({"water": [{"level": 13, "ellipse": [12, 30, 4, 4]}], "hills": [{"x": 12, "y": 30, "r": 6, "h": -3}],
		"scatter": [{"def": "tree_pine", "area": [16, 32, 32, 47], "density": 100, "path_gap": 2},
			{"def": "bush_round", "ellipse": [12, 30, 7, 7], "density": 100, "water_gap": 1}]})
	var w: World = p.world
	var reserved: Array[Vector2i] = [Vector2i(23, 43), Vector2i(24, 43), Vector2i(25, 43), Vector2i(24, 40), Vector2i(24, 46)]
	var pines: int = 0
	var bushes: int = 0
	for e: Array in _scenery_tiles(p):
		var t: Vector2i = e[1]
		if e[0] == "tree_pine":
			pines += 1
			for r: Vector2i in reserved:
				assert_true(maxi(absi(t.x - r.x), absi(t.y - r.y)) > 2, "a pine at %s keeps 2 tiles from %s" % [str(t), str(r)])
		else:
			bushes += 1
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var n: Vector2i = t + Vector2i(dx, dy)
					assert_false(w.in_map(n) and w.is_water(n), "a bush at %s keeps clear of the water" % str(t))
	assert_true(pines > 20 and bushes > 10, "both placed: %d and %d" % [pines, bushes])
	# Reeds along a bank: with water_gap 0 they come right up to it.
	var q: Park = _park({"water": [{"level": 13, "ellipse": [12, 30, 4, 4]}], "hills": [{"x": 12, "y": 30, "r": 6, "h": -3}],
		"scatter": [{"def": "bush_round", "ellipse": [12, 30, 7, 7], "density": 100}]})
	var at_bank: int = 0
	for e: Array in _scenery_tiles(q):
		var t: Vector2i = e[1]
		assert_false(q.world.is_water(t), "never on the water")
		for d: Vector2i in World.DIRS:
			if q.world.in_map(t + d) and q.world.is_water(t + d):
				at_bank += 1
				break
	assert_true(at_bank > 0, "some stand on the bank")


# Determinism, checks and the editor --------------------------------------------

func _all_new_keys() -> Dictionary:
	return {"seed": 42, "hills": [{"x": 34, "y": 14, "r": 12, "h": 16}],
		"terraces": [{"z": 20, "ellipse": [34, 14, 3, 3], "slope": 5, "wander": 1}],
		"water": [{"level": 13, "line": [[-3, 26, 2], [20, 30, 4], [50, 28, 3]], "wander": 1}, {"level": 13, "area": [2, 2, 3, 3]}],
		"paint": [{"paint": "sand", "line": [[-3, 26, 6], [20, 30, 8], [50, 28, 7]], "wander": 2}, {"paint": "rock", "ellipse": [34, 14, 2, 2]}],
		"trees": [{"def": "tree_oak", "count": 10, "seed": 3, "inside_owned": false}],
		"scatter": [{"mix": [["tree_pine", 2], ["rock_small", 1]], "ellipse": [10, 12, 6, 4], "density": 40, "wander": 1},
			{"def": "bush_round", "line": [[0, 33, 2], [47, 33, 2]], "density": 60, "water_gap": 0}]}


func test_the_same_recipe_gives_the_same_park() -> void:
	var a: Park = _park(_all_new_keys())
	var b: Park = _park(_all_new_keys())
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a), "same recipe, same park")
	var other: Dictionary = _all_new_keys()
	other["seed"] = 43
	var c: Park = _park(other)
	assert_ne(SaveStore.state_hash(c), SaveStore.state_hash(a), "another map seed moves the edges")
	assert_eq(a.scenario.start_errors, PackedStringArray(), "it starts cleanly")


func test_the_editor_round_trip_keeps_the_new_shapes() -> void:
	var a: Park = _park(_all_new_keys())
	var session: Park = ScenarioEditor.open(_defs(), a.scenario.def)
	var data: Dictionary = ScenarioEditor.to_scenario(session)
	data["id"] = "my_round_trip"
	var made: Dictionary = ScenarioEditor.play_data(JSON.parse_string(JSON.stringify(data)), _defs())
	var b: Park = made["park"]
	assert_not_null(b, str(made["errors"]))
	if b == null:
		return
	assert_eq(b.world.corners, a.world.corners, "the same ground")
	assert_eq(b.world.water, a.world.water, "the same water")
	assert_eq(b.world.paint, a.world.paint, "the same paint")
	var sa: Array = []
	var sb: Array = []
	for e: Array in _scenery_tiles(a):
		sa.append(JSON.stringify([e[0], (e[1] as Vector2i).x, (e[1] as Vector2i).y]))
	for e: Array in _scenery_tiles(b):
		sb.append(JSON.stringify([e[0], (e[1] as Vector2i).x, (e[1] as Vector2i).y]))
	sa.sort()
	sb.sort()
	assert_eq(sb, sa, "the same scenery")


func test_a_saved_park_with_the_new_shapes_loads_the_same() -> void:
	_saved_same({})
	_saved_same(_all_new_keys())


func _saved_same(extra: Dictionary) -> void:
	var a: Park = _park(extra)
	assert_eq(SaveStore.save_park(a, "test_map_shapes"), "", "saved")
	var loaded: Park = SaveStore.load_park("test_map_shapes", _defs())
	SaveStore.delete_park("test_map_shapes")
	assert_not_null(loaded, SaveStore.last_error)
	if loaded != null:
		# Through JSON on both sides: a player's scenario carries its file in
		# the save, whose whole numbers come back as floats.
		assert_eq(_plain_hash(loaded), _plain_hash(a), "the same after loading")


func _plain_hash(p: Park) -> String:
	var data: Variant = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	return JSON.stringify(data, "", true, true).sha256_text()


func _problems(extra: Dictionary) -> PackedStringArray:
	var map: Dictionary = _data(extra)["map"]
	var out: PackedStringArray = StartingPark.recipe_problems(map, Vector2i(48, 48))
	out.append_array(StartingPark.map_problems(map))
	return out


func test_every_new_key_reads_cleanly() -> void:
	assert_eq(_problems(_all_new_keys()), PackedStringArray())


func test_bad_shapes_are_refused_with_a_line() -> void:
	var cases: Array = [
		["two shapes", {"paint": [{"paint": "sand", "area": [1, 1, 2, 2], "ellipse": [5, 5, 2, 2]}]}],
		["no shape", {"paint": [{"paint": "sand"}]}],
		["one point", {"water": [{"level": 13, "line": [[1, 1, 2]]}]}],
		["width 0", {"water": [{"level": 13, "line": [[1, 1, 0], [5, 5, 2]]}]}],
		["a point not a triple", {"water": [{"level": 13, "line": [[1, 1], [5, 5, 2]]}]}],
		["radius 0", {"paint": [{"paint": "sand", "ellipse": [5, 5, 0, 2]}]}],
		["too much wander", {"paint": [{"paint": "sand", "ellipse": [5, 5, 2, 2], "wander": 5}]}],
		["a bad seed", {"seed": -1}],
		["a terrace without z", {"terraces": [{"ellipse": [5, 5, 2, 2]}]}],
		["a steep terrace slope", {"terraces": [{"z": 10, "ellipse": [5, 5, 2, 2], "slope": 99}]}],
		["def and mix", {"scatter": [{"def": "tree_oak", "mix": [["tree_pine", 1]], "area": [1, 1, 5, 5]}]}],
		["neither def nor mix", {"scatter": [{"area": [1, 1, 5, 5]}]}],
		["a weight of 0", {"scatter": [{"mix": [["tree_pine", 0]], "area": [1, 1, 5, 5]}]}],
		["a mix that is not pairs", {"scatter": [{"mix": ["tree_pine"], "area": [1, 1, 5, 5]}]}],
		["density 0", {"scatter": [{"def": "tree_oak", "area": [1, 1, 5, 5], "density": 0}]}],
		["a gap too wide", {"scatter": [{"def": "tree_oak", "area": [1, 1, 5, 5], "path_gap": 9}]}],
		["an unknown scatter key", {"scatter": [{"def": "tree_oak", "area": [1, 1, 5, 5], "count": 4}]}],
	]
	for c: Array in cases:
		assert_true(_problems(c[1]).size() > 0, "refused: %s" % c[0])
	# The loader refuses such a file as a whole.
	var data: Dictionary = _data({"paint": [{"paint": "sand"}]})
	var got: Dictionary = ScenarioStore.read_text(JSON.stringify(data), "bad", _defs())
	assert_null(got["def"], "the file is refused")


# Scenery of the map, for the small campaign maps -------------------------------

func test_map_scenery_is_what_the_game_places() -> void:
	var ids: Array = _defs().scenarios.keys()
	ids.sort()
	for id: String in ids:
		var def: ScenarioDef = _defs().scenario(id)
		var listed: Array[Dictionary] = ScenarioState.map_scenery(_defs(), def)
		if def.designer:
			assert_true(listed.is_empty(), "%s: the designer's field has none" % id)
			continue
		var p: Park = Park.new(_defs(), 1)
		p.scenario.start(p, def)
		# The map's scenery is placed first, before the starting park's.
		assert_true(p.world.scenery_ids.size() >= listed.size(), id)
		for i: int in mini(listed.size(), p.world.scenery_ids.size()):
			var s: Dictionary = p.world.scenery[p.world.scenery_ids[i]]
			var got: Array = [listed[i]["def"], listed[i]["x"], listed[i]["y"], listed[i]["size"]]
			var want: Array = [s["def"], (s["tile"] as Vector2i).x, (s["tile"] as Vector2i).y, s["size"]]
			if got != want:
				fail("%s item %d: %s against %s" % [id, i, str(got), str(want)])
				break
