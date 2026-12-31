# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The four Low findings of the review of 2026-12-25
## (docs/reviews/review-snapshot-2026-12-25.md, findings 2 to 5): hand-made
## undo commands and tampered saves that must not pay out, keep a price, cut
## a wall or stand a piece on an edge.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const WALL: String = "wall_brick"
const FENCE: String = "fence_plain"
const OPEN: Vector2i = Vector2i(5, 5)


func _edge(park: Park, def_id: String, tile: Vector2i, side: int) -> int:
	var placed: CommandResult = park.execute(WorldArea.scenery_place_edge(def_id, tile.x, tile.y, side))
	assert_true(placed.ok, placed.error)
	return int(placed.data.get("id", 0))


# 2. An undo swap pays no more than taking the piece up would ----------------

func test_a_hand_made_undo_swap_does_not_pay_from_nothing() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _edge(park, WALL, OPEN, 0)
	var wall_cost: int = park.defs.scenery_item(WALL).build_cost
	var fence_cost: int = park.defs.scenery_item(FENCE).build_cost
	var today: int = park.clock.day_count()
	var greedy: Dictionary = {"type": "scenery_swap_edge", "id": id, "def": FENCE, "undo": true,
		"money": wall_cost, "paid": fence_cost, "day": today, "scen": false}
	var cash: int = park.finance.cash
	var check: CommandResult = park.check(greedy)
	assert_false(check.ok, "more than taking the wall up and putting a fence back would pay")
	park.execute(greedy)
	assert_eq(park.finance.cash, cash, "no money from nothing")
	assert_eq(str(park.world.scenery_item(id)["def"]), WALL)
	# The fair amount is allowed: the wall's refund less what the fence would refund.
	var fair: Dictionary = greedy.duplicate()
	fair["money"] = WorldArea.scenery_refund(park, id) - fence_cost
	assert_true(park.check(fair).ok, park.check(fair).error)


func test_the_real_undo_of_a_swap_still_works() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _edge(park, FENCE, OPEN, 1)
	park.clock.tick += SimClock.TICKS_PER_DAY * 40
	var cash: int = park.finance.cash
	var swapped: CommandResult = park.execute(WorldArea.scenery_swap_edge(id, WALL))
	assert_true(swapped.ok, swapped.error)
	for inverse: Dictionary in swapped.inverse:
		var back: CommandResult = park.execute(inverse)
		assert_true(back.ok, "the swap's own undo: %s" % back.error)
	assert_eq(park.finance.cash, cash, "back where it was")
	assert_eq(str(park.world.scenery_item(id)["def"]), FENCE)


# 3. Demolishing today's special and undoing keeps the player's price -------

func test_undoing_the_demolish_of_the_special_keeps_the_players_price() -> void:
	var p: Park = Fakes.park()
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 5, 5, 2))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(p.execute(RideArea.stall_price(id, 900)).ok)
	assert_true(p.execute(ParkArea.stall_special(id)).ok)
	assert_ne(p.stalls.stall(id).price, 900, "the special's price while it is the special")
	var gone: CommandResult = p.execute(RideArea.stall_demolish(id))
	assert_true(gone.ok, gone.error)
	assert_eq(p.stalls.special_stall, 0)
	for inverse: Dictionary in gone.inverse:
		var back: CommandResult = p.execute(inverse)
		assert_true(back.ok, back.error)
	var s: Stall = p.stalls.stall(id)
	assert_not_null(s)
	if s == null:
		return
	assert_eq(s.price, 900, "the player's own price")
	assert_true(s.price_set_by_player)
	assert_false(p.stalls.is_special(s))


## Picks the special, demolishes it and undoes the demolish on day + later.
## Returns the stall id.
func _special_back(p: Park, later: int) -> int:
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 5, 5, 2))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(p.execute(ParkArea.stall_special(id)).ok)
	var gone: CommandResult = p.execute(RideArea.stall_demolish(id))
	assert_true(gone.ok, gone.error)
	assert_eq(p.check(ParkArea.stall_special(0)).error, "no_special")
	p.clock.tick += later * SimClock.TICKS_PER_DAY
	for inverse: Dictionary in gone.inverse:
		var back: CommandResult = p.execute(inverse)
		assert_true(back.ok, back.error)
	return id


func test_undoing_the_demolish_of_the_special_the_same_day_gives_the_day_back() -> void:
	var p: Park = Fakes.park()
	var id: int = _special_back(p, 0)
	var again: CommandResult = p.check(ParkArea.stall_special(id))
	assert_true(again.ok, "the special may be picked again today: " + again.error)


func test_the_day_given_back_only_on_the_same_day() -> void:
	var p: Park = Fakes.park()
	var day: int = p.clock.day_count()
	_special_back(p, 1)
	assert_eq(p.stalls.special_day, day, "an undo on a later day leaves the old day")


func test_undoing_the_demolish_of_another_stall_keeps_the_day() -> void:
	var p: Park = Fakes.park()
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6), Vector2i(8, 6)], PathNode.KIND_PATH)
	var a: CommandResult = p.execute(RideArea.stall_place("burger_stall", 5, 5, 2))
	var b: CommandResult = p.execute(RideArea.stall_place("burger_stall", 8, 5, 2))
	assert_true(a.ok and b.ok)
	assert_true(p.execute(ParkArea.stall_special(int(a.data["id"]))).ok)
	var gone: CommandResult = p.execute(RideArea.stall_demolish(int(b.data["id"])))
	assert_true(gone.ok, gone.error)
	for inverse: Dictionary in gone.inverse:
		assert_true(p.execute(inverse).ok)
	assert_eq(p.check(ParkArea.stall_special(int(b.data["id"]))).error, "changed_today")


# 4. Links put back by an undo never cross a wall ----------------------------

## Two path pieces side by side, not linked, with a wall between them.
## Returns [a, b, wall].
func _split_by_wall(p: Park, kind_a: int) -> Array:
	var a: int = Fakes.lay(p, [Vector2i(5, 8)], kind_a)[0]
	var b: int = Fakes.lay(p, [Vector2i(6, 8)], PathNode.KIND_PATH)[0]
	var na: PathNode = p.world.paths.node(a)
	var nb: PathNode = p.world.paths.node(b)
	na.links[1] = 0
	nb.links[3] = 0
	var wall: int = p.world.add_edge_scenery(WALL, Vector2i(5, 8), 1, 0, 0, 0, 0, false)
	assert_ne(WorldArea.wall_between(p, na.tile, 1, na.z, na.box_to()), 0, "the wall stands between them")
	assert_eq(p.world.paths.node(a).links[1], 0, "not linked")
	return [a, b, wall]


func test_a_relink_of_path_remove_skips_a_link_through_a_wall() -> void:
	var p: Park = Fakes.park()
	var ab: Array = _split_by_wall(p, PathNode.KIND_PATH)
	var spare: int = Fakes.lay(p, [Vector2i(12, 12)], PathNode.KIND_PATH)[0]
	var undo: Dictionary = {"type": "path_remove", "nodes": [spare], "undo": true, "relink": [[ab[0], 1, ab[1]]]}
	var result: CommandResult = p.execute(undo)
	assert_true(result.ok, result.error)
	assert_eq(p.world.paths.node(ab[0]).links[1], 0, "no link through the wall")
	assert_eq(p.world.paths.node(ab[1]).links[3], 0)


func test_a_path_revert_skips_a_link_through_a_wall() -> void:
	var p: Park = Fakes.park()
	var ab: Array = _split_by_wall(p, PathNode.KIND_QUEUE)
	var n: PathNode = p.world.paths.node(ab[0])
	var links: Array = [0, ab[1], 0, 0]
	var revert: Dictionary = WorldArea.path_revert([{"id": n.id, "kind": PathNode.KIND_PATH, "style": n.style,
		"paid": n.paid, "day": n.built_day, "links": links}], 0)
	var result: CommandResult = p.execute(revert)
	assert_true(result.ok, result.error)
	assert_eq(p.world.paths.node(ab[0]).kind, PathNode.KIND_PATH, "turned back")
	assert_eq(p.world.paths.node(ab[0]).links[1], 0, "no link through the wall")


# 5. A loaded record with "edge" must be an edge or face piece --------------

func test_a_save_cannot_stand_any_item_on_an_edge() -> void:
	var park: Park = Fixture.make_park()
	var wall: int = _edge(park, WALL, OPEN, 0)
	var placed: CommandResult = park.execute(WorldArea.scenery_place("tree_oak", 8, 8, 0))
	assert_true(placed.ok, placed.error)
	var tree: int = int(placed.data["id"])
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park)))
	for d: Dictionary in data["world"]["scenery"]:
		if int(d["id"]) == tree:
			d["edge"] = 0
			d["level"] = 0
			d["size"] = 1
	var q: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_true(q.world.scenery_item(tree).is_empty(), "the tree is not an edge piece, so it goes")
	assert_false(q.world.scenery_item(wall).is_empty(), "the wall stays")
	var removed: bool = false
	for e: Dictionary in q.events.drain():
		if e["kind"] == "save.removed" and str(e["data"].get("def", "")) == "tree_oak":
			removed = true
	assert_true(removed, "told with save.removed")
