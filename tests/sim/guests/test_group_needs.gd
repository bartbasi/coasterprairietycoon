# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A group buys only what its members need (DESIGN 7.18): only a member who
## needs it goes to the counter, with free hands; a leader who finds the price
## too high remembers that as a guest alone does; and the group does not walk
## back to the same stall or ride at once. Found by the lead in s05 seed 2,
## where one member bought sodas over and over for a leader who would not.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND
const K: int = GuestStore.K


func _park(seed_value: int = 7) -> Park:
	var park: Park = Fixture.make_park(seed_value)
	var def: ScenarioDef = ScenarioDef.new()
	def.groups = true
	park.scenario.def = def
	return park


## A group made by hand, leader first; nobody hungry, thirsty or in need.
func _group(park: Park, ages: Array, tile: Vector2i = Vector2i(12, 14)) -> Array[Guest]:
	var out: Array[Guest] = []
	var list: PackedInt32Array = PackedInt32Array()
	for age: int in ages:
		var g: Guest = Fixture.guest_on(park, tile)
		g.age_band = age
		g.intensity_low = 0
		g.intensity_high = 600
		g.max_visit_s = 100000
		g.hunger = 0
		g.thirst = 0
		g.restroom = 0
		g.patience_s = 400
		if age == GuestGroups.AGE_CHILD:
			g.cash = 0
		out.append(g)
		list.append(g.id)
	for g: Guest in out:
		g.group_id = list[0]
		if g != out[0]:
			g.follow = list[0]
			g.wake_tick = -1
	park.guests.groups.members[list[0]] = list
	park.guests.groups.sync(park.guests, park, out[0], park.clock.tick)
	return out


## A drink stall facing the cross path west of the main path.
func _drinks(park: Park) -> Stall:
	var placed: CommandResult = park.execute(RideArea.stall_place("soft_drink_stall", 11, 13, 1))
	assert_true(placed.ok, "stall: %s" % placed.error)
	if not placed.ok:
		return null
	var stall: Stall = park.stalls.stall(int(placed.data["id"]))
	Fixture.build_fields(park, [stall.node, park.world.gate_node])
	return stall


func _thought_count(g: Guest, id: String) -> int:
	var n: int = 0
	for t: Dictionary in g.thoughts:
		if t["id"] == id:
			n += 1
	return n


func test_the_soda_loop_the_lead_found() -> void:
	# A thirsty leader who finds the drinks too dear, a rich adult and a child
	# who need nothing: nobody buys, and the leader stays away for a while.
	var park: Park = _park()
	var stall: Stall = _drinks(park)
	if stall == null:
		return
	stall.price = park.stalls.fair_price(park, stall) * 150 / 100
	var family: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	family[0].thirst = 800 * K
	family[0].price_tolerance = 110
	family[1].price_tolerance = 300
	family[1].cash = 50000
	var cash: int = family[1].cash
	park.guests._decide(park, family[0], park.clock.tick)
	assert_eq(family[0].goal, Guest.Goal.STALL, "the leader heads for the drinks")
	var visits: int = 0
	var was: bool = false
	for i: int in 3000:
		park.tick()
		var using: bool = family[1].state == Guest.State.USING or family[2].state == Guest.State.USING
		if using and not was:
			visits += 1
		was = using
	assert_eq(visits, 0, "nobody who needs nothing goes to the counter")
	assert_eq(family[1].cash, cash, "and nobody pays for needless drinks")
	assert_eq(family[2].holding, "")
	assert_true(_thought_count(family[0], "T30") >= 1, "the leader said it is too dear")
	assert_true(_thought_count(family[0], "T30") <= 2, "and did not walk back at once")


func test_only_members_who_need_it_buy() -> void:
	var park: Park = _park()
	var stall: Stall = _drinks(park)
	if stall == null:
		return
	var family: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD], Vector2i(12, 13))
	family[0].thirst = 800 * K
	family[2].thirst = 600 * K
	family[1].thirst = 100 * K
	family[0].goal = Guest.Goal.STALL
	family[0].goal_id = stall.id
	park.guests.groups.at_stall(park.guests, park, family[0], stall, park.clock.tick)
	assert_eq(family[0].state, Guest.State.USING, "the thirsty leader buys")
	assert_eq(family[2].state, Guest.State.USING, "so does the thirsty child")
	assert_ne(family[1].state, Guest.State.USING, "the one who is not thirsty does not")


func test_a_member_with_full_hands_does_not_buy() -> void:
	var park: Park = _park()
	var stall: Stall = _drinks(park)
	if stall == null:
		return
	var pair: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT], Vector2i(12, 13))
	pair[0].thirst = 800 * K
	pair[1].thirst = 800 * K
	pair[1].holding = "soft_drink_stall"
	pair[1].eat_end_tick = park.clock.tick + 20 * SECOND
	pair[0].goal = Guest.Goal.STALL
	pair[0].goal_id = stall.id
	park.guests.groups.at_stall(park.guests, park, pair[0], stall, park.clock.tick)
	assert_eq(pair[0].state, Guest.State.USING)
	assert_ne(pair[1].state, Guest.State.USING, "a drink in hand already")


func test_a_leader_who_finds_a_ride_too_dear_remembers_it() -> void:
	var park: Park = _park()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok)
	if not placed.ok:
		return
	var id: int = int(placed.data["id"])
	park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2))
	park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2))
	park.execute(RideArea.ride_open(id))
	var ride: Ride = park.rides.ride(id)
	ride.intensity = 400
	ride.nausea = 100
	Fixture.build_fields(park, [ride.join_node, ride.exit_node, park.world.gate_node])
	ride.price = park.rides.fair_price(park, ride) * 150 / 100
	var pair: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT], Vector2i(12, 13))
	pair[0].price_tolerance = 120
	pair[1].price_tolerance = 300
	pair[0].goal = Guest.Goal.RIDE
	pair[0].goal_id = ride.id
	pair[0].goal_node = ride.join_node
	park.guests.groups.at_ride(park.guests, park, pair[0], ride, park.clock.tick)
	assert_eq(pair[1].state, Guest.State.QUEUING, "the other rides")
	assert_true(park.guests._refused_lately(pair[0], Guest.Goal.RIDE, ride.id, park.clock.tick), "the leader remembers the price")
	assert_eq(_thought_count(pair[0], "T07"), 1)


func test_the_group_values_a_ride_by_what_its_riders_have_ridden() -> void:
	var park: Park = _park()
	var pair: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT])
	pair[0].intensity_high = 300
	var ride: Ride = Ride.new()
	ride.id = 9
	ride.intensity = 400
	pair[1].rides_ridden[9] = 3
	var store: GuestStore = park.guests
	store.groups.begin_choice(store, pair[0])
	assert_true(store.groups.choice.fit(400, 100, ride) > 0, "the second one would ride")
	assert_eq(store.groups.choice.ridden(9), 3, "and has ridden it three times")


## Over three months of the all-parks bot nobody is served at a stall while
## already holding food or a drink.
func _no_buying_with_full_hands(scenario: String, seed_value: int) -> void:
	SaveStore.use_dev_folder("sim_group_needs_test")
	var park: Park = ParkSetup.new_park(seed_value, scenario)
	var bot: RefCounted = PlayBot.new()
	bot.park_seed = seed_value
	var bad: PackedStringArray = PackedStringArray()
	var served: int = 0
	for tick: int in 3 * SimClock.TICKS_PER_MONTH:
		# The stalls step before the guests: whoever is served in this tick
		# is served with the hands it has now.
		var now: int = park.clock.tick
		for sid: int in park.stalls.ids:
			var s: Stall = park.stalls.stall(sid)
			if s.def.kind != "food" and s.def.kind != "drink":
				continue
			for i: int in s.serving.size():
				if s.serve_end[i] > now:
					continue
				served += 1
				var g: Guest = park.guests.guest(s.serving[i])
				if g != null and g.holding != "" and bad.size() < 5:
					bad.append("tick %d guest %d holds %s at %s" % [now, g.id, g.holding, s.def.id])
		bot.run(park, 1)
	assert_true(served > 50, "%s: guests bought food and drink (%d)" % [scenario, served])
	assert_eq(bad, PackedStringArray(), "%s: nobody buys with full hands" % scenario)


func test_nobody_buys_with_full_hands_in_old_gristmill_fair() -> void:
	_no_buying_with_full_hands("s05_old_gristmill_fair", 2)


func test_nobody_buys_with_full_hands_in_sunken_garden_works() -> void:
	_no_buying_with_full_hands("s14_sunken_garden_works", 3)
