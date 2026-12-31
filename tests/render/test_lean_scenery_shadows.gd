# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Flower beds, rose beds and the fair's clipped trees cast through their
## builders' own shadow copies (SceneryView.LEAN_SHADOW): lighter than the
## merged copy, about as big, and the items on screen stay as they were.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const SceneryView = preload("res://src/render/scenery_view.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
const LEAN: Array[String] = ["flower_bed", "rose_bed", "fair_tree_ball", "fair_tree_cone"]

var park: Park
var view: ParkView


func before_each() -> void:
	park = Fx.park(32, 4)
	var x: int = 6
	for id: String in LEAN + ["tree_oak"]:
		assert_true(park.execute(WorldArea.scenery_place(id, x, 8, 0)).ok, "placed " + id)
		x += 3


func after_each() -> void:
	SceneryView.lean_shadows = true
	if view != null:
		view.queue_free()
		view.free()


func _open() -> void:
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.update_view(0.0, [], 0.016)
	view.scenery.finish_pending()


func _group(model_id: String) -> Variant:
	for key: String in view.scenery._groups:
		var g: Variant = view.scenery._groups[key]
		if g.model_id == model_id:
			return g
	return null


func test_the_lean_copies_are_lighter_and_as_big() -> void:
	SceneryView._shadows_made.clear()
	_open()
	for id: String in LEAN:
		var g: Variant = _group(id)
		assert_not_null(g, "a group for " + id)
		if g == null:
			continue
		var fine: int = MeshFar.triangles(g.fine)
		var merged: int = MeshFar.triangles(MeshFar.cluster(g.near, SceneryView.NEAR_SHADOW_CELL))
		assert_true(fine > 0 and fine * 10 < merged * 8, "%s casts through a lighter copy (%d against %d)" % [id, fine, merged])
		var a: AABB = (g.fine as ArrayMesh).get_aabb()
		var b: AABB = (g.near as ArrayMesh).get_aabb()
		assert_true(a.position.distance_to(b.position) < 0.3 and a.end.distance_to(b.end) < 0.3, "%s's copy is as big as the item (%s against %s)" % [id, a, b])
		assert_true(MeshFar.triangles(g.rough) <= MeshFar.triangles(SceneryView.copy_of(g.near, "rough", g.params)), "%s's middle zoom copy is no heavier" % id)
	# A model not on the list keeps the merged copy.
	var oak: Variant = _group("tree_oak")
	assert_eq(MeshFar.triangles(oak.fine), MeshFar.triangles(MeshFar.cluster(oak.near, SceneryView.NEAR_SHADOW_CELL)), "an oak casts as before")


func test_the_items_on_screen_are_unchanged() -> void:
	SceneryView._shadows_made.clear()
	_open()
	var lean: Dictionary[String, int] = {}
	for id: String in LEAN:
		lean[id] = MeshFar.triangles(_group(id).near)
	view.queue_free()
	view.free()
	view = null
	SceneryView.lean_shadows = false
	SceneryView._shadows_made.clear()
	_open()
	for id: String in LEAN:
		var g: Variant = _group(id)
		assert_eq(MeshFar.triangles(g.near), lean[id], id + " looks the same")
		assert_eq(MeshFar.triangles(g.fine), MeshFar.triangles(MeshFar.cluster(g.near, SceneryView.NEAR_SHADOW_CELL)), id + " casts from the merged copy when off")
	SceneryView._shadows_made.clear()


func test_each_zoom_casts_through_the_copy() -> void:
	SceneryView._shadows_made.clear()
	_open()
	view.scenery._level = 0
	view.scenery._apply_level()
	for id: String in LEAN:
		var g: Variant = _group(id)
		assert_true(g.shadow.multimesh.mesh == g.fine, id + "'s shadow uses the copy")
		assert_eq(g.mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, id + " itself casts nothing")
	SceneryView._shadows_made.clear()


func test_the_middle_zoom_casts_through_the_lighter_copy() -> void:
	SceneryView._shadows_made.clear()
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	# The copies are made while the middle zoom shows (the start zoom).
	view.scenery._level = 1
	view.scenery._apply_level()
	view.scenery.finish_pending()
	for id: String in ["fair_tree_ball", "fair_tree_cone"]:
		var g: Variant = _group(id)
		assert_true(g.shadow.multimesh.mesh == g.fine, id + "'s shadow at the middle zoom uses the copy")
	SceneryView._shadows_made.clear()
