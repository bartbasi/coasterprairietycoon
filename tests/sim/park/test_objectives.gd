# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every objective kind and milestone kind (DESIGN 20, SCENARIOS): won, lost,
## just short, and saved and loaded in between. The checks are called the
## way Park.tick() calls them, with the clock set to the end of a day or a
## month, so no time has to run.

const TPM: int = SimClock.TICKS_PER_MONTH
const TPD: int = SimClock.TICKS_PER_DAY

var _lib: DefLibrary
## Read once for the whole file: the tests only add scenarios of their own.
static var _shared: DefLibrary


func before_each() -> void:
	if _shared == null:
		_shared = DefLoader.new().load_all()
	_lib = _shared


## A small flat scenario with this goal. Rides only, $50,000, no loan.
func _def(id: String, objective: Dictionary, milestones: Array[Dictionary] = []) -> ScenarioDef:
	var d: ScenarioDef = ScenarioDef.new()
	d.id = id
	d.name = "Objective Test"
	d.map_size = Vector2i(32, 32)
	var path: Array = []
	for y: int in range(28, 19, -1):
		path.append([16, y])
	d.map = {"base": 12, "owned": [2, 2, 29, 29], "gate": {"x": 16, "y": 29, "dir": 2}, "road_from": [16, 31], "start_path": path}
	d.cash = 5000000
	d.objective = objective
	d.milestones = milestones
	assert_eq(Objectives.objective_problem(objective), "", "the test goal is valid")
	for m: Dictionary in milestones:
		assert_eq(Objectives.milestone_problem(m), "", "the test milestone %s is valid" % str(m))
	_lib.scenarios[id] = d
	return d


func _park(d: ScenarioDef) -> Park:
	var p: Park = Park.new(_lib, 5)
	p.scenario.start(p, d)
	return p


## End of day number day (0 based) of month index month.
func _end_day(p: Park, month: int, day: int) -> void:
	p.clock.tick = month * TPM + (day + 1) * TPD - 1
	p.scenario.end_day(p)


## The last tick of month index month: the day's checks, then the month's.
func _end_month(p: Park, month: int) -> void:
	p.clock.tick = (month + 1) * TPM - 1
	p.scenario.end_day(p)
	p.finance.end_month(p)
	p.scenario.end_month(p)


## Save the whole park to JSON text and load it back.
func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var parsed: Variant = JSON.parse_string(text)
	var back: Park = SaveStore.park_from_dict(parsed, _lib)
	assert_not_null(back, "loads: %s" % SaveStore.last_error)
	return back


## A ride of def id standing in for one the player built, without its world
## footprint: enough for the checks, which read state, ratings and type.
func _fake_ride(p: Park, def_id: String, state: Ride.State, excitement: int, intensity: int = 300) -> Ride:
	var r: Ride = Ride.new()
	r.id = p.rides.next_id
	p.rides.next_id += 1
	r.def = _lib.ride(def_id)
	r.state = state
	r.excitement = excitement
	r.intensity = intensity
	if r.def.kind == "tracked":
		r.track = TrackRide.new()
		r.track.measurements = RideMeasurements.new()
		# As a loaded ride: a tested coaster that is open counts for the goal.
		r.goal_counted = RideStore.goal_default(r)
	p.rides.by_id[r.id] = r
	p.rides.ids.append(r.id)
	return r


# Guests and rating ---------------------------------------------------------------

func test_guests_and_rating_won_short_and_lost() -> void:
	var d: ScenarioDef = _def("t_guests", {"kind": "guests", "target": 300, "rating": 600, "deadline_months": 3})
	var p: Park = _park(d)
	p.guests.in_park = 300
	p.rating.value = 599
	_end_day(p, 0, 0)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "one rating point short")
	var o: Dictionary = p.scenario.objective(p)
	assert_eq((o["parts"] as Array).size(), 2)
	assert_eq(int(o["progress"]), 998)
	assert_eq(UiText.goal_line(o), "Rating 599 of 600", "the tracker shows the part still short")
	p.guests.in_park = 299
	p.rating.value = 600
	_end_day(p, 0, 1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "one guest short")
	p = _reload(p)
	p.guests.in_park = 300
	_end_day(p, 0, 2)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON, "both met after a load")
	assert_eq(p.scenario.won_value, ParkHistory.company_value(p), "company value at the win")
	var q: Park = _park(d)
	for month: int in 3:
		_end_month(q, month)
	assert_eq(q.scenario.outcome, ScenarioState.Outcome.LOST)
	assert_eq(q.scenario.lost_reason, "deadline")


func test_clover_meadow_keeps_its_guest_goal() -> void:
	var d: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	var p: Park = _park(d)
	## The number comes from the data, which the designer tunes.
	var target: int = int(d.objective["target"])
	assert_eq(String(d.objective["kind"]), "guests")
	p.guests.in_park = target - 1
	p.rating.value = 0
	_end_day(p, 0, 0)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING)
	p.guests.in_park = target
	_end_day(p, 0, 1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON, "no rating floor")
	assert_eq(p.scenario.objective_text(), "Have %d guests in the park by the end of December, Year 1." % target)


# Park value ----------------------------------------------------------------------

func test_park_value_won_short_and_lost() -> void:
	var d: ScenarioDef = _def("t_value", {"kind": "park_value", "target": 100, "deadline_months": 2})
	var p: Park = _park(d)
	var start: int = ParkHistory.park_value(p)
	d.objective["target"] = start + 400000
	_end_day(p, 0, 0)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "an empty park is short")
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(placed.ok, "carousel: %s" % placed.error)
	var value: int = ParkHistory.park_value(p)
	assert_true(value > start, "a ride adds value")
	d.objective["target"] = value + 100
	_end_day(p, 0, 1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "$1 short")
	assert_eq(int(p.scenario.objective(p)["now"]), value)
	# The scenario file lowers the goal while the park is saved: a running
	# park takes a goal that only gets easier (ScenarioRules).
	d.objective["target"] = value
	p = _reload(p)
	_end_day(p, 0, 2)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON)
	var q: Park = _park(d)
	d.objective["target"] = 100000000
	_end_month(q, 0)
	_end_month(q, 1)
	assert_eq(q.scenario.lost_reason, "deadline")


# Monthly ride income -------------------------------------------------------------

func test_ride_income_in_months_in_a_row() -> void:
	var d: ScenarioDef = _def("t_income", {"kind": "ride_income", "target": 200000, "months": 2, "deadline_months": 6})
	var p: Park = _park(d)
	# Month 0: enough. Month 1: $1 short, which breaks the run.
	p.clock.tick = 10
	p.finance.add(p, "L11", 200000, 1)
	_end_month(p, 0)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "one month is not two")
	p.clock.tick = TPM + 10
	p.finance.add(p, "L11", 199900, 1)
	_end_month(p, 1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "just short in the second month")
	# Month 2 enough, then a save, then month 3 enough: two in a row.
	p.clock.tick = 2 * TPM + 10
	p.finance.add(p, "L11", 250000, 1)
	_end_month(p, 2)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING)
	p.clock.tick = 3 * TPM + 5
	var o: Dictionary = p.scenario.objective(p)
	assert_eq(int((o["parts"] as Array)[1]["now"]), 1, "one good month in a row so far")
	p = _reload(p)
	p.clock.tick = 3 * TPM + 10
	p.finance.add(p, "L11", 200000, 1)
	_end_month(p, 3)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON, "two months in a row, across a load")
	# Never enough: lost at the deadline.
	var q: Park = _park(d)
	for month: int in 6:
		_end_month(q, month)
	assert_eq(q.scenario.lost_reason, "deadline")


func test_ride_income_day_checks_never_win() -> void:
	var d: ScenarioDef = _def("t_income_day", {"kind": "ride_income", "target": 1000})
	var p: Park = _park(d)
	p.clock.tick = 10
	p.finance.add(p, "L11", 5000, 1)
	_end_day(p, 0, 3)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "only a month end can win it")


# Coasters ------------------------------------------------------------------------

func test_coasters_above_an_excitement_floor() -> void:
	var d: ScenarioDef = _def("t_coasters", {"kind": "coasters", "target": 2, "excitement": 600, "length": 800, "different": true, "deadline_months": 4})
	var p: Park = _park(d)
	var a: Ride = _fake_ride(p, "looping_coaster", Ride.State.OPEN, 650)
	var b: Ride = _fake_ride(p, "looping_coaster", Ride.State.OPEN, 700)
	a.track.measurements.length = 900.0
	b.track.measurements.length = 900.0
	_end_day(p, 0, 0)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "two of one type count once")
	var c: Ride = _fake_ride(p, "wooden_coaster", Ride.State.OPEN, 599)
	c.track.measurements.length = 900.0
	_end_day(p, 0, 1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "excitement 5.99 is just short")
	c.excitement = 600
	c.track.measurements.length = 799.0
	_end_day(p, 0, 2)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "799 m is just short")
	c.state = Ride.State.CLOSED
	c.track.measurements.length = 800.0
	# Closed at a month's end: it leaves the goal.
	p.rides.end_month(p)
	_end_day(p, 0, 3)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "a coaster closed at the month's end does not count")
	# The state survives a round trip through the save form.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(p.scenario.to_dict()))
	var again: ScenarioState = ScenarioState.new()
	assert_true(again.from_dict(p, saved))
	p.scenario = again
	c.state = Ride.State.OPEN
	RideStore._step_goal(c)
	c.state = Ride.State.BROKEN
	_end_day(p, 0, 4)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON, "a broken down coaster still counts (DESIGN 20.4)")
	assert_eq(Objectives.good_coasters(p, 600, 800, false), 3)
	var q: Park = _park(d)
	for month: int in 4:
		_end_month(q, month)
	assert_eq(q.scenario.lost_reason, "deadline")


# Pay off the loan ----------------------------------------------------------------

func test_repay_the_loan_with_a_guest_floor() -> void:
	var d: ScenarioDef = _def("t_loan", {"kind": "repay_loan", "guests": 100, "deadline_months": 3})
	d.loan = 1000000
	d.max_loan = 1000000
	d.loan_rate = 800
	var p: Park = _park(d)
	assert_eq(p.finance.loan, 1000000)
	p.guests.in_park = 150
	assert_true(p.execute(ParkArea.repay_loan(900000)).ok, "repay most")
	_end_day(p, 0, 0)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "$1,000 still owed")
	var part: Dictionary = (p.scenario.objective(p)["parts"] as Array)[0]
	assert_eq(int(part["now"]), 900000)
	assert_eq(int(part["target"]), 1000000)
	p = _reload(p)
	p.guests.in_park = 99
	assert_true(p.execute(ParkArea.repay_loan(100000)).ok, "repay the rest")
	_end_day(p, 0, 1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "loan clear but one guest short")
	p.guests.in_park = 100
	_end_day(p, 0, 2)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON)
	var q: Park = _park(d)
	for month: int in 3:
		_end_month(q, month)
	assert_eq(q.scenario.lost_reason, "deadline")


func test_repay_the_loan_with_a_value_floor() -> void:
	var d: ScenarioDef = _def("t_loan_value", {"kind": "repay_loan", "value": 999999999})
	d.loan = 100000
	d.max_loan = 100000
	var p: Park = _park(d)
	assert_true(p.execute(ParkArea.repay_loan(100000)).ok)
	_end_day(p, 0, 0)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "park value too low")
	d.objective["value"] = ParkHistory.park_value(p)
	_end_day(p, 0, 1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON)


# Rescue --------------------------------------------------------------------------

func test_rescue_needs_month_ends_in_a_row() -> void:
	var d: ScenarioDef = _def("t_rescue", {"kind": "rescue", "rating": 600, "guests": 200, "months": 3, "deadline_months": 12})
	var p: Park = _park(d)
	p.rating.value = 600
	p.guests.in_park = 200
	_end_month(p, 0)
	_end_month(p, 1)
	assert_eq(p.scenario.rescue_streak, 2)
	p.guests.in_park = 199
	_end_month(p, 2)
	assert_eq(p.scenario.rescue_streak, 0, "one guest short resets the run")
	p.guests.in_park = 200
	_end_month(p, 3)
	_end_month(p, 4)
	p = _reload(p)
	assert_eq(p.scenario.rescue_streak, 2, "the run is saved")
	p.rating.value = 600
	p.guests.in_park = 200
	# Cash below zero at a month end breaks the run too.
	p.finance.add(p, "L33", -p.finance.cash - 100)
	_end_month(p, 5)
	assert_eq(p.scenario.rescue_streak, 0, "cash below zero resets it")
	p.finance.add(p, "L33", 10000)
	for month: int in range(6, 8):
		_end_month(p, month)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "two of three")
	_end_month(p, 8)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON, "three month ends in a row")
	# A day check never wins it.
	var q: Park = _park(d)
	q.rating.value = 900
	q.guests.in_park = 900
	_end_day(q, 0, 0)
	assert_eq(q.scenario.outcome, ScenarioState.Outcome.PLAYING)


func test_rescue_won_on_the_deadline_month_end_counts() -> void:
	var d: ScenarioDef = _def("t_rescue_late", {"kind": "rescue", "rating": 100, "guests": 0, "months": 1, "deadline_months": 2})
	var p: Park = _park(d)
	p.rating.value = 50
	_end_month(p, 0)
	p.rating.value = 100
	_end_month(p, 1)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.WON, "the win check runs before the deadline")


# Losing --------------------------------------------------------------------------

func test_cash_below_zero_three_month_ends_loses() -> void:
	var d: ScenarioDef = _def("t_cash", {"kind": "guests", "target": 2000})
	var p: Park = _park(d)
	p.finance.add(p, "L33", -p.finance.cash - 100)
	_end_month(p, 0)
	_end_month(p, 1)
	p = _reload(p)
	_end_month(p, 2)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.LOST)
	assert_eq(p.scenario.lost_reason, "cash")


func test_low_rating_loses_only_after_six_months_and_when_live() -> void:
	var d: ScenarioDef = _def("t_low", {"kind": "guests", "target": 2000})
	d.live_rating = true
	var p: Park = _park(d)
	# The first six month ends never count.
	for month: int in 6:
		p.rating.value = 100
		_end_month(p, month)
	assert_eq(p.scenario.low_rating_months, 0)
	for month: int in range(6, 9):
		p.rating.value = 149
		_end_month(p, month)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "three in a row")
	p = _reload(p)
	assert_eq(p.scenario.low_rating_months, 3)
	p.rating.value = 149
	_end_month(p, 9)
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.LOST)
	assert_eq(p.scenario.lost_reason, "rating")
	# A rating of 150 resets the run.
	var q: Park = _park(d)
	for month: int in range(0, 9):
		q.rating.value = 150 if month == 8 else 100
		_end_month(q, month)
	assert_eq(q.scenario.low_rating_months, 0)
	# Off when the rating is not live (Clover Meadow).
	var e: ScenarioDef = _def("t_low_off", {"kind": "guests", "target": 2000})
	var r: Park = _park(e)
	for month: int in 12:
		r.rating.value = 0
		_end_month(r, month)
	assert_eq(r.scenario.outcome, ScenarioState.Outcome.PLAYING)


# Milestones ----------------------------------------------------------------------

## Checks one milestone at the end of a day: not done, then done after
## change() runs. done_now true: it is met from the start.
## reload false for checks on stand-in rides, which have no footprint to save.
func _milestone(m: Dictionary, short: Callable, change: Callable, reload: bool = true) -> Park:
	var d: ScenarioDef = _def("t_m_%s" % str(m["kind"]), {}, [m])
	var p: Park = _park(d)
	short.call(p)
	_end_day(p, 0, 0)
	assert_false(p.scenario.milestones_done[0], "%s: not done while short" % str(m["kind"]))
	if reload:
		p = _reload(p)
	change.call(p)
	_end_day(p, 0, 1)
	assert_true(p.scenario.milestones_done[0], "%s: done" % str(m["kind"]))
	assert_eq(int(p.scenario.milestones(p)[0]["now"]), int(p.scenario.milestones(p)[0]["target"]))
	assert_ne(UiCampaignBook.milestone_sentence(m), "", "%s has words" % str(m["kind"]))
	return p


func _nothing(_p: Park) -> void:
	pass


func test_milestone_open_rides_and_types() -> void:
	_milestone({"kind": "open_rides", "target": 1}, _nothing, func(p: Park) -> void:
		_fake_ride(p, "carousel", Ride.State.OPEN, 100), false)
	_milestone({"kind": "open_ride_type", "target": 1, "def": "carousel"},
		func(p: Park) -> void: _fake_ride(p, "spinning_cups", Ride.State.OPEN, 100),
		func(p: Park) -> void: _fake_ride(p, "carousel", Ride.State.OPEN, 100), false)
	_milestone({"kind": "open_ride_category", "target": 1, "category": "thrill"},
		func(p: Park) -> void: _fake_ride(p, "carousel", Ride.State.OPEN, 100),
		func(p: Park) -> void: _fake_ride(p, "swinging_ship", Ride.State.OPEN, 100), false)


func test_milestone_coasters() -> void:
	_milestone({"kind": "coaster_excitement", "target": 1, "excitement": 500},
		func(p: Park) -> void: _fake_ride(p, "looping_coaster", Ride.State.OPEN, 499),
		func(p: Park) -> void: _fake_ride(p, "looping_coaster", Ride.State.OPEN, 500), false)
	var d: ScenarioDef = _def("t_m_trains", {}, [{"kind": "coaster_trains", "target": 2}])
	var p: Park = _park(d)
	var r: Ride = _fake_ride(p, "looping_coaster", Ride.State.OPEN, 500)
	_end_day(p, 0, 0)
	assert_false(p.scenario.milestones_done[0], "one train")
	r.track.train_count = 2
	_end_day(p, 0, 1)
	assert_true(p.scenario.milestones_done[0], "two trains")


func test_milestone_rating_value_and_guests() -> void:
	_milestone({"kind": "rating", "target": 650}, func(q: Park) -> void: q.rating.value = 649,
		func(q: Park) -> void: q.rating.value = 650)
	var d: ScenarioDef = _def("t_m_rating2", {}, [{"kind": "rating", "target": 650}])
	var q: Park = _park(d)
	q.rating.value = 649
	_end_day(q, 0, 0)
	assert_false(q.scenario.milestones_done[0], "649 is short")
	q.rating.value = 650
	_end_day(q, 0, 1)
	assert_true(q.scenario.milestones_done[0])
	var e: ScenarioDef = _def("t_m_value", {}, [{"kind": "park_value", "target": 1}])
	var v: Park = _park(e)
	e.milestones[0]["target"] = ParkHistory.park_value(v) + 100
	_end_day(v, 0, 0)
	assert_false(v.scenario.milestones_done[0])
	assert_true(v.execute(RideArea.ride_place("carousel", 10, 10, 0)).ok)
	_end_day(v, 0, 1)
	assert_true(v.scenario.milestones_done[0], "a ride lifts the value")


func test_milestone_money() -> void:
	# A month's profit counts once the month is over.
	var d: ScenarioDef = _def("t_m_profit", {}, [{"kind": "monthly_profit", "target": 100000, "months": [11, 0, 1]},
		{"kind": "ride_income", "target": 50000}])
	var p: Park = _park(d)
	# The park starts in March (month 2): month index 0 is March, 9 is December.
	p.clock.tick = 10
	p.finance.add(p, "L11", 150000, 1)
	_end_month(p, 0)
	assert_false(p.scenario.milestones_done[0], "March is not a winter month")
	_end_day(p, 1, 0)
	assert_true(p.scenario.milestones_done[1], "ride income in a completed month")
	p = _reload(p)
	p.clock.tick = 9 * TPM + 10
	p.finance.add(p, "L11", 99000, 1)
	_end_month(p, 9)
	_end_day(p, 10, 0)
	assert_false(p.scenario.milestones_done[0], "December profit just short (the starting cash was in March)")
	p.clock.tick = 10 * TPM + 10
	p.finance.add(p, "L11", 100000, 1)
	_end_month(p, 10)
	_end_day(p, 11, 0)
	assert_true(p.scenario.milestones_done[0], "a January profit of $1,000")


func test_milestone_loan_research_staff() -> void:
	var d: ScenarioDef = _def("t_m_loan", {}, [{"kind": "loan_repaid", "target": 600000}])
	d.loan = 1800000
	d.max_loan = 1800000
	var p: Park = _park(d)
	assert_true(p.execute(ParkArea.repay_loan(500000)).ok)
	_end_day(p, 0, 0)
	assert_false(p.scenario.milestones_done[0], "$5,000 of $6,000")
	assert_true(p.execute(ParkArea.repay_loan(100000)).ok)
	p = _reload(p)
	_end_day(p, 0, 1)
	assert_true(p.scenario.milestones_done[0], "$6,000 repaid")
	_milestone({"kind": "research_done", "target": 1, "def": "bumper_cars"}, _nothing, func(q: Park) -> void:
		q.research.done.append("bumper_cars"))
	_milestone({"kind": "staff", "target": 1, "role": "mechanic"},
		func(q: Park) -> void: q.execute(StaffArea.staff_hire("handyman")),
		func(q: Park) -> void: q.execute(StaffArea.staff_hire("mechanic")))


func test_milestone_repair_and_intensity() -> void:
	var p: Park = _milestone({"kind": "repair_ride", "def": "big_wheel"},
		func(q: Park) -> void:
			var r: Ride = _fake_ride(q, "big_wheel", Ride.State.BROKEN, 100)
			r.breakdown = "B6",
		func(q: Park) -> void:
			var r: Ride = q.rides.ride(q.rides.ids[0])
			r.state = Ride.State.OPEN
			r.breakdown = "", false)
	assert_true(p.scenario.milestones_done[0])
	# Lower is better: no open ride over 8.80.
	var d: ScenarioDef = _def("t_m_int", {}, [{"kind": "max_intensity", "target": 880}])
	var q: Park = _park(d)
	var wood: Ride = _fake_ride(q, "wooden_coaster", Ride.State.OPEN, 310, 940)
	_end_day(q, 0, 0)
	assert_false(q.scenario.milestones_done[0], "an open ride at 9.40")
	var m: Dictionary = q.scenario.milestones(q)[0]
	assert_true(bool(m["lower"]))
	assert_eq(int(m["now"]), 940)
	assert_eq(UiText.goal_part(m), "Top intensity 9.40, 8.80 at most")
	wood.intensity = 880
	_end_day(q, 0, 1)
	assert_true(q.scenario.milestones_done[0], "8.80 is allowed")


func test_milestone_dirt_and_lost_guests() -> void:
	var d: ScenarioDef = _def("t_m_dirt", {}, [{"kind": "dirt_per_tile", "target": 1000}, {"kind": "lost_guests", "target": 5}])
	var p: Park = _park(d)
	var tiles: int = 0
	for id: int in p.world.paths.ids:
		if p.world.paths.node(id).kind != PathNode.KIND_ROAD:
			tiles += 1
	# Dirt of exactly 1 a tile is not under 1.
	var first: int = p.world.paths.ids[p.world.paths.ids.size() - 1]
	p.world.add_litter(first, tiles)
	_end_day(p, 0, 0)
	assert_false(p.scenario.milestones_done[0], "dirt at the line")
	assert_false(p.scenario.milestones_done[1], "no guests: lost share does not count")
	p.world.add_litter(first, -1)
	_end_day(p, 0, 1)
	assert_true(p.scenario.milestones_done[0], "under the line")


func test_milestone_lost_guests_share() -> void:
	var d: ScenarioDef = _def("t_m_lost", {}, [{"kind": "lost_guests", "target": 5}])
	var p: Park = _park(d)
	for i: int in 20:
		var g: Guest = Guest.new()
		g.id = p.guests.next_id
		p.guests.next_id += 1
		g.inside = true
		g.lost_s = 30 if i == 0 else 0
		p.guests.by_id[g.id] = g
		p.guests.ids.append(g.id)
	_end_day(p, 0, 0)
	assert_false(p.scenario.milestones_done[0], "1 of 20 is 5%, not under")
	var g2: Guest = Guest.new()
	g2.id = p.guests.next_id
	p.guests.next_id += 1
	g2.inside = true
	p.guests.by_id[g2.id] = g2
	p.guests.ids.append(g2.id)
	_end_day(p, 0, 1)
	assert_true(p.scenario.milestones_done[0], "1 of 21 is under 5%")


func test_milestone_award_and_cash_streak() -> void:
	_milestone({"kind": "award", "target": 1},
		func(q: Park) -> void: q.rating.awards.append({"id": ParkRating.AWARDS[_first_warning()], "year": 1}),
		func(q: Park) -> void: q.rating.awards.append({"id": ParkRating.AWARDS[_first_award()], "year": 1}))
	var d: ScenarioDef = _def("t_m_streak", {}, [{"kind": "cash_streak", "target": 3}])
	var p: Park = _park(d)
	_end_month(p, 0)
	_end_month(p, 1)
	assert_false(p.scenario.milestones_done[0])
	p = _reload(p)
	_end_month(p, 2)
	# Milestones are checked at the end of a day, before the month closes, so
	# it shows the next day.
	_end_day(p, 3, 0)
	assert_true(p.scenario.milestones_done[0], "three month ends at $0 or more")


func _first_award() -> int:
	for i: int in ParkRating.AWARDS.size():
		if not ParkRating.is_warning(ParkRating.AWARDS[i]):
			return i
	return 0


func _first_warning() -> int:
	for i: int in ParkRating.AWARDS.size():
		if ParkRating.is_warning(ParkRating.AWARDS[i]):
			return i
	return 0


func test_milestone_paths_water_and_land() -> void:
	var d: ScenarioDef = _def("t_m_land", {}, [{"kind": "path_over_water", "target": 1},
		{"kind": "paths_join", "from": [16, 20], "to": [20, 20]}, {"kind": "land_bought", "target": 2, "area": [0, 0, 31, 1]}])
	d.map["water"] = [{"level": 13, "area": [18, 20, 18, 20]}]
	d.map["for_sale"] = [{"rect": [0, 0, 31, 1], "price": 5000}]
	var p: Park = _park(d)
	_end_day(p, 0, 0)
	for i: int in 3:
		assert_false(p.scenario.milestones_done[i], "milestone %d not done at the start" % i)
	# A path east from the start path, over the pond on a raised deck.
	var placed: CommandResult = p.execute(WorldArea.path_place([[17, 20, 12, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(placed.ok, "path: %s" % placed.error)
	var bridge: CommandResult = p.execute(WorldArea.path_place([[18, 20, 14, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(bridge.ok, "a raised path over the pond: %s" % bridge.error)
	_end_day(p, 0, 1)
	assert_true(p.scenario.milestones_done[0], "a path piece on a water tile")
	assert_true(p.world.is_for_sale(Vector2i(5, 0)))
	p.world.set_owned(Vector2i(5, 0), true)
	_end_day(p, 0, 2)
	assert_false(p.scenario.milestones_done[2], "one tile of two")
	p.world.set_owned(Vector2i(6, 0), true)
	p = _reload(p)
	_end_day(p, 0, 3)
	assert_true(p.scenario.milestones_done[2], "two tiles bought")


func test_milestone_paths_join_on_ground() -> void:
	var d: ScenarioDef = _def("t_m_join", {}, [{"kind": "paths_join", "from": [16, 20], "to": [20, 20]}])
	var p: Park = _park(d)
	assert_true(p.execute(WorldArea.path_place([[20, 20, 12, -1], [20, 19, 12, -1]], PathNode.KIND_PATH, "paved")).ok)
	_end_day(p, 0, 0)
	assert_false(p.scenario.milestones_done[0], "two paths apart")
	assert_true(p.execute(WorldArea.path_place([[17, 20, 12, -1], [18, 20, 12, -1], [19, 20, 12, -1]], PathNode.KIND_PATH, "paved")).ok)
	_end_day(p, 0, 1)
	assert_true(p.scenario.milestones_done[0], "joined")


func test_milestones_stay_done_across_a_load() -> void:
	var d: ScenarioDef = _def("t_m_keep", {"kind": "guests", "target": 2000}, [{"kind": "guests", "target": 10}, {"kind": "guests", "target": 20}])
	var p: Park = _park(d)
	p.guests.in_park = 15
	_end_day(p, 0, 0)
	p = _reload(p)
	p.guests.in_park = 0
	_end_day(p, 0, 1)
	assert_true(p.scenario.milestones_done[0], "once done, stays done")
	assert_false(p.scenario.milestones_done[1])
	var list: Array[Dictionary] = p.scenario.milestones(p)
	assert_eq(int(list[0]["now"]), 10)
	assert_eq(int(list[1]["now"]), 0)


# Validation ----------------------------------------------------------------------

func test_bad_goals_are_refused_with_a_clear_message() -> void:
	assert_eq(Objectives.objective_problem({}), "", "no goal is fine")
	assert_true(Objectives.objective_problem({"kind": "fame"}).begins_with("kind must be one of"))
	assert_eq(Objectives.objective_problem({"kind": "park_value"}), "target is missing")
	assert_eq(Objectives.objective_problem({"kind": "guests", "target": 5000}), "target must be a whole number from 1 to 2000")
	assert_eq(Objectives.objective_problem({"kind": "ride_income", "target": 100, "months": 4}), "months must be a whole number from 1 to 3")
	assert_eq(Objectives.objective_problem({"kind": "rescue", "rating": 600}), "months is missing")
	assert_eq(Objectives.objective_problem({"kind": "guests", "target": 5, "colour": 1}), "unknown key colour")
	assert_eq(Objectives.objective_problem({"kind": "coasters", "target": 2, "different": "yes"}), "different must be true or false")
	assert_eq(Objectives.objective_problem({"kind": "guests", "target": 2.5}), "target must be a whole number from 1 to 2000")
	assert_eq(Objectives.milestone_problem({"kind": "staff", "target": 1, "role": "juggler"}), "role must be one of handyman, mechanic, security, entertainer")
	assert_eq(Objectives.milestone_problem({"kind": "open_ride_type", "target": 1}), "def is missing")
	assert_eq(Objectives.milestone_problem({"kind": "open_ride_type", "target": 1, "def": "Big Wheel"}), "def must be a definition id")
	assert_eq(Objectives.milestone_problem({"kind": "monthly_profit", "target": 1, "months": [12]}), "months must be a list of months from 0 (January) to 11")
	assert_eq(Objectives.milestone_problem({"kind": "land_bought", "target": 1, "area": [5, 5, 1, 1]}), "area must be [x0, y0, x1, y1] with x0 <= x1 and y0 <= y1")
	assert_eq(Objectives.milestone_problem({"kind": "paths_join", "from": [1, 1]}), "to is missing")
	assert_eq(Objectives.milestone_problem({"kind": "repair_ride", "def": "big_wheel"}), "", "no target needed")
