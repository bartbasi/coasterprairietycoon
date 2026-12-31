# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Seats of the new coaster types (RIDES_80 part 2): riders facing backwards
## (type field "backwards") and seats that turn head over heels on their own
## (type field "seat_spin", counted as flips).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const SPIN: String = "spin_test"


## A looping coaster whose seats spin (the type field "seat_spin").
func before_each() -> void:
	var lib: DefLibrary = Fx.library()
	var base: RideDef = lib.ride("looping_coaster")
	var d: RideDef = RideDef.new()
	for prop: Dictionary in base.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			d.set(str(prop["name"]), base.get(str(prop["name"])))
	d.id = SPIN
	d.track = base.track.duplicate(true)
	d.track["seat_spin"] = true
	lib.rides[SPIN] = d


func after_each() -> void:
	Fx.library().rides.erase(SPIN)


## The physics tests' loop ride: a 17 m lift and drop, a medium loop, a
## turnaround, straights and brakes home.
func _loop_ride(p: Park, type: String) -> Ride:
	var ids: Array = Fx.hill(6)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 14))
	ids.append_array(Fx.times("straight:brake", 6))
	return Fx.layout(p, 10, 30, 0, ids, true, true, type)


## A lap with no force past the limits, 60 s and 500 m long and not dull, so
## f_force = f_short = f_dull = 1 and E = e_raw x a_e + b_e exactly.
func _lap() -> RideMeasurements:
	var m: RideMeasurements = RideMeasurements.new()
	m.top_speed = 20.0
	m.average_speed = 10.0
	m.g_vertical_max = 3.0
	m.g_vertical_min = 0.2
	m.g_lateral = 0.8
	m.airtime = 1.0
	m.drops = 3
	m.biggest_drop = 20.0
	m.inversions = 1
	m.length = 500.0
	m.lap_time = 60.0
	return m


## Backwards: E + 0.30 and N + 0.40 with b_e and b_n, I as it was, and a why
## line.
func test_facing_backwards_adds_a_little_excitement_and_nausea() -> void:
	var plain: Dictionary = TrackRatings.compute(_lap(), {}, 0.0)
	var back: Dictionary = TrackRatings.compute(_lap(), {"backwards": true}, 0.0)
	assert_true(absi(int(back["excitement"]) - int(plain["excitement"]) - 30) <= 1, "E + 0.30")
	assert_true(absi(int(back["nausea"]) - int(plain["nausea"]) - 40) <= 1, "N + 0.40")
	assert_eq(back["intensity"], plain["intensity"])
	assert_true((back["why"] as PackedStringArray).has("Riders face backwards"))
	assert_false((plain["why"] as PackedStringArray).has("Riders face backwards"))


## A flip counts like an inversion in E and N with the same saturation; I
## keeps the track's own inversions.
func test_a_seat_flip_counts_like_an_inversion() -> void:
	var flips: RideMeasurements = _lap()
	flips.inversions = 1
	flips.flips = 2
	var rolls: RideMeasurements = _lap()
	rolls.inversions = 3
	var a: Dictionary = TrackRatings.compute(flips, {}, 0.0)
	var b: Dictionary = TrackRatings.compute(rolls, {}, 0.0)
	assert_eq(a["excitement"], b["excitement"])
	assert_eq(a["nausea"], b["nausea"])
	assert_true(int(a["intensity"]) < int(b["intensity"]), "I counts only the track's inversions")


## The view's answers for every type we have now: no type faces backwards
## or tips or turns its seats yet, so all of them give the plain answer.
func test_the_plain_answers_for_types_without_the_fields() -> void:
	var p: Park = Fx.park(64, 0)
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(2) + Fx.times("straight", 4))
	assert_not_null(r)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_false(t.backwards())
	assert_eq(t.seat_angle(0, 0), 0.0)
	assert_eq(t.tip_angle(1), 0.0)
	assert_eq(t.tip_transform(1), Transform3D.IDENTITY)


## One seat step by hand. A seat turned 0.1 rad, still, upright at 1 g on
## the level (up 9.81, back 0, the car not pitching), for 0.05 s:
##   w = 0 + 0.05 x (0.06 x (0 x cos 0.1 - 9.81 x sin 0.1) - 0.2 x 0)
##     = 0.05 x (0.06 x -0.979 366) = -0.002 938 1
##   phi = 0.1 + 0.05 x -0.002 938 1 = 0.099 853 1
## Left to swing from rest: phi'' = -0.06 x 9.81 phi - 0.2 phi', so
## w0^2 = 0.5886, the damping takes 0.1 a second off the swing, and it
## swings at wd = sqrt(0.5886 - 0.1^2) = 0.760 658 rad/s:
##   phi(t) = 0.1 e^(-0.1 t) (cos wd t + 0.1 / wd sin wd t)
## first 0 where tan wd t = -wd / 0.1 = -7.606 58: wd t = pi - 1.440 08,
## t = 1.701 51 / 0.760 658 = 2.2369 s.
func test_one_seat_step_and_the_swing_match_the_hand_numbers() -> void:
	var next: PackedFloat64Array = TrackRide.seat_step(0.1, 0.0, 9.81, 0.0, 0.0, 0.05)
	assert_near(next[1], -0.0029381, 0.000001, "w")
	assert_near(next[0], 0.0998531, 0.000001, "phi")
	var phi: float = 0.1
	var w: float = 0.0
	var t: float = 0.0
	while phi > 0.0 and t < 5.0:
		var step: PackedFloat64Array = TrackRide.seat_step(phi, w, 9.81, 0.0, 0.0, 0.001)
		phi = step[0]
		w = step[1]
		t += 0.001
	assert_near(t, 2.2369, 0.003, "first zero")
	# Braking at 2 m/s^2 on the level, the seat settles where the push is in
	# it: tan phi = back / up = 2 / 9.81, phi = 0.2013 rad, heads back.
	phi = 0.0
	w = 0.0
	for k: int in 60000:
		var step: PackedFloat64Array = TrackRide.seat_step(phi, w, 9.81, 2.0, 0.0, 0.001)
		phi = step[0]
		w = step[1]
	assert_near(phi, atan2(2.0, 9.81), 0.001, "settles leaning back")


## On the loop ride the seats turn on the way and are upright in the station;
## the lap counts their full turns as flips, which the save keeps, and two
## parks with the same ride give the same seats. A plain looping coaster on
## the same ride turns no seats and saves no flips.
func test_spinning_seats_turn_on_the_ride_and_count_flips() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_ride(p, SPIN)
	assert_not_null(r, "the ride")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.seat_spin())
	for car: int in t.cars:
		assert_eq(t.seat_angle(0, car), 0.0, "upright in the station")
	var widest: float = 0.0
	p.rides.start_test(p, r, false)
	for n: int in 20 * 600:
		p.tick()
		p.events.drain()
		for car: int in t.cars:
			widest = maxf(widest, absf(t.seat_angle(0, car)))
		if r.state != Ride.State.TESTING:
			break
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "passed: %s" % RideStore.fail_text(t))
	assert_true(widest > 0.5, "the seats turn: %.3f rad at most" % widest)
	assert_eq(t.measurements.flips, t.seat_flips())
	print("    seats turned %.2f rad at most, %d flips" % [widest, t.seat_flips()])
	var saved: Dictionary = t.to_dict()
	assert_eq((saved["measurements"] as Dictionary).has("flips"), t.seat_flips() != 0)
	var copy: TrackRide = TrackRide.new()
	copy.def = t.def
	assert_true(copy.from_dict(p, JSON.parse_string(JSON.stringify(saved))), "loads")
	assert_eq(copy.measurements.flips, t.measurements.flips)
	# The same ride in another park: the same seats at every 7 m.
	var q: Park = Fx.park()
	var r2: Ride = _loop_ride(q, SPIN)
	var t2: TrackRide = r2.track
	for k: int in int(t.length() / 7.0):
		t.trains[0].front = 7.0 * k
		t2.trains[0].front = 7.0 * k
		assert_eq(t2.seat_angle(0, 0), t.seat_angle(0, 0), "same seat at %d m" % (7 * k))
	# A plain looping coaster: no seat turns, no flips.
	var plain: Ride = _loop_ride(Fx.park(), "looping_coaster")
	plain.track.trains[0].front = t.trains[0].front
	assert_eq(plain.track.seat_angle(0, 0), 0.0)
	assert_eq(plain.track.seat_flips(), 0)
