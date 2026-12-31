# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A path item that breaks or is repaired (vandals, handymen) no longer makes
## the light count and the service lists build everything again: a lamp
## changes the count around it by one, any other item leaves it, and the
## tables, fountains and signposts lists are kept unless one of those
## switched. Whatever the path, the result must equal a build from scratch.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

const LAMPS: Array[Vector2i] = [Vector2i(12, 10), Vector2i(12, 12), Vector2i(8, 14), Vector2i(16, 14)]
const OTHERS: Array[Vector2i] = [Vector2i(12, 16), Vector2i(6, 14), Vector2i(18, 14)]


## The fixture park at night rules with lamps, benches, bins, a table and a
## signpost on the paths, after one tick.
func _park() -> Park:
	var p: Park = Fixture.make_park()
	p.day_night.enabled = true
	for t: Vector2i in LAMPS:
		p.world.set_item(Fixture.node_at(p, t), 1, "lamp", false, 0, 0)
	p.world.set_item(Fixture.node_at(p, OTHERS[0]), 1, "bench", false, 0, 0)
	p.world.set_item(Fixture.node_at(p, OTHERS[0]), 3, "litter_bin", true, 0, 0)
	p.world.set_item(Fixture.node_at(p, OTHERS[1]), 0, "picnic_table", false, 0, 0)
	p.world.set_item(Fixture.node_at(p, OTHERS[2]), 0, "signpost", false, 0, 0)
	p.day_night.mark_dirty()
	p.services.mark_dirty()
	p.tick()
	return p


## Breaks a working item as a vandal does, or repairs a broken one as a
## handyman does.
func _switch(p: Park, tile: Vector2i, edge: int) -> void:
	var n: PathNode = p.world.paths.node(Fixture.node_at(p, tile))
	if n.item_broken[edge] == 0:
		var before: int = p.world.items_version
		p.world.break_item(n.id, edge)
		p.day_night.item_switched(p, n, edge, before)
		p.services.item_switched(p, n, edge, before)
	else:
		p.staff.repair_item(p, n.id, edge, 0)


func _same_light(p: Park) -> String:
	var fresh: DayNight = DayNight.new()
	fresh.enabled = true
	fresh.refresh(p)
	for y: int in p.world.height:
		for x: int in p.world.width:
			if p.day_night.light_count(Vector2i(x, y)) != fresh.light_count(Vector2i(x, y)):
				return "tile %d,%d: %d, fresh %d" % [x, y, p.day_night.light_count(Vector2i(x, y)), fresh.light_count(Vector2i(x, y))]
	return ""


func _same_services(p: Park) -> String:
	var fresh: ServiceCache = ServiceCache.new()
	fresh.refresh(p)
	var s: ServiceCache = p.services
	if s._tables != fresh._tables:
		return "tables"
	if s._fountains != fresh._fountains:
		return "fountains"
	if s._signs != fresh._signs:
		return "signposts"
	if s._item_run_cost != fresh._item_run_cost:
		return "running cost"
	if s._screen != fresh._screen or s._mister != fresh._mister:
		return "screens"
	return ""


func test_lamps_that_break_and_are_repaired_change_the_count_without_a_build() -> void:
	var p: Park = _park()
	var builds: int = p.day_night.builds
	assert_true(p.day_night.is_lit(LAMPS[0]))
	_switch(p, LAMPS[0], 1)
	p.tick()
	assert_eq(_same_light(p), "")
	assert_eq(p.day_night.light_count(LAMPS[0]), 1, "the lamp two tiles away still reaches it")
	_switch(p, LAMPS[1], 1)
	p.tick()
	assert_false(p.day_night.is_lit(LAMPS[0]), "both lamps near it are broken")
	assert_eq(_same_light(p), "")
	_switch(p, LAMPS[0], 1)
	p.tick()
	assert_true(p.day_night.is_lit(LAMPS[0]), "repaired")
	assert_eq(_same_light(p), "")
	assert_eq(p.day_night.builds, builds, "no whole build for a break or a repair")


func test_several_switches_in_one_tick_and_other_items_match_a_fresh_count() -> void:
	var p: Park = _park()
	var builds: int = p.day_night.builds
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for round_i: int in 30:
		for k: int in rng.randi_range(1, 4):
			if rng.randi_range(0, 1) == 0:
				_switch(p, LAMPS[rng.randi_range(0, LAMPS.size() - 1)], 1)
			else:
				var i: int = rng.randi_range(0, OTHERS.size() - 1)
				_switch(p, OTHERS[i], 1 if i == 0 else 0)
		p.tick()
		var why: String = _same_light(p)
		if why != "":
			fail("light, round %d: %s" % [round_i, why])
			return
		why = _same_services(p)
		if why != "":
			fail("services, round %d: %s" % [round_i, why])
			return
	assert_eq(p.day_night.builds, builds)


func test_any_other_change_between_switches_builds_the_count_again() -> void:
	var p: Park = _park()
	var builds: int = p.day_night.builds
	_switch(p, LAMPS[2], 1)
	# A lamp put down straight in the world, not by command: the chain of
	# switches has a gap, so the next refresh builds everything.
	p.world.set_item(Fixture.node_at(p, Vector2i(12, 18)), 1, "lamp", false, 0, 0)
	_switch(p, LAMPS[3], 1)
	p.tick()
	assert_eq(p.day_night.builds, builds + 1)
	assert_eq(_same_light(p), "")
	assert_true(p.day_night.is_lit(Vector2i(12, 18)))
	# A stall placed by command changes a source: a whole build.
	_switch(p, LAMPS[2], 1)
	assert_true(p.execute(RideArea.stall_place("burger_stall", 13, 10, 3)).ok)
	p.tick()
	assert_eq(p.day_night.builds, builds + 2)
	assert_eq(_same_light(p), "")


func test_a_table_or_signpost_switch_builds_the_lists_and_a_bench_does_not() -> void:
	var p: Park = _park()
	var table_node: int = Fixture.node_at(p, OTHERS[1])
	assert_false(p.services._tables.is_empty())
	_switch(p, OTHERS[0], 1)
	p.tick()
	assert_eq(p.services._items_key.x, p.world.items_version, "the lists stand for the new version")
	assert_eq(_same_services(p), "")
	_switch(p, OTHERS[1], 0)
	p.tick()
	assert_true(p.services._tables.is_empty(), "the only table is broken")
	assert_eq(_same_services(p), "")
	_switch(p, OTHERS[2], 0)
	p.tick()
	assert_true(p.services._signs.is_empty(), "the only signpost is broken")
	_switch(p, OTHERS[1], 0)
	_switch(p, OTHERS[2], 0)
	p.tick()
	assert_eq(_same_services(p), "")
	assert_true(p.world.item_works(table_node, 0))


func test_a_broken_queue_screen_or_mister_leaves_the_reach_as_a_fresh_build() -> void:
	var p: Park = Fixture.make_park()
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 14, 3, 0))
	assert_true(placed.ok, placed.error)
	var ride: int = int(placed.data.get("id", 0))
	assert_true(p.execute(RideArea.ride_gate(ride, "entrance", 15, 6, 2)).ok)
	var tiles: Array = [[15, 7, 0, -1], [15, 8, 0, -1], [14, 8, 0, -1], [13, 8, 0, -1]]
	assert_true(p.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved")).ok)
	var screen_node: int = Fixture.node_at(p, Vector2i(15, 8))
	var mister_node: int = Fixture.node_at(p, Vector2i(13, 8))
	assert_true(p.execute(WorldArea.item_place(screen_node, 1, "queue_screen")).ok)
	assert_true(p.execute(WorldArea.item_place(mister_node, 1, "queue_mister")).ok)
	p.rides.refresh_links(p, p.rides.ride(ride))
	p.tick()
	assert_true(p.services.screen_covers(Vector2i(15, 7)))
	assert_true(p.services.mister_covers(Vector2i(15, 7)))
	assert_eq(_same_services(p), "")
	_switch(p, Vector2i(15, 8), 1)
	p.tick()
	assert_false(p.services.screen_covers(Vector2i(15, 7)), "the broken screen reaches nothing")
	assert_true(p.services.mister_covers(Vector2i(15, 7)), "the mister still works")
	assert_eq(_same_services(p), "")
	_switch(p, Vector2i(15, 8), 1)
	_switch(p, Vector2i(13, 8), 1)
	p.tick()
	assert_true(p.services.screen_covers(Vector2i(15, 7)))
	assert_false(p.services.mister_covers(Vector2i(15, 7)))
	assert_eq(_same_services(p), "")
