# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Track commands and saves as untrusted input (ARCHITECTURE 5.4). Undo
## commands carry their own money, and saves carry trains and places. None
## of it may make cash from nothing or leave a ride stuck. The honest undo
## still brings the money back to the cent.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const FORTUNE: int = 100000000000


## A station and two straights, never opened.
func _ride(p: Park) -> Ride:
	return Fx.layout(p, 10, 30, 0, ["straight", "straight"], false)


## Removing a piece and undoing it costs nothing in all. A crafted undo can
## neither build for free nor record more than the piece is worth, so a
## build and a removal after it never gain anything.
func test_putting_a_piece_back_never_pays_out_more_than_it_cost() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p)
	if r == null:
		fail("not built")
		return
	var t: TrackRide = r.track
	var price: int = t.last_segment(true).cost
	var cash: int = p.finance.cash
	var removed: CommandResult = p.execute(TrackArea.track_remove_last(r.id, true))
	assert_true(removed.ok, "removed")
	assert_true(p.execute(removed.inverse[0]).ok, "the undo puts it back")
	assert_eq(p.finance.cash, cash, "cash exactly as before")
	assert_eq(t.last_segment(true).cost, price, "and its cost")
	# Free, and worth a fortune: refused.
	var free: Dictionary = TrackArea.track_build(r.id, true, "straight")
	free["restore"] = 0
	free["restore_cost"] = FORTUNE
	assert_eq(p.check(free).error, "bad_value", "a free piece worth a fortune")
	# Charged less than a removal would refund now: refused.
	var cheap: Dictionary = TrackArea.track_build(r.id, true, "straight")
	cheap["restore"] = price / 2
	cheap["restore_cost"] = price
	assert_eq(p.check(cheap).error, "bad_value", "a piece at half price on a ride that refunds in full")
	# Paid in full but said to be worth three times as much: counted at its
	# price, so taking it away again loses money.
	var dear: Dictionary = TrackArea.track_build(r.id, true, "straight")
	dear["restore"] = 3 * price
	dear["restore_cost"] = 3 * price
	cash = p.finance.cash
	assert_true(p.execute(dear).ok, "built")
	assert_eq(t.last_segment(true).cost, price, "worth only its price")
	assert_true(p.execute(TrackArea.track_remove_last(r.id, true)).ok, "removed again")
	assert_true(p.finance.cash < cash, "no gain: %d after, %d before" % [p.finance.cash, cash])


## A brake put on and undone costs nothing in all. An undo that pays out
## more than the change cost, or puts the brake on for less than taking it
## off refunds, is refused.
func test_undoing_a_change_pays_back_no_more_than_it_cost() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p)
	if r == null:
		fail("not built")
		return
	var t: TrackRide = r.track
	var cash: int = p.finance.cash
	var put: CommandResult = p.execute(TrackArea.track_modify(r.id, 1, "brake", 60))
	assert_true(put.ok, "brake on")
	assert_true(p.finance.cash < cash, "a brake costs")
	assert_true(p.execute(put.inverse[0]).ok, "undone")
	assert_eq(p.finance.cash, cash, "cash exactly as before")
	assert_eq(TrackArea.modifier_of(t.segments[1]), "", "the brake is off")
	var plain: TrackPiece = TrackCatalog.piece(t.segments[1].piece)
	var diff: int = TrackArea.piece_cost(r.def, plain, "brake") - TrackArea.piece_cost(r.def, plain, "")
	# A fortune for no change at all.
	var fortune: Dictionary = TrackArea.track_modify(r.id, 1, "", 0)
	fortune["cash"] = FORTUNE
	fortune["cost_change"] = 0
	assert_eq(p.check(fortune).error, "bad_value", "a fortune for nothing")
	# The cost said to change by more than it does.
	var grown: Dictionary = TrackArea.track_modify(r.id, 1, "brake", 60)
	grown["cash"] = -diff
	grown["cost_change"] = FORTUNE
	assert_eq(p.check(grown).error, "bad_value", "the ride's cost blown up")
	# The brake for a quarter of its price, where taking it off refunds all.
	var cheap: Dictionary = TrackArea.track_modify(r.id, 1, "brake", 60)
	cheap["cash"] = -diff / 4
	cheap["cost_change"] = diff
	assert_eq(p.check(cheap).error, "bad_value", "a cheap brake")
	# The same with the whole price is what an honest undo sends.
	cheap["cash"] = -diff
	assert_true(p.check(cheap).ok, "at full price")


## The same for trains: an undo pays back no more than the change cost.
func test_undoing_a_train_change_pays_back_no_more_than_it_cost() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(4))
	if r == null:
		fail("not built")
		return
	var t: TrackRide = r.track
	var cash: int = p.finance.cash
	var cars: int = t.cars
	var changed: CommandResult = p.execute(TrackArea.track_trains(r.id, t.train_count, cars - 1))
	assert_true(changed.ok, "a car less: " + changed.error)
	assert_true(p.execute(changed.inverse[0]).ok, "undone")
	assert_eq(p.finance.cash, cash, "cash exactly as before")
	assert_eq(t.cars, cars)
	var fortune: Dictionary = TrackArea.track_trains(r.id, t.train_count, cars)
	fortune["cash"] = FORTUNE
	fortune["cost_change"] = 0
	assert_eq(p.check(fortune).error, "bad_value", "a fortune for nothing")
	var missing: Dictionary = TrackArea.track_trains(r.id, t.train_count, cars)
	missing["cash"] = 0
	assert_eq(p.check(missing).error, "bad_value", "cash with no cost change")


## A batch runs its items in order, each paid from the cash the ones before
## it left. One that builds first and refunds last, with cash for the total
## but not for the second build, is refused at once and changes nothing.
func test_a_batch_needs_the_cash_for_each_step_in_turn() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p)
	if r == null:
		fail("not built")
		return
	var t: TrackRide = r.track
	assert_true(p.execute(TrackArea.track_build(r.id, false, "straight")).ok, "a piece at the back")
	var price: int = t.last_segment(true).cost
	p.finance.cash = price * 3 / 2
	var pieces: int = t.segments.size()
	var batch: Dictionary = TrackArea.track_batch(r.id, [
		TrackArea.track_build(r.id, true, "straight"),
		TrackArea.track_build(r.id, true, "straight"),
		{"type": "track_remove_last", "ride": r.id, "front": false, "undo": true},
	])
	var res: CommandResult = p.execute(batch)
	assert_false(res.ok, "refused")
	assert_eq(res.error, "no_cash")
	assert_eq(int(res.data.get("index", -1)), 1, "at the second build")
	assert_eq(t.segments.size(), pieces, "nothing built")
	assert_eq(p.finance.cash, price * 3 / 2, "nothing paid")


## A save that says a train is frozen with nothing to repair, or that there
## is something to repair with no train frozen, cannot happen in play and
## would leave the ride stuck. The trains start over in the station instead.
## One that says both is kept: the ride waits for its mechanic.
func test_a_saved_fault_with_no_frozen_train_or_the_reverse_starts_over() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(4))
	if r == null:
		fail("not built")
		return
	var t: TrackRide = r.track
	t.reset_trains()
	var cases: Array = [[true, TrackRide.Hazard.NONE, false], [false, TrackRide.Hazard.CRASHED, false], [true, TrackRide.Hazard.CRASHED, true]]
	for c: Array in cases:
		var d: Dictionary = t.to_dict()
		var states: Array = d["train_state"]
		(states[0] as Dictionary)["frozen"] = c[0]
		d["hazard"] = int(c[1])
		var loaded: TrackRide = TrackRide.new()
		loaded.def = r.def
		assert_true(loaded.from_dict(p, d), "loads")
		var stuck: bool = bool(c[2])
		assert_eq(loaded.trains[0].frozen, stuck, "frozen %s, hazard %d" % [c[0], c[1]])
		assert_eq(loaded.hazard != TrackRide.Hazard.NONE, stuck, "hazard kept only with a frozen train")


## A saved station off the map, or one whose track leaves it, is dropped
## like any damaged ride instead of running where nothing is.
func test_a_saved_track_off_the_map_is_dropped() -> void:
	var p: Park = Fx.park()
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(4))
	if r == null:
		fail("not built")
		return
	var d: Dictionary = r.track.to_dict()
	var same: TrackRide = TrackRide.new()
	same.def = r.def
	assert_true(same.from_dict(p, d.duplicate(true)), "where it was")
	for x: int in [4000, 60]:
		var moved: Dictionary = d.duplicate(true)
		(moved["station"] as Dictionary)["x"] = x
		var off: TrackRide = TrackRide.new()
		off.def = r.def
		assert_false(off.from_dict(p, moved), "station at x %d on a 64 tile map" % x)


## The player sets the lift and launch speeds (DESIGN 10.3), within the
## type's range, in tenths of a meter per second. Undo puts the old speed
## back, and the speed is saved with the track.
## A saved speed outside the type's range (a hand edited save, or one from
## before the range) loads clamped into it, so undoing a later change, which
## puts the loaded speed back, passes the change's own check. A number past
## the far ceiling of 1000 m/s is refused and the default stays.
func test_saved_speeds_load_inside_the_types_range() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _ride(p)
	var d: Dictionary = r.track.to_dict()
	d["lift_speed"] = 49.0
	var fast: TrackRide = TrackRide.new()
	fast.def = r.def
	assert_true(fast.from_dict(p, d.duplicate(true)), "loads")
	assert_eq(fast.lift_speed, 6.0, "the looping coaster's lift tops out at 6 m/s")
	r.track = fast
	var done: CommandResult = p.execute(TrackArea.track_speed(r.id, "lift", 40))
	assert_true(done.ok, "a new lift speed")
	assert_true(p.execute(done.inverse[0]).ok, "and its undo passes its own check")
	assert_eq(fast.lift_speed, 6.0, "back to the loaded speed")
	d["lift_speed"] = 0.5
	var slow: TrackRide = TrackRide.new()
	slow.def = r.def
	assert_true(slow.from_dict(p, d.duplicate(true)), "loads")
	assert_eq(slow.lift_speed, 3.0, "and starts at 3 m/s")
	d["lift_speed"] = 1.0e9
	var bad: TrackRide = TrackRide.new()
	bad.def = r.def
	assert_true(bad.from_dict(p, d.duplicate(true)), "loads")
	assert_eq(bad.lift_speed, 4.5, "a tampered speed is refused")
	# A launch (10 to 45 m/s) and a powered car (2 to 4 m/s) the same way.
	var lid: int = Fx.start(p, 10, 40, 0, 1, 6, "launched_coaster")
	var launch: Dictionary = p.rides.ride(lid).track.to_dict()
	launch["launch_speed"] = 60.0
	var launched: TrackRide = TrackRide.new()
	launched.def = p.rides.ride(lid).def
	assert_true(launched.from_dict(p, launch), "loads")
	assert_eq(launched.launch_speed, 45.0, "launch clamped")
	var cid: int = Fx.start(p, 10, 50, 0, 1, 6, "car_ride")
	var cars: Dictionary = p.rides.ride(cid).track.to_dict()
	cars["drive_speed"] = 0.5
	var driven: TrackRide = TrackRide.new()
	driven.def = p.rides.ride(cid).def
	assert_true(driven.from_dict(p, cars), "loads")
	assert_eq(driven.drive_speed, 2.0, "drive clamped")


func test_lift_and_launch_speeds_stay_in_the_types_range() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _ride(p)
	var t: TrackRide = r.track
	# The looping coaster's lift runs at 3 to 6 m/s and it has no launch.
	assert_eq(TrackArea.speed_limits(r.def, "lift"), Vector2i(30, 60), "lift range")
	assert_eq(TrackArea.speed_limits(r.def, "launch"), Vector2i.ZERO, "no launch")
	assert_eq(p.execute(TrackArea.track_speed(r.id, "lift", 29)).error, "bad_value", "too slow")
	assert_eq(p.execute(TrackArea.track_speed(r.id, "lift", 61)).error, "bad_value", "too fast")
	assert_eq(p.execute(TrackArea.track_speed(r.id, "launch", 100)).error, "bad_value", "no launch to set")
	assert_eq(p.execute(TrackArea.track_speed(r.id, "brake", 40)).error, "bad_value", "not a speed")
	var bad: Dictionary = TrackArea.track_speed(r.id, "lift", 40)
	bad["speed"] = 4.5
	assert_false(p.execute(bad).ok, "tenths are whole numbers")
	var version: int = t.version
	var done: CommandResult = p.execute(TrackArea.track_speed(r.id, "lift", 58))
	assert_true(done.ok, "5.8 m/s")
	assert_eq(t.lift_speed, 5.8)
	assert_true(t.version > version, "a new version needs a new test")
	var same: TrackRide = TrackRide.new()
	same.def = r.def
	assert_true(same.from_dict(p, t.to_dict()), "loads")
	assert_eq(same.lift_speed, 5.8, "saved")
	assert_true(p.execute(done.inverse[0]).ok, "undo")
	assert_eq(t.lift_speed, 4.5, "back to the middle of the range")
	# A launched coaster: 10 to 45 m/s.
	var q: Park = Fx.park(64)
	var id: int = Fx.start(q, 10, 30, 0, 1, 6, "launched_coaster")
	assert_eq(TrackArea.speed_limits(q.rides.ride(id).def, "launch"), Vector2i(100, 450), "launch range")
	assert_true(q.execute(TrackArea.track_speed(id, "launch", 300)).ok, "30 m/s")
	assert_eq(q.rides.ride(id).track.launch_speed, 30.0)


## Karts lined up behind the station after Close circuit are empty and
## still, so the player can still change their number or the track; one
## that is moving, or stopped by a fault, still blocks the change.
func test_a_closed_ride_with_vehicles_lined_up_can_be_changed() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 20, 40, 0, ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_medium_r",
		"straight", "straight", "straight"], true, true, "go_karts")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	assert_true(r.track.trains.size() > 1, "karts lined up")
	assert_true(p.execute(TrackArea.track_trains(r.id, 4, r.track.cars)).ok, "four karts")
	assert_eq(r.track.trains.size(), 4)
	r.track.trains[1].speed = 2.0
	assert_eq(p.execute(TrackArea.track_trains(r.id, 3, r.track.cars)).error, "not_empty", "one on the move")
	r.track.trains[1].speed = 0.0
	r.track.trains[2].frozen = true
	assert_eq(p.execute(TrackArea.track_remove_last(r.id, true)).error, "not_empty", "one stopped by a fault")
	r.track.trains[2].frozen = false
	assert_true(p.execute(TrackArea.track_remove_last(r.id, true)).ok, "the track opens again")


## An undo is not a purchase once the tool host has checked its sum (it marks
## every undo and roll back step "sum_checked"). Here the player swapped the
## last straight for two new ones in one stroke. Undoing it takes the two
## away and puts the old one back, which costs money, though the whole undo
## brings money back. Below zero it still passes, and so does its roll back.
## Unmarked it is refused, and a forward build that carries the mark is still
## a purchase.
func test_an_undo_step_that_costs_passes_below_zero_once_the_sum_is_checked() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p)
	if r == null:
		fail("not built")
		return
	var t: TrackRide = r.track
	var price: int = t.last_segment(true).cost
	var pieces: int = t.segments.size()
	var stroke: CommandResult = p.execute(TrackArea.track_batch(r.id, [
		TrackArea.track_remove_last(r.id, true),
		TrackArea.track_build(r.id, true, "straight"),
		TrackArea.track_build(r.id, true, "straight"),
	]))
	assert_true(stroke.ok, "swapped: %s" % stroke.error)
	if not stroke.ok:
		return
	var undo: Dictionary = stroke.inverse[0]
	p.finance.cash = -50000
	var refused: CommandResult = p.check(undo)
	assert_eq(refused.error, "no_cash", "unmarked, putting the old piece back is a purchase")
	assert_eq(int(refused.data.get("index", -1)), 2, "at the old piece")
	var marked: Dictionary = undo.duplicate(true)
	marked["sum_checked"] = true
	var done: CommandResult = p.execute(marked)
	assert_true(done.ok, "marked, it passes below zero: %s %s" % [done.error, done.data])
	if not done.ok:
		return
	assert_eq(t.segments.size(), pieces, "the track as before the stroke")
	# Two straights back in full, one charged back: one straight's price in all.
	assert_eq(p.finance.cash, -50000 + price, "the undo brings money back")
	# Its roll back builds the two again: still not a purchase.
	var back: Dictionary = done.inverse[0].duplicate(true)
	assert_eq(p.check(back).error, "no_cash", "unmarked, the roll back is refused")
	back["sum_checked"] = true
	assert_true(p.execute(back).ok, "marked, the roll back passes below zero")
	assert_eq(t.segments.size(), pieces + 1, "the stroke again")
	# A forward build is checked whatever it carries.
	var forward: Dictionary = TrackArea.track_build(r.id, true, "straight")
	forward["sum_checked"] = true
	assert_eq(p.check(forward).error, "no_cash", "a forward build is a purchase")
	# A brake taken off refunds; its undo charges it back. Marked, that passes too.
	p.finance.cash = FORTUNE
	assert_true(p.execute(TrackArea.track_modify(r.id, 1, "brake", 60)).ok, "brake on")
	var off: CommandResult = p.execute(TrackArea.track_modify(r.id, 1, "", 0))
	assert_true(off.ok, "brake off")
	p.finance.cash = -50000
	var again: Dictionary = off.inverse[0].duplicate(true)
	assert_eq(p.check(again).error, "no_cash", "unmarked, the brake back on is a purchase")
	again["sum_checked"] = true
	assert_true(p.execute(again).ok, "marked, it passes below zero")
	assert_eq(TrackArea.modifier_of(t.segments[1]), "brake", "the brake is back")
	var dear: Dictionary = TrackArea.track_modify(r.id, 2, "brake", 60)
	dear["sum_checked"] = true
	assert_eq(p.check(dear).error, "no_cash", "a forward change is a purchase")
