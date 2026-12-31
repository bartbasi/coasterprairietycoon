# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Where the move tool's ghost goes (UX 5.11): exactly where the finger
## tapped, red with its reason when it does not fit. Only then the button
## offers Nearest place, a look that never goes farther than MOVE_NEAR tiles
## from the tap. The part past the map's edge is named. All through the real
## tool and the real park rules.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"
const MAZE: String = "hedge_maze"

var rig: Variant


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _place(p: Park, def_id: String, at: Vector2i, rot: int = 0) -> Ride:
	var res: CommandResult = p.execute(RideArea.ride_place(def_id, at.x, at.y, rot))
	if not res.ok:
		fail("placed %s at %s: %s %s" % [def_id, at, res.error, res.data])
		return null
	return p.rides.ride(int(res.data["id"]))


## [park, the maze to move, its move tool]. A second maze stands at (40, 20).
func _two_mazes() -> Array:
	var p: Park = Fx.park(64, 0)
	var r: Ride = _place(p, MAZE, Vector2i(20, 20))
	var other: Ride = _place(p, MAZE, Vector2i(40, 20))
	if r == null or other == null:
		return []
	rig = Rig.new(p)
	rig.host.start_move(r.id)
	return [p, r, other, rig.host.designing as MoveTool]


func _look(tool: MoveTool) -> int:
	var frames: int = 0
	while tool.searching and frames < 600:
		rig.advance(16)
		frames += 1
	return frames


func _far(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func test_a_tap_puts_the_ghost_where_the_finger_is() -> void:
	var made: Array = _two_mazes()
	if made.is_empty():
		return
	var other: Ride = made[2]
	var tool: MoveTool = made[3]
	# Three tiles short of the other maze's middle: the two would overlap.
	var aim: Vector2i = Vector2i(39, 22)
	tool.tap(rig.at(aim))
	assert_eq(tool._tile, aim, "the ghost's middle is on the tapped tile")
	assert_false(tool.searching, "nothing is looked for by itself")
	var info: Dictionary = tool.info()
	assert_false(bool(info["ok"]), "red")
	assert_true(str(info["text"]).contains(other.name), "the reason names what is in the way: %s" % info["text"])
	assert_eq(str(info["label"]), MoveTool.NEAREST)
	assert_true(bool(info["can_confirm"]), "the button can be tapped")


func test_nearest_place_looks_a_few_tiles_from_the_tap_only() -> void:
	var made: Array = _two_mazes()
	if made.is_empty():
		return
	var r: Ride = made[1]
	var other: Ride = made[2]
	var tool: MoveTool = made[3]
	var aim: Vector2i = Vector2i(39, 22)
	tool.tap(rig.at(aim))
	var spent: int = rig.park.finance.cash
	rig.host.confirm()
	assert_true(tool.searching, "Nearest place starts the look")
	assert_eq(r.tile, Vector2i(20, 20), "and moves nothing")
	_look(tool)
	assert_false(tool.searching, "the look ends")
	var info: Dictionary = tool.info()
	assert_true(bool(info["ok"]), "a place near fits: %s" % info["text"])
	assert_true(str(info["text"]).begins_with("Moved"), str(info["text"]))
	assert_eq(_far(tool._tile, aim), 2, "two tiles over is the nearest that clears the other maze: %s" % tool._tile)
	assert_false(tool.footprint_rect().intersects(Rect2i(other.tile, Vector2i(5, 5))), "clear of it")
	# A second quick tap moves nothing the player has not seen.
	rig.host.confirm()
	assert_eq(r.tile, Vector2i(20, 20), "not yet")
	assert_eq(rig.park.finance.cash, spent, "nothing paid")
	rig.advance(MoveTool.NEAREST_GUARD_MS + 100)
	var corner: Vector2i = tool.footprint_rect().position
	rig.host.confirm()
	assert_eq(r.tile, corner, "then Move moves it there")


func test_nothing_near_keeps_the_ghost_and_the_button_goes_off() -> void:
	var p: Park = Fx.park(64, 0)
	var r: Ride = _place(p, MAZE, Vector2i(5, 5))
	# A block of mazes, 20 by 20 tiles, with no room in it.
	for y: int in range(20, 40, 5):
		for x: int in range(30, 50, 5):
			if _place(p, MAZE, Vector2i(x, y)) == null:
				return
	if r == null:
		return
	rig = Rig.new(p)
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	var aim: Vector2i = Vector2i(40, 30)
	tool.tap(rig.at(aim))
	rig.host.confirm()
	_look(tool)
	assert_eq(tool._tile, aim, "the ghost stays where it was tapped")
	var info: Dictionary = tool.info()
	assert_false(bool(info["ok"]))
	assert_true(str(info["text"]).begins_with("No place within %d tiles of here fits it." % MoveTool.MOVE_NEAR), str(info["text"]))
	assert_eq(str(info["label"]), "Move", "no second look from the same place")
	assert_false(bool(info["can_confirm"]))
	tool.tap(rig.at(aim + Vector2i(1, 0)))
	assert_eq(str(tool.info()["label"]), MoveTool.NEAREST, "a new place may look again")


func test_a_tap_or_cancel_while_it_looks_stops_the_look() -> void:
	var made: Array = _two_mazes()
	if made.is_empty():
		return
	var tool: MoveTool = made[3]
	var aim: Vector2i = Vector2i(39, 22)
	tool.tap(rig.at(aim))
	rig.host.confirm()
	assert_true(tool.searching)
	rig.host.cancel()
	assert_false(tool.searching, "Cancel stops the look")
	assert_eq(rig.host.designing, tool, "and keeps the tool")
	assert_eq(tool._tile, aim, "with the ghost where it was")
	rig.host.confirm()
	assert_true(tool.searching)
	tool.tap(rig.at(Vector2i(30, 40)))
	assert_false(tool.searching, "a tap stops it too")
	assert_eq(tool._tile, Vector2i(30, 40), "and the ghost goes there")


func test_past_the_edge_says_so_and_nearest_place_comes_inside() -> void:
	var p: Park = Fx.park(64, 0)
	var r: Ride = _place(p, MAZE, Vector2i(20, 20))
	if r == null:
		return
	rig = Rig.new(p)
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	tool.tap(rig.at(Vector2i(0, 30)))
	var info: Dictionary = tool.info()
	assert_eq(str(info["text"]), "Part of it would be past the edge of the map. Move it away from the edge.")
	rig.host.confirm()
	_look(tool)
	assert_true(bool(tool.info()["ok"]), str(tool.info()["text"]))
	assert_eq(tool._tile.x, 2, "two tiles in: %s" % tool._tile)
	assert_eq(_far(tool._tile, Vector2i(0, 30)), 2, "the nearest place inside")


func test_a_coaster_names_the_part_past_the_edge() -> void:
	var p: Park = Fx.park(96, 12)
	var d: TrackDesign = p.defs.designs[HOPPER]
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 40, 40, 12, 1))
	if not placed.ok:
		fail("placed")
		return
	rig = Rig.new(p)
	rig.host.start_move(int(placed.data["id"]))
	var tool: MoveTool = rig.host.designing as MoveTool
	var seen: String = ""
	for x: int in range(0, 96, 3):
		tool.tap(rig.at(Vector2i(x, 95)))
		if tool._result != null and tool._result.error == "off_map":
			seen = str(tool.info()["text"])
			break
	if seen.is_empty():
		fail("no tap along the edge was past it")
		return
	assert_true(seen.begins_with("Its station would be") or seen.begins_with("Piece "), seen)
	assert_true(seen.ends_with("Move it away from the edge."), seen)


func test_the_edge_words() -> void:
	assert_eq(MoveTool.edge_words(CommandResult.failure("off_map", {"index": 0, "piece": "Station"}), true),
		"Its station would be past the edge of the map. Move it away from the edge.")
	assert_eq(MoveTool.edge_words(CommandResult.failure("off_map", {"index": 12, "piece": "Left turn"}), true),
		"Piece 12, Left turn, would be past the edge of the map. Move it away from the edge.")
	assert_eq(MoveTool.edge_words(CommandResult.failure("off_map", {"index": 0}), false),
		"Part of it would be past the edge of the map. Move it away from the edge.")
