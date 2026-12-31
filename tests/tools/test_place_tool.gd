# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Placing rides, stalls, path items and scenery, then a flat ride's gates
## (UX 5.3, 5.7, 4.19).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Ev: GDScript = preload("res://tests/tools/fakes/events.gd")

var rig: Variant
var host: ToolHost


func before_each() -> void:
	rig = Rig.new()
	host = rig.host
	rig.park.add_ride_def("spinner", Vector2i(3, 3))


func after_each() -> void:
	rig.free_all()


func test_ghost_starts_in_the_middle_of_the_free_view() -> void:
	host.start_place("ride", "spinner")
	# Free view 640 x 640 at 40 px a tile: the middle is tile (8, 8).
	assert_eq(host.placer.ghost_tile(), Vector2i(8, 8))
	assert_true(host.info()["can_confirm"])
	assert_eq(rig.view.ghost_tiles.size(), 9, "3 by 3 footprint shown")


func test_ghost_starts_on_the_nearest_free_spot() -> void:
	rig.park.refused_tiles.append(Vector2i(7, 7))
	host.start_place("ride", "spinner")
	assert_ne(host.placer.ghost_tile(), Vector2i(8, 8))
	assert_true(host.info()["ok"])


func test_tap_moves_and_rotate_turns_then_place_builds() -> void:
	host.start_place("ride", "spinner")
	rig.tap(Vector2i(12, 10))
	assert_eq(host.placer.ghost_tile(), Vector2i(12, 10))
	host.rotate_ghost()
	host.confirm()
	var cmds: Array[Dictionary] = rig.park.commands_of("ride_place")
	assert_eq(cmds.size(), 1)
	assert_eq([cmds[0]["x"], cmds[0]["y"], cmds[0]["rot"]], [11, 9, 1], "top left of the footprint centered on the tile")


func test_drag_on_the_ghost_moves_it_and_elsewhere_pans() -> void:
	host.start_place("ride", "spinner")
	rig.drag([Vector2i(8, 8), Vector2i(9, 8), Vector2i(10, 8)])
	assert_eq(host.placer.ghost_tile(), Vector2i(10, 8))
	assert_eq(rig.cam.pan_calls, 0)
	rig.drag([Vector2i(1, 1), Vector2i(2, 1)])
	assert_true(rig.cam.pan_calls > 0)
	assert_eq(host.placer.ghost_tile(), Vector2i(10, 8))


func test_refused_spot_cannot_be_placed_and_says_why() -> void:
	host.start_place("stall", "cart")
	rig.park.refused_tiles.append(Vector2i(4, 4))
	rig.tap(Vector2i(4, 4))
	assert_false(host.info()["can_confirm"])
	assert_eq(host.info()["text"], "Blocked by scenery at 4 m.")
	host.confirm()
	assert_eq(rig.park.commands_of("stall_place").size(), 0)


func test_stall_faces_the_one_path_beside_it() -> void:
	rig.park.add_path(Vector2i(5, 4))
	host.start_place("stall", "cart")
	rig.tap(Vector2i(4, 4))
	host.confirm()
	assert_eq(rig.park.commands_of("stall_place")[0]["rot"], 1, "faces east, toward the path")


func test_flat_ride_goes_on_to_entrance_then_exit_then_offers_a_queue() -> void:
	var offered: Array[int] = []
	host.queue_offered.connect(func(id: int) -> void: offered.append(id))
	# A path runs north of the ride's spot, two rows up.
	for x: int in range(5, 12):
		rig.park.add_path(Vector2i(x, 5))
	host.start_place("ride", "spinner")
	host.confirm()
	# Its plan may look a few frames first (ToolHost.plan_connect): nothing
	# opens until it says no one tap joins it.
	var frames: int = 0
	while host.tool_name() == "" and frames < 200:
		rig.advance(1)
		frames += 1
	assert_eq(host.tool_name(), "gates", "straight to the entrance")
	assert_eq(host.gates.which, "entrance")
	var best: Array = host.gates.spots[0]
	assert_eq(best[0].y, 6, "the suggested spot faces the path")
	assert_eq(best[1], 0, "and points north toward it")
	host.confirm()
	var gates: Array[Dictionary] = rig.park.commands_of("ride_gate")
	assert_eq(gates.size(), 1)
	assert_eq(gates[0]["which"], "entrance")
	assert_eq(host.gates.which, "exit")
	# Tap another marked spot for the exit.
	rig.tap(Vector2i(10, 8))
	gates = rig.park.commands_of("ride_gate")
	assert_eq(gates.size(), 2)
	assert_eq([gates[1]["which"], gates[1]["x"], gates[1]["y"], gates[1]["dir"]], ["exit", 10, 8, 1])
	assert_eq(host.tool_name(), "", "done")
	assert_eq(offered.size(), 1)
	host.start_queue(offered[0])
	assert_eq(host.tool_name(), "queue")


func test_tap_off_the_marks_places_nothing() -> void:
	host.start_place("ride", "spinner")
	host.confirm()
	# The way to the paths is looked for in slices: the gate step opens when that ends.
	var waited: int = 0
	while host.gates == null and waited < 200:
		rig.advance(16)
		waited += 1
	rig.tap(Vector2i(1, 1))
	assert_eq(rig.park.commands_of("ride_gate").size(), 0)
	assert_eq(rig.notices[rig.notices.size() - 1], "Tap one of the marked tiles beside the ride.")


func test_path_item_goes_on_the_nearest_edge() -> void:
	var node: PathNode = rig.park.add_path(Vector2i(6, 6))
	rig.view.things[Vector2i(6, 6)] = {"kind": "path", "id": node.id}
	host.start_place("item", "bench")
	# Touch the east part of the tile.
	host.handle_input(Ev.touch(0, Vector2(6 * 40 + 36, 6 * 40 + 20), true))
	rig.advance(50)
	host.handle_input(Ev.touch(0, Vector2(6 * 40 + 36, 6 * 40 + 20), false))
	host.confirm()
	var cmds: Array[Dictionary] = rig.park.commands_of("item_place")
	assert_eq(cmds.size(), 1)
	assert_eq([cmds[0]["node"], cmds[0]["edge"]], [node.id, 1])


func test_scenery_paint_builds_a_stroke_as_one_undo() -> void:
	# A tree: the kind of thing painted in rows (PlaceTool.PAINT_PIECES).
	var def: SceneryDef = SceneryDef.new()
	def.id = "pine"
	def.name = "Pine"
	def.model_params = {"piece": "tree", "size": "F"}
	rig.park.defs.scenery["pine"] = def
	host.start_place("scenery", "pine")
	host.placer.paint = true
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)])
	assert_eq(rig.park.commands_of("scenery_place").size(), 3)
	host.undo()
	assert_eq(rig.park.commands_of("undo").size(), 3, "one undo takes back the whole stroke")
	assert_false(host.can_undo())


func test_tracked_ride_opens_the_builder() -> void:
	rig.park.add_ride_def("big_coaster", Vector2i(1, 1), "tracked")
	host.start_place("ride", "big_coaster")
	assert_eq(host.tool_name(), "track")
	assert_not_null(host.track)


func test_after_a_stall_from_the_build_sheet_the_ghost_hides_and_cancel_is_done() -> void:
	host.start_place("stall", "cart")
	rig.tap(Vector2i(4, 4))
	assert_false(host.info().has("cancel_label"), "nothing placed yet: Cancel")
	host.confirm()
	assert_eq(rig.park.commands_of("stall_place").size(), 1)
	assert_eq(host.tool_name(), "place_stall", "more may follow")
	var info: Dictionary = host.info()
	assert_eq(info["text"], "Placed cart. Tap another spot, or Done.")
	assert_eq(info["cancel_label"], "Done")
	assert_false(info["can_confirm"], "nothing to place until the next tap")
	assert_eq(host.placer.ghost_tile(), Vector2i(-1, -1), "the ghost is hidden")
	# The next tap puts the ghost on that spot and Place works again.
	rig.tap(Vector2i(10, 6))
	assert_true(host.info()["can_confirm"])
	assert_ne(host.info()["text"], "Placed cart. Tap another spot, or Done.")
	host.confirm()
	assert_eq(rig.park.commands_of("stall_place").size(), 2)


func test_a_stall_the_next_step_asked_for_ends_the_tool() -> void:
	host.start_place("stall", "cart")
	host.placer.from_step = true
	rig.tap(Vector2i(4, 4))
	host.confirm()
	assert_eq(rig.park.commands_of("stall_place").size(), 1)
	assert_eq(host.tool_name(), "", "one was asked for, one is built, the tool is gone")


func test_a_flat_scenery_item_hides_its_ghost_after_one() -> void:
	host.start_place("scenery", "tree_birch")
	host.placer.paint = false
	rig.tap(Vector2i(6, 6))
	assert_false(host.placer.paints(), "a flat item is placed with Place")
	host.confirm()
	assert_eq(host.info().get("cancel_label", ""), "Done")
