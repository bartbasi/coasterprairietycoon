# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The brake fault, B7 (DESIGN 9.10): "The next brake or block brake the
## first train reaches does not slow it. If the block ahead is occupied, the
## trains collide (9.12). If not, the train runs on and the brake fault
## becomes a normal stop at the station."
##
## The reference layout: a 6 tile station (24 m; a train stops with its
## front at 23 m), a chain lift to 17 m, the drop, a long level way round,
## and one run of brakes right before the station: six trim brakes set to
## 8 m/s, then two block brake pieces, eight level straights of 4 m in all.
## Two trains of six 2.5 m cars (15 m long). The station, the lift and the
## block brake make three blocks, so two trains may run.
##
## Train A (0) leaves first. Train B (1) starts at the block brake, rolls
## into the station once A has gone, and then either stays there, so the
## block past the brakes is occupied when A comes round, or leaves behind A,
## so that block is free.
##
## _tick runs the line as the ride store runs a B7 (RideStore._operate):
## once brake_fault_active() is false and nothing has crashed, the line is
## held, and every train stops at its next block boundary or the station.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## A long enough wait for A to come round: about 850 ticks.
const LAP_TICKS: int = 1500


## The reference layout. The back end is built first, nearest the station
## first: the two block brake pieces, then the six trims before them. Then
## the lift and drop at the front, and the plain closing route, which adds
## no brakes.
func _ride(p: Park) -> Ride:
	var id: int = Fx.start(p, 10, 30, 0, 1, 6, "looping_coaster")
	if id == 0:
		return null
	var back: Array = Fx.times("straight:block", 2) + Fx.times("straight:brake", 6)
	for item: Variant in back:
		var parts: PackedStringArray = str(item).split(":")
		var res: CommandResult = p.execute(TrackArea.track_build(id, false, parts[0], parts[1], 80 if parts[1] == "brake" else 0))
		if not res.ok:
			fail("%s refused: %s" % [item, res.error])
			return null
	var r: Ride = p.rides.ride(id)
	r = Fx.layout_more(p, r, Fx.hill(6) + ["straight", "straight"])
	if r == null:
		return null
	var route: Array = []
	for piece: String in TrackBuilder.find_route(p, r, id, false):
		route.append(piece)
	r = Fx.layout_more(p, r, route)
	if r == null or not r.track.is_circuit_complete():
		fail("the layout does not close")
		return null
	return r


## The track with its two trains, A dispatched, and the brake fault on or
## off.
func _start(p: Park, fault: bool) -> TrackRide:
	var r: Ride = _ride(p)
	if r == null:
		return null
	var t: TrackRide = r.track
	t.train_count = 2
	t.reset_trains()
	assert_eq(t.trains.size(), 2, "two trains fit")
	t.set_brake_fault(fault)
	t.dispatch(0)
	return t


## The first piece of the brake run.
func _run_first(t: TrackRide) -> int:
	for i: int in range(1, t.segments.size()):
		if t.segments[i].flags & TrackRide.FAULT_FLAGS != 0:
			return i
	return -1


## One tick. B leaves the station behind A when leave_b and it can.
func _tick(t: TrackRide, leave_b: bool, b7: bool) -> void:
	if leave_b and t.trains[1].phase == TrackTrain.Phase.STATION and not t.trains[1].dispatched and t.trains[0].laps == 0 and t.can_dispatch(1):
		t.dispatch(1)
	t.step()
	if b7 and not t.brake_fault_active() and not t.held and t.hazard == TrackRide.Hazard.NONE:
		t.set_held(true)


func test_the_reference_layout() -> void:
	var p: Park = Fx.park()
	var t: TrackRide = _start(p, false)
	if t == null:
		return
	var first: int = _run_first(t)
	assert_eq(t.segments.size() - first, 8, "eight brake pieces end the loop")
	assert_near(t.length() - t.segment_start(first), 32.0, 0.001, "32 m of brakes")
	assert_eq(t.segments[t.segments.size() - 1].flags, TrackSegment.FLAG_BLOCK)
	assert_eq(t.max_trains(), 2)
	assert_near(t.stop_point(), 23.0, 0.001)
	assert_near(t.train_length(), 15.0, 0.001)


## Hand working. On the run the track is level, so with its brakes failed a
## train loses only what rolling friction (0.12 m/s^2) and air drag
## (0.0002 v^2 m/s^2) take:
##   v_b^2 = v_a^2 - 2 (0.12 + 0.0002 vm^2) (x_b - x_a), vm^2 = (v_a^2 + v_b^2) / 2
## A comes to the brakes at about 15.1 m/s. From the tick its last car is
## on the run (front 15 m in) to the last tick before its front reaches the
## station, about 16 m: v_a = 14.9 m/s, drag 0.0002 x 220 = 0.044 m/s^2,
## v_b^2 = 222 - 2 x 0.164 x 16 = 216.8, v_b = 14.72 m/s. The test works
## the same sum from the measured v_a, x_a and x_b.
## With the brakes working the trims take A down at 5 m/s^2 to 8 m/s, which
## from 15.1 m/s takes (228 - 64) / (2 x 5) = 16.4 m, and the block brake
## takes it on to its release speed, 2 m/s, within (64 - 4) / 10 = 6 m of
## its start, 2 m before the run's end.
func test_a_failed_brake_run_does_not_slow_the_train() -> void:
	for fault: bool in [true, false]:
		var p: Park = Fx.park()
		var t: TrackRide = _start(p, fault)
		if t == null:
			return
		var run_start: float = t.segment_start(_run_first(t))
		var run_end: float = t.length()
		var x_a: float = -1.0
		var v_a: float = 0.0
		var x_b: float = -1.0
		var v_b: float = 0.0
		var v_in: float = 0.0
		for tick: int in LAP_TICKS:
			_tick(t, true, fault)
			var a: TrackTrain = t.trains[0]
			if a.phase != TrackTrain.Phase.RUN:
				if x_b > 0.0:
					break
				continue
			if v_in == 0.0 and a.front >= run_start:
				v_in = a.speed
			if a.front - t.train_length() >= run_start and a.front < run_end:
				if x_a < 0.0:
					x_a = a.front
					v_a = a.speed
				x_b = a.front
				v_b = a.speed
		assert_true(x_a > 0.0 and x_b > x_a + 10.0, "A crossed the run: %.2f to %.2f" % [x_a, x_b])
		if fault:
			assert_near(v_in, 15.1, 0.3, "A comes to the brakes at about 15.1 m/s")
			var c: float = TrackRide.DRAG * (x_b - x_a)
			var expect: float = sqrt((v_a * v_a * (1.0 - c) - 2.0 * TrackRide.FRICTION * (x_b - x_a)) / (1.0 + c))
			assert_near(v_b, expect, 0.02, "only friction and drag slow it: %.3f m/s at %.2f m, %.3f at %.2f m" % [v_a, x_a, v_b, x_b])
			assert_true(v_b > 14.0, "still fast at the run's end: %.2f m/s" % v_b)
			assert_eq(t.hazard, TrackRide.Hazard.NONE)
		else:
			assert_near(v_b, 2.0, 0.01, "working brakes: the block brake's 2 m/s at the run's end")


func test_the_fault_waits_for_the_first_train_to_reach_a_brake() -> void:
	var p: Park = Fx.park()
	var t: TrackRide = _start(p, true)
	if t == null:
		return
	var first: int = _run_first(t)
	assert_true(t.brake_fault_active(), "on, and waiting")
	assert_eq(t.fault_train, -1)
	# B started on the block brake, so it has not reached a brake: it rolls
	# into the station with the fault still waiting.
	var taken_at: float = -1.0
	var over_at: float = -1.0
	for tick: int in LAP_TICKS:
		_tick(t, true, false)
		if taken_at < 0.0 and t.fault_train >= 0:
			taken_at = t.trains[t.fault_train].front
			assert_eq(t.fault_train, 0, "A is the first to reach a brake")
			assert_eq(t.fault_seg, first, "its first piece")
			assert_true(t.brake_fault_active(), "letting A through")
		if taken_at >= 0.0 and over_at < 0.0 and not t.brake_fault_active():
			over_at = t.trains[0].front
			break
	assert_eq(t.trains[1].laps, 0)
	assert_near(taken_at, t.segment_start(first), 0.2, "taken as A's front reaches the run")
	# Over when A's last car leaves the run: its front 15 m past the run's
	# end, which is the loop's end, so 15 m into the station. Seen at the
	# end of that tick, which moves it at most 15 m/s x 0.05 s = 0.75 m on.
	assert_true(over_at >= t.train_length() and over_at < t.train_length() + 0.75, "over as A's last car leaves the run: %.3f" % over_at)
	assert_eq(t.fault_train, 0, "A still has to stop at the station")
	assert_eq(t.fault_seg, -1)


## B left behind A, so when A comes to the failed brakes the block past
## them, from the block brake to the station, is empty. A runs on into the
## station at about 14.7 m/s. The platform's own brakes, 4 m/s^2, would
## need 14.7^2 / 8 = 27 m, more than the 23 m to the mark, so for the
## train the fault let through the platform brakes as hard as it must,
## (14.7^2 - 2^2) / (2 x 23) = 4.6 m/s^2, and A stops at the mark. The line
## is held once A's last car has left the run, so B, which has just left
## the lift, stops at the block brake: its front at the hold point, 0.5 m
## before the run's end.
func test_free_block_ahead_a_normal_stop_at_the_station() -> void:
	var p: Park = Fx.park()
	var t: TrackRide = _start(p, true)
	if t == null:
		return
	var hold: float = t.length() - 0.5
	var arrived: float = 0.0
	var a_stopped: bool = false
	var b_stopped: bool = false
	for tick: int in 2 * LAP_TICKS:
		var before: TrackTrain.Phase = t.trains[0].phase
		_tick(t, true, true)
		if before == TrackTrain.Phase.RUN and t.trains[0].phase == TrackTrain.Phase.ARRIVE:
			arrived = t.trains[0].speed
		a_stopped = t.trains[0].phase == TrackTrain.Phase.STATION
		b_stopped = t.trains[1].speed == 0.0 and absf(t.trains[1].front - hold) < 0.01
		if t.hazard != TrackRide.Hazard.NONE or (a_stopped and b_stopped):
			break
	assert_eq(t.hazard, TrackRide.Hazard.NONE, "nothing crashed")
	assert_true(arrived > 14.0, "A came into the station fast: %.2f m/s" % arrived)
	assert_true(a_stopped, "A stopped at the station")
	assert_near(t.trains[0].front, t.stop_point(), 0.001, "at the mark")
	assert_eq(t.trains[0].laps, 1)
	assert_true(t.held, "the line is held")
	assert_true(b_stopped, "B waits at the block brake: %.3f m at %.2f m/s" % [t.trains[1].front, t.trains[1].speed])
	assert_false(t.brake_fault_active())
	assert_eq(t.fault_train, -1, "the fault is over")


## B stays in the station, its front at 23 m and its last car's back at
## 8 m. Working brakes hold A at the block brake, its front at the hold
## point, and both trains wait. With the fault A runs into the occupied
## block and meets B's last car 8 m into the station. It comes in at about
## 14.7 m/s and the platform brakes it at about 4.6 m/s^2, so it still makes
## about sqrt(14.7^2 - 2 x 4.6 x 8) = 11.9 m/s there.
func test_occupied_block_ahead_the_trains_collide() -> void:
	for fault: bool in [false, true]:
		var p: Park = Fx.park()
		var t: TrackRide = _start(p, fault)
		if t == null:
			return
		var into: bool = false
		var meet_speed: float = 0.0
		for tick: int in LAP_TICKS:
			var v: float = t.trains[0].speed
			_tick(t, false, fault)
			into = into or t.fault_into
			if t.hazard != TrackRide.Hazard.NONE:
				meet_speed = v
				break
		if not fault:
			assert_eq(t.hazard, TrackRide.Hazard.NONE, "working brakes: no crash")
			assert_near(t.trains[0].front, t.length() - 0.5, 0.01, "A held at the block brake")
			assert_eq(t.trains[0].speed, 0.0)
			assert_eq(t.trains[1].phase, TrackTrain.Phase.STATION, "B in the station")
			continue
		assert_true(into, "A went into the occupied block")
		assert_eq(t.hazard, TrackRide.Hazard.CRASHED, "the trains collide")
		assert_eq(t.crashed_trains(), PackedInt32Array([0, 1]), "both trains")
		assert_false(t.overran(), "a meeting, not a platform overrun")
		assert_near(t.trains[0].front, t.stop_point() - t.train_length(), 0.3, "where B's last car was")
		assert_near(meet_speed, 11.9, 0.6, "about 11.9 m/s when they met")
		assert_false(t.brake_fault_active(), "the crash ends the fault")
		assert_eq(t.fault_train, -1)


func test_a_track_without_brakes_has_nothing_to_fail() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 10, 0, Fx.hill(2), true, false)
	assert_not_null(r, "built")
	if r == null:
		return
	r.track.set_brake_fault(true)
	assert_false(r.track.brake_fault_active(), "no brakes: over at once, the store stops the line")


func test_switching_it_off_makes_every_brake_work_again() -> void:
	var p: Park = Fx.park()
	var t: TrackRide = _start(p, true)
	if t == null:
		return
	for tick: int in LAP_TICKS:
		_tick(t, true, false)
		if t.fault_seg >= 0:
			break
	assert_eq(t.fault_train, 0, "A on the failed run")
	t.set_brake_fault(false)
	assert_false(t.brake_fault_active())
	assert_eq(t.fault_train, -1)
	assert_eq(t.fault_seg, -1)


## A save on the failed run loads with the same state and runs on the same.
func test_a_save_in_the_middle_of_a_brake_fault_runs_on_the_same() -> void:
	var p: Park = Fx.park()
	var t: TrackRide = _start(p, true)
	if t == null:
		return
	for tick: int in LAP_TICKS:
		_tick(t, true, true)
		if t.fault_seg >= 0:
			break
	assert_true(t.fault_seg >= 0, "A on the failed run")
	var copy: TrackRide = TrackRide.new()
	copy.def = t.def
	var parsed: Variant = JSON.parse_string(JSON.stringify(t.to_dict(), "", true, true))
	assert_true(parsed is Dictionary and copy.from_dict(p, parsed), "the save loads")
	assert_true(copy.brake_fault_active())
	assert_eq(copy.fault_train, t.fault_train)
	assert_eq(copy.fault_seg, t.fault_seg)
	assert_eq(copy.fault_into, t.fault_into)
	for tick: int in LAP_TICKS:
		_tick(t, true, true)
		_tick(copy, true, true)
		assert_eq(copy.trains[0].front, t.trains[0].front, "A at tick %d" % tick)
		if t.trains[0].phase == TrackTrain.Phase.STATION:
			break
	assert_eq(JSON.stringify(copy.to_dict()), JSON.stringify(t.to_dict()), "the same save after running on")
	# A damaged or tampered state falls back safely: a train that is not
	# there, or a piece that does not start a run of brakes, leaves a fault
	# waiting for a train; no brakes at all, no fault.
	var data: Dictionary = parsed
	for bad: Dictionary in [{"on": true, "train": 7, "piece": _run_first(t), "into": true}, {"on": true, "train": 0, "piece": 3, "into": false}, {"on": "yes", "train": 0.5}]:
		data["brake_fault"] = bad
		var other: TrackRide = TrackRide.new()
		other.def = t.def
		assert_true(other.from_dict(p, data), "loads")
		assert_eq(other.fault_train, -1, "no train: %s" % bad)
		assert_eq(other.fault_seg, -1)
		assert_false(other.fault_into)
		assert_eq(other.brake_fault_active(), bad["on"] is bool, "waiting, or off: %s" % bad)


## The ride store with the real track (RideStore._break, DESIGN 9.10): the
## same two endings with an open ride. A is put on the way round at speed,
## just short of the brakes, B either waits at the lift's top (the block
## past the brakes is free) or stands in the station (occupied).
func test_the_ride_store_runs_a_brake_fault_on_the_real_track() -> void:
	for occupied: bool in [false, true]:
		var p: Park = Fx.park()
		var r: Ride = _ride(p)
		if r == null:
			return
		assert_true(p.execute(TrackArea.track_trains(r.id, 2, r.track.cars)).ok, "two trains")
		Fx.run_test(p, r.id)
		assert_false(r.needs_test, "the test passed: " + r.test_fail)
		p.rides.open_ride(p, r)
		var t: TrackRide = r.track
		var a: TrackTrain = t.trains[0]
		a.phase = TrackTrain.Phase.RUN
		a.front = t.segment_start(_run_first(t)) - 20.0
		a.speed = 15.0
		a.dispatched = true
		var b: TrackTrain = t.trains[1]
		if occupied:
			b.phase = TrackTrain.Phase.STATION
			b.front = t.stop_point()
		else:
			b.phase = TrackTrain.Phase.RUN
			b.front = t._hold_at[1]
		b.speed = 0.0
		p.rides._break(p, r, "B7")
		assert_eq(int(r.state), int(Ride.State.BROKEN))
		assert_true(t.brake_fault_active(), "the store switched the track's fault on")
		assert_false(t.held, "the line is not held: the brake just fails")
		for tick: int in 400:
			p.tick()
			if r.state != Ride.State.BROKEN or t.trains[0].phase == TrackTrain.Phase.STATION:
				break
		if occupied:
			# Nobody aboard: the store charges two new trains and closes the
			# ride for a new test (DESIGN 9.12).
			var crashes: Array = []
			for e: Dictionary in p.events.drain():
				if e["kind"] == "ride.crashed":
					crashes.append(e["data"])
			assert_eq(crashes.size(), 1, "the trains collided")
			if crashes.size() == 1:
				assert_eq(int(crashes[0]["trains"]), 2, "both trains")
				assert_false(crashes[0]["riders"])
			assert_eq(int(r.state), int(Ride.State.CLOSED))
			assert_true(r.needs_test)
			assert_false(t.brake_fault_active())
		else:
			assert_eq(int(r.state), int(Ride.State.BROKEN), "still broken, nothing crashed")
			assert_true(t.held, "a normal stop: the line is held")
			assert_eq(t.trains[0].phase, TrackTrain.Phase.STATION, "A stopped at the station")
			assert_eq(t.hazard, TrackRide.Hazard.NONE)
			p.rides.finish_repair(p, r)
			assert_false(t.held)
			assert_false(t.brake_fault_active())
