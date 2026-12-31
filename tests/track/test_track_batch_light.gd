# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A batch (a finish, its undo) refreshes the track fully once a row of
## plain builds and removals, at its last piece, and sets the track's place
## in the world once after its removals (TrackArea._light_next). The park
## checks it once (TrackArea.plan_of). It must leave the track, the world
## and the money exactly as building or taking off the same pieces one at a
## time does, and put everything back when an item fails part way.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const U_TURN: Array = ["curve_small_r", "curve_small_r"]


## The plain loop of test_track_gap: from a station of 3 heading east at
## (20, 30), 4 straights out, a U-turn of two small right curves, 7
## straights back and a U-turn into the station's back end. 15 pieces, the
## last one closes the circuit.
func _loop_pieces() -> Array:
	return Fx.times("straight", 4) + U_TURN + Fx.times("straight", 7) + U_TURN


func _station(p: Park) -> Ride:
	var id: int = Fx.start(p, 20, 30, 0, 1, 3, "looping_coaster")
	assert_ne(id, 0, "station")
	return p.rides.ride(id)


func _builds(r: Ride, pieces: Array) -> Array:
	var out: Array = []
	for piece: Variant in pieces:
		out.append(TrackArea.track_build(r.id, true, str(piece)))
	return out


## Runs commands one at a time. Returns their results.
func _one_by_one(p: Park, commands: Array, what: String) -> Array[CommandResult]:
	var out: Array[CommandResult] = []
	for c: Variant in commands:
		var res: CommandResult = p.execute(c)
		assert_true(res.ok, "%s %s: %s %s" % [what, str((c as Dictionary).get("piece", "")), res.error, res.data])
		out.append(res)
	return out


## Every single undo of results, newest first, one at a time.
func _undo_each(p: Park, results: Array[CommandResult]) -> void:
	for k: int in range(results.size() - 1, -1, -1):
		for inv: Dictionary in results[k].inverse:
			var back: CommandResult = p.execute(inv)
			assert_true(back.ok, "undo %d: %s %s" % [k, back.error, back.data])


## The track as its save has it (the version left out: every full refresh
## counts it up), its refreshed state, its trains, the ride, the cash, and
## every element on every tile of the map, in order.
func _state(p: Park, r: Ride) -> String:
	var t: TrackRide = r.track
	var d: Dictionary = t.to_dict()
	d.erase("version")
	var parts: PackedStringArray = [JSON.stringify(d, "", true, true)]
	parts.append("closed %s top %.3f bottom %.3f total %.3f trains %d blocks %d" % [str(t.is_circuit_complete()), t.top(), t.bottom(), t.length(), t.trains.size(), t.block_count()])
	for i: int in t.segments.size():
		parts.append("id %d start %.3f" % [t.segments[i].id, t.segment_start(i)])
	for tr: TrackTrain in t.trains:
		parts.append("train %.3f %d" % [tr.front, tr.phase])
	parts.append("state %d paid %d cash %d" % [r.state, r.paid, p.finance.cash])
	for y: int in p.world.height:
		for x: int in p.world.width:
			var els: Array[Dictionary] = p.world.elements_at(Vector2i(x, y))
			if not els.is_empty():
				parts.append("%d,%d %s" % [x, y, str(els)])
	return "\n".join(parts)


## The first line where two states differ, for the message.
func _diff(a: String, b: String) -> String:
	var la: PackedStringArray = a.split("\n")
	var lb: PackedStringArray = b.split("\n")
	for i: int in mini(la.size(), lb.size()):
		if la[i] != lb[i]:
			return "line %d: %s | %s" % [i, la[i].left(160), lb[i].left(160)]
	return "lines %d | %d" % [la.size(), lb.size()]


func _same(a: String, b: String, what: String) -> void:
	assert_true(a == b, "%s: %s" % [what, _diff(a, b) if a != b else ""])


## The loop built as one batch and piece by piece: the same track (closed
## by its last piece, which refreshes it fully), world and money. Its undo,
## one batch of 15 removals that sets the world once, and the 15 single
## undos: the same again, and both back to the station alone.
func test_a_batch_and_its_undo_leave_all_as_one_piece_at_a_time() -> void:
	var a: Park = Fx.park(64)
	var b: Park = Fx.park(64)
	var ra: Ride = _station(a)
	var rb: Ride = _station(b)
	var start: String = _state(b, rb)
	_same(_state(a, ra), start, "two stations")
	var singles: Array[CommandResult] = _one_by_one(a, _builds(ra, _loop_pieces()), "single")
	var batch: Dictionary = TrackArea.track_batch(rb.id, _builds(rb, _loop_pieces()))
	var ghost: Array[TrackSegment] = TrackBuilder.preview_finish(b, batch)
	var version: int = rb.track.version
	var built: CommandResult = b.execute(batch)
	assert_true(built.ok, "batch: %s %s" % [built.error, built.data])
	assert_true(rb.track.is_circuit_complete(), "closed")
	assert_true(rb.track.version > version, "the track counts the change")
	_same(_state(a, ra), _state(b, rb), "built")
	assert_eq(ghost.size(), 15, "the ghost draws every piece")
	for k: int in mini(ghost.size(), 15):
		var s: TrackSegment = rb.track.segments[k + 1]
		assert_eq([ghost[k].piece, ghost[k].tile_in, ghost[k].dir_in, ghost[k].z_in], [s.piece, s.tile_in, s.dir_in, s.z_in], "ghost piece %d" % (k + 1))
	_undo_each(a, singles)
	assert_eq(built.inverse.size(), 1, "one undo")
	var back: CommandResult = b.execute(built.inverse[0])
	assert_true(back.ok, "batch undo: %s %s" % [back.error, back.data])
	_same(_state(a, ra), _state(b, rb), "undone")
	_same(_state(b, rb), start, "the station alone again")


## A finish that takes pieces off first and then builds the way on (the
## world is set once after the removals, with builds in between): the same
## as the steps one at a time, and its undo too.
func test_removals_then_builds_in_one_batch() -> void:
	var a: Park = Fx.park(64)
	var b: Park = Fx.park(64)
	var ra: Ride = _station(a)
	var rb: Ride = _station(b)
	var out: Array = Fx.times("straight", 4) + U_TURN + ["straight"]
	_one_by_one(a, _builds(ra, out), "out")
	_one_by_one(b, _builds(rb, out), "out")
	var steps_a: Array = [TrackArea.track_remove_last(ra.id, true), TrackArea.track_remove_last(ra.id, true), TrackArea.track_remove_last(ra.id, true)]
	steps_a.append_array(_builds(ra, ["curve_small_r", "curve_small_r", "straight", "straight"]))
	var steps_b: Array = []
	for c: Variant in steps_a:
		steps_b.append((c as Dictionary).duplicate(true))
	var before: String = _state(b, rb)
	var singles: Array[CommandResult] = _one_by_one(a, steps_a, "step")
	var built: CommandResult = b.execute(TrackArea.track_batch(rb.id, steps_b))
	assert_true(built.ok, "batch: %s %s" % [built.error, built.data])
	_same(_state(a, ra), _state(b, rb), "changed")
	_undo_each(a, singles)
	var back: CommandResult = b.execute(built.inverse[0])
	assert_true(back.ok, "batch undo: %s %s" % [back.error, back.data])
	_same(_state(a, ra), _state(b, rb), "undone")
	_same(_state(b, rb), before, "as before")


## The park's check of a batch is its plan (TrackArea.plan_of), the same
## as check() gives; any other command has none.
func test_a_batch_is_planned_by_its_check() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _station(p)
	var area: TrackArea = p.area_of("track_batch") as TrackArea
	var batch: Dictionary = TrackArea.track_batch(r.id, _builds(r, Fx.times("straight", 3)))
	var plan: Dictionary = area.plan_of(p, batch)
	var checked: CommandResult = area.check(p, batch)
	assert_true(plan.get("result") is CommandResult, "a plan")
	var made: CommandResult = plan["result"]
	assert_true(made.ok and checked.ok, "both pass")
	assert_eq([made.cost, made.refund, made.data], [checked.cost, checked.refund, checked.data], "the same check")
	assert_true(area.plan_of(p, TrackArea.track_build(r.id, true, "straight")).is_empty(), "a single build has none")
	var res: CommandResult = area.apply_plan(p, batch, plan)
	assert_true(res.ok, "built with the plan")
	assert_eq(r.track.segments.size(), 4, "three pieces")


## An item that fails its own check part way (a check the batch's passed
## would not, so the plan is made up here), after pieces built lightly: all
## put back, the world and the money too.
func test_a_build_that_fails_part_way_puts_all_back() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _station(p)
	_one_by_one(p, _builds(r, ["straight"]), "first")
	var before: String = _state(p, r)
	var area: TrackArea = p.area_of("track_batch") as TrackArea
	# A gentle climb does not fit after a straight: refused at index 3.
	var batch: Dictionary = TrackArea.track_batch(r.id, _builds(r, ["straight", "straight", "straight", "slope_1_1"]))
	var res: CommandResult = area.apply_plan(p, batch, {"result": CommandResult.success(0, 0, {})})
	assert_false(res.ok, "refused")
	assert_eq(int(res.data.get("index", -1)), 3, "at the fourth item")
	_same(_state(p, r), before, "all put back")


## The same for removals: the third takes off the wrong piece ("changed"),
## after two taken off lightly, whose place in the world waited.
func test_a_removal_that_fails_part_way_puts_all_back() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _station(p)
	_one_by_one(p, _builds(r, Fx.times("straight", 4) + U_TURN), "out")
	var before: String = _state(p, r)
	var area: TrackArea = p.area_of("track_batch") as TrackArea
	var wrong: Dictionary = TrackArea.track_remove_last(r.id, true)
	wrong["piece"] = "curve_small_r"
	var batch: Dictionary = TrackArea.track_batch(r.id, [TrackArea.track_remove_last(r.id, true), TrackArea.track_remove_last(r.id, true), wrong])
	var res: CommandResult = area.apply_plan(p, batch, {"result": CommandResult.success(0, 0, {})})
	assert_false(res.ok, "refused")
	assert_eq(res.error, "changed")
	assert_eq(int(res.data.get("index", -1)), 2, "at the third item")
	_same(_state(p, r), before, "all put back")
