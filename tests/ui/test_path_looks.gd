# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Paint switch in the tool strip and the row of path looks in the path
## strip. Both only show what the tools say, and send the player's choice back.

var shell: UiAppShell


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false


## The whole park screen, for the tests that need the real tools.
func _screen() -> UiParkScreen:
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = DefLoader.new().load_all()
	shell._setup(false)
	shell._begin_new("clover_meadow_slice")
	# The screen is not in a tree here, so it never laid itself out: do it by hand.
	shell.park_screen._rebuild_height_chips()
	shell.park_screen.tool_bar.rebuild(UiScale.Form.COMPACT, false)
	return shell.park_screen


func after_each() -> void:
	if shell != null and is_instance_valid(shell):
		shell.free()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func test_the_paint_switch_shows_only_for_what_can_be_painted() -> void:
	var bar: UiToolBar = UiToolBar.new()
	bar.rebuild(UiScale.Form.COMPACT, false)
	bar.show_info({"text": "Pick a spot.", "can_paint": false}, "Place")
	assert_false(bar.paint_button.visible)
	bar.show_info({"text": "Pick a spot.", "can_paint": true, "painting": false}, "Place")
	assert_true(bar.paint_button.visible)
	assert_eq(bar.paint_button.label, "Paint: off")
	assert_false(bar.paint_button.active)
	var asked: Array[bool] = []
	bar.paint_toggled.connect(func(on: bool) -> void: asked.append(on))
	bar.paint_button.pressed.emit()
	assert_eq(asked, [true] as Array[bool])
	bar.show_info({"text": "", "can_paint": true, "painting": true}, "Place")
	assert_eq(bar.paint_button.label, "Paint: on")
	assert_true(bar.paint_button.active)
	assert_true(bar.strip.visible, "the strip stays while the switch is there")
	assert_true(bar.paint_button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	bar.free()


func test_the_switch_turns_painting_on_in_the_tools() -> void:
	var screen: UiParkScreen = _screen()
	screen.tools.start_place("scenery", "bush_round")
	assert_true(screen.tools.can_paint())
	screen.tool_bar.paint_toggled.emit(true)
	assert_true(screen.tools.painting())
	screen.tool_bar.paint_toggled.emit(false)
	assert_false(screen.tools.painting())


func test_the_path_looks_show_for_paths_and_not_for_queues() -> void:
	var screen: UiParkScreen = _screen()
	screen.tools.start_path(false, "")
	assert_true(screen._path_looks.visible)
	assert_eq(screen._path_looks.swatches.size(), screen.tools.path_styles().size())
	assert_eq(screen._path_looks.swatches.size(), 12)
	screen.tools.start_path(true, "")
	assert_false(screen._path_looks.visible, "queues are all drawn the same")


func test_picking_a_look_sets_it_and_marks_it() -> void:
	var screen: UiParkScreen = _screen()
	screen.tools.start_path(false, "")
	var looks: UiPathLooks = screen._path_looks
	var brick: UiLookSwatch = null
	for swatch: UiLookSwatch in looks.swatches:
		if swatch.style_id == "brick":
			brick = swatch
	assert_not_null(brick)
	assert_false(brick.chosen)
	brick.pressed.emit()
	assert_eq(screen.tools.path_style(), "brick")
	assert_true(brick.chosen)
	assert_true(looks.name_label.text.begins_with("Brick"), looks.name_label.text)
	var chosen: int = 0
	for swatch2: UiLookSwatch in looks.swatches:
		if swatch2.chosen:
			chosen += 1
		assert_true(swatch2.custom_minimum_size.x >= UiScale.dp(48.0) - 0.5, "a 48 dp touch target")
		assert_false(swatch2.tooltip_text.is_empty(), "every swatch has its name")
	assert_eq(chosen, 1)
