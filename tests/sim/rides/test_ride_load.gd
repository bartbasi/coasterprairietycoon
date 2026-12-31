# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Loading rides and stalls from damaged or out of date saves (ARCHITECTURE
## 11): a dropped ride frees its tiles, pays back and is named; a bad list
## entry costs only that entry; an odd state settles into one that can be
## closed and demolished. Also the scenario refund rule for undo.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


## The store's save, through JSON text like a real file.
func _saved(store: Object) -> Dictionary:
	return JSON.parse_string(JSON.stringify(store.call("to_dict")))


func _events_of(p: Park, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in p.events.drain():
		if str(e["kind"]) == kind:
			out.append(e["data"])
	return out


func _holds(p: Park, tile: Vector2i, kind: int, id: int) -> bool:
	for e: Dictionary in p.world.elements_at(tile):
		if int(e["kind"]) == kind and int(e["id"]) == id:
			return true
	return false


func test_a_ride_with_no_definition_is_dropped_freed_and_refunded() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var paid: int = r.paid
	var tiles: Array[Vector2i] = []
	tiles.append_array(r.body_tiles())
	tiles.append(r.entrance)
	tiles.append(r.exit)
	assert_true(paid > 0, "the carousel and its gates were paid for")
	assert_true(_holds(p, r.tile, World.EL_RIDE, r.id))
	var data: Dictionary = _saved(p.rides)
	var cash: int = p.finance.cash
	var carousel: RideDef = p.defs.rides["carousel"]
	p.defs.rides.erase("carousel")
	p.events.drain()
	assert_true(p.rides.from_dict(p, data))
	assert_eq(p.rides.ids.size(), 0, "the ride is gone")
	assert_eq(Array(p.rides.dropped), ["Carousel 1"])
	for t: Vector2i in tiles:
		assert_false(_holds(p, t, World.EL_RIDE, r.id), "tile %s is free" % t)
	assert_eq(p.finance.cash, cash + paid, "what was paid came back")
	assert_eq(p.finance.source_total("L16", r.id, 0), paid)
	assert_eq(p.finance.ledger_sum(), p.finance.cash)
	var told: Array[Dictionary] = _events_of(p, "ride.dropped")
	assert_eq(told.size(), 1, "the player is told")
	assert_eq(str(told[0]["name"]), "Carousel 1")
	assert_eq(int(told[0]["refund"]), paid)
	# The ground can be built on again, and the id is not given out twice.
	p.defs.rides["carousel"] = carousel
	var again: CommandResult = p.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(again.ok, again.error)
	assert_true(int(again.data["id"]) > r.id, "a new id")


func test_a_dropped_tracked_ride_frees_its_track_tiles() -> void:
	var p: Park = Fakes.park()
	var r: Ride = p.rides.add_tracked(p, p.defs.ride("looping_coaster"), Fakes.FakeTrack.new())
	r.paid = 120000
	p.world.add_element(Vector2i(3, 3), World.EL_TRACK, r.id, 10, 14)
	p.world.add_element(Vector2i(4, 3), World.EL_TRACK, r.id, 10, 14)
	var data: Dictionary = _saved(p.rides)
	var cash: int = p.finance.cash
	p.defs.rides.erase("looping_coaster")
	assert_true(p.rides.from_dict(p, data))
	assert_eq(p.rides.ids.size(), 0)
	assert_false(_holds(p, Vector2i(3, 3), World.EL_TRACK, r.id))
	assert_false(_holds(p, Vector2i(4, 3), World.EL_TRACK, r.id))
	assert_eq(p.finance.cash, cash + 120000)


func test_a_scenario_ride_dropped_on_load_pays_nothing_back() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	r.scenario_placed = true
	var data: Dictionary = _saved(p.rides)
	var cash: int = p.finance.cash
	p.defs.rides.erase("carousel")
	assert_true(p.rides.from_dict(p, data))
	assert_eq(p.finance.cash, cash)
	assert_false(_holds(p, r.tile, World.EL_RIDE, r.id))


func test_a_stall_with_no_definition_is_dropped_freed_and_refunded() -> void:
	var p: Park = Fakes.park()
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 5, 5, 2))
	assert_true(placed.ok, placed.error)
	var s: Stall = p.stalls.stall(int(placed.data["id"]))
	var data: Dictionary = _saved(p.stalls)
	var cash: int = p.finance.cash
	p.defs.stalls.erase("burger_stall")
	p.events.drain()
	assert_true(p.stalls.from_dict(p, data))
	assert_eq(p.stalls.ids.size(), 0)
	assert_false(_holds(p, s.tile, World.EL_STALL, s.id), "the tile is free")
	assert_eq(p.finance.cash, cash + s.paid)
	assert_eq(p.finance.ledger_sum(), p.finance.cash)
	var told: Array[Dictionary] = _events_of(p, "stall.dropped")
	assert_eq(told.size(), 1)
	assert_eq(str(told[0]["name"]), s.name)
	assert_eq(int(told[0]["refund"]), s.paid)


func test_a_bad_list_entry_keeps_the_ride() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	r.why = PackedStringArray(["Fun to watch."])
	var data: Dictionary = _saved(p.rides)
	var d: Dictionary = data["rides"][0]
	d["queue"] = [1.5, 2, 2, "x", 3, -4]
	d["riders"] = [7, "y", 7, 1.25, 9]
	d["why"] = ["Fun to watch.", 5, {"a": 1}]
	d["intervals"] = [0, 100, "z"]
	d["train_phase"] = [1, 2]
	d["train_since"] = [3]
	d["train_laps"] = "none"
	assert_true(p.rides.from_dict(p, data))
	var back: Ride = p.rides.ride(r.id)
	assert_not_null(back, "the ride is kept")
	assert_eq(Array(back.queue), [2, 3], "bad and repeated entries are skipped")
	assert_eq(back.riders.size(), 30, "one place per seat")
	assert_eq(back.riders[0], 7)
	assert_eq(back.riders[1], 0, "a bad seat is empty")
	assert_eq(back.riders[2], 0, "a guest sits in one seat only")
	assert_eq(back.riders[4], 9)
	assert_eq(Array(back.why), ["Fun to watch."])
	assert_eq(Array(back.intervals), [100])
	assert_eq(back.train_phase.size(), 0, "a flat ride has no trains")
	# The same for a stall.
	var s: Stall = null
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 5, 5, 2))
	s = p.stalls.stall(int(placed.data["id"]))
	var sd: Dictionary = _saved(p.stalls)
	var one: Dictionary = sd["stalls"][0]
	one["queue"] = [4, "q", 4, 5]
	one["serving"] = [6, "w"]
	one["serve_end"] = [2000000000, 10]
	assert_true(p.stalls.from_dict(p, sd))
	var sb: Stall = p.stalls.stall(s.id)
	assert_not_null(sb)
	assert_eq(Array(sb.queue), [4, 5])
	assert_eq(Array(sb.serving), [6])
	assert_true(sb.serve_end[0] <= p.clock.tick + 4 * SimClock.TICKS_PER_SECOND, "no serving lasts past one serve")


func test_odd_states_settle_into_closed() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var cases: Array = [Ride.State.TESTING, Ride.State.CRASHED, Ride.State.BUILDING]
	for state: int in cases:
		var data: Dictionary = _saved(p.rides)
		(data["rides"][0] as Dictionary)["state"] = state
		assert_true(p.rides.from_dict(p, data))
		assert_eq(int(p.rides.ride(r.id).state), int(Ride.State.CLOSED), "state %d settles" % state)
	# Open with no exit is closed.
	var open_data: Dictionary = _saved(p.rides)
	(open_data["rides"][0] as Dictionary)["state"] = Ride.State.OPEN
	(open_data["rides"][0] as Dictionary)["exit"] = "gone"
	assert_true(p.rides.from_dict(p, open_data))
	assert_eq(int(p.rides.ride(r.id).state), int(Ride.State.CLOSED))
	assert_eq(p.rides.ride(r.id).exit, Vector2i(-1, -1))
	# Broken with no breakdown is closed.
	var broken: Dictionary = _saved(p.rides)
	(broken["rides"][0] as Dictionary)["state"] = Ride.State.BROKEN
	assert_true(p.rides.from_dict(p, broken))
	assert_eq(int(p.rides.ride(r.id).state), int(Ride.State.CLOSED))
	# Closing a flat ride that somehow tests raises no error.
	p.rides.ride(r.id).state = Ride.State.TESTING
	assert_true(p.execute(RideArea.ride_close(r.id)).ok)


func test_riders_on_a_still_ride_get_off_and_it_can_be_demolished() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	var guests: PackedInt32Array = fake.make(3)
	var data: Dictionary = _saved(p.rides)
	var d: Dictionary = data["rides"][0]
	d["state"] = Ride.State.CRASHED
	d["phase"] = Ride.Phase.IDLE
	d["riders"] = Array(guests)
	assert_true(p.rides.from_dict(p, data))
	var back: Ride = p.rides.ride(r.id)
	# They step off two a tick (DESIGN 9.4).
	Fakes.run_until(p, func() -> bool: return back.rider_count() == 0, 10)
	assert_eq(back.rider_count(), 0, "everyone got off")
	assert_eq(Array(fake.alighted), Array(guests))
	assert_true(p.execute(RideArea.ride_demolish(r.id)).ok, "the ride can go")


func test_a_far_off_cycle_end_is_cut_to_one_cycle() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	var data: Dictionary = _saved(p.rides)
	var d: Dictionary = data["rides"][0]
	d["phase"] = Ride.Phase.RUNNING
	d["phase_start"] = 0
	d["phase_end"] = 2000000000
	d["riders"] = Array(fake.make(2))
	assert_true(p.rides.from_dict(p, data))
	var back: Ride = p.rides.ride(r.id)
	var limit: int = (r.duration_s + 10) * SimClock.TICKS_PER_SECOND
	Fakes.run_until(p, func() -> bool: return back.rider_count() == 0, limit)
	assert_eq(back.rider_count(), 0, "the riders got off within one cycle")


func test_undo_never_refunds_a_scenario_ride_or_stall_in_full() -> void:
	var p: Park = Fakes.park()
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 4, 4, 0))
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	r.scenario_placed = true
	r.paid = 450000
	var cash: int = p.finance.cash
	var result: CommandResult = p.execute(RideArea.ride_demolish(r.id, true))
	assert_true(result.ok, result.error)
	assert_eq(result.refund, 450000 / 4, "a quarter of list cost, as for a demolish")
	assert_eq(p.finance.cash, cash + 450000 / 4)
	assert_eq(p.finance.source_total("L16", r.id, 0), 450000 / 4, "booked as a refund, not a reversal")
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var sp: CommandResult = p.execute(RideArea.stall_place("burger_stall", 5, 5, 2))
	var s: Stall = p.stalls.stall(int(sp.data["id"]))
	s.scenario_placed = true
	cash = p.finance.cash
	var sr: CommandResult = p.execute(RideArea.stall_demolish(s.id, true))
	assert_true(sr.ok, sr.error)
	assert_eq(sr.refund, 120000 / 4)
	assert_eq(p.finance.cash, cash + 120000 / 4)
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func _with_ride(p: Park, ride_id: int) -> int:
	var n: int = 0
	for id: int in p.guests.ids:
		var g: Guest = p.guests.guest(id)
		if g.goal_id == ride_id and (g.state == Guest.State.QUEUING or g.state == Guest.State.RIDING):
			n += 1
	return n


func test_guests_in_a_dropped_ride_go_back_to_the_paths() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 5)
	p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
	var id: int = int(p.execute(RideArea.ride_place("carousel", 20, 26, 0)).data["id"])
	assert_true(p.execute(RideArea.ride_gate(id, "entrance", 20, 29, 2)).ok)
	assert_true(p.execute(RideArea.ride_gate(id, "exit", 22, 29, 2)).ok)
	assert_true(p.execute(RideArea.ride_open(id)).ok)
	Fakes.run_until(p, func() -> bool: return _with_ride(p, id) >= 3, 6 * SimClock.TICKS_PER_DAY)
	var waiting: int = _with_ride(p, id)
	assert_true(waiting >= 3, "guests are in line or riding")
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var lib2: DefLibrary = DefLoader.new().load_all()
	lib2.rides.erase("carousel")
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), lib2)
	assert_not_null(q, SaveStore.last_error)
	assert_null(q.rides.ride(id))
	for i: int in 60 * SimClock.TICKS_PER_SECOND:
		q.tick()
	assert_eq(_with_ride(q, id), 0, "nobody waits for or rides a ride that is gone")
	assert_eq(q.finance.ledger_sum(), q.finance.cash)
	print("  dropped carousel: %d guests were with it, refund booked %d" % [waiting, q.finance.source_total("L16", id, 0)])
