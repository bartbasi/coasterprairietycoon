# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The balance pass of 2026-12-24 (docs/design/tuning-2026-12-24.md): each
## test fails with the number from before.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


# DESIGN 7.3: lowest wanted intensity Moderate 0, Keen 1.00, Daredevil 2.50.
func test_lowest_wanted_intensity_by_thrill_class() -> void:
	assert_eq(GuestStore.THRILL_LO, PackedInt32Array([0, 0, 100, 250]))
	var park: Park = Fixture.make_park(5)
	var seen: Dictionary[int, int] = {}
	for i: int in 200:
		park.guests._spawn(park, park.clock.tick)
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		assert_eq(g.intensity_low, GuestStore.THRILL_LO[g.thrill_class], "class %d" % g.thrill_class)
		seen[g.thrill_class] = g.intensity_low
	assert_eq(seen.get(1, -1), 0, "a moderate guest takes any gentle ride")


## A guest whose range was saved before keeps it.
func test_a_saved_thrill_range_loads_as_it_was() -> void:
	var park: Park = Fixture.make_park(5)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.thrill_class = 3
	g.intensity_low = 400
	var back: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(park), park.defs)
	assert_eq(back.guests.guest(g.id).intensity_low, 400)


# DESIGN 7.4: slots are capped at three quarters of the capacity.
func test_slots_cap_at_three_quarters_of_capacity() -> void:
	# Gentle, excitement 200: the table gives 4000 + 1600 = 5600 hundredths.
	assert_eq(RideMath.slots("gentle", 200, 40, false), 30, "40 x 0.75")
	assert_eq(RideMath.slots("gentle", 200, 40, true), 39, "1.3 while young")
	assert_eq(RideMath.slots("gentle", 200, 1000, false), 56, "the table caps a big ride")


# DESIGN 7.6, 7.22: crowding from 36 guests in the 3 by 3 tiles (24 until
# the mood study of 2026-12-24).
func _happiness_after_second(count: int) -> int:
	var park: Park = Fixture.make_park(9)
	var first: Guest = null
	for i: int in count:
		var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
		if first == null:
			first = g
	# Every need fine, so the only change is crowding or the +0.1 lift.
	first.hunger = 100000
	first.thirst = 100000
	first.restroom = 0
	first.energy = 900000
	first.happiness = 700000
	first.max_visit_s = 100000
	first.arrived_tick = park.clock.tick - 20
	first.path_version = park.world.paths.version
	# Happiness changes every other second, by two seconds' worth.
	var now: int = park.clock.tick
	if not GuestStore.on_beat(first, now):
		now += SimClock.TICKS_PER_SECOND
	park.guests._second(park, first, now)
	return first.happiness


func test_crowding_starts_at_36() -> void:
	var alone: int = _happiness_after_second(1)
	assert_eq(_happiness_after_second(24), alone, "24 around is not crowded")
	assert_eq(_happiness_after_second(35), alone, "35 around is not crowded")
	assert_eq(alone, 700200, "alone: the +0.1 lift, two seconds' worth")
	assert_eq(_happiness_after_second(36), 699600, "36 is crowded: -0.2 a second, two seconds' worth")


func _bin_park() -> Array:
	var park: Park = Fixture.make_park(3)
	var node: int = Fixture.node_at(park, Vector2i(12, 14))
	assert_true(park.execute(WorldArea.item_place(node, 0, "litter_bin")).ok, "a bin")
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 15))
	g.container = true
	return [park, node, g]


# DESIGN 7.13, ROSTER 9: a bin holds 80.
func test_a_bin_holds_80() -> void:
	assert_eq(PathNode.BIN_SIZE, 80)
	assert_eq(GuestStore.BIN_SIZE, 80)
	assert_eq(StaffStore.BIN_SIZE, 80)
	var setup: Array = _bin_park()
	var park: Park = setup[0]
	var n: PathNode = park.world.paths.node(setup[1])
	var g: Guest = setup[2]
	n.item_fill[0] = 40
	park.guests._use_bin(park, g)
	assert_false(g.container, "a bin at 40 still takes it")
	assert_eq(n.item_fill[0], 41)
	assert_eq(park.guests.full_bin_count(park), 0)
	n.item_fill[0] = 79
	g.container = true
	park.guests._use_bin(park, g)
	assert_eq(n.item_fill[0], 80)
	assert_eq(park.guests.full_bin_count(park), 1, "full at 80")
	g.container = true
	park.guests._use_bin(park, g)
	assert_true(g.container, "a full bin takes no more")


## A save from before, with a bin past the old 40, loads as it is.
func test_a_bin_fuller_than_40_loads_and_is_not_full() -> void:
	var setup: Array = _bin_park()
	var park: Park = setup[0]
	park.world.paths.node(setup[1]).item_fill[0] = 55
	var data: Dictionary = SaveStore.park_to_dict(park)
	var back: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(back)
	assert_eq(back.world.paths.node(setup[1]).item_fill[0], 55)
	assert_eq(back.guests.full_bin_count(back), 0)
	assert_eq(SaveStore.state_hash(back), SaveStore.state_hash(park))


# DESIGN 7.13: a guest looks for a bin for 60 s before it drops the container.
func test_a_guest_looks_for_a_bin_for_60_seconds() -> void:
	var park: Park = Fixture.make_park(3)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 9))
	g.container = true
	var node: PathNode = park.world.paths.node(g.node)
	# Each update counts BEAT seconds of looking.
	for s: int in 60 / GuestStore.BEAT - 1:
		park.guests._use_bin(park, g)
	assert_true(g.container, "still looking after %d s" % (60 - GuestStore.BEAT))
	assert_eq(node.litter, 0)
	park.guests._use_bin(park, g)
	assert_false(g.container)
	assert_eq(node.litter, 1, "dropped at 60 s")


# DESIGN 12.2: litter is urgent for a handyman where guests see 3 or more
# pieces within 2 tiles.
func test_litter_guests_see_is_urgent_for_handymen() -> void:
	var park: Park = Fixture.make_park(3)
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	assert_true(hired.ok)
	var m: StaffMember = park.staff.member(int(hired.data["id"]))
	var a: int = Fixture.node_at(park, Vector2i(12, 10))
	var b: int = Fixture.node_at(park, Vector2i(12, 11))
	park.world.add_litter(a, 2)
	park.world.add_litter(b, 1)
	assert_eq(park.world.litter_near(a), 3, "3 within 2 tiles")
	var store: StaffStore = park.staff
	store._world = park.world
	store._near_job[0] = -1
	store._far_job[0] = -1
	store._offer_jobs(m, park.world.paths.node(a), 0)
	assert_eq(store._near_job[0], StaffStore.JOB_LITTER_3, "2 here and 1 beside are urgent")
	# 2 pieces alone are not.
	var c: int = Fixture.node_at(park, Vector2i(5, 14))
	park.world.add_litter(c, 2)
	store._near_job[0] = -1
	store._far_job[0] = -1
	store._offer_jobs(m, park.world.paths.node(c), 0)
	assert_eq(store._near_job[0], StaffStore.JOB_LITTER)


# DESIGN 15.1: a new park with something to research starts at Low.
func test_research_starts_at_low() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var def: ScenarioDef = lib.scenarios["clover_meadow_slice"]
	def.research = PackedStringArray(["bumper_cars"])
	# The rule without "research_funding". Parks 1 to 3 name "none" on
	# purpose; tests/sim/park/test_research_funding.gd covers the key.
	def.research_funding = ""
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, def)
	assert_eq(p.research.funding, Research.Funding.LOW)
	assert_eq(p.research.month_cost(), 15000, "$150 a month")


# DESIGN 7.11, ROSTER 7: a stall serves one guest every 2 s; restroom, first
# aid and cash machine keep their own times.
func test_stalls_serve_every_2_seconds() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var ids: Array = lib.stalls.keys()
	ids.sort()
	var kept: Dictionary = {"restroom": 6, "first_aid": 10, "cash_machine": 10}
	for id: Variant in ids:
		var s: StallDef = lib.stalls[id]
		if kept.has(str(id)):
			assert_ne(s.serve_s, 2, str(id))
		else:
			assert_eq(s.serve_s, 2, str(id))


# DESIGN 8.2: the thoughts that tell the player what to do.
func test_thought_texts() -> void:
	var texts: Dictionary = {
		"T23": "My feet hurt. A bench would be nice.",
		"T27": "I wish there were somewhere to sit down.",
		"T34": "This path is covered in litter. Where are the bins?",
		"T39": "It's too dark around here. Where are the lamps?",
		"T42": "It's so hot. I could do with a cold drink.",
		"T43": "Brr, it's chilly. Something hot to drink would help.",
		"T44": "I'm lost. I should have bought a map.",
	}
	for id: String in ["T23", "T27", "T34", "T39", "T42", "T43", "T44"]:
		assert_eq(str(Thoughts.TABLE[id][0]), str(texts[id]), id)
