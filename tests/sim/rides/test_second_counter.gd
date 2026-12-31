# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A second counter for a stall (FEATURES F8): twice the places, a line of
## 10, half again the running cost, 60% of the build cost once, and save
## and load.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _stall(p: Park, def_id: String) -> Stall:
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var result: CommandResult = p.execute(RideArea.stall_place(def_id, 5, 5, 2))
	assert_true(result.ok, result.error)
	return p.stalls.stall(int(result.data.get("id", 0)))


func test_buying_a_second_counter() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall")
	var cash: int = p.finance.cash
	var paid: int = s.paid
	assert_eq(StallStore.counter_price(s.def), 72000, "60% of $1,200")
	var result: CommandResult = p.execute(RideArea.stall_counter(s.id))
	assert_true(result.ok, result.error)
	assert_eq(result.cost, 72000)
	assert_eq(p.finance.cash, cash - 72000)
	assert_eq(p.finance.source_total("L21", s.id, 0), -120000 - 72000, "booked as stall building")
	assert_eq(s.paid, paid + 72000, "counted for refunds")
	assert_eq(s.counters, 2)
	assert_eq(StallStore.places_of(s), 2)
	assert_eq(StallStore.line_max(s), 10)
	assert_eq(StallStore.monthly_cost(s), 2500 * 3 / 2, "half again to run")
	assert_eq(p.check(RideArea.stall_counter(s.id)).error, "has_counter")
	assert_eq(p.check(RideArea.stall_counter(99)).error, "unknown_id")
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_only_stalls_and_shops_take_one() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "restroom")
	assert_eq(p.check(RideArea.stall_counter(s.id)).error, "not_counter")
	var kiosk: StallDef = Fakes.stall_def("info_kiosk", "shop", 100000, 1000, 50, 300, 4, 1)
	kiosk.umbrella_price = 1200
	assert_false(StallStore.takes_second_counter(kiosk), "the kiosk")
	var aid: StallDef = Fakes.stall_def("first_aid", "facility", 100000, 1000, 0, 0, 10, 2)
	assert_false(StallStore.takes_second_counter(aid), "first aid")
	assert_true(StallStore.takes_second_counter(p.defs.stall("soft_drink_stall")))


func test_no_cash() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall")
	p.finance.add(p, "L16", -p.finance.cash)
	assert_eq(p.check(RideArea.stall_counter(s.id)).error, "no_cash")


func test_two_counters_serve_twice_as_many() -> void:
	var sold: Array[int] = []
	for two: bool in [false, true]:
		var p: Park = Fakes.park()
		var s: Stall = _stall(p, "burger_stall")
		if two:
			assert_true(p.execute(RideArea.stall_counter(s.id)).ok)
		var fake: Variant = p.guests
		var people: PackedInt32Array = fake.make(12)
		var joined: int = 0
		for g: int in people:
			if p.stalls.join(p, s, g):
				joined += 1
		assert_eq(joined, 10 if two else 6, "the line holds 10 with two counters")
		for i: int in 60 * SimClock.TICKS_PER_SECOND / 3:
			p.tick()
		sold.append(int(fake.served_count))
	assert_eq(sold[1], sold[0] * 2, "twice the guests served in the same time")


func test_running_cost_by_the_day() -> void:
	var cost: Array[int] = []
	for two: bool in [false, true]:
		var p: Park = Fakes.park()
		var s: Stall = _stall(p, "burger_stall")
		if two:
			assert_true(p.execute(RideArea.stall_counter(s.id)).ok)
		for i: int in SimClock.TICKS_PER_MONTH:
			p.tick()
		cost.append(-p.finance.source_total("L26", s.id, 0) - p.finance.source_total("L26", s.id, 1))
	assert_eq(cost[1], cost[0] * 3 / 2)


func test_counters_save_and_old_saves_have_one() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall")
	var data: Dictionary = SaveStore.park_to_dict(p)
	assert_false((data["stalls"]["stalls"][0] as Dictionary).has("counters"), "one counter writes nothing")
	assert_true(p.execute(RideArea.stall_counter(s.id)).ok)
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(q.stalls.stall(s.id).counters, 2)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	data = JSON.parse_string(text)
	for bad: Variant in [3, 0, "two", 1.5]:
		data["stalls"]["stalls"][0]["counters"] = bad
		q = SaveStore.park_from_dict(data, p.defs)
		assert_eq(q.stalls.stall(s.id).counters, 1, "bad %s loads as one" % str(bad))
