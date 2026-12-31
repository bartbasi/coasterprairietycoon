# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A finish that takes off more than a third of the pieces the player laid says
## so first, as all of line one: "Takes off 13 of your 15 pieces." Line two
## then starts with what it lays and costs, and does not say the take off
## again. A third or less keeps the old words.

const GUESS: Dictionary = {"passes": true, "suits": 90}


func test_more_than_a_third_is_said_first() -> void:
	assert_true(ToolText.finish_takes_most(13, 15))
	assert_true(ToolText.finish_takes_most(6, 15))
	assert_false(ToolText.finish_takes_most(5, 15), "a third is not more than a third")
	assert_false(ToolText.finish_takes_most(13, 0), "not known: the old words")
	assert_false(ToolText.finish_takes_most(0, 15))


func test_line_one_says_how_much_of_the_players_track_comes_off() -> void:
	assert_eq(ToolText.finish_line1(21, -4300, true, 13, false, 15), "Takes off 13 of your 15 pieces.")
	assert_eq(ToolText.finish_line1(21, -4300, true, 13, true, 15), "Takes off 13 of your 15.")
	assert_eq(ToolText.finish_line1(21, 340000, false, 13, false, 15), "Takes off 13 of your 15 pieces.", "money off: the same")
	assert_eq(ToolText.finish_line1(21, 340000, true, 15, false, 15), "Takes off all 15 of your pieces.")
	assert_eq(ToolText.finish_line1(21, 340000, true, 15, true, 15), "Takes off all 15.")
	assert_eq(ToolText.finish_line1(3, 340000, true, 1, false, 1), "Takes off your only piece.")


func test_line_two_starts_with_what_it_lays_and_costs() -> void:
	assert_eq(ToolText.finish_line2(13, GUESS, false, -1, false, "", 15, 21, -4300, true), "21 new pieces, $43 back. Passes the test. Suits about 90% of guests.")
	assert_eq(ToolText.finish_line2(13, GUESS, true, -1, false, "", 15, 21, -4300, true), "21 new, $43 back. Passes the test. Suits about 90% of guests.")
	assert_eq(ToolText.finish_line2(13, GUESS, false, -1, false, "", 15, 21, 340000, true), "21 new pieces, $3,400. Passes the test. Suits about 90% of guests.")
	assert_eq(ToolText.finish_line2(13, GUESS, false, -1, false, "", 15, 21, 0, true), "21 new pieces, no charge. Passes the test. Suits about 90% of guests.")
	assert_eq(ToolText.finish_line2(13, GUESS, false, -1, false, "", 15, 21, 340000, false), "21 new pieces. Passes the test. Suits about 90% of guests.", "money off: no price")
	# Before the words of a style that kept Simple's finish, which stay together.
	assert_eq(ToolText.finish_line2(13, GUESS, false, TrackFinisher.Style.WILD, false, "", 15, 21, -4300, true), "21 new pieces, $43 back. No wild finish found here. This is the simple one. Passes the test. Suits about 90% of guests.")
	assert_eq(ToolText.finish_line2_keep(true, 13, 15), 3)
	assert_eq(ToolText.finish_line2_keep(false, 13, 15), 1)


func test_a_third_or_less_keeps_the_old_words() -> void:
	assert_eq(ToolText.finish_line1(21, 340000, true, 5, false, 15), "21 pieces, $3,400.")
	assert_eq(ToolText.finish_line1(21, 340000, true, 13), "21 pieces, $3,400.", "own not known")
	assert_eq(ToolText.finish_line2(5, GUESS, false, -1, false, "", 15, 21, 340000, true), "Takes off your last 5 pieces first. Passes the test. Suits about 90% of guests.")
	assert_eq(ToolText.finish_line2(13, GUESS), "Takes off your last 13 pieces first. Passes the test. Suits about 90% of guests.", "own not known")
	assert_eq(ToolText.finish_line2_keep(true, 5, 15), 2)
	assert_eq(ToolText.finish_line2_keep(false, 0, 15), 1)
