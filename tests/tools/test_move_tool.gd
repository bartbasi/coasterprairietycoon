# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Moving a whole ride with the move tool (UX 5.11): its own ghost starts where
## it stands, moves like a ready made coaster's, says what the move costs or
## what is in the way, and Move is one command and one undo. Cancel changes
## nothing. A ride that is not empty yet is waited for.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const RideFakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"
const Z: int = 12
const AT: Vector2i = Vector2i(40, 40)


## [park, ride, rig, tool]: a flat owned park with a ready made coaster at AT,
## the move tool open on it.
func _setup(design_id: String = HOPPER, rot: int = 1) -> Array:
	var p: Park = Fx.park(96, Z)
	var d: TrackDesign = p.defs.designs[design_id]
	var res: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, rot))
	if not res.ok:
		fail("setup: %s %s" % [res.error, res.data])
		return []
	var r: Ride = p.rides.ride(int(res.data["id"]))
	var rig: Variant = Rig.new(p)
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	return [p, r, rig, tool]


## The state of the park as a hash, the track's version count left out.
func _hash(p: Park) -> String:
	var d: Dictionary = SaveStore.park_to_dict(p)
	for item: Variant in (d["rides"] as Dictionary)["rides"]:
		var rd: Dictionary = item
		rd.erase("track_version")
		if rd.get("track") is Dictionary:
			(rd["track"] as Dictionary).erase("version")
	return JSON.stringify(d, "", true, true).sha256_text()


func test_the_ghost_starts_where_the_ride_stands() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var r: Ride = made[1]
	var rig: Variant = made[2]
	var tool: MoveTool = made[3]
	assert_not_null(tool, "the move tool is open")
	assert_eq(rig.host.tool_name(), "move_ride")
	assert_false(tool.waiting, "a closed empty ride moves at once")
	assert_eq(tool.station_tile(), r.track.station_tile)
	assert_eq(tool.rot, r.track.station_dir)
	assert_eq(tool.platform_z(), r.track.station_z)
	var info: Dictionary = tool.info()
	assert_false(bool(info.get("ok", false)), "nothing to move to yet")
	assert_eq(str(info["label"]), "Move")
	assert_eq(str(info["text"]), MoveTool.START_WORDS)
	assert_eq(rig.view.faint, r.id, "the ride itself is drawn faint where it stands")
	assert_eq(int(rig.view.ghost_track_count), r.track.segments.size(), "the ghost has every piece")
	assert_eq((rig.view.ghost_gates as Array).size(), 2, "and both gates")
	rig.free_all()


func test_move_is_one_command_and_one_undo() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var rig: Variant = made[2]
	var tool: MoveTool = made[3]
	var start: String = _hash(p)
	var cash: int = p.finance.cash
	var old_track: TrackRide = r.track
	var steps: int = rig.host.undo_count()
	tool.tap(rig.at(tool._tile + Vector2i(-18, 4)))
	var info: Dictionary = tool.info()
	assert_true(bool(info.get("ok", false)), "fits: %s" % info["text"])
	assert_true(str(info["text"]).begins_with("Free to move."), "never opened: free. %s" % info["text"])
	var to: Vector2i = tool.station_tile()
	var gates: Array = rig.view.ghost_gates.duplicate()
	tool.confirm()
	assert_eq(r.track.station_tile, to, "it stands where the ghost was")
	assert_ne(r.track, old_track, "a move gives the ride a new track object")
	assert_eq(rig.view.faint, 0, "drawn as usual again after Move")
	assert_eq(rig.host.undo_count(), steps + 1, "one undo step")
	assert_eq(p.finance.cash, cash)
	var shown: Array[Vector2i] = []
	for g: Array in gates:
		shown.append(Vector2i(floori((g[0] as Vector3).x / World.TILE), floori((g[0] as Vector3).z / World.TILE)))
	assert_true(shown.has(r.entrance) and shown.has(r.exit), "the gates stand where their ghosts were: %s %s %s" % [shown, r.entrance, r.exit])
	assert_true(rig.notices.size() > 0 and str(rig.notices[rig.notices.size() - 1]).begins_with("Moved"), "it says so")
	rig.host.undo()
	assert_eq(_hash(p), start, "one undo: the park as it was")
	rig.free_all()


func test_turn_and_higher_move_with_it() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var r: Ride = made[1]
	var rig: Variant = made[2]
	var tool: MoveTool = made[3]
	tool.tap(rig.at(tool._tile + Vector2i(-16, 6)))
	tool.rotate()
	tool.move_height(1)
	var info: Dictionary = tool.info()
	if not bool(info.get("ok", false)):
		fail("the turned ghost does not fit: %s" % info["text"])
		rig.free_all()
		return
	assert_true(str(info["text"]).find("Station at %d m." % (Z + 1)) >= 0, str(info["text"]))
	var rot_now: int = tool.rot
	tool.confirm()
	assert_eq(r.track.station_dir, rot_now, "turned")
	assert_eq(r.track.station_z, Z + 1, "a meter higher")
	rig.free_all()


func test_cancel_changes_nothing() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var rig: Variant = made[2]
	var tool: MoveTool = made[3]
	var start: String = _hash(p)
	var steps: int = rig.host.undo_count()
	var place: Array[int] = RideMove.place_of(r)
	tool.tap(rig.at(tool._tile + Vector2i(-18, 4)))
	tool.rotate()
	rig.host.cancel()
	assert_eq(rig.host.tool_name(), "", "the tool closed")
	assert_eq(RideMove.place_of(r), place)
	assert_eq(_hash(p), start)
	assert_eq(rig.host.undo_count(), steps)
	assert_eq(rig.view.faint, 0, "drawn as usual again after Cancel")
	rig.free_all()


func test_something_in_the_way_is_named() -> void:
	var p: Park = Fx.park(96, Z)
	var d: TrackDesign = p.defs.designs[HOPPER]
	var first: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 1))
	var other: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x - 20, AT.y, Z, 1))
	if not first.ok or not other.ok:
		fail("setup")
		return
	var r: Ride = p.rides.ride(int(first.data["id"]))
	var blocker: Ride = p.rides.ride(int(other.data["id"]))
	var rig: Variant = Rig.new(p)
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	var aim: Vector2i = tool._tile + Vector2i(-20, 0)
	tool.tap(rig.at(aim))
	var info: Dictionary = tool.info()
	assert_false(bool(info.get("ok", false)), "the other coaster is in the way")
	assert_false(tool.searching, "a tap looks for nothing by itself")
	assert_eq(tool._tile, aim, "the ghost is where the finger tapped")
	assert_eq(str(info["label"]), MoveTool.NEAREST, "the button offers the nearest place")
	assert_true(bool(info["can_confirm"]), "and can be tapped")
	var text: String = str(info["text"])
	assert_true(text.find(blocker.name) >= 0, "the strip names it: %s" % text)
	assert_true(text.begins_with("Station:") or text.begins_with("Piece "), "led by where: %s" % text)
	rig.free_all()


func test_a_drag_checks_once_a_frame() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var rig: Variant = made[2]
	var tool: MoveTool = made[3]
	var here: Vector2i = tool._tile
	tool.drag_start(rig.at(here))
	var before: int = tool.checks_run
	for k: int in range(1, 6):
		tool.drag_move(rig.at(here + Vector2i(-k, 0)))
	assert_eq(tool.checks_run, before, "no check while the events come in")
	var ghosts: int = tool.ghosts_made
	var shown: int = rig.view.clears
	rig.advance(16)
	assert_eq(tool.checks_run, before + 1, "one check in the frame, for the tile the finger is on")
	assert_eq(rig.view.clears, shown, "its ghost waits for the next frame")
	rig.advance(16)
	assert_eq(tool.checks_run, before + 1, "nothing changed: no check")
	assert_true(rig.view.clears > shown, "the ghost of that place in the next frame")
	assert_true((rig.view.ghost_gates as Array).is_empty(), "the gates wait while the finger is down")
	assert_true(tool.ghosts_made >= ghosts)
	tool.drag_end(rig.at(here + Vector2i(-5, 0)))
	assert_eq((rig.view.ghost_gates as Array).size(), 2, "and come when it lifts")
	rig.free_all()


func test_an_opened_ride_costs_a_tenth_and_the_undo_pays_it_back() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var rig: Variant = made[2]
	var tool: MoveTool = made[3]
	r.opened_tick = 1
	tool.tap(rig.at(tool._tile + Vector2i(-18, 4)))
	var info: Dictionary = tool.info()
	var fee: int = RideMove.fee_of(r)
	assert_true(fee > 0)
	assert_true(str(info["text"]).begins_with("Moving it costs"), str(info["text"]))
	var cash: int = p.finance.cash
	var expect: int = tool.result().cost - tool.result().refund
	tool.confirm()
	assert_eq(cash - p.finance.cash, expect, "paid what the strip said")
	rig.host.undo()
	assert_eq(p.finance.cash, cash, "undo pays it back")
	rig.free_all()


func test_after_guests_ride_the_undo_says_why_it_stays() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var r: Ride = made[1]
	var rig: Variant = made[2]
	var tool: MoveTool = made[3]
	tool.tap(rig.at(tool._tile + Vector2i(-18, 4)))
	var to: Vector2i = tool.station_tile()
	tool.confirm()
	r.riders_total += 3
	rig.host.undo()
	assert_eq(r.track.station_tile, to, "it stays")
	var said: String = str(rig.notices[rig.notices.size() - 1])
	assert_true(said.begins_with("Can't undo Move"), said)
	assert_true(said.contains("Guests have ridden it since it moved, so it stays."), said)
	rig.free_all()


func test_a_ride_with_riders_is_waited_for() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var rig: Variant = made[2]
	rig.host.close_tool()
	r.queue.append(12345)
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	assert_true(tool.waiting, "not empty: it waits")
	assert_eq(str(tool.info()["text"]), MoveTool.WAIT_RIDERS)
	assert_false(bool(tool.info().get("ok", false)))
	tool.tap(rig.at(tool._tile + Vector2i(-18, 4)))
	assert_true(tool.design == null, "no ghost while it waits")
	r.queue.clear()
	rig.advance(16)
	assert_false(tool.waiting, "the ghost comes by itself")
	assert_eq(str(tool.info()["text"]), MoveTool.START_WORDS)
	assert_true(p.rides.is_empty(r))
	rig.free_all()


func test_an_open_ride_says_close_it_first() -> void:
	var made: Array = _setup()
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var rig: Variant = made[2]
	rig.host.close_tool()
	r.state = Ride.State.OPEN
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	assert_true(tool.waiting)
	assert_true(str(tool.info()["text"]).begins_with("Close %s first." % r.name), str(tool.info()["text"]))
	r.state = Ride.State.CLOSED
	rig.advance(16)
	assert_false(tool.waiting, "closed and empty: the ghost comes")
	assert_not_null(p)
	rig.free_all()


func test_a_flat_ride_turns_with_its_gates() -> void:
	var p: Park = RideFakes.park()
	var r: Ride = RideFakes.connected_carousel(p)
	var rig: Variant = Rig.new(p)
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	assert_false(tool.can_lift(), "a flat ride has no Higher or Lower")
	assert_eq(tool.footprint_rect().position, r.tile, "the ghost covers the ride")
	tool.tap(rig.at(Vector2i(21, 21)))
	tool.rotate()
	var info: Dictionary = tool.info()
	if not bool(info.get("ok", false)):
		fail("the turned carousel does not fit: %s" % info["text"])
		rig.free_all()
		return
	assert_eq(rig.view.ghost_model, r.def.model, "its own model")
	var gates: Array = rig.view.ghost_gates.duplicate()
	var corner: Vector2i = tool.footprint_rect().position
	var rot_now: int = tool.rot
	tool.confirm()
	assert_eq(r.tile, corner)
	assert_eq(r.rot, rot_now)
	var shown: Array[Vector2i] = []
	for g: Array in gates:
		shown.append(Vector2i(floori((g[0] as Vector3).x / World.TILE), floori((g[0] as Vector3).z / World.TILE)))
	assert_true(shown.has(r.entrance) and shown.has(r.exit), "the gates stand where their ghosts were: %s %s %s" % [shown, r.entrance, r.exit])
	rig.free_all()


func test_every_refusal_code_has_its_own_words() -> void:
	var p: Park = Fx.park(32, 0)
	var codes: PackedStringArray = ["no_change", "not_for_type", "not_closed", "not_empty", "testing", "demolishing",
		"broken", "crashed", "overhaul", "fx_underground", "too_low", "too_high", "not_level", "wall", "no_cash",
		"changed", "undo_blocked", "unknown_id", "blocked", "not_owned", "off_map", "water", "terrain", "own_track"]
	var fallback: String = ToolText.reason(p, CommandResult.failure("no_such_code_at_all"))
	for code: String in codes:
		var words: String = ToolText.move_reason(p, CommandResult.failure(code, {"index": -1}))
		assert_ne(words, fallback, "%s has words" % code)
		assert_false(words.is_empty(), code)
