# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The excitement guess of a finish (DESIGN 10.8): the rest of a test lap
## walked on from a piece (TrackRide.lap_rest), against the test itself.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Beginner: GDScript = preload("res://tests/track/beginner_rides.gd")


## A 13 m hill with the chain (Fx.hill(4)) and the way home Close circuit
## finds, tested with one train. Walked on from the first piece of the track
## and from the first piece after the hill, with the lap as the test had it
## when the front of the train came there, the walk finds what the test
## found: the same drops and inversions, the lap time within 3%, the top
## speed within 0.3 m/s and the excitement within 0.10.
func test_the_rest_of_a_lap_walked_is_what_the_test_found() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(4))
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "tested")
	var lap: TrackLap = t.last_lap()
	var m: RideMeasurements = t.measurements
	if lap == null or m == null:
		fail("no test lap")
		return
	print("    test: %s, E %d" % [Fx.describe(m), t.excitement])
	for from: int in [1, Fx.hill(4).size() + 1]:
		var w: RideMeasurements = t.lap_rest(from, lap.front_in[from], lap.front_state(from))
		assert_not_null(w, "walked from %d" % from)
		if w == null:
			continue
		var e: int = int(TrackRatings.compute(w, t.def.track, 0.0)["excitement"])
		print("    from %d: %s, E %d" % [from, Fx.describe(w), e])
		assert_eq(w.drops, m.drops, "drops from %d" % from)
		assert_eq(w.inversions, m.inversions, "inversions from %d" % from)
		assert_near(w.lap_time, m.lap_time, 0.03 * m.lap_time, "lap time from %d" % from)
		assert_near(w.top_speed, m.top_speed, 0.3, "top speed from %d" % from)
		assert_near(float(e), float(t.excitement), 10.0, "excitement from %d" % from)


## The walk a slice at a time (rest_begin, rest_on) measures to the last
## digit what it does whole (lap_rest), however it is sliced, and takes as
## many steps. A walk that comes round says nothing more (said "").
func test_a_walk_in_slices_is_the_walk_whole() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(4))
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	var lap: TrackLap = t.last_lap()
	if lap == null:
		fail("no test lap")
		return
	var whole: TrackRide.RestState = t.rest_begin(1, lap.front_in[1], lap.front_state(1))
	assert_true(t.rest_on(whole, 1 << 30), "done whole")
	assert_not_null(whole.out, "walked whole")
	assert_eq(whole.said, "", "came round")
	if whole.out == null:
		return
	for slice: int in [1, 7, 200]:
		var w: TrackRide.RestState = t.rest_begin(1, lap.front_in[1], lap.front_state(1))
		var calls: int = 0
		while not t.rest_on(w, slice) and calls < 100000:
			calls += 1
		assert_eq(w.steps, whole.steps, "steps in slices of %d" % slice)
		assert_not_null(w.out, "walked in slices of %d" % slice)
		if w.out == null:
			continue
		var a: RideMeasurements = w.out
		var b: RideMeasurements = whole.out
		var same: bool = a.top_speed == b.top_speed and a.average_speed == b.average_speed and a.g_vertical_max == b.g_vertical_max \
				and a.g_vertical_min == b.g_vertical_min and a.g_lateral == b.g_lateral and a.airtime == b.airtime and a.drops == b.drops \
				and a.biggest_drop == b.biggest_drop and a.inversions == b.inversions and a.length == b.length and a.lap_time == b.lap_time \
				and a.max_height == b.max_height
		assert_true(same, "slices of %d measure the same: %s against %s" % [slice, Fx.describe(a), Fx.describe(b)])


## A walk that can not come round says why: the train stops on the hill
## when it comes to it far too slowly with the chain taken off its climb,
## on a piece of the climb; with no lap to go on from it can not tell.
func test_a_walk_that_does_not_come_round_says_why() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(4))
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	var lap: TrackLap = t.last_lap()
	if lap == null:
		fail("no test lap")
		return
	var none: TrackRide.RestState = t.rest_begin(1, 5.0, PackedFloat64Array())
	assert_true(t.rest_on(none, 10), "done at once")
	assert_eq(none.said, "cant", "no lap state")
	# The chain off the climb: from the first piece at 1 m/s the train does
	# not get up the 13 m hill.
	var bare: TrackRide = TrackFinisher._copy(t)
	for k: int in range(1, bare.front_count + 1):
		var seg: TrackSegment = bare.segments[k].copy()
		seg.flags &= ~TrackSegment.FLAG_LIFT
		bare.segments[k] = seg
	bare.refresh()
	var w: TrackRide.RestState = bare.rest_begin(1, 1.0, lap.front_state(1))
	bare.rest_on(w, 1 << 30)
	assert_null(w.out, "not round")
	assert_eq(w.said, "stops", "stops")
	assert_true(w.stop_at >= 1 and w.stop_at <= Fx.hill(4).size(), "on the hill: piece %d" % w.stop_at)


## Where the walk says the train stops, the real test fails there too: the
## same hill with the chain taken off its climb, tested, rolls back from a
## piece of the climb, and the walk from the first piece, with what that
## test's lap had there, stops on that same piece. This is what lets a
## finish of a style skip such a test and mend at once (TrackFinisher._unrun).
func test_a_walk_stops_where_the_test_fails() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(4))
	assert_not_null(r, "built")
	if r == null:
		return
	var bare: TrackRide = TrackFinisher._copy(r.track)
	for k: int in range(1, bare.front_count + 1):
		var seg: TrackSegment = bare.segments[k].copy()
		seg.flags &= ~TrackSegment.FLAG_LIFT
		bare.segments[k] = seg
	bare.refresh()
	bare.reset_trains()
	bare.start_test()
	var ticks: int = 0
	while bare.test_state == TrackRide.TestState.RUNNING and ticks < 20 * 300:
		bare.step()
		ticks += 1
	assert_eq(bare.test_state, TrackRide.TestState.FAILED, "the test fails")
	var lap: TrackLap = bare.last_lap()
	if lap == null or lap.front_in[1] <= 0.0:
		fail("no lap to go on from")
		return
	var w: TrackRide.RestState = bare.rest_begin(1, lap.front_in[1], lap.front_state(1))
	bare.rest_on(w, 1 << 30)
	print("    test: %s at piece %d; walk: %s at piece %d" % [TrackFinisher._fault(bare), bare.hazard_segment, w.said, w.stop_at])
	assert_eq(w.said, "stops", "the walk stops")
	assert_eq(w.stop_at, bare.hazard_segment, "on the piece the test names")


## No guess without Simple's finish and its test lap: a finisher that has
## not looked yet says -1, and so does a walk from a piece the train never
## came to or with no lap state.
func test_no_guess_without_a_lap_to_go_on_from() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(4))
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.WILD)
	assert_eq(f.excite_guess(r.track), -1, "no Simple's finish yet")
	assert_null(r.track.lap_rest(1, 5.0, PackedFloat64Array()), "no lap state")
	assert_null(r.track.lap_rest(0, 5.0, PackedFloat64Array()), "not from the station")


## Two of the beginner coasters of tests/track/beginner_eval.gd, half built,
## each with a walk of Gentle's search that says the train does not come
## round, as the test then finds each time the search runs it. The copy is
## mended as after that test, untested, and the search goes on with the test
## of the mended copy (TrackFinisher._unrun). On coaster 2, a blade coaster,
## the train runs off the platform on the first candidate: the mend is the
## one after the test, a brake on the way home. On coaster 136, a launched
## one, it stops on piece 45 of the third candidate. Nothing mends that, so
## the search goes on to the next one, as after the test, and ends with the
## gentle finish it ends with when every candidate is tested (guess_off),
## with one test fewer.
func test_a_finish_the_walk_says_does_not_come_round_is_mended_untested() -> void:
	var ends: Array[Dictionary] = [
		{"n": 2, "type": "blade_coaster", "said": "runs off the platform", "whole": false},
		{"n": 136, "type": "storm_launch", "said": "stops", "whole": true},
	]
	for one: Dictionary in ends:
		var made: Dictionary = Beginner.make(int(one["n"]), str(one["type"]))
		assert_true(made.has("ride"), "built: %s" % made)
		if not made.has("ride"):
			continue
		var p: Park = made["park"]
		var r: Ride = made["ride"]
		var simple: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE)
		var guard: int = 0
		while not simple.step(1000000) and guard < 100000:
			guard += 1
		var runs: Array[TrackFinisher] = []
		for off: bool in [false, true]:
			var f: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.GENTLE)
			f.base = simple.base_out()
			f.guess_off = off
			guard = 0
			# To the end, or to the first mend.
			while not f.step() and guard < 1000000 and (bool(one["whole"]) or _mends(f).is_empty()):
				guard += 1
			print("    %d %s, guess %s: %d tests, %d nodes, %s, mends %s" % [one["n"], one["type"], "off" if off else "on", f.tests, f.nodes, ("plain" if f.plain else "%d pieces" % f.route.size()) if f.done else "to its first mend", _mends(f)])
			runs.append(f)
		var said: String = " | ".join(runs[0].trace)
		assert_true(said.contains("not tested: by the guess the train %s" % one["said"]), "%d: a copy mended untested" % one["n"])
		assert_false(" | ".join(runs[1].trace).contains("not tested"), "%d: every copy tested with the guess off" % one["n"])
		if not bool(one["whole"]):
			assert_false(_mends(runs[1]).is_empty(), "%d: a mend with the guess off" % one["n"])
			assert_eq(_mends(runs[0]), _mends(runs[1]), "%d: the same mend" % one["n"])
			continue
		for f: TrackFinisher in runs:
			assert_true(" | ".join(f.trace).contains("the lead fails its test"), "%d: on to the next candidate, guess %s" % [one["n"], "off" if f.guess_off else "on"])
		assert_true(runs[0].done and runs[1].done, "%d: over" % one["n"])
		assert_false(runs[0].plain, "%d: a gentle finish" % one["n"])
		assert_eq(" ".join(runs[0].route), " ".join(runs[1].route), "%d: the same finish" % one["n"])
		assert_eq(runs[0].plain, runs[1].plain, "%d: both gentle" % one["n"])
		assert_eq(runs[0].tests, runs[1].tests - 1, "%d: one test fewer" % one["n"])


## The mends on the trace of finisher f, in order (TrackFinisher._mend).
func _mends(f: TrackFinisher) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for line: String in f.trace:
		for head: String in ["brake on the way's piece", "chain on the way's climb", "chain on the player's climb", "launch at"]:
			if line.begins_with(head):
				out.append(line)
	return out
