# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The checked number reads every load goes through (ARCHITECTURE 11), after
## they were made quicker: a float must be a finite whole number in range, an
## int must be in range, anything else falls back. And the ledger load, which
## checks each source key once, still refuses a bad key in any month.

const HUGE: float = 1.0e300


func test_checked_read_takes_whole_floats_and_ints_in_range() -> void:
	assert_true(CheckedRead.is_int_in(3.0, 0, 5))
	assert_true(CheckedRead.is_int_in(0.0, 0, 5))
	assert_true(CheckedRead.is_int_in(5.0, 0, 5))
	assert_true(CheckedRead.is_int_in(-2.0, -2, 5))
	assert_true(CheckedRead.is_int_in(3, 0, 5))
	assert_eq(CheckedRead.int_at({"a": 4.0}, "a", 0, 5, -1), 4)
	assert_eq(CheckedRead.int_at({"a": 4}, "a", 0, 5, -1), 4)
	assert_eq(CheckedRead.int_at({"a": -3.0}, "a", -5, 5, 9), -3)


func test_checked_read_refuses_what_is_not_a_whole_number_in_range() -> void:
	for bad: Variant in [3.5, -0.25, 6.0, -1.0, NAN, INF, -INF, HUGE, -HUGE, 6, -1, "3", true, null, [3], {"a": 3}]:
		assert_false(CheckedRead.is_int_in(bad, 0, 5), "is_int_in took %s" % str(bad))
		assert_eq(CheckedRead.int_at({"a": bad}, "a", 0, 5, 7), 7, "int_at took %s" % str(bad))
	assert_eq(CheckedRead.int_at({}, "a", 0, 5, 7), 7)


func test_sim_read_matches_checked_read() -> void:
	for v: Variant in [3.0, 0.0, 5.0, 3, 3.5, 6.0, -1.0, NAN, INF, -INF, HUGE, "3", false, null]:
		assert_eq(SimRead.is_int_in(v, 0, 5), CheckedRead.is_int_in(v, 0, 5), "differ on %s" % str(v))
		assert_eq(SimRead.int_at({"a": v}, "a", 0, 5, 7), CheckedRead.int_at({"a": v}, "a", 0, 5, 7), "int_at differ on %s" % str(v))
	assert_eq(SimRead.int_at({"a": 1.0e15}, "a", 0, SimRead.MAX_CENTS, 0), 1000000000000000)
	assert_eq(SimRead.int_at({"a": 1.0e15 + 2.0}, "a", 0, SimRead.MAX_CENTS, 0), 0)


func test_command_input_refuses_infinities_and_numbers_past_exact() -> void:
	assert_true(CommandInput.is_int(4.0, 0, 5))
	assert_false(CommandInput.is_int(INF, 0, 5))
	assert_false(CommandInput.is_int(-INF, 0, 5))
	assert_false(CommandInput.is_int(NAN, 0, 5))
	assert_false(CommandInput.is_int(INF, -9223372036854775807, 9223372036854775807))
	assert_false(CommandInput.is_int(1.0e17, 0, 9223372036854775807))
	assert_true(CommandInput.is_int(9007199254740992.0, 0, 9223372036854775807))


func test_the_ledger_loads_a_key_seen_in_many_months_and_refuses_a_bad_one_late() -> void:
	var months: Array = []
	for m: int in 5:
		months.append({"cat": {"L11": 100.0 + m}, "src": {"L11:3": 100.0 + m}, "cnt": {"L11:3": 2.0}})
	var f: Finance = Finance.new()
	assert_true(f.from_dict(null, {"months": months, "cash": 500.0}))
	assert_eq(f.to_dict()["months"].size(), 5)
	assert_eq(int(f.to_dict()["months"][4]["src"]["L11:3"]), 104)
	# A key good in the first months and a bad one in the last: refused.
	var bad_months: Array = months.duplicate(true)
	bad_months[4]["src"]["L11:x"] = 5.0
	assert_false(Finance.new().from_dict(null, {"months": bad_months}))
	# A good key with a bad amount in a later month: refused too.
	var bad_amount: Array = months.duplicate(true)
	bad_amount[3]["src"]["L11:3"] = 1.5
	assert_false(Finance.new().from_dict(null, {"months": bad_amount}))
	# A count below zero is refused, an amount below zero is not.
	var neg_count: Array = months.duplicate(true)
	neg_count[2]["cnt"]["L11:3"] = -1.0
	assert_false(Finance.new().from_dict(null, {"months": neg_count}))
	var neg_amount: Array = months.duplicate(true)
	neg_amount[2]["src"]["L11:3"] = -1.0
	assert_true(Finance.new().from_dict(null, {"months": neg_amount}))
	# A source key in the category list, or a category key that is a source
	# key, is refused.
	var src_as_cat: Array = months.duplicate(true)
	src_as_cat[1]["cat"]["L11:3"] = 1.0
	assert_false(Finance.new().from_dict(null, {"months": src_as_cat}))
	var cat_as_src: Array = months.duplicate(true)
	cat_as_src[1]["src"]["L11"] = 1.0
	assert_false(Finance.new().from_dict(null, {"months": cat_as_src}))
