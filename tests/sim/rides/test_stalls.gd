# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Stalls and restrooms (DESIGN 11, ECONOMY 3, 4.4, 6).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _stall(p: Park, def_id: String) -> Stall:
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var result: CommandResult = p.execute(RideArea.stall_place(def_id, 5, 5, 2))
	assert_true(result.ok, result.error)
	return p.stalls.stall(int(result.data["id"]))


func test_place_pays_and_starts_at_the_suggested_price() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall")
	assert_eq(p.finance.cash, 5000000 - 120000)
	assert_eq(p.finance.source_total("L21", s.id, 0), -120000)
	assert_eq(s.price, 630, "90% of $7.00")
	assert_eq(p.stalls.fair_price(p, s), 700)
	assert_ne(s.node, 0, "the path in front is found")
	assert_eq(p.check(RideArea.stall_place("burger_stall", 5, 5, 2)).error, "blocked")
	assert_eq(p.check(RideArea.stall_place("nope", 8, 8, 0)).error, "unknown_id")


func test_serves_one_at_a_time_and_books_stock() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall")
	var fake: Variant = p.guests
	var people: PackedInt32Array = fake.make(7)
	for i: int in 7:
		assert_eq(p.stalls.join(p, s, people[i]), i < 6, "six wait at most")
	p.tick()
	assert_eq(s.serving.size(), 1)
	assert_eq(s.queue.size(), 5)
	for i: int in 80:
		p.tick()
	assert_eq(int(fake.served_count), 1, "one every 4 s")
	assert_eq(p.finance.source_total("L12", s.id, 0), 630)
	assert_eq(p.finance.source_total("L27", s.id, 0), -220)
	assert_eq(s.sold_total, 1)
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_restroom_serves_four_at_once() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "restroom")
	var fake: Variant = p.guests
	assert_eq(s.price, 0)
	for id: int in fake.make(5):
		p.stalls.join(p, s, id)
	p.tick()
	assert_eq(s.serving.size(), 4)
	assert_eq(p.check(RideArea.stall_price(s.id, 1100)).error, "bad_value", "fee at most $10.00")
	assert_true(p.check(RideArea.stall_price(s.id, 100)).ok)


func test_close_sends_the_line_away() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "soft_drink_stall")
	var fake: Variant = p.guests
	for id: int in fake.make(3):
		p.stalls.join(p, s, id)
	p.execute(RideArea.stall_open(s.id, false))
	assert_false(s.open)
	assert_eq((fake.dismissed as PackedInt32Array).size(), 3)
	assert_false(p.stalls.join(p, s, (fake.make(1) as PackedInt32Array)[0]))


func test_demolish_and_undo_refunds() -> void:
	var p: Park = Fakes.park()
	var placed: CommandResult
	Fakes.lay(p, [Vector2i(5, 6)], PathNode.KIND_PATH)
	placed = p.execute(RideArea.stall_place("burger_stall", 5, 5, 2))
	var s: Stall = p.stalls.stall(int(placed.data["id"]))
	assert_eq(p.check(placed.inverse[0]).refund, 120000)
	s.sold_total = 1
	assert_eq(p.check(placed.inverse[0]).error, "undo_blocked")
	assert_eq(p.check(RideArea.stall_demolish(s.id)).refund, 60000, "half back after a sale")
	p.execute(RideArea.stall_demolish(s.id))
	assert_eq(p.stalls.stall(s.id), null)
	assert_true(p.check(RideArea.stall_place("burger_stall", 5, 5, 2)).ok, "the tile is free again")
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_daily_running_cost_and_month_counters() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall")
	s.sold_this_month = 9
	for day: int in SimClock.DAYS_PER_MONTH:
		p.clock.tick = (day + 1) * SimClock.TICKS_PER_DAY - 1
		p.stalls.end_day(p)
	assert_eq(p.finance.source_total("L26", s.id, 0), -2500)
	assert_eq(s.sold_last_month, 9)
	assert_eq(s.sold_this_month, 0)


func test_save_round_trip() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall")
	var fake: Variant = p.guests
	for id: int in fake.make(3):
		p.stalls.join(p, s, id)
	p.tick()
	var text: String = JSON.stringify(p.stalls.to_dict(), "", true, true)
	var copy: StallStore = StallStore.new()
	assert_true(copy.from_dict(p, JSON.parse_string(text)))
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text)
	# A stall with no readable tile is dropped, not the whole save.
	assert_true(copy.from_dict(Fakes.park(), {"stalls": [{"id": 1, "def": "burger_stall", "tile": [1]}]}))
	assert_eq(copy.ids.size(), 0)
	assert_false(copy.from_dict(p, {"stalls": ["x"]}))
