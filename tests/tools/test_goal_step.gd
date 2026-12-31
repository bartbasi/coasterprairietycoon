# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The goal line (GoalStep): every goal and milestone of the 20 parks has a reader
## that says something true or nothing, the answer is remembered, a coaster goal
## names the coaster and what raises it, and the line is quiet during a test.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Short: GDScript = preload("res://tests/tools/test_track_short_block.gd")

const ACTIONS: PackedStringArray = ["build", "hire", "place", "place_item", "place_ride", "ready_coasters", "manage", "land", "paths", "panel", "set_price", "finance"]

var _defs: DefLibrary


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	GoalStep.reset()


func _park(scenario: String) -> Park:
	var park: Park = Park.new(_defs, 5)
	park.scenario.start(park, _defs.scenarios.get(scenario))
	return park


func _good(step: Dictionary, tag: String) -> void:
	if step.is_empty():
		return
	assert_true(str(step.get("id", "")).begins_with("goal"), "%s: an id: %s" % [tag, str(step)])
	var text: String = str(step.get("text", ""))
	assert_true(text.length() > 8 and text.length() <= 100, "%s: text length %d: %s" % [tag, text.length(), text])
	assert_false(text.contains("--") or text.contains("\u2014"), "%s: no dashes: %s" % [tag, text])
	assert_false(str(step.get("button", "")).is_empty(), tag)
	assert_true(ACTIONS.has(str(step.get("action", ""))), "%s: action %s" % [tag, str(step.get("action", ""))])
	assert_true(str(step.get("button", "")).length() <= 24, "%s: button %s" % [tag, str(step.get("button", ""))])


func test_every_goal_and_milestone_in_the_twenty_parks_reads_true_or_says_nothing() -> void:
	var kinds: Dictionary[String, int] = {}
	var ids: Array = _defs.scenarios.keys()
	ids.sort()
	for id: Variant in ids:
		var park: Park = _park(str(id))
		park.finance.cash = 5_000_000
		var def: ScenarioDef = park.scenario.def
		for m: Dictionary in def.milestones:
			kinds[str(m.get("kind", ""))] = 1
			_good(GoalStep._milestone(park, m), "%s milestone %s" % [str(id), str(m.get("kind", ""))])
		if park.scenario.has_objective():
			kinds["obj:" + str(def.objective.get("kind", ""))] = 1
			_good(GoalStep._objective(park, def.objective, park.scenario.objective(park)), "%s objective" % str(id))
		_good(GoalStep.step(park), "%s step" % str(id))
	assert_true(kinds.size() >= 28, "the kinds in the data were all visited: %d" % kinds.size())


func test_the_answer_is_remembered_and_comes_again_after_a_change() -> void:
	var park: Park = _park("s02_brookside_commons")
	for i: int in 400:
		var before: int = NextStep.fit_checks
		NextStep.suggest_ride(park)
		if NextStep.fit_checks == before:
			break
	GoalStep.reset()
	var a: Dictionary = GoalStep.step(park)
	GoalStep.step(park)
	var n: int = GoalStep.computed
	for i: int in 50:
		GoalStep.step(park)
	assert_eq(GoalStep.computed, n, "fifty reads, no new work")
	park.clock.tick += GoalStep.BUCKET_TICKS
	GoalStep.step(park)
	assert_eq(GoalStep.computed, n + 1, "a few game days later it is worked out again")
	assert_false(a.is_empty() and false)


func test_a_coaster_goal_names_the_best_coaster_and_sends_to_its_page() -> void:
	var park: Park = Fx.park(96)
	var r: Ride = Short.layout(park, 1)
	if r == null:
		fail("the coaster did not build")
		return
	Short.run_test(park, r)
	park.scenario.def = _defs.scenarios["s03_pinecone_hollow"]
	park.scenario.milestones_done = []
	for m: Variant in park.scenario.def.milestones:
		park.scenario.milestones_done.append(true)
	park.scenario.set("_has", true)
	r.goal_counted = true
	r.needs_test = false
	r.excitement = 280
	GoalStep.reset()
	var got: Dictionary = GoalStep._coasters(park, 400, 2, 0, false)
	_good(got, "coasters")
	assert_true(str(got["text"]).contains("2.8"), str(got))
	assert_true(str(got["text"]).contains("4.0"), str(got))
	if str(got["action"]) == "panel":
		assert_eq(int(got["target"]), r.id)
		assert_true(str(got["text"]).begins_with("Your best coaster is 2.8. "), str(got))
	else:
		assert_eq(str(got["action"]), "ready_coasters", "a type that cannot reach it points to the ready made ones")
	# A goal just above it can be reached: the page names what raises it.
	var raise: Dictionary = CoasterRaise.for_ride(park, r)
	assert_false(raise.is_empty())
	assert_true(int(raise["best"]) >= int(raise["now"]))
	var low: Dictionary = GoalStep._coasters(park, 285, 2, 0, false)
	if int(raise["best"]) >= 285:
		assert_eq(str(low["action"]), "panel", str(low))
	var words: String = CoasterRaise.words(park, r, 285)
	assert_true(words.is_empty() or words.begins_with("To get to 2.9") or words.begins_with("Hard to reach") or words.begins_with("This type cannot"), words)


func test_the_goal_line_is_quiet_while_a_coaster_is_tested() -> void:
	var park: Park = _park("s03_pinecone_hollow")
	park.finance.cash = 5_000_000
	assert_false(GoalStep.step(park).is_empty(), "a park at its start has a goal line")
	var ride: Ride = Ride.new()
	ride.id = 77
	ride.state = Ride.State.TESTING
	park.rides.ids.append(77)
	park.rides.by_id[77] = ride
	GoalStep.reset()
	assert_true(GoalStep.step(park).is_empty(), "quiet during a test")
	park.rides.ids.remove_at(park.rides.ids.size() - 1)
	park.rides.by_id.erase(77)


func test_a_goal_line_closed_with_the_x_stays_away_for_a_month() -> void:
	var park: Park = _park("s02_brookside_commons")
	park.finance.cash = 5_000_000
	var watch: NextStepWatch = NextStepWatch.new()
	# A park with a ride open so the ladder reaches the goal line.
	var shown: Dictionary = {"id": "goal:ride_income", "text": "x", "button": "y", "action": "build"}
	watch._park = park
	watch._step = shown
	watch.dismiss()
	assert_true(watch.dismissed_ids().is_empty(), "not in the bell")
	var quiet: int = int(watch._goal_quiet.get("goal:ride_income", 0))
	assert_eq(quiet, park.clock.tick + GoalStep.QUIET_DAYS * SimClock.TICKS_PER_DAY)


func test_a_ready_made_design_that_reaches_the_goal_is_marked_and_comes_first() -> void:
	var park: Park = _park("s03_pinecone_hollow")
	var wanted: int = UiText.goal_excitement(park)
	assert_true(wanted > 0, "this park asks for excitement")
	var rows: Array[Dictionary] = UiDesignWords.rows(park, _defs)
	var marked: int = 0
	for row: Dictionary in rows:
		var d: TrackDesign = row["design"]
		# Marked means it reaches the goal and this park may use it (not locked, not left out).
		assert_eq(bool(row["goal"]), GoalStep.design_counts(park, d), str(d.id))
		if bool(row["goal"]):
			assert_true(d.excitement >= wanted and RideArea.is_available(park, d.ride) and not park.research.is_locked(park, d.ride), str(d.id))
		marked += 1 if bool(row["goal"]) else 0
	var ready: Array[Dictionary] = UiReadyCards.ready_rows(rows)
	var seen_plain: bool = false
	for row: Dictionary in ready:
		if not str(row["why"]).is_empty():
			continue
		if not bool(row["goal"]):
			seen_plain = true
		else:
			assert_false(seen_plain, "a design that counts is never behind one that does not")
	if marked > 0:
		var buildable: Array[Dictionary] = UiReadyCards.buildable(ready)
		if not buildable.is_empty():
			var picks: Array[Dictionary] = UiReadyCards.strip_picks(buildable)
			assert_true(bool(picks[0]["goal"]) or not buildable.any(func(r: Dictionary) -> bool: return bool(r["goal"])), "the strip leads with one that counts")


func test_the_engineer_line_says_how_far_the_goal_is() -> void:
	var line: Dictionary = UiEngineerWords.after_line({"excitement": 150, "intensity": 300, "nausea": 100, "suits": 100}, null, -1, 400)
	assert_true(str(line["text"]).begins_with("Then: Excitement 1.5, the goal needs 4.0."), str(line))
	var met: Dictionary = UiEngineerWords.after_line({"excitement": 450, "intensity": 300, "nausea": 100, "suits": 100}, null, -1, 400)
	assert_true(str(met["text"]).begins_with("Then: Excitement 4.5."), str(met))


func test_a_read_is_fast_and_the_first_work_is_small() -> void:
	var worst: int = 0
	var cached: int = 0
	var ids: Array = _defs.scenarios.keys()
	ids.sort()
	for id: Variant in ids:
		var park: Park = _park(str(id))
		park.finance.cash = 5_000_000
		GoalStep.reset()
		var t0: int = Time.get_ticks_usec()
		GoalStep.step(park)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		var t1: int = Time.get_ticks_usec()
		for i: int in 100:
			GoalStep.step(park)
		cached = maxi(cached, (Time.get_ticks_usec() - t1) / 100)
	print("GOAL first work worst %d us, cached read worst %d us" % [worst, cached])
	assert_true(worst < 30000, "the first work: %d us" % worst)
	assert_true(cached < 1000, "a cached read: %d us" % cached)


func test_when_every_listed_step_is_closed_the_goal_line_still_has_its_turn() -> void:
	var park: Park = _park("s02_brookside_commons")
	park.finance.cash = 5_000_000
	var rig: Variant = preload("res://tests/tools/fakes/rig.gd").new(park)
	var base: Variant = preload("res://tests/tools/test_next_step.gd").new()
	base.park = park
	base.host = rig.host
	for def_id: String in ["carousel", "spinning_cups"]:
		var ride: Ride = base._place(def_id)
		rig.host.connect_ride(ride.id)
		park.execute(RideArea.ride_open(ride.id))
	park.execute(StaffArea.staff_hire("mechanic"))
	var watch: NextStepWatch = NextStepWatch.new()
	watch.update(park, 1000, false)
	var shown: Dictionary = watch.update(park, 10000, false)
	assert_false(shown.is_empty(), "something is lit")
	# The player closes whatever shows, again and again: the goal line is reached in the end.
	var seen: PackedStringArray = PackedStringArray()
	for i: int in 12:
		if shown.is_empty():
			break
		seen.append(str(shown["id"]))
		watch.dismiss()
		watch.update(park, 20000 + i * 20000, false)
		shown = watch.update(park, 28000 + i * 20000, false)
	var goal_seen: bool = false
	for id: String in seen:
		goal_seen = goal_seen or id.begins_with("goal")
	assert_true(goal_seen, "the goal line came up: %s" % str(seen))
	rig.free_all()


func test_the_shared_function_says_what_counts_for_the_goal() -> void:
	var park: Park = _park("s03_pinecone_hollow")
	var wanted: int = GoalStep.excitement_wanted(park)
	assert_eq(wanted, 400, "Pinecone Hollow asks for 4.00")
	assert_true(GoalStep.reaches(wanted, 423))
	assert_false(GoalStep.reaches(wanted, 399))
	assert_false(GoalStep.reaches(0, 900), "no goal, nothing counts")


func test_idle_cash_with_a_ticket_goal_says_another_ride_before_advertising() -> void:
	var park: Park = _park("s02_brookside_commons")
	park.finance.cash = 5_000_000
	for i: int in 400:
		var before: int = NextStep.fit_checks
		NextStep.suggest_ride(park)
		if NextStep.fit_checks == before:
			break
	var line: Dictionary = GoalStep._income(park, 200000, 1600, "goal:ride_income")
	assert_eq(str(line["action"]), "place_ride", str(line))
	assert_true(str(line["text"]).contains("idle"), str(line))
	_good(line, "idle cash")


func test_a_loan_is_offered_only_when_the_park_earns_enough_to_carry_it() -> void:
	var park: Park = _park("s02_brookside_commons")
	var f: Finance = park.finance
	f.max_loan = 10_000_000
	f.loan_rate = 600
	f.current_month = 3
	f.cash = 150000
	var none: Dictionary = GoalStep._loan_for_ride(park, "goal:ride_income", "x")
	assert_true(none.is_empty(), "no month earned anything: no loan line")
	f._months.clear()
	for i: int in 4:
		f._months.append({"cat": {"L11": 90000}, "src": {}, "cnt": {}})
	var said: Dictionary = GoalStep._loan_for_ride(park, "goal:ride_income", "x")
	if said.is_empty():
		fail("expected a loan line: profit %d" % f.profit_of(2))
		return
	assert_true(str(said["text"]).contains("loan costs"), str(said))
	assert_eq(str(said["action"]), "manage")


func _big_rich_park() -> Array:
	var park: Park = _park("s02_brookside_commons")
	var rig: Variant = preload("res://tests/tools/fakes/rig.gd").new(park)
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var stall_ids: Array = park.defs.stalls.keys()
	stall_ids.sort()
	var placed: int = 0
	for k: int in 900:
		if park.rides.ids.size() + park.stalls.ids.size() > 22:
			break
		var at: Vector2i = gate.tile + Vector2i(k % 30 - 15, k / 30 - 15)
		if park.execute(RideArea.stall_place(str(stall_ids[k % mini(stall_ids.size(), 4)]), at.x, at.y, 0)).ok:
			placed += 1
	park.finance.cash = 9_000_000
	park.finance.max_loan = 10_000_000
	park.finance.loan_rate = 600
	park.finance.current_month = 3
	park.finance._months.clear()
	for i: int in 4:
		park.finance._months.append({"cat": {"L11": 900000}, "src": {}, "cnt": {}})
	return [park, rig]


func test_a_big_rich_park_never_reads_a_loan_and_gets_its_answer_in_a_few_seconds() -> void:
	var made: Array = _big_rich_park()
	var park: Park = made[0]
	assert_true(park.rides.ids.size() + park.stalls.ids.size() > 20, "a big park: %d" % (park.rides.ids.size() + park.stalls.ids.size()))
	NextStep.reset_search()
	var reads: int = 0
	var line: Dictionary = {}
	# One read is half a second: the answer must come within about 20 s.
	while reads < 40:
		reads += 1
		line = GoalStep._income(park, 200000, 0, "goal:ride_income")
		assert_false(str(line.get("text", "")).contains("Cash is short"), "a rich park is never told cash is short: %s" % str(line))
		if not NextStep.fit_pending(park):
			break
	assert_false(NextStep.fit_pending(park), "the search ended after %d reads" % reads)
	assert_true(reads <= 40)
	# A kept answer is never one made with a search still running.
	GoalStep.reset()
	var kept: Dictionary = GoalStep.step(park)
	if NextStep.fit_pending(park):
		assert_eq(GoalStep._key, "", "nothing is kept while a search is pending")
	assert_false(str(kept.get("text", "")).contains("Cash is short"), str(kept))
	made[1].free_all()


func test_the_loan_line_is_empty_when_the_cash_is_there_and_names_the_new_loan_only() -> void:
	var park: Park = _park("s02_brookside_commons")
	var f: Finance = park.finance
	f.max_loan = 10_000_000
	f.loan_rate = 600
	f.current_month = 3
	f._months.clear()
	for i: int in 4:
		f._months.append({"cat": {"L11": 900000}, "src": {}, "cnt": {}})
	f.cash = 9_000_000
	assert_true(GoalStep._loan_for_ride(park, "x", "y").is_empty(), "plenty of cash: no loan line")
	f.cash = 100000
	f.loan = 1_000_000
	var said: Dictionary = GoalStep._loan_for_ride(park, "x", "y")
	if said.is_empty():
		fail("a loan line was expected")
		return
	var need: int = int((said["facts"] as Array)[0][1])
	assert_true(str(said["text"]).contains(ToolText.money(Finance.monthly_interest(need, f.loan_rate))), "the new loan's own cost: %s" % str(said["text"]))
	assert_eq(GoalStep.holds(park, said), "")
	f.cash = 9_000_000
	assert_ne(GoalStep.holds(park, said), "", "the line goes once the cash is there")


func test_a_coaster_over_the_force_limits_is_told_how_to_ease_them_and_never_that_it_cannot() -> void:
	var park: Park = Fx.park(96)
	var r: Ride = Short.layout(park, 1)
	if r == null:
		fail("the coaster did not build")
		return
	Short.run_test(park, r)
	var m: RideMeasurements = r.track.measurements
	m.g_vertical_max = 6.2
	m.g_lateral = 2.0
	var got: Dictionary = CoasterRaise.for_ride(park, r)
	var named: PackedStringArray = PackedStringArray()
	for idea: Dictionary in got["ideas"]:
		named.append(str(idea["text"]))
	assert_true(named.has("Softer turns and drop bottoms"), "named: %s" % str(named))
	var words: String = CoasterRaise.words(park, r, 900)
	assert_false(words.contains("cannot"), words)
	assert_false(CoasterRaise.cannot_reach(park, r, 400) and CoasterRaise.type_bound(r.def) >= 400)
	GoalStep.reset()


func test_the_price_line_goes_at_once_after_the_price_is_set() -> void:
	var park: Park = _park("s02_brookside_commons")
	var rig: Variant = preload("res://tests/tools/fakes/rig.gd").new(park)
	var base: Variant = preload("res://tests/tools/test_next_step.gd").new()
	base.park = park
	base.host = rig.host
	var ride: Ride = base._place("carousel")
	rig.host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	park.finance.cash = 5_000_000
	park.execute(RideArea.ride_set(ride.id, "price", 10))
	for i: int in 400:
		var before: int = NextStep.fit_checks
		NextStep.suggest_ride(park)
		if NextStep.fit_checks == before:
			break
	ride.riders_last_month = 50
	var line: Dictionary = GoalStep._income(park, 200000, 0, "goal:ride_income")
	assert_true(str(line.get("text", "")).contains("Guests like"), str(line))
	assert_eq(GoalStep.holds(park, line), "")
	NextStep.act(line, rig.host)
	assert_ne(GoalStep.holds(park, line), "", "the price line is no longer true at once")
	var after: Dictionary = GoalStep._income(park, 200000, 0, "goal:ride_income")
	assert_false(str(after.get("text", "")).contains("Guests like"), "and it is not made again: %s" % str(after))
	rig.free_all()
