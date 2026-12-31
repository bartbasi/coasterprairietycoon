# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Undoing a path demolish puts back exactly the links the pieces had, not
## the links they would get if laid again (review H1, Bart's park: two queue
## pieces came back joined to their neighbors but not to each other).

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")


func _links(n: PathNode) -> String:
	return "%d %d %d %d" % [n.links[0], n.links[1], n.links[2], n.links[3]]


func test_undo_of_a_demolish_puts_back_the_same_links() -> void:
	var p: Park = F.park()
	var w: World = p.world
	# Two pieces side by side that were never joined, and a joined pair.
	var a: PathNode = w.add_path(Vector2i(4, 4), w.tile_low(Vector2i(4, 4)), -1, PathNode.KIND_PATH, "paved")
	# b is a queue piece: two plain paths that touch are always joined, but
	# a queue beside a path need not be (Bart's park had such a pair).
	var b: PathNode = w.add_path(Vector2i(5, 4), w.tile_low(Vector2i(5, 4)), -1, PathNode.KIND_QUEUE, "paved")
	var c: PathNode = w.add_path(Vector2i(4, 5), w.tile_low(Vector2i(4, 5)), -1, PathNode.KIND_QUEUE, "paved")
	w.relink_path(a.id, 2, c.id)
	var before: Array = [_links(a), _links(b), _links(c)]
	assert_eq(a.links[1], 0, "a and b are not joined")
	assert_eq(a.links[2], c.id, "a and c are")
	var r: CommandResult = p.execute(WorldArea.path_remove([a.id, c.id]))
	assert_true(r.ok, r.error)
	var back: CommandResult = p.execute(r.inverse[0])
	assert_true(back.ok, back.error)
	var a2: PathNode = w.paths.node(a.id)
	var c2: PathNode = w.paths.node(c.id)
	assert_not_null(a2, "the same id comes back")
	assert_eq([_links(a2), _links(w.paths.node(b.id)), _links(c2)], before, "the same links as before")


## An undo written before the links were kept still works: the pieces link
## as if laid again.
func test_an_older_undo_without_links_still_restores() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 4)), PathNode.KIND_PATH, "paved"))
	var mid: PathNode = F.node_at(p, Vector2i(3, 2))
	var removed: CommandResult = p.execute(WorldArea.path_remove([mid.id]))
	var old: Dictionary = removed.inverse[0].duplicate(true)
	for piece: Dictionary in old["pieces"]:
		piece.erase("links")
	var back: CommandResult = p.execute(old)
	assert_true(back.ok, back.error)
	var again: PathNode = F.node_at(p, Vector2i(3, 2))
	assert_ne(again.links[1], 0, "linked to its neighbor again")
	assert_ne(again.links[3], 0)
	assert_true(r.ok)


## Review L4: a plain path laid beside the spot since joins the piece when it
## comes back, as plain paths always join; a queue laid there does not.
func test_a_restored_piece_joins_a_new_plain_path_beside_it() -> void:
	for kind: int in [PathNode.KIND_PATH, PathNode.KIND_QUEUE]:
		var p: Park = F.park()
		var w: World = p.world
		p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 4)), PathNode.KIND_PATH, "paved"))
		var end: PathNode = F.node_at(p, Vector2i(4, 2))
		var removed: CommandResult = p.execute(WorldArea.path_remove([end.id]))
		var beside: PathNode = w.add_path(Vector2i(4, 3), w.tile_low(Vector2i(4, 3)), -1, kind, "paved")
		assert_true(p.execute(removed.inverse[0]).ok)
		var back: PathNode = F.node_at(p, Vector2i(4, 2))
		assert_ne(back.links[3], 0, "joined to its old neighbour")
		if kind == PathNode.KIND_PATH:
			assert_eq(back.links[2], beside.id, "joined to the new plain path")
			assert_eq(beside.links[0], back.id)
		else:
			assert_eq(back.links[2], 0, "a queue's links are chosen, not made")
