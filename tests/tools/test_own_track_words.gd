# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## A piece that runs into its own track says so in plain words. No piece number:
## a beginner does not count pieces.


func test_the_own_track_reason_has_no_piece_number() -> void:
	var park: Park = Fx.park(32)
	for segment: int in [0, 1, 7, 26]:
		var text: String = ToolText.reason(park, CommandResult.failure("own_track", {"segment": segment}))
		assert_false(text.contains("(piece") or text.contains("piece "+str(segment + 1)), text)
		assert_false(text.contains(str(segment + 1)), text)
		assert_true(text.begins_with("The track would run into itself"), text)
		assert_true(text.length() < 100, text)
