# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Path and queue painting (UX 5.2).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

var rig: Variant
var host: ToolHost


func before_each() -> void:
	rig = Rig.new()
	host = rig.host
	host.start_path(false, "brick")


func after_each() -> void:
	rig.free_all()


func _built() -> Array:
	var list: Array[Dictionary] = rig.park.commands_of("path_place")
	return list[list.size() - 1]["tiles"] if not list.is_empty() else []


func test_drag_and_release_builds_one_stroke() -> void:
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)])
	var cmds: Array[Dictionary] = rig.park.commands_of("path_place")
	assert_eq(cmds.size(), 1, "one command for the stroke")
	assert_eq(cmds[0]["style"], "brick")
	assert_eq(cmds[0]["kind"], PathNode.KIND_PATH)
	assert_eq(_built().size(), 4)
	assert_eq(_built()[0], [2, 2, 4, -1], "flat ground at 4 m")
	assert_true(host.can_undo())


func test_ghost_shows_while_dragging() -> void:
	rig.drag([Vector2i(2, 2), Vector2i(3, 2)], false)
	assert_eq(rig.view.ghost_path.size(), 2)
	assert_true(rig.view.ghost_path_ok)
	assert_eq(host.info()["cost"], 200)
	assert_eq(host.info()["label"], "2 tiles")


func test_tap_builds_one_tile() -> void:
	rig.tap(Vector2i(6, 6))
	assert_eq(_built(), [[6, 6, 4, -1]])


func test_diagonal_move_fills_the_corner() -> void:
	rig.drag([Vector2i(2, 2), Vector2i(3, 3)])
	assert_eq(_built().size(), 3, "four-connected: a corner tile is added")


func test_dragging_back_takes_tiles_off() -> void:
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(3, 2)])
	assert_eq(_built().size(), 2)


func test_follow_ground_makes_slopes_where_ground_rises_2_m() -> void:
	var w: World = rig.park.world
	# Raise the east edge of tile (3, 2) and everything east of it by 2 m.
	for y: int in w.height + 1:
		for x: int in range(4, w.width + 1):
			w.corners[y * (w.width + 1) + x] = 6
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)])
	assert_eq(_built(), [[2, 2, 4, -1], [3, 2, 4, 1], [4, 2, 6, -1]])


func test_keep_level_holds_the_start_height() -> void:
	host.path.set_height_mode(PathTool.Height.KEEP_LEVEL)
	host.path.step_start_height(3)
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)])
	assert_eq(_built(), [[2, 2, 7, -1], [3, 2, 7, -1], [4, 2, 7, -1]])


func test_ramp_up_rises_2_m_a_tile_toward_the_drag() -> void:
	host.path.set_height_mode(PathTool.Height.RAMP_UP)
	rig.drag([Vector2i(2, 5), Vector2i(2, 4), Vector2i(2, 3)])
	assert_eq(_built(), [[2, 5, 4, 0], [2, 4, 6, 0], [2, 3, 8, 0]])


func test_ramp_down_falls_2_m_a_tile() -> void:
	host.path.set_height_mode(PathTool.Height.RAMP_DOWN)
	rig.drag([Vector2i(2, 2), Vector2i(3, 2)])
	assert_eq(_built(), [[2, 2, 2, 3], [3, 2, 0, 3]])


func test_starting_on_a_path_keeps_its_deck_and_skips_it() -> void:
	rig.park.add_path(Vector2i(2, 2), 9)
	host.path.set_height_mode(PathTool.Height.KEEP_LEVEL)
	rig.drag([Vector2i(2, 2), Vector2i(3, 2)])
	assert_eq(_built(), [[3, 2, 9, -1]])


func test_refused_tiles_wait_for_a_yes() -> void:
	rig.park.refused_tiles.append(Vector2i(4, 2))
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)])
	assert_eq(rig.park.commands_of("path_place").size(), 0, "nothing built yet")
	var info: Dictionary = host.info()
	assert_true(info["can_confirm"])
	assert_eq(info["label"], "Build 3 of 4 tiles")
	assert_eq(info["text"], "Blocked by scenery at 4 m.")
	assert_eq(rig.view.ghost_path.size(), 3, "the ghost shows what would be built")
	host.confirm()
	assert_eq(_built().size(), 3)


func test_cancel_drops_a_waiting_stroke() -> void:
	rig.park.refused_tiles.append(Vector2i(3, 2))
	rig.drag([Vector2i(2, 2), Vector2i(3, 2)])
	host.cancel()
	assert_eq(host.tool_name(), "path", "first cancel only drops the stroke")
	host.confirm()
	assert_eq(rig.park.commands_of("path_place").size(), 0)


func test_all_refused_says_why() -> void:
	rig.park.refused_tiles.append(Vector2i(2, 2))
	rig.tap(Vector2i(2, 2))
	assert_eq(rig.notices[rig.notices.size() - 1], "Blocked by scenery at 4 m.")


func test_queue_mode_sends_queue_kind() -> void:
	host.start_path(true, "")
	assert_eq(host.tool_name(), "queue")
	rig.tap(Vector2i(2, 2))
	assert_eq(rig.park.commands_of("path_place")[0]["kind"], PathNode.KIND_QUEUE)
	# Queues keep their own last look (UX 5.2), apart from paths.
	assert_eq(rig.park.commands_of("path_place")[0]["style"], host.queue_style(), "keeps the last queue look")
	host.close_tool()
	host.start_path(false, "")
	assert_eq(host.path.style, "brick", "the path look is kept apart")


func test_long_press_picks_up_a_path_style() -> void:
	var node: PathNode = rig.park.add_path(Vector2i(7, 7))
	node.style = "boardwalk"
	node.kind = PathNode.KIND_QUEUE
	rig.view.things[Vector2i(7, 7)] = {"kind": "path", "id": node.id}
	rig.long_press(Vector2i(7, 7))
	assert_eq(host.path.style, "boardwalk")
	assert_true(host.path.queue)
	assert_eq(rig.park.commands_of("path_place").size(), 0, "a long press builds nothing")
