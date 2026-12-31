# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Overhaul (FEATURES F5): 35% of the build price, closed for 3 game days,
## back with condition 100 and the age of a ride 3 months old, save and load
## in the middle, and the refusals.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const MONTH: int = SimClock.TICKS_PER_MONTH


## An open carousel that has run for `age` months.
func _old_carousel(p: Park, age: int) -> Ride:
	var r: Ride = Fakes.connected_carousel(p)
	assert_true(p.execute(RideArea.ride_open(r.id)).ok)
	r.age_start = age
	r.condition = 40
	return r


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(q, SaveStore.last_error)
	return q


func test_an_old_ride_comes_back_good_as_new() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _old_carousel(p, 48)
	var r0: int = r.def.reliability
	var cash: int = p.finance.cash
	assert_eq(RideStore.overhaul_price(r), 157500, "35% of $4,500")
	var result: CommandResult = p.execute(RideArea.ride_overhaul(r.id))
	assert_true(result.ok, result.error)
	assert_eq(p.finance.cash, cash - 157500)
	assert_eq(r.state, Ride.State.CLOSED, "closed at once")
	var start: int = p.clock.tick
	assert_eq(r.overhaul_until, start + 3600)
	assert_eq(p.check(RideArea.ride_open(r.id)).error, "overhaul")
	assert_eq(p.check(RideArea.ride_overhaul(r.id)).error, "overhaul")
	while p.clock.tick < start + 3599:
		p.tick()
	assert_eq(r.overhaul_until, start + 3600, "not before 3,600 ticks")
	var n: int = 0
	while r.overhaul_until != 0 and n < 10:
		p.tick()
		n += 1
	assert_eq(r.overhaul_until, 0)
	assert_true(p.clock.tick - start <= 3601, "back after 3,600 ticks")
	assert_eq(r.condition, 100)
	assert_eq(r.state, Ride.State.CLOSED, "stays closed until opened")
	assert_eq(r.age_months(p.clock.tick), 3)
	assert_eq(RideMath.age_factor(r.age_months(p.clock.tick)), 100, "1.00, not the 1.10 of a new ride")
	assert_eq(p.rides.reliability(p, r), r0 - 1)
	assert_true(p.execute(RideArea.ride_open(r.id)).ok)
	p.clock.tick += 8 * MONTH
	assert_eq(r.age_months(p.clock.tick), 3 + 8)
	assert_eq(RideMath.age_factor(r.age_months(p.clock.tick)), 100)
	assert_eq(p.rides.reliability(p, r), RideMath.reliability(r0, 11))
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_a_young_ride_is_refused() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _old_carousel(p, 23)
	var no: CommandResult = p.check(RideArea.ride_overhaul(r.id))
	assert_eq(no.error, "too_young")
	assert_eq(int(no.data["age"]), 23)
	r.age_start = 24
	assert_true(p.check(RideArea.ride_overhaul(r.id)).ok)
	assert_eq(p.check(RideArea.ride_overhaul(99)).error, "unknown_id")
	p.finance.add(p, "L16", -p.finance.cash)
	assert_eq(p.check(RideArea.ride_overhaul(r.id)).error, "no_cash")


func test_the_queue_leaves_when_it_goes() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _old_carousel(p, 30)
	var fake: Variant = p.guests
	for g: int in fake.make(3):
		p.rides.join_queue(p, r, g)
	assert_true(p.execute(RideArea.ride_overhaul(r.id)).ok)
	assert_eq(r.queue.size(), 0, "the line is sent away")


func test_save_and_load_in_the_middle_ends_on_the_same_tick() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _old_carousel(p, 48)
	assert_false(JSON.stringify(SaveStore.park_to_dict(p)).contains("overhaul"), "nothing written before")
	assert_true(p.execute(RideArea.ride_overhaul(r.id)).ok)
	for i: int in 1000:
		p.tick()
	var q: Park = _reload(p)
	var r2: Ride = q.rides.ride(r.id)
	assert_eq(r2.overhaul_until, r.overhaul_until)
	assert_eq(r2.state, Ride.State.CLOSED)
	var n: int = 0
	while r.overhaul_until != 0 and n < 5000:
		p.tick()
		q.tick()
		n += 1
	assert_eq(r.overhaul_until, 0)
	assert_eq(r2.overhaul_until, 0, "the same tick")
	assert_eq(r2.overhaul_month, r.overhaul_month)
	assert_eq(r2.condition, 100)
	assert_eq(r2.age_months(q.clock.tick), r.age_months(p.clock.tick))
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	for bad: Variant in [-5, "x", 1.5, 1e300]:
		var copy: Dictionary = data.duplicate(true)
		for item: Dictionary in copy["rides"]["rides"]:
			item["overhaul_month"] = bad
			item["overhaul_until"] = bad
		var t: Park = SaveStore.park_from_dict(copy, p.defs)
		assert_not_null(t, SaveStore.last_error)
		assert_eq(t.rides.ride(r.id).overhaul_until, 0, "bad %s" % str(bad))
		assert_eq(t.rides.ride(r.id).overhaul_month, -1)
