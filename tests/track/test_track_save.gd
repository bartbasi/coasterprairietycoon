# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Saving a coaster: a track saved with its trains in the middle of a lap
## loads to the same save text and runs on exactly like the one never saved.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func _ride(p: Park) -> Ride:
	var ids: Array = Fx.hill(6)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 14))
	ids.append_array(Fx.times("straight:brake", 6))
	return Fx.layout(p, 10, 30, 0, ids)


## The save as the save store writes it: JSON with full precision.
func _text(d: Dictionary) -> String:
	return JSON.stringify(d, "", true, true)


func _reload(p: Park, t: TrackRide) -> TrackRide:
	var copy: TrackRide = TrackRide.new()
	copy.def = t.def
	var parsed: Variant = JSON.parse_string(_text(t.to_dict()))
	assert_true(parsed is Dictionary, "the save parses")
	if not (parsed is Dictionary):
		return null
	assert_true(copy.from_dict(p, parsed), "the save loads")
	return copy


func _first_difference(a: String, b: String) -> String:
	for i: int in mini(a.length(), b.length()):
		if a[i] != b[i]:
			return "at %d: ...%s... and ...%s..." % [i, a.substr(maxi(0, i - 80), 160), b.substr(maxi(0, i - 80), 160)]
	return "lengths %d and %d" % [a.length(), b.length()]


func test_a_test_lap_saved_halfway_runs_on_the_same() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p)
	assert_not_null(r, "ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.start_test()
	for tick: int in 300:
		t.step()
	assert_eq(t.test_state, TrackRide.TestState.RUNNING)
	var copy: TrackRide = _reload(p, t)
	if copy == null:
		return
	var a: String = _text(t.to_dict())
	var b: String = _text(copy.to_dict())
	assert_true(a == b, "same save text after a load: " + _first_difference(a, b))
	for tick: int in 2000:
		t.step()
		copy.step()
	a = _text(t.to_dict())
	b = _text(copy.to_dict())
	assert_true(a == b, "same save text after running on: " + _first_difference(a, b))
	assert_eq(copy.test_state, t.test_state)
	assert_eq(t.test_state, TrackRide.TestState.PASSED)
	assert_eq(copy.excitement, t.excitement)
	assert_eq(copy.why, t.why)


func test_two_trains_saved_mid_lap_run_on_the_same() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p)
	assert_not_null(r, "ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	# Block brakes come with research in Phase 3, so they are set by hand here:
	# the last three of the six brakes home become a block section, which
	# with the lift and the station makes room for two trains.
	var brakes: Array[int] = []
	for i: int in t.segments.size():
		if t.segments[i].flags & TrackSegment.FLAG_BRAKE != 0:
			brakes.append(i)
	# Six built brakes; the closing route may add more after them.
	assert_true(brakes.size() >= 6)
	for i: int in brakes.slice(3, 6):
		t.segments[i].flags = TrackSegment.FLAG_BLOCK
		t.segments[i].brake_speed = 20
	t.refresh()
	assert_eq(t.max_trains(), 2)
	t.train_count = 2
	t.reset_trains()
	for tick: int in 900:
		for k: int in t.trains.size():
			if t.can_dispatch(k):
				t.dispatch(k)
		t.step()
	var copy: TrackRide = _reload(p, t)
	if copy == null:
		return
	var a: String = _text(t.to_dict())
	var b: String = _text(copy.to_dict())
	assert_true(a == b, "same save text after a load: " + _first_difference(a, b))
	for tick: int in 1500:
		for k: int in t.trains.size():
			if t.can_dispatch(k):
				t.dispatch(k)
			if copy.can_dispatch(k):
				copy.dispatch(k)
		t.step()
		copy.step()
		if tick % 100 == 0:
			for k: int in t.trains.size():
				assert_eq(copy.trains[k].front, t.trains[k].front, "train %d at tick %d" % [k, tick])
	assert_true(_text(t.to_dict()) == _text(copy.to_dict()), "same save text after running on")


## The whole park: save, load, the same hash; then both run on the same.
func test_a_park_with_a_coaster_saves_and_runs_on_the_same() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p)
	assert_not_null(r, "ride built")
	if r == null:
		return
	var res: CommandResult = p.execute(RideArea.ride_test(r.id, false))
	assert_true(res.ok, "test started: %s" % res.error)
	for tick: int in 300:
		p.tick()
	var a_text: String = _text(SaveStore.park_to_dict(p))
	var parsed: Variant = JSON.parse_string(a_text)
	var q: Park = SaveStore.park_from_dict(parsed, Fx.library())
	assert_not_null(q, "loaded: " + SaveStore.last_error)
	if q == null:
		return
	var b_text: String = _text(SaveStore.park_to_dict(q))
	assert_true(a_text == b_text, "same park save text: " + _first_difference(a_text, b_text))
	for tick: int in 1200:
		p.tick()
		q.tick()
	a_text = _text(SaveStore.park_to_dict(p))
	b_text = _text(SaveStore.park_to_dict(q))
	assert_true(a_text == b_text, "same park after running on: " + _first_difference(a_text, b_text))
	assert_eq(q.rides.ride(r.id).track.test_state, TrackRide.TestState.PASSED)


## Hostile numbers and shapes are refused, never crash.
func test_damaged_track_saves_are_refused() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p)
	assert_not_null(r, "ride built")
	if r == null:
		return
	var good: Dictionary = r.track.to_dict()
	var keys: Array = good.keys()
	keys.sort()
	var junk: Array = [null, "text", [], {}, -1, 1e300, true, [[]], {"piece": "nope"}]
	for key: String in keys:
		for value: Variant in junk:
			var copy: Dictionary = good.duplicate(true)
			copy[key] = value
			var t: TrackRide = TrackRide.new()
			t.def = r.track.def
			var parsed: Variant = JSON.parse_string(JSON.stringify(copy))
			if t.from_dict(p, parsed):
				# A track that loaded must run and save.
				for tick: int in 20:
					t.step()
				assert_false(t.to_dict().is_empty())
	# A front piece that does not exist drops the whole track.
	var bad: Dictionary = good.duplicate(true)
	(bad["front"] as Array)[2] = {"piece": "no_such_piece", "flags": 0, "brake": 0, "cost": 0}
	var t2: TrackRide = TrackRide.new()
	t2.def = r.track.def
	assert_false(t2.from_dict(p, JSON.parse_string(JSON.stringify(bad))))


## A chairlift may have 80 chairs. One saved while it was still being built
## was lost on load, because the loader refused more than 64.
func test_an_unfinished_chairlift_is_not_lost() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 10, 30, 0, 1, 6, "chairlift")
	var t: TrackRide = p.rides.ride(id).track
	assert_eq(t.train_count, 80, "the type's own number")
	var copy: TrackRide = _reload(p, t)
	if copy == null:
		return
	assert_eq(copy.train_count, 80, "kept while the line is open")
	assert_eq(_text(copy.to_dict()), _text(t.to_dict()), "the same save text")


## A long finished line, with more than 64 chairs on it, too.
func test_a_long_chairlift_is_not_lost() -> void:
	var p: Park = Fx.park(128)
	var r: Ride = Fx.layout(p, 6, 40, 0, Fx.times("straight", 100), true, true, "chairlift")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	assert_true(r.track.train_count > 64, "%d chairs" % r.track.train_count)
	var copy: TrackRide = _reload(p, r.track)
	if copy == null:
		return
	assert_eq(copy.train_count, r.track.train_count)
	assert_eq(_text(copy.to_dict()), _text(r.track.to_dict()), "the same save text")
