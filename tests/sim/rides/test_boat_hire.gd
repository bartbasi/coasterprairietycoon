# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Boat hire rides (DESIGN 5.4, 9.5, ROSTER 6): placing a dock on a lake, the
## refusals, boats that go out over water and come home, settings, water that
## goes away, and save and load in the middle of a trip.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

## The lake in the fake park: tiles x 4 to 13, y 2 to 8, level 10, bed at 8.
const LAKE: Rect2i = Rect2i(4, 2, 10, 7)
const LEVEL: int = 10


func _ledger_ok(p: Park) -> void:
	assert_eq(p.finance.ledger_sum(), p.finance.cash, "the ledger sums to cash")


## The ROSTER 6 numbers, as in data/rides/rowing_boats.json.
static func boat_def(id: String = "rowing_boats", boat_price: int = 20000) -> RideDef:
	var d: RideDef = Fakes.flat_def(id, "water", 160, 30, 30, 2, 150, "boat_hire", 60, 300, 120, 150000, 2000, Vector2i(2, 1))
	d.clearance = 5
	d.reliability = 98
	d.wear = 1
	d.breakdowns = PackedStringArray(["B2"])
	d.boats_min = 4
	d.boats_max = 16
	d.boats_default = 8
	d.boat_price = boat_price
	d.boat_run_cost = 200
	return d


## Carves a lake: the corners inside the rectangle drop to bed, its tiles get
## the water level.
static func carve(p: Park, rect: Rect2i, level: int, bed: int) -> void:
	for y: int in range(rect.position.y + 1, rect.end.y):
		for x: int in range(rect.position.x + 1, rect.end.x):
			p.world.set_corner(x, y, bed)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			p.world.set_water(Vector2i(x, y), level)


## The fake park with the lake and the boat definition.
static func lake_park(seed_value: int = 7) -> Park:
	var p: Park = Fakes.park(seed_value)
	p.defs.rides["rowing_boats"] = boat_def()
	p.defs.rides["swan_boats"] = boat_def("swan_boats", 30000)
	carve(p, LAKE, LEVEL, 8)
	return p


## A dock on the south shore at (6, 9) and (7, 9) facing north, its entrance
## at (6, 10) onto a two tile queue and a path, its exit at (8, 9) onto a path.
static func connected_dock(p: Park, def_id: String = "rowing_boats") -> Ride:
	var result: CommandResult = p.execute(RideArea.ride_place(def_id, 6, 9, 0))
	var id: int = int(result.data.get("id", 0))
	Fakes.lay(p, [Vector2i(6, 11), Vector2i(6, 12)], PathNode.KIND_QUEUE)
	Fakes.lay(p, [Vector2i(6, 13), Vector2i(7, 13), Vector2i(9, 9), Vector2i(10, 9)], PathNode.KIND_PATH)
	p.execute(RideArea.ride_gate(id, "entrance", 6, 10, 2))
	p.execute(RideArea.ride_gate(id, "exit", 8, 9, 1))
	return p.rides.ride(id)


## The tile under a point on the ground plane.
static func tile_of(xf: Transform3D) -> Vector2i:
	return Vector2i(floori(xf.origin.x / World.TILE), floori(xf.origin.z / World.TILE))


## Every boat that is out sits over open water of the lake, and no two boats
## hold the same tile. Returns "" or what was wrong.
static func check_fleet(p: Park, r: Ride) -> String:
	var held: Dictionary[int, int] = {}
	var boats: BoatHire = r.boats
	var berth: Array[Vector2i] = BoatHire.berths(r.tiles, r.rot)
	for b: int in boats.count():
		var s: int = boats.state[b]
		if s == BoatHire.Boat.OUT or s == BoatHire.Boat.RETURNING:
			for f: float in [0.0, 0.5]:
				var t: Vector2i = tile_of(p.rides.boat_transform(p, r, b, f))
				if not p.world.is_water(t) or p.world.water_level(t) != LEVEL:
					return "boat %d over land at %s" % [b, str(t)]
				if berth.has(t):
					return "boat %d wandered into the berth" % b
		for t: int in boats.claims_of(b):
			if held.has(t):
				return "boats %d and %d both hold tile %d" % [held[t], b, t]
			held[t] = b
	return ""


func test_data_matches_the_roster() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	for id: String in ["rowing_boats", "swan_boats"]:
		var d: RideDef = lib.ride(id)
		assert_not_null(d, id)
		if d == null:
			continue
		assert_true(d.is_boat_hire(), id)
		assert_eq(d.footprint, Vector2i(2, 1))
		assert_eq(d.build_cost, 150000, "dock $1,500")
		assert_eq(d.run_cost, 2000, "$20 a month")
		assert_eq(d.boat_run_cost, 200, "and $2 a boat")
		assert_eq([d.boats_min, d.boats_max, d.boats_default], [4, 16, 8])
		assert_eq(d.seats, 2, "boats of 2")
		assert_eq(d.cycle_s, 150, "hire 120 + 30")
		assert_eq([d.duration_min, d.duration_max, d.duration_default], [60, 300, 120])
		assert_eq([d.reliability, d.wear], [98, 1])
		assert_eq(d.breakdowns, PackedStringArray(["B2"]))
		assert_eq(d.category, "water")
	assert_eq(lib.ride("rowing_boats").boat_price, 20000)
	assert_eq(lib.ride("swan_boats").boat_price, 30000)
	assert_eq([lib.ride("rowing_boats").excitement, lib.ride("rowing_boats").intensity, lib.ride("rowing_boats").nausea], [160, 30, 30])
	assert_eq([lib.ride("swan_boats").excitement, lib.ride("swan_boats").intensity, lib.ride("swan_boats").nausea], [180, 30, 20])


func test_place_on_the_shore_pays_for_the_dock_and_eight_boats() -> void:
	var p: Park = lake_park()
	var result: CommandResult = p.execute(RideArea.ride_place("rowing_boats", 6, 9, 0))
	assert_true(result.ok, result.error)
	assert_eq(result.cost, 150000 + 8 * 20000)
	var r: Ride = p.rides.ride(int(result.data["id"]))
	assert_eq(r.paid, 310000)
	assert_eq(r.boats.count(), 8)
	assert_eq(r.boats.level, LEVEL)
	assert_eq(r.riders.size(), 16)
	assert_eq(r.trains(), 8)
	# 480 x 2 seats / (150 s / 8 boats) = 51 a month (ROSTER 6).
	assert_eq(p.rides.capacity_per_month(p, r), 51)
	assert_eq(p.rides.monthly_cost(r), 2000 + 8 * 200)
	# The berth is kept free: nothing else may be built on it.
	assert_eq(int(p.world.element_blocker(Vector2i(6, 8), LEVEL, LEVEL + 1).get("id", 0)), r.id)
	_ledger_ok(p)


func test_place_refusals_say_why() -> void:
	var p: Park = lake_park()
	assert_eq(p.check(RideArea.ride_place("rowing_boats", 6, 9, 2)).error, "no_shore", "the water is behind it")
	assert_eq(p.check(RideArea.ride_place("rowing_boats", 20, 20, 0)).error, "no_shore", "no water at all")
	assert_eq(p.check(RideArea.ride_place("rowing_boats", 8, 5, 0)).error, "water", "on the water")
	var corner: CommandResult = p.check(RideArea.ride_place("rowing_boats", 13, 9, 0))
	assert_eq(corner.error, "no_shore", "half the dock past the lake")
	# A pond of 20 tiles is too small.
	carve(p, Rect2i(20, 2, 5, 4), LEVEL, 8)
	var small: CommandResult = p.check(RideArea.ride_place("rowing_boats", 21, 6, 0))
	assert_eq(small.error, "water_small")
	assert_eq(int(small.data["tiles"]), 20)
	assert_eq(int(small.data["need"]), 24)
	# A dock 2 m above the water.
	for x: int in range(6, 9):
		for y: int in range(9, 11):
			p.world.set_corner(x, y, 12)
	var high: CommandResult = p.check(RideArea.ride_place("rowing_boats", 6, 9, 0))
	assert_eq(high.error, "shore_high")
	assert_eq(int(high.data["drop"]), 2)
	for x: int in range(6, 9):
		for y: int in range(9, 11):
			p.world.set_corner(x, y, 10)
	# Something on the berth.
	p.world.add_element(Vector2i(7, 8), World.EL_SCENERY, 99, LEVEL, LEVEL + 1)
	assert_eq(p.check(RideArea.ride_place("rowing_boats", 6, 9, 0)).error, "blocked")
	p.world.remove_elements(World.EL_SCENERY, 99)
	assert_true(p.check(RideArea.ride_place("rowing_boats", 6, 9, 0)).ok)
	# Water the park does not own does not count.
	p.world.set_owned_rect(Rect2i(4, 2, 10, 5), false)
	assert_eq(p.check(RideArea.ride_place("rowing_boats", 6, 9, 0)).error, "water_small")


func test_gates_queue_and_opening_work_like_any_flat_ride() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	assert_false(p.check(RideArea.ride_gate(r.id, "entrance", 6, 8, 0)).ok, "no gate on the berth")
	assert_eq(p.rides.open_problem(p, r), "")
	var links: Dictionary = p.rides.find_links(p, r)
	assert_eq((links["queue"] as PackedInt32Array).size(), 2)
	assert_true(p.execute(RideArea.ride_open(r.id)).ok)
	assert_eq(r.state, Ride.State.OPEN)


func test_a_boat_goes_out_over_water_and_comes_home() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	var opened: int = p.clock.tick
	var pair: PackedInt32Array = fake.make(2)
	for id: int in pair:
		p.rides.join_queue(p, r, id)
	p.tick()
	assert_eq(r.rider_count(), 2, "both sit in the first boat")
	assert_eq(r.riders[0], pair[0])
	assert_eq(r.riders[1], pair[1])
	assert_eq(p.finance.source_total("L11", r.id, 0), 2 * r.price)
	# A full boat still waits the 10 s minimum.
	Fakes.run_until(p, func() -> bool: return r.boats.state[0] != BoatHire.Boat.DOCKED, 1000)
	assert_eq(p.clock.tick - 1 - opened, 200)
	assert_eq(r.boats.state[0], BoatHire.Boat.LEAVING)
	var left: int = p.clock.tick - 1
	var problems: PackedStringArray = PackedStringArray()
	var went_far: bool = false
	var dock_point: Vector3 = p.rides.boat_transform(p, r, 0, 0.0).origin
	while r.boats.state[0] != BoatHire.Boat.DOCKED and p.clock.tick < left + 20000:
		p.tick()
		var why: String = check_fleet(p, r)
		if why != "" and problems.size() < 3:
			problems.append(why)
		if p.rides.boat_transform(p, r, 0, 0.0).origin.distance_to(dock_point) > 10.0:
			went_far = true
	assert_eq(problems, PackedStringArray(), "over water and alone")
	assert_true(went_far, "it rowed out onto the lake")
	assert_eq(r.boats.state[0], BoatHire.Boat.DOCKED)
	assert_true(p.clock.tick - left >= 120 * 20, "out for the hire time at least")
	assert_true(p.clock.tick - left < 200 * 20, "and home again soon after")
	assert_eq((fake.alighted as PackedInt32Array).size(), 2)
	assert_eq(r.rider_count(), 0)
	assert_eq(r.condition, 99, "one trip wears it by 1")
	assert_eq(r.cycles_total, 1)
	assert_eq(r.boats.dock_order[r.boats.dock_order.size() - 1], 0, "back of the line")
	assert_true(p.rides.boat_claims.is_empty(), "no tile held once home")
	_ledger_ok(p)


func test_a_busy_fleet_never_shares_a_tile_or_crosses_land() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	assert_true(p.execute(RideArea.ride_set(r.id, "boats", 16)).ok)
	p.execute(RideArea.ride_open(r.id))
	var problems: PackedStringArray = PackedStringArray()
	var most_out: int = 0
	for i: int in 9000:
		if r.queue.size() < 6:
			for id: int in fake.make(6):
				p.rides.join_queue(p, r, id)
		p.tick()
		most_out = maxi(most_out, r.boats.boats_out())
		var why: String = check_fleet(p, r)
		if why != "" and problems.size() < 3:
			problems.append("tick %d: %s" % [p.clock.tick, why])
	assert_eq(problems, PackedStringArray())
	# 70 tiles less the berth: at most one boat out per 3 open tiles.
	assert_true(most_out >= 8, "many boats out at once (%d)" % most_out)
	assert_true(most_out <= 68 / BoatHire.TILES_PER_BOAT, "never more than the lake holds")
	assert_true(r.riders_total > 40, "the fleet carried %d riders" % r.riders_total)
	_ledger_ok(p)


func test_positions_are_a_pure_read_and_move_smoothly() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(2):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.boats.state[0] == BoatHire.Boat.OUT, 2000)
	for i: int in 200:
		p.tick()
	var before: String = SaveStore.state_hash(p)
	var last: Vector3 = p.rides.boat_transform(p, r, 0, 0.0).origin
	var biggest: float = 0.0
	for k: int in range(1, 11):
		var at: Vector3 = p.rides.boat_transform(p, r, 0, float(k) / 10.0).origin
		biggest = maxf(biggest, at.distance_to(last))
		last = at
	assert_eq(SaveStore.state_hash(p), before, "reading positions changes nothing")
	assert_true(biggest < 0.2, "a tenth of a tick moves a boat a few centimeters (%f)" % biggest)
	assert_eq(p.rides.boat_transform(p, r, 0, 0.3).origin.y, float(LEVEL), "on the water surface")
	# Tied up boats sit in a row along the dock, inside the berth tiles.
	for b: int in range(1, 8):
		var t: Vector2i = tile_of(p.rides.boat_transform(p, r, b, 0.0))
		assert_true(BoatHire.berths(r.tiles, r.rot).has(t), "boat %d tied up in the berth" % b)
	assert_eq(p.rides.boat_count(r), 8)
	assert_false(p.rides.boat_moving(r, 3))


func test_check_and_reads_change_nothing() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	var before: String = SaveStore.state_hash(p)
	for rot: int in 4:
		p.check(RideArea.ride_place("rowing_boats", 6, 9, rot))
	p.check(RideArea.ride_set(r.id, "boats", 12))
	p.check(RideArea.ride_demolish(r.id))
	p.rides.open_problem(p, r)
	p.rides.boat_transform(p, r, 2, 0.5)
	assert_eq(SaveStore.state_hash(p), before)


func test_boats_and_hire_time_settings() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	assert_eq(p.check(RideArea.ride_set(r.id, "boats", 3)).error, "bad_value")
	assert_eq(p.check(RideArea.ride_set(r.id, "boats", 17)).error, "bad_value")
	var more: CommandResult = p.execute(RideArea.ride_set(r.id, "boats", 12))
	assert_true(more.ok)
	assert_eq(more.cost, 4 * 20000)
	assert_eq(r.boats.count(), 12)
	assert_eq(r.riders.size(), 24)
	assert_eq(p.rides.monthly_cost(r), 2000 + 12 * 200)
	var fewer: CommandResult = p.execute(RideArea.ride_set(r.id, "boats", 10))
	assert_eq(fewer.refund, 2 * 20000, "never opened: all back")
	p.execute(RideArea.ride_open(r.id))
	assert_eq(p.check(RideArea.ride_set(r.id, "boats", 8)).error, "not_closed")
	p.execute(RideArea.ride_close(r.id))
	assert_eq(p.check(RideArea.ride_set(r.id, "boats", 8)).refund, 2 * 10000, "opened: half back")
	assert_eq(p.check(RideArea.ride_set(r.id, "power", 3)).error, "bad_key")
	assert_eq(p.check(RideArea.ride_set(r.id, "duration_s", 59)).error, "bad_value")
	assert_true(p.execute(RideArea.ride_set(r.id, "duration_s", 240)).ok)
	# RATINGS 12: m_dur = 0.85 + 0.15 x min(2, 240 / 120) = 1.15, E 1.84.
	assert_eq(r.excitement, 184)
	assert_eq(p.rides.nominal_cycle_ticks(r), 270 * 20)
	assert_eq(r.paid, 150000 + 10 * 20000 + 15000 + 10000)
	_ledger_ok(p)


func test_water_that_goes_away_brings_the_boats_home() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(4):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.boats.boats_out() >= 2 and r.boats.state[0] == BoatHire.Boat.OUT, 3000)
	for i: int in 100:
		p.tick()
	# Drain the whole lake but the berth.
	for y: int in range(LAKE.position.y, LAKE.end.y):
		for x: int in range(LAKE.position.x, LAKE.end.x):
			if y != 8 or (x != 6 and x != 7):
				p.world.set_water(Vector2i(x, y), 0)
	Fakes.run_until(p, func() -> bool: return r.boats.boats_out() == 0, 400)
	assert_eq(r.boats.boats_out(), 0, "every boat came off the water within one leg")
	Fakes.run_until(p, func() -> bool: return r.rider_count() == 0, 200)
	assert_eq(r.rider_count(), 0, "nobody is left on a dry lake")
	assert_eq((fake.alighted as PackedInt32Array).size(), 4)
	assert_true(p.rides.boat_claims.is_empty())
	# With no lake the dock cannot open again.
	p.execute(RideArea.ride_close(r.id))
	assert_eq(p.rides.open_problem(p, r), "water_small")


func test_save_and_load_mid_trip_plays_on_the_same() -> void:
	var p: Park = lake_park(11)
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(12):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.boats.boats_out() >= 3, 4000)
	for i: int in 333:
		p.tick()
	assert_true(r.boats.boats_out() >= 3)
	var text: String = JSON.stringify(p.rides.to_dict(), "", true, true)
	var copy: RideStore = RideStore.new()
	assert_true(copy.from_dict(p, JSON.parse_string(text)))
	# As the park loader does once every part is read (SaveStore).
	copy.relink(p)
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text, "the boats come back exactly")
	assert_eq(copy.boat_claims, p.rides.boat_claims, "the claims are built again the same")
	var r2: Ride = copy.ride(r.id)
	for b: int in r.boats.count():
		assert_eq(copy.boat_transform(p, r2, b, 0.4), p.rides.boat_transform(p, r, b, 0.4))


func test_a_whole_park_saved_mid_trip_matches_one_never_saved() -> void:
	var p: Park = lake_park(5)
	var r: Ride = connected_dock(p, "swan_boats")
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(10):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.boats.boats_out() >= 3, 4000)
	for i: int in 500:
		p.tick()
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true))
	var q: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	# The fake guest store does not save; give the copy the same fake guests.
	q.guests = Fakes.FakeGuests.new()
	q.guests.from_dict(q, JSON.parse_string(JSON.stringify(p.guests.to_dict())))
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	for park: Park in [p, q]:
		for i: int in 3000:
			park.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "the loaded park played on the same")
	assert_true(q.rides.ride(r.id).riders_total > 0)


func test_damaged_boat_data_ties_the_boats_up() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(2):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.boats.state[0] == BoatHire.Boat.OUT, 2000)
	var data: Dictionary = JSON.parse_string(JSON.stringify(p.rides.to_dict()))
	var boats: Dictionary = (data["rides"][0] as Dictionary)["boats"]
	boats["dock_order"] = [0, 1, 2]
	var copy: RideStore = RideStore.new()
	assert_true(copy.from_dict(p, data))
	var r2: Ride = copy.ride(r.id)
	assert_eq(r2.boats.count(), 8)
	assert_eq(r2.boats.boats_out(), 0, "all tied up again")
	assert_eq(r2.rider_count(), 0)
	assert_true(copy.boat_claims.is_empty())
	(data["rides"][0] as Dictionary)["boats"] = "x"
	assert_true(copy.from_dict(p, data))
	assert_eq(copy.ride(r.id).boats.count(), 8)
	# A save from before boats existed has no boat fields: defaults, no crash.
	(data["rides"][0] as Dictionary).erase("boats")
	(data["rides"][0] as Dictionary).erase("demolish_pending")
	(data["rides"][0] as Dictionary).erase("demolish_since")
	assert_true(copy.from_dict(p, data))
	assert_false(copy.ride(r.id).demolish_pending)


func test_a_boat_ride_open_with_boats_out_waits_to_be_demolished() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(3):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.boats.state[0] == BoatHire.Boat.OUT, 2000)
	var asked: CommandResult = p.execute(RideArea.ride_demolish(r.id))
	assert_true(asked.ok, asked.error)
	assert_true(bool(asked.data["waits"]))
	assert_eq(r.state, Ride.State.CLOSED)
	assert_true(r.demolish_pending)
	assert_eq(r.queue.size(), 0)
	Fakes.run_until(p, func() -> bool: return p.rides.ride(r.id) == null, 8000)
	assert_null(p.rides.ride(r.id), "gone once the boats were home")
	assert_true(p.rides.boat_claims.is_empty())
	assert_eq(p.finance.source_total("L16", r.id, 0), (310000 + 25000) / 2)
	_ledger_ok(p)


func test_a_broken_dock_lets_its_waiting_riders_off() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(2):
		p.rides.join_queue(p, r, id)
	p.tick()
	assert_eq(r.rider_count(), 2)
	r.state = Ride.State.BROKEN
	r.breakdown = "B2"
	p.tick()
	assert_eq(r.rider_count(), 0, "nobody sits in a boat that cannot go")
	assert_eq((fake.alighted as PackedInt32Array).size(), 2)
	for i: int in 400:
		p.tick()
	assert_eq(r.boats.boats_out(), 0, "no boat leaves while broken")


## Review M1: buying lake tiles with boats out builds the route home again,
## the same as a loaded copy would.
func test_buying_lake_tiles_with_boats_out_rebuilds_the_route() -> void:
	var p: Park = lake_park(9)
	for y: int in range(LAKE.position.y, LAKE.end.y):
		for x: int in range(LAKE.end.x - 4, LAKE.end.x):
			p.world.set_owned(Vector2i(x, y), false)
	var r: Ride = connected_dock(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(12):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.boats.boats_out() >= 2, 4000)
	var before: int = r.boats._field_count
	for y: int in range(LAKE.position.y, LAKE.end.y):
		for x: int in range(LAKE.end.x - 4, LAKE.end.x):
			p.world.set_owned(Vector2i(x, y), true)
	for i: int in 40:
		p.tick()
	var fresh: BoatHire = BoatHire.new()
	fresh.level = r.boats.level
	fresh._ensure_field(p, r)
	assert_true(fresh._field_count > before, "the bought water is in the fresh field")
	assert_eq(r.boats._field_count, fresh._field_count, "the live field grew with it")
	assert_eq(r.boats._field, fresh._field)


## Review L2: a scenario's own boat ride gives a quarter back for boats taken
## away, the same share as its demolish, opened or not.
func test_boats_taken_off_a_scenario_ride_refund_a_quarter() -> void:
	var p: Park = lake_park()
	var r: Ride = connected_dock(p)
	r.scenario_placed = true
	assert_eq(p.check(RideArea.ride_set(r.id, "boats", 4)).refund, 4 * 20000 / 4)
	var cash: int = p.finance.cash
	assert_true(p.execute(RideArea.ride_set(r.id, "boats", 4)).ok)
	assert_eq(p.finance.cash - cash, 4 * 20000 / 4)
	assert_eq(p.check(RideArea.ride_demolish(r.id)).refund, RideArea.ride_refund(r, false))
	_ledger_ok(p)
