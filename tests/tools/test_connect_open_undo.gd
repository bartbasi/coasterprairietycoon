# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## "Connect and open" on the Connect card (ToolHost.connect_and_open) is one
## undo step: its Undo closes the ride and takes the queue and exit path back
## with the money, while nobody is aboard or in the line; with guests there
## it is refused and nothing changes. No undo leaves an open ride with no way
## in. A gate tool open while the card places the gates ends its step. Each
## on a flat ride and on a coaster.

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


func _park_hash(p: Park) -> String:
	return JSON.stringify(SaveStore.park_to_dict(p), "", true, true).sha256_text()


## The park as saved, less what a roll back moves on by design: the ledger
## (its entries keep the change and its return), the path counters and the
## ride links cache. Cash is compared apart.
func _same(p: Park) -> String:
	var d: Dictionary = SaveStore.park_to_dict(p)
	d.erase("finance")
	var paths: Dictionary = (d["world"] as Dictionary)["paths"]
	paths.erase("next_id")
	paths.erase("version")
	for item: Variant in (d["rides"] as Dictionary)["rides"]:
		(item as Dictionary).erase("links")
	return JSON.stringify(d, "", true, true).sha256_text()


## A carousel near the park gate, closed, with no gates, that one tap joins.
func _flat(p: Park) -> Ride:
	var g: Vector2i = p.world.gate_tile
	for reach: int in range(3, 16):
		for dy: int in range(-reach, reach + 1):
			for dx: int in [-reach, reach]:
				var cmd: Dictionary = RideArea.ride_place("carousel", g.x + dx, g.y + dy, 0)
				if not p.check(cmd).ok:
					continue
				var r: Ride = p.rides.ride(int(p.execute(cmd).data["id"]))
				if bool(rig.host.plan_connect(r.id, true)["ok"]):
					return r
				p.execute(RideArea.ride_demolish(r.id))
	fail("no place for the carousel")
	return null


## A ready made coaster placed with nothing joined, as if its test had passed.
func _coaster(p: Park) -> Ride:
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
	r.needs_test = false
	r.excitement = 40
	r.intensity = 30
	r.nausea = 20
	if RideLink.problem(p, r).is_empty() or not bool(host.plan_connect(r.id, true)["ok"]):
		fail("not a ride one tap joins: %s" % RideLink.problem(p, r))
		return null
	return r


func _ride(p: Park, coaster: bool) -> Ride:
	return _coaster(p) if coaster else _flat(p)


## Connect and open with the plan the card shows.
func _connect_and_open(p: Park, r: Ride) -> bool:
	var why: String = rig.host.connect_and_open(r.id, rig.host.plan_connect(r.id, true))
	if not why.is_empty() or r.state != Ride.State.OPEN:
		fail("connect and open: %s, state %d" % [why, r.state])
		return false
	return true


func _undo_closes_and_pays_back(coaster: bool) -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _ride(p, coaster)
	if r == null:
		return
	var cash: int = p.finance.cash
	var steps: int = rig.host.undo_count()
	if not _connect_and_open(p, r):
		return
	assert_eq(rig.host.undo_count(), steps + 1, "one step for both")
	assert_true(cash > p.finance.cash, "it cost something")
	rig.host.undo()
	assert_eq(r.state, Ride.State.CLOSED, "closed again: %s" % _last())
	assert_ne(RideLink.problem(p, r), "", "the queue and exit path are gone")
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(rig.host.undo_count(), steps)
	assert_true(_last().contains("closed again"), _last())


func test_undo_of_connect_and_open_closes_a_flat_ride_and_pays_back() -> void:
	_undo_closes_and_pays_back(false)


func test_undo_of_connect_and_open_closes_a_coaster_and_pays_back() -> void:
	_undo_closes_and_pays_back(true)


func _guests_refuse(coaster: bool) -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _ride(p, coaster)
	if r == null or not _connect_and_open(p, r):
		return
	var n: int = 0
	while n < 60000 and not ToolHost.guests_at(r):
		p.tick()
		n += 1
	if not ToolHost.guests_at(r):
		fail("no guests after %d ticks" % n)
		return
	var before: String = _park_hash(p)
	var steps: int = rig.host.undo_count()
	var said: String = rig.host.undo_text()
	rig.host.undo()
	var words: String = "Can't undo: Guests are on %s. Close it first, then Undo." % r.name
	assert_eq(_last(), words)
	assert_eq(said, words, "the Undo button says the same before the tap")
	assert_eq(_park_hash(p), before, "nothing changed")
	assert_eq(r.state, Ride.State.OPEN)
	assert_eq(RideLink.problem(p, r), "")
	assert_eq(rig.host.undo_count(), steps, "Undo stays on the stack")


func test_guests_on_a_flat_ride_refuse_the_undo_of_connect_and_open() -> void:
	_guests_refuse(false)


func test_guests_on_a_coaster_refuse_the_undo_of_connect_and_open() -> void:
	_guests_refuse(true)


## Joined by an undo step of its own and opened apart (the Open card): its
## undo would leave it open with no way in, so it is refused whole.
func _never_cut_open(coaster: bool) -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _ride(p, coaster)
	if r == null:
		return
	assert_eq(rig.host.connect_ride(r.id, rig.host.plan_connect(r.id, true)), "")
	assert_true(p.execute(RideArea.ride_open(r.id)).ok)
	var before: String = _same(p)
	var cash: int = p.finance.cash
	var steps: int = rig.host.undo_count()
	rig.host.undo()
	assert_eq(r.state, Ride.State.OPEN)
	assert_eq(RideLink.problem(p, r), "", "its way in stays: %s" % _last())
	assert_eq(_same(p), before, "nothing changed")
	assert_eq(p.finance.cash, cash, "no money moved")
	assert_true(_last().begins_with("Can't undo"), _last())
	assert_eq(rig.host.undo_count(), steps, "kept: close it, then Undo")
	assert_true(p.execute(RideArea.ride_close(r.id)).ok)
	rig.host.undo()
	assert_ne(RideLink.problem(p, r), "", "closed, the undo goes through")


func test_no_undo_leaves_an_open_flat_ride_without_a_way_in() -> void:
	_never_cut_open(false)


func test_no_undo_leaves_an_open_coaster_without_a_way_in() -> void:
	_never_cut_open(true)


func _gate_step_ends(coaster: bool) -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _ride(p, coaster)
	if r == null:
		return
	if coaster:
		# A ready made coaster comes with its gates: these are taken off, as on
		# a coaster built by hand, so the step asks for them.
		for which: String in ["entrance", "exit"]:
			assert_true(p.execute(RideArea.ride_gate_remove(r.id, which)).ok, which)
		assert_true(bool(rig.host.plan_connect(r.id, true)["ok"]), "the card places them")
	rig.host.start_gates(r.id)
	assert_eq(rig.host.tool_name(), "gates")
	var plan: Dictionary = rig.host.plan_connect(r.id, true)
	if not _connect_and_open(p, r):
		return
	assert_eq(rig.host.tool_name(), "", "the gate step is over")
	assert_false(str(rig.host.info().get("text", "")).contains("marked tile"), str(rig.host.info()))
	rig.host.undo()
	assert_eq(rig.host.tool_name(), "")
	assert_false(_last().contains("No room"), _last())
	assert_true(plan.size() > 0)


func test_the_gate_step_ends_when_the_card_joins_a_flat_ride() -> void:
	_gate_step_ends(false)


func test_the_gate_step_ends_when_the_card_joins_a_coaster() -> void:
	_gate_step_ends(true)


func test_the_gate_tool_goes_on_to_the_gate_still_missing() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _flat(p)
	if r == null:
		return
	rig.host.start_gates(r.id)
	var gates: GateTool = rig.host.gates
	assert_eq(gates.which, "entrance")
	var spot: Array = gates.spots[0]
	assert_true(p.execute(RideArea.ride_gate(r.id, "entrance", spot[0].x, spot[0].y, int(spot[1]), 0)).ok)
	gates.refresh()
	assert_eq(rig.host.tool_name(), "gates")
	assert_eq(gates.which, "exit", "the entrance stands: on to the exit")


func test_connect_and_open_on_a_ride_open_already_is_not_marked_to_close() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _flat(p)
	if r == null:
		return
	assert_eq(rig.host.connect_ride(r.id, rig.host.plan_connect(r.id, true)), "")
	assert_true(p.execute(RideArea.ride_open(r.id)).ok)
	# Its exit path taken away by hand: open, and not joined.
	var exit_id: int = int(p.rides.find_links(p, r)["exit"])
	assert_true(exit_id != 0)
	assert_true(p.execute(WorldArea.path_remove([exit_id])).ok)
	if r.state != Ride.State.OPEN or RideLink.problem(p, r).is_empty():
		fail("not open and cut: state %d, %s" % [r.state, RideLink.problem(p, r)])
		return
	var plan: Dictionary = rig.host.plan_connect(r.id, true)
	if not bool(plan["ok"]):
		fail("no plan: %s" % plan.get("text", ""))
		return
	assert_eq(rig.host.connect_and_open(r.id, plan), "")
	assert_eq(r.state, Ride.State.OPEN)
	assert_eq(rig.host.undo_closes(), 0, "it was open before the tap: its Undo does not close it")


func test_the_undo_button_wakes_when_the_line_empties() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _flat(p)
	if r == null or not _connect_and_open(p, r):
		return
	var state: UiUndoState = UiUndoState.new()
	assert_true(bool(state.state(rig.host, p)["ok"]), "nobody there: Undo works")
	# A guest steps into the line.
	r.queue.append(9001)
	var busy: Dictionary = state.state(rig.host, p)
	assert_false(bool(busy["ok"]), "grey while someone is in the line")
	assert_eq(str(busy["reason"]), "Can't undo: %s" % ToolHost.guests_on_words(r))
	var looked: int = state.looked
	for i: int in 10:
		state.state(rig.host, p)
	assert_eq(state.looked, looked, "no new work while nothing changes")
	# The guest leaves the line.
	r.queue.clear()
	assert_true(bool(state.state(rig.host, p)["ok"]), "awake again once the line is empty")
