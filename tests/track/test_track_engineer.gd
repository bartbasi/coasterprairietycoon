# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park engineer (DESIGN 9.14, TrackEngineer): after a failed test it
## finds a change after which the real test passes, proven by the test on a
## copy, and sells it as one command for a small fee.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const CLOVER: String = "junior_coaster_clover_hop"


## A flat park with money and the design placed. null with a failure.
func _placed(id: String, park: Park = null) -> Array:
	var p: Park = park if park != null else Fx.park(128, 12)
	p.finance.add(p, "L01", 100000000)
	var d: TrackDesign = p.defs.designs.get(id)
	if d == null:
		fail("no design " + id)
		return []
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 64, 64, 12, 0))
	if not placed.ok:
		fail("%s does not place: %s" % [id, placed.error])
		return []
	return [p, p.rides.ride(int(placed.data["id"]))]


## A park like Fx.park, on a library of its own in which the type has no
## leaning curves: what the engineer does for a type that cannot use them.
func _park_without_leaning(def_id: String, size: int, base: int = 0) -> Park:
	var lib: DefLibrary = DefLoader.new().load_all()
	var d: RideDef = lib.ride(def_id)
	var families: Array = (d.track.get("families", []) as Array).duplicate()
	families.erase("lean_curve")
	d.track["families"] = families
	var p: Park = Park.new(lib, 11)
	p.world.setup(size, size, base)
	p.world.set_owned_rect(Rect2i(0, 0, size, size), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	return p


## Takes the chain off every lift piece and runs the test, which fails.
func _no_chain(p: Park, r: Ride) -> void:
	for i: int in range(1, r.track.segments.size()):
		if r.track.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, i, "", 0)).ok, "chain off piece %d" % (i + 1))
	Fx.run_test(p, r.id)


## 2 % of what the ride cost, in whole dollars, from $100 to $500.
## $12,345.67 x 2 % = $246.91, so $247. $30,000 x 2 % = $600, so $500.
## $2,000 x 2 % = $40, so $100. Money off: nothing.
func test_the_fee_is_two_percent_in_whole_dollars_from_100_to_500() -> void:
	var got: Array = _placed(CLOVER)
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	r.paid = 1234567
	assert_eq(TrackEngineer.fee(p, r.id), 24700)
	r.paid = 3000000
	assert_eq(TrackEngineer.fee(p, r.id), 50000)
	r.paid = 200000
	assert_eq(TrackEngineer.fee(p, r.id), 10000)
	p.finance.enabled = false
	assert_eq(TrackEngineer.fee(p, r.id), 0)


## The junior coaster with no chain rolls back on its first climb. The
## engineer puts the chain on the foot of that climb, and the lift's drive
## takes the train on to the top: one piece. It costs the fee plus what the
## chain adds to that piece, the plan passes when it runs, and Undo gives
## every cent back and takes the chain off again.
func test_the_engineer_puts_the_chain_on_a_climb_with_none() -> void:
	var got: Array = _placed(CLOVER)
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	assert_false(TrackEngineer.can_help(p, r.id), "not before a failed test")
	_no_chain(p, r)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "the test fails: " + r.test_fail)
	assert_true(TrackEngineer.can_help(p, r.id), "the engineer may look")
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_true(e.finished, "done")
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var changes: Array = e.plan["changes"]
	assert_eq(changes.size(), 1, "one change")
	assert_eq(str(changes[0]["what"]), "chain")
	assert_eq(int(changes[0]["segment"]), 1, "the foot of the first climb")
	var seg: TrackSegment = r.track.segments[1]
	var chain: int = TrackArea.piece_cost(r.def, TrackCatalog.piece(seg.piece), "lift") - TrackArea.piece_cost(r.def, TrackCatalog.piece(seg.piece), "")
	var fee: int = TrackEngineer.fee(p, r.id)
	assert_eq(int(e.plan["fee"]), fee, "the fee")
	assert_eq(int(e.plan["cost"]), fee + chain, "the fee and the chain")
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var res: CommandResult = p.execute(e.plan["command"])
	assert_true(res.ok, "the plan runs: " + res.error)
	if not res.ok:
		return
	assert_eq(cash - p.finance.cash, fee + chain, "paid what the plan said")
	assert_eq(r.paid - paid, chain, "the ride's own cost grows by the chain, not the fee")
	assert_true(r.track.segments[1].flags & TrackSegment.FLAG_LIFT != 0, "the chain is on")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)
	var back: CommandResult = p.execute(res.inverse[0])
	assert_true(back.ok, "undo: " + back.error)
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(r.paid, paid, "and the ride's cost")
	assert_true(r.track.segments[1].flags & TrackSegment.FLAG_LIFT == 0, "the chain is off again")


## A plan is only good for the track it was proven on: any change since,
## here the lift's speed, and the command is refused.
func test_a_plan_is_refused_when_the_track_changed() -> void:
	var got: Array = _placed(CLOVER)
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	_no_chain(p, r)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan")
	if e.plan.is_empty():
		return
	var limits: Vector2i = TrackArea.speed_limits(r.def, "lift")
	var other: int = limits.x if TrackArea.speed_of(r.track, "lift") != limits.x else limits.y
	assert_true(p.execute(TrackArea.track_speed(r.id, "lift", other)).ok, "the lift's speed changed")
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(e.plan["command"])
	assert_false(res.ok, "refused")
	assert_eq(res.error, "engineer_stale")
	assert_eq(p.finance.cash, cash, "nothing paid")


## Sliced or at once, the same plan: every budget counts test ticks.
func test_the_same_plan_however_the_work_is_sliced() -> void:
	var got: Array = _placed(CLOVER)
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	_no_chain(p, r)
	var whole: TrackEngineer = TrackEngineer.new(p, r.id)
	whole.run_all()
	var sliced: TrackEngineer = TrackEngineer.new(p, r.id)
	var steps: int = 0
	while not sliced.finished and steps < 100000:
		var before: int = sliced.ticks
		sliced.step(TrackEngineer.STEP)
		assert_true(sliced.ticks - before <= TrackEngineer.STEP, "a step never runs more ticks than it is given")
		steps += 1
	assert_true(sliced.finished, "it ends")
	assert_eq(sliced.plan, whole.plan, "the same plan")
	assert_eq(sliced.tests, whole.tests, "after the same tests")


## The trims listed after a pass are worked out a walk of the track at a
## time, over the steps, and never all in one step (review R2-L1): a 13 m
## lift with no chain, then twelve small flat curves, each with a straight
## before it, a U-turn and the way back. The engineer puts the chain on, the
## ride passes, and every curve the train takes too hard is a spot its trims
## are looked at for. Sliced, those spots come up over many steps, and the
## search ends with the same plan, after the same trace, as at once.
func test_the_trims_after_a_pass_are_worked_out_over_many_steps() -> void:
	var p: Park = Fx.park(128)
	var wiggle: Array = ["straight", "curve_small_r", "straight", "curve_small_l", "straight", "curve_small_l", "straight", "curve_small_r"]
	var ids: Array = Fx.hill(4) + ["straight", "straight"] + wiggle + wiggle + wiggle + ["straight", "straight", "curve_large_r", "curve_large_r"] + Fx.times("straight", 36)
	var r: Ride = Fx.layout(p, 20, 40, 0, ids, true, true, "looping_coaster")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	_no_chain(p, r)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain: " + r.test_fail)
	var whole: TrackEngineer = TrackEngineer.new(p, r.id)
	whole.run_all()
	var sliced: TrackEngineer = TrackEngineer.new(p, r.id)
	var steps: int = 0
	# How many spots were looked at, and in how many steps.
	var spots: int = 0
	var steps_with_spots: int = 0
	while not sliced.finished and steps < 100000:
		var before: int = sliced.trace.size()
		sliced.step(TrackEngineer.STEP)
		var here: int = 0
		for line: String in sliced.trace.slice(before):
			if line.begins_with("trims: piece ") and line.contains(" at ") and line.contains(" m/s, set "):
				here += 1
		spots += here
		steps_with_spots += 1 if here > 0 else 0
		steps += 1
	assert_true(sliced.finished, "it ends")
	assert_true(spots >= 8, "a spot for each curve taken too hard: %d\n%s" % [spots, "\n".join(sliced.trace)])
	assert_true(steps_with_spots >= spots / 2, "spread over the steps: %d spots in %d steps" % [spots, steps_with_spots])
	assert_eq(sliced.trace, whole.trace, "the same search")
	assert_eq(sliced.plan, whole.plan, "the same plan")
	assert_eq(sliced.tests, whole.tests, "after the same tests")


## A force riders stood in the first test must stay one they stand: the
## lap's peaks by piece against TrackRatings' limits (_stands).
func test_a_change_may_not_make_a_force_too_strong() -> void:
	var got: Array = _placed(CLOVER)
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	_no_chain(p, r)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	var first: TrackLap = TrackLap.new()
	first.in_speed = PackedFloat64Array([2.0, 5.0, -1.0])
	first.win_hi = PackedFloat64Array([1.0, 3.0, -1.0e9])
	first.win_lo = PackedFloat64Array([1.0, 0.5, 1.0e9])
	first.win_lat = PackedFloat64Array([0.0, 1.6, 0.0])
	first.by_piece = true
	e._first_lap = first
	var after: TrackLap = TrackLap.new()
	after.in_speed = PackedFloat64Array([2.0, 6.0, 9.0])
	after.win_hi = PackedFloat64Array([1.0, 3.5, 5.0])
	after.win_lo = PackedFloat64Array([1.0, 0.5, 0.0])
	after.win_lat = PackedFloat64Array([0.0, 1.8, 0.0])
	after.by_piece = true
	var run: TrackRide = TrackRide.new()
	run._tested = after
	assert_true(e._stands(run), "piece 2 was already too sideways, and piece 3 was never reached")
	after.win_hi[1] = 4.6
	assert_true(e._stands(run), "piece 2 was past a limit before: the player's own")
	after.win_lat[0] = 1.5
	assert_false(e._stands(run), "piece 1 riders stood, now 1.5 g sideways")


## The pieces of the ride, in ride order.
func _pieces(r: Ride) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for seg: TrackSegment in r.track.segments:
		out.append(seg.piece)
	return out


## A small hill and then a large loop (as in test_track_cure.gd): the chain
## climbs 3 + 2 + 2 = 7 m and the train drops the same 7 m to the foot of the
## loop, far too little for a loop near 20 m tall, and the fastest lift adds
## at most 6 x 6 / (2 x 9.81) = 1.8 m. A medium loop is still too tall for
## 7 m, so the engineer swaps the loop for plain track in its 7 tiles: 2
## straights, an s-bend that moves the track one tile to the side as the
## loop did, and 2 straights, 5 pieces for 1. The plan runs, the test
## passes, and Undo puts the loop back and gives every cent back.
func test_a_loop_the_train_cannot_get_over_becomes_plain_track() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(1)
	ids.append("loop_large_r")
	ids.append("straight")
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "the train does not get over the loop")
	var before: PackedStringArray = _pieces(r)
	var loop_at: int = before.find("loop_large_r")
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var changes: Array = e.plan["changes"]
	var last: Dictionary = changes[changes.size() - 1]
	assert_eq(str(last["what"]), "plain_track")
	assert_eq(str(last["words"]), "Swap the loop for plain track.")
	assert_eq(str(last["done"]), "Swapped the loop for plain track.")
	assert_eq(int(last["segment"]), loop_at, "names the loop's piece")
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(e.plan["command"])
	assert_true(res.ok, "the plan runs: " + res.error)
	if not res.ok:
		return
	assert_eq(cash - p.finance.cash, int(e.plan["cost"]), "paid what the plan said")
	var after: PackedStringArray = _pieces(r)
	assert_eq(after.size(), before.size() + 4, "5 pieces for 1")
	assert_eq(after.slice(loop_at, loop_at + 5), PackedStringArray(["straight", "straight", "sbend_r", "straight", "straight"]))
	assert_true(r.track.is_circuit_complete(), "still a circuit")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)
	var back: CommandResult = p.execute(res.inverse[0])
	assert_true(back.ok, "undo: " + back.error)
	assert_eq(_pieces(r), before, "the loop is back where it was")
	assert_true(r.track.is_circuit_complete(), "a circuit again")
	assert_eq(p.finance.cash, cash, "every cent back")


## A small hill and then a half loop: 7 m of hill, and a half loop climbs
## 14 m, so the train rolls back in it, and the fastest lift adds at most
## 1.8 m. A half loop turns the track round and up, so nothing plain fits in
## its place. No plan, nothing paid, the search stays inside its limits,
## and the words say what the player can do.
func test_no_plan_without_a_pass_and_words_for_the_player() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(1)
	ids.append("half_loop_up_r")
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "the train does not get over the half loop")
	var cash: int = p.finance.cash
	var version: int = r.track.version
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_true(e.plan.is_empty(), "no plan")
	assert_true(e.tests <= TrackEngineer.MAX_TESTS and e.ticks <= TrackEngineer.MAX_TICKS, "inside the limits: %d tests, %d ticks" % [e.tests, e.ticks])
	assert_true(e.why.contains("half loop"), "the words name the half loop: " + e.why)
	assert_true(e.why.contains("higher hill"), "and say what helps: " + e.why)
	assert_eq(p.finance.cash, cash, "nothing paid")
	assert_eq(r.track.version, version, "the ride is as it was")


# Money (review 2026-12-26 b, M1, L4, L5) ---------------------------------------

## The loop layout above with no cash at all. The swap pays back more than
## it costs: the ride never opened, so the loop comes back at its full
## price, five plain pieces cost less than one large loop, and the fee is
## inside the sum. A change is paid as a whole, so the plan is found with
## $0, its price is less than nothing, and it runs: the cash ends at what it
## paid back.
func test_a_loop_swap_is_found_and_runs_with_no_cash() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(1)
	ids.append("loop_large_r")
	ids.append("straight")
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "the train does not get over the loop")
	p.finance.cash = 0
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan with no cash: " + e.why)
	if e.plan.is_empty():
		return
	var changes: Array = e.plan["changes"]
	assert_eq(str(changes[changes.size() - 1]["what"]), "plain_track")
	var cost: int = int(e.plan["cost"])
	assert_true(cost < 0, "the swap pays back more than it costs with the fee: %d" % cost)
	var res: CommandResult = p.execute(e.plan["command"])
	assert_true(res.ok, "the plan runs with no cash: " + res.error)
	if not res.ok:
		return
	assert_eq(p.finance.cash, -cost, "the cash is what it paid back")
	assert_eq(int(res.data["cost"]), cost, "and the result says the same")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)


## The junior coaster with no chain, and a cent less than the fee and the
## chain. The engineer still finds the chain and gives its price. The park
## refuses the plan for the money alone, so the player reads that the money
## is short, and nothing is taken. With that cent more it runs.
func test_a_chain_the_cash_cannot_pay_for_keeps_its_price() -> void:
	var got: Array = _placed(CLOVER)
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	_no_chain(p, r)
	var piece: TrackPiece = TrackCatalog.piece(r.track.segments[1].piece)
	var chain: int = TrackArea.piece_cost(r.def, piece, "lift") - TrackArea.piece_cost(r.def, piece, "")
	var fee: int = TrackEngineer.fee(p, r.id)
	p.finance.cash = fee + chain - 1
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	assert_eq(int(e.plan["cost"]), fee + chain, "its price")
	var res: CommandResult = p.execute(e.plan["command"])
	assert_false(res.ok, "refused")
	assert_eq(res.error, "no_cash", "for the money alone")
	assert_eq(int(res.data.get("cost", 0)), fee + chain, "saying what it costs")
	assert_eq(p.finance.cash, fee + chain - 1, "nothing taken")
	assert_true(r.track.segments[1].flags & TrackSegment.FLAG_LIFT == 0, "no chain yet")
	p.finance.cash = fee + chain
	var paid: CommandResult = p.execute(e.plan["command"])
	assert_true(paid.ok, "with a cent more it runs: " + paid.error)
	assert_eq(p.finance.cash, 0, "all of it paid")


## A change that pays back after it charges: brakes on the straight after
## the station first, then the chain off the ten climbing pieces of the
## hill, paid back in full because the ride never opened. The cash is a
## cent short of the brakes alone, but the whole change pays back more than
## it costs with the fee. It is checked as a whole and runs as a whole, no
## step is refused on the way, and the cash moves by exactly its sum.
func test_a_change_that_pays_back_after_it_charges_runs_whole() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = ["straight"]
	ids.append_array(Fx.hill(8))
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	assert_not_null(r, "built")
	if r == null:
		return
	var straight: TrackPiece = TrackCatalog.piece(r.track.segments[1].piece)
	var brakes: int = TrackArea.piece_cost(r.def, straight, "brake") - TrackArea.piece_cost(r.def, straight, "")
	var steps: Array = [TrackArea.track_modify(r.id, 1, "brake", 60)]
	var back: int = 0
	for i: int in range(2, 12):
		var climb: TrackPiece = TrackCatalog.piece(r.track.segments[i].piece)
		assert_true(r.track.segments[i].flags & TrackSegment.FLAG_LIFT != 0, "the chain is on piece %d" % (i + 1))
		back += TrackArea.piece_cost(r.def, climb, "lift") - TrackArea.piece_cost(r.def, climb, "")
		steps.append(TrackArea.track_modify(r.id, i, "", 0))
	var fee: int = TrackEngineer.fee(p, r.id)
	assert_true(back > fee, "the chain pays back more than the fee: %d against %d" % [back, fee])
	var start: int = brakes - 1
	p.finance.cash = start
	var cmd: Dictionary = TrackArea.track_engineer(r.id, TrackEngineer.key_of(r.track), fee, steps)
	var checked: CommandResult = p.check(cmd)
	assert_true(checked.ok, "checked as a whole: %s %s" % [checked.error, checked.data])
	assert_eq(int(checked.data.get("cost", 0)), fee + brakes - back, "its sum")
	var res: CommandResult = p.execute(cmd)
	assert_true(res.ok, "runs as a whole: %s %s" % [res.error, res.data])
	if not res.ok:
		return
	assert_eq(p.finance.cash, start - (fee + brakes - back), "the cash moved by the sum")
	assert_true(r.track.segments[1].flags & TrackSegment.FLAG_BRAKE != 0, "the brakes are on")
	for i: int in range(2, 12):
		assert_true(r.track.segments[i].flags & TrackSegment.FLAG_LIFT == 0, "the chain is off piece %d" % (i + 1))


## Taking a block brake off leaves room for fewer trains, and the train cut
## is paid back. The engineer's price counts it: what the check says the
## change costs is what the cash moves by, to the cent, and the result says
## the same. Here the fee, less the block brake and one train, both paid
## back in full because the ride never opened. The block brake is the
## fourth straight after the station: its boundary, at 24 + 16 - 0.5 = 39.5
## m, is a 15 m train's length past the platform's end (TrackRide
## clear_holds), so it makes room for a train.
func test_the_price_counts_the_trains_a_change_cuts() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = ["straight", "straight", "straight", "straight:block"]
	ids.append_array(Fx.hill(2))
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	assert_not_null(r, "built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.segments[4].flags & TrackSegment.FLAG_BLOCK != 0, "a block brake on piece 5")
	assert_true(t.max_trains() >= 2, "room for two trains: %d" % t.max_trains())
	assert_true(p.execute(TrackArea.track_trains(r.id, 2, t.cars)).ok, "two trains")
	assert_eq(t.train_count, 2)
	var block: TrackPiece = TrackCatalog.piece(t.segments[4].piece)
	var block_back: int = TrackArea.piece_cost(r.def, block, "block") - TrackArea.piece_cost(r.def, block, "")
	var train_back: int = TrackArea.vehicle_cost(r.def, t.cars, 2) - TrackArea.vehicle_cost(r.def, t.cars, 1)
	var fee: int = TrackEngineer.fee(p, r.id)
	var cmd: Dictionary = TrackArea.track_engineer(r.id, TrackEngineer.key_of(t), fee, [TrackArea.track_modify(r.id, 4, "", 0)])
	var checked: CommandResult = p.check(cmd)
	assert_true(checked.ok, "checked: %s %s" % [checked.error, checked.data])
	assert_eq(int(checked.data.get("cost", 0)), fee - block_back - train_back, "the fee, less the block brake and the train")
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(cmd)
	assert_true(res.ok, "runs: %s %s" % [res.error, res.data])
	if not res.ok:
		return
	assert_eq(t.train_count, 1, "one train left")
	assert_eq(cash - p.finance.cash, int(checked.data["cost"]), "paid what the check said, to the cent")
	assert_eq(int(res.data["cost"]), int(checked.data["cost"]), "and the result says the same")
	var undone: CommandResult = p.execute(res.inverse[0])
	assert_true(undone.ok, "undo: " + undone.error)
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(t.train_count, 2, "and the train")


## A change has its sum checked here, never by the tool host, and is made
## of plain steps. Marked as checked, or with a step that carries its own
## money as only an undo's steps do, it is refused. The same change, plain,
## passes.
func test_a_change_marked_checked_or_with_undo_steps_is_refused() -> void:
	var got: Array = _placed(CLOVER)
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	_no_chain(p, r)
	var fee: int = TrackEngineer.fee(p, r.id)
	var key: String = TrackEngineer.key_of(r.track)
	var marked: Dictionary = TrackArea.track_engineer(r.id, key, fee, [TrackArea.track_modify(r.id, 1, "lift", 0)])
	marked["sum_checked"] = true
	var a: CommandResult = p.check(marked)
	assert_false(a.ok, "marked as checked: refused")
	assert_eq(a.error, "bad_value")
	var piece: TrackPiece = TrackCatalog.piece(r.track.segments[1].piece)
	var carrying: Dictionary = TrackArea.track_modify(r.id, 1, "lift", 0)
	carrying["cash"] = 0
	carrying["cost_change"] = TrackArea.piece_cost(r.def, piece, "lift") - TrackArea.piece_cost(r.def, piece, "")
	var b: CommandResult = p.check(TrackArea.track_engineer(r.id, key, fee, [carrying]))
	assert_false(b.ok, "a step carrying its money: refused")
	assert_eq(b.error, "bad_value")
	assert_eq(int(b.data.get("index", -1)), 0, "names the step")
	var plain: CommandResult = p.check(TrackArea.track_engineer(r.id, key, fee, [TrackArea.track_modify(r.id, 1, "lift", 0)]))
	assert_true(plain.ok, "the same change, plain, passes: " + plain.error)


## After a pass the engineer goes on while the ride suits fewer guests than
## half of what the type's best ready design suits, from 5 to 15 percent.
## The junior coaster's designs suit 95 to 100 percent: half is over 15, so
## 15. The storm launch's one design (I 8.55, N 5.46) suits 14 percent:
## intensity 8.55 sits in the third thrill band (7.00 to 8.80, 35 % of
## guests) with (8.80 - 8.55) / 1.80 of it left, 0.35 x 0.139 = 0.049, and
## under the fourth (8.80, 15 %) in full, so 0.199 of guests take it;
## nausea 5.46 is within the limits of 40 + 20 + 10 = 70 % of them, and
## 0.199 x 0.70 = 13.9, so 14 percent, and half of it 7. The flying
## coaster's two suit 23 and 29 percent: the better counts, 14.5 rounds up
## to 15. A ride with no ready design (the log flume) gets 15.
func test_the_share_of_guests_to_look_for_comes_from_the_ready_designs() -> void:
	var p: Park = Fx.park()
	var lib: DefLibrary = Fx.library()
	assert_eq(TrackEngineer.fair_share(p, lib.ride("junior_coaster")), 15)
	var squall: TrackDesign = lib.designs.get("storm_launch_squall_line")
	assert_eq([squall.intensity, squall.nausea], [855, 546], "the ratings worked out above")
	assert_eq(RideMath.suits_percent(855, 546), 14)
	assert_eq(TrackEngineer.fair_share(p, lib.ride("storm_launch")), 7)
	assert_eq(TrackEngineer.fair_share(p, lib.ride("flying_coaster")), 15)
	assert_eq(TrackEngineer.fair_share(p, lib.ride("log_flume")), 15)


## How steeply a flat curve is leaned (TrackEngineer._lean_level), by hand.
## Leaning by a turns the sideways push s (in g, toward the outside) and
## the 1 g of the seat into s cos a - sin a sideways and s sin a + cos a
## into the seat; the straights that roll the track in feel sin a sideways
## at the full lean. Bank 1 is 30 degrees (cos 0.866, sin 0.5), bank 2 is
## 60 (cos 0.5, sin 0.866). A lean must take LEAN_GAIN (0.1 g) off, and the
## steeper one 0.1 g more than the gentler one.
## s = 2.74 (the curve below): bank 1 leaves 2.74 x 0.866 - 0.5 = 1.87 g,
## bank 2 leaves |2.74 x 0.5 - 0.866| = 0.50 g, but its roll-in straights
## 0.87 g, so 0.87 g, with 2.74 x 0.866 + 0.5 = 2.87 g into the seat: bank 2.
## With room for one straight on each side only, bank 1.
## s = 1.05: bank 1 leaves max(0.41, 0.50) = 0.50 g, bank 2 max(0.34, 0.87)
## = 0.87 g, no better: bank 1. s = 0.55: bank 1 leaves 0.50 g, not 0.1
## less: no lean. s = 5.0: bank 2 would push 5.0 x 0.866 + 0.5 = 4.83 g
## into the seat, past 4.5 less 0.05 of room, so bank 1, which leaves
## 3.83 g. A type with no banks, the wild mouse, never leans.
func test_how_steeply_a_curve_is_leaned_by_hand() -> void:
	var lib: DefLibrary = Fx.library()
	var looping: RideDef = lib.ride("looping_coaster")
	assert_eq(TrackEngineer._lean_level(looping, 2.74, 2), 2)
	assert_eq(TrackEngineer._lean_level(looping, 2.74, 1), 1, "room for one straight a side")
	assert_eq(TrackEngineer._lean_level(looping, 2.74, 0), 0, "no room")
	assert_eq(TrackEngineer._lean_level(looping, 1.05, 2), 1)
	assert_eq(TrackEngineer._lean_level(looping, 0.55, 2), 0)
	assert_eq(TrackEngineer._lean_level(looping, 5.0, 2), 1)
	assert_eq(TrackEngineer._lean_level(lib.ride("wild_mouse"), 2.74, 2), 0)


## The looping coaster with its chain taken off rolls back on its climb.
## On a library where it has no leaning curves (test_track_lean_curves.gd
## has the swap it makes first where it has them), the engineer puts the
## chain back on the climb and the test passes, but the medium curve at the
## foot of the 11 m drop throws riders 2.74 g
## sideways (averaged), so the ride suits no guest at all. With two plain
## straights on each side the curve leans 60 degrees (bank 2, worked out in
## the test above), in the tiles it had: the straights become the pieces
## that roll the track in and out. The test on the copy passes and the ride
## suits far more than the fair share (15 % for this type: its best ready
## design suits 39 %). The card's numbers are the real test's, the price is
## what is paid, and Undo puts every piece and cent back.
func test_after_a_pass_the_engineer_leans_a_curve_that_throws_riders_sideways() -> void:
	var p: Park = _park_without_leaning("looping_coaster", 96)
	p.finance.add(p, "L01", 100000000)
	var ids: Array = ["straight"] + Fx.hill(3) + ["straight", "straight", "curve_medium_r", "straight", "straight", "straight"]
	var r: Ride = Fx.layout(p, 30, 40, 0, ids, true, true, "looping_coaster")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	assert_eq([r.track.segments[12].piece, r.track.segments[14].piece, r.track.segments[16].piece], ["straight", "curve_medium_r", "straight"])
	for i: int in range(1, r.track.segments.size()):
		if r.track.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, i, "", 0)).ok)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain: " + r.test_fail)
	var before: PackedStringArray = _pieces(r)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var whats: PackedStringArray = PackedStringArray()
	for c: Dictionary in e.plan["changes"]:
		whats.append(str(c["what"]))
	assert_eq(whats, PackedStringArray(["chain", "lean"]), "\n".join(e.trace))
	assert_eq(str(e.plan["changes"][1]["words"]), "Lean the curve on piece 15 into the turn.")
	assert_true(e.trace.has("suits 0%"), "the first pass suits nobody")
	var after: Dictionary = e.plan["after"]
	assert_true(int(after["suits"]) >= TrackEngineer.fair_share(p, r.def), "suits the fair share now: %s" % after)
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(e.plan["command"])
	assert_true(res.ok, "the plan runs: " + res.error)
	if not res.ok:
		return
	assert_eq(cash - p.finance.cash, int(e.plan["cost"]), "paid what the card said")
	var leaned: PackedStringArray = _pieces(r).slice(12, 17)
	assert_eq(leaned, PackedStringArray(["bank_0_r1", "bank_r1_r2", "curve_medium_r_b2", "bank_r2_r1", "bank_r1_0"]), "the curve leaned in its tiles")
	assert_eq(_pieces(r).size(), before.size(), "no piece more or less")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the real test passes: " + r.test_fail)
	assert_eq({"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": p.rides.suits_percent(r)}, after, "the card said what the test found")
	var back: CommandResult = p.execute(res.inverse[0])
	assert_true(back.ok, "undo: " + back.error)
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(_pieces(r), before, "every piece back")


## A wild mouse cannot lean (its type has no banked track), so after the
## chain and faster trims make it pass, the engineer tries trims before
## the small curve at the foot of its drop, which throws riders 3.7 g
## sideways, and before the hard curves after it on Close's way home (at
## 3.5 g on piece 21) that have a straight before them. Flat, the push grows
## with v^2, so to take the curve at 1.2 g the train must come at
## v x sqrt(1.2 / 3.71): from 13.2 m/s, 13.2 x 0.569 = 7.5 m/s (7.4 from the
## unrounded numbers). Brakes take v^2 down by 2 x 5 m/s^2 x 4 m = 40 a
## straight, and 13.2^2 - 7.4^2 = 119, so three straights. The slowed train
## then rolls back on a climb of the way home, which has no chain. So the
## engineer tries the changes listed for that fault with the trims on: the
## chain on that climb carries it up, the test passes and the ride suits
## 89 % of guests, far past its fair share. The card says what the real
## test finds. Which pieces the way home has is Close's choice, so the
## climb is found from the trace.
func test_trims_before_a_curve_then_the_chain_on_the_climb_they_slow_it_for() -> void:
	var p: Park = Fx.park(96)
	p.finance.add(p, "L01", 100000000)
	var ids: Array = ["straight"] + Fx.hill(2) + ["straight", "straight", "straight", "curve_small_r", "straight", "straight"]
	var r: Ride = Fx.layout(p, 30, 40, 0, ids, true, true, "wild_mouse")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	for i: int in range(1, r.track.segments.size()):
		if r.track.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, i, "", 0)).ok)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain: " + r.test_fail)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var line: String = ""
	for t: String in e.trace:
		if t.begins_with("trims: piece 14 "):
			line = t
			break
	assert_ne(line, "", "trims looked at for the curve on piece 14:\n" + "\n".join(e.trace))
	if line != "":
		# "trims: piece 14 at 3.71 g, 13.2 m/s, set 7.4 on 3"
		var force: float = float(line.get_slice(" at ", 1).get_slice(" g", 0))
		var came: float = float(line.get_slice("g, ", 1).get_slice(" m/s", 0))
		var set_to: float = float(line.get_slice("set ", 1).get_slice(" on", 0))
		var count: int = int(line.get_slice(" on ", 1))
		assert_near(set_to, came * sqrt(1.2 / force), 0.15, "the speed for 1.2 g: " + line)
		assert_eq(count, ceili((came * came - set_to * set_to) / 40.0 - 0.05), "as many straights as that takes: " + line)
	# The trims for the curves from piece 14 on, the test with them, where
	# the train rolled back ("test n: 2:<segment>:..." for ROLLED_BACK), and
	# the chain on that climb with the trims on.
	# Up to three curves are named ("the curves on pieces 14 and 21"), more
	# are counted ("4 curves"). The first brakes go on piece 13 either way.
	var k: int = -1
	for i: int in e.trace.size():
		var t: String = e.trace[i]
		if t.begins_with("try: Add brakes before the curves on pieces 14 and 21") or t.begins_with("try: Add brakes before the curves on pieces 14, 21") or (t.begins_with("try: Add brakes before ") and t.contains(" curves, to slow")):
			k = i
			break
	assert_true(k >= 0 and e.trace[k].ends_with(", to slow the train for them. (piece 13)"), "tried:\n" + "\n".join(e.trace))
	var back: int = -1
	for i: int in range(maxi(k, 0), e.trace.size()):
		if e.trace[i].contains(": 2:") and e.trace[i].begins_with("test "):
			back = int(e.trace[i].get_slice(": 2:", 1).get_slice(":", 0))
			break
	assert_true(back > 21, "then the train rolls back on a climb of the way home:\n" + "\n".join(e.trace))
	assert_true(e.trace.has("try: Put the chain lift on this climb, to carry the train over the top. (piece %d)" % (back + 1)), "then with the chain on the climb they slow it for")
	var whats: PackedStringArray = PackedStringArray()
	for c: Dictionary in e.plan["changes"]:
		whats.append(str(c["what"]))
	assert_eq(whats, PackedStringArray(["chain", "trim_speed", "curve_brakes", "chain"]), "\n".join(e.trace))
	assert_eq(int(e.plan["changes"][3]["segment"]), back, "the chain on the climb it rolled back on")
	assert_true(int(e.plan["after"]["suits"]) >= TrackEngineer.fair_share(p, r.def), "suits the fair share now: %s" % e.plan["after"])
	assert_true(p.execute(e.plan["command"]).ok)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, r.test_fail)
	assert_eq({"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": p.rides.suits_percent(r)}, e.plan["after"], "told honestly")


## The bobsled design with its trims set to 1 m/s stalls after them, on a
## library where the type has no leaning curves (where it has them, the
## engineer swaps the flat curves after the trims for leaning ones first,
## and the ride suits 78 %). The engineer lets them through as fast as the train came (9.5 m/s) and the
## test passes, suiting 35 % of guests, past the fair share. But the flat
## curve on piece 48 still throws riders past 1.4 g sideways, so it goes
## on: the trims are probed back down to the speed that takes that curve at
## 1.2 g. Flat, the push grows with v^2, so the train must come onto the
## curve at v x sqrt(1.2 / force), and what it gains from the trims to the
## curve (v^2 there less v^2 just after them) comes off: set^2 = target^2 -
## (came^2 - after^2). From the trace numbers (about 8.7 m/s at 1.63 g),
## 8.7 x 0.858 = 7.5 m/s at the curve, so the trims are set near 8.3 m/s.
## The ride then suits far more guests. The card's words say what the
## ride's own track gets: its trims were at 1 m/s, so they are raised.
func test_after_a_pass_the_engineer_takes_back_trim_speed_the_ride_does_not_need() -> void:
	var got: Array = _placed("bobsled_coaster_frost_flume", _park_without_leaning("bobsled_coaster", 128, 12))
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	for i: int in range(1, r.track.segments.size()):
		if r.track.segments[i].flags & TrackSegment.FLAG_BRAKE != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, i, "brake", 10)).ok)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "the trims at 1 m/s stall it: " + r.test_fail)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var fair: int = TrackEngineer.fair_share(p, r.def)
	var first: int = -1
	var line: String = ""
	for t: String in e.trace:
		if first < 0 and t.begins_with("suits "):
			first = int(t.trim_prefix("suits ").get_slice("%", 0))
		if line == "" and t.begins_with("lower trims: "):
			line = t
	assert_true(first >= fair, "the first pass suits the fair share already: %d of %d" % [first, fair])
	assert_ne(line, "", "the trims looked at again:\n" + "\n".join(e.trace))
	if line != "":
		# "lower trims: pieces 44 to 44 at 9.5, for 8.3 (piece 48 at 1.63 g, 8.7 m/s, 7.9 m/s after them)"
		var to: float = float(line.get_slice(", for ", 1).get_slice(" (", 0))
		var force: float = float(line.get_slice(" at ", 2).get_slice(" g", 0))
		var came: float = float(line.get_slice(" g, ", 1).get_slice(" m/s", 0))
		var after_them: float = float(line.get_slice(" m/s, ", 1).get_slice(" m/s", 0))
		var target: float = came * sqrt(1.2 / force)
		assert_near(to, sqrt(target * target - (came * came - after_them * after_them)), 0.2, "the speed for 1.2 g at the curve: " + line)
		var whats: PackedStringArray = PackedStringArray()
		for c: Dictionary in e.plan["changes"]:
			whats.append(str(c["what"]))
		assert_eq(whats, PackedStringArray(["trim_lower"]), "\n".join(e.trace))
		assert_eq(str(e.plan["changes"][0]["words"]), "Raise the brakes' speed to %s m/s." % TrackEngineer._tenths(roundi(to * 10.0)), "said as the track's own trims go")
	assert_true(int(e.plan["after"]["suits"]) > first, "suits more than the first pass: %s" % e.plan["after"])
	assert_true(p.execute(e.plan["command"]).ok)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, r.test_fail)
	assert_eq({"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": p.rides.suits_percent(r)}, e.plan["after"], "told honestly")


## The hyper coaster design with no trims comes into the station too fast.
## With brakes before the station it passes, but its hills throw riders out
## of their seats at about -3.3 g, past the -1 g limit, and it suits nobody.
## So the engineer puts trims where the train is too fast though the test
## does not need them: on the nearest free straights before those hills,
## set to the speed at which the seat pushes TRIM_DOWN_TO there. Over a hill
## the seat pushes with 1 g less v^2 / r, so that speed is the speed the
## train came at times sqrt((1 - -0.5) / (1 - force)), less what it gains
## from the trims to the hill: from 24.5 m/s at -3.33 g, 24.5 x sqrt(1.5 /
## 4.33) = 14.4 m/s at the hill. The ride then suits the fair share again.
func test_trims_where_the_train_is_too_fast_over_a_hill() -> void:
	var got: Array = _placed("hyper_coaster_cloud_nine_express")
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	for i: int in range(1, r.track.segments.size()):
		if r.track.segments[i].flags & TrackSegment.FLAG_BRAKE != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, i, "", 0)).ok)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no trims: " + r.test_fail)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var line: String = ""
	for t: String in e.trace:
		if t.contains(" g down, ") and t.begins_with("trims: piece "):
			line = t
			break
	assert_ne(line, "", "trims looked at for a hill:\n" + "\n".join(e.trace))
	if line != "":
		# "trims: piece 52 at -3.33 g down, 24.5 m/s, set 16.3 on 3 further back"
		var force: float = float(line.get_slice(" at ", 1).get_slice(" g", 0))
		var came: float = float(line.get_slice("down, ", 1).get_slice(" m/s", 0))
		assert_true(force < TrackRatings.G_DOWN_LIMIT, "past the limit: " + line)
		var target: float = came * sqrt((1.0 - TrackEngineer.TRIM_DOWN_TO) / (1.0 - force))
		assert_true(target < came, "slower over the hill: %.1f m/s" % target)
	var whats: PackedStringArray = PackedStringArray()
	for c: Dictionary in e.plan["changes"]:
		whats.append(str(c["what"]))
	assert_true(whats.has("curve_brakes"), "trims before the hills: %s\n%s" % [whats, "\n".join(e.trace)])
	assert_true(int(e.plan["after"]["suits"]) >= TrackEngineer.fair_share(p, r.def), "suits the fair share: %s" % e.plan["after"])
	assert_true(p.execute(e.plan["command"]).ok)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, r.test_fail)
	assert_eq({"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": p.rides.suits_percent(r)}, e.plan["after"], "told honestly")


## What a plan's command is as long as, as TrackArea counts it: at most
## MAX_BATCH (64) steps in the change, and in its undo. A lean of five
## pieces is a cut and five builds, 6 steps, but its undo puts each of the
## five back and takes each new one out, 10 steps. A chain and two trims
## are 3 steps, undone by 3.
func test_a_plan_is_as_long_as_its_steps_or_its_undo() -> void:
	var lean: Array = [TrackArea.track_cut(1, 12, 16)]
	for id: String in ["bank_0_r1", "bank_r1_r2", "curve_medium_r_b2", "bank_r2_r1", "bank_r1_0"]:
		lean.append(TrackArea.track_build(1, true, id))
	assert_eq(TrackEngineer._size(lean), 10)
	var small: Array = [TrackArea.track_modify(1, 3, "lift", 0), TrackArea.track_modify(1, 9, "brake", 74), TrackArea.track_modify(1, 10, "brake", 74)]
	assert_eq(TrackEngineer._size(small), 3)


## A coaster with 36 flat small curves, all past 1 g sideways: off a 9 m
## drop the train takes the first at 13.3 m/s and 3.8 g, and slows through
## them to 7.7 m/s and 1.25 g at the last. With its chain taken off it rolls
## back on the climb. The engineer puts the chain back, 1 step, and the
## test passes, but the ride suits nobody. Then it swaps flat curves for
## leaning ones, each a cut and a build, and undone by 2 steps. One command
## takes at most 64 steps, so there is room for (64 - 1) / 2 = 31 swaps,
## the hardest first: the 31 fastest curves, all but the last five. The
## plan is 1 + 2 x 31 = 63 steps. The test on the copy passes and the ride
## suits far more than its fair share. The plan runs, the real test says
## what the card did, and Undo puts every piece and cent back.
func test_a_swap_of_many_curves_fits_in_one_command() -> void:
	var p: Park = Fx.park(128)
	var wiggle: Array = []
	for k: int in 4:
		wiggle.append_array(["curve_small_l", "curve_small_r", "curve_small_r", "curve_small_l"])
	var ids: Array = ["straight"] + Fx.hill(2) + ["straight"] + wiggle + ["curve_small_l", "curve_small_r", "curve_small_r", "curve_small_l"]
	ids.append_array(["curve_large_r", "straight", "straight", "curve_large_r"])
	ids.append_array(wiggle)
	ids.append_array(Fx.times("straight", 4))
	var r: Ride = Fx.layout(p, 20, 60, 0, ids, true, true, "looping_coaster")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	_no_chain(p, r)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain: " + r.test_fail)
	var before: PackedStringArray = _pieces(r)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	# After the first pass, a line a curve: "leaning curve: piece 12 at 3.80
	# g, 13.3 m/s, lean 2", as [force in hundredths, piece].
	var hard: Array[Vector2i] = []
	for t: String in e.trace:
		if t.begins_with("leaning curve: room for "):
			break
		if t.begins_with("leaning curve: piece ") and not t.ends_with("lean 0"):
			hard.append(Vector2i(roundi(float(t.get_slice(" at ", 1).get_slice(" g", 0)) * 100.0), int(t.get_slice(" piece ", 1).get_slice(" at", 0))))
	assert_true(hard.size() >= 36, "36 hard flat curves or more: %d\n%s" % [hard.size(), "\n".join(e.trace)])
	assert_true(e.trace.has("leaning curve: room for 31 of %d" % hard.size()), "room for 31:\n" + "\n".join(e.trace))
	var whats: PackedStringArray = PackedStringArray()
	for c: Dictionary in e.plan["changes"]:
		whats.append(str(c["what"]))
	assert_eq(whats, PackedStringArray(["chain", "lean_curve"]), "\n".join(e.trace))
	var steps: Array = e.plan["command"]["steps"]
	assert_eq(steps.size(), 63, "1 + 2 x 31 steps")
	assert_eq(TrackEngineer._size(steps), 63, "and as many in the undo")
	# The 31 hardest, by the force in the trace.
	hard.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return x.x > y.x or (x.x == y.x and x.y < y.y))
	var swapped: PackedInt32Array = PackedInt32Array()
	for st: Dictionary in steps:
		if str(st["type"]) == "track_cut":
			swapped.append(int(st["from"]) + 1)
	assert_eq(swapped.size(), 31)
	for k: int in 31:
		assert_true(swapped.has(hard[k].y), "the curve on piece %d is one of the 31 hardest" % hard[k].y)
	assert_true(int(e.plan["after"]["suits"]) >= TrackEngineer.fair_share(p, r.def), "suits the fair share now: %s" % e.plan["after"])
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(e.plan["command"])
	assert_true(res.ok, "the park takes the plan: " + res.error)
	if not res.ok:
		return
	assert_eq(cash - p.finance.cash, int(e.plan["cost"]), "paid what the card said")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the real test passes: " + r.test_fail)
	assert_eq({"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": p.rides.suits_percent(r)}, e.plan["after"], "the card said what the test found")
	assert_eq((res.inverse[0]["steps"] as Array).size(), 63, "an undo of 63 steps")
	var back: CommandResult = p.execute(res.inverse[0])
	assert_true(back.ok, "undo: " + back.error)
	assert_eq(_pieces(r), before, "every piece back")
	assert_eq(p.finance.cash, cash, "every cent back")


## Case 185 of the beginner set, piece for piece: a backwards coaster whose
## builder forgot the chain. A climb of six pieces, a helix up, a roll and a
## helix down, three straights, a small flat curve on piece 26, then Close's
## way home of level leaning curves. The train rolls back on the climb; with
## the chain on its foot the test passes, but the small curve throws riders
## sideways at about 4.4 g, so the ride suits nobody. Trims before it: flat,
## the push grows with v^2, so to take it at 1.2 g the train must come at
## v x sqrt(1.2 / force): 14.3 x sqrt(1.2 / 4.36) = 14.3 x 0.525 = 7.5 m/s
## (7.4 from the unrounded numbers). That slow, friction and drag stop the
## train on the level way home, on piece 35. The walk the engineer runs with
## the trims on (TrackRide.walk_from, the physics of the test) finds that
## before any test, and the real test with the chain and the trims alone
## stops there too. A block brake on a straight before it pushes the train
## along the level after it with its drive tyres, at up to 4 m/s
## (TrackRide.CARRY_MAX), so it goes with the trims in the same change and
## no test is lost to the stop. The real test then passes and the ride
## suits its fair share. The card says what the real test finds.
func test_trims_that_stop_the_train_on_the_level_bring_a_block_brake() -> void:
	var ids: Array = ["slope_0_1"] + Fx.times("slope_1_1", 4) + ["slope_1_0", "straight", "straight", "slope_0_m1"] + Fx.times("slope_m1_m1", 4)
	ids.append_array(["slope_m1_0", "bank_0_r1", "helix_large_r_up_b1", "bank_r1_0", "inline_roll_l", "bank_0_l1", "helix_large_l_down_b1", "bank_l1_0",
		"straight", "straight", "straight", "curve_small_r", "curve_large_l", "lean_curve_large_r_b2", "lean_curve_large_r_b1", "lean_curve_large_r_b1",
		"lean_curve_large_l_b2", "straight", "lean_curve_medium_r_b2", "lean_curve_medium_l_b2", "lean_curve_large_r_b2", "lean_curve_large_l_b2",
		"lean_curve_large_r_b1", "lean_curve_medium_l_b2", "straight", "lean_curve_small_r_b2", "lean_curve_small_r_b2", "straight"])
	var p: Park = Fx.park(160, 12)
	p.finance.add(p, "L01", 100000000)
	var r: Ride = Fx.layout(p, 80, 80, 12, ids, false, true, "backwards_coaster")
	assert_not_null(r, "built")
	if r == null:
		return
	assert_true(r.track.is_circuit_complete(), "the pieces close the circuit")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain: " + r.test_fail)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var whats: PackedStringArray = PackedStringArray()
	for c: Dictionary in e.plan["changes"]:
		whats.append(str(c["what"]))
	assert_eq(whats, PackedStringArray(["chain", "curve_brakes", "block_added"]), "\n".join(e.trace))
	if whats.size() != 3:
		return
	var line: String = ""
	var stop_line: String = ""
	for t: String in e.trace:
		if line == "" and t.begins_with("trims: piece 26 at "):
			line = t
		if stop_line == "" and t.ends_with(" pushes it on"):
			stop_line = t
	assert_ne(line, "", "trims looked at for the curve on piece 26:\n" + "\n".join(e.trace))
	assert_ne(stop_line, "", "the walk found the stop:\n" + "\n".join(e.trace))
	if line == "" or stop_line == "":
		return
	# "trims: piece 26 at 4.36 g, 14.3 m/s, set 7.4 on 3"
	var force: float = float(line.get_slice(" at ", 1).get_slice(" g", 0))
	var came: float = float(line.get_slice("g, ", 1).get_slice(" m/s", 0))
	var set_to: float = float(line.get_slice("set ", 1).get_slice(" on", 0))
	assert_near(set_to, came * sqrt(1.2 / force), 0.15, "the speed for 1.2 g: " + line)
	# "trims: at 7.4 the train stops on piece 35: a block brake on piece 32 pushes it on"
	assert_true(stop_line.begins_with("trims: at %s the train stops on piece " % TrackEngineer._tenths(roundi(set_to * 10.0))), "at the trims' speed: " + stop_line)
	var stop: int = int(stop_line.get_slice("stops on piece ", 1).get_slice(":", 0)) - 1
	var block: int = int(stop_line.get_slice("block brake on piece ", 1).get_slice(" ", 0)) - 1
	assert_true(block > 25 and block < stop, "after the curve, before the stop: " + stop_line)
	assert_eq(r.track.segments[block].piece, "straight", "on a straight")
	assert_eq(int(e.plan["changes"][2]["segment"]), block, "the block brake the walk chose")
	assert_eq(str(e.plan["changes"][2]["words"]), "Add a block brake on piece %d, to push the train on." % (block + 1))
	# The same track with the chain and the trims alone: the real test stops
	# where the walk said.
	var p2: Park = Fx.park(160, 12)
	p2.finance.add(p2, "L01", 100000000)
	var r2: Ride = Fx.layout(p2, 80, 80, 12, ids, false, true, "backwards_coaster")
	assert_not_null(r2, "built again")
	if r2 == null:
		return
	for st: Dictionary in e.plan["command"]["steps"]:
		if str(st.get("modifier", "")) == "block":
			continue
		var step: Dictionary = st.duplicate()
		step["ride"] = r2.id
		var done: CommandResult = p2.execute(step)
		assert_true(done.ok, "%s: %s" % [step, done.error])
	Fx.run_test(p2, r2.id)
	assert_eq(r2.track.test_state, TrackRide.TestState.FAILED, "the trims alone stop it: " + r2.test_fail)
	assert_eq(r2.track.fail_hazard, TrackRide.Hazard.STALLED, "it stalls")
	assert_eq(r2.track.hazard_segment, stop, "where the walk said")
	# The plan itself.
	assert_true(int(e.plan["after"]["suits"]) >= TrackEngineer.fair_share(p, r.def), "suits the fair share: %s" % e.plan["after"])
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(e.plan["command"])
	assert_true(res.ok, "the plan runs: " + res.error)
	if not res.ok:
		return
	assert_eq(cash - p.finance.cash, int(e.plan["cost"]), "paid what the plan said")
	assert_true(r.track.segments[block].flags & TrackSegment.FLAG_BLOCK != 0, "the block brake is on")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, r.test_fail)
	assert_eq({"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": p.rides.suits_percent(r)}, e.plan["after"], "told honestly")


## A looping coaster with no chain on its first climb, on a library where
## the type has no leaning curves. After the drop, three straights, a medium
## flat curve on piece 14, and at its end at once a medium helix up, 4 m
## (TrackCatalog.HELIX_RISE), then Close's way home. With the chain on the
## climb the test passes, but the curve throws riders sideways at about
## 2.2 g, and with no room at its end to roll into a bank it cannot be
## banked. Trims before it: flat, the push grows with v^2, so to take it at
## 1.2 g the train must come at 13.2 x sqrt(1.2 / 2.24) = 13.2 x 0.732 =
## 9.7 m/s (9.6 from the unrounded numbers). But at 9.6 m/s the train
## carries v^2 / 2g = 92 / 19.6 = 4.7 m of height, and friction and drag on
## the curve and up the helix take more than the 0.7 m to spare: the walk
## with the trims on (TrackRide.walk_from) stops it at the helix's top. No
## chain fits a helix, so no mend after a test could carry the train up.
## The engineer sets the trims faster instead, to the slowest speed, found
## to within 0.5 m/s, at which the walk gets over. That is more than
## sqrt(2 x 9.81 x 4) = 8.9 m/s, what 4 m takes with nothing lost on the
## way. The real tests agree: with trims at 9.6 m/s the train rolls back
## from the helix's top, and at the engineer's speed it gets over. The ride
## then suits its fair share, and the card says what the real test finds.
func test_trims_before_a_helix_up_are_set_so_the_train_gets_over_it() -> void:
	var ids: Array = ["straight"] + Fx.hill(2) + ["straight", "straight", "straight", "curve_medium_r", "bank_0_l1", "helix_medium_l_up_b1", "bank_l1_0"]
	var p: Park = _park_without_leaning("looping_coaster", 128)
	var r: Ride = Fx.layout(p, 30, 40, 0, ids, true, true, "looping_coaster")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	# The chain off the first climb only: Close's way home keeps its own.
	for i: int in range(1, 13):
		if r.track.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, i, "", 0)).ok, "chain off piece %d" % (i + 1))
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain: " + r.test_fail)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	# "trims: piece 14 at 2.24 g, 13.2 m/s, set 9.6 on 3", then
	# "trims: at 9.6 the train stops on piece 17", then
	# "trims: piece 14 set 11.5 on 2, so the train gets home".
	var k: int = -1
	for i: int in e.trace.size():
		if e.trace[i].begins_with("trims: piece 14 at "):
			k = i
			break
	assert_true(k >= 0 and k + 2 < e.trace.size(), "trims looked at for the curve on piece 14:\n" + "\n".join(e.trace))
	if k < 0 or k + 2 >= e.trace.size():
		return
	var line: String = e.trace[k]
	var force: float = float(line.get_slice(" at ", 1).get_slice(" g", 0))
	var came: float = float(line.get_slice("g, ", 1).get_slice(" m/s", 0))
	var cure: float = float(line.get_slice("set ", 1).get_slice(" on", 0))
	assert_near(cure, came * sqrt(1.2 / force), 0.15, "the speed for 1.2 g: " + line)
	var cure_words: String = TrackEngineer._tenths(roundi(cure * 10.0))
	assert_true(e.trace[k + 1].begins_with("trims: at %s the train stops on piece " % cure_words), "the walk stops it: " + e.trace[k + 1])
	var stop: int = int(e.trace[k + 1].get_slice("stops on piece ", 1)) - 1
	assert_true(stop >= 0 and stop < r.track.segments.size(), "a piece: " + e.trace[k + 1])
	if stop < 0 or stop >= r.track.segments.size():
		return
	assert_true(["helix_medium_l_up_b1", "bank_l1_0"].has(r.track.segments[stop].piece), "at the helix's top: " + r.track.segments[stop].piece)
	assert_false(TrackBuilder.modifier_fits(r.def, TrackCatalog.piece("helix_medium_l_up_b1"), true, "lift"), "no chain fits a helix")
	assert_eq(e._chain_piece(r.track, stop), -1, "so no chain could carry the train up there")
	assert_true(e.trace[k + 2].begins_with("trims: piece 14 set ") and e.trace[k + 2].ends_with(", so the train gets home"), "set faster: " + e.trace[k + 2])
	var faster: float = float(e.trace[k + 2].get_slice(" set ", 1).get_slice(" on", 0))
	assert_true(faster > sqrt(2.0 * 9.81 * 4.0) and faster < came, "more than 4 m takes, less than it came at: %.1f m/s" % faster)
	var said: String = "Add brakes before the curve on piece 14, set to %s m/s." % TrackEngineer._tenths(roundi(faster * 10.0))
	var whats: PackedStringArray = PackedStringArray()
	var words: PackedStringArray = PackedStringArray()
	for c: Dictionary in e.plan["changes"]:
		whats.append(str(c["what"]))
		words.append(str(c["words"]))
	assert_eq(whats[0], "chain", "the chain on the climb first: %s" % whats)
	assert_true(words.has(said), "the trims at that speed in the plan: %s" % words)
	# The same track with the chain as built and trims on the three
	# straights: at the speed for 1.2 g the real test rolls the train back
	# where the walk stopped it, and at the engineer's speed it gets over.
	var p2: Park = _park_without_leaning("looping_coaster", 128)
	var r2: Ride = Fx.layout(p2, 30, 40, 0, ids, true, true, "looping_coaster")
	assert_not_null(r2, "built again")
	if r2 == null:
		return
	for tenths: int in [roundi(cure * 10.0), roundi(faster * 10.0)]:
		for i: int in [10, 11, 12]:
			assert_eq(r2.track.segments[i].piece, "straight")
			assert_true(p2.execute(TrackArea.track_modify(r2.id, i, "brake", tenths)).ok, "trims on piece %d" % (i + 1))
		Fx.run_test(p2, r2.id)
		if tenths == roundi(cure * 10.0):
			assert_eq(r2.track.test_state, TrackRide.TestState.FAILED, "at %s m/s it does not get over: %s" % [TrackEngineer._tenths(tenths), r2.test_fail])
			assert_true(r2.track.fail_hazard == TrackRide.Hazard.ROLLED_BACK or r2.track.fail_hazard == TrackRide.Hazard.STALLED, "it stops: %d" % r2.track.fail_hazard)
			assert_eq(r2.track.hazard_segment, stop, "where the walk said")
		else:
			assert_eq(r2.track.test_state, TrackRide.TestState.PASSED, "at %s m/s it gets over: %s" % [TrackEngineer._tenths(tenths), r2.test_fail])
	# The plan itself.
	assert_true(int(e.plan["after"]["suits"]) >= TrackEngineer.fair_share(p, r.def), "suits the fair share: %s" % e.plan["after"])
	assert_true(p.execute(e.plan["command"]).ok, "the plan runs")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, r.test_fail)
	assert_eq({"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": p.rides.suits_percent(r)}, e.plan["after"], "told honestly")
