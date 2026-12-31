# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## PathGraph.island_touches_queue_only: a path that meets the park's paths
## only through a queue, for the hint on a cut off exit (QA second hour,
## finding 3).

var g: PathGraph


func before_each() -> void:
	g = PathGraph.new()


func _piece(x: int, y: int, kind: int, z: int = 0) -> int:
	return g.add(Vector2i(x, y), z, -1, kind, "paved").id


func _stroke(tiles: Array, kind: int, z: int = 0) -> PackedInt32Array:
	var order: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in tiles:
		order.append(_piece(t.x, t.y, kind, z))
	g.link_new(order)
	return order


## The gate's paths run east into the last piece of a line that comes down
## from the north. Returns [gate path piece, last queue piece].
func _gate_and_line() -> PackedInt32Array:
	var gate: PackedInt32Array = _stroke([Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5)], PathNode.KIND_PATH)
	var line: PackedInt32Array = _stroke([Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5)], PathNode.KIND_QUEUE)
	return PackedInt32Array([gate[0], line[2]])


func test_an_exit_path_drawn_beside_the_line_is_found() -> void:
	var setup: PackedInt32Array = _gate_and_line()
	var last_queue: PathNode = g.node(setup[1])
	assert_eq(last_queue.link_count(), 2, "the line ends on the gate path")
	# The exit path runs down beside the line, like the carousel's.
	var exit: PackedInt32Array = _stroke([Vector2i(4, 3), Vector2i(4, 4), Vector2i(4, 5)], PathNode.KIND_PATH)
	assert_eq(g.node(exit[2]).links[3], 0, "a full queue piece takes no third link")
	assert_false(g.same_area(exit[2], setup[0]), "the exit path is an island")
	for id: int in exit:
		assert_true(g.island_touches_queue_only(id), "every piece of the island says so")


func test_a_corner_or_nothing_at_all_is_not_a_queue_touch() -> void:
	var setup: PackedInt32Array = _gate_and_line()
	var corner: int = _piece(4, 6, PathNode.KIND_PATH)
	g.link_new(PackedInt32Array([corner]))
	assert_false(g.island_touches_queue_only(corner), "only the corner of the last queue piece")
	var alone: int = _piece(9, 9, PathNode.KIND_PATH)
	g.link_new(PackedInt32Array([alone]))
	assert_false(g.island_touches_queue_only(alone))
	assert_false(g.same_area(alone, setup[0]))


func test_a_line_at_another_height_does_not_count() -> void:
	_gate_and_line()
	var deck: int = _piece(4, 5, PathNode.KIND_PATH, 4)
	g.link_new(PackedInt32Array([deck]))
	assert_false(g.island_touches_queue_only(deck), "a deck above the queue never meets it")


func test_a_queue_piece_or_a_missing_one_says_no() -> void:
	var setup: PackedInt32Array = _gate_and_line()
	assert_false(g.island_touches_queue_only(setup[1]), "a queue piece has no island")
	assert_false(g.island_touches_queue_only(0))
	assert_false(g.island_touches_queue_only(99999))
	var gone: int = _piece(4, 5, PathNode.KIND_PATH)
	g.link_new(PackedInt32Array([gone]))
	assert_true(g.island_touches_queue_only(gone))
	g.remove(gone)
	assert_false(g.island_touches_queue_only(gone), "a removed piece")


func test_the_question_changes_nothing() -> void:
	var setup: PackedInt32Array = _gate_and_line()
	var exit: PackedInt32Array = _stroke([Vector2i(4, 4), Vector2i(4, 5)], PathNode.KIND_PATH)
	var version: int = g.version
	var links_before: Array = []
	for id: int in g.ids:
		links_before.append(g.node(id).links.duplicate())
	assert_true(g.island_touches_queue_only(exit[0]))
	assert_true(g.island_touches_queue_only(setup[0]), "the gate's paths meet their line too")
	assert_eq(g.version, version)
	var links_after: Array = []
	for id: int in g.ids:
		links_after.append(g.node(id).links.duplicate())
	assert_eq(links_after, links_before)
