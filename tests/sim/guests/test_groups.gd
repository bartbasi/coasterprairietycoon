# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guest groups (DESIGN 7.18): the draw, following, combined limits, riding
## and splitting, paying, leaving together, every wait ending, and saves.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND


func _park(groups: bool = true, seed_value: int = 7) -> Park:
	var park: Park = Fixture.make_park(seed_value)
	var def: ScenarioDef = ScenarioDef.new()
	def.groups = groups
	park.scenario.def = def
	return park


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
	var ride: Ride = park.rides.ride(id)
	Fixture.build_fields(park, [ride.join_node, ride.exit_node, park.world.gate_node])
	return ride


## A group made by hand inside the park at a tile, leader first. ages holds
## GuestGroups.AGE_* values. Everyone is fit, fed and keen on gentle rides.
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


func _had(g: Guest, thought_id: String) -> bool:
	for t: Dictionary in g.thoughts:
		if t["id"] == thought_id:
			return true
	return false


func _text(data: Dictionary) -> String:
	return JSON.stringify(data, "", true, true)


## Runs until check() is true, at most ticks. Returns whether it became true.
func _until(park: Park, ticks: int, check: Callable) -> bool:
	for i: int in ticks:
		park.tick()
		if check.call():
			return true
	return false


# ---------------------------------------------------------------- the switch and the draw


func test_off_by_default_every_guest_comes_alone() -> void:
	assert_false(ScenarioDef.new().groups, "off unless the scenario turns it on")
	var park: Park = _park(false)
	park.guests.arrival_acc = GuestStore.SPAWN_STEP * 40
	park.guests.tick_arrivals(park)
	assert_eq(park.guests.ids.size(), 40, "one guest per arrival")
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		assert_eq(g.group_id, 0)
		assert_eq(g.age_band, GuestGroups.AGE_ADULT)
	var text: String = _text(park.guests.to_dict())
	assert_false(text.contains("\"follow\""), "no group fields in the save")
	assert_false(text.contains("group_meet"))


func test_the_draw_makes_couples_families_and_teens() -> void:
	var park: Park = _park(true)
	var store: GuestStore = park.guests
	var made: int = 0
	var kinds: Dictionary[String, int] = {"alone": 0, "couple": 0, "family": 0, "teens": 0}
	for i: int in 400:
		var first: int = store.next_id
		var count: int = store.groups.spawn(store, park, 0)
		made += count
		assert_eq(store.next_id - first, count, "returns how many came")
		var leader: Guest = store.guest(first)
		if count == 1:
			assert_eq(leader.group_id, 0, "alone has no group")
			kinds["alone"] += 1
			continue
		var list: PackedInt32Array = store.groups.members_of(first)
		assert_eq(list.size(), count)
		assert_eq(list[0], first, "the first member leads")
		assert_eq(leader.follow, 0)
		var children: int = 0
		var teens: int = 0
		for id: int in list:
			var m: Guest = store.guest(id)
			assert_eq(m.group_id, first, "one group id")
			assert_eq(m.node, leader.node, "one arrival")
			if id != first:
				assert_eq(m.follow, first, "the others follow")
				assert_eq(m.wake_tick, -1, "followers have no wakes")
			if m.age_band == GuestGroups.AGE_CHILD:
				children += 1
				assert_eq(m.cash, 0, "children carry no cash")
				assert_true(m.thrill_class <= 1 and m.intensity_high <= 700, "Timid or Moderate")
				assert_true(m.nausea_class <= 1, "Low or Medium nausea class")
			elif m.age_band == GuestGroups.AGE_TEEN:
				teens += 1
				assert_true(m.thrill_class >= 1, "Moderate, Keen or Daredevil")
				assert_true(m.cash >= 3600 and m.cash <= 8400, "60% of the cash range")
		if children > 0:
			assert_true(count - children == 2 and children <= 3, "two adults and one to three children")
			kinds["family"] += 1
		elif teens > 0:
			assert_true(teens == count and count >= 2 and count <= 4, "two to four teens")
			kinds["teens"] += 1
		else:
			assert_eq(count, 2, "a couple")
			kinds["couple"] += 1
	# 30 / 25 / 25 / 20 percent of 400 draws, loosely.
	assert_true(kinds["alone"] > 90 and kinds["alone"] < 150, "alone %d" % kinds["alone"])
	assert_true(kinds["couple"] > 70 and kinds["couple"] < 130, "couples %d" % kinds["couple"])
	assert_true(kinds["family"] > 70 and kinds["family"] < 130, "families %d" % kinds["family"])
	assert_true(kinds["teens"] > 50 and kinds["teens"] < 110, "teens %d" % kinds["teens"])
	assert_eq(store.ids.size(), made)


func test_groups_use_one_arrival_per_member() -> void:
	var park: Park = _park(true)
	var store: GuestStore = park.guests
	store.arrival_acc = GuestStore.SPAWN_STEP * 100
	store.tick_arrivals(park)
	var made: int = store.ids.size()
	assert_true(made >= 100 and made <= 104, "about as many guests as arrivals: %d" % made)
	assert_true(store.arrival_acc < GuestStore.SPAWN_STEP and store.arrival_acc > -GuestGroups.MAX_SIZE * GuestStore.SPAWN_STEP, "the last group may borrow from the next arrivals")


func test_a_vip_comes_alone() -> void:
	var park: Park = _park(true)
	var id: int = park.guests.spawn_vip(park, 0, 100000, 1800)
	assert_eq(park.guests.guest(id).group_id, 0)


# ---------------------------------------------------------------- walking and choosing


func test_a_group_arrives_enters_and_walks_together() -> void:
	var park: Park = _park(true)
	var store: GuestStore = park.guests
	park.finance.entrance_fee = 1000
	park.finance.admission = "entrance"
	var count: int = 1
	var first: int = 0
	while count == 1:
		first = store.next_id
		count = store.groups.spawn(store, park, park.clock.tick)
	var leader: Guest = store.guest(first)
	var adults_cash: int = 0
	for id: int in store.groups.members_of(first):
		var m: Guest = store.guest(id)
		if m.age_band != GuestGroups.AGE_CHILD:
			adults_cash += m.cash
	assert_true(_until(park, 2000, func() -> bool: return leader.inside), "the leader got in")
	var paid: int = 0
	for id: int in store.groups.members_of(first):
		var m: Guest = store.guest(id)
		assert_true(m.inside, "everyone got in at once")
		if m.age_band != GuestGroups.AGE_CHILD:
			paid += m.spent
	assert_eq(paid, 1000 * count, "the grown-ups paid every fee")
	for i: int in 400:
		park.tick()
		for id: int in store.groups.members_of(first):
			var m: Guest = store.guest(id)
			if m.follow != 0:
				assert_eq(m.node, leader.node, "a follower is where its leader is")
				assert_true(m.position_at(park.clock.tick).distance_to(leader.position_at(park.clock.tick)) < 1.0, "and beside it")
				if m.node != leader.node:
					return


func test_the_leader_chooses_for_the_group() -> void:
	var park: Park = _park(true)
	var members: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	members[0].intensity_high = 900
	members[1].intensity_high = 400
	members[2].intensity_high = 300
	var store: GuestStore = park.guests
	assert_true(store.groups.begin_choice(store, members[0]))
	# A ride no grown-up takes is not chosen; the split rules are in
	# tests/sim/guests/test_group_split.gd.
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	ride.intensity = 950
	store._decide(park, members[0], park.clock.tick)
	assert_ne(members[0].goal, Guest.Goal.RIDE, "too strong for every grown-up")
	ride.intensity = 200
	members[0].refused_goal = 0
	store._decide(park, members[0], park.clock.tick)
	assert_eq(members[0].goal, Guest.Goal.RIDE, "gentle enough for all")
	store.groups.sync(store, park, members[0], park.clock.tick)
	assert_eq(members[1].goal, Guest.Goal.RIDE, "the followers copy the goal")


func test_the_leader_decides_for_the_most_urgent_need() -> void:
	var park: Park = _park(true)
	var members: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	members[1].thirst = 800000
	assert_eq(park.guests.groups.urgent(park.guests, members[0]), GuestStore.NEED_THIRST)
	members[0].restroom = 800000
	assert_eq(park.guests.groups.urgent(park.guests, members[0]), GuestStore.NEED_RESTROOM, "restroom first")


# ---------------------------------------------------------------- rides


func test_the_whole_group_rides_together_and_regroups() -> void:
	var park: Park = _park(true)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var members: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	var store: GuestStore = park.guests
	var cash: int = members[0].cash + members[1].cash
	store._decide(park, members[0], park.clock.tick)
	assert_eq(members[0].goal, Guest.Goal.RIDE)
	assert_true(_until(park, 3000, func() -> bool: return members[2].rides_ridden.get(ride.id, 0) > 0), "the child rode")
	for m: Guest in members:
		assert_eq(m.rides_ridden.get(ride.id, 0), 1, "everyone rode once")
	assert_eq(members[0].cash + members[1].cash, cash - 3 * ride.price, "the adults paid for three")
	assert_eq(members[2].cash, 0)
	assert_true(_until(park, 600, func() -> bool: return members[1].follow == members[0].id and members[2].follow == members[0].id), "together again")
	assert_eq(store.groups.meet.size(), 0, "no meeting point left")


func test_a_group_boards_one_vehicle_when_it_has_the_seats() -> void:
	var rs: RideStore = RideStore.new()
	var r: Ride = Ride.new()
	r.riders = PackedInt32Array([5, 0, 0, 0])
	assert_eq(rs._free_seats(r, 0, 4), 3, "three free seats are not enough for four")
	# The whole rule is in tests/sim/rides/test_group_boarding.gd.
	var park: Park = _park(true)
	var members: Array[Guest] = _group(park, [GuestGroups.AGE_TEEN, GuestGroups.AGE_TEEN, GuestGroups.AGE_TEEN])
	var lone: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	var line: PackedInt32Array = PackedInt32Array([members[0].id, members[1].id, members[2].id, lone.id])
	assert_eq(park.guests.group_run(line), 3)
	assert_eq(park.guests.group_run(PackedInt32Array([lone.id, members[0].id])), 1)


func test_a_family_splits_for_a_ride_small_riders_may_not_ride() -> void:
	var park: Park = _park(true)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	ride.def.small_riders = false
	var members: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	members[1].intensity_high = 650
	var store: GuestStore = park.guests
	store._decide(park, members[0], park.clock.tick)
	assert_true(_until(park, 2000, func() -> bool: return members[0].state == Guest.State.QUEUING or members[0].state == Guest.State.RIDING), "the first adult queues")
	assert_ne(members[1].state, Guest.State.QUEUING, "the other adult stays with the child")
	assert_ne(members[2].state, Guest.State.QUEUING, "nor the child")
	assert_eq(store.groups.meet.get(members[0].group_id, 0), ride.exit_node, "they meet at the exit")
	assert_true(_until(park, 2000, func() -> bool: return members[2].group_wait == GuestGroups.WAITING and members[2].node == ride.exit_node), "the child waits at the exit")
	# T61 comes once the wait has lasted 30 s.
	assert_true(_had(members[2], "T61") or _until(park, (GuestGroups.WAIT_THOUGHT_S + 1) * SECOND, func() -> bool: return _had(members[2], "T61")), "I'm waiting for my group")
	var info: Dictionary = store.group_info(members[2].id)
	assert_true(bool(info["waiting"]), "the panel can say Waiting for the others")
	assert_eq((info["others"] as PackedInt32Array).size(), 2, "With 2 others")
	assert_eq(str(info["kind"]), "family")
	assert_true(_until(park, 4000, func() -> bool: return members[2].follow != 0), "back together after the ride")
	assert_eq(members[0].rides_ridden.get(ride.id, 0), 1, "the adult rode")
	assert_eq(members[2].rides_ridden.get(ride.id, 0), 0, "the child did not")


# ---------------------------------------------------------------- every wait ends


## A split family: the rider is in the line, the others wait at the exit.
func _split(park: Park, ride: Ride) -> Array[Guest]:
	ride.def.small_riders = false
	var members: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	members[0].intensity_high = 650
	park.guests._decide(park, members[0], park.clock.tick)
	_until(park, 2000, func() -> bool: return members[2].group_wait == GuestGroups.WAITING)
	return members


func test_the_wait_ends_when_the_ride_closes() -> void:
	var park: Park = _park(true)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var members: Array[Guest] = _split(park, ride)
	assert_eq(members[2].group_wait, GuestGroups.WAITING)
	park.execute(RideArea.ride_close(ride.id))
	assert_true(_until(park, 3000, func() -> bool: return members[2].follow != 0 and members[1].follow != 0), "together again after the close")


func test_the_wait_ends_when_the_ride_is_demolished() -> void:
	var park: Park = _park(true)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var members: Array[Guest] = _split(park, ride)
	park.execute(RideArea.ride_close(ride.id))
	park.execute(RideArea.ride_demolish(ride.id))
	assert_true(_until(park, 6000, func() -> bool: return members[2].group_wait != GuestGroups.WAITING), "the wait ended")
	for m: Guest in members:
		assert_ne(m.group_wait, GuestGroups.WAITING)


func test_the_wait_ends_when_the_rider_crashes() -> void:
	var park: Park = _park(true)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var members: Array[Guest] = _split(park, ride)
	assert_true(_until(park, 3000, func() -> bool: return members[0].state == Guest.State.RIDING), "the adult rides")
	park.guests.crash_rider(park, members[0].id, ride)
	for m: Guest in members:
		assert_eq(m.leave_reason, "crash", "the whole group goes home")
		assert_ne(m.group_wait, GuestGroups.WAITING, "nobody waits")
	assert_true(_until(park, 4000, func() -> bool: return not members[2].inside), "the child left")


func test_the_wait_ends_when_the_rider_leaves_the_park() -> void:
	var park: Park = _park(true)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var members: Array[Guest] = _split(park, ride)
	# The rider is taken out of the park as if it walked off the map.
	var rider: Guest = members[0]
	park.rides.leave_queue(park, ride, rider.id)
	rider.inside = false
	park.guests.in_park -= 1
	park.guests._set_gone(rider)
	park.tick()
	assert_true(_until(park, 100, func() -> bool: return members[1].group_wait == GuestGroups.WITH), "the others stop waiting")
	assert_eq(members[2].follow, members[1].id, "the next member leads")


# The wait limit and a member out of reach: tests/sim/guests/test_group_split.gd.


# ---------------------------------------------------------------- leaving


func test_a_group_leaves_together_when_a_grown_up_wants_to() -> void:
	var park: Park = _park(true)
	var members: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	members[1].energy = 50000
	for i: int in SECOND:
		park.tick()
	for m: Guest in members:
		assert_eq(m.leave_reason, "tired", "everyone goes home")
	assert_eq(members[0].state, Guest.State.LEAVING)
	assert_true(_until(park, 3000, func() -> bool: return not members[2].inside), "out of the park")
	assert_false(members[0].inside)
	assert_eq(park.guests.left_today.get("tired", 0), 3)


func test_a_child_with_no_cash_does_not_send_its_family_home() -> void:
	var park: Park = _park(true)
	var members: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	for i: int in 3 * SECOND:
		park.tick()
	assert_eq(members[1].leave_reason, "", "a child's cash does not count")
	assert_eq(members[0].leave_reason, "")


# ---------------------------------------------------------------- saves


func test_every_group_state_saves_and_runs_on_the_same() -> void:
	var park: Park = _park(true, 11)
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	park.world.set_item(Fixture.node_at(park, Vector2i(15, 14)), 0, "bench", false, 0, 0)
	var family: Array[Guest] = _split(park, ride)
	var teens: Array[Guest] = _group(park, [GuestGroups.AGE_TEEN, GuestGroups.AGE_TEEN], Vector2i(12, 10))
	park.guests._decide(park, teens[0], park.clock.tick)
	var waits: Dictionary[int, bool] = {}
	for step: int in 16:
		var text: String = _text(SaveStore.park_to_dict(park))
		var copy: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
		assert_not_null(copy, "loaded: %s" % SaveStore.last_error)
		if copy == null:
			return
		copy.scenario.def = park.scenario.def
		assert_eq(_text(SaveStore.park_to_dict(copy)), text, "the same after loading")
		for i: int in 150:
			park.tick()
			copy.tick()
		assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(park), "the same after running on")
		for m: Guest in family + teens:
			waits[m.group_wait] = true
	assert_eq(waits.size(), 3, "saved with members together, apart and waiting")


func test_an_old_save_loads_without_groups() -> void:
	var park: Park = _park(false)
	for i: int in 5:
		park.guests._spawn(park, 0)
	var data: Dictionary = park.guests.to_dict()
	for g: Dictionary in data["guests"]:
		g.erase("group_id")
		g.erase("age_band")
	var copy: GuestStore = GuestStore.new()
	assert_true(copy.from_dict(park, JSON.parse_string(_text(data))))
	assert_eq(copy.ids.size(), 5)
	assert_true(copy.groups.members.is_empty())
	assert_eq(copy.guest(copy.ids[0]).age_band, GuestGroups.AGE_ADULT)


func test_hostile_group_fields_are_refused() -> void:
	var park: Park = _park(true)
	var store: GuestStore = park.guests
	var family: Array[Guest] = _group(park, [GuestGroups.AGE_ADULT, GuestGroups.AGE_ADULT, GuestGroups.AGE_CHILD])
	var pair: Array[Guest] = _group(park, [GuestGroups.AGE_TEEN, GuestGroups.AGE_TEEN])
	var crowd: Array[Guest] = _group(park, [2, 2, 2, 2, 2, 2])
	var data: Dictionary = JSON.parse_string(_text(store.to_dict()))
	var list: Array = data["guests"]
	for d: Dictionary in list:
		var id: int = int(d["id"])
		if id == pair[1].id:
			d["follow"] = family[0].id
		if id == family[1].id:
			d["group_wait"] = 9
			d["wait_tick"] = "soon"
		if id == family[2].id:
			d["follow"] = "x"
	# A group whose id is bigger than its first member could not have happened.
	for d: Dictionary in list:
		if int(d["id"]) == pair[0].id:
			d["group_id"] = pair[1].id
	data["group_meet"] = [[family[0].id, 999999], ["a", 1], [pair[0].id], [family[0].id, family[0].node]]
	data["arrival_acc"] = -GuestStore.SPAWN_STEP * 1000
	var copy: GuestStore = GuestStore.new()
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.guest(crowd[0].id).group_id, 0, "six members is too many")
	assert_eq(copy.guest(crowd[5].id).follow, 0)
	assert_eq(copy.guest(pair[1].id).follow, 0, "a follow link into another group is cut")
	assert_eq(copy.guest(pair[0].id).group_id, 0, "a group id past its first member is refused")
	assert_eq(copy.guest(family[1].id).group_wait, 0, "an unknown wait falls back")
	assert_eq(copy.guest(family[1].id).wait_tick, 0)
	assert_eq(copy.guest(family[2].id).follow, 0)
	assert_eq(copy.groups.meet.get(family[0].id, 0), family[0].node, "only the good meeting point")
	assert_eq(copy.arrival_acc, 0, "a far negative arrival count is refused")
	# And the loaded park runs without anyone stuck.
	park.guests = copy
	Fixture.run(park, (GuestGroups.WAIT_LIMIT_S + 5) * SECOND)
	for id: int in copy.ids:
		assert_ne(copy.guest(id).group_wait, GuestGroups.WAITING, "nobody waits forever")


# ---------------------------------------------------------------- a busy park


## A small busy park with groups on: a carousel, a burger stall, a bench.
func _busy(seed_value: int) -> Park:
	var park: Park = _park(true, seed_value)
	var ride: Ride = _carousel(park)
	if ride == null:
		return park
	park.execute(RideArea.stall_place("burger_stall", 11, 13, 1))
	park.world.set_item(Fixture.node_at(park, Vector2i(15, 14)), 0, "bench", false, 0, 0)
	park.world.set_item(Fixture.node_at(park, Vector2i(8, 14)), 0, "bench", false, 0, 0)
	return park


func test_a_busy_park_with_groups_keeps_every_rule() -> void:
	var park: Park = _busy(21)
	var store: GuestStore = park.guests
	var limit: int = (GuestGroups.WAIT_LIMIT_S + 2) * SECOND
	var grouped: int = 0
	var regrouped: int = 0
	var was_apart: Dictionary[int, bool] = {}
	for step: int in 120:
		Fixture.run(park, 200)
		var inside: int = 0
		for id: int in store.ids:
			var g: Guest = store.guest(id)
			if g.inside:
				inside += 1
			if g.group_id != 0:
				grouped += 1
			if g.follow != 0:
				var leader: Guest = store.guest(g.follow)
				assert_not_null(leader, "a follower's leader exists")
				if leader == null:
					return
				assert_eq(leader.group_id, g.group_id, "in its group")
				assert_eq(leader.follow, 0, "the leader leads")
				assert_eq(store.groups.members_of(g.group_id)[0], leader.id, "and is first")
				if was_apart.has(id):
					regrouped += 1
					was_apart.erase(id)
			if g.group_wait == GuestGroups.APART:
				was_apart[id] = true
			if g.group_wait == GuestGroups.WAITING:
				assert_true(park.clock.tick - g.wait_tick <= limit, "nobody waits past the limit")
		assert_eq(store.in_park, inside, "the count of guests inside holds")
	assert_true(grouped > 0, "groups came")
	assert_true(regrouped > 0, "groups came back together: %d" % regrouped)


func test_the_same_seed_gives_the_same_park_with_groups() -> void:
	var a: Park = _busy(5)
	var b: Park = _busy(5)
	Fixture.run(a, 6000)
	Fixture.run(b, 6000)
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a))
