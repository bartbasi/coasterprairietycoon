# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The slice end to end with the real guest store: build a carousel and two
## stalls by the start path, run the park, and check that guests come, ride,
## buy, and that the ledger always equals cash.


func test_slice_park_runs_and_the_ledger_holds() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 5)
	p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 20, 26, 0))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(p.execute(RideArea.ride_gate(id, "entrance", 20, 29, 2)).ok)
	assert_true(p.execute(RideArea.ride_gate(id, "exit", 22, 29, 2)).ok)
	var opened: CommandResult = p.execute(RideArea.ride_open(id))
	assert_true(opened.ok, opened.error)
	assert_true(p.execute(RideArea.stall_place("burger_stall", 23, 31, 0)).ok)
	assert_true(p.execute(RideArea.stall_place("soft_drink_stall", 25, 31, 0)).ok)
	var r: Ride = p.rides.ride(id)
	var most: int = 0
	for day: int in 16:
		for i: int in SimClock.TICKS_PER_DAY:
			p.tick()
		most = maxi(most, p.guests.in_park)
		if not p.finance.ledger_matches():
			fail("ledger and cash apart on day %d" % (day + 1))
			return
	p.events.drain()
	assert_true(most > 0, "guests came in")
	assert_true(r.riders_total > 0, "guests rode the carousel")
	assert_true(p.finance.source_total("L11", id, 0) + p.finance.source_total("L11", id, 1) > 0, "tickets were paid")
	assert_true(p.finance.source_total("L25", id, 1) == -3000, "a full month of running cost")
	var sold: int = 0
	for stall_id: int in p.stalls.ids:
		sold += p.stalls.stall(stall_id).sold_total
	print("  slice run: most guests %d, carousel riders %d, stall sales %d, cash %d" % [most, r.riders_total, sold, p.finance.cash])
