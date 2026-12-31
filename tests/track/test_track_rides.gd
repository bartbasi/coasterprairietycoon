# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The tracked rides that are not coasters (DESIGN 10.9, ROSTER 2.6, 4 and 6):
## water rides carried by a current, powered cars and karts. Each is data and
## the same general rules: track.drive, track.spacing, track.curve_g and
## track.climb_max. Every circuit here is built piece by piece and closed
## with Close circuit, as a player does. The same rides in a park with guests
## are in test_track_rides_park_*.gd.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## Heights: flat to gentle climbs 3 m, each gentle straight 2 m, gentle to
## flat 2 m. Down: flat to gentle 2 m, each gentle straight 2 m, gentle to
## flat 3 m. Every layout turns right, so its way home runs south of the
## station and leaves the gate side free.
## The flume: a 15 m lift (3 + 5 x 2 + 2), a turn at the top, then a steep
## drop of 15 m: flat to steep 5 m, steep to gentle 7 m, gentle to flat 3 m,
## into the pool, and a turn west.
const FLUME: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
	"curve_medium_r", "slope_0_m2", "slope_m2_m1_short", "slope_m1_0", "splash_pool", "straight", "curve_medium_r", "straight", "straight"]
## The flume up to the foot of its drop, for the turns after it.
const FLUME_DROP: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
	"curve_medium_r", "slope_0_m2", "slope_m2_m1_short", "slope_m1_0"]
## The rapids up to the foot of their 9 m run down.
const RAPIDS_DROP: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "slope_0_m1",
	"slope_m1_m1", "slope_m1_m1", "slope_m1_0"]
## The splash boats: a 23 m lift (3 + 9 x 2 + 2), a U turn, then a drop of
## 23 m that starts steep: flat to steep 5 m, steep to gentle 7 m, four
## gentle straights 8 m, gentle to flat 3 m, into the pool.
const SPLASH: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
	"curve_medium_r", "curve_medium_r", "slope_0_m2", "slope_m2_m1_short", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "splash_pool", "straight", "straight"]
## The rapids: a 9 m lift, a 9 m run down, two straights to slow, then
## bends.
const RAPIDS: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "slope_0_m1",
	"slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight", "curve_medium_r", "curve_small_l", "curve_small_r", "straight", "straight"]
## Cars: a jog, a 5 m bump, two turns home.
const CARS: Array = ["straight", "straight", "curve_tight_r", "curve_tight_l", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
	"slope_m1_0", "straight", "curve_small_r", "straight", "straight", "curve_small_r", "straight", "straight", "straight"]
const KARTS: Array = ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
	"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"]
## The railway: a 5 m bump, then two large turns home. The monorail climbs
## 9 m on its beam (3 + 2 x 2 + 2) and comes back down (2 + 2 x 2 + 3).
const RAILWAY: Array = ["straight", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1", "slope_m1_0", "straight", "curve_large_r",
	"curve_large_r", "straight", "straight", "straight"]
const MONORAIL: Array = ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "curve_large_r", "curve_large_r",
	"straight", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight"]
## The chairlift: an open line up a 25 m rise (3 + 12 + 8 + 2), straights
## and slopes only; Close circuit puts the far station on its level end.
const CHAIRLIFT: Array = ["straight", "straight", "slope_0_1", "slope_1_2", "slope_2_1", "slope_1_0", "straight", "straight"]
## How far a typical layout may land outside the ROSTER range. The report
## lists the misses for the game designer.
const SLACK: float = 0.3


## Builds a ride east from (x, 40), closes it, runs its test with all its
## vehicles and returns it, or null.
func _circuit(def_id: String, ids: Array, x: int = 20) -> Ride:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, x, 40, 0, ids, true, true, def_id)
	assert_not_null(r, def_id + ": built and closed")
	if r == null:
		return null
	assert_true(r.track.is_circuit_complete(), def_id + ": closed")
	if r.track.trains.size() < 2:
		p.execute(TrackArea.track_trains(r.id, 2, r.track.cars))
	var ticks: int = Fx.run_test(p, r.id)
	print("    %s: %d pieces, %d vehicles, test %d ticks, fail '%s'" % [def_id, r.track.segments.size(), r.track.trains.size(), ticks, r.test_fail])
	print("      ", Fx.describe(r.track.measurements))
	print("      E %.2f I %.2f N %.2f why %s" % [r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
	assert_eq(r.test_fail, "", def_id + ": the test passes")
	assert_true(r.track.trains.size() > 1, def_id + ": several vehicles at once")
	return r


func _within(r: Ride, e: Vector2, i: Vector2, n: Vector2, slack: float) -> void:
	var id: String = r.def.id
	assert_true(r.excitement / 100.0 >= e.x - slack and r.excitement / 100.0 <= e.y + slack, "%s: E %.2f against %s" % [id, r.excitement / 100.0, e])
	assert_true(r.intensity / 100.0 >= i.x - slack and r.intensity / 100.0 <= i.y + slack, "%s: I %.2f against %s" % [id, r.intensity / 100.0, i])
	assert_true(r.nausea / 100.0 >= n.x - slack and r.nausea / 100.0 <= n.y + slack, "%s: N %.2f against %s" % [id, r.nausea / 100.0, n])


## The flume's boats ride the current at its set speed on the level: the
## middle of 2.5 and 3.5 m/s is 3.0. Down the 15 m drop gravity takes over:
## v^2 = 3^2 + 2 x 9.81 x 15 = 303.3, 17.4 m/s less the friction. The
## pull-out at the foot bends at most 0.053 per meter: 1 + 290 x 0.053 /
## 9.81 = 2.6 g. The end of the gentle to flat piece is level enough for the
## water to brake (2 m/s^2 per m/s over the current, RATINGS 12), so the
## boat meets the pool at about 13 m/s, and the pool, twice as hard, has it
## back to 3 m/s within its 8 m. The splash adds 0.5 x (13 - 5) / 10 = 0.4
## to excitement. ROSTER 4: 3.5 to 5.0, 2.5 to 4.0, 1.0 to 2.0.
func test_log_flume() -> void:
	var r: Ride = _circuit("log_flume", FLUME)
	if r == null:
		return
	var m: RideMeasurements = r.track.measurements
	assert_near(m.top_speed, 17.2, 0.5, "top speed down the drop")
	assert_near(m.g_vertical_max, 2.6, 0.3, "the pull-out")
	assert_near(m.splash_speed, 13.0, 1.0, "into the pool")
	assert_true(r.why.has("A big splash (%d m/s)" % roundi(m.splash_speed)), str(r.why))
	assert_true(m.max_height <= 16.0, "under the flume's 16 m")
	assert_true(m.top_speed < 18.0, "under the flume's test limit")
	assert_true(m.average_speed < 6.0, "mostly at the current's pace: %.1f" % m.average_speed)
	_within(r, Vector2(3.5, 5.0), Vector2(2.5, 4.0), Vector2(1.0, 2.0), SLACK)


## Water rides with short steep drops step from flat straight to steep, and
## back to gentle in the short piece. A coaster keeps its usual steps.
func test_short_steep_drops_for_water_rides() -> void:
	var p: Park = Fx.park(64)
	var flume: RideDef = p.defs.ride("log_flume")
	var coaster: RideDef = p.defs.ride("looping_coaster")
	assert_eq(TrackBuilder.choose(p, flume, 0, 0, {"slope": -2}), "slope_0_m2")
	assert_eq(TrackBuilder.choose(p, flume, -2, 0, {"slope": 0}), "slope_m2_m1_short")
	assert_eq(TrackBuilder.choose(p, flume, 0, 0, {"slope": -1}), "slope_0_m1", "a gentle drop stays gentle")
	assert_eq(TrackBuilder.choose(p, coaster, 0, 0, {"slope": -2}), "slope_0_m1")
	assert_eq(TrackBuilder.choose(p, coaster, -2, 0, {"slope": 0}), "slope_m2_m1")


## Steep drops only go down: the flume refuses a steep climb.
func test_a_flume_climbs_gently() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 10, 30, 0, 1, 6, "log_flume")
	assert_true(p.execute(TrackArea.track_build(id, true, "slope_0_1")).ok, "gentle up")
	assert_eq(p.execute(TrackArea.track_build(id, true, "slope_1_2")).error, "too_steep", "no steep climb")
	assert_false(TrackBuilder.options(p, id, true)["slopes"].has(2), "not offered")
	assert_true(TrackBuilder.options(p, id, true)["slopes"].has(-2), "steep down is")


## The splash: 23 m of drop brings the boat to sqrt(3^2 + 2 x 9.81 x 23)
## = 21.5 m/s less friction, under the 22 m/s limit. Leaving the steep part
## at about 13 m/s on a bend of 0.084 per meter at 45 degrees pushes
## cos 45 + 13^2 x 0.084 / 9.81 = 2.2 g; the pull-out at the foot, 0.053 per
## meter at about 21 m/s, 1 + 21^2 x 0.053 / 9.81 = 3.4 g. The boat meets
## the pool at about 17 m/s, a full splash: 0.5 x min(1, (17 - 5) / 10) =
## 0.5. The pool slows the boat before the curves home.
## ROSTER 4: 4.0 to 5.2, 3.0 to 4.0, 1.2 to 2.0.
func test_splash_boats() -> void:
	var r: Ride = _circuit("splash_boats", SPLASH)
	if r == null:
		return
	assert_near(r.track.measurements.splash_speed, 17.0, 1.0, "into the pool")
	assert_near(r.track.measurements.top_speed, 21.0, 0.6, "a fast drop")
	assert_near(r.track.measurements.g_vertical_max, 3.4, 0.3, "the pull-out")
	assert_true(r.track.measurements.max_height <= 24.0, "under the 24 m limit")
	assert_true(r.track.measurements.top_speed < 22.0, "under the test limit")
	_within(r, Vector2(4.0, 5.2), Vector2(3.0, 4.0), Vector2(1.2, 2.0), SLACK)


func test_river_rapids() -> void:
	var r: Ride = _circuit("river_rapids", RAPIDS)
	if r == null:
		return
	assert_true(r.track.measurements.top_speed < 15.0, "a river, not a drop: %.1f" % r.track.measurements.top_speed)
	# ROSTER 4: 3.0 to 4.0, 2.5 to 3.5, 2.0 to 3.0. The water slows the
	# rafts to the current before the bends, so the rough water the physics
	# does not model is in the rapids' b_I 1.0 and b_N 1.1.
	_within(r, Vector2(3.0, 4.0), Vector2(2.5, 3.5), Vector2(2.0, 3.0), SLACK)


## Level water brakes a boat in proportion to its extra speed (RATINGS 12):
## dv/dt = -2 (v - 3) with a 3 m/s current, so from 17 m/s v - 3 = 14 e^(-2t)
## and the boat has gone x = 3t + 7 (1 - e^(-2t)). x reaches 8 m (two tiles)
## at about t = 0.80 s: 2.4 + 7 x 0.798 = 7.99. Then v = 3 + 14 x e^(-1.6)
## = 3 + 14 x 0.202 = 5.8 m/s (the game's steps of 1/200 s brake a little
## sooner than the smooth curve: 5.72 m/s). A splash pool brakes twice as
## hard and at least 12 m/s^2: v - 3 = 14 e^(-4t) is down to 3 m/s over after
## 3 x 0.385 + 3.5 x (1 - 3 / 14) = 3.9 m, then 12 m/s^2 takes the last
## 3 m/s in (6^2 - 3^2) / 24 = 1.1 m: at the current's speed within 5 m.
func test_level_water_brakes_a_fast_boat() -> void:
	var t: TrackRide = TrackRide.new()
	t.drive = "current"
	t.drive_speed = 3.0
	for pool: bool in [false, true]:
		var v: float = 17.0
		var x: float = 0.0
		while x < 8.0:
			v = t._water(v, pool)
			x += v * TrackRide.DT
		assert_near(v, 3.0 if pool else 5.8, 0.15, "after two tiles, pool %s" % pool)


## The splash speed is saved with the measurements and with a lap still
## being measured. Saves from before it was counted have none and load
## with 0, as does a value that is not a saved number (saves stay format 4).
func test_the_splash_speed_saves_and_old_saves_load() -> void:
	var t: TrackRide = TrackRide.new()
	var d: Dictionary = {"drops": 1, "inversions": 0}
	for key: String in TrackRide.MEASURED:
		d[key] = TrackCodec.text(1.0)
	assert_eq(t._load_measurements(d).splash_speed, 0.0, "an older save: no splash")
	d["splash_speed"] = TrackCodec.text(13.0)
	assert_eq(t._load_measurements(d).splash_speed, 13.0, "kept")
	d["splash_speed"] = "not a number"
	assert_eq(t._load_measurements(d).splash_speed, 0.0, "a bad value: no splash")
	var lap: TrackLap = TrackLap.new()
	lap.begin(0.0)
	lap.sample(TrackRide.DT, 13.0, 1.0, 0.0, 0.0, 1.0, true)
	lap.sample(TrackRide.DT, 9.0, 1.0, 0.0, 0.0, 1.0, true)
	lap.sample(TrackRide.DT, 15.0, 1.0, 0.0, 0.0, 1.0, false)
	assert_eq(lap.splash, 13.0, "the fastest on the pool, not off it")
	var saved: Dictionary = lap.to_dict()
	var again: TrackLap = TrackLap.new()
	assert_true(again.from_dict(saved), "a lap loads")
	assert_eq(again.splash, 13.0)
	saved.erase("splash")
	assert_true(again.from_dict(saved), "an older lap loads")
	assert_eq(again.splash, 0.0)


## A boat straight off a drop into a turn, the first thing a player builds
## (RATINGS 12). The flume's 15 m drop leaves the boat at about 17 m/s.
## - Two tiles of level water, then a small turn: about 5.8 m/s at the
##   turn's start (above) and slowing on, 6 m radius: under 5.8^2 / (6 x
##   9.81) = 0.57 g sideways. No warning.
## - A medium turn right at the foot: the boat slows through the turn's
##   opening, where the bend is still wide. 8 m in, at the turn's middle
##   (10 m radius), it is near 5.8 m/s: 0.34 g. The most comes earlier, about
##   0.8 g, under the 1.4 g warning.
## - A small turn right at the foot: rough but ridden. About 1.8 g sideways,
##   past the warning, with intensity under the daredevil line (8.80).
## - A splash pool at the foot instead of plain water: the boat hits it fast,
##   so the ride gains the splash (E10) and its line.
## The rapids' 9 m run down leaves a raft at about 13 m/s, and a small turn
## right at its foot stays under the warning.
func test_a_drop_straight_into_a_turn() -> void:
	var calm: Ride = _circuit("log_flume", FLUME_DROP + ["straight", "straight", "curve_small_r", "straight", "straight"])
	var medium: Ride = _circuit("log_flume", FLUME_DROP + ["curve_medium_r", "straight", "straight"])
	var rough: Ride = _circuit("log_flume", FLUME_DROP + ["curve_small_r", "straight", "straight"])
	var pool: Ride = _circuit("log_flume", FLUME_DROP + ["splash_pool", "curve_small_r", "straight", "straight"])
	var rapids: Ride = _circuit("river_rapids", RAPIDS_DROP + ["curve_small_r", "straight", "straight"])
	if calm == null or medium == null or rough == null or pool == null or rapids == null:
		return
	assert_true(calm.track.measurements.g_lateral < 0.57, "two tiles, then a small turn: %.2f g" % calm.track.measurements.g_lateral)
	assert_true(medium.track.measurements.g_lateral < 1.4, "a medium turn at the foot: %.2f g" % medium.track.measurements.g_lateral)
	var g: float = rough.track.measurements.g_lateral
	assert_true(g > 1.4 and g < 2.2, "a small turn at the foot is rough: %.2f g" % g)
	assert_true(rough.intensity <= 880, "but ridden: I %.2f" % (rough.intensity / 100.0))
	for r: Ride in [calm, medium, pool, rapids]:
		for line: String in r.why:
			assert_false(line.begins_with("Lateral") or line.begins_with("Only") or line.begins_with("Too intense"), "%s: %s" % [r.def.id, line])
	assert_true(pool.excitement > calm.excitement, "the pool's splash: E %.2f against %.2f" % [pool.excitement / 100.0, calm.excitement / 100.0])
	assert_true(pool.why.has("A big splash (%d m/s)" % roundi(pool.track.measurements.splash_speed)), str(pool.why))
	assert_eq(calm.track.measurements.splash_speed, 0.0, "no pool, no splash")


## Powered cars run at the set speed, the middle of 2 and 4 m/s, and slow in
## the tight curves: 2 m radius at 0.4 g gives sqrt(0.4 x 9.81 x 2) = 2.8 m/s,
## under the 3 m/s set.
func test_car_ride() -> void:
	var r: Ride = _circuit("car_ride", CARS)
	if r == null:
		return
	assert_near(r.track.measurements.top_speed, 3.0, 0.2, "the set speed")
	assert_true(r.track.measurements.g_lateral <= 0.45, "gentle sideways: %.2f g" % r.track.measurements.g_lateral)
	# ROSTER 2.6: 1.8 to 2.6, 0.6 to 1.0, 0.2 to 0.5.
	_within(r, Vector2(1.8, 2.6), Vector2(0.6, 1.0), Vector2(0.2, 0.5), SLACK)


func test_story_ride() -> void:
	var r: Ride = _circuit("story_ride", CARS)
	if r == null:
		return
	assert_near(r.track.measurements.top_speed, 3.0, 0.2, "the set speed")
	# ROSTER 2.6: 3.0 to 4.5, 0.8 to 1.5, 0.3 to 0.8.
	_within(r, Vector2(3.0, 4.5), Vector2(0.8, 1.5), Vector2(0.3, 0.8), SLACK)


## Karts at 6.5 m/s (the middle of 5 and 8) slow to keep 0.5 g in curves.
func test_go_karts() -> void:
	var r: Ride = _circuit("go_karts", KARTS)
	if r == null:
		return
	assert_near(r.track.measurements.top_speed, 6.5, 0.3, "the set speed")
	assert_true(r.track.measurements.g_lateral <= 0.6, "curves taken at 0.5 g: %.2f" % r.track.measurements.g_lateral)
	# ROSTER 6: 3.0 to 4.0, 2.0 to 3.0, 0.5 to 1.0.
	_within(r, Vector2(3.0, 4.0), Vector2(2.0, 3.0), Vector2(0.5, 1.0), SLACK)


## The railway runs at the middle of 2 and 6 m/s, 4 m/s, and slows to keep
## 0.3 g in curves: the large curve's 18 m radius allows
## sqrt(0.3 x 9.81 x 18) = 7.3 m/s, so it keeps 4 m/s all round. ROSTER 5:
## 2.0 to 3.0, 0.5 to 1.0, 0.2 to 0.5. One station, run as a loop (10.9).
func test_mini_railway() -> void:
	var r: Ride = _circuit("mini_railway", RAILWAY)
	if r == null:
		return
	assert_near(r.track.measurements.top_speed, 4.0, 0.3, "the set speed")
	_within(r, Vector2(2.0, 3.0), Vector2(0.5, 1.0), Vector2(0.2, 0.5), SLACK)


## The monorail at 6.5 m/s, the middle of 3 and 10, on a raised beam.
## ROSTER 5: 2.0 to 3.0, 0.5 to 1.0, 0.2 to 0.5.
func test_monorail() -> void:
	var r: Ride = _circuit("monorail", MONORAIL)
	if r == null:
		return
	assert_near(r.track.measurements.top_speed, 6.5, 0.3, "the set speed")
	_within(r, Vector2(2.0, 3.0), Vector2(0.5, 1.0), Vector2(0.2, 0.5), SLACK)


## The chairlift (DESIGN 10.9): an open line from its station, closed by a
## platform, the far station. Its loop runs out along the line, half round
## the far wheel, back on the other cable and half round the first wheel:
## 2 L + 2 x pi x 1.5 m: here L = 93.94 m and the loop 197.3 m. One chair
## for every 12 m of it (ROSTER 2.6: a 2.5 m chair and a 9.5 m gap), so 16,
## spread an equal time apart on a cable that never stops.
##
## The test rides the first chair once round from the start of the first
## station. Out on the line it goes at the cable's 2.5 m/s, the middle of 2
## and 3; through the stations at 1 m/s. The first station, 24 m, is passed
## both ways with its wheel between: 24 + 24 + 4.71 = 52.7 m, 52.7 s. The
## far one, a 4 m platform: 4 + 4 + 4.71 = 12.7 m, 12.7 s. The line is the
## rest, 197.3 - 52.7 - 12.7 = 131.9 m, 52.8 s. Slowing for a station (2.5
## to 1 m/s at 3 m/s^2, 0.875 m) takes 0.5 s, 0.15 s more than at full
## speed; speeding up after one (at 1.5 m/s^2, 1.75 m) takes 1 s, 0.3 s
## more; twice each, 0.9 s. The cable starts in 2 s, which loses 1 s.
## 52.7 + 12.7 + 52.8 + 0.9 + 1 = 120.1 s. The wheels are in the stations,
## so a chair goes round them at 1 m/s: 1 / 1.5 / 9.81 = 0.07 g sideways.
## ROSTER 5: 2.2 to 3.2, 0.4 to 0.8, 0.1 to 0.4.
func test_chairlift() -> void:
	var r: Ride = _circuit("chairlift", CHAIRLIFT)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.line, "an open line")
	assert_eq(t.segments[t.front_count].piece, "platform", "closed by the far station")
	var line_len: float = t.segment_start(t.segments.size())
	assert_near(t.length(), 2.0 * line_len + TAU * 1.5, 0.001, "out, round, back, round")
	assert_near(t.length(), 197.3, 0.05, "the loop")
	assert_eq(t.trains.size(), 16, "a chair for every 12 m")
	assert_near(t.measurements.top_speed, 2.5, 0.01, "the cable speed")
	assert_near(t.measurements.lap_time, 120.1, 0.5, "slow through the stations")
	assert_near(t.measurements.g_lateral, 0.068, 0.01, "round the wheels at 1 m/s")
	assert_true(t.measurements.max_height >= 25.0, "up the hill")
	# Both ways: a point on the way out and the same point on the way back
	# are 3 m apart, side by side, facing opposite ways.
	var out: Transform3D = t.frame_at_distance(20.0)
	var back: Transform3D = t.frame_at_distance(2.0 * line_len + PI * 1.5 - 20.0)
	assert_near(out.origin.distance_to(back.origin), 3.0, 0.01, "the two cables")
	assert_near(out.basis.z.dot(back.basis.z), -1.0, 0.001, "opposite ways")
	_within(r, Vector2(2.2, 3.2), Vector2(0.4, 0.8), Vector2(0.1, 0.4), SLACK)


## A chairlift is built from its far end only, and has no curves.
func test_a_chairlift_runs_straight_from_its_station() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 10, 30, 0, 1, 6, "chairlift")
	assert_eq(p.execute(TrackArea.track_build(id, false, "straight")).error, "bad_value", "not behind the station")
	assert_false(p.execute(TrackArea.track_build(id, true, "curve_small_r")).ok, "no curves")
	assert_true(p.execute(TrackArea.track_build(id, true, "slope_0_1")).ok, "slopes")
	assert_true(TrackBuilder.close_circuit(p, id).is_empty(), "the far station goes on a level end")
	assert_true(p.execute(TrackArea.track_build(id, true, "slope_1_0")).ok)
	assert_false(TrackBuilder.close_circuit(p, id).is_empty(), "now it can close")


## The player sets the current or the cars' speed, within the type's range.
func test_drive_speed_command() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 10, 30, 0, 1, 6, "car_ride")
	var r: Ride = p.rides.ride(id)
	assert_eq(TrackArea.speed_limits(r.def, "drive"), Vector2i(20, 40))
	assert_eq(TrackArea.speed_limits(r.def, "lift"), Vector2i.ZERO, "no lift")
	assert_eq(p.execute(TrackArea.track_speed(id, "drive", 41)).error, "bad_value")
	assert_true(p.execute(TrackArea.track_speed(id, "drive", 35)).ok)
	assert_eq(r.track.drive_speed, 3.5)
	var same: TrackRide = TrackRide.new()
	same.def = r.def
	assert_true(same.from_dict(p, r.track.to_dict()), "loads")
	assert_eq(same.drive_speed, 3.5, "saved")


## A chain lift that starts right where the station ends catches the boat
## as it leaves: on the shortest station, for each boat ride.
func test_a_lift_right_after_the_station_catches_the_boat() -> void:
	for def_id: String in ["log_flume", "river_rapids", "splash_boats"]:
		var r: Ride = _boat_layout(def_id, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift"])
		assert_not_null(r, def_id + ": built")
		if r == null:
			continue
		assert_eq(r.test_fail, "", def_id + ": the test passes")
		assert_true(r.track.has_lift(), def_id + ": has a lift")


## A boat cannot climb without the chain: from the station's 2 m/s it gets
## up v^2 / 2g = 2^2 / (2 x 9.81) = 0.2 m of the 3 m first climb. When that
## piece has no chain the test names it and says to put the lift there.
## A channel with no lift at all says so too.
func test_a_climb_without_the_chain_says_so() -> void:
	var r: Ride = _boat_layout("log_flume", ["slope_0_1", "slope_1_1:lift", "slope_1_0:lift"])
	assert_not_null(r, "built")
	if r == null:
		return
	assert_eq(r.test_fail, "A train stalled on piece 2. It climbs there without a chain lift. Make this climb a lift.")
	assert_true(r.track.has_lift(), "the rest of the climb has the chain")
	assert_true(r.track.climbs_without_chain(1), "piece 2 climbs with no chain")
	assert_false(r.track.climbs_without_chain(2), "piece 3 has it")
	var flat: Ride = _boat_layout("log_flume", [])
	assert_not_null(flat, "a flat channel built")
	if flat != null:
		assert_false(flat.track.has_lift(), "no lift")


## A boat ride on a 2 tile station with these pieces, then a straight, the
## way down and Close; its test run to the end.
func _boat_layout(def_id: String, climb: Array) -> Ride:
	var p: Park = Fx.park(96)
	var id: int = Fx.start(p, 30, 40, 0, 1, 2, def_id)
	if id == 0:
		return null
	var ids: Array = climb.duplicate()
	if not climb.is_empty():
		ids.append_array(["straight", "slope_0_m1", "slope_m1_m1", "slope_m1_0"])
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		if not p.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "", 0)).ok:
			return null
	var close: Dictionary = TrackBuilder.close_circuit(p, id)
	var ride: Ride = p.rides.ride(id)
	if close.is_empty() and TrackCloser.walled(p, ride) == "stall":
		# Close says at once that no boat reaches this end, so the plain
		# route closes it, for the test to find the stall.
		close = TrackBuilder.route_command(p, id, TrackBuilder.find_route(p, ride, id, false))
	if close.is_empty() or not p.execute(close).ok:
		return null
	Fx.run_test(p, id)
	return ride


## Karts race 1 to 8 laps (DESIGN mode table); coasters keep 1 to 3. The
## limit is the type's duration range.
func test_karts_run_up_to_eight_laps() -> void:
	var p: Park = Fx.park(64)
	var karts: int = Fx.start(p, 10, 30, 0, 1, 6, "go_karts")
	var coaster: int = Fx.start(p, 10, 40, 0, 1, 6, "looping_coaster")
	assert_true(p.execute(RideArea.ride_set(karts, "laps", 8)).ok, "8 laps of karts")
	assert_false(p.execute(RideArea.ride_set(karts, "laps", 9)).ok, "not 9")
	assert_eq(p.rides.ride(karts).laps, 8)
	assert_true(p.execute(RideArea.ride_set(coaster, "laps", 3)).ok, "3 laps of a coaster")
	assert_false(p.execute(RideArea.ride_set(coaster, "laps", 4)).ok, "not 4")


func _has_track(park: Park, t: Vector2i) -> bool:
	for e: Dictionary in park.world.elements_at(t):
		if int(e["kind"]) == World.EL_TRACK:
			return true
	return false


## The railway's engine (data engine_length 2.5 m) counts in the train's
## length, ahead of the carriages; types without it are unchanged.
func test_the_railway_engine_counts_in_the_train() -> void:
	var p: Park = Fx.park(64)
	var rail: Ride = p.rides.ride(Fx.start(p, 10, 30, 0, 1, 6, "mini_railway"))
	var cars: Ride = p.rides.ride(Fx.start(p, 10, 40, 0, 1, 6, "car_ride"))
	assert_near(rail.track.train_length(), rail.track.cars * TrackRide.CAR_LENGTH + 2.5, 0.0001, "engine plus carriages")
	assert_near(cars.track.train_length(), cars.track.cars * TrackRide.CAR_LENGTH, 0.0001, "no engine")
	var t: TrackRide = rail.track
	var engine: Vector3 = t.engine_transform(0).origin
	var first: Vector3 = t.car_transform(0, 0).origin
	assert_near(engine.distance_to(first), 0.5 * 2.5 + 0.5 * TrackRide.CAR_LENGTH, 0.01, "the first carriage right behind the engine")
