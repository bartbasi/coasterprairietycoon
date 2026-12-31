# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The lift carries the train over the top (DESIGN 9.14). Players often end
## the chain a piece short of the crest, or turn or lean the last part of a
## climb, where the chain cannot go. The train then left the chain slowly
## and rolled back. Now the lift's drive takes over after the last chain
## piece: it pushes the train on at the lift's speed over every piece that
## climbs or runs level, until the track really goes down
## (TrackRide._find_lift_carry).
##
## A short lift by hand, without the drive. The junior coaster's chain runs
## at (2 + 4) / 2 = 3 m/s. Its train is 4 cars of 2.5 m, 10 m. The chain
## lets go when the rear leaves the last chain piece, at the foot of the
## gentle to flat piece (2 m of rise over 8 m). The front is then 10 m on:
## 8.2 m of the train hangs on that piece and 1.8 m is on the level top. On
## a bend from slope 0.5 to level the track lies (8 - u)^2 / 32 below the
## top at u meters along, 2/3 m on average over the piece, so the train's
## middle height still has to rise about 8.2 / 10 x 0.67 = 0.55 m. At 3 m/s
## it has v^2 / 2g = 9 / 19.62 = 0.46 m, less 0.12 x 8.2 / 9.81 = 0.10 m that
## friction takes while the rear crosses the piece: 0.36 m. It stops and
## rolls back. With the drive it keeps 3 m/s until all of it is over.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## The junior coaster's lift with no chain on its top piece, a turn on top,
## the drop and level track. Piece 4 is the top piece, piece 5 the turn,
## piece 6 the first piece down.
const SHORT_LIFT: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0", "curve_medium_r",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight", "straight", "curve_medium_r", "straight"]
## A looping coaster's lift whose last part turns on the climb (piece 4),
## where the chain cannot go, then the top and the drop.
const CURVED_CLIMB: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1", "curve_medium_r_up", "slope_1_0", "straight",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "curve_medium_r", "straight"]
## A lift to 11 m (3 + 3 x 2 + 2), a straight on top (piece 6), a dip 5 m
## down (pieces 7 and 8), a straight (9), a climb to 13 m (10 to 12), then
## the real drop from piece 13.
const SMALL_DIP: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
	"slope_0_m1", "slope_m1_0", "straight", "slope_0_1", "slope_1_1", "slope_1_0",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "curve_medium_r", "straight"]


## The station at (30, 40) heading east, then the pieces; closed by the
## gentle closing search when close is true. null with a failure when it
## does not build.
func _build(p: Park, pieces: Array, def_id: String, close: bool = true) -> Ride:
	var r: Ride = Fx.layout(p, 30, 40, 0, pieces, close, true, def_id)
	if r == null:
		fail("the layout does not build")
	elif close and not r.track.is_circuit_complete():
		fail("the layout does not close")
		return null
	return r


## Runs the test and gives [its state, the lowest speed while train 0's rear
## is between from and to meters along the track].
func _test(t: TrackRide, from: float, to: float) -> Array:
	t.reset_trains()
	t.start_test()
	var least: float = 1.0e9
	var n: int = 0
	while n < 2400 and t.test_state == TrackRide.TestState.RUNNING:
		t.step()
		n += 1
		var tr: TrackTrain = t.trains[0]
		var rear: float = tr.front - t.train_length()
		if tr.phase == TrackTrain.Phase.RUN and rear >= from and rear < to:
			least = minf(least, tr.speed)
	return [t.test_state, least]


func test_a_lift_that_stops_a_piece_short_carries_the_train_over() -> void:
	var p: Park = Fx.park(96)
	var open: Ride = _build(p, SHORT_LIFT.slice(0, 6), "junior_coaster", false)
	if open == null:
		return
	var t: TrackRide = open.track
	assert_near(t.lift_speed, 3.0, 0.0001, "the junior coaster's chain runs at 3 m/s")
	assert_eq(t.lift_driven(), PackedInt32Array([4, 5]), "the drive takes the top piece and the turn")
	assert_false(bool(t.guess()["stalls"]), "the builder's guess gets the train to the end")
	assert_false(t.climbs_without_chain(4), "the top piece needs no chain now")
	var q: Park = Fx.park(96)
	var r: Ride = _build(q, SHORT_LIFT, "junior_coaster")
	if r == null:
		return
	var run: Array = _test(r.track, r.track.segment_start(4), r.track.segment_start(6))
	assert_eq(run[0], TrackRide.TestState.PASSED, "the test passes")
	assert_true(float(run[1]) >= 2.99, "never slower than the lift's 3 m/s over the top: %.3f" % float(run[1]))


## The chain goes only on straight climbs (TrackBuilder.modifier_fits). A
## climb that turns at its end is driven by the lift's drive instead.
func test_the_drive_climbs_a_turn_the_chain_cannot_go_on() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _build(p, CURVED_CLIMB, "looping_coaster")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_false(TrackBuilder.modifier_fits(t.def, TrackCatalog.piece("curve_medium_r_up"), true, "lift"), "no chain on a turn")
	var driven: PackedInt32Array = t.lift_driven()
	for i: int in [3, 4, 5, 6]:
		assert_true(driven.has(i), "piece %d is driven: %s" % [i + 1, driven])
	assert_false(driven.has(7), "not the first piece down")
	var run: Array = _test(t, t.segment_start(3), t.segment_start(7))
	assert_eq(run[0], TrackRide.TestState.PASSED, "the test passes")
	assert_true(float(run[1]) >= 4.49, "never slower than the lift's 4.5 m/s: %.3f" % float(run[1]))


## The drive never runs into a piece that turns riders over, and never past
## a piece with a modifier.
func test_the_drive_stops_short_of_a_loop_and_a_trim() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _build(p, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "straight", "loop_medium_r"], "looping_coaster", false)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(TrackCatalog.piece("loop_medium_r").turns_over(), "a loop turns over")
	assert_false(TrackCatalog.piece("curve_medium_r_b1").turns_over(), "a banked turn does not")
	assert_eq(t.lift_driven(), PackedInt32Array([4, 5]), "the two straights, not the loop")
	assert_near(t._carry_end[t._carry_end.size() - 1], t.segment_start(6), 0.001, "the drive ends where the loop starts")
	assert_false(t.lift_carries(TrackCatalog.piece("straight")), "the track ends in a loop: no drive on after it")
	var q: Park = Fx.park(96)
	var s: Ride = _build(q, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "straight:brake", "straight"], "looping_coaster", false)
	if s == null:
		return
	assert_eq(s.track.lift_driven(), PackedInt32Array([4]), "the straight before the trim, not the trim")


## A small dip, by hand. The top of the lift is 11 m above the platform's
## rail. The dip goes 2 + 3 = 5 m down, no more than LIFT_DIP_MAX (6 m),
## and the climb after it ends at 13 m. A train that left the first top at
## 4.5 m/s gets at most 4.5^2 / (2 x 9.81) = 1.03 m above it, before
## friction: 2 m short of the second top. So the drive goes on through the
## dip to the second top, and the real drop starts there.
## The same dip 7 m deep (2 + 2 + 3) is deeper than LIFT_DIP_MAX: that is the
## real drop, and the drive stops at the first top.
func test_a_small_dip_is_driven_through_and_a_deep_one_is_not() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _build(p, SMALL_DIP, "looping_coaster")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.segments[13].z_in - t.segments[6].z_in, 2, "the second top is 2 m above the first")
	assert_eq(t.segments[6].z_in - t.segments[9].z_in, 5, "the dip is 5 m deep")
	assert_eq(t.lift_driven(), PackedInt32Array([6, 7, 8, 9, 10, 11, 12]), "driven from the first top to the second")
	var run: Array = _test(t, t.segment_start(6), t.segment_start(13))
	assert_eq(run[0], TrackRide.TestState.PASSED, "the test passes")
	assert_true(float(run[1]) >= 4.49, "never slower than the lift's speed through the dip: %.3f" % float(run[1]))
	var q: Park = Fx.park(96)
	var deep: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
		"slope_0_m1", "slope_m1_m1", "slope_m1_0", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0"]
	var s: Ride = _build(q, deep, "looping_coaster", false)
	if s == null:
		return
	assert_eq(s.track.segments[6].z_in - s.track.segments[10].z_in, 7, "this dip is 7 m deep")
	assert_true(s.track.segments[15].z_out > s.track.segments[6].z_in, "and the climb after it ends higher")
	assert_eq(s.track.lift_driven(), PackedInt32Array([6]), "the drive stops at the first top")
	assert_true(s.track.climbs_without_chain(11), "the climb after the deep dip needs its own chain")


## The builder keeps the Lift choice on while the drive would carry the
## train over the next piece, and the closing search counts the drive on
## level track after it (end_carry).
func test_the_builder_knows_what_the_drive_carries() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _build(p, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1"], "looping_coaster", false)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_near(t.end_lift_carry(), 4.5, 0.0001, "the front end is on the drive")
	assert_true(t.lift_carries(TrackCatalog.piece("slope_1_1")), "a climb")
	assert_true(t.lift_carries(TrackCatalog.piece("curve_medium_r_up")), "a turn on the climb")
	assert_true(t.lift_carries(TrackCatalog.piece("slope_1_0")), "the top piece")
	var guess: Dictionary = t.guess(TrackCatalog.piece("curve_medium_r_up"))
	assert_false(bool(guess["stalls"]), "the guess gets the train up the turn")
	var q: Park = Fx.park(96)
	var s: Ride = _build(q, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight"], "looping_coaster", false)
	if s == null:
		return
	assert_true(s.track.lift_carries(TrackCatalog.piece("curve_medium_r")), "level on top")
	assert_false(s.track.lift_carries(TrackCatalog.piece("slope_0_m1")), "the first piece down")
	assert_false(s.track.lift_carries(TrackCatalog.piece("loop_medium_r")), "a loop")
	assert_near(s.track.end_carry(), 4.5, 0.0001, "the closing search keeps 4.5 m/s on the level")


## The chain's own end stays the block boundary, and a train held there
## starts again: the chain still has it.
func test_a_train_held_at_the_top_of_the_lift_starts_again() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _build(p, SHORT_LIFT, "junior_coaster")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t._hold_kind[1], TrackRide.HOLD_LIFT, "the lift's top is a hold point")
	assert_near(t._hold_at[1], t.segment_start(4), 0.001, "at the end of the chain, not of the drive")
	t.reset_trains()
	t.start_test()
	var n: int = 0
	var tr: TrackTrain = t.trains[0]
	# Out of the station first: a held line sends no train.
	while n < 600 and not (tr.phase == TrackTrain.Phase.RUN and tr.front > t.segment_start(2)):
		t.step()
		n += 1
	t.set_held(true)
	while n < 1800 and not (tr.speed < 0.001 and tr.front > t.segment_start(3)):
		t.step()
		n += 1
	assert_near(tr.front, t.segment_start(4), 0.01, "held with its front at the chain's end")
	assert_true(tr.speed < 0.001, "and standing")
	t.set_held(false)
	while n < 2400 and t.test_state == TrackRide.TestState.RUNNING:
		t.step()
		n += 1
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "it starts again and the test passes")


## A loaded track, from its save.
func _load(p: Park, def: RideDef, d: Dictionary) -> TrackRide:
	var t: TrackRide = TrackRide.new()
	t.def = def
	assert_true(t.from_dict(p, JSON.parse_string(JSON.stringify(d))), "the save loads")
	return t


## A pass saved now says it ran with the drive ("lift_drive") and loads with
## it. A pass saved before the drive came has no such field, so it loads
## without the drive and runs exactly as it passed: nothing is driven, so
## the view draws nothing, its test still counts, and it saves as it was. A
## test turns the drive on, and so does any change to the track. A track
## that has not passed gets the drive at once, whatever its save says.
func test_a_pass_from_before_the_drive_keeps_running_as_it_passed() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _build(p, SHORT_LIFT, "junior_coaster")
	if r == null:
		return
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes with the drive: " + r.test_fail)
	var now: Dictionary = JSON.parse_string(JSON.stringify(r.track.to_dict()))
	assert_true(CommandInput.get_bool(now, "lift_drive"), "a pass saved now says it ran with the drive")
	var kept: TrackRide = _load(p, r.track.def, now)
	assert_true(kept.lift_drive, "and loads with it")
	assert_eq(kept.lift_driven(), PackedInt32Array([4, 5]), "the top piece and the turn")
	var old: Dictionary = now.duplicate(true)
	old.erase("lift_drive")
	var before: TrackRide = _load(p, r.track.def, old)
	assert_false(before.lift_drive, "a pass saved before the drive loads without it")
	assert_eq(before.lift_driven(), PackedInt32Array(), "nothing is driven, so nothing is drawn")
	assert_true(before.test_is_current(), "its test still counts")
	assert_false(JSON.parse_string(JSON.stringify(before.to_dict())).has("lift_drive"), "it saves as it was")
	var copy: TrackRide = before.plan_copy()
	assert_false(copy.lift_drive, "a copy runs as the track does")
	before.reset_trains()
	before.start_test()
	assert_true(before.lift_drive, "a test turns the drive on")
	assert_eq(before.lift_driven(), PackedInt32Array([4, 5]))
	var changed: TrackRide = _load(p, r.track.def, old)
	changed.refresh()
	assert_true(changed.lift_drive, "so does a change (every change refreshes the track)")
	var failed: Dictionary = old.duplicate(true)
	failed["test_state"] = int(TrackRide.TestState.FAILED)
	assert_true(_load(p, r.track.def, failed).lift_drive, "a track that failed its test gets the drive at once")
	var untested: Dictionary = old.duplicate(true)
	untested["test_state"] = int(TrackRide.TestState.NONE)
	assert_true(_load(p, r.track.def, untested).lift_drive, "and so does one never tested")


## The open looping coaster of the busy saves passed its test before the
## drive came. It loads without it and runs exactly as the build of
## a83967d ran it: each train sent as soon as its block lets it, on a copy,
## the train is where that build had it, to the millimeter. The numbers come
## from that build, by the same run (a probe loaded this save in a copy of
## it and printed the train every 400 ticks; this build prints the same
## lines for both saves). With the drive it would run another way.
func test_the_open_coaster_of_an_old_save_runs_as_before() -> void:
	for file_name: String in ["format_4_busy.json", "format_5_busy.json"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/save/fixtures/" + file_name))
		var format: int = int(data["format"])
		var p: Park = SaveStore.park_from_dict(data if format == SaveStore.FORMAT else SaveStore.migrate(data, format), Fx.library())
		assert_not_null(p, "%s loads: %s" % [file_name, SaveStore.last_error])
		if p == null:
			continue
		var t: TrackRide = null
		for id: int in p.rides.ids:
			if p.rides.ride(id).track != null:
				t = p.rides.ride(id).track
				assert_eq(p.rides.ride(id).state, Ride.State.OPEN, file_name + ": the coaster is open")
		assert_not_null(t, file_name + " has its coaster")
		if t == null:
			continue
		assert_eq(t.test_state, TrackRide.TestState.PASSED)
		assert_false(t.lift_drive, file_name + ": loads without the drive")
		assert_eq(t.lift_driven(), PackedInt32Array(), "nothing driven, nothing drawn")
		var old: Array = _operate(t.plan_copy())
		assert_near(float(old[0]), 144.544, 0.0006, file_name + ": where a83967d had the train at tick 2000")
		assert_near(float(old[1]), 11.705, 0.0006, "its speed then")
		assert_near(float(old[2]), 67.300, 0.0006, "where it had it at tick 6000")
		assert_near(float(old[3]), 4.500, 0.0006, "its speed then")
		assert_eq(int(old[4]), 4, "after 4 laps")
		var driven: TrackRide = t.plan_copy()
		driven.start_test()
		assert_true(driven.lift_driven().size() > 0, "a test would give it the drive")
		var other: Array = _operate(driven)
		assert_true(absf(float(other[0]) - 144.544) > 0.01, "and the drive would move it otherwise: %.3f" % float(other[0]))


## Runs a copy's trains 6000 ticks, each sent as soon as its block lets it:
## [front at tick 2000, speed then, front at 6000, speed then, laps].
func _operate(c: TrackRide) -> Array:
	c.reset_trains()
	var out: Array = []
	for tick: int in 6000:
		for k: int in c.trains.size():
			if c.can_dispatch(k):
				c.dispatch(k)
		c.step()
		if tick == 1999 or tick == 5999:
			out.append(c.trains[0].front)
			out.append(c.trains[0].speed)
	out.append(c.trains[0].laps)
	return out
