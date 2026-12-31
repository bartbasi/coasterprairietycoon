# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guests at tables and drinking fountains (FEATURES F23, F25).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

## The table stands on the cross path at (14, 14), the guest starts at (12, 14).
const TABLE_TILE: Vector2i = Vector2i(14, 14)
const START: Vector2i = Vector2i(12, 14)


func _park() -> Park:
	var park: Park = Fixture.make_park()
	_add_def(park, "t_table", "table", 0, false)
	_add_def(park, "t_parasol", "table", 0, true)
	_add_def(park, "t_fountain", "fountain", 500, false)
	return park


func _add_def(park: Park, id: String, role: String, run: int, parasol: bool) -> void:
	var def: SceneryDef = SceneryDef.new()
	def.id = id
	def.name = id
	def.kind = "path_item"
	def.role = role
	def.build_cost = 10000
	def.run_cost = run
	def.parasol = parasol
	def.value = 1
	park.defs.scenery[id] = def


func _place(park: Park, tile: Vector2i, edge: int, def_id: String) -> int:
	var node: int = Fixture.node_at(park, tile)
	assert_true(park.execute(WorldArea.item_place(node, edge, def_id)).ok, def_id)
	park.services.refresh(park)
	return node


## A guest alone that has just bought a burger at its tile.
func _eater(park: Park, tile: Vector2i) -> Guest:
	var g: Guest = Fixture.guest_on(park, tile)
	g.holding = "burger_stall"
	g.eat_end_tick = park.clock.tick + 20 * SimClock.TICKS_PER_SECOND
	g.hunger = 0
	g.thirst = 0
	return g


func _litter_total(park: Park) -> int:
	var total: int = 0
	for id: int in park.world.paths.ids:
		total += park.world.paths.node(id).litter
	return total


func test_a_guest_with_food_sits_at_a_free_table_and_drops_no_litter() -> void:
	var park: Park = _park()
	var node: int = _place(park, TABLE_TILE, 0, "t_table")
	var g: Guest = _eater(park, START)
	assert_true(park.guests._sit_to_eat(park, g, park.clock.tick), "it heads for the table")
	assert_eq(g.goal, Guest.Goal.BENCH)
	assert_eq(g.goal_id, node * 4)
	var sat_at: int = -1
	var stood_at: int = -1
	for i: int in 40 * SimClock.TICKS_PER_SECOND:
		park.tick()
		if sat_at < 0 and g.state == Guest.State.SITTING:
			sat_at = park.clock.tick
		if sat_at >= 0 and g.state != Guest.State.SITTING:
			stood_at = park.clock.tick
			break
	assert_true(sat_at >= 0, "it sat down")
	assert_true(stood_at > sat_at, "and stood up again")
	assert_eq(g.holding, "", "the burger is eaten")
	assert_false(g.container, "the wrapper went in the table's bin")
	assert_eq(_litter_total(park), 0, "no litter")
	assert_true(stood_at <= g.eat_end_tick + 2 * SimClock.TICKS_PER_SECOND, "up once the food is gone")


func test_a_full_table_seats_nobody_more() -> void:
	var park: Park = _park()
	var node: int = _place(park, TABLE_TILE, 0, "t_table")
	park.guests._bench_use[node * 4] = GuestStore.TABLE_SEATS
	var g: Guest = _eater(park, START)
	assert_false(park.guests._sit_to_eat(park, g, park.clock.tick), "all four seats taken")
	park.guests._bench_use[node * 4] = GuestStore.TABLE_SEATS - 1
	assert_true(park.guests._sit_to_eat(park, g, park.clock.tick), "one seat free")


func test_a_broken_table_seats_nobody() -> void:
	var park: Park = _park()
	var node: int = _place(park, TABLE_TILE, 0, "t_table")
	assert_true(park.world.break_item(node, 0))
	park.services.refresh(park)
	var g: Guest = _eater(park, START)
	assert_false(park.guests._sit_to_eat(park, g, park.clock.tick))


func test_no_table_near_means_eating_on_the_way() -> void:
	var park: Park = _park()
	_place(park, Vector2i(19, 14), 0, "t_table")
	var g: Guest = _eater(park, Vector2i(12, 18))
	assert_false(park.guests._sit_to_eat(park, g, park.clock.tick), "the table is out of reach")


func test_a_bench_is_not_a_table_to_eat_at_but_a_table_is_a_seat_to_rest() -> void:
	var park: Park = _park()
	_place(park, TABLE_TILE, 0, "bench")
	var g: Guest = _eater(park, START)
	assert_false(park.guests._sit_to_eat(park, g, park.clock.tick), "only tables")
	var park2: Park = _park()
	var node: int = _place(park2, TABLE_TILE, 0, "t_table")
	var tired: Guest = Fixture.guest_on(park2, START)
	tired.energy = 100000
	assert_true(park2.guests._choose_bench(park2, tired, park2.clock.tick), "a tired guest takes a table seat")
	assert_eq(tired.goal_id, node * 4)


func _seated(park: Park, def_id: String) -> Guest:
	var node: int = _place(park, START, 0, def_id)
	var g: Guest = Fixture.guest_on(park, START)
	g.goal = Guest.Goal.BENCH
	g.goal_id = node * 4
	g.state = Guest.State.SITTING
	park.guests._bench_use[node * 4] = 1
	# Tired, so it stays seated for the test (rested guests stand up).
	g.energy = 500000
	g.thirst = 0
	return g


func test_parasol_seats_slow_thirst_in_the_heat() -> void:
	var rises: Array[int] = []
	for def_id: String in ["t_parasol", "t_table"]:
		var park: Park = _park()
		park.weather.temperature = 30
		var g: Guest = _seated(park, def_id)
		park.guests._tick_reads(park)
		park.guests._second(park, g, park.clock.tick)
		rises.append(g.thirst)
	assert_true(rises[1] > 0)
	assert_eq(rises[0], rises[1] * GuestStore.PARASOL_THIRST_PERCENT / 100, "70% under the parasol")


func test_parasol_seats_stay_dry_in_the_rain() -> void:
	var after: Array[int] = []
	for def_id: String in ["t_parasol", "t_table"]:
		var park: Park = _park()
		park.weather.kind = Weather.Kind.HEAVY_RAIN
		var g: Guest = _seated(park, def_id)
		g.happiness = 500000
		park.guests._tick_reads(park)
		# The weather part runs on the guest's beat: try two seconds.
		park.guests._second(park, g, park.clock.tick)
		park.guests._second(park, g, park.clock.tick + SimClock.TICKS_PER_SECOND)
		after.append(g.happiness)
	assert_true(after[1] < 500000, "soaked at a plain table")
	assert_true(after[0] > after[1], "dry under the parasol: %s" % [after])


func test_a_very_thirsty_guest_drinks_at_a_fountain() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(16, 14), 1, "t_fountain")
	var g: Guest = Fixture.guest_on(park, START)
	g.thirst = 750000
	Fixture.build_fields(park, [node])
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal, Guest.Goal.FOUNTAIN, "it heads for the fountain")
	assert_eq(g.goal_id, node * 4 + 1)
	var cash: int = g.cash
	var drank: bool = false
	for i: int in 30 * SimClock.TICKS_PER_SECOND:
		park.tick()
		if g.goal != Guest.Goal.FOUNTAIN:
			drank = true
			break
	assert_true(drank, "it drank and walked on")
	# 750 - 250, plus a few seconds of thirst on the way.
	assert_true(g.thirst >= 500000 and g.thirst < 540000, "thirst %d" % g.thirst)
	assert_eq(g.cash, cash, "free")


## A fountain scores with weather weight 0.5 (FOUNTAIN_WEATHER_WEIGHT), so a
## drink stall a little further off wins and still sells (F25).
func test_a_drink_stall_a_little_further_wins_over_a_fountain() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(16, 14), 1, "t_fountain")
	var placed: CommandResult = park.execute(RideArea.stall_place("soft_drink_stall", 11, 8, 1))
	assert_true(placed.ok, "stall placed: %s" % placed.error)
	if not placed.ok:
		return
	var stall: Stall = park.stalls.stall(int(placed.data["id"]))
	park.stalls.tick(park)
	assert_ne(stall.node, 0, "faces the path")
	Fixture.build_fields(park, [node, stall.node])
	var g: Guest = Fixture.guest_on(park, START)
	g.thirst = 750000
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal, Guest.Goal.STALL, "the stall six tiles off beats the fountain four tiles off")
	assert_eq(g.goal_id, stall.id)


func test_a_guest_at_600_walks_past() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(16, 14), 1, "t_fountain")
	var g: Guest = Fixture.guest_on(park, START)
	g.thirst = 600000
	Fixture.build_fields(park, [node])
	assert_false(park.guests._seek(park, g, GuestStore.NEED_THIRST, park.clock.tick))
	assert_ne(g.goal, Guest.Goal.FOUNTAIN)


func test_a_broken_fountain_gives_nothing() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(16, 14), 1, "t_fountain")
	assert_true(park.world.break_item(node, 1))
	park.services.refresh(park)
	var g: Guest = Fixture.guest_on(park, START)
	g.thirst = 750000
	Fixture.build_fields(park, [node])
	assert_false(park.guests._seek(park, g, GuestStore.NEED_THIRST, park.clock.tick))


func test_one_guest_at_a_time_and_the_use_survives_a_save() -> void:
	var park: Park = _park()
	var node: int = _place(park, START, 1, "t_fountain")
	var key: int = node * 4 + 1
	var a: Guest = Fixture.guest_on(park, START)
	var b: Guest = Fixture.guest_on(park, START)
	for g: Guest in [a, b]:
		g.thirst = 750000
		park.guests._set_goal(g, Guest.Goal.FOUNTAIN, key, node, 0, park.clock.tick)
	park.guests._at_fountain(park, a, park.clock.tick)
	park.guests._at_fountain(park, b, park.clock.tick)
	assert_eq(park.guests._fountain_use[key].x, a.id, "the first one drinks")
	var data: Dictionary = park.guests.to_dict()
	assert_true(data.has("fountain_use"), "saved while in use")
	var copy: GuestStore = GuestStore.new()
	assert_true(copy.from_dict(park, JSON.parse_string(JSON.stringify(data))))
	assert_eq(copy._fountain_use.get(key, Vector2i.ZERO), park.guests._fountain_use[key], "read back")
	var hostile: Dictionary = data.duplicate(true)
	hostile["fountain_use"] = [[key, 999999, 5], ["x", 1, 2], [key, a.id, -3], 7]
	var copy2: GuestStore = GuestStore.new()
	assert_true(copy2.from_dict(park, JSON.parse_string(JSON.stringify(hostile))))
	assert_true(copy2._fountain_use.is_empty(), "bad rows are dropped")


func test_a_park_without_fountains_saves_no_fountain_use() -> void:
	var park: Park = _park()
	assert_false(park.guests.to_dict().has("fountain_use"))
