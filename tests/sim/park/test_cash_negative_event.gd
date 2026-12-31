# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## finance.cash_negative comes at every month end below zero, with the count
## and how many more would lose the park (DESIGN 13.6, 20.5). A pure event:
## nothing new is saved.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _slice() -> Park:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 1)
	p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
	return p


## Plays to the end of month m (0 based) and returns its cash events.
func _month_end(p: Park, m: int) -> Array[Dictionary]:
	p.events.drain()
	p.clock.tick = (m + 1) * SimClock.TICKS_PER_MONTH - 1
	p.tick()
	var out: Array[Dictionary] = []
	for e: Dictionary in p.events.drain():
		if e["kind"] == "finance.cash_negative":
			out.append(e["data"])
	return out


func test_every_negative_month_end_says_how_many_are_left() -> void:
	var p: Park = _slice()
	p.finance.add(p, "L33", -60000000)
	var lefts: Array[int] = []
	for m: int in 3:
		var events: Array[Dictionary] = _month_end(p, m)
		assert_eq(events.size(), 1, "one event at month end %d" % (m + 1))
		if events.size() != 1:
			return
		assert_eq(int(events[0]["count"]), m + 1)
		assert_true(int(events[0]["cash"]) < 0)
		lefts.append(int(events[0]["left"]))
	assert_eq(lefts, [2, 1, 0] as Array[int])
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.LOST, "lost at the third")


func test_a_positive_month_end_starts_the_count_again() -> void:
	var p: Park = _slice()
	p.finance.add(p, "L33", -60000000)
	_month_end(p, 0)
	p.finance.add(p, "L16", 120000000)
	assert_eq(_month_end(p, 1).size(), 0, "nothing said above zero")
	assert_eq(p.finance.negative_month_ends, 0)
	p.finance.add(p, "L33", -120000000)
	var events: Array[Dictionary] = _month_end(p, 2)
	assert_eq(int(events[0]["count"]), 1)
	assert_eq(int(events[0]["left"]), 2)


func test_where_the_park_cannot_be_lost_left_is_minus_one() -> void:
	var p: Park = _slice()
	p.scenario.def.no_loss = true
	p.finance.add(p, "L33", -60000000)
	for m: int in 4:
		var events: Array[Dictionary] = _month_end(p, m)
		assert_eq(events.size(), 1)
		assert_eq(int(events[0]["count"]), m + 1)
		assert_eq(int(events[0]["left"]), -1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING)
	# A park with no goal (a sandbox) only warns.
	var sandbox: Park = Fakes.park()
	assert_false(sandbox.scenario.cash_rule_applies())


func test_money_off_says_nothing_and_nothing_new_is_saved() -> void:
	var p: Park = _slice()
	p.finance.add(p, "L33", -60000000)
	var keys_before: Array = p.finance.to_dict().keys()
	p.finance.enabled = false
	assert_eq(_month_end(p, 0).size(), 0)
	p.finance.enabled = true
	_month_end(p, 1)
	var keys_after: Array = p.finance.to_dict().keys()
	keys_before.sort()
	keys_after.sort()
	assert_eq(keys_after, keys_before, "the same saved fields")
