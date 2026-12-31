# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Simple's finish stays within the warning limits where the player's own
## part does (lead, 2026-12-30): its own pieces get a wider turn, leaning as
## much or more, a lean, a trim, or a brake run inside the way home before
## the turn the train takes too fast, and Simple stays short (CALM_LONGER).
## Where nothing within the limits fits, today's finish comes and its words
## say it is rough. Wild must beat Simple by 0.25 or 4 % of Simple's
## excitement, whichever is less.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## The park of the start being tested (_start).
var _park: Park = null


## The warning limits are 1.4 g sideways, 4.5 g into the seats and -1.0 g
## out of them (TrackRatings). At a limit is within it.
func test_past_limits_are_the_warning_limits() -> void:
	assert_false(TrackFinisher.past_limits(Vector3(1.4, 4.5, -1.0)), "at the limits is within them")
	assert_false(TrackFinisher.past_limits(Vector3(0.0, 1.0, 1.0)), "riding level")
	assert_true(TrackFinisher.past_limits(Vector3(1.41, 1.0, 1.0)), "sideways")
	assert_true(TrackFinisher.past_limits(Vector3(0.0, 4.51, 1.0)), "into the seats")
	assert_true(TrackFinisher.past_limits(Vector3(0.0, 1.0, -1.01)), "out of the seats")


## A curve too fast sideways may give way to each wider size up to large,
## the smallest first, and of each size to the lean it had first, then to
## each steeper one (TrackFinisher._wider_curves). A large curve has none.
func test_a_fast_curve_may_become_any_wider_curve_leaning_as_much_or_more() -> void:
	assert_eq(TrackFinisher._wider_curves(TrackLeads._curve_parts("curve_small_r")), [
		["curve_medium_r", "medium"], ["lean_curve_medium_r_b1", "medium"], ["lean_curve_medium_r_b2", "medium"],
		["curve_large_r", "large"], ["lean_curve_large_r_b1", "large"], ["lean_curve_large_r_b2", "large"],
	], "a flat small curve")
	assert_eq(TrackFinisher._wider_curves(TrackLeads._curve_parts("lean_curve_medium_l_b1")), [
		["lean_curve_large_l_b1", "large"], ["lean_curve_large_l_b2", "large"],
	], "a medium curve leaning 30 degrees")
	assert_eq(TrackFinisher._wider_curves(TrackLeads._curve_parts("lean_curve_medium_l_b2")), [["lean_curve_large_l_b2", "large"]], "leaning 60 degrees")
	assert_eq(TrackFinisher._wider_curves(TrackLeads._curve_parts("curve_large_l")), [], "large is the widest")
	for cand: Array in TrackFinisher._wider_curves(TrackLeads._curve_parts("curve_tight_l")):
		assert_not_null(TrackCatalog.piece(str(cand[0])), "%s is a piece" % cand[0])


## Wild must be more exciting than Simple's by 0.25 (WILD_MORE, 25
## hundredths) or by 4 % of Simple's excitement, whichever is less, and by
## 0.05 at least (WILD_LEAST), so the player can see it:
## Simple 0.00: 4 % is 0, so 5. Simple 0.35: 4 % is 1.4, rounded 1, so 5.
## Simple 1.12: 4 % is 4.48, rounded 4, so 5. Simple 1.25: 4 % is 5.
## Simple 1.50: 4 % is 6. Simple 2.50: 4 % is 10. Simple 6.25: 4 % is 25,
## the same as WILD_MORE. Simple 10.00: 4 % is 40, past WILD_MORE, so 25.
func test_wild_needs_a_quarter_or_four_percent_more() -> void:
	assert_eq(TrackFinisher.WILD_MORE, 25)
	assert_eq(TrackFinisher.WILD_LEAST, 5)
	assert_eq(TrackFinisher.wild_more(0), 5)
	assert_eq(TrackFinisher.wild_more(35), 5)
	assert_eq(TrackFinisher.wild_more(112), 5)
	assert_eq(TrackFinisher.wild_more(125), 5)
	assert_eq(TrackFinisher.wild_more(150), 6)
	assert_eq(TrackFinisher.wild_more(250), 10)
	assert_eq(TrackFinisher.wild_more(625), 25)
	assert_eq(TrackFinisher.wild_more(1000), 25)


## How many trim brakes a brake run needs (TrackFinisher._run_need), worked
## out by hand. A brake slows the train by 5 m/s^2 while any car is on it,
## so over a run of n pieces of 4 m and a train of length L, v^2 falls by
## 2 x 5 x (4 n + L). The pieces here are straights, which push nobody
## sideways, so the speed asked for is the speed the train has (lim 1.4 g)
## or, with lim 0 g, none at all: then the floor, 2 m/s, and the trims set
## no lower than TRIM_SLOWEST, 3.0 m/s.
func test_a_brake_run_counts_its_brakes_by_hand() -> void:
	var straight: TrackPiece = TrackCatalog.piece("straight")
	var loose: Vector3 = Vector3(1.4, 4.5, -1.0)
	var none: Vector3 = Vector3(0.0, 1.8, 0.2)
	# 12 m/s, asked for 12: slow enough already, no brakes.
	var a: Vector2 = TrackFinisher._run_need(straight, 12.0, 1, 2.0, loose, 12.0, 0.0, 2.5, 4.0)
	assert_eq(int(a.x), 0, "slow enough: %s" % a)
	assert_near(a.y, 12.0, 0.001)
	# From 12 m/s to 3 m/s, one car of 2.5 m: 144 - 9 = 135, so 13.5 m of
	# braking, less the car: 11.0 m, three pieces (12 m).
	var b: Vector2 = TrackFinisher._run_need(straight, 12.0, 1, 2.0, none, 12.0, 0.0, 2.5, 4.0)
	assert_eq(int(b.x), 3, "three brakes: %s" % b)
	assert_near(b.y, 3.0, 0.001)
	# The same, gaining 52 (m/s)^2 from the run to the piece (14 m/s there,
	# 12 at the run): 2^2 - 52 is under 3^2, so still 3 m/s and 3 brakes.
	var c: Vector2 = TrackFinisher._run_need(straight, 14.0, 1, 2.0, none, 12.0, 196.0 - 144.0, 2.5, 4.0)
	assert_eq(int(c.x), 3, "three brakes: %s" % c)
	# From 20 m/s, seven cars (17.5 m): 400 - 9 = 391, so 39.1 m, less the
	# train: 21.6 m, 5.4 pieces, so six.
	var d: Vector2 = TrackFinisher._run_need(straight, 20.0, 1, 2.0, none, 20.0, 0.0, 17.5, 4.0)
	assert_eq(int(d.x), 6, "six brakes: %s" % d)


## The closer stops when asked (TrackCloser.stop_now, the look after a brake
## run inside the way home): finished at once, with the best way it judged
## so far or none, and saying so. One that has finished stays as it is.
func test_a_closer_stops_when_asked() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 20, 30, 0, Fx.times("straight", 4), false)
	assert_not_null(r, "four straights out of the station")
	if r == null:
		return
	var c: TrackCloser = TrackCloser.new(p, r.id)
	c.step(1)
	assert_false(c.finished, "one node is not enough")
	c.stop_now()
	assert_true(c.finished, "stopped")
	assert_true(c.trace.has("stopped"), "and says so: %s" % c.trace)
	var done: TrackCloser = TrackCloser.new(p, r.id)
	var way: PackedStringArray = done.run_all()
	assert_false(way.is_empty(), "a way home")
	done.stop_now()
	assert_eq(done.route, way, "a finished closer keeps its way")
	assert_false(done.trace.has("stopped"), "and was not stopped")


# Four starts of the style bench (style_starts_eval.gd, STARTS=3), laid as
# it lays them on flat owned land 64 tiles wide: the station of 6 pieces at
# the given first tile, facing dir, then the pieces it built.

## A start of the bench and the ride it made, null when a piece is refused.
func _start(type: String, first: Vector2i, dir: int, ids: Array) -> Ride:
	var p: Park = Fx.park()
	var id: int = Fx.start(p, first.x, first.y, 0, dir, 6, type)
	if id == 0:
		return null
	_park = p
	return Fx.layout_more(p, p.rides.ride(id), ids)


## Simple's finish, run to its end.
func _simple(r: Ride) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(_park, r.id)
	f.run_all()
	return f


## Treetop Cycles 0 of the bench: up four and down five on flat ground, the
## open end still going down. The way home Simple found first (27 pieces,
## one of the player's taken off) turns round in two small curves (6 m)
## right after the drop, where its test felt 2.29 g sideways at about 11.6
## m/s: v^2 / r = 11.6^2 / 6 = 22.4 m/s^2, 2.3 g, past the 1.4 g limit. Now
## Simple keeps the way up to its last level piece before the turn and lays
## two trim brakes after it (_calm_run): at 4.9 m/s the same curves push
## 4.9^2 / 6 = 4.0 m/s^2, 0.41 g. Then it finds the way home again from the
## end of the brakes, within CALM_LONGER of the first way: 27 x 1.3 = 35.1,
## so 36 pieces at most. Built and tested for real, the ride stays within
## the warning limits.
func test_a_fast_turn_after_the_drop_gets_a_brake_run_before_it() -> void:
	var r: Ride = _start("treetop_cycles", Vector2i(21, 42), 0, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0",
		"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1"])
	assert_not_null(r, "the start is laid")
	if r == null:
		return
	var f: TrackFinisher = _simple(r)
	assert_false(f.route.is_empty(), "a way home: %s" % " | ".join(f.trace))
	if f.route.is_empty():
		return
	assert_true(bool(f.guess.get("passes", false)), "it passes: %s" % f.guess)
	assert_false(f.guess.has("rough"), "within the warning limits: %s" % f.guess)
	assert_false(TrackFinisher.past_limits(f.forces["added"]), "its own pieces: %s" % f.forces)
	var runs: Array = Array(f.trace).filter(func(line: String) -> bool: return line.begins_with("brake run of"))
	assert_false(runs.is_empty(), "a brake run inside the way: %s" % " | ".join(f.trace))
	assert_true(f.route.size() <= 36, "about a quarter longer at most: %d pieces" % f.route.size())
	# Built, the real test says the same.
	var done: CommandResult = _park.execute(f.command())
	assert_true(done.ok, "built: %s %s" % [done.error, done.data])
	if not done.ok:
		return
	Fx.run_test(_park, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes")
	assert_true(r.track.measurements != null and r.track.measurements.g_lateral <= TrackRatings.G_LAT_LIMIT,
		"1.4 g sideways at most: %s" % (Fx.describe(r.track.measurements) if r.track.measurements != null else "no measurements"))


## Corkscrew Coaster 0 of the bench: a climb on the chain to 39 m over flat
## ground and nothing more. Simple's way home turns round at the top, comes
## down 16 pieces to the ground and turns round again in two small curves
## (6 m) at the bottom at 24.8 m/s: 24.8^2 / 6 = 102.5 m/s^2, 10.4 g from
## the curve alone (its test felt 13.15 g in its 0.25 s windows). Brakes
## that bring the train into it at the 0.6 g Simple keeps to trim it to
## 4.8 m/s: (24.8^2 - 4.8^2) / (2 x 5) = 59.2 m of braking at 5 m/s^2, less
## the train's 15 m (6 cars of 2.5 m), is 44.2 m, 12 straights of 4 m. The
## way has room for 5 (half of what is left within the most a finish may
## add), so the wider curves come before a shorter brake run. The first
## curve of the turn becomes a large one (18 m) leaning 60 degrees:
## 24.8^2 / 18 = 34.2 m/s^2, 3.48 g level. In its middle riders feel
## sideways 3.48 x cos 60 - sin 60 = 0.87 g, and into the seats
## 3.48 x sin 60 + cos 60 = 3.51 g. Not enough: a medium one (10 m) at the
## same lean, 6.27 x 0.5 - 0.87 = 2.27 g sideways, or a large one leaning
## 30 degrees, 3.48 x 0.87 - 0.5 = 2.51 g. Where the curve leans in and out
## riders feel more than in its middle: the guess says 1.34 g sideways, and
## the real test 1.33 g and 4.31 g into the seats, within the warning
## limits.
func test_a_turn_with_no_room_to_slow_down_gets_a_wider_leaning_curve() -> void:
	var r: Ride = _start("corkscrew_coaster", Vector2i(31, 19), 2, ["slope_0_1:lift", "slope_1_2:lift", "slope_2_2:lift", "slope_2_2:lift", "slope_2_2:lift"])
	assert_not_null(r, "the start is laid")
	if r == null:
		return
	var f: TrackFinisher = _simple(r)
	assert_false(f.route.is_empty(), "a way home: %s" % " | ".join(f.trace))
	if f.route.is_empty():
		return
	var said: String = " | ".join(f.trace)
	assert_true(said.contains("made large (lean_curve_large_l_b2, "), "a large curve leaning 60 degrees: " + said)
	assert_true(bool(f.guess.get("passes", false)), "it passes: %s" % f.guess)
	assert_false(f.guess.has("rough"), "within the warning limits: %s" % f.guess)
	assert_false(TrackFinisher.past_limits(f.forces["added"]), "its own pieces: %s" % f.forces)
	var done: CommandResult = _park.execute(f.command())
	assert_true(done.ok, "built: %s %s" % [done.error, done.data])
	if not done.ok:
		return
	Fx.run_test(_park, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes")
	var m: RideMeasurements = r.track.measurements
	assert_true(m != null and m.g_lateral <= TrackRatings.G_LAT_LIMIT and m.g_vertical_max <= TrackRatings.G_UP_LIMIT,
		"within 1.4 g sideways and 4.5 g into the seats: %s" % Fx.describe(m))


## Wooden Coaster 0 of the bench: a climb on the chain over flat ground
## and a steep drop back down, the open end still going down steeply.
## Simple's way home pulls out of the drop in two pieces and turns round in
## two small curves right at its foot at 30.5 m/s: 30.5^2 / 6 = 155 m/s^2,
## 15.8 g from the curve alone (its test felt 18.73 g in its 0.25 s
## windows). Its first piece, the pull out, already pushes riders 5.04 g
## into the seats at 25.6 m/s, past the 4.5 g limit, and nothing calms it:
## it is no curve, and the open end is too steep for brakes before it. So
## the ride stays past the limits whatever comes after, and no brake run
## inside the way home is tried for the turn: it would make the ride longer
## for nothing. Nor would a wider curve do: the widest one leaning the most
## (18 m, 60 degrees) still pushes 30.5^2 / 18 / 9.81 = 5.27 g level and
## 5.27 x 0.5 - 0.87 = 1.77 g sideways, past 1.35. So the finish is the one
## Simple found first, and its words say it is rough, and how.
func test_a_turn_too_fast_for_any_curve_stays_rough_and_says_so() -> void:
	var r: Ride = _start("wooden_coaster", Vector2i(32, 12), 2, ["slope_0_1:lift", "slope_1_2:lift", "slope_2_2:lift", "slope_2_2:lift", "slope_2_2:lift",
		"slope_2_1", "slope_1_0", "slope_0_m1", "slope_m1_m2", "slope_m2_m2", "slope_m2_m2", "slope_m2_m2", "slope_m2_m2"])
	assert_not_null(r, "the start is laid")
	if r == null:
		return
	var f: TrackFinisher = _simple(r)
	assert_false(f.route.is_empty(), "a way home: %s" % " | ".join(f.trace))
	if f.route.is_empty():
		return
	var said: String = " | ".join(f.trace)
	assert_true(said.contains("piece 0 of the way (up, "), "the pull out stays: " + said)
	assert_false(said.contains("brake run of"), "no brake run: " + said)
	assert_true(bool(f.guess.get("passes", false)), "it passes: %s" % f.guess)
	assert_eq(str(f.guess.get("rough", "")), "added", "the finish's own pieces are rough: %s" % f.guess)
	assert_eq(int(f.guess.get("rough_what", 0)), 1, "sideways")
	assert_true(bool(f.guess.get("rough_turn", false)), "in a turn")
	assert_true(float(f.guess.get("rough_g", 0.0)) > 15.0, "more than the 15.8 g of the curve alone, give or take: %s" % f.guess)
	assert_false(TrackFinisher.past_limits(f.forces["own"]), "the player's part is within the limits: %s" % f.forces)
	var line: String = ToolText.finish_line2(f.take_off, f.guess)
	assert_true(line.contains("Rough: the finish takes a turn too fast (%.1f g sideways)." % float(f.guess["rough_g"])), line)


## Outrider Coaster 2 of the bench: up four, down four, a straight and a
## large curve. The first way home Simple finds is 11 pieces, within the
## warning limits, and its first piece pushes a little past Simple's own
## calm limits (the player's 1.23 g sideways plus 0.05). Nothing else fits
## there, so Simple lays one trim brake at the open end and finds the way
## home again, 29 pieces in all, as it did before brake runs had a length
## limit. CALM_LONGER would allow 11 x 1.3 = 14.3, so 15 pieces: that limit
## is for the new changes, and this brake run is the old one, so it stands.
func test_the_old_brake_run_for_a_calm_ride_keeps_its_length() -> void:
	var r: Ride = _start("outrider_coaster", Vector2i(38, 25), 3, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0",
		"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "curve_large_r"])
	assert_not_null(r, "the start is laid")
	if r == null:
		return
	var f: TrackFinisher = _simple(r)
	var said: String = " | ".join(f.trace)
	assert_true(said.contains("brake run of 1 at 10.8 m/s for the way's piece 0"), "one trim brake at the open end: " + said)
	assert_false(said.contains(" at most"), "not held to CALM_LONGER: " + said)
	assert_eq(f.route.size(), 29, "29 pieces, as before")
	assert_true(bool(f.guess.get("passes", false)), "it passes: %s" % f.guess)
	assert_false(f.guess.has("rough"), "within the warning limits: %s" % f.guess)


## Outrider Coaster 0 of the bench: the player's own drop ends in a medium
## curve (10 m) that pushes 2.21 g sideways in the test, at about
## sqrt(2.21 x 9.81 x 10) = 14.7 m/s. Simple's own pieces stay within the
## limits; the words say the player's part is the rough one.
func test_a_rough_part_of_the_players_says_so() -> void:
	var r: Ride = _start("outrider_coaster", Vector2i(38, 44), 0, ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift",
		"slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight", "curve_medium_l", "straight", "straight"])
	assert_not_null(r, "the start is laid")
	if r == null:
		return
	var f: TrackFinisher = _simple(r)
	assert_false(f.route.is_empty(), "a way home: %s" % " | ".join(f.trace))
	if f.route.is_empty():
		return
	assert_eq(str(f.guess.get("rough", "")), "own", "the player's part is rough: %s" % f.guess)
	assert_eq(int(f.guess.get("rough_what", 0)), 1, "sideways")
	var own: Vector3 = f.forces["own"]
	assert_true(own.x > TrackRatings.G_LAT_LIMIT, "past 1.4 g: %s" % own)
	assert_near(float(f.guess["rough_g"]), own.x, 0.001)
	assert_false(TrackFinisher.past_limits(f.forces["added"]), "Simple's own pieces are within the limits: %s" % f.forces)
	assert_true(ToolText.finish_line2(f.take_off, f.guess).contains("The part you built is rough: %.1f g sideways." % own.x), ToolText.finish_line2(f.take_off, f.guess))
