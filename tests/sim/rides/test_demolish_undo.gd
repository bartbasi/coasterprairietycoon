# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Undoing a demolish (DESIGN 21.2): the objects come back exactly as they
## were and the refund is charged back. Flat rides with their gates, tracked
## rides with every piece and train, stalls; open, never opened, broken and
## crashed rides; refused when the space is taken, the land changed or the
## cash is short.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Track: GDScript = preload("res://tests/track/track_fixtures.gd")


func _overrun(r: Ride, k: int) -> void:
	var t: TrackRide = r.track
	var tr: TrackTrain = t.trains[k]
	tr.phase = TrackTrain.Phase.ARRIVE
	tr.front = t.segments[0].length - 0.01
	tr.speed = 10.0


func _ride_data(p: Park, r: Ride) -> Dictionary:
	return JSON.parse_string(JSON.stringify(p.rides._ride_to_dict(r)))


func _world_data(p: Park) -> String:
	return JSON.stringify(p.world.to_dict())


func _demolish(p: Park, id: int) -> CommandResult:
	var r: CommandResult = p.execute(RideArea.ride_demolish(id))
	assert_true(r.ok, r.error)
	assert_eq(r.inverse.size(), 1, "one undo command")
	assert_null(p.rides.ride(id), "gone at once")
	return r


func test_an_open_flat_ride_comes_back_with_its_gates_statistics_and_money() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	p.execute(RideArea.ride_open(r.id))
	p.execute(RideArea.ride_set(r.id, "price", 300))
	r.riders_total = 57
	r.riders_this_month = 12
	r.condition = 71
	r.opened_tick = 5
	var queue_nodes: PackedInt32Array = r.queue_nodes
	assert_false(queue_nodes.is_empty(), "the fixture's line is linked")
	var before: Dictionary = _ride_data(p, r)
	var world_before: String = _world_data(p)
	var cash: int = p.finance.cash
	var gone: CommandResult = _demolish(p, r.id)
	assert_eq(gone.refund, r.paid / 2, "an opened ride refunds half")
	assert_eq(p.finance.cash, cash + gone.refund)
	var back: CommandResult = p.execute(gone.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(back.cost, gone.refund, "exactly the refund")
	assert_eq(p.finance.cash, cash)
	assert_eq(p.finance.source_total("L16", r.id, 0), 0, "a reversing entry in L16")
	var again: Ride = p.rides.ride(r.id)
	assert_not_null(again)
	if again == null:
		return
	assert_eq(_ride_data(p, again), before, "every saved field as it was, open again")
	assert_eq(_world_data(p), world_before, "body and gates in the world as they were")
	assert_eq(again.queue_nodes, queue_nodes, "the line links again")
	assert_eq(back.inverse[0], RideArea.ride_demolish(r.id), "and can be demolished again")
	assert_eq(p.execute(gone.inverse[0]).error, "not_demolishing", "brought back only once")
	assert_true(p.finance.ledger_matches())


func test_a_ride_never_opened_refunds_and_charges_back_everything() -> void:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("carousel", 4, 4, 0)).data["id"])
	var paid: int = p.rides.ride(id).paid
	var gone: CommandResult = _demolish(p, id)
	assert_eq(gone.refund, paid)
	var cash: int = p.finance.cash
	var back: CommandResult = p.execute(gone.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(p.finance.cash, cash - paid)
	assert_eq(int(p.rides.ride(id).state), int(Ride.State.CLOSED))


func test_a_broken_ride_comes_back_broken_and_calls_a_mechanic_again() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	p.execute(RideArea.ride_open(r.id))
	p.rides._break(p, r, p.rides.breakdown_types(r)[0])
	assert_eq(int(r.state), int(Ride.State.BROKEN))
	r.mechanic = 99
	var kind: String = r.breakdown
	var gone: CommandResult = _demolish(p, r.id)
	assert_true(p.execute(gone.inverse[0]).ok)
	var again: Ride = p.rides.ride(r.id)
	assert_eq(int(again.state), int(Ride.State.BROKEN))
	assert_eq(again.breakdown, kind)
	assert_eq(again.mechanic, 0, "no mechanic is on the way any more")


func test_refused_when_the_space_is_taken_the_land_changed_or_the_cash_is_short() -> void:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("carousel", 4, 4, 0)).data["id"])
	var gone: CommandResult = _demolish(p, id)
	var undo: Dictionary = gone.inverse[0]
	var stall: CommandResult = p.execute(RideArea.stall_place("burger_stall", 5, 5, 0))
	assert_true(stall.ok, stall.error)
	var blocked: CommandResult = p.check(undo)
	assert_eq(blocked.error, "blocked")
	assert_eq(blocked.data["tile"], Vector2i(5, 5))
	p.execute(RideArea.stall_demolish(int(stall.data["id"])))
	assert_true(p.execute(LandArea.raise(Rect2i(4, 4, 1, 1), 1)).ok)
	assert_eq(p.check(undo).error, "changed", "the ground moved")
	assert_true(p.execute(LandArea.raise(Rect2i(4, 4, 1, 1), -1)).ok)
	p.finance.cash = 0
	assert_eq(p.check(undo).error, "no_cash")
	p.finance.cash = 10000000
	assert_true(p.check(undo).ok, "free and paid for: it can come back")
	assert_eq(p.check(RideArea.ride_undemolish(12345)).error, "gone")
	assert_eq(p.check({"type": "ride_undemolish", "ride": id}).error, "bad_value", "only as an undo")


func test_the_memory_is_not_saved() -> void:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("carousel", 4, 4, 0)).data["id"])
	var gone: CommandResult = _demolish(p, id)
	var hash: String = SaveStore.state_hash(p)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), p.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), hash, "a demolished ride leaves nothing in the save")
	assert_eq(q.check(gone.inverse[0]).error, "gone", "a loaded park starts with an empty undo stack")


func test_a_ride_waiting_to_go_is_kept_and_opens_again() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	p.execute(RideArea.ride_open(r.id))
	r.riders[0] = 77
	var waits: CommandResult = p.execute(RideArea.ride_demolish(r.id))
	assert_true(waits.ok, waits.error)
	assert_true(r.demolish_pending, "it waits for its rider")
	assert_true(p.execute(waits.inverse[0]).ok)
	assert_false(r.demolish_pending)
	assert_eq(int(r.state), int(Ride.State.OPEN), "open as before")


func test_a_stall_comes_back_with_its_sales_and_price() -> void:
	var p: Park = Fakes.park()
	var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 6, 6, 1))
	var id: int = int(placed.data["id"])
	var s: Stall = p.stalls.stall(id)
	p.execute(RideArea.stall_price(id, 450))
	s.sold_total = 30
	s.sold_this_month = 4
	var before: String = JSON.stringify(p.stalls.to_dict())
	var world_before: String = _world_data(p)
	var cash: int = p.finance.cash
	var gone: CommandResult = p.execute(RideArea.stall_demolish(id))
	assert_true(gone.ok, gone.error)
	assert_eq(gone.refund, s.paid / 2, "it sold: half back")
	var back: CommandResult = p.execute(gone.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(p.finance.cash, cash)
	assert_eq(JSON.stringify(p.stalls.to_dict()), before, "as it was")
	assert_eq(_world_data(p), world_before)
	assert_eq(p.execute(gone.inverse[0]).error, "gone")
	assert_true(p.finance.ledger_matches())


func test_a_tracked_ride_comes_back_with_every_piece_and_train() -> void:
	var p: Park = Track.park()
	var r: Ride = Track.layout(p, 10, 10, 0, Track.hill(2))
	assert_not_null(r)
	if r == null:
		return
	Track.run_test(p, r.id)
	assert_false(r.needs_test, r.test_fail)
	p.rides.open_ride(p, r)
	r.riders_total = 140
	p.rides.close_ride(p, r)
	var can_open: String = p.rides.open_problem(p, r)
	var before: Dictionary = _ride_data(p, r)
	var rails: PackedInt32Array = p.world.element_boxes(World.EL_TRACK, r.id)
	assert_false(rails.is_empty())
	var world_before: String = _world_data(p)
	var cash: int = p.finance.cash
	var gone: CommandResult = _demolish(p, r.id)
	assert_true(p.world.element_boxes(World.EL_TRACK, r.id).is_empty(), "the track left the world")
	assert_true(p.execute(gone.inverse[0]).ok)
	var again: Ride = p.rides.ride(r.id)
	assert_eq(_ride_data(p, again), before, "pieces, trains, ratings and statistics as they were")
	assert_eq(p.world.element_boxes(World.EL_TRACK, r.id), rails)
	assert_eq(_world_data(p), world_before)
	assert_eq(p.finance.cash, cash)
	assert_eq(p.rides.open_problem(p, again), can_open, "no new test needed (the fixture has no gates)")
	assert_false(again.needs_test)


func test_a_crashed_ride_comes_back_crashed() -> void:
	var p: Park = Track.park()
	var r: Ride = Track.layout(p, 10, 10, 0, Track.hill(2))
	if r == null:
		fail("the layout builds")
		return
	Track.run_test(p, r.id)
	p.rides.open_ride(p, r)
	var fakes: Fakes.FakeGuests = Fakes.FakeGuests.new()
	p.guests = fakes
	var ids: PackedInt32Array = fakes.make(2)
	for i: int in ids.size():
		fakes.guest(ids[i]).state = Guest.State.RIDING
		r.riders[i] = ids[i]
	_overrun(r, 0)
	p.tick()
	assert_eq(int(r.state), int(Ride.State.CRASHED))
	var trains: int = r.crash_trains
	var paid: int = r.paid
	var gone: CommandResult = _demolish(p, r.id)
	assert_eq(gone.refund, paid / 2, "refunded as a ride that was open (9.12)")
	assert_true(p.execute(gone.inverse[0]).ok)
	var again: Ride = p.rides.ride(r.id)
	assert_eq(int(again.state), int(Ride.State.CRASHED))
	assert_eq(again.crash_trains, trains)
	assert_true(p.execute(RideArea.ride_clear(r.id)).ok, "and can be cleared as before")


## Demolishing 40 stalls in one stroke (one tick) keeps every one of them for
## undo; the memory counts strokes, not records (review N2).
func test_a_stroke_of_forty_comes_back_whole() -> void:
	var p: Park = Fakes.park()
	p.finance.add(p, "L01", 100000000)
	var ids: Array[int] = []
	for i: int in 40:
		var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 2 + (i % 20), 4 + (i / 20) * 3, 0))
		assert_true(placed.ok, placed.error)
		ids.append(int(placed.data["id"]))
	for id: int in ids:
		assert_true(p.execute(RideArea.stall_demolish(id)).ok)
	for id: int in ids:
		var back: CommandResult = p.execute(RideArea.stall_undemolish(id))
		assert_true(back.ok, "%d: %s" % [id, back.error])
	assert_eq(p.stalls.ids.size(), 40)


## The 31st stroke back is forgotten; the 30 newest stay.
func test_only_the_last_thirty_strokes_are_kept() -> void:
	var p: Park = Fakes.park()
	p.finance.add(p, "L01", 100000000)
	var ids: Array[int] = []
	for i: int in RideStore.GONE_STROKES + 1:
		var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 2 + (i % 20), 4 + (i / 20) * 3, 0))
		assert_true(placed.ok, placed.error)
		ids.append(int(placed.data["id"]))
	for id: int in ids:
		assert_true(p.execute(RideArea.stall_demolish(id)).ok)
		p.clock.tick += 1
	assert_eq(p.check(RideArea.stall_undemolish(ids[0])).error, "gone", "the oldest stroke is forgotten")
	assert_eq(ToolText.reason(p, p.check(RideArea.stall_undemolish(ids[0]))), "That can't be brought back any more.")
	assert_true(p.check(RideArea.stall_undemolish(ids[1])).ok, "the 30th newest stays")


## The ceiling drops whole old strokes first, and cuts the newest stroke
## only when it alone is over the ceiling.
func test_the_ceiling_keeps_whole_strokes() -> void:
	var list: Array[Dictionary] = []
	for tick: int in [1, 1, 1, 2, 2, 3, 3, 3, 3]:
		list.append({"tick": tick})
	var kept: Array[Dictionary] = RideStore.trim_gone(list, 30, 6)
	assert_eq(kept.size(), 6, "stroke 1 goes whole")
	assert_eq(int(kept[0]["tick"]), 2)
	kept = RideStore.trim_gone(list, 2, 100)
	assert_eq(kept.size(), 6, "two strokes: ticks 2 and 3")
	kept = RideStore.trim_gone(list, 30, 3)
	assert_eq(kept.size(), 3, "the newest stroke alone is cut to the ceiling")
	assert_eq(int(kept[0]["tick"]), 3)
	var one: Array[Dictionary] = []
	for i: int in 600:
		one.append({"tick": 5})
	assert_eq(RideStore.trim_gone(one, 30, RideStore.GONE_MOST).size(), RideStore.GONE_MOST)
