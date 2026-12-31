# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Info page as help: sections folded, the Stuck questions first, one open
## at a time, and an icon drawn for each section.


func test_the_four_stuck_questions_come_first() -> void:
	for i: int in 4:
		assert_true(str(UiInfoPage.SECTIONS[i]["title"]).begins_with("Stuck? "), str(UiInfoPage.SECTIONS[i]["title"]))
	assert_false(str(UiInfoPage.SECTIONS[4]["title"]).begins_with("Stuck?"))


func test_every_section_has_lines_and_a_drawn_icon() -> void:
	assert_true(UiInfoPage.SECTIONS.size() >= 14)
	for entry: Dictionary in UiInfoPage.SECTIONS:
		assert_true((entry["text"] as Array).size() > 0, str(entry["title"]))
		assert_true(UiIcons.NAMES.has(str(entry["icon"])), "%s has icon %s" % [entry["title"], entry["icon"]])


func test_the_team_notes_are_not_shown() -> void:
	for entry: Dictionary in UiInfoPage.SECTIONS:
		assert_false(str(entry["title"]).begins_with("Coming soon"))


func test_the_page_opens_folded_and_one_section_opens_at_a_time() -> void:
	var page: UiInfoPage = UiInfoPage.new()
	assert_eq(page.open_index, -1)
	for body: VBoxContainer in page._bodies:
		assert_false(body.visible)
	page.toggle(2)
	assert_true(page._bodies[2].visible)
	page.toggle(5)
	assert_false(page._bodies[2].visible, "the first one folded")
	assert_true(page._bodies[5].visible)
	assert_eq(page._marks[5].icon, &"minus")
	assert_eq(page._marks[2].icon, &"plus")
	page.toggle(5)
	assert_false(page._bodies[5].visible, "a tap on the open one folds it")
	assert_eq(page.open_index, -1)
	page.free()


func test_a_heading_is_a_48_dp_button() -> void:
	var page: UiInfoPage = UiInfoPage.new()
	var found: Array[Node] = page.find_children("Heading0", "UiButton", true, false)
	assert_eq(found.size(), 1)
	assert_true((found[0] as Control).custom_minimum_size.y >= UiScale.dp(48.0) - 1.0)
	page.free()


func test_the_new_icons_draw_something() -> void:
	for icon_name: String in ["help", "walls", "colors", "garden"]:
		assert_true(UiIcons.NAMES.has(icon_name), icon_name)
		assert_true(UiIcons.NATIVE.has(StringName(icon_name)), icon_name)
