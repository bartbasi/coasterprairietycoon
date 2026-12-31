# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The piece that hurts (TrackArea.sore_spots): after a test, the pieces
## where the forces went past the limits the why lines warn about, or where
## the train rolled back, each with one cure the builder can make there and
## who built the piece. A saved ride keeps no peaks by piece, so the test is
## run again on a copy, which gives the same spots.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## The lift hill of the fixtures (17 m), a loop, then two unbanked medium
## turns at speed, the way home on straights and brakes, and Close.
func _sharp(p: Park) -> Ride:
	var ids: Array = Fx.hill(6)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["curve_medium_r", "curve_medium_r"])
	ids.append_array(Fx.times("straight", 14))
	ids.append_array(Fx.times("straight:brake", 6))
	return Fx.layout(p, 10, 30, 0, ids)


## The same hill with no chain: the train rolls back on it. Close says at
## once that no train reaches the end (TrackCloser.walled, "stall"), so the
## plain route closes it.
func _no_chain(p: Park) -> Ride:
	var ids: Array = Fx.hill(6, false)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 6))
	return Fx.layout(p, 10, 30, 0, ids, true, false)


## The track as the save store writes and reads it, in place of the ride's.
func _reload(p: Park, r: Ride) -> void:
	var copy: TrackRide = TrackRide.new()
	copy.def = r.track.def
	var parsed: Variant = JSON.parse_string(JSON.stringify(r.track.to_dict(), "", true, true))
	assert_true(parsed is Dictionary and copy.from_dict(p, parsed), "the save loads")
	r.track = copy


## Station (0), the hill's 16 pieces (1 to 16), the loop (17), a straight
## (18), then the turns at 19 and 20. The train comes off the loop at about
## 12.6 m/s: from 17 m up, at the 4.5 m/s of the chain, it has
## v^2 = 4.5^2 + 2 x 9.81 x 17 = 353.8 at the bottom less friction and drag
## (about 2 x (0.12 + 0.0002 x 300) x 180 m = 65), so about 17 m/s there,
## measured 18.0. The turn has a 10 m radius (4 x 3 - 2), so with no bank
## a rider feels v^2 / (r g) = 12.6^2 / 98.1 = 1.6 g at 12.6 m/s and
## 3.3 g at 18 m/s, past the 1.4 g limit either way. The test lap measured
## 3.98 g averaged: the train runs faster than the loop's top through it.
func test_a_sharp_turn_is_the_piece_that_hurts() -> void:
	var p: Park = Fx.park()
	var r: Ride = _sharp(p)
	assert_not_null(r, "ride built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "the test passes")
	assert_true(t.measurements.g_lateral > TrackRatings.G_LAT_LIMIT, "too much sideways: %.2f g" % t.measurements.g_lateral)
	var spots: Array[Dictionary] = TrackArea.sore_spots(p, r.id)
	assert_true(spots.size() >= 1 and spots.size() <= TrackArea.SORE_MAX, "spots: %d" % spots.size())
	if spots.is_empty():
		return
	var worst: Dictionary = spots[0]
	assert_eq(worst["kind"], "lateral")
	assert_eq(int(worst["segment"]), 19, "the first medium turn")
	assert_eq(t.segments[int(worst["segment"])].piece, "curve_medium_r")
	assert_eq(float(worst["value"]), t.measurements.g_lateral, "the value is the lap's own peak")
	assert_eq(float(worst["limit"]), TrackRatings.G_LAT_LIMIT)
	assert_eq(worst["cure"], "bank", "a looping coaster can bank it")
	assert_eq(worst["by"], "player")
	# Every spot went past its limit, worst first.
	for s: Dictionary in spots:
		var low: bool = float(s["limit"]) < 0.0
		assert_true(float(s["value"]) < float(s["limit"]) if low else float(s["value"]) > float(s["limit"]), "past the limit: %s" % s)


## The peaks by piece are the lap's peaks, shared out: the most of them is
## exactly what the test measured, for every kind.
func test_peaks_by_piece_add_up_to_the_measurements() -> void:
	var p: Park = Fx.park()
	var r: Ride = _sharp(p)
	if r == null:
		fail("ride built")
		return
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	var rec: Dictionary = t.test_record()
	assert_false(rec.is_empty(), "the test is recorded")
	if rec.is_empty():
		return
	var lap: TrackLap = rec["lap"]
	assert_true(lap.by_piece, "by piece")
	assert_eq(lap.win_lat.size(), t.segments.size(), "a peak a piece")
	var lat: float = 0.0
	var hi: float = -1.0e9
	var lo: float = 1.0e9
	for k: int in lap.win_lat.size():
		lat = maxf(lat, lap.win_lat[k])
		hi = maxf(hi, lap.win_hi[k])
		lo = minf(lo, lap.win_lo[k])
	assert_eq(lat, t.measurements.g_lateral, "sideways")
	assert_eq(hi, t.measurements.g_vertical_max, "most vertical")
	assert_eq(lo, t.measurements.g_vertical_min, "least vertical")


## A saved ride has no peaks by piece: the first call runs the test again on
## a copy and finds the same spots, values to the last bit. Who built each
## piece is not saved, so "by" is then "". The ride itself does not change.
func test_a_saved_ride_finds_the_same_spots() -> void:
	var p: Park = Fx.park()
	var r: Ride = _sharp(p)
	if r == null:
		fail("ride built")
		return
	Fx.run_test(p, r.id)
	var before: Array[Dictionary] = TrackArea.sore_spots(p, r.id)
	_reload(p, r)
	var t: TrackRide = r.track
	var version: int = t.version
	var save: String = JSON.stringify(t.to_dict())
	var started: int = Time.get_ticks_usec()
	var after: Array[Dictionary] = TrackArea.sore_spots(p, r.id)
	print("    run again in %.1f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	assert_eq(after.size(), before.size(), "as many spots")
	for k: int in mini(before.size(), after.size()):
		for key: String in ["segment", "kind", "value", "limit", "cure"]:
			assert_eq(after[k][key], before[k][key], "%s of spot %d" % [key, k])
		assert_eq(after[k]["by"], "", "not known after a load")
	assert_eq(t.version, version, "same track")
	assert_true(JSON.stringify(t.to_dict()) == save, "the ride's save did not change")
	# The second call uses what the first ran.
	started = Time.get_ticks_usec()
	TrackArea.sore_spots(p, r.id)
	assert_true(Time.get_ticks_usec() - started < 20000, "kept, not run again")


## The run again may go a few ticks a call, so a window can spread it over
## frames: empty and pending until it is done, then the same spots.
func test_the_run_again_can_go_a_few_ticks_at_a_time() -> void:
	var p: Park = Fx.park()
	var r: Ride = _sharp(p)
	if r == null:
		fail("ride built")
		return
	Fx.run_test(p, r.id)
	var before: Array[Dictionary] = TrackArea.sore_spots(p, r.id)
	assert_false(TrackArea.sore_pending(p, r.id), "nothing to run after the test itself")
	_reload(p, r)
	var calls: int = 0
	var after: Array[Dictionary] = []
	while calls < 1000:
		calls += 1
		after = TrackArea.sore_spots(p, r.id, 50)
		if not TrackArea.sore_pending(p, r.id):
			break
		assert_true(after.is_empty(), "nothing while pending")
	# The lap takes 1346 ticks: 27 calls of 50.
	assert_eq(calls, 27, "calls")
	assert_eq(after.size(), before.size(), "as many spots")
	for k: int in mini(before.size(), after.size()):
		assert_eq(after[k]["value"], before[k]["value"], "value of spot %d" % k)
		assert_eq(after[k]["segment"], before[k]["segment"], "piece of spot %d" % k)


## With no chain the test fails on the hill: the first spot is the climb.
## The hill climbs 3 + 6 x 2 + 2 = 17 m. The middle of the 15 m train came
## onto it at the platform's 2.0 m/s (the platform pushes while the rear is
## on it) and got 1.18 m up: about 7.5 m into the first climb piece, where
## the rear left the platform, plus 2^2 / (2 x 9.81) = 0.2 m. It needed
## sqrt(2^2 + 2 x 9.81 x (17 - 1.18)) = sqrt(4 + 310.4) = 17.7 m/s there.
func test_a_rollback_names_the_climb_and_its_lift() -> void:
	var p: Park = Fx.park()
	var r: Ride = _no_chain(p)
	if r == null:
		fail("ride built")
		return
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	assert_eq(t.fail_hazard, TrackRide.Hazard.ROLLED_BACK, "rolled back")
	var spots: Array[Dictionary] = TrackArea.sore_spots(p, r.id)
	assert_false(spots.is_empty(), "a spot")
	if spots.is_empty():
		return
	var s: Dictionary = spots[0]
	assert_eq(s["kind"], "slow")
	assert_eq(int(s["segment"]), t.hazard_segment, "the piece the test named")
	assert_eq(s["cure"], "lift")
	assert_near(float(s["value"]), 2.0, 1.0e-9, "came on at the platform's speed")
	var reach: float = float(t.test_record()["reach"])
	assert_true(reach > 0.9 and reach < 1.5, "got about 1.2 m up: %.3f" % reach)
	assert_near(float(s["limit"]), sqrt(4.0 + 2.0 * 9.81 * (17.0 - reach)), 0.001, "needed")
	assert_true(float(s["limit"]) > 17.5 and float(s["limit"]) < 18.0, "about 17.7 m/s: %.2f" % float(s["limit"]))
	# After a load the test runs again and fails the same way.
	_reload(p, r)
	var again: Array[Dictionary] = TrackArea.sore_spots(p, r.id)
	assert_eq(again.size(), spots.size(), "as many")
	if not again.is_empty():
		for key: String in ["segment", "kind", "value", "limit", "cure"]:
			assert_eq(again[0][key], s[key], key)


## Close marks its pieces; an undo of taking one away puts it back marked;
## a load forgets.
func test_close_marks_its_pieces() -> void:
	var p: Park = Fx.park()
	var ids: Array = Fx.hill(6)
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 4))
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, false)
	if r == null:
		fail("ride built")
		return
	var built: int = r.track.segments.size()
	var route: Dictionary = TrackBuilder.close_circuit(p, r.id)
	assert_false(route.is_empty(), "a way home")
	if route.is_empty():
		return
	assert_true(p.execute(route).ok, "closed")
	var t: TrackRide = r.track
	for k: int in t.segments.size():
		var want: int = TrackSegment.ORIGIN_PLAYER if k < built else TrackSegment.ORIGIN_CLOSE
		assert_eq(t.segments[k].origin, want, "piece %d" % k)
	var last: TrackSegment = t.segments[t.segments.size() - 1]
	var removed: CommandResult = p.execute(TrackArea.track_remove_last(r.id, true))
	assert_true(removed.ok, "taken away")
	assert_true(p.execute(removed.inverse[0]).ok, "put back")
	assert_eq(t.segments[t.segments.size() - 1].piece, last.piece)
	assert_eq(t.segments[t.segments.size() - 1].origin, TrackSegment.ORIGIN_CLOSE, "still Close's")
	_reload(p, r)
	for k: int in range(1, r.track.segments.size()):
		assert_eq(r.track.segments[k].origin, TrackSegment.ORIGIN_UNKNOWN, "piece %d after a load" % k)


## The cures read the piece and what the type and the park allow.
func test_cures_by_piece() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.times("straight", 4), false)
	if r == null:
		fail("ride built")
		return
	var t: TrackRide = r.track
	# [piece, kind, cure]. The cure reads only the piece id, so the ids are
	# set straight on the segments. A looping coaster has banks 0 to 2, all
	# three curve sizes, the loop, long slopes and brakes, but no extra long
	# slopes.
	var rows: Array = [
		["curve_medium_r", "lateral", "bank"],
		["curve_medium_l_b1", "lateral", "bank"],
		["curve_medium_r_b2", "lateral", "wider"],
		["curve_large_l_b2", "lateral", "brakes"],
		["curve_small_r_up", "lateral", "wider"],
		["slope_m1_0", "vertical_up", "longer"],
		["slope_m1_0_long", "vertical_up", "brakes"],
		["loop_medium_r", "vertical_up", "wider"],
		["loop_large_r", "vertical_up", "brakes"],
		["slope_0_m1", "vertical_down", "longer"],
		["camelback", "vertical_down", "brakes"],
		["straight", "slow", ""],
	]
	for row: Array in rows:
		t.segments[2].piece = str(row[0])
		assert_eq(TrackArea.cure_for(p, r.id, 2, str(row[1])), str(row[2]), "%s %s" % [row[0], row[1]])
	# No cure for the station or a piece past the end.
	assert_eq(TrackArea.cure_for(p, r.id, 0, "lateral"), "")
	assert_eq(TrackArea.cure_for(p, r.id, t.segments.size(), "lateral"), "")


## Nothing to say before a test, and nothing once the track changed after
## it.
func test_no_spots_without_a_test_of_this_track() -> void:
	var p: Park = Fx.park()
	var r: Ride = _sharp(p)
	if r == null:
		fail("ride built")
		return
	assert_true(TrackArea.sore_spots(p, r.id).is_empty(), "no test yet")
	Fx.run_test(p, r.id)
	assert_false(TrackArea.sore_spots(p, r.id).is_empty(), "after the test")
	var t: TrackRide = r.track
	var seg: int = t.segments.size() - 2
	assert_true(p.execute(TrackArea.track_modify(r.id, seg, "", 0)).ok, "a change")
	assert_true(TrackArea.sore_spots(p, r.id).is_empty(), "the track changed since")


## A track changed after its failed test is a track nobody tested, also after
## a save: the save says so ("changed_since_test"), so the load does not run
## the test again on the changed track and show its spots as the test's
## (review L2). An unchanged one keeps its spots through a load, and a change
## after the load ends them too.
func test_a_track_changed_after_its_failed_test_shows_no_spots_after_a_load() -> void:
	var p: Park = Fx.park()
	var r: Ride = _no_chain(p)
	if r == null:
		fail("ride built")
		return
	Fx.run_test(p, r.id)
	assert_eq(r.track.fail_hazard, TrackRide.Hazard.ROLLED_BACK, "rolled back")
	assert_false(TrackArea.sore_spots(p, r.id).is_empty(), "spots after the test")
	assert_false(r.track.to_dict().has("changed_since_test"), "no mark on a track as it was tested")
	# Unchanged through a load: the spots stay, and so does the lack of a mark.
	_reload(p, r)
	assert_true(r.track.test_is_current(), "the test is of this track")
	assert_false(TrackArea.sore_spots(p, r.id).is_empty(), "spots after a load")
	assert_false(r.track.to_dict().has("changed_since_test"))
	# A change after the load ends them.
	var seg: int = r.track.segments.size() - 2
	assert_true(p.execute(TrackArea.track_modify(r.id, seg, "", 0)).ok, "a change")
	assert_false(r.track.test_is_current(), "changed since")
	assert_true(TrackArea.sore_spots(p, r.id).is_empty(), "no spots for the changed track")
	assert_true(r.track.to_dict().get("changed_since_test", false), "the save says so")
	# And the next load keeps knowing it, for as long as the test is not run again.
	_reload(p, r)
	assert_false(r.track.test_is_current(), "still changed since")
	assert_true(TrackArea.sore_spots(p, r.id).is_empty(), "still none")
	assert_false(r.track.record_pending(), "nothing runs again")
	assert_true(r.track.to_dict().get("changed_since_test", false), "and saved again")
	# A new test is of the track as it is now.
	Fx.run_test(p, r.id)
	assert_true(r.track.test_is_current(), "tested again")
	assert_false(r.track.to_dict().has("changed_since_test"), "the mark is gone")
