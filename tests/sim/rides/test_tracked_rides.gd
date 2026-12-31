# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ride lifecycle around a TrackRide (DESIGN 9.2, 9.14), driven by a fake
## track with a fixed lap so these tests do not depend on the physics.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


## A tracked ride with its station on row 10 from x 10 to x 15 facing east,
## its entrance and exit north of the platform, and paths beside them.
func _coaster(p: Park) -> Ride:
	var track: TrackRide = Fakes.FakeTrack.new()
	track.def = p.defs.ride("looping_coaster")
	track.station_tile = Vector2i(10, 10)
	track.station_dir = 1
	track.station_length = 6
	track.station_z = 10
	track.cars = 6
	var r: Ride = p.rides.add_tracked(p, track.def, track)
	Fakes.lay(p, [Vector2i(11, 8), Vector2i(12, 8), Vector2i(13, 8), Vector2i(14, 8)], PathNode.KIND_PATH)
	p.execute(RideArea.ride_gate(r.id, "entrance", 11, 9, 0))
	p.execute(RideArea.ride_gate(r.id, "exit", 14, 9, 0))
	return r


func test_new_tracked_ride_builds_then_closes() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _coaster(p)
	assert_eq(r.state, Ride.State.BUILDING)
	assert_true(r.needs_test)
	assert_true(RideStore.COASTER_NAMES.has(r.name), "a made up name: %s" % r.name)
	p.tick()
	assert_eq(r.state, Ride.State.CLOSED)
	assert_eq(p.check(RideArea.ride_open(r.id)).error, "needs_test")
	assert_eq(r.body_tiles().size(), 6)
	assert_eq(r.seats_per_dispatch(), 24)


## New coasters get made up names (VOICE 4), never the same twice; with
## every name taken, the old numbered name.
func test_coasters_get_different_made_up_names_then_numbers() -> void:
	var p: Park = Fakes.park()
	var a: Ride = _coaster(p)
	var b: Ride = _coaster(p)
	assert_true(RideStore.COASTER_NAMES.has(a.name), a.name)
	assert_true(RideStore.COASTER_NAMES.has(b.name), b.name)
	assert_ne(a.name, b.name)
	# Every made up name taken by some ride: the next is numbered.
	var q: Park = Fakes.park()
	for i: int in RideStore.COASTER_NAMES.size():
		var taken: Ride = Ride.new()
		taken.id = 1000 + i
		taken.name = RideStore.COASTER_NAMES[i]
		q.rides.by_id[taken.id] = taken
		q.rides.ids.append(taken.id)
	assert_eq(_coaster(q).name, "Looping Coaster 1")


func test_test_run_copies_ratings_sets_price_and_opens_after() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _coaster(p)
	p.tick()
	assert_true(p.execute(RideArea.ride_test(r.id, true)).ok)
	assert_eq(r.state, Ride.State.TESTING)
	assert_eq(p.check(RideArea.ride_test(r.id, true)).error, "not_closed")
	p.events.drain()
	Fakes.run_until(p, func() -> bool: return r.state != Ride.State.TESTING, 100)
	assert_eq(r.state, Ride.State.OPEN, "open after test")
	assert_eq([r.excitement, r.intensity, r.nausea], [550, 620, 380])
	assert_eq(r.why, PackedStringArray(["High top speed (25.0 m/s)"]))
	assert_false(r.needs_test)
	# E 5.50 new: E_app 6.05, F_ride 80 + 847 = $9.27, suggested $8.30.
	assert_eq(r.price, 830)
	var kinds: PackedStringArray = PackedStringArray()
	for e: Dictionary in p.events.drain():
		kinds.append(str(e["kind"]))
	assert_true(kinds.has("ride.test_passed"))
	assert_true(kinds.has("ride.opened"))
	# Lap 70 s plus 30 s: 480 x 24 / 100 = 115 a month, 86 slots once settled (three quarters, 7.4).
	assert_eq(p.rides.capacity_per_month(p, r), 115)
	p.clock.tick += 3 * SimClock.TICKS_PER_MONTH
	assert_eq(p.rides.guest_slots(p, r), 86)


func test_failed_test_names_the_piece_and_stays_closed() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _coaster(p)
	(r.track as Fakes.FakeTrack).fail_test = true
	p.tick()
	p.execute(RideArea.ride_test(r.id, true))
	Fakes.run_until(p, func() -> bool: return r.state != Ride.State.TESTING, 100)
	assert_eq(r.state, Ride.State.CLOSED)
	assert_true(r.needs_test)
	assert_eq(r.test_fail, "A train stalled on piece 5.")


func test_a_track_change_marks_needs_test() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _coaster(p)
	p.tick()
	p.execute(RideArea.ride_test(r.id, false))
	Fakes.run_until(p, func() -> bool: return r.state != Ride.State.TESTING, 100)
	assert_false(r.needs_test)
	r.track.version += 1
	p.tick()
	assert_true(r.needs_test)
	assert_eq(p.check(RideArea.ride_open(r.id)).error, "needs_test")


func test_trains_load_dispatch_return_and_unload() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _coaster(p)
	var fake: Variant = p.guests
	p.tick()
	p.execute(RideArea.ride_test(r.id, true))
	Fakes.run_until(p, func() -> bool: return r.state != Ride.State.TESTING, 100)
	for id: int in fake.make(6):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.train_phase.size() > 0 and r.train_phase[0] == Ride.Phase.RUNNING, 2000)
	assert_eq(r.rider_count(), 6)
	Fakes.run_until(p, func() -> bool: return r.train_phase[0] == Ride.Phase.LOADING, 3000)
	assert_eq((fake.alighted as PackedInt32Array).size(), 6)
	assert_eq(r.cycles_total, 1)
	assert_eq(r.condition, 97)
	assert_eq(p.finance.source_total("L11", r.id, 0), 6 * 830)
	# Running cost: 70 + 10 x 6 cars a month.
	assert_eq(p.rides.monthly_cost(r), 13000)
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_add_and_remove_for_the_track_area() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _coaster(p)
	var id: int = r.id
	p.rides.remove(p, id)
	assert_eq(p.rides.ride(id), null)
	assert_false(p.rides.ids.has(id))
