# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Crashes (DESIGN 9.12): a crash with riders from start to cleared with real
## guests, an empty crash in operation, a crash in a test, the brake fault B7
## as the cause, crash fear and T14, T16 nearby, the Clear command, and save
## and load in the middle of a crash.
##
## A crash in operation needs a fault the physics never makes on its own with
## a passed test, so the tests put a train at the platform end at 10 m/s, in
## its arrive phase: the track's own overrun rule then crashes it (9.12, a
## train reaching the end of a platform faster than 2 m/s).

const Track: GDScript = preload("res://tests/track/track_fixtures.gd")
const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")


## A track with the brake fault hook DESIGN 9.10 asks the coaster-engineer
## for. It only records the switch: the tests make the collision.
class BrakeTrack extends TrackRide:
	var armed: bool = false

	func set_brake_fault(on: bool) -> void:
		armed = on

	func brake_fault_active() -> bool:
		return armed


func _overrun(r: Ride, k: int) -> void:
	var t: TrackRide = r.track
	var tr: TrackTrain = t.trains[k]
	tr.phase = TrackTrain.Phase.ARRIVE
	tr.front = t.segments[0].length - 0.01
	tr.speed = 10.0


## A tested hill coaster in a bare park, open, with nobody aboard.
func _open_coaster(p: Park) -> Ride:
	var r: Ride = Track.layout(p, 10, 10, 0, Track.hill(2))
	assert_not_null(r, "the layout builds")
	if r == null:
		return null
	Track.run_test(p, r.id)
	assert_false(r.needs_test, "the test passed: " + r.test_fail)
	p.rides.open_ride(p, r)
	return r


func _events(p: Park, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in p.events.drain():
		if e["kind"] == kind:
			out.append(e["data"])
	return out


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(q, SaveStore.last_error)
	return q


# An empty crash and a crash in a test ------------------------------------------------

func test_an_empty_crash_in_operation_replaces_the_train_and_needs_a_test() -> void:
	var p: Park = Track.park()
	var r: Ride = _open_coaster(p)
	if r == null:
		return
	var cost: int = TrackArea.vehicle_cost(r.def, r.track.cars, 1)
	assert_true(cost > 0, "the type has a car price")
	var cash: int = p.finance.cash
	p.events.drain()
	_overrun(r, 0)
	p.tick()
	var crashed: Array[Dictionary] = _events(p, "ride.crashed")
	assert_eq(crashed.size(), 1)
	assert_false(bool(crashed[0]["riders"]))
	assert_eq(int(crashed[0]["cost"]), cost)
	assert_eq(int(r.state), int(Ride.State.CLOSED), "no riders: Closed, like a test crash")
	assert_true(r.needs_test)
	assert_eq(p.finance.cash, cash - cost, "the train is replaced now")
	assert_eq(p.finance.source_total("L33", r.id, 0), -cost, "ledger: repairs")
	assert_eq(r.last_crash_tick, -1, "no rider penalty")
	assert_eq(p.rating.last_crash_tick, -1)
	assert_eq(p.rides.crash_tick, -1)
	assert_eq(int(r.track.hazard), int(TrackRide.Hazard.NONE), "new trains stand in the station")
	assert_eq(p.rides.open_problem(p, r), "needs_test")
	# Cleared: it tests and opens again.
	Track.run_test(p, r.id)
	assert_false(r.needs_test, r.test_fail)
	assert_true(p.finance.ledger_matches())


func test_a_crash_in_a_test_charges_the_train_and_fails_the_test() -> void:
	var p: Park = Track.park()
	var r: Ride = Track.layout(p, 10, 10, 0, Track.hill(2))
	if r == null:
		return
	var cost: int = TrackArea.vehicle_cost(r.def, r.track.cars, 1)
	p.rides.start_test(p, r, true)
	_overrun(r, 0)
	p.events.drain()
	var cash: int = p.finance.cash
	p.tick()
	assert_eq(int(r.state), int(Ride.State.CLOSED))
	assert_true(r.needs_test)
	assert_eq(r.test_fail, "The train came in too fast. Add brakes before the station.")
	assert_eq(p.finance.cash, cash - cost)
	var crashed: Array[Dictionary] = _events(p, "ride.crashed")
	assert_eq(crashed.size(), 1)
	assert_true(bool(crashed[0]["test"]))
	assert_eq(p.rating.last_crash_tick, -1, "no other penalty")


# The brake fault ------------------------------------------------------------------------

func _brake_track(p: Park, r: Ride) -> BrakeTrack:
	var bt: BrakeTrack = BrakeTrack.new()
	bt.def = r.def
	assert_true(bt.from_dict(p, r.track.to_dict()), "the track copies")
	r.track = bt
	return bt


func test_b7_lets_the_train_through_then_stops_at_the_station() -> void:
	var p: Park = Track.park()
	var r: Ride = _open_coaster(p)
	if r == null:
		return
	var bt: BrakeTrack = _brake_track(p, r)
	p.rides._break(p, r, "B7")
	assert_eq(int(r.state), int(Ride.State.BROKEN))
	assert_true(bt.armed, "the brake fault goes to the track")
	assert_false(bt.held, "the line is not held: the brake just fails")
	p.tick()
	assert_false(bt.held, "still waiting for a train to reach a brake")
	bt.armed = false
	p.tick()
	assert_true(bt.held, "passed with nothing ahead: a normal stop at the station (9.10)")
	p.rides.finish_repair(p, r)
	assert_false(bt.held)
	assert_eq(int(r.state), int(Ride.State.OPEN))


func test_b7_into_an_occupied_block_crashes_with_its_riders() -> void:
	var p: Park = Track.park()
	var r: Ride = _open_coaster(p)
	if r == null:
		return
	var fakes: Fakes.FakeGuests = Fakes.FakeGuests.new()
	p.guests = fakes
	var seats: int = r.seats_per_dispatch()
	var ids: PackedInt32Array = fakes.make(2)
	for i: int in ids.size():
		fakes.guest(ids[i]).state = Guest.State.RIDING
		r.riders[i] = ids[i]
	var bt: BrakeTrack = _brake_track(p, r)
	p.rides._break(p, r, "B7")
	assert_true(bt.armed)
	# The failed brake let the train run into the block ahead: the track
	# reports the crash.
	_overrun(r, 0)
	p.events.drain()
	p.tick()
	assert_eq(int(r.state), int(Ride.State.CRASHED))
	assert_eq(r.breakdown, "", "the breakdown became the crash")
	assert_eq(r.crash_trains, 1)
	assert_eq(r.rider_count(), 0)
	for id: int in ids:
		assert_eq(fakes.guest(id).leave_reason, "crash")
	assert_true(Array(fakes.thoughts).has("T15"))
	assert_true(seats >= 2, "the fixture seats two riders in the first train")


# A crash with riders, start to cleared ---------------------------------------------------

func _bot_coaster() -> Array:
	var park: Park = ParkSetup.new_park(1)
	if not ParkSetup.problems(park).is_empty() or not ParkSetup.track_alive(park):
		print("SKIP crashes: the slice or the track commands are not alive")
		return []
	var bot: RefCounted = Autopilot.new()
	bot._setup(park)
	bot._build_reference_coaster(park)
	if bot.coaster_state != "built":
		fail("the bot could not build the coaster: %s" % bot.coaster_state)
		return []
	return [park, bot]


func _train_with_riders(r: Ride) -> int:
	var seats: int = r.seats_per_dispatch()
	for k: int in r.track.trains.size():
		for seat: int in range(k * seats, mini((k + 1) * seats, r.riders.size())):
			if r.riders[seat] != 0:
				return k
	return -1


func test_a_crash_with_riders_from_start_to_cleared() -> void:
	var made: Array = _bot_coaster()
	if made.is_empty():
		return
	var p: Park = made[0]
	var bot: RefCounted = made[1]
	var r: Ride = p.rides.ride(bot.coaster_id)
	ParkSetup.run_ticks(p, 1)
	assert_true(p.execute(RideArea.ride_test(r.id, true)).ok)
	var n: int = 0
	while r.state == Ride.State.TESTING and n < 6000:
		ParkSetup.run_ticks(p, 20)
		n += 20
	assert_eq(int(r.state), int(Ride.State.OPEN), "the coaster opened: " + r.test_fail)
	var k: int = -1
	n = 0
	while k < 0 and n < 12 * SimClock.TICKS_PER_DAY:
		ParkSetup.run_ticks(p, 20)
		n += 20
		k = _train_with_riders(r)
	assert_true(k >= 0, "guests boarded the coaster")
	if k < 0:
		return
	var seats: int = r.seats_per_dispatch()
	var hurt: PackedInt32Array = PackedInt32Array()
	for seat: int in range(k * seats, (k + 1) * seats):
		if r.riders[seat] != 0:
			hurt.append(r.riders[seat])
	var in_park: int = p.guests.in_park
	p.events.drain()
	_overrun(r, k)
	p.tick()
	var crash_at: int = p.clock.tick - 1
	# The ride and the riders.
	assert_eq(int(r.state), int(Ride.State.CRASHED))
	assert_eq(r.crash_trains, 1)
	assert_eq(r.last_crash_tick, crash_at)
	assert_eq(r.rider_count(), 0, "everyone was helped off")
	assert_eq(r.queue.size(), 0, "the line was sent away")
	for id: int in hurt:
		var g: Guest = p.guests.guest(id)
		assert_eq(g.leave_reason, "crash")
		assert_eq(int(g.state), int(Guest.State.LEAVING), "going home at once")
		assert_eq(g.happiness, 0, "T15 sets happiness to 0")
		assert_eq(str(g.thoughts[0]["id"]), "T15")
		assert_eq(int(g.thoughts[0]["subject"]), r.id)
	assert_eq(int(r.track.hazard), int(TrackRide.Hazard.CRASHED), "the train stays where it stopped")
	var crashed: Array[Dictionary] = []
	var seen: int = 0
	for e: Dictionary in p.events.drain():
		if e["kind"] == "ride.crashed":
			crashed.append(e["data"])
		elif e["kind"] == "guest.thought" and e["data"]["id"] == "T16":
			seen += 1
			assert_false(hurt.has(int(e["data"]["guest"])), "riders think T15, not T16")
	assert_eq(crashed.size(), 1)
	assert_true(bool(crashed[0]["riders"]))
	assert_true(bool(crashed[0]["pause"]), "the game pauses on a crash with riders (21.3)")
	assert_eq(str(crashed[0]["text"]), "%s crashed. Riders were checked by first aid staff and sent home." % r.name)
	assert_eq(int(crashed[0]["sent_home"]), hurt.size())
	# The park.
	assert_eq(p.rating.last_crash_tick, crash_at)
	assert_eq(p.rating.f_crash(p), 850)
	assert_eq(p.rating.compute_parts(p)[5], 0, "safety part is 0")
	assert_eq(p.rides.crash_tick, crash_at)
	assert_true(RideStore.crash_fear(r, p.guests.guest(p.guests.ids[0]).arrived_tick), "guests in the park fear it")
	# T16 within 10 tiles, on the tick of the crash, and not after.
	for i: int in GuestStore.UPDATE_TICKS - 1:
		p.tick()
		for e: Dictionary in p.events.drain():
			if e["kind"] == "guest.thought" and e["data"]["id"] == "T16":
				seen += 1
				assert_false(hurt.has(int(e["data"]["guest"])), "riders think T15, not T16")
				var g: Guest = p.guests.guest(int(e["data"]["guest"]))
				var tile: Vector2i = p.guests._guest_tile(p, g)
				assert_true(absi(tile.x - r.crash_tile.x) <= 10 and absi(tile.y - r.crash_tile.y) <= 10)
	assert_true(seen > 0, "someone nearby saw it (%d guests in the park)" % in_park)
	var later: int = 0
	for i: int in 100:
		p.tick()
		for e: Dictionary in p.events.drain():
			if e["kind"] == "guest.thought" and e["data"]["id"] == "T16":
				later += 1
	assert_eq(later, 0, "T16 only on the tick of the crash")
	# Save and load in the middle of the crash.
	var q: Park = _reload(p)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_eq(int(q.rides.ride(r.id).state), int(Ride.State.CRASHED))
	for i: int in 400:
		p.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "the loaded crash plays on the same")
	# Clearing.
	var cost: int = TrackArea.vehicle_cost(r.def, r.track.cars, 1)
	var check: CommandResult = p.check(RideArea.ride_clear(r.id))
	assert_true(check.ok, check.error)
	assert_eq(check.cost, cost)
	assert_eq(p.rides.clear_cost(r), cost)
	var cash: int = p.finance.cash
	var repairs: int = p.finance.source_total("L33", r.id, 0)
	assert_true(p.execute(RideArea.ride_clear(r.id)).ok)
	assert_eq(p.finance.cash, cash - cost)
	assert_eq(p.finance.source_total("L33", r.id, 0), repairs - cost)
	assert_eq(int(r.state), int(Ride.State.CLOSED))
	assert_true(r.needs_test)
	assert_eq(r.crash_trains, 0)
	assert_eq(p.rides.open_problem(p, r), "needs_test")
	assert_false(p.check(RideArea.ride_clear(r.id)).ok, "nothing left to clear")
	assert_true(p.finance.ledger_matches())
	# A new test and it opens again; the fear stays for 2 months.
	assert_true(p.execute(RideArea.ride_test(r.id, true)).ok)
	n = 0
	while r.state == Ride.State.TESTING and n < 6000:
		ParkSetup.run_ticks(p, 20)
		n += 20
	assert_eq(int(r.state), int(Ride.State.OPEN), r.test_fail)
	assert_eq(r.last_crash_tick, crash_at, "the crash is remembered")


# Crash fear, T14, the Clear command's checks ---------------------------------------------

func test_crash_fear_lasts_for_guests_arriving_up_to_two_months_after() -> void:
	var r: Ride = Ride.new()
	assert_false(RideStore.crash_fear(r, 0), "no crash, no fear")
	r.last_crash_tick = 5000
	assert_true(RideStore.crash_fear(r, 100), "in the park at the crash")
	assert_true(RideStore.crash_fear(r, 5000 + 2 * SimClock.TICKS_PER_MONTH), "arrived on the last tick of the 2 months")
	assert_false(RideStore.crash_fear(r, 5001 + 2 * SimClock.TICKS_PER_MONTH))


func _carousel_park() -> Array:
	var p: Park = Fixture.make_park()
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 14, 9, 0))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(p.execute(RideArea.ride_gate(id, "entrance", 13, 9, 3)).ok)
	assert_true(p.execute(RideArea.ride_gate(id, "exit", 13, 10, 3)).ok)
	var opened: CommandResult = p.execute(RideArea.ride_open(id))
	assert_true(opened.ok, opened.error)
	var r: Ride = p.rides.ride(id)
	p.tick()
	Fixture.build_fields(p, [r.join_node, p.world.gate_node])
	return [p, r]


func test_a_guest_with_crash_fear_does_not_choose_the_ride_and_thinks_t14() -> void:
	var made: Array = _carousel_park()
	var p: Park = made[0]
	var r: Ride = made[1]
	var g: Guest = Fixture.guest_on(p, Vector2i(12, 12))
	g.intensity_low = 0
	g.intensity_high = 900
	assert_true(p.guests._choose_ride(p, g, p.clock.tick), "without fear it picks the carousel")
	var h: Guest = Fixture.guest_on(p, Vector2i(12, 12))
	h.intensity_high = 900
	r.last_crash_tick = p.clock.tick
	assert_false(p.guests._choose_ride(p, h, p.clock.tick), "with fear it does not")
	# Passing the entrance: T14 at 5% a second, at most once in 120 s.
	var w: Guest = Fixture.guest_on(p, Vector2i(12, 9))
	w.max_visit_s = 100000
	w.path_version = p.world.paths.version
	var count: int = 0
	for s: int in 200:
		w.happiness = 700000
		p.guests._second(p, w, p.clock.tick)
		for t: Dictionary in w.thoughts:
			if t["id"] == "T14" and int(t["tick"]) == p.clock.tick:
				count += 1
				assert_eq(int(t["subject"]), r.id)
		p.clock.tick += SimClock.TICKS_PER_SECOND
	assert_true(count >= 1 and count <= 2, "T14 %d times" % count)


func test_clear_is_refused_unless_crashed_and_without_the_cash() -> void:
	var p: Park = Track.park()
	var r: Ride = _open_coaster(p)
	if r == null:
		return
	assert_eq(p.check(RideArea.ride_clear(r.id)).error, "not_crashed")
	assert_eq(p.check(RideArea.ride_clear(99)).error, "unknown_id")
	assert_eq(p.check({"type": "ride_clear", "ride": "x"}).error, "unknown_id")
	r.state = Ride.State.CRASHED
	r.crash_trains = 1
	p.finance.add(p, "L01", -p.finance.cash)
	assert_eq(p.check(RideArea.ride_clear(r.id)).error, "no_cash")


func test_a_tampered_crash_loads_as_a_closed_ride_needing_a_test() -> void:
	var p: Park = Track.park()
	var r: Ride = _open_coaster(p)
	if r == null:
		return
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var rd: Dictionary = data["rides"]["rides"][0]
	rd["state"] = Ride.State.CRASHED
	rd["crash_trains"] = 1
	var q: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(q, SaveStore.last_error)
	var back: Ride = q.rides.ride(r.id)
	assert_eq(int(back.state), int(Ride.State.CLOSED), "the track shows no crash, so it settles")
	assert_true(back.needs_test)
	assert_eq(back.crash_trains, 0)
	data["rides"]["crash"] = {"tick": "soon", "tile": [1], "ride": -4}
	var bad: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(bad)
	assert_eq(bad.rides.crash_tick, -1)


func test_an_old_ride_without_crash_fields_loads_with_no_crash() -> void:
	var p: Park = Track.park()
	# Tested and closed: an open ride with no gates would close on load.
	var r: Ride = Track.layout(p, 10, 10, 0, Track.hill(2))
	if r == null:
		return
	Track.run_test(p, r.id)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var rd: Dictionary = data["rides"]["rides"][0]
	rd.erase("last_crash_tick")
	rd.erase("crash_trains")
	rd.erase("crash_tile")
	(data["rides"] as Dictionary).erase("crash")
	var q: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(q.rides.ride(r.id).last_crash_tick, -1)
	assert_eq(q.rides.crash_tick, -1)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
