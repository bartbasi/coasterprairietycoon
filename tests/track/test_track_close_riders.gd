# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Close circuit weighs a way home by what riders feel on it past the rest of
## the ride (TrackCloser.guests), as the ratings count forces, and picks
## between ways that ride alike by the less rough, then the shorter. Its
## gentle searches make a flat curve that pushes harder than the rest of the
## ride cost more, and a flat curve thrown the other way at once too.


## The riders' count by hand, with the ratings' steps (TrackRatings.compute):
## sideways 1.5 to intensity and 1.5 to nausea for each g (3.0), up past 1 g
## 1.0 and 0.5 (1.5), down past 0 g 1.0 and 1.0 (2.0).
## Way: 1.0 g sideways, 3.0 g up, -0.5 g down. Part: 0.6, 2.0 and 0.2.
##   sideways 1.0 - 0.6 = 0.4 g past the part: 0.4 x 3.0 = 1.2
##   up 3.0 - 2.0 = 1.0 g past the part: 1.0 x 1.5 = 1.5
##   down 0.5 g past 0 g, where the part never goes: 0.5 x 2.0 = 1.0
##   in all 3.7.
## With no part: sideways 1.0 x 3.0 = 3.0, up (3.0 - 1.0) x 1.5 = 3.0, down
## 1.0: 7.0. A part that pushes harder everywhere: 0.
func test_riders_count_what_a_way_adds_to_the_rest_of_the_ride() -> void:
	var way: Dictionary = {"g_lat": 1.0, "g_vert": 3.0, "g_vert_min": -0.5}
	assert_near(TrackCloser.guests(way, {"g_lat": 0.6, "g_vert": 2.0, "g_vert_min": 0.2}), 3.7, 1.0e-9)
	assert_near(TrackCloser.guests(way, {}), 7.0, 1.0e-9)
	assert_near(TrackCloser.guests(way, {"g_lat": 1.3, "g_vert": 3.5, "g_vert_min": -0.8}), 0.0, 1.0e-9)
	# A part that goes below 0 g already: only what the way adds past it.
	# 0.5 - 0.3 = 0.2 g past the part's -0.3 g: 0.2 x 2.0 = 0.4.
	assert_near(TrackCloser.guests({"g_lat": 0.0, "g_vert": 1.0, "g_vert_min": -0.5}, {"g_lat": 0.5, "g_vert": 2.0, "g_vert_min": -0.3}), 0.4, 1.0e-9)


## Which of two judged ways is the better choice.
func test_the_way_riders_like_wins_then_the_less_rough_then_the_shorter() -> void:
	var long: PackedStringArray = _way(20, 0)
	var short: PackedStringArray = _way(12, 0)
	var fails: Dictionary = {"bad": TrackCloser.BAD_FAIL + 2.0, "guests": 0.0}
	var rough_ok: Dictionary = {"bad": 3.0, "guests": 5.0}
	# A way that stalls or comes in too fast loses to any that gets home.
	assert_true(TrackCloser._better(rough_ok, long, fails, short))
	assert_false(TrackCloser._better(fails, short, rough_ok, long))
	# Riders first: 0.0 beats 0.4 (past GUESTS_SAME, 0.3), though that way is
	# less rough.
	var liked: Dictionary = {"bad": 1.5, "guests": 0.0}
	var smooth: Dictionary = {"bad": 0.8, "guests": 0.4}
	assert_true(TrackCloser._better(liked, long, smooth, short))
	assert_false(TrackCloser._better(smooth, short, liked, long))
	# Riders alike (0.2 and 0.0, within GUESTS_SAME): the less rough wins,
	# 0.8 against 1.0 (past BAD_SAME, 0.07).
	var a: Dictionary = {"bad": 0.8, "guests": 0.2}
	var b: Dictionary = {"bad": 1.0, "guests": 0.0}
	assert_true(TrackCloser._better(a, long, b, short))
	assert_false(TrackCloser._better(b, short, a, long))
	# Alike in both (0.8 and 0.85, within BAD_SAME): the shorter wins, so a
	# longer way never wins on a difference riders would not feel.
	var c: Dictionary = {"bad": 0.85, "guests": 0.1}
	var d: Dictionary = {"bad": 0.8, "guests": 0.0}
	assert_true(TrackCloser._better(c, short, d, long))
	assert_false(TrackCloser._better(d, long, c, short))
	# But fewer pieces on the chain first: 22 pieces on the flat beat 18
	# with a climb of 2 on the chain.
	var flat: PackedStringArray = _way(22, 0)
	var lifted: PackedStringArray = _way(18, 2)
	assert_true(TrackCloser._better(d, flat, c, lifted))
	assert_false(TrackCloser._better(c, lifted, d, flat))


## Speed to spare at the station (judge's "slowest" at least SPARE_SPEED,
## 2.5 m/s) wins between ways riders like about as much: within
## GUESTS_CLEAR (1.0, about 0.33 g sideways) of each other. A way riders
## like clearly less never wins for it. And a way with no chain that gets
## home wins over one with the chain, however riders like them.
func test_speed_to_spare_wins_between_ways_riders_like_about_as_much() -> void:
	var long: PackedStringArray = _way(20, 0)
	var short: PackedStringArray = _way(12, 0)
	# 0.5 against 0.2 is within GUESTS_CLEAR: the way that keeps 3 m/s wins
	# over the one that comes down to 1 m/s, though that one is smoother and
	# shorter.
	var spare: Dictionary = {"bad": 1.0, "guests": 0.5, "slowest": 3.0}
	var slow: Dictionary = {"bad": 0.8, "guests": 0.2, "slowest": 1.0}
	assert_true(TrackCloser._better(spare, long, slow, short))
	assert_false(TrackCloser._better(slow, short, spare, long))
	# 1.5 against 0.2 is past it: riders like the slow way clearly more.
	var rough: Dictionary = {"bad": 1.0, "guests": 1.5, "slowest": 3.0}
	assert_true(TrackCloser._better(slow, short, rough, long))
	assert_false(TrackCloser._better(rough, long, slow, short))
	# No chain first, even where riders like the way with the chain more.
	var lifted: PackedStringArray = _way(18, 2)
	var liked: Dictionary = {"bad": 0.8, "guests": 0.2, "slowest": 3.0}
	assert_true(TrackCloser._better(rough, long, liked, lifted))
	assert_false(TrackCloser._better(liked, lifted, rough, long))


## A way of n pieces, the last lifts of them on the chain.
func _way(n: int, lifts: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for i: int in n:
		out.append("slope_0_1:lift" if i >= n - lifts else "straight")
	return out


## Only a flat curve counts for a turn thrown the other way at once: a
## leaned curve needs a roll piece before it turns the other way, and a
## straight or a roll piece does not turn. A leaning curve enters and leaves
## level, so it counts as a flat one.
func test_only_flat_curves_count_for_a_turn_thrown_the_other_way() -> void:
	assert_eq(TrackCloser.Search.flat_hand(TrackCatalog.piece("curve_small_l")), -1)
	assert_eq(TrackCloser.Search.flat_hand(TrackCatalog.piece("curve_large_r")), 1)
	assert_eq(TrackCloser.Search.flat_hand(TrackCatalog.piece("lean_curve_medium_l_b2")), -1, "a leaning curve enters and leaves level")
	assert_eq(TrackCloser.Search.flat_hand(TrackCatalog.piece("curve_medium_r_b1")), 0)
	assert_eq(TrackCloser.Search.flat_hand(TrackCatalog.piece("straight")), 0)
	assert_eq(TrackCloser.Search.flat_hand(TrackCatalog.piece("bank_0_r1")), 0)
	assert_eq(TrackCloser.Search.flat_hand(null), 0)
