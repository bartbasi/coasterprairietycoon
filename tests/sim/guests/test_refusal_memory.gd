# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A guest remembers a few refusals for a while, so two stalls it refuses at
## one path piece do not turn it back and forth every tick (QA 2026-12-23
## finding 5).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _had(g: Guest, thought_id: String) -> bool:
	for t: Dictionary in g.thoughts:
		if t["id"] == thought_id:
			return true
	return false


func _stall(park: Park, def_id: String, tile: Vector2i, rot: int, price: int) -> Stall:
	var placed: CommandResult = park.execute(RideArea.stall_place(def_id, tile.x, tile.y, rot))
	assert_true(placed.ok, "stall placed: %s" % placed.error)
	if not placed.ok:
		return null
	var id: int = int(placed.data["id"])
	assert_true(park.execute(RideArea.stall_price(id, price)).ok, "price set")
	return park.stalls.stall(id)


## Two soft drink stalls facing the main path piece at (12, 13), both priced
## far above what a guest accepts, and a thirsty guest next to them.
func _two_dear_stalls(park: Park) -> Array[Stall]:
	var a: Stall = _stall(park, "soft_drink_stall", Vector2i(11, 13), 1, 2000)
	var b: Stall = _stall(park, "soft_drink_stall", Vector2i(13, 13), 3, 2000)
	park.stalls.tick(park)
	var out: Array[Stall] = []
	if a == null or b == null:
		return out
	assert_ne(a.node, 0, "a faces the path")
	assert_eq(a.node, b.node, "both face one piece")
	out.append(a)
	out.append(b)
	return out


func _thirsty(park: Park) -> Guest:
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.max_visit_s = 100000
	g.thirst = 800000
	g.hunger = 0
	g.restroom = 0
	g.cash = 100000
	return g


func test_two_dear_stalls_at_one_piece_do_not_turn_the_guest_back_and_forth() -> void:
	var park: Park = Fixture.make_park()
	var stalls: Array[Stall] = _two_dear_stalls(park)
	if stalls.size() != 2:
		return
	Fixture.build_fields(park, [stalls[0].node, park.world.gate_node])
	var g: Guest = _thirsty(park)
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal, Guest.Goal.STALL, "heads for a drink")
	var flips: int = 0
	var last: int = g.goal_id
	for i: int in 1200:
		park.tick()
		if g.goal == Guest.Goal.STALL and g.goal_id != last:
			flips += 1
			last = g.goal_id
	assert_true(flips <= 2, "turned between the stalls %d times" % flips)
	assert_true(_had(g, "T30"), "keeps the thought about the price")
	var now: int = park.clock.tick
	assert_true(park.guests._refused_lately(g, Guest.Goal.STALL, stalls[0].id, now), "remembers the first")
	assert_true(park.guests._refused_lately(g, Guest.Goal.STALL, stalls[1].id, now), "remembers the second")
	assert_ne(g.state, Guest.State.USING, "in neither line")


func test_a_refusal_is_forgotten_after_a_while() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = _thirsty(park)
	park.guests._note_refusal(g, Guest.Goal.STALL, 5, 100, true)
	assert_true(park.guests._refused_lately(g, Guest.Goal.STALL, 5, 100 + GuestStore.REFUSAL_TICKS - 1))
	assert_false(park.guests._refused_lately(g, Guest.Goal.STALL, 5, 100 + GuestStore.REFUSAL_TICKS), "forgotten")
	assert_false(park.guests._refused_lately(g, Guest.Goal.RIDE, 5, 101), "a ride with the same id is another goal")


func test_only_a_few_refusals_are_kept() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = _thirsty(park)
	for id: int in range(1, GuestStore.REFUSALS_KEPT + 3):
		park.guests._note_refusal(g, Guest.Goal.RIDE, id, 10 + id, true)
	assert_eq(g.refusals.size(), GuestStore.REFUSALS_KEPT * 3)
	assert_false(park.guests._refused_lately(g, Guest.Goal.RIDE, 1, 20), "the oldest went first")
	assert_true(park.guests._refused_lately(g, Guest.Goal.RIDE, GuestStore.REFUSALS_KEPT + 2, 20))
	# The same goal again moves to the newest place, it is not kept twice.
	park.guests._note_refusal(g, Guest.Goal.RIDE, GuestStore.REFUSALS_KEPT + 2, 30, true)
	assert_eq(g.refusals.size(), GuestStore.REFUSALS_KEPT * 3)


func test_refusals_are_saved_and_older_saves_load_none() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = _thirsty(park)
	park.guests._note_refusal(g, Guest.Goal.STALL, 7, 50, true)
	park.guests._note_refusal(g, Guest.Goal.RIDE, 3, 60, true)
	var data: Dictionary = JSON.parse_string(JSON.stringify(park.guests.to_dict()))
	var copy: GuestStore = GuestStore.new()
	assert_true(copy.from_dict(park, data), "loads")
	assert_eq(Array(copy.guest(g.id).refusals), Array(g.refusals), "the same refusals")
	# An older save has no list; a damaged one is dropped.
	var guest_data: Dictionary = (data["guests"] as Array)[0]
	guest_data.erase("refusals")
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.guest(g.id).refusals.size(), 0, "older save: none")
	guest_data["refusals"] = [2, 7]
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.guest(g.id).refusals.size(), 0, "not whole triples: none")
	guest_data["refusals"] = [2, 7, -5]
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.guest(g.id).refusals.size(), 0, "a bad tick: none")
	guest_data["refusals"] = [2, 7, 1.5]
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.guest(g.id).refusals.size(), 0, "not a whole number: none")


## A carousel east of the main path, entrance and exit onto the cross path.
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


func _rider(park: Park, tile: Vector2i) -> Guest:
	var g: Guest = Fixture.guest_on(park, tile)
	g.intensity_low = 0
	g.intensity_high = 600
	g.max_visit_s = 100000
	g.hunger = 0
	g.thirst = 0
	g.restroom = 0
	return g


func test_a_ride_that_was_closed_is_chosen_again_once_it_opens() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
	# One guest finds it closed at the entrance, one is sent out of its line.
	var at_gate: Guest = _rider(park, Vector2i(12, 14))
	var in_line: Guest = _rider(park, Vector2i(12, 14))
	in_line.state = Guest.State.QUEUING
	in_line.goal = Guest.Goal.RIDE
	in_line.goal_id = ride.id
	ride.queue.append(in_line.id)
	assert_true(park.execute(RideArea.ride_close(ride.id)).ok, "closed")
	at_gate.goal = Guest.Goal.RIDE
	at_gate.goal_id = ride.id
	park.guests._at_ride(park, at_gate, park.clock.tick)
	assert_true(_had(at_gate, "T12"), "found it closed")
	assert_true(park.execute(RideArea.ride_open(ride.id)).ok, "open again")
	park.clock.tick += 20
	for g: Guest in [at_gate, in_line]:
		assert_false(park.guests._refused_lately(g, Guest.Goal.RIDE, ride.id, park.clock.tick), "not held against the ride")
		park.guests._decide(park, g, park.clock.tick)
		assert_eq(g.goal, Guest.Goal.RIDE, "goes for it again")
		assert_eq(g.goal_id, ride.id)


func test_a_ride_refused_for_its_price_is_remembered() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	assert_true(park.execute(RideArea.ride_set(ride.id, "price", 4000)).ok, "price set")
	var g: Guest = _rider(park, Vector2i(12, 14))
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride.id
	# Where it walked to: the ride's line (a guest anywhere else chooses again).
	g.goal_node = ride.join_node
	park.guests._at_ride(park, g, park.clock.tick)
	assert_true(_had(g, "T07"), "too dear")
	assert_true(park.guests._refused_lately(g, Guest.Goal.RIDE, ride.id, park.clock.tick + 20), "remembered")


func test_a_guest_walking_to_a_demolished_ride_chooses_again() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
	var g: Guest = _rider(park, Vector2i(12, 19))
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal, Guest.Goal.RIDE, "walks to the carousel")
	var id: int = ride.id
	assert_true(park.execute(RideArea.ride_close(id)).ok, "closed")
	assert_true(park.execute(RideArea.ride_demolish(id)).ok, "demolished")
	assert_null(park.rides.ride(id), "gone")
	Fixture.run(park, 11 * 20)
	assert_false(g.goal == Guest.Goal.RIDE and g.goal_id == id, "noticed within the 10 s check")
