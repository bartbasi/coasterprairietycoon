# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Connect for me and walls, hedges and fences on tile edges (DESIGN 18.1): the
## plan goes round one when the way round is sensible, opens one gap when the
## only way is through it, and says what to do about one that may not come
## down. The rule for what a wall is comes from the path command (WorldArea).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

const SIZE: int = 64
const BASE: int = 4
const ROOF: String = "candy_roof_gumdrop"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fixture.library()
	return _lib


## A flat park with the gate and a short path at the bottom (x 32, rows 59 to
## 63), and a carousel at (30, 50). Only the columns from x_lo to x_hi are the
## park's. Returns [park, ride].
func _park(x_lo: int, x_hi: int) -> Array:
	var p: Park = Park.new(_defs(), 7)
	var w: World = p.world
	w.setup(SIZE, SIZE, BASE)
	w.set_owned_rect(Rect2i(x_lo, 0, x_hi - x_lo + 1, SIZE), true)
	p.finance.add(p, "L01", 5000000)
	var order: PackedInt32Array = PackedInt32Array()
	var gate: PathNode = w.add_path(Vector2i(32, SIZE - 1), BASE, -1, PathNode.KIND_PATH, "paved")
	w.gate_node = gate.id
	w.gate_tile = gate.tile
	w.gate_dir = 2
	order.append(gate.id)
	for py: int in range(SIZE - 2, SIZE - 6, -1):
		order.append(w.add_path(Vector2i(32, py), BASE, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(order)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 30, 50, 0))
	assert_true(placed.ok, "the carousel stands: %s" % placed.error)
	return [p, p.rides.ride(int(placed.data.get("id", 0)))]


## A hedge along the north edge of the tiles of row y from x_a to x_b.
func _hedge_row(p: Park, y: int, x_a: int, x_b: int) -> void:
	for x: int in range(x_a, x_b + 1):
		var r: CommandResult = p.execute(WorldArea.scenery_place_edge("hedge", x, y, 0))
		assert_true(r.ok, "hedge at %d,%d: %s" % [x, y, r.error])


func _removes(plan: Dictionary) -> int:
	var n: int = 0
	for c: Dictionary in plan["commands"]:
		if str(c.get("type", "")) == "scenery_remove":
			n += 1
	return n


func _hedges(p: Park) -> int:
	var n: int = 0
	for id: int in p.world.scenery_ids:
		if str(p.world.scenery_item(id)["def"]) == "hedge":
			n += 1
	return n


## A short hedge between the ride and the path is walked round: no gap, and the
## words say nothing about one.
func test_a_short_hedge_is_walked_round() -> void:
	var made: Array = _park(20, 44)
	var p: Park = made[0]
	var ride: Ride = made[1]
	_hedge_row(p, 56, 29, 34)
	var plan: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	assert_eq(_removes(plan), 0, "no gap: the way goes round")
	assert_false(str(plan["note"]).contains("gap"), str(plan["note"]))
	# What it lays is accepted by the path command, piece by piece.
	for c: Dictionary in plan["commands"]:
		var r: CommandResult = p.execute(c.duplicate(true))
		assert_true(r.ok, "%s: %s" % [str(c.get("type")), ToolText.reason(p, r)])
	assert_eq(RideLink.problem(p, ride), "", "joined")
	assert_eq(_hedges(p), 6, "every hedge piece still stands")


## A hedge across the whole of the park's land has no way round: a gap for the
## queue and one for the exit path, said before the tap, built and paid in one
## undo step.
func test_a_hedge_across_the_land_gets_one_gap_and_one_undo() -> void:
	var made: Array = _park(28, 36)
	var p: Park = made[0]
	var ride: Ride = made[1]
	_hedge_row(p, 56, 28, 36)
	# The rig first: a host set up on a park lets go of the plans kept before it.
	var rig: Variant = Rig.new(p)
	var host: ToolHost = rig.host
	var plan: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	assert_eq(_removes(plan), 2, "two pieces come down, one for each path")
	assert_true(str(plan["note"]).contains("Opens 2 gaps in the hedge."), str(plan["note"]))
	assert_eq((plan["commands"] as Array)[0]["type"], "scenery_remove", "the hedge comes down before any path is laid")
	var cash: int = p.finance.cash
	var why: String = host.connect_ride(ride.id, plan)
	assert_eq(why, "", why)
	assert_eq(RideLink.problem(p, ride), "", "joined")
	assert_eq(_hedges(p), 7, "two of nine hedge pieces are gone")
	assert_true(cash - p.finance.cash <= int(plan["cost"]) + 1, "it did not cost more than the price shown")
	host.undo()
	assert_eq(_hedges(p), 9, "undo puts the hedge back")
	assert_ne(RideLink.problem(p, ride), "", "and takes the queue and the exit path away: one undo step")
	rig.free_all()


## Fences and walls are the same: the words name what opens.
func test_the_words_name_what_opens() -> void:
	var made: Array = _park(28, 36)
	var p: Park = made[0]
	for x: int in range(28, 37):
		var r: CommandResult = p.execute(WorldArea.scenery_place_edge("fence_plain", x, 56, 0))
		assert_true(r.ok, r.error)
	var plan: Dictionary = RideLink.plan_ride(p, (made[1] as Ride).id)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	assert_true(str(plan["note"]).contains("Opens 2 gaps in the fence."), str(plan["note"]))
	assert_eq(ToolText.gaps(p, PackedInt32Array()), "")
	var one: PackedInt32Array = PackedInt32Array([p.world.scenery_ids[0]])
	assert_eq(ToolText.gaps(p, one), "Opens a gap in the fence.")


## A wall with a roof on it may not come down: no gap is planned, and the
## words say what to do.
func test_a_wall_that_may_not_come_down_says_what_to_do() -> void:
	var made: Array = _park(20, 44)
	var p: Park = made[0]
	var ride: Ride = made[1]
	# Only the column x 32 joins the ride's land to the path, and a house
	# with a roof stands on it.
	p.world.set_owned_rect(Rect2i(20, 56, 12, 3), false)
	p.world.set_owned_rect(Rect2i(33, 56, 12, 3), false)
	for level: int in 2:
		for side: int in 4:
			var r: CommandResult = p.execute(WorldArea.scenery_place_edge("wall_brick", 32, 57, side, level))
			assert_true(r.ok, r.error)
	var roof: CommandResult = p.execute(WorldArea.scenery_place(ROOF, 32, 57, 0))
	assert_true(roof.ok, roof.error)
	var plan: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_false(bool(plan["ok"]), "no way")
	assert_eq(_removes(plan), 0, "nothing is taken down")
	var text: String = str(plan["text"])
	assert_true(text.contains("can't come down"), text)
	assert_true(text.contains("roof"), text)


## RideLink.walls_beside gives an empty answer exactly when the path command's
## own rule (WorldArea._wall_beside) finds no wall, over tiles round hedges.
func test_the_wall_rule_agrees_with_the_path_command() -> void:
	var made: Array = _park(20, 44)
	var p: Park = made[0]
	_hedge_row(p, 59, 30, 34)
	_hedge_row(p, 61, 33, 34)
	var z: int = BASE
	var top: int = z + PathNode.CLEARANCE
	var agreed: int = 0
	var seen_wall: bool = false
	for y: int in range(56, 64):
		for x: int in range(28, 37):
			var t: Vector2i = Vector2i(x, y)
			var rule: int = WorldArea._wall_beside(p, t, z, top, {})
			var mine: PackedInt32Array = RideLink.walls_beside(p, t, z, top)
			assert_eq(rule == 0, mine.is_empty(), "tile %s" % str(t))
			if rule != 0:
				seen_wall = true
				assert_true(mine.has(rule), "the first wall it names is among mine at %s" % str(t))
			agreed += 1
	assert_true(seen_wall, "some tile was cut from a path by a hedge")
	assert_eq(agreed, 8 * 9)


## Review R8-M1: the player swaps a hedge piece the plan was going to take down
## for a gate. The plan is made again, the gate stays, and a way goes through it.
func test_a_hedge_swapped_for_a_gate_after_the_plan_is_not_taken_down() -> void:
	var made: Array = _park(28, 36)
	var p: Park = made[0]
	var ride: Ride = made[1]
	_hedge_row(p, 56, 28, 36)
	var plan: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	var opened: int = 0
	for c: Dictionary in plan["commands"]:
		if str(c.get("type", "")) == "scenery_remove":
			opened = int(c["id"])
			break
	assert_ne(opened, 0, "the plan opens a hedge piece")
	var swapped: CommandResult = p.execute(WorldArea.scenery_swap_edge(opened, "fair_wall_door"))
	assert_true(swapped.ok, "the swap works: %s" % ToolText.reason(p, swapped))
	var rig: Variant = Rig.new(p)
	var host: ToolHost = rig.host
	var why: String = host.connect_ride(ride.id)
	assert_eq(why, "", why)
	assert_eq(str(p.world.scenery_item(opened).get("def", "")), "fair_wall_door", "the gate still stands")
	assert_eq(RideLink.problem(p, ride), "", "joined")
	rig.free_all()
	# A plan that is held while the swap happens is not run as it is.
	var again: Dictionary = RideLink.plan_ride(p, ride.id)
	for c: Dictionary in again["commands"]:
		assert_ne(int(c.get("id", -1)), opened, "no plan takes the gate down")


## The second guard on its own: a plan held while the swap happens says its
## commands no longer open walls.
func test_a_held_plan_notices_the_swap() -> void:
	var made: Array = _park(28, 36)
	var p: Park = made[0]
	var ride: Ride = made[1]
	_hedge_row(p, 56, 28, 36)
	var plan: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_true(RideLink.opens_still_walls(p, plan["commands"]))
	var opened: int = 0
	for c: Dictionary in plan["commands"]:
		if str(c.get("type", "")) == "scenery_remove":
			opened = int(c["id"])
			break
	var edges: int = p.world.edge_version
	assert_true(p.execute(WorldArea.scenery_swap_edge(opened, "fair_wall_door")).ok)
	assert_true(p.world.edge_version > edges, "the swap raises the counter")
	assert_false(RideLink.opens_still_walls(p, plan["commands"]), "the held plan is not run as it is")
