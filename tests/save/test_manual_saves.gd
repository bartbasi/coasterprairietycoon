# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Manual save slots (DESIGN 21.1): ten per mode, beside each park's own
## save and autosaves, written and deleted only by name; and several parks
## of one scenario side by side, each with its own key (Park.save_key).

const KEYS: PackedStringArray = ["test_ms_sand", "test_ms_sand_2", "test_ms_sand_3", "test_ms_old"]

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func before_each() -> void:
	_clean()


func after_each() -> void:
	_clean()


func _clean() -> void:
	for mode: String in SaveStore.MODES:
		for n: int in range(1, SaveStore.MANUAL_SLOTS + 1):
			SaveStore.delete_park(SaveStore.manual_slot(mode, n))
	for key: String in KEYS:
		SaveStore.delete_park(key)
		for i: int in SaveStore.AUTOSAVE_SLOTS:
			SaveStore.delete_park("%s_auto%d" % [key, i + 1])


func _park(id: String = "clover_meadow_slice", seed_value: int = 4) -> Park:
	var p: Park = Park.new(_defs(), seed_value)
	p.scenario.start(p, _defs().scenario(id))
	return p


func test_slot_names_and_saved_names() -> void:
	assert_eq(SaveStore.manual_slot("campaign", 1), "manual_campaign_1")
	assert_eq(SaveStore.manual_slot("sandbox", 10), "manual_sandbox_10")
	for bad: Array in [["campaign", 0], ["campaign", 11], ["other", 1], ["", 1]]:
		assert_eq(SaveStore.manual_slot(bad[0], bad[1]), "", str(bad))
	assert_true(SaveStore.good_slot(SaveStore.manual_slot("sandbox", 10)))
	assert_eq(SaveStore.clean_save_name("  My   great\npark\t "), "My great park")
	assert_eq(SaveStore.clean_save_name("x".repeat(100)).length(), SaveStore.MAX_SAVE_NAME)
	assert_eq(SaveStore.clean_save_name(String.chr(0) + String.chr(27) + String.chr(0x202E)), "")
	assert_eq(SaveStore.clean_save_name("Café ünïcode"), "Café ünïcode")


func test_ten_slots_per_mode_written_and_deleted_only_by_name() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.list_manual("campaign").size(), 10)
	assert_eq(SaveStore.free_manual_slot("campaign"), "manual_campaign_1")
	assert_eq(SaveStore.save_manual(p, "campaign", 1, "  First\ttry "), "")
	var listed: Array[Dictionary] = SaveStore.list_manual("campaign")
	assert_true(bool(listed[0]["used"]))
	assert_eq(listed[0]["name"], "First try")
	assert_eq(listed[0]["scenario"], "clover_meadow_slice")
	assert_false(bool(listed[1]["used"]))
	assert_eq(SaveStore.free_manual_slot("campaign"), "manual_campaign_2")
	assert_eq(SaveStore.free_manual_slot("sandbox"), "manual_sandbox_1", "the modes are apart")
	for n: int in range(2, 11):
		p.clock.tick += SimClock.TICKS_PER_DAY
		assert_eq(SaveStore.save_manual(p, "campaign", n, ""), "")
	assert_eq(SaveStore.free_manual_slot("campaign"), "", "all ten used")
	assert_eq(SaveStore.list_manual("campaign")[4]["name"], p.park_name, "no name: the park's name")
	assert_ne(SaveStore.save_manual(p, "campaign", 11, "x"), "", "no eleventh")
	# Over slot 3 only, because it was named.
	p.clock.tick += SimClock.TICKS_PER_DAY
	assert_eq(SaveStore.save_manual(p, "campaign", 3, "Third again"), "")
	var after: Array[Dictionary] = SaveStore.list_manual("campaign")
	assert_eq(after[2]["name"], "Third again")
	assert_eq(after[0]["name"], "First try", "the others stay")
	var loaded: Park = SaveStore.load_park("manual_campaign_3", _defs())
	assert_not_null(loaded, SaveStore.last_error)
	if loaded != null:
		assert_eq(loaded.clock.tick, p.clock.tick)
	SaveStore.delete_park("manual_campaign_3")
	assert_eq(SaveStore.free_manual_slot("campaign"), "manual_campaign_3")
	assert_true(SaveStore.has_park("manual_campaign_4"), "only the named slot went")
	# A manual save whose meta file is gone still lists with what it holds.
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("manual_campaign_1.meta.json"))
	var bare: Dictionary = SaveStore.list_manual("campaign")[0]
	assert_true(bool(bare["used"]))
	assert_eq(bare["scenario"], "clover_meadow_slice")


func test_manual_saves_never_touch_a_parks_own_saves() -> void:
	var p: Park = _park()
	p.save_key = "test_ms_old"
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	assert_eq(SaveStore.autosave(p, "test_ms_old"), "")
	var main_text: String = FileAccess.get_file_as_string(SaveStore.parks_dir().path_join("test_ms_old.json"))
	for n: int in range(1, 11):
		SaveStore.save_manual(p, "campaign", n, "Copy %d" % n)
	for n: int in range(1, 11):
		SaveStore.delete_park(SaveStore.manual_slot("campaign", n))
	assert_eq(FileAccess.get_file_as_string(SaveStore.parks_dir().path_join("test_ms_old.json")), main_text, "untouched")
	assert_true(SaveStore.has_park("test_ms_old_auto1"))


func test_several_sandbox_parks_side_by_side_each_with_its_own_autosaves() -> void:
	var a: Park = _park("sandbox_meadow", 1)
	a.save_key = SaveStore.new_park_key("test_ms_sand")
	assert_eq(a.save_key, "test_ms_sand")
	assert_eq(SaveStore.save_park(a, a.save_key), "")
	var b: Park = _park("sandbox_meadow", 2)
	b.save_key = SaveStore.new_park_key("test_ms_sand")
	assert_eq(b.save_key, "test_ms_sand_2", "the first key is taken")
	assert_eq(SaveStore.autosave(b, b.save_key), "")
	assert_eq(SaveStore.new_park_key("test_ms_sand"), "test_ms_sand_3", "autosaves count as taken")
	for i: int in 4:
		a.clock.tick += SimClock.TICKS_PER_DAY
		b.clock.tick += SimClock.TICKS_PER_DAY
		assert_eq(SaveStore.autosave(a, a.save_key), "")
		assert_eq(SaveStore.autosave(b, b.save_key), "")
	var la: Park = SaveStore.load_park("test_ms_sand_auto1", _defs())
	var lb: Park = SaveStore.load_park("test_ms_sand_2_auto1", _defs())
	assert_not_null(la, SaveStore.last_error)
	assert_not_null(lb, SaveStore.last_error)
	if la != null and lb != null:
		assert_eq(la.save_key, "test_ms_sand", "a loaded park knows its own key")
		assert_eq(lb.save_key, "test_ms_sand_2")
		assert_ne(la.park_seed, lb.park_seed, "two parks")
	assert_eq(SaveStore.new_park_key("manual_x"), "", "never a manual slot")
	assert_eq(SaveStore.new_park_key("Bad Key"), "")


func test_a_park_without_its_own_key_saves_as_before() -> void:
	var p: Park = _park()
	assert_eq(p.save_key, "")
	assert_false(SaveStore.park_to_dict(p).has("save_key"), "old parks hash as they did")
	var data: Dictionary = SaveStore.park_to_dict(p)
	data["save_key"] = "../escape"
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(data)), _defs())
	assert_not_null(q)
	if q != null:
		assert_eq(q.save_key, "", "a bad key is dropped")


## Each listed save says which park it belongs to and what kind it is, so
## Start over removes only one park's own saves and never a manual save.
func test_list_entries_name_their_park_and_kind() -> void:
	var a: Park = _park("sandbox_meadow", 1)
	a.save_key = "test_ms_sand"
	var b: Park = _park("sandbox_meadow", 2)
	b.save_key = "test_ms_sand_2"
	assert_eq(SaveStore.save_park(a, a.save_key), "")
	assert_eq(SaveStore.autosave(a, a.save_key), "")
	assert_eq(SaveStore.autosave(b, b.save_key), "")
	assert_eq(SaveStore.save_manual(b, "sandbox", 1, "B copy"), "")
	var old: Park = _park()
	assert_eq(SaveStore.save_park(old, "test_ms_old"), "")
	var seen: Dictionary = {}
	for entry: Dictionary in SaveStore.list_parks():
		seen[str(entry["slot"])] = entry
	assert_eq(seen["test_ms_sand"]["kind"], "main")
	assert_eq(seen["test_ms_sand"]["park_key"], "test_ms_sand")
	assert_eq(seen["test_ms_sand_auto1"]["kind"], "autosave")
	assert_eq(seen["test_ms_sand_auto1"]["park_key"], "test_ms_sand")
	assert_eq(seen["test_ms_sand_2_auto1"]["park_key"], "test_ms_sand_2", "a second park of the same scenario")
	assert_eq(seen["manual_sandbox_1"]["kind"], "manual")
	assert_eq(seen["manual_sandbox_1"]["park_key"], "test_ms_sand_2", "a manual save knows its park")
	assert_eq(seen["manual_sandbox_1"]["name"], "B copy")
	assert_eq(seen["test_ms_old"]["park_key"], "test_ms_old", "a main save is its own key")
	# The same without meta files: read from the saves themselves.
	for slot: String in ["test_ms_sand_2_auto1", "manual_sandbox_1"]:
		DirAccess.remove_absolute(SaveStore.parks_dir().path_join(slot + ".meta.json"))
	seen = {}
	for entry: Dictionary in SaveStore.list_parks():
		seen[str(entry["slot"])] = entry
	assert_eq(seen["test_ms_sand_2_auto1"]["park_key"], "test_ms_sand_2")
	assert_eq(seen["manual_sandbox_1"]["park_key"], "test_ms_sand_2")
	assert_eq(seen["manual_sandbox_1"]["kind"], "manual")


func test_a_damaged_save_without_meta_is_listed_quietly() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("test_ms_old.meta.json"))
	var f: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join("test_ms_old.json"), FileAccess.WRITE)
	f.store_string("{\"broken\": ")
	f.close()
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("test_ms_old.json.bak"))
	var found: bool = false
	for i: int in 3:
		for entry: Dictionary in SaveStore.list_parks():
			if entry["slot"] == "test_ms_old":
				found = true
				assert_eq(entry["kind"], "main")
	assert_true(found, "listed, never skipped")


func _text(slot: String) -> String:
	return FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(slot + ".json"))


## DESIGN 21.1: loading a manual save never writes over another park.
func test_opening_a_manual_save_never_writes_over_its_park() -> void:
	var a: Park = _park("sandbox_meadow", 1)
	a.save_key = "test_ms_sand"
	assert_eq(SaveStore.save_park(a, "test_ms_sand"), "")
	assert_eq(SaveStore.save_manual(a, "sandbox", 1, "Copy"), "")
	var manual_text: String = _text("manual_sandbox_1")
	var opened: Park = SaveStore.open_save("manual_sandbox_1", _defs())
	assert_not_null(opened, SaveStore.last_error)
	if opened == null:
		return
	var key: String = SaveStore.key_of(opened)
	assert_ne(key, "test_ms_sand", "its park still has saves: a key of its own")
	assert_false(SaveStore._key_used(key), "and nobody's saves are under it")
	assert_eq(_text("manual_sandbox_1"), manual_text, "the manual save is not touched")
	# With the park's own saves gone it plays on as that park.
	SaveStore.delete_park("test_ms_sand")
	var again: Park = SaveStore.open_save("manual_sandbox_1", _defs())
	assert_eq(SaveStore.key_of(again), "test_ms_sand")
	# A main save or autosave plays as the park of its slot.
	assert_eq(SaveStore.autosave(a, "test_ms_sand"), "")
	assert_eq(SaveStore.key_of(SaveStore.open_save("test_ms_sand_auto1", _defs())), "test_ms_sand")


## Review L1: a file's save_key never names a manual slot, an autosave or
## another park's slot.
func test_a_files_own_key_can_not_point_at_another_slot() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	var data: Dictionary = JSON.parse_string(_text("test_ms_old"))
	for bad: String in ["manual_campaign_2", "test_ms_sand_auto1"]:
		data["save_key"] = bad
		var q: Park = SaveStore.park_from_dict(data.duplicate(true), _defs())
		assert_eq(q.save_key, "", bad)
	data["save_key"] = "test_ms_sand"
	var f: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join("test_ms_old.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var opened: Park = SaveStore.open_save("test_ms_old", _defs())
	assert_eq(SaveStore.key_of(opened), "test_ms_old", "the slot's own key, not the one the file names")


## Review L2: a save whose meta file is lost still counts for the order.
func test_the_order_reads_the_save_when_its_meta_file_is_gone() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	var first: int = int(SaveStore._entry("test_ms_old")["seq"])
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("test_ms_old.meta.json"))
	assert_eq(SaveStore.save_park(p, "test_ms_sand"), "")
	assert_true(int(SaveStore._entry("test_ms_sand")["seq"]) > first, "never the same number")
	# The newest autosave lost its meta file: the next one still replaces the oldest.
	for i: int in 3:
		p.clock.tick = (i + 1) * 10
		assert_eq(SaveStore.autosave(p, "test_ms_sand"), "")
	var newest: String = ""
	var top: int = -1
	for i: int in 3:
		var slot: String = "test_ms_sand_auto%d" % (i + 1)
		if int(SaveStore._entry(slot)["seq"]) > top:
			top = int(SaveStore._entry(slot)["seq"])
			newest = slot
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join(newest + ".meta.json"))
	p.clock.tick = 40
	assert_eq(SaveStore.autosave(p, "test_ms_sand"), "")
	var ticks: Array = []
	for i: int in 3:
		ticks.append(SaveStore.load_park("test_ms_sand_auto%d" % (i + 1), _defs()).clock.tick)
	assert_true(ticks.has(30), "the newest was kept: %s" % str(ticks))
	assert_false(ticks.has(10), "the oldest went")


## Review L3: what is remembered about a save without a meta file is
## forgotten when it is saved again.
func test_a_rewritten_save_is_listed_as_it_is_now() -> void:
	var p: Park = _park()
	p.park_name = "Alpha"
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("test_ms_old.meta.json"))
	assert_eq(SaveStore._entry("test_ms_old")["park_name"], "Alpha")
	p.park_name = "Omega"
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("test_ms_old.meta.json"))
	assert_eq(SaveStore._entry("test_ms_old")["park_name"], "Omega")


## Review L4: a section of the wrong type is damage, so the backup opens.
func test_a_section_of_the_wrong_type_falls_back_to_the_backup() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	var data: Dictionary = JSON.parse_string(_text("test_ms_old"))
	for key: String in ["rides", "finance", "guests"]:
		var bad: Dictionary = data.duplicate(true)
		bad[key] = []
		assert_null(SaveStore.park_from_dict(bad, _defs()), key)
	data["rides"] = []
	var f: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join("test_ms_old.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var opened: Park = SaveStore.load_park("test_ms_old", _defs())
	assert_not_null(opened, "the backup opens: " + SaveStore.last_error)


## Review L5: a park name from a file is cleaned like a typed name.
func test_a_park_name_from_a_file_is_cleaned() -> void:
	var p: Park = _park()
	var data: Dictionary = SaveStore.park_to_dict(p)
	data["park_name"] = "Evil\u202e\nName"
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(data)), _defs())
	assert_eq(q.park_name, "Evil Name")
	assert_true(p.execute(ParkArea.park_rename("Tab\there")).ok)
	assert_eq(p.park_name, "Tab here")


## Review L8: a main file from a newer game is left alone even without its
## meta file.
func test_a_newer_save_without_meta_is_never_written_over() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.save_park(p, "test_ms_old"), "")
	var data: Dictionary = JSON.parse_string(_text("test_ms_old"))
	data["format"] = SaveStore.FORMAT + 1
	var f: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join("test_ms_old.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("test_ms_old.meta.json"))
	assert_ne(SaveStore.save_park(p, "test_ms_old"), "", "refused")
	assert_eq(int(JSON.parse_string(_text("test_ms_old"))["format"]), SaveStore.FORMAT + 1)
