# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guests with real rides and stalls: choice, price refusal, queues, riding,
## paying, eating (DESIGN 7.8 to 7.11, 9.4, 11).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## A carousel east of the main path, entrance and exit onto the cross path.
func _carousel(park: Park) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, "placed: %s" % placed.error)
	if not placed.ok:
		return null
	var id: int = int(placed.data["id"])
	assert_true(park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2)).ok, "exit")
	var opened: CommandResult = park.execute(RideArea.ride_open(id))
	assert_true(opened.ok, "opened: %s" % opened.error)
	return park.rides.ride(id)


func _guest_for_rides(park: Park) -> Guest:
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.intensity_low = 0
	g.intensity_high = 600
	g.max_visit_s = 100000
	g.hunger = 0
	g.thirst = 0
	g.restroom = 0
	return g


func _had(g: Guest, thought_id: String) -> bool:
	for t: Dictionary in g.thoughts:
		if t["id"] == thought_id:
			return true
	return false


func test_guest_chooses_queues_rides_and_pays() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
	var g: Guest = _guest_for_rides(park)
	var cash: int = g.cash
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal, Guest.Goal.RIDE, "picked the carousel")
	assert_eq(g.goal_id, ride.id)
	var rode: bool = false
	for i: int in 6000:
		park.tick()
		if g.rides_ridden.get(ride.id, 0) > 0:
			rode = true
			break
	assert_true(rode, "rode it")
	assert_eq(g.cash, cash - ride.price, "paid at boarding")
	assert_eq(park.finance.source_total("L11", ride.id, 0), ride.price, "ride tickets ledger")
	assert_true(_had(g, "T01") or _had(g, "T02") or _had(g, "T03"), "ride exit thought")
	assert_eq(g.node, ride.exit_node, "out by the exit")


func test_price_too_high_is_refused_with_t07() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	assert_true(park.execute(RideArea.ride_set(ride.id, "price", 4000)).ok, "price set")
	Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
	var g: Guest = _guest_for_rides(park)
	park.guests._set_goal(g, Guest.Goal.RIDE, ride.id, ride.join_node, 2, park.clock.tick)
	for i: int in 1000:
		park.tick()
		if _had(g, "T07"):
			break
	assert_true(_had(g, "T07"), "refused for price")
	assert_eq(g.rides_ridden.get(ride.id, 0), 0)
	assert_false(ride.queue.has(g.id))


func test_closing_the_ride_empties_the_queue_with_t12() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var g: Guest = _guest_for_rides(park)
	g.state = Guest.State.QUEUING
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride.id
	ride.queue.append(g.id)
	park.execute(RideArea.ride_close(ride.id))
	assert_ne(g.state, Guest.State.QUEUING)
	assert_true(_had(g, "T12"))


func test_impatient_guest_leaves_the_queue() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var g: Guest = _guest_for_rides(park)
	g.state = Guest.State.QUEUING
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride.id
	g.patience_s = 10
	g.queue_start_tick = 0
	ride.queue.append(g.id)
	var happy: int = g.happiness
	park.clock.tick = 16 * 20
	park.guests._second(park, g, park.clock.tick)
	assert_true(_had(g, "T11"), "over patience")
	assert_true(_had(g, "T10"), "over 1.5 x patience")
	assert_false(ride.queue.has(g.id))
	assert_true(g.happiness <= happy - 60000)


func test_hungry_guest_buys_food_and_eats_it() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.stall_place("burger_stall", 11, 13, 1))
	assert_true(placed.ok, "stall placed: %s" % placed.error)
	if not placed.ok:
		return
	var stall: Stall = park.stalls.stall(int(placed.data["id"]))
	park.stalls.tick(park)
	assert_ne(stall.node, 0, "faces the path")
	Fixture.build_fields(park, [stall.node, park.world.gate_node])
	var g: Guest = _guest_for_rides(park)
	g.hunger = 750000
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal, Guest.Goal.STALL)
	for i: int in 2000:
		park.tick()
		if g.holding != "":
			break
	assert_eq(g.holding, "burger_stall")
	assert_eq(park.finance.source_total("L12", stall.id, 0), stall.price, "food sales")
	var hunger: int = g.hunger
	# Done at its first update after the 20 s.
	Fixture.run(park, 20 * 20 + GuestStore.UPDATE_TICKS)
	assert_eq(g.holding, "", "eaten after 20 s")
	assert_true(g.hunger < hunger - 400000, "burger fixes hunger")
	assert_true(g.container or park.world.paths.node(g.node) != null, "has a wrapper or has dropped it")


func test_full_restroom_need_is_fixed() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.stall_place("restroom", 13, 16, 3))
	assert_true(placed.ok, "restroom placed: %s" % placed.error)
	if not placed.ok:
		return
	var stall: Stall = park.stalls.stall(int(placed.data["id"]))
	park.stalls.tick(park)
	Fixture.build_fields(park, [stall.node, park.world.gate_node])
	var g: Guest = _guest_for_rides(park)
	g.restroom = 800000
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal_id, stall.id)
	for i: int in 2000:
		park.tick()
		if g.restroom < 100000:
			break
	assert_true(g.restroom < 100000, "restroom used")
