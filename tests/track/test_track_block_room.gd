# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Block boundaries closer together than a train is long (DESIGN 10.6).
## A train waits with its front at a boundary, so it fills the train's
## length of track behind it. Two boundaries closer than that make no room
## for two trains: one standing at each would overlap. max_trains() counts
## only the places a whole train fits clear of the place ahead
## (TrackRide.clear_holds), the station and the closing gap included, and
## reset_trains() puts the trains on those same places.
##
## The hand working. A looping coaster car is 2.5 m and there is no engine,
## so 4 cars make a 10 m train, 5 cars 12.5 m, 6 cars 15 m and 8 cars 20 m.
## The station is 6 tiles (24 m) and the train stops 1 m short of its end,
## at 23 m. Seven chain pieces climb from there; the lift top is at their
## end, 67.26 m. A block brake run's boundary is 0.5 m short of the run's
## end. Every layout here has the same climb and drop at the front.
##
## CLOSE, the crash found on 2026-12-29: behind the station, two block
## brake straights, one plain straight and one more block brake straight.
## The two block pieces are the last 8 m of the circuit, so their boundary
## is at total - 0.5 = 364.15 m (total 364.65 m). The single block piece
## ends 12 m before the circuit does (the plain straight and the two block
## pieces), so its boundary is at total - 12.5 = 352.15 m: 12 m before the
## other. Walked back from the station with 15 m trains:
##   364.15: 23 + 364.65 - 364.15 = 23.5 m to the train in the station, at
##     least 15: counts.
##   352.15: 364.15 - 352.15 = 12 m to the place ahead, under 15: does not.
##   67.26: 364.15 - 67.26 = 296.9 m to the place ahead, and 67.26 - 23 =
##     44.26 m past the station: counts.
## Places: the station, the lift top and 364.15: 3, so 2 trains (one place
## stays free). Before, all 4 boundaries counted, so 3 trains, and the reset
## put the third at 352.15, 12 m behind the second: closer than its 15 m,
## so the two met on the first tick and the test failed as a crash.
## With 4 cars (10 m) 12 m is room enough: 4 places, 3 trains. With 5 cars
## (12.5 m) it is not: 2.
##
## EXACT: three plain straights between, so the boundaries are 20 m apart
## (total 425.57 m: 405.07 and 425.07). 8 cars make a 20 m train: just room
## enough, the trains touch and do not meet. 4 places, 3 trains.
##
## SHORT: CLOSE's back with three plain straights, in front of a 3 tile
## station (12 m, the stop at 11 m, the lift top at 55.26 m, total 364.65
## m, boundaries at 344.15 and 364.15). The gap across the end of the
## circuit, from 364.15 to the stop: 11 + 0.5 = 11.5 m. Under 15, so the
## block run at the station does not count with 6 cars: the train in the
## station sticks 4 m out behind the platform, over it. 344.15 counts:
## 11 + 364.65 - 344.15 = 31.5 m. Places: the station, the lift top and
## 344.15: 2 trains. With 4 cars, 11.5 >= 10: all 4 count, 3 trains.
##
## OUT: one block brake straight right after the 6 tile station (its
## boundary 0.5 m short of its end, at 24 + 4 - 0.5 = 27.5 m), then the climb
## (the lift top at 71.26 m), and behind the station two block brake
## straights and a plain one (total 364.65 m, that run's boundary at 364.15).
## A train leaving the station is pushed along by the platform's tyres and
## looks for no boundary but a launch until its last car is off the
## platform, when its front is at 24 + 15 = 39 m: it runs past 27.5. So the
## first place counted must be at least 15 m past the platform's end, and
## TrackRide.LEAVE_SLACK (0.25 m) more. Walked back: 364.15 counts (23.5 m
## to the stop); 71.26 counts (71.26 - 24 = 47.26 m); 27.5 does not (3.5
## m). Places: the station, the lift top and 364.15: 2 trains. Before, 3,
## and the reset put the third at the lift top. The first train left, ran
## past the block brake and climbed at the chain's 4.5 m/s. The second,
## at the run before the station, went on only when the first train's last
## car was past the stop (its front at 38 m), and at the block brakes' 2 m/s
## it took 7.5 s to clear its 15 m. Only then could the third leave the
## lift top. The first train reached the third's last car, at 71.26 - 15 =
## 56.26 m, sooner: they met about 9 s into the test.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## The climb and drop every layout has at the front.
const CLIMB: String = "+slope_0_1:lift:0 +slope_1_1:lift:0*5 +slope_1_0:lift:0 +slope_0_m1::0 +slope_m1_m1::0*5 +slope_m1_0::0"
## [station tiles, pieces]: "-" builds behind the station, "+" in front,
## "id:modifier:speed", "*n" repeats. The routes home are the plain ones
## TrackBuilder.find_route found for each.
const CLOSE: Array = [6, "-straight:block:0*2 -straight::0 -straight:block:60 " + CLIMB
	+ " +curve_small_l::0*2 +curve_large_l::0 +curve_large_r::0 +curve_medium_r::0 +curve_medium_l::0 +curve_large_l::0"
	+ " +curve_large_r::0*2 +curve_medium_l::0 +curve_small_r::0*2"]
const EXACT: Array = [6, "-straight:block:0*2 -straight::0*3 -straight:block:60 " + CLIMB
	+ " +curve_small_r::0 +curve_large_r::0*2 +curve_large_l::0 +curve_large_r::0 +curve_medium_l::0 +curve_large_l::0"
	+ " +curve_medium_r::0 +curve_large_r::0 +curve_small_l::0 +curve_large_l::0*2"]
const SHORT: Array = [3, "-straight:block:0*2 -straight::0*3 -straight:block:60 " + CLIMB
	+ " +straight::0 +curve_small_l::0*2 +curve_medium_r::0 +curve_medium_l::0 +curve_large_l::0 +curve_large_r::0"
	+ " +curve_large_l::0 +curve_large_r::0 +curve_medium_r::0 +curve_small_l::0 +curve_large_r::0 +curve_small_r::0"]
const OUT: Array = [6, "-straight:block:0*2 -straight::0 +straight:block:0 " + CLIMB
	+ " +curve_small_l::0*2 +curve_large_l::0 +curve_large_r::0 +curve_medium_r::0 +curve_medium_l::0 +curve_large_l::0"
	+ " +curve_large_r::0*2 +curve_medium_l::0 +curve_small_r::0*2"]
## Ticks for a whole test: the slowest here ends in about 2600.
const TEST_LIMIT: int = 9000


## The layout built as a closed looping coaster with trains of cars, and
## count trains when that many fit, or null.
func _ride(p: Park, spec: Array, cars: int = 6, count: int = 1) -> Ride:
	var id: int = Fx.start(p, 30, 40, 0, 1, int(spec[0]), "looping_coaster")
	if id == 0:
		fail("the station")
		return null
	for token: String in str(spec[1]).split(" ", false):
		var n: int = 1
		var item: String = token
		var star: int = token.find("*")
		if star >= 0:
			n = int(token.substr(star + 1))
			item = token.substr(0, star)
		var parts: PackedStringArray = item.substr(1).split(":")
		for k: int in n:
			var res: CommandResult = p.execute(TrackArea.track_build(id, item.begins_with("+"), parts[0], parts[1], int(parts[2])))
			if not res.ok:
				fail("%s refused: %s" % [item, res.error])
				return null
	var r: Ride = p.rides.ride(id)
	assert_true(r.track.is_circuit_complete(), "closed")
	var trains: CommandResult = p.execute(TrackArea.track_trains(id, count, cars))
	assert_true(trains.ok, "%d trains of %d cars: %s" % [count, cars, trains.error])
	return r


## The closest two train fronts come, either way round, or the track's
## length with one train.
func _closest(t: TrackRide) -> float:
	var best: float = t.length()
	for i: int in t.trains.size():
		for j: int in range(i + 1, t.trains.size()):
			var d: float = fposmod(t.trains[j].front - t.trains[i].front, t.length())
			best = minf(best, minf(d, t.length() - d))
	return best


## The ride's test through the park, as the game runs it: true when it
## passed. Says how it went.
func _passes(p: Park, r: Ride) -> bool:
	p.rides.start_test(p, r, false)
	assert_true(_closest(r.track) >= r.track.train_length() - 0.01, "no two trains stand closer than a train's length: %.3f" % _closest(r.track))
	p.tick()
	assert_eq(r.track.hazard, TrackRide.Hazard.NONE, "nothing met on the first tick")
	var n: int = 1 + Fx.run_test(p, r.id, TEST_LIMIT)
	print("    %d trains of %d cars: %s after %d ticks, %s" % [r.track.trains.size(), r.track.cars, "passed" if r.test_fail.is_empty() else r.test_fail, n, Fx.describe(r.track.measurements)])
	return r.test_fail.is_empty() and r.track.test_state == TrackRide.TestState.PASSED


func test_boundaries_closer_than_a_train_make_no_room_for_one() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, CLOSE)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_near(t.length(), 364.65, 0.01, "the circuit")
	assert_eq(t.block_count(), 4, "the station, the lift top and two block brake runs")
	assert_near(t._hold_at[2], t.length() - 12.5, 0.001, "the single block piece")
	assert_near(t._hold_at[3], t.length() - 0.5, 0.001, "the run at the station")
	assert_eq(t.clear_holds(), PackedInt32Array([0, 1, 3]), "12 m is too close for a 15 m train")
	assert_eq(t.clear_blocks(), 3, "three places")
	assert_eq(t.max_trains(), 2, "so two trains")
	assert_eq(t.block_trains_with(6), 3, "the boundaries alone would have said three")
	assert_eq(t.max_trains_with(4), 3, "10 m trains fit in 12 m")
	assert_eq(t.max_trains_with(5), 2, "12.5 m trains do not")
	assert_eq(t.max_trains_with(8), 2, "nor 20 m ones")


func test_the_trains_control_says_why() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, CLOSE)
	if r == null:
		return
	var three: CommandResult = p.check(TrackArea.track_trains(r.id, 3, 6))
	assert_eq(three.error, "blocks_too_close", "blocks enough, but too close together")
	assert_eq(int(three.data.get("max", 0)), 2, "two for now")
	assert_true(p.check(TrackArea.track_trains(r.id, 3, 4)).ok, "three trains of 4 cars fit")
	assert_true(p.check(TrackArea.track_trains(r.id, 2, 6)).ok, "two of 6")
	var q: Park = Fx.park(96)
	var out: Ride = _ride(q, OUT)
	if out == null:
		return
	var third: CommandResult = q.check(TrackArea.track_trains(out.id, 3, 6))
	assert_eq(third.error, "blocks_too_close", "the block brake right after the station")
	assert_eq(int(third.data.get("max", 0)), 2, "two for now")


## What the reset did before: the third train 12 m behind the second. They
## meet on the first tick.
func test_trains_closer_than_their_length_meet_at_once() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, CLOSE, 6, 2)
	if r == null:
		return
	var t: TrackRide = r.track
	t.reset_trains()
	var third: TrackTrain = TrackTrain.new()
	third.front = t._hold_at[2]
	third.prev_front = third.front
	third.phase = TrackTrain.Phase.RUN
	t.trains.append(third)
	t.start_test()
	t.step()
	assert_eq(t.hazard, TrackRide.Hazard.CRASHED, "12 m apart, 15 m long: they meet")


func test_two_trains_run_where_three_met() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, CLOSE, 6, 2)
	if r == null:
		return
	assert_eq(r.track.train_count, 2)
	assert_true(_passes(p, r), "the test passes")
	var fronts: PackedFloat64Array = PackedFloat64Array()
	r.track.reset_trains()
	for tr: TrackTrain in r.track.trains:
		fronts.append(tr.front)
	assert_eq(fronts, PackedFloat64Array([23.0, r.track._hold_at[3]]), "in the station and at the run before it")


func test_shorter_trains_use_the_close_boundaries() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, CLOSE, 4, 3)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.clear_holds(), PackedInt32Array([0, 1, 2, 3]), "12 m is room for 10")
	t.reset_trains()
	assert_near(t.trains[1].front, t._hold_at[3], 0.0001, "the second train at the run before the station")
	assert_near(t.trains[2].front, t._hold_at[2], 0.0001, "the third 12 m behind it")
	assert_true(_passes(p, r), "the test passes")
	# Longer trains leave room for fewer: the count goes down with them.
	var longer: CommandResult = p.execute(TrackArea.track_trains(r.id, 2, 6))
	assert_true(longer.ok, "two trains of 6: " + longer.error)
	assert_eq(t.max_trains(), 2)
	assert_false(p.check(TrackArea.track_trains(r.id, 3, 6)).ok, "not three")


## Two boundaries exactly a train's length apart: the trains touch, and
## nothing meets.
func test_boundaries_just_a_train_apart_count() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, EXACT, 8, 3)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_near(t.train_length(), 20.0, 0.0001, "8 cars")
	assert_near(t._hold_at[3] - t._hold_at[2], 20.0, 0.0001, "the boundaries 20 m apart")
	assert_eq(t.clear_holds(), PackedInt32Array([0, 1, 2, 3]), "all four count")
	assert_eq(t.max_trains(), 3)
	t.reset_trains()
	assert_near(t.trains[1].front - t.trains[2].front, 20.0, 0.0001, "the two trains before the station touch")
	assert_true(_passes(p, r), "the test passes")


## The station's train counts too: across the end of the circuit, and to
## the first place after it.
func test_the_station_needs_its_train_length_both_ways() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, SHORT)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_near(t._hold_at[0], 11.0, 0.0001, "the stop in a 3 tile station")
	assert_near(t._hold_at[3], t.length() - 0.5, 0.001, "the run at the station")
	assert_eq(t.clear_holds(), PackedInt32Array([0, 1, 2]), "11.5 m across the end is too little for 15")
	assert_eq(t.max_trains(), 2)
	assert_eq(t.max_trains_with(4), 3, "and room enough for 10")
	assert_eq(t.max_trains_with(5), 2, "but not for 12.5")
	var shorter: CommandResult = p.execute(TrackArea.track_trains(r.id, 3, 4))
	assert_true(shorter.ok, "three trains of 4 cars: " + shorter.error)
	t.reset_trains()
	assert_near(t.trains[1].front, t._hold_at[3], 0.0001, "the second train at the run before the station")
	assert_true(_closest(t) >= 10.0 - 0.01, "clear of the train in the station")
	var q: Park = Fx.park(96)
	var out: Ride = _ride(q, OUT)
	if out == null:
		return
	var o: TrackRide = out.track
	assert_eq(o.block_count(), 4, "the station, the block brake, the lift top and the run before the station")
	assert_near(o._hold_at[1], 27.5, 0.0001, "3.5 m past the platform's end")
	assert_near(o._hold_at[2], 71.26, 0.01, "the lift top")
	assert_eq(o.clear_holds(), PackedInt32Array([0, 2, 3]), "the block brake right after the station does not count")
	assert_eq(o.max_trains(), 2)
	assert_eq(o.max_trains_with(3), 2, "nor with the shortest trains")


## What the reset did on OUT before: the third train at the lift top. The
## first, leaving the station, ran past the block brake and into it.
func test_a_boundary_a_train_leaving_the_station_runs_past_is_no_place_to_wait() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, OUT, 6, 2)
	if r == null:
		return
	var t: TrackRide = r.track
	t.reset_trains()
	var third: TrackTrain = TrackTrain.new()
	third.front = t._hold_at[2]
	third.prev_front = third.front
	third.phase = TrackTrain.Phase.RUN
	t.trains.append(third)
	t.start_test()
	var tick: int = 0
	while tick < 900 and t.hazard == TrackRide.Hazard.NONE:
		if t.can_dispatch(0):
			t.dispatch(0)
		t.step()
		tick += 1
	print("    three trains on OUT: met after %d ticks, the first at %.2f m, the third at %.2f m" % [tick, t.trains[0].front, t.trains[2].front])
	assert_eq(t.hazard, TrackRide.Hazard.CRASHED, "the first train ran into the third")
	assert_near(t.trains[2].front, t._hold_at[2], 0.001, "still waiting at the lift top")
	assert_near(t.trains[2].front - t.trains[0].front, 15.0, 0.05, "a train's length apart: they met")
	assert_true(tick > 240 and tick < 330, "about 9 s in")
	var q: Park = Fx.park(96)
	var two: Ride = _ride(q, OUT, 6, 2)
	if two == null:
		return
	assert_true(_passes(q, two), "with two trains the test passes")


## A park saved with three trains on CLOSE, as the build before this one
## let the player run, on a ride that has been open: it loads with two, and
## the third is paid back at its full price, 6 cars at $500 = $3,000, since
## the player did nothing. A cut after an edit pays the demolish rate, half
## on a ride that has been open (TrackArea._pay_cut, refund_of): $1,500.
## The player is told, and nothing meets.
func test_a_saved_train_with_no_room_now_is_paid_back_and_said() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, CLOSE, 6, 2)
	if r == null:
		return
	r.opened_tick = 1
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var found: bool = false
	for item: Variant in data["rides"]["rides"]:
		var d: Dictionary = item
		if int(d["id"]) != r.id:
			continue
		found = true
		var track: Dictionary = d["track"]
		track["trains"] = 3
		var states: Array = track.get("train_state", [])
		if not states.is_empty():
			states.append(states[states.size() - 1].duplicate())
	assert_true(found, "the ride is in the save")
	var q: Park = SaveStore.park_from_dict(data, Fx.library())
	assert_not_null(q, "loads: " + SaveStore.last_error)
	if q == null:
		return
	var back: Ride = q.rides.ride(r.id)
	var t: TrackRide = back.track
	assert_eq(t.train_count, 2, "two trains")
	assert_eq(t.trains.size(), 2)
	assert_eq(t.trains_cut, 0, "paid back")
	var worth: int = 6 * 50000
	assert_eq(TrackArea.vehicle_cost(back.def, 6, 1), worth, "one train of 6 cars")
	assert_eq(TrackArea.refund_of(back, worth, false), 150000, "an edit would pay half: $1,500")
	assert_eq(q.finance.cash, p.finance.cash + worth, "all of it back")
	assert_eq(back.paid, r.paid - worth, "the ride's price paid goes down with it")
	var said: Dictionary = {}
	for e: Dictionary in q.events.drain():
		if str(e["kind"]) == "ride.trains_cut":
			said = e["data"]
	assert_eq(int(said.get("ride", 0)), r.id, "the player is told")
	assert_eq(int(said.get("trains", 0)), 1, "one train")
	assert_eq(int(said.get("left", 0)), 2, "two left")
	assert_eq(int(said.get("refund", 0)), worth, "and what came back")
	assert_eq(str(said.get("name", "")), back.name)
	assert_true(_passes(q, back), "the test passes")
	# Saved again, it loads as it is, with nothing more paid.
	var again: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(q))), Fx.library())
	assert_not_null(again)
	if again != null:
		assert_eq(again.finance.cash, q.finance.cash, "nothing more")
		assert_eq(again.rides.ride(r.id).track.train_count, 2)


## A launch is a place to wait only for a train no longer than its run, with
## the train's mark a train's length in (TrackRide._find_holds). The save
## loads its pieces with the car count it was saved with (R24-M1: before,
## the pieces came in with the type's 5 cars and the saved count after, so
## the load cut trains that fit and paid for them). The launched coaster
## here: the launch straights right after the 6 tile station, then a hill
## with a block brake on top, and the plain way home.
##   2 launch straights (8 m), 3 cars (7.5 m): the train fits, its mark at
##     24 + 7.5 = 31.5 m. With 5 cars (12.5 m) it would not.
##   6 launch straights (24 m), 7 cars (17.5 m): the mark at 24 + 17.5 =
##     41.5 m, 18.5 m past the stop. With 5 cars it would be 36.5 m, 13.5 m
##     past the stop: under 17.5, so no place.
## Either way the station, the launch and the block brake make 3 places:
## the type's most, 2 trains.
func test_a_launch_loads_with_the_saved_cars() -> void:
	for spec: Array in [[2, 3, 31.5], [6, 7, 41.5]]:
		var p: Park = Fx.park(128)
		var ids: Array = Fx.times("straight:launch", int(spec[0]))
		ids.append_array(["slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight:block"])
		ids.append_array(["slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight"])
		var r: Ride = Fx.layout(p, 24, 40, 0, ids, true, false, "launched_coaster")
		assert_not_null(r, "built")
		if r == null:
			return
		var cars: int = int(spec[1])
		var res: CommandResult = p.execute(TrackArea.track_trains(r.id, 2, cars))
		assert_true(res.ok, "2 trains of %d cars: %s" % [cars, res.error])
		var t: TrackRide = r.track
		assert_near(t._hold_at[1], float(spec[2]), 0.0001, "%d cars: the launch's mark" % cars)
		assert_eq(t.clear_holds(), PackedInt32Array([0, 1, 2]), "%d cars: three places" % cars)
		var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), Fx.library())
		assert_not_null(q, "loads: " + SaveStore.last_error)
		if q == null:
			return
		var back: TrackRide = q.rides.ride(r.id).track
		assert_eq(back.cars, cars)
		assert_eq(back.train_count, 2, "%d cars: no train cut" % cars)
		assert_eq(q.finance.cash, p.finance.cash, "%d cars: nothing paid back" % cars)
		_same(t, back, "%d cars" % cars)


## The two tracks hold their trains in the same places.
func _same(a: TrackRide, b: TrackRide, what: String) -> void:
	assert_eq(b._hold_at, a._hold_at, what + ": the hold points")
	assert_eq(b._hold_kind, a._hold_kind, what + ": their kinds")
	assert_eq(b.clear_holds(), a.clear_holds(), what + ": the places")
	assert_eq(b.max_trains(), a.max_trains(), what + ": the most trains")
	assert_eq(b.train_count, a.train_count, what + ": the trains")
	assert_eq(b.trains_cut, 0, what + ": none cut")
	var fronts_a: PackedFloat64Array = PackedFloat64Array()
	var fronts_b: PackedFloat64Array = PackedFloat64Array()
	for tr: TrackTrain in a.trains:
		fronts_a.append(tr.front)
	for tr: TrackTrain in b.trains:
		fronts_b.append(tr.front)
	assert_eq(fronts_b, fronts_a, what + ": where the trains stand")


## The pay back on loading is never more than the ride's price paid, and a
## ride the scenario placed gives none: its trains came with the park. The
## ride's price paid goes down by the train's worth either way.
func test_a_load_pays_back_no_more_than_was_paid() -> void:
	for placed: bool in [false, true]:
		var p: Park = Fx.park(96)
		var r: Ride = _ride(p, CLOSE, 6, 2)
		if r == null:
			return
		r.scenario_placed = placed
		r.paid = 100000
		var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
		for item: Variant in data["rides"]["rides"]:
			var d: Dictionary = item
			if int(d["id"]) == r.id:
				(d["track"] as Dictionary)["trains"] = 3
		var q: Park = SaveStore.park_from_dict(data, Fx.library())
		assert_not_null(q, "loads: " + SaveStore.last_error)
		if q == null:
			return
		var back: Ride = q.rides.ride(r.id)
		var want: int = 0 if placed else 100000
		assert_eq(back.track.train_count, 2, "placed %s: two trains" % placed)
		assert_eq(q.finance.cash, p.finance.cash + want, "placed %s: $1,000 at most, none for the scenario's" % placed)
		assert_eq(back.paid, 0, "placed %s: the price paid goes down by the train's $3,000, to nothing" % placed)
		var refund: int = -1
		for e: Dictionary in q.events.drain():
			if str(e["kind"]) == "ride.trains_cut":
				refund = int((e["data"] as Dictionary).get("refund", -1))
		assert_eq(refund, want, "placed %s: the event says what came back" % placed)
