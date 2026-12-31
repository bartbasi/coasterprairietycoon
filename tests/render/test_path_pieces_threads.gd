# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Path pieces made on worker threads (PathView._make_pieces()) are the same
## as the pieces made one by one on the main thread: keys, every kit's
## corners, normals and colors, and the lamp points. The workers only read:
## the item models are made first (_warm_items()) and the main thread waits.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const ITEMS: PackedStringArray = ["lamp", "bench", "litter_bin"]

var park: Park
var view: ParkView


func before_each() -> void:
	park = Fx.park(64, 4)
	var k: int = 0
	for y: int in [10, 12]:
		var list: Array = []
		for x: int in range(6, 30):
			list.append(WorldArea.ground_tile(park.world, Vector2i(x, y)))
		assert_true(park.execute(WorldArea.path_place(list, PathNode.KIND_PATH if y == 10 else PathNode.KIND_QUEUE, "paved")).ok, "a row")
	for x: int in range(6, 30):
		var n: PathNode = park.world.paths.nodes_at(Vector2i(x, 10))[0]
		for e: int in [0, 2]:
			if park.execute(WorldArea.item_place(n.id, e, ITEMS[k % ITEMS.size()])).ok and k % 4 == 3:
				park.world.break_item(n.id, e)
			k += 1
	var raised: Array = []
	for x: int in range(8, 20):
		raised.append([x, 16, 9, -1])
	assert_true(park.execute(WorldArea.path_place(raised, PathNode.KIND_PATH, "paved")).ok, "a raised row")
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.update_view(0.0, park.events.drain(), 0.016)


func after_each() -> void:
	OpenProfile.on = false
	OpenProfile.clear()
	view.queue_free()
	view.free()


func _same_kit(a: MeshKit, b: MeshKit) -> bool:
	return a.verts == b.verts and a.norms == b.norms and a.cols == b.cols


func test_pieces_made_on_workers_match_the_main_thread() -> void:
	var nodes: Array[PathNode] = []
	for id: int in park.world.paths.ids:
		nodes.append(park.world.paths.node(id))
	assert_true(nodes.size() >= view.paths.PIECES_ON_WORKERS * 4, "enough pieces to share out")
	for n: PathNode in nodes:
		view.paths._warm_items(n)
	# Profiling on: its table is written by the main thread only.
	OpenProfile.on = true
	for attempt: int in 3:
		var made: Array = view.paths._make_pieces(nodes)
		assert_eq(made.size(), nodes.size(), "one piece per node")
		for i: int in nodes.size():
			var one: Array = view.paths._piece_held(nodes[i])
			var other: Array = made[i]
			assert_true(one[0] == other[0], "piece %d: the same key" % nodes[i].id)
			var a: Array = one[1]
			var b: Array = other[1]
			assert_eq(a.size(), b.size(), "piece %d: the same parts" % nodes[i].id)
			for j: int in a.size():
				if a[j] is MeshKit:
					assert_true(_same_kit(a[j] as MeshKit, b[j] as MeshKit), "piece %d part %d: the same kit" % [nodes[i].id, j])
				else:
					assert_true(a[j] == b[j], "piece %d part %d: the same value" % [nodes[i].id, j])
