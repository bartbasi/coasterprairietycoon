# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Entertainers (DESIGN 12.5, 12.6, 7.6, 7.9, 7.22, T48, ECONOMY 7).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const GATE: Vector2i = Vector2i(12, 20)


func _hire(park: Park) -> StaffMember:
	var result: CommandResult = park.execute(StaffArea.staff_hire("entertainer"))
	assert_true(result.ok, "hired: %s" % result.error)
	return park.staff.member(int(result.data.get("id", 0))) if result.ok else null


## Puts a member on a tile's path piece, standing still, with its square there.
func _stand(park: Park, m: StaffMember, tile: Vector2i) -> void:
	var node: PathNode = park.world.paths.node(Fixture.node_at(park, tile))
	m.node = node.id
	m.from_node = node.id
	m.seg_a = node.center()
	m.seg_b = m.seg_a
	m.seg_t0 = park.clock.tick
	m.seg_t1 = park.clock.tick
	park.staff._set_cover(park, m, tile)


## Runs a guest's once per second update with its needs held fine and its
## happiness at the given value before each second. Returns the happiness
## gained in the last second.
func _second(park: Park, g: Guest, happiness: int) -> int:
	g.happiness = happiness
	g.state = Guest.State.WANDERING
	g.hunger = 0
	g.thirst = 0
	g.restroom = 0
	g.nausea = 0
	g.energy = 1000000
	# The next second on the guest's beat, when happiness changes by two
	# seconds' worth (GuestStore.BEAT).
	park.clock.tick += SimClock.TICKS_PER_SECOND
	if not GuestStore.on_beat(g, park.clock.tick):
		park.clock.tick += SimClock.TICKS_PER_SECOND
	park.guests._second(park, g, park.clock.tick)
	return g.happiness - happiness


func test_entertainers_are_hired_anywhere_for_the_fee() -> void:
	var park: Park = Fixture.make_park()
	assert_false(park.staff.vandalism, "no vandalism needed")
	var cash: int = park.finance.cash
	var m: StaffMember = _hire(park)
	assert_eq(m.kind, "entertainer")
	assert_eq(park.finance.cash, cash - StaffStore.HIRE_FEE)
	assert_eq(park.staff.wage("entertainer", 1), 14000)
	assert_eq(park.staff.wage("entertainer", 3), 23000)
	assert_true(StaffStore.KINDS.has("entertainer"))


func test_the_square_follows_the_entertainer_by_level() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park)
	# Hired at the entrance: a square of radius 5 around it.
	assert_eq(park.staff.cheer_level(GATE), 1)
	assert_eq(park.staff.cheer_level(GATE + Vector2i(5, -5)), 1, "a square, corners included")
	assert_eq(park.staff.cheer_level(GATE + Vector2i(6, 0)), 0)
	_stand(park, m, Vector2i(12, 10))
	assert_eq(park.staff.cheer_level(GATE), 0, "the old square came off")
	assert_eq(park.staff.cheer_level(Vector2i(17, 15)), 1)
	# A level 2 entertainer covers 6 tiles; two squares on one tile give the
	# highest level once.
	var two: StaffMember = _hire(park)
	two.level = 2
	_stand(park, two, Vector2i(12, 14))
	assert_eq(Array(park.staff.cheer_counts(Vector2i(12, 12))), [1, 1, 0])
	assert_eq(park.staff.cheer_level(Vector2i(12, 12)), 2)
	assert_eq(park.staff.cheer_level(Vector2i(18, 14)), 2)
	assert_eq(park.staff.cheer_level(Vector2i(19, 14)), 0)
	assert_true(park.execute(StaffArea.staff_fire(two.id)).ok)
	assert_eq(Array(park.staff.cheer_counts(Vector2i(12, 12))), [1, 0, 0], "firing takes the square away")


func test_training_takes_the_square_away_then_widens_it() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park)
	assert_true(park.execute(StaffArea.staff_train(m.id)).ok)
	var away_seen: bool = false
	for i: int in SimClock.TICKS_PER_DAY + 2000:
		park.tick()
		if StaffStore.is_away(m):
			away_seen = true
			assert_eq(park.staff.cheer_level(GATE), 0, "away for training, no square")
			break
	assert_true(away_seen, "it left for training")
	while m.level < 2 and park.clock.tick < 4 * SimClock.TICKS_PER_DAY:
		park.tick()
	assert_eq(m.level, 2)
	assert_eq(m.cover_r, 6)
	assert_eq(park.staff.cheer_level(m.cover), 2)
	assert_eq(park.staff.wage("entertainer", m.level), 17000)


func test_guests_inside_are_cheered_up_and_think_t48_on_entering() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park)
	_stand(park, m, Vector2i(12, 12))
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	park.events.drain()
	# Happiness 800 keeps the +0.1 row away. Entering: +0.5 a second and T48
	# (+10).
	assert_eq(_second(park, g, 800000), 1000 + 10000)
	assert_eq(str(g.thoughts[0]["id"]), "T48")
	assert_eq(_second(park, g, 800000), 1000, "inside: no second T48")
	# Level 3: factor 1.5.
	m.level = 3
	_stand(park, m, Vector2i(12, 12))
	assert_eq(_second(park, g, 800000), 1500)
	# Out of the radius: nothing.
	park.staff._set_cover(park, m, Vector2i(-1, -1))
	assert_eq(_second(park, g, 800000), 0)
	assert_false(g.cheered)


func test_a_guest_who_leaves_and_comes_back_waits_300_s_for_t48() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park)
	_stand(park, m, Vector2i(12, 12))
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	_second(park, g, 800000)
	park.staff._set_cover(park, m, Vector2i(-1, -1))
	_second(park, g, 800000)
	_stand(park, m, Vector2i(12, 12))
	assert_eq(_second(park, g, 800000), 1000, "entered again inside 300 s: no thought")
	park.staff._set_cover(park, m, Vector2i(-1, -1))
	park.clock.tick += 300 * SimClock.TICKS_PER_SECOND
	_second(park, g, 800000)
	_stand(park, m, Vector2i(12, 12))
	assert_eq(_second(park, g, 800000), 11000, "after 300 s it fires again")


func test_queue_patience_is_longer_inside_the_radius() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.patience_s = 200
	assert_eq(park.guests.queue_patience(park, g), 200)
	var m: StaffMember = _hire(park)
	_stand(park, m, Vector2i(12, 12))
	assert_eq(park.guests.queue_patience(park, g), 260, "times 1.3")


func test_entertainers_slow_down_beside_queues() -> void:
	var park: Park = Fixture.make_park()
	var w: World = park.world
	w.add_path(Vector2i(8, 13), 0, -1, PathNode.KIND_QUEUE, "paved")
	var m: StaffMember = _hire(park)
	_stand(park, m, Vector2i(6, 14))
	park.staff._move(park, m, Fixture.node_at(park, Vector2i(7, 14)), park.clock.tick)
	assert_eq(m.seg_t1 - m.seg_t0, StaffStore.EDGE_TICKS[0], "1.25 m/s away from lines")
	park.staff._move(park, m, Fixture.node_at(park, Vector2i(8, 14)), park.clock.tick)
	assert_eq(m.seg_t1 - m.seg_t0, StaffStore.CHEER_EDGE_TICKS, "0.5 m/s next to a queue tile")
	park.staff._move(park, m, Fixture.node_at(park, Vector2i(9, 14)), park.clock.tick)
	assert_eq(m.seg_t1 - m.seg_t0, StaffStore.CHEER_EDGE_TICKS, "leaving the queue's side is slow too")
	park.staff._move(park, m, Fixture.node_at(park, Vector2i(10, 14)), park.clock.tick)
	assert_eq(m.seg_t1 - m.seg_t0, StaffStore.EDGE_TICKS[0])
	# A handyman walks at its own speed there.
	var h: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	var hm: StaffMember = park.staff.member(int(h.data["id"]))
	_stand(park, hm, Vector2i(7, 14))
	park.staff._move(park, hm, Fixture.node_at(park, Vector2i(8, 14)), park.clock.tick)
	assert_eq(hm.seg_t1 - hm.seg_t0, StaffStore.EDGE_TICKS[0])


func test_entertainers_walk_and_survive_a_load() -> void:
	var park: Park = Fixture.make_park()
	var a: StaffMember = _hire(park)
	var b: StaffMember = _hire(park)
	assert_true(park.execute(StaffArea.staff_zone(b.id, [[1, 3], [2, 3]])).ok)
	for i: int in 3000:
		park.tick()
	assert_ne(a.cover, GATE, "it walked off")
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	for y: int in 24:
		for x: int in 24:
			if park.staff.cheer_counts(Vector2i(x, y)) != q.staff.cheer_counts(Vector2i(x, y)):
				fail("cover differs at %d, %d" % [x, y])
				return
	for i: int in 3000:
		park.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park), "the loaded park walked the same")
	assert_eq(q.staff.member(a.id).cover, a.cover)


func test_a_bad_saved_radius_is_dropped() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park)
	var data: Dictionary = JSON.parse_string(JSON.stringify(park.staff.to_dict()))
	data["members"][0]["cover"] = [12, 20, 9]
	var store: StaffStore = StaffStore.new()
	assert_true(store.from_dict(park, data))
	assert_eq(store.member(m.id).cover_r, 0)
	assert_eq(store.cheer_level(GATE), 0)
