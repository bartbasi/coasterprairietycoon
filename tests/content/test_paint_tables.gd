# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The paint tables of rides, stalls and scenery (src/models/*/paint.gd): every
## slot a definition names marks vertices of the built model, and a definition
## names no slot the model does not have.

const RidePaint: GDScript = preload("res://src/models/rides/paint.gd")
const StallPaint: GDScript = preload("res://src/models/stalls/paint.gd")
const SceneryPaint: GDScript = preload("res://src/models/scenery/paint.gd")


func _def(kind: String, id: String) -> Dictionary:
	var path: String = "res://data/%s/%s.json" % [kind, id]
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(path + ": bad json")
		return {}
	return json.data


## Painted vertices per slot, 4 slots, over the base mesh and every part.
func _counts(res: ModelResult) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	var meshes: Array[ArrayMesh] = [res.mesh]
	for part: Dictionary in res.parts:
		var m: Variant = part.get("mesh")
		if m is ArrayMesh:
			meshes.append(m as ArrayMesh)
	for mesh: ArrayMesh in meshes:
		if mesh == null:
			continue
		for s: int in mesh.get_surface_count():
			var colors: PackedColorArray = mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
			for col: Color in colors:
				var slot: int = MeshKit.slot_of(col.a)
				if slot >= 0 and slot < 4:
					out[slot] += 1
	return out


func _check(kind: String, id: String, skip_slot: int) -> void:
	var d: Dictionary = _def(kind, id)
	if d.is_empty():
		return
	var names: Array = d.get("paint_slots", [])
	var params: Dictionary = d.get("model_params", {}) if d.get("model_params", {}) is Dictionary else {}
	var res: ModelResult = ModelRegistry.build(str(d.get("model", id)), params, ModelStyle.new())
	assert_not_null(res, id + ": model builds")
	if res == null:
		return
	var counts: PackedInt32Array = _counts(res)
	for slot: int in 4:
		if slot == skip_slot:
			continue
		if slot < names.size():
			assert_true(counts[slot] > 0, "%s: slot %d (%s) marks no vertex" % [id, slot, str(names[slot])])
		else:
			assert_eq(counts[slot], 0, "%s: slot %d marks vertices but has no name" % [id, slot])


func test_ride_paint_table() -> void:
	for id: String in RidePaint.TABLE.keys():
		_check("rides", id, -1)


func test_stall_paint_table() -> void:
	for id: String in StallPaint.TABLE.keys():
		_check("stalls", id, -1)


func test_scenery_paint_tables() -> void:
	for id: String in SceneryPaint.TABLE.keys():
		# The board of a text sign is drawn by the renderer, not by the model.
		_check("scenery", id, 0 if id == "text_sign" else -1)
	for id2: String in SceneryPaint.MAIN:
		_check("scenery", id2, -1)
