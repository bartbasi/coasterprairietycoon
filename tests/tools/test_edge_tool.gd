# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Building walls and fences by finger on a real park (UX 5.3 "Walls and
## fences", DESIGN 18.1a): a drag builds a clean row as one undo with its
## price shown first, a tap builds one piece and the next tap the level
## above, Turn faces the row the other way, a refused edge is skipped with
## words that say what to use, and Demolish takes a wall from the top.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Ev: GDScript = preload("res://tests/tools/fakes/events.gd")
const FakeView: GDScript = preload("res://tests/tools/fakes/fake_view.gd")

static var _defs: DefLibrary
var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	park = Park.new(_defs, 5)
	park.world.setup(32, 32, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	park.finance.cash = 50_000_000
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


## The screen point over a spot on the ground, in tiles.
func _at(f: Vector2) -> Vector2:
	return f * FakeView.SCALE


func _drag(points: Array[Vector2], lift: bool = true) -> void:
	host.handle_input(Ev.touch(0, _at(points[0]), true))
	rig.advance(30)
	for i: int in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var n: int = maxi(1, ceili(a.distance_to(b) / 0.3))
		for k: int in n:
			host.handle_input(Ev.drag(0, _at(a.lerp(b, float(k + 1) / float(n)))))
			rig.advance(16)
	if lift:
		host.handle_input(Ev.touch(0, _at(points[points.size() - 1]), false))


func _tap(f: Vector2) -> void:
	host.handle_input(Ev.touch(0, _at(f), true))
	rig.advance(60)
	host.handle_input(Ev.touch(0, _at(f), false))
	rig.advance(400)


func _pieces(def_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in park.world.scenery_ids:
		var item: Dictionary = park.world.scenery_item(id)
		if str(item.get("def", "")) == def_id:
			out.append(item)
	return out


func _undo_size() -> int:
	return (host.get("_undo") as Array).size()


func test_walls_open_the_edge_tool_without_a_paint_switch() -> void:
	host.start_place("scenery", "wall_brick")
	assert_true(host.placer is EdgeTool)
	assert_false(host.can_paint(), "walls are always drawn in rows: no switch")
	assert_true(host.painting(), "every drag draws a row")
	host.start_place("scenery", "tree_oak")
	assert_false(host.placer is EdgeTool)


func test_a_drag_builds_a_clean_row_as_one_undo_with_its_price_first() -> void:
	host.start_place("scenery", "wall_brick")
	var undo: int = _undo_size()
	_drag([Vector2(4.0, 10.1), Vector2(10.0, 9.9)] as Array[Vector2], false)
	var text: String = str(host.info()["text"])
	assert_true(text.begins_with("Brick Wall, 6 pieces, $"), "the whole row's price before it is built: %s" % text)
	assert_eq(_pieces("wall_brick").size(), 0, "nothing built before the finger lifts")
	host.handle_input(Ev.touch(0, _at(Vector2(10.0, 9.9)), false))
	var row: Array[Dictionary] = _pieces("wall_brick")
	assert_eq(row.size(), 6)
	for item: Dictionary in row:
		var t: Vector2i = item["tile"]
		var on_line: bool = (t.y == 10 and int(item["edge"]) == 0) or (t.y == 9 and int(item["edge"]) == 2)
		assert_true(on_line, "on the edge line y = 10: %s" % str(item))
		assert_eq(int(item["level"]), 0)
	assert_eq(_undo_size(), undo + 1, "one drag is one undo")
	host.undo()
	assert_eq(_pieces("wall_brick").size(), 0)


func test_a_corner_is_clean_and_a_bent_row_faces_out() -> void:
	host.start_place("scenery", "fence_picket")
	_drag([Vector2(5.0, 5.0), Vector2(9.0, 5.0), Vector2(9.0, 9.0)] as Array[Vector2])
	var row: Array[Dictionary] = _pieces("fence_picket")
	assert_eq(row.size(), 8, "4 along the top, 4 down the side")
	for item: Dictionary in row:
		var t: Vector2i = item["tile"]
		assert_true(t.y == 4 or t.x == 9, "faces out of the bend: %s" % str(item))


func test_turn_flips_the_row_and_is_kept() -> void:
	host.start_place("scenery", "fence_picket")
	host.rotate_ghost()
	assert_true(bool(host.info()["flipped"]))
	_drag([Vector2(5.0, 5.0), Vector2(9.0, 5.0), Vector2(9.0, 9.0)] as Array[Vector2])
	for item: Dictionary in _pieces("fence_picket"):
		var t: Vector2i = item["tile"]
		assert_true(t.y >= 5 and t.x <= 8, "turned: faces into the bend: %s" % str(item))
	host.close_tool()
	host.start_place("scenery", "wall_brick")
	assert_true((host.placer as EdgeTool).flipped, "the choice stays for the session")


func test_a_row_that_carries_on_a_standing_wall_faces_as_it_does() -> void:
	host.start_place("scenery", "wall_brick")
	host.rotate_ghost()
	_drag([Vector2(4.0, 10.0), Vector2(7.0, 10.0)] as Array[Vector2])
	for item: Dictionary in _pieces("wall_brick"):
		assert_eq((item["tile"] as Vector2i).y, 9, "turned: faces the north tiles")
	host.rotate_ghost()
	_drag([Vector2(7.0, 10.0), Vector2(10.0, 10.0)] as Array[Vector2])
	var row: Array[Dictionary] = _pieces("wall_brick")
	assert_eq(row.size(), 6)
	for item: Dictionary in row:
		assert_eq((item["tile"] as Vector2i).y, 9, "the new part faces as the wall it carries on: %s" % str(item))


func test_a_tap_on_a_wall_with_a_door_swaps_it_in_place_as_one_undo() -> void:
	host.start_place("scenery", "fair_wall_plank")
	_tap(Vector2(12.5, 12.1))
	var wall: int = park.world.edge_pieces(Vector2i(12, 12), 0)[0]
	assert_true(wall != 0)
	host.start_place("scenery", "fair_wall_door")
	rig.view.things[Vector2i(12, 12)] = {"kind": "scenery", "id": wall}
	var undo: int = _undo_size()
	_tap(Vector2(12.5, 12.1))
	assert_eq(_pieces("fair_wall_plank").size(), 0)
	assert_eq(_pieces("fair_wall_door").size(), 1)
	var door: Dictionary = _pieces("fair_wall_door")[0]
	assert_eq(int(door["level"]), 0, "in the wall's place")
	assert_eq(_undo_size(), undo + 1, "one undo")
	assert_true(rig.notices[rig.notices.size() - 1].begins_with("Swapped for Tent Door Wall."))
	host.undo()
	assert_eq(_pieces("fair_wall_plank").size(), 1, "undo puts the wall back")
	assert_eq(_pieces("fair_wall_door").size(), 0)


func test_a_swap_under_a_second_level_keeps_the_level_on_top() -> void:
	host.start_place("scenery", "fair_wall_plank")
	_tap(Vector2(12.5, 12.1))
	_tap(Vector2(12.5, 12.1))
	var stack: PackedInt32Array = park.world.edge_pieces(Vector2i(12, 12), 0)
	assert_true(stack[0] != 0 and stack[1] != 0, "two levels: %s" % [stack])
	var cash: int = park.finance.cash
	host.start_place("scenery", "fair_wall_window")
	rig.view.things[Vector2i(12, 12)] = {"kind": "scenery", "id": stack[0]}
	var undo: int = _undo_size()
	_tap(Vector2(12.5, 12.1))
	stack = park.world.edge_pieces(Vector2i(12, 12), 0)
	assert_eq(str(park.world.scenery_item(stack[0]).get("def", "")), "fair_wall_window", "the window takes level 1")
	assert_eq(str(park.world.scenery_item(stack[1]).get("def", "")), "fair_wall_plank", "the plank stays on top")
	assert_eq(_undo_size(), undo + 1, "one undo")
	var window: int = park.defs.scenery_item("fair_wall_window").build_cost
	var plank: int = park.defs.scenery_item("fair_wall_plank").build_cost
	assert_eq(cash - park.finance.cash, window - plank, "built today: the player pays the difference only")
	host.undo()
	stack = park.world.edge_pieces(Vector2i(12, 12), 0)
	assert_eq(str(park.world.scenery_item(stack[0]).get("def", "")), "fair_wall_plank")
	assert_eq(str(park.world.scenery_item(stack[1]).get("def", "")), "fair_wall_plank")
	assert_eq(park.finance.cash, cash, "undo gives the money back")


func test_a_trim_is_built_on_top_not_swapped() -> void:
	host.start_place("scenery", "fair_wall_plank")
	_tap(Vector2(12.5, 12.1))
	var wall: int = park.world.edge_pieces(Vector2i(12, 12), 0)[0]
	host.start_place("scenery", "fair_edge_valance")
	rig.view.things[Vector2i(12, 12)] = {"kind": "scenery", "id": wall}
	_tap(Vector2(12.5, 12.1))
	var stack: PackedInt32Array = park.world.edge_pieces(Vector2i(12, 12), 0)
	assert_eq(stack[0], wall, "the wall stays")
	assert_eq(str(park.world.scenery_item(stack[1]).get("def", "")), "fair_edge_valance", "the trim goes on top")


func test_the_set_row_lists_walls_door_trim_and_roofs_and_switches() -> void:
	host.start_place("scenery", "fair_wall_plank")
	var ids: Array[String] = []
	for entry: Dictionary in host.set_pieces():
		ids.append(str(entry["id"]))
	assert_eq(ids, ["fair_wall_canvas", "fair_wall_plank", "fair_wall_window", "fair_wall_door", "fair_edge_valance", "fair_roof_canopy", "fair_roof_pennant"] as Array[String])
	host.rotate_ghost()
	assert_true(host.switch_piece("fair_wall_door"))
	assert_eq(str(host.placer.def_id), "fair_wall_door")
	assert_true((host.placer as EdgeTool).flipped, "Turn is kept")
	assert_true(host.switch_piece("fair_roof_canopy"))
	assert_true(host.placer.is_roof())
	assert_eq(host.set_pieces().size(), 7, "a roof shows its set too")
	assert_false(host.switch_piece("wall_brick"), "not of the set")
	host.start_place("scenery", "wall_brick")
	assert_eq(host.set_pieces().size(), 0, "a plain wall has no set")


func test_the_ghost_shows_every_piece_of_the_row_and_marks_refused_ones() -> void:
	for i: int in World.EDGE_LEVELS:
		assert_true(park.execute(WorldArea.scenery_place_edge("fence_plain", 6, 10, 2)).ok)
	host.start_place("scenery", "wall_brick")
	host.rotate_ghost()
	_drag([Vector2(4.0, 11.0), Vector2(9.0, 11.0)] as Array[Vector2], false)
	var pieces: Array = rig.view.ghost_edges
	assert_eq(pieces.size(), 5, str(pieces))
	var bad: int = 0
	for piece: Dictionary in pieces:
		assert_eq(str(piece["def"]), "wall_brick")
		if not bool(piece["ok"]):
			bad += 1
			assert_eq(int(piece["level"]), World.EDGE_LEVELS - 1, "a full edge shows on its top level")
		else:
			assert_eq(int(piece["level"]), 0)
	assert_eq(bad, 1, "the full edge is refused and shown so")
	assert_false(rig.view.ghost_edges_ok)
	host.handle_input(Ev.touch(0, _at(Vector2(9.0, 11.0)), false))
	assert_eq(rig.view.ghost_edges.size(), 1, "after building: the next piece only")


func test_look_inside_is_offered_for_scenery_and_kept_in_the_view() -> void:
	assert_false(host.can_see_inside())
	host.start_place("scenery", "fair_wall_plank")
	assert_true(host.can_see_inside())
	host.set_see_inside(true)
	assert_true(host.see_inside())
	assert_true(rig.view.see_inside)


func test_drawing_along_standing_walls_builds_the_next_level_on_all() -> void:
	host.start_place("scenery", "wall_brick")
	_drag([Vector2(4.0, 10.0), Vector2(8.0, 10.0)] as Array[Vector2])
	_drag([Vector2(4.0, 10.0), Vector2(8.0, 10.0)] as Array[Vector2], false)
	assert_true(str(host.info()["text"]).contains("4 pieces, level 2"), str(host.info()["text"]))
	host.handle_input(Ev.touch(0, _at(Vector2(8.0, 10.0)), false))
	assert_eq(_pieces("wall_brick").size(), 8)


func test_a_tap_builds_one_piece_and_the_next_tap_the_level_above() -> void:
	host.start_place("scenery", "wall_brick")
	for level: int in 4:
		_tap(Vector2(12.5, 12.1))
		assert_eq(_pieces("wall_brick").size(), level + 1)
		var next: String = str(host.info()["text"])
		if level < 3:
			assert_eq(next, "Level %d of 4 next." % (level + 2))
		else:
			assert_eq(next, "This edge is full.")
	assert_eq(park.world.edge_pieces(Vector2i(12, 12), 0).size(), 4)
	_tap(Vector2(12.5, 12.1))
	assert_eq(_pieces("wall_brick").size(), 4, "a full edge takes no more")
	assert_eq(rig.notices[rig.notices.size() - 1], "This edge is already built as high as it goes.")


func test_an_edge_a_path_crosses_is_skipped_and_says_use_a_door() -> void:
	var line: Array = []
	for y: int in range(8, 13):
		line.append([15, y, 4, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok)
	host.start_place("scenery", "wall_brick")
	_drag([Vector2(12.0, 10.0), Vector2(19.0, 10.0)] as Array[Vector2], false)
	var text: String = str(host.info()["text"])
	assert_true(text.contains("6 pieces") and text.contains("1 edge skipped: A path goes through here. Use a door."), text)
	host.handle_input(Ev.touch(0, _at(Vector2(19.0, 10.0)), false))
	assert_eq(_pieces("wall_brick").size(), 6, "the rest is built")
	assert_true(rig.notices[rig.notices.size() - 1].contains("Use a door."))
	host.start_place("scenery", "fair_wall_door")
	_tap(Vector2(15.5, 10.1))
	assert_eq(_pieces("fair_wall_door").size(), 1, "a door stands where the path crosses")


func test_a_shaky_finger_draws_one_straight_row() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	host.start_place("scenery", "hedge")
	var points: Array[Vector2] = []
	for i: int in 25:
		points.append(Vector2(3.0 + i * 0.25, 20.0 + rng.randf_range(-0.6, 0.6)))
	_drag(points)
	var row: Array[Dictionary] = _pieces("hedge")
	assert_eq(row.size(), 6, "tiles 3 to 8")
	for item: Dictionary in row:
		var t: Vector2i = item["tile"]
		assert_true(t.y == 20 or t.y == 19, "one row: %s" % str(item))


func test_a_second_finger_drops_the_row() -> void:
	host.start_place("scenery", "wall_brick")
	_drag([Vector2(4.0, 10.0), Vector2(9.0, 10.0)] as Array[Vector2], false)
	host.handle_input(Ev.touch(1, _at(Vector2(14, 14)), true))
	host.handle_input(Ev.touch(1, _at(Vector2(14, 14)), false))
	host.handle_input(Ev.touch(0, _at(Vector2(9.0, 10.0)), false))
	assert_eq(_pieces("wall_brick").size(), 0)


func test_demolish_takes_a_wall_from_the_top() -> void:
	host.start_place("scenery", "wall_brick")
	_tap(Vector2(12.5, 12.1))
	_tap(Vector2(12.5, 12.1))
	var stack: PackedInt32Array = park.world.edge_pieces(Vector2i(12, 12), 0)
	assert_true(stack[0] != 0 and stack[1] != 0)
	host.start_demolish()
	# The view finds the bottom piece under the finger.
	rig.view.things[Vector2i(12, 12)] = {"kind": "scenery", "id": stack[0]}
	rig.tap(Vector2i(12, 12))
	assert_eq(int(host.demolisher.marks[0]["id"]), stack[1], "the top piece is marked first")
	rig.tap(Vector2i(12, 12))
	assert_eq(host.demolisher.marks.size(), 2, "then the one under it")
	assert_true(bool(host.info()["can_confirm"]), "the button is on: the top comes down first (%s)" % host.info()["text"])
	host.confirm()
	assert_eq(_pieces("wall_brick").size(), 0, "both come down, top first")


func test_each_demolish_drag_along_a_wall_marks_the_next_level_down() -> void:
	host.start_place("scenery", "wall_brick")
	_drag([Vector2(4.0, 10.0), Vector2(7.0, 10.0)] as Array[Vector2])
	_drag([Vector2(4.0, 10.0), Vector2(7.0, 10.0)] as Array[Vector2])
	assert_eq(_pieces("wall_brick").size(), 6)
	host.start_demolish()
	for x: int in [4, 5, 6]:
		var stack: PackedInt32Array = park.world.edge_pieces(Vector2i(x, 10), 0)
		if stack[0] == 0:
			stack = park.world.edge_pieces(Vector2i(x, 9), 2)
		rig.view.things[Vector2i(x, 10)] = {"kind": "scenery", "id": stack[0]}
		rig.view.things[Vector2i(x, 9)] = {"kind": "scenery", "id": stack[0]}
	_drag([Vector2(4.5, 10.0), Vector2(6.5, 10.0)] as Array[Vector2])
	assert_eq(host.demolisher.marks.size(), 3, "the first drag marks the top of each wall")
	_drag([Vector2(4.5, 10.0), Vector2(6.5, 10.0)] as Array[Vector2])
	assert_eq(host.demolisher.marks.size(), 6, "the second drag marks the level under it")
	assert_true(bool(host.info()["can_confirm"]), str(host.info()["text"]))
	host.confirm()
	assert_eq(_pieces("wall_brick").size(), 0, "one Demolish takes both levels")


## Roofs: a drag lays a rectangle, one undo, the price first; a tile that
## can't take one is skipped (DESIGN 18.3).
func test_a_drag_lays_a_rectangle_of_roofs_as_one_undo() -> void:
	assert_true(park.execute(WorldArea.scenery_place("tree_oak", 22, 21, 0)).ok)
	host.start_place("scenery", "fair_roof_canopy")
	assert_true(host.placer.is_roof())
	var undo: int = _undo_size()
	_drag([Vector2(20.5, 20.5), Vector2(22.5, 21.5)] as Array[Vector2], false)
	var text: String = str(host.info()["text"])
	assert_true(text.contains("5 roofs") and text.contains("1 tile skipped"), text)
	assert_eq(rig.view.ghost_roofs.size(), 6, "every roof of the rectangle shows, the refused one too")
	assert_false(rig.view.ghost_roofs_ok)
	assert_eq(_pieces("fair_roof_canopy").size(), 0, "nothing built before the finger lifts")
	host.handle_input(Ev.touch(0, _at(Vector2(22.5, 21.5)), false))
	assert_eq(_pieces("fair_roof_canopy").size(), 5)
	assert_eq(_undo_size(), undo + 1)
	host.undo()
	assert_eq(_pieces("fair_roof_canopy").size(), 0)
