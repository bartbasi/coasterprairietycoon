# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Train physics on layouts worked out by hand. The layouts are built with
## the real commands on a flat park at height 0; the trains then run on the
## TrackRide alone, with no ride store, so only the physics is tested.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const G: float = 9.81


## Station at (10, 30) heading east; a lift to 17 m (flat to gentle 3 m, six
## gentle pieces 12 m, gentle to flat 2 m) and the same way down to the
## ground; a medium loop; a turnaround of two large curves; 14 straights and
## 6 brakes home; then the closing route.
func _loop_ride(p: Park) -> Ride:
	var ids: Array = Fx.hill(6)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 14))
	ids.append_array(Fx.times("straight:brake", 6))
	return Fx.layout(p, 10, 30, 0, ids)


## The same start with a 13 m hill and no loop, and no brakes: closed by the
## plain route, which never adds a brake.
func _plain_ride(p: Park) -> Ride:
	var ids: Array = Fx.hill(4)
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 10))
	return Fx.layout(p, 10, 30, 0, ids, true, false)


## Mean rail height under the train: the train's height for its energy.
func _mean_height(t: TrackRide, tr: TrackTrain) -> float:
	var len: float = t.train_length()
	var sum: float = 0.0
	for k: int in 21:
		var w: float = 0.5 if k == 0 or k == 20 else 1.0
		sum += w * t.height_at_distance(tr.front - len * float(k) / 20.0)
	return sum / 20.0


## True when a lift, a brake or the station is under the train.
func _pushed(t: TrackRide, tr: TrackTrain) -> bool:
	var a: int = t.segment_at(tr.front - t.train_length())
	var b: int = t.segment_at(tr.front)
	var i: int = a
	while true:
		if t.segments[i].flags & (TrackSegment.FLAG_LIFT | TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_STATION) != 0:
			return true
		if i == b:
			break
		i = (i + 1) % t.segments.size()
	return false


func _index_of(t: TrackRide, piece: String) -> int:
	for i: int in t.segments.size():
		if t.segments[i].piece == piece:
			return i
	return -1


## A one car train with no friction and no drag keeps v^2 / 2 + g h, with h
## the mean height under it, wherever nothing pushes or brakes it: down the
## drop, round the loop, through the curves.
##
## The step is semi-implicit Euler: v += a dt, then s += v dt, with dt = 1/200
## s. Worked on a spring (a = -w^2 s), that step keeps
## v^2 / 2 + w^2 s^2 / 2 + (dt / 2) a v exactly, so the plain energy wobbles
## by (dt / 2) a v and does not grow. Gravity along the track is at most g, so
## the wobble is at most 0.0025 x 9.81 x 18.81 = 0.46 J/kg on this ride, and
## the corrected sum should hold to a few hundredths.
func test_energy_is_kept_without_losses() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_ride(p)
	assert_not_null(r, "loop ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.friction = 0.0
	t.drag = 0.0
	t.cars = 1
	t.reset_trains()
	t.start_test()
	var e0: float = -1.0
	var m0: float = 0.0
	var worst: float = 0.0
	var worst_mod: float = 0.0
	var samples: int = 0
	for tick: int in 20 * 300:
		t.step()
		var tr: TrackTrain = t.trains[0]
		if tr.phase != TrackTrain.Phase.RUN or _pushed(t, tr):
			# Stop at the brakes home: they take energy out on purpose.
			if e0 >= 0.0:
				break
			continue
		var e: float = tr.speed * tr.speed * 0.5 + G * _mean_height(t, tr)
		var e_mod: float = e + 0.5 * TrackRide.DT * tr.accel * tr.speed
		if e0 < 0.0:
			e0 = e
			m0 = e_mod
		worst = maxf(worst, absf(e - e0))
		worst_mod = maxf(worst_mod, absf(e_mod - m0))
		samples += 1
	print("    energy %.3f J/kg, plain sum wobbles %.4f, corrected sum %.4f, over %d ticks" % [e0, worst, worst_mod, samples])
	assert_true(samples > 200, "free running ticks: %d" % samples)
	assert_true(worst < 0.46, "plain energy wobbles %.4f of %.3f" % [worst, e0])
	assert_true(worst_mod < 0.05, "corrected energy drifts %.4f of %.3f" % [worst_mod, e0])


## Speed at the foot of the drop, and in the loop, against the hand numbers.
##
## The chain lets the train go at the top at 4.5 m/s (lift speed: the middle
## of the type's 3 to 6 m/s range). The top of the crest is at 17 m. At the
## foot (0 m), with no losses:
##   v^2 = 4.5^2 + 2 x 9.81 x 17 = 20.25 + 333.54 = 353.79, v = 18.81 m/s.
## In the loop, with the train's mean height h the speed is
## v^2 = 353.79 - 2 x 9.81 x h. With the loop's top at H and its bend there of
## radius 1 / k (both from the piece's shape), a rider upside down at the top
## is pressed into the seat by g_top = v^2 k / 9.81 - 1.
## The medium loop (printed below): H = 13.50 m and k = 0.2169 /m. A point at
## the top: v^2 = 353.79 - 264.87 = 88.92, v = 9.43 m/s, g_top = 88.92 x
## 0.2169 / 9.81 - 1 = 0.97 g. The 2.5 m car centered on the top sits 0.06 m
## lower on average, so it keeps 1.2 m^2/s^2 more: v = 9.49 m/s, g_top 0.99.
func test_drop_and_loop_match_the_hand_numbers() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_ride(p)
	assert_not_null(r, "loop ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.friction = 0.0
	t.drag = 0.0
	t.cars = 1
	t.reset_trains()
	t.start_test()
	var loop: int = _index_of(t, "loop_medium_r")
	var loop_start: float = t.segment_start(loop)
	var loop_end: float = t.segment_start(loop + 1)
	var foot_speed: float = -1.0
	var best_h: float = -1.0
	var top_speed: float = 0.0
	var top_g: float = 0.0
	var top_k: float = 0.0
	var mean_h: float = 0.0
	for tick: int in 20 * 120:
		t.step()
		var tr: TrackTrain = t.trains[0]
		var mid: float = tr.front - 0.5 * t.train_length()
		if foot_speed < 0.0 and mid >= loop_start and mid < loop_end:
			foot_speed = tr.speed
		if mid >= loop_start and mid < loop_end:
			var h: float = t.height_at_distance(mid)
			if h > best_h:
				best_h = h
				mean_h = _mean_height(t, tr)
				top_speed = tr.speed
				top_g = t.rider_g(0).x
				var seg: TrackSegment = t.segments[loop]
				top_k = seg.curvature_at(mid - loop_start).length()
		if mid >= loop_end:
			break
	var piece: TrackPiece = TrackCatalog.piece("loop_medium_r")
	print("    loop: H %.3f m, top k %.4f /m, foot %.3f m/s, top %.3f m/s, g_top %.3f" % [piece.top, top_k, foot_speed, top_speed, top_g])
	assert_near(foot_speed, sqrt(4.5 * 4.5 + 2.0 * G * 17.0), 0.05, "speed at the foot of the drop")
	# The middle of the train passed the top between two ticks; use the
	# train's mean height at the tick closest to the top.
	var v2: float = 4.5 * 4.5 + 2.0 * G * 17.0 - 2.0 * G * mean_h
	assert_near(top_speed, sqrt(v2), 0.05, "speed at the top of the loop")
	assert_near(top_g, v2 * top_k / G - 1.0, 0.05, "g at the top of the loop")
	assert_near(best_h, piece.top, 0.15, "the train passed close to the top")


## On flat straight track a coasting train slows by mu + k v^2 every second:
##   v dv/ds = -(mu + k v^2), so v^2(s) = (v1^2 + mu/k) e^(-2 k s) - mu/k,
## with mu = 0.12 m/s^2 and k = 0.0002 /m. Worked example: from 15 m/s over
## 40 m, (225 + 600) x e^(-0.016) - 600 = 825 x 0.984127 - 600 = 211.90, so
## 14.557 m/s.
func test_friction_and_drag_match_the_hand_formula() -> void:
	var mu: float = TrackRide.FRICTION
	var k: float = TrackRide.DRAG
	assert_near(sqrt((225.0 + mu / k) * exp(-2.0 * k * 40.0) - mu / k), 14.557, 0.001, "the worked example")
	var p: Park = Fx.park()
	var r: Ride = _loop_ride(p)
	assert_not_null(r, "loop ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.cars = 1
	t.reset_trains()
	t.start_test()
	var first: int = _index_of(t, "curve_large_r") + 2
	var a: float = t.segment_start(first) + 0.5
	var b: float = t.segment_start(first + 14) - 0.5
	var s1: float = -1.0
	var v1: float = 0.0
	var s2: float = -1.0
	var v2: float = 0.0
	for tick: int in 20 * 200:
		t.step()
		var tr: TrackTrain = t.trains[0]
		var rear: float = tr.front - t.train_length()
		if rear >= a and tr.front <= b:
			if s1 < 0.0:
				s1 = tr.front
				v1 = tr.speed
			s2 = tr.front
			v2 = tr.speed
		elif s1 >= 0.0:
			break
	var d: float = s2 - s1
	var want: float = sqrt((v1 * v1 + mu / k) * exp(-2.0 * k * d) - mu / k)
	print("    coasting: %.3f m/s, then %.3f m/s after %.2f m; hand formula %.3f" % [v1, v2, d, want])
	assert_true(d > 40.0, "measured over %.1f m" % d)
	assert_near(v2, want, 0.005, "speed after coasting")


func test_the_train_stops_in_the_station_and_says_it_is_back() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_ride(p)
	assert_not_null(r, "loop ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete())
	assert_eq(t.train_in_station(), 0)
	assert_true(t.can_dispatch(0))
	t.dispatch(0)
	t.step()
	assert_eq(t.train_in_station(), -1, "gone")
	assert_false(t.can_dispatch(0))
	var returns: int = 0
	var ticks: int = 0
	while ticks < 20 * 300 and t.trains[0].phase != TrackTrain.Phase.STATION:
		t.step()
		ticks += 1
		if t.has_returned(0):
			returns += 1
	assert_eq(returns, 1, "returned once")
	assert_true(t.has_returned(0))
	t.step()
	assert_false(t.has_returned(0), "only on the tick it came back")
	assert_eq(t.train_in_station(), 0)
	assert_near(t.trains[0].front, t.stop_point(), 0.0001)
	assert_eq(t.trains[0].speed, 0.0)
	assert_eq(t.hazard, TrackRide.Hazard.NONE)
	print("    lap with a full train of %d cars: %.1f s" % [t.cars, float(ticks) / 20.0])


## A breakdown holds the train: on the lift it climbs to the top and waits
## there, never moving backward. When freed it runs on.
func test_a_held_train_waits_at_the_lift_top_and_never_rolls_back() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_ride(p)
	assert_not_null(r, "loop ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.dispatch(0)
	var lift_end: float = t.segment_start(_index_of(t, "slope_1_0") + 1)
	for tick: int in 20 * 20:
		t.step()
		if t.trains[0].phase == TrackTrain.Phase.RUN:
			break
	assert_true(t.train_on_lift(0), "on the lift")
	t.set_held(true)
	var backward: bool = false
	for tick: int in 20 * 40:
		t.step()
		if t.trains[0].speed < 0.0:
			backward = true
	assert_false(backward, "never moved backward")
	assert_near(t.trains[0].speed, 0.0, 0.000001)
	assert_near(t.trains[0].front, lift_end, 0.01, "waits with its front at the top")
	assert_eq(t.hazard, TrackRide.Hazard.NONE)
	assert_false(t.train_on_lift(0), "the chain is still")
	t.set_held(false)
	var back: bool = false
	for tick: int in 20 * 200:
		t.step()
		if t.has_returned(0):
			back = true
			break
	assert_true(back, "came back after the hold")
	assert_eq(t.hazard, TrackRide.Hazard.NONE)


## An 11 m lift, then a 13 m hill. At the foot of the hill the train has at
## most v^2 = 4.5^2 + 2 x 9.81 x 11 = 236.07 m^2/s^2, enough to climb
## 236.07 / 19.62 = 12.0 m before friction, so it stops on the way up and
## rolls back across a piece boundary. The test fails naming the piece it
## rolled back from: one of the climb's (slope_1_0 is its top).
func test_a_hill_higher_than_the_lift_rolls_the_train_back() -> void:
	var p: Park = Fx.park()
	var ids: Array = Fx.hill(3)
	ids.append_array(Fx.hill(4, false))
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 26))
	# Closed with the plain route: Close itself says at once that no train
	# reaches this end (TrackCloser.walled, "stall").
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	assert_not_null(r, "ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.start_test()
	for tick: int in 20 * 200:
		t.step()
		if t.test_state != TrackRide.TestState.RUNNING:
			break
	assert_eq(t.test_state, TrackRide.TestState.FAILED)
	assert_eq(t.hazard, TrackRide.Hazard.ROLLED_BACK)
	var piece: String = t.segments[t.hazard_segment].piece
	assert_true(piece == "slope_0_1" or piece == "slope_1_1" or piece == "slope_1_0", "rolled back on the climb, not on %s" % piece)
	# Pieces 1 to 10 are the lift and the drop; the second hill starts at 11.
	assert_true(t.hazard_segment >= 11 and t.hazard_segment <= 16, "on the second hill (piece %d)" % (t.hazard_segment + 1))


## With no losses the train comes home at the speed of its 13 m drop,
## sqrt(4.5^2 + 2 x 9.81 x 13) = 16.6 m/s. The platform brakes take 4 m/s^2
## over 23 m, which can take it from at most sqrt(2^2 + 2 x 4 x 22) = 13.4
## m/s, so it reaches the platform end too fast: a crash.
func test_a_train_too_fast_at_the_platform_end_crashes() -> void:
	var p: Park = Fx.park()
	var r: Ride = _plain_ride(p)
	assert_not_null(r, "ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.friction = 0.0
	t.drag = 0.0
	t.start_test()
	for tick: int in 20 * 200:
		t.step()
		if t.test_state != TrackRide.TestState.RUNNING:
			break
	assert_eq(t.test_state, TrackRide.TestState.FAILED)
	assert_eq(t.hazard, TrackRide.Hazard.CRASHED)
	assert_eq(t.hazard_segment, 0, "at the station")


## Friction of 3 m/s^2 stops the train on the flat after the drop. Nearly
## still for 3 s away from a station, lift or brake is a stall.
func test_a_train_that_stops_on_flat_track_stalls() -> void:
	var p: Park = Fx.park()
	var r: Ride = _plain_ride(p)
	assert_not_null(r, "ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.friction = 3.0
	t.start_test()
	for tick: int in 20 * 300:
		t.step()
		if t.test_state != TrackRide.TestState.RUNNING:
			break
	assert_eq(t.test_state, TrackRide.TestState.FAILED)
	assert_eq(t.hazard, TrackRide.Hazard.STALLED)


## The 13 m drop reaches about 16 m/s, over a top speed of 12 m/s.
func test_faster_than_the_type_allows_fails_the_test() -> void:
	var p: Park = Fx.park()
	var r: Ride = _plain_ride(p)
	assert_not_null(r, "ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	var d: RideDef = RideDef.new()
	d.track = t.def.track.duplicate(true)
	d.track["max_speed"] = 12
	t.def = d
	t.start_test()
	for tick: int in 20 * 300:
		t.step()
		if t.test_state != TrackRide.TestState.RUNNING:
			break
	assert_eq(t.test_state, TrackRide.TestState.FAILED)
	assert_eq(t.hazard, TrackRide.Hazard.TOO_FAST)


## Loaded and empty trains run the same lap (DESIGN 10.5): the losses are
## slowdowns that do not depend on the load, so the lap is the same to the
## tick whatever the riders weigh. Here: two laps in a row give the same time.
func test_two_laps_take_the_same_time() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_ride(p)
	assert_not_null(r, "loop ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	var times: Array[int] = []
	for lap: int in 2:
		t.dispatch(0)
		var n: int = 0
		while n < 20 * 300:
			t.step()
			n += 1
			if t.has_returned(0):
				break
		times.append(n)
	assert_eq(times[0], times[1])
