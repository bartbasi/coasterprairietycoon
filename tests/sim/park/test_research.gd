# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Research: funding, priorities, daily points, unlocks and locks
## (DESIGN 15, ECONOMY 8).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

var _lib: DefLibrary


func before_each() -> void:
	_lib = DefLoader.new().load_all()


## The slice with a research list. The carousel is also in "available", so
## it stays open from the start.
## A park with work starts at Low (DESIGN 15.1); these tests count days at
## Normal, so they set it, as a player would.
func _park(research: PackedStringArray, seed_value: int = 3) -> Park:
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	def.research = research
	# The rule without "research_funding": the slice data names a level now.
	def.research_funding = ""
	var p: Park = Park.new(_lib, seed_value)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, def)
	_started_at = p.research.funding
	if p.research.funding != Research.Funding.NONE:
		p.research.funding = Research.Funding.NORMAL
	return p


var _started_at: int = -1


func _end_day(p: Park) -> void:
	p.clock.tick = (p.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
	p.research.end_day(p)
	p.clock.tick += 1


func _kinds(p: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Dictionary in p.events.drain():
		out.append(str(e["kind"]))
	return out


func test_a_scenario_without_research_locks_nothing() -> void:
	var p: Park = _park(PackedStringArray())
	assert_eq(p.research.funding, Research.Funding.NONE)
	assert_false(p.research.is_locked(p, "bumper_cars"))
	assert_eq(p.check(ParkArea.set_research(2)).error, "research_complete")
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
	assert_eq(p.finance.source_total("L31", 0, 1), 0, "no charge")


func test_locked_items_refuse_with_research_and_the_name() -> void:
	var p: Park = _park(PackedStringArray(["bumper_cars", "pizza_stall", "carousel"]))
	assert_true(p.research.is_locked(p, "bumper_cars"))
	assert_false(p.research.is_locked(p, "carousel"), "available ids stay open")
	var ride: CommandResult = p.check(RideArea.ride_place("bumper_cars", 30, 20, 0))
	assert_eq(ride.error, "research")
	assert_eq(str(ride.data["name"]), _lib.rides["bumper_cars"].name)
	var stall: CommandResult = p.check(RideArea.stall_place("pizza_stall", 30, 20, 0))
	assert_eq(stall.error, "research")
	assert_ne(p.check(RideArea.ride_place("carousel", 30, 20, 0)).error, "research")
	assert_false(RideArea.is_available(p, "bumper_cars"))


func test_points_unlock_items_in_order_and_carry_over() -> void:
	var p: Park = _park(PackedStringArray(["bumper_cars", "pizza_stall"]))
	assert_eq(_started_at, Research.Funding.LOW, "Low when there is work")
	assert_eq(p.research.current(p), "bumper_cars")
	for i: int in 8:
		_end_day(p)
	assert_eq(p.research.points, 192)
	assert_true(p.research.is_locked(p, "bumper_cars"))
	var prog: Dictionary = p.research.progress(p)
	assert_eq(int(prog["percent"]), 96)
	assert_eq(int(prog["days_left"]), 1)
	_end_day(p)
	assert_false(p.research.is_locked(p, "bumper_cars"), "200 points at Normal take 9 days")
	assert_eq(p.research.points, 16, "the surplus carries")
	assert_true(RideArea.is_available(p, "bumper_cars"), "a researched id can be built")
	assert_true(p.check(RideArea.ride_place("bumper_cars", 30, 20, 0)).error != "research")
	assert_true(_kinds(p).has("park.research_done"))
	assert_eq(p.research.current(p), "pizza_stall")
	for i: int in 8:
		_end_day(p)
	assert_eq(p.research.current(p), "")
	assert_eq(p.research.funding, Research.Funding.NONE, "funding stops when nothing is left")
	assert_true(_kinds(p).has("park.research_complete"))


func test_priorities_pick_the_next_item() -> void:
	var p: Park = _park(PackedStringArray(["bumper_cars", "twisting_arm", "pizza_stall"]))
	assert_true(p.execute(ParkArea.set_research_priority("gentle", false)).ok)
	assert_eq(p.research.current(p), "twisting_arm")
	p.execute(ParkArea.set_research_priority("thrill", false))
	assert_eq(p.research.current(p), "pizza_stall")
	for c: String in Research.CATEGORIES:
		p.execute(ParkArea.set_research_priority(c, false))
	assert_eq(p.research.current(p), "bumper_cars", "all off counts as all on")
	assert_eq(p.check(ParkArea.set_research_priority("rockets", true)).error, "bad_value")
	assert_eq(p.check({"type": "set_research_priority", "category": 4, "on": true}).error, "bad_value")


func test_funding_levels_charge_each_month() -> void:
	var p: Park = _park(PackedStringArray(["bumper_cars", "pizza_stall", "twisting_arm"]))
	assert_true(p.execute(ParkArea.set_research(3)).ok)
	assert_eq(p.check(ParkArea.set_research(4)).error, "bad_value")
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
	assert_eq(p.finance.source_total("L31", 0, 1), -55000, "High costs $550")
	assert_true(p.finance.ledger_matches())


func test_negative_cash_stops_research() -> void:
	var p: Park = _park(PackedStringArray(["bumper_cars"]))
	p.finance.add(p, "L33", -6000000)
	_end_day(p)
	assert_eq(p.research.funding, Research.Funding.NONE)
	assert_eq(p.research.points, 0)
	assert_eq(p.check(ParkArea.set_research(1)).error, "no_cash")
	assert_true(p.check(ParkArea.set_research(0)).ok)


func test_save_round_trip_and_bad_fields() -> void:
	var p: Park = _park(PackedStringArray(["bumper_cars", "pizza_stall"]))
	for i: int in 10:
		_end_day(p)
	p.execute(ParkArea.set_research_priority("shops", false))
	var q: Research = Research.new()
	assert_true(q.from_dict(p, p.research.to_dict()))
	assert_eq(q.to_dict(), p.research.to_dict())
	var r: Research = Research.new()
	assert_true(r.from_dict(p, {"funding": 7, "priorities": [1, false], "done": [3, "x", "x"], "points": -4}))
	assert_eq(r.funding, Research.Funding.NONE)
	assert_eq(r.priorities[0], true)
	assert_eq(r.priorities[1], false)
	assert_eq(r.done, PackedStringArray(["x"]))
	assert_eq(r.points, 0)


func test_a_loaded_park_researches_on_the_same() -> void:
	var p: Park = _park(PackedStringArray(["bumper_cars", "pizza_stall"]), 41)
	for i: int in SimClock.TICKS_PER_DAY * 5:
		p.tick()
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true)), _lib)
	assert_not_null(q, SaveStore.last_error)
	q.guests = Fakes.FakeGuests.new()
	p.guests = Fakes.FakeGuests.new()
	for park: Park in [p, q]:
		for i: int in SimClock.TICKS_PER_DAY * 6:
			park.tick()
	assert_eq(q.research.to_dict(), p.research.to_dict())
	assert_false(q.research.is_locked(q, "bumper_cars"))
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
