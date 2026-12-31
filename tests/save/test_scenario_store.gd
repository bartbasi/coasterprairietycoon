# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The player's own scenarios on disk (DESIGN 4.3): list, save, rename,
## copy, delete, limits, and files cut off or changed by hand.

const PREFIX: String = "Store Test"
const SLOT_PREFIX: String = "store_test"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func after_each() -> void:
	ScenarioStore.discard_work()
	for slot: String in _all_slots():
		if slot.begins_with(SLOT_PREFIX):
			ScenarioStore.delete_scenario(slot)


func _all_slots() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if DirAccess.dir_exists_absolute(ScenarioStore.scenarios_dir()):
		for file_name: String in DirAccess.get_files_at(ScenarioStore.scenarios_dir()):
			out.append(file_name.get_basename().get_basename())
	return out


## A small finished session named PREFIX + name.
func _session(name: String) -> Park:
	var p: Park = ScenarioEditor.new_session(_defs(), 40, 40)
	p.execute(ScenarioEditArea.land(Rect2i(2, 2, 36, 30), "owned"))
	p.execute(ScenarioEditArea.gate(20, 32, 2))
	var tiles: Array = []
	for y: int in range(39, 32, -1):
		tiles.append([20, y, 12, -1])
	p.execute(ScenarioEditArea.road(tiles))
	p.execute(ScenarioEditArea.arrival(20, 39))
	p.execute(ScenarioEditArea.info(PREFIX + " " + name, "Made by a test.", 2))
	assert_eq(ScenarioEditor.problems(p).size(), 0, str(ScenarioEditor.problems(p)))
	return p


func _write_raw(slot: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ScenarioStore.scenarios_dir())
	var f: FileAccess = FileAccess.open(ScenarioStore.scenarios_dir().path_join(slot + ".json"), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_scenarios_live_next_to_the_parks_in_the_test_folder() -> void:
	assert_false(SaveStore.is_exported())
	assert_true(ScenarioStore.scenarios_dir().begins_with(SaveStore.parks_dir().get_base_dir()))
	assert_ne(ScenarioStore.scenarios_dir(), ScenarioStore.GAME_SCENARIOS_DIR)


func test_save_list_load() -> void:
	var p: Park = _session("One")
	var slot: String = ScenarioStore.save_session(p)
	assert_eq(slot, SLOT_PREFIX + "_one", ScenarioStore.last_error)
	assert_eq(p.scenario.draft.id, ScenarioDef.PLAYER_PREFIX + slot, "the draft knows its file")
	var found: bool = false
	for e: Dictionary in ScenarioStore.list_scenarios(_defs()):
		if str(e["slot"]) == slot:
			found = true
			assert_eq(str(e["name"]), PREFIX + " One")
			assert_eq(int(e["difficulty"]), 2)
			assert_eq(str(e["problem"]), "")
	assert_true(found)
	var got: Dictionary = ScenarioStore.load_scenario(slot, _defs())
	assert_not_null(got["def"], str(got["problem"]))
	assert_true((got["def"] as ScenarioDef).custom)
	# Saving again goes back to the same file.
	p.execute(ScenarioEditArea.rule("cash", 777700))
	assert_eq(ScenarioStore.save_session(p), slot)
	assert_eq((ScenarioStore.load_scenario(slot, _defs())["def"] as ScenarioDef).cash, 777700)


func test_a_scenario_cut_off_between_the_renames_is_still_listed() -> void:
	var slot: String = ScenarioStore.save_session(_session("Cut Off"))
	var path: String = ScenarioStore.scenarios_dir().path_join(slot + ".json")
	DirAccess.rename_absolute(path, path + ".bak")
	var found: bool = false
	for e: Dictionary in ScenarioStore.list_scenarios(_defs()):
		found = found or (str(e["slot"]) == slot and str(e["problem"]) == "")
	assert_true(found, "the .bak is listed")
	assert_true(FileAccess.file_exists(path), "and put back when it is read")
	DirAccess.rename_absolute(path, path + ".bak")
	var again: String = ScenarioStore.save_session(_session("Cut Off"))
	assert_ne(again, slot, "a new scenario never takes that slot")


func test_windows_device_names_get_a_suffix() -> void:
	for name: String in ["Con", "PRN", "Com3"]:
		var p: Park = _session("x")
		p.execute(ScenarioEditArea.info(name, "", 1))
		var slot: String = ScenarioStore.save_session(p)
		assert_ne(slot, "", "%s: %s" % [name, ScenarioStore.last_error])
		assert_false(ScenarioStore.WINDOWS_DEVICES.has(slot), slot)
		assert_eq((ScenarioStore.load_scenario(slot, _defs())["def"] as ScenarioDef).name, name)
		ScenarioStore.delete_scenario(slot)


func test_overwrite_keeps_the_slot_and_id() -> void:
	var p: Park = _session("Over")
	var slot: String = ScenarioStore.save_session(p)
	assert_ne(slot, "")
	var other: Park = _session("Other")
	other.execute(ScenarioEditArea.rule("cash", 424200))
	assert_eq(ScenarioStore.overwrite_scenario(slot, other), "")
	assert_eq(other.scenario.draft.id, ScenarioDef.PLAYER_PREFIX + slot)
	var def: ScenarioDef = ScenarioStore.load_scenario(slot, _defs())["def"]
	assert_eq(def.cash, 424200)
	assert_eq(def.id, ScenarioDef.PLAYER_PREFIX + slot)
	assert_ne(ScenarioStore.overwrite_scenario(SLOT_PREFIX + "_missing", other), "", "only a saved one")
	assert_ne(ScenarioStore.overwrite_scenario("../x", other), "")
	other.execute(ScenarioEditArea.gate_clear())
	assert_ne(ScenarioStore.overwrite_scenario(slot, other), "", "not with problems")
	assert_eq((ScenarioStore.load_scenario(slot, _defs())["def"] as ScenarioDef).cash, 424200, "a refusal leaves the file")


func test_a_scenario_with_problems_is_not_saved() -> void:
	var p: Park = _session("Broken")
	p.execute(ScenarioEditArea.gate_clear())
	assert_eq(ScenarioStore.save_session(p), "")
	assert_ne(ScenarioStore.last_error, "")
	assert_eq(ScenarioStore.save_session(Park.new(_defs(), 1)), "", "not a session")


func test_same_name_gets_its_own_slot() -> void:
	var a: String = ScenarioStore.save_session(_session("Twin"))
	var b: String = ScenarioStore.save_session(_session("Twin"))
	assert_ne(a, "")
	assert_ne(b, "")
	assert_ne(a, b)


func test_a_new_scenario_never_takes_the_id_of_a_saved_park() -> void:
	var slot: String = ScenarioStore.save_session(_session("Ghost"))
	assert_eq(slot, SLOT_PREFIX + "_ghost")
	var park: Park = Park.new(_defs(), 3)
	park.scenario.start(park, _defs().scenario("sandbox_meadow"))
	# A park in progress under that scenario, which is then deleted.
	assert_eq(SaveStore.save_park(park, ScenarioStore.id_of(slot)), "")
	assert_eq(ScenarioStore.delete_scenario(slot), "")
	var again: String = ScenarioStore.save_session(_session("Ghost"))
	assert_ne(again, "", ScenarioStore.last_error)
	assert_ne(again, slot, "the park keeps its slot")
	assert_false(SaveStore.has_park(ScenarioStore.id_of(again)))
	var copy: String = ScenarioStore.copy_scenario(again, PREFIX + " Ghost", _defs())
	assert_ne(copy, slot, "a copy neither")
	SaveStore.delete_park(ScenarioStore.id_of(slot))
	assert_false(SaveStore.has_park(ScenarioStore.id_of(slot)))


func test_rename_copy_delete() -> void:
	var slot: String = ScenarioStore.save_session(_session("Old Name"))
	assert_eq(ScenarioStore.rename_scenario(slot, PREFIX + " New Name", _defs()), "")
	var got: Dictionary = ScenarioStore.load_scenario(slot, _defs())
	assert_eq((got["def"] as ScenarioDef).name, PREFIX + " New Name")
	assert_eq((got["def"] as ScenarioDef).id, ScenarioDef.PLAYER_PREFIX + slot, "the id stays")
	assert_ne(ScenarioStore.rename_scenario(slot, "   ", _defs()), "")
	var copy: String = ScenarioStore.copy_scenario(slot, PREFIX + " Copy", _defs())
	assert_ne(copy, "", ScenarioStore.last_error)
	var c: ScenarioDef = ScenarioStore.load_scenario(copy, _defs())["def"]
	assert_eq(c.id, ScenarioDef.PLAYER_PREFIX + copy)
	assert_eq(c.name, PREFIX + " Copy")
	assert_eq(ScenarioStore.delete_scenario(slot), "")
	assert_null(ScenarioStore.load_scenario(slot, _defs())["def"])
	assert_not_null(ScenarioStore.load_scenario(copy, _defs())["def"], "the copy stays")


func test_bad_slot_names_never_reach_the_disk() -> void:
	for slot: String in ["", "../x", "a/b", "CAPS", "a.b", "x".repeat(40), "c:\\x"]:
		assert_false(ScenarioStore.good_slot(slot), slot)
		assert_null(ScenarioStore.load_scenario(slot, _defs())["def"])
		assert_ne(ScenarioStore.delete_scenario(slot), "")


func test_damaged_files_are_listed_and_never_crash() -> void:
	_write_raw(SLOT_PREFIX + "_junk", "this is not json")
	_write_raw(SLOT_PREFIX + "_list", "[1, 2]")
	_write_raw(SLOT_PREFIX + "_other", "{\"id\": \"my_someone_else\"}")
	var seen: int = 0
	for e: Dictionary in ScenarioStore.list_scenarios(_defs()):
		if str(e["slot"]).begins_with(SLOT_PREFIX):
			seen += 1
			assert_ne(str(e["problem"]), "", str(e["slot"]))
	assert_eq(seen, 3)


func test_leftover_files_after_a_cut_off_write() -> void:
	var slot: String = ScenarioStore.save_session(_session("Cut"))
	var path: String = ScenarioStore.scenarios_dir().path_join(slot + ".json")
	# A temp file is never trusted.
	var tmp: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	tmp.store_string("{}")
	tmp.close()
	assert_not_null(ScenarioStore.load_scenario(slot, _defs())["def"])
	assert_false(FileAccess.file_exists(path + ".tmp"))
	# Stopped between the two renames: the old file is whole in .bak.
	DirAccess.rename_absolute(path, path + ".bak")
	assert_not_null(ScenarioStore.load_scenario(slot, _defs())["def"])
	assert_true(FileAccess.file_exists(path))


func test_a_huge_file_is_refused_before_reading() -> void:
	var slot: String = SLOT_PREFIX + "_huge"
	DirAccess.make_dir_recursive_absolute(ScenarioStore.scenarios_dir())
	var f: FileAccess = FileAccess.open(ScenarioStore.scenarios_dir().path_join(slot + ".json"), FileAccess.WRITE)
	var chunk: PackedByteArray = PackedByteArray()
	chunk.resize(1024 * 1024)
	chunk.fill(32)
	for i: int in ScenarioStore.MAX_SCENARIO_BYTES / chunk.size() + 1:
		f.store_buffer(chunk)
	f.close()
	var got: Dictionary = ScenarioStore.load_scenario(slot, _defs())
	assert_null(got["def"])
	assert_true(str(got["problem"]).contains("too large"))


func test_the_count_limit() -> void:
	var need: int = ScenarioStore.MAX_SCENARIOS - ScenarioStore.saved_count()
	for i: int in need:
		_write_raw("%s_fill_%03d" % [SLOT_PREFIX, i], "{}")
	assert_eq(ScenarioStore.saved_count(), ScenarioStore.MAX_SCENARIOS)
	assert_eq(ScenarioStore.save_session(_session("Too Many")), "")
	assert_true(ScenarioStore.last_error.contains("Delete one"), ScenarioStore.last_error)


# The scenario being made ---------------------------------------------------------

func _write_work(text: String, suffix: String = "") -> void:
	DirAccess.make_dir_recursive_absolute(ScenarioStore.work_path().get_base_dir())
	var f: FileAccess = FileAccess.open(ScenarioStore.work_path() + suffix, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_the_work_slot_keeps_a_session_to_the_hash() -> void:
	var p: Park = _session("Work")
	p.execute(ScenarioEditArea.litter(120, 3))
	p.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(ScenarioStore.autosave_session(p))
	assert_eq(ScenarioStore.work_summary(_defs()), {"name": PREFIX + " Work"})
	var got: Dictionary = ScenarioStore.load_work(_defs())
	var back: Park = got["park"]
	assert_not_null(back, str(got["problem"]))
	if back == null:
		return
	assert_true(ScenarioEditor.is_session(back))
	assert_eq(SaveStore.state_hash(back), SaveStore.state_hash(p))
	assert_eq(str(got["slot"]), "", "never saved as a scenario")
	assert_eq(str(got["problem"]), "")


func test_an_unfinished_session_is_kept_too() -> void:
	var p: Park = ScenarioEditor.new_session(_defs(), 48, 48)
	p.execute(ScenarioEditArea.info(PREFIX + " Rough", "", 1))
	assert_false(ScenarioEditor.problems(p).is_empty(), "it has problems")
	assert_true(ScenarioStore.autosave_session(p))
	var back: Park = ScenarioStore.load_work(_defs())["park"]
	assert_not_null(back)
	if back != null:
		assert_eq(SaveStore.state_hash(back), SaveStore.state_hash(p))


func test_the_work_knows_its_saved_scenario() -> void:
	var p: Park = _session("Belongs")
	var slot: String = ScenarioStore.save_session(p)
	assert_ne(slot, "")
	assert_true(ScenarioStore.autosave_session(p))
	assert_eq(str(ScenarioStore.load_work(_defs())["slot"]), slot)


func test_the_work_slot_is_never_listed() -> void:
	assert_true(ScenarioStore.autosave_session(_session("Hidden")))
	for e: Dictionary in ScenarioStore.list_scenarios(_defs()):
		assert_false(str(e["name"]).contains("Hidden"))
	for e: Dictionary in SaveStore.list_parks():
		assert_false(str(e["park_name"]).contains("Hidden"))
	assert_false(ScenarioStore.work_path().begins_with(ScenarioStore.scenarios_dir()))
	assert_false(ScenarioStore.work_path().begins_with(SaveStore.parks_dir()))


func test_only_a_session_is_kept() -> void:
	assert_false(ScenarioStore.autosave_session(null))
	var p: Park = Park.new(_defs(), 1)
	p.scenario.start(p, _defs().scenario("clover_meadow_slice"))
	assert_false(ScenarioStore.autosave_session(p))
	assert_eq(ScenarioStore.work_summary(_defs()), {})


func test_discard_forgets_the_work() -> void:
	assert_true(ScenarioStore.autosave_session(_session("Gone")))
	ScenarioStore.discard_work()
	assert_eq(ScenarioStore.work_summary(_defs()), {})
	assert_null(ScenarioStore.load_work(_defs())["park"])
	assert_false(FileAccess.file_exists(ScenarioStore.work_path() + ".bak"))


func test_killed_between_the_renames() -> void:
	var p: Park = _session("Killed")
	assert_true(ScenarioStore.autosave_session(p))
	var hash_before: String = SaveStore.state_hash(p)
	p.execute(ScenarioEditArea.rule("cash", 31400))
	assert_true(ScenarioStore.autosave_session(p), "a second save makes a .bak")
	# The app stopped after the old file went aside and before the new one
	# took its place: only .bak and a half written .tmp are there.
	var path: String = ScenarioStore.work_path()
	DirAccess.remove_absolute(path)
	_write_work("{\"format\": 4, \"half", ".tmp")
	assert_eq(ScenarioStore.work_summary(_defs()), {"name": PREFIX + " Killed"})
	var back: Park = ScenarioStore.load_work(_defs())["park"]
	assert_not_null(back, "the backup is read")
	if back != null:
		assert_eq(SaveStore.state_hash(back), hash_before)
	assert_false(FileAccess.file_exists(path + ".tmp"), "a temp file is never trusted")


func test_a_damaged_main_file_falls_back_to_the_backup() -> void:
	var p: Park = _session("Fallback")
	assert_true(ScenarioStore.autosave_session(p))
	assert_true(ScenarioStore.autosave_session(p))
	_write_work("not json")
	assert_not_null(ScenarioStore.load_work(_defs())["park"])
	assert_eq(ScenarioStore.work_summary(_defs()), {"name": PREFIX + " Fallback"})


func test_hostile_work_files_are_no_work() -> void:
	var good: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(_session("Hostile"))))
	var other_park: Park = Park.new(_defs(), 1)
	other_park.scenario.start(other_park, _defs().scenario("clover_meadow_slice"))
	var not_session: Dictionary = SaveStore.park_to_dict(other_park)
	var newer: Dictionary = good.duplicate(true)
	newer["format"] = SaveStore.FORMAT + 1
	var no_draft: Dictionary = good.duplicate(true)
	no_draft["scenario"].erase("draft")
	var bad_draft: Dictionary = good.duplicate(true)
	bad_draft["scenario"]["draft"]["owned"] = [1, 5]
	var bad_world: Dictionary = good.duplicate(true)
	bad_world["world"] = "flat"
	var forged_id: Dictionary = good.duplicate(true)
	forged_id["scenario_id"] = "my_forged"
	for text: String in ["", "nonsense", "[1, 2]", "{}", "{\"format\": 4}", JSON.stringify(not_session), JSON.stringify(newer),
			JSON.stringify(no_draft), JSON.stringify(bad_draft), JSON.stringify(bad_world), JSON.stringify(forged_id)]:
		ScenarioStore.discard_work()
		_write_work(text)
		var got: Dictionary = ScenarioStore.load_work(_defs())
		assert_null(got["park"], text.left(60))
		assert_ne(str(got["problem"]), "", text.left(60))
		assert_eq(ScenarioStore.work_summary(_defs()), {}, "never offered: " + text.left(60))


func test_a_new_scenario_never_takes_the_id_of_a_park_with_only_autosaves() -> void:
	var slot: String = ScenarioStore.save_session(_session("Echo"))
	assert_eq(slot, SLOT_PREFIX + "_echo")
	var park: Park = Park.new(_defs(), 3)
	park.scenario.start(park, _defs().scenario("sandbox_meadow"))
	var key: String = ScenarioStore.id_of(slot)
	assert_eq(SaveStore.autosave(park, key), "")
	assert_false(SaveStore.has_park(key), "no main save, only an autosave")
	assert_eq(ScenarioStore.delete_scenario(slot), "")
	var again: String = ScenarioStore.save_session(_session("Echo"))
	assert_ne(again, "", ScenarioStore.last_error)
	assert_ne(again, slot, "the autosave keeps its id")
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		SaveStore.delete_park("%s_auto%d" % [key, i + 1])


func test_a_short_write_keeps_the_scenario_as_it_was() -> void:
	var p: Park = _session("Full Disk")
	var slot: String = ScenarioStore.save_session(p)
	assert_ne(slot, "", ScenarioStore.last_error)
	var path: String = ScenarioStore.scenarios_dir().path_join(slot + ".json")
	var before: String = FileAccess.get_file_as_string(path)
	p.execute(ScenarioEditArea.rule("cash", 777700))
	# A full phone: the write stops at half and says nothing (review S1).
	SaveStore.test_write_cap = before.length() / 2
	var again: String = ScenarioStore.save_session(p)
	SaveStore.test_write_cap = -1
	assert_eq(again, "", "the save is refused")
	assert_true(ScenarioStore.last_error.contains("full"), ScenarioStore.last_error)
	assert_true(FileAccess.get_file_as_string(path) == before, "the old file stays whole")
	assert_false(FileAccess.file_exists(path + ".tmp"))
	assert_false(FileAccess.file_exists(path + ".bak"), "a good save leaves no backup behind, as before")
	assert_eq(ScenarioStore.save_session(p), slot, "and it saves once there is room")
	assert_false(FileAccess.file_exists(path + ".bak"))
