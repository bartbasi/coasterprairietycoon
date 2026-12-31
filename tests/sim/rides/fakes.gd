# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Test helpers for the ride and park tests: hand made definitions with the
## ROSTER numbers, a guest store that always boards and pays, a track with a
## fixed lap, and a small owned park.


## A guest store that never moves anyone: board() pays the ticket and says yes.
class FakeGuests extends GuestStore:
	var boarded: PackedInt32Array = PackedInt32Array()
	var alighted: PackedInt32Array = PackedInt32Array()
	## The tick of each alight, in the same order.
	var alight_ticks: PackedInt32Array = PackedInt32Array()
	## Guests helped off a ride that stayed broken, with their thought.
	var helped: PackedInt32Array = PackedInt32Array()
	var dismissed: PackedInt32Array = PackedInt32Array()
	var thoughts: PackedStringArray = PackedStringArray()
	var served_count: int = 0

	func make(count: int) -> PackedInt32Array:
		var out: PackedInt32Array = PackedInt32Array()
		for i: int in count:
			var g: Guest = Guest.new()
			g.id = next_id
			next_id += 1
			g.cash = 100000
			by_id[g.id] = g
			ids.append(g.id)
			out.append(g.id)
		return out

	func tick(_park: Park) -> void:
		pass

	func tick_arrivals(_park: Park) -> void:
		pass

	func end_day(_park: Park) -> void:
		pass

	func board(park: Park, guest_id: int, ride: Ride) -> bool:
		boarded.append(guest_id)
		if ride.price > 0:
			park.finance.add(park, "L11", ride.price, ride.id)
		return true

	func alight(park: Park, guest_id: int, _ride: Ride, _station: int = 0) -> void:
		alighted.append(guest_id)
		alight_ticks.append(park.clock.tick)

	func help_off(_park: Park, guest_id: int, _ride: Ride, thought: String = "", _station: int = 0) -> void:
		helped.append(guest_id)
		if thought != "":
			thoughts.append(thought)

	func queue_moved(_park: Park, _guest_id: int, _place: Vector3) -> void:
		pass

	func queue_dismissed(_park: Park, guest_id: int) -> void:
		dismissed.append(guest_id)

	func served(park: Park, guest_id: int, stall: Stall) -> void:
		served_count += 1
		var g: Guest = guest(guest_id)
		if g != null and stall.price > 0:
			g.spent += stall.price
			park.finance.add(park, "L12" if stall.def.kind == "food" else "L13", stall.price, stall.id)

	func think(_park: Park, _guest: Guest, thought_id: String, _subject: int) -> void:
		thoughts.append(thought_id)

	# The fake guests keep no state: any guest it made counts as aboard or in
	# line wherever the ride store put it.
	func rides_on(guest_id: int, _ride_id: int) -> bool:
		return by_id.has(guest_id)

	func queues_for(guest_id: int, _ride_id: int) -> bool:
		return by_id.has(guest_id)


## A circuit whose one train is away for lap_ticks after each dispatch, and
## whose test passes after test_ticks with fixed ratings.
class FakeTrack extends TrackRide:
	var lap_ticks: int = 1000
	var test_ticks: int = 20
	var fail_test: bool = false
	var _away: int = -1
	var _test_left: int = -1
	var _returned: bool = false

	func is_circuit_complete() -> bool:
		return true

	func step() -> void:
		_returned = false
		if _test_left > 0:
			_test_left -= 1
			if _test_left == 0:
				if fail_test:
					test_state = TestState.FAILED
					hazard = Hazard.STALLED
					hazard_segment = 4
				else:
					test_state = TestState.PASSED
					excitement = 550
					intensity = 620
					nausea = 380
					why = PackedStringArray(["High top speed (25.0 m/s)"])
					measurements = RideMeasurements.new()
					measurements.lap_time = 70.0
		if _away > 0:
			_away -= 1
			if _away == 0:
				_away = -1
				_returned = true

	func reset_trains() -> void:
		_away = -1
		_returned = false

	func start_test() -> void:
		test_state = TestState.RUNNING
		_test_left = test_ticks

	func can_dispatch(_train: int) -> bool:
		return _away < 0

	func dispatch(_train: int) -> void:
		_away = lap_ticks

	func train_in_station() -> int:
		return 0 if _away < 0 else -1

	func has_returned(_train: int) -> bool:
		return _returned

	func seats_per_train() -> int:
		return cars * 4


static func flat_def(id: String, category: String, e: int, i: int, n: int, seats: int, cycle: int, mode: String, d_min: int, d_max: int, d_def: int, cost: int, run: int, size: Vector2i) -> RideDef:
	var d: RideDef = RideDef.new()
	d.id = id
	d.name = id.capitalize()
	d.category = category
	d.kind = "flat"
	d.footprint = size
	d.clearance = 8
	d.build_cost = cost
	d.run_cost = run
	d.excitement = e
	d.intensity = i
	d.nausea = n
	d.seats = seats
	d.cycle_s = cycle
	d.mode = mode
	d.duration_min = d_min
	d.duration_max = d_max
	d.duration_default = d_def
	d.reliability = 97
	d.wear = 2
	d.breakdowns = PackedStringArray(["B2", "B6"])
	return d


## The three Phase 2 flat rides and the looping coaster, with ROSTER numbers.
static func library() -> DefLibrary:
	var lib: DefLibrary = DefLibrary.new()
	lib.rides["carousel"] = flat_def("carousel", "gentle", 160, 40, 20, 30, 100, "timed", 40, 120, 60, 450000, 3000, Vector2i(3, 3))
	lib.rides["spinning_cups"] = flat_def("spinning_cups", "gentle", 200, 240, 320, 24, 100, "power", 40, 120, 60, 400000, 3000, Vector2i(3, 3))
	lib.rides["swinging_ship"] = flat_def("swinging_ship", "thrill", 400, 460, 360, 32, 120, "power", 60, 150, 90, 650000, 5000, Vector2i(7, 3))
	var coaster: RideDef = RideDef.new()
	coaster.id = "looping_coaster"
	coaster.name = "Looping Coaster"
	coaster.category = "coaster"
	coaster.kind = "tracked"
	coaster.run_cost = 7000
	coaster.reliability = 90
	coaster.wear = 3
	coaster.breakdowns = PackedStringArray(["B1", "B2", "B3"])
	coaster.track = {"run_cost_per_car": 1000, "seats_per_car": 4}
	lib.rides["looping_coaster"] = coaster
	lib.stalls["burger_stall"] = stall_def("burger_stall", "food", 120000, 2500, 220, 700, 4, 1)
	lib.stalls["soft_drink_stall"] = stall_def("soft_drink_stall", "drink", 90000, 2000, 60, 360, 4, 1)
	lib.stalls["restroom"] = stall_def("restroom", "restroom", 120000, 5000, 0, 0, 10, 4)
	return lib


static func stall_def(id: String, kind: String, cost: int, run: int, stock: int, price: int, serve: int, places: int) -> StallDef:
	var d: StallDef = StallDef.new()
	d.id = id
	d.name = id.capitalize()
	d.kind = kind
	d.build_cost = cost
	d.run_cost = run
	d.stock_cost = stock
	d.base_price = price
	d.serve_s = serve
	d.places = places
	return d


## A 32 by 32 park, flat at 10, all owned, $50,000 booked as opening cash.
static func park(seed_value: int = 7) -> Park:
	var p: Park = Park.new(library(), seed_value)
	p.world.setup(32, 32, 10)
	p.world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	p.guests = FakeGuests.new()
	p.finance.opening_cash = 5000000
	p.finance.add(p, "L01", 5000000)
	return p


## Lays pieces in order and links them. Returns the node ids.
static func lay(p: Park, tiles: Array, kind: int) -> PackedInt32Array:
	var order: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in tiles:
		order.append(p.world.add_path(t, 10, -1, kind, "paved").id)
	p.world.link_paths(order)
	return order


## A carousel at (10, 10) with its entrance at (11, 13) facing south onto a
## three tile queue (11, 14) to (11, 16) and a path from (11, 17), and its exit
## at (13, 11) facing east onto a path. Returns the ride.
static func connected_carousel(p: Park) -> Ride:
	var id: int = int(p.execute(RideArea.ride_place("carousel", 10, 10, 0)).data["id"])
	lay(p, [Vector2i(11, 14), Vector2i(11, 15), Vector2i(11, 16)], PathNode.KIND_QUEUE)
	lay(p, [Vector2i(11, 17), Vector2i(12, 17), Vector2i(14, 11), Vector2i(15, 11)], PathNode.KIND_PATH)
	p.execute(RideArea.ride_gate(id, "entrance", 11, 13, 2))
	p.execute(RideArea.ride_gate(id, "exit", 13, 11, 1))
	return p.rides.ride(id)


## Ticks until the condition holds or the limit passes. Returns ticks run.
static func run_until(p: Park, condition: Callable, limit: int) -> int:
	var n: int = 0
	while n < limit and not bool(condition.call()):
		p.tick()
		n += 1
	return n
