# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Loans: borrow, repay, the limit, monthly interest in the ledger
## (DESIGN 13.5, ECONOMY 9).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

var _lib: DefLibrary


func before_each() -> void:
	_lib = DefLoader.new().load_all()


func _park(loan: int, max_loan: int, rate: int) -> Park:
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	def.loan = loan
	def.max_loan = max_loan
	def.loan_rate = rate
	var p: Park = Park.new(_lib, 3)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, def)
	return p


func test_interest_formula_matches_the_example() -> void:
	assert_eq(Finance.monthly_interest(2000000, 600), 10000, "$20,000 at 6% is $100 a month")
	assert_eq(Finance.monthly_interest(1, 600), 0)
	assert_eq(Finance.monthly_interest(1500000, 700), (1500000 * 700 + 60000) / 120000)
	assert_eq(Finance.monthly_interest(0, 900), 0)


func test_starting_loan_is_in_the_starting_cash() -> void:
	var p: Park = _park(1000000, 2500000, 600)
	assert_eq(p.finance.loan, 1000000)
	assert_eq(p.finance.max_loan, 2500000)
	assert_eq(p.finance.cash, 5000000, "no ledger entry for the starting loan")
	assert_true(p.finance.ledger_matches())


func test_borrow_and_repay_in_steps_up_to_the_limit() -> void:
	var p: Park = _park(1000000, 2500000, 600)
	var cash: int = p.finance.cash
	assert_eq(p.check(ParkArea.take_loan(50000)).error, "bad_value", "not a step of $1,000")
	assert_eq(p.check(ParkArea.take_loan(1600000)).error, "loan_limit")
	assert_eq(p.check(ParkArea.take_loan(-100000)).error, "bad_value")
	var got: CommandResult = p.execute(ParkArea.take_loan(1500000))
	assert_true(got.ok, got.error)
	assert_eq(p.finance.loan, 2500000)
	assert_eq(p.finance.cash, cash + 1500000)
	assert_eq(int(p.finance.month_totals(0)["L02"]), 1500000)
	assert_eq(p.check(ParkArea.take_loan(100000)).error, "loan_limit")
	assert_eq(p.check(ParkArea.repay_loan(2600000)).error, "over_loan")
	assert_true(p.execute(ParkArea.repay_loan(500000)).ok)
	assert_eq(p.finance.loan, 2000000)
	assert_eq(int(p.finance.month_totals(0)["L03"]), -500000)
	assert_true(p.finance.ledger_matches())
	var news: Array[Dictionary] = p.events.drain()
	var kinds: PackedStringArray = PackedStringArray()
	for e: Dictionary in news:
		kinds.append(str(e["kind"]))
	assert_true(kinds.has("park.loan_taken") and kinds.has("park.loan_repaid"))


func test_repaying_needs_the_cash() -> void:
	var p: Park = _park(2000000, 2000000, 600)
	p.finance.add(p, "L33", -4950000)
	assert_eq(p.check(ParkArea.repay_loan(100000)).error, "no_cash")
	assert_eq(p.finance.cash, 50000)


func test_a_park_without_loans_refuses() -> void:
	var p: Park = _park(0, 0, 0)
	assert_eq(p.check(ParkArea.take_loan(100000)).error, "no_loans")
	p.finance.enabled = false
	assert_eq(p.check(ParkArea.take_loan(100000)).error, "money_off")


func test_interest_is_charged_at_each_month_end() -> void:
	var p: Park = _park(2000000, 5000000, 600)
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
	assert_eq(p.finance.source_total("L32", 0, 1), -10000, "last month's interest")
	assert_true(p.finance.ledger_matches())


func test_loans_survive_a_save() -> void:
	var p: Park = _park(1000000, 4000000, 750)
	p.execute(ParkArea.take_loan(300000))
	var f: Finance = Finance.new()
	assert_true(f.from_dict(p, p.finance.to_dict()))
	assert_eq(f.loan, 1300000)
	assert_eq(f.max_loan, 4000000)
	assert_eq(f.loan_rate, 750)
	var g: Finance = Finance.new()
	var bad: Dictionary = p.finance.to_dict()
	bad["loan_rate"] = 999999
	bad["max_loan"] = -5
	assert_true(g.from_dict(p, bad))
	assert_eq(g.loan_rate, 0)
	assert_eq(g.max_loan, 0)
