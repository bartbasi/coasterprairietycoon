# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Saved track designs on disk (ARCHITECTURE 11, DESIGN 4.4): list, save,
## rename, copy, delete, the count limit, damaged files and failed writes.
## Everything is written under the test run's dev folder only.

const HOPPER: String = "junior_coaster_meadow_hopper"
## Every design this file saves has a name starting with this, so its slots
## start with "zz_store_test" and after_each can clear them.
const PREFIX: String = "ZZ store test"
const SLOT_PREFIX: String = "zz_store_test"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _design(name: String) -> TrackDesign:
	var d: TrackDesign = TrackDesign.from_dict(_defs().designs[HOPPER].to_dict(), _defs())
	d.built_in = false
	d.name = name
	return d


func after_each() -> void:
	var dir: String = DesignStore.designs_dir()
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file_name: String in DirAccess.get_files_at(dir):
		if file_name.begins_with(SLOT_PREFIX):
			DirAccess.remove_absolute(dir.path_join(file_name))
	for dir_name: String in DirAccess.get_directories_at(dir):
		if dir_name.begins_with(SLOT_PREFIX):
			DirAccess.remove_absolute(dir.path_join(dir_name))


func _write_raw(slot: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(DesignStore.designs_dir())
	var f: FileAccess = FileAccess.open(DesignStore.designs_dir().path_join(slot + ".json"), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _entry(list: Array[Dictionary], slot: String) -> Dictionary:
	for e: Dictionary in list:
		if str(e["slot"]) == slot:
			return e
	return {}


func test_designs_live_next_to_the_parks_in_the_test_folder() -> void:
	assert_false(SaveStore.is_exported())
	assert_eq(DesignStore.designs_dir(), SaveStore.parks_dir().get_base_dir().path_join("designs"))
	assert_true(DesignStore.designs_dir().begins_with(SaveStore.DEV_DIR), "never the player's folder")


func test_save_list_load() -> void:
	var slot: String = DesignStore.save_new(_design(PREFIX + " One"))
	assert_eq(slot, SLOT_PREFIX + "_one", DesignStore.last_error)
	var list: Array[Dictionary] = DesignStore.list_designs(_defs())
	var e: Dictionary = _entry(list, slot)
	assert_false(e.is_empty(), "listed")
	assert_false(bool(e["built_in"]))
	var d: TrackDesign = DesignStore.load_design(slot, _defs())
	assert_eq(d.problem, "")
	assert_eq(d.name, PREFIX + " One")
	assert_false(d.built_in)
	var expected: Dictionary = _design(PREFIX + " One").to_dict()
	assert_eq(JSON.stringify(d.to_dict(), "", true), JSON.stringify(expected, "", true), "the same design back")
	# Built-in designs come first and are marked; the example is among them.
	var first_own: int = list.find(e)
	var hopper: Dictionary = _entry(list, DesignStore.BUILT_IN_PREFIX + HOPPER)
	assert_false(hopper.is_empty(), "the built-in example is listed")
	assert_true(bool(hopper.get("built_in", false)))
	assert_true(list.find(hopper) < first_own, "built-in designs first")
	for i: int in first_own:
		assert_true(bool(list[i]["built_in"]), "only built-in designs before the player's")


func test_same_name_gets_its_own_slot() -> void:
	var a: String = DesignStore.save_new(_design(PREFIX + " Twin"))
	var b: String = DesignStore.save_new(_design(PREFIX + " Twin"))
	assert_ne(a, "")
	assert_ne(b, "")
	assert_ne(a, b)
	assert_eq(b, a + "_2")


func test_rename_copy_delete() -> void:
	var slot: String = DesignStore.save_new(_design(PREFIX + " Old"))
	assert_eq(DesignStore.rename_design(slot, PREFIX + " New", _defs()), "")
	assert_eq(DesignStore.load_design(slot, _defs()).name, PREFIX + " New", "renamed in place")
	assert_ne(DesignStore.rename_design(slot, "   ", _defs()), "", "a name is needed")
	var copy: String = DesignStore.copy_design(slot, PREFIX + " Copy", _defs())
	assert_ne(copy, "", DesignStore.last_error)
	assert_eq(DesignStore.load_design(copy, _defs()).name, PREFIX + " Copy")
	assert_eq(DesignStore.delete_design(slot), "")
	assert_ne(DesignStore.load_design(slot, _defs()).problem, "", "gone")
	assert_eq(DesignStore.load_design(copy, _defs()).problem, "", "the copy stays")


func test_built_in_designs_can_be_copied_but_not_changed() -> void:
	var slot: String = DesignStore.BUILT_IN_PREFIX + HOPPER
	assert_eq(DesignStore.load_design(slot, _defs()).problem, "")
	assert_ne(DesignStore.delete_design(slot), "")
	assert_ne(DesignStore.rename_design(slot, "Mine", _defs()), "")
	assert_true(_defs().designs.has(HOPPER), "still there")
	var copy: String = DesignStore.copy_design(slot, PREFIX + " From built in", _defs())
	assert_ne(copy, "", DesignStore.last_error)
	var d: TrackDesign = DesignStore.load_design(copy, _defs())
	assert_eq(d.problem, "")
	assert_false(d.built_in, "a copy is the player's own")
	assert_true(DesignStore.load_design(DesignStore.BUILT_IN_PREFIX + "nope", _defs()).problem != "")


func test_a_design_cut_off_between_the_renames_is_still_listed() -> void:
	var slot: String = DesignStore.save_new(_design(PREFIX + " Cut Off"))
	var path: String = DesignStore.designs_dir().path_join(slot + ".json")
	DirAccess.rename_absolute(path, path + ".bak")
	var found: bool = false
	for e: Dictionary in DesignStore.list_designs(_defs()):
		found = found or str(e["slot"]) == slot
	assert_true(found, "the .bak is listed")
	assert_true(FileAccess.file_exists(path), "and put back when it is read")
	DirAccess.rename_absolute(path, path + ".bak")
	var again: String = DesignStore.save_new(_design(PREFIX + " Cut Off"))
	assert_ne(again, slot, "a new design never takes that slot")


func test_windows_device_names_get_a_suffix() -> void:
	for name: String in ["Con", "aux", "Nul.", "COM1", "lpt9"]:
		var slot: String = DesignStore.save_new(_design(name))
		assert_ne(slot, "", "%s: %s" % [name, DesignStore.last_error])
		assert_false(DesignStore.WINDOWS_DEVICES.has(slot), slot)
		assert_eq(DesignStore.load_design(slot, _defs()).name, name.strip_edges(), "the shown name stays")
		DesignStore.delete_design(slot)


func test_overwrite_keeps_the_slot() -> void:
	var slot: String = DesignStore.save_new(_design(PREFIX + " Keep"))
	assert_ne(slot, "", DesignStore.last_error)
	var changed: TrackDesign = DesignStore.load_design(slot, _defs())
	changed.name = PREFIX + " Kept"
	assert_eq(DesignStore.overwrite(slot, changed), "")
	assert_eq(DesignStore.load_design(slot, _defs()).name, PREFIX + " Kept")
	assert_ne(DesignStore.overwrite(DesignStore.BUILT_IN_PREFIX + HOPPER, changed), "", "never a built-in one")
	assert_ne(DesignStore.overwrite(SLOT_PREFIX + "_missing", changed), "", "only a saved one")
	assert_ne(DesignStore.overwrite("../x", changed), "")
	var bad: TrackDesign = TrackDesign.new()
	bad.problem = "Finish the track first."
	assert_ne(DesignStore.overwrite(slot, bad), "")
	assert_eq(DesignStore.load_design(slot, _defs()).name, PREFIX + " Kept", "a refusal leaves the file")


## Called through the class name from another script, as the UI does. A
## static function named like a method of Script or Resource can't be.
func test_is_built_in_slot_through_the_class_name() -> void:
	assert_true(DesignStore.is_built_in_slot(DesignStore.BUILT_IN_PREFIX + HOPPER))
	assert_false(DesignStore.is_built_in_slot("my_loop"))


## No static function of these classes shares a name with a method every
## script object already has (GDScript, Script, Resource, RefCounted,
## Object), or calls from other scripts would reach that method instead.
func test_no_static_function_hides_behind_a_script_method() -> void:
	var taken: Dictionary[String, bool] = {}
	for m: Dictionary in ClassDB.class_get_method_list("GDScript", false):
		taken[str(m["name"])] = true
	var classes: Array[Script] = [DesignStore, ScenarioStore, SaveStore, CampaignProgress, SaveCodec, TrackDesign, DesignArea,
		ScenarioDraft, ScenarioEditor, ScenarioEditArea, StartingPark, ScenarioState, ScenarioDef, DefLoader, DefLibrary]
	var seen: int = 0
	for script: Script in classes:
		for m: Dictionary in script.get_script_method_list():
			var name: String = str(m["name"])
			if int(m["flags"]) & METHOD_FLAG_STATIC == 0:
				continue
			seen += 1
			assert_false(taken.has(name), "%s.%s has the name of a script method" % [script.get_global_name(), name])
	assert_true(seen > 50, "the static functions were found")


func test_a_saved_file_can_not_claim_to_be_built_in() -> void:
	var body: Dictionary = _design(PREFIX + " Claim").to_dict()
	body["built_in"] = true
	_write_raw(SLOT_PREFIX + "_claim", JSON.stringify(body))
	var d: TrackDesign = DesignStore.load_design(SLOT_PREFIX + "_claim", _defs())
	assert_eq(d.problem, "")
	assert_false(d.built_in)
	assert_eq(DesignStore.delete_design(SLOT_PREFIX + "_claim"), "", "and so it can be deleted")


func test_bad_slot_names_never_reach_the_disk() -> void:
	for slot: String in ["", "../parks/x", "A", "a b", "x/y", "c:\\x", "a".repeat(SaveStore.MAX_SLOT_LENGTH + 1)]:
		assert_ne(DesignStore.load_design(slot, _defs()).problem, "", "load " + slot)
		assert_ne(DesignStore.delete_design(slot), "", "delete " + slot)
		assert_ne(DesignStore.rename_design(slot, "x", _defs()), "", "rename " + slot)


func test_damaged_files_are_listed_and_never_crash() -> void:
	_write_raw(SLOT_PREFIX + "_garbage", "{not json")
	_write_raw(SLOT_PREFIX + "_array", "[1, 2, 3]")
	_write_raw(SLOT_PREFIX + "_empty", "{}")
	_write_raw(SLOT_PREFIX + "_unknown", '{"format": 1, "name": "x", "ride": "rocket_sled", "station_length": 6, "front": []}')
	var list: Array[Dictionary] = DesignStore.list_designs(_defs())
	for name: String in ["_garbage", "_array", "_empty", "_unknown"]:
		var e: Dictionary = _entry(list, SLOT_PREFIX + name)
		assert_false(e.is_empty(), name + " listed so it can be deleted")
		if not e.is_empty():
			assert_ne((e["design"] as TrackDesign).problem, "", name + " says what is wrong")
	assert_true(DesignStore.load_design(SLOT_PREFIX + "_unknown", _defs()).problem.contains("rocket_sled"))
	assert_eq(DesignStore.delete_design(SLOT_PREFIX + "_garbage"), "")


func test_a_huge_file_is_refused_before_reading() -> void:
	_write_raw(SLOT_PREFIX + "_huge", '{"name": "' + "x".repeat(DesignStore.MAX_DESIGN_BYTES + 10) + '"}')
	var d: TrackDesign = DesignStore.load_design(SLOT_PREFIX + "_huge", _defs())
	assert_true(d.problem.contains("too large"), d.problem)


func test_leftover_files_after_a_cut_off_write() -> void:
	var slot: String = DesignStore.save_new(_design(PREFIX + " Cut"))
	var path: String = DesignStore.designs_dir().path_join(slot + ".json")
	# A temp file left by a write that never finished is not trusted.
	var f: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_string("{half")
	f.close()
	assert_eq(DesignStore.load_design(slot, _defs()).problem, "")
	assert_false(FileAccess.file_exists(path + ".tmp"), "the temp file is gone")
	# Stopped between the renames: only the old file, moved aside, is left.
	DirAccess.rename_absolute(path, path + ".bak")
	var back: TrackDesign = DesignStore.load_design(slot, _defs())
	assert_eq(back.problem, "", "the old file comes back")
	assert_true(FileAccess.file_exists(path))


func test_a_failed_rename_keeps_the_old_file() -> void:
	# A folder where the file should go makes the rename fail.
	var slot: String = SLOT_PREFIX + "_blocked"
	var path: String = DesignStore.designs_dir().path_join(slot + ".json")
	DirAccess.make_dir_recursive_absolute(path)
	var d: TrackDesign = _design(PREFIX + " Blocked")
	assert_false(DesignStore._write(slot, d), "the write fails")
	assert_true(DesignStore.last_error.begins_with("The design could not be saved"), DesignStore.last_error)
	assert_false(FileAccess.file_exists(path + ".tmp"), "no temp file left")
	DirAccess.remove_absolute(path)
	# Renaming a design whose new file can't go in place keeps the old one.
	var real: String = DesignStore.save_new(_design(PREFIX + " Keep"))
	var real_path: String = DesignStore.designs_dir().path_join(real + ".json")
	DirAccess.make_dir_recursive_absolute(real_path + ".bak")
	DirAccess.make_dir_recursive_absolute(real_path + ".bak/inside")
	var problem: String = DesignStore.rename_design(real, PREFIX + " Lost", _defs())
	assert_ne(problem, "", "the rename fails when the old file can't be moved aside")
	assert_eq(DesignStore.load_design(real, _defs()).name, PREFIX + " Keep", "the old design is whole")
	DirAccess.remove_absolute(real_path + ".bak/inside")
	DirAccess.remove_absolute(real_path + ".bak")


func test_a_design_that_is_not_finished_can_not_be_saved() -> void:
	var bad: TrackDesign = TrackDesign.new()
	bad.problem = "Finish the track first."
	assert_eq(DesignStore.save_new(bad), "")
	assert_ne(DesignStore.last_error, "")
	assert_eq(DesignStore.save_new(null), "")


func test_the_count_limit() -> void:
	var made: PackedStringArray = PackedStringArray()
	var need: int = DesignStore.MAX_DESIGNS - DesignStore.saved_count()
	for i: int in need:
		var slot: String = "%s_fill_%03d" % [SLOT_PREFIX, i]
		_write_raw(slot, "{}")
		made.append(slot)
	assert_eq(DesignStore.saved_count(), DesignStore.MAX_DESIGNS)
	assert_eq(DesignStore.save_new(_design(PREFIX + " One too many")), "")
	assert_true(DesignStore.last_error.contains("Delete one"), DesignStore.last_error)
	DesignStore.delete_design(made[0])
	assert_ne(DesignStore.save_new(_design(PREFIX + " Fits now")), "", DesignStore.last_error)
