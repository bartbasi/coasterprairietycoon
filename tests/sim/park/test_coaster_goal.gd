# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The coaster goal (Objectives.good_coasters, coaster_reason): a coaster
## counts once its tested track has been open to guests, keeps counting while
## broken, inspected or in overhaul, and stops when it is closed at a month's
## end, when its track needs a new test, or when it is demolished. The flag
## survives saving and loading, and a won park stays won.

const HOPPER: String = "junior_coaster_meadow_hopper"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _park() -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, 12)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	return p


## A real coaster from the built-in design, marked tested with E 650 as a
## passed test leaves it, closed.
func _coaster(p: Park, at: Vector2i = Vector2i(20, 30)) -> Ride:
	var res: CommandResult = p.execute(DesignArea.design_place((_defs().designs[HOPPER] as TrackDesign).to_dict(), at.x, at.y, 12, 0))
	assert_true(res.ok, res.error)
	var r: Ride = p.rides.ride(int(res.data["id"]))
	r.needs_test = false
	r.excitement = 650
	r.state = Ride.State.CLOSED
	return r


## The ride opens as the open command leaves it (the flag is set there and
## on every tick).
func _open(r: Ride) -> void:
	r.state = Ride.State.OPEN
	RideStore._step_goal(r)


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var back: Park = SaveStore.park_from_dict(JSON.parse_string(text), _defs())
	assert_not_null(back, "loads: %s" % SaveStore.last_error)
	return back


func test_it_counts_once_tested_and_open() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p)
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "not_open", "tested, never open")
	assert_eq(Objectives.good_coasters(p, 600, 0, false), 0)
	_open(r)
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "")
	assert_eq(Objectives.good_coasters(p, 600, 0, false), 1)
	assert_eq(Objectives.coaster_reason(p, r, 700, 0), "too_dull")
	var rows: Array[Dictionary] = Objectives.coaster_rows(p, 600, 0, false)
	assert_eq(rows.size(), 1)
	assert_eq(rows[0], {"ride": r.id, "name": r.name, "counts": true, "reason": ""})


func test_it_keeps_counting_while_broken_inspected_or_in_overhaul() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p)
	_open(r)
	r.state = Ride.State.BROKEN
	r.breakdown = "B1"
	p.rides.end_month(p)
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "", "broken at the month's end")
	r.state = Ride.State.OPEN
	r.mechanic = 99
	p.rides.end_month(p)
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "", "being inspected")
	r.mechanic = 0
	r.state = Ride.State.CLOSED
	r.overhaul_until = p.clock.tick + 100
	p.rides.end_month(p)
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "", "in overhaul at the month's end")


func test_closed_at_the_months_end_it_stops() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p)
	_open(r)
	r.state = Ride.State.CLOSED
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "", "closed for a moment in the month")
	p.rides.end_month(p)
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "not_open")
	assert_eq(Objectives.good_coasters(p, 600, 0, false), 0)
	_open(r)
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "", "open again")


func test_a_track_that_needs_a_new_test_stops_it() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p)
	_open(r)
	r.needs_test = true
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "needs_test", "at once, before any tick")
	RideStore._step_goal(r)
	assert_false(r.goal_counted)
	r.needs_test = false
	r.state = Ride.State.CLOSED
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "not_open", "tested again, not yet open")
	_open(r)
	assert_eq(Objectives.coaster_reason(p, r, 600, 0), "")


func test_demolished_it_is_gone() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p)
	_open(r)
	r.state = Ride.State.CLOSED
	p.rides.demolish(p, r, 0, false)
	assert_eq(Objectives.good_coasters(p, 0, 0, false), 0)
	assert_eq(Objectives.coaster_rows(p, 0, 0, false).size(), 0)


func test_with_different_types_one_counts_and_the_other_says_why() -> void:
	var p: Park = _park()
	var a: Ride = _coaster(p, Vector2i(10, 30))
	var b: Ride = _coaster(p, Vector2i(40, 30))
	_open(a)
	_open(b)
	var rows: Array[Dictionary] = Objectives.coaster_rows(p, 600, 0, true)
	assert_eq(rows.size(), 2)
	assert_eq(str(rows[0]["reason"]), "")
	assert_eq(str(rows[1]["reason"]), "same_type")
	assert_eq(Objectives.good_coasters(p, 600, 0, true), 1)


func test_the_flag_survives_saving_and_loading() -> void:
	var p: Park = _park()
	var open: Ride = _coaster(p, Vector2i(10, 30))
	var paused: Ride = _coaster(p, Vector2i(40, 30))
	_open(open)
	_open(paused)
	paused.state = Ride.State.CLOSED
	var text: String = JSON.stringify(SaveStore.park_to_dict(p))
	assert_eq(text.count("goal_counted"), 1, "only the one that differs from its state writes it")
	var q: Park = _reload(p)
	assert_true(q.rides.ride(open.id).goal_counted, "open")
	assert_true(q.rides.ride(paused.id).goal_counted, "closed for a moment, still counting")
	q.rides.end_month(q)
	assert_false(q.rides.ride(paused.id).goal_counted)
	var again: Park = _reload(q)
	assert_eq(Objectives.coaster_reason(again, again.rides.ride(paused.id), 600, 0), "not_open")
	assert_eq(Objectives.good_coasters(again, 600, 0, false), 1)
	# A save written before the flag existed: an open tested coaster counts.
	var old: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	for item: Dictionary in old["rides"]["rides"]:
		item.erase("goal_counted")
	var from_old: Park = SaveStore.park_from_dict(old, _defs())
	assert_not_null(from_old, SaveStore.last_error)
	assert_true(from_old.rides.ride(open.id).goal_counted, "an old save's open coaster counts")
	for bad: Variant in ["yes", 3, null, [true]]:
		var odd: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
		for item: Dictionary in odd["rides"]["rides"]:
			item["goal_counted"] = bad
		assert_not_null(SaveStore.park_from_dict(odd, _defs()), "a bad flag loads: %s" % str(bad))


func test_a_won_park_stays_won() -> void:
	var p: Park = _park()
	var r: Ride = _coaster(p)
	_open(r)
	p.scenario.outcome = ScenarioState.Outcome.WON
	r.state = Ride.State.CLOSED
	p.rides.end_month(p)
	var q: Park = _reload(p)
	assert_eq(q.scenario.outcome, ScenarioState.Outcome.WON)
