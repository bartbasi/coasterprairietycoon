# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A park saved with the fixed rating switches to the live one once, at the
## first end of day after it is loaded (DESIGN 17.1): a quarter of the way a
## day, at most 60 down in the first month, no awards that year, goals read
## at least the fixed value for two months, and one line of news.

const SLOT: String = "test_rating_switch"
const DAY: int = SimClock.TICKS_PER_DAY

var _lib: DefLibrary


func before_each() -> void:
	_lib = DefLoader.new().load_all()
	SaveStore.make_dirs()


func after_each() -> void:
	SaveStore.delete_park(SLOT)


## A park of scenario id saved with the fixed rating at value, loaded again.
## dirty: litter on every path tile, so the live target is far lower.
func _fixed_park(id: String, value: int, dirty: bool) -> Park:
	var p: Park = Park.new(_lib, 3)
	p.scenario.start(p, _lib.scenarios[id])
	p.rating.live = false
	p.rating.value = value
	if dirty:
		for node_id: int in p.world.paths.ids:
			if p.world.paths.node(node_id).kind != PathNode.KIND_ROAD:
				p.world.add_litter(node_id, 3)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var q: Park = SaveStore.load_park(SLOT, _lib)
	assert_not_null(q, SaveStore.last_error)
	return q


## Ticks to the next end of day; returns the events of those ticks.
func _to_day_end(p: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	while true:
		p.tick()
		out.append_array(p.events.drain())
		if p.clock.tick % DAY == 0:
			break
	return out


func _count(events: Array[Dictionary], kind: String) -> int:
	var n: int = 0
	for e: Dictionary in events:
		if str(e.get("kind", "")) == kind:
			n += 1
	return n


func _target(p: Park) -> int:
	var t: int = 0
	for v: int in p.rating.compute_parts(p):
		t += v
	return t


func test_a_loaded_fixed_park_switches_once_at_the_next_day_end() -> void:
	var p: Park = _fixed_park("clover_meadow_slice", 500, false)
	if p == null:
		return
	assert_true(p.rating.switch_due, "marked on load")
	assert_false(p.rating.live, "not while loading")
	assert_eq(p.rating.value, 500)
	var target: int = _target(p)
	var events: Array[Dictionary] = _to_day_end(p)
	assert_true(p.rating.live, "live from the first end of day")
	assert_eq(p.rating.switch_from, 500)
	assert_eq(p.rating.switch_tick, p.clock.tick - 1)
	assert_eq(_count(events, "park.rating_live"), 1, "one line of news")
	for e: Dictionary in events:
		if str(e.get("kind", "")) == "park.rating_live":
			assert_eq(str(e["data"]["text"]), ParkRating.SWITCH_NEWS)
	var step: int = absi(p.rating.value - 500)
	assert_true(step > 0 and step <= (absi(target - 500) + 3) / 4, "a quarter of the way: 500 to %d, target %d" % [p.rating.value, target])
	var later: Array[Dictionary] = []
	for i: int in 2 * SimClock.TICKS_PER_MONTH:
		p.tick()
		later.append_array(p.events.drain())
	assert_eq(_count(later, "park.rating_live"), 0, "only once")


func test_a_park_with_the_live_rule_already_does_not_switch() -> void:
	var p: Park = Park.new(_lib, 3)
	p.scenario.start(p, _lib.scenarios["clover_meadow_slice"])
	assert_true(p.rating.live)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var q: Park = SaveStore.load_park(SLOT, _lib)
	assert_false(q.rating.switch_due)
	assert_eq(_count(_to_day_end(q), "park.rating_live"), 0)
	assert_eq(q.rating.switch_tick, -1)


func test_a_fixed_rule_scenario_keeps_its_fixed_rating() -> void:
	# A scenario that still asks for the fixed rating (a player's own, or a
	# sandbox set that way) is not switched.
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	def.live_rating = false
	var p: Park = _fixed_park("clover_meadow_slice", 500, false)
	if p == null:
		return
	p.scenario.def.live_rating = false
	_to_day_end(p)
	assert_false(p.rating.live)
	assert_eq(p.rating.value, 500)


func test_the_first_month_falls_at_most_60() -> void:
	var p: Park = _fixed_park("clover_meadow_slice", 650, true)
	if p == null:
		return
	assert_true(_target(p) < 500, "a dirty empty park: target %d" % _target(p))
	var lowest_first_month: int = 1000
	for day: int in 8:
		_to_day_end(p)
		lowest_first_month = mini(lowest_first_month, p.rating.value)
	assert_eq(lowest_first_month, 590, "held at 60 below")
	for day: int in 8:
		_to_day_end(p)
	assert_true(p.rating.value < 590, "then it goes on: %d" % p.rating.value)
	assert_true(p.rating.value >= _target(p), "a quarter of the way a day, never past the target")


func test_saving_and_loading_in_the_middle_gives_the_same_park() -> void:
	var a: Park = _fixed_park("clover_meadow_slice", 650, true)
	var b: Park = _fixed_park("clover_meadow_slice", 650, true)
	if a == null or b == null:
		return
	# b is saved and loaded twice: before the switch and three days into it.
	for i: int in DAY / 2:
		b.tick()
		b.events.drain()
	assert_eq(SaveStore.save_park(b, SLOT), "")
	b = SaveStore.load_park(SLOT, _lib)
	assert_true(b.rating.switch_due, "still fixed: due again")
	for i: int in DAY * 3:
		b.tick()
		b.events.drain()
	assert_true(b.rating.live)
	assert_eq(SaveStore.save_park(b, SLOT), "")
	b = SaveStore.load_park(SLOT, _lib)
	assert_false(b.rating.switch_due, "live now: not again")
	assert_eq(b.rating.switch_from, 650)
	var total: int = DAY * 15
	for i: int in total - DAY / 2 - DAY * 3:
		b.tick()
		b.events.drain()
	for i: int in total:
		a.tick()
		a.events.drain()
	assert_eq(a.clock.tick, b.clock.tick)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))


func test_two_runs_give_the_same_hash() -> void:
	var a: Park = _fixed_park("s02_brookside_commons", 500, false)
	var b: Park = _fixed_park("s02_brookside_commons", 500, false)
	if a == null or b == null:
		return
	for i: int in DAY * 12:
		a.tick()
		a.events.drain()
		b.tick()
		b.events.drain()
	assert_true(a.rating.live)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))


func test_a_rescue_goal_in_progress_is_not_lost() -> void:
	# Old Gristmill's rescue goal with no guests asked for: two month ends
	# counted under the fixed rating of 500. The live target is far lower
	# (a dirty, empty park), but the month end after the switch still counts.
	var def: ScenarioDef = _lib.scenarios["s05_old_gristmill_fair"]
	def.objective = {"kind": "rescue", "rating": 480, "guests": 0, "months": 3, "deadline_months": 21, "text": "test"}
	var p: Park = _fixed_park("s05_old_gristmill_fair", 500, true)
	if p == null:
		return
	p.scenario.rescue_streak = 2
	var target: int = _target(p)
	assert_true(target < 480, "the live target is under the goal: %d" % target)
	while p.clock.tick % SimClock.TICKS_PER_MONTH != 0 or p.clock.tick == 0:
		p.tick()
		p.events.drain()
		if p.scenario.outcome != ScenarioState.Outcome.PLAYING:
			break
	assert_true(p.rating.live)
	assert_true(p.rating.value < 480, "the live value is under the goal: %d" % p.rating.value)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON, "the third month end counts")


func test_goals_read_the_live_value_after_two_months() -> void:
	var p: Park = _fixed_park("clover_meadow_slice", 650, true)
	if p == null:
		return
	_to_day_end(p)
	assert_eq(p.rating.goal_value(p), 650, "at least the fixed value at first")
	for i: int in ParkRating.SWITCH_GOAL_TICKS:
		p.tick()
		p.events.drain()
	assert_eq(p.rating.goal_value(p), p.rating.value, "then the rating itself")


func test_the_year_of_the_switch_judges_no_awards() -> void:
	var p: Park = _fixed_park("clover_meadow_slice", 500, true)
	if p == null:
		return
	_to_day_end(p)
	assert_true(p.rating.quiet_year)
	# A whole dirty year in the samples: a Litter Warning otherwise.
	p.rating.year_days = 100
	p.rating.year_dirt = 100 * 500
	p.rating.open_months = 12
	p.rating.end_year(p)
	assert_true(p.rating.awards.is_empty(), "nothing in the year of the switch")
	assert_eq(_count(p.events.drain(), "park.award"), 0)
	assert_false(p.rating.quiet_year)
	p.rating.year_days = 100
	p.rating.year_dirt = 100 * 500
	p.rating.open_months = 12
	p.rating.end_year(p)
	assert_false(p.rating.awards.is_empty(), "the next year is judged")
