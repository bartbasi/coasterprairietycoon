# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Roofs that join (src/render/roof_shapes.gd, src/models/scenery/roof_join.gd):
## the shape each tile of a house takes from its neighbors, one chimney or
## flag per house, joining over chunk borders, and that drawing never changes
## the park.

const RoofShapes = preload("res://src/render/roof_shapes.gd")
const RoofJoin = preload("res://src/models/scenery/roof_join.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 64, "terrain": "flat", "seed": 3}))


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


## Puts roofs on walls straight into the world (no walls needed for the
## drawing): one per tile, at level 1 over the flat ground.
func _house(def_id: String, tiles: Array[Vector2i], level: int = 1, rot: int = 0) -> Array[int]:
	var w: World = park.world
	var out: Array[int] = []
	for t: Vector2i in tiles:
		var z: int = w.tile_top(t) + 3 * level
		var id: int = w.add_scenery(def_id, t, 1, rot, z, z + 4, 0, 0, 0, true)
		w.set_roof_walls(id, level)
		out.append(id)
	return out


static func _rect(x0: int, y0: int, w: int, h: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(y0, y0 + h):
		for x: int in range(x0, x0 + w):
			out.append(Vector2i(x, y))
	return out


func _infos(ids: Array[int]) -> Array[Dictionary]:
	var memo: Dictionary = {}
	var out: Array[Dictionary] = []
	for id: int in ids:
		out.append(RoofShapes.tile_info(park, id, memo))
	return out


## The roof height (meters over the eave) a tile draws at a world point on
## its edge or inside it, read back from its key, turn and lift.
static func _world_h(info: Dictionary, tile: Vector2i, q: Vector2i) -> float:
	var hs: PackedStringArray = str(info["join"]).substr(2).split("/")[0].split(",")
	# The local point that turns onto the world step q.
	for j: int in range(-1, 2):
		for i: int in range(-1, 2):
			if RoofShapes.turn(int(info["rot"]), Vector2i(i, j)) == q:
				return float(info["lift"]) + float(hs[(j + 1) * 3 + (i + 1)].to_int()) * 0.01
	return -100.0


## Every shared edge of a sloped house meets with no crack: both tiles draw
## the same heights there, or one of them closes the step with a wall.
func _assert_closed(tiles: Array[Vector2i], infos: Array[Dictionary], what: String) -> void:
	var at: Dictionary = {}
	for i: int in tiles.size():
		at[tiles[i]] = infos[i]
	for t: Vector2i in tiles:
		for ws: int in 4:
			var n: Vector2i = t + RoofShapes.DIRS[ws]
			if not at.has(n):
				continue
			var steps: bool = false
			for pt: Vector2i in RoofShapes.SIDE_POINTS[ws]:
				var a: float = _world_h(at[t], t, pt)
				var b: float = _world_h(at[n], n, pt - RoofShapes.DIRS[ws] * 2)
				if absf(a - b) > 0.011:
					steps = true
			if steps:
				# The higher side carries an "s" side toward the other.
				var key_t: String = str(at[t]["join"])
				var key_n: String = str(at[n]["join"])
				assert_true(key_t.contains("/s") or key_n.contains("/s"), "%s: a step between %s and %s is closed" % [what, t, n])


func _max_h(infos: Array[Dictionary]) -> float:
	var top: float = 0.0
	for info: Dictionary in infos:
		var hs: PackedStringArray = str(info["join"]).substr(2).split("/")[0].split(",")
		for h: String in hs:
			top = maxf(top, float(info["lift"]) + float(h.to_int()) * 0.01)
	return top


func _distinct(infos: Array[Dictionary]) -> int:
	var keys: Dictionary = {}
	for info: Dictionary in infos:
		keys[info["join"]] = true
	return keys.size()


func _decos(infos: Array[Dictionary]) -> Array:
	var out: Array = []
	for info: Dictionary in infos:
		out.append_array(info["decos"])
	return out


func _count(decos: Array, key: String) -> int:
	var n: int = 0
	for d: Array in decos:
		if str(d[0]) == key:
			n += 1
	return n


func test_a_single_roof_stands_alone_as_before() -> void:
	var ids: Array[int] = _house("castle_roof_tile", [Vector2i(10, 10)])
	assert_true(_infos(ids)[0].is_empty(), "a lone tile keeps the theme's own model")


func test_a_row_has_one_ridge_and_two_shapes() -> void:
	var tiles: Array[Vector2i] = _rect(10, 10, 5, 1)
	var infos: Array[Dictionary] = _infos(_house("castle_roof_tile", tiles))
	for info: Dictionary in infos:
		assert_false(info.is_empty(), "every tile joins")
		assert_eq(float(info["lift"]), 0.0, "a ridge one tile deep starts at the eave")
	assert_eq(_distinct(infos), 2, "ends and middles")
	assert_near(_max_h(infos), 1.5, 0.01, "the ridge is as high as a lone roof's")
	_assert_closed(tiles, infos, "1x5")
	assert_eq(_count(_decos(infos), "D:chim"), 1, "one chimney")
	assert_eq(_count(_decos(infos), "D:vane"), 1, "one vane")


func test_two_by_two_has_a_ridge_on_its_middle() -> void:
	var tiles: Array[Vector2i] = _rect(10, 10, 2, 2)
	var infos: Array[Dictionary] = _infos(_house("west_roof_shingle", tiles))
	assert_eq(_distinct(infos), 2, "two mirror shapes")
	assert_near(_max_h(infos), 3.0, 0.01)
	var ridges: int = 0
	for info: Dictionary in infos:
		if str(info["join"]).contains("r"):
			ridges += 1
	assert_eq(ridges, 4, "the tiles on both sides of the middle edge draw the ridge")
	_assert_closed(tiles, infos, "2x2")


func test_three_by_three_is_one_roof_with_one_chimney() -> void:
	var tiles: Array[Vector2i] = _rect(10, 10, 3, 3)
	var infos: Array[Dictionary] = _infos(_house("castle_roof_tile", tiles))
	assert_true(_distinct(infos) <= 5, "a small set of shapes: %d" % _distinct(infos))
	assert_near(_max_h(infos), 4.5, 0.01, "one ridge, at most one wall level and a half")
	_assert_closed(tiles, infos, "3x3")
	var decos: Array = _decos(infos)
	assert_eq(_count(decos, "D:chim"), 1, "one chimney a house")
	assert_eq(_count(decos, "D:vane"), 1, "one vane a house")
	for d: Array in decos:
		var p: Vector3 = d[1]
		assert_true(p.x > 40.0 and p.x < 52.0 and p.z > 40.0 and p.z < 52.0, "on the house")
	# The same house gives the same picks every time.
	var again: Array[Dictionary] = _infos(_house("castle_roof_tile", _rect(30, 30, 3, 3)))
	var d0: Vector3 = _decos(infos)[0][1]
	var d1: Vector3 = _decos(again)[0][1]
	assert_near(d1.x - d0.x, 80.0, 0.001, "the chimney sits on the same spot of the same house")


func test_four_by_three_runs_its_ridge_along_the_long_side() -> void:
	var tiles: Array[Vector2i] = _rect(10, 10, 4, 3)
	var infos: Array[Dictionary] = _infos(_house("spooky_roof_slate", tiles))
	assert_near(_max_h(infos), 4.5, 0.01)
	# The middle row is the ridge row: its tiles stand highest at their middle.
	for i: int in tiles.size():
		var t: Vector2i = tiles[i]
		var mid: float = _world_h(infos[i], t, Vector2i(0, 0))
		var north: float = _world_h(infos[i], t, Vector2i(0, -1))
		if t.y == 11:
			assert_true(mid > north, "the ridge runs along x through the middle row")
	_assert_closed(tiles, infos, "4x3")


func test_a_deep_house_gets_two_ridges_and_stays_low() -> void:
	var tiles: Array[Vector2i] = _rect(10, 10, 8, 6)
	var infos: Array[Dictionary] = _infos(_house("west_roof_tin", tiles))
	assert_true(_max_h(infos) <= 4.51, "never over a level and a half")
	var gutters: int = 0
	for info: Dictionary in infos:
		if str(info["join"]).contains("g"):
			gutters += 1
	assert_true(gutters > 0, "a gutter between the two ridges")
	_assert_closed(tiles, infos, "8x6")


func test_an_l_and_a_t_close_with_valleys() -> void:
	var l_tiles: Array[Vector2i] = _rect(10, 10, 4, 2)
	l_tiles.append_array(_rect(10, 12, 2, 2))
	var l_infos: Array[Dictionary] = _infos(_house("castle_roof_tile", l_tiles))
	for info: Dictionary in l_infos:
		assert_false(info.is_empty())
		assert_not_null(RoofJoin.build("castle_roof_tile", str(info["join"])), "every L tile builds")
	_assert_closed(l_tiles, l_infos, "L")
	var t_tiles: Array[Vector2i] = _rect(20, 10, 5, 2)
	t_tiles.append_array(_rect(22, 12, 1, 3))
	var t_infos: Array[Dictionary] = _infos(_house("pirate_roof_thatch", t_tiles))
	var valleys: int = 0
	for info: Dictionary in t_infos:
		assert_not_null(RoofJoin.build("pirate_roof_thatch", str(info["join"])), "every T tile builds")
		var key: String = str(info["join"])
		if key.contains("v") or key.contains("/s"):
			valleys += 1
	_assert_closed(t_tiles, t_infos, "T")
	assert_eq(_count(_decos(t_infos), "D:vane"), 1, "one finial on the T")


func test_houses_side_by_side_stay_apart() -> void:
	var a: Array[int] = _house("castle_roof_tile", _rect(10, 10, 2, 2))
	var b: Array[int] = _house("west_roof_tin", _rect(12, 10, 2, 2))
	var c: Array[int] = _house("castle_roof_tile", _rect(10, 12, 2, 2), 2)
	var memo: Dictionary = {}
	var ia: Dictionary = RoofShapes.tile_info(park, a[0], memo)
	var ib: Dictionary = RoofShapes.tile_info(park, b[0], memo)
	var ic: Dictionary = RoofShapes.tile_info(park, c[0], memo)
	assert_eq((ia["house"] as PackedInt32Array).size(), 4, "a kind joins only itself")
	assert_eq((ib["house"] as PackedInt32Array).size(), 4)
	assert_eq((ic["house"] as PackedInt32Array).size(), 4, "a roof one level up joins only its own height")
	assert_eq(_count(_decos(_infos(a)), "D:chim"), 1)
	assert_eq(_count(_decos(_infos(c)), "D:chim"), 1)


func test_tents_have_one_tip_each_and_flags_once() -> void:
	var infos: Array[Dictionary] = _infos(_house("fair_roof_canopy", _rect(10, 10, 3, 3)))
	assert_eq(_count(_decos(infos), "D:main"), 1, "one flag")
	assert_eq(_count(_decos(infos), "D:tip"), 0, "one tent, one tip")
	assert_near(_max_h(infos), 4.5, 0.01)
	var big: Array[Dictionary] = _infos(_house("pirate_roof_sail", _rect(20, 10, 6, 3)))
	assert_eq(_count(_decos(big), "D:main"), 1, "one flag on the biggest tent")
	assert_eq(_count(_decos(big), "D:tip"), 1, "a tip on the other")
	_assert_closed(_rect(20, 10, 6, 3), big, "6x3 tent")


func test_flat_and_stepped_roofs_spread_their_decorations() -> void:
	var tiles: Array[Vector2i] = _rect(10, 10, 4, 3)
	var infos: Array[Dictionary] = _infos(_house("candy_roof_gumdrop", tiles))
	assert_true(_distinct(infos) <= 4, "middle, side and corner shapes")
	var decos: Array = _decos(infos)
	assert_eq(_count(decos, "D:main"), 1, "one big piece")
	assert_true(decos.size() < tiles.size(), "spread, not one a tile")
	var slab: Array[Dictionary] = _infos(_house("jungle_roof_slab", _rect(20, 10, 3, 3)))
	assert_eq(_count(_decos(slab), "D:main"), 1, "one top on the temple")
	var top: int = 0
	for info: Dictionary in slab:
		if str(info["join"]).begins_with("S:1"):
			top += 1
	assert_eq(top, 1, "the middle tile steps up")


## Every shape and decoration key of every roof kind builds, and a 3 by 3
## house costs no more triangles than nine lone roofs did.
func test_every_kind_builds_and_a_three_by_three_is_not_heavier() -> void:
	var style: ModelStyle = ModelStyle.new()
	var n: int = 0
	for model: String in RoofJoin.STYLE:
		var def_id: String = ""
		for id: String in park.defs.scenery:
			if park.defs.scenery_item(id).model == model:
				def_id = id
		if def_id.is_empty():
			fail("no def for " + model)
			continue
		@warning_ignore("integer_division")
		var ids: Array[int] = _house(def_id, _rect(2 + (n % 8) * 5, 30 + (n / 8) * 5, 3, 3))
		n += 1
		var infos: Array[Dictionary] = _infos(ids)
		var tris: int = 0
		for info: Dictionary in infos:
			var m: ModelResult = RoofJoin.build(model, str(info["join"]))
			assert_not_null(m, model + " " + str(info["join"]))
			if m != null:
				tris += m.triangles
		for d: Array in _decos(infos):
			var dm: ModelResult = RoofJoin.build(model, str(d[0]))
			assert_not_null(dm, model + " " + str(d[0]))
			if dm != null:
				tris += dm.triangles
		var lone: ModelResult = SceneryModels.build(model, {"piece": "roof", "posts": false}, style)
		assert_true(tris <= lone.triangles * 9, "%s: 3x3 joined %d, nine lone %d" % [model, tris, lone.triangles * 9])


## A house over a render chunk border is drawn whole and the same from both
## sides, and taking a tile away on one side redraws the other.
func test_a_house_over_a_chunk_border_joins_and_redraws() -> void:
	var tiles: Array[Vector2i] = _rect(30, 10, 4, 3)
	var ids: Array[int] = _house("castle_roof_tile", tiles)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.scenery.cull = false
	view.scenery.call("_gather", true)
	var joined: int = 0
	var chims: int = 0
	for key: String in view.scenery.drawn_counts():
		if key.contains("\"join\":\"G:"):
			joined += view.scenery.drawn_counts()[key]
		if key.contains("D:chim"):
			chims += view.scenery.drawn_counts()[key]
	assert_eq(joined, 12, "every tile drawn joined, both sides of the border")
	assert_eq(chims, 1, "one chimney")
	# Take the west column away: the east part becomes a 2 by 3 house.
	var w: World = park.world
	for id: int in [ids[0], ids[4], ids[8]]:
		w.remove_scenery(id)
	view.scenery.rebuild_world_chunks([Vector2i(1, 0)])
	view.scenery.call("_gather", true)
	var lone: int = 0
	joined = 0
	for key: String in view.scenery.drawn_counts():
		if key.contains("\"join\":\"G:"):
			joined += view.scenery.drawn_counts()[key]
		elif key.begins_with("castle_roof_tile|") and not key.contains("join"):
			lone += view.scenery.drawn_counts()[key]
	assert_eq(joined, 9, "the rest drawn joined again")
	assert_eq(lone, 0)


## Drawing the roofs reads the park and never changes it.
func test_drawing_joined_roofs_keeps_the_park_the_same() -> void:
	_house("castle_roof_tile", _rect(10, 10, 3, 3))
	_house("fair_roof_canopy", _rect(20, 10, 4, 3))
	_house("candy_roof_gumdrop", _rect(10, 20, 3, 2))
	var before: String = SaveStore.state_hash(park)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.scenery.rebuild_world_chunks([Vector2i(0, 0), Vector2i(1, 1)])
	view.show_ghost_roofs([{"def": "castle_roof_tile", "tile": Vector2i(40, 40), "y": 3.0, "posts": false}, {"def": "castle_roof_tile", "tile": Vector2i(41, 40), "y": 3.0, "posts": false}], true)
	assert_eq(SaveStore.state_hash(park), before, "the same park")


## The chimney tiles of a house's decorations.
func _chimney_tiles(infos: Array[Dictionary]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Array in _decos(infos):
		if str(d[0]) == "D:chim":
			var p: Vector3 = d[1]
			out.append(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)))
	return out


## One chimney for about every 16 tiles (up to 23 tiles keeps one), never two
## on neighboring tiles, one vane, and the same chimneys every time.
func test_big_houses_get_a_chimney_for_about_every_sixteen_tiles() -> void:
	var l_tiles: Array[Vector2i] = _rect(40, 10, 8, 3)
	l_tiles.append_array(_rect(40, 13, 3, 6))
	var cases: Array = [
		["one tile", [Vector2i(4, 40)] as Array[Vector2i], 0],
		["5x5", _rect(4, 4, 5, 5), 2],
		["6x10", _rect(14, 4, 6, 10), 4],
		["L", l_tiles, 3],
	]
	for c: Array in cases:
		var tiles: Array[Vector2i] = c[1]
		var ids: Array[int] = _house("castle_roof_tile", tiles)
		var infos: Array[Dictionary] = _infos(ids)
		if int(c[2]) == 0:
			assert_true(infos[0].is_empty(), "a lone tile keeps its own model")
			continue
		var chim: Array[Vector2i] = _chimney_tiles(infos)
		assert_eq(chim.size(), int(c[2]), "%s: %d tiles" % [c[0], tiles.size()])
		assert_eq(_count(_decos(infos), "D:vane"), 1, str(c[0]) + ": one vane")
		for i: int in chim.size():
			assert_true(tiles.has(chim[i]), str(c[0]) + ": the chimney stands on the house")
			for j: int in range(i + 1, chim.size()):
				var d: Vector2i = (chim[i] - chim[j]).abs()
				assert_true(maxi(d.x, d.y) >= 2, "%s: chimneys %s and %s are not neighbors" % [c[0], chim[i], chim[j]])
		# Read again from a fresh memo: the very same chimneys.
		assert_eq(_chimney_tiles(_infos(ids)), chim, str(c[0]) + ": the same every time")
