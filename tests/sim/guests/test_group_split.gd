# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Groups split up at rides (DESIGN 7.18): who rides and who waits, children
## never alone, turns, choosing for most of the group, nobody lost for good,
## and a save made in the middle of a wait.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND
const A: int = GuestGroups.AGE_ADULT
const T: int = GuestGroups.AGE_TEEN
const C: int = GuestGroups.AGE_CHILD


func _park(seed_value: int = 7) -> Park:
	var park: Park = Fixture.make_park(seed_value)
	var def: ScenarioDef = ScenarioDef.new()
	def.groups = true
	park.scenario.def = def
	return park


## A carousel east of the main path, entrance and exit onto the cross path.
func _carousel(park: Park, intensity: int = 400) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, "placed: %s" % placed.error)
	if not placed.ok:
		return null
	var id: int = int(placed.data["id"])
	assert_true(park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2)).ok, "exit")
	assert_true(park.execute(RideArea.ride_open(id)).ok, "opened")
	var ride: Ride = park.rides.ride(id)
	ride.intensity = intensity
	ride.nausea = 100
	Fixture.build_fields(park, [ride.join_node, ride.exit_node, park.world.gate_node])
	return ride


## A group made by hand, leader first; everyone fit, fed and takes up to
## intensity 600.
func _group(park: Park, ages: Array, tile: Vector2i = Vector2i(12, 14)) -> Array[Guest]:
	var out: Array[Guest] = []
	var list: PackedInt32Array = PackedInt32Array()
	for age: int in ages:
		var g: Guest = Fixture.guest_on(park, tile)
		g.age_band = age
		g.intensity_low = 0
		g.intensity_high = 600
		g.nausea_class = 3
		g.max_visit_s = 100000
		g.hunger = 0
		g.thirst = 0
		g.restroom = 0
		g.patience_s = 400
		if age == C:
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


func _until(park: Park, ticks: int, check: Callable) -> bool:
	for i: int in ticks:
		park.tick()
		if check.call():
			return true
	return false


func _in_line(g: Guest) -> bool:
	return g.state == Guest.State.QUEUING or g.state == Guest.State.RIDING


func _together(members: Array[Guest]) -> bool:
	for i: int in range(1, members.size()):
		if members[i].follow != members[0].id or members[i].group_id != members[0].group_id:
			return false
	return members[0].group_id != 0 and members[0].follow == 0


## The members of a group who would ride, by place in the group.
func _riders(park: Park, members: Array[Guest], ride: Ride) -> Array[int]:
	park.guests.groups.begin_choice(park.guests, members[0])
	var ids: PackedInt32Array = park.guests.groups.choice.riders_for(ride)
	var out: Array[int] = []
	for i: int in members.size():
		if ids.has(members[i].id):
			out.append(i)
	return out


# ---------------------------------------------------------------- who rides


func test_the_members_who_like_a_ride_go_and_the_others_wait_at_the_exit() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var pair: Array[Guest] = _group(park, [A, A])
	pair[1].intensity_high = 300
	park.guests._decide(park, pair[0], park.clock.tick)
	assert_eq(pair[0].goal, Guest.Goal.RIDE, "the leader goes for the ride one of them likes")
	assert_true(_until(park, 2000, func() -> bool: return _in_line(pair[0])), "the keen one queues")
	assert_false(_in_line(pair[1]), "the other does not")
	assert_eq(park.guests.groups.meet.get(pair[0].group_id, 0), ride.exit_node, "they meet at the exit")
	assert_true(_until(park, 2000, func() -> bool: return pair[1].group_wait == GuestGroups.WAITING and pair[1].node == ride.exit_node), "it waits at the exit")
	assert_true(_until(park, 4000, func() -> bool: return _together(pair)), "back together after the ride")
	assert_eq(pair[0].rides_ridden.get(ride.id, 0), 1)
	assert_eq(pair[1].rides_ridden.get(ride.id, 0), 0)


func test_a_waiting_member_sits_on_a_bench_by_the_exit() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	park.world.set_item(ride.exit_node, 0, "bench", false, 0, 0)
	var pair: Array[Guest] = _group(park, [A, A])
	pair[1].intensity_high = 300
	park.guests._decide(park, pair[0], park.clock.tick)
	assert_true(_until(park, 3000, func() -> bool: return pair[1].group_wait == GuestGroups.WAITING), "it waits")
	assert_eq(pair[1].state, Guest.State.SITTING, "sitting")


func test_a_child_never_waits_alone() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var family: Array[Guest] = _group(park, [A, A, C])
	family[2].intensity_high = 300
	assert_eq(_riders(park, family, ride), [0] as Array[int], "one grown-up rides, the other stays with the child")
	park.guests._decide(park, family[0], park.clock.tick)
	assert_true(_until(park, 2000, func() -> bool: return _in_line(family[0])), "the first adult queues")
	# The adults may take turns on later rides; one always stays.
	var waits: int = 0
	var together: bool = false
	for i: int in 3000:
		park.tick()
		if family[2].group_wait == GuestGroups.WAITING:
			waits += 1
			assert_false(_in_line(family[0]) and _in_line(family[1]), "an adult is with the child")
		elif waits > 0 and _together(family):
			together = true
	assert_true(waits > 0, "the child waited")
	assert_true(together, "back together")


func test_a_teen_may_stay_with_a_child() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var family: Array[Guest] = _group(park, [A, T, C])
	family[0].intensity_high = 300
	family[2].intensity_high = 300
	assert_eq(_riders(park, family, ride), [1] as Array[int], "the teen rides, the adult stays with the child")
	family[2].intensity_high = 600
	assert_eq(_riders(park, family, ride), [1, 2] as Array[int], "the child rides with the teen")
	family[0].intensity_high = 600
	family[2].intensity_high = 300
	assert_eq(_riders(park, family, ride), [0] as Array[int], "the teen stays with the child")
	family[1].group_turns = 1
	assert_eq(_riders(park, family, ride), [1] as Array[int], "unless it waited out the last ride")


func test_a_child_rides_only_with_a_grown_up_aboard() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var family: Array[Guest] = _group(park, [A, C])
	family[0].intensity_high = 300
	assert_eq(_riders(park, family, ride), [] as Array[int], "no grown-up would ride")
	park.guests._decide(park, family[0], park.clock.tick)
	assert_ne(family[0].goal, Guest.Goal.RIDE, "so the leader chooses something else")
	# Sent to the ride anyway (chosen before a change), it chooses again.
	family[0].intensity_high = 600
	park.guests._decide(park, family[0], park.clock.tick)
	assert_eq(family[0].goal, Guest.Goal.RIDE)
	family[0].intensity_high = 300
	assert_true(_until(park, 2000, func() -> bool: return family[0].goal != Guest.Goal.RIDE), "turned away at the entrance")
	assert_false(_in_line(family[1]), "the child did not queue")


func test_small_riders_stay_off_a_big_ride_with_a_grown_up() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	ride.def.small_riders = false
	var family: Array[Guest] = _group(park, [A, A, C])
	assert_eq(_riders(park, family, ride), [0] as Array[int], "one adult rides")
	var duo: Array[Guest] = _group(park, [A, C])
	assert_eq(_riders(park, duo, ride), [] as Array[int], "a lone adult stays with its child")


# ---------------------------------------------------------------- choosing


func test_the_leader_picks_the_ride_most_members_enjoy() -> void:
	var park: Park = _park()
	var store: GuestStore = park.guests
	var family: Array[Guest] = _group(park, [A, A, C])
	family[0].intensity_high = 900
	family[2].intensity_high = 300
	var gentle: Ride = Ride.new()
	gentle.intensity = 200
	var wild: Ride = Ride.new()
	wild.intensity = 800
	var middle: Ride = Ride.new()
	middle.intensity = 500
	assert_true(store.groups.begin_choice(store, family[0]))
	var choice: GroupChoice = store.groups.choice
	assert_eq(choice.fit(200, 100, gentle), 1000, "everyone rides the gentle one")
	assert_eq(choice.fit(500, 100, middle), 333, "the adults would ride but one stays with the child")
	assert_eq(choice.fit(800, 100, wild), 333, "one adult rides, the other stays with the child")
	assert_eq(choice.fit(950, 100, wild), 0, "no grown-up takes it")
	assert_eq(choice.fit(200, 999, gentle), 0, "too sickening for every member")


func test_a_member_who_waited_has_a_bigger_say() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var store: GuestStore = park.guests
	var pair: Array[Guest] = _group(park, [A, A])
	pair[1].intensity_high = 300
	park.guests._decide(park, pair[0], park.clock.tick)
	assert_true(_until(park, 2000, func() -> bool: return _in_line(pair[0])), "the keen one queues")
	assert_eq(pair[1].group_turns, 1, "the one who waits has one turn owed")
	assert_eq(pair[0].group_turns, 0)
	store.groups.begin_choice(store, pair[0])
	assert_eq(store.groups.choice.fit(400, 100, ride), 250, "its wish now weighs three times")
	assert_eq(store.groups.choice.fit(200, 100, ride), 1000)
	var data: Dictionary = JSON.parse_string(JSON.stringify(store.to_dict()))
	var copy: GuestStore = GuestStore.new()
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.guest(pair[1].id).group_turns, 1, "saved")
	assert_eq(copy.guest(pair[0].id).group_turns, 0)
	for d: Dictionary in data["guests"]:
		if int(d["id"]) == pair[1].id:
			d["group_turns"] = 99
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.guest(pair[1].id).group_turns, 0, "a far value is refused")


func test_turns_even_out_over_a_visit() -> void:
	# Two rides, each liked by one of a couple: over a visit both get rides.
	var park: Park = _park()
	var calm: Ride = _carousel(park, 200)
	if calm == null:
		return
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 9, 15, 0))
	assert_true(placed.ok, "second ride: %s" % placed.error)
	if not placed.ok:
		return
	var id: int = int(placed.data["id"])
	park.execute(RideArea.ride_gate(id, "entrance", 9, 14, 0))
	park.execute(RideArea.ride_gate(id, "exit", 10, 14, 0))
	park.execute(RideArea.ride_open(id))
	var wild: Ride = park.rides.ride(id)
	if wild.state != Ride.State.OPEN:
		return
	wild.intensity = 550
	wild.nausea = 100
	Fixture.build_fields(park, [calm.join_node, calm.exit_node, wild.join_node, wild.exit_node, park.world.gate_node])
	var pair: Array[Guest] = _group(park, [A, A])
	pair[0].intensity_low = 500
	pair[1].intensity_high = 300
	Fixture.run(park, 20 * 60 * SECOND)
	var keen: int = pair[0].rides_ridden.get(wild.id, 0)
	assert_true(keen > 0, "the keen one rode the wild ride: %d" % keen)
	assert_true(pair[1].rides_ridden.get(calm.id, 0) > 0, "the calm one rode too")


# ---------------------------------------------------------------- nobody lost


func test_the_wait_lasts_while_a_member_is_aboard() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var store: GuestStore = park.guests
	var pair: Array[Guest] = _group(park, [T, T])
	pair[1].follow = 0
	pair[1].group_wait = GuestGroups.APART
	pair[1].state = Guest.State.QUEUING
	pair[1].goal = Guest.Goal.RIDE
	pair[1].goal_id = ride.id
	pair[1].state_tick = park.clock.tick
	pair[1].wake_tick = -1
	store._crowd_clear(pair[1])
	store._decide(park, pair[0], park.clock.tick)
	assert_eq(pair[0].group_wait, GuestGroups.WAITING)
	Fixture.run(park, (GuestGroups.WAIT_LIMIT_S + 30) * SECOND)
	assert_eq(pair[0].group_wait, GuestGroups.WAITING, "still waiting while the other is in line")
	assert_eq(pair[1].group_id, pair[0].group_id, "nobody is let go")
	# It comes out of the line and walks back.
	pair[1].state = Guest.State.WANDERING
	pair[1].goal = Guest.Goal.NONE
	store._decide(park, pair[1], park.clock.tick)
	assert_true(_until(park, 3000, func() -> bool: return _together(pair)), "together again")


func test_a_member_stuck_on_its_way_back_is_met_where_it_stands() -> void:
	var park: Park = _park()
	var store: GuestStore = park.guests
	var pair: Array[Guest] = _group(park, [T, T])
	var far: int = Fixture.node_at(park, Vector2i(12, 9))
	pair[1].follow = 0
	pair[1].group_wait = GuestGroups.APART
	store._place_at(park, pair[1], park.world.paths.node(far), park.clock.tick)
	store.groups.meet[pair[0].group_id] = pair[0].node
	store._decide(park, pair[0], park.clock.tick)
	assert_eq(pair[0].group_wait, GuestGroups.WAITING)
	store.groups.give_up(store, park, pair[0].group_id, park.clock.tick)
	assert_eq(store.groups.meet.get(pair[0].group_id, 0), far, "they meet where it stands")
	assert_eq(pair[1].group_id, pair[0].group_id, "still in the group")
	assert_true(_until(park, 3000, func() -> bool: return _together(pair)), "together again")


func test_a_member_who_cannot_reach_the_others_meets_them_at_the_gate() -> void:
	var park: Park = _park()
	var store: GuestStore = park.guests
	var trio: Array[Guest] = _group(park, [T, T, T])
	var island: PathNode = park.world.add_path(Vector2i(2, 2), 0, -1, PathNode.KIND_PATH, "paved")
	Fixture.build_fields(park, [island.id])
	for m: Guest in trio:
		m.follow = 0
		m.group_wait = GuestGroups.APART
	store.groups.meet[trio[0].group_id] = island.id
	store._decide(park, trio[2], park.clock.tick)
	assert_eq(store.groups.meet.get(trio[0].group_id, 0), park.world.gate_node, "they meet at the gate")
	assert_eq(store.groups.members_of(trio[0].group_id).size(), 3, "nobody goes on alone")
	store._decide(park, trio[0], park.clock.tick)
	store._decide(park, trio[1], park.clock.tick)
	assert_true(_until(park, 6000, func() -> bool: return _together(trio)), "together again")


func test_nobody_is_lost_when_the_ride_breaks_down() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var pair: Array[Guest] = _group(park, [A, A])
	pair[1].intensity_high = 300
	park.guests._decide(park, pair[0], park.clock.tick)
	assert_true(_until(park, 3000, func() -> bool: return pair[0].state == Guest.State.RIDING), "it rides")
	assert_true(park.rides.break_now(park, ride), "broke")
	# No mechanic in this park: the rider waits until the ride lets it off
	# (GuestStore.RIDING_LIMIT), and the other waits for it the whole time.
	var ok: bool = _until(park, 25 * 60 * SECOND, func() -> bool: return _together(pair))
	assert_true(ok, "together again after the breakdown: states %d %d, ride state %d" % [pair[0].state, pair[1].state, ride.state])


func test_nobody_is_lost_when_the_exit_is_cut() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var pair: Array[Guest] = _group(park, [A, A])
	pair[1].intensity_high = 300
	park.guests._decide(park, pair[0], park.clock.tick)
	assert_true(_until(park, 3000, func() -> bool: return pair[0].state == Guest.State.RIDING), "it rides")
	# The path from the exit back to the park is taken up while it rides.
	park.world.remove_path(Fixture.node_at(park, Vector2i(14, 14)))
	assert_true(_until(park, 20 * 60 * SECOND, func() -> bool: return _together(pair) or not pair[0].inside), "together again after the exit was cut")
	assert_eq(pair[1].group_id, pair[0].group_id, "still one group")


# ---------------------------------------------------------------- saves


func test_a_park_saved_in_the_middle_of_a_wait_goes_on_the_same() -> void:
	var park: Park = _park(13)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var family: Array[Guest] = _group(park, [A, A, C])
	family[2].intensity_high = 300
	park.guests._decide(park, family[0], park.clock.tick)
	assert_true(_until(park, 3000, func() -> bool: return family[2].group_wait == GuestGroups.WAITING), "the child waits")
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var copy: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(copy, "loaded: %s" % SaveStore.last_error)
	if copy == null:
		return
	copy.scenario.def = park.scenario.def
	assert_eq(JSON.stringify(SaveStore.park_to_dict(copy), "", true, true), text, "the same after loading")
	for i: int in 3000:
		park.tick()
		copy.tick()
	assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(park), "the same after running on")
	assert_true(_together(family) or _until(park, 3000, func() -> bool: return _together(family)), "and together again")


# ---------------------------------------------------------------- prices


func test_a_member_who_finds_the_ride_too_dear_waits() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	ride.price = park.rides.fair_price(park, ride) * 150 / 100
	var pair: Array[Guest] = _group(park, [A, A])
	pair[0].price_tolerance = 200
	pair[1].price_tolerance = 120
	var cash: int = pair[1].cash
	park.guests._decide(park, pair[0], park.clock.tick)
	assert_eq(pair[0].goal, Guest.Goal.RIDE)
	assert_true(_until(park, 2000, func() -> bool: return _in_line(pair[0])), "the one who finds it fair queues")
	assert_false(_in_line(pair[1]), "the other waits")
	assert_true(_until(park, 4000, func() -> bool: return _together(pair)), "back together")
	assert_eq(pair[1].cash, cash, "and kept its money")


func test_a_family_short_of_cash_sends_fewer_riders() -> void:
	var park: Park = _park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	# A price above the low cash marks, so nobody here is out of money.
	ride.price = GuestStore.CASH_LOW + 1000
	var family: Array[Guest] = _group(park, [A, A, C])
	for m: Guest in family:
		m.price_tolerance = 100000
	# The richer adult pays for the child: enough for itself and the child.
	family[0].cash = ride.price * 2 + GuestStore.CASH_LOW
	family[1].cash = ride.price - 1
	park.guests._decide(park, family[0], park.clock.tick)
	assert_true(_until(park, 2000, func() -> bool: return _in_line(family[0])), "the adult with money queues")
	assert_true(_in_line(family[2]), "with the child")
	assert_false(_in_line(family[1]), "the adult short of money waits")
	# Nobody can pay for the child: a lone grown-up does not leave it behind.
	var duo: Array[Guest] = _group(park, [A, C], Vector2i(12, 16))
	duo[0].price_tolerance = 100000
	duo[0].cash = ride.price
	park.guests.groups.at_ride(park.guests, park, duo[0], ride, park.clock.tick)
	assert_false(_in_line(duo[0]), "the adult does not go alone")
	assert_false(_in_line(duo[1]))


func test_a_member_who_finds_the_stall_too_dear_does_not_buy() -> void:
	var park: Park = _park()
	var placed: CommandResult = park.execute(RideArea.stall_place("burger_stall", 13, 10, 3))
	assert_true(placed.ok, "stall: %s" % placed.error)
	if not placed.ok:
		return
	var stall: Stall = park.stalls.stall(int(placed.data["id"]))
	stall.price = park.stalls.fair_price(park, stall) * 150 / 100
	var pair: Array[Guest] = _group(park, [A, A], Vector2i(12, 10))
	pair[0].price_tolerance = 200
	pair[1].price_tolerance = 120
	# Both hungry: only a member who needs it goes to the counter.
	pair[0].hunger = 600 * GuestStore.K
	pair[1].hunger = 600 * GuestStore.K
	pair[0].goal = Guest.Goal.STALL
	pair[0].goal_id = stall.id
	park.guests.groups.at_stall(park.guests, park, pair[0], stall, park.clock.tick)
	assert_eq(pair[0].state, Guest.State.USING, "the one who finds it fair buys")
	assert_ne(pair[1].state, Guest.State.USING, "the other does not")
	assert_true(_until(park, 4000, func() -> bool: return _together(pair)), "back together")
