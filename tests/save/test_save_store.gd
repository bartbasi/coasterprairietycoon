# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Park saves and settings (ARCHITECTURE 11): checked JSON, atomic writes, a
## backup, refusals with plain messages, and a loaded park that hashes and
## plays on exactly like the one that was saved.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const SLOTS: PackedStringArray = ["test_save_a", "test_save_b", "test_auto_auto1", "test_auto_auto2", "test_auto_auto3"]

var _settings_backup: String = ""
var _had_settings: bool = false


func before_each() -> void:
	_had_settings = FileAccess.file_exists(SaveStore.settings_path())
	if _had_settings:
		_settings_backup = FileAccess.get_file_as_string(SaveStore.settings_path())


func after_each() -> void:
	for slot: String in SLOTS:
		SaveStore.delete_park(slot)
	if _had_settings:
		var f: FileAccess = FileAccess.open(SaveStore.settings_path(), FileAccess.WRITE)
		f.store_string(_settings_backup)
		f.close()
	elif FileAccess.file_exists(SaveStore.settings_path()):
		DirAccess.remove_absolute(SaveStore.settings_path())


## A park with paths, a queue, items, scenery, litter, built fields, a stale
## field and a queued command.
func _busy_park() -> Park:
	var p: Park = F.park(21)
	p.park_name = "Test Meadow"
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 12)), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.path_place(F.stroke(F.row(3, 2, 6)), PathNode.KIND_QUEUE, "paved"))
	p.execute(WorldArea.item_place(F.node_at(p, Vector2i(4, 2)).id, 0, "litter_bin"))
	p.execute(WorldArea.scenery_place("tree_oak", 9, 9, 2))
	p.world.add_litter(F.node_at(p, Vector2i(5, 2)).id, 4)
	for x: int in [3, 6, 9]:
		p.world.paths.request(F.node_at(p, Vector2i(x, 2)).id)
	for i: int in 5:
		p.tick()
	# An edit leaves the built fields stale and queued.
	p.execute(WorldArea.path_remove([F.node_at(p, Vector2i(12, 2)).id]))
	p.submit(WorldArea.scenery_place("tree_oak", 14, 14, 0))
	return p


func test_save_and_load_give_the_same_hash() -> void:
	var p: Park = _busy_park()
	assert_true(p.world.paths.is_pending(F.node_at(p, Vector2i(3, 2)).id), "a stale field is in the save")
	var before: String = SaveStore.state_hash(p)
	assert_eq(SaveStore.save_park(p, "test_save_a"), "")
	var q: Park = SaveStore.load_park("test_save_a", F.library())
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), before)
	var dest: int = F.node_at(p, Vector2i(9, 2)).id
	var from: int = F.node_at(p, Vector2i(2, 2)).id
	assert_eq(q.world.paths.distance(from, dest), p.world.paths.distance(from, dest), "the stale field is the same")


func test_a_loaded_park_plays_on_like_the_original() -> void:
	var p: Park = _busy_park()
	SaveStore.save_park(p, "test_save_a")
	var q: Park = SaveStore.load_park("test_save_a", F.library())
	assert_not_null(q, SaveStore.last_error)
	for park: Park in [p, q]:
		for i: int in 20:
			park.tick()
		park.submit(WorldArea.path_place(F.stroke(F.row(6, 2, 8)), PathNode.KIND_PATH, "gravel"))
		park.world.paths.request(F.node_at(park, Vector2i(2, 2)).id)
		for i: int in 20:
			park.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	var from: int = F.node_at(p, Vector2i(11, 2)).id
	var dest: int = F.node_at(p, Vector2i(2, 2)).id
	assert_eq(q.world.paths.distance(from, dest), 9)
	assert_eq(q.world.paths.next_step(from, dest), p.world.paths.next_step(from, dest))


func test_a_save_from_a_newer_game_is_refused_and_left_alone() -> void:
	var p: Park = _busy_park()
	SaveStore.save_park(p, "test_save_a")
	var path: String = SaveStore.parks_dir().path_join("test_save_a.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data["format"] = SaveStore.FORMAT + 1
	var text: String = JSON.stringify(data)
	_write(path, text)
	DirAccess.remove_absolute(path + ".bak")
	assert_null(SaveStore.load_park("test_save_a", F.library()))
	assert_true(SaveStore.last_error.contains("newer version"), SaveStore.last_error)
	assert_eq(FileAccess.get_file_as_string(path), text, "the file is not touched")


func test_a_damaged_save_falls_back_to_the_backup() -> void:
	var p: Park = _busy_park()
	SaveStore.save_park(p, "test_save_a")
	var first: String = SaveStore.state_hash(p)
	p.tick()
	SaveStore.save_park(p, "test_save_a")
	_write(SaveStore.parks_dir().path_join("test_save_a.json"), "{\"format\": 1, \"seed\": ")
	var q: Park = SaveStore.load_park("test_save_a", F.library())
	assert_not_null(q, "the backup loads")
	assert_eq(SaveStore.state_hash(q), first, "the backup is the save before")


func test_a_leftover_temp_file_is_never_trusted() -> void:
	var p: Park = _busy_park()
	SaveStore.save_park(p, "test_save_a")
	var tmp: String = SaveStore.parks_dir().path_join("test_save_a.json.tmp")
	_write(tmp, "{\"format\": 1}")
	var q: Park = SaveStore.load_park("test_save_a", F.library())
	assert_not_null(q)
	assert_false(FileAccess.file_exists(tmp), "the temp file is deleted")


func test_tampered_fields_are_refused_or_dropped() -> void:
	var p: Park = _busy_park()
	var good: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var cases: Array = [
		["seed", 12345],
		["clock", {"tick": 1e300, "start_month": 2}],
		["rng", {"seeds": [], "states": []}],
		["world", "flat"],
	]
	for c: Array in cases:
		var bad: Dictionary = good.duplicate(true)
		bad[c[0]] = c[1]
		assert_null(SaveStore.park_from_dict(bad, F.library()), "refused: %s" % c[0])
		assert_ne(SaveStore.last_error, "")
	var odd: Dictionary = good.duplicate(true)
	odd["park_name"] = 42
	odd["pending"] = [{"type": 7}, "x", {"type": "scenery_remove", "id": 1}]
	odd["world"]["scenery"][0]["x"] = -5
	var q: Park = SaveStore.park_from_dict(odd, F.library())
	assert_not_null(q, SaveStore.last_error)
	assert_eq(q.park_name, "My Park")
	assert_eq(q.pending().size(), 1, "only the plain command with a text type stays")
	assert_eq(q.world.scenery_ids.size(), 0)


func test_the_writer_refuses_values_json_cannot_carry() -> void:
	assert_eq(SaveStore.find_bad_value({"a": [1, 2.5, "x", {"b": PackedInt32Array([1])}]}, ""), "")
	assert_true(SaveStore.find_bad_value({"a": [1, NAN]}, "").contains(".a[1]"))
	assert_true(SaveStore.find_bad_value({"g": {"pos": Vector3(1, 2, 3)}}, "").contains("Vector3"))
	assert_true(SaveStore.find_bad_value({"x": INF}, "").contains("not a finite number"))


func test_bad_slot_names_are_refused() -> void:
	var p: Park = F.park()
	for slot: String in ["", "../escape", "a/b", "UPPER", "x".repeat(SaveStore.MAX_SLOT_LENGTH + 1), "c:"]:
		assert_ne(SaveStore.save_park(p, slot), "", "refused: %s" % slot)
		assert_null(SaveStore.load_park(slot, F.library()))


## A park in a player's scenario with the longest name: its id and its
## three autosaves all fit, it continues from the newest, and it deletes.
func test_the_longest_scenario_name_saves_autosaves_and_deletes() -> void:
	var slot: String = "test_" + "l".repeat(ScenarioStore.MAX_SLOT - 5)
	assert_true(ScenarioStore.good_slot(slot), "the longest scenario slot")
	var key: String = ScenarioStore.id_of(slot)
	var names: PackedStringArray = [key]
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		names.append("%s_auto%d" % [key, i + 1])
	var p: Park = F.park()
	p.park_name = "Long"
	assert_eq(SaveStore.save_park(p, key), "", "the save")
	for i: int in SaveStore.AUTOSAVE_SLOTS + 1:
		p.clock.tick += SimClock.TICKS_PER_DAY
		assert_eq(SaveStore.autosave(p, key), "", "autosave %d" % (i + 1))
	for name: String in names:
		assert_true(SaveStore.has_park(name), name)
	var newest: Dictionary = {}
	for entry: Dictionary in SaveStore.list_parks():
		if names.has(str(entry["slot"])):
			newest = entry
			break
	assert_false(newest.is_empty(), "listed")
	var again: Park = SaveStore.load_park(str(newest.get("slot", "")), F.library())
	assert_not_null(again, SaveStore.last_error)
	if again != null:
		assert_eq(again.clock.tick, p.clock.tick, "continues from the newest")
	for name: String in names:
		SaveStore.delete_park(name)
		assert_false(SaveStore.has_park(name), "deleted: %s" % name)


func test_list_autosave_and_delete() -> void:
	var p: Park = F.park()
	p.park_name = "Alpha"
	assert_eq(SaveStore.save_park(p, "test_save_a"), "")
	p.park_name = "Beta"
	p.clock.tick = SimClock.TICKS_PER_MONTH + 2 * SimClock.TICKS_PER_DAY
	assert_eq(SaveStore.save_park(p, "test_save_b"), "")
	var listed: Array[Dictionary] = _mine(SaveStore.list_parks())
	assert_eq(listed.size(), 2)
	assert_eq(listed[0]["slot"], "test_save_b", "newest first")
	assert_eq(listed[0]["park_name"], "Beta")
	assert_eq(listed[0]["date_text"], "Day 3 of April, Year 1")
	for i: int in 4:
		assert_eq(SaveStore.autosave(p, "test_auto"), "")
	assert_true(SaveStore.has_park("test_auto_auto1") and SaveStore.has_park("test_auto_auto3"))
	var autos: Array[Dictionary] = []
	for entry: Dictionary in SaveStore.list_parks():
		if str(entry["slot"]).begins_with("test_auto"):
			autos.append(entry)
	assert_eq(autos.size(), 3, "three rotating slots")
	assert_eq(autos[0]["slot"], "test_auto_auto1", "the fourth autosave overwrote the oldest")
	SaveStore.delete_park("test_save_a")
	assert_false(SaveStore.has_park("test_save_a"))


func test_settings_round_trip_and_cleaning() -> void:
	SaveStore.save_settings({"music": 80, "text_scale": 1.25, "reduce_motion": true, "lang": "en", "bad": Vector2(1, 2), "": 1, "list": [1, "a"]})
	var s: Dictionary = SaveStore.load_settings()
	assert_eq(s, {"music": 80, "text_scale": 1.25, "reduce_motion": true, "lang": "en", "list": [1, "a"]})
	assert_eq(typeof(s["music"]), TYPE_INT, "whole numbers come back as int")
	_write(SaveStore.settings_path(), "not json")
	assert_eq(SaveStore.load_settings(), {})


func _mine(list: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in list:
		if str(entry["slot"]).begins_with("test_save"):
			out.append(entry)
	return out


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_a_newer_main_file_is_never_pushed_out_by_the_backup() -> void:
	var p: Park = _busy_park()
	SaveStore.save_park(p, "test_save_a")
	p.tick()
	SaveStore.save_park(p, "test_save_a")
	var path: String = SaveStore.parks_dir().path_join("test_save_a.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data["format"] = SaveStore.FORMAT + 1
	var newer: String = JSON.stringify(data)
	_write(path, newer)
	var meta_path: String = SaveStore.parks_dir().path_join("test_save_a.meta.json")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	meta["format"] = SaveStore.FORMAT + 1
	_write(meta_path, JSON.stringify(meta))
	assert_null(SaveStore.load_park("test_save_a", F.library()), "no fall back to the backup")
	assert_true(SaveStore.last_error.contains("newer version"), SaveStore.last_error)
	assert_ne(SaveStore.save_park(p, "test_save_a"), "", "saving over it is refused")
	assert_eq(FileAccess.get_file_as_string(path), newer, "the newer file is untouched")


func test_odd_meta_files_do_not_break_listing_or_autosave() -> void:
	var p: Park = F.park()
	assert_eq(SaveStore.autosave(p, "test_auto"), "")
	_write(SaveStore.parks_dir().path_join("test_auto_auto1.meta.json"), "{\"seq\": [1, 2]}")
	assert_eq(SaveStore.autosave(p, "test_auto"), "")
	SaveStore.save_park(p, "test_save_b")
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("test_save_b.meta.json"))
	var found: bool = false
	for entry: Dictionary in SaveStore.list_parks():
		found = found or entry["slot"] == "test_save_b"
	assert_true(found, "a park with no meta file is still listed")


func test_the_writer_refuses_number_keys() -> void:
	assert_true(SaveStore.find_bad_value({"rides": {3: 1}}, "").contains("not text"))


func test_tests_and_tools_never_touch_the_game_s_own_saves() -> void:
	assert_false(SaveStore.is_exported(), "the test runner is not an exported game")
	assert_true(SaveStore.parks_dir().begins_with("user://dev/"), SaveStore.parks_dir())
	assert_true(SaveStore.settings_path().begins_with("user://dev/"), SaveStore.settings_path())
	assert_eq(SaveStore.PARKS_DIR, SaveStore.parks_dir(), "the old name follows")
	assert_eq(SaveStore.SETTINGS_PATH, SaveStore.settings_path())
	assert_eq(SaveStore.GAME_PARKS_DIR, "user://parks", "the exported game keeps its paths")
	assert_eq(SaveStore.GAME_SETTINGS_PATH, "user://settings.json")
	var p: Park = F.park()
	assert_eq(SaveStore.save_park(p, "test_save_a"), "")
	assert_true(FileAccess.file_exists(SaveStore.parks_dir().path_join("test_save_a.json")), "the save went under user://dev/")


## A save whose meta file is missing is listed with what the save holds, in
## its place by age, never skipped.
func test_a_save_without_its_meta_file_is_still_listed() -> void:
	var p: Park = F.park()
	p.park_name = "Older"
	assert_eq(SaveStore.save_park(p, "test_save_b"), "")
	p.park_name = "Newer"
	p.clock.tick = SimClock.TICKS_PER_MONTH + 4 * SimClock.TICKS_PER_DAY
	p.finance.add(p, "L01", 12345)
	assert_eq(SaveStore.save_park(p, "test_save_a"), "")
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("test_save_a.meta.json"))
	var listed: Array[Dictionary] = _mine(SaveStore.list_parks())
	assert_eq(listed.size(), 2, "both listed")
	if listed.size() != 2:
		return
	assert_eq(listed[0]["slot"], "test_save_a", "still the newest")
	assert_eq(listed[0]["park_name"], "Newer")
	assert_eq(listed[0]["scenario"], p.scenario.def.id if p.scenario.def != null else "")
	assert_eq(listed[0]["date_text"], "Day 5 of April, Year 1")
	assert_eq(int(listed[0]["cash"]), p.finance.cash)
	assert_not_null(SaveStore.load_park("test_save_a", F.library()), "and it loads")


## The meta write fails (a folder where its temp file goes, as on a full
## device): the park is saved, the old meta file goes, and the list shows
## the new save from the save itself.
func test_a_failed_meta_write_leaves_no_old_details() -> void:
	var p: Park = F.park()
	p.park_name = "Alpha"
	assert_eq(SaveStore.save_park(p, "test_save_a"), "")
	var blocker: String = SaveStore.parks_dir().path_join("test_save_a.meta.json.tmp")
	DirAccess.make_dir_recursive_absolute(blocker)
	p.park_name = "Beta"
	assert_eq(SaveStore.save_park(p, "test_save_a"), "", "the park itself is saved")
	DirAccess.remove_absolute(blocker)
	assert_false(FileAccess.file_exists(SaveStore.parks_dir().path_join("test_save_a.meta.json")), "no old meta file")
	var listed: Array[Dictionary] = _mine(SaveStore.list_parks())
	assert_eq(listed.size(), 1)
	if listed.size() == 1:
		assert_eq(listed[0]["park_name"], "Beta", "the new save's details")


func test_the_timing_folder_is_refused_for_a_bad_name() -> void:
	var before: String = SaveStore.parks_dir()
	assert_false(SaveStore.use_bench_folder("../parks"))
	assert_false(SaveStore.use_bench_folder(""))
	assert_eq(SaveStore.parks_dir(), before, "nothing moved")
	assert_false(before.begins_with(SaveStore.GAME_PARKS_DIR))
