# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A group leaves on one set of clocks (DESIGN 7.17): one member reads the
## visit length and the rain, the group's mood decides on unhappiness, and a
## member thinks T61 only after a real wait (7.18).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND
const A: int = GuestGroups.AGE_ADULT
const T: int = GuestGroups.AGE_TEEN
const C: int = GuestGroups.AGE_CHILD
const K: int = GuestStore.K


func _park(seed_value: int = 7) -> Park:
	var park: Park = Fixture.make_park(seed_value)
	var def: ScenarioDef = ScenarioDef.new()
	def.groups = true
	park.scenario.def = def
	return park


## A group made by hand, leader first; everyone fit, fed and content.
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
		g.energy = GuestStore.NEED_MAX
		g.happiness = 900 * K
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


func _seconds(park: Park, n: int) -> void:
	for i: int in n * SECOND:
		park.tick()


func _had(g: Guest, thought_id: String) -> bool:
	for t: Dictionary in g.thoughts:
		if t["id"] == thought_id:
			return true
	return false


# ---------------------------------------------------------------- who holds the clock


func test_the_first_grown_up_holds_the_clock() -> void:
	var park: Park = _park()
	var store: GuestStore = park.guests
	var family: Array[Guest] = _group(park, [A, A, C])
	assert_true(store.groups.holds_clock(store, family[0]), "the leader")
	assert_false(store.groups.holds_clock(store, family[1]))
	assert_false(store.groups.holds_clock(store, family[2]))
	var led_by_a_child: Array[Guest] = _group(park, [C, T], Vector2i(12, 16))
	assert_false(store.groups.holds_clock(store, led_by_a_child[0]), "a child never holds it while a grown-up is with it")
	assert_true(store.groups.holds_clock(store, led_by_a_child[1]), "the teen does")
	var alone: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	assert_true(store.groups.holds_clock(store, alone), "a guest alone holds its own")


func test_a_member_whose_visit_is_over_does_not_send_the_group_home() -> void:
	var park: Park = _park()
	var family: Array[Guest] = _group(park, [A, A, C])
	family[1].max_visit_s = 10
	family[1].arrived_tick = park.clock.tick - 12 * SECOND
	_seconds(park, 3)
	for m: Guest in family:
		assert_eq(m.leave_reason, "", "the leader's visit is not over")
	family[0].max_visit_s = 10
	family[0].arrived_tick = park.clock.tick - 12 * SECOND
	_seconds(park, 2)
	for m: Guest in family:
		assert_eq(m.leave_reason, "visit", "the leader's is: everyone goes home")


func test_no_group_stays_for_ever() -> void:
	var park: Park = _park()
	var family: Array[Guest] = _group(park, [A, A])
	family[1].max_visit_s = 10
	family[1].arrived_tick = park.clock.tick - 19 * SECOND
	_seconds(park, 1)
	assert_eq(family[0].leave_reason, "", "under twice its visit")
	_seconds(park, 2)
	assert_eq(family[0].leave_reason, "visit", "twice over: the group goes")


func test_the_clock_passes_on_when_the_leader_goes() -> void:
	var park: Park = _park()
	var store: GuestStore = park.guests
	var family: Array[Guest] = _group(park, [A, T, C])
	store._set_gone(family[0])
	park.tick()
	assert_true(store.groups.holds_clock(store, family[1]), "the teen holds it now")
	family[1].max_visit_s = 10
	family[1].arrived_tick = park.clock.tick - 12 * SECOND
	_seconds(park, 2)
	assert_eq(family[2].leave_reason, "visit", "and takes the child home")


func test_a_sick_leader_still_holds_the_clock() -> void:
	var park: Park = _park()
	var store: GuestStore = park.guests
	var pair: Array[Guest] = _group(park, [A, A])
	store._be_sick(park, pair[0], park.clock.tick)
	assert_eq(pair[0].state, Guest.State.SICK)
	assert_true(store.groups.holds_clock(store, pair[0]))
	pair[0].max_visit_s = 10
	pair[0].arrived_tick = park.clock.tick - 12 * SECOND
	_seconds(park, 2)
	assert_eq(pair[1].leave_reason, "visit")


func test_only_the_clock_holder_reads_the_rain() -> void:
	# Heavy rain for ten minutes: the leader has an umbrella, the others are
	# soaked. Each soaked guest alone would very likely have gone home.
	var park: Park = _park(11)
	var family: Array[Guest] = _group(park, [A, A, T])
	family[0].items.append(GuestStore.ITEM_UMBRELLA)
	park.services.refresh(park)
	for i: int in 600 * SECOND:
		park.weather.kind = Weather.Kind.HEAVY_RAIN
		park.tick()
	for m: Guest in family:
		assert_eq(m.leave_reason, "", "nobody left for the rain")
	var alone: Guest = Fixture.guest_on(park, Vector2i(12, 16))
	alone.max_visit_s = 100000
	alone.energy = GuestStore.NEED_MAX
	alone.happiness = 900 * K
	# 0.2% a second: about 95% in 1,500 s. Its needs are kept fine so only
	# the rain can send it.
	for i: int in 1500 * SECOND:
		park.weather.kind = Weather.Kind.HEAVY_RAIN
		alone.happiness = 900 * K
		alone.hunger = 0
		alone.thirst = 0
		alone.restroom = 0
		alone.energy = GuestStore.NEED_MAX
		park.tick()
		if alone.leave_reason != "":
			break
	assert_eq(alone.leave_reason, "rain", "the rain does send a soaked guest alone home")


# ---------------------------------------------------------------- the group's mood


func test_one_unhappy_member_does_not_send_a_content_group_home() -> void:
	var park: Park = _park()
	var family: Array[Guest] = _group(park, [A, A, C])
	family[1].happiness = 0
	family[1].unhappy_s = 60
	_seconds(park, 1)
	for m: Guest in family:
		assert_eq(m.leave_reason, "", "the others are content")
	assert_true(family[1].unhappy_s < 60, "its count starts again")


func test_an_unhappy_group_goes_home() -> void:
	var park: Park = _park()
	var family: Array[Guest] = _group(park, [A, A, C])
	for m: Guest in family:
		m.happiness = 100 * K
	family[1].unhappy_s = 60
	_seconds(park, 1)
	for m: Guest in family:
		assert_eq(m.leave_reason, "unhappy", "everyone is unhappy")


func test_a_sick_member_lets_the_unhappy_one_take_the_group_home() -> void:
	var park: Park = _park()
	var family: Array[Guest] = _group(park, [A, A, C])
	family[1].happiness = 0
	family[1].unhappy_s = 60
	family[2].nausea = 800 * K
	_seconds(park, 1)
	assert_eq(family[0].leave_reason, "unhappy")


# ---------------------------------------------------------------- the waiting thought


func test_a_member_thinks_t61_only_after_waiting_30_s() -> void:
	var park: Park = _park()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, "placed: %s" % placed.error)
	if not placed.ok:
		return
	var id: int = int(placed.data["id"])
	park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2))
	park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2))
	park.execute(RideArea.ride_open(id))
	var ride: Ride = park.rides.ride(id)
	ride.intensity = 400
	ride.nausea = 100
	ride.duration_s = 120
	Fixture.build_fields(park, [ride.join_node, ride.exit_node, park.world.gate_node])
	var family: Array[Guest] = _group(park, [A, A, C])
	family[2].intensity_high = 300
	park.guests._decide(park, family[0], park.clock.tick)
	var waiting: Callable = func() -> bool: return family[2].group_wait == GuestGroups.WAITING
	for i: int in 3000:
		park.tick()
		if waiting.call():
			break
	assert_true(waiting.call(), "the child waits at the exit")
	var since: int = park.clock.tick
	assert_false(_had(family[2], "T61"), "no thought at the start of a wait")
	while park.clock.tick - since < 29 * SECOND:
		park.tick()
	assert_true(waiting.call(), "still waiting")
	assert_false(_had(family[2], "T61"), "nor after half a minute less a second")
	_seconds(park, 2)
	assert_true(_had(family[2], "T61"), "I'm waiting for my group")


# ---------------------------------------------------------------- saves


func test_a_park_saved_with_a_member_past_its_visit_goes_on_the_same() -> void:
	var park: Park = _park(5)
	var family: Array[Guest] = _group(park, [A, A, C])
	family[1].max_visit_s = 10
	family[1].arrived_tick = park.clock.tick - 12 * SECOND
	family[2].happiness = 0
	_seconds(park, 2)
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var copy: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(copy, "loaded: %s" % SaveStore.last_error)
	if copy == null:
		return
	copy.scenario.def = park.scenario.def
	assert_eq(JSON.stringify(SaveStore.park_to_dict(copy), "", true, true), text, "the same after loading")
	for i: int in 20 * SECOND:
		park.tick()
		copy.tick()
	assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(park), "the same after running on")
	assert_eq(family[0].leave_reason, "visit", "twice over by now: the group went home")
