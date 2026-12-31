# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The seek roll of DESIGN 7.5 runs once per second (1.4), not once per
## decision. A guest at 500 thirst with chance 2% per second sets out within
## 100 s with chance 1 − 0.98^100, about 87%, and takes 50 s on average. With
## one roll per 30 s decision it would be about 6% and 1,500 s.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND
const K: int = GuestStore.K
const COUNT: int = 40


func _park(groups: bool) -> Park:
	var park: Park = Fixture.make_park(11)
	if groups:
		var def: ScenarioDef = ScenarioDef.new()
		def.groups = true
		park.scenario.def = def
	return park


## A drink stall facing the cross path west of the main path, cheap enough.
func _drinks(park: Park) -> Stall:
	var placed: CommandResult = park.execute(RideArea.stall_place("soft_drink_stall", 11, 13, 1))
	assert_true(placed.ok, "stall: %s" % placed.error)
	if not placed.ok:
		return null
	var stall: Stall = park.stalls.stall(int(placed.data["id"]))
	Fixture.build_fields(park, [stall.node, park.world.gate_node])
	return stall


## A wandering guest who needs nothing, deciding as usual every 30 s.
func _calm(park: Park, tile: Vector2i) -> Guest:
	var g: Guest = Fixture.guest_on(park, tile)
	g.hunger = 0
	g.thirst = 0
	g.restroom = 0
	g.nausea = 0
	g.energy = 1000 * K
	g.max_visit_s = 100000
	g.price_tolerance = 300
	g.decide_tick = park.clock.tick + (g.id % 30) * SECOND
	return g


## Runs until every watched guest has a stall as its goal or the time is up.
## Returns the seconds each one took, or -1 for a guest that never set out.
func _times(park: Park, watched: Array[Guest], seconds: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(watched.size())
	out.fill(-1)
	var start: int = park.clock.tick
	var left: int = watched.size()
	for i: int in seconds * SECOND:
		park.tick()
		for j: int in watched.size():
			if out[j] < 0 and watched[j].goal == Guest.Goal.STALL:
				out[j] = (park.clock.tick - start) / SECOND
				left -= 1
		if left == 0:
			break
	return out


func _check(times: PackedInt32Array, who: String) -> void:
	var within: int = 0
	var total: int = 0
	var never: int = 0
	for t: int in times:
		if t < 0:
			never += 1
			continue
		total += t
		if t <= 100:
			within += 1
	assert_eq(never, 0, "every %s set out within 600 s" % who)
	# 87% expected; 70% leaves room for the luck of one seed.
	assert_true(within * 100 >= times.size() * 70, "%d of %d %ss set out within 100 s" % [within, times.size(), who])
	var mean: int = total / maxi(1, times.size() - never)
	assert_true(mean >= 20 and mean <= 90, "mean %d s, 50 s expected" % mean)


func test_a_guest_at_500_thirst_sets_out_at_two_percent_a_second() -> void:
	var park: Park = _park(false)
	if _drinks(park) == null:
		return
	var watched: Array[Guest] = []
	for i: int in COUNT:
		var g: Guest = _calm(park, Vector2i(12, 18 - i % 8))
		g.thirst = 500 * K
		watched.append(g)
	_check(_times(park, watched, 600), "guest")


func test_a_group_sets_out_for_a_member_at_500_thirst() -> void:
	# Couples whose leader needs nothing and whose other member is at 500
	# thirst: the leader rolls for the group (7.18).
	var park: Park = _park(true)
	if _drinks(park) == null:
		return
	var leaders: Array[Guest] = []
	for i: int in COUNT:
		var tile: Vector2i = Vector2i(12, 18 - i % 8)
		var leader: Guest = _calm(park, tile)
		var other: Guest = _calm(park, tile)
		other.thirst = 500 * K
		leader.group_id = leader.id
		other.group_id = leader.id
		other.follow = leader.id
		other.wake_tick = -1
		park.guests.groups.members[leader.id] = PackedInt32Array([leader.id, other.id])
		park.guests.groups.sync(park.guests, park, leader, park.clock.tick)
		leaders.append(leader)
	_check(_times(park, leaders, 600), "group")


func test_a_follower_does_not_roll_on_its_own() -> void:
	var park: Park = _park(true)
	if _drinks(park) == null:
		return
	var leader: Guest = _calm(park, Vector2i(12, 16))
	var other: Guest = _calm(park, Vector2i(12, 16))
	other.thirst = 500 * K
	leader.group_id = leader.id
	other.group_id = leader.id
	other.follow = leader.id
	other.wake_tick = -1
	park.guests.groups.members[leader.id] = PackedInt32Array([leader.id, other.id])
	park.guests.groups.sync(park.guests, park, leader, park.clock.tick)
	for i: int in 600 * SECOND:
		park.tick()
		if leader.goal == Guest.Goal.STALL:
			break
		assert_ne(other.goal, Guest.Goal.STALL, "the follower does not choose a stall by itself")
		if other.goal == Guest.Goal.STALL:
			return
	assert_eq(leader.goal, Guest.Goal.STALL, "the leader chose the drinks")


func test_same_seed_same_park() -> void:
	var a: Park = _park(false)
	var b: Park = _park(false)
	for park: Park in [a, b]:
		_drinks(park)
		for i: int in 12:
			var g: Guest = _calm(park, Vector2i(12, 18 - i % 8))
			g.thirst = 500 * K
			g.hunger = 520 * K
			g.restroom = 600 * K
	Fixture.run(a, 200 * SECOND)
	Fixture.run(b, 200 * SECOND)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))


func test_the_quick_look_matches_each_need() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var store: GuestStore = GuestStore.new()
	var g: Guest = Guest.new()
	for i: int in 2000:
		g.hunger = rng.randi_range(0, 1000) * K
		g.thirst = rng.randi_range(0, 1000) * K
		g.restroom = rng.randi_range(0, 1000) * K
		g.nausea = rng.randi_range(0, 1000) * K
		g.energy = rng.randi_range(0, 1000) * K
		g.holding = "" if rng.randi_range(0, 1) == 0 else "soft_drink"
		var any: bool = false
		for need: int in GuestStore.SEEK_ORDER:
			any = any or store._at_seek_level(g, need)
			assert_eq(GuestStore.seek_mask(g) & (1 << need) != 0, store._at_seek_level(g, need))
		assert_eq(GuestStore.seek_mask(g) != 0, any)


func test_a_group_decision_counts_every_member() -> void:
	# 7.7 step 3 in a group: the leader needs nothing, the other member is
	# at 600 thirst (not urgent). Each decision rolls 2% for the group.
	var park: Park = _park(true)
	if _drinks(park) == null:
		return
	var leader: Guest = _calm(park, Vector2i(12, 16))
	var other: Guest = _calm(park, Vector2i(12, 16))
	other.thirst = 600 * K
	leader.group_id = leader.id
	other.group_id = leader.id
	other.follow = leader.id
	other.wake_tick = -1
	park.guests.groups.members[leader.id] = PackedInt32Array([leader.id, other.id])
	park.guests.groups.sync(park.guests, park, leader, park.clock.tick)
	var tries: int = 0
	while tries < 1000 and leader.goal != Guest.Goal.STALL:
		park.guests._decide(park, leader, park.clock.tick)
		tries += 1
	assert_eq(leader.goal, Guest.Goal.STALL, "the leader went for a drink for the group")
	assert_true(tries <= 400, "%d decisions; 2%% a decision gives about 50" % tries)


## A guest at its seek level walking to a ride (7.7): goal RIDE, its line's
## path end at join_tile.
func _walker(park: Park, tile: Vector2i, join_tile: Vector2i) -> Guest:
	var g: Guest = _calm(park, tile)
	g.thirst = 500 * K
	var join: int = Fixture.node_at(park, join_tile)
	Fixture.build_fields(park, [join])
	g.state = Guest.State.WALKING
	g.goal = Guest.Goal.RIDE
	g.goal_id = 999
	g.goal_node = join
	return g


func test_on_the_way_to_a_ride_nearer_than_the_drinks_a_guest_keeps_going() -> void:
	# The ride is 2 tiles on, the drinks 5 tiles away: the guest rides first
	# and rolls again after the ride.
	var park: Park = _park(false)
	if _drinks(park) == null:
		return
	var g: Guest = _walker(park, Vector2i(12, 18), Vector2i(12, 16))
	var join: int = g.goal_node
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	for i: int in 2000:
		park.guests._seek_roll(park, g, park.clock.tick, rng)
	assert_eq(g.goal, Guest.Goal.RIDE, "still on its way to the ride")
	assert_eq(g.goal_node, join, "the same ride")


func test_drinks_nearer_than_the_ride_turn_a_guest_aside() -> void:
	# The ride is 10 tiles on, the drinks 5 tiles away: 2% a second as before.
	var park: Park = _park(false)
	var stall: Stall = _drinks(park)
	if stall == null:
		return
	var g: Guest = _walker(park, Vector2i(12, 18), Vector2i(12, 8))
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	var tries: int = 0
	while tries < 2000 and g.goal == Guest.Goal.RIDE:
		park.guests._seek_roll(park, g, park.clock.tick, rng)
		tries += 1
	assert_eq(g.goal, Guest.Goal.STALL, "it went for a drink")
	assert_eq(g.goal_id, stall.id, "at the drink stall")
	assert_true(tries <= 400, "%d rolls; 2%% a roll gives about 50" % tries)


func test_the_limit_is_the_walk_left_to_the_ride() -> void:
	# The same guest further on: with the ride 1 tile ahead the drinks are
	# further than the ride, so it keeps going.
	var park: Park = _park(false)
	if _drinks(park) == null:
		return
	var g: Guest = _walker(park, Vector2i(12, 9), Vector2i(12, 8))
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	for i: int in 2000:
		park.guests._seek_roll(park, g, park.clock.tick, rng)
	assert_eq(g.goal, Guest.Goal.RIDE, "the ride is nearer now")
	assert_true(park.guests._seek(park, g, GuestStore.NEED_THIRST, park.clock.tick, -1), "with no limit it would go for the drinks")


func test_after_a_ride_a_need_at_its_seek_level_comes_first() -> void:
	# The decision as a guest leaves a ride fixes a need at its seek level
	# with no roll (7.7 step 3): what it did not turn aside for on the way.
	var park: Park = _park(false)
	var stall: Stall = _drinks(park)
	if stall == null:
		return
	var g: Guest = _calm(park, Vector2i(12, 18))
	g.thirst = 500 * K
	park.guests._decide(park, g, park.clock.tick, true)
	assert_eq(g.goal, Guest.Goal.STALL, "it went for a drink")
	assert_eq(g.goal_id, stall.id, "at the drink stall")


func test_after_a_ride_a_guest_who_needs_nothing_chooses_as_usual() -> void:
	var park: Park = _park(false)
	if _drinks(park) == null:
		return
	var g: Guest = _calm(park, Vector2i(12, 18))
	g.thirst = 499 * K
	park.guests._decide(park, g, park.clock.tick, true)
	assert_ne(g.goal, Guest.Goal.STALL, "under its seek level it does not go")


func test_other_decisions_still_roll() -> void:
	# Away from a ride exit, step 3 rolls 2%: of 40 guests at 500 thirst
	# deciding once, about 1 goes for a drink.
	var park: Park = _park(false)
	if _drinks(park) == null:
		return
	var went: int = 0
	for i: int in COUNT:
		var g: Guest = _calm(park, Vector2i(12, 18 - i % 8))
		g.thirst = 500 * K
		park.guests._decide(park, g, park.clock.tick, false)
		if g.goal == Guest.Goal.STALL:
			went += 1
	assert_true(went <= 6, "%d of %d went; about 1 expected" % [went, COUNT])
