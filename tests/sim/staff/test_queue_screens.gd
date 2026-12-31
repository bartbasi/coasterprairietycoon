# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Queue screens: unhappy guests in a line may break them, and handymen repair
## them like any path item (DESIGN 7.16, 11.7, 12.2).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## The fixture park with a carousel and a four tile line from the main path
## to its entrance, and a working queue screen on the line tile (15, 8).
## Returns [park, ride id, screen node].
func _setup() -> Array:
	var park: Park = Fixture.make_park()
	park.staff.vandalism = true
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 14, 3, 0))
	assert_true(placed.ok, "carousel: %s" % placed.error)
	var ride: int = int(placed.data.get("id", 0))
	assert_true(park.execute(RideArea.ride_gate(ride, "entrance", 15, 6, 2)).ok, "entrance")
	var tiles: Array = [[15, 7, 0, -1], [15, 8, 0, -1], [14, 8, 0, -1], [13, 8, 0, -1]]
	assert_true(park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved")).ok, "queue")
	var node: int = Fixture.node_at(park, Vector2i(15, 8))
	var item: CommandResult = park.execute(WorldArea.item_place(node, 1, "queue_screen"))
	assert_true(item.ok, "screen: %s" % item.error)
	park.rides.refresh_links(park, park.rides.ride(ride))
	assert_eq(park.rides.ride(ride).queue_nodes.size(), 4, "the line reaches the entrance")
	return [park, ride, node]


## A guest standing in the line at the screen's tile.
func _queuer(park: Park, ride: int, node: int) -> Guest:
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 8))
	g.state = Guest.State.QUEUING
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride
	g.seg_a = park.world.paths.node(node).center()
	g.seg_b = g.seg_a
	g.patience_s = 100000
	return g


func test_a_handyman_repairs_a_broken_queue_screen() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	var node: int = s[2]
	assert_true(park.world.break_item(node, 1))
	var cash: int = park.finance.cash
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	assert_true(hired.ok)
	cash -= StaffStore.HIRE_FEE
	var m: StaffMember = park.staff.member(int(hired.data["id"]))
	for i: int in 6000:
		park.tick()
		if not park.world.item_broken(node, 1):
			break
	assert_false(park.world.item_broken(node, 1), "the screen works again")
	assert_eq(m.jobs_done, 1)
	var cost: int = StaffStore.repair_cost(park.defs.scenery_item("queue_screen"))
	assert_true(cost > 0)
	assert_true(park.finance.cash <= cash - cost, "the repair was paid for")


func test_a_handyman_without_the_repair_duty_leaves_it() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	var node: int = s[2]
	park.world.break_item(node, 1)
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	assert_true(park.execute(StaffArea.staff_duty(int(hired.data["id"]), "repair_items", false)).ok)
	Fixture.run(park, 3000)
	assert_true(park.world.item_broken(node, 1))


func test_an_unhappy_guest_in_line_breaks_the_screen_on_its_tile() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	var node: int = s[2]
	var g: Guest = _queuer(park, s[1], node)
	g.happiness = 200000
	var tries: int = 0
	while not park.world.item_broken(node, 1) and tries < 10000:
		park.guests._vandalism(park, g)
		tries += 1
	assert_true(park.world.item_broken(node, 1), "broken after %d tries" % tries)
	# Its path node is the line's path end, which has nothing to break.
	assert_eq(park.world.paths.node(g.node).kind, PathNode.KIND_PATH)


func test_the_rule_runs_from_the_queuing_guest_update() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	var node: int = s[2]
	var g: Guest = _queuer(park, s[1], node)
	for i: int in 6000:
		g.happiness = 200000
		g.unhappy_s = 0
		g.state = Guest.State.QUEUING
		g.queue_start_tick = park.clock.tick
		g.hunger = 0
		g.thirst = 0
		g.restroom = 0
		g.nausea = 0
		g.energy = 1000000
		park.clock.tick += SimClock.TICKS_PER_SECOND
		park.guests._second(park, g, park.clock.tick)
		if park.world.item_broken(node, 1):
			break
	assert_true(park.world.item_broken(node, 1), "0.2% a second: broken within 6,000 s")


func test_happy_guests_guards_and_no_vandalism_keep_it_whole() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	var node: int = s[2]
	var g: Guest = _queuer(park, s[1], node)
	g.happiness = 250000
	for i: int in 5000:
		park.guests._vandalism(park, g) if g.happiness < GuestStore.VANDAL_BELOW else null
	assert_false(park.world.item_broken(node, 1), "250 or more: no")
	# A guard on the tile deters it.
	g.happiness = 100000
	var hired: CommandResult = park.execute(StaffArea.staff_hire("security"))
	assert_true(hired.ok, hired.error)
	var guard: StaffMember = park.staff.member(int(hired.data["id"]))
	park.staff._set_cover(park, guard, Vector2i(15, 8))
	for i: int in 5000:
		park.guests._vandalism(park, g)
	assert_false(park.world.item_broken(node, 1), "a guard watches the line")
	# Vandalism off: the update never calls the rule.
	park.staff._set_cover(park, guard, Vector2i(-1, -1))
	park.staff.vandalism = false
	for i: int in 3000:
		g.happiness = 100000
		g.unhappy_s = 0
		g.state = Guest.State.QUEUING
		g.queue_start_tick = park.clock.tick
		park.clock.tick += SimClock.TICKS_PER_SECOND
		park.guests._second(park, g, park.clock.tick)
	assert_false(park.world.item_broken(node, 1), "no vandalism in this scenario")
