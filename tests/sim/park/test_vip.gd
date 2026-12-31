# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## VIP guests (DESIGN 7.19): when they come, their demands, the visit and the
## verdict.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const TPM: int = SimClock.TICKS_PER_MONTH
const TPD: int = SimClock.TICKS_PER_DAY


func _park(vip_months: Array = [], live: bool = false) -> Park:
	var park: Park = Fixture.make_park()
	var d: ScenarioDef = ScenarioDef.new()
	d.id = "t_vip"
	d.vip = {"months": vip_months} if not vip_months.is_empty() else {}
	park.defs.scenarios[d.id] = d
	park.scenario.def = d
	park.rating.live = live
	return park


## The last tick of month index month, then the VIP's month end check.
func _month_end(park: Park, month: int) -> void:
	park.clock.tick = (month + 1) * TPM - 1
	park.vip.end_month(park)


func _ride(park: Park, def_id: String, excitement: int) -> Ride:
	var r: Ride = Ride.new()
	r.id = park.rides.next_id
	park.rides.next_id += 1
	r.def = park.defs.ride(def_id)
	r.state = Ride.State.OPEN
	r.excitement = excitement
	park.rides.by_id[r.id] = r
	park.rides.ids.append(r.id)
	return r


func _reload(park: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	return q


## Clover Meadow has had the live rating since 2026-12-24 (DESIGN 17), so
## the rule is checked with the live rating turned off by hand.
func test_a_park_without_the_live_rating_never_draws_for_a_vip() -> void:
	var lib: DefLibrary = Fixture.library()
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
	p.rating.live = false
	p.rating.value = 900
	var misc: String = str(p.rng.stream(RngStreams.MISC).state)
	for month: int in 24:
		p.clock.tick = (month + 1) * TPM - 1
		for day: int in SimClock.DAYS_PER_MONTH:
			p.vip.end_day(p)
		p.vip.end_month(p)
	assert_eq(int(p.vip.phase), int(VipVisit.Phase.NONE))
	assert_eq(p.vip.good_days, 0)
	assert_eq(str(p.rng.stream(RngStreams.MISC).state), misc, "no number drawn")


func test_a_scenario_sets_a_visit_and_the_vip_arrives_two_days_later() -> void:
	var park: Park = _park([2])
	park.events.drain()
	_month_end(park, 0)
	assert_eq(int(park.vip.phase), int(VipVisit.Phase.NONE), "month 1 is not on the list")
	_month_end(park, 1)
	assert_eq(int(park.vip.phase), int(VipVisit.Phase.COMING))
	assert_eq(park.vip.arrive_tick, 2 * TPM - 1 + 2 * TPD)
	var announced: bool = false
	for e: Dictionary in park.events.drain():
		if e["kind"] == "vip.announced":
			announced = true
			assert_eq((e["data"]["demands"] as Array).size(), 2, "no rides or stalls: clean and queue only")
	assert_true(announced)
	park = _reload(park)
	assert_eq(int(park.vip.phase), int(VipVisit.Phase.COMING), "the notice is saved")
	park.clock.tick = 2 * TPM
	while park.vip.phase == VipVisit.Phase.COMING and park.clock.tick < 2 * TPM + 3 * TPD:
		park.tick()
	assert_eq(int(park.vip.phase), int(VipVisit.Phase.VISITING))
	assert_true(park.clock.tick >= park.vip.arrive_tick)
	var g: Guest = park.guests.guest(park.vip.guest_id)
	assert_not_null(g)
	assert_eq(g.vip, 1)
	assert_eq(g.cash, VipVisit.CASH)
	assert_eq(g.max_visit_s, VipVisit.VISIT_S)
	assert_eq(str(g.thoughts[g.thoughts.size() - 1]["id"]), "T62", "its first thought")
	assert_false(park.guests._too_dear(g, 400000, 100), "a VIP never refuses on price")


func test_demands_fit_the_park() -> void:
	var park: Park = _park([1])
	_ride(park, "carousel", 237)
	_ride(park, "big_wheel", 180)
	var placed: CommandResult = park.execute(RideArea.stall_place("burger_stall", 13, 10, 3))
	assert_true(placed.ok, placed.error)
	_month_end(park, 0)
	var kinds: PackedStringArray = PackedStringArray()
	for d: Dictionary in park.vip.demands:
		kinds.append(str(d["kind"]))
		match str(d["kind"]):
			"ride":
				assert_eq(str(d["category"]), "gentle")
				assert_eq(int(d["excitement"]), 200, "the best gentle ride, 2.37, rounded down to 2.00")
			"eat":
				assert_eq(str(d["item"]), "burger_stall")
	assert_eq(kinds.size(), 3, "three of the four")


func test_live_rating_brings_a_visit_at_most_once_a_year() -> void:
	var park: Park = _park([], true)
	park.rating.value = 649
	for day: int in SimClock.DAYS_PER_MONTH:
		park.vip.end_day(park)
	assert_eq(park.vip.good_days, 0, "649 is under the line")
	park.rating.value = 650
	for day: int in SimClock.DAYS_PER_MONTH - 1:
		park.vip.end_day(park)
	for i: int in 50:
		_month_end(park, 0)
	assert_eq(int(park.vip.phase), int(VipVisit.Phase.NONE), "seven good days are not a full month")
	park.vip.end_day(park)
	var month: int = 0
	while park.vip.phase == VipVisit.Phase.NONE and month < 10:
		_month_end(park, month)
		month += 1
	assert_eq(int(park.vip.phase), int(VipVisit.Phase.COMING), "25% a qualifying month end")
	var year: int = park.clock.year()
	assert_eq(park.vip.last_year, year)
	# The visit ends; the rest of that calendar year brings no other.
	park.vip.phase = VipVisit.Phase.NONE
	var next_year_month: int = month
	while park.clock.year() == year and next_year_month < 40:
		_month_end(park, next_year_month)
		if park.clock.year() == year:
			assert_eq(int(park.vip.phase), int(VipVisit.Phase.NONE), "once a year")
		next_year_month += 1


func test_the_demands_are_checked_each_second() -> void:
	var park: Park = _park([1])
	var r: Ride = _ride(park, "carousel", 300)
	assert_true(park.execute(RideArea.stall_place("burger_stall", 13, 10, 3)).ok)
	_month_end(park, 0)
	park.vip.demands = [
		{"kind": "ride", "category": "gentle", "excitement": 300, "item": "", "state": "open"},
		{"kind": "eat", "category": "", "excitement": 0, "item": "burger_stall", "state": "open"},
		{"kind": "clean", "category": "", "excitement": 0, "item": "", "state": "open"}]
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	g.vip = 1
	park.vip.phase = VipVisit.Phase.VISITING
	park.vip.guest_id = g.id
	park.clock.tick = TPM + 20 * 100
	park.vip.tick(park)
	for d: Dictionary in park.vip.demands:
		assert_eq(str(d["state"]), "open")
	r.excitement = 299
	g.last_ride = r.id
	park.vip.tick(park)
	assert_eq(str(park.vip.demands[0]["state"]), "open", "2.99 is short")
	r.excitement = 300
	g.last_item = "burger_stall"
	park.vip.tick(park)
	assert_eq(str(park.vip.demands[0]["state"]), "met")
	assert_eq(str(park.vip.demands[1]["state"]), "met")
	assert_eq(str(g.thoughts[0]["id"]), "T63")
	park.world.add_litter(Fixture.node_at(park, Vector2i(12, 14)), 1)
	park.vip.tick(park)
	assert_eq(str(park.vip.demands[2]["state"]), "failed", "litter within 2 tiles")


func test_a_long_wait_fails_the_queue_demand() -> void:
	var park: Park = _park([1])
	_month_end(park, 0)
	park.vip.demands = [{"kind": "queue", "category": "", "excitement": 0, "item": "", "state": "open"}]
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	park.vip.phase = VipVisit.Phase.VISITING
	park.vip.guest_id = g.id
	g.state = Guest.State.QUEUING
	g.queue_start_tick = TPM
	park.clock.tick = TPM + 120 * 20
	park.vip.tick(park)
	assert_eq(str(park.vip.demands[0]["state"]), "open", "120 s is allowed")
	park.clock.tick = TPM + 121 * 20
	park.vip.tick(park)
	assert_eq(str(park.vip.demands[0]["state"]), "failed")


func _finish_with(park: Park, states: Array) -> String:
	park.vip.demands = []
	var kinds: Array = ["ride", "eat", "clean"]
	for i: int in states.size():
		park.vip.demands.append({"kind": kinds[i], "category": "gentle", "excitement": 0, "item": "x", "state": states[i]})
	park.vip.phase = VipVisit.Phase.VISITING
	park.vip.guest_id = 99999
	park.clock.tick += 20 - park.clock.tick % 20
	park.vip.tick(park)
	return park.vip.last_result


func test_the_verdict() -> void:
	var park: Park = _park()
	park.clock.tick = 1000
	assert_eq(_finish_with(park, ["met", "met", "open"]), "praise", "a clean visit counts as met")
	assert_eq(park.vip.praised, 1)
	assert_eq(park.marketing.f_market(), 1250)
	var until: int = park.marketing.vip_until
	assert_eq(until, park.clock.tick + 2 * TPM)
	park = _reload(park)
	assert_eq(park.marketing.f_market(), 1250, "saved")
	park.clock.tick = until - 2
	park.marketing.end_day(park)
	assert_eq(park.marketing.f_market(), 1250)
	park.clock.tick = until - 1
	park.marketing.end_day(park)
	assert_eq(park.marketing.f_market(), 1000, "two months later it is over")
	assert_eq(_finish_with(park, ["met", "failed", "met"]), "nothing")
	assert_eq(park.marketing.f_market(), 1000)
	assert_eq(_finish_with(park, ["open", "failed", "failed"]), "snub", "a ride never ridden is not met")
	assert_eq(park.marketing.f_market(), 900)
	assert_eq(park.marketing.vip_until, park.clock.tick + TPM)
	assert_eq(int(park.vip.phase), int(VipVisit.Phase.NONE))


func test_a_whole_visit_plays_the_same_after_a_load() -> void:
	var park: Park = _park([1])
	park.scenario.park_open = true
	_month_end(park, 0)
	park.clock.tick = TPM
	for i: int in 2 * TPD + 600:
		park.tick()
	assert_eq(int(park.vip.phase), int(VipVisit.Phase.VISITING))
	var q: Park = _reload(park)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	var left: bool = false
	for i: int in VipVisit.VISIT_S * 20 + 6000:
		park.tick()
		q.tick()
		for e: Dictionary in park.events.drain():
			if e["kind"] == "vip.left":
				left = true
		q.events.drain()
		if left:
			break
	assert_true(left, "the VIP left by the end of its visit")
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	assert_ne(park.vip.last_result, "")


func test_vip_praise_milestone_and_bad_data() -> void:
	assert_eq(Objectives.milestone_problem({"kind": "vip_praise", "target": 1}), "")
	var park: Park = _park()
	var m: Dictionary = {"kind": "vip_praise", "target": 1}
	assert_false(Objectives.is_met(Objectives.milestone_part(park, null, m)))
	park.vip.praised = 1
	assert_true(Objectives.is_met(Objectives.milestone_part(park, null, m)))
	assert_eq(UiCampaignBook.milestone_sentence(m), "Win a VIP's praise.")
	assert_eq(VipVisit.problem({}), "")
	assert_eq(VipVisit.problem({"months": [3, 15]}), "")
	assert_eq(VipVisit.problem({"months": [0]}), "months must be whole numbers from 1 to 1200")
	assert_eq(VipVisit.problem({"months": []}), "months must be a list of 1 to 64 scenario months")
	assert_eq(VipVisit.problem({"when": 3}), "unknown key when")


func test_a_bad_saved_visit_falls_back() -> void:
	var v: VipVisit = VipVisit.new()
	assert_true(v.from_dict(null, {"phase": 2, "guest": 0, "demands": [{"kind": "dance", "state": "open"}, "x"], "last_result": "hooray"}))
	assert_eq(int(v.phase), int(VipVisit.Phase.NONE), "a visit with no guest is dropped")
	assert_eq(v.demands.size(), 0)
	assert_eq(v.last_result, "")
