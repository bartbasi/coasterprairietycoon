# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The extras of rides (F4) and the second counter of stalls (F8): the table in
## src/models/rides/extras.gd says what each definition lists, every listed
## extra is in the built model, and each stays small.

const RideExtras: GDScript = preload("res://src/models/rides/extras.gd")
const StallExtras: GDScript = preload("res://src/models/stalls/extras.gd")
const MAX_EXTRA_TRIS: int = 1600
const LETTERS: Dictionary = {"lights": "l", "effects": "e", "seats": "s", "splash": "p"}


func _defs(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open("res://data/" + kind)
	var files: PackedStringArray = dir.get_files()
	files.sort()
	for f: String in files:
		if not f.ends_with(".json"):
			continue
		var json: JSON = JSON.new()
		if json.parse(FileAccess.get_file_as_string("res://data/%s/%s" % [kind, f])) == OK and typeof(json.data) == TYPE_DICTIONARY:
			out.append(json.data)
	return out


func _tris(e: Dictionary) -> int:
	var n: int = 0
	var meshes: Array = []
	if e.get("mesh") is ArrayMesh:
		meshes.append(e["mesh"])
	for part: Variant in e.get("parts", []):
		meshes.append((part as Dictionary).get("mesh"))
	for m: Variant in meshes:
		var mesh: ArrayMesh = m as ArrayMesh
		for s: int in mesh.get_surface_count():
			n += mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size() / 3
	return n


func test_ride_extras_follow_the_definitions() -> void:
	var style: ModelStyle = ModelStyle.new()
	for d: Dictionary in _defs("rides"):
		var id: String = str(d.get("id", ""))
		var model_id: String = str(d.get("model", id))
		var listed: Array = d.get("extras", []) if d.get("extras", []) is Array else []
		var letters: String = ""
		for x: Variant in listed:
			letters += str(LETTERS.get(str(x), "?"))
		if letters.is_empty():
			assert_false(RideExtras.TABLE.has(model_id), id + ": in the table but lists no extras")
			continue
		assert_eq(str(RideExtras.TABLE.get(model_id, "")), letters, id + ": table letters match the definition")
		var params: Dictionary = d.get("model_params", {}) if d.get("model_params", {}) is Dictionary else {}
		var res: ModelResult = ModelRegistry.build(model_id, params, style)
		if res == null:
			continue
		if letters.contains("l"):
			assert_true(res.extras.has("bulbs"), id + ": bulbs")
		if letters.contains("e"):
			assert_true(res.extras.has("show_" + RideExtras.show_kind(model_id)), id + ": show")
		if letters.contains("s") and not res.seats.is_empty():
			assert_true(res.extras.has("padded"), id + ": padded")
		if letters.contains("p"):
			assert_true(res.extras.has("jets"), id + ": jets")
		for name: String in res.extras:
			assert_true(_tris(res.extras[name]) <= MAX_EXTRA_TRIS, "%s: extra %s too big (%d)" % [id, name, _tris(res.extras[name])])


func test_stall_second_counter() -> void:
	var style: ModelStyle = ModelStyle.new()
	for d: Dictionary in _defs("stalls"):
		var id: String = str(d.get("id", ""))
		var res: ModelResult = ModelRegistry.build(str(d.get("model", id)), {}, style)
		if res == null:
			continue
		var takes: bool = StallExtras.IDS.has(id)
		assert_eq(res.extras.has("hatch2"), takes, id + ": hatch2 only on food stalls and shops")
		if takes:
			assert_true(res.extras["hatch2"].get("server_xf") is Transform3D, id + ": server_xf")
			assert_true(_tris(res.extras["hatch2"]) <= MAX_EXTRA_TRIS, id + ": hatch2 small")
