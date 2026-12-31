# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A pool of train cars is one MultiMesh. Left to itself the engine culls it with
## a box that is a frame behind, so a train that just jumped is not drawn. A box
## over the whole park never culls wrongly.

const TrackView = preload("res://src/render/track_view.gd")
const ModelCache = preload("res://src/render/model_cache.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func test_car_pools_are_never_culled_by_a_stale_box() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 10, 0, Fx.hill(2), true, false, "super_hybrid")
	if r == null:
		fail("layout")
		return
	var style: ModelStyle = ModelStyle.new()
	var view: TrackView = TrackView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.setup(p, style, ModelCache.new(style))
	var none: Array[Transform3D] = []
	view.update_view(0.0, none, PackedInt32Array())
	var pools: int = 0
	for c: Node in view.get_children():
		if c is MultiMeshInstance3D and str(c.name).begins_with("Cars_"):
			pools += 1
			var box: AABB = ((c as MultiMeshInstance3D).multimesh as MultiMesh).custom_aabb
			assert_true(box.has_volume(), "%s has its own box" % c.name)
			var corner: Vector3 = Vector3(float(p.world.width) * World.TILE, 0.0, float(p.world.height) * World.TILE)
			assert_true(box.has_point(Vector3.ZERO) and box.has_point(corner), "%s covers the whole park" % c.name)
	assert_true(pools > 0, "the train has car pools")
	view.queue_free()
