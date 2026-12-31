# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The checked write (review 2026-12-24-save): a short write on a full device
## is caught and the old files stay; a cut off file never pushes the backup
## out; a park left only as its .bak is still listed; a meta file older than
## its park file gives way to the park file.

const SLOT: String = "test_writes_a"
static var CAMPAIGN: String = SaveStore.settings_path().get_base_dir().path_join("campaign_writes_test.json")

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func before_each() -> void:
	_clean()


func after_each() -> void:
	SaveStore.test_write_cap = -1
	CampaignProgress.path_override = ""
	_clean()


func _clean() -> void:
	SaveStore.delete_park(SLOT)
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		SaveStore.delete_park("test_writes_key_auto%d" % (i + 1))
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(CAMPAIGN + suffix):
			DirAccess.remove_absolute(CAMPAIGN + suffix)
		var loose: String = SaveStore.parks_dir().path_join("writes_test.json") + suffix
		if FileAccess.file_exists(loose):
			DirAccess.remove_absolute(loose)
	# The numbers are read from the files again, so a tampered number at the
	# top in one test never reaches the next test or file of the same run.
	SaveStore._top_seq = -1


func _park(cash: int = 0) -> Park:
	var p: Park = Park.new(_defs(), 4)
	p.scenario.start(p, _defs().scenario("clover_meadow_slice"))
	if cash != 0:
		p.finance.cash = cash
	return p


func _text(suffix: String) -> String:
	var path: String = SaveStore.parks_dir().path_join(SLOT + suffix)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _put(suffix: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join(SLOT + suffix), FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_a_short_write_is_caught_and_both_files_stay_good() -> void:
	assert_eq(SaveStore.save_park(_park(111100), SLOT), "")
	assert_eq(SaveStore.save_park(_park(222200), SLOT), "")
	var main: String = _text(".json")
	var bak: String = _text(".json.bak")
	assert_true(main.length() > 1000 and bak.length() > 1000)
	# A full phone: every write stores only half, and nothing says so.
	SaveStore.test_write_cap = main.length() / 2
	for pause: int in 2:
		var problem: String = SaveStore.save_park(_park(333300 + pause), SLOT)
		assert_true(problem.contains("full"), "save %d: %s" % [pause, problem])
	SaveStore.test_write_cap = -1
	assert_true(_text(".json") == main, "the main file is untouched")
	assert_true(_text(".json.bak") == bak, "the backup is untouched")
	assert_eq(_text(".json.tmp"), "", "no temp file is left")
	var back: Park = SaveStore.load_park(SLOT, _defs())
	assert_not_null(back, SaveStore.last_error)
	if back != null:
		assert_eq(back.finance.cash, 222200)


func test_a_cut_off_main_file_never_replaces_the_backup() -> void:
	assert_eq(SaveStore.save_park(_park(111100), SLOT), "")
	assert_eq(SaveStore.save_park(_park(222200), SLOT), "")
	var bak: String = _text(".json.bak")
	var main: String = _text(".json")
	# A cut off main file, as a short write that was missed would leave.
	_put(".json", main.left(main.length() / 2))
	assert_false(SaveStore._reads_whole(SaveStore.parks_dir().path_join(SLOT + ".json")))
	assert_eq(SaveStore.save_park(_park(333300), SLOT), "")
	assert_true(_text(".json.bak") == bak, "the good backup stays")
	assert_true(SaveStore._reads_whole(SaveStore.parks_dir().path_join(SLOT + ".json")))
	var back: Park = SaveStore.load_park(SLOT, _defs())
	assert_not_null(back, SaveStore.last_error)
	if back != null:
		assert_eq(back.finance.cash, 333300)


func test_every_file_the_game_writes_takes_the_check() -> void:
	SaveStore.make_dirs()
	var path: String = SaveStore.parks_dir().path_join("writes_test.json")
	assert_eq(SaveStore.write_text_file(path, "{\"a\": 1}", true), "")
	SaveStore.test_write_cap = 3
	assert_eq(SaveStore.write_text_file(path, "{\"a\": 2}", true), "full")
	assert_eq(SaveStore.write_text_file(path, "{\"a\": 3}", false), "full", "a meta or settings file too")
	assert_eq(FileAccess.get_file_as_string(path), "{\"a\": 1}")
	assert_false(FileAccess.file_exists(path + ".tmp"))
	# The campaign record.
	SaveStore.test_write_cap = -1
	CampaignProgress.path_override = CAMPAIGN
	var progress: CampaignProgress = CampaignProgress.load_file()
	assert_true(progress.record_win("clover_meadow_slice", 2, 4, 14, 1234500, 5))
	assert_eq(progress.save_file(), "")
	var kept: String = FileAccess.get_file_as_string(CAMPAIGN)
	SaveStore.test_write_cap = 10
	assert_true(progress.record_win("s02_brookside_commons", 2, 4, 14, 500000, 3))
	assert_true(progress.save_file().contains("full"))
	assert_eq(FileAccess.get_file_as_string(CAMPAIGN), kept)
	# A park's meta file: the park file goes first and fails first, so a
	# short write leaves the old pair together.
	SaveStore.test_write_cap = -1
	assert_eq(SaveStore.save_park(_park(111100), SLOT), "")
	var meta: String = _text(".meta.json")
	SaveStore.test_write_cap = meta.length() / 2
	assert_true(SaveStore.save_park(_park(222200), SLOT).contains("full"))
	assert_true(_text(".meta.json") == meta)


func test_a_park_left_only_as_its_backup_is_listed_and_counted() -> void:
	assert_eq(SaveStore.save_park(_park(111100), SLOT), "")
	var seq: int = int(SaveStore._entry(SLOT)["seq"])
	# Stopped between the two renames: only the .bak is left.
	DirAccess.rename_absolute(SaveStore.parks_dir().path_join(SLOT + ".json"), SaveStore.parks_dir().path_join(SLOT + ".json.bak"))
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join(SLOT + ".meta.json"))
	var found: bool = false
	for entry: Dictionary in SaveStore.list_parks():
		if str(entry["slot"]) == SLOT:
			found = true
			assert_eq(int(entry["cash"]), 111100)
	assert_true(found, "the park shows in the list")
	# Read again as on the next start.
	SaveStore._top_seq = -1
	assert_true(SaveStore._next_seq() > seq, "and counts for the order")
	assert_not_null(SaveStore.load_park(SLOT, _defs()), SaveStore.last_error)


func test_a_meta_file_older_than_its_park_file_gives_way() -> void:
	assert_eq(SaveStore.save_park(_park(111100), SLOT), "")
	var old_meta: String = _text(".meta.json")
	assert_eq(int(SaveStore._entry(SLOT)["cash"]), 111100)
	assert_eq(SaveStore.save_park(_park(222200), SLOT), "")
	# The app stopped after the park file and before its meta file: the
	# old meta file stays, older than the park file.
	_put(".meta.json", old_meta)
	OS.delay_msec(1100)
	var main: String = _text(".json")
	SaveStore._forget(SLOT)
	_put(".json", main)
	assert_eq(int(SaveStore._entry(SLOT)["cash"]), 222200, "the park file says what it is")
	# The usual order, meta file last, reads the meta file.
	assert_eq(SaveStore.save_park(_park(333300), SLOT), "")
	assert_eq(int(SaveStore._entry(SLOT)["cash"]), 333300)


func test_the_speed_goes_into_the_meta_file_and_the_list() -> void:
	assert_eq(SaveStore.save_park(_park(), SLOT, {"speed": 4}), "")
	assert_eq(int(SaveStore._entry(SLOT)["speed"]), 4)
	assert_true(_text(".meta.json").contains("\"speed\""))
	# A save without it, or with a bad one, lists speed 1.
	assert_eq(SaveStore.save_park(_park(), SLOT), "")
	assert_eq(int(SaveStore._entry(SLOT)["speed"]), 1)
	for bad: Variant in [5, -1, 2.5, "3", null]:
		assert_eq(SaveStore.save_park(_park(), SLOT, {"speed": bad}), "")
		assert_eq(int(SaveStore._entry(SLOT)["speed"]), 1, "speed %s" % str(bad))
	# A tampered meta file the same.
	_put(".meta.json", _text(".meta.json").replace("\"seq\"", "\"speed\": 99, \"seq\""))
	assert_eq(int(SaveStore._entry(SLOT)["speed"]), 1)
	# Speed 0 (paused) is kept, and the autosaves carry it too.
	assert_eq(SaveStore.save_park(_park(), SLOT, {"speed": 0.0}), "")
	assert_eq(int(SaveStore._entry(SLOT)["speed"]), 0)
	var job: SaveJob = SaveStore.autosave_background(_park(), "test_writes_key", {"speed": 2})
	assert_eq(job.wait(), "")
	assert_eq(int(SaveStore._entry(job.slot)["speed"]), 2)
	assert_eq(SaveStore.autosave(_park(), "test_writes_key", {"speed": 3}), "")
	var found: int = 0
	for entry: Dictionary in SaveStore.list_parks():
		if str(entry["slot"]).begins_with("test_writes_key_auto"):
			found += 1
			assert_true(int(entry["speed"]) == 2 or int(entry["speed"]) == 3)
	assert_eq(found, 2)
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		SaveStore.delete_park("test_writes_key_auto%d" % (i + 1))


func test_a_meta_file_at_the_top_never_pushes_later_saves_to_the_bottom() -> void:
	assert_eq(SaveStore.save_park(_park(), SLOT), "")
	_put(".meta.json", _text(".meta.json").replace("\"seq\"", "\"seq_was\"").replace("{", "{\"seq\": 1000000000000, ", ))
	assert_eq(int(SaveStore._entry(SLOT)["seq"]), SaveStore.MAX_SEQ)
	# The game finds the tampered file when it starts.
	SaveStore._top_seq = -1
	var job: SaveJob = SaveStore.autosave_background(_park(), "test_writes_key")
	assert_eq(job.wait(), "")
	assert_eq(int(SaveStore._entry(job.slot)["seq"]), SaveStore.MAX_SEQ, "the next save reads back at the top, not as 0")
	assert_eq(SaveStore._next_seq(), SaveStore.MAX_SEQ)
