# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A model ghost that follows the finger (GhostView.show_model) builds its
## mesh once and only moves: the model stands where it is asked, and its
## tile marks follow it.

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


func _model_node() -> Node3D:
	for layer: Node in view.ghosts.get_children():
		var n: Node3D = layer.get_node_or_null("Model") as Node3D
		if n != null and (layer as Node3D).visible:
			return n
	return null


func test_a_moving_model_ghost_builds_once_and_follows() -> void:
	var ghosts: Node3D = view.ghosts
	var before: int = int(ghosts.get("model_builds"))
	var params: Dictionary = {"piece": "tree", "size": "F"}
	for i: int in 10:
		var at: Vector3 = Vector3((4.0 + float(i)) * World.TILE + 2.0, 0.0, 6.0 * World.TILE + 2.0)
		var xf: Transform3D = Transform3D(Basis.IDENTITY, at)
		view.show_ghost_model("tree_oak", params, xf, i % 3 != 2)
		var node: Node3D = _model_node()
		assert_not_null(node, "a model shows at step %d" % i)
		if node != null:
			assert_eq((node.get_parent() as Node3D).transform * node.transform.origin, at, "it stands where asked at step %d" % i)
			var tiles: Node3D = node.get_parent().get_node_or_null("Tiles") as Node3D
			assert_not_null(tiles, "tile marks at step %d" % i)
			if tiles != null and tiles.get_child_count() > 0:
				var mesh: Mesh = (tiles.get_child(0) as MeshInstance3D).mesh
				var c: Vector3 = mesh.get_aabb().get_center()
				assert_near(c.x, at.x, World.TILE, "the marks follow at step %d" % i)
		view.clear_ghost()
	assert_eq(int(ghosts.get("model_builds")) - before, 1, "one mesh for ten tiles, ok and refused")


## Trying many roof kinds one after another keeps only the last few ghost
## meshes and hidden sets, and the one shown now still shows.
func test_trying_many_kinds_keeps_only_the_last_few() -> void:
	var ghosts: Node3D = view.ghosts
	var kinds: Array[String] = []
	for id: String in park.defs.scenery:
		if id.contains("roof") and not id.contains("path") and kinds.size() < 12:
			kinds.append(id)
	assert_true(kinds.size() >= 8, "enough roof kinds to try")
	for n: int in kinds.size():
		var pieces: Array = []
		for y: int in 3:
			for x: int in 3:
				pieces.append({"def": kinds[n], "tile": Vector2i(4 + x, 4 + y), "y": 0.0, "posts": false})
		view.show_ghost_roofs(pieces, n % 2 == 0)
		var meshes: Dictionary = ghosts.get("_ghost_meshes")
		assert_true(meshes.size() <= 26, "meshes stay few after %d kinds (%d)" % [n + 1, meshes.size()])
	var sets: Dictionary = ghosts.get("_sets")
	var hidden: int = 0
	var shown: int = 0
	for key: String in sets:
		if (sets[key] as Node3D).visible:
			shown += 1
		else:
			hidden += 1
	assert_true(hidden <= 16, "hidden sets kept: %d" % hidden)
	assert_true(shown > 0, "the last kind still shows")
	assert_true((ghosts.get("_ghost_meshes") as Dictionary).size() <= 26, "meshes kept")
