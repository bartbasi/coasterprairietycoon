# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The land a gate needs changed (GateGround) and the land_shape command it
## makes (QA tenth round, finding 2), with SaveStore.what_if.
##
## A carousel at (10, 10), 3 by 3, on flat ground at 10. Its entrance spot
## is (11, 13) facing south: the tile in front is (11, 14), then (11, 15).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const GATE: Vector2i = Vector2i(11, 13)
const SOUTH: int = 2


func _park() -> Array:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("carousel", 10, 10, 0)).data["id"])
	return [p, p.rides.ride(id)]


## Every corner row from y on set to h (whole rows keep the 4 m rule).
static func _rows(p: Park, from_y: int, heights: Array) -> void:
	for i: int in heights.size():
		for x: int in p.world.width + 1:
			p.world.set_corner(x, from_y + i, int(heights[i]))
	var last: int = int(heights[heights.size() - 1])
	for y: int in range(from_y + heights.size(), p.world.height + 1):
		for x: int in p.world.width + 1:
			p.world.set_corner(x, y, last)


## The park as saved, without the ledger's list of entries (a payment and
## its refund each leave one; the cash is checked on its own).
static func _hash(p: Park) -> String:
	var d: Dictionary = SaveStore.park_to_dict(p)
	d.erase("finance")
	return JSON.stringify(d, "", true, true).sha256_text()


# land_shape ---------------------------------------------------------------

func test_land_shape_sets_each_corner_listed_at_the_land_price() -> void:
	var p: Park = Fakes.park()
	var cash: int = p.finance.cash
	var before: String = _hash(p)
	var res: CommandResult = p.execute(LandArea.shape([[3, 3, 12], [4, 3, 8]]))
	assert_true(res.ok, res.error)
	assert_eq(p.world.corner(3, 3), 12)
	assert_eq(p.world.corner(4, 3), 8)
	assert_eq(p.world.corner(5, 3), 10, "not listed")
	assert_eq(res.cost, 4 * LandArea.TERRAIN_PER_M, "4 m moved at the Land tool's price")
	assert_eq(p.finance.cash, cash - res.cost)
	assert_true(p.finance.ledger_matches())
	assert_eq(res.inverse.size(), 1)
	assert_true(p.execute(res.inverse[0]).ok, "undone")
	assert_eq(p.world.corner(3, 3), 10)
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(_hash(p), before, "the park as before")


func test_land_shape_keeps_the_4_m_rule_outside_its_corners() -> void:
	var p: Park = Fakes.park()
	var res: CommandResult = p.execute(LandArea.shape([[8, 8, 20]]))
	assert_true(res.ok, res.error)
	assert_eq(p.world.corner(9, 8), 16, "pushed up to 4 m below")
	assert_eq(p.world.corner(10, 8), 12)
	assert_true(int(res.data["pushed"]) > 0)


func test_land_shape_refuses_bad_commands() -> void:
	var p: Park = Fakes.park()
	for bad: Variant in [null, [], "x", [[1, 1]], [[1, 1, 1.5]], [[1, 1, "9"]], [[1, 1, 9], [1, 1, 8]]]:
		var res: CommandResult = p.check({"type": "land_shape", "corners": bad})
		assert_eq(res.error, "bad_value", str(bad))
	assert_eq(p.check(LandArea.shape([[-1, 0, 9]])).error, "off_map")
	assert_eq(p.check(LandArea.shape([[33, 0, 9]])).error, "off_map")
	assert_eq(p.check(LandArea.shape([[2, 2, World.MAX_HEIGHT + 1]])).error, "too_high")
	assert_eq(p.check(LandArea.shape([[2, 2, -1]])).error, "too_low")
	assert_eq(p.check(LandArea.shape([[2, 2, 10]])).error, "no_change")
	p.world.set_owned(Vector2i(2, 2), false)
	assert_eq(p.check(LandArea.shape([[3, 3, 12]])).error, "not_owned")


# GateGround ---------------------------------------------------------------

## Ground that falls away by a step at the gate: its far corners are raised
## to the plinth's range, nothing else moves, and the gate fits after.
func test_a_step_down_at_the_gate_is_raised_into_the_plinth() -> void:
	var made: Array = _park()
	var p: Park = made[0]
	var r: Ride = made[1]
	p.world.set_corner(11, 14, 6)
	p.world.set_corner(12, 14, 6)
	assert_eq(p.check(RideArea.ride_gate(r.id, "entrance", GATE.x, GATE.y, SOUTH)).error, "not_level")
	var sp: Dictionary = GateGround.spot(p, r.id, GATE, SOUTH, GateGround.level_of(r, 0))
	assert_true(bool(sp["ok"]), str(sp))
	var made_plan: Dictionary = GateGround.plan(p, [sp])
	assert_true(bool(made_plan["ok"]), str(made_plan))
	assert_eq((made_plan["command"] as Dictionary)["corners"], [[11, 14, 8], [12, 14, 8]], "only the two low corners, up to 2 m below")
	assert_eq(int(made_plan["cost"]), 4 * LandArea.TERRAIN_PER_M)
	assert_true(p.execute(made_plan["command"]).ok)
	assert_true(p.check(RideArea.ride_gate(r.id, "entrance", GATE.x, GATE.y, SOUTH)).ok, "the gate fits now")


## A rise in front: the tile in front is cut down to the gate's level and a
## ramp of one path step a tile climbs to the plateau.
func test_a_rise_in_front_gets_a_flat_tile_and_a_ramp() -> void:
	var made: Array = _park()
	var p: Park = made[0]
	var r: Ride = made[1]
	_rows(p, 15, [14])
	var sp: Dictionary = GateGround.spot(p, r.id, GATE, SOUTH, 10)
	assert_true(bool(sp["ok"]), str(sp))
	assert_eq((sp["tiles"] as Array), [GATE, Vector2i(11, 14), Vector2i(11, 15)], "the gate, the tile in front and one ramp")
	var made_plan: Dictionary = GateGround.plan(p, [sp])
	assert_true(bool(made_plan["ok"]), str(made_plan))
	assert_eq((made_plan["command"] as Dictionary)["corners"], [[11, 15, 10], [12, 15, 10], [11, 16, 12], [12, 16, 12]])
	assert_eq(int(made_plan["cost"]), 12 * LandArea.TERRAIN_PER_M)
	assert_true(p.execute(made_plan["command"]).ok)
	assert_true(p.world.deck_clears_terrain(Vector2i(11, 14), 10, -1), "a flat piece in front")
	assert_true(p.world.deck_clears_terrain(Vector2i(11, 15), 10, SOUTH), "a ramp up")
	assert_true(p.world.deck_clears_terrain(Vector2i(11, 16), 12, SOUTH), "and one more over the ground as it was")
	assert_true(p.world.deck_clears_terrain(Vector2i(11, 17), 14, -1), "onto the plateau")


func test_nothing_to_change_says_none() -> void:
	var made: Array = _park()
	var p: Park = made[0]
	var r: Ride = made[1]
	var sp: Dictionary = GateGround.spot(p, r.id, GATE, SOUTH, 10)
	assert_true(bool(sp["ok"]))
	assert_eq(str(sp["why"]), "none")
	var made_plan: Dictionary = GateGround.plan(p, [sp])
	assert_true(bool(made_plan["ok"]))
	assert_true((made_plan["command"] as Dictionary).is_empty())


func test_a_hill_that_keeps_rising_is_too_steep() -> void:
	var made: Array = _park()
	var p: Park = made[0]
	var r: Ride = made[1]
	_rows(p, 15, [14, 18, 22, 26, 30, 34])
	var sp: Dictionary = GateGround.spot(p, r.id, GATE, SOUTH, 10)
	assert_false(bool(sp["ok"]))
	assert_eq(str(sp["why"]), "steep")
	assert_eq((sp["tiles"] as Array).size(), GateGround.MAX_TILES, "six tiles at most")


## Nothing is changed under or beside a path, a stall, another ride, or on
## land the park does not own; the thing in the way is named.
func test_what_is_in_the_way_is_named() -> void:
	var cases: Array = ["path", "stall", "ride", "owned"]
	for which: String in cases:
		var made: Array = _park()
		var p: Park = made[0]
		var r: Ride = made[1]
		_rows(p, 15, [14])
		match which:
			"path":
				p.world.add_path(Vector2i(10, 16), 14, -1, PathNode.KIND_PATH, "paved")
			"stall":
				assert_true(p.execute(RideArea.stall_place("burger_stall", 12, 16, 0)).ok, "stall")
			"ride":
				assert_true(p.execute(RideArea.ride_place("spinning_cups", 8, 15, 0)).ok, "cups")
			"owned":
				p.world.set_owned(Vector2i(12, 16), false)
		var sp: Dictionary = GateGround.spot(p, r.id, GATE, SOUTH, 10)
		assert_false(bool(sp["ok"]), which)
		assert_eq(str(sp["why"]), which)
		if which == "stall":
			assert_ne(str(sp["name"]), "", "named")
		if which == "ride":
			assert_eq(str(sp["name"]), p.rides.ride(p.rides.ids[1]).name)


## The Land rules have the last word: a corner under the carousel, which
## rests on the ground, may not move.
func test_the_land_rules_refuse_and_say_why() -> void:
	var made: Array = _park()
	var p: Park = made[0]
	var r: Ride = made[1]
	var sp: Dictionary = GateGround.spot(p, r.id, GATE, SOUTH, 13)
	assert_true(bool(sp["ok"]))
	var made_plan: Dictionary = GateGround.plan(p, [sp])
	assert_false(bool(made_plan["ok"]))
	assert_eq(str(made_plan["why"]), "land")
	assert_eq(str(made_plan["error"]), "ground")
	assert_eq(str(made_plan["name"]), r.name)


func test_two_spots_that_want_one_corner_apart_clash() -> void:
	var made: Array = _park()
	var p: Park = made[0]
	var r: Ride = made[1]
	var a: Dictionary = GateGround.spot(p, r.id, GATE, SOUTH, 10)
	var b: Dictionary = GateGround.spot(p, r.id, GATE + Vector2i(0, 1), SOUTH, 16)
	assert_true(bool(a["ok"]) and bool(b["ok"]))
	assert_eq(str(GateGround.plan(p, [a, b])["why"]), "clash")


## An entrance and an exit in one command, the same each time it is asked,
## undone to the same park, saved and loaded in between.
func test_two_spots_one_command_undo_and_save() -> void:
	var made: Array = _park()
	var p: Park = made[0]
	var r: Ride = made[1]
	for x: int in [11, 12, 13]:
		p.world.set_corner(x, 14, 6)
	var a: Dictionary = GateGround.spot(p, r.id, GATE, SOUTH, 10)
	var b: Dictionary = GateGround.spot(p, r.id, GATE + Vector2i(1, 0), SOUTH, 10)
	var one: Dictionary = GateGround.plan(p, [a, b])
	var again: Dictionary = GateGround.plan(p, [GateGround.spot(p, r.id, GATE, SOUTH, 10), GateGround.spot(p, r.id, GATE + Vector2i(1, 0), SOUTH, 10)])
	assert_true(bool(one["ok"]), str(one))
	assert_eq(JSON.stringify(one["command"]), JSON.stringify(again["command"]), "the same plan")
	assert_eq((one["command"] as Dictionary)["corners"], [[11, 14, 8], [12, 14, 8], [13, 14, 8]], "the corner both share once")
	var cash: int = p.finance.cash
	var before: String = _hash(p)
	var done: CommandResult = p.execute(one["command"])
	assert_true(done.ok)
	assert_eq(cash - p.finance.cash, int(one["cost"]), "charged what was shown")
	var loaded: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(p), p.defs)
	for c: Dictionary in done.inverse:
		assert_true(loaded.execute(c).ok)
	assert_eq(loaded.finance.cash, cash)
	assert_eq(_hash(loaded), before, "the park as before")
	assert_true(p.check(RideArea.ride_gate(r.id, "entrance", GATE.x, GATE.y, SOUTH)).ok)
	assert_true(p.check(RideArea.ride_gate(r.id, "exit", GATE.x + 1, GATE.y, SOUTH)).ok)


# SaveStore.what_if --------------------------------------------------------

func test_what_if_changes_a_copy_only() -> void:
	var made: Array = _park()
	var p: Park = made[0]
	var before: String = _hash(p)
	var copy: Park = SaveStore.what_if(p, [LandArea.shape([[3, 3, 12]])])
	assert_not_null(copy)
	assert_eq(copy.world.corner(3, 3), 12)
	assert_eq(p.world.corner(3, 3), 10, "the park itself does not change")
	assert_eq(_hash(p), before)
	assert_null(SaveStore.what_if(p, [LandArea.shape([[3, 3, 10]])]), "a refused command gives no copy")
	assert_null(SaveStore.what_if(p, ["x"]))
