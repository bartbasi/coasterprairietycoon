# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Clover Meadow with the real guest and staff stores: a coaster breaks down,
## the one mechanic repairs it, it opens again by itself and guests ride it.
## The track is the ride tests' fixed lap fake, so no physics is involved.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _run_until(p: Park, done: Callable, max_ticks: int) -> bool:
	for i: int in max_ticks:
		if done.call():
			return true
		p.tick()
	return done.call()


func test_one_mechanic_repairs_a_broken_coaster_and_guests_ride_again() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 11)
	p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
	# Station on row 28 from x 25 to x 30 facing east, entrance and exit on
	# row 29 facing the start path on row 30.
	var track: TrackRide = Fakes.FakeTrack.new()
	track.def = lib.ride("looping_coaster")
	track.station_tile = Vector2i(25, 28)
	track.station_dir = 1
	track.station_length = 6
	track.station_z = p.world.corner(25, 28)
	track.cars = 6
	(track as Fakes.FakeTrack).lap_ticks = 600
	var r: Ride = p.rides.add_tracked(p, track.def, track)
	var entrance: CommandResult = p.execute(RideArea.ride_gate(r.id, "entrance", 26, 29, 2))
	assert_true(entrance.ok, entrance.error)
	var exit: CommandResult = p.execute(RideArea.ride_gate(r.id, "exit", 29, 29, 2))
	assert_true(exit.ok, exit.error)
	p.tick()
	var test_run: CommandResult = p.execute(RideArea.ride_test(r.id, true))
	assert_true(test_run.ok, test_run.error)
	assert_true(_run_until(p, func() -> bool: return r.state == Ride.State.OPEN, 2000), "open after its test")
	var hired: CommandResult = p.execute(StaffArea.staff_hire("mechanic"))
	assert_true(hired.ok, hired.error)
	var mechanic: StaffMember = p.staff.member(int(hired.data["id"]))
	assert_true(_run_until(p, func() -> bool: return r.riders_total > 0, 4 * SimClock.TICKS_PER_DAY), "guests ride before the breakdown")
	# Break it now, on purpose (a held train, so the fake track is held too).
	if r.state != Ride.State.OPEN:
		assert_true(_run_until(p, func() -> bool: return r.state == Ride.State.OPEN, SimClock.TICKS_PER_DAY), "open again after a chance breakdown")
	p.rides._break(p, r, "B3")
	var riders_at_break: int = r.riders_total
	var jobs_before: int = mechanic.jobs_done
	assert_true(_run_until(p, func() -> bool: return r.state == Ride.State.OPEN, 3 * SimClock.TICKS_PER_DAY), "repaired and open by itself")
	assert_eq(r.mechanic, 0)
	assert_eq(r.breakdown, "")
	assert_true(mechanic.jobs_done > jobs_before, "the mechanic did the repair")
	assert_true(_run_until(p, func() -> bool: return r.riders_total > riders_at_break, 2 * SimClock.TICKS_PER_DAY), "guests ride after the repair")
	assert_true(p.finance.ledger_matches())
