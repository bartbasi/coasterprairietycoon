# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ride never holds its riders for good, and never keeps the id of a guest
## that is not aboard or in line (QA 2026-12-23 finding 3).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## A carousel east of the main path of the guest fixture, open.
func _carousel(park: Park) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, "placed: %s" % placed.error)
	if not placed.ok:
		return null
	var id: int = int(placed.data["id"])
	assert_true(park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2)).ok, "exit")
	assert_true(park.execute(RideArea.ride_open(id)).ok, "opened")
	return park.rides.ride(id)


## A guest seated on the ride as the ride store seats one.
func _seat(park: Park, ride: Ride, seat: int) -> Guest:
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.max_visit_s = 100000
	g.state = Guest.State.RIDING
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride.id
	g.state_tick = park.clock.tick
	ride.riders[seat] = g.id
	return g


func test_no_maximum_wait_still_sends_a_lone_rider_after_two_minutes() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	assert_true(p.execute(RideArea.ride_set(r.id, "load_rule", 4)).ok, "full load")
	assert_true(p.execute(RideArea.ride_set(r.id, "max_wait_s", 0)).ok, "no limit")
	p.execute(RideArea.ride_open(r.id))
	var opened: int = p.clock.tick
	p.rides.join_queue(p, r, (fake.make(1) as PackedInt32Array)[0])
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.RUNNING, 6000)
	assert_eq(r.phase, Ride.Phase.RUNNING, "the rider is not held for good")
	assert_eq(r.phase_start - opened, RideStore.NO_LIMIT_WAIT_S * 20, "the fixed longest wait")


func test_no_maximum_wait_with_nobody_aboard_does_not_run() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	p.execute(RideArea.ride_set(r.id, "max_wait_s", 0))
	assert_false(p.rides.may_leave_since(r, 0, 18, 100000, 0), "an empty vehicle waits")
	assert_true(p.rides.may_leave_since(r, 1, 18, RideStore.NO_LIMIT_WAIT_S * 20, 0))
	assert_false(p.rides.may_leave_since(r, 1, 18, RideStore.NO_LIMIT_WAIT_S * 20 - 1, 0))


func test_watchdog_takes_the_rider_off_its_seat() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var g: Guest = _seat(park, ride, 0)
	park.clock.tick = GuestStore.RIDING_LIMIT + 20
	park.guests._second(park, g, park.clock.tick)
	assert_ne(g.state, Guest.State.RIDING, "taken off")
	assert_false(ride.riders.has(g.id), "the seat is free")
	assert_eq(ride.rider_count(), 0)


func test_watchdog_rider_that_wants_to_go_home_leaves() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var g: Guest = _seat(park, ride, 0)
	g.leave_reason = "visit"
	park.clock.tick = GuestStore.RIDING_LIMIT + 20
	park.guests._second(park, g, park.clock.tick)
	assert_eq(g.state, Guest.State.LEAVING, "heads for the gate")
	assert_false(ride.riders.has(g.id))


func test_a_load_drops_ids_of_guests_not_aboard_or_in_line() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var rider: Guest = _seat(park, ride, 0)
	var walker: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	var queuer: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	queuer.state = Guest.State.QUEUING
	queuer.goal = Guest.Goal.RIDE
	queuer.goal_id = ride.id
	queuer.queue_start_tick = park.clock.tick
	ride.queue = PackedInt32Array([9999, queuer.id, walker.id])
	ride.riders[1] = 9998
	ride.riders[2] = walker.id
	var copy: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park))), park.defs)
	assert_not_null(copy, "loads")
	if copy == null:
		return
	# The check runs at the first tick after the load. The queuing guest may
	# board in that tick.
	copy.tick()
	var loaded: Ride = copy.rides.ride(ride.id)
	assert_eq(loaded.riders[0], rider.id, "a real rider stays aboard")
	for stale: int in [9999, 9998, walker.id]:
		assert_false(loaded.riders.has(stale), "%d is not aboard" % stale)
		assert_false(loaded.queue.has(stale), "%d is not in line" % stale)
	assert_true(loaded.queue.has(queuer.id) or loaded.riders.has(queuer.id), "the queuing guest stays")
	# The park that was never saved keeps them: the old fault itself.
	assert_true(ride.riders.has(9998))
