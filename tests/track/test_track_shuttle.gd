# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Shuttle runs (DESIGN 9.5, the twin spike type): an open track with a
## climb at both ends. The train is launched up spike A, falls back and is
## launched again backward through the station, climbs spike B, rolls home
## and the station brakes stop it. A type field "modes" says a type may run
## so; these tests use the launched coaster with modes ["shuttle"].
##
## Hand working for the layout below, launched at 12 m/s: with no losses
## the train climbs v^2 / 2g = 144 / 19.6 = 7.3 m up a spike, less with
## friction and drag, so spikes about 14 m high stop it well short of their
## ends. Run at 40 m/s it would climb 82 m: it must run off spike A's end.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TYPE: String = "shuttle_test"
const SPIKE: Array = ["slope_0_1", "slope_1_2", "slope_2_2", "slope_2_2", "slope_2_2"]


func before_each() -> void:
	var lib: DefLibrary = Fx.library()
	var base: RideDef = lib.ride("launched_coaster")
	var d: RideDef = RideDef.new()
	for prop: Dictionary in base.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			d.set(str(prop["name"]), base.get(str(prop["name"])))
	d.id = TYPE
	d.track = base.track.duplicate(true)
	d.track["modes"] = ["shuttle"]
	lib.rides[TYPE] = d


func after_each() -> void:
	Fx.library().rides.erase(TYPE)


## A station of 6 at (20, 30) facing east; in front four launch straights
## and spike A, behind two straights with brakes at 3 m/s and spike B.
func _shuttle(p: Park, launch: float = 12.0, done: bool = true) -> Ride:
	var id: int = Fx.start(p, 20, 30, 0, 1, 6, TYPE)
	assert_true(id != 0, "station")
	if id == 0:
		return null
	for k: int in 4:
		assert_true(p.execute(TrackArea.track_build(id, true, "straight", "launch")).ok, "launch %d" % k)
	for piece: String in SPIKE:
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, piece))
		assert_true(res.ok, "spike A %s: %s" % [piece, res.error])
	for k: int in 2:
		var res: CommandResult = p.execute(TrackArea.track_build(id, false, "straight", "brake", 30))
		assert_true(res.ok, "brakes %d: %s" % [k, res.error])
	for piece: String in SPIKE:
		var res: CommandResult = p.execute(TrackArea.track_build(id, false, piece))
		assert_true(res.ok, "spike B %s: %s" % [piece, res.error])
	var r: Ride = p.rides.ride(id)
	r.track.launch_speed = launch
	if done:
		var fin: CommandResult = p.execute(TrackArea.track_finish(id))
		assert_true(fin.ok, "done: %s" % fin.error)
	return r


## Runs ticks until the test ends; the number of ticks it took, or -1.
func _test(p: Park, r: Ride, limit: int = 20 * 300) -> int:
	return Fx.run_test(p, r.id, limit)


func test_a_shuttle_type_is_open_until_done_and_never_closes() -> void:
	var p: Park = Fx.park(64, 0)
	var r: Ride = _shuttle(p, 12.0, false)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.shuttle(), "the type runs only as a shuttle")
	assert_eq(t.max_trains(), 1)
	assert_false(t.is_circuit_complete(), "not done yet")
	assert_eq(t.shuttle_shape(), "")
	assert_true(TrackBuilder.close_circuit(p, r.id).is_empty(), "no Close for a shuttle")
	var fin: CommandResult = p.execute(TrackArea.track_finish(r.id))
	assert_true(fin.ok)
	assert_true(t.is_circuit_complete(), "done counts as complete")
	assert_eq(fin.inverse.size(), 1)
	assert_true(p.execute(fin.inverse[0]).ok, "undo")
	assert_false(t.is_circuit_complete())
	assert_true(p.execute(TrackArea.track_finish(r.id)).ok)
	# Taking off a piece opens it again.
	assert_true(p.execute(TrackArea.track_remove_last(r.id, true)).ok)
	assert_false(t.shuttle_done)
	assert_eq(p.execute(TrackArea.track_finish(r.id)).error, "", "still a climb at both ends")


## Done needs a steep climb at both ends and a launch. The refusal names the
## first thing missing, in the order a player builds a shuttle (the front
## first), so the builder can say the next step (TrackRide.shuttle_shape).
func test_done_needs_a_climb_at_both_ends() -> void:
	var p: Park = Fx.park(64, 0)
	var id: int = Fx.start(p, 20, 30, 0, 1, 6, TYPE)
	if id == 0:
		fail("station")
		return
	assert_eq(p.execute(TrackArea.track_finish(id)).error, "shuttle_no_front", "a station alone")
	for k: int in 3:
		assert_true(p.execute(TrackArea.track_build(id, true, "straight", "launch")).ok)
	assert_eq(p.execute(TrackArea.track_finish(id)).error, "shuttle_front_climb", "a level front, no back end")
	assert_eq(p.execute(TrackArea.track_finish(id, false)).error, "bad_value", "not done anyway")
	assert_true(p.execute(TrackArea.track_build(id, false, "straight")).ok)
	assert_eq(p.execute(TrackArea.track_finish(id)).error, "shuttle_front_climb", "level ends")
	for piece: String in SPIKE:
		assert_true(p.execute(TrackArea.track_build(id, true, piece)).ok, "spike A " + piece)
	assert_eq(p.execute(TrackArea.track_finish(id)).error, "shuttle_back_climb", "a level back end")
	for piece: String in SPIKE:
		assert_true(p.execute(TrackArea.track_build(id, false, piece)).ok, "spike B " + piece)
	assert_eq(p.execute(TrackArea.track_finish(id)).error, "", "both ends climb, and a launch")
	# The front spike with no back end yet; then both spikes and no launch.
	var other: int = Fx.start(p, 20, 50, 0, 1, 6, TYPE)
	if other == 0:
		fail("the second station")
		return
	for piece: String in ["straight", "straight"] + SPIKE:
		assert_true(p.execute(TrackArea.track_build(other, true, piece)).ok, "front " + piece)
	assert_eq(p.execute(TrackArea.track_finish(other)).error, "shuttle_no_back", "spike A, nothing behind")
	for piece: String in ["straight"] + SPIKE:
		assert_true(p.execute(TrackArea.track_build(other, false, piece)).ok, "back " + piece)
	assert_eq(p.execute(TrackArea.track_finish(other)).error, "no_launch", "both spikes, no launch")


func test_the_train_goes_out_back_and_home_and_the_test_passes() -> void:
	var p: Park = Fx.park(64, 0)
	var r: Ride = _shuttle(p)
	if r == null:
		return
	var t: TrackRide = r.track
	var passes: PackedInt32Array = PackedInt32Array()
	p.rides.start_test(p, r, false)
	for i: int in 20 * 300:
		p.tick()
		p.events.drain()
		var n: int = t.trains[0].pass_no if not t.trains.is_empty() else 0
		if passes.is_empty() or passes[passes.size() - 1] != n:
			passes.append(n)
		if t.test_state != TrackRide.TestState.RUNNING:
			break
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "passed: %s" % RideStore.fail_text(t))
	# Out, back through the station, home: 1, 2, 3, then in the station.
	assert_eq(Array(passes).slice(0, 4), [1, 2, 3, 0], "passes %s" % str(passes))
	var m: RideMeasurements = t.measurements
	assert_not_null(m)
	if m != null:
		assert_true(m.top_speed > 11.0 and m.top_speed < 14.0, "about the launch speed: %.2f" % m.top_speed)


func test_too_strong_a_launch_runs_off_the_end_and_fails() -> void:
	var p: Park = Fx.park(64, 0)
	var r: Ride = _shuttle(p, 40.0)
	if r == null:
		return
	var t: TrackRide = r.track
	_test(p, r)
	assert_eq(t.test_state, TrackRide.TestState.FAILED)
	assert_true(t.ran_off_end(), "off the end: %s on piece %d" % [r.test_fail, t.hazard_segment])
	assert_eq(t.hazard_segment, t.front_count, "spike A's last piece")


## The save keeps the operation, the done mark and the pass mid run, and
## a circuit ride saves no new keys.
func test_the_save_keeps_a_shuttle_mid_run() -> void:
	var p: Park = Fx.park(64, 0)
	var r: Ride = _shuttle(p)
	if r == null:
		return
	var t: TrackRide = r.track
	p.rides.start_test(p, r, false)
	for i: int in 20 * 300:
		p.tick()
		p.events.drain()
		if t.trains[0].pass_no == 2:
			break
	assert_eq(t.trains[0].pass_no, 2, "on the way back")
	var text: String = JSON.stringify(t.to_dict(), "", true, true)
	var copy: TrackRide = TrackRide.new()
	copy.def = t.def
	var parsed: Variant = JSON.parse_string(text)
	assert_true(parsed is Dictionary and copy.from_dict(p, parsed), "loads")
	assert_true(copy.shuttle())
	assert_true(copy.shuttle_done)
	assert_true(copy.is_circuit_complete())
	assert_eq(copy.trains[0].pass_no, 2, "the pass")
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text, "the same save")
	var plain: Ride = Fx.layout(p, 10, 50, 0, Fx.hill(2) + Fx.times("straight", 4))
	assert_not_null(plain)
	if plain != null:
		var d: Dictionary = plain.track.to_dict()
		assert_false(d.has("operation") or d.has("shuttle_done"), "a circuit saves no shuttle keys")


## Breakdowns end well: whenever the line is held (a vehicle fault, a lift
## or launch fault), the launch stops pushing and the train coasts home to
## the station, where it stands; freed, it runs again.
func test_a_breakdown_at_any_point_of_the_run_brings_the_train_home() -> void:
	for stop_pass: int in [1, 2, 3]:
		var p: Park = Fx.park(64, 0)
		var r: Ride = _shuttle(p)
		if r == null:
			return
		var t: TrackRide = r.track
		p.rides.start_test(p, r, false)
		for i: int in 20 * 300:
			p.tick()
			p.events.drain()
			if t.trains[0].pass_no == stop_pass:
				break
		t.set_held(true)
		for i: int in 20 * 120:
			t.step()
			if t.trains[0].phase == TrackTrain.Phase.STATION:
				break
		var tr: TrackTrain = t.trains[0]
		assert_eq(tr.phase, TrackTrain.Phase.STATION, "home after a fault on pass %d" % stop_pass)
		assert_eq(t.hazard, TrackRide.Hazard.NONE, "no hazard on pass %d" % stop_pass)
		assert_false(tr.frozen)
		t.set_held(false)
		assert_true(t.can_dispatch(0), "it may go again after pass %d" % stop_pass)
