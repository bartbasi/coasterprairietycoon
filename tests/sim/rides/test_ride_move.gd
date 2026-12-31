# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Moving a whole ride (RideMove, DESIGN 9.3): one command, one undo that
## brings the park back exactly, the same ride with the same test, and every
## rule of building at the new place.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"
const SHUTTLE: String = "twin_spike_double_needle"
const Z: int = 12
const AT: Vector2i = Vector2i(40, 40)
## Out from the first station, a U turn, a platform: two stations.
const TWO: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]


## A flat owned park at Z with money.
func _park() -> Park:
	return Fx.park(96, Z)


## A ready made coaster placed at tile, facing rot, at height z. null after a fail.
func _coaster(p: Park, design_id: String, tile: Vector2i, rot: int, z: int = Z) -> Ride:
	var d: TrackDesign = p.defs.designs[design_id]
	var res: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), tile.x, tile.y, z, rot))
	if not res.ok:
		fail("setup: %s at %s rot %d: %s %s" % [design_id, tile, rot, res.error, res.data])
		return null
	return p.rides.ride(int(res.data["id"]))


func _move(r: Ride, tile: Vector2i, z: int, rot: int) -> Dictionary:
	return RideMove.ride_move(r.id, tile.x, tile.y, z, rot)


## The park's state hash with the track version counts left out: a move goes
## on counting even when it is undone (RideMove). With money false, the
## ledger is left out too (its entries count every payment, so a payment and
## its refund leave a mark); the tests check the cash on its own.
func _same(p: Park, money: bool = true) -> String:
	var d: Dictionary = SaveStore.park_to_dict(p)
	if not money:
		d.erase("finance")
	for item: Variant in (d["rides"] as Dictionary)["rides"]:
		var rd: Dictionary = item
		rd.erase("track_version")
		if rd.get("track") is Dictionary:
			(rd["track"] as Dictionary).erase("version")
	return JSON.stringify(d, "", true, true).sha256_text()


func _elements(p: Park, ride_id: int) -> Array:
	var out: Array = []
	for y: int in p.world.height:
		for x: int in p.world.width:
			for e: Dictionary in p.world.elements_at(Vector2i(x, y)):
				if int(e["id"]) == ride_id and (int(e["kind"]) == World.EL_TRACK or int(e["kind"]) == World.EL_RIDE):
					out.append([x, y, e["kind"], e["from"], e["to"]])
	return out


func test_a_move_and_its_undo_give_the_same_park() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p, HOPPER, AT, 1)
	if r == null:
		return
	assert_true(r.entrance.x >= 0 and r.exit.x >= 0, "the design's gates are placed")
	var start: String = _same(p)
	var cash: int = p.finance.cash
	var elements: Array = _elements(p, r.id)
	var check: CommandResult = p.check(_move(r, AT + Vector2i(-20, 6), Z, 1))
	assert_true(check.ok, "fits: %s %s" % [check.error, check.data])
	assert_eq(check.cost, 0, "never opened, same ground: free")
	assert_eq(int(check.data["fee"]), 0)
	assert_eq((check.data["gates"] as Array).size(), 2, "both gates come along")
	var moved: CommandResult = p.execute(_move(r, AT + Vector2i(-20, 6), Z, 1))
	assert_true(moved.ok, "moved")
	assert_eq(r.track.station_tile, AT + Vector2i(-20, 6))
	assert_eq(r.tile, AT + Vector2i(-20, 6))
	assert_ne(_same(p), start, "it is somewhere else")
	assert_eq(p.finance.cash, cash)
	assert_ne(_elements(p, r.id), elements, "its boxes moved")
	assert_eq(p.rides.ride(r.id), r, "the same ride")
	assert_eq(moved.inverse.size(), 1)
	var back: CommandResult = p.execute(moved.inverse[0])
	assert_true(back.ok, "undone: %s %s" % [back.error, back.data])
	assert_eq(_same(p), start, "the park as it was")
	assert_eq(_elements(p, r.id), elements, "every box back")
	assert_eq(p.finance.cash, cash)
	# The undo of the undo moves it again.
	var again: CommandResult = p.execute(back.inverse[0])
	assert_true(again.ok, "redone: %s" % again.error)
	assert_eq(r.track.station_tile, AT + Vector2i(-20, 6))


func test_four_quarter_turns_give_the_start() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p, HOPPER, AT, 0)
	if r == null:
		return
	var start: String = _same(p)
	var elements: Array = _elements(p, r.id)
	var gates: Array = [r.entrance, r.exit]
	for k: int in range(1, 5):
		var res: CommandResult = p.execute(_move(r, AT, Z, k % 4))
		assert_true(res.ok, "turn %d: %s %s" % [k, res.error, res.data])
		assert_eq(r.track.station_dir, k % 4)
		if k < 4:
			assert_eq(r.entrance, AT + TrackDesign.turn(gates[0] - AT, k), "the entrance turns with the station")
			assert_eq(r.exit, AT + TrackDesign.turn(gates[1] - AT, k), "and the exit")
	assert_eq(_same(p), start, "four quarter turns: the park as it was")
	assert_eq(_elements(p, r.id), elements)


func test_the_test_stays_and_a_new_lap_measures_the_same() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p, HOPPER, AT, 1)
	if r == null:
		return
	assert_true(p.rides.test_now(p, r, StartingPark.TEST_TICKS), "first test: %s" % r.test_fail)
	var m0: RideMeasurements = r.track.measurements
	var e0: Array = [r.track.excitement, r.track.intensity, r.track.nausea, r.excitement]
	var res: CommandResult = p.execute(_move(r, Vector2i(30, 60), Z + 5, 3))
	assert_true(res.ok, "moved: %s %s" % [res.error, res.data])
	for k: int in 3:
		p.tick()
	assert_false(r.needs_test, "no new test needed")
	assert_true(r.track.test_is_current(), "its test is the track's test")
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED)
	assert_eq([r.track.excitement, r.track.intensity, r.track.nausea], e0.slice(0, 3), "ratings kept")
	assert_eq(p.rides.open_problem(p, r) != "needs_test", true, "it may open without a test")
	assert_true(p.rides.test_now(p, r, StartingPark.TEST_TICKS), "second test: %s" % r.test_fail)
	var m1: RideMeasurements = r.track.measurements
	var most: float = 0.0
	for pair: Array in [[m0.top_speed, m1.top_speed], [m0.average_speed, m1.average_speed], [m0.g_vertical_max, m1.g_vertical_max],
			[m0.g_vertical_min, m1.g_vertical_min], [m0.g_lateral, m1.g_lateral], [m0.airtime, m1.airtime], [m0.biggest_drop, m1.biggest_drop],
			[m0.length, m1.length], [m0.lap_time, m1.lap_time], [m0.max_height, m1.max_height]]:
		most = maxf(most, absf(float(pair[0]) - float(pair[1])))
	print("    largest change in a measurement after the move: %.9f" % most)
	assert_true(most < 0.001, "the same speeds and forces")
	assert_eq([r.track.excitement, r.track.intensity, r.track.nausea], e0.slice(0, 3), "the same ratings measured again")
	assert_eq(m0.drops, m1.drops)
	assert_eq(m0.inversions, m1.inversions)


func test_money_fee_supports_and_an_exact_undo() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p, HOPPER, AT, 1)
	if r == null:
		return
	# Raised 2 m on a ride never opened (the gates on plinths): only the
	# taller supports are paid.
	var up: CommandResult = p.check(_move(r, AT, Z + 2, 1))
	assert_true(up.ok, "raised: %s %s" % [up.error, up.data])
	assert_eq(int(up.data["fee"]), 0)
	assert_true(int(up.data["build"]) > 0, "taller supports cost more")
	assert_eq(up.cost, int(up.data["build"]))
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var costs: Array = []
	for seg: TrackSegment in r.track.segments:
		costs.append(seg.cost)
	var raised: CommandResult = p.execute(_move(r, AT, Z + 2, 1))
	assert_eq(cash - p.finance.cash, up.cost, "paid what the check said")
	assert_eq(r.paid, paid + up.cost, "the ride cost that much more")
	var total: int = 0
	for seg: TrackSegment in r.track.segments:
		total += seg.cost
	var before_total: int = 0
	for c: Variant in costs:
		before_total += int(c)
	assert_eq(total - before_total, int(up.data["build"]), "the pieces count at what they cost now")
	# Down again by hand: a ride never opened gets all of it back.
	var down: CommandResult = p.check(_move(r, AT, Z, 1))
	assert_eq(down.refund, up.cost, "full refund for a ride never opened")
	# Opened once: the fee, 10% of what it cost, in whole dollars.
	r.opened_tick = 5
	var fee: int = r.paid / 1000 * 100
	var far: CommandResult = p.check(_move(r, AT + Vector2i(-25, 0), Z + 2, 1))
	assert_true(far.ok, "far: %s %s" % [far.error, far.data])
	assert_eq(int(far.data["fee"]), fee)
	assert_eq(far.cost, fee, "same height: the fee alone")
	var cash1: int = p.finance.cash
	var paid1: int = r.paid
	var went: CommandResult = p.execute(_move(r, AT + Vector2i(-25, 0), Z + 2, 1))
	assert_eq(cash1 - p.finance.cash, fee)
	assert_eq(r.paid, paid1, "the fee is not part of what the ride is worth")
	var undone: CommandResult = p.execute(went.inverse[0])
	assert_true(undone.ok, "undone: %s %s" % [undone.error, undone.data])
	assert_eq(p.finance.cash, cash1, "the fee back")
	assert_true(p.execute(undone.inverse[0]).ok, "redone")
	assert_eq(cash1 - p.finance.cash, fee, "the fee again")
	# Down 2 m on an opened ride: half the supports come back, the fee goes.
	var lower: CommandResult = p.check(_move(r, AT + Vector2i(-25, 0), Z, 1))
	assert_true(lower.ok)
	assert_eq(int(lower.data["build"]), -int(up.data["build"]))
	assert_eq(lower.refund - lower.cost, int(up.data["build"]) / 2 - fee, "half of the supports less the fee")
	# The raise undone: every cent and every piece cost as before.
	assert_true(p.execute(undone.inverse[0].duplicate()).ok == false, "an undo once used is stale")
	var cash2: int = p.finance.cash
	var paid2: int = r.paid
	var lowered: CommandResult = p.execute(_move(r, AT + Vector2i(-25, 0), Z, 1))
	assert_true(lowered.ok)
	assert_true(p.execute(lowered.inverse[0]).ok, "lowering undone")
	assert_eq(p.finance.cash, cash2, "cash as before the lowering")
	assert_eq(r.paid, paid2)
	assert_true(raised.ok)


func test_refusals_name_the_reason() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p, HOPPER, AT, 1)
	if r == null:
		return
	assert_eq(p.check(RideMove.ride_move(999, 10, 10, Z, 0)).error, "unknown_id")
	assert_eq(p.check(RideMove.ride_move(r.id, 10, 10, Z, 4)).error, "bad_value")
	assert_eq(p.check(RideMove.ride_move(r.id, 10, 10, 2000, 0)).error, "bad_value")
	assert_eq(p.check(_move(r, AT, Z, 1)).error, "no_change")
	assert_eq(p.check(_move(r, AT, -1, 1)).error, "too_low")
	assert_eq(p.check(_move(r, AT, World.MAX_HEIGHT + 1, 1)).error, "too_high")
	var off: CommandResult = p.check(_move(r, Vector2i(92, 40), Z, 1))
	assert_eq(off.error, "off_map")
	assert_true(off.data.has("tile") and off.data.has("index"), "names the piece and its tile")
	p.world.set_owned_rect(Rect2i(0, 0, 20, 96), false)
	var unowned: CommandResult = p.check(_move(r, Vector2i(10, 40), Z, 1))
	assert_eq(unowned.error, "not_owned")
	p.world.set_owned_rect(Rect2i(0, 0, 20, 96), true)
	# Something in the way: another ride, named.
	var other: Ride = _coaster(p, HOPPER, Vector2i(40, 70), 1)
	if other == null:
		return
	var hit: CommandResult = p.check(_move(r, Vector2i(40, 70), Z, 1))
	assert_eq(hit.error, "blocked")
	assert_eq(int((hit.data["blocker"] as Dictionary)["id"]), other.id, "the other ride is in the way")
	assert_true(int(hit.data["index"]) >= 0, "the first piece in the way")
	# Ground in the way, then water.
	var tile: Vector2i = Vector2i(20, 20)
	p.world.set_corner(tile.x + 1, tile.y, Z + 6)
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "terrain")
	p.world.set_corner(tile.x + 1, tile.y, Z)
	p.world.set_water(tile + Vector2i(1, 0), Z + 1)
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "water")
	p.world.set_water(tile + Vector2i(1, 0), 0)
	# A fence across the station, then in front of where the entrance goes.
	var fence: CommandResult = p.execute(WorldArea.scenery_place_edge("fence_plain", tile.x + 1, tile.y, 1))
	assert_true(fence.ok, "fence: %s %s" % [fence.error, fence.data])
	var walled: CommandResult = p.check(_move(r, tile, Z, 1))
	assert_eq(walled.error, "blocked", "a wall across the track")
	assert_eq(int((walled.data.get("blocker", {}) as Dictionary).get("kind", -1)), World.EL_SCENERY)
	assert_true(p.execute(fence.inverse[0]).ok, "fence off")
	var door: Vector2i = tile + (r.entrance - AT)
	var front: CommandResult = p.execute(WorldArea.scenery_place_edge("fence_plain", door.x, door.y, r.entrance_dir))
	assert_true(front.ok, "fence in front: %s %s" % [front.error, front.data])
	var shut: CommandResult = p.check(_move(r, tile, Z, 1))
	assert_true(shut.ok, "the ride fits")
	var shut_off: Array = shut.data["gates_off"]
	assert_true(shut_off.size() == 1 and str((shut_off[0] as Dictionary)["error"]) == "wall", "the entrance would open onto the fence: %s" % [shut_off])
	assert_true(p.execute(front.inverse[0]).ok, "fence off")
	# The ride's state.
	r.state = Ride.State.OPEN
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "not_closed")
	r.state = Ride.State.TESTING
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "testing")
	r.state = Ride.State.BROKEN
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "broken")
	r.state = Ride.State.CRASHED
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "crashed")
	r.state = Ride.State.CLOSED
	r.overhaul_until = 100
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "overhaul")
	r.overhaul_until = 0
	r.demolish_pending = true
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "demolishing")
	r.demolish_pending = false
	r.queue = PackedInt32Array([77])
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "not_empty", "someone in line")
	r.queue = PackedInt32Array()
	assert_true(p.check(_move(r, tile, Z, 1)).ok, "all clear again")
	# No money for the fee.
	r.opened_tick = 5
	p.finance.add(p, "L01", -p.finance.cash)
	assert_eq(p.check(_move(r, tile, Z, 1)).error, "no_cash")


func test_an_undo_after_a_change_or_a_ride_is_refused() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p, HOPPER, AT, 1)
	if r == null:
		return
	var first: CommandResult = p.execute(_move(r, AT + Vector2i(-20, 0), Z, 1))
	assert_true(first.ok)
	var second: CommandResult = p.execute(_move(r, AT + Vector2i(-20, 10), Z, 1))
	assert_true(second.ok)
	assert_eq(p.check(first.inverse[0]).error, "changed", "moved again since")
	r.riders_total += 1
	assert_eq(p.check(second.inverse[0]).error, "undo_blocked", "guests rode since")
	r.riders_total -= 1
	assert_true(p.execute(second.inverse[0]).ok)
	# A piece taken off since: the track changed.
	var third: CommandResult = p.execute(_move(r, AT + Vector2i(-20, 10), Z, 1))
	assert_true(third.ok)
	assert_true(p.execute(TrackArea.track_remove_last(r.id, true)).ok, "a piece off")
	assert_eq(p.check(third.inverse[0]).error, "changed", "the track changed since")


func test_gates_that_do_not_fit_come_off_and_the_undo_puts_them_back() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p, HOPPER, AT, 1)
	if r == null:
		return
	var to: Vector2i = AT + Vector2i(-20, 0)
	var entrance: Vector2i = to + (r.entrance - AT)
	# A path where the entrance would go.
	p.world.add_path(entrance, Z, -1, PathNode.KIND_PATH, "paved")
	var cash: int = p.finance.cash
	var was: Vector2i = r.entrance
	var check: CommandResult = p.check(_move(r, to, Z, 1))
	assert_true(check.ok, "moves: %s %s" % [check.error, check.data])
	var off: Array = check.data["gates_off"]
	assert_eq(off.size(), 1, "one gate comes off")
	assert_eq(str((off[0] as Dictionary)["which"]), "entrance")
	assert_eq(check.refund, RideStore.ENTRANCE_COST, "paid back")
	var moved: CommandResult = p.execute(_move(r, to, Z, 1))
	assert_eq(r.entrance, Vector2i(-1, -1), "taken off")
	assert_true(r.exit.x >= 0, "the exit came along")
	assert_eq(p.finance.cash - cash, RideStore.ENTRANCE_COST)
	assert_true(p.execute(moved.inverse[0]).ok, "undone")
	assert_eq(r.entrance, was, "the entrance back where it stood")
	assert_eq(p.finance.cash, cash, "and its price paid again")


func test_two_interlaced_coasters() -> void:
	var p: Park = _park()
	var low: Ride = _coaster(p, HOPPER, AT, 1)
	if low == null:
		return
	var span: int = ceili(low.track.top() - low.track.bottom()) + 6
	var high: Ride = _coaster(p, HOPPER, AT, 1, Z + span)
	if high == null:
		return
	# One tick, so the ride store has seen the paths once: a ride whose links
	# were never looked at saves them, and the move looks.
	p.tick()
	var start: String = _same(p, false)
	var cash: int = p.finance.cash
	# One tile over its own old place: never in its own way.
	assert_true(p.check(_move(low, AT + Vector2i(1, 0), Z, 1)).ok, "its own place does not count")
	# Up into the other one.
	var up: CommandResult = p.check(_move(low, AT, Z + span - 2, 1))
	assert_eq(up.error, "blocked")
	assert_eq(int((up.data["blocker"] as Dictionary)["id"]), high.id, "the coaster above is in the way")
	# The low one out, the high one down into its place, and both undone.
	var out: CommandResult = p.execute(_move(low, AT + Vector2i(-25, 0), Z, 1))
	assert_true(out.ok, "out: %s" % out.error)
	var down: CommandResult = p.execute(_move(high, AT, Z, 1))
	assert_true(down.ok, "down: %s %s" % [down.error, down.data])
	assert_true(p.execute(down.inverse[0]).ok)
	assert_true(p.execute(out.inverse[0]).ok)
	assert_eq(_same(p, false), start)
	assert_eq(p.finance.cash, cash, "every cent back")


func test_a_railway_with_two_stations_moves_whole() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 30, 40, 0, TWO, true, true, "mini_railway")
	if r == null or r.track.station_count() != 2:
		fail("setup: no railway with two stations")
		return
	for s: int in 2:
		for which: String in ["entrance", "exit"]:
			var placed: bool = false
			for tile: Vector2i in r.track.station_tiles(s):
				for dir: int in 4:
					if not placed and p.execute(RideArea.ride_gate(r.id, which, tile.x + World.DIRS[dir].x, tile.y + World.DIRS[dir].y, dir, s)).ok:
						placed = true
			assert_true(placed, "a %s for station %d" % [which, s])
	var start: String = _same(p)
	var old_tile: Vector2i = r.track.station_tile
	var gate: Vector2i = r.platforms[0].entrance
	var res: CommandResult = p.execute(_move(r, Vector2i(50, 60), 0, 2))
	assert_true(res.ok, "moved: %s %s" % [res.error, res.data])
	assert_eq(r.track.station_count(), 2, "both stations")
	assert_eq(r.platforms.size(), 1)
	assert_eq(r.platforms[0].entrance, Vector2i(50, 60) + TrackDesign.turn(gate - old_tile, 1), "the second station's gate came along")
	assert_true(p.execute(res.inverse[0]).ok)
	assert_eq(_same(p), start)


func test_a_shuttle_moves_and_runs() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p, SHUTTLE, AT, 1)
	if r == null:
		return
	assert_true(r.track.shuttle(), "a shuttle")
	assert_true(p.rides.test_now(p, r, StartingPark.TEST_TICKS), "test: %s" % r.test_fail)
	var e: int = r.track.excitement
	var res: CommandResult = p.execute(_move(r, AT + Vector2i(-10, 20), Z + 2, 0))
	assert_true(res.ok, "moved: %s %s" % [res.error, res.data])
	assert_true(r.track.shuttle() and r.track.is_circuit_complete(), "still a finished shuttle")
	assert_true(r.track.test_is_current())
	assert_true(p.rides.test_now(p, r, StartingPark.TEST_TICKS), "test again: %s" % r.test_fail)
	assert_eq(r.track.excitement, e)


func test_a_flat_ride_moves_and_leaves_its_queue() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	p.rides.refresh_links(p, r)
	assert_true(r.join_node != 0, "joined to its queue")
	var start: String = _same(p)
	var queue_tile: Vector2i = Vector2i(11, 14)
	var res: CommandResult = p.execute(RideMove.ride_move(r.id, 20, 20, -1, 1))
	assert_true(res.ok, "moved: %s %s" % [res.error, res.data])
	assert_eq(r.tile, Vector2i(20, 20))
	assert_eq(r.rot, 1)
	assert_eq(r.tiles, RideStore.footprint(r.def, Vector2i(20, 20), 1))
	assert_true(r.entrance.x >= 0 and r.exit.x >= 0, "its gates came along")
	assert_true(r.tiles.has(r.entrance - World.DIRS[r.entrance_dir]), "the entrance is beside it")
	assert_true(r.tiles.has(r.exit - World.DIRS[r.exit_dir]), "the exit too")
	assert_eq(r.join_node, 0, "not joined now")
	assert_false(p.world.paths.nodes_at(queue_tile).is_empty(), "the queue stays")
	assert_true(p.execute(res.inverse[0]).ok)
	assert_eq(_same(p), start, "the park as it was, joined again")
	assert_true(r.join_node != 0)
	assert_eq(p.check(RideMove.ride_move(r.id, 20, 20, 3, 1)).error, "not_level", "z is -1 or the ground's height")


func test_the_same_moves_give_the_same_park() -> void:
	var hashes: Array[String] = []
	for run: int in 2:
		var p: Park = _park()
		var r: Ride = _coaster(p, HOPPER, AT, 1)
		if r == null:
			return
		for k: int in 50:
			p.tick()
		p.submit(_move(r, AT + Vector2i(-20, 6), Z + 2, 2))
		for k: int in 50:
			p.tick()
		assert_eq(r.track.station_dir, 2, "moved in the middle")
		var saved: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(p), p.defs)
		for k: int in 200:
			p.tick()
			saved.tick()
		assert_eq(SaveStore.state_hash(saved), SaveStore.state_hash(p), "a save after the move runs on the same")
		hashes.append(SaveStore.state_hash(p))
	assert_eq(hashes[0], hashes[1], "the same seed and moves, the same park")


## Every ready made coaster, turned and raised: the pieces rebuilt there are
## exactly the pieces the check checked (RideMove._rebuilt refuses otherwise),
## and back again gives the park it was.
func test_every_design_moves_and_turns_exactly() -> void:
	var ids: Array = (_park().defs.designs as Dictionary).keys()
	ids.sort()
	var moved: int = 0
	for id: Variant in ids:
		var p: Park = Fx.park(128, Z)
		var d: TrackDesign = p.defs.designs[id]
		var r: Ride = _coaster(p, str(id), _centered(d, 0, Vector2i.ZERO), 0)
		if r == null:
			continue
		p.tick()
		var start: String = _same(p, false)
		var cash: int = p.finance.cash
		var turned: CommandResult = p.execute(_move(r, _centered(d, 1, Vector2i(-3, 2)), Z + 1, 1))
		assert_true(turned.ok, "%s turned: %s %s" % [id, turned.error, turned.data])
		if not turned.ok:
			continue
		var again: CommandResult = p.execute(_move(r, _centered(d, 3, Vector2i(2, -3)), Z, 3))
		assert_true(again.ok, "%s turned again: %s %s" % [id, again.error, again.data])
		if again.ok:
			assert_true(p.execute(again.inverse[0]).ok, "%s back once" % id)
		assert_true(p.execute(turned.inverse[0]).ok, "%s back twice" % id)
		assert_eq(_same(p, false), start, "%s: the park as it was" % id)
		assert_eq(p.finance.cash, cash, "%s: every cent back" % id)
		moved += 1
	assert_eq(moved, ids.size(), "every design moved")


## The station tile that puts the design's footprint, turned rot, round the
## middle of a 128 tile map, moved by shift.
func _centered(d: TrackDesign, rot: int, shift: Vector2i) -> Vector2i:
	var foot: Rect2i = d.footprint(Vector2i.ZERO, rot)
	@warning_ignore("integer_division")
	return Vector2i(64, 64) - foot.position - foot.size / 2 + shift
