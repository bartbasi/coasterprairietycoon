# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Builds every ride, stall, shop, facility and scenery model in every look it
## has (its own model_params, plus the low model of a stall and a few maze
## seeds), so a script error in any builder fails here. A second test reads
## the builders' source and checks that every color name asked of the ride and
## scenery palettes exists in them.

const GENTLE: GDScript = preload("res://src/models/rides/gentle_util.gd")
const KIT: GDScript = preload("res://src/models/scenery/scenery_kit.gd")


func _defs(folder: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open("res://data/" + folder)
	if dir == null:
		return out
	var names: PackedStringArray = dir.get_files()
	names.sort()
	for f: String in names:
		if not f.ends_with(".json"):
			continue
		var json: JSON = JSON.new()
		if json.parse(FileAccess.get_file_as_string("res://data/%s/%s" % [folder, f])) == OK and typeof(json.data) == TYPE_DICTIONARY:
			out.append(json.data)
	return out


func _build(id: String, params: Dictionary, what: String) -> void:
	var r: ModelResult = ModelRegistry.build(id, params, ModelStyle.new())
	assert_not_null(r, "%s %s: no model" % [what, id])
	if r != null:
		assert_not_null(r.mesh, "%s %s: no mesh" % [what, id])
		assert_true(r.triangles > 0, "%s %s: no triangles" % [what, id])


func test_every_model_builds_in_every_look() -> void:
	for folder: String in ["rides", "coasters", "stalls", "scenery"]:
		for d: Dictionary in _defs(folder):
			var id: String = str(d.get("model", d.get("id", "")))
			var params: Dictionary = d.get("model_params", {})
			if folder == "coasters" or str(d.get("kind", "")) == "tracked":
				continue
			_build(id, params, folder)
			if folder == "stalls":
				var low: Dictionary = params.duplicate()
				low["low"] = true
				_build(id, low, "stalls (low)")
			if folder == "rides" and id == "hedge_maze":
				# The maze layout comes from a seed: a few seeds, two sizes.
				for seed_value: int in [1, 7, 99]:
					_build(id, {"seed": seed_value, "size": 5}, "rides (maze seed)")
				_build(id, {"seed": 3, "size": 4}, "rides (maze size 4)")


func _source_files(folder: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".gd"):
			out.append(folder + "/" + f)
	return out


func _scan(files: PackedStringArray, pattern: String, palette: Dictionary, label: String) -> void:
	var rx: RegEx = RegEx.new()
	rx.compile(pattern)
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		for m: RegExMatch in rx.search_all(text):
			var name: String = m.get_string(1)
			if name.begins_with("#") or palette.has(name):
				continue
			fail("%s: unknown %s color name '%s'" % [path, label, name])


func test_color_names_exist() -> void:
	var rides: PackedStringArray = _source_files("res://src/models/rides")
	_scan(rides, "GentleUtil\\.(?:c|gl|mt|gs|gw)\\(\"([^\"]+)\"", GENTLE.HEX, "ride palette")
	var scenery: PackedStringArray = _source_files("res://src/models/scenery")
	scenery.append_array(rides)
	_scan(scenery, "\\b(?:K|SceneryKit)\\.(?:col|mt|gl|gs|gw|me)\\(\"([^\"]+)\"", KIT.HEX, "scenery palette")
	# The night dress names its bulb colors in a table.
	var dress: GDScript = load("res://src/models/rides/dress.gd")
	for id: Variant in dress.TABLE.keys():
		for n: Variant in (dress.TABLE[id] as Array)[1]:
			assert_true(KIT.HEX.has(str(n)), "dress %s: unknown color name '%s'" % [str(id), str(n)])
