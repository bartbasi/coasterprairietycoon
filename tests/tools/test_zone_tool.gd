# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The patrol zone tool (UX 5.9) against the real simulation: one finger paints
## cells of 4 by 4 tiles, two fingers move the camera, and nothing is sent until
## Done.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Ev: GDScript = preload("res://tests/tools/fakes/events.gd")

var park: Park
var rig: Variant
var host: ToolHost
var staff_id: int = 0
var saved: Array[int] = []


func before_each() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 41)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	assert_true(hired.ok)
	staff_id = int(hired.data.get("id", 0))
	rig = Rig.new(park)
	host = rig.host
	host.start_zone(staff_id)
	host.zoner.finished.connect(func(id: int) -> void: saved.append(id))


func after_each() -> void:
	rig.free_all()


## The middle tile of a zone cell.
func _tile(cell: Vector2i) -> Vector2i:
	return cell * StaffStore.ZONE_CELL + Vector2i(1, 1)


func test_the_tool_is_a_paint_tool_named_zone() -> void:
	assert_eq(host.tool_name(), "zone")
	assert_true(host.zoner.paints())
	assert_eq(host.info()["label"], "Done")
	assert_true(host.info()["can_confirm"])


func test_a_tap_picks_one_cell_and_sends_nothing() -> void:
	rig.tap(_tile(Vector2i(2, 3)))
	assert_eq(host.zoner.cells.size(), 1)
	assert_true(host.zoner.cells.has(3 * StaffStore.ZONE_ROW + 2))
	assert_eq(park.staff.zone_cells(staff_id).size(), 0, "the park is untouched until Done")
	assert_true(str(host.info()["text"]).contains("1 square"))


func test_a_one_finger_drag_paints_the_cells_it_crosses() -> void:
	rig.drag([_tile(Vector2i(1, 1)), _tile(Vector2i(2, 1)), _tile(Vector2i(3, 1))])
	assert_eq(host.zoner.cells.size(), 3)
	for x: int in [1, 2, 3]:
		assert_true(host.zoner.cells.has(StaffStore.ZONE_ROW + x))


func test_a_fast_finger_that_skips_cells_still_fills_the_line() -> void:
	rig.drag([_tile(Vector2i(0, 0)), _tile(Vector2i(5, 0))])
	assert_eq(host.zoner.cells.size(), 6, "cells 0 to 5 in a row")
	rig.host.zoner.clear_cells()
	rig.drag([_tile(Vector2i(0, 0)), _tile(Vector2i(4, 4))])
	assert_true(host.zoner.cells.has(0))
	assert_true(host.zoner.cells.has(4 * StaffStore.ZONE_ROW + 4))
	assert_true(host.zoner.cells.size() >= 5, "a diagonal has at least 5 cells")


func test_erase_removes_cells_and_add_brings_them_back() -> void:
	rig.drag([_tile(Vector2i(1, 1)), _tile(Vector2i(4, 1))])
	assert_eq(host.zoner.cells.size(), 4)
	host.zoner.set_adding(false)
	rig.drag([_tile(Vector2i(2, 1)), _tile(Vector2i(3, 1))])
	assert_eq(host.zoner.cells.size(), 2)
	assert_false(host.zoner.cells.has(StaffStore.ZONE_ROW + 2))
	host.zoner.set_adding(true)
	rig.tap(_tile(Vector2i(2, 1)))
	assert_eq(host.zoner.cells.size(), 3)


func test_done_sends_one_command_with_every_cell() -> void:
	rig.drag([_tile(Vector2i(1, 2)), _tile(Vector2i(3, 2))])
	host.confirm()
	var cells: Array[Vector2i] = park.staff.zone_cells(staff_id)
	assert_eq(cells.size(), 3)
	assert_true(cells.has(Vector2i(1, 2)) and cells.has(Vector2i(2, 2)) and cells.has(Vector2i(3, 2)))
	assert_eq(saved, [staff_id], "the screen is told it was saved")
	assert_false(host.can_undo(), "a zone is a setting, not on the undo stack")


func test_cancel_drops_the_draft() -> void:
	rig.tap(_tile(Vector2i(1, 1)))
	host.cancel()
	assert_eq(host.tool_name(), "", "cancel closes the tool")
	assert_eq(park.staff.zone_cells(staff_id).size(), 0)
	assert_eq(saved.size(), 0)


func test_clear_then_done_is_the_whole_park() -> void:
	park.execute(StaffArea.staff_zone(staff_id, [[1, 1], [2, 1]]))
	host.close_tool()
	host.start_zone(staff_id)
	assert_eq(host.zoner.cells.size(), 2, "the tool starts from the member's zone")
	host.zoner.clear_cells()
	assert_true(str(host.info()["text"]).contains("Whole park"))
	host.confirm()
	assert_eq(park.staff.zone_cells(staff_id).size(), 0)


func test_whole_park_sends_an_empty_zone_at_once() -> void:
	park.execute(StaffArea.staff_zone(staff_id, [[1, 1]]))
	host.close_tool()
	host.start_zone(staff_id)
	host.zoner.whole_park()
	assert_eq(park.staff.zone_cells(staff_id).size(), 0)


func test_the_outline_has_only_the_edge_tiles() -> void:
	rig.tap(_tile(Vector2i(2, 2)))
	assert_eq(host.zoner.edge_tiles().size(), 12, "one cell: its 12 edge tiles")
	assert_true(rig.view.ghost_tiles_ok)
	assert_eq(rig.view.ghost_tiles.size(), 12)
	rig.tap(_tile(Vector2i(3, 2)))
	rig.tap(_tile(Vector2i(2, 3)))
	rig.tap(_tile(Vector2i(3, 3)))
	assert_eq(host.zoner.edge_tiles().size(), 28, "a 2 by 2 block: 8 tiles a side, 28 on the edge")


func test_the_outline_never_wraps_at_the_right_edge_of_the_grid() -> void:
	var grid: Vector2i = StaffStore.zone_grid(park)
	var tool: ZoneTool = host.zoner
	tool.cells[3 * StaffStore.ZONE_ROW + grid.x - 1] = true
	tool.cells[4 * StaffStore.ZONE_ROW] = true
	assert_eq(tool.edge_tiles().size(), 24, "two lone cells have 12 edge tiles each")


func test_a_touch_off_the_map_paints_nothing() -> void:
	var tool: ZoneTool = host.zoner
	assert_eq(tool.cell_at(Vector2(-50.0, -50.0)), Vector2i(-1, -1))
	assert_eq(tool.cell_at(rig.at(Vector2i(9000, 9000))), Vector2i(-1, -1))


func test_two_fingers_move_the_camera_and_paint_nothing() -> void:
	rig.drag([_tile(Vector2i(1, 1)), _tile(Vector2i(2, 1))], false)
	var painted: int = host.zoner.cells.size()
	host.handle_input(Ev.touch(1, Vector2(900, 900), true))
	host.handle_input(Ev.drag(1, Vector2(940, 900)))
	host.handle_input(Ev.drag(0, rig.at(_tile(Vector2i(2, 1))) + Vector2(40, 0)))
	host.handle_input(Ev.touch(1, Vector2(940, 900), false))
	host.handle_input(Ev.touch(0, rig.at(_tile(Vector2i(2, 1))), false))
	assert_true(rig.cam.pan_calls > 0, "two fingers pan")
	assert_eq(park.staff.zone_cells(staff_id).size(), 0, "nothing was sent")
	assert_true(host.zoner == null or host.zoner.cells.size() <= painted + 1)


func test_a_refused_zone_keeps_the_tool_open() -> void:
	park.execute(StaffArea.staff_fire(staff_id))
	host.zoner.cells[1] = true
	host.confirm()
	assert_eq(saved.size(), 0, "a refused zone is not reported as saved")
	assert_eq(host.tool_name(), "zone")
