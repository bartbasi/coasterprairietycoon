# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Day and night (DESIGN 16.6): the light cycle as a function of the tick,
## the night switch, f_night (7.4), the lit path count (7.22), and guests on
## unlit paths (7.6, T39). Numbers worked by hand in the comments.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

## A night tick: 7,200 is the first tick of the night phase.
const NIGHT: int = 7300


# The cycle -----------------------------------------------------------------------

func test_phases_follow_the_table() -> void:
	assert_eq(int(DayNight.phase_at(0)), int(DayNight.Phase.DAY), "a new park starts in the day")
	assert_eq(int(DayNight.phase_at(6599)), int(DayNight.Phase.DAY))
	assert_eq(int(DayNight.phase_at(6600)), int(DayNight.Phase.DUSK))
	assert_eq(int(DayNight.phase_at(7199)), int(DayNight.Phase.DUSK))
	assert_eq(int(DayNight.phase_at(7200)), int(DayNight.Phase.NIGHT))
	assert_eq(int(DayNight.phase_at(11399)), int(DayNight.Phase.NIGHT))
	assert_eq(int(DayNight.phase_at(11400)), int(DayNight.Phase.DAWN))
	assert_eq(int(DayNight.phase_at(11999)), int(DayNight.Phase.DAWN))
	assert_eq(int(DayNight.phase_at(12000)), int(DayNight.Phase.DAY), "the second cycle starts with day")
	assert_eq(DayNight.cycle_at(11999), 0)
	assert_eq(DayNight.cycle_at(12000), 1)
	assert_eq(DayNight.position_at(30123), 6123)
	# Only the night phase counts for rules.
	assert_false(DayNight.is_night_at(7199))
	assert_true(DayNight.is_night_at(7200))
	assert_false(DayNight.is_night_at(11400))
	assert_eq(DayNight.phase_name(DayNight.Phase.DUSK), "Dusk")
	assert_eq(DayNight.phase_id(DayNight.Phase.DAWN), "dawn")
	assert_eq(DayNight.ticks_to_next_phase(6500), 100)
	assert_eq(DayNight.ticks_to_next_phase(11999), 1)


func test_nights_per_year_and_the_five_month_pattern() -> void:
	# 12 months of 9,600 ticks is 115,200 ticks: 9.6 cycles. Count night starts.
	var nights: int = 0
	var year: int = SimClock.TICKS_PER_MONTH * 12
	for t: int in range(0, year * 5, 600):
		if DayNight.position_at(t) == DayNight.NIGHT_START:
			nights += 1
	assert_eq(nights, 48, "9.6 nights a year is 48 in 5 years")
	# The light cycle and the month line up again after 5 months.
	assert_eq((5 * SimClock.TICKS_PER_MONTH) % DayNight.CYCLE_TICKS, 0)


func test_darkness_eases_through_dusk_and_dawn() -> void:
	assert_eq(DayNight.darkness(0), 0.0)
	assert_eq(DayNight.darkness(6600), 0.0, "dusk starts from full day")
	# Halfway through dusk: smoothstep(0.5) = 0.5.
	assert_near(DayNight.darkness(6900), 0.5, 0.0001)
	# A quarter in: 3 x 0.25^2 - 2 x 0.25^3 = 0.15625.
	assert_near(DayNight.darkness(6750), 0.15625, 0.0001)
	assert_eq(DayNight.darkness(7200), 1.0)
	assert_eq(DayNight.darkness(9000), 1.0)
	assert_near(DayNight.darkness(11700), 0.5, 0.0001)
	assert_eq(DayNight.darkness(12000), 0.0)
	# The fraction draws between ticks: tick 6899 plus a whole tick is 6900.
	assert_near(DayNight.darkness(6899, 1.0), DayNight.darkness(6900), 0.000001)
	assert_true(DayNight.darkness(6899, 0.5) > DayNight.darkness(6899) and DayNight.darkness(6899, 0.5) < DayNight.darkness(6900))


func test_reduce_motion_spreads_each_change_over_twice_the_time() -> void:
	# Soft dusk runs 6,000 to 7,200: halfway is 6,600.
	assert_eq(DayNight.darkness(5999, 0.0, true), 0.0)
	assert_near(DayNight.darkness(6600, 0.0, true), 0.5, 0.0001)
	assert_eq(DayNight.darkness(7200, 0.0, true), 1.0)
	# Soft dawn runs 11,400 to 12,600: halfway is 12,000, the next day's start.
	assert_near(DayNight.darkness(12000, 0.0, true), 0.5, 0.0001)
	assert_near(DayNight.darkness(12599, 1.0, true), 0.0, 0.0001)
	assert_eq(DayNight.darkness(12600, 0.0, true), 0.0)
	# Never a jump: the largest change from one tick to the next stays small.
	var biggest: float = 0.0
	for soft: bool in [false, true]:
		for t: int in range(5900, 12700):
			biggest = maxf(biggest, absf(DayNight.darkness(t + 1, 0.0, soft) - DayNight.darkness(t, 0.0, soft)))
	assert_true(biggest < 0.003, "largest step %f" % biggest)


# The switch ----------------------------------------------------------------------

func test_the_switch_comes_from_the_scenario_and_defaults_off() -> void:
	var lib: DefLibrary = Fixture.library()
	var def: ScenarioDef = lib.scenarios.get("clover_meadow_slice")
	assert_not_null(def)
	assert_false(def.night, "Clover Meadow keeps the night rules off")
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, def)
	assert_false(p.day_night.enabled)
	var copy: ScenarioDef = _copy_def(def)
	copy.night = true
	var q: Park = Park.new(lib, 3)
	q.scenario.start(q, copy)
	assert_true(q.day_night.enabled, "ScenarioState.start passes the switch on through Weather.start")


func test_the_loader_reads_the_night_key() -> void:
	var root: String = SaveStore.parks_dir().path_join("dn_defs_scratch")
	DirAccess.make_dir_recursive_absolute(root.path_join("scenarios"))
	var file: FileAccess = FileAccess.open(root.path_join("scenarios/night_test.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"id": "night_test", "name": "Night test", "night": true}))
	file.close()
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(root)
	DirAccess.remove_absolute(root.path_join("scenarios/night_test.json"))
	DirAccess.remove_absolute(root.path_join("scenarios"))
	DirAccess.remove_absolute(root)
	assert_true(lib.scenarios.has("night_test"))
	assert_true(lib.scenarios["night_test"].night)
	assert_eq(Array(loader.errors), [])


func test_f_night_only_with_the_switch_and_only_at_night() -> void:
	var p: Park = Fixture.make_park()
	p.clock.tick = NIGHT
	assert_eq(p.day_night.f_night(p), 1000, "switch off: no change")
	p.day_night.enabled = true
	assert_eq(p.day_night.f_night(p), 800)
	p.clock.tick = 6900
	assert_eq(p.day_night.f_night(p), 1000, "dusk changes no rule")
	p.clock.tick = 11500
	assert_eq(p.day_night.f_night(p), 1000, "dawn changes no rule")


func test_arrival_rate_at_night_by_hand() -> void:
	# No rides: G_cap = 50. f_rating = 200 + 500 = 700, every other factor
	# 1000. 50 x 1000 = 50,000; x 700 / 1000 = 35,000; / 25 = 1,400 a day.
	# At night x 800 / 1000 = 28,000; / 25 = 1,120.
	var p: Park = Fixture.make_park()
	p.clock.tick = NIGHT
	assert_eq(p.guests._compute_rate(p), 1400, "switch off")
	p.day_night.enabled = true
	assert_eq(p.guests._compute_rate(p), 1120, "switch on, night")
	p.clock.tick = 100
	assert_eq(p.guests._compute_rate(p), 1400, "switch on, day")


# The lit path count ----------------------------------------------------------------

func test_a_lamp_lights_two_tiles_around_it() -> void:
	var p: Park = Fixture.make_park()
	p.day_night.enabled = true
	var node: int = Fixture.node_at(p, Vector2i(12, 10))
	p.world.set_item(node, 1, "lamp", false, 0, 0)
	p.day_night.mark_dirty()
	p.day_night.refresh(p)
	assert_eq(p.day_night.light_count(Vector2i(12, 10)), 1)
	assert_true(p.day_night.is_lit(Vector2i(14, 12)), "2 tiles away on both axes is lit")
	assert_true(p.day_night.is_lit(Vector2i(10, 8)))
	assert_false(p.day_night.is_lit(Vector2i(12, 13)), "3 tiles away is dark")
	assert_false(p.day_night.is_lit(Vector2i(15, 10)))
	# A second lamp on the same node counts again.
	p.world.set_item(node, 3, "lamp", false, 0, 0)
	p.day_night.mark_dirty()
	p.day_night.refresh(p)
	assert_eq(p.day_night.light_count(Vector2i(12, 11)), 2)
	# A bench is not a light.
	var other: int = Fixture.node_at(p, Vector2i(12, 18))
	p.world.set_item(other, 1, "bench", false, 0, 0)
	p.day_night.mark_dirty()
	p.day_night.refresh(p)
	assert_false(p.day_night.is_lit(Vector2i(12, 18)))


func test_a_broken_lamp_gives_no_light_until_it_is_repaired() -> void:
	var p: Park = Fixture.make_park()
	p.day_night.enabled = true
	var node: int = Fixture.node_at(p, Vector2i(12, 10))
	p.world.set_item(node, 1, "lamp", false, 0, 0)
	p.tick()
	assert_true(p.day_night.is_lit(Vector2i(12, 10)))
	p.world.break_item(node, 1)
	p.day_night.mark_dirty()
	p.tick()
	assert_false(p.day_night.is_lit(Vector2i(12, 10)), "broken: dark")
	p.staff.repair_item(p, node, 1, 0)
	p.tick()
	assert_true(p.day_night.is_lit(Vector2i(12, 10)), "the handyman's repair marks the count stale")


func test_rides_and_stalls_light_their_surroundings_and_commands_refresh_it() -> void:
	var p: Park = Fixture.make_park()
	p.day_night.enabled = true
	p.tick()
	assert_false(p.day_night.is_lit(Vector2i(14, 10)))
	# A stall on (13, 10) facing west onto the path, placed by command.
	var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 13, 10, 3))
	assert_true(placed.ok, placed.error)
	p.tick()
	assert_true(p.day_night.is_lit(Vector2i(15, 12)), "2 tiles from the stall")
	assert_false(p.day_night.is_lit(Vector2i(16, 10)), "3 tiles from the stall")
	# A flat ride lights its footprint and 2 tiles around it.
	var ride: CommandResult = p.execute(RideArea.ride_place("carousel", 15, 16, 0))
	assert_true(ride.ok, ride.error)
	p.tick()
	var r: Ride = p.rides.ride(int(ride.data["id"]))
	var far: Vector2i = r.tiles[r.tiles.size() - 1] + Vector2i(2, 2)
	assert_true(p.day_night.is_lit(far))
	assert_false(p.day_night.is_lit(far + Vector2i(1, 0)))
	assert_eq(p.day_night.light_count(r.tiles[0]), 1, "a ride counts once however many tiles it has")
	assert_true(p.execute(RideArea.ride_demolish(r.id)).ok)
	p.tick()
	assert_false(p.day_night.is_lit(far), "the count follows a demolish")


func test_with_the_switch_off_the_count_is_never_built() -> void:
	var p: Park = Fixture.make_park()
	var node: int = Fixture.node_at(p, Vector2i(12, 10))
	p.world.set_item(node, 1, "lamp", false, 0, 0)
	for i: int in 40:
		p.tick()
	assert_eq(p.day_night._count.size(), 0, "nothing is built for a park without night rules")
	assert_false(p.day_night.is_lit(Vector2i(12, 10)))


# Guests ----------------------------------------------------------------------------

## A guest with every need fine, so the only happiness change in a second is
## the dark (-0.3) or the "all fine" lift (+0.1, happiness under 750).
func _calm_guest(p: Park, tile: Vector2i) -> Guest:
	var g: Guest = Fixture.guest_on(p, tile)
	g.hunger = 100000
	g.thirst = 100000
	g.restroom = 0
	g.energy = 900000
	g.happiness = 700000
	g.max_visit_s = 100000
	g.arrived_tick = p.clock.tick - 20
	g.path_version = p.world.paths.version
	return g


func test_a_guest_on_an_unlit_path_at_night_loses_happiness_by_hand() -> void:
	var p: Park = Fixture.make_park()
	p.day_night.enabled = true
	p.clock.tick = NIGHT
	p.day_night.refresh(p)
	var g: Guest = _calm_guest(p, Vector2i(12, 10))
	p.guests._second(p, g, _beat(g, p.clock.tick))
	# 700,000 - 300 a second (unlit at night) and no +100, a negative row
	# applied. Happiness changes every other second by two seconds' worth.
	assert_eq(g.happiness, 699400)
	# With a lamp on its tile: 700,000 + 100 a second.
	var lit: Guest = _calm_guest(p, Vector2i(12, 16))
	p.world.set_item(Fixture.node_at(p, Vector2i(12, 16)), 1, "lamp", false, 0, 0)
	p.day_night.mark_dirty()
	p.day_night.refresh(p)
	p.guests._second(p, lit, _beat(lit, p.clock.tick))
	assert_eq(lit.happiness, 700200)


## now, or a second later when now is off the guest's beat.
func _beat(g: Guest, now: int) -> int:
	return now if GuestStore.on_beat(g, now) else now + SimClock.TICKS_PER_SECOND


func test_no_penalty_by_day_at_dusk_or_with_the_switch_off() -> void:
	for case: int in 3:
		var p: Park = Fixture.make_park()
		p.day_night.enabled = case != 2
		p.clock.tick = [100, 6900, NIGHT][case]
		p.day_night.refresh(p)
		var g: Guest = _calm_guest(p, Vector2i(12, 10))
		p.guests._second(p, g, _beat(g, p.clock.tick))
		assert_eq(g.happiness, 700200, "case %d" % case)


func test_t39_fires_on_unlit_paths_at_night_and_not_under_a_lamp() -> void:
	var p: Park = Fixture.make_park()
	p.day_night.enabled = true
	p.clock.tick = NIGHT
	p.world.set_item(Fixture.node_at(p, Vector2i(12, 16)), 1, "lamp", false, 0, 0)
	p.day_night.refresh(p)
	var dark: Guest = _calm_guest(p, Vector2i(12, 10))
	var lit: Guest = _calm_guest(p, Vector2i(12, 16))
	var dark_count: int = 0
	var lit_count: int = 0
	# 600 seconds: at 2% a second T39 comes about every 50 s, but the same
	# thought waits 300 s, so the dark guest has it once or twice.
	for s: int in 600:
		dark.happiness = 700000
		lit.happiness = 700000
		p.guests._second(p, dark, p.clock.tick)
		p.guests._second(p, lit, p.clock.tick)
		for t: Dictionary in dark.thoughts:
			if t["id"] == "T39" and int(t["tick"]) == p.clock.tick:
				dark_count += 1
		for t: Dictionary in lit.thoughts:
			if t["id"] == "T39":
				lit_count += 1
		p.clock.tick += SimClock.TICKS_PER_SECOND
		if not DayNight.is_night_at(p.clock.tick):
			break
	assert_true(dark_count >= 1 and dark_count <= 2, "T39 %d times in the dark" % dark_count)
	assert_eq(lit_count, 0, "never under a lamp")


# Save and load ---------------------------------------------------------------------

func test_the_switch_is_saved_and_an_old_save_loads_with_it_off() -> void:
	var p: Park = Fixture.make_park()
	p.day_night.enabled = true
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true))
	assert_eq(data["day_night"], {"night": true})
	var q: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_true(q.day_night.enabled)
	data.erase("day_night")
	var old: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(old, SaveStore.last_error)
	assert_false(old.day_night.enabled, "a save from before the switch plays without night rules")
	data["day_night"] = {"night": "yes"}
	var bad: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(bad)
	assert_false(bad.day_night.enabled, "a bad value falls back to off")


func test_a_park_saved_in_the_night_plays_on_like_the_unbroken_one() -> void:
	var p: Park = Fixture.make_park(21)
	p.day_night.enabled = true
	# The west end of the cross path, x 4 to 10, stays dark.
	for x: int in [15, 18]:
		p.world.set_item(Fixture.node_at(p, Vector2i(x, 14)), 0, "lamp", false, 0, 0)
	assert_true(p.execute(RideArea.stall_place("burger_stall", 13, 10, 3)).ok)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 14, 16, 0))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(p.execute(RideArea.ride_gate(id, "entrance", 13, 17, 3)).ok)
	assert_true(p.execute(RideArea.ride_gate(id, "exit", 13, 18, 3)).ok)
	var opened: CommandResult = p.execute(RideArea.ride_open(id))
	assert_true(opened.ok, opened.error)
	while p.clock.tick < NIGHT + 600:
		p.tick()
	assert_true(p.guests.in_park > 0, "guests came")
	assert_true(p.day_night.is_night(p))
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true)), p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	# On through the rest of the night and into the next day.
	var dark_thoughts: int = 0
	while p.clock.tick < 12400:
		p.tick()
		q.tick()
		for e: Dictionary in p.events.drain():
			if e["kind"] == "guest.thought" and e["data"]["id"] == "T39":
				dark_thoughts += 1
		q.events.drain()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "the loaded park stayed equal")
	assert_eq(Array(q.day_night._count), Array(p.day_night._count), "the rebuilt count is the same")
	assert_true(dark_thoughts > 0, "the night rules ran in this park")


func _copy_def(def: ScenarioDef) -> ScenarioDef:
	var copy: ScenarioDef = ScenarioDef.new()
	for prop: Dictionary in def.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			copy.set(str(prop["name"]), def.get(str(prop["name"])))
	return copy


## A command that moves no light source keeps the count without a rebuild,
## and the count always agrees with one built from scratch.
func test_the_light_count_agrees_with_a_fresh_one_after_changes() -> void:
	var p: Park = Fixture.make_park()
	p.day_night.enabled = true
	var node: int = Fixture.node_at(p, Vector2i(12, 10))
	p.world.set_item(node, 1, "lamp", false, 0, 0)
	p.tick()
	var z: int = p.world.corner(16, 6)
	var steps: Array[Callable] = [
		func() -> void: assert_true(p.execute(WorldArea.scenery_place("flower_bed", 15, 12, 0)).ok, "a bed"),
		func() -> void: assert_true(p.execute(WorldArea.path_place([[16, 6, z, -1], [17, 6, z, -1]], PathNode.KIND_PATH, "paved")).ok, "a path"),
		func() -> void: assert_true(p.execute(WorldArea.path_remove([node])).ok, "the lamp's piece goes"),
		func() -> void: assert_true(p.execute(RideArea.stall_place("burger_stall", 11, 13, 1)).ok, "a stall"),
	]
	for step: Callable in steps:
		step.call()
		p.tick()
		var fresh: DayNight = DayNight.new()
		fresh.enabled = true
		fresh.refresh(p)
		for y: int in p.world.height:
			for x: int in p.world.width:
				if p.day_night.light_count(Vector2i(x, y)) != fresh.light_count(Vector2i(x, y)):
					fail("tile %d,%d differs" % [x, y])
					return
	assert_false(p.day_night.is_lit(Vector2i(12, 8)), "no lamp left there")
