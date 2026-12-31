# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The path view keeps each path piece's meshes and remakes only pieces whose
## key changed. After every kind of change the kept pieces must join into
## exactly what a fresh build of the chunk makes, so the picture never goes
## stale. A tree no longer rebuilds the path chunks; a ride door does.

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLoader = DefLoader.new()
	park = Park.new(lib.load_all(), 3)
	park.scenario.start(park, park.defs.scenarios.get("clover_meadow_slice"))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.update_view(0.0, [], 0.016)


func after_each() -> void:
	view.queue_free()
	view.free()


## Every chunk: each piece's kept key is its key now, and the kept pieces
## join into the same vertices, normals, colors and lamps as a fresh build.
func _assert_kept_matches_fresh(what: String) -> void:
	var pv: Node = view.paths
	var by_chunk: Dictionary[Vector2i, Array] = {}
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		@warning_ignore("integer_division")
		var rc: Vector2i = Vector2i(n.tile.x / 32, n.tile.y / 32)
		if not by_chunk.has(rc):
			by_chunk[rc] = []
		by_chunk[rc].append(n)
	assert_true(not by_chunk.is_empty(), "%s: the park has paths" % what)
	for rc: Vector2i in by_chunk:
		var pieces: Array = []
		for n: PathNode in by_chunk[rc]:
			var held: Array = pv._piece_cache.get(n.id, [])
			assert_false(held.is_empty(), "%s: piece %d is kept" % [what, n.id])
			if held.is_empty():
				return
			assert_true(held[0] == pv._piece_key(n), "%s: piece %d key is current" % [what, n.id])
			pieces.append(held)
		var kept: Array = pv._join_pieces(pieces)
		var fresh: Array = pv._chunk_kits(by_chunk[rc])
		for k: int in [0, 1, 2, 3, 4, 6, 7]:
			var a: MeshKit = kept[k]
			var b: MeshKit = fresh[k]
			assert_true(a.verts == b.verts and a.norms == b.norms and a.cols == b.cols, "%s: chunk %s kit %d matches a fresh build" % [what, rc, k])
		assert_true(kept[5] == fresh[5], "%s: chunk %s lamps match" % [what, rc])


func _place(tiles: Array[Vector2i], kind: int) -> void:
	var list: Array = []
	for t: Vector2i in tiles:
		list.append(WorldArea.ground_tile(park.world, t))
	assert_true(park.execute(WorldArea.path_place(list, kind, "paved")).ok, "placed")
	view.update_view(0.0, [], 0.016)


func test_kept_pieces_match_a_fresh_build_after_changes() -> void:
	_assert_kept_matches_fresh("opened")
	_place([Vector2i(20, 22), Vector2i(21, 22), Vector2i(22, 22), Vector2i(23, 22)], PathNode.KIND_PATH)
	_assert_kept_matches_fresh("a path row")
	_place([Vector2i(20, 23), Vector2i(21, 23), Vector2i(22, 23)], PathNode.KIND_QUEUE)
	_assert_kept_matches_fresh("a queue beside it")
	_place([Vector2i(24, 22)], PathNode.KIND_PATH)
	_assert_kept_matches_fresh("one more piece")
	var n: PathNode = park.world.paths.nodes_at(Vector2i(21, 22))[0]
	assert_true(park.execute(WorldArea.item_place(n.id, 0, "lamp")).ok or park.execute(WorldArea.item_place(n.id, 2, "lamp")).ok, "a lamp")
	view.update_view(0.0, [], 0.016)
	_assert_kept_matches_fresh("a lamp")
	# The ground under a piece rises: supports and banks change.
	park.world.set_corner(23, 22, park.world.corner(23, 22) - 2)
	view.update_view(0.0, [], 0.016)
	_assert_kept_matches_fresh("the ground moved")
	assert_true(park.execute(WorldArea.path_remove([n.id])).ok, "a piece removed")
	view.update_view(0.0, [], 0.016)
	_assert_kept_matches_fresh("a piece removed")
	assert_false(view.paths._piece_cache.has(n.id), "a removed piece is forgotten")


func test_a_ride_door_redraws_the_queue_and_a_tree_does_not() -> void:
	_place([Vector2i(18, 16), Vector2i(19, 16)], PathNode.KIND_QUEUE)
	# The chunk node itself: a rebuilt chunk's old node waits for the end of
	# the frame to go, and tests run inside one frame.
	var chunk: Node = view.paths._chunks[Vector2i(0, 0)]
	# A tree beside the queue: the path chunk stays as it is.
	assert_true(park.execute(WorldArea.scenery_place("tree_maple", 22, 14, 0)).ok, "a tree")
	view.update_view(0.0, [], 0.016)
	assert_true(view.paths._chunks[Vector2i(0, 0)] == chunk and not chunk.is_queued_for_deletion(), "a tree keeps the path chunk")
	# A ride whose entrance faces the queue: the queue side opens.
	assert_true(park.execute(RideArea.ride_place("carousel", 18, 18, 0)).ok, "a ride")
	var ride: Ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	ride.entrance = Vector2i(18, 17)
	ride.entrance_dir = 0
	park.world.mark_dirty(World.LAYER_SCENERY, ride.entrance)
	view.update_view(0.0, [], 0.016)
	var q: PathNode = park.world.paths.nodes_at(Vector2i(18, 16))[0]
	var opened: bool = false
	for d: int in 4:
		opened = opened or view.paths.queue_side_look(q, d) == "door"
	assert_true(opened, "the queue faces the door")
	# The queue piece is drawn again: by a patch, or the chunk joined again.
	var m: Variant = view.paths._merged.get(Vector2i(0, 0))
	assert_true(chunk.is_queued_for_deletion() or (m != null and m.patch_held.has(q.id)), "a door redraws the queue")
	_assert_kept_matches_fresh("a door")
