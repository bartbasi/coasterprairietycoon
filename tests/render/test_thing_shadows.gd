# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Path furniture (lamps, benches, bins) and path supports cast their shadow
## through a lighter copy built with a ShadowKit (PathView.lean_things). The
## copy is much lighter and as big as the model, it casts while the things
## themselves do not, and it follows every edit at once.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const ModelCache = preload("res://src/render/model_cache.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
const PathView = preload("res://src/render/path_view.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	PathView.lean_things = true
	park = Fx.park(64, 4)
	var list: Array = []
	for x: int in range(10, 18):
		list.append(WorldArea.ground_tile(park.world, Vector2i(x, 12)))
	assert_true(park.execute(WorldArea.path_place(list, PathNode.KIND_PATH, "paved")).ok, "a path row")
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.camera().set_zoom(34.0)
	view.update_view(0.0, [], 0.016)


func after_each() -> void:
	PathView.lean_things = true
	view.queue_free()
	view.free()


func _node(x: int) -> PathNode:
	return park.world.paths.nodes_at(Vector2i(x, 12))[0]


func _item(x: int, def_id: String) -> void:
	assert_true(park.execute(WorldArea.item_place(_node(x).id, 0, def_id)).ok, "placed %s" % def_id)
	view.update_view(0.0, park.events.drain(), 0.016)


## The chunk node holding the path row.
func _chunk() -> Node:
	return view.paths._chunks.get(Vector2i(0, 0)) as Node


func _redraw() -> void:
	view.paths.redraw_all()


func _shade_tris() -> int:
	# A change is first drawn by a small patch: join it in.
	view.paths.merge_now()
	var c: Node = _chunk()
	var si: MeshInstance3D = c.get_node_or_null("ThingsShadow") as MeshInstance3D if c != null else null
	return MeshFar.triangles(si.mesh as ArrayMesh) if si != null and si.mesh != null else 0


func test_the_copy_of_a_lamp_bench_and_bin_is_light_and_as_big() -> void:
	var cache: ModelCache = ModelCache.new(ModelStyle.new())
	for id: String in ["lamp", "bench", "litter_bin"]:
		for broken: bool in [false, true]:
			var def: SceneryDef = park.defs.scenery_item(id)
			var p: Dictionary = def.model_params.duplicate()
			if broken:
				p["broken"] = true
			var full: ArrayMesh = cache.get_model(def.model, p, Vector3.ONE).mesh
			p["shadow"] = true
			var lean: ArrayMesh = cache.get_model(def.model, p, Vector3.ONE).mesh
			var what: String = "%s%s" % [id, " broken" if broken else ""]
			assert_true(MeshFar.triangles(lean) * 2 <= MeshFar.triangles(full), "%s: %d of %d triangles" % [what, MeshFar.triangles(lean), MeshFar.triangles(full)])
			var a: AABB = full.get_aabb()
			var b: AABB = lean.get_aabb()
			for axis: int in 3:
				assert_near(b.size[axis], a.size[axis], maxf(0.12, a.size[axis] * 0.12), "%s: as big along axis %d" % [what, axis])
				assert_near(b.position[axis], a.position[axis], 0.1, "%s: in the same place along axis %d" % [what, axis])


func test_the_copy_casts_and_the_things_do_not() -> void:
	_item(11, "lamp")
	_item(13, "bench")
	_item(15, "litter_bin")
	view.paths.merge_now()
	var c: Node = _chunk()
	var si: MeshInstance3D = c.get_node_or_null("ThingsShadow") as MeshInstance3D
	assert_not_null(si, "a shadow copy")
	if si == null:
		return
	assert_eq(si.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "it only casts")
	assert_true(si.visible, "it is shown near")
	for k: int in 3:
		var ti: MeshInstance3D = c.get_node("Things_%d" % k) as MeshInstance3D
		assert_eq(ti.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "things %d cast nothing" % k)
	var full: int = MeshFar.triangles((c.get_node("Things_0") as MeshInstance3D).mesh as ArrayMesh)
	assert_true(_shade_tris() * 2 <= full, "the copy is at most half: %d of %d" % [_shade_tris(), full])
	view.paths.set_level(1)
	assert_true(si.visible, "it is shown at middle zoom")
	view.paths.set_level(2)
	assert_false(si.visible, "far out nothing casts")


func test_without_copies_the_things_cast_as_before() -> void:
	PathView.lean_things = false
	_item(11, "lamp")
	view.paths.merge_now()
	var c: Node = _chunk()
	assert_null(c.get_node_or_null("ThingsShadow"), "no copy")
	assert_eq((c.get_node("Things_0") as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "the things cast")
	assert_eq((c.get_node("Things_1") as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "the middle things cast")


func test_the_copy_follows_placing_breaking_and_removing() -> void:
	_item(11, "lamp")
	var one: int = _shade_tris()
	assert_true(one > 0, "a lamp casts")
	_item(13, "lamp")
	assert_eq(_shade_tris(), one * 2, "a second lamp casts at once")
	var n: PathNode = _node(13)
	# A guest broke it (as the sim marks it), then the chunk is drawn again.
	n.item_broken[0] = 1
	_redraw()
	assert_ne(_shade_tris(), one * 2, "a broken lamp casts its broken shape")
	assert_true(park.execute(WorldArea.item_remove(_node(11).id, 0)).ok, "removed")
	view.update_view(0.0, park.events.drain(), 0.016)
	assert_true(park.execute(WorldArea.item_remove(n.id, 0)).ok, "removed the other")
	view.update_view(0.0, park.events.drain(), 0.016)
	assert_eq(_shade_tris(), 0, "nothing left to cast")


func test_lamps_light_the_same_with_copies() -> void:
	_item(11, "lamp")
	_item(15, "lamp")
	var lit: int = view.paths.lamp_points.size()
	assert_true(lit >= 2, "two lamps light")
	PathView.lean_things = false
	_redraw()
	assert_eq(view.paths.lamp_points.size(), lit, "the same lamps light without copies")
