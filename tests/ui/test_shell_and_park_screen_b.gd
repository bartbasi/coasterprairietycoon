# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The start screen list, a new park running at 1x, a loaded park paused, the
## tracker hidden for the sandbox, and screens that do not break on an empty park.


const TEST_SLOT: String = "zz_ui_test_b"
var defs: DefLibrary
var screens: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	defs = DefLoader.new().load_all()


func after_each() -> void:
	for node: Node in screens:
		if is_instance_valid(node):
			node.free()
	screens.clear()
	SaveStore.delete_park(TEST_SLOT)
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


func _new_screen(scenario_id: String) -> UiParkScreen:
	var screen: UiParkScreen = UiParkScreen.new()
	screens.append(screen)
	var problem: String = screen.start_new(defs, defs.scenario(scenario_id), null)
	assert_eq(problem, "", "starts")
	return screen


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var item: Node = stack.pop_back()
		if item is UiButton:
			out.append(item)
		stack.append_array(item.get_children())
	return out


class FullDisk extends UiParkScreen:
	func save_now() -> bool:
		save_problem = "The device is full."
		return false


func test_each_scenario_saves_under_its_own_name() -> void:
	var clover: UiParkScreen = _new_screen("clover_meadow_slice")
	var sandbox: UiParkScreen = _new_screen("sandbox_meadow")
	assert_eq(clover.save_key(), "clover_meadow_slice")
	assert_eq(sandbox.save_key(), "sandbox_meadow")
	assert_true(SaveStore.good_slot(clover.save_key()))
	assert_true(SaveStore.good_slot(sandbox.save_key()))


func test_mode_screen_offers_continue_campaign_sandbox_and_designer() -> void:
	var saved: Array[Dictionary] = [
		{"slot": "clover_meadow_slice_auto2", "park_name": "Clover Meadow", "scenario": "clover_meadow_slice", "date_text": "Day 1 of June, Year 1", "guests": 12},
		{"slot": "sandbox_meadow", "park_name": "Wide Meadow", "scenario": "sandbox_meadow", "date_text": "Day 1 of May, Year 1", "guests": 10},
	]
	var names: Dictionary = {"clover_meadow_slice": "Clover Meadow", "sandbox_meadow": "Wide Meadow"}
	var start: UiStartScreen = UiStartScreen.new(saved, names, "2 of 20 parks won")
	screens.append(start)
	assert_not_null(start.continue_button, "a saved park gives a Continue card")
	assert_true(start.continue_button.label.contains("Clover Meadow"))
	assert_true(start.continue_button.sub_label.contains("Day 1 of June, Year 1"), start.continue_button.sub_label)
	assert_eq(start.campaign_card.line_label.text, "2 of 20 parks won")
	var opened: Array[String] = []
	start.continue_pressed.connect(func(slot: String) -> void: opened.append(slot))
	start.continue_button.pressed.emit()
	assert_eq(opened, ["clover_meadow_slice_auto2"] as Array[String], "Continue opens the newest save of all")
	var empty: UiStartScreen = UiStartScreen.new()
	screens.append(empty)
	assert_null(empty.continue_button, "no Continue without a save")
	assert_eq(empty.editor_card.title_label.text, "Scenario editor", "the editor card is there")
	var pressed: Array[bool] = []
	empty.editor_pressed.connect(func() -> void: pressed.append(true))
	empty.editor_button.pressed.emit()
	assert_eq(pressed.size(), 1, "the editor card is wired")
	assert_eq(empty.designer_card.title_label.text, "Track designer", "the designer card is there")


func test_a_failed_save_is_told_in_plain_words() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	assert_false(screen._report_save("The disk is full", "save"))
	assert_eq(screen.save_problem, "The disk is full")
	assert_true(screen.hud.toast_label.text.begins_with("The park was not saved. The disk is full."))
	assert_false(screen._report_save("", "autosave") == false, "a good save reports true")
	assert_eq(screen.save_problem, "")


func test_dropped_ride_after_a_load_shows_a_notice() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen._take_events([{"kind": "ride.dropped", "data": {"name": "Old Ride", "refund": 120000}}] as Array[Dictionary])
	assert_true(screen.hud.toast_label.text.contains("Old Ride"))
	assert_true(screen.hud.toast_label.text.contains("$1,200"))


func test_trains_cut_by_a_load_are_told_for_one_many_and_no_money() -> void:
	assert_eq(UiParkScreen.trains_cut_words("Clover Hop", 2, 1, 100000), "Clover Hop has room for 2 trains, so 1 was taken off. You got $1,000 back.")
	assert_eq(UiParkScreen.trains_cut_words("Clover Hop", 1, 3, 0), "Clover Hop has room for 1 train, so 3 were taken off.")
	assert_eq(UiParkScreen.trains_cut_words("Clover Hop", 0, 1, 0), "Clover Hop has no room for a train, so 1 was taken off.")
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen._take_events([{"kind": "ride.trains_cut", "data": {"ride": 1, "name": "Clover Hop", "trains": 2, "left": 1, "refund": 50000}}] as Array[Dictionary])
	assert_true(screen.hud.toast_label.text.contains("Clover Hop has room for 1 train, so 2 were taken off."))
	assert_true(screen.hud.toast_label.text.contains("$500"))
	assert_true(screen._news[0].begins_with("Clover Hop has room"))


func test_a_crash_with_riders_pauses_and_tells_the_player() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	var r: Ride = Ride.new()
	r.id = 900
	r.name = "Big Red"
	r.def = DefLoader.new().load_all().rides["carousel"]
	screen.park.rides.by_id[900] = r
	screen.park.rides.ids.append(900)
	screen.set_speed(2)
	screen._take_events([{"kind": "ride.crashed", "data": {"ride": 900, "riders": false, "test": false}}] as Array[Dictionary])
	assert_eq(screen.runner.speed, 2, "an empty train does not stop the clock")
	assert_true(screen._news[0].contains("Big Red"))
	var before: int = screen._news.size()
	screen._take_events([{"kind": "ride.crashed", "data": {"ride": 900, "riders": false, "test": true}}] as Array[Dictionary])
	assert_eq(screen._news.size(), before, "the failed test tells it")
	screen._take_events([{"kind": "ride.crashed", "data": {"ride": 900, "riders": true, "test": false, "text": "Big Red crashed.", "pause": true, "pos": Vector3(20.0, 12.0, 20.0)}}] as Array[Dictionary])
	assert_eq(screen.runner.speed, 0, "the clock stops")
	assert_eq(screen._news[0], "Big Red crashed.")
	assert_true(screen.hud.toast_label.text.contains("Big Red crashed."))


func test_fireworks_and_vip_news() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen.set_speed(4)
	screen._take_events([{"kind": "fireworks.started", "data": {"name": "First night"}}] as Array[Dictionary])
	assert_true(screen._news[0].contains("First night"))
	assert_true(screen.hud._toast_tap.is_valid(), "a fast park offers to slow down")
	screen.hud._toast_tap.call()
	assert_eq(screen.runner.speed, 1)
	screen._take_events([{"kind": "vip.left", "data": {"met": 1, "demands": [{}, {}, {}]}}] as Array[Dictionary])
	assert_true(screen._news[0].contains("1 of 3"))
	screen._take_events([{"kind": "vip.left", "data": {"met": 3, "demands": [{}, {}, {}]}}] as Array[Dictionary])
	assert_true(screen._news[0].contains("loved"))
	screen._take_events([{"kind": "vip.left", "data": {"met": 0, "demands": [{}, {}]}}] as Array[Dictionary])
	assert_true(screen._news[0].contains("unhappy"))


## A park screen on a device that is full.


func test_a_failed_save_on_the_end_card_keeps_the_park_paused() -> void:
	var screen: FullDisk = FullDisk.new()
	screens.append(screen)
	assert_eq(screen.start_new(defs, defs.scenario("clover_meadow_slice"), null), "", "starts")
	screen.set_speed(2)
	screen.park.scenario.outcome = ScenarioState.Outcome.WON
	UiParkScreen.saving_enabled = true
	screen._show_end_card()
	var pressed: bool = false
	for button: UiButton in _buttons(screen.layers[-1]):
		if button.label in ["Back to the campaign", "Go to the menu"]:
			button.pressed.emit()
			pressed = true
	UiParkScreen.saving_enabled = false
	assert_true(pressed, "the button is there")
	assert_true(screen.layers[-1] is UiConfirm, "the game asks before it leaves")
	assert_eq(screen.runner.speed, 0, "the park waits for the answer")


func test_the_show_editor_plays_its_music() -> void:
	var audio: AudioDirector = AudioDirector.new()
	screens.append(audio)
	var screen: UiParkScreen = UiParkScreen.new()
	screens.append(screen)
	assert_eq(screen.start_new(defs, defs.scenario("sandbox_meadow"), audio), "", "starts")
	screen.open_fireworks(0)
	var editor: UiShowEditor = screen.layers[-1] as UiShowEditor
	assert_not_null(editor, "the editor opened")
	assert_true(editor.sound_hook.is_connected(audio.on_show_hook), "the preview has sound")
	assert_eq(screen.runner.speed, 0, "the park waits")
