# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Swapping a standing edge piece in place (DESIGN 18.1a): same id, edge,
## level and face, pieces above and roofs stay, the money by the removal
## rule, undo, saves, and the refusals.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const WALL: String = "wall_brick"
const FENCE: String = "fence_plain"
const ROOF: String = "candy_roof_gumdrop"
const OPEN: Vector2i = Vector2i(5, 5)


func _place(park: Park, def_id: String, tile: Vector2i, edge: int) -> int:
	var placed: CommandResult = park.execute(WorldArea.scenery_place_edge(def_id, tile.x, tile.y, edge))
	assert_true(placed.ok, placed.error)
	return int(placed.data.get("id", 0))


func _def(id: String, role: String, cap: bool) -> SceneryDef:
	var d: SceneryDef = SceneryDef.new()
	d.id = id
	d.name = id
	d.role = role
	d.cap = cap
	d.build_cost = 500
	d.clearance = 3
	d.model_params = {"size": "E"}
	return d


func test_a_swap_keeps_the_piece_and_charges_the_difference() -> void:
	var park: Park = Fixture.make_park()
	var bottom: int = _place(park, FENCE, OPEN, 0)
	var top: int = _place(park, WALL, OPEN, 0)
	var before: Dictionary = park.world.scenery_item(bottom).duplicate()
	var refund: int = WorldArea.scenery_refund(park, bottom)
	var wall_cost: int = park.defs.scenery_item(WALL).build_cost
	var cash: int = park.finance.cash
	var check: CommandResult = park.check(WorldArea.scenery_swap_edge(bottom, WALL))
	assert_true(check.ok, check.error)
	assert_eq(check.cost, maxi(0, wall_cost - refund))
	var swapped: CommandResult = park.execute(WorldArea.scenery_swap_edge(bottom, WALL))
	assert_true(swapped.ok, swapped.error)
	assert_eq(park.finance.cash, cash - (wall_cost - refund))
	var item: Dictionary = park.world.scenery_item(bottom)
	assert_eq(str(item["def"]), WALL)
	for key: String in ["tile", "edge", "level", "rot", "z", "to"]:
		assert_eq(item[key], before[key], key + " stays")
	assert_eq(int(item["paid"]), wall_cost)
	assert_eq(park.world.edge_piece(OPEN, 0, 0), bottom, "same id in its slot")
	assert_eq(park.world.edge_piece(OPEN, 0, 1), top, "the piece above stays")


func test_a_cheaper_piece_pays_back_and_undo_puts_everything_back() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _place(park, WALL, OPEN, 1)
	park.clock.tick += SimClock.TICKS_PER_DAY * 40
	var world_before: String = JSON.stringify(park.world.to_dict())
	var cash: int = park.finance.cash
	var refund: int = WorldArea.scenery_refund(park, id)
	var fence_cost: int = park.defs.scenery_item(FENCE).build_cost
	var swapped: CommandResult = park.execute(WorldArea.scenery_swap_edge(id, FENCE))
	assert_true(swapped.ok, swapped.error)
	if refund > fence_cost:
		assert_eq(swapped.cost, 0)
		assert_eq(swapped.refund, refund - fence_cost, "money back")
	assert_eq(park.finance.cash, cash - fence_cost + refund)
	var back: CommandResult = park.execute(swapped.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(park.finance.cash, cash, "undo moves the money back")
	assert_eq(JSON.stringify(park.world.to_dict()), world_before, "paid, day and scen as they were")
	# And redo.
	var again: CommandResult = park.execute(back.inverse[0])
	assert_true(again.ok, again.error)
	assert_eq(str(park.world.scenery_item(id)["def"]), FENCE)
	assert_eq(park.finance.cash, cash - fence_cost + refund)


func test_undo_after_a_save_and_load() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _place(park, FENCE, OPEN, 2)
	var world_before: String = JSON.stringify(park.world.to_dict())
	var swapped: CommandResult = park.execute(WorldArea.scenery_swap_edge(id, WALL))
	assert_true(swapped.ok, swapped.error)
	var inverse: Dictionary = JSON.parse_string(JSON.stringify(swapped.inverse[0]))
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park)))
	var q: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(str(q.world.scenery_item(id)["def"]), WALL, "the swap is saved")
	var back: CommandResult = q.execute(inverse)
	assert_true(back.ok, back.error)
	assert_eq(JSON.stringify(q.world.to_dict()), world_before)


func test_swaps_that_are_refused() -> void:
	var park: Park = Fixture.make_park()
	var cap: SceneryDef = _def("test_swap_cap", "", true)
	var gate: SceneryDef = _def("test_swap_gate", "gate", false)
	park.defs.scenery[cap.id] = cap
	park.defs.scenery[gate.id] = gate
	var id: int = _place(park, FENCE, OPEN, 0)
	var prop: CommandResult = park.execute(WorldArea.scenery_place("fair_booth", 8, 8, 0))
	assert_eq(park.check(WorldArea.scenery_swap_edge(int(prop.data["id"]), WALL)).error, "not_edge", "a whole tile item")
	assert_eq(park.check(WorldArea.scenery_swap_edge(id, "fair_booth")).error, "not_edge", "a def that is not an edge piece")
	assert_eq(park.check(WorldArea.scenery_swap_edge(id, "no_such_def")).error, "unknown_id")
	assert_eq(park.check(WorldArea.scenery_swap_edge(999999, WALL)).error, "unknown_id")
	# A cap with something on it.
	_place(park, WALL, OPEN, 0)
	assert_eq(park.check(WorldArea.scenery_swap_edge(id, cap.id)).error, "holds_up")
	# A gate on a path link may not become a wall.
	var door: int = _place(park, gate.id, Vector2i(12, 10), 2)
	var cut: CommandResult = park.check(WorldArea.scenery_swap_edge(door, WALL))
	assert_eq(cut.error, "path_link")
	# Land the park does not own.
	park.world.set_owned_rect(Rect2i(OPEN, Vector2i(1, 1)), false)
	assert_eq(park.check(WorldArea.scenery_swap_edge(id, WALL)).error, "not_owned")
	park.world.set_owned_rect(Rect2i(OPEN, Vector2i(1, 1)), true)
	# No money.
	park.finance.add(park, "L01", -park.finance.cash)
	assert_eq(park.check(WorldArea.scenery_swap_edge(id, WALL)).error, "no_cash")
	park.defs.scenery.erase(cap.id)
	park.defs.scenery.erase(gate.id)


func test_a_cap_swap_under_a_roof_is_refused_and_a_wall_swap_keeps_the_roof() -> void:
	var park: Park = Fixture.make_park()
	var cap: SceneryDef = _def("test_swap_cap2", "", true)
	park.defs.scenery[cap.id] = cap
	var north: int = _place(park, WALL, OPEN, 0)
	_place(park, WALL, OPEN, 2)
	var roof: CommandResult = park.execute(WorldArea.scenery_place(ROOF, OPEN.x, OPEN.y, 0))
	assert_true(roof.ok, roof.error)
	assert_eq(park.world.roof_level(int(roof.data["id"])), 1)
	var refused: CommandResult = park.check(WorldArea.scenery_swap_edge(north, cap.id))
	assert_eq(refused.error, "holds_up")
	assert_eq(int(refused.data.get("above", 0)), int(roof.data["id"]), "the roof it carries")
	var swapped: CommandResult = park.execute(WorldArea.scenery_swap_edge(north, FENCE))
	assert_true(swapped.ok, swapped.error)
	assert_eq(park.world.roof_level(int(roof.data["id"])), 1, "the roof stays on the walls")
	park.defs.scenery.erase(cap.id)


func test_scenery_refund_is_the_removal_refund() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _place(park, WALL, OPEN, 3)
	assert_eq(WorldArea.scenery_refund(park, id), park.check(WorldArea.scenery_remove(id)).refund)
	park.clock.tick += SimClock.TICKS_PER_DAY * 400
	assert_eq(WorldArea.scenery_refund(park, id), park.check(WorldArea.scenery_remove(id)).refund, "later, at the lower rate")
	assert_eq(WorldArea.scenery_refund(park, 999999), 0)
