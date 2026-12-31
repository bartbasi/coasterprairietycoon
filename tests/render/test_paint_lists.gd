# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Painted models built with their triangle lists kept (on a worker, or with
## MeshKit.keep_lists() on) are marked from those lists, and the lists they
## keep are their own painted ones, never the colors from before the paint.
## A flat ride's placement ghost, which is drawn from those lists, has the
## player's colors.

const RidePaint = preload("res://src/models/rides/paint.gd")
const StallPaint = preload("res://src/models/stalls/paint.gd")
const ModelCache = preload("res://src/render/model_cache.gd")
## Scenery painted by rows, by the main color (apply_main()), and a wall.
const SCENERY: Array[String] = ["bench", "litter_bin", "lamp", "fence_picket", "wall_brick", "west_roof_tin"]

var style: ModelStyle
var view: ParkView


func before_each() -> void:
	style = ModelStyle.new()


func after_each() -> void:
	MeshKit.keep_lists(false)
	if view != null:
		view.queue_free()
		view.free()
		view = null


func _ids() -> Array[String]:
	var ids: Array[String] = []
	for k: Variant in RidePaint.TABLE.keys():
		ids.append(str(k))
	for k: Variant in StallPaint.TABLE.keys():
		ids.append(str(k))
	ids.append_array(SCENERY)
	ids.sort()
	return ids


## Vertices per paint slot in a color list.
static func _slots(cols: PackedColorArray) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	for c: Color in cols:
		var s: int = MeshKit.slot_of(c.a)
		if s >= 0 and s < 4:
			out[s] += 1
	return out


## The base mesh's colors as the server has them.
static func _server_cols(mesh: ArrayMesh) -> PackedColorArray:
	var arr: Array = mesh.surface_get_arrays(0)
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: Variant = arr[Mesh.ARRAY_INDEX]
	if not (idx is PackedInt32Array) or (idx as PackedInt32Array).is_empty():
		return c
	var out: PackedColorArray = PackedColorArray()
	for i: int in (idx as PackedInt32Array):
		out.append(c[i])
	return out


func test_kept_lists_are_the_painted_ones() -> void:
	var checked: int = 0
	for id: String in _ids():
		MeshKit.keep_lists(true)
		var res: ModelResult = ModelRegistry.build(id, {}, style)
		MeshKit.keep_lists(false)
		if res == null or res.mesh == null or res.mesh.get_surface_count() != 1:
			continue
		var kept: Array = MeshKit.kept_lists(res.mesh)
		assert_eq(kept.size(), 3, "%s keeps its lists" % id)
		if kept.size() != 3:
			continue
		var own: PackedInt32Array = _slots(kept[2] as PackedColorArray)
		var server: PackedInt32Array = _slots(_server_cols(res.mesh))
		assert_eq(own, server, "%s: the kept lists have the paint the mesh has" % id)
		assert_true(own[0] > 0, "%s: slot 0 is marked" % id)
		for part: Dictionary in res.parts:
			var pm: ArrayMesh = part.get("mesh") as ArrayMesh
			var pk: Array = MeshKit.kept_lists(pm)
			if pm != null and pm.get_surface_count() == 1 and pk.size() == 3:
				assert_eq(_slots(pk[2] as PackedColorArray), _slots(_server_cols(pm)), "%s: a part's kept lists have its paint" % id)
		checked += 1
	assert_true(checked > 40, "many painted models checked (%d)" % checked)


func test_painting_from_the_lists_marks_what_reading_back_marks() -> void:
	for id: String in _ids():
		MeshKit.keep_lists(true)
		var from_lists: ModelResult = ModelRegistry.build(id, {}, style)
		MeshKit.keep_lists(false)
		var read_back: ModelResult = ModelRegistry.build(id, {}, style)
		if from_lists == null or read_back == null or from_lists.mesh == null or read_back.mesh == null:
			continue
		if from_lists.mesh.get_surface_count() != 1 or read_back.mesh.get_surface_count() != 1:
			continue
		assert_eq(_slots(_server_cols(from_lists.mesh)), _slots(_server_cols(read_back.mesh)), "%s marks the same vertices either way" % id)


func test_a_flat_ride_placement_ghost_has_the_chosen_colors() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	ModelCache.clear_shared()
	var paint: PackedInt32Array = PackedInt32Array([5, -1, -1, -1])
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(40, 0, 40))
	var mesh: ArrayMesh = null
	var node: MeshInstance3D = null
	# The model and its see through mesh build on workers, as in play.
	for i: int in 2000:
		view.show_ghost_model("carousel", {}, xf, true, paint)
		node = _ghost_model_mesh()
		if node != null:
			mesh = node.mesh as ArrayMesh
			break
		RenderingServer.force_sync()
		OS.delay_msec(2)
	assert_not_null(mesh, "the ghost shows the carousel")
	if mesh == null:
		return
	var slots: PackedInt32Array = _slots(_server_cols(mesh))
	assert_true(slots[0] > 100, "the ghost's mesh has the first color's slot marked (%d)" % slots[0])
	assert_true(float(node.get_instance_shader_parameter("paint_code")) > 0.0, "and the chosen colors are set on it")


## The visible model ghost's mesh, not the stand-in.
func _ghost_model_mesh() -> MeshInstance3D:
	for layer: Node in view.ghosts.get_children():
		if not (layer is Node3D) or not (layer as Node3D).visible or not str(view.ghosts._cache.find_key(layer)).begins_with("m|"):
			continue
		var model: Node = layer.get_node_or_null("Model")
		if model != null and model.get_child_count() > 0 and model.get_child(0) is MeshInstance3D:
			return model.get_child(0) as MeshInstance3D
	return null
