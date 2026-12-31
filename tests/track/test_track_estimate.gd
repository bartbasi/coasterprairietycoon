# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## TrackBuilder.estimate(): the speed and forces the builder shows for the
## ghost piece (UX 4.10), against hand numbers. The guess moves the whole
## train, as the physics does, so the layouts are picked to make the hand
## numbers exact for a train of any length.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const G: float = 9.81


## Station at (10, 30) heading east; a chain lift to 17 m (flat to gentle
## +3 m, six gentle pieces +12 m, gentle to flat +2 m); four straights on top,
## longer than the 15 m train; the same way back down; two straights at the
## foot, longer than half the train. The build point is after those.
func _plateau(p: Park) -> Ride:
	var ids: Array = ["slope_0_1:lift"]
	ids.append_array(Fx.times("slope_1_1:lift", 6))
	ids.append("slope_1_0:lift")
	ids.append_array(Fx.times("straight", 4))
	ids.append("slope_0_m1")
	ids.append_array(Fx.times("slope_m1_m1", 6))
	ids.append("slope_m1_0")
	ids.append_array(Fx.times("straight", 2))
	return Fx.layout(p, 10, 30, 0, ids, false)


func _cmd(r: Ride, piece: String, modifier: String = "", front: bool = true) -> Dictionary:
	return TrackArea.track_build(r.id, front, piece, modifier)


## With no friction or drag, the chain lets go when the train's rear leaves
## the lift. The whole train is then on the top at 17 m, at the lift speed,
## 4.5 m/s. When its middle reaches the build point, all of it is on level
## track at the ground, so v^2 = 4.5^2 + 2 x 9.81 x 17 = 20.25 + 333.54
## = 353.79 and v = 18.81 m/s, for one car or six.
## A flat large curve then pushes sideways by v^2 k / g, with k the peak
## curvature (pi / 2) / (0.75 L) for a 90 degree turn with a quarter of its
## length L = 29.77 m easing in at each end: k = 0.07036 per m, and
## 353.79 x 0.07036 / 9.81 = 2.54 g. Up and down it is 1 g all the way.
func test_speed_at_the_foot_and_a_flat_curve_match_the_hand_numbers() -> void:
	for cars: int in [1, 6]:
		var p: Park = Fx.park()
		var r: Ride = _plateau(p)
		assert_not_null(r, "built")
		if r == null:
			return
		var t: TrackRide = r.track
		t.cars = cars
		t.friction = 0.0
		t.drag = 0.0
		var v2: float = 4.5 * 4.5 + 2.0 * G * 17.0
		var e: Dictionary = TrackBuilder.estimate(p, _cmd(r, "curve_large_r"))
		var piece: TrackPiece = TrackCatalog.piece("curve_large_r")
		var k: float = (PI / 2.0) / (0.75 * piece.length)
		print("    %d cars: foot %.3f m/s (hand %.3f), large curve %.3f g sideways (hand %.3f), vertical %.3f to %.3f" % [cars, e["speed"], sqrt(v2), e["g_lat"], v2 * k / G, e["g_vert_min"], e["g_vert"]])
		assert_near(float(e["speed"]), sqrt(v2), 0.01, "speed at the foot, %d cars" % cars)
		assert_near(float(e["g_lat"]), v2 * k / G, 0.03, "sideways on the curve, %d cars" % cars)
		assert_near(float(e["g_vert"]), 1.0, 0.001)
		assert_near(float(e["g_vert_min"]), 1.0, 0.001)
		assert_false(bool(e["stalls"]))


## The medium loop at the same foot speed, for one car, 2.5 m long. The top
## is H = 13.50 m up, with curvature k = 0.2169 per m (radius R = 4.61 m).
## With its middle at the top, the car's ends lie 1.25 m to each side,
## a = 1.25 / 4.61 = 0.271 rad round the curve, so its mean height is below
## the top by R (1 - sin a / a) = 4.61 x 0.0122 = 0.056 m. At the top then
## v^2 = 353.79 - 2 x 9.81 x (13.50 - 0.056) = 90.0 (v = 9.49 m/s).
## Upside down the seat pushes the rider toward the center by
## v^2 k - g = 90.0 x 0.2169 - 9.81 = 9.71 m/s^2, so 0.99 g, the least on
## the loop. A steady speed of 18.81 m/s all the way round would give far
## more; the estimate follows the height. (A longer train is faster still
## over the top, because more of it is lower down.)
func test_a_loop_slows_at_the_top_as_the_hand_numbers_say() -> void:
	var p: Park = Fx.park()
	var r: Ride = _plateau(p)
	if r == null:
		fail("not built")
		return
	var t: TrackRide = r.track
	t.cars = 1
	t.friction = 0.0
	t.drag = 0.0
	var e: Dictionary = TrackBuilder.estimate(p, _cmd(r, "loop_medium_r"))
	var piece: TrackPiece = TrackCatalog.piece("loop_medium_r")
	var a: float = 1.25 * 0.2169
	var below: float = (1.0 - sin(a) / a) / 0.2169
	var v2_top: float = 4.5 * 4.5 + 2.0 * G * 17.0 - 2.0 * G * (piece.top - below)
	var hand: float = (v2_top * 0.2169 - G) / G
	print("    loop: least %.3f g (hand %.3f), most %.2f g; a steady 18.81 m/s would give %.2f g" % [e["g_vert_min"], hand, e["g_vert"], piece.forces(18.81).y])
	assert_near(float(e["g_vert_min"]), hand, 0.02, "at the top")
	assert_true(float(e["g_vert"]) < piece.forces(18.81).y, "less than at a steady speed")
	assert_true(float(e["g_vert"]) > 3.0, "the bottom of a loop presses hard")
	assert_false(bool(e["stalls"]))


## With friction and drag, the estimate is what the train really has there,
## measured on the test lap three straights after the foot of the hill. The
## estimate is made before the rest is built. Both move the whole train, so
## they agree within 0.05 m/s for one car or six. (Six cars are slower here
## than one: the chain lets go once the rear leaves the lift, and a train
## lying over the crest has its middle below the top.)
func test_the_estimate_matches_the_train() -> void:
	for cars: int in [1, 6]:
		var p: Park = Fx.park()
		var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(6) + Fx.times("straight", 3), false)
		if r == null:
			fail("not built")
			return
		var t: TrackRide = r.track
		t.cars = cars
		var at: int = t.segments.size()
		var e: Dictionary = TrackBuilder.estimate(p, _cmd(r, "straight"))
		var rest: Array = Fx.times("straight", 3)
		rest.append_array(["curve_large_r", "curve_large_r"])
		rest.append_array(Fx.times("straight", 16))
		rest.append_array(Fx.times("straight:brake", 6))
		assert_not_null(Fx.layout_more(p, r, rest), "rest built")
		var close: Dictionary = TrackBuilder.close_circuit(p, r.id)
		assert_true(p.execute(close).ok, "closed")
		t.cars = cars
		t.reset_trains()
		t.start_test()
		var start: float = t.segment_start(at)
		var seen: float = -1.0
		for tick: int in 20 * 120:
			t.step()
			var tr: TrackTrain = t.trains[0]
			if tr.front - 0.5 * t.train_length() >= start:
				seen = tr.speed
				break
		print("    on the flat, %d cars (%.1f m): estimate %.3f m/s, train %.3f m/s" % [cars, t.train_length(), e["speed"], seen])
		assert_near(float(e["speed"]), seen, 0.05, "the train's speed, %d cars" % cars)


## Station (a 24 m platform; the train waits with its front 1 m from the end)
## and three straights. The platform pushes the train at 2 m/s until its
## rear leaves, and the station's tyres go on along the level straights
## after it (TrackRide._tyre_end), over a straight next too: the train's
## middle reaches the build point at 2 m/s.
## A 3 m climb next (12 m long) with no chain: the tyres push until the
## train's rear (15 m behind its front) leaves the last straight, with its
## front 3 m past the climb. Taking the climb as h = 3 (x / 12)^2, the mean
## height over the train is then (12 x 1 + 3 x 3) / 15 = 1.4 m, and with
## its middle at the top it is at least (11.4 + 7.5 x 3) / 15 = 2.26 m.
## Rising 0.86 m takes v^2 = 2 x 9.81 x 0.86 = 16.9, and it has 4: it
## stalls. With the chain it does not, nor on the flat or going down.
func test_a_climb_with_no_chain_stalls() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.times("straight", 3), false)
	if r == null:
		fail("not built")
		return
	var flat: Dictionary = TrackBuilder.estimate(p, _cmd(r, "straight"))
	assert_near(float(flat["speed"]), 2.0, 0.01, "speed after the straights")
	assert_false(bool(flat["stalls"]), "flat")
	assert_true(bool(TrackBuilder.estimate(p, _cmd(r, "slope_0_1"))["stalls"]), "a climb with no chain")
	assert_false(bool(TrackBuilder.estimate(p, _cmd(r, "slope_0_1", "lift"))["stalls"]), "with the chain")
	assert_false(bool(TrackBuilder.estimate(p, _cmd(r, "slope_0_m1"))["stalls"]), "down")


## No guess ({}) at the back end (the train gets there at the end of its
## lap), for a closed circuit, or for anything but a well formed track_build.
## The track tool then shows no speed.
func test_no_guess_where_the_speed_is_not_known() -> void:
	var p: Park = Fx.park()
	var r: Ride = _plateau(p)
	if r == null:
		fail("not built")
		return
	assert_false(TrackBuilder.estimate(p, _cmd(r, "straight")).is_empty(), "the front end has one")
	assert_true(TrackBuilder.estimate(p, _cmd(r, "straight", "", false)).is_empty(), "back end")
	assert_true(TrackBuilder.estimate(p, {"type": "track_remove_last", "ride": r.id}).is_empty(), "other command")
	assert_true(TrackBuilder.estimate(p, _cmd(r, "no_such_piece")).is_empty(), "unknown piece")
	assert_true(TrackBuilder.estimate(p, {"type": "track_build", "ride": "x", "piece": 5}).is_empty(), "bad fields")
	var p2: Park = Fx.park()
	var closed: Ride = Fx.layout(p2, 10, 30, 0, Fx.hill(4))
	assert_not_null(closed, "a closed ride")
	if closed != null:
		assert_true(closed.track.is_circuit_complete())
		assert_true(TrackBuilder.estimate(p2, _cmd(closed, "straight")).is_empty(), "closed circuit")
