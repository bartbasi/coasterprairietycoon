# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride extras (FEATURES F4): prices, the command and its refusals, B, the
## night lights, padded seats, splash jets, running cost, save and load.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _park() -> Park:
	var p: Park = Fakes.park()
	(p.defs.rides["carousel"] as RideDef).extras = PackedStringArray(["lights", "effects", "seats"])
	return p


func _carousel(p: Park) -> Ride:
	var result: CommandResult = p.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(result.ok, result.error)
	return p.rides.ride(int(result.data.get("id", 0)))


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(q, SaveStore.last_error)
	return q


func test_fitting_lights() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var run: int = p.rides.monthly_cost(r)
	var bonus: int = int(RideBonus.compute(p, r)["total"])
	assert_eq(RideStore.extra_price(r.def, "lights"), 67500, "15% of $4,500")
	var result: CommandResult = p.execute(RideArea.ride_extra(r.id, "lights"))
	assert_true(result.ok, result.error)
	assert_eq(p.finance.cash, cash - 67500)
	assert_eq(r.paid, paid + 67500, "counted for refunds")
	assert_eq(p.finance.source_total("L20", r.id, 0), -450000 - 67500, "ride building")
	assert_true(RideStore.has_extra(r, "lights"))
	assert_eq(p.rides.monthly_cost(r), run + 500, "$5 a month")
	assert_eq(int(RideBonus.compute(p, r)["total"]), mini(RideBonus.CAP_FLAT, bonus + 10), "B + 0.10")
	assert_true(r.bonus_dirty, "worked out again soon")
	assert_eq(p.check(RideArea.ride_extra(r.id, "lights")).error, "has_extra")
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_refusals() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	assert_eq(p.check(RideArea.ride_extra(r.id, "splash")).error, "not_extra", "not on its list")
	assert_eq(p.check(RideArea.ride_extra(r.id, "rockets")).error, "bad_value")
	assert_eq(p.check(RideArea.ride_extra(99, "lights")).error, "unknown_id")
	(r.def as RideDef).extras = PackedStringArray(["lights", "effects", "seats", "splash"])
	for extra: String in ["lights", "effects", "seats"]:
		assert_true(p.execute(RideArea.ride_extra(r.id, extra)).ok, extra)
	assert_eq(p.check(RideArea.ride_extra(r.id, "splash")).error, "extras_full", "three at most")
	var q: Park = _park()
	var s: Ride = _carousel(q)
	q.finance.add(q, "L16", -q.finance.cash)
	assert_eq(q.check(RideArea.ride_extra(s.id, "lights")).error, "no_cash")
	assert_eq(s.extras, 0, "checks change nothing")


func test_extras_stay_inside_the_flat_cap() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	r.extras = 1 | 2
	assert_eq(RideStore.extras_bonus(r), 25)
	assert_true(int(RideBonus.compute(p, r)["total"]) <= RideBonus.CAP_FLAT)


func test_lights_lift_the_appeal_only_at_night() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	p.day_night.enabled = true
	for t: int in [1000, 8000]:
		p.clock.tick = t
		r.extras = 0
		var plain: int = p.rides.appeal(p, r)
		r.extras = 1
		var lit: int = p.rides.appeal(p, r)
		if DayNight.is_night_at(t):
			assert_eq(lit, plain * 1100 / 1000, "× 1.10 at night")
		else:
			assert_eq(lit, plain, "the same by day")
	assert_true(DayNight.is_night_at(8000), "8000 is a night tick")


func test_padded_seats_soften_the_ride() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	var i: int = r.intensity
	var n: int = r.nausea
	var e: int = r.excitement
	assert_true(p.execute(RideArea.ride_extra(r.id, "seats")).ok)
	assert_eq(r.intensity, (i * 95 + 50) / 100)
	assert_eq(r.nausea, (n * 90 + 50) / 100)
	assert_eq(r.excitement, e, "E is the same")


func test_splash_jets_bring_the_warm_lift_down_to_22() -> void:
	var p: Park = _park()
	var def: RideDef = p.defs.rides["carousel"]
	def.category = "water"
	def.extras = PackedStringArray(["splash"])
	var r: Ride = _carousel(p)
	p.weather.temperature = 23
	var plain: int = p.rides.appeal(p, r)
	assert_true(p.execute(RideArea.ride_extra(r.id, "splash")).ok)
	var wet: int = p.rides.appeal(p, r)
	assert_true(wet > plain, "at 23 °C")
	p.weather.temperature = 27
	var hot: int = p.rides.appeal(p, r)
	r.extras = 0
	assert_eq(p.rides.appeal(p, r), hot, "at 26 °C or more every water ride has it")


func test_save_and_load() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	assert_false(JSON.stringify(SaveStore.park_to_dict(p)).contains("\"extras\""), "none writes nothing")
	assert_true(p.execute(RideArea.ride_extra(r.id, "effects")).ok)
	assert_eq(_reload(p).rides.ride(r.id).extras, 2)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	for bad: Variant in [8, 15, -1, 99, "x", 1.5, null]:
		var copy: Dictionary = data.duplicate(true)
		for item: Dictionary in copy["rides"]["rides"]:
			item["extras"] = bad
		var q: Park = SaveStore.park_from_dict(copy, p.defs)
		assert_not_null(q, SaveStore.last_error)
		var got: int = q.rides.ride(r.id).extras
		assert_true(got & 8 == 0, "splash is not on its list: %s" % str(bad))
		assert_true(RideStore.extra_count(q.rides.ride(r.id)) <= 3)
