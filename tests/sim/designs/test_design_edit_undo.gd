# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Undo after an edit of a ready made coaster (QA 2026-12-29, finding 2;
## DESIGN 21.2). In Brookside Commons: place a design, join it, open it, let
## guests ride, close it, take pieces off, finish it, then undo every step
## newest first, as the tools' stack does. Undoing a build is allowed when
## the ride has taken no money "since the action": riders before the edit do
## not count. The park ends as it was before the first cut: cash, pieces,
## trains, gates and ledger.

const HOPPER: String = "junior_coaster_meadow_hopper"
const PARK: String = "s02_brookside_commons"
const LIMIT: int = 40000

static var _lib: DefLibrary

## The undo stack as the tools keep it: one entry per action, each the
## inverse of its result.
var _stack: Array = []


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _do(p: Park, command: Dictionary, what: String) -> CommandResult:
	var r: CommandResult = p.execute(command)
	assert_true(r.ok, "%s: %s %s" % [what, r.error, r.data])
	if r.ok and not r.inverse.is_empty():
		_stack.append({"what": what, "inverse": r.inverse.duplicate(true)})
	return r


## Undoes the newest entry as ToolHost.undo does: the first step checked
## first (what Undo's long press reads), then every step marked sum_checked.
func _undo(p: Park) -> bool:
	var entry: Dictionary = _stack.pop_back()
	var inverse: Array = entry["inverse"]
	var first: Dictionary = (inverse[0] as Dictionary).duplicate(true)
	first["sum_checked"] = true
	var c: CommandResult = p.check(first)
	assert_true(c.ok, "undo %s is offered: %s %s" % [entry["what"], c.error, c.data])
	if not c.ok:
		return false
	for command: Dictionary in inverse:
		var marked: Dictionary = command.duplicate(true)
		marked["sum_checked"] = true
		var r: CommandResult = p.execute(marked)
		assert_true(r.ok, "undo %s: %s %s" % [entry["what"], r.error, r.data])
		if not r.ok:
			return false
	return true


func _undo_all(p: Park) -> void:
	while not _stack.is_empty():
		if not _undo(p):
			return


## What the test compares: cash, every piece with its flags, trains, gates
## and what each ledger line sums to this month.
func _snapshot(p: Park, r: Ride) -> Dictionary:
	var pieces: Array = []
	for seg: TrackSegment in r.track.segments:
		pieces.append([seg.piece, seg.flags, seg.brake_speed, seg.cost, seg.fx, seg.boxes.duplicate(true)])
	var sums: Dictionary = {}
	# The month the clock is in: the newest record may be an older month when
	# nothing was paid yet in this one.
	var months: Array = p.finance.to_dict()["months"]
	var now: int = p.clock.month_count()
	var cat: Dictionary = (months[now] as Dictionary)["cat"] if now < months.size() else {}
	var keys: Array = cat.keys()
	keys.sort()
	for k: Variant in keys:
		if int(cat[k]) != 0:
			sums[k] = int(cat[k])
	return {
		"cash": p.finance.cash, "pieces": pieces, "trains": r.track.train_count, "cars": r.track.cars,
		"launch": r.track.launch_speed, "entrance": r.entrance, "exit": r.exit, "paid": r.paid,
		"ledger": sums, "riders": r.riders_total,
	}


func _compare(before: Dictionary, after: Dictionary) -> void:
	for k: String in ["cash", "pieces", "trains", "cars", "launch", "entrance", "exit", "paid", "ledger", "riders"]:
		assert_eq(after[k], before[k], k)


## Brookside Commons with the design placed near the gate, joined by the
## planner the game's Connect for me uses, tested, open, ridden by guests,
## then closed and empty.
func _ridden() -> Array:
	var p: Park = Park.new(_defs(), 1)
	p.scenario.start(p, _defs().scenarios[PARK])
	var d: TrackDesign = _defs().designs[HOPPER]
	var gate: PathNode = p.world.paths.node(p.world.gate_node)
	var best: Dictionary = {}
	for y: int in range(4, p.world.height - 4, 2):
		for x: int in range(4, p.world.width - 4, 2):
			var dist: int = absi(x - gate.tile.x) + absi(y - gate.tile.y)
			if dist > 24 or (not best.is_empty() and dist >= int(best["dist"])):
				continue
			for rot: int in 4:
				var z: int = p.world.tile_low(Vector2i(x, y))
				if p.check(DesignArea.design_place(d.to_dict(), x, y, z, rot)).ok:
					best = {"x": x, "y": y, "z": z, "rot": rot, "dist": dist}
					break
	assert_false(best.is_empty(), "a spot near the gate")
	if best.is_empty():
		return []
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), int(best["x"]), int(best["y"]), int(best["z"]), int(best["rot"])))
	assert_true(placed.ok, "placed: %s" % placed.error)
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	var plan: Dictionary = RideLink.plan_ride(p, r.id)
	assert_true(bool(plan["ok"]), "joined: %s" % str(plan["text"]))
	for c: Dictionary in plan["commands"]:
		assert_true(p.execute(c).ok, "a path of the join")
	p.rides.start_test(p, r, true)
	var n: int = 0
	while n < LIMIT and r.state != Ride.State.OPEN:
		p.tick()
		n += 1
	assert_eq(r.state, Ride.State.OPEN, "open after its test: '%s'" % r.test_fail)
	while n < LIMIT * 2 and r.riders_total < 4:
		p.tick()
		n += 1
	assert_true(r.riders_total >= 4, "guests rode it")
	assert_true(p.execute(RideArea.ride_close(r.id)).ok, "closes")
	while n < LIMIT * 3 and not p.check(TrackArea.track_remove_last(r.id, true)).ok:
		p.tick()
		n += 1
	assert_eq(r.state, Ride.State.CLOSED, "closed")
	assert_true(p.check(TrackArea.track_remove_last(r.id, true)).ok, "the riders are off")
	return [p, r]


func _finish(p: Park, r: Ride) -> Dictionary:
	var f: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE, 0)
	var n: int = 0
	while not f.step() and n < 100000:
		n += 1
	var cmd: Dictionary = f.command()
	assert_false(cmd.is_empty(), "a finish is found")
	return cmd


func _cut(p: Park, r: Ride, count: int) -> void:
	for i: int in count:
		_do(p, TrackArea.track_remove_last(r.id, true), "cut %d" % (i + 1))
	assert_false(r.track.is_circuit_complete(), "open after the cuts")


func test_cut_four_finish_then_undo_all_the_way() -> void:
	var got: Array = _ridden()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var before: Dictionary = _snapshot(p, r)
	_cut(p, r, 4)
	_do(p, _finish(p, r), "finish")
	assert_true(r.track.is_circuit_complete(), "finished")
	_undo_all(p)
	_compare(before, _snapshot(p, r))
	assert_true(p.finance.ledger_matches(), "cash equals the ledger")


## A piece built by hand between the cuts and the finish: its undo is a
## build's undo too, allowed because nobody has ridden since.
func test_a_hand_built_piece_between_cuts_and_finish_undoes() -> void:
	var got: Array = _ridden()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var before: Dictionary = _snapshot(p, r)
	_cut(p, r, 4)
	# The piece the fourth cut took, built again by hand at its full price.
	var back: Dictionary = (_stack.back() as Dictionary)["inverse"][0]
	_do(p, TrackArea.track_build(r.id, true, str(back["piece"]), str(back.get("modifier", "")), int(back.get("brake_speed", 0))), "by hand")
	_do(p, _finish(p, r), "finish")
	assert_true(r.track.is_circuit_complete(), "finished")
	_undo_all(p)
	_compare(before, _snapshot(p, r))
	assert_true(p.finance.ledger_matches(), "cash equals the ledger")


## The engineer's fix after a failed test, on the edited ride: the chain
## taken off fails the test, the engineer's plan runs, and undo takes back
## the fix, the chain changes, the finish and the cuts.
func test_the_engineers_fix_after_an_edit_undoes() -> void:
	var got: Array = _ridden()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var before: Dictionary = _snapshot(p, r)
	_cut(p, r, 4)
	_do(p, _finish(p, r), "finish")
	for i: int in range(1, r.track.segments.size()):
		if r.track.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
			_do(p, TrackArea.track_modify(r.id, i, "", 0), "chain off %d" % i)
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "the test fails")
	assert_true(TrackEngineer.can_help(p, r.id), "the engineer may look")
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	_do(p, e.plan["command"], "engineer")
	_undo_all(p)
	_compare(before, _snapshot(p, r))
	assert_true(p.finance.ledger_matches(), "cash equals the ledger")


## Guests who ride after a build still keep it: undoing that build would
## give back 100% of a ride that has taken money since (DESIGN 21.2).
func test_a_build_ridden_since_stays() -> void:
	var got: Array = _ridden()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	_cut(p, r, 1)
	var finish: CommandResult = p.execute(_finish(p, r))
	assert_true(finish.ok, "finish")
	# Someone rides after the finish.
	r.riders_total += 1
	var undo: Dictionary = (finish.inverse[0] as Dictionary).duplicate(true)
	undo["sum_checked"] = true
	assert_eq(p.check(undo).error, "undo_blocked", "ridden since: it stays")
	# The cut before it can't be put back on the closed track: "changed",
	# which the tools skip, never "exists" ("That's already built").
	var cut: Dictionary = ((_stack.back() as Dictionary)["inverse"][0] as Dictionary).duplicate(true)
	cut["sum_checked"] = true
	assert_eq(p.check(cut).error, "changed", "the track has changed since")


## An entrance put in after guests rode comes out again on undo, with its
## cost back; once someone rides after it, it stays (DESIGN 21.2).
func test_a_gate_placed_after_riders_undoes_until_ridden_again() -> void:
	var got: Array = _ridden()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var at: Vector2i = r.entrance
	var dir: int = r.entrance_dir
	# Takes the entrance away as its own undo would, to place it again.
	var off: Dictionary = RideArea.ride_gate_remove(r.id, "entrance")
	off["riders"] = r.riders_total
	assert_true(p.execute(off).ok, "the entrance is off")
	var cash: int = p.finance.cash
	var placed: CommandResult = p.execute(RideArea.ride_gate(r.id, "entrance", at.x, at.y, dir))
	assert_true(placed.ok, "placed again: %s" % placed.error)
	var undo: Dictionary = (placed.inverse[0] as Dictionary).duplicate(true)
	r.riders_total += 1
	assert_eq(p.check(undo).error, "undo_blocked", "ridden since: it stays")
	r.riders_total -= 1
	var back: CommandResult = p.execute(undo)
	assert_true(back.ok, "undo: %s" % back.error)
	assert_eq(p.finance.cash, cash, "its cost back")
	assert_true(r.entrance.x < 0, "the entrance is gone")


## The rider count an undo carries is never more than the ride's own, and
## is a whole number (review 2026-12-29, R19-L1): a track piece's undo and a
## gate's undo both refuse anything else as bad_value.
func test_an_undo_with_a_wrong_rider_count_is_refused() -> void:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, 12)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.add(p, "L01", 100000000)
	var d: TrackDesign = _defs().designs[HOPPER]
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 20, 30, 12, 0))
	assert_true(placed.ok, "placed: %s" % placed.error)
	if not placed.ok:
		return
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	assert_eq(r.riders_total, 0, "nobody has ridden")
	for bad: Variant in [1, -1, 1.5, "0", 2147483647]:
		var off: Dictionary = TrackArea.track_remove_last(r.id, true)
		off["undo"] = true
		off["riders"] = bad
		assert_eq(p.check(off).error, "bad_value", "track undo, riders %s" % str(bad))
		var gate: Dictionary = RideArea.ride_gate_remove(r.id, "entrance")
		gate["riders"] = bad
		assert_eq(p.check(gate).error, "bad_value", "gate undo, riders %s" % str(bad))
	var good: Dictionary = TrackArea.track_remove_last(r.id, true)
	good["undo"] = true
	good["riders"] = 0
	assert_true(p.check(good).ok, "the ride's own count passes")
	var gate_ok: Dictionary = RideArea.ride_gate_remove(r.id, "entrance")
	gate_ok["riders"] = 0
	assert_true(p.check(gate_ok).ok, "and for a gate")
