# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Path pieces, links, slopes, costs and the path commands (DESIGN 5.7,
## ECONOMY 2.2 and 3, DESIGN 21.2).

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")


func test_flat_pieces_in_a_stroke_link_to_each_other() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 4)), PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 3 * 1200)
	var a: PathNode = F.node_at(p, Vector2i(2, 2))
	var b: PathNode = F.node_at(p, Vector2i(3, 2))
	var c: PathNode = F.node_at(p, Vector2i(4, 2))
	assert_eq(a.links[1], b.id)
	assert_eq(b.links[3], a.id)
	assert_eq(b.links[1], c.id)
	assert_eq(c.links[3], b.id)
	assert_eq(a.links[0] + a.links[2] + a.links[3], 0)
	assert_eq(r.data["ids"], [a.id, b.id, c.id])


func test_a_new_piece_links_to_paths_already_there() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 4)), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.path_place(F.stroke([Vector2i(3, 3)]), PathNode.KIND_PATH, "gravel"))
	var mid: PathNode = F.node_at(p, Vector2i(3, 2))
	var below: PathNode = F.node_at(p, Vector2i(3, 3))
	assert_eq(mid.links[2], below.id)
	assert_eq(below.links[0], mid.id)


func test_slopes_link_at_their_low_and_high_ends_only() -> void:
	var p: Park = F.park()
	var w: World = p.world
	# Tile (3, 2) rises 2 m toward the east; (4, 2) is flat at 12.
	for y: int in [2, 3]:
		w.set_corner(4, y, 12)
		w.set_corner(5, y, 12)
	assert_eq(w.ground_piece(Vector2i(3, 2)), Vector2i(10, 1))
	assert_eq(w.ground_piece(Vector2i(4, 2)), Vector2i(12, -1))
	var tiles: Array = [WorldArea.ground_tile(w, Vector2i(2, 2)), WorldArea.ground_tile(w, Vector2i(3, 2)), WorldArea.ground_tile(w, Vector2i(4, 2))]
	var r: CommandResult = p.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 3 * 1200 + 200, "the slope costs $2 more")
	var low: PathNode = F.node_at(p, Vector2i(2, 2))
	var slope: PathNode = F.node_at(p, Vector2i(3, 2))
	var high: PathNode = F.node_at(p, Vector2i(4, 2))
	assert_eq(slope.slope, 1)
	assert_eq(low.links[1], slope.id)
	assert_eq(slope.links[1], high.id)
	# A bridge deck at 12 beside the slope does not join its sloped side.
	r = p.execute(WorldArea.path_place([[3, 3, 12, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	assert_eq(slope.links[2], 0, "a sloped side never links")
	var bridge: PathNode = F.node_at(p, Vector2i(3, 3))
	assert_eq(bridge.links[0], 0)
	assert_eq(bridge.links[1], 0, "12 m deck east of it meets nothing: (4, 3) is empty")


func test_flat_piece_meets_the_low_end_of_a_slope() -> void:
	var n: PathNode = PathNode.new()
	n.z = 4
	n.slope = 2
	assert_eq(n.edge_height(0), 4)
	assert_eq(n.edge_height(2), 6)
	assert_eq(n.edge_height(1), -1)
	assert_eq(n.edge_height(3), -1)


func test_a_queue_links_to_at_most_two_and_one_path() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(5, 2, 6)), PathNode.KIND_PATH, "paved"))
	var r: CommandResult = p.execute(WorldArea.path_place(F.stroke(F.row(4, 2, 6)), PathNode.KIND_QUEUE, "paved"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 5 * 1000, "queues cost $10 a tile")
	for x: int in range(2, 7):
		var q: PathNode = F.node_at(p, Vector2i(x, 4))
		assert_true(q.link_count() <= 2, "queue at %d has %d links" % [x, q.link_count()])
		var paths: int = 0
		for dir: int in 4:
			var m: PathNode = p.world.paths.node(q.links[dir])
			if m != null and m.kind != PathNode.KIND_QUEUE:
				paths += 1
		assert_true(paths <= 1)
	assert_eq(F.node_at(p, Vector2i(4, 4)).links[2], 0, "the middle of the line keeps to the line")
	assert_eq(F.node_at(p, Vector2i(2, 4)).links[2], F.node_at(p, Vector2i(2, 5)).id, "an end joins the path")


func test_refusals_say_why_per_tile() -> void:
	var p: Park = F.park()
	var w: World = p.world
	w.owned[0] = 0
	w.water[5 * w.width + 5] = 12
	w.set_corner(8, 8, 13)
	p.execute(WorldArea.scenery_place("tree_oak", 2, 2, 0))
	var tiles: Array = [[0, 0, 10, -1], [5, 5, 10, -1], [8, 8, 10, -1], [2, 2, 10, -1], [30, 1, 10, -1], [1, 1, 63, 0], [3, 3, 10, -1], [6, 6, 10, -1]]
	var r: CommandResult = p.check(WorldArea.path_place(tiles, PathNode.KIND_PATH, "brick"))
	assert_false(r.ok)
	assert_eq(r.error, "not_owned")
	var codes: Array = []
	for t: Variant in r.data["tiles"]:
		codes.append(t["error"])
	assert_eq(codes, ["not_owned", "water", "terrain", "blocked", "off_map", "too_high"])
	assert_eq(r.data["ok_count"], 2)
	assert_eq(r.cost, 2 * 1500, "the cost of the good tiles, for 'Build 2 of 8'")
	var blocked: Dictionary = r.data["tiles"][3]
	assert_eq(blocked["blocker"]["kind"], World.EL_SCENERY)
	assert_eq(blocked["blocker"]["name"], "Oak")
	assert_eq(blocked["tile"], Vector2i(2, 2))
	# A bridge over the water at 13 m clears it (1 m above the 12 m water).
	assert_true(p.check(WorldArea.path_place([[5, 5, 13, -1]], PathNode.KIND_PATH, "paved")).ok)
	assert_false(p.check(WorldArea.path_place([[5, 5, 12, -1]], PathNode.KIND_PATH, "paved")).ok)


func test_elevated_pieces_cost_more() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.check(WorldArea.path_place([[4, 4, 13, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 1200 + 3 * 200)
	r = p.check(WorldArea.path_place([[4, 4, 13, 2]], PathNode.KIND_PATH, "boardwalk"))
	assert_eq(r.cost, 1800 + 200 + 4 * 200, "slope, and 4 m from ground to the middle of the deck")


func test_bridges_stack_over_paths_with_room() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke([Vector2i(4, 4)]), PathNode.KIND_PATH, "paved"))
	var r: CommandResult = p.check(WorldArea.path_place([[4, 4, 12, -1]], PathNode.KIND_PATH, "paved"))
	assert_eq(r.error, "blocked", "2 m above a deck is inside its 3 m clearance")
	r = p.execute(WorldArea.path_place([[4, 4, 13, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	assert_eq(p.world.paths.nodes_at(Vector2i(4, 4)).size(), 2)
	assert_eq(p.world.paths.nodes_at(Vector2i(4, 4))[0].z, 10, "lowest deck first")


func test_existing_pieces_in_a_stroke_are_skipped() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 3)), PathNode.KIND_PATH, "paved"))
	var r: CommandResult = p.check(WorldArea.path_place(F.stroke(F.row(2, 2, 5)), PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 2 * 1200)
	assert_eq(r.data["existing"], 2)
	assert_eq(p.check(WorldArea.path_place(F.stroke(F.row(2, 2, 3)), PathNode.KIND_PATH, "paved")).error, "exists")


func test_not_enough_cash() -> void:
	var p: Park = F.park()
	p.finance.add(p, "L22", -p.finance.cash + 500)
	var r: CommandResult = p.check(WorldArea.path_place(F.stroke(F.row(2, 2, 3)), PathNode.KIND_PATH, "paved"))
	assert_eq(r.error, "no_cash")
	assert_eq(r.data["cost"], 2400)
	assert_eq(r.data["cash"], 500)


func test_check_changes_nothing() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 5)), PathNode.KIND_PATH, "paved"))
	F.settle(p)
	var before: String = SaveStore.state_hash(p)
	p.check(WorldArea.path_place(F.stroke(F.row(3, 2, 5)), PathNode.KIND_PATH, "paved"))
	p.check(WorldArea.path_remove([F.node_at(p, Vector2i(2, 2)).id]))
	p.check(WorldArea.scenery_place("tree_oak", 9, 9, 1))
	p.check(WorldArea.item_place(F.node_at(p, Vector2i(3, 2)).id, 0, "bench"))
	assert_eq(SaveStore.state_hash(p), before)


func test_place_then_undo_gives_back_every_cent() -> void:
	var p: Park = F.park()
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 6)), PathNode.KIND_PATH, "brick"))
	assert_eq(p.finance.cash, cash - 5 * 1500)
	assert_eq(r.inverse.size(), 1)
	p.clock.tick += 20 * SimClock.TICKS_PER_DAY
	var u: CommandResult = p.execute(r.inverse[0])
	assert_true(u.ok, u.error)
	assert_eq(u.refund, 5 * 1500, "undo refunds 100% even days later")
	assert_eq(p.finance.cash, cash)
	assert_eq(p.world.paths.ids.size(), 0)
	assert_true(p.world.elements_at(Vector2i(2, 2)).is_empty())


func test_undo_of_a_place_is_refused_once_items_are_added() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 3)), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.item_place(F.node_at(p, Vector2i(2, 2)).id, 0, "bench"))
	assert_eq(p.check(r.inverse[0]).error, "changed")


func test_demolish_refunds_by_age_and_undo_restores_exactly() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 4)), PathNode.KIND_PATH, "paved"))
	var mid: PathNode = F.node_at(p, Vector2i(3, 2))
	p.execute(WorldArea.item_place(mid.id, 0, "bench"))
	p.world.add_litter(mid.id, 3)
	var shape: Array = p.world.paths.to_dict()["nodes"]
	# Same day: 100% back.
	assert_eq(p.check(WorldArea.path_remove([mid.id])).refund, 1200 + 6000)
	# Two days on: 25% back (ECONOMY 3).
	p.clock.tick += 2 * SimClock.TICKS_PER_DAY
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(WorldArea.path_remove([mid.id]))
	assert_true(r.ok, r.error)
	assert_eq(r.refund, 300 + 1500)
	assert_eq(p.finance.cash, cash + 1800)
	assert_eq(F.node_at(p, Vector2i(2, 2)).links[1], 0, "the neighbors lost their link")
	var u: CommandResult = p.execute(r.inverse[0])
	assert_true(u.ok, u.error)
	assert_eq(p.finance.cash, cash, "undo charges back exactly the refund")
	var back: PathNode = p.world.paths.node(mid.id)
	assert_not_null(back, "the piece comes back with its id")
	assert_eq(back.items[0], "bench")
	assert_eq(F.node_at(p, Vector2i(2, 2)).links[1], mid.id)
	# Litter is not an object and does not come back.
	shape[1]["litter"] = 0
	assert_eq(p.world.paths.to_dict()["nodes"], shape)


func test_undo_of_a_demolish_needs_the_space_and_the_cash() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke([Vector2i(3, 3)]), PathNode.KIND_PATH, "paved"))
	var r: CommandResult = p.execute(WorldArea.path_remove([F.node_at(p, Vector2i(3, 3)).id]))
	p.execute(WorldArea.scenery_place("tree_oak", 3, 3, 0))
	assert_eq(p.check(r.inverse[0]).error, "blocked")


func test_road_and_unowned_pieces_cannot_be_removed() -> void:
	var p: Park = F.park()
	var road: PathNode = p.world.add_path(Vector2i(9, 19), 10, -1, PathNode.KIND_ROAD, "paved")
	assert_eq(p.check(WorldArea.path_remove([road.id])).error, "road")
	assert_eq(p.check(WorldArea.path_remove([999])).error, "unknown_id")


func test_path_items() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 3)), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.path_place(F.stroke(F.row(4, 2, 3)), PathNode.KIND_QUEUE, "paved"))
	var path: PathNode = F.node_at(p, Vector2i(2, 2))
	var queue: PathNode = F.node_at(p, Vector2i(2, 4))
	var r: CommandResult = p.execute(WorldArea.item_place(path.id, 0, "litter_bin"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 5000)
	assert_eq(p.check(WorldArea.item_place(path.id, 0, "bench")).error, "occupied")
	assert_eq(p.check(WorldArea.item_place(queue.id, 0, "bench")).error, "queue_item")
	assert_eq(p.check(WorldArea.item_place(path.id, 1, "queue_screen")).error, "needs_queue")
	assert_true(p.check(WorldArea.item_place(queue.id, 0, "queue_screen")).ok)
	assert_eq(p.check(WorldArea.item_place(path.id, 1, "tree_oak")).error, "unknown_id")
	assert_eq(p.check(WorldArea.item_place(path.id, 7, "bench")).error, "bad_value")
	# The bin is listed for nodes within 3 tiles.
	assert_eq(p.world.bins_near(F.node_at(p, Vector2i(3, 2)).id), PackedInt32Array([path.id * 4]))
	var u: CommandResult = p.execute(r.inverse[0])
	assert_true(u.ok, u.error)
	assert_eq(path.items[0], "")
	assert_eq(p.world.bins_near(path.id).size(), 0)
	r = p.execute(WorldArea.item_place(path.id, 2, "bench"))
	p.clock.tick += 5 * SimClock.TICKS_PER_DAY
	var removed: CommandResult = p.execute(WorldArea.item_remove(path.id, 2))
	assert_eq(removed.refund, 1500)
	assert_true(p.execute(removed.inverse[0]).ok)
	assert_eq(path.items[2], "bench")


func test_scenery_place_remove_and_undo() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.execute(WorldArea.scenery_place("tree_oak", 5, 5, 3))
	assert_true(r.ok, r.error)
	var id: int = r.data["id"]
	assert_eq(p.world.scenery_item(id)["rot"], 3)
	assert_eq(p.world.element_blocker(Vector2i(5, 5), 10, 11)["kind"], World.EL_SCENERY)
	assert_eq(p.check(WorldArea.scenery_place("tree_oak", 5, 5, 0)).error, "blocked")
	assert_eq(p.world.scenery_near(Vector2i(7, 7)), 4)
	assert_eq(p.world.scenery_near(Vector2i(8, 7)), 0, "3 tiles away is outside the window")
	var items: Array[Dictionary] = p.world.scenery_in_chunk(Vector2i(0, 0))
	assert_eq(items.size(), 1)
	assert_eq(items[0]["pos"], Vector3(22, 10, 22))
	p.clock.tick += 3 * SimClock.TICKS_PER_DAY
	var removed: CommandResult = p.execute(WorldArea.scenery_remove(id))
	assert_eq(removed.refund, 1000)
	assert_eq(p.world.scenery_near(Vector2i(5, 5)), 0)
	var back: CommandResult = p.execute(removed.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(p.world.scenery_item(id)["def"], "tree_oak", "the same id comes back")
	var undo_place: CommandResult = p.execute(WorldArea.scenery_place("fountain_large", 10, 10, 0))
	assert_true(undo_place.ok, undo_place.error)
	for t: Vector2i in [Vector2i(10, 10), Vector2i(11, 11)]:
		assert_false(p.world.element_blocker(t, 10, 11).is_empty(), "2x2 fills four tiles")
	assert_eq(p.world.scenery_near(Vector2i(10, 10)), 12 * 4)
	assert_true(p.execute(undo_place.inverse[0]).ok)
	assert_eq(p.world.scenery_near(Vector2i(10, 10)), 0)


func test_scenery_rules_for_water_land_and_scenario_items() -> void:
	var p: Park = F.park()
	var w: World = p.world
	w.water[3 * w.width + 3] = 12
	assert_eq(p.check(WorldArea.scenery_place("tree_oak", 3, 3, 0)).error, "water")
	assert_true(p.check(WorldArea.scenery_place("lily_pads", 3, 3, 0)).ok)
	assert_eq(p.check(WorldArea.scenery_place("lily_pads", 4, 4, 0)).error, "water")
	assert_eq(p.check(WorldArea.scenery_place("bench", 4, 4, 0)).error, "unknown_id")
	var tree: int = w.add_scenery("tree_oak", Vector2i(6, 6), 1, 0, 10, 18, 4, 4000, 0, true)
	assert_eq(p.check(WorldArea.scenery_remove(tree)).refund, 0, "scenario trees go for free and refund nothing")
	w.owned[6 * w.width + 6] = 0
	assert_eq(p.check(WorldArea.scenery_remove(tree)).error, "not_owned")


func test_scenario_availability() -> void:
	var p: Park = F.park()
	var s: ScenarioDef = ScenarioDef.new()
	s.available = PackedStringArray(["tree_oak"])
	p.scenario.def = s
	assert_true(p.check(WorldArea.scenery_place("tree_oak", 3, 3, 0)).ok)
	assert_eq(p.check(WorldArea.scenery_place("fountain_large", 3, 3, 0)).error, "not_available")


func test_wrong_types_give_clean_errors() -> void:
	var p: Park = F.park()
	var bad: Array[Dictionary] = [
		{"type": "path_place", "tiles": "everywhere", "kind": 0, "style": "paved"},
		{"type": "path_place", "tiles": [[1, "b", 3, -1]], "kind": 0, "style": "paved"},
		{"type": "path_place", "tiles": [[1.5, 2, 10, -1]], "kind": 0, "style": "paved"},
		{"type": "path_place", "tiles": [[1, 2, 10, -1]], "kind": 2, "style": "paved"},
		{"type": "path_place", "tiles": [[1, 2, 10, -1]], "kind": 0, "style": "gold"},
		{"type": "path_place", "tiles": [[1, 2, 10]], "kind": 0.0, "style": "paved"},
		{"type": "path_remove", "nodes": [{"a": 1}]},
		{"type": "path_remove", "nodes": "all"},
		{"type": "path_restore", "pieces": [{"id": "x"}], "charge": 0},
		{"type": "path_restore", "pieces": [], "charge": -5},
		{"type": "item_place", "node": [], "edge": 0, "def": "bench"},
		{"type": "item_restore", "node": 1, "edge": 0, "def": 5, "paid": 1, "day": 0, "charge": 0},
		{"type": "scenery_place", "def": null, "x": 1, "y": 1, "rot": 0},
		{"type": "scenery_place", "def": "tree_oak", "x": 1e300, "y": 1, "rot": 0},
		{"type": "scenery_remove", "id": NAN},
		{"type": "scenery_restore", "id": 5, "def": "tree_oak", "x": 1, "y": 1, "rot": 0, "paid": 99999999, "day": 0, "charge": 0},
	]
	for command: Dictionary in bad:
		var r: CommandResult = p.execute(command)
		assert_false(r.ok, "refused: %s" % str(command))
		assert_ne(r.error, "", "has a code: %s" % str(command))
	assert_eq(p.world.paths.ids.size(), 0)
	assert_eq(p.world.scenery_ids.size(), 0)
	# Numbers from JSON come in as floats and still work.
	var r2: CommandResult = p.execute({"type": "path_place", "tiles": [[1.0, 2.0, 10.0, -1.0]], "kind": 0.0, "style": "paved"})
	assert_true(r2.ok, r2.error)


func test_a_restore_cannot_pay_back_more_than_was_paid() -> void:
	var p: Park = F.park()
	var forged: Dictionary = {"type": "path_restore", "charge": 1200, "pieces": [{"id": 50, "x": 2, "y": 2, "z": 10, "slope": -1, "kind": 0, "style": "paved", "paid": 999999999, "day": 0}]}
	assert_true(p.execute(forged).ok)
	assert_eq(p.world.paths.node(50).paid, 1200, "paid is capped at the list cost")
	var too_much: Dictionary = {"type": "path_restore", "charge": 5000, "pieces": [{"id": 51, "x": 3, "y": 3, "z": 10, "slope": -1, "kind": 0, "style": "paved", "paid": 1200, "day": 0}]}
	assert_eq(p.check(too_much).error, "bad_value")


func test_the_gate_path_can_never_be_removed_or_built_over() -> void:
	var p: Park = F.park()
	var gate: int = F.add_gate(p)
	for command: Dictionary in [
		WorldArea.path_remove([gate]),
		{"type": "path_remove", "nodes": [gate], "undo": true},
	]:
		assert_eq(p.check(command).error, "gate")
		assert_eq(p.execute(command).error, "gate")
	assert_true(p.world.paths.has(gate))
	var queue_over: CommandResult = p.check(WorldArea.path_place([[10, 18, 10, -1]], PathNode.KIND_QUEUE, "paved"))
	assert_eq(queue_over.error, "gate", "a queue piece over the gate path")
	assert_eq(p.check(WorldArea.path_place([[9, 18, 10, -1]], PathNode.KIND_PATH, "paved")).error, "gate", "the gate itself")
	var restore: Dictionary = {"type": "path_restore", "charge": 0, "pieces": [{"id": 900, "x": 11, "y": 18, "z": 10, "slope": -1, "kind": 0, "style": "paved", "paid": 0, "day": 0}]}
	assert_eq(p.execute(restore).error, "gate")
	var tree: Dictionary = {"type": "scenery_restore", "id": 900, "def": "tree_oak", "x": 9, "y": 18, "rot": 0, "paid": 0, "day": 0, "charge": 0}
	assert_eq(p.execute(tree).error, "gate")
	assert_eq(p.check(WorldArea.scenery_place("tree_oak", 11, 18, 0)).error, "gate")
	# The park path next to it can still go.
	assert_true(p.execute(WorldArea.path_remove([F.node_at(p, Vector2i(10, 17)).id])).ok)


func test_the_undo_flag_never_pays_full_for_scenario_pieces() -> void:
	var p: Park = F.park()
	var tree: int = p.world.add_scenery("tree_oak", Vector2i(6, 6), 1, 0, 10, 18, 4, 4000, 0, true)
	assert_eq(p.check({"type": "scenery_remove", "id": tree, "undo": true}).refund, 0)
	var n: PathNode = p.world.add_path(Vector2i(3, 3), 10, -1, PathNode.KIND_PATH, "paved")
	n.by_scenario = true
	n.paid = 1200
	assert_eq(p.check({"type": "path_remove", "nodes": [n.id], "undo": true}).refund, 300)
