# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The save lists (UX 10.4a): Save as with a name, Load, delete. The rule above
## all others is tested here from every side: no save is deleted or written over
## without a question that names it, a refused write is said in words and loses
## nothing, and opening a park never costs the park that is open.

const KEY: String = "zz_sv_a"
const OTHER: String = "zz_sv_b"
const OPTIONS: Dictionary = {"size": 32, "terrain": "lake", "seed": 77, "money": true}

var defs: DefLibrary
var shell: UiAppShell
var made: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = true
	UiSettings.persist = false
	defs = DefLoader.new().load_all()
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = defs
	shell._setup(false)
	_wipe()


func after_each() -> void:
	_wipe()
	for node: Node in made:
		if is_instance_valid(node):
			node.free()
	made.clear()
	if is_instance_valid(shell):
		shell.free()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


## Every save these tests make, and the damage they do on purpose.
func _wipe() -> void:
	for mode: String in SaveStore.MODES:
		for n: int in range(1, SaveStore.MANUAL_SLOTS + 1):
			var slot: String = SaveStore.manual_slot(mode, n)
			DirAccess.remove_absolute(SaveStore.parks_dir().path_join(slot + ".json.tmp"))
			SaveStore.delete_park(slot)
	for key: String in [KEY, OTHER, KEY + "_2", "sandbox_custom", "sandbox_custom_2", "sandbox_custom_3"]:
		SaveStore.delete_park(key)
		for i: int in SaveStore.AUTOSAVE_SLOTS:
			SaveStore.delete_park("%s_auto%d" % [key, i + 1])


func _keep(node: Node) -> Node:
	made.append(node)
	return node


## A sandbox park saved as the main save of `key`, a few ticks in.
func _park(key: String, ticks: int = 0) -> Park:
	var park: Park = Park.new(defs, 5)
	park.save_key = key
	park.scenario.start(park, ScenarioDef.make_sandbox(OPTIONS))
	park.park_name = "Lake park"
	for i: int in ticks:
		park.tick()
	return park


func _file(slot: String) -> String:
	return FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(slot + ".json"))


func _list(kind: UiSaveList.Kind, park: Park = null, dirty: bool = true) -> UiSaveList:
	var list: UiSaveList = UiSaveList.new(kind, park, defs, dirty)
	_keep(list)
	return list


## The card on top of the list.
func _sub(list: UiSaveList) -> UiModal:
	return list._sub


func _name_sheet(list: UiSaveList) -> UiSaveNameSheet:
	return list._sub as UiSaveNameSheet


# Words ------------------------------------------------------------------------

func test_parks_in_progress_are_one_row_each_and_manual_saves_are_not_parks() -> void:
	var entries: Array[Dictionary] = [
		{"slot": "a_auto2", "kind": "autosave", "park_key": "a", "park_name": "Alpha", "date_text": "Day 2", "guests": 5, "scenario": "x"},
		{"slot": "manual_sandbox_1", "kind": "manual", "park_key": "a", "name": "Before the flood", "park_name": "Alpha", "date_text": "Day 1", "guests": 3, "scenario": "x"},
		{"slot": "a", "kind": "main", "park_key": "a", "park_name": "Alpha", "date_text": "Day 1", "guests": 3, "scenario": "x"},
		{"slot": "b", "kind": "main", "park_key": "b", "park_name": "Beta", "date_text": "Day 9", "guests": 1, "scenario": "x"},
		{"slot": "track_designer", "kind": "main", "park_key": "track_designer", "park_name": "Designer", "scenario": "track_designer"},
	]
	var parks: Array[Dictionary] = UiSaveWords.parks_in_progress(entries)
	assert_eq(parks.size(), 2, "Alpha and Beta, not the designer's field, not the named save")
	assert_eq(str(parks[0]["slot"]), "a_auto2", "newest first")
	assert_eq(int(parks[0]["count"]), 2, "its main save and its autosave")
	assert_eq(parks[0]["slots"], ["a_auto2", "a"])
	assert_eq(UiSaveWords.title(entries[1]), "Before the flood")
	assert_eq(UiSaveWords.title(entries[0]), "Alpha")


func test_a_question_names_the_save_with_its_park_and_date() -> void:
	var entry: Dictionary = {"slot": "manual_sandbox_2", "kind": "manual", "name": "Lake test", "park_name": "Hills sandbox 64", "date_text": "Day 3 of June, Year 1", "guests": 118}
	var text: String = UiSaveWords.replace_question(entry)
	assert_true(text.contains("\"Lake test\""), text)
	assert_true(text.contains("Hills sandbox 64"), text)
	assert_true(text.contains("Day 3 of June, Year 1"), text)
	assert_true(UiSaveWords.delete_save_question(entry).contains("Lake test"))
	var failed: String = UiSaveWords.save_failed("The park could not be saved: the device may be full.")
	assert_true(failed.contains("device may be full") and failed.ends_with("Your saves were not changed."), failed)


# Save as ----------------------------------------------------------------------

func test_new_save_asks_for_a_name_and_writes_the_first_free_place() -> void:
	var park: Park = _park(KEY, 40)
	var list: UiSaveList = _list(UiSaveList.Kind.SAVE, park)
	assert_eq(list.mode, "sandbox")
	var heard: Array = []
	list.saved.connect(func(slot: String, name_text: String) -> void: heard.append([slot, name_text]))
	assert_not_null(list.new_button)
	list.new_button.pressed.emit()
	var sheet: UiSaveNameSheet = _name_sheet(list)
	assert_not_null(sheet, "a name sheet opened")
	assert_eq(sheet.field.text, "Lake park", "it starts with the park's name")
	assert_false(SaveStore.has_park("manual_sandbox_1"), "nothing is written before the name is given")
	sheet.field.text = "  My   lake  "
	sheet.accept_button.pressed.emit()
	assert_true(SaveStore.has_park("manual_sandbox_1"))
	assert_eq(heard, [["manual_sandbox_1", "My lake"]])
	var entry: Dictionary = SaveStore.list_manual("sandbox")[0]
	assert_eq(str(entry["name"]), "My lake")
	assert_eq(str(entry["park_key"]), KEY, "it remembers the park it came from")
	var loaded: Park = SaveStore.load_park("manual_sandbox_1", defs)
	assert_not_null(loaded)
	assert_eq(loaded.clock.tick, 40)


func test_a_second_save_takes_the_next_place_and_the_first_stays() -> void:
	var park: Park = _park(KEY, 10)
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "First"), "")
	var before: String = _file("manual_sandbox_1")
	var list: UiSaveList = _list(UiSaveList.Kind.SAVE, park)
	list.new_button.pressed.emit()
	_name_sheet(list).field.text = "Second"
	_name_sheet(list).accept_button.pressed.emit()
	assert_true(SaveStore.has_park("manual_sandbox_2"))
	assert_eq(_file("manual_sandbox_1"), before, "the first save was not touched")


func test_replacing_a_save_asks_first_and_names_it() -> void:
	var old: Park = _park(KEY, 10)
	assert_eq(SaveStore.save_manual(old, "sandbox", 1, "Keep me"), "")
	var before: String = _file("manual_sandbox_1")
	var park: Park = _park(KEY, 400)
	var list: UiSaveList = _list(UiSaveList.Kind.SAVE, park)
	var row: Dictionary = list.rows[0]
	(row["replace"] as UiButton).pressed.emit()
	var card: UiConfirm = _sub(list) as UiConfirm
	assert_not_null(card, "a question comes first, not a name sheet or a write")
	assert_eq(_file("manual_sandbox_1"), before, "nothing is written yet")
	var shown: String = _all_text(card)
	assert_true(shown.contains("Keep me"), "it names the save: %s" % shown)
	assert_true(shown.contains("Lake park"), "and its park: %s" % shown)
	assert_true(shown.contains("Day"), "and its date: %s" % shown)
	# Keeping it changes nothing.
	card.cancel_button.pressed.emit()
	assert_eq(_file("manual_sandbox_1"), before, "Keep it keeps it")
	# Replacing goes on to the name, and only the name sheet's Save writes.
	list._sub = null
	(list.rows[0]["replace"] as UiButton).pressed.emit()
	var again: UiConfirm = _sub(list) as UiConfirm
	again.accept_button.pressed.emit()
	var sheet: UiSaveNameSheet = _name_sheet(list)
	assert_not_null(sheet)
	assert_eq(sheet.field.text, "Keep me", "the old name is the start")
	assert_eq(_file("manual_sandbox_1"), before, "still nothing written")
	sheet.accept_button.pressed.emit()
	assert_ne(_file("manual_sandbox_1"), before, "now it is replaced")
	assert_eq(SaveStore.load_park("manual_sandbox_1", defs).clock.tick, 400)


func test_all_places_used_means_replace_only() -> void:
	var park: Park = _park(KEY, 5)
	for n: int in range(1, SaveStore.MANUAL_SLOTS + 1):
		assert_eq(SaveStore.save_manual(park, "sandbox", n, "Save %d" % n), "")
	var list: UiSaveList = _list(UiSaveList.Kind.SAVE, park)
	assert_null(list.new_button, "no free place")
	assert_eq(list.rows.size(), SaveStore.MANUAL_SLOTS)
	assert_true(_all_text(list.list_box).contains("All 10 places are used"))


func test_the_two_modes_keep_their_own_ten_places() -> void:
	var sandbox: Park = _park(KEY, 5)
	var campaign: Park = Park.new(defs, 5)
	campaign.scenario.start(campaign, defs.scenario("clover_meadow_slice"))
	assert_eq(SaveStore.mode_of(campaign), "campaign")
	var list: UiSaveList = _list(UiSaveList.Kind.SAVE, campaign)
	assert_eq(list.mode, "campaign")
	list.new_button.pressed.emit()
	_name_sheet(list).accept_button.pressed.emit()
	assert_true(SaveStore.has_park("manual_campaign_1"))
	assert_false(SaveStore.has_park("manual_sandbox_1"))
	assert_eq(_list(UiSaveList.Kind.SAVE, sandbox).mode, "sandbox")
	SaveStore.delete_park("manual_campaign_1")


func test_a_refused_write_is_said_in_words_and_loses_nothing() -> void:
	var old: Park = _park(KEY, 10)
	assert_eq(SaveStore.save_manual(old, "sandbox", 1, "Precious"), "")
	var before: String = _file("manual_sandbox_1")
	# The device will not take the temp file: a folder sits where it goes.
	DirAccess.make_dir_recursive_absolute(SaveStore.parks_dir().path_join("manual_sandbox_1.json.tmp"))
	DirAccess.make_dir_recursive_absolute(SaveStore.parks_dir().path_join("manual_sandbox_2.json.tmp"))
	var park: Park = _park(KEY, 300)
	var list: UiSaveList = _list(UiSaveList.Kind.SAVE, park)
	# 1. Over a used place.
	(list.rows[0]["replace"] as UiButton).pressed.emit()
	(_sub(list) as UiConfirm).accept_button.pressed.emit()
	var sheet: UiSaveNameSheet = _name_sheet(list)
	sheet.accept_button.pressed.emit()
	assert_true(sheet._problem.visible, "the sheet says what happened")
	assert_true(sheet._problem.text.contains("device"), sheet._problem.text)
	assert_true(sheet._problem.text.contains("Your saves were not changed."), sheet._problem.text)
	assert_false(sheet.is_queued_for_deletion(), "and stays open, so the player can try again")
	assert_eq(_file("manual_sandbox_1"), before, "the old save is exactly as it was")
	assert_eq(SaveStore.load_park("manual_sandbox_1", defs).clock.tick, 10, "and still loads")
	# 2. Into a free place.
	list._sub = null
	list.new_button.pressed.emit()
	var second: UiSaveNameSheet = _name_sheet(list)
	second.accept_button.pressed.emit()
	assert_true(second._problem.visible)
	assert_false(SaveStore.has_park("manual_sandbox_2"), "no half written save is left")
	# After the trouble is gone, the same sheet saves.
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("manual_sandbox_2.json.tmp"))
	second.accept_button.pressed.emit()
	assert_true(SaveStore.has_park("manual_sandbox_2"), "a second try works")
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join("manual_sandbox_1.json.tmp"))


func test_a_save_from_a_newer_game_is_never_written_over() -> void:
	var park: Park = _park(KEY, 5)
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "From later"), "")
	var path: String = SaveStore.parks_dir().path_join("manual_sandbox_1.meta.json")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{\"format\": 999, \"name\": \"From later\"}")
	file.close()
	var before: String = _file("manual_sandbox_1")
	var list: UiSaveList = _list(UiSaveList.Kind.SAVE, park)
	(list.rows[0]["replace"] as UiButton).pressed.emit()
	(_sub(list) as UiConfirm).accept_button.pressed.emit()
	var sheet: UiSaveNameSheet = _name_sheet(list)
	sheet.accept_button.pressed.emit()
	assert_true(sheet._problem.visible and sheet._problem.text.contains("newer version"), sheet._problem.text)
	assert_eq(_file("manual_sandbox_1"), before)


# Load and delete --------------------------------------------------------------

func test_the_load_list_shows_parks_and_named_saves_and_nothing_else() -> void:
	var park: Park = _park(KEY, 5)
	assert_eq(SaveStore.save_park(park, KEY), "")
	assert_eq(SaveStore.autosave(park, KEY), "")
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "Named"), "")
	var field: Park = Park.new(defs, 1)
	field.scenario.start(field, defs.designer())
	assert_eq(SaveStore.save_park(field, ScenarioDef.DESIGNER_ID), "")
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD)
	assert_eq(list.rows.size(), 2, "one park in progress and one named save")
	assert_true(_all_text(list.list_box).contains("Parks in progress"))
	assert_true(_all_text(list.list_box).contains("Named"))
	assert_false(_all_text(list.list_box).contains("Track designer"), "the designer's field is not a park")
	SaveStore.delete_park(ScenarioDef.DESIGNER_ID)


func test_an_empty_list_says_so() -> void:
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD)
	assert_eq(list.rows.size(), 0)
	assert_not_null(list.empty_label)


func test_deleting_asks_first_and_names_the_save() -> void:
	var park: Park = _park(KEY, 5)
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "Doomed"), "")
	assert_eq(SaveStore.save_manual(park, "sandbox", 2, "Safe"), "")
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD)
	var doomed: Dictionary = {}
	for row: Dictionary in list.rows:
		if str(row["entry"]["slot"]) == "manual_sandbox_1":
			doomed = row
	(doomed["delete"] as UiButton).pressed.emit()
	var card: UiConfirm = _sub(list) as UiConfirm
	assert_not_null(card, "a question first")
	assert_true(SaveStore.has_park("manual_sandbox_1"), "nothing is deleted by the tap")
	assert_true(_all_text(card).contains("Doomed"), _all_text(card))
	assert_true(_all_text(card).contains("Lake park"), "and its park")
	card.cancel_button.pressed.emit()
	assert_true(SaveStore.has_park("manual_sandbox_1"), "Keep it keeps it")
	list._sub = null
	(doomed["delete"] as UiButton).pressed.emit()
	var changed: Array = [0]
	list.changed.connect(func() -> void: changed[0] += 1)
	(_sub(list) as UiConfirm).accept_button.pressed.emit()
	assert_false(SaveStore.has_park("manual_sandbox_1"), "Delete deletes")
	assert_true(SaveStore.has_park("manual_sandbox_2"), "the other save is untouched")
	assert_eq(changed[0], 1)
	assert_eq(list.rows.size(), 1, "the list was built again")


func test_deleting_a_park_takes_its_autosaves_and_leaves_the_named_saves() -> void:
	var park: Park = _park(KEY, 5)
	var other: Park = _park(OTHER, 9)
	assert_eq(SaveStore.save_park(park, KEY), "")
	assert_eq(SaveStore.autosave(park, KEY), "")
	assert_eq(SaveStore.autosave(park, KEY), "")
	assert_eq(SaveStore.save_park(other, OTHER), "")
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "Named"), "")
	var other_before: String = _file(OTHER)
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD)
	var row: Dictionary = {}
	for each: Dictionary in list.rows:
		if str(each["entry"].get("park_key", "")) == KEY and str(each["entry"]["kind"]) != "manual":
			row = each
	assert_false(row.is_empty())
	assert_eq(int(row["entry"]["count"]), 3)
	(row["delete"] as UiButton).pressed.emit()
	var card: UiConfirm = _sub(list) as UiConfirm
	assert_true(_all_text(card).contains("2 older saves"), _all_text(card))
	assert_true(SaveStore.has_park(KEY), "still there before the yes")
	card.accept_button.pressed.emit()
	assert_false(SaveStore.has_park(KEY))
	assert_false(SaveStore.has_park(KEY + "_auto1"))
	assert_false(SaveStore.has_park(KEY + "_auto2"))
	assert_true(SaveStore.has_park("manual_sandbox_1"), "a save the player named stays")
	assert_eq(_file(OTHER), other_before, "another park is untouched")


func test_the_open_park_cannot_be_deleted_from_the_list() -> void:
	var park: Park = _park(KEY, 5)
	assert_eq(SaveStore.save_park(park, KEY), "")
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD, park, false)
	assert_eq(list.rows.size(), 1)
	assert_null(list.rows[0]["delete"], "no Delete on the park you are playing")


func test_an_unreadable_save_is_said_and_nothing_opens() -> void:
	var park: Park = _park(KEY, 5)
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "Broken"), "")
	for suffix: String in [".json", ".json.bak"]:
		var file: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join("manual_sandbox_1" + suffix), FileAccess.WRITE)
		file.store_string("{ not a park")
		file.close()
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD)
	var asked: Array = [0]
	list.open_requested.connect(func(_slot: String, _first: bool) -> void: asked[0] += 1)
	(list.rows[0]["open"] as UiButton).pressed.emit()
	assert_eq(asked[0], 0, "nothing was opened")
	assert_true(list.problem_label.visible)
	assert_true(list.problem_label.text.contains("damaged"), list.problem_label.text)
	assert_true(list.problem_label.text.contains("Your other saves are fine."), list.problem_label.text)
	assert_true(SaveStore.has_park("manual_sandbox_1"), "and the file is not deleted")


func test_opening_with_no_park_open_just_opens() -> void:
	var park: Park = _park(KEY, 5)
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "Fine"), "")
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD)
	var got: Array = []
	list.open_requested.connect(func(slot: String, first: bool) -> void: got.append([slot, first]))
	(list.rows[0]["open"] as UiButton).pressed.emit()
	assert_eq(got, [["manual_sandbox_1", false]])


func test_opening_while_a_park_has_changes_asks_and_offers_to_save_first() -> void:
	var park: Park = _park(OTHER, 5)
	var saved: Park = _park(KEY, 5)
	assert_eq(SaveStore.save_manual(saved, "sandbox", 1, "Target"), "")
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD, park, true)
	var got: Array = []
	list.open_requested.connect(func(slot: String, first: bool) -> void: got.append([slot, first]))
	(list.rows[0]["open"] as UiButton).pressed.emit()
	var card: UiSaveOpenCard = _sub(list) as UiSaveOpenCard
	assert_not_null(card, "a question, not an open")
	assert_eq(got.size(), 0, "nothing opens before the answer")
	assert_true(_all_text(card).contains("Lake park") and _all_text(card).contains("Target"), _all_text(card))
	# Stay.
	card.cancel_button.pressed.emit()
	assert_eq(got.size(), 0)
	# Save, then open.
	list._sub = null
	(list.rows[0]["open"] as UiButton).pressed.emit()
	(_sub(list) as UiSaveOpenCard).save_button.pressed.emit()
	assert_eq(got, [["manual_sandbox_1", true]])
	# Open without saving is its own, plainly named choice.
	list._sub = null
	(list.rows[0]["open"] as UiButton).pressed.emit()
	(_sub(list) as UiSaveOpenCard).anyway_button.pressed.emit()
	assert_eq(got[1], ["manual_sandbox_1", false])


func test_a_park_with_nothing_new_opens_another_without_a_question() -> void:
	var park: Park = _park(OTHER, 5)
	var saved: Park = _park(KEY, 5)
	assert_eq(SaveStore.save_manual(saved, "sandbox", 1, "Target"), "")
	var list: UiSaveList = _list(UiSaveList.Kind.LOAD, park, false)
	var got: Array = []
	list.open_requested.connect(func(slot: String, first: bool) -> void: got.append([slot, first]))
	(list.rows[0]["open"] as UiButton).pressed.emit()
	assert_eq(got, [["manual_sandbox_1", false]])


func test_a_park_that_cannot_be_saved_gets_no_save_first_button() -> void:
	var card: UiSaveOpenCard = UiSaveOpenCard.new("x", false)
	_keep(card)
	assert_null(card.save_button)
	assert_not_null(card.anyway_button)


# The park screen: pause menu and opening a named save ---------------------------

func _park_screen() -> UiParkScreen:
	shell._begin_new("clover_meadow_slice")
	return shell.park_screen


func test_the_pause_menu_offers_save_as_and_load() -> void:
	var screen: UiParkScreen = _park_screen()
	screen.open_pause_menu()
	var words: PackedStringArray = PackedStringArray()
	for button: UiButton in _buttons(screen._pause_menu):
		words.append(button.label)
	assert_true(words.has("Save as") and words.has("Load"), str(words))
	screen.open_save_list(UiSaveList.Kind.SAVE)
	assert_true(screen.layers[screen.layers.size() - 1] is UiSaveList, "the list is a layer, so Back closes it")


func test_a_park_that_is_not_saved_by_the_game_has_no_save_as() -> void:
	var screen: UiParkScreen = _park_screen()
	screen.volatile = true
	screen.open_pause_menu()
	for button: UiButton in _buttons(screen._pause_menu):
		assert_false(button.label == "Save as" or button.label == "Load", button.label)
	var layers_before: int = screen.layers.size()
	screen.open_save_list(UiSaveList.Kind.LOAD)
	assert_eq(screen.layers.size(), layers_before, "and the list does not open")


func test_unsaved_changes_are_told_from_the_save() -> void:
	var screen: UiParkScreen = _park_screen()
	assert_false(screen.has_unsaved_changes(), "saved when it started")
	screen.park.tick()
	assert_true(screen.has_unsaved_changes(), "a tick since the save")
	assert_true(screen.save_now())
	assert_false(screen.has_unsaved_changes())


func test_save_as_from_the_pause_menu_writes_a_named_save() -> void:
	var screen: UiParkScreen = _park_screen()
	screen.open_save_list(UiSaveList.Kind.SAVE)
	var list: UiSaveList = screen.layers[screen.layers.size() - 1] as UiSaveList
	assert_eq(list.mode, "campaign")
	list.new_button.pressed.emit()
	(list._sub as UiSaveNameSheet).field.text = "Day one"
	(list._sub as UiSaveNameSheet).accept_button.pressed.emit()
	assert_true(SaveStore.has_park("manual_campaign_1"))
	SaveStore.delete_park("manual_campaign_1")
	SaveStore.delete_park("clover_meadow_slice")


func test_save_first_failing_keeps_the_park_and_opens_nothing() -> void:
	var screen: UiParkScreen = _park_screen()
	var opened: Array = [0]
	screen.load_requested.connect(func(_slot: String) -> void: opened[0] += 1)
	screen.park.tick()
	# The main save cannot be written: a folder sits where its temp file goes.
	var tmp: String = SaveStore.parks_dir().path_join(screen.save_key() + ".json.tmp")
	DirAccess.make_dir_recursive_absolute(tmp)
	screen.open_save_list(UiSaveList.Kind.LOAD)
	var list: UiSaveList = screen.layers[screen.layers.size() - 1] as UiSaveList
	list.open_requested.emit("anything", true)
	assert_eq(opened[0], 0, "nothing opened")
	assert_true(list.problem_label.visible and list.problem_label.text.contains("Nothing was opened"), list.problem_label.text)
	DirAccess.remove_absolute(tmp)
	list.open_requested.emit("anything", true)
	assert_eq(opened[0], 1, "with the trouble gone it goes on")
	SaveStore.delete_park("clover_meadow_slice")


func test_a_named_save_opens_as_its_own_park_when_its_park_still_exists() -> void:
	var park: Park = _park(KEY, 20)
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "Old day"), "")
	for i: int in 60:
		park.tick()
	assert_eq(SaveStore.save_park(park, KEY), "")
	var newer: String = _file(KEY)
	shell._open_slot_now("manual_sandbox_1")
	var screen: UiParkScreen = shell.park_screen
	assert_not_null(screen)
	var own: String = screen.park.save_key
	assert_ne(SaveStore.key_of(screen.park), KEY, "a key of its own")
	own = SaveStore.key_of(screen.park)
	assert_true(SaveStore.has_park(own), "it stands as a park in progress at once")
	assert_eq(screen.park.clock.tick, 20, "it is the old day")
	# Play, autosave, leave.
	screen.set_speed(0)
	for i: int in 30:
		screen.park.tick()
	assert_true(screen.autosave_now())
	assert_true(screen.save_now())
	assert_eq(_file(KEY), newer, "the newer park is exactly as it was")
	assert_eq(SaveStore.load_park(KEY, defs).clock.tick, 80)
	assert_eq(SaveStore.load_park(own, defs).clock.tick, 50)
	SaveStore.delete_park(own)
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		SaveStore.delete_park("%s_auto%d" % [own, i + 1])
	assert_true(SaveStore.has_park("manual_sandbox_1"), "and the named save is still there")


func test_a_named_save_keeps_its_key_when_its_park_is_gone() -> void:
	var park: Park = _park(KEY, 20)
	assert_eq(SaveStore.save_manual(park, "sandbox", 1, "Last copy"), "")
	assert_false(SaveStore.has_park(KEY))
	shell._open_slot_now("manual_sandbox_1")
	assert_eq(SaveStore.key_of(shell.park_screen.park), KEY)


# The sandbox on the shell -------------------------------------------------------

func test_a_new_sandbox_gets_its_own_key_and_never_replaces_the_first() -> void:
	shell._begin_sandbox(OPTIONS)
	var first: UiParkScreen = shell.park_screen
	assert_eq(first.park.save_key, "sandbox_custom")
	assert_true(first.park.scenario.def.sandbox)
	assert_eq(first.park.scenario.def.map_size, Vector2i(32, 32))
	assert_eq(SaveStore.mode_of(first.park), "sandbox")
	assert_true(SaveStore.has_park("sandbox_custom"), "saved at the start")
	var before: String = _file("sandbox_custom")
	shell._begin_sandbox({"size": 48, "terrain": "island", "seed": 5})
	assert_eq(shell.park_screen.park.save_key, "sandbox_custom_2")
	assert_eq(_file("sandbox_custom"), before, "the first park was not touched")
	var parks: Array[Dictionary] = UiSaveWords.parks_in_progress(shell.sandbox_entries())
	assert_eq(parks.size(), 2, "both show up as parks in progress")
	assert_eq(shell.sandbox_saved_count(), 2)
	# They load again with the choices they were made from.
	var loaded: Park = SaveStore.load_park("sandbox_custom", defs)
	assert_not_null(loaded)
	assert_eq(loaded.scenario.def.map_size, Vector2i(32, 32))
	assert_eq(loaded.scenario.def.sandbox_options, ScenarioDef.sandbox_choices(OPTIONS), "the choices came through as sandbox_choices gives them")


func test_the_sandbox_page_keeps_its_choices_when_it_is_built_again() -> void:
	shell.show_screen(UiAppShell.Screen.SANDBOX)
	var page: UiSandboxPage = shell.current as UiSandboxPage
	assert_not_null(page)
	page.pick("terrain", "island")
	var seed_now: int = int(page.choices["seed"])
	shell.show_screen(UiAppShell.Screen.SANDBOX)
	var again: UiSandboxPage = shell.current as UiSandboxPage
	assert_eq(str(again.choices["terrain"]), "island", "kept")
	assert_eq(int(again.choices["seed"]), seed_now, "and the same map")
	again.start_pressed.emit(again.choices)
	shell.show_screen(UiAppShell.Screen.SANDBOX)
	assert_eq(str((shell.current as UiSandboxPage).choices["terrain"]), "island", "the land choice stays after a start")


func test_the_mode_screen_offers_the_list_only_when_something_is_saved() -> void:
	var none: UiStartScreen = UiStartScreen.new([] as Array[Dictionary], {}, "")
	_keep(none)
	assert_null(none.saves_button)
	var entries: Array[Dictionary] = [
		{"slot": "a", "kind": "main", "park_key": "a", "park_name": "Alpha", "scenario": "x"},
		{"slot": "manual_sandbox_1", "kind": "manual", "park_key": "a", "park_name": "Alpha", "name": "N", "scenario": "x"},
	]
	var some: UiStartScreen = UiStartScreen.new(entries, {"x": "X"}, "")
	_keep(some)
	assert_not_null(some.saves_button)
	assert_true(some.saves_button.sub_label.contains("1 park in progress") and some.saves_button.sub_label.contains("1 you named"), some.saves_button.sub_label)
	var asked: Array = [0]
	some.saves_pressed.connect(func() -> void: asked[0] += 1)
	some.saves_button.pressed.emit()
	assert_eq(asked[0], 1)


# Helpers ----------------------------------------------------------------------

func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	_collect_buttons(node, out)
	return out


func _collect_buttons(node: Node, out: Array[UiButton]) -> void:
	if node is UiButton:
		out.append(node as UiButton)
	for child: Node in node.get_children():
		_collect_buttons(child, out)


## Every word shown under a node: labels and button words.
func _all_text(node: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	_collect_text(node, parts)
	return " ".join(parts)


func _collect_text(node: Node, out: PackedStringArray) -> void:
	if node is Label:
		out.append((node as Label).text)
	elif node is UiButton:
		out.append((node as UiButton).label)
	for child: Node in node.get_children():
		_collect_text(child, out)
