# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ratings from measurements (RATINGS 4 to 11): the worked examples of
## RATINGS 14 to the hundredth, and the checks RATINGS 15 asks for. B is the
## scenery bonus, passed in by hand here (RATINGS 9 is Phase 3).


func _m(length: float, lap: float, v_max: float, v_avg: float, g_hi: float, g_lo: float, g_lat: float, air: float, drops: int, h_max: float, inv: int) -> RideMeasurements:
	var m: RideMeasurements = RideMeasurements.new()
	m.length = length
	m.lap_time = lap
	m.top_speed = v_max
	m.average_speed = v_avg
	m.g_vertical_max = g_hi
	m.g_vertical_min = g_lo
	m.g_lateral = g_lat
	m.airtime = air
	m.drops = drops
	m.biggest_drop = h_max
	m.inversions = inv
	return m


func _consts(a_e: float, b_e: float, a_i: float, b_i: float, a_n: float, b_n: float) -> Dictionary:
	return {"a_e": a_e, "b_e": b_e, "a_i": a_i, "b_i": b_i, "a_n": a_n, "b_n": b_n}


## 14.1, junior layout: E_core 3.35171 + B 0.30 = 3.65; I_raw 1.1 + 0 +
## 1.5 x 0.7 + 1.5 x 13 / 38 + 0 + 9 / 49 + 0 = 1.1 + 1.05 + 0.51316 +
## 0.18367 = 2.84683, x 0.9 = 2.56; N 1.78310 x 0.8 = 1.43. No line passes
## its threshold.
func test_worked_example_junior() -> void:
	var r: Dictionary = TrackRatings.compute(_m(320, 52, 13.0, 6.2, 2.1, 0.3, 0.7, 0.4, 4, 9, 0), _consts(1.0, 0.2, 0.9, 0.0, 0.8, 0.0), 0.3)
	assert_eq([r["excitement"], r["intensity"], r["nausea"]], [365, 256, 143])
	assert_eq(r["why"], PackedStringArray())


## 14.2, hyper layout with the hyper's constants in data/coasters (b_E 2.4,
## a_I 1.0, b_I 0.6): E 6.93148 + 2.4 + B 0.60 = 9.93; I_raw 2.9 + 0.7 +
## 1.35 + 0.85897 + 0 + 0.60784 + 0 = 6.41681, + 0.6 = 7.02; N 3.78365 x 0.9
## = 3.41. Lines: airtime 1.30435, top speed 1.25234, drops 1.08 (the drop,
## 1.06897, is fourth).
func test_worked_example_hyper() -> void:
	var r: Dictionary = TrackRatings.compute(_m(1650, 118, 33.5, 19.0, 3.9, -0.7, 0.9, 7.5, 9, 62, 0), _consts(1.0, 2.4, 1.0, 0.6, 0.9, 0.0), 0.6)
	assert_eq([r["excitement"], r["intensity"], r["nausea"]], [993, 702, 341])
	assert_eq(r["why"], PackedStringArray(["Strong airtime (7.5 s)", "High top speed (33.5 m/s)", "Lots of drops (9)"]))


## 14.3, brutal layout: X = 1.9 + 0.9 + 1.8 = 4.6, F_force 0.3, E 2.13896 +
## 0.20 = 2.34; I_raw 5.4 + 1.6 + 3.45 + 0.80556 + 0.95455 + 0.53488 + 2 x
## 4.6 = 21.94499, capped at 15.00; N 9.03.
func test_worked_example_brutal() -> void:
	var r: Dictionary = TrackRatings.compute(_m(980, 74, 29.0, 17.5, 6.4, -1.6, 2.3, 3.2, 6, 46, 7), _consts(1.0, 0.0, 1.0, 0.0, 1.0, 0.0), 0.2)
	assert_eq([r["excitement"], r["intensity"], r["nausea"]], [234, 1500, 903])
	assert_eq(r["why"], PackedStringArray(["Vertical forces too high (6.4 g)", "Negative g too strong (-1.6 g)", "Lateral forces too high (2.3 g)", "Too intense for any guest", "Most guests would feel sick"]))


## 14.4, short dull launched oval with the launched constants in
## data/coasters (b_E 2.0): E_core (1.45126 + 2.0) x 0.47619 x 0.6 = 0.98607,
## E 0.99.
func test_worked_example_short_and_dull() -> void:
	var r: Dictionary = TrackRatings.compute(_m(120, 25, 8.0, 4.8, 1.3, 0.8, 0.6, 0.0, 0, 0, 0), _consts(1.0, 2.0, 1.0, 1.0, 1.0, 0.2), 0.0)
	assert_eq(r["excitement"], 99)
	assert_eq(r["why"], PackedStringArray(["Ride is too short (25 s)", "Track is too short (120 m)", "Nothing much happens: no real drop, no inversion, no airtime"]))


func test_zero_input_gives_zero_excitement() -> void:
	assert_eq(TrackRatings.sat(0.0, 5.0), 0.0)
	var r: Dictionary = TrackRatings.compute(_m(0, 0, 0, 0, 1.0, 1.0, 0, 0, 0, 0, 0), _consts(1, 0, 1, 0, 1, 0), 0.0)
	assert_eq(r["excitement"], 0, "F_short is 0 with L = 0")


func test_more_lateral_g_raises_intensity_and_cuts_excitement() -> void:
	var low: Dictionary = TrackRatings.compute(_m(600, 70, 24, 12, 3.5, 0.2, 1.4, 1, 3, 30, 1), _consts(1, 0, 1, 0, 1, 0), 0.0)
	var high: Dictionary = TrackRatings.compute(_m(600, 70, 24, 12, 3.5, 0.2, 2.0, 1, 3, 30, 1), _consts(1, 0, 1, 0, 1, 0), 0.0)
	assert_true(int(high["intensity"]) > int(low["intensity"]))
	assert_true(int(high["excitement"]) < int(low["excitement"]))


func test_caps_hold_with_huge_inputs() -> void:
	var r: Dictionary = TrackRatings.compute(_m(100000, 10000, 500, 400, 50, -50, 50, 1000, 1000, 1000, 1000), _consts(1, 0, 1, 0, 1, 0), 1.5)
	assert_true(int(r["excitement"]) <= 1000)
	assert_eq(r["intensity"], 1500)
	assert_eq(r["nausea"], 1000)


## Forces past what riders take well count twice in intensity (I3 and I7):
## g_lat from 1.4 to 2.0 adds 1.5 x 0.6 = 0.9 through I3 and 2 x 2 x 0.6 =
## 2.4 through I7, 3.30 in all with a_I 1.
func test_extreme_forces_count_again_in_intensity() -> void:
	var low: Dictionary = TrackRatings.compute(_m(600, 70, 24, 12, 3.5, 0.2, 1.4, 1, 3, 30, 1), _consts(1, 0, 1, 0, 1, 0), 0.0)
	var high: Dictionary = TrackRatings.compute(_m(600, 70, 24, 12, 3.5, 0.2, 2.0, 1, 3, 30, 1), _consts(1, 0, 1, 0, 1, 0), 0.0)
	assert_eq(int(high["intensity"]) - int(low["intensity"]), 330)


## The splash (E10): a boat that hits a splash pool at 13 m/s adds
## 0.5 x (13 - 5) / 10 = 0.40 to E_raw and shows the line; at 4 m/s, the
## current's pace, it adds nothing. With a_E 1 and no cut, E rises by 0.40.
func test_a_fast_splash_adds_excitement() -> void:
	var dry: RideMeasurements = _m(300, 100, 17.1, 3.0, 2.5, -0.2, 0.2, 0.5, 1, 15, 0)
	var fast: RideMeasurements = _m(300, 100, 17.1, 3.0, 2.5, -0.2, 0.2, 0.5, 1, 15, 0)
	fast.splash_speed = 13.0
	var slow: RideMeasurements = _m(300, 100, 17.1, 3.0, 2.5, -0.2, 0.2, 0.5, 1, 15, 0)
	slow.splash_speed = 4.0
	var c: Dictionary = _consts(1.0, 0.8, 0.9, 0.0, 0.8, 0.0)
	var r_dry: Dictionary = TrackRatings.compute(dry, c, 0.0)
	var r_fast: Dictionary = TrackRatings.compute(fast, c, 0.0)
	assert_eq(int(r_fast["excitement"]) - int(r_dry["excitement"]), 40)
	assert_true((r_fast["why"] as PackedStringArray).has("A big splash (13 m/s)"), str(r_fast["why"]))
	assert_eq(TrackRatings.compute(slow, c, 0.0)["excitement"], r_dry["excitement"], "no splash at the current's pace")
	assert_eq(r_fast["intensity"], r_dry["intensity"], "a splash is not intense")
