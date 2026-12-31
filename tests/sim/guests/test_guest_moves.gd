# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Walking, the gate, wandering, getting stranded, leaving, sickness, litter
## and benches (DESIGN 7.4, 7.7, 7.13 to 7.17).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _first_guest(park: Park) -> Guest:
	return park.guests.guest(park.guests.ids[0]) if not park.guests.ids.is_empty() else null


func test_guest_walks_the_road_and_enters_free_park() -> void:
	var park: Park = Fixture.make_park()
	park.guests._spawn(park, 0)
	var g: Guest = _first_guest(park)
	for i: int in 2000:
		park.tick()
		if g.inside:
			break
	assert_true(g.inside, "reached the gate")
	assert_eq(park.guests.in_park, 1)
	assert_eq(park.guests.arrivals_this_month, 1)
	assert_ne(g.state, Guest.State.ARRIVING)


func test_segments_take_four_seconds_a_tile() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.state = Guest.State.WANDERING
	park.guests._ensure_moving(g, park.clock.tick)
	Fixture.run(park, 2)
	assert_eq(g.seg_t1 - g.seg_t0, GuestStore.WALK_TICKS)
	assert_near(g.seg_a.distance_to(g.seg_b), 4.0, 0.001)
	var mid: Vector3 = g.position_at(g.seg_t0 + 40)
	assert_near(mid.distance_to(g.seg_a), 2.0, 0.001, "halfway at half time")


func test_too_dear_entrance_fee_turns_the_guest_back() -> void:
	var park: Park = Fixture.make_park()
	park.finance.admission = "entrance"
	park.finance.entrance_fee = 9000
	park.guests._spawn(park, 0)
	var g: Guest = _first_guest(park)
	for i: int in 3000:
		park.tick()
		if park.guests.ids.is_empty():
			break
	assert_eq(park.guests.turned_away_this_month, 1)
	assert_eq(park.guests.in_park, 0)
	assert_eq(g.state, Guest.State.GONE, "walked back off the map")
	assert_eq(park.guests.ids.size(), 0, "removed once gone")


func test_fair_entrance_fee_is_paid_into_the_ledger() -> void:
	var park: Park = Fixture.make_park()
	park.finance.admission = "entrance"
	park.finance.entrance_fee = 500
	var cash_before: int = park.finance.cash
	park.guests._spawn(park, 0)
	var g: Guest = _first_guest(park)
	for i: int in 2000:
		park.tick()
		if g.inside:
			break
	assert_true(g.inside)
	assert_eq(g.spent, 500)
	assert_eq(park.finance.cash, cash_before + 500)
	assert_eq(park.finance.source_total("L10", 0, 0), 500)


func test_wanderers_never_step_onto_the_road() -> void:
	var park: Park = Fixture.make_park(3)
	for i: int in 20:
		var g: Guest = Fixture.guest_on(park, Vector2i(12, 19))
		g.decide_tick = 0
	for t: int in 4000:
		park.tick()
		for id: int in park.guests.ids:
			var g: Guest = park.guests.guest(id)
			if g.state == Guest.State.WANDERING:
				var n: PathNode = park.world.paths.node(g.node)
				assert_true(n != null and n.kind == PathNode.KIND_PATH, "wanderer on a park path")
				if n == null or n.kind != PathNode.KIND_PATH:
					return


func test_stranded_guest_is_led_to_the_entrance() -> void:
	var park: Park = Fixture.make_park()
	var island: PathNode = park.world.add_path(Vector2i(2, 2), 0, -1, PathNode.KIND_PATH, "paved")
	park.world.link_paths(PackedInt32Array([island.id]))
	var g: Guest = Fixture.guest_on(park, Vector2i(2, 2))
	g.decide_tick = 0
	g.max_visit_s = 100000
	Fixture.run(park, 70 * 20)
	assert_true(park.world.paths.distance(g.node, park.world.gate_node) >= 0, "back on paths that reach the entrance")
	var found: bool = false
	for t: Dictionary in g.thoughts:
		if t["id"] == "T46":
			found = true
	assert_true(found, "thinks T46")


func test_deleted_path_under_a_guest_moves_it_to_a_neighbor() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(8, 14))
	g.decide_tick = 100000
	var gone: int = g.node
	park.world.remove_path(gone)
	park.guests._at_node(park, g, park.clock.tick)
	assert_ne(g.node, gone)
	assert_not_null(park.world.paths.node(g.node))
	var tile: Vector2i = park.world.paths.node(g.node).tile
	assert_true(absi(tile.x - 8) <= 1 and tile.y == 14, "nearest ring first")


func test_visit_over_walks_out_and_is_removed() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.max_visit_s = 5
	g.happiness = 700000
	# The park lets no one else in, so the guest is the only one.
	park.scenario.park_open = false
	for i: int in 3000:
		park.tick()
		if park.guests.ids.is_empty():
			break
	assert_eq(g.leave_reason, "visit")
	assert_eq(g.thoughts[g.thoughts.size() - 1]["id"] if not g.thoughts.is_empty() else "", "T54")
	assert_eq(park.guests.in_park, 0)
	assert_eq(park.guests.ids.size(), 0)
	assert_eq(park.guests.left_today.get("visit", 0), 1)


func test_sick_guest_leaves_vomit_and_feels_better() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.nausea = 1000000
	g.max_visit_s = 100000
	for i: int in 3000:
		park.tick()
		if g.state == Guest.State.SICK:
			break
	assert_eq(g.state, Guest.State.SICK)
	assert_true(g.nausea <= 600000, "nausea -400")
	assert_eq(park.world.paths.node(g.node).vomit, 1)
	Fixture.run(park, 3 * 20 + 1)
	assert_ne(g.state, Guest.State.SICK, "back on its feet after 3 s")


func test_container_goes_in_a_bin_nearby() -> void:
	var park: Park = Fixture.make_park()
	var node: int = Fixture.node_at(park, Vector2i(12, 15))
	park.world.set_item(node, 1, "litter_bin", true, 0, 0)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.container = true
	park.guests._second(park, g, 0)
	assert_false(g.container)
	assert_eq(park.world.paths.node(node).item_fill[1], 1)


func test_container_becomes_litter_after_60_seconds_with_no_bin() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(5, 14))
	g.container = true
	# Each update counts BEAT seconds.
	var updates: int = GuestStore.BIN_LOOK_S / GuestStore.BEAT
	for s: int in updates - 1:
		park.guests._second(park, g, s * GuestStore.UPDATE_TICKS)
	assert_true(g.container, "still looking")
	park.guests._second(park, g, (updates - 1) * GuestStore.UPDATE_TICKS)
	assert_false(g.container)
	assert_eq(park.world.paths.node(g.node).litter, 1)


func test_tired_guest_sits_on_a_bench() -> void:
	var park: Park = Fixture.make_park()
	var bench_node: int = Fixture.node_at(park, Vector2i(9, 14))
	park.world.set_item(bench_node, 0, "bench", false, 0, 0)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.energy = 140000
	g.max_visit_s = 100000
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal, Guest.Goal.BENCH)
	for i: int in 2000:
		park.tick()
		if g.state == Guest.State.SITTING:
			break
	assert_eq(g.state, Guest.State.SITTING)
	assert_eq(g.node, bench_node)
	var before: int = g.energy
	Fixture.run(park, 40)
	assert_true(g.energy > before, "sitting restores energy")
