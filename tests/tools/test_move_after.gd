# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What comes after Move (UX 5.11): a ride left with its queue not joined
## hears what Connect for me does and its price, and gets the Connect card. A
## ride the player closed for the move (Close and move) opens again by itself
## once it is joined, or the line says it stays closed and what opens it.
## Leaving the tool without a move opens it again too. Through the real tool
## in the sandbox park.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Setup: GDScript = preload("res://tools/bot/park_setup.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"

var rig: Variant


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _last() -> String:
	return str(rig.notices[rig.notices.size() - 1]) if not rig.notices.is_empty() else ""


## A carousel near the park gate, joined to the paths by Connect for me.
func _joined_flat(p: Park) -> Ride:
	var host: ToolHost = rig.host
	var g: Vector2i = p.world.gate_tile
	for reach: int in range(3, 16):
		for dy: int in range(-reach, reach + 1):
			for dx: int in [-reach, reach]:
				var cmd: Dictionary = RideArea.ride_place("carousel", g.x + dx, g.y + dy, 0)
				if not p.check(cmd).ok:
					continue
				var r: Ride = p.rides.ride(int(p.execute(cmd).data["id"]))
				var why: String = host.connect_ride(r.id)
				if why.is_empty() and RideLink.problem(p, r).is_empty():
					return r
				fail("joined: %s %s" % [why, RideLink.problem(p, r)])
				return null
	fail("no place for the carousel")
	return null


## A ready made coaster placed and joined, as if its test had passed.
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
	# What a passed test leaves (the test itself takes minutes of game time).
	r.needs_test = false
	r.excitement = 40
	r.intensity = 30
	r.nausea = 20
	return r


## Opens the ride, then does what the ride page's Close and move does.
func _close_and_move(p: Park, r: Ride) -> MoveTool:
	var opened: CommandResult = p.execute(RideArea.ride_open(r.id))
	if not opened.ok:
		fail("opened: %s %s" % [opened.error, opened.data])
		return null
	var closed: CommandResult = p.execute(RideArea.ride_close(r.id))
	assert_true(closed.ok, "closed")
	rig.host.move_reopen = r.id
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	assert_true(tool != null and tool.reopen, "the tool knows it was open")
	return tool


## Taps near the ride until the ghost fits; with joined, until the button
## includes joining the queue again.
func _land(tool: MoveTool, joined: bool) -> bool:
	for d: Vector2i in [Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, -4), Vector2i(0, 4), Vector2i(-6, -3), Vector2i(6, -3),
			Vector2i(-8, 0), Vector2i(8, 0), Vector2i(0, 8), Vector2i(0, -8)]:
		tool.tap(rig.at(tool._start + d))
		tool.finish_look()
		if bool(tool.info().get("ok", false)) and (not joined or tool.join_shown() >= 0):
			return true
	return false


func test_an_unjoined_flat_ride_hears_connect_for_me_and_its_price() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _joined_flat(p)
	if r == null:
		return
	var tool: MoveTool = _close_and_move(p, r)
	if tool == null:
		return
	var landed: bool = false
	for d: Vector2i in [Vector2i(-8, 0), Vector2i(8, 0), Vector2i(0, -8), Vector2i(0, 8), Vector2i(-10, -6), Vector2i(10, -6)]:
		tool.tap(rig.at(tool._start + d))
		if bool(tool.info().get("ok", false)):
			landed = true
			break
	if not landed:
		fail("no place: %s" % tool.info()["text"])
		return
	var place: Vector2i = r.tile
	rig.host.confirm()
	assert_ne(r.tile, place, "moved")
	if RideLink.problem(p, r).is_empty():
		fail("still joined where it landed, nothing to offer")
		return
	var plan: Dictionary = rig.host.plan_connect(r.id)
	assert_true(bool(plan["ok"]), "the game can join it from here")
	var said: String = _last()
	assert_true(said.begins_with("Moved %s." % r.name), said)
	assert_true(said.contains("Connect for me") and said.contains(ToolText.money(int(plan["cost"]))), "the offer and its price in the line: %s" % said)
	assert_eq(r.state, Ride.State.CLOSED, "closed until the card joins it")


func test_a_ride_closed_for_the_move_opens_again_once_joined() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _joined_coaster(p)
	if r == null:
		return
	var tool: MoveTool = _close_and_move(p, r)
	if tool == null:
		return
	if not _land(tool, true):
		fail("no place near joins: %s" % tool.info()["text"])
		return
	var steps: int = rig.host.undo_count()
	var place: Array[int] = RideMove.place_of(r)
	var cash: int = p.finance.cash
	rig.host.confirm()
	assert_eq(RideLink.problem(p, r), "", "joined again")
	assert_eq(r.state, Ride.State.OPEN, "open again")
	var said: String = _last()
	assert_true(said.contains("Its queue is joined again.") and said.ends_with("It is open again."), said)
	assert_eq(rig.host.undo_count(), steps + 1, "one undo step, the move")
	assert_true(rig.host.undo_text().begins_with("Undo: "), "Undo is on: %s" % rig.host.undo_text())
	rig.host.undo()
	assert_eq(RideMove.place_of(r), place, "one Undo puts it back: %s" % _last())
	assert_eq(p.finance.cash, cash, "money too")
	assert_eq(r.state, Ride.State.OPEN, "open, as before the move began")
	assert_eq(rig.host.undo_count(), steps)


func test_a_ride_that_cannot_open_says_it_stays_closed_and_how() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _joined_coaster(p)
	if r == null:
		return
	var tool: MoveTool = _close_and_move(p, r)
	if tool == null:
		return
	if not _land(tool, true):
		fail("no place near joins: %s" % tool.info()["text"])
		return
	r.needs_test = true
	rig.host.confirm()
	assert_eq(RideLink.problem(p, r), "", "joined again")
	assert_eq(r.state, Ride.State.CLOSED, "closed")
	assert_true(_last().ends_with("It stays closed until it passes a test. Tap Test on its page."), _last())


func test_a_ride_closed_before_stays_closed() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _joined_coaster(p)
	if r == null:
		return
	rig.host.start_move(r.id)
	var tool: MoveTool = rig.host.designing as MoveTool
	assert_false(tool.reopen)
	if not _land(tool, true):
		fail("no place near joins: %s" % tool.info()["text"])
		return
	rig.host.confirm()
	assert_eq(r.state, Ride.State.CLOSED, "the player had closed it")
	assert_false(_last().contains("open"), _last())


func test_leaving_without_a_move_opens_it_again() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _joined_flat(p)
	if r == null:
		return
	var tool: MoveTool = _close_and_move(p, r)
	if tool == null:
		return
	rig.host.cancel()
	assert_null(rig.host.designing, "the tool is left")
	assert_eq(r.state, Ride.State.OPEN, "open as before")


func test_the_words() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	var plan: Dictionary = {"ok": true, "commands": [{"type": "path_place"}], "cost": 4000}
	assert_eq(MoveTool.connect_words(p, plan, []), "Connect for me joins its queue for $40.")
	assert_eq(MoveTool.connect_words(p, plan, [{"which": "exit"}]), "Connect for me puts back its entrance and exit and joins them for $40.")
	assert_eq(MoveTool.connect_words(p, {"ok": false, "commands": []}, []), "Its queue isn't joined to a path.")
	assert_eq(MoveTool.connect_words(p, {"ok": false, "commands": []}, [{"which": "exit"}]), MoveTool.gates_off_words([{"which": "exit"}]))
	assert_eq(MoveTool.closed_words(p, CommandResult.failure("needs_test")), "It stays closed until it passes a test. Tap Test on its page.")
	assert_true(MoveTool.closed_words(p, CommandResult.failure("broken")).ends_with("Then tap Open on its page."))


## A coaster moved after Close and move, open again where it stands now.
func _reopened(p: Park) -> Ride:
	var r: Ride = _joined_coaster(p)
	if r == null:
		return null
	var tool: MoveTool = _close_and_move(p, r)
	if tool == null:
		return null
	if not _land(tool, true):
		fail("no place near joins: %s" % tool.info()["text"])
		return null
	rig.host.confirm()
	if r.state != Ride.State.OPEN:
		fail("not open again: %s" % _last())
		return null
	return r


func test_undo_with_a_guest_who_boarded_since_says_it_was_ridden() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _reopened(p)
	if r == null:
		return
	var place: Array[int] = RideMove.place_of(r)
	var steps: int = rig.host.undo_count()
	# A guest sits down, as boarding does.
	if r.riders.is_empty():
		r.riders.resize(1)
	r.riders[0] = 9001
	r.riders_total += 1
	rig.host.undo()
	assert_eq(RideMove.place_of(r), place, "it stays")
	assert_eq(r.state, Ride.State.OPEN, "and open")
	assert_true(_last().contains(ToolHost.RIDDEN_SINCE), _last())
	assert_eq(rig.host.undo_count(), steps - 1, "that undo can never pass (DESIGN 21.2)")


func test_undo_with_guests_aboard_keeps_the_step_and_says_what_to_do() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _reopened(p)
	if r == null:
		return
	var place: Array[int] = RideMove.place_of(r)
	var steps: int = rig.host.undo_count()
	# Someone aboard who is not counted as a new rider (no boarding since).
	if r.riders.is_empty():
		r.riders.resize(1)
	r.riders[0] = 9001
	rig.host.undo()
	assert_eq(RideMove.place_of(r), place, "it stays for now")
	assert_eq(r.state, Ride.State.OPEN, "open, as it was")
	assert_eq(_last(), "Can't undo: %s" % ToolHost.guests_on_words(r))
	assert_eq(rig.host.undo_count(), steps, "the step is kept")
	r.riders[0] = 0
	rig.host.undo()
	assert_ne(RideMove.place_of(r), place, "then Undo moves it back")
	assert_eq(r.state, Ride.State.OPEN, "and opens it again")


func test_a_plan_still_looking_says_so() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	assert_eq(MoveTool.connect_words(p, {"looking": true, "ok": false}, []), MoveTool.LOOKING_PATH)
	assert_eq(MoveTool.connect_words(p, {"looking": true, "ok": false}, [], false), MoveTool.LOOKING_PAGE)


func _park_hash(p: Park) -> String:
	return JSON.stringify(SaveStore.park_to_dict(p), "", true, true).sha256_text()


func test_a_busy_ride_refuses_undo_and_keeps_its_line() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _reopened(p)
	if r == null:
		return
	# The park runs until guests stand in its line and ride it.
	var n: int = 0
	while n < 60000 and not (r.queue.size() > 0 and r.rider_count() > 0):
		p.tick()
		n += 1
	if r.queue.size() == 0 or r.rider_count() == 0:
		fail("no line after %d ticks: queue %d, aboard %d" % [n, r.queue.size(), r.rider_count()])
		return
	var line: PackedInt32Array = r.queue.duplicate()
	var before: String = _park_hash(p)
	rig.host.undo()
	assert_eq(r.queue, line, "the same guests in the same line")
	assert_eq(_park_hash(p), before, "nothing in the park changed")
	assert_eq(r.state, Ride.State.OPEN)
	assert_true(_last().contains(ToolHost.RIDDEN_SINCE), _last())


func test_undo_says_when_it_cannot_open_again() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _reopened(p)
	if r == null:
		return
	r.needs_test = true
	rig.host.undo()
	assert_eq(r.state, Ride.State.CLOSED, "back, and closed")
	assert_true(_last().begins_with("Undone:"), _last())
	assert_true(_last().ends_with("It stays closed until it passes a test. Tap Test on its page."), _last())


func test_something_built_on_the_old_place_refuses_undo_before_closing() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _joined_coaster(p)
	if r == null:
		return
	var old: Array[int] = RideMove.place_of(r)
	var tool: MoveTool = _close_and_move(p, r)
	if tool == null or not _land(tool, true):
		fail("no place near joins")
		return
	rig.host.confirm()
	if r.state != Ride.State.OPEN:
		fail("not open again: %s" % _last())
		return
	# A path on the old station tile, then guests in the line before anyone boards.
	var tile: Vector2i = Vector2i(old[0], old[1])
	var built: CommandResult = p.execute(WorldArea.path_place([[tile.x, tile.y, p.world.tile_low(tile), -1]], PathNode.KIND_PATH, "paved"))
	if not built.ok:
		fail("path on the old place: %s %s" % [built.error, built.data])
		return
	var at_move: int = r.riders_total
	var n: int = 0
	while n < 60000 and r.queue.size() == 0 and r.riders_total == at_move:
		p.tick()
		n += 1
	if r.queue.size() == 0 or r.riders_total != at_move:
		fail("no line before boarding after %d ticks" % n)
		return
	var line: PackedInt32Array = r.queue.duplicate()
	var before: String = _park_hash(p)
	var steps: int = rig.host.undo_count()
	rig.host.undo()
	assert_eq(r.queue, line, "the same guests in the same line")
	assert_eq(_park_hash(p), before, "nothing in the park changed")
	assert_eq(r.state, Ride.State.OPEN)
	assert_true(_last().begins_with("Can't undo"), _last())
	assert_eq(rig.host.undo_count(), steps, "kept: take the path away and Undo works")
