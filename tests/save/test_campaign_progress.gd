# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The campaign record: wins and best results as checked JSON, written through a
## temp file, never trusting what it reads, never removing a win.

static var TEST_PATH: String = SaveStore.settings_path().get_base_dir().path_join("campaign_test.json")


func before_each() -> void:
	CampaignProgress.path_override = TEST_PATH
	_clean()


func after_each() -> void:
	_clean()
	CampaignProgress.path_override = ""


func _clean() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(TEST_PATH + suffix):
			DirAccess.remove_absolute(TEST_PATH + suffix)


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_no_file_gives_an_empty_record() -> void:
	var progress: CampaignProgress = CampaignProgress.load_file()
	assert_eq(progress.won_count(), 0)
	assert_false(progress.is_won("clover_meadow_slice"))
	assert_false(progress.from_newer_game)


func test_the_real_path_is_beside_the_settings() -> void:
	CampaignProgress.path_override = ""
	assert_eq(CampaignProgress.path().get_base_dir(), SaveStore.settings_path().get_base_dir())
	assert_true(CampaignProgress.path().ends_with("campaign.json"))
	CampaignProgress.path_override = TEST_PATH


func test_a_win_is_saved_and_read_back() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	assert_true(progress.record_win("clover_meadow_slice", 2, 4, 14, 1234500, 5))
	assert_eq(progress.save_file(), "")
	var loaded: CampaignProgress = CampaignProgress.load_file()
	assert_true(loaded.is_won("clover_meadow_slice"))
	var item: Dictionary = loaded.entry("clover_meadow_slice")
	assert_eq(int(item["year"]), 2)
	assert_eq(int(item["month"]), 4)
	assert_eq(int(item["months"]), 14)
	assert_eq(int(item["value"]), 1234500)
	assert_eq(int(item["milestones"]), 5)
	assert_false(loaded.is_won("s02_brookside_commons"))


func test_a_better_win_replaces_a_worse_one_and_never_the_other_way() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	assert_true(progress.record_win("s02_brookside_commons", 2, 4, 14, 500000, 3))
	assert_false(progress.record_win("s02_brookside_commons", 3, 1, 20, 400000, 3), "a lower value changes nothing")
	assert_eq(int(progress.entry("s02_brookside_commons")["value"]), 500000)
	assert_true(progress.record_win("s02_brookside_commons", 2, 0, 10, 500000, 3), "the same value in fewer months is better")
	assert_eq(int(progress.entry("s02_brookside_commons")["months"]), 10)
	assert_true(progress.record_win("s02_brookside_commons", 5, 5, 30, 900000, 5))
	assert_eq(int(progress.entry("s02_brookside_commons")["value"]), 900000)
	assert_true(progress.is_won("s02_brookside_commons"))


func test_milestones_alone_never_make_a_win_and_never_remove_one() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	assert_true(progress.record_milestones("s03_pinecone_hollow", 2))
	assert_false(progress.is_won("s03_pinecone_hollow"))
	assert_false(progress.record_milestones("s03_pinecone_hollow", 1), "fewer does not lower it")
	assert_true(progress.record_win("s03_pinecone_hollow", 1, 9, 9, 100, 4))
	assert_true(progress.record_milestones("s03_pinecone_hollow", 5))
	assert_true(progress.is_won("s03_pinecone_hollow"), "milestones never touch a win")
	assert_eq(int(progress.entry("s03_pinecone_hollow")["milestones"]), 5)


func test_bad_numbers_and_ids_are_refused() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	assert_false(progress.record_win("", 1, 0, 0, 0, 0))
	assert_false(progress.record_win("Has Capitals", 1, 0, 0, 0, 0))
	assert_false(progress.record_win("../escape", 1, 0, 0, 0, 0))
	assert_false(progress.record_win("a".repeat(41), 1, 0, 0, 0, 0))
	assert_false(progress.record_win("ok_id", 0, 0, 0, 0, 0), "year 0")
	assert_false(progress.record_win("ok_id", 1, 12, 0, 0, 0), "month 12")
	assert_false(progress.record_win("ok_id", 1, 0, -1, 0, 0), "negative months")
	assert_false(progress.record_win("ok_id", 1, 0, 0, CampaignProgress.MAX_VALUE + 1, 0), "value over the ceiling")
	assert_false(progress.record_milestones("ok_id", 0))
	assert_false(progress.record_milestones("ok_id", 65))
	assert_eq(progress.entries.size(), 0)


func test_unreadable_text_gives_nothing() -> void:
	for text: String in ["", "not json", "[1, 2]", "42", "{\"format\": \"x\"}", "{\"scenarios\": {}}", "{\"format\": 1.5}", "{\"format\": 0}"]:
		assert_null(CampaignProgress.parse(text), "'%s' is refused" % text)
	_write(TEST_PATH, "{ broken")
	assert_eq(CampaignProgress.load_file().won_count(), 0, "a broken file loads as empty")


func test_every_field_is_checked_on_load() -> void:
	var text: String = JSON.stringify({
		"format": 1,
		"scenarios": {
			"good": {"won": true, "year": 3, "month": 7, "months": 20, "value": 700, "milestones": 4},
			"wrong_types": {"won": "yes", "year": "3", "milestones": "many"},
			"wild_numbers": {"won": true, "year": 99999999, "month": 40, "months": -5, "value": 1e30, "milestones": 9999},
			"nested": {"won": true, "year": [1], "month": {"x": 1}},
			"not_a_dict": 7,
			"BAD ID": {"won": true},
			"../x": {"won": true},
			"empty": {},
		},
	})
	var progress: CampaignProgress = CampaignProgress.parse(text)
	assert_not_null(progress)
	assert_eq(int(progress.entry("good")["month"]), 7)
	assert_false(progress.is_won("wrong_types"), "a text 'yes' is not true")
	assert_false(progress.entries.has("wrong_types"), "nothing in it was usable")
	assert_true(progress.is_won("wild_numbers"), "the win stays, the bad numbers fall back")
	var wild: Dictionary = progress.entry("wild_numbers")
	assert_eq(int(wild["year"]), 1)
	assert_eq(int(wild["month"]), 0)
	assert_eq(int(wild["months"]), 0)
	assert_eq(int(wild["value"]), 0)
	assert_eq(int(wild["milestones"]), 0)
	assert_true(progress.is_won("nested"))
	assert_eq(int(progress.entry("nested")["year"]), 1)
	assert_false(progress.entries.has("not_a_dict"))
	assert_false(progress.entries.has("BAD ID"))
	assert_false(progress.entries.has("../x"))
	assert_false(progress.entries.has("empty"))


func test_a_huge_list_is_cut_short() -> void:
	var list: Dictionary = {}
	for i: int in CampaignProgress.MAX_ENTRIES + 50:
		list["park_%03d" % i] = {"won": true}
	var progress: CampaignProgress = CampaignProgress.parse(JSON.stringify({"format": 1, "scenarios": list}))
	assert_eq(progress.entries.size(), CampaignProgress.MAX_ENTRIES)
	var full: CampaignProgress = CampaignProgress.new()
	for i: int in CampaignProgress.MAX_ENTRIES:
		assert_true(full.record_milestones("park_%03d" % i, 1))
	assert_false(full.record_win("one_more", 1, 0, 0, 0, 0), "no room for another")


func test_a_file_that_is_too_big_is_ignored() -> void:
	_write(TEST_PATH, " ".repeat(CampaignProgress.MAX_BYTES + 10))
	assert_eq(CampaignProgress.load_file().won_count(), 0)
	assert_null(CampaignProgress.parse(" ".repeat(CampaignProgress.MAX_BYTES + 10)))


func test_a_file_from_a_newer_game_is_left_alone() -> void:
	var newer: String = "{\"format\": 2, \"scenarios\": {\"clover_meadow_slice\": {\"won\": true}}, \"extra\": true}"
	_write(TEST_PATH, newer)
	var progress: CampaignProgress = CampaignProgress.load_file()
	assert_true(progress.from_newer_game)
	assert_false(progress.is_won("clover_meadow_slice"), "what it holds is not read")
	progress.record_win("clover_meadow_slice", 1, 0, 1, 5, 1)
	assert_ne(progress.save_file(), "", "saving says why it did not")
	assert_eq(FileAccess.get_file_as_string(TEST_PATH), newer, "the file is untouched")


func test_saving_goes_through_a_temp_file_and_keeps_a_backup() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	progress.record_win("clover_meadow_slice", 1, 2, 3, 400, 5)
	assert_eq(progress.save_file(), "")
	assert_false(FileAccess.file_exists(TEST_PATH + ".tmp"), "no temp file is left")
	assert_false(FileAccess.file_exists(TEST_PATH + ".bak"), "nothing to back up the first time")
	progress.record_win("s02_brookside_commons", 1, 5, 6, 700, 5)
	assert_eq(progress.save_file(), "")
	assert_true(FileAccess.file_exists(TEST_PATH + ".bak"), "the older file is kept")
	assert_false(FileAccess.file_exists(TEST_PATH + ".tmp"))
	var back: CampaignProgress = CampaignProgress.parse(FileAccess.get_file_as_string(TEST_PATH + ".bak"))
	assert_true(back.is_won("clover_meadow_slice"))
	assert_false(back.is_won("s02_brookside_commons"))


func test_a_broken_main_file_falls_back_to_the_backup() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	progress.record_win("clover_meadow_slice", 1, 2, 3, 400, 5)
	assert_eq(progress.save_file(), "")
	progress.record_win("s02_brookside_commons", 1, 5, 6, 700, 5)
	assert_eq(progress.save_file(), "")
	_write(TEST_PATH, "{ torn in half")
	var loaded: CampaignProgress = CampaignProgress.load_file()
	assert_true(loaded.is_won("clover_meadow_slice"), "the backup is read")
	assert_false(loaded.is_won("s02_brookside_commons"))


func test_a_leftover_temp_file_is_never_trusted() -> void:
	_write(TEST_PATH + ".tmp", JSON.stringify({"format": 1, "scenarios": {"clover_meadow_slice": {"won": true}}}))
	assert_eq(CampaignProgress.load_file().won_count(), 0)
	assert_false(FileAccess.file_exists(TEST_PATH + ".tmp"), "and it is cleared")


func test_the_saved_text_is_plain_sorted_json() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	progress.record_win("s02_brookside_commons", 1, 5, 6, 700, 5)
	progress.record_win("clover_meadow_slice", 1, 2, 3, 400, 5)
	progress.save_file()
	var text: String = FileAccess.get_file_as_string(TEST_PATH)
	assert_true(text.find("clover_meadow_slice") < text.find("s02_brookside_commons"), "ids in order")
	var json: JSON = JSON.new()
	assert_eq(json.parse(text), OK)
	assert_eq(int((json.data as Dictionary)["format"]), CampaignProgress.FORMAT)
