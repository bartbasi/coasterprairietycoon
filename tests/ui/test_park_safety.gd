# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Nothing a player made is lost without a question: Play on a player's own
## scenario asks before it replaces a park in progress, Try again works for it,
## old saves go only after the new park is saved, test play has no dead
## buttons, and Back waits while "Opening..." is up.

var shell: UiAppShell
var defs: DefLibrary
var slots: Array[String] = []
var saves: Array[String] = []
var blockers: Array[String] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = true
	UiSettings.persist = false
	UiOpening.busy = false
	defs = DefLoader.new().load_all()
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = defs
	shell._setup(false)


func after_each() -> void:
	_unblock()
	for slot: String in saves:
		SaveStore.delete_park(slot)
	saves.clear()
	for slot: String in slots:
		ScenarioStore.delete_scenario(slot)
		SaveStore.delete_park(ScenarioStore.id_of(slot))
		for i: int in 3:
			SaveStore.delete_park("%s_auto%d" % [ScenarioStore.id_of(slot), i + 1])
	slots.clear()
	shell.free()
	UiOpening.busy = false
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


## A saved scenario of the player's, ready to play.
func _scenario(name_text: String) -> String:
	var session: Park = UiEditorStart.new_session(defs, 32, 11)
	session.execute(ScenarioEditArea.info(name_text, "A test.", 2))
	var slot: String = ScenarioStore.save_session(session)
	assert_ne(slot, "", ScenarioStore.last_error)
	slots.append(slot)
	return slot


## Starts a park of it, runs it a while and saves it. Returns its save name.
func _park_in_progress(slot: String, ticks: int) -> String:
	shell.play_scenario(slot)
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK, "the first Play starts at once")
	var screen: UiParkScreen = shell.park_screen
	for i: int in ticks:
		screen.park.tick()
	assert_true(screen.save_now())
	return screen.save_key()


func test_play_asks_before_it_replaces_a_park_in_progress() -> void:
	var slot: String = _scenario("Zz Ui Safe")
	var key: String = _park_in_progress(slot, 60)
	shell.show_screen(UiAppShell.Screen.EDITOR)
	shell.play_scenario(slot)
	assert_true(shell.modal is UiSavedCard, "a card, not a new park")
	assert_eq(shell.screen_id, UiAppShell.Screen.EDITOR)
	var kept: Park = SaveStore.load_park(key, defs)
	assert_not_null(kept)
	assert_eq(kept.clock.tick, 60, "the park in progress is untouched")
	(shell.modal as UiSavedCard).go_button.pressed.emit()
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK)
	assert_eq(shell.park_screen.park.clock.tick, 60, "Go on opens the saved park")


func test_start_over_is_a_second_question_and_keeps_the_park_until_the_new_one_is_saved() -> void:
	var slot: String = _scenario("Zz Ui Over")
	var key: String = _park_in_progress(slot, 40)
	assert_true(SaveStore.autosave(shell.park_screen.park, key) == "")
	shell.show_screen(UiAppShell.Screen.EDITOR)
	shell.play_scenario(slot)
	(shell.modal as UiSavedCard).over_button.pressed.emit()
	assert_true(shell.modal is UiConfirm, "Start over? comes next")
	assert_true((shell.modal as UiConfirm).get_child_count() > 0)
	assert_eq(SaveStore.load_park(key, defs).clock.tick, 40, "still there at the question")
	(shell.modal as UiConfirm).accept_button.pressed.emit()
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK)
	assert_eq(shell.park_screen.park.clock.tick, 0, "a new park")
	assert_eq(SaveStore.load_park(key, defs).clock.tick, 0, "and it is saved")
	assert_false(SaveStore.has_park("%s_auto1" % key) or SaveStore.has_park("%s_auto2" % key) or SaveStore.has_park("%s_auto3" % key), "the older saves are gone")


func test_try_again_works_for_a_players_scenario_even_when_its_file_is_gone() -> void:
	var slot: String = _scenario("Zz Ui Retry")
	var key: String = _park_in_progress(slot, 30)
	assert_eq(ScenarioStore.delete_scenario(slot), "")
	var id: String = ScenarioStore.id_of(slot)
	shell.new_park(id)
	assert_true(shell.modal is UiConfirm, "the Start over? card")
	var words: String = shell.start_over_text(id, shell.saves_of(id))
	assert_true(words.contains("Zz Ui Retry"), "it names the scenario: %s" % words)
	assert_false(words.contains("saved this park"), words)
	(shell.modal as UiConfirm).accept_button.pressed.emit()
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK, "a new park stands")
	assert_eq(shell.park_screen.park.clock.tick, 0)
	assert_eq(shell.park_screen.park.scenario.def.id, id, "from the copy in the save")
	assert_true(SaveStore.has_park(key), "and it is saved")


## A folder where the temp file of a save goes: the next write to that slot
## really fails, as on a device that refuses the file.
func _block_writes(key: String) -> String:
	var blocker: String = SaveStore.parks_dir().path_join(key + ".json.tmp")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(blocker))
	blockers.append(blocker)
	return blocker


func _unblock() -> void:
	for blocker: String in blockers:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(blocker))
	blockers.clear()


func test_a_failed_save_of_the_new_park_keeps_every_old_save() -> void:
	var slot: String = _scenario("Zz Ui Keep")
	var key: String = _park_in_progress(slot, 20)
	assert_eq(SaveStore.autosave(shell.park_screen.park, key), "")
	for i: int in 30:
		shell.park_screen.park.tick()
	assert_eq(SaveStore.autosave(shell.park_screen.park, key), "")
	shell.show_screen(UiAppShell.Screen.EDITOR)
	var before: Array[Dictionary] = shell.saves_of(ScenarioStore.id_of(slot))
	assert_eq(before.size(), 3, "the main save and two autosaves")
	_block_writes(key)
	shell.play_scenario(slot)
	(shell.modal as UiSavedCard).over_button.pressed.emit()
	(shell.modal as UiConfirm).accept_button.pressed.emit()
	_unblock()
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK, "the new park stands")
	assert_ne(shell.park_screen.save_problem, "", "and its save failed for real")
	for entry: Dictionary in before:
		var old_slot: String = str(entry["slot"])
		assert_true(SaveStore.has_park(old_slot), "%s is still there" % old_slot)
		assert_not_null(SaveStore.load_park(old_slot, defs), "%s still loads" % old_slot)
	assert_eq(SaveStore.load_park(key, defs).clock.tick, 20, "the main save is the old park")
	# A scenario that cannot be found starts nothing and deletes nothing.
	shell.new_park("my_zz_ui_nothing_here")
	shell._begin_new("my_zz_ui_nothing_here", before)
	assert_true(SaveStore.has_park(key))


func test_start_over_replaces_one_park_and_keeps_the_others_and_the_manual_saves() -> void:
	var slot: String = _scenario("Zz Ui Two")
	var id: String = ScenarioStore.id_of(slot)
	var first: String = _park_in_progress(slot, 15)
	assert_eq(first, id)
	# A second park of the same scenario, newer, with an autosave of its own.
	var second: String = id + "_2"
	var park: Park = shell.park_screen.park
	park.save_key = second
	for i: int in 25:
		park.tick()
	assert_eq(SaveStore.save_park(park, second), "")
	assert_eq(SaveStore.autosave(park, second), "")
	saves.append(second)
	saves.append(second + "_auto1")
	# And a manual save of the same scenario.
	assert_eq(SaveStore.save_manual(park, "campaign", 10, "Zz two"), "")
	saves.append(SaveStore.manual_slot("campaign", 10))
	shell.show_screen(UiAppShell.Screen.EDITOR)
	assert_eq(shell.saves_of(id).size(), 4, "every park of the scenario counts as in progress")
	var group: Array[Dictionary] = UiAppShell.park_group(shell.saves_of(id))
	assert_eq(group.size(), 2, "Start over names one park: the newest, with its autosave")
	for entry: Dictionary in group:
		assert_true(str(entry["slot"]).begins_with(second), str(entry["slot"]))
	shell.play_scenario(slot)
	assert_true(shell.modal is UiSavedCard)
	(shell.modal as UiSavedCard).over_button.pressed.emit()
	(shell.modal as UiConfirm).accept_button.pressed.emit()
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK)
	assert_eq(shell.park_screen.park.clock.tick, 0, "a new park")
	assert_eq(shell.park_screen.save_key(), second, "in the place of the park it replaced")
	assert_eq(SaveStore.load_park(second, defs).clock.tick, 0)
	assert_false(SaveStore.has_park(second + "_auto1"), "its old autosave is gone")
	assert_eq(SaveStore.load_park(first, defs).clock.tick, 15, "the other park is untouched")
	assert_true(SaveStore.has_park(SaveStore.manual_slot("campaign", 10)), "the manual save is untouched")


func test_try_again_replaces_the_park_that_is_running_not_the_newest() -> void:
	var slot: String = _scenario("Zz Ui Again")
	var id: String = ScenarioStore.id_of(slot)
	var first: String = _park_in_progress(slot, 12)
	var park: Park = shell.park_screen.park
	park.save_key = id + "_2"
	assert_eq(SaveStore.save_park(park, id + "_2"), "")
	saves.append(id + "_2")
	var group: Array[Dictionary] = UiAppShell.park_group(shell.saves_of(id), first)
	assert_eq(group.size(), 1, "the older park, named by its key")
	assert_eq(str(group[0]["slot"]), first)


func test_a_park_without_its_meta_file_is_still_asked_about() -> void:
	var slot: String = _scenario("Zz Ui Meta")
	var key: String = _park_in_progress(slot, 25)
	var id: String = ScenarioStore.id_of(slot)
	assert_eq(SaveStore.autosave(shell.park_screen.park, key), "")
	for name_text: String in [key, key + "_auto1"]:
		DirAccess.remove_absolute(SaveStore.parks_dir().path_join(name_text + ".meta.json"))
	var found: Array[Dictionary] = shell.saves_of(id)
	assert_eq(found.size(), 2, "both saves are found by what the save says")
	assert_ne(str(found[0].get("park_name", "")), "", "with the park's name read from the save")
	assert_ne(str(found[0].get("date_text", "")), "")
	assert_eq(shell.playable_parks().size(), 2, "and Continue sees them")
	shell.show_screen(UiAppShell.Screen.EDITOR)
	shell.play_scenario(slot)
	assert_true(shell.modal is UiSavedCard, "Play asks and does not replace the park")
	assert_eq(SaveStore.load_park(key, defs).clock.tick, 25)


func test_a_save_that_will_not_load_is_still_found_by_its_name() -> void:
	var slot: String = _scenario("Zz Ui Broken")
	var key: String = _park_in_progress(slot, 5)
	var id: String = ScenarioStore.id_of(slot)
	assert_eq(SaveStore.autosave(shell.park_screen.park, key), "")
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join(key + ".meta.json"))
	DirAccess.remove_absolute(SaveStore.parks_dir().path_join(key + "_auto1.meta.json"))
	var main: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join(key + "_auto1.json"), FileAccess.WRITE)
	main.store_string("not a park")
	main.close()
	assert_eq(shell.saves_of(id).size(), 2, "the damaged autosave is found by its slot name")
	assert_eq(UiAppShell.slot_scenario(key + "_auto3"), key)
	assert_eq(UiAppShell.slot_scenario(key), key)


func test_test_play_has_no_dead_buttons() -> void:
	var session: Park = UiEditorStart.new_session(defs, 32, 5)
	session.execute(ScenarioEditArea.info("Zz Ui Test", "A test.", 2))
	var made: Dictionary = ScenarioEditor.test_play(session)
	assert_not_null(made["park"], str(made["errors"]))
	var screen: UiParkScreen = UiParkScreen.new()
	assert_eq(screen.start_test(defs, null, made["park"]), "")
	var found: Array[String] = []
	screen.open_pause_menu()
	_labels(screen.layers.back(), found)
	assert_false(found.has("Help"), "no Help in a test play: %s" % str(found))
	assert_true(found.has("Resume"), "Resume: %s" % str(found))
	found.clear()
	screen._show_end_card()
	_labels(screen.layers.back(), found)
	assert_false(found.has("Try again"), "no Try again in a test play: %s" % str(found))
	assert_true(found.has("Back to editor"), str(found))
	screen.free()


func _labels(node: Node, out: Array[String]) -> void:
	if node is UiButton:
		out.append((node as UiButton).label)
	for child: Node in node.get_children():
		_labels(child, out)


func test_back_waits_while_opening_is_up() -> void:
	# No tree to measure here, so set the screen by hand.
	shell.screen_id = UiAppShell.Screen.START
	UiOpening.busy = true
	shell.handle_back()
	assert_eq(shell.screen_id, UiAppShell.Screen.START, "Back is ignored")
