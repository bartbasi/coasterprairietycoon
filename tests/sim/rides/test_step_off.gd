# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Riders step off a few a tick (DESIGN 9.4), and staff help riders off a
## ride that stays broken (9.10). Both go on the same after a save.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND


## The fake carousel (30 seats), open and running with as many of count
## fake guests aboard as boarded in its loading time.
func _running(p: Park, count: int) -> Ride:
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	assert_true(p.execute(RideArea.ride_open(r.id)).ok, "opened")
	for id: int in fake.make(count):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.RUNNING, 4000)
	assert_true(r.rider_count() >= 10, "a good load aboard: %d" % r.rider_count())
	return r


## Most alights in one tick.
func _most_in_a_tick(ticks: PackedInt32Array) -> int:
	var most: int = 0
	var run: int = 0
	for i: int in ticks.size():
		run = run + 1 if i > 0 and ticks[i] == ticks[i - 1] else 1
		most = maxi(most, run)
	return most


func test_a_full_ride_lets_riders_off_two_a_tick_in_seat_order() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _running(p, 30)
	var n: int = r.rider_count()
	var fake: Variant = p.guests
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.UNLOADING, 4000)
	var start: int = r.phase_start
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.LOADING, 400)
	var ticks: PackedInt32Array = fake.alight_ticks
	assert_eq(ticks.size(), n, "everyone off")
	assert_eq(_most_in_a_tick(ticks), RideStore.OFF_PER_TICK, "two a tick")
	assert_eq(fake.alighted, fake.boarded, "in seat order")
	assert_true(ticks[ticks.size() - 1] <= start + RideStore.UNLOAD_TICKS, "all off inside the unloading time")
	assert_eq(r.phase_start, start + RideStore.UNLOAD_TICKS, "the ride stands no longer than before")


func test_the_next_riders_board_only_when_all_are_off() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _running(p, 30)
	var fake: Variant = p.guests
	# A ride far bigger than any in the game: 200 riders need 100 ticks.
	r.riders.resize(200)
	for seat: int in 200:
		if r.riders[seat] == 0:
			r.riders[seat] = (fake.make(1) as PackedInt32Array)[0]
	for id: int in fake.make(5):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.UNLOADING, 4000)
	var start: int = r.phase_start
	var boarded: int = (fake.boarded as PackedInt32Array).size()
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.LOADING, 400)
	assert_eq(r.phase_start, start + 100, "loading starts when the last one is off")
	assert_eq((fake.alighted as PackedInt32Array).size(), 200)
	assert_eq((fake.boarded as PackedInt32Array).size(), boarded, "nobody boarded while riders were still aboard")
	p.tick()
	assert_eq((fake.boarded as PackedInt32Array).size(), boarded + 5, "then the line boards")


func test_staff_help_riders_off_a_ride_that_stays_broken() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _running(p, 30)
	var n: int = r.rider_count()
	var fake: Variant = p.guests
	p.rides._break(p, r, "B6")
	for i: int in RideStore.HELP_OFF_TICKS:
		p.tick()
	assert_eq(r.rider_count(), n, "a short breakdown keeps them seated")
	assert_eq((fake.helped as PackedInt32Array).size(), 0)
	p.tick()
	p.tick()
	assert_eq((fake.helped as PackedInt32Array).size(), 2 * RideStore.OFF_PER_TICK, "two a tick")
	Fakes.run_until(p, func() -> bool: return r.rider_count() == 0, 100)
	assert_eq((fake.helped as PackedInt32Array).size(), n, "everyone helped off")
	assert_eq((fake.thoughts as PackedStringArray).count("T68"), n, "Finally out of there")
	assert_eq((fake.alighted as PackedInt32Array).size(), 0, "not a normal ride end")
	assert_eq(r.state, Ride.State.BROKEN, "the ride stays broken")
	p.rides.finish_repair(p, r)
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.LOADING, 4000)
	assert_eq(r.phase, Ride.Phase.LOADING, "the cycle ends empty after the repair")
	assert_eq((fake.alighted as PackedInt32Array).size(), 0)


## A tracked ride on the fake track (looping coaster, one train of 24 seats)
## whose lap takes lap_ticks, tested and open.
func _coaster(p: Park, lap_ticks: int) -> Ride:
	var track: Fakes.FakeTrack = Fakes.FakeTrack.new()
	track.lap_ticks = lap_ticks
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
	p.tick()
	p.execute(RideArea.ride_test(r.id, true))
	Fakes.run_until(p, func() -> bool: return r.state != Ride.State.TESTING, 100)
	return r


func test_a_train_lets_riders_off_two_a_tick() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _coaster(p, 1000)
	var fake: Variant = p.guests
	for id: int in fake.make(12):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.train_phase.size() > 0 and r.train_phase[0] == Ride.Phase.RUNNING, 2000)
	var n: int = r.rider_count()
	assert_true(n >= 3, "riders aboard: %d" % n)
	Fakes.run_until(p, func() -> bool: return r.train_phase[0] == Ride.Phase.UNLOADING, 3000)
	var start: int = r.train_since[0]
	Fakes.run_until(p, func() -> bool: return r.train_phase[0] == Ride.Phase.LOADING, 400)
	assert_eq((fake.alighted as PackedInt32Array).size(), n)
	assert_eq(_most_in_a_tick(fake.alight_ticks), RideStore.OFF_PER_TICK, "two a tick")
	assert_eq(r.train_since[0], start + RideStore.UNLOAD_TICKS, "the train stands no longer than before")


func test_riders_are_taken_down_from_a_train_out_on_the_track() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _coaster(p, 6000)
	var fake: Variant = p.guests
	for id: int in fake.make(8):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.train_phase.size() > 0 and r.train_phase[0] == Ride.Phase.RUNNING, 2000)
	var n: int = r.rider_count()
	assert_true(n >= 3, "riders aboard: %d" % n)
	p.rides._break(p, r, "B3")
	Fakes.run_until(p, func() -> bool: return r.rider_count() == 0, RideStore.HELP_OFF_TICKS + 20)
	assert_eq(r.rider_count(), 0, "taken down")
	assert_eq((fake.helped as PackedInt32Array).size(), n)
	assert_eq(r.train_phase[0], Ride.Phase.RUNNING, "the train stays out")
	p.rides.finish_repair(p, r)
	Fakes.run_until(p, func() -> bool: return r.train_phase[0] == Ride.Phase.LOADING, 8000)
	assert_eq(r.train_phase[0], Ride.Phase.LOADING, "and comes home empty after the repair")
	assert_eq((fake.alighted as PackedInt32Array).size(), 0)


# ---------------------------------------------------------------- real guests and saves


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
	var ride: Ride = park.rides.ride(id)
	Fixture.build_fields(park, [ride.join_node, ride.exit_node, park.world.gate_node])
	return ride


## count real guests seated on a running ride, as the ride store seats them.
func _seat_many(park: Park, ride: Ride, count: int) -> Array[Guest]:
	var out: Array[Guest] = []
	for seat: int in count:
		var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
		g.max_visit_s = 100000
		g.happiness = 600 * GuestStore.K
		g.state = Guest.State.RIDING
		g.goal = Guest.Goal.RIDE
		g.goal_id = ride.id
		g.state_tick = park.clock.tick
		g.wake_tick = -1
		park.guests._crowd_clear(g)
		ride.riders[seat] = g.id
		out.append(g)
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = park.clock.tick
	ride.phase_end = park.clock.tick + ride.duration_s * SECOND
	return out


func _same_after_save(park: Park, ticks: int) -> void:
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var copy: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(copy, "loaded: %s" % SaveStore.last_error)
	if copy == null:
		return
	var again: String = JSON.stringify(SaveStore.park_to_dict(copy), "", true, true)
	var at: int = 0
	while at < mini(text.length(), again.length()) and text[at] == again[at]:
		at += 1
	assert_eq(again.substr(maxi(0, at - 200), 400), text.substr(maxi(0, at - 200), 400), "the same after loading")
	for i: int in ticks:
		park.tick()
		copy.tick()
	assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(park), "the same after running on")


func test_a_rider_helped_off_walks_on_unhappy() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var riders: Array[Guest] = _seat_many(park, ride, 1)
	var g: Guest = riders[0]
	park.rides._break(park, ride, "B6")
	Fixture.run(park, RideStore.HELP_OFF_TICKS + 1)
	assert_ne(g.state, Guest.State.RIDING, "off the ride")
	assert_false(ride.riders.has(g.id), "the seat is free")
	var thought: bool = false
	for t: Dictionary in g.thoughts:
		thought = thought or t["id"] == "T68"
	assert_true(thought, "Finally out of there")
	assert_true(g.happiness < 600 * GuestStore.K, "less happy")
	assert_eq(ride.state, Ride.State.BROKEN)


func test_a_park_saved_while_riders_are_helped_off_goes_on_the_same() -> void:
	var park: Park = Fixture.make_park(5)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	_seat_many(park, ride, 9)
	park.rides._break(park, ride, "B6")
	Fixture.run(park, RideStore.HELP_OFF_TICKS + 1)
	assert_true(ride.rider_count() > 0 and ride.rider_count() < 9, "some off, some still aboard: %d" % ride.rider_count())
	_same_after_save(park, 600)
	assert_eq(ride.rider_count(), 0)


func test_a_park_saved_while_riders_step_off_goes_on_the_same() -> void:
	var park: Park = Fixture.make_park(6)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	_seat_many(park, ride, 12)
	ride.phase = Ride.Phase.UNLOADING
	ride.phase_start = park.clock.tick
	ride.phase_end = park.clock.tick + RideStore.UNLOAD_TICKS
	park.tick()
	park.tick()
	assert_eq(ride.rider_count(), 12 - 2 * RideStore.OFF_PER_TICK, "two a tick so far")
	# Before the unloading time is up, so nobody boards again yet.
	_same_after_save(park, 30)
	assert_eq(ride.rider_count(), 0)
