# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A path edit is drawn in the same frame without joining the whole render
## chunk again: the pieces that changed or went leave the joined meshes and
## the changed or new ones are drawn by a small patch (PathView._patch()).
## After every kind of edit each piece of the park is drawn exactly once, as
## it is now, and a quiet chunk is joined again whole.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const ITEMS: PackedStringArray = ["lamp", "bench", "litter_bin"]

var park: Park
var view: ParkView


func before_each() -> void:
	park = Fx.park(64, 4)
	var k: int = 0
	for y: int in [10, 12, 14, 40]:
		var list: Array = []
		for x: int in range(6, 44):
			list.append(WorldArea.ground_tile(park.world, Vector2i(x, y)))
		assert_true(park.execute(WorldArea.path_place(list, PathNode.KIND_PATH, "paved")).ok, "a path row")
		for x: int in range(6, 44, 2):
			var n: PathNode = park.world.paths.nodes_at(Vector2i(x, y))[0]
			park.execute(WorldArea.item_place(n.id, 0, ITEMS[k % ITEMS.size()]))
			k += 1
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.update_view(0.0, [], 0.016)


func after_each() -> void:
	view.queue_free()
	view.free()


## Every piece of the park drawn exactly once, as it is now, and nothing else.
func _assert_drawn(what: String) -> void:
	var want: Dictionary[Vector2i, Dictionary] = {}
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		@warning_ignore("integer_division")
		var rc: Vector2i = Vector2i(n.tile.x / 32, n.tile.y / 32)
		if not want.has(rc):
			want[rc] = {}
		want[rc][id] = 1
	var drawn: Dictionary[Vector2i, Dictionary] = view.paths.drawn_pieces()
	for rc: Vector2i in want:
		assert_true(drawn.has(rc), "%s: chunk %s is drawn" % [what, rc])
		if drawn.has(rc):
			assert_true(drawn[rc] == want[rc], "%s: chunk %s draws each piece once (%d drawn, %d pieces)" % [what, rc, drawn[rc].size(), want[rc].size()])
	for rc: Vector2i in drawn:
		if not want.has(rc):
			assert_true(drawn[rc].is_empty(), "%s: chunk %s draws nothing" % [what, rc])
	assert_true(view.paths.drawn_current(), "%s: every piece drawn as it is now" % what)


func _frame() -> void:
	view.update_view(0.0, park.events.drain(), 0.016)


func _node(x: int, y: int) -> PathNode:
	return park.world.paths.nodes_at(Vector2i(x, y))[0]


func test_every_edit_shows_in_the_same_frame() -> void:
	_assert_drawn("opened")
	var n: PathNode = _node(9, 12)
	assert_true(park.execute(WorldArea.item_place(n.id, 2, "lamp")).ok, "a lamp")
	_frame()
	_assert_drawn("a lamp placed")
	assert_true(view.paths.lamp_points.size() > 0, "lamps light")
	assert_true(park.execute(WorldArea.item_remove(n.id, 2)).ok, "the lamp removed")
	_frame()
	_assert_drawn("the lamp removed")
	assert_true(park.world.break_item(_node(6, 10).id, 0), "an item breaks")
	_frame()
	_assert_drawn("an item broke")
	assert_true(park.world.repair_item(_node(6, 10).id, 0, false), "it is repaired")
	_frame()
	_assert_drawn("it was repaired")
	assert_true(park.execute(WorldArea.path_place([WorldArea.ground_tile(park.world, Vector2i(20, 11))], PathNode.KIND_PATH, "paved")).ok, "a path tile")
	_frame()
	_assert_drawn("a path tile joining two rows")
	assert_true(park.execute(WorldArea.path_place([WorldArea.ground_tile(park.world, Vector2i(25, 13))], PathNode.KIND_QUEUE, "paved")).ok, "a queue tile")
	_frame()
	_assert_drawn("a queue tile")
	var stroke: Array = []
	for x: int in range(10, 18):
		stroke.append(WorldArea.ground_tile(park.world, Vector2i(x, 16)))
	assert_true(park.execute(WorldArea.path_place(stroke, PathNode.KIND_PATH, "paved")).ok, "a stroke")
	_frame()
	_assert_drawn("eight tiles in one stroke")
	for x: int in range(7, 23, 2):
		park.execute(WorldArea.item_place(_node(x, 14).id, 2, "lamp"))
	_frame()
	_assert_drawn("eight lamps in one frame")
	var ids: Array = []
	for x: int in range(10, 18):
		ids.append(_node(x, 16).id)
	assert_true(park.execute(WorldArea.path_remove(ids)).ok, "the stroke removed")
	_frame()
	_assert_drawn("the stroke removed")
	# Edits across a chunk border (x 32).
	assert_true(park.execute(WorldArea.item_place(_node(31, 40).id, 2, "bench")).ok, "a bench by the border")
	assert_true(park.execute(WorldArea.item_place(_node(32, 40).id, 2, "bench")).ok, "a bench past it")
	_frame()
	_assert_drawn("benches on both sides of a chunk border")


func test_a_quiet_chunk_is_joined_again() -> void:
	var n: PathNode = _node(9, 12)
	assert_true(park.execute(WorldArea.item_place(n.id, 2, "lamp")).ok, "a lamp")
	_frame()
	var patched: bool = false
	for m: Variant in view.paths._merged.values():
		patched = patched or m.patch != null
	assert_true(patched, "the lamp is drawn by a patch first")
	for f: int in view.paths.MERGE_QUIET + 60:
		_frame()
		if view.paths._merge_job != null:
			view.paths._merge_job_wait()
	for m: Variant in view.paths._merged.values():
		assert_null(m.patch, "no patch left")
		assert_true(m.hidden.is_empty(), "nothing hidden left")
	_assert_drawn("joined again")


func test_a_big_change_joins_the_chunk_whole() -> void:
	var list: Array = []
	for y: int in range(20, 30):
		for x: int in range(6, 16):
			list.append(WorldArea.ground_tile(park.world, Vector2i(x, y)))
	assert_true(park.execute(WorldArea.path_place(list, PathNode.KIND_PATH, "paved")).ok, "a big square")
	_frame()
	for m: Variant in view.paths._merged.values():
		assert_null(m.patch, "a big change is joined at once")
	_assert_drawn("a big square")


func test_an_edit_while_a_join_runs_waits_for_the_next() -> void:
	var n: PathNode = _node(9, 12)
	assert_true(park.execute(WorldArea.item_place(n.id, 2, "lamp")).ok, "a lamp")
	_frame()
	for f: int in view.paths.MERGE_QUIET + 2:
		_frame()
		if view.paths._merge_job != null:
			break
	assert_not_null(view.paths._merge_job, "a join started")
	view.paths._merge_job_wait()
	# An edit lands before the join is taken up: the join must be dropped.
	assert_true(park.execute(WorldArea.item_place(n.id, 0, "bench")).ok or park.execute(WorldArea.item_remove(n.id, 2)).ok, "another edit")
	_frame()
	_assert_drawn("an edit while the join ran")
	_frame()
	_assert_drawn("the stale join dropped")


## Review R5-M1: a join that started before the chunk was drawn whole must
## not come back, even when the new record's version has counted up to the
## same number.
func test_a_join_started_before_a_whole_redraw_is_dropped() -> void:
	assert_true(park.execute(WorldArea.item_place(_node(9, 12).id, 2, "lamp")).ok, "a lamp")
	_frame()
	for f: int in view.paths.MERGE_QUIET + 2:
		_frame()
		if view.paths._merge_job != null:
			break
	assert_not_null(view.paths._merge_job, "a join started")
	# More than PATCH_MOST pieces in that chunk: it is drawn whole.
	var square: Array = []
	for y: int in range(17, 26):
		for x: int in range(8, 18):
			square.append(WorldArea.ground_tile(park.world, Vector2i(x, y)))
	assert_true(square.size() > view.paths.PATCH_MOST, "a big change")
	assert_true(park.execute(WorldArea.path_place(square, PathNode.KIND_PATH, "paved")).ok, "a big square")
	view.paths.rebuild_world_chunks(park.world.take_dirty_chunks(World.LAYER_PATHS))
	assert_null(view.paths._merged[Vector2i(0, 0)].patch, "drawn whole")
	# One small edit patches the new record.
	assert_true(park.execute(WorldArea.item_place(_node(11, 12).id, 2, "bench")).ok, "a bench")
	view.paths.rebuild_world_chunks(park.world.take_dirty_chunks(World.LAYER_PATHS))
	# The old join ends and is taken up.
	view.paths._merge_job_wait()
	view.paths._merge_step()
	_assert_drawn("a join that started before a whole redraw")


## Review R5-L1: a ride opens, and before the signs are checked an edit
## elsewhere in the signpost's render chunk rescans them. The signpost still
## gets the new arrow.
func test_a_signpost_gets_its_arrow_after_an_edit_elsewhere() -> void:
	var post: PathNode = _node(8, 40)
	var placed: bool = false
	for e: int in 4:
		if post.items[e].is_empty() and park.execute(WorldArea.item_place(post.id, e, "signpost")).ok:
			placed = true
			break
	assert_true(placed, "a signpost")
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 12, 46, 0))
	assert_true(made.ok, made.error)
	var ride: Ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	ride.entrance = Vector2i(9, 41)
	_frame()
	assert_true(view.paths._signs.get(post.tile, ["x"]).is_empty(), "no open ride yet")
	ride.state = Ride.State.OPEN
	# A bench in another world chunk of the same render chunk, then the check.
	var bench_at: PathNode = _node(21, 40)
	var benched: bool = false
	for e: int in 4:
		if bench_at.items[e].is_empty() and park.execute(WorldArea.item_place(bench_at.id, e, "bench")).ok:
			benched = true
			break
	assert_true(benched, "a bench")
	view.paths.rebuild_world_chunks(park.world.take_dirty_chunks(World.LAYER_PATHS))
	view.paths._check_signs()
	assert_eq((view.paths._signs.get(post.tile, []) as Array).size(), 1, "the signpost points to the ride")
	var held: Array = view.paths._piece_cache.get(post.id, [])
	assert_true(not held.is_empty() and held[0] == view.paths._piece_key(post), "the signpost is drawn with its arrow")
	_assert_drawn("a signpost after an edit elsewhere")


## Each edit draws a patch layer of its own pieces. An edit to a piece an
## older layer draws takes it out of that layer. Past PATCH_LAYERS the
## layers fold into one. Every piece is drawn once, as it is, after each.
func test_edits_one_after_another_each_draw_their_own_layer() -> void:
	var rc: Vector2i = Vector2i(0, 0)
	var most: int = 0
	var placed: Array[PathNode] = []
	for x: int in range(7, 31):
		var n: PathNode = _node(x, 14)
		if not n.items[2].is_empty():
			continue
		assert_true(park.execute(WorldArea.item_place(n.id, 2, "bench")).ok, "a bench")
		placed.append(n)
		_frame()
		var m: Variant = view.paths._merged[rc]
		most = maxi(most, (m.layers as Array).size())
		assert_true((m.layers as Array).size() <= view.paths.PATCH_LAYERS, "at most PATCH_LAYERS layers")
		_assert_drawn("bench %d" % placed.size())
	assert_true(placed.size() > view.paths.PATCH_LAYERS, "enough edits to fold")
	assert_eq(most, view.paths.PATCH_LAYERS, "one layer per edit until the fold")
	# The first bench again, now in a layer: it leaves that layer.
	assert_true(park.execute(WorldArea.item_remove(placed[0].id, 2)).ok, "a bench removed")
	_frame()
	_assert_drawn("a patched bench removed")
	view.paths.merge_now()
	_assert_drawn("joined")
	assert_eq((view.paths._merged[rc].layers as Array).size(), 0, "no layers after the join")
