# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The header of a docked info panel: at large text the Locate button moves to
## the start of the tab row, so the title has the room. At normal text it stays
## in the header. Both buttons keep their size and do not stretch tall.

var panel: UiInfoPanel


func after_each() -> void:
	UiScale.text_scale = 1.0
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null


func test_locate_stays_in_the_header_at_normal_text() -> void:
	UiScale.text_scale = 1.0
	panel = UiInfoPanel.new("ride", 0, null, null, &"coaster")
	panel.add_tab("Status")
	panel.add_tab("Ratings")
	assert_false(panel._locate.get_parent() == panel._tab_row)
	assert_eq(panel._locate.size_flags_vertical, Control.SIZE_SHRINK_CENTER)


func test_locate_goes_to_the_tab_row_at_large_text() -> void:
	UiScale.text_scale = 2.0
	panel = UiInfoPanel.new("ride", 0, null, null, &"coaster")
	panel.add_tab("Status")
	assert_false(panel._locate.get_parent() == panel._tab_row, "one tab: no tab row to go to")
	panel.add_tab("Ratings")
	assert_eq(panel._locate.get_parent(), panel._tab_row)
	assert_eq(panel._tab_row.get_child(0), panel._locate)
	assert_true(panel._locate.custom_minimum_size.x >= UiScale.dp(48.0) - 0.5)
