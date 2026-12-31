# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Continue tries older saves of the scenario when the newest will not load,
## says which one it opened, and Start over says what it deletes.

const BAD: String = "zz_ui_bad"
const GOOD: String = "zz_ui_good"

var shell: UiAppShell
var defs: DefLibrary


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	defs = DefLoader.new().load_all()
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = defs
	shell._setup(false)
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	assert_eq(SaveStore.save_park(park, GOOD), "")
	assert_eq(SaveStore.save_park(park, BAD), "")
	# Wreck the newest save and its backup.
	for suffix: String in [".json", ".json.bak"]:
		var path: String = SaveStore.parks_dir().path_join(BAD + suffix)
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		file.store_string("{ not a park")
		file.close()


func after_each() -> void:
	SaveStore.delete_park(BAD)
	SaveStore.delete_park(GOOD)
	shell.free()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


func _entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"slot": BAD, "scenario": "clover_meadow_slice", "date_text": "Year 1, May"},
		{"slot": "zz_ui_other", "scenario": "sandbox_meadow", "date_text": "Year 1, April"},
		{"slot": GOOD, "scenario": "clover_meadow_slice", "date_text": "Year 1, April"},
	]
	return out


func test_the_order_is_newest_first_and_stays_in_one_scenario() -> void:
	var order: Array[Dictionary] = UiAppShell.continue_order(BAD, _entries())
	assert_eq(order.size(), 2)
	assert_eq(str(order[0]["slot"]), BAD)
	assert_eq(str(order[1]["slot"]), GOOD, "another scenario's save is skipped")
	assert_eq(UiAppShell.continue_order(GOOD, _entries()).size(), 1)
	assert_eq(UiAppShell.continue_order("zz_unlisted", _entries()).size(), 1)


func test_a_broken_newest_save_opens_the_older_one_and_says_so() -> void:
	shell.continue_from(UiAppShell.continue_order(BAD, _entries()))
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK, "a park opened")
	assert_not_null(shell.park_screen)
	assert_not_null(shell.park_screen.park, "it is the older save")
	assert_true(shell._unreadable.has(BAD), "the bad file is remembered")
	assert_false(shell._unreadable.has(GOOD))


func test_when_every_save_fails_the_start_screen_comes_back() -> void:
	var only_bad: Array[Dictionary] = [{"slot": BAD, "scenario": "clover_meadow_slice"}]
	shell.continue_from(only_bad)
	assert_eq(shell.screen_id, UiAppShell.Screen.START)
	assert_null(shell.park_screen)


func test_start_over_says_what_it_deletes() -> void:
	var entries: Array[Dictionary] = _entries()
	var saved: Array[Dictionary] = [entries[0], entries[2]]
	var text: String = shell.start_over_text("clover_meadow_slice", saved)
	assert_true(text.contains("1 older"), text)
	shell._unreadable[BAD] = int(saved[0].get("seq", 0))
	text = shell.start_over_text("clover_meadow_slice", saved)
	assert_true(text.contains("1 of the saved files could not be read"), text)
	# The file was saved again cleanly: its seq moved on, so it is not unreadable.
	var fresh: Array[Dictionary] = [saved[0].duplicate(), saved[1]]
	fresh[0]["seq"] = int(saved[0].get("seq", 0)) + 1
	assert_false(shell.start_over_text("clover_meadow_slice", fresh).contains("could not be read"))
	var single: Array[Dictionary] = [entries[0]]
	assert_false(shell.start_over_text("clover_meadow_slice", single).contains("older"))
