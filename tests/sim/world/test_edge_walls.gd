# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Walls and fences on tile edges (DESIGN 18.1): four levels of 3 m, the
## tile left free, a wall never cuts a path, nothing spans it, land under it
## stays put, removing and undo, and saves.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Track: GDScript = preload("res://tests/track/track_fixtures.gd")
const FENCE: String = "fence_plain"
const WALL: String = "wall_brick"
## Open grass on the guest fixture's map, away from its paths.
const OPEN: Vector2i = Vector2i(5, 5)


func _place(park: Park, def_id: String, tile: Vector2i, edge: int, level: int = -1) -> CommandResult:
	return park.execute(WorldArea.scenery_place_edge(def_id, tile.x, tile.y, edge, level))


func test_a_wall_stands_on_an_edge_and_leaves_the_tile_free() -> void:
	var park: Park = Fixture.make_park()
	var cash: int = park.finance.cash
	var check: CommandResult = park.check(WorldArea.scenery_place_edge(WALL, OPEN.x, OPEN.y, 0))
	assert_true(check.ok, check.error)
	assert_eq(int(check.data["level"]), 0, "the next free level")
	assert_eq(int(check.data["from"]), 0)
	assert_eq(int(check.data["to"]), World.EDGE_LEVEL_M)
	assert_eq(int(check.data["rot"]), 0, "north side, facing in")
	var pos: Array = check.data["pos"]
	assert_eq(Vector3(pos[0], pos[1], pos[2]), Vector3(OPEN.x * 4.0 + 2.0, 0.0, OPEN.y * 4.0), "the middle of the north edge")
	assert_eq(check.cost, 2000)
	var placed: CommandResult = _place(park, WALL, OPEN, 0)
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_eq(park.finance.cash, cash - 2000)
	assert_true(park.world.is_edge_item(id))
	assert_eq(park.world.edge_piece(OPEN, 0, 0), id)
	assert_eq(park.world.edge_piece(OPEN + Vector2i(0, -1), 2, 0), id, "the same edge seen from the tile above")
	assert_true(park.world.elements_at(OPEN).is_empty(), "it takes no tile")
	# The tile is still free for a whole tile item and for a path.
	assert_true(park.execute(WorldArea.scenery_place("fair_booth", OPEN.x, OPEN.y, 0)).ok, "a prop on the same tile")
	assert_true(park.execute(WorldArea.path_place([[OPEN.x + 1, OPEN.y, 0, -1]], PathNode.KIND_PATH, "paved")).ok)
	# Its value counts for its own tile (the inside one).
	var item: Dictionary = park.world.scenery_item(id)
	assert_eq(item["tile"], OPEN)
	var listed: Array[Dictionary] = park.world.scenery_in_chunk(Vector2i(0, 0))
	var found: bool = false
	for d: Dictionary in listed:
		if int(d["id"]) == id:
			found = true
			assert_eq(int(d["edge"]), 0)
			assert_eq(int(d["level"]), 0)
			assert_eq(d["pos"], park.world.edge_pos(OPEN, 0, 0), "the view draws it on the edge")
	assert_true(found)


func test_an_edge_def_without_an_edge_stands_on_the_side_its_rot_names() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(WorldArea.scenery_place(FENCE, OPEN.x, OPEN.y, 1))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(park.world.is_edge_item(id), "new fences are edge pieces")
	assert_eq(int(park.world.scenery_item(id)["edge"]), 3, "rot 1 faces east, so it stands on the west side")
	assert_eq(int(park.world.scenery_item(id)["rot"]), 1)
	assert_false(park.execute(WorldArea.scenery_place_edge("fair_booth", 8, 8, 0)).ok, "only edge defs stand on an edge")
	assert_eq(park.check(WorldArea.scenery_place_edge("fair_booth", 8, 8, 0)).error, "not_edge")


func test_four_levels_each_on_the_one_below() -> void:
	var park: Park = Fixture.make_park()
	assert_eq(park.check(WorldArea.scenery_place_edge(WALL, OPEN.x, OPEN.y, 1, 1)).error, "no_support", "level 1 needs level 0")
	var ids: PackedInt32Array = PackedInt32Array()
	for level: int in World.EDGE_LEVELS:
		assert_eq(park.world.next_edge_level(OPEN, 1), level)
		var placed: CommandResult = _place(park, WALL, OPEN, 1)
		assert_true(placed.ok, placed.error)
		ids.append(int(placed.data["id"]))
		assert_eq(int(park.world.scenery_item(ids[level])["z"]), World.EDGE_LEVEL_M * level)
	assert_eq(park.world.next_edge_level(OPEN, 1), -1)
	assert_eq(park.check(WorldArea.scenery_place_edge(WALL, OPEN.x, OPEN.y, 1)).error, "full")
	assert_eq(Array(park.world.edge_pieces(OPEN + Vector2i(1, 0), 3)), Array(ids), "the same stack from the other side")
	# Taken from the other side too.
	var other: CommandResult = park.check(WorldArea.scenery_place_edge(FENCE, OPEN.x + 1, OPEN.y, 3, 2))
	assert_eq(other.error, "occupied")
	assert_eq(int((other.data["blocker"] as Dictionary)["id"]), ids[2])
	assert_eq(park.check(WorldArea.scenery_place_edge(WALL, OPEN.x, OPEN.y, 1, 4)).error, "bad_value")
	assert_eq(park.check(WorldArea.scenery_place_edge(WALL, OPEN.x, OPEN.y, 7)).error, "bad_value")


func test_a_stack_comes_down_from_the_top_and_undo_puts_it_back() -> void:
	var park: Park = Fixture.make_park()
	var low: CommandResult = _place(park, WALL, OPEN, 2)
	var high: CommandResult = _place(park, WALL, OPEN, 2)
	assert_true(low.ok and high.ok)
	var low_id: int = int(low.data["id"])
	var high_id: int = int(high.data["id"])
	var held: CommandResult = park.check(WorldArea.scenery_remove(low_id))
	assert_eq(held.error, "holds_up")
	assert_eq(int(held.data["above"]), high_id)
	var before: String = JSON.stringify(park.world.to_dict())
	var gone: CommandResult = park.execute(WorldArea.scenery_remove(high_id))
	assert_true(gone.ok, gone.error)
	assert_eq(gone.refund, 2000, "a new piece refunds in full")
	assert_eq(park.world.edge_piece(OPEN, 2, 1), 0)
	var back: Dictionary = gone.inverse[0]
	assert_eq(int(back.get("edge", -1)), 2, "the undo names the edge")
	assert_eq(int(back.get("level", -1)), 1, "and the level")
	assert_true(park.execute(back).ok, "undo of the removal")
	assert_eq(park.world.edge_piece(OPEN, 2, 1), high_id, "same id, same edge, same level")
	assert_eq(JSON.stringify(park.world.to_dict()), before, "the map as it was")
	# Undo of the placing removes it again.
	assert_true(park.execute(high.inverse[0]).ok)
	assert_eq(park.world.edge_piece(OPEN, 2, 1), 0)
	assert_true(park.execute(WorldArea.scenery_remove(low_id)).ok, "the top gone, the bottom may go")
	assert_false(park.world.has_edge_pieces())


func test_a_wall_never_cuts_a_path_link_but_a_gate_may_stand_there() -> void:
	var park: Park = Fixture.make_park()
	# The main path runs north and south along x = 12; (12, 10) links south.
	var cut: CommandResult = park.check(WorldArea.scenery_place_edge(WALL, 12, 10, 2))
	assert_eq(cut.error, "path_link")
	assert_eq(park.check(WorldArea.scenery_place_edge(FENCE, 12, 11, 0)).error, "path_link", "from the other side too")
	assert_true(park.check(WorldArea.scenery_place_edge(WALL, 12, 10, 1)).ok, "along the path's side, where nothing links")
	# A gate piece may stand on a linked edge, and blocks nothing.
	var gate: SceneryDef = SceneryDef.new()
	gate.id = "test_edge_gate"
	gate.name = "Test gate"
	gate.role = "gate"
	gate.build_cost = 500
	gate.clearance = 3
	gate.model_params = {"size": "E"}
	park.defs.scenery[gate.id] = gate
	var through: CommandResult = _place(park, gate.id, Vector2i(12, 10), 2)
	park.defs.scenery.erase(gate.id)
	assert_true(through.ok, through.error)
	var n: PathNode = park.world.paths.node(Fixture.node_at(park, Vector2i(12, 10)))
	assert_ne(n.links[2], 0, "the link stays")


func test_a_path_is_refused_across_a_wall() -> void:
	var park: Park = Fixture.make_park()
	assert_true(park.execute(WorldArea.path_place([[6, 5, 0, -1]], PathNode.KIND_PATH, "paved")).ok)
	assert_true(_place(park, FENCE, OPEN, 1).ok, "a fence between (5, 5) and the path at (6, 5)")
	var refused: CommandResult = park.check(WorldArea.path_place([[5, 5, 0, -1]], PathNode.KIND_PATH, "paved"))
	assert_eq(refused.error, "wall")
	assert_eq(str(((refused.data.get("tiles", [{}]) as Array)[0] as Dictionary).get("why", "")), "path", "the player reads what the wall blocks")
	# A stroke that would run across the fence is refused too.
	assert_eq(park.check(WorldArea.path_place([[4, 4, 0, -1], [4, 5, 0, -1], [5, 5, 0, -1]], PathNode.KIND_PATH, "paved")).error, "wall")
	# Beside the fence but not across it: fine.
	assert_true(park.check(WorldArea.path_place([[6, 6, 0, -1]], PathNode.KIND_PATH, "paved")).ok)
	assert_true(park.check(WorldArea.path_place([[5, 6, 0, -1]], PathNode.KIND_PATH, "paved")).ok)


func test_nothing_that_spans_the_edge() -> void:
	var park: Park = Fixture.make_park()
	var ride: CommandResult = park.execute(RideArea.ride_place("carousel", 4, 3, 0))
	assert_true(ride.ok, ride.error)
	var r: Ride = park.rides.ride(int(ride.data["id"]))
	# Two tiles of the ride side by side.
	var a: Vector2i = r.tiles[0]
	var side: int = -1
	for d: int in 4:
		if r.tiles.has(a + World.DIRS[d]):
			side = d
			break
	assert_true(side >= 0)
	var inside: CommandResult = park.check(WorldArea.scenery_place_edge(WALL, a.x, a.y, side))
	assert_eq(inside.error, "blocked", "not through the middle of a ride")
	# A 2 by 2 tree the player planted is in the way; one of the map's own
	# gives way, as for anything built (TreeClearing).
	var tree: SceneryDef = park.defs.scenery_item("jungle_banyan")
	var planted: int = park.world.add_scenery(tree.id, Vector2i(16, 4), 2, 0, 0, tree.clearance, tree.value, tree.build_cost, 0, false)
	assert_eq(park.check(WorldArea.scenery_place_edge(WALL, 16, 4, 1)).error, "blocked")
	assert_true(park.check(WorldArea.scenery_place_edge(WALL, 16, 4, 0)).ok, "its outer edge is free")
	park.world.remove_scenery(planted)
	var wild: int = park.world.add_scenery(tree.id, Vector2i(16, 4), 2, 0, 0, tree.clearance, tree.value, 0, 0, true)
	var cleared: CommandResult = park.check(WorldArea.scenery_place_edge(WALL, 16, 4, 1))
	assert_true(cleared.ok, cleared.error)
	assert_eq(int(cleared.data.get("trees", 0)), 1, "the map's tree gives way")
	var built: CommandResult = _place(park, WALL, Vector2i(16, 4), 1)
	assert_true(built.ok, built.error)
	assert_false(park.world.scenery.has(wild))
	assert_eq(built.inverse.size(), 2, "one undo puts back the wall's removal and the tree")


func test_track_running_across_an_edge_refuses_a_wall() -> void:
	var park: Park = Track.park()
	var ride_id: int = Track.start(park, 10, 10, 0, 1)
	assert_true(ride_id != 0)
	var r: Ride = park.rides.ride(ride_id)
	var tiles: Array[Vector2i] = []
	for seg: TrackSegment in r.track.segments:
		for box: Array in seg.boxes:
			var t: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not tiles.has(t):
				tiles.append(t)
	var a: Vector2i = tiles[1]
	var b: Vector2i = tiles[2]
	var across: int = World.DIRS.find(b - a)
	assert_true(across >= 0, "two tiles in a row")
	var refused: CommandResult = park.check(WorldArea.scenery_place_edge(WALL, a.x, a.y, across))
	assert_eq(refused.error, "blocked")
	assert_eq(int((refused.data.get("blocker", {}) as Dictionary).get("kind", -1)), World.EL_TRACK)
	# Along the side of the station, the track does not cross.
	var along: int = (across + 1) % 4
	var beside: Vector2i = a + World.DIRS[along]
	if not tiles.has(beside):
		var ok: CommandResult = park.check(WorldArea.scenery_place_edge(WALL, a.x, a.y, along))
		assert_true(ok.ok, ok.error)


func test_land_under_a_wall_stays_put() -> void:
	var park: Park = Fixture.make_park()
	assert_true(_place(park, WALL, OPEN, 0).ok)
	var raise: CommandResult = park.check(LandArea.raise(Rect2i(OPEN, Vector2i(1, 1)), 1))
	assert_eq(raise.error, "wall")
	assert_eq(raise.data["tile"], OPEN)
	assert_eq(int(raise.data["edge"]), 0)
	assert_true(park.check(LandArea.raise(Rect2i(OPEN + Vector2i(0, 1), Vector2i(1, 1)), 1)).ok, "the tile below touches no end of the wall")
	assert_eq(park.check(LandArea.raise(Rect2i(OPEN + Vector2i(1, -1), Vector2i(1, 1)), 1)).error, "wall", "a corner at the wall's end")


func test_edge_pieces_count_like_a_prop_on_their_tile() -> void:
	var park: Park = Fixture.make_park()
	var before: int = park.world.scenery_near(OPEN)
	assert_true(_place(park, WALL, OPEN, 2).ok)
	assert_eq(park.world.scenery_near(OPEN), before + 1, "a brick wall is worth 1, on its own tile")
	var ride: CommandResult = park.execute(RideArea.ride_place("carousel", 4, 3, 0))
	assert_true(ride.ok, ride.error)
	var r: Ride = park.rides.ride(int(ride.data["id"]))
	var with: int = int(RideBonus.compute(park, r)["total"])
	for id: int in park.world.scenery_ids.duplicate():
		park.execute(WorldArea.scenery_remove(id))
	assert_true(int(RideBonus.compute(park, r)["total"]) < with, "the ride bonus counts it")


func test_edge_pieces_survive_a_load_and_bad_ones_are_dropped() -> void:
	var park: Park = Fixture.make_park()
	var a: int = int(_place(park, WALL, OPEN, 0).data["id"])
	var b: int = int(_place(park, WALL, OPEN, 0).data["id"])
	var c: int = int(_place(park, FENCE, OPEN, 3).data["id"])
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park)))
	var q: Park = SaveStore.park_from_dict(data.duplicate(true), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	assert_eq(q.world.edge_piece(OPEN, 0, 0), a)
	assert_eq(q.world.edge_piece(OPEN, 0, 1), b)
	assert_eq(q.world.edge_piece(OPEN, 3, 0), c)
	assert_eq(q.check(WorldArea.scenery_place_edge(WALL, OPEN.x, OPEN.y, 0)).data.get("level"), 2, "the next level after a load")
	# A tampered record: a level out of range, and a second piece on a taken slot.
	var items: Array = (data["world"] as Dictionary)["scenery"]
	for entry: Variant in items:
		var d: Dictionary = entry
		if int(d["id"]) == b:
			d["level"] = 9
		if int(d["id"]) == c:
			d["edge"] = 0
			d["level"] = 0
	var r: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(r, SaveStore.last_error)
	if r != null:
		assert_eq(r.world.edge_piece(OPEN, 0, 0), a)
		assert_false(r.world.scenery.has(b), "bad level dropped")
		assert_false(r.world.scenery.has(c), "slot taken: dropped")


func test_an_old_whole_tile_fence_keeps_working() -> void:
	var park: Park = Fixture.make_park()
	# As a save from before edge pieces holds it: no edge, a whole tile.
	var old: int = park.world.add_scenery(FENCE, OPEN, 1, 2, 0, 1, 0, 800, 0, false)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park)))
	var q: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_false(q.world.is_edge_item(old), "not converted")
	assert_false(q.world.elements_at(OPEN).is_empty(), "still takes its tile")
	assert_eq(q.check(WorldArea.scenery_place("fair_booth", OPEN.x, OPEN.y, 0)).error, "blocked")
	# Removed and put back by undo, it comes back as it was.
	var gone: CommandResult = q.execute(WorldArea.scenery_remove(old))
	assert_true(gone.ok, gone.error)
	assert_false((gone.inverse[0] as Dictionary).has("edge"))
	assert_true(q.execute(gone.inverse[0]).ok)
	assert_false(q.world.is_edge_item(old))
	assert_false(q.world.elements_at(OPEN).is_empty())


func test_undo_of_a_path_removal_is_refused_across_a_wall_built_since() -> void:
	var park: Park = Fixture.make_park()
	assert_true(park.execute(WorldArea.path_place([[5, 5, 0, -1], [6, 5, 0, -1]], PathNode.KIND_PATH, "paved")).ok)
	var gone: CommandResult = park.execute(WorldArea.path_remove([Fixture.node_at(park, OPEN)]))
	assert_true(gone.ok, gone.error)
	assert_true(_place(park, FENCE, OPEN, 1).ok, "nothing links across now")
	var back: CommandResult = park.check(gone.inverse[0])
	assert_eq(back.error, "wall", "the link would cut the fence")
	assert_eq(str(back.data.get("why", "")), "path")


func test_two_path_pieces_coming_back_together_across_a_wall_are_refused() -> void:
	var park: Park = Fixture.make_park()
	assert_true(park.execute(WorldArea.path_place([[5, 5, 0, -1], [6, 5, 0, -1]], PathNode.KIND_PATH, "paved")).ok)
	var gone: CommandResult = park.execute(WorldArea.path_remove([Fixture.node_at(park, OPEN), Fixture.node_at(park, Vector2i(6, 5))]))
	assert_true(gone.ok, gone.error)
	assert_true(_place(park, FENCE, OPEN, 1).ok, "a fence where the two pieces met")
	var back: CommandResult = park.check(gone.inverse[0])
	assert_eq(back.error, "wall", "the link between the two would cut the fence")


func test_water_does_not_rise_onto_a_wall_s_own_tile() -> void:
	var park: Park = Fixture.make_park()
	var id: int = int(_place(park, WALL, OPEN, 0).data["id"])
	var refused: CommandResult = park.check(LandArea.water(Rect2i(OPEN.x, OPEN.y, 1, 1), 1))
	assert_eq(refused.error, "wall")
	assert_eq(int((refused.data.get("blocker", {}) as Dictionary).get("id", 0)), id)
	var shore: CommandResult = park.check(LandArea.water(Rect2i(OPEN.x, OPEN.y - 1, 1, 1), 1))
	assert_true(shore.ok, "the lake beyond the wall: " + shore.error)


func test_a_ride_gate_does_not_open_onto_a_wall() -> void:
	var park: Park = Fixture.make_park()
	var ride: CommandResult = park.execute(RideArea.ride_place("carousel", 4, 3, 0))
	assert_true(ride.ok, ride.error)
	var r: Ride = park.rides.ride(int(ride.data["id"]))
	# The tile east of the ride's east most tile in its middle row.
	var east: Vector2i = r.tiles[0]
	for t: Vector2i in r.tiles:
		if t.x > east.x:
			east = t
	var gate: Vector2i = east + Vector2i(1, 0)
	assert_true(park.check(RideArea.ride_gate(r.id, "exit", gate.x, gate.y, 1)).ok, "an open edge")
	assert_true(_place(park, FENCE, gate, 1).ok)
	var refused: CommandResult = park.check(RideArea.ride_gate(r.id, "exit", gate.x, gate.y, 1))
	assert_eq(refused.error, "wall")
	assert_eq(str(refused.data.get("why", "")), "gate")


func test_a_stall_does_not_serve_onto_a_wall() -> void:
	var park: Park = Fixture.make_park()
	var tile: Vector2i = Vector2i(8, 8)
	assert_true(_place(park, FENCE, tile, 0).ok)
	var facing: CommandResult = park.check(RideArea.stall_place("burger_stall", tile.x, tile.y, 0))
	assert_eq(facing.error, "wall", "facing the fence")
	assert_eq(str(facing.data.get("why", "")), "counter")
	var side: CommandResult = park.check(RideArea.stall_place("burger_stall", tile.x, tile.y, 1))
	assert_true(side.ok, "the fence behind or beside it is fine: " + side.error)


func test_undo_of_a_stall_demolish_is_refused_facing_a_wall_built_since() -> void:
	var park: Park = Fixture.make_park()
	var tile: Vector2i = Vector2i(8, 8)
	var placed: CommandResult = park.execute(RideArea.stall_place("burger_stall", tile.x, tile.y, 0))
	assert_true(placed.ok, placed.error)
	var gone: CommandResult = park.execute(RideArea.stall_demolish(int(placed.data["id"])))
	assert_true(gone.ok, gone.error)
	assert_true(_place(park, FENCE, tile, 0).ok, "nothing faces the edge now")
	var back: CommandResult = park.check(gone.inverse[0])
	assert_eq(back.error, "wall")
	assert_eq(str(back.data.get("why", "")), "counter")


func test_undo_of_a_ride_demolish_is_refused_into_a_wall_built_since() -> void:
	for case: int in 2:
		var park: Park = Fixture.make_park()
		var ride: CommandResult = park.execute(RideArea.ride_place("carousel", 4, 3, 0))
		assert_true(ride.ok, ride.error)
		var r: Ride = park.rides.ride(int(ride.data["id"]))
		var east: Vector2i = r.tiles[0]
		for t: Vector2i in r.tiles:
			if t.x > east.x:
				east = t
		var gate: Vector2i = east + Vector2i(1, 0)
		assert_true(park.execute(RideArea.ride_gate(r.id, "exit", gate.x, gate.y, 1)).ok)
		var gone: CommandResult = park.execute(RideArea.ride_demolish(r.id))
		assert_true(gone.ok, gone.error)
		assert_null(park.rides.ride(r.id), "gone at once")
		assert_true(park.check(gone.inverse[0]).ok, "nothing in the way yet")
		if case == 0:
			assert_true(_place(park, FENCE, gate, 1).ok, "on the exit's front edge")
		else:
			assert_true(_place(park, FENCE, east, 3).ok, "between two of the ride's own tiles")
		var back: CommandResult = park.check(gone.inverse[0])
		assert_eq(back.error, "wall", "case %d" % case)
		# A gate names what it opens onto; a wall inside the ride is only in the way.
		assert_eq(str(back.data.get("why", "")), "gate" if case == 0 else "", "case %d" % case)


func test_a_ride_or_a_big_item_is_refused_across_a_wall_standing_there() -> void:
	var park: Park = Fixture.make_park()
	var tiles: Array[Vector2i] = RideStore.footprint(park.defs.ride("carousel"), Vector2i(4, 3), 0)
	var a: Vector2i = tiles[0]
	var side: int = 1 if tiles.has(a + World.DIRS[1]) else 2
	var wall: int = int(_place(park, FENCE, a, side).data.get("id", 0))
	assert_ne(wall, 0)
	var ride: CommandResult = park.check(RideArea.ride_place("carousel", 4, 3, 0))
	assert_eq(ride.error, "wall", "the same question the undo of its demolish asks")
	assert_eq(int((ride.data.get("blocker", {}) as Dictionary).get("id", 0)), wall)
	# A 2 by 2 tree the same.
	var tree_wall: int = int(_place(park, FENCE, Vector2i(16, 4), 1).data.get("id", 0))
	var tree: CommandResult = park.check(WorldArea.scenery_place("jungle_banyan", 16, 4, 0))
	assert_eq(tree.error, "wall")
	assert_eq(int((tree.data.get("blocker", {}) as Dictionary).get("id", 0)), tree_wall)
	assert_true(park.check(WorldArea.scenery_place("jungle_banyan", 16, 6, 0)).ok, "away from the wall")


func test_turning_a_path_into_a_queue_never_links_through_a_wall() -> void:
	var park: Park = Fixture.make_park()
	assert_true(park.execute(WorldArea.path_place([[5, 8, 0, -1], [6, 8, 0, -1], [7, 8, 0, -1]], PathNode.KIND_QUEUE, "paved")).ok)
	assert_true(park.execute(WorldArea.path_place([[6, 7, 0, -1]], PathNode.KIND_PATH, "paved")).ok)
	var above: PathNode = park.world.paths.node(Fixture.node_at(park, Vector2i(6, 7)))
	assert_eq(above.links[2], 0, "the full queue piece below takes no third link")
	assert_true(_place(park, FENCE, Vector2i(6, 7), 2).ok, "no link crosses, so the fence may stand")
	assert_true(park.execute(WorldArea.path_remove([Fixture.node_at(park, Vector2i(7, 8))])).ok, "now the queue piece below has room")
	var turned: CommandResult = park.check(WorldArea.path_place([[6, 7, 0, -1]], PathNode.KIND_QUEUE, "paved"))
	assert_eq(turned.error, "wall")
	assert_eq(str(((turned.data.get("tiles", [{}]) as Array)[0] as Dictionary).get("why", "")), "path")
	park.execute(WorldArea.path_place([[6, 7, 0, -1]], PathNode.KIND_QUEUE, "paved"))
	assert_eq(park.world.paths.node(Fixture.node_at(park, Vector2i(6, 7))).links[2], 0, "still no link through the fence")


func test_a_wall_never_stands_before_the_gate_of_another_station() -> void:
	var park: Park = Fixture.make_park()
	var ride: CommandResult = park.execute(RideArea.ride_place("carousel", 4, 3, 0))
	assert_true(ride.ok, ride.error)
	var r: Ride = park.rides.ride(int(ride.data["id"]))
	# A second station's gate, as a transport ride has (r.platforms).
	var station: TrackStation = TrackStation.new()
	station.entrance = Vector2i(16, 10)
	station.entrance_dir = 0
	r.platforms.append(station)
	assert_eq(park.check(WorldArea.scenery_place_edge(WALL, 16, 10, 0)).error, "door")
	assert_eq(park.check(WorldArea.scenery_place_edge(WALL, 16, 9, 2)).error, "door", "seen from the tile in front too")
	r.platforms.clear()


func test_a_loaded_edge_piece_keeps_its_wilt_and_loose_pieces_are_dropped() -> void:
	var park: Park = Fixture.make_park()
	var bottom: int = int(_place(park, WALL, OPEN, 0).data["id"])
	var top: int = int(_place(park, WALL, OPEN, 0).data["id"])
	var loose: int = int(_place(park, WALL, OPEN, 1).data["id"])
	park.world.set_wilted(bottom, true)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park)))
	var q: Park = SaveStore.park_from_dict(data.duplicate(true), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_true(q.world.is_wilted(bottom), "wilted after a load")
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	# Tampered: the east piece claims level 2 with nothing under it.
	for entry: Variant in (data["world"] as Dictionary)["scenery"]:
		var d: Dictionary = entry
		if int(d["id"]) == loose:
			d["level"] = 2
	var r: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(r, SaveStore.last_error)
	if r != null:
		assert_false(r.world.scenery.has(loose), "a floating piece goes")
		assert_true(r.world.scenery.has(top), "a supported one stays")


func test_a_demolished_track_comes_back_unless_a_wall_now_crosses_its_track() -> void:
	var park: Park = Track.park()
	var ride_id: int = Track.start(park, 10, 10, 0, 1)
	var r: Ride = park.rides.ride(ride_id)
	var tiles: Array[Vector2i] = []
	for seg: TrackSegment in r.track.segments:
		for box: Array in seg.boxes:
			var t: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not tiles.has(t):
				tiles.append(t)
	var a: Vector2i = tiles[1]
	var across: int = World.DIRS.find(tiles[2] - a)
	var along: int = (across + 1) % 4
	if tiles.has(a + World.DIRS[along]):
		along = (across + 3) % 4
	var gone: CommandResult = park.execute(RideArea.ride_demolish(ride_id))
	assert_true(gone.ok, gone.error)
	# A wall along the side of the station: the track never crosses it.
	var side_wall: CommandResult = park.execute(WorldArea.scenery_place_edge(WALL, a.x, a.y, along))
	assert_true(side_wall.ok, side_wall.error)
	assert_true(park.check(gone.inverse[0]).ok, "a wall beside the track is fine")
	# A wall the track runs across refuses it.
	assert_true(park.execute(WorldArea.scenery_place_edge(WALL, a.x, a.y, across)).ok, "nothing there now")
	var back: CommandResult = park.check(gone.inverse[0])
	assert_eq(back.error, "wall")
