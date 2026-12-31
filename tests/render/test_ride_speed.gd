# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A park full of big rides stays fast: one model for every size, merges on
## worker threads, rough shadow casters, far copies (tests/render/ride_bench.gd
## measures it).

const RideViewScript = preload("res://src/render/ride_view.gd")
const ModelCacheScript = preload("res://src/render/model_cache.gd")
const SceneryViewScript = preload("res://src/render/scenery_view.gd")

var park: Park
var view: ParkView


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


func _park() -> void:
	park = Park.new(DefLoader.new().load_all(), 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	park.finance.cash = 100000000


func _show() -> void:
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)


## Draws frames until every merge is in. The worker reads no mesh, so it
## finishes without a window.
func _wait_for_merges() -> void:
	var t0: int = Time.get_ticks_msec()
	while view.rides.call("merges_pending") > 0 and Time.get_ticks_msec() - t0 < 20000:
		OS.delay_msec(5)
		view.update_view(0.0, [], 1.0 / 60.0)
	assert_eq(view.rides.call("merges_pending"), 0, "merges done")


func test_one_model_serves_every_size() -> void:
	var cache: RefCounted = ModelCacheScript.new(ModelStyle.new())
	var params: Dictionary = {"look": "test_speed"}
	var a: ModelResult = cache.call("get_model", "carousel", params, Vector3(3.4, 3.0, 3.4))
	var b: ModelResult = cache.call("get_model", "carousel", params, Vector3(11.4, 6.0, 11.4))
	assert_true(a == b, "the ghost's model is the placed ride's model")
	var box_a: ModelResult = cache.call("get_model", "no_such_model_here", {}, Vector3(1, 1, 1))
	var box_b: ModelResult = cache.call("get_model", "no_such_model_here", {}, Vector3(4, 4, 4))
	assert_false(box_a == box_b, "a missing model's box still fits each size")
	assert_true(bool(cache.call("is_missing", "no_such_model_here")), "and is reported missing")


func test_merging_from_lists_matches_and_far_is_lighter() -> void:
	var m: ModelResult = ModelRegistry.build("carousel", {}, ModelStyle.new())
	var near: Array = RideViewScript._merge(m, false)
	var again: Array = RideViewScript._merge_from(m, RideViewScript.merge_input(m), false)
	assert_eq(_tris(near), _tris(again), "the same triangles either way")
	var far: Array = RideViewScript._merge(m, true)
	assert_true(_tris(far) < _tris(near), "far out lighter: %d < %d" % [_tris(far), _tris(near)])
	assert_eq(near.size(), 4, "near merges carry shadow casters and their folds")
	var shadows: Array = near[2]
	var base_shadow: ArrayMesh = shadows[0]
	assert_not_null(base_shadow, "the base has a rough shadow caster")
	assert_true(_mesh_tris(base_shadow) < _mesh_tris(near[0] as ArrayMesh), "and it is lighter")


func test_a_ride_casts_its_shadow_from_the_rough_copy() -> void:
	_park()
	assert_true(park.execute(RideArea.ride_place("carousel", 10, 10, 0)).ok, "placed")
	_show()
	# Until its merge is done a ride is drawn from its raw parts, which cast
	# their own shadows. On a busy machine that takes more than one frame.
	_wait_for_merges()
	var node: Node3D = view.rides.get_node("Ride_%d" % park.rides.ids[0]) as Node3D
	var proxies: int = 0
	var full_casting: int = 0
	for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
		var g: MeshInstance3D = mi as MeshInstance3D
		if g.name == "Shadow" and g.visible:
			proxies += 1
			assert_eq(g.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "a caster only")
			assert_eq((g.get_parent() as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "its mesh casts none")
		elif g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and g.visible:
			full_casting += 1
	assert_true(proxies > 0, "rough casters drawn")
	view.rides.set_level(2)
	for mi: Node in node.find_children("Shadow", "MeshInstance3D", true, false):
		assert_false((mi as MeshInstance3D).is_visible_in_tree(), "none far out")
	var base: MeshInstance3D = node.get_child(0) as MeshInstance3D
	assert_true(base.visible, "far out a ride keeps its own base mesh")
	assert_eq(base.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "which casts its shadow")


func test_a_new_ride_shows_at_once_and_merges_on_a_worker() -> void:
	_park()
	_show()
	assert_true(park.execute(RideArea.ride_place("spinning_cups", 10, 10, 0)).ok, "placed")
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var node: Node3D = view.rides.get_node_or_null("Ride_%d" % park.rides.ids[0]) as Node3D
	assert_not_null(node, "drawn in the frame it was placed")
	var drawn: int = 0
	for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh != null and (mi as MeshInstance3D).is_visible_in_tree():
			drawn += 1
	assert_true(drawn > 0, "with meshes")
	_wait_for_merges()


func test_far_cell_hint() -> void:
	assert_near(SceneryViewScript.far_cell({}), SceneryViewScript.TINY_CELL, 0.0001, "default")
	assert_near(SceneryViewScript.far_cell({"far_cell": 0.3}), 0.3, 0.0001, "the item's own")
	assert_near(SceneryViewScript.far_cell({"far_cell": 50}), 2.0, 0.0001, "held in range")
	assert_near(SceneryViewScript.far_cell({"far_cell": "x"}), SceneryViewScript.TINY_CELL, 0.0001, "a wrong type is ignored")
	var m: ModelResult = ModelResult.new()
	RideViewScript._far_cell_of(m, {"far_cell": 0.05})
	assert_near(float(m.get_meta("far_cell")), 0.1, 0.0001, "rides too, held in range")


func _tris(merged: Array) -> int:
	var n: int = _mesh_tris(merged[0] as ArrayMesh)
	for pm: Variant in merged[1] as Array:
		if pm != null:
			n += _mesh_tris(pm as ArrayMesh)
	return n


func _mesh_tris(mesh: ArrayMesh) -> int:
	if mesh == null or mesh.get_surface_count() == 0:
		return 0
	return mesh.surface_get_array_len(0) / 3


## Waits for a condition while keeping the rendering server going (a worker
## that makes meshes needs it), at most 20 seconds.
func _pump_until(done: Callable) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(done.call()) and Time.get_ticks_msec() - t0 < 20000:
		RenderingServer.force_sync()
		OS.delay_usec(500)
	return bool(done.call())


func test_a_model_asked_for_builds_on_a_worker() -> void:
	var cache: RefCounted = ModelCacheScript.new(ModelStyle.new())
	var params: Dictionary = {"look": "test_request"}
	assert_null(cache.call("request", "carousel", params, Vector3(3.4, 3.0, 3.4)), "not built yet: no wait")
	assert_true(cache.call("is_building", "carousel", params))
	var got: Array = [null]
	assert_true(_pump_until(func() -> bool:
		got[0] = cache.call("request", "carousel", params, Vector3(3.4, 3.0, 3.4))
		return got[0] != null), "it comes")
	var m: ModelResult = got[0]
	assert_false(cache.call("is_building", "carousel", params))
	assert_eq(cache.call("get_model", "carousel", params, Vector3(9, 3, 9)), m, "the same model after")
	assert_false(MeshKit.kept_lists(m.mesh).is_empty(), "built on a worker, its lists are kept")
	# A model still building when someone needs it at once is waited for.
	var params2: Dictionary = {"look": "test_request_2"}
	assert_null(cache.call("request", "carousel", params2, Vector3(3.4, 3.0, 3.4)))
	var now: ModelResult = cache.call("get_model", "carousel", params2, Vector3(3.4, 3.0, 3.4))
	assert_not_null(now)
	assert_eq(cache.call("request", "carousel", params2, Vector3(3.4, 3.0, 3.4)), now, "one build, not two")
	# An id no builder knows ends as the box, not null forever.
	assert_null(cache.call("request", "zz_no_model", {}, Vector3(2, 2, 2)))
	assert_true(_pump_until(func() -> bool: return cache.call("request", "zz_no_model", {}, Vector3(2, 2, 2)) != null))
	assert_true(cache.call("is_missing", "zz_no_model"))


func test_kept_lists_only_on_threads_that_ask() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3.ZERO, Vector3.ONE, Color.WHITE)
	assert_true(MeshKit.kept_lists(kit.build(false)).is_empty(), "off by default")
	MeshKit.keep_lists(true)
	var mesh: ArrayMesh = kit.build(false)
	MeshKit.keep_lists(false)
	var lists: Array = MeshKit.kept_lists(mesh)
	assert_eq((lists[0] as PackedVector3Array).size(), kit.verts.size())
	assert_eq(RideViewScript._tri_lists(mesh), lists, "merges read the kept lists")
	MeshKit.drop_lists(mesh)
	assert_true(MeshKit.kept_lists(mesh).is_empty())
	assert_true(MeshKit.kept_lists(kit.build(false)).is_empty(), "off again")


func test_picking_a_ride_shows_a_stand_in_then_the_model() -> void:
	_park()
	_show()
	var ghosts: Node3D = view.ghosts
	var def: RideDef = park.defs.ride("carousel")
	var params: Dictionary = def.model_params.duplicate()
	params["look"] = "test_pick"
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(40, 0, 40))
	view.show_ghost_model(def.model, params, xf, true)
	assert_false(ghosts.call("model_ready", def.model, params), "the model builds on a worker")
	var standin: Node3D = ghosts.get("_standin")
	assert_not_null(standin, "a stand-in shows at once")
	if standin == null:
		return
	assert_true(standin.visible)
	assert_not_null(standin.get_node_or_null("Tiles"), "with its tile outline")
	var size: Vector3 = RideViewScript.ride_size(def)
	var box: AABB = (standin.get_node("Model").get_child(0) as MeshInstance3D).mesh.get_aabb()
	assert_near(box.size.x, size.x, 0.01, "the ride's size")
	# Moving the finger moves it, nothing new is built.
	var xf2: Transform3D = Transform3D(Basis.IDENTITY, Vector3(48, 0, 40))
	view.show_ghost_model(def.model, params, xf2, true)
	assert_eq(ghosts.get("_standin"), standin)
	assert_eq((standin.get_node("Model") as Node3D).transform, xf2)
	assert_true(_pump_until(func() -> bool:
		ghosts.call("_process", 0.0)
		return ghosts.call("model_ready", def.model, params)), "the model comes")
	assert_false(standin.visible, "the stand-in goes")
	var key: String = "m|%s|%s|%s|%d" % [def.model, JSON.stringify(params, "", true), true, 0]
	var layer: Node3D = (ghosts.get("_cache") as Dictionary).get(key)
	assert_not_null(layer, "the model's layer")
	if layer != null:
		assert_true(layer.visible)
		assert_eq((layer.get_node("Model") as Node3D).transform.origin, xf2.origin, "where the finger is")
	# Small things build at once, with no stand-in.
	view.clear_ghost()
	view.show_ghost_model("tree_oak", {"piece": "tree", "size": "F"}, xf, true)
	assert_null(ghosts.get("_standin"))


## The ghost's mesh job gets the model's lists on the main thread when it
## starts, so lists let go meanwhile (a far merge starting) change nothing.
func test_the_ghost_mesh_job_reads_no_mesh() -> void:
	_park()
	_show()
	var ghosts: Node3D = view.ghosts
	var params: Dictionary = {"look": "test_flat_input"}
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(40, 0, 40))
	var jobs: Dictionary = ghosts.get("_flat_jobs")
	assert_true(_pump_until(func() -> bool:
		view.show_ghost_model("carousel", params, xf, true)
		return not jobs.is_empty() or ghosts.call("model_ready", "carousel", params)), "the mesh job starts")
	if jobs.is_empty():
		fail("the job ended before it could be checked")
		return
	var job: RefCounted = jobs.values()[0]
	var input: Array = job.get("input")
	var count: int = 0
	for lists: Variant in input:
		if not (lists as Array).is_empty():
			count += ((lists as Array)[0] as PackedVector3Array).size()
	assert_true(count > 0, "the lists were read when it started")
	RideViewScript.drop_lists(job.get("model") as ModelResult)
	assert_true(_pump_until(func() -> bool:
		ghosts.call("_process", 0.0)
		return ghosts.call("model_ready", "carousel", params)), "the ghost mesh comes")
	var mesh: ArrayMesh = (ghosts.get("_ghost_meshes") as Dictionary).get("mm|carousel|%s" % JSON.stringify(params, "", true))
	assert_not_null(mesh)
	if mesh != null:
		assert_eq((mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), count, "made from the lists it was given")


## No model build runs on after the park view goes (ModelCache.finish_all()).
func test_closing_the_park_waits_for_model_builds() -> void:
	_park()
	_show()
	var params: Dictionary = {"look": "test_finish_all"}
	var def: RideDef = park.defs.ride("carousel")
	view.show_ghost_model(def.model, params, Transform3D(Basis.IDENTITY, Vector3(40, 0, 40)), true)
	assert_true(view.rides.models.is_building(def.model, params), "building on a worker")
	view.queue_free()
	view.free()
	view = null
	assert_true(ModelCacheScript._building.is_empty(), "every build waited for")
	var cache: RefCounted = ModelCacheScript.new(ModelStyle.new())
	assert_true(cache.call("has_model", cache.call("key_of", def.model, params, Vector3.ZERO)), "and kept")
