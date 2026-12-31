# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The day and month ends do less work but give the same numbers: the ledger
## check keeps the sum of closed months, and park value is worked out once in
## a tick's ends.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## Every month's categories added up from scratch, as the check did before.
func _full_sum(f: Finance) -> int:
	var total: int = 0
	for month: int in range(0, f.current_month + 1):
		var t: Dictionary = f.totals_of(month)
		for category: String in Finance.CATEGORIES:
			total += int(t.get(category, 0))
	return total


func test_the_ledger_sum_matches_a_full_sum_over_many_months() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	for month: int in 6:
		f.add(p, "L11", 300 + month, 4)
		f.add(p, "L25", -1000 * month, 2)
		assert_eq(f.ledger_sum(), _full_sum(f), "month %d, before its end" % month)
		p.clock.tick = (month + 1) * SimClock.TICKS_PER_MONTH - 1
		f.end_month(p)
		assert_true(f.ledger_ok, "month %d" % month)
		p.clock.tick += 1
	assert_eq(f.ledger_sum(), f.cash)
	assert_eq(f.ledger_sum(), _full_sum(f))


func test_the_ledger_sum_is_right_after_a_load_and_after_booking_into_an_old_month() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	for month: int in 4:
		f.add(p, "L11", 500, 1)
		p.clock.tick = (month + 1) * SimClock.TICKS_PER_MONTH - 1
		f.end_month(p)
		p.clock.tick += 1
	assert_eq(f.ledger_sum(), f.cash)
	# A loaded copy starts its kept sum again.
	var copy: Finance = Finance.new()
	assert_true(copy.from_dict(p, JSON.parse_string(JSON.stringify(f.to_dict()))))
	assert_eq(copy.ledger_sum(), copy.cash)
	assert_eq(copy.ledger_sum(), f.ledger_sum())
	# A booking into a month already counted (the clock set back, as only a
	# test does) is still counted.
	p.clock.tick = SimClock.TICKS_PER_MONTH + 3
	f.add(p, "L11", 777, 1)
	assert_eq(f.ledger_sum(), f.cash)
	assert_eq(f.ledger_sum(), _full_sum(f))


func test_park_value_is_kept_only_inside_one_tick_s_ends() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.stall_place("burger_stall", 13, 18, 1))
	assert_true(placed.ok)
	var stall: Stall = park.stalls.stall(int(placed.data["id"]))
	var before: int = ParkHistory.park_value(park)
	# Outside the ends every read works it out again.
	stall.paid += 100000
	var after: int = ParkHistory.park_value(park)
	assert_eq(after, before + 100000)
	# Inside the ends the first read is kept for the rest of that tick.
	park.history.begin_ends()
	assert_eq(ParkHistory.park_value(park), after)
	stall.paid += 100000
	assert_eq(ParkHistory.park_value(park), after, "kept within the tick's ends")
	park.clock.tick += 1
	assert_eq(ParkHistory.park_value(park), after + 100000, "another tick works it out again")
	park.history.end_ends()
	stall.paid += 100000
	assert_eq(ParkHistory.park_value(park), after + 200000, "after the ends nothing is kept")


func test_a_month_end_records_the_same_park_value_as_a_fresh_read() -> void:
	var park: Park = Fixture.make_park()
	assert_true(park.execute(RideArea.stall_place("burger_stall", 13, 18, 1)).ok)
	park.clock.tick = SimClock.TICKS_PER_MONTH - 1
	var want: int = ParkHistory.park_value(park)
	park.tick()
	var values: PackedInt64Array = park.history.monthly("park_value")
	assert_eq(values.size(), 1)
	assert_eq(int(values[0]), want)
	assert_false(park.history._value_on, "nothing is kept after the tick")


func test_reading_the_ledger_sum_fills_nothing() -> void:
	var p: Park = Fakes.park()
	var f: Finance = p.finance
	for month: int in 3:
		f.add(p, "L11", 400, 1)
		p.clock.tick = (month + 1) * SimClock.TICKS_PER_MONTH - 1
		# Before any month end nothing is kept, and a read keeps it that way.
		if month == 0:
			var want: int = f.ledger_sum()
			assert_eq(f._sum_upto, 0, "a read keeps no sum")
			assert_eq(f._sum_before, 0)
			assert_eq(want, f.cash)
		f.end_month(p)
		p.clock.tick += 1
	var upto: int = f._sum_upto
	var before: int = f._sum_before
	assert_true(upto > 0, "the month end keeps the closed months")
	f.add(p, "L11", 900, 1)
	assert_eq(f.ledger_sum(), f.cash)
	assert_true(f.ledger_matches())
	assert_eq(f._sum_upto, upto, "reads leave the kept sum as it was")
	assert_eq(f._sum_before, before)
	# A loaded copy keeps nothing until its own month end, and its reads add
	# up every month.
	var copy: Finance = Finance.new()
	assert_true(copy.from_dict(p, JSON.parse_string(JSON.stringify(f.to_dict()))))
	assert_eq(copy.ledger_sum(), f.cash)
	assert_eq(copy._sum_upto, 0)
	assert_eq(copy._sum_before, 0)


func test_reading_park_value_outside_the_ends_fills_nothing() -> void:
	var park: Park = Fixture.make_park()
	assert_true(park.execute(RideArea.stall_place("burger_stall", 13, 18, 1)).ok)
	var h: ParkHistory = park.history
	var on: bool = h._value_on
	var at: int = h._value_tick
	var kept: int = h._value
	ParkHistory.park_value(park)
	ParkHistory.company_value(park)
	assert_eq(h._value_on, on)
	assert_eq(h._value_tick, at)
	assert_eq(h._value, kept)
