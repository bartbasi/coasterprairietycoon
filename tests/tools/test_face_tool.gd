# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Hanging posters, awnings and neon signs on walls by finger (FEATURES F26,
## UX 5.3 "On a wall"): a tap hangs one on the side the camera sees, a second
## tap or Turn takes the other side, a drag along walls hangs one on each as
## one undo, the ghost shows while the finger is down, no wall says so, and
## Demolish takes the poster, not the wall, and says what goes with a wall.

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
	# A row of brick walls on the north edges of tiles (4..8, 10).
	for x: int in range(4, 9):
		assert_true(park.execute(WorldArea.scenery_place_edge("wall_brick", x, 10, 0)).ok)


func after_each() -> void:
	rig.free_all()


func _at(f: Vector2) -> Vector2:
	return f * FakeView.SCALE


func _tap(f: Vector2) -> void:
	host.handle_input(Ev.touch(0, _at(f), true))
	rig.advance(60)
	host.handle_input(Ev.touch(0, _at(f), false))
	rig.advance(400)


func _faces(def_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in park.world.scenery_ids:
		var item: Dictionary = park.world.scenery_item(id)
		if str(item.get("def", "")) == def_id and item.has("face"):
			out.append(item)
	return out


func _undo_size() -> int:
	return (host.get("_undo") as Array).size()


func test_a_wall_piece_opens_the_face_tool_and_a_signpost_does_not_open_the_wall_tool() -> void:
	host.start_place("scenery", "poster_pirate")
	assert_true(host.placer is FaceTool)
	assert_false(host.placer is EdgeTool)
	assert_true(host.set_pieces().is_empty(), "no set row for a piece on a wall")
	host.start_place("scenery", "wall_brick")
	assert_true(host.placer is EdgeTool)
	for entry: Dictionary in host.set_pieces():
		var def: SceneryDef = _defs.scenery_item(str(entry["id"]))
		assert_false(def.face, "a wall's set row lists no posters: %s" % entry["id"])


func test_a_tap_on_a_wall_hangs_it_on_the_seen_side_and_a_second_tap_on_the_other() -> void:
	host.start_place("scenery", "neon_star")
	# Just north of the edge line y = 10, on the wall of tile (6, 10).
	_tap(Vector2(6.5, 9.9))
	var hung: Array[Dictionary] = _faces("neon_star")
	assert_eq(hung.size(), 1, str(host.info()))
	var first: Dictionary = hung[0]
	assert_eq(first["tile"], Vector2i(6, 10))
	assert_eq(int(first["edge"]), 0)
	assert_eq(int(first["level"]), 0)
	# The camera looks from the south east (down the screen is +x, +y): it
	# sees the face toward the wall's own tile, south of the edge.
	assert_eq(int(first["face"]), FaceTool.seen_face(0, Vector2(1, 1)))
	assert_eq(int(first["face"]), 0)
	_tap(Vector2(6.5, 9.9))
	hung = _faces("neon_star")
	assert_eq(hung.size(), 2, "the second tap takes the other side: %s" % str(host.info()))
	var faces: Array[int] = []
	for item: Dictionary in hung:
		faces.append(int(item["face"]))
	faces.sort()
	assert_eq(faces, [0, 1] as Array[int])
	# Both sides taken: the words say so.
	_tap(Vector2(6.5, 9.9))
	assert_eq(_faces("neon_star").size(), 2)
	assert_true(str(host.info()["text"]).begins_with("This side of the wall is taken by"), str(host.info()))


func test_turn_puts_the_next_piece_on_the_far_side() -> void:
	host.start_place("scenery", "poster_space")
	host.rotate_ghost()
	assert_true(bool(host.info().get("flipped", false)))
	_tap(Vector2(5.5, 10.1))
	var hung: Array[Dictionary] = _faces("poster_space")
	assert_eq(hung.size(), 1)
	assert_eq(int(hung[0]["face"]), 1, "turned: the side away from the camera")


func test_no_wall_says_so_and_hangs_nothing() -> void:
	host.start_place("scenery", "poster_space")
	_tap(Vector2(15.5, 15.5))
	assert_eq(_faces("poster_space").size(), 0)
	assert_eq(str(host.info()["text"]), "Needs a wall. Build one first, then hang it on.")
	assert_eq(ToolText.reason(park, CommandResult.failure("no_wall", {})), "Needs a wall. Build one first, then hang it on.")


func test_the_ghost_shows_on_the_wall_while_the_finger_is_down() -> void:
	host.start_place("scenery", "neon_heart")
	var view: Variant = rig.view
	host.handle_input(Ev.touch(0, _at(Vector2(7.5, 9.9)), true))
	assert_eq(_faces("neon_heart").size(), 0, "nothing hung before the finger lifts")
	var ghost: Array = view.ghost_edges
	assert_eq(ghost.size(), 1, "the ghost is on the wall already")
	assert_eq(ghost[0]["tile"], Vector2i(7, 10))
	assert_eq(int(ghost[0]["face"]), 0)
	assert_true(str(host.info()["text"]).contains("$"), "the price shows: %s" % str(host.info()))
	host.handle_input(Ev.touch(0, _at(Vector2(7.5, 9.9)), false))
	rig.advance(400)
	assert_eq(_faces("neon_heart").size(), 1)


func test_a_drag_along_the_walls_hangs_one_on_each_as_one_undo() -> void:
	host.start_place("scenery", "wall_awning")
	var undo: int = _undo_size()
	host.handle_input(Ev.touch(0, _at(Vector2(4.5, 10.05)), true))
	rig.advance(30)
	for k: int in 40:
		host.handle_input(Ev.drag(0, _at(Vector2(4.5 + 4.0 * float(k + 1) / 40.0, 10.05))))
		rig.advance(16)
	var text: String = str(host.info()["text"])
	assert_true(text.contains("5 pieces"), "the whole row's price first: %s" % text)
	assert_eq(_faces("wall_awning").size(), 0, "nothing hung before the finger lifts")
	host.handle_input(Ev.touch(0, _at(Vector2(8.5, 10.05)), false))
	assert_eq(_faces("wall_awning").size(), 5)
	assert_eq(_undo_size(), undo + 1, "one drag is one undo")
	host.undo()
	assert_eq(_faces("wall_awning").size(), 0)


func test_demolish_takes_the_poster_not_the_wall_and_a_wall_says_its_pieces_go() -> void:
	assert_true(park.execute(WorldArea.scenery_place_face("neon_star", 6, 10, 0, 0, 0)).ok)
	var star: int = park.world.face_piece(Vector2i(6, 10), 0, 0, 0)
	var wall: int = park.world.edge_piece(Vector2i(6, 10), 0, 0)
	assert_ne(star, 0)
	host.start_demolish()
	var tool: DemolishTool = host.demolisher
	tool.marks.clear()
	# The view picks the poster: it is marked by itself, by its name.
	(rig.view as Variant).things[Vector2i(6, 10)] = {"kind": "scenery", "id": star, "def": "neon_star"}
	tool.tap(_at(Vector2(6.5, 10.5)))
	assert_eq(tool.marks.size(), 1)
	assert_eq(int(tool.marks[0]["id"]), star, "the poster, not the wall")
	assert_true(str(tool.info()["text"]).contains("Neon Star"), str(tool.info()))
	tool.confirm()
	assert_true(park.world.scenery_item(star).is_empty(), "the poster is gone")
	assert_false(park.world.scenery_item(wall).is_empty(), "the wall stands")
	# A wall with a piece on it says that the piece goes too.
	assert_true(park.execute(WorldArea.scenery_place_face("neon_star", 6, 10, 0, 0, 1)).ok)
	(rig.view as Variant).things[Vector2i(6, 10)] = {"kind": "scenery", "id": wall, "def": "wall_brick"}
	tool.tap(_at(Vector2(6.5, 10.5)))
	assert_true(str(tool.info()["text"]).contains("The Neon Star on it goes too."), str(tool.info()))


func test_the_wall_tool_does_not_build_on_a_poster() -> void:
	assert_true(park.execute(WorldArea.scenery_place_face("poster_pirate", 5, 10, 0, 0, 0)).ok)
	var poster: int = park.world.face_piece(Vector2i(5, 10), 0, 0, 0)
	host.start_place("scenery", "wall_brick")
	(rig.view as Variant).things[Vector2i(5, 9)] = {"kind": "scenery", "id": poster, "def": "poster_pirate"}
	assert_eq((host.placer as EdgeTool)._piece_at(_at(Vector2(5.5, 9.9))), 0, "a poster is not a wall to build on")
	assert_false(EdgeTool.swappable(park, "wall_brick", "poster_pirate"))


func test_a_signpost_out_of_reach_of_a_path_says_so() -> void:
	assert_eq(PlaceTool.signpost_hint(park, "signpost", Vector2i(20, 20)), "No path within 2 tiles: guests won't see it. Put it beside a path.")
	var spot: Array = WorldArea.ground_tile(park.world, Vector2i(22, 20))
	assert_true(park.execute(WorldArea.path_place([spot], PathNode.KIND_PATH, "paved")).ok)
	assert_eq(PlaceTool.signpost_hint(park, "signpost", Vector2i(20, 20)), "", "a path 2 tiles away is in reach")
	assert_eq(PlaceTool.signpost_hint(park, "tree_oak", Vector2i(20, 20)), "", "only a signpost")


func test_a_tap_on_a_wall_takes_the_piece_on_the_side_we_see_first() -> void:
	assert_true(park.execute(WorldArea.scenery_place_face("poster_space", 7, 10, 0, 0, 0)).ok)
	var poster: int = park.world.face_piece(Vector2i(7, 10), 0, 0, 0)
	var wall: int = park.world.edge_piece(Vector2i(7, 10), 0, 0)
	host.start_demolish()
	var tool: DemolishTool = host.demolisher
	# The view reports the wall: the poster on our side is marked first.
	(rig.view as Variant).things[Vector2i(7, 10)] = {"kind": "scenery", "id": wall, "def": "wall_brick"}
	tool.tap(_at(Vector2(7.5, 10.5)))
	assert_eq(tool.marks.size(), 1)
	assert_eq(int(tool.marks[0]["id"]), poster, "the poster first")
	tool.tap(_at(Vector2(7.5, 10.5)))
	assert_eq(tool.marks.size(), 2)
	assert_eq(int(tool.marks[1]["id"]), wall, "then the wall")


func test_the_mouse_over_a_wall_shows_the_ghost_with_no_button_held() -> void:
	host.start_place("scenery", "neon_bolt")
	var view: Variant = rig.view
	host.handle_input(Ev.motion(_at(Vector2(5.5, 9.9)), 0))
	var ghost: Array = view.ghost_edges
	assert_eq(ghost.size(), 1, "the ghost follows the mouse")
	assert_eq(ghost[0]["tile"], Vector2i(5, 10))
	assert_eq(_faces("neon_bolt").size(), 0, "nothing hung by a hover")
