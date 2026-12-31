# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Land bar's Paint mode (UX 5.4): a Paint chip in the modes, and five
## named surface chips that show only in that mode and pick the surface.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")

var rig: Variant
var bar: UiLandBar


func before_each() -> void:
	rig = Rig.new(F.park(23))
	rig.host.start_land()
	bar = UiLandBar.new()
	bar.rebuild(UiScale.Form.COMPACT, false)
	bar.bind(rig.host.lander)


func after_each() -> void:
	bar.free()
	rig.free_all()


func test_paint_is_a_mode_and_the_chips_show_only_in_it() -> void:
	assert_eq(bar.mode_buttons.size(), 6)
	assert_eq(bar.mode_buttons[LandTool.Mode.PAINT].label, "Paint")
	assert_eq(bar.surface_buttons.size(), 5)
	for chip: UiButton in bar.surface_buttons:
		assert_false(chip.visible, "no surface chips for Raise")
	bar.mode_buttons[LandTool.Mode.PAINT].pressed.emit()
	assert_eq(rig.host.lander.mode, LandTool.Mode.PAINT)
	for chip: UiButton in bar.surface_buttons:
		assert_true(chip.visible, "the chips show in Paint")
	bar.mode_buttons[LandTool.Mode.RAISE].pressed.emit()
	assert_false(bar.surface_buttons[0].visible, "and go again")


func test_the_chips_carry_the_names_and_pick_the_surface() -> void:
	var names: PackedStringArray = PackedStringArray()
	for chip: UiButton in bar.surface_buttons:
		names.append(chip.label)
		assert_true(chip.custom_minimum_size.x >= UiScale.dp(48.0) - 0.5 and chip.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "48 dp")
	assert_eq(names, PackedStringArray(["Grass", "Short grass", "Sand", "Dirt", "Rock"]))
	bar.mode_buttons[LandTool.Mode.PAINT].pressed.emit()
	bar.surface_buttons[2].pressed.emit()
	assert_eq(rig.host.lander.surface, 2)
	assert_true(bar.surface_buttons[2].active)
	assert_false(bar.surface_buttons[1].active)
