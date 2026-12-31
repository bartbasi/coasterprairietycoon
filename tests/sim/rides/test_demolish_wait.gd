# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Demolishing a ride that is open or busy (DESIGN 9.13): it closes, its riders
## finish and its line leaves, then it goes by itself. The player can cancel
## while it waits. A broken or crashed ride goes at once. Refunds follow
## ECONOMY 3, and a wait survives save and load.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _ledger_ok(p: Park) -> void:
	assert_eq(p.finance.ledger_sum(), p.finance.cash, "the ledger sums to cash")


func _kinds(p: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Dictionary in p.events.drain():
		out.append(str(e["kind"]))
	return out


## An open carousel mid run with 6 riders and 4 more in line.
func _busy(p: Park) -> Ride:
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(6):
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.RUNNING, 2000)
	for id: int in fake.make(4):
		p.rides.join_queue(p, r, id)
	return r


func test_an_open_ride_closes_lets_riders_finish_then_goes() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _busy(p)
	var fake: Variant = p.guests
	assert_eq(r.rider_count(), 6)
	assert_eq(r.queue.size(), 4)
	p.events.drain()
	var refund: int = p.check(RideArea.ride_demolish(r.id)).refund
	assert_eq(refund, r.paid / 2, "opened: half back (ECONOMY 3)")
	var cash: int = p.finance.cash
	var asked: CommandResult = p.execute(RideArea.ride_demolish(r.id))
	assert_true(asked.ok, asked.error)
	assert_true(bool(asked.data["waits"]))
	assert_eq(p.finance.cash, cash, "no money moves until it goes")
	assert_eq(r.state, Ride.State.CLOSED)
	assert_true(r.demolish_pending)
	assert_eq(r.queue.size(), 0, "the line is sent away")
	assert_eq((fake.dismissed as PackedInt32Array).size(), 4)
	assert_eq(r.rider_count(), 6, "riders stay for the end of the run")
	assert_true(_kinds(p).has("ride.demolish_waiting"))
	# It cannot be opened, changed or asked again while it waits.
	assert_eq(p.check(RideArea.ride_open(r.id)).error, "demolishing")
	assert_eq(p.check(RideArea.ride_demolish(r.id)).error, "demolishing")
	Fakes.run_until(p, func() -> bool: return p.rides.ride(r.id) == null, 3000)
	assert_null(p.rides.ride(r.id), "gone by itself")
	assert_eq((fake.alighted as PackedInt32Array).size(), 6, "every rider finished the run")
	assert_eq(p.finance.cash, cash + refund)
	assert_eq(p.finance.source_total("L16", r.id, 0), refund)
	assert_true(_kinds(p).has("ride.demolished"))
	_ledger_ok(p)


func test_an_open_empty_ride_goes_at_once() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	p.execute(RideArea.ride_open(r.id))
	assert_true(p.execute(RideArea.ride_demolish(r.id)).ok)
	assert_null(p.rides.ride(r.id))
	assert_eq(p.finance.source_total("L16", r.id, 0), 475000 / 2)
	_ledger_ok(p)


func test_cancel_while_waiting_keeps_the_ride_closed() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _busy(p)
	assert_eq(p.check(RideArea.ride_demolish_cancel(r.id)).error, "not_demolishing")
	assert_eq(p.check(RideArea.ride_demolish_cancel(999)).error, "unknown_id")
	p.execute(RideArea.ride_demolish(r.id))
	p.events.drain()
	var cancel: CommandResult = p.execute(RideArea.ride_demolish_cancel(r.id))
	assert_true(cancel.ok, cancel.error)
	assert_false(r.demolish_pending)
	assert_eq(r.demolish_since, -1)
	assert_true(_kinds(p).has("ride.demolish_cancelled"))
	for i: int in 3000:
		p.tick()
	assert_not_null(p.rides.ride(r.id), "still standing")
	assert_eq(r.state, Ride.State.CLOSED, "it stays closed")
	assert_eq(p.finance.source_total("L16", r.id, 0), 0)
	assert_true(p.execute(RideArea.ride_open(r.id)).ok, "and can open again")
	_ledger_ok(p)


func test_a_broken_ride_goes_at_once_and_its_riders_get_off() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _busy(p)
	var fake: Variant = p.guests
	r.state = Ride.State.BROKEN
	r.breakdown = "B2"
	var asked: CommandResult = p.execute(RideArea.ride_demolish(r.id))
	assert_true(asked.ok, asked.error)
	assert_false(bool(asked.data["waits"]), "never waits for a mechanic")
	assert_null(p.rides.ride(r.id))
	assert_eq((fake.alighted as PackedInt32Array).size(), 6, "riders helped off")
	assert_eq((fake.dismissed as PackedInt32Array).size(), 4, "the line sent away")
	_ledger_ok(p)


func test_a_ride_that_breaks_while_waiting_still_goes() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _busy(p)
	p.execute(RideArea.ride_demolish(r.id))
	r.state = Ride.State.BROKEN
	r.phase = Ride.Phase.IDLE
	r.breakdown = "B2"
	# Stuck with riders aboard: it goes after the long wait at the latest.
	Fakes.run_until(p, func() -> bool: return p.rides.ride(r.id) == null, RideStore.DEMOLISH_WAIT_TICKS + 40)
	assert_null(p.rides.ride(r.id), "a stuck ride never waits for ever")
	_ledger_ok(p)


func test_a_closed_ride_with_riders_waits_and_a_closed_empty_one_goes() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _busy(p)
	p.execute(RideArea.ride_close(r.id))
	assert_true(r.rider_count() > 0)
	var asked: CommandResult = p.execute(RideArea.ride_demolish(r.id))
	assert_true(bool(asked.data["waits"]))
	assert_true(r.demolish_pending)
	Fakes.run_until(p, func() -> bool: return p.rides.ride(r.id) == null, 3000)
	assert_null(p.rides.ride(r.id))
	var q: Park = Fakes.park()
	var s: Ride = Fakes.connected_carousel(q)
	assert_false(bool(q.execute(RideArea.ride_demolish(s.id)).data["waits"]))
	assert_null(q.rides.ride(s.id))
	assert_eq(q.finance.source_total("L16", s.id, 0), 475000, "never opened: everything back")


func test_the_wait_is_saved_and_goes_on_after_loading() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _busy(p)
	p.execute(RideArea.ride_demolish(r.id))
	for i: int in 100:
		p.tick()
	var text: String = JSON.stringify(p.rides.to_dict(), "", true, true)
	var copy: RideStore = RideStore.new()
	assert_true(copy.from_dict(p, JSON.parse_string(text)))
	# As the park loader does once every part is read (SaveStore).
	copy.relink(p)
	var back: Ride = copy.ride(r.id)
	assert_true(back.demolish_pending)
	assert_eq(back.demolish_since, r.demolish_since)
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text)
	# A tampered start time in the future is pulled back to now.
	var data: Dictionary = JSON.parse_string(text)
	(data["rides"][0] as Dictionary)["demolish_since"] = 2000000000
	assert_true(copy.from_dict(p, data))
	assert_true(copy.ride(r.id).demolish_since <= p.clock.tick)
	# The whole park goes on the same after a load.
	p.rides.from_dict(p, JSON.parse_string(text))
	Fakes.run_until(p, func() -> bool: return p.rides.ride(r.id) == null, 3000)
	assert_null(p.rides.ride(r.id), "the loaded ride still went by itself")
	_ledger_ok(p)
