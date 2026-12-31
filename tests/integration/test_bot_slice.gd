# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The autopilot plays the slice (SCENARIOS 24) from the first tick through
## commands only. These checks read the shared run, which the bot's day hook
## watched every game day.

const SharedRun: GDScript = preload("res://tools/bot/shared_run.gd")


func _run() -> SharedRun.Run:
	var run: SharedRun.Run = SharedRun.get_run()
	if not run.problems.is_empty():
		print("SKIP bot slice: %s" % run.problems[0])
		return null
	return run


func test_the_bot_builds_the_park() -> void:
	var run: SharedRun.Run = _run()
	if run == null:
		return
	var park: Park = run.park
	assert_true(park.rides.ids.size() >= 3, "fewer than three rides were built")
	assert_true(park.stalls.ids.size() >= 4, "fewer than four stalls were built")
	assert_true(park.staff.ids.size() >= 3, "fewer than three staff were hired")
	var open_rides: int = 0
	for id: int in park.rides.ids:
		if park.rides.ride(id).state == Ride.State.OPEN:
			open_rides += 1
	assert_true(open_rides >= 3, "fewer than three rides are open")
	# Every command the bot sent before day 2 worked, bar the ones it expects to fail.
	var bad: PackedStringArray = PackedStringArray()
	for failure: Dictionary in run.bot.failures:
		if int(failure["tick"]) < SimClock.TICKS_PER_DAY:
			bad.append("%s: %s %s" % [failure["type"], failure["error"], str(failure["data"])])
	assert_true(bad.is_empty(), "setup commands failed: " + "; ".join(bad))


func test_guests_come_and_pay() -> void:
	var run: SharedRun.Run = _run()
	if run == null:
		return
	assert_true(run.watch.max_guests >= 100, "the park never held 100 guests (best %d)" % run.watch.max_guests)
	var income: int = 0
	for id: int in run.park.rides.ids:
		income += run.park.rides.ride(id).riders_total
	assert_true(income > 0, "nobody rode anything")
	print("bot run: %.1f s, %d ticks (%.1f game months), best guests %d, cash %d, coaster %s" % [run.seconds, run.park.clock.tick, float(run.park.clock.tick) / float(SimClock.TICKS_PER_MONTH), run.watch.max_guests, run.park.finance.cash, run.bot.coaster_state])


func test_the_bot_wins_the_slice() -> void:
	var run: SharedRun.Run = _run()
	if run == null:
		return
	var state: int = int(run.park.scenario.outcome)
	assert_eq(state, int(ScenarioState.Outcome.WON), "outcome %d after %d ticks, guests %d, cash %d (0 playing, 1 won, 2 lost). Bot notes: %s" % [
		state, run.park.clock.tick, run.park.guests.in_park, run.park.finance.cash, " | ".join(run.bot.notes)])


func test_the_coaster_opens() -> void:
	var run: SharedRun.Run = _run()
	if run == null:
		return
	assert_eq(run.bot.coaster_state, "open", "coaster state is %s" % run.bot.coaster_state)


func test_cash_always_equals_the_ledger() -> void:
	var run: SharedRun.Run = _run()
	if run == null:
		return
	for line: String in run.watch.problems:
		if line.contains("ledger"):
			fail(line)
	assert_true(run.park.finance.ledger_ok, "Finance.ledger_ok went false at a month end")
	assert_true(run.park.finance.ledger_matches())
	assert_true(run.park.finance.cash > -1000000000, "cash is absurd")


func test_no_guest_is_stuck() -> void:
	var run: SharedRun.Run = _run()
	if run == null:
		return
	for line: String in run.watch.problems:
		if line.contains("stuck"):
			fail(line)


func test_counts_never_go_negative_and_lists_agree() -> void:
	var run: SharedRun.Run = _run()
	if run == null:
		return
	for line: String in run.watch.problems:
		if not line.contains("stuck") and not line.contains("ledger"):
			fail(line)
