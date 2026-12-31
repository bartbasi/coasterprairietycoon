# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Vandalism, security guards and path item repairs (DESIGN 7.16, 12.2, 12.4,
## 7.22, ECONOMY 7).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _park(vandalism: bool = true) -> Park:
	var park: Park = Fixture.make_park()
	park.staff.vandalism = vandalism
	return park


func _hire(park: Park, kind: String) -> StaffMember:
	var result: CommandResult = park.execute(StaffArea.staff_hire(kind))
	assert_true(result.ok, "hired: %s" % result.error)
	return park.staff.member(int(result.data.get("id", 0))) if result.ok else null


func _place(park: Park, tile: Vector2i, edge: int, def_id: String) -> int:
	var node: int = Fixture.node_at(park, tile)
	var result: CommandResult = park.execute(WorldArea.item_place(node, edge, def_id))
	assert_true(result.ok, "placed %s: %s" % [def_id, result.error])
	return node


## Runs a guest's once per second update n times with its happiness and state
## held, and returns how many items on its node broke.
func _seconds(park: Park, g: Guest, happiness: int, n: int) -> int:
	var node: PathNode = park.world.paths.node(g.node)
	for i: int in n:
		g.happiness = happiness
		g.state = Guest.State.WANDERING
		g.unhappy_s = 0
		# Needs held fine, so the update itself moves happiness by +0.1 at most.
		g.hunger = 0
		g.thirst = 0
		g.restroom = 0
		g.nausea = 0
		g.energy = 1000000
		park.clock.tick += SimClock.TICKS_PER_SECOND
		park.guests._second(park, g, park.clock.tick)
		if g.node != node.id:
			fail("the guest moved off its piece")
			return -1
	var broken: int = 0
	for edge: int in 4:
		if node.items[edge] != "" and node.item_broken[edge] != 0:
			broken += 1
	return broken


func test_an_unhappy_guest_breaks_an_item_on_its_piece() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(12, 10), 1, "bench")
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 10))
	park.events.drain()
	# 0.2% per second: 5,000 seconds leave about a 1 in 22,000 chance of none.
	assert_eq(_seconds(park, g, 200000, 5000), 1, "broken")
	assert_true(park.world.item_broken(node, 1))
	assert_false(park.world.item_works(node, 1))
	var found: bool = false
	for e: Dictionary in park.events.drain():
		if e["kind"] == "world.item_broken":
			found = true
			assert_eq(int(e["data"]["node"]), node)
			assert_eq(int(e["data"]["edge"]), 1)
			assert_eq(str(e["data"]["def"]), "bench")
			assert_eq(int(e["data"]["guest"]), g.id)
	assert_true(found, "the UI hears about it")


func test_guests_at_250_or_more_break_nothing() -> void:
	var park: Park = _park()
	_place(park, Vector2i(12, 10), 1, "bench")
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 10))
	assert_eq(_seconds(park, g, 250000, 5000), 0)


func test_no_vandalism_when_the_scenario_has_it_off() -> void:
	var park: Park = _park(false)
	_place(park, Vector2i(12, 10), 1, "bench")
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 10))
	assert_eq(_seconds(park, g, 160000, 5000), 0)


func test_the_shipped_slice_has_no_vandalism_and_no_guards() -> void:
	var lib: DefLibrary = Fixture.library()
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
	assert_false(p.staff.vandalism, "Clover Meadow stays gentle")
	assert_eq(p.check(StaffArea.staff_hire("security")).error, "not_available")
	var def: ScenarioDef = ScenarioDef.new()
	def.vandalism = true
	p.staff.start(p, def)
	assert_true(p.staff.vandalism)


func test_a_guard_covers_a_square_and_stops_vandalism() -> void:
	var park: Park = _park()
	assert_true(park.check(StaffArea.staff_hire("security")).ok)
	var guard: StaffMember = _hire(park, "security")
	assert_eq(guard.cover, Fixture.GATE, "the square starts at the gate")
	assert_eq(park.staff.guard_radius(1), 6)
	assert_eq(park.staff.guard_radius(3), 10)
	assert_true(park.staff.deterred(Vector2i(12, 14)))
	assert_true(park.staff.deterred(Vector2i(18, 14)), "6 tiles is inside")
	assert_false(park.staff.deterred(Vector2i(19, 14)), "7 tiles is outside")
	assert_false(park.staff.deterred(Vector2i(12, 8)))
	# Hold the guard still at the gate, then a vandal next to it does nothing.
	park.staff._hold(guard, park.clock.tick)
	var node: int = _place(park, Vector2i(12, 16), 0, "bench")
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 16))
	assert_eq(_seconds(park, g, 100000, 5000), 0, "deterred")
	assert_false(park.world.item_broken(node, 0))


func test_the_cover_follows_the_guard_and_goes_when_fired() -> void:
	var park: Park = _park()
	var guard: StaffMember = _hire(park, "security")
	var other: StaffMember = _hire(park, "security")
	for i: int in 4000:
		park.tick()
	assert_true(guard.cover.x >= 0)
	assert_eq(guard.cover, park.world.paths.node(guard.node).tile, "centered where it walks")
	_assert_cover_counts(park)
	assert_true(park.execute(StaffArea.staff_fire(guard.id)).ok)
	assert_true(park.execute(StaffArea.staff_fire(other.id)).ok)
	for y: int in park.world.height:
		for x: int in park.world.width:
			if park.staff.guard_cover(Vector2i(x, y)) != 0:
				fail("cover left at %d, %d" % [x, y])
				return


## The grid matches a count made from scratch.
func _assert_cover_counts(park: Park) -> void:
	for y: int in park.world.height:
		for x: int in park.world.width:
			var want: int = 0
			for id: int in park.staff.ids:
				var m: StaffMember = park.staff.member(id)
				if m.kind == "security" and absi(m.cover.x - x) <= m.cover_r and absi(m.cover.y - y) <= m.cover_r:
					want += 1
			if park.staff.guard_cover(Vector2i(x, y)) != want:
				fail("cover at %d, %d is %d, want %d" % [x, y, park.staff.guard_cover(Vector2i(x, y)), want])
				return


func test_guard_wages_and_hiring_fee() -> void:
	var park: Park = _park()
	var cash: int = park.finance.cash
	var guard: StaffMember = _hire(park, "security")
	assert_eq(park.finance.cash, cash - 5000)
	for day: int in 8:
		park.clock.tick = day * SimClock.TICKS_PER_DAY + SimClock.TICKS_PER_DAY - 1
		park.staff.end_day(park)
	assert_eq(park.finance.source_total("L28", guard.id, 0), -15000, "ECONOMY 7: $150 a month")


func test_a_broken_item_does_nothing() -> void:
	var park: Park = _park()
	var bench_node: int = _place(park, Vector2i(12, 10), 1, "bench")
	var bin_node: int = _place(park, Vector2i(12, 12), 1, "litter_bin")
	var scenery: int = park.world.scenery_near(Vector2i(12, 10))
	assert_eq(scenery, 1, "a working bench counts its scenery value")
	assert_true(park.world.bins_near(bin_node).has(bin_node * 4 + 1))
	assert_true(park.world.break_item(bench_node, 1))
	assert_false(park.world.break_item(bench_node, 1), "already broken")
	assert_true(park.world.break_item(bin_node, 1))
	assert_eq(park.world.scenery_near(Vector2i(12, 10)), 0, "no scenery value while broken")
	assert_false(park.world.bins_near(bin_node).has(bin_node * 4 + 1), "no bin while broken")
	assert_eq(park.guests._free_bench(park, park.world.paths.node(bench_node)), 0, "no seat while broken")
	assert_eq(park.world.broken_count(), 2)
	assert_eq(park.world.broken_near(Fixture.node_at(park, Vector2i(12, 14))), 1, "2 tiles from the bin")
	assert_eq(park.world.broken_near(Fixture.node_at(park, Vector2i(12, 11))), 2)
	assert_eq(park.world.broken_near(Fixture.node_at(park, Vector2i(12, 15))), 0, "3 tiles away")
	assert_true(park.world.repair_item(bench_node, 1, false))
	assert_true(park.world.repair_item(bin_node, 1, true))
	assert_eq(park.world.scenery_near(Vector2i(12, 10)), 1)
	assert_true(park.world.bins_near(bin_node).has(bin_node * 4 + 1))
	assert_eq(park.world.broken_count(), 0)
	assert_eq(park.world.broken_near(Fixture.node_at(park, Vector2i(12, 11))), 0)


func test_a_broken_item_nearby_costs_happiness_and_brings_t37() -> void:
	var park: Park = _park(false)
	var node: int = _place(park, Vector2i(12, 10), 1, "litter_bin")
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 11))
	g.happiness = 500000
	# Happiness changes on the guest's beat, every other second, by two
	# seconds' worth (GuestStore.BEAT).
	park.clock.tick += SimClock.TICKS_PER_SECOND
	if not GuestStore.on_beat(g, park.clock.tick):
		park.clock.tick += SimClock.TICKS_PER_SECOND
	park.guests._second(park, g, park.clock.tick)
	assert_eq(g.happiness, 500200, "all fine: +0.1 a second")
	park.world.break_item(node, 1)
	var said: bool = false
	for i: int in 400:
		var before: int = g.happiness
		park.clock.tick += GuestStore.BEAT * SimClock.TICKS_PER_SECOND
		park.guests._second(park, g, park.clock.tick)
		var thought: bool = not g.thoughts.is_empty() and g.thoughts[0]["id"] == "T37" and int(g.thoughts[0]["tick"]) == park.clock.tick
		if thought:
			said = true
			assert_eq(int(g.thoughts[0]["subject"]), 2, "names the bin")
			assert_eq(g.happiness, before - 400 - 5000)
		else:
			assert_eq(g.happiness, before - 400, "-0.2 a second")
		if said:
			break
	assert_true(said, "T37 at 2% a second")
	assert_eq(Thoughts.text(park, "T37", 2), "Someone has smashed the litter bin.")
	assert_eq(Thoughts.text(park, "T37", 1), "Someone has smashed the bench.")


func test_a_sitting_guest_gets_up_when_its_bench_breaks() -> void:
	var park: Park = _park(false)
	var node: int = _place(park, Vector2i(12, 10), 1, "bench")
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 10))
	g.goal = Guest.Goal.BENCH
	g.goal_id = node * 4 + 1
	g.goal_node = node
	park.guests._at_bench(park, g, park.clock.tick)
	assert_eq(g.state, Guest.State.SITTING)
	g.energy = 100000
	park.world.break_item(node, 1)
	park.clock.tick += SimClock.TICKS_PER_SECOND
	park.guests._second(park, g, park.clock.tick)
	assert_ne(g.state, Guest.State.SITTING)
	assert_eq(park.guests._bench_users(node * 4 + 1), 0)


func test_a_handyman_repairs_a_broken_item_for_half_its_price() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(12, 12), 1, "bench")
	park.world.break_item(node, 1)
	var m: StaffMember = _hire(park, "handyman")
	park.events.drain()
	var seen_job: bool = false
	for i: int in 3000:
		park.tick()
		if m.job == "repair_item":
			seen_job = true
			assert_eq(m.job_target, node * 4 + 1)
		if park.world.item_works(node, 1):
			break
	assert_true(seen_job)
	assert_true(park.world.item_works(node, 1), "repaired")
	assert_eq(park.finance.source_total("L33", 0, 0), -3000, "half of $60")
	var cost: int = -1
	for e: Dictionary in park.events.drain():
		if e["kind"] == "world.item_repaired":
			cost = int(e["data"]["cost"])
			assert_eq(int(e["data"]["staff"]), m.id)
	assert_eq(cost, 3000)
	assert_eq(StaffStore.repair_cost(park.defs.scenery_item("lamp")), 2000)


func test_repairs_come_after_big_litter_and_before_half_bins() -> void:
	var park: Park = _park()
	var bench: int = _place(park, Vector2i(12, 18), 1, "bench")
	park.world.break_item(bench, 1)
	var bin: int = _place(park, Vector2i(12, 19), 1, "litter_bin")
	park.world.paths.node(bin).item_fill[1] = 30
	var litter: int = Fixture.node_at(park, Vector2i(12, 12))
	park.world.add_litter(litter, 3)
	var m: StaffMember = _hire(park, "handyman")
	Fixture.run(park, 30)
	assert_eq(m.job, "sweep", "litter on a tile with 3 or more first")
	for i: int in 3000:
		park.tick()
		if m.job != "sweep":
			break
	assert_eq(m.job, "repair_item", "then the repair, before the half full bin")


func test_removing_a_broken_item_and_undo_bring_it_back_broken() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(12, 10), 1, "bench")
	park.world.break_item(node, 1)
	var removed: CommandResult = park.execute(WorldArea.item_remove(node, 1))
	assert_true(removed.ok, removed.error)
	assert_eq(park.world.broken_count(), 0)
	var back: CommandResult = park.execute(removed.inverse[0])
	assert_true(back.ok, back.error)
	assert_true(park.world.item_broken(node, 1), "undo is not a free repair")
	# The same through a path demolish and its undo.
	var gone: CommandResult = park.execute(WorldArea.path_remove([node]))
	assert_true(gone.ok, gone.error)
	assert_eq(park.world.broken_count(), 0)
	assert_eq(park.world.broken_near(Fixture.node_at(park, Vector2i(12, 11))), 0)
	var restored: CommandResult = park.execute(gone.inverse[0])
	assert_true(restored.ok, restored.error)
	assert_true(park.world.item_broken(node, 1))
	assert_eq(park.world.broken_near(Fixture.node_at(park, Vector2i(12, 11))), 1)


func test_broken_items_and_guards_save_and_load() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(12, 10), 1, "bench")
	_place(park, Vector2i(12, 12), 3, "litter_bin")
	park.world.break_item(node, 1)
	_hire(park, "security")
	for i: int in 500:
		park.tick()
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	assert_true(q.staff.vandalism)
	assert_true(q.world.item_broken(node, 1))
	assert_eq(q.world.broken_items(), park.world.broken_items())
	assert_eq(q.world.scenery_near(Vector2i(12, 10)), park.world.scenery_near(Vector2i(12, 10)))
	for y: int in park.world.height:
		for x: int in park.world.width:
			var t: Vector2i = Vector2i(x, y)
			if q.staff.guard_cover(t) != park.staff.guard_cover(t) or q.world.broken_near(Fixture.node_at(q, t)) != park.world.broken_near(Fixture.node_at(park, t)):
				fail("counters differ after load at %d, %d" % [x, y])
				return
	for i: int in 2000:
		park.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park), "plays on the same")


func test_bad_saved_flags_fall_back() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(12, 10), 1, "bench")
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park), "", true, true))
	for d: Variant in data["world"]["paths"]["nodes"]:
		if int((d as Dictionary)["id"]) == node:
			d["item_broken"] = [1, 7, "x", 1]
	data["staff"]["vandalism"] = "yes"
	var q: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_false(q.world.item_broken(node, 0), "no item there, so no flag")
	assert_false(q.world.item_broken(node, 1), "7 is not a flag")
	assert_eq(q.world.broken_count(), 0)
	assert_false(q.staff.vandalism)


## A normal happy slice park with vandalism switched on still sees none:
## nobody walks around under 250 happiness.
func test_a_normal_slice_park_sees_no_vandalism_even_switched_on() -> void:
	var lib: DefLibrary = Fixture.library()
	var def: ScenarioDef = lib.scenarios["clover_meadow_slice"]
	def.vandalism = true
	def.climate = "temperate"
	var p: Park = Park.new(lib, 23)
	p.scenario.start(p, def)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 20, 26, 0))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(p.execute(RideArea.ride_gate(id, "entrance", 20, 29, 2)).ok)
	assert_true(p.execute(RideArea.ride_gate(id, "exit", 22, 29, 2)).ok)
	assert_true(p.execute(RideArea.ride_open(id)).ok)
	assert_true(p.execute(RideArea.stall_place("burger_stall", 23, 31, 0)).ok)
	assert_true(p.execute(RideArea.stall_place("soft_drink_stall", 25, 31, 0)).ok)
	for y: int in [32, 34, 36, 38]:
		var node: int = p.world.paths.nodes_at(Vector2i(24, y))[0].id
		assert_true(p.execute(WorldArea.item_place(node, 1, "bench")).ok)
		assert_true(p.execute(WorldArea.item_place(node, 3, "litter_bin")).ok)
	var breaks: int = 0
	for day: int in 8:
		for i: int in SimClock.TICKS_PER_DAY:
			p.tick()
		for e: Dictionary in p.events.drain():
			if e["kind"] == "world.item_broken":
				breaks += 1
	assert_true(p.guests.in_park >= 5, "guests came: %d" % p.guests.in_park)
	assert_eq(breaks, 0)
	assert_eq(p.world.broken_count(), 0)
