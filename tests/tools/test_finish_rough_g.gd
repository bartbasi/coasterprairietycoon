# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The g in the rough words of Finish it for me (ToolText.past_g, review
## R47-L1). The warning limits have one place (TrackRatings: 1.4 g sideways,
## 4.5 g into the seats, -1.0 g out of them), so a ride just past one, shown
## with one place, would read as at the limit. Worked out by hand:
## - 1.43 g sideways shows as 1.4 with one place, the limit: two places,
##   1.43. 1.401 is 1.40 with two, rounded away from the limit 1.41.
## - 1.46 g sideways is 1.5 with one place, past the limit: it stays 1.5.
## - 4.53 g into the seats is 4.5, the limit: 4.53. 4.56 is 4.6.
## - -1.04 g out of the seats is -1.0, the limit: -1.04. -1.001 rounds away
##   from the limit, down, to -1.01. -1.06 is -1.1.


func test_a_g_just_past_a_limit_never_reads_as_the_limit() -> void:
	assert_eq(ToolText.past_g(1.43, 1), "1.43")
	assert_eq(ToolText.past_g(1.401, 1), "1.41")
	assert_eq(ToolText.past_g(1.46, 1), "1.5")
	assert_eq(ToolText.past_g(4.53, 2), "4.53")
	assert_eq(ToolText.past_g(4.56, 2), "4.6")
	assert_eq(ToolText.past_g(-1.04, 3), "-1.04")
	assert_eq(ToolText.past_g(-1.001, 3), "-1.01")
	assert_eq(ToolText.past_g(-1.06, 3), "-1.1")


## The words themselves, near the limits and far past them, where one place
## stays (the cases in test_track_finish.gd).
func test_the_rough_words_show_a_g_past_the_limit() -> void:
	var own_side: Dictionary = {"passes": true, "rough": "own", "rough_what": 1, "rough_g": 1.43}
	assert_eq(ToolText.finish_rough_words(own_side), "The part you built is rough: 1.43 g sideways.")
	var own_up: Dictionary = {"passes": true, "rough": "own", "rough_what": 2, "rough_g": 4.52}
	assert_eq(ToolText.finish_rough_words(own_up), "The part you built is rough: 4.52 g into the seats.")
	var own_lift: Dictionary = {"passes": true, "rough": "own", "rough_what": 3, "rough_g": -1.02}
	assert_eq(ToolText.finish_rough_words(own_lift), "The part you built is rough: riders lift out of their seats (-1.02 g).")
	var turn: Dictionary = {"passes": true, "rough": "added", "rough_what": 1, "rough_g": 1.44, "rough_turn": true}
	assert_eq(ToolText.finish_rough_words(turn), "Rough: the finish takes a turn too fast (1.44 g sideways).")
	var top: Dictionary = {"rough": "added", "rough_what": 3, "rough_g": -1.02, "rough_turn": false}
	assert_eq(ToolText.finish_rough_words(top), "Rough: the finish goes over a top too fast (-1.02 g).")
	var far: Dictionary = {"passes": true, "rough": "added", "rough_what": 1, "rough_g": 7.84, "rough_turn": true}
	assert_eq(ToolText.finish_rough_words(far), "Rough: the finish takes a turn too fast (7.8 g sideways).")
	# The short forms say no number, as before.
	assert_eq(ToolText.finish_rough_words(turn, true), "Rough: it takes a turn too fast.")
	assert_eq(ToolText.finish_rough_words(own_side, true), "Your part is rough.")


## Every g past a limit, in steps of 0.001 g up to 1.6 g past it, shows as
## a number past the limit and at most 0.05 g from the g itself (one place
## rounds by 0.05 at most, two places away from the limit by under 0.01).
func test_every_g_past_a_limit_shows_past_it_and_close_to_it() -> void:
	var limits: Array[float] = [TrackRatings.G_LAT_LIMIT, TrackRatings.G_UP_LIMIT, TrackRatings.G_DOWN_LIMIT]
	for what: int in [1, 2, 3]:
		var limit: float = limits[what - 1]
		var bad: int = 0
		for i: int in range(1, 1601):
			var g: float = limit - 0.001 * i if what == 3 else limit + 0.001 * i
			var shown: float = ToolText.past_g(g, what).to_float()
			var past: bool = shown < limit if what == 3 else shown > limit
			if not past or absf(shown - g) > 0.0501:
				bad += 1
				if bad <= 3:
					fail("what %d: %.4f g shows as %s" % [what, g, ToolText.past_g(g, what)])
		assert_eq(bad, 0, "what %d: every g past the limit shows past it" % what)
