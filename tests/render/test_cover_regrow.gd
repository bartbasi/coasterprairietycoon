# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ground cover kept per tile: after paths and scenery are built and taken
## away, the cover regrown only where tiles changed equals the cover of a
## fresh build, tuft for tuft. The view only reads the park.

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 48, "terrain": "flat", "seed": 3}))
	park.finance.cash = 10000000
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.terrain.finish_pending()


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


## The kept cover of a chunk, and a fresh build of the same chunk.
func _kept_and_fresh(wc: Vector2i) -> Array:
	var tv: Node = view.terrain
	var kept: Array = (tv.get("_cover_data") as Dictionary)[wc].duplicate(true)
	var kept_ends: Array = (tv.get("_cover_ends") as Dictionary)[wc].duplicate(true)
	var kept_keys: PackedInt32Array = (tv.get("_cover_keys") as Dictionary)[wc]
	tv.call("_build_cover", wc)
	var fresh: Array = (tv.get("_cover_data") as Dictionary)[wc]
	var fresh_ends: Array = (tv.get("_cover_ends") as Dictionary)[wc]
	var fresh_keys: PackedInt32Array = (tv.get("_cover_keys") as Dictionary)[wc]
	return [kept, fresh, kept_ends, fresh_ends, kept_keys, fresh_keys]


func _assert_same(wc: Vector2i, label: String) -> void:
	var r: Array = _kept_and_fresh(wc)
	var kept: Array = r[0]
	var fresh: Array = r[1]
	assert_eq(kept.size(), fresh.size(), label + ": kinds")
	var total: int = 0
	for k: int in mini(kept.size(), fresh.size()):
		var a: PackedFloat32Array = kept[k]
		var b: PackedFloat32Array = fresh[k]
		assert_eq(a.size(), b.size(), "%s: kind %d count" % [label, k])
		assert_true(a == b, "%s: kind %d tufts" % [label, k])
		total += b.size()
	assert_true(r[2] == r[3], label + ": tile starts")
	assert_true(r[4] == r[5], label + ": tile keys")
	assert_true(total > 0, label + ": some cover")


func test_kept_cover_equals_a_fresh_build() -> void:
	var wc: Vector2i = Vector2i(1, 1)
	# A path across the chunk, built through the command, as the tools do.
	var row: Array = []
	for x: int in range(16, 32):
		row.append(WorldArea.ground_tile(park.world, Vector2i(x, 20)))
	assert_true(park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved")).ok, "the path")
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	view.terrain.refresh_cover([wc] as Array[Vector2i])
	_assert_same(wc, "after a path")
	# Trees and a wall piece, then one tree taken away again.
	var placed: CommandResult = park.execute(WorldArea.scenery_place("tree_oak", 18, 24, 0))
	assert_true(placed.ok, placed.error)
	assert_true(park.execute(WorldArea.scenery_place("tree_oak", 25, 26, 0)).ok)
	assert_true(park.execute(WorldArea.scenery_place_edge("fence_picket", 20, 28, 0)).ok)
	view.terrain.refresh_cover([wc] as Array[Vector2i])
	_assert_same(wc, "after trees")
	assert_true(park.execute(WorldArea.scenery_remove(int(placed.data.get("id", 0)))).ok, "a tree taken away")
	view.terrain.refresh_cover([wc] as Array[Vector2i])
	_assert_same(wc, "after a tree went")


## Nothing changed: the chunk's cover is kept as it is, block and all.
func test_nothing_changed_keeps_the_block() -> void:
	var wc: Vector2i = Vector2i(1, 1)
	var tv: Node = view.terrain
	var before: Node = (tv.get("_cover") as Dictionary)[wc]
	tv.refresh_cover([wc] as Array[Vector2i])
	assert_true((tv.get("_cover") as Dictionary)[wc] == before, "same block node")


## The fast key reading of a whole chunk gives the same keys as the careful
## one, tile by tile, on a map with water, slopes, cliff stone and paint.
func test_fast_keys_equal_the_careful_ones() -> void:
	view.free()
	view = null
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 5)
	p.scenario.start(p, lib.scenarios.get("s12_frostline_lodge"))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(p)
	var tv: Node = view.terrain
	var w: World = p.world
	var kinds: Dictionary[int, int] = {}
	for cy: int in ceili(float(w.height) / World.CHUNK):
		for cx: int in ceili(float(w.width) / World.CHUNK):
			var wc: Vector2i = Vector2i(cx, cy)
			var fast: PackedInt32Array = tv.call("_cover_keys_of", wc)
			for ly: int in World.CHUNK:
				for lx: int in World.CHUNK:
					var t: Vector2i = Vector2i(cx * World.CHUNK + lx, cy * World.CHUNK + ly)
					var want: int = -1
					if t.x < w.width and t.y < w.height:
						want = int(tv.call("_cover_key", t))
					var got: int = fast[ly * World.CHUNK + lx]
					if got != want:
						fail("tile %s: fast %d, careful %d" % [t, got, want])
						return
					kinds[want] = kinds.get(want, 0) + 1
	assert_true(kinds.size() >= 3, "the map has bare tiles and more than one kind of grass: %s" % kinds)
