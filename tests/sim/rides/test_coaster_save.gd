# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A real coaster through save and load: the loaded park hashes the same and
## keeps running the same, tested or mid test. A tampered test state settles.

const Track: GDScript = preload("res://tests/track/track_fixtures.gd")


func _coaster(p: Park) -> Ride:
	var r: Ride = Track.layout(p, 10, 10, 0, Track.hill(2))
	assert_not_null(r, "the layout builds")
	return r


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(text), Track.library())
	assert_not_null(loaded, SaveStore.last_error)
	return loaded


func test_a_tested_coaster_loads_the_same() -> void:
	var p: Park = Track.park()
	var r: Ride = _coaster(p)
	if r == null:
		return
	Track.run_test(p, r.id)
	assert_false(r.needs_test, "the test passed: " + r.test_fail)
	var q: Park = _reload(p)
	var back: Ride = q.rides.ride(r.id)
	assert_not_null(back, "the coaster is kept")
	if back == null:
		return
	assert_eq(Array(q.rides.dropped), [])
	assert_true(back.is_tracked())
	assert_eq(back.track.segments.size(), r.track.segments.size())
	assert_eq(int(back.state), int(Ride.State.CLOSED))
	assert_eq(back.excitement, r.excitement)
	assert_eq(Array(back.why), Array(r.why))
	assert_false(back.needs_test)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	for i: int in 200:
		p.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "still the same after running")


func test_a_coaster_saved_mid_test_finishes_the_same() -> void:
	var p: Park = Track.park()
	var r: Ride = _coaster(p)
	if r == null:
		return
	p.rides.start_test(p, r, false)
	for i: int in 300:
		p.tick()
	assert_eq(int(r.state), int(Ride.State.TESTING), "still testing at the save")
	var q: Park = _reload(p)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	var back: Ride = q.rides.ride(r.id)
	var n: int = 0
	while n < 20 * 900 and (r.state == Ride.State.TESTING or back.state == Ride.State.TESTING):
		p.tick()
		q.tick()
		n += 1
	assert_eq(back.excitement, r.excitement, "both tests gave the same result")
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))


func test_a_testing_coaster_with_no_test_running_settles() -> void:
	var p: Park = Track.park()
	var r: Ride = _coaster(p)
	if r == null:
		return
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var ride_data: Dictionary = data["rides"]["rides"][0]
	ride_data["state"] = Ride.State.TESTING
	ride_data["train_phase"] = [Ride.Phase.RUNNING]
	ride_data["train_since"] = [0]
	ride_data["train_laps"] = [0]
	var q: Park = SaveStore.park_from_dict(data, Track.library())
	assert_not_null(q)
	var back: Ride = q.rides.ride(r.id)
	assert_eq(int(back.state), int(Ride.State.CLOSED))
	assert_true(back.needs_test)
	assert_eq(back.train_phase.size(), 0)
	assert_true(q.execute(RideArea.ride_demolish(r.id)).ok, "it can be demolished")
