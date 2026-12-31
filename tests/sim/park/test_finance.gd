# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ledger (DESIGN 13.2 to 13.4), daily parts and the park commands.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func test_ledger_always_sums_to_cash() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	assert_eq(f.ledger_sum(), 5000000)
	f.add(p, "L11", 290, 3)
	f.add(p, "L20", -450000, 3)
	p.clock.tick = SimClock.TICKS_PER_MONTH * 2 + 5
	f.add(p, "L16", 1000, 3)
	f.add(p, "L99", 1000000, 0)
	assert_eq(f.cash, 5000000 + 290 - 450000 + 1000, "an unknown category moves nothing")
	assert_eq(f.ledger_sum(), f.cash)
	assert_eq(f.ledger_sum() - int(f.totals_of(0).get("L01", 0)), f.cash - f.opening_cash)
	assert_true(f.ledger_matches())


func test_month_totals_sources_and_counts() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	f.add(p, "L11", 300, 4)
	f.add(p, "L11", 300, 4)
	f.add(p, "L11", 500, 5)
	assert_eq(int(f.month_totals(0)["L11"]), 1100)
	assert_eq(f.source_total("L11", 4, 0), 600)
	assert_eq(f.source_count("L11", 4, 0), 2)
	p.clock.tick = SimClock.TICKS_PER_MONTH - 1
	f.end_month(p)
	p.clock.tick += 1
	f.add(p, "L11", 700, 4)
	assert_eq(f.source_total("L11", 4, 0), 700)
	assert_eq(f.source_total("L11", 4, 1), 600, "last month")
	assert_eq(f.source_this_year(p, "L11", 4), 1300)
	assert_eq(f.category_name("L27"), "Stock")
	assert_eq(f.category_kind("L01"), "financing")
	assert_eq(f.profit_of(0), 1100)


func test_daily_parts_add_up_to_the_monthly_amount() -> void:
	for monthly: int in [3000, 2500, 12001, 7, 0]:
		var total: int = 0
		for day: int in range(1, 9):
			total += Finance.daily_part(monthly, day)
		assert_eq(total, monthly)
	assert_eq(Finance.daily_part(3000, 1), 375)


func test_month_end_checks_the_ledger_and_counts_negative_months() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	f.add(p, "L33", -6000000)
	for m: int in 3:
		p.clock.tick = (m + 1) * SimClock.TICKS_PER_MONTH - 1
		f.end_month(p)
	assert_eq(f.negative_month_ends, 3)
	assert_true(f.ledger_ok)
	f.cash += 1
	f.end_month(p)
	assert_false(f.ledger_ok, "a cash change outside the ledger is caught")


func test_statement_for_the_year() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	f.add(p, "L11", 1000, 1)
	f.add(p, "L25", -400, 1)
	p.clock.tick = SimClock.TICKS_PER_MONTH - 1
	f.end_month(p)
	var s: Dictionary = f.statement(p, 0)
	assert_eq(int(s["year"]), 1)
	assert_eq((s["months"] as Array).size(), 2, "the closed month and the running one")
	assert_eq(int(s["months"][1]["cash"]), -1, "still open")
	assert_eq(int(s["months"][0]["month"]), 2, "the park starts in March")
	assert_eq(int(s["profit"]), 600)
	assert_eq(int(s["months"][0]["cash"]), f.cash)


func test_money_off_changes_nothing() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	f.enabled = false
	f.add(p, "L20", -999999999)
	assert_eq(f.cash, 5000000)
	assert_true(f.can_pay(999999999))


func test_save_round_trip_and_refusals() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	f.add(p, "L11", 300, 4)
	p.clock.tick = SimClock.TICKS_PER_MONTH - 1
	f.end_month(p)
	var text: String = JSON.stringify(f.to_dict(), "", true, true)
	var copy: Finance = Finance.new()
	assert_true(copy.from_dict(p, JSON.parse_string(text)))
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text)
	assert_eq(copy.ledger_sum(), copy.cash)
	var bad: Dictionary = JSON.parse_string(text)
	(bad["months"][0]["cat"] as Dictionary)["L01"] = 0.5
	assert_false(copy.from_dict(p, bad))
	bad = JSON.parse_string(text)
	(bad["months"][0]["src"] as Dictionary)["L99:1"] = 5
	assert_false(copy.from_dict(p, bad))


func test_park_commands() -> void:
	var p: Park = Fakes.park()
	assert_true(p.execute(ParkArea.park_rename("  Sunny Fields ")).ok)
	assert_eq(p.park_name, "Sunny Fields")
	assert_eq(p.check(ParkArea.park_rename("")).error, "bad_name")
	assert_eq(p.check(ParkArea.park_open(true)).error, "")
	p.execute(ParkArea.park_open(true))
	assert_true(p.scenario.park_open)
	assert_eq(p.check({"type": "park_open", "open": 1}).error, "bad_value")
	assert_eq(p.check(ParkArea.entrance_fee(500)).error, "price_fixed", "rides only parks charge no entry")
	p.finance.admission = "both"
	assert_eq(p.check(ParkArea.entrance_fee(525)).error, "bad_value", "steps of 50 cents")
	assert_eq(p.check(ParkArea.entrance_fee(10050)).error, "bad_value")
	assert_true(p.execute(ParkArea.entrance_fee(450)).ok)
	assert_eq(p.finance.entrance_fee, 450)
