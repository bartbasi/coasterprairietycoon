# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The help words about Finish it for me promise only the styles the game has
## (ToolText.finish_styles): the Info page, the tutorial and the tool text.


func after_each() -> void:
	ToolText.styles_stand_in = []


func _stuck_lines() -> String:
	var page: UiInfoPage = UiInfoPage.new()
	var out: PackedStringArray = PackedStringArray()
	for i: int in UiInfoPage.SECTIONS.size():
		var title: String = str(UiInfoPage.SECTIONS[i]["title"])
		if title == "Stuck? My coaster won't close" or title == "Build a coaster":
			for label: Node in page._bodies[i].get_children():
				out.append((label as Label).text)
	page.free()
	return " ".join(out)


func test_with_only_simple_the_info_page_promises_nothing_else() -> void:
	ToolText.styles_stand_in = [TrackFinisher.Style.SIMPLE]
	var text: String = _stuck_lines()
	assert_true(text.contains("Finish it for me"), text)
	assert_false(text.contains("Gentle or Wild"), text)
	assert_false(text.contains("Pick Simple"), text)
	assert_false(text.contains("a wilder one"), text)
	assert_false(text.contains("{"), "no marker left in the words")
	assert_true(text.contains("The game shows the simplest way home. Then tap Build."), text)


func test_with_all_three_the_info_page_says_so() -> void:
	ToolText.styles_stand_in = [TrackFinisher.Style.SIMPLE, TrackFinisher.Style.GENTLE, TrackFinisher.Style.WILD]
	var text: String = _stuck_lines()
	assert_true(text.contains("Tap Gentle or Wild to see a calmer or a wilder one, then tap Build."), text)
	assert_true(text.contains("Pick Simple, Gentle or Wild, then tap Build."), text)
	assert_false(text.contains("{"))


func test_with_two_the_words_name_just_those() -> void:
	ToolText.styles_stand_in = [TrackFinisher.Style.SIMPLE, TrackFinisher.Style.GENTLE]
	var text: String = _stuck_lines()
	assert_true(text.contains("Tap Gentle to see a calmer one, then tap Build."), text)
	assert_true(text.contains("Pick Simple or Gentle, then tap Build."), text)
	assert_false(text.contains("Wild"), text)


func test_the_tool_words_are_built_from_the_list() -> void:
	assert_eq(ToolText.finish_names([0, 1, 2] as Array[int]), "Simple, Gentle or Wild")
	assert_eq(ToolText.finish_names([0, 2] as Array[int]), "Simple or Wild")
	assert_eq(ToolText.finish_names([0] as Array[int]), "Simple")
	assert_eq(ToolText.finish_others_words([0, 2] as Array[int]), "Tap Wild to see a wilder one, then tap Build.")
	assert_eq(ToolText.finish_pick_words([0] as Array[int]), "Then tap Build.")


func test_the_tutorial_step_promises_no_style() -> void:
	var step: Dictionary = Tutorial.STEPS[Tutorial.index_of("close")]
	for key: String in ["text", "mouse", "stuck"]:
		var words: String = str(step[key])
		assert_false(words.contains("Gentle"), words)
		assert_false(words.contains("Wild"), words)
