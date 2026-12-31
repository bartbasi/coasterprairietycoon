# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The goal line in a big park (over 20 rides and stalls) whose cash changes at every
## read: the dearest ride search of a value goal must end, no search runs on after
## its answer, and a search nobody asks for any more does not hold back the line.

var _defs: DefLibrary


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	GoalStep.reset()
	NextStep.reset_search()


## A park of the Harbor Lights scenario (a value goal) with 23 stalls round the gate.
func _big_park(scenario: String = "s04_harbor_lights_pier") -> Park:
	var park: Park = Park.new(_defs, 5)
	park.scenario.start(park, _defs.scenarios.get(scenario))
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var stall_ids: Array = park.defs.stalls.keys()
	stall_ids.sort()
	park.finance.cash = 90_000_000
	for k: int in 1600:
		if park.rides.ids.size() + park.stalls.ids.size() > 22:
			break
		var at: Vector2i = gate.tile + Vector2i(k % 40 - 20, k / 40 - 20)
		park.execute(RideArea.stall_place(str(stall_ids[k % mini(stall_ids.size(), 4)]), at.x, at.y, 0))
	return park


## Cash that is different at every read, as it is in a park with guests spending.
func _tick_cash(park: Park, n: int) -> void:
	park.finance.cash = 4_000_000 + (n * 7919) % 600_000


func test_the_dearest_search_ends_though_the_cash_changes_at_every_read() -> void:
	var park: Park = _big_park()
	assert_true(park.rides.ids.size() + park.stalls.ids.size() > 20, "a big park")
	var reads: int = 0
	var line: Dictionary = {}
	while reads < 60:
		reads += 1
		_tick_cash(park, reads)
		line = GoalStep._value(park, 5500000, 100000)
		if not NextStep.fit_pending(park):
			break
	assert_false(NextStep.fit_pending(park), "the search ended after %d reads" % reads)
	assert_true(reads <= 30, "within 30 reads, took %d" % reads)
	assert_false(str(line.get("text", "")).is_empty(), "a line shows: %s" % str(line))
	# And no search runs on after its answer.
	var checks: int = NextStep.fit_checks
	for n: int in 40:
		_tick_cash(park, 100 + n)
		GoalStep._value(park, 5500000, 100000)
	assert_eq(NextStep.fit_checks, checks, "no room checks after the answer")


func test_a_left_over_dearest_search_does_not_stop_the_goal_line_being_kept() -> void:
	var park: Park = _big_park()
	# The value goal asks, the search is under way.
	_tick_cash(park, 1)
	GoalStep._value(park, 5500000, 100000)
	# The milestone is done: every milestone of the scenario now is, and the objective is
	# not a value goal for the line any more (a loan goal stands in).
	for i: int in park.scenario.milestones_done.size():
		park.scenario.milestones_done[i] = true
	var line: Dictionary = {}
	var reads: int = 0
	while reads < 6:
		reads += 1
		_tick_cash(park, 10 + reads)
		line = GoalStep.step(park)
	assert_false(NextStep.fit_pending(park), "no search is waited for once nothing asks it")


func test_work_of_a_hundred_reads_is_small() -> void:
	var park: Park = _big_park()
	GoalStep.reset()
	var before: int = GoalStep.computed
	var started: int = Time.get_ticks_usec()
	for n: int in 100:
		_tick_cash(park, n)
		GoalStep.step(park)
	var ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	var computes: int = GoalStep.computed - before
	print("    100 reads: %d computes, %.1f ms, %d room checks" % [computes, ms, NextStep.fit_checks])
	assert_true(computes <= 40, "computes in 100 reads: %d" % computes)


func test_every_line_shown_in_two_big_parks_holds_at_every_read() -> void:
	for scenario: String in ["s04_harbor_lights_pier", "s20_starlight_exposition"]:
		var park: Park = _big_park(scenario)
		assert_true(park.rides.ids.size() + park.stalls.ids.size() > 20, scenario)
		GoalStep.reset()
		NextStep.reset_search()
		var shown: int = 0
		for n: int in 80:
			_tick_cash(park, n)
			var line: Dictionary = GoalStep.step(park)
			if line.is_empty():
				continue
			shown += 1
			assert_eq(GoalStep.holds(park, line), "", "%s read %d: %s" % [scenario, n, str(line)])
		print("    %s: %d lines shown in 80 reads" % [scenario, shown])
