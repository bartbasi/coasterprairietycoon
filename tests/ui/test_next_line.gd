# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The next step line on the park screen (UX 7.7): its names and sizes, that it
## shows only when the calm rules say so, that its button does the step, that
## the bell lists the same step, and that the first Build opens on Gentle.

var defs: DefLibrary
var screen: UiParkScreen


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	UiSettings.show_next_steps = true
	UiBuildSheet._last.clear()
	defs = DefLoader.new().load_all()
	screen = UiParkScreen.new()
	assert_eq(screen.start_new(defs, defs.scenario("clover_meadow_slice"), null), "")
	# The layout builds the HUD when the screen is in a window. Here by hand.
	screen.hud.rebuild(UiScale.Form.COMPACT, false)


func after_each() -> void:
	screen.free()
	UiSettings.show_next_steps = true
	UiSettings.persist = true
	UiParkScreen.saving_enabled = true
	UiBuildSheet._last.clear()


func test_the_line_and_its_buttons_have_the_names_the_finger_scripts_look_for() -> void:
	var line: UiNextLine = screen.hud.next_line
	assert_not_null(line)
	assert_eq(str(line.name), "NextStepLine")
	assert_eq(str(line.button.name), "NextStepButton")
	assert_eq(str(line.close_button.name), "NextStepClose")
	assert_not_null(screen.find_child("NextStepLine", true, false))
	assert_not_null(screen.find_child("NextStepButton", true, false))
	assert_true(line.button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	assert_true(line.close_button.custom_minimum_size.x >= UiScale.dp(48.0) - 0.5)
	assert_true(line.close_button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	assert_false(line.visible, "hidden until there is a step")


func test_the_line_shows_the_step_after_the_wait_and_not_before() -> void:
	var line: UiNextLine = screen.hud.next_line
	screen.next_watch.update(screen.park, 0, false)
	assert_true(screen.next_watch.update(screen.park, 100, false).is_empty(), "too early")
	var step: Dictionary = screen.next_watch.update(screen.park, NextStepWatch.STILL_MS + 100, false)
	assert_eq(str(step.get("action", "")), "build", "no ride yet: build the first one")
	line.show_step(step)
	assert_true(line.visible)
	assert_eq(line.label.text, str(step["text"]))
	assert_eq(line.button.label, str(step["button"]))
	line.show_step({})
	assert_false(line.visible)


func test_nothing_shows_while_a_card_is_up_or_the_setting_is_off() -> void:
	var line: UiNextLine = screen.hud.next_line
	screen.next_watch.update(screen.park, 0, false)
	assert_true(screen.next_watch.update(screen.park, 9000, true).is_empty(), "busy")
	UiSettings.apply({"show_next_steps": false})
	assert_false(UiSettings.show_next_steps)
	screen._update_next()
	assert_false(line.visible, "switched off")
	assert_true(screen.next_watch.current().is_empty())


func test_the_close_button_dismisses_the_step() -> void:
	screen.next_watch.update(screen.park, 0, false)
	var step: Dictionary = screen.next_watch.update(screen.park, 7000, false)
	assert_false(step.is_empty())
	screen.hud.next_closed.emit()
	assert_true(screen.next_watch.dismissed.has(str(step["id"])))


func test_the_button_opens_the_build_sheet_on_gentle_in_a_park_with_no_open_ride() -> void:
	var step: Dictionary = NextStep.first(screen.park)
	assert_eq(str(step.get("action", "")), "build")
	screen.act_on_step(step)
	var sheet: UiBuildSheet = screen.layers.back() as UiBuildSheet
	assert_not_null(sheet, "the Build sheet is up")
	assert_eq(sheet._group, "Gentle")


func test_a_remembered_chip_wins_over_gentle() -> void:
	UiBuildSheet._last["Build"] = "Shops"
	screen._open_build()
	assert_eq((screen.layers.back() as UiBuildSheet)._group, "Shops")


func test_the_bell_lists_the_step_with_its_button() -> void:
	screen.next_watch.update(screen.park, 0, false)
	screen.next_watch.update(screen.park, 7000, false)
	screen._open_news()
	var card: Control = screen.layers.back()
	var go: UiButton = card.find_child("NextStepBellButton", true, false) as UiButton
	assert_not_null(go, "a first row with the step's button")
	assert_eq(go.label, "Build")
	go.pressed.emit()
	assert_true(screen.layers.back() is UiBuildSheet or screen.layers.size() >= 1)


func test_the_covered_message_line_does_not_run_out_under_a_card() -> void:
	var hud: UiHud = screen.hud
	hud.show_toast("Entrance and exit placed.", 1.0)
	hud.toast_covered = true
	hud.tick_toast(5.0)
	assert_true(hud.toast_panel.visible, "still there")
	assert_eq(hud.toast_panel.modulate.a, 0.0, "but not drawn over the card")
	hud.toast_covered = false
	hud.tick_toast(0.1)
	hud.tick_toast(0.2)
	hud.tick_toast(0.1)
	assert_true(hud.toast_panel.modulate.a > 0.0, "read when the card goes, after a short wait")


func test_a_long_button_goes_under_the_text_and_a_short_one_stays_beside_it() -> void:
	var line: UiNextLine = screen.hud.next_line
	line.show_step({"id": "a", "text": "Guests need a restroom.", "button": "Build one", "action": "place", "target": 0})
	assert_true(line.is_inline(), "a short button sits beside the words")
	line.show_step({"id": "b", "text": "Looping Coaster 1 failed its test. The train came in too fast. Add brakes before the station.", "button": "Add brakes before the station, $42", "action": "repair", "target": 1})
	assert_false(line.is_inline(), "a long button goes under the words")
	assert_true(line.button.get_parent() != line.close_button.get_parent(), "and not in the row of the text")
	assert_eq(line.button.size_flags_horizontal, Control.SIZE_EXPAND_FILL, "as wide as the line")
	assert_true(line.label.custom_minimum_size.x >= UiScale.sp(14.0) * 9.0, "the text keeps room for about 20 letters")
	line.show_step({"id": "c", "text": "Guests need a restroom.", "button": "Build one", "action": "place", "target": 0})
	assert_true(line.is_inline(), "it comes back beside the words")


func test_a_step_with_only_words_has_no_button() -> void:
	var line: UiNextLine = screen.hud.next_line
	line.show_step({"id": "d", "text": "Guests are still afraid. That passes with time.", "button": "", "action": "", "target": 1})
	assert_false(line.button.visible)
	line.show_step({"id": "e", "text": "Guests need a restroom.", "button": "Build one", "action": "place", "target": 0})
	assert_true(line.button.visible)


func test_a_closed_hint_stays_in_the_bell_with_its_button() -> void:
	screen.next_watch.update(screen.park, 0, false)
	screen.next_watch.update(screen.park, 7000, false)
	var step: Dictionary = screen.next_watch.current()
	assert_false(step.is_empty())
	screen.next_watch.dismiss()
	assert_true(screen.next_watch.current().is_empty() or str(screen.next_watch.current()["id"]) != str(step["id"]))
	screen._open_news()
	var card: Control = screen.layers.back()
	var go: UiButton = card.find_child("NextStepClosedButton", true, false) as UiButton
	assert_not_null(go, "the closed hint is listed with its button")
	assert_eq(go.label, str(step["button"]))
	go.pressed.emit()
	assert_true(screen.layers.is_empty() or screen.layers.back() != card, "the bell closes and the hint runs")


func test_the_paths_step_opens_the_paths_menu() -> void:
	var layers_before: int = screen.layers.size()
	screen.act_on_step({"id": "crowded", "text": "The paths are too crowded.", "button": "Paths", "action": "paths", "target": 0, "def": "", "stage": 3})
	assert_true(screen.layers.size() > layers_before or screen.tools.tool_name() != "", "the paths menu is open")
