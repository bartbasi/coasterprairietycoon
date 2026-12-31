# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Starting a park from a scenario's map recipe (SCENARIOS 24.1), and the
## objective, milestones, win and loss (DESIGN 20).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

var _lib: DefLibrary


func before_each() -> void:
	_lib = DefLoader.new().load_all()


func _slice() -> Park:
	var p: Park = Park.new(_lib, 11)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, _lib.scenarios["clover_meadow_slice"])
	return p


func test_slice_map_is_built_from_the_recipe() -> void:
	var p: Park = _slice()
	var w: World = p.world
	assert_eq(Vector2i(w.width, w.height), Vector2i(64, 48))
	assert_eq(p.park_name, "Clover Meadow")
	assert_eq(p.clock.start_month, 2)
	assert_true(w.is_owned(Vector2i(4, 2)))
	assert_true(w.is_owned(Vector2i(59, 41)))
	assert_false(w.is_owned(Vector2i(3, 2)))
	assert_false(w.is_owned(Vector2i(24, 42)))
	# Hill on corner (0, 48): 12 + 5. Its edge at d = r adds nothing.
	assert_eq(w.corner(0, 48), 17)
	assert_eq(w.corner(6, 48), 12)
	assert_eq(w.corner(20, 20), 12)
	# The 4 m rule holds on every tile.
	for y: int in w.height:
		for x: int in w.width:
			var t: Vector2i = Vector2i(x, y)
			if w.tile_top(t) - w.tile_low(t) > 4:
				fail("tile %s breaks the 4 m rule" % t)
				return


func test_gate_road_and_start_path() -> void:
	var p: Park = _slice()
	var w: World = p.world
	assert_eq(w.gate_tile, Vector2i(24, 41))
	assert_eq(w.gate_dir, 2)
	var gate: PathNode = w.paths.node(w.gate_node)
	assert_not_null(gate)
	assert_eq(gate.tile, Vector2i(24, 41))
	var arrival: PathNode = w.paths.node(w.arrival_node)
	assert_eq(arrival.tile, Vector2i(24, 47))
	assert_eq(arrival.kind, PathNode.KIND_ROAD)
	for x: int in [23, 24, 25]:
		var t: Vector2i = Vector2i(x, 41)
		assert_eq(w.tile_low(t), 12)
		assert_eq(w.tile_top(t), 12)
		var gate_here: bool = false
		for e: Dictionary in w.elements_at(t):
			if int(e["kind"]) == World.EL_GATE:
				gate_here = true
		assert_true(gate_here, "gate element on %s" % t)
	# Linked from the arrival point through the gate to the crossbar.
	var walked: int = 0
	var at: PathNode = arrival
	while at != null and at.links[0] != 0 and walked < 30:
		at = w.paths.node(at.links[0])
		walked += 1
	assert_eq(at.tile, Vector2i(24, 30))
	assert_eq(walked, 17)
	assert_ne(at.links[1], 0, "the crossbar runs east")
	assert_ne(at.links[3], 0, "and west")
	assert_eq(w.paths.node(gate.links[2]).kind, PathNode.KIND_ROAD)


func test_trees_are_scattered_clear_of_the_paths() -> void:
	var p: Park = _slice()
	var w: World = p.world
	var inside: int = 0
	var outside: int = 0
	for id: int in w.scenery_ids:
		var item: Dictionary = w.scenery_item(id)
		var t: Vector2i = item["tile"]
		if w.is_owned(t):
			inside += 1
		else:
			outside += 1
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				if not w.paths.ids_at(t + Vector2i(dx, dy)).is_empty():
					fail("tree at %s is beside a path" % t)
	assert_true(outside >= 70, "the trees and the scatter areas: %d outside" % outside)
	assert_eq(inside, 0, "Clover Meadow's own land stays free (SCENARIOS 26.2)")
	# The "trees" list alone: 70, all off the owned land. The scatter areas
	# (SCENARIOS 27) may stand anywhere.
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	var trees_only: ScenarioDef = ScenarioDef.new()
	trees_only.id = "trees_only"
	trees_only.map_size = def.map_size
	trees_only.map = def.map.duplicate(true)
	trees_only.map.erase("scatter")
	var placed: Array[Dictionary] = ScenarioState.map_scenery(_lib, trees_only)
	var off: int = 0
	for item: Dictionary in placed:
		off += 0 if w.is_owned(Vector2i(int(item["x"]), int(item["y"]))) else 1
	assert_eq(placed.size(), 70)
	assert_eq(off, 70)
	var again: Park = _slice()
	assert_eq(again.world.scenery_ids, w.scenery_ids)
	assert_eq(JSON.stringify(again.world.to_dict(), "", true), JSON.stringify(w.to_dict(), "", true), "the same recipe gives the same map")


## The slice's guest goal, from the data (the designer tunes it).
func _target(p: Park) -> int:
	return int(p.scenario.def.objective["target"])


func test_money_and_admission_at_the_start() -> void:
	var p: Park = _slice()
	assert_eq(p.finance.cash, 5000000)
	assert_eq(int(p.finance.month_totals(0)["L01"]), 5000000)
	assert_eq(p.finance.admission, "rides")
	assert_eq(p.finance.entrance_fee, 0)
	assert_true(p.scenario.park_open)
	var obj: Dictionary = p.scenario.objective(p)
	assert_eq(String(obj["kind"]), "guests")
	assert_eq(int(obj["target"]), _target(p))
	assert_true(_target(p) > 0)
	assert_eq(str(obj["deadline"]), "End of December, Year 1")
	assert_eq(int(obj["months_left"]), 10)
	assert_eq(p.scenario.milestones(p).size(), 5)


func test_hill_profile_in_integers() -> void:
	assert_eq(ScenarioState.hill_height(8, 7, 0), 8)
	assert_eq(ScenarioState.hill_height(8, 7, 49), 0)
	# d = 4: q = 33, 8 x 1089 / 2401 = 3.63, rounds to 4.
	assert_eq(ScenarioState.hill_height(8, 7, 16), 4)
	assert_eq(ScenarioState.hill_height(-8, 7, 16), -4)


func test_milestones_and_a_win() -> void:
	var p: Park = _slice()
	p.events.drain()
	# The two guest milestones and the goal, as the designer set them.
	var first: int = int(p.scenario.def.milestones[3]["target"])
	var second: int = int(p.scenario.def.milestones[4]["target"])
	assert_true(first < second and second <= _target(p), "milestones %d, %d below the goal %d" % [first, second, _target(p)])
	p.guests.in_park = first
	p.clock.tick = SimClock.TICKS_PER_DAY - 1
	p.scenario.end_day(p)
	var list: Array[Dictionary] = p.scenario.milestones(p)
	assert_true(bool(list[3]["done"]), "%d guests" % first)
	assert_false(bool(list[4]["done"]))
	assert_eq(int(list[4]["now"]), first)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING)
	p.guests.in_park = _target(p)
	p.clock.tick = 2 * SimClock.TICKS_PER_DAY - 1
	p.tick()
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON)
	var kinds: PackedStringArray = PackedStringArray()
	for e: Dictionary in p.events.drain():
		kinds.append(str(e["kind"]))
	assert_true(kinds.has("scenario.milestone"))
	assert_true(kinds.has("scenario.won"))
	assert_false(kinds.has("scenario.lost"))


func test_open_rides_and_food_and_drink_milestones() -> void:
	var p: Park = _slice()
	var c: CommandResult = p.execute(RideArea.ride_place("carousel", 20, 26, 0))
	assert_true(c.ok, c.error)
	var r: Ride = p.rides.ride(int(c.data["id"]))
	r.state = Ride.State.OPEN
	var r2: Ride = p.rides.ride(int(p.execute(RideArea.ride_place("spinning_cups", 26, 26, 0)).data["id"]))
	r2.state = Ride.State.OPEN
	assert_true(p.execute(RideArea.stall_place("burger_stall", 23, 31, 0)).ok)
	assert_true(p.execute(RideArea.stall_place("soft_drink_stall", 25, 31, 0)).ok)
	p.clock.tick = SimClock.TICKS_PER_DAY - 1
	p.scenario.end_day(p)
	var list: Array[Dictionary] = p.scenario.milestones(p)
	assert_true(bool(list[0]["done"]), "2 rides open")
	assert_true(bool(list[1]["done"]), "food and drink")
	assert_false(bool(list[2]["done"]), "no coaster yet")


func test_deadline_loses() -> void:
	var p: Park = _slice()
	p.guests.in_park = _target(p) - 1
	p.events.drain()
	p.clock.tick = 9 * SimClock.TICKS_PER_MONTH - 1
	p.tick()
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "nine months in")
	p.clock.tick = 10 * SimClock.TICKS_PER_MONTH - 1
	p.tick()
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.LOST)
	assert_eq(p.scenario.lost_reason, "deadline")


func test_win_on_the_last_day_beats_the_deadline() -> void:
	var p: Park = _slice()
	p.guests.in_park = _target(p)
	p.clock.tick = 10 * SimClock.TICKS_PER_MONTH - 1
	p.tick()
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON)


func test_three_negative_month_ends_lose() -> void:
	var p: Park = _slice()
	p.finance.add(p, "L33", -6000000)
	for m: int in 3:
		p.clock.tick = (m + 1) * SimClock.TICKS_PER_MONTH - 1
		p.tick()
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.LOST)
	assert_eq(p.scenario.lost_reason, "cash")


func test_a_park_with_no_loss_plays_on() -> void:
	var p: Park = _slice()
	p.scenario.def.no_loss = true
	p.finance.add(p, "L33", -6000000)
	for m: int in 4:
		p.clock.tick = (m + 1) * SimClock.TICKS_PER_MONTH - 1
		p.tick()
	p.scenario.def.no_loss = false  # The definitions are shared by the tests.
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING)


func test_sandbox_has_no_win_or_loss() -> void:
	var p: Park = Park.new(_lib, 3)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, _lib.scenarios["sandbox_meadow"])
	assert_eq(p.scenario.objective(p), {})
	p.finance.add(p, "L33", -30000000)
	for m: int in 12:
		p.clock.tick = (m + 1) * SimClock.TICKS_PER_MONTH - 1
		p.tick()
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING)


func test_save_round_trip() -> void:
	var p: Park = _slice()
	p.scenario.milestones_done[1] = true
	var text: String = JSON.stringify(p.scenario.to_dict(), "", true, true)
	var copy: ScenarioState = ScenarioState.new()
	assert_true(copy.from_dict(p, JSON.parse_string(text)))
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text)
	assert_false(copy.from_dict(p, {"def": "no_such_scenario"}))
