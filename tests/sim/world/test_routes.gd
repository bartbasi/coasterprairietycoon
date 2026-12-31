# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Route fields (ARCHITECTURE 8.3, DESIGN 7.21): built by breadth first search
## from the destination, a fixed count per tick, queues closed to through
## traffic, and the old field in use until the new one is ready.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")


func _id(p: Park, x: int, y: int) -> int:
	return F.node_at(p, Vector2i(x, y)).id


func test_a_field_is_unknown_until_built_then_counts_tiles() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 8)), PathNode.KIND_PATH, "paved"))
	var g: PathGraph = p.world.paths
	var dest: int = _id(p, 8, 2)
	assert_eq(g.distance(_id(p, 2, 2), dest), PathGraph.UNKNOWN)
	g.request(dest)
	assert_eq(g.distance(_id(p, 2, 2), dest), PathGraph.UNKNOWN, "a request alone builds nothing")
	g.rebuild_some()
	assert_eq(g.distance(_id(p, 2, 2), dest), 6)
	assert_eq(g.distance(dest, dest), 0)
	assert_eq(g.next_step(_id(p, 2, 2), dest), _id(p, 3, 2))
	assert_eq(g.next_step(dest, dest), 0)


func test_a_slope_counts_as_one_tile() -> void:
	var p: Park = F.park()
	for y: int in [2, 3]:
		p.world.set_corner(4, y, 12)
		p.world.set_corner(5, y, 12)
	var tiles: Array = []
	for x: int in range(2, 6):
		tiles.append(WorldArea.ground_tile(p.world, Vector2i(x, 2)))
	assert_true(p.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved")).ok)
	var dest: int = _id(p, 5, 2)
	p.world.paths.request(dest)
	F.settle(p)
	assert_eq(p.world.paths.distance(_id(p, 2, 2), dest), 3)


func test_ties_go_to_the_lower_node_id() -> void:
	var p: Park = F.park()
	# A 2 by 2 plaza: from the top left, east and south are both 1 from the
	# bottom right.
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 3)), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.path_place(F.stroke(F.row(3, 2, 3)), PathNode.KIND_PATH, "paved"))
	var dest: int = _id(p, 3, 3)
	p.world.paths.request(dest)
	F.settle(p)
	var east: int = _id(p, 3, 2)
	var south: int = _id(p, 2, 3)
	assert_eq(p.world.paths.next_step(_id(p, 2, 2), dest), mini(east, south))


func test_queues_carry_no_through_traffic() -> void:
	var p: Park = F.park()
	# path (2,2) - queue (3,2) - queue (4,2) - path (5,2), and a detour along y 3.
	p.execute(WorldArea.path_place(F.stroke([Vector2i(2, 2)]), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.path_place(F.stroke([Vector2i(5, 2)]), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 3, 4)), PathNode.KIND_QUEUE, "paved"))
	p.execute(WorldArea.path_place(F.stroke(F.row(3, 2, 5)), PathNode.KIND_PATH, "paved"))
	var g: PathGraph = p.world.paths
	var q1: int = _id(p, 3, 2)
	var q2: int = _id(p, 4, 2)
	assert_eq(g.node(q1).links[3], _id(p, 2, 2), "the queue joins the path at its west end")
	assert_eq(g.node(q2).links[1], _id(p, 5, 2), "and at its east end")
	var exit: int = _id(p, 5, 2)
	g.request(exit)
	g.request(q1)
	F.settle(p)
	assert_eq(g.distance(_id(p, 2, 2), exit), 5, "the detour, not the 3 tiles through the queue")
	assert_eq(g.next_step(_id(p, 2, 2), exit), _id(p, 2, 3))
	assert_eq(g.distance(_id(p, 2, 2), q1), 1, "the queue itself is a destination")
	assert_eq(g.next_step(_id(p, 2, 2), q1), q1)
	assert_eq(g.distance(q1, exit), 2, "a guest on the queue may walk out along it")
	assert_eq(g.next_step(q1, exit), q2)
	assert_false(g.walk_options(_id(p, 2, 2)).has(q1), "wandering never steps onto a queue")


func test_old_field_stays_in_use_until_rebuilt() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 8)), PathNode.KIND_PATH, "paved"))
	var g: PathGraph = p.world.paths
	var start: int = _id(p, 2, 2)
	var dest: int = _id(p, 8, 2)
	g.request(dest)
	F.settle(p)
	var v: int = g.version
	p.execute(WorldArea.path_remove([_id(p, 5, 2)]))
	assert_true(g.version > v, "an edit raises the version")
	assert_true(g.is_pending(dest), "the field is queued for a rebuild")
	assert_eq(g.distance(start, dest), 6, "the old field answers until then")
	g.rebuild_some()
	assert_eq(g.distance(start, dest), PathGraph.UNREACHABLE)
	assert_eq(g.next_step(start, dest), 0)


func test_rebuilds_are_a_fixed_count_per_tick_in_order() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 9)), PathNode.KIND_PATH, "paved"))
	var g: PathGraph = p.world.paths
	var dests: Array[int] = []
	for x: int in range(2, 10):
		dests.append(_id(p, x, 2))
		g.request(_id(p, x, 2))
	g.rebuild_some()
	var built: int = 0
	for d: int in dests:
		if g.has_field(d):
			built += 1
	assert_eq(built, PathGraph.REBUILDS_PER_TICK)
	for i: int in PathGraph.REBUILDS_PER_TICK:
		assert_true(g.has_field(dests[i]), "first asked, first built")


func test_a_removed_destination_is_unreachable() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 4)), PathNode.KIND_PATH, "paved"))
	var g: PathGraph = p.world.paths
	var dest: int = _id(p, 4, 2)
	g.request(dest)
	F.settle(p)
	p.execute(WorldArea.path_remove([dest]))
	assert_eq(g.distance(_id(p, 2, 2), dest), PathGraph.UNREACHABLE)
	F.settle(p)
	assert_false(g.has_field(dest), "its field is dropped")
	g.request(dest)
	assert_false(g.is_pending(dest), "a missing node cannot be requested")


func test_reads_never_build_or_queue_a_field() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 4)), PathNode.KIND_PATH, "paved"))
	var g: PathGraph = p.world.paths
	var dest: int = _id(p, 4, 2)
	g.distance(_id(p, 2, 2), dest)
	g.next_step(_id(p, 2, 2), dest)
	assert_false(g.is_pending(dest))
	assert_false(g.has_field(dest))


func test_big_graph_build_time() -> void:
	# 64 by 64 plaza of 4,096 nodes: the worst shape for a search. Prints the
	# time per field so a slowdown shows; the budget is checked on the phone.
	var p: Park = Park.new(F.library(), 3)
	p.world.setup(64, 64, 10)
	var g: PathGraph = p.world.paths
	var order: PackedInt32Array = PackedInt32Array()
	for y: int in 64:
		for x: int in 64:
			order.append(p.world.add_path(Vector2i(x, y), 10, -1, PathNode.KIND_PATH, "paved").id)
	p.world.link_paths(order)
	for i: int in 8:
		g.request(order[i * 500])
	var t0: int = Time.get_ticks_usec()
	F.settle(p)
	var per_field: float = (Time.get_ticks_usec() - t0) / 8000.0
	print("    route field over 4,096 nodes: %.2f ms" % per_field)
	assert_eq(g.distance(order[4095], order[0]), 126)
	var t1: int = Time.get_ticks_usec()
	var steps: int = 0
	for i: int in 10000:
		steps += g.next_step(order[i % 4096], order[0])
	print("    next_step: %.2f us" % ((Time.get_ticks_usec() - t1) / 10000.0))
	assert_true(steps > 0)


func test_after_any_edit_no_step_points_at_a_removed_node() -> void:
	var p: Park = F.park()
	# A 6 by 4 plaza with fields to four corners, then edits while the fields
	# are stale, then after each rebuild.
	for y: int in range(2, 6):
		p.execute(WorldArea.path_place(F.stroke(F.row(y, 2, 7)), PathNode.KIND_PATH, "paved"))
	var g: PathGraph = p.world.paths
	var dests: Array[int] = [_id(p, 2, 2), _id(p, 7, 2), _id(p, 2, 5), _id(p, 7, 5)]
	for d: int in dests:
		g.request(d)
	F.settle(p)
	var edits: Array[Dictionary] = [
		WorldArea.path_remove([_id(p, 4, 3), _id(p, 5, 3)]),
		WorldArea.path_place(F.stroke([Vector2i(4, 3)]), PathNode.KIND_PATH, "gravel"),
		WorldArea.path_remove([_id(p, 3, 4), _id(p, 6, 4), _id(p, 7, 5)]),
		WorldArea.path_place(F.stroke(F.row(6, 2, 7)), PathNode.KIND_QUEUE, "paved"),
		WorldArea.path_remove([_id(p, 2, 2)]),
	]
	for edit: Dictionary in edits:
		assert_true(p.execute(edit).ok)
		for round: int in 3:
			for from: int in g.ids:
				for d: int in dests:
					var step: int = g.next_step(from, d)
					assert_true(step == 0 or g.has(step), "step from %d toward %d points at removed node %d" % [from, d, step])
					if step != 0:
						var n: PathNode = g.node(from)
						assert_true(n.links.has(step), "a step always follows a live link")
			g.rebuild_some()
			g.rebuild_some()
