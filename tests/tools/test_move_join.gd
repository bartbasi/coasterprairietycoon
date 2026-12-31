# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## After a move the queue is joined again in the same undo step when a path
## is near (UX 5.11), and a half built coaster moves from the builder and is
## built on where it stands now.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Setup: GDScript = preload("res://tools/bot/park_setup.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"

var rig: Variant


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


## A ready made coaster placed by the design tool in the sandbox and joined.
func _joined_coaster(p: Park) -> Ride:
	var host: ToolHost = rig.host
	var gate: Vector2 = (Vector2(p.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
	host.set_free_view(Rect2(gate - Vector2(320.0, 600.0), Vector2(640.0, 640.0)))
	host.start_design(p.defs.designs[HOPPER])
	var design: DesignTool = host.designing
	design.finish_search()
	design.finish_look()
	design.confirm()
	if design.placed_id == 0:
		fail("placed: %s" % design.info()["text"])
		return null
	var r: Ride = p.rides.ride(design.placed_id)
	host.close_tool()
	var why: String = host.connect_ride(r.id)
	if not why.is_empty() or not RideLink.problem(p, r).is_empty():
		fail("joined: %s %s" % [why, RideLink.problem(p, r)])
		return null
	return r


func test_the_queue_is_joined_again_in_the_same_undo_step() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var r: Ride = _joined_coaster(p)
	if r == null:
		return
	var place: Array[int] = RideMove.place_of(r)
	var steps: int = host.undo_count()
	host.start_move(r.id)
	var tool: MoveTool = host.designing as MoveTool
	var landed: bool = false
	for d: Vector2i in [Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, -4), Vector2i(-6, -3), Vector2i(6, -3)]:
		tool.tap(rig.at(tool._tile + d))
		tool.finish_search()
		tool.finish_look()
		if bool(tool.info().get("ok", false)) and not tool.join_unsure:
			landed = true
			break
	if not landed:
		fail("no place near joins: %s" % tool.info()["text"])
		return
	tool.confirm()
	assert_ne(RideMove.place_of(r), place, "moved")
	assert_eq(RideLink.problem(p, r), "", "joined again")
	assert_eq(host.undo_count(), steps + 1, "the move and its queue are one step")
	var said: String = str(rig.notices[rig.notices.size() - 1])
	assert_true(said.contains("Its queue is joined again."), said)
	host.undo()
	assert_eq(RideMove.place_of(r), place, "one undo puts it back")
	assert_eq(RideLink.problem(p, r), "", "and joined as before")


func test_a_half_built_coaster_moves_from_the_builder() -> void:
	var p: Park = Fx.park(96, 12)
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var id: int = Fx.start(p, 40, 40, 12, 0)
	for i: int in 5:
		Fx.build(p, id, 0, 0, 0)
	Fx.build(p, id, 1, 0, 0)
	Fx.build(p, id, 1, 0, 0)
	host.edit_track(id)
	assert_not_null(host.track)
	host.start_move(id, true)
	var tool: MoveTool = host.designing as MoveTool
	assert_not_null(tool)
	assert_true(rig.notices.is_empty() or not str(rig.notices[rig.notices.size() - 1]).contains("isn't finished"), "no line about the builder closing")
	tool.tap(rig.at(tool._tile + Vector2i(-12, 8)))
	assert_true(bool(tool.info().get("ok", false)), str(tool.info()["text"]))
	var to: Vector2i = tool.station_tile()
	tool.confirm()
	var r: Ride = p.rides.ride(id)
	assert_eq(r.track.station_tile, to)
	assert_eq(r.state, Ride.State.BUILDING, "still in the making")
	# Back in the builder (the tool does it next frame), it builds on where it stands.
	host.edit_track(id)
	assert_eq(Fx.build(p, id, 0, 0, 0), "straight", "a piece on the moved track")
	var end_tile: Vector2i = Vector2i(int(r.track.segments[r.track.front_count].boxes[0][0]), int(r.track.segments[r.track.front_count].boxes[0][1]))
	assert_true(maxi(absi(end_tile.x - to.x), absi(end_tile.y - to.y)) < 20, "built at the new place")


func test_cancel_from_the_builder_goes_back_to_it() -> void:
	var p: Park = Fx.park(96, 12)
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var id: int = Fx.start(p, 40, 40, 12, 0)
	Fx.build(p, id, 0, 0, 0)
	host.start_move(id, true)
	var tool: MoveTool = host.designing as MoveTool
	assert_true(tool.cancel(), "Cancel is the tool's own: back to the builder")
	assert_eq(host.tool_name(), "move_ride", "the builder opens next frame, not now")
