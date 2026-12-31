# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The undo of a move gives back what the move paid and takes back what it
## gave, to the cent, also when the ground under the ride changed: the
## undo carries the move's sum ("paid") instead of pricing the pieces anew.
## No undo, real or made up, pays out more than the ride's moves took.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"
const Z: int = 12
const AT: Vector2i = Vector2i(40, 40)
const WEST: Vector2i = Vector2i(-20, 0)


func _coaster(p: Park) -> Ride:
	var d: TrackDesign = p.defs.designs[HOPPER]
	var res: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 1))
	if not res.ok:
		fail("setup: %s %s" % [res.error, res.data])
		return null
	var r: Ride = p.rides.ride(int(res.data["id"]))
	# An opened ride: the fee and the half rate count.
	r.opened_tick = 5
	return r


## Moves the ground under the high pieces of r's track by rise meters (2 up:
## the supports there cost less, 2 down: more). The land command run, or {} when no corner may
## move. Every corner is tried on its own, and the ones the land allows go
## in together.
func _level_under(p: Park, r: Ride, rise: int) -> CommandResult:
	var seen: Dictionary[Vector2i, bool] = {}
	var corners: Array = []
	for seg: TrackSegment in r.track.segments:
		for box: Variant in seg.boxes:
			var b: Array = box
			var t: Vector2i = Vector2i(int(b[0]), int(b[1]))
			if seen.has(t) or int(b[2]) < p.world.tile_top(t) + 4:
				continue
			seen[t] = true
			for c: Vector2i in [t, t + Vector2i(1, 0), t + Vector2i(0, 1), t + Vector2i(1, 1)]:
				var one: Array = [[c.x, c.y, p.world.corner(c.x, c.y) + rise]]
				var all: Array = corners.duplicate()
				all.append_array(one)
				if p.check(LandArea.shape(all)).ok:
					corners = all
	if corners.is_empty():
		return null
	return p.execute(LandArea.shape(corners))


## Whether some piece of r costs, where it stands now, other than it counts.
func _priced_apart(p: Park, r: Ride) -> bool:
	for i: int in r.track.segments.size():
		var seg: TrackSegment = r.track.segments[i]
		if RideMove.piece_cost_at(p, r.def, r.track, i, seg) != seg.cost:
			return true
	return false


func test_ground_raised_before_the_move_the_undo_gives_back_to_the_cent() -> void:
	_ground_before_the_move(2)


func test_ground_lowered_before_the_move_the_undo_gives_back_to_the_cent() -> void:
	_ground_before_the_move(-2)


## Two moves first (the credit of both stays: only an undo gives it back),
## then the ground under the track changes, a move, and its undo.
func _ground_before_the_move(rise: int) -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	assert_true(p.execute(RideMove.ride_move(r.id, AT.x, AT.y + 20, Z, 1)).ok)
	assert_true(p.execute(RideMove.ride_move(r.id, AT.x, AT.y, Z, 1)).ok)
	var land: CommandResult = _level_under(p, r, rise)
	assert_not_null(land, "some ground under the track can rise")
	if land == null:
		return
	assert_true(land.ok)
	assert_true(_priced_apart(p, r), "the pieces cost other than they count where they stand now")
	var cash: int = p.finance.cash
	var credit: int = r.move_credit
	var moved: CommandResult = p.execute(RideMove.ride_move(r.id, AT.x + WEST.x, AT.y + WEST.y, Z, 1))
	assert_true(moved.ok, "%s %s" % [moved.error, moved.data])
	assert_true(cash - p.finance.cash > 0, "the move cost something")
	var back: CommandResult = p.execute(moved.inverse[0])
	assert_true(back.ok, "%s %s" % [back.error, back.data])
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(r.move_credit, credit, "and the move's credit with it")
	# The redo moves it again by the move's rules, and its undo gives that back.
	var cash2: int = p.finance.cash
	var redo: CommandResult = p.execute(back.inverse[0])
	assert_true(redo.ok, "%s %s" % [redo.error, redo.data])
	var again: CommandResult = p.execute(redo.inverse[0])
	assert_true(again.ok, "%s %s" % [again.error, again.data])
	assert_eq(p.finance.cash, cash2, "the redo's undo too")


func test_ground_changed_between_the_move_and_its_undo() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	# The lowest rail over each tile the track crosses.
	var rail: Dictionary[Vector2i, int] = {}
	for seg: TrackSegment in r.track.segments:
		for box: Variant in seg.boxes:
			var t: Vector2i = Vector2i(int((box as Array)[0]), int((box as Array)[1]))
			rail[t] = mini(int(rail.get(t, 1000)), int((box as Array)[2]))
	var cash: int = p.finance.cash
	var ride_paid: int = r.paid
	var moved: CommandResult = p.execute(RideMove.ride_move(r.id, AT.x + WEST.x, AT.y + WEST.y, Z, 1))
	assert_true(moved.ok, "%s %s" % [moved.error, moved.data])
	var paid: int = cash - p.finance.cash
	# The old place is free now: raise its ground where the track ran high,
	# only at corners whose four tiles are all under high track or under none,
	# so the ride still fits when the undo puts it back.
	var corners: Array = []
	for t: Vector2i in rail:
		var high: bool = true
		for c: Vector2i in [t + Vector2i(-1, -1), t + Vector2i(0, -1), t + Vector2i(-1, 0), t]:
			if rail.has(c) and rail[c] < Z + 8:
				high = false
		if high and p.world.corner(t.x, t.y) == Z:
			var all: Array = corners.duplicate()
			all.append([t.x, t.y, Z + 2])
			if p.check(LandArea.shape(all)).ok:
				corners = all
	assert_false(corners.is_empty(), "the old place takes a change")
	var land: CommandResult = p.execute(LandArea.shape(corners))
	assert_true(land.ok)
	var after_land: int = p.finance.cash
	var back: CommandResult = p.execute(moved.inverse[0])
	assert_true(back.ok, "the undo goes through: %s %s" % [back.error, back.data])
	assert_eq(p.finance.cash, after_land + paid, "what the move paid comes back, to the cent")
	assert_eq(r.paid, ride_paid, "what the ride cost is what it was before the move")


## A made up undo can ask for more than the move paid: it gets no more than
## the ride's moves took and did not give back. A bad sum is refused.
func test_a_made_up_sum_pays_no_more_than_the_moves_took() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var cash: int = p.finance.cash
	var moved: CommandResult = p.execute(RideMove.ride_move(r.id, AT.x + WEST.x, AT.y + WEST.y, Z, 1))
	assert_true(moved.ok)
	for bad: Variant in [1.5, "100", -2000000000000, 2000000000000, true]:
		var c: Dictionary = moved.inverse[0].duplicate(true)
		c["paid"] = bad
		assert_eq(p.check(c).error, "bad_value", "paid %s" % str(bad))
	var forged: Dictionary = moved.inverse[0].duplicate(true)
	forged["paid"] = 900000000
	var back: CommandResult = p.execute(forged)
	assert_true(back.ok, "%s %s" % [back.error, back.data])
	assert_true(p.finance.cash <= cash, "never more than the start: %d over" % (p.finance.cash - cash))
	assert_eq(r.move_credit, 0, "all the credit used")


## A made up "worth" in an undo never raises what the ride cost (later
## refunds are worked from it) past what the plan prices it today.
func test_a_made_up_worth_does_not_raise_what_the_ride_cost() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var moved: CommandResult = p.execute(RideMove.ride_move(r.id, AT.x + WEST.x, AT.y + WEST.y, Z, 1))
	assert_true(moved.ok, "%s %s" % [moved.error, moved.data])
	var after_move: int = r.paid
	var fair: Dictionary = (moved.inverse[0] as Dictionary).duplicate(true)
	var made_up: Dictionary = fair.duplicate(true)
	made_up["worth"] = -TrackArea.MAX_CENTS
	var real: CommandResult = p.check(fair)
	assert_true(real.ok, real.error)
	var back: CommandResult = p.execute(made_up)
	assert_true(back.ok, "%s %s" % [back.error, back.data])
	assert_true(r.paid <= after_move + maxi(0, -int(fair["worth"])), "ride.paid %d, was %d" % [r.paid, after_move])
	assert_true(r.paid < TrackArea.MAX_CENTS)
	var bad: Dictionary = fair.duplicate(true)
	bad["worth"] = 1.5
	assert_eq(p.check(bad).error, "bad_value")
