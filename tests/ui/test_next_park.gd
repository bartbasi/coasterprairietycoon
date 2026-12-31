# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## "Which park is next": one function (UiCampaignBook.next_park) for the win
## page and the front door. After a win the front door's big card offers the
## next park and the won park is the second line.


func _book(won: Array[String]) -> UiCampaignBook:
	var record: CampaignProgress = CampaignProgress.new()
	for id: String in won:
		record.record_win(id, 1, 9, 7, 2846000, 5)
	return UiCampaignBook.new(DefLoader.new().load_all(), record)


func test_nothing_is_next_until_the_park_is_won() -> void:
	var book: UiCampaignBook = _book([] as Array[String])
	assert_eq(book.next_park(UiCampaignBook.TUTORIAL_ID), "")


func test_a_won_park_names_the_next_open_park_that_is_not_won() -> void:
	var book: UiCampaignBook = _book([UiCampaignBook.TUTORIAL_ID] as Array[String])
	var next_id: String = book.next_park(UiCampaignBook.TUTORIAL_ID)
	assert_false(next_id.is_empty(), "the tutorial leads on")
	assert_eq(next_id, book.next_after(UiCampaignBook.TUTORIAL_ID), "the win page uses the same answer")


func test_the_front_door_offers_the_next_park_big_and_the_won_one_second() -> void:
	var saved: Array[Dictionary] = [{"slot": "s00_first_gates", "scenario": "s00_first_gates", "park_name": "", "date_text": "Day 5 of June, Year 1", "guests": 40}]
	var names: Dictionary = {"s00_first_gates": "First Gates"}
	var screen: UiStartScreen = UiStartScreen.new(saved, names, "1 of 20 parks won", {}, {"id": "clover_meadow_slice", "name": "Clover Meadow"})
	assert_not_null(screen.next_button)
	assert_eq(screen.next_button.label, "Next park: Clover Meadow")
	assert_eq(screen.next_button.look, UiButton.Look.PRIMARY)
	assert_eq(screen.continue_button.label, "Continue: First Gates", "the won park is the second line")
	assert_eq(screen.continue_button.look, UiButton.Look.NORMAL)
	var asked: Array[String] = []
	screen.next_pressed.connect(func(id: String) -> void: asked.append(id))
	screen.next_button.pressed.emit()
	assert_eq(asked, ["clover_meadow_slice"] as Array[String])
	screen.free()


func test_without_a_win_the_continue_card_stays_the_big_one() -> void:
	var saved: Array[Dictionary] = [{"slot": "s00_first_gates", "scenario": "s00_first_gates", "park_name": "", "date_text": "", "guests": 4}]
	var screen: UiStartScreen = UiStartScreen.new(saved, {"s00_first_gates": "First Gates"}, "")
	assert_null(screen.next_button)
	assert_eq(screen.continue_button.look, UiButton.Look.PRIMARY)
	screen.free()


func test_the_mode_cards_count_what_the_player_made() -> void:
	assert_eq(UiStartScreen.count_line(0, "design", "Plain."), "Plain.")
	assert_eq(UiStartScreen.count_line(1, "park", "Plain."), "1 park of yours.")
	assert_eq(UiStartScreen.count_line(2, "design", "Plain."), "2 designs of yours.")
	var screen: UiStartScreen = UiStartScreen.new([] as Array[Dictionary], {}, "", {}, {}, {"designs": 2, "sandbox": 1})
	assert_eq(screen.designer_card.line_label.text, "2 designs of yours.")
	assert_eq(screen.sandbox_card.line_label.text, "1 park of yours.")
	screen.free()
