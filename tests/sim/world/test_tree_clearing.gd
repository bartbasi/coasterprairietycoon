# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Everything the player places clears the map's own trees and plants in its
## way, in the same action, and one undo puts back both (TreeClearing,
## DESIGN 5.3). What the player planted and other scenery still refuse.

const Z: int = 6

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _park() -> Park:
	var p: Park = Park.new(_defs(), 5)
	p.world.setup(64, 64, Z)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	return p


func _tree(p: Park, def_id: String, tile: Vector2i, by_scenario: bool) -> int:
	var def: SceneryDef = _defs().scenery_item(def_id)
	return p.world.add_scenery(def_id, tile, 1, 0, Z, Z + def.clearance, def.value, def.build_cost, 0, by_scenario)


func _gone(p: Park, id: int) -> bool:
	return p.world.scenery_item(id).is_empty()


## Runs every undo command in order, as the Undo button does.
func _undo(p: Park, result: CommandResult) -> void:
	for command: Dictionary in result.inverse:
		var r: CommandResult = p.execute(command.duplicate(true))
		assert_true(r.ok, "undo " + str(command.get("type")) + ": " + r.error)


func _clean(p: Park) -> void:
	assert_false(p.world.ghost_on, "ghost off")
	assert_false(p.world.ghost_collect)
	assert_true(p.world.ghost_found.is_empty())
	assert_true(p.world.ghost_clear.is_empty())


func _path(tiles: Array[Vector2i], z: int) -> Dictionary:
	var list: Array = []
	for t: Vector2i in tiles:
		list.append([t.x, t.y, z, -1])
	return WorldArea.path_place(list, PathNode.KIND_PATH, "paved")


func test_a_path_stroke_over_ten_trees_is_one_action_and_one_undo() -> void:
	var p: Park = _park()
	var tiles: Array[Vector2i] = []
	var trees: Array[int] = []
	for i: int in 10:
		var t: Vector2i = Vector2i(5 + i, 50)
		tiles.append(t)
		trees.append(_tree(p, "tree_oak" if i % 2 == 0 else "bush_round", t, true))
	var keep: int = _tree(p, "tree_pine", Vector2i(5, 51), true)
	var cash: int = p.finance.cash
	var seen: CommandResult = p.check(_path(tiles, Z))
	assert_true(seen.ok, seen.error + " " + str(seen.data))
	assert_eq(int(seen.data["trees"]), 10, "ten in the way")
	assert_eq(int(seen.data["trees_refund"]), 0, "a map tree gives nothing back")
	assert_eq((seen.data["clear"] as Array).size(), 10)
	assert_false(_gone(p, trees[0]), "the check cuts nothing")
	_clean(p)
	var done: CommandResult = p.execute(_path(tiles, Z))
	assert_true(done.ok, done.error)
	assert_eq(int(done.data["trees"]), 10)
	assert_eq(p.finance.cash, cash - done.cost, "only the path is paid; the trees bring and cost nothing")
	assert_eq(done.cost, seen.cost, "what the check said")
	for id: int in trees:
		assert_true(_gone(p, id), "cleared")
	assert_false(_gone(p, keep), "a tree beside the stroke stays")
	assert_eq(p.world.paths.ids_at(tiles[9]).size(), 1, "the path is down")
	_undo(p, done)
	for id: int in trees:
		assert_false(_gone(p, id), "planted again")
	assert_eq(p.world.paths.ids_at(tiles[0]).size(), 0, "the path is gone")
	assert_eq(p.finance.cash, cash, "all the money back where it was")


func test_a_raised_path_clears_a_tree_only_where_it_would_touch() -> void:
	var p: Park = _park()
	var oak: SceneryDef = _defs().scenery_item("tree_oak")
	var t: Vector2i = Vector2i(20, 20)
	var id: int = _tree(p, "tree_oak", t, true)
	var over: CommandResult = p.check(_path([t], Z + oak.clearance))
	assert_true(over.ok, over.error)
	assert_eq(int(over.data["trees"]), 0, "high over the crown")
	var low: CommandResult = p.check(_path([t], Z + oak.clearance - 1))
	assert_true(low.ok, low.error)
	assert_eq(int(low.data["trees"]), 1, "through the crown")
	assert_true(p.execute(_path([t], Z + oak.clearance)).ok)
	assert_false(_gone(p, id), "a path above it leaves it")


func test_player_trees_props_and_buildings_still_refuse() -> void:
	var p: Park = _park()
	_tree(p, "tree_oak", Vector2i(10, 10), false)
	_tree(p, "balloon_arch", Vector2i(11, 10), true)
	assert_eq(p.check(_path([Vector2i(10, 10)], Z)).error, "blocked", "a tree the player planted")
	assert_eq(p.check(_path([Vector2i(11, 10)], Z)).error, "blocked", "a prop of the map is not a plant")
	assert_eq(p.check(WorldArea.scenery_place("tree_pine", 10, 10, 0)).error, "blocked")
	_clean(p)
	# A stroke with one tree of the map and one of the player refuses whole.
	var map_tree: int = _tree(p, "tree_oak", Vector2i(12, 10), true)
	assert_false(p.execute(_path([Vector2i(12, 10), Vector2i(10, 10)], Z)).ok)
	assert_false(_gone(p, map_tree), "nothing cut on a refusal")


func test_flat_rides_stalls_and_gates_clear_their_tiles() -> void:
	var p: Park = _park()
	var def: RideDef = _defs().ride("carousel")
	var at: Vector2i = Vector2i(30, 30)
	var foot: Array[Vector2i] = RideStore.footprint(def, at, 0)
	var under: int = _tree(p, "tree_oak", foot[foot.size() - 1], true)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", at.x, at.y, 0))
	assert_true(placed.ok, placed.error)
	assert_eq(int(placed.data["trees"]), 1)
	assert_true(_gone(p, under))
	var ride_id: int = int(placed.data["id"])
	# A gate on a tree beside the ride.
	var body: Vector2i = foot[0]
	for f: Vector2i in foot:
		if f.x < body.x or (f.x == body.x and f.y < body.y):
			body = f
	var dir: int = World.DIRS.find(Vector2i(-1, 0))
	var gate_tile: Vector2i = body + Vector2i(-1, 0)
	var by_gate: int = _tree(p, "bush_round", gate_tile, true)
	var gate: CommandResult = p.execute(RideArea.ride_gate(ride_id, "entrance", gate_tile.x, gate_tile.y, dir))
	assert_true(gate.ok, gate.error)
	assert_eq(int(gate.data["trees"]), 1)
	assert_true(_gone(p, by_gate))
	_undo(p, gate)
	assert_false(_gone(p, by_gate), "the gate's undo plants it again")
	_undo(p, placed)
	assert_null(p.rides.ride(ride_id))
	assert_false(_gone(p, under), "the ride's undo plants it again")
	var stall_tree: int = _tree(p, "tree_pine", Vector2i(45, 12), true)
	var stall: CommandResult = p.execute(RideArea.stall_place("burger_stall", 45, 12, 0))
	assert_true(stall.ok, stall.error)
	assert_true(_gone(p, stall_tree))
	assert_eq(stall.inverse.size(), 2, "the stall, then the tree")


func test_track_pieces_clear_their_way() -> void:
	var clean: Park = _park()
	var start: CommandResult = clean.execute(TrackArea.track_start("junior_coaster", 10, 30, Z, 1, 4))
	assert_true(start.ok, start.error)
	var r: Ride = clean.rides.ride(int(start.data["id"]))
	var station: Vector2i = Vector2i(int(r.track.segments[0].boxes[0][0]), int(r.track.segments[0].boxes[0][1]))
	assert_true(clean.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	var piece_tile: Vector2i = Vector2i(-1, -1)
	for s: TrackSegment in r.track.segments:
		for b: Array in s.boxes:
			var t: Vector2i = Vector2i(int(b[0]), int(b[1]))
			var on_station: bool = false
			for sb: Array in r.track.segments[0].boxes:
				on_station = on_station or (int(sb[0]) == t.x and int(sb[1]) == t.y)
			if not on_station and piece_tile.x < 0:
				piece_tile = t
	assert_true(piece_tile.x >= 0, "the fixture found a piece tile")
	var p: Park = _park()
	var a: int = _tree(p, "tree_oak", station, true)
	var b2: int = _tree(p, "tree_oak", piece_tile, true)
	var started: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 10, 30, Z, 1, 4))
	assert_true(started.ok, started.error)
	assert_true(_gone(p, a), "the station clears its tile")
	assert_false(_gone(p, b2))
	var id: int = int(started.data["id"])
	var built: CommandResult = p.execute(TrackArea.track_build(id, true, "straight"))
	assert_true(built.ok, built.error)
	assert_true(_gone(p, b2), "the piece clears its tile")
	_undo(p, built)
	assert_false(_gone(p, b2), "the piece's undo plants it again")


func test_scenery_on_a_map_tree_replaces_it() -> void:
	var p: Park = _park()
	var old: int = _tree(p, "tree_oak", Vector2i(8, 8), true)
	var placed: CommandResult = p.execute(WorldArea.scenery_place("tree_pine", 8, 8, 0))
	assert_true(placed.ok, placed.error)
	assert_true(_gone(p, old))
	assert_eq(placed.inverse.size(), 2)
	_undo(p, placed)
	assert_false(_gone(p, old))
	assert_true(p.world.scenery_item(int(placed.data["id"])).is_empty(), "the new one is gone")


func test_moving_land_clears_trees_on_tiles_whose_ground_moves() -> void:
	var p: Park = _park()
	var id: int = _tree(p, "tree_oak", Vector2i(40, 40), true)
	var far: int = _tree(p, "tree_oak", Vector2i(44, 40), true)
	var mine: int = _tree(p, "tree_oak", Vector2i(50, 50), false)
	assert_eq(p.check(LandArea.raise(Rect2i(50, 50, 1, 1), 1)).error, "ground", "a player tree still refuses")
	var cash: int = p.finance.cash
	var raised: CommandResult = p.execute(LandArea.raise(Rect2i(40, 40, 1, 1), 1))
	assert_true(raised.ok, raised.error)
	assert_eq(int(raised.data["trees"]), 1)
	assert_true(_gone(p, id))
	assert_false(_gone(p, far))
	assert_false(_gone(p, mine))
	_clean(p)
	_undo(p, raised)
	assert_false(_gone(p, id), "back on its old ground")
	assert_eq(int(p.world.scenery_item(id)["z"]), Z)
	assert_eq(p.world.corner(40, 40), Z)
	assert_eq(p.finance.cash, cash)


func test_the_same_commands_give_the_same_park() -> void:
	var hashes: Array[int] = []
	for run: int in 2:
		var p: Park = _park()
		for i: int in 6:
			_tree(p, "tree_oak", Vector2i(5 + i, 20), true)
		var r: CommandResult = p.execute(_path([Vector2i(5, 20), Vector2i(6, 20), Vector2i(7, 20)], Z))
		assert_true(r.ok, r.error)
		hashes.append(JSON.stringify(p.world.to_dict()).hash())
	assert_eq(hashes[0], hashes[1])


func test_clears_names_only_the_maps_trees_and_plants() -> void:
	var p: Park = _park()
	var map_tree: int = _tree(p, "tree_oak", Vector2i(3, 3), true)
	var map_bush: int = _tree(p, "bush_round", Vector2i(4, 3), true)
	var mine: int = _tree(p, "tree_oak", Vector2i(5, 3), false)
	var prop: int = _tree(p, "balloon_arch", Vector2i(6, 3), true)
	assert_true(TreeClearing.clears(p, World.EL_SCENERY, map_tree))
	assert_true(TreeClearing.clears(p, World.EL_SCENERY, map_bush))
	assert_false(TreeClearing.clears(p, World.EL_SCENERY, mine))
	assert_false(TreeClearing.clears(p, World.EL_SCENERY, prop))
	assert_false(TreeClearing.clears(p, World.EL_PATH, map_tree), "only scenery")


func test_water_clears_the_trees_it_reaches_and_undo_brings_them_back() -> void:
	var p: Park = _park()
	# A small rise at (32, 10) that the water will not reach.
	for c: Vector2i in [Vector2i(32, 10), Vector2i(33, 10), Vector2i(32, 11), Vector2i(33, 11)]:
		p.world.set_corner(c.x, c.y, Z + 3)
	var oak: SceneryDef = _defs().scenery_item("tree_oak")
	var dry: int = p.world.add_scenery("tree_oak", Vector2i(32, 10), 1, 0, Z + 3, Z + 3 + oak.clearance, oak.value, oak.build_cost, 0, true)
	var wet: int = _tree(p, "tree_oak", Vector2i(30, 10), true)
	var mine: int = _tree(p, "tree_oak", Vector2i(30, 20), false)
	assert_eq(p.check(LandArea.water(Rect2i(30, 20, 1, 1), Z + 1)).error, "water", "a player tree still refuses")
	var cash: int = p.finance.cash
	var flooded: CommandResult = p.execute(LandArea.water(Rect2i(29, 10, 5, 1), Z + 1))
	assert_true(flooded.ok, flooded.error)
	assert_eq(int(flooded.data["trees"]), 1, "only the tree the water reaches")
	assert_true(_gone(p, wet))
	assert_false(_gone(p, dry), "the tree on the rise stays")
	assert_false(_gone(p, mine))
	assert_eq(p.finance.cash, cash - flooded.cost, "the tree brings and costs nothing")
	_clean(p)
	_undo(p, flooded)
	assert_false(_gone(p, wet), "planted again on dry ground")
	assert_false(p.world.is_water(Vector2i(30, 10)))
	assert_eq(p.finance.cash, cash)
