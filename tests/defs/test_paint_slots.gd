# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The "paint_slots" key of rides, stalls, scenery and coaster types: 1 to 4
## names, checked by the loader. Tracked rides without it get the standard
## four; anything else without it can not be painted.

static var ROOT: String = SaveStore.settings_path().get_base_dir().path_join("test_paint_slots")


func after_each() -> void:
	_remove_tree(ROOT)


func test_slot_names_load() -> void:
	_write("rides/spinner.json", {"id": "spinner", "name": "Spinner", "paint_slots": ["Roof", "Horses", "Lights"]})
	_write("stalls/snack.json", {"id": "snack", "name": "Snack", "paint_slots": ["Awning"]})
	_write("scenery/vase.json", {"id": "vase", "name": "Vase", "paint_slots": ["Pot", "Flowers"]})
	_write("coasters/zoom.json", {"id": "zoom", "name": "Zoom"})
	_write("coasters/zip.json", {"id": "zip", "name": "Zip", "paint_slots": ["Track", "Cars"]})
	_write("rides/plain.json", {"id": "plain", "name": "Plain"})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(loader.errors.size(), 0, str(loader.errors))
	assert_eq(lib.ride("spinner").paint_slots, PackedStringArray(["Roof", "Horses", "Lights"]))
	assert_eq(lib.stall("snack").paint_slots, PackedStringArray(["Awning"]))
	assert_eq(lib.scenery_item("vase").paint_slots, PackedStringArray(["Pot", "Flowers"]))
	assert_eq(lib.ride("zoom").paint_slots, PaintPalette.TRACK_SLOTS, "a coaster type gets the four")
	assert_eq(lib.ride("zip").paint_slots, PackedStringArray(["Track", "Cars"]), "unless it names its own")
	assert_true(lib.ride("plain").paint_slots.is_empty(), "a flat ride without the key can not be painted")


func test_bad_slot_lists_are_error_lines() -> void:
	_write("rides/none.json", {"id": "none", "name": "None", "paint_slots": []})
	_write("rides/five.json", {"id": "five", "name": "Five", "paint_slots": ["A", "B", "C", "D", "E"]})
	_write("stalls/blank.json", {"id": "blank", "name": "Blank", "paint_slots": ["Roof", "  "]})
	_write("scenery/long.json", {"id": "long", "name": "Long", "paint_slots": ["A name that is far too long for a slot"]})
	_write("scenery/num.json", {"id": "num", "name": "Num", "paint_slots": [1, 2]})
	_write("coasters/odd.json", {"id": "odd", "name": "Odd", "paint_slots": "Track"})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(loader.errors.size(), 6, str(loader.errors))
	assert_true(lib.ride("none").paint_slots.is_empty())
	assert_true(lib.ride("five").paint_slots.is_empty())
	assert_true(lib.stall("blank").paint_slots.is_empty())
	assert_true(lib.scenery_item("long").paint_slots.is_empty())
	assert_true(lib.scenery_item("num").paint_slots.is_empty())
	assert_eq(lib.ride("odd").paint_slots, PaintPalette.TRACK_SLOTS, "a bad list on a coaster keeps the four")


func test_every_slot_list_in_data_is_good() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	for id: String in lib.rides:
		var def: RideDef = lib.rides[id]
		if def.kind == "tracked":
			assert_false(def.paint_slots.is_empty(), "%s can be painted" % id)
		if not def.paint_slots.is_empty():
			assert_eq(DefLoader.paint_slots_problem(def.paint_slots), "", id)


func _write(rel: String, data: Variant) -> void:
	var path: String = ROOT.path_join(rel)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)
