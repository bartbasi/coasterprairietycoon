# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A water coaster's splash: its boats ride coaster track, with no current,
## and a splash pool drags at their hulls (TrackRide.SPLASH_HULL), so it
## slows them a lot but never stops them, and counts as a splash.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## Station heading east; a lift to 17 m (flat to gentle 3 m, six gentle
## pieces 12 m, gentle to flat 2 m) and the same way down to the ground; two
## level straights, then ends (pool or two more straights), two straights
## more and, with close, the closing route.
func _ride(p: Park, ends: Array, close: bool = true) -> Ride:
	var ids: Array = Fx.hill(6)
	ids.append_array(["straight", "straight"])
	ids.append_array(ends)
	ids.append_array(["straight", "straight"])
	return Fx.layout(p, 4, 30, 0, ids, close, true, "water_coaster")


## On level track in the pool the boats slow by friction, air drag and the
## water: v dv/ds = -(mu + K v^2), K = drag + SPLASH_HULL = 0.0002 + 0.05 =
## 0.0502 /m, mu = 0.12 m/s^2, so between two points d meters apart
##   v2^2 = (v1^2 + mu/K) e^(-2 K d) - mu/K, mu/K = 2.3904.
## Worked: from 15 m/s over 6 m, 227.3904 x e^(-0.6024) - 2.3904 = 227.3904 x
## 0.547496 - 2.3904 = 122.105, so 11.050 m/s. Over the pool's whole 8 m
## from 15 m/s: 227.3904 x 0.447893 - 2.3904 = 99.456, 9.973 m/s: a third of
## the speed gone in two tiles, and the boat runs on.
## The step takes the drag at the speed a step starts with and moves at the
## speed it ends with (semi-implicit Euler, dt = 1/200 s), so each meter
## costs about 1.5 x K v dt more than the formula: 1.5 x 0.0502 x 15 x
## 0.005 = 0.56 %. Over the 5.7 m/s the pool takes here that is 0.03 m/s.
func test_the_pool_slows_the_boats_by_the_hand_formula() -> void:
	var k: float = TrackRide.DRAG + TrackRide.SPLASH_HULL
	var mu: float = TrackRide.FRICTION
	assert_near(sqrt((225.0 + mu / k) * exp(-2.0 * k * 6.0) - mu / k), 11.050, 0.001, "the worked example")
	assert_near(sqrt((225.0 + mu / k) * exp(-2.0 * k * 8.0) - mu / k), 9.973, 0.001, "the whole pool")
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, ["splash_pool"])
	assert_not_null(r, "built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.reset_trains()
	t.start_test()
	var pool: int = -1
	for i: int in t.segments.size():
		if t.segments[i].piece == "splash_pool":
			pool = i
			break
	var a: float = t.segment_start(pool)
	var b: float = t.segment_start(pool + 1)
	var s1: float = -1.0
	var v1: float = 0.0
	var s2: float = -1.0
	var v2: float = 0.0
	for tick: int in 20 * 200:
		t.step()
		var tr: TrackTrain = t.trains[0]
		var mid: float = tr.front - 0.5 * t.train_length()
		if mid > a and mid < b:
			if s1 < 0.0:
				s1 = mid
				v1 = tr.speed
			s2 = mid
			v2 = tr.speed
		elif s1 >= 0.0:
			break
	var d: float = s2 - s1
	var want: float = sqrt((v1 * v1 + mu / k) * exp(-2.0 * k * d) - mu / k)
	print("    pool: %.3f m/s, then %.3f m/s after %.2f m; hand formula %.3f" % [v1, v2, d, want])
	assert_true(d > 6.0, "measured over %.2f m of the pool" % d)
	assert_true(v1 > 12.0, "hit fast: %.2f m/s" % v1)
	assert_true(v2 <= want, "the step brakes a little harder, never softer")
	assert_near(v2, want, 0.05, "speed across the pool")


## The test lap runs through: the splash counts at the speed the boats hit
## the water, and the builder's guess of the speed after the pool knows the
## water. With the guess's own friction left aside, a pool keeps
## e^(-2 x 0.05 x 8) = 0.449 of v^2 where two straights keep nearly all of
## it, so the guessed v^2 after it is about 0.45 of the one without.
func test_the_splash_counts_and_the_guess_knows_the_pool() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, ["splash_pool"])
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	assert_eq(r.test_fail, "", "the lap runs through")
	var m: RideMeasurements = r.track.measurements
	assert_not_null(m)
	if m == null:
		return
	print("    splash at %.2f m/s, E %.2f, why %s" % [m.splash_speed, r.excitement / 100.0, r.why])
	assert_true(m.splash_speed > 12.0 and m.splash_speed < 20.0, "splash %.2f m/s" % m.splash_speed)
	# The guess, on the same track built only up to two straights after the
	# pool, and on one with two plain straights there instead.
	var q: Park = Fx.park(96)
	var with_pool: Ride = _ride(q, ["splash_pool"], false)
	var plain: Ride = _ride(Fx.park(96), ["straight", "straight"], false)
	assert_true(with_pool != null and plain != null, "both built")
	if with_pool == null or plain == null:
		return
	var vp: float = with_pool.track.end_speed()
	var vs: float = plain.track.end_speed()
	print("    guess after the pool %.2f m/s, after straights %.2f m/s, v^2 ratio %.3f" % [vp, vs, vp * vp / (vs * vs)])
	assert_true(vp * vp / (vs * vs) > 0.4 and vp * vp / (vs * vs) < 0.5, "the guess slows in the pool")


## Only the pool drags: the same boats over two plain straights keep their
## speed but for friction and air, and a ride with no pool has no splash.
func test_no_pool_no_splash() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, ["straight", "straight"])
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	assert_eq(r.test_fail, "")
	assert_near(r.track.measurements.splash_speed, 0.0, 0.0001, "no splash")
