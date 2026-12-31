# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The segment hints of the track step. Each train remembers the segments
## under its front and rear, and the next substep looks there first
## (TrackRide._search_near). A hint must never change a result: from any
## hint, right, old or out of range, the lookup finds the same segment as
## the plain search, and a ride whose hints are scrambled before every tick
## runs exactly like one whose hints are left alone.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TICKS: int = 20 * 240


## A hill (with the chain when lift is true), a loop, a turnaround, two
## block brakes on the way home and the closing route: room for two trains.
func _ride(lift: bool = true) -> TrackRide:
	var p: Park = Fx.park()
	var ids: Array = Fx.hill(6, lift)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 6))
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, false)
	assert_not_null(r, "ride built")
	if r == null:
		return null
	# The block brakes let a train go on at 10 m/s, so it reaches the station
	# on the flat way home.
	for k: int in 2:
		assert_true(p.execute(TrackArea.track_build(r.id, true, "straight", "block", 100)).ok, "block brake")
	Fx.layout_more(p, r, Fx.times("straight", 6))
	if not lift:
		# Close says at once that no train reaches this end (TrackCloser.walled,
		# "stall"), so the plain route closes it.
		var plain: Array = Array(TrackBuilder.find_route(p, r, r.id, false))
		assert_false(plain.is_empty(), "plain closing route")
		Fx.layout_more(p, r, plain)
		assert_true(r.track.is_circuit_complete(), "closed")
		return r.track
	var route: Dictionary = TrackBuilder.close_circuit(p, r.id)
	assert_false(route.is_empty(), "closing route")
	if route.is_empty():
		return null
	assert_true(p.execute(route).ok, "closed")
	return r.track


func test_every_hint_finds_the_same_segment() -> void:
	var t: TrackRide = _ride()
	if t == null:
		return
	assert_true(t.is_circuit_complete(), "closed")
	var n: int = t.segments.size()
	# Each segment's start, a hair either side of it, and its middle; the
	# track's last point; and a point past the end and before the start.
	var points: PackedFloat64Array = PackedFloat64Array()
	for i: int in n:
		var s: float = t.segment_start(i)
		var e: float = t.segment_start(i + 1)
		points.append_array([s, s + 1.0e-9, maxf(0.0, s - 1.0e-9), 0.5 * (s + e)])
	points.append_array([t.length() - 1.0e-9, t.length() + 1.0, -1.0])
	var bad: int = 0
	var checked: int = 0
	for w: float in points:
		var want: int = t._search(w)
		for hint: int in range(-3, n + 4):
			checked += 1
			if t._search_near(w, hint) != want:
				bad += 1
	assert_eq(bad, 0, "lookups from a hint that found another segment, of %d" % checked)
	# The search itself is the one segment_at() has always made.
	for i: int in n:
		assert_eq(t.segment_at(t.segment_start(i) + 0.001), i, "segment %d" % i)


## Two trains, block brakes, laps on laps: positions, speeds and phases
## match the untouched ride on every tick.
func test_scrambled_hints_never_change_the_run() -> void:
	var a: TrackRide = _ride()
	var b: TrackRide = _ride()
	if a == null or b == null:
		return
	for t: TrackRide in [a, b]:
		t.train_count = t.max_trains()
		t.reset_trains()
	assert_true(a.trains.size() >= 2, "two trains: %d" % a.trains.size())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var n: int = b.segments.size()
	var differ: int = -1
	var laps: int = 0
	for tick: int in TICKS:
		for t: TrackRide in [a, b]:
			for k: int in t.trains.size():
				if t.can_dispatch(k):
					t.dispatch(k)
		for tr: TrackTrain in b.trains:
			tr.front_seg = rng.randi_range(-3, n + 3)
			tr.rear_seg = rng.randi_range(-3, n + 3)
		a.step()
		b.step()
		for k: int in a.trains.size():
			var ta: TrackTrain = a.trains[k]
			var tb: TrackTrain = b.trains[k]
			if ta.front != tb.front or ta.speed != tb.speed or ta.phase != tb.phase:
				differ = tick
		if differ >= 0:
			break
		laps = a.trains[0].laps
	assert_eq(differ, -1, "first tick the runs differ")
	assert_eq(a.hazard, TrackRide.Hazard.NONE, "no fault")
	assert_true(laps >= 2, "laps run: %d" % laps)


## With no chain on the hill the train rolls back into the station: the
## fault, its tick and the piece it names match.
func test_scrambled_hints_roll_back_the_same() -> void:
	var a: TrackRide = _ride(false)
	var b: TrackRide = _ride(false)
	if a == null or b == null:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var n: int = b.segments.size()
	var fault_at: PackedInt32Array = PackedInt32Array([-1, -1])
	var differ: int = -1
	for t: TrackRide in [a, b]:
		t.dispatch(0)
	for tick: int in TICKS:
		for tr: TrackTrain in b.trains:
			tr.front_seg = rng.randi_range(-3, n + 3)
			tr.rear_seg = rng.randi_range(-3, n + 3)
		a.step()
		b.step()
		if a.trains[0].front != b.trains[0].front or a.trains[0].speed != b.trains[0].speed:
			differ = tick
			break
		if a.hazard != TrackRide.Hazard.NONE and fault_at[0] < 0:
			fault_at[0] = tick
		if b.hazard != TrackRide.Hazard.NONE and fault_at[1] < 0:
			fault_at[1] = tick
		if fault_at[0] >= 0 and fault_at[1] >= 0:
			break
	assert_eq(differ, -1, "first tick the runs differ")
	assert_true(fault_at[0] >= 0, "the train faults")
	assert_eq(fault_at[1], fault_at[0], "same tick")
	assert_eq(a.hazard, TrackRide.Hazard.ROLLED_BACK, "rolled back")
	assert_eq(b.hazard, a.hazard, "same fault")
	assert_eq(b.hazard_segment, a.hazard_segment, "same piece named")
	print("    fault %d on piece %d after %d ticks" % [a.hazard, a.hazard_segment, fault_at[0]])
