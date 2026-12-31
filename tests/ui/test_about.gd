# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The About page and the front door: the required text, and that every
## outbound button hands exactly one fixed address to Links, never to the device.

var opened: PackedStringArray = PackedStringArray()


func before_each() -> void:
	opened = PackedStringArray()
	Links.opener = func(url: String) -> void: opened.append(url)


func after_each() -> void:
	Links.opener = Callable()


func test_required_lines() -> void:
	var page: UiAboutPage = UiAboutPage.new()
	assert_eq(page.copyright_label.text, "Copyright 2026 Play, Inc.")
	assert_eq(page.made_by_label.text, "Made by Bart Basi")
	assert_true(page.version_label.text.begins_with("Version "))
	page.free()


func test_licenses_say_with_additional_terms_and_never_count_them() -> void:
	var page: UiAboutPage = UiAboutPage.new()
	var all: String = _all_text(page)
	assert_true(all.contains("with additional terms"), "says with additional terms")
	for count_word: String in ["three additional", "3 additional", "three terms", "three section"]:
		assert_false(all.to_lower().contains(count_word), "does not count the terms: " + count_word)
	page.free()


func test_no_double_hyphen_or_em_dash_in_visible_text() -> void:
	var page: UiAboutPage = UiAboutPage.new()
	var info: UiInfoPage = UiInfoPage.new()
	for text: String in [_all_text(page), _all_text(info)]:
		assert_false(text.contains("--"), "no double hyphen")
		assert_false(text.contains("—"), "no em dash")
	page.free()
	info.free()


func test_outbound_buttons_use_links_with_fixed_addresses() -> void:
	var page: UiAboutPage = UiAboutPage.new()
	page.source_button.pressed.emit()
	page.company_button.pressed.emit()
	page.coffee_button.pressed.emit()
	page.feedback_button.pressed.emit()
	assert_eq(opened.size(), 4)
	assert_eq(opened[0], Links.SOURCE_URL)
	assert_eq(opened[1], Links.COMPANY_URL)
	assert_eq(opened[2], Links.COFFEE_URL)
	assert_true(opened[3].begins_with("mailto:%s?" % Links.FEEDBACK_EMAIL))
	page.free()


func test_front_door_has_coffee_at_the_bottom_and_play_info_about() -> void:
	var door: UiFrontDoor = UiFrontDoor.new()
	var seen: Array[String] = []
	door.play_pressed.connect(func() -> void: seen.append("play"))
	door.info_pressed.connect(func() -> void: seen.append("info"))
	door.about_pressed.connect(func() -> void: seen.append("about"))
	door.settings_pressed.connect(func() -> void: seen.append("settings"))
	door.play_button.pressed.emit()
	door.info_button.pressed.emit()
	door.about_button.pressed.emit()
	door.settings_button.pressed.emit()
	assert_eq(seen, ["play", "info", "about", "settings"] as Array[String])
	door.coffee_button.pressed.emit()
	assert_eq(opened.size(), 1)
	assert_eq(opened[0], Links.COFFEE_URL)
	door.free()


func test_info_page_has_the_guide_sections() -> void:
	var info: UiInfoPage = UiInfoPage.new()
	var text: String = _all_text(info)
	for heading: String in ["Stuck? Nobody rides my ride", "Moving around", "Your first ride", "Build a coaster", "Colors"]:
		assert_true(text.contains(heading), heading)
	info.free()


func _all_text(node: Node) -> String:
	var out: String = ""
	if node is Label:
		out += (node as Label).text + "\n"
	if node is UiButton:
		out += (node as UiButton).label + " " + (node as UiButton).sub_label + "\n"
	for child: Node in node.get_children():
		out += _all_text(child)
	return out


func test_about_says_what_the_feedback_draft_holds() -> void:
	var page: UiAboutPage = UiAboutPage.new()
	var all: String = _all_text(page)
	assert_true(all.contains("device model and system version"), "the draft's contents are named")
	assert_true(all.contains("delete them before you send"), "and the player is told they can remove them")
	page.free()
