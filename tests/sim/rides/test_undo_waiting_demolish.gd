# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Undo of a demolish while the ride still waits for its riders (review
## 2026-12-24 undo and roll back, M1): calling it off is free, also below
## zero. Once the ride has gone, its refund is charged back and checked once.
## A stroke over several rides asks for exactly what it will cost.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const RED: int = -89800

var rig: Variant


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _carousel(p: Park, x: int, y: int) -> Ride:
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", x, y, 0))
	assert_true(placed.ok, placed.error)
	return p.rides.ride(int(placed.data["id"]))


func _last(r: Variant) -> String:
	return r.notices[r.notices.size() - 1] if not (r.notices as PackedStringArray).is_empty() else ""


## Lets a waiting ride's riders off and ticks until it has gone.
func _let_go(p: Park, r: Ride) -> void:
	r.riders.fill(0)
	var id: int = r.id
	Fakes.run_until(p, func() -> bool: return p.rides.ride(id) == null, 50)
	assert_null(p.rides.ride(id), "it has gone")


func test_calling_off_a_waiting_demolish_is_free_below_zero() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _carousel(p, 10, 10)
	r.riders[0] = 77
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	assert_true(host.run(RideArea.ride_demolish(r.id), "Demolish").ok)
	assert_true(r.demolish_pending, "it waits for its rider")
	p.finance.add(p, "L01", RED - p.finance.cash)
	assert_eq(host.undo_text(), "Undo: Demolish", "nothing to pay")
	host.undo()
	assert_eq(_last(rig), "Undone: Demolish.")
	assert_false(r.demolish_pending, "called off")
	assert_eq(p.finance.cash, RED, "for nothing")


func test_once_it_has_gone_the_refund_is_charged_back() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _carousel(p, 10, 10)
	var id: int = r.id
	r.riders[0] = 77
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var before: int = p.finance.cash
	host.run(RideArea.ride_demolish(id), "Demolish")
	_let_go(p, r)
	var refund: int = p.finance.cash - before
	assert_true(refund > 0, "the refund was paid when it went")
	p.finance.add(p, "L01", refund - 1 - p.finance.cash)
	var short: String = "Can't undo: Undoing it costs %s. You have %s." % [ToolText.money(refund), ToolText.money(refund - 1)]
	assert_eq(host.undo_text(), short)
	host.undo()
	assert_eq(_last(rig), short)
	assert_null(p.rides.ride(id), "nothing ran")
	assert_true(host.can_undo())
	p.finance.add(p, "L01", 1)
	assert_eq(host.undo_text(), "Undo: Demolish (costs %s)" % ToolText.money(refund))
	host.undo()
	assert_not_null(p.rides.ride(id), "back")
	assert_eq(p.finance.cash, 0)


## One stroke over three rides: one still waits, one went at once, one went
## later. The undo asks for the two refunds that were paid, no more.
func test_a_stroke_over_waiting_and_gone_rides_asks_for_what_it_costs() -> void:
	var p: Park = Fakes.park()
	var a: Ride = _carousel(p, 2, 2)
	var b: Ride = _carousel(p, 10, 2)
	var c: Ride = _carousel(p, 18, 2)
	var ids: Array[int] = [a.id, b.id, c.id]
	a.riders[0] = 77
	c.riders[0] = 78
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var before: int = p.finance.cash
	assert_true(host.run_many([RideArea.ride_demolish(a.id), RideArea.ride_demolish(b.id), RideArea.ride_demolish(c.id)] as Array[Dictionary], "Demolish"))
	assert_true(a.demolish_pending and c.demolish_pending, "two wait")
	assert_null(p.rides.ride(b.id), "one went at once")
	_let_go(p, c)
	var paid: int = p.finance.cash - before
	assert_true(paid > 0)
	p.finance.add(p, "L01", paid - 1 - p.finance.cash)
	host.undo()
	assert_eq(_last(rig), "Can't undo: Undoing it costs %s. You have %s." % [ToolText.money(paid), ToolText.money(paid - 1)])
	p.finance.add(p, "L01", 1)
	host.undo()
	assert_eq(_last(rig), "Undone: Demolish. Paid %s." % ToolText.money(paid))
	for id: int in ids:
		assert_not_null(p.rides.ride(id), "ride %d back" % id)
	assert_false(a.demolish_pending, "the waiting one called off")
	assert_eq(p.finance.cash, 0)
