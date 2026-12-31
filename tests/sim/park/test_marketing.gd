# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Marketing campaigns: costs, lengths, limits, charges, arrivals and
## vouchers (DESIGN 14, ECONOMY 10).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

var _lib: DefLibrary


func before_each() -> void:
	_lib = DefLoader.new().load_all()


func _park(admission: String = "rides", fee: int = 0) -> Park:
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	def.admission = admission
	def.entrance_fee = fee
	var p: Park = Park.new(_lib, 8)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, def)
	return p


func _end_day(p: Park) -> void:
	p.clock.tick = (p.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
	p.marketing.end_day(p)
	if p.clock.ends_month():
		p.marketing.end_month(p)
	p.clock.tick += 1


func _kinds(p: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Dictionary in p.events.drain():
		out.append(str(e["kind"]))
	return out


func test_cost_is_the_minimum_or_the_rate_times_capacity() -> void:
	var p: Park = _park()
	assert_eq(Marketing.month_cost(p, "park_ads"), 40000, "G_cap 50 pays the minimum")
	var f: Park = Fixture.make_park()
	assert_eq(f.guests.park_capacity(f), 50)
	assert_eq(Marketing.month_cost(f, "food_vouchers"), 12000)


func test_park_ads_charge_monthly_in_advance_and_end() -> void:
	var p: Park = _park()
	var cash: int = p.finance.cash
	var started: CommandResult = p.execute(ParkArea.start_campaign("park_ads", 2))
	assert_true(started.ok, started.error)
	assert_eq(started.cost, 40000)
	var id: int = int(started.data["id"])
	assert_eq(p.finance.cash, cash - 40000, "the first month at the start")
	assert_eq(p.marketing.f_market(), 1250)
	assert_eq(p.check(ParkArea.start_campaign("park_ads", 1)).error, "too_many")
	assert_eq(p.check(ParkArea.start_campaign("park_ads", 5)).error, "bad_value", "4 months at most")
	assert_true(_kinds(p).has("park.campaign_started"))
	for i: int in SimClock.DAYS_PER_MONTH:
		_end_day(p)
	assert_eq(p.finance.cash, cash - 80000, "the second month at the month end")
	for i: int in SimClock.DAYS_PER_MONTH:
		_end_day(p)
	assert_true(p.marketing.campaign(id).is_empty(), "ended after two months")
	assert_eq(p.finance.cash, cash - 80000, "never charged a third time")
	assert_eq(p.marketing.f_market(), 1000)
	assert_true(_kinds(p).has("park.campaign_ended"))
	assert_eq(p.finance.source_total("L30", Marketing.SOURCE_BASE + id, 0), -80000, "both charges by campaign")


func test_campaign_rules_per_type() -> void:
	var p: Park = _park()
	assert_eq(p.check(ParkArea.start_campaign("free_entry", 1)).error, "no_entry_fee", "Rides only park")
	assert_eq(p.check(ParkArea.start_campaign("ride_ads", 1, 99)).error, "unknown_id")
	assert_eq(p.check(ParkArea.start_campaign("food_vouchers", 1, 0, "burger_stall")).error, "not_sold")
	assert_eq(p.check(ParkArea.start_campaign("food_vouchers", 1, 0, "carousel")).error, "unknown_id")
	assert_eq(p.check(ParkArea.start_campaign("blimp", 1)).error, "bad_value")
	assert_eq(p.check({"type": "start_campaign", "campaign": "park_ads", "months": "two"}).error, "bad_value")
	var e: Park = _park("entrance", 900)
	assert_true(e.check(ParkArea.start_campaign("free_entry", 3)).ok)
	p.finance.add(p, "L33", -6000000)
	assert_eq(p.check(ParkArea.start_campaign("park_ads", 1)).error, "no_cash")


func test_stopping_and_a_demolished_ride_end_campaigns() -> void:
	var p: Park = _park()
	var id: int = int(p.execute(ParkArea.start_campaign("park_ads", 3)).data["id"])
	assert_eq(p.check(ParkArea.stop_campaign(id + 5)).error, "unknown_id")
	assert_true(p.execute(ParkArea.stop_campaign(id)).ok)
	assert_true(p.marketing.campaigns.is_empty())
	p.marketing.campaigns.append({"id": 9, "type": "ride_ads", "ride": 77, "item": "", "start": 0, "end": 99999,
		"months": 2, "paid_months": 1, "cost": 25000})
	_end_day(p)
	assert_true(p.marketing.campaigns.is_empty(), "the ride is gone")


func test_campaigns_raise_arrivals() -> void:
	var p: Park = _park()
	var real: GuestStore = GuestStore.new()
	var before: int = real._compute_rate(p)
	p.execute(ParkArea.start_campaign("park_ads", 1))
	assert_eq(before, 1400, "G_cap 50 at rating 500")
	assert_eq(real._compute_rate(p), 1750, "f_market 1.25")


func test_vouchers_are_drawn_and_free_entry_is_used_at_the_gate() -> void:
	var p: Park = _park("entrance", 900)
	p.execute(ParkArea.start_campaign("free_entry", 1))
	var got: int = 0
	for i: int in 200:
		if p.marketing.draw_voucher(p).begins_with("entry:"):
			got += 1
	assert_true(got > 15 and got < 60, "chance 0.2 / 1.2 per guest: %d of 200" % got)
	assert_eq(Marketing.voucher_source("entry:3"), Marketing.SOURCE_BASE + 3)
	assert_eq(Marketing.voucher_ride("ride:12:4"), 12)
	assert_eq(Marketing.voucher_item("food:burger_stall:2"), "burger_stall")
	assert_eq(Marketing.voucher_ride("entry:3"), 0)
	assert_eq(Marketing.voucher_ride("ride:x:1"), 0)


func test_free_entry_voucher_at_the_gate() -> void:
	var park: Park = Fixture.make_park()
	park.finance.admission = "entrance"
	park.finance.entrance_fee = 900
	park.rides.entry_value = 100
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 19))
	g.inside = false
	park.guests.in_park -= 1
	g.voucher = "entry:4"
	var cash: int = g.cash
	park.guests._at_gate(park, g, park.clock.tick)
	assert_true(g.inside, "entered free though the fee is far above the fair value")
	assert_eq(g.cash, cash)
	assert_eq(g.voucher, "")
	assert_eq(park.finance.source_count("L10", Marketing.SOURCE_BASE + 4, 0), 1, "a zero entry counts the use")


func test_save_round_trip_and_bad_campaigns() -> void:
	var p: Park = _park()
	p.execute(ParkArea.start_campaign("park_ads", 3))
	var q: Marketing = Marketing.new()
	assert_true(q.from_dict(p, p.marketing.to_dict()))
	assert_eq(q.to_dict(), p.marketing.to_dict())
	var r: Marketing = Marketing.new()
	assert_true(r.from_dict(p, {"next_id": 5, "campaigns": [
		{"id": 1, "type": "park_ads", "start": 0, "end": 9600, "months": 1, "paid_months": 1, "cost": 40000},
		{"id": 2, "type": "laser_show", "start": 0, "end": 9600, "months": 1},
		{"id": 9, "type": "park_ads", "start": 0, "end": 9600, "months": 1},
		{"id": 3, "type": "ride_ads", "start": 50, "end": 10, "months": 1},
		"junk"]}))
	assert_eq(r.campaigns.size(), 1, "only the good one loads")
	assert_eq(r.next_id, 5)


func test_a_loaded_park_markets_on_the_same() -> void:
	var p: Park = _park()
	p.execute(ParkArea.start_campaign("park_ads", 2))
	for i: int in SimClock.TICKS_PER_DAY * 3:
		p.tick()
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true)), _lib)
	assert_not_null(q, SaveStore.last_error)
	q.guests = Fakes.FakeGuests.new()
	p.guests = Fakes.FakeGuests.new()
	for park: Park in [p, q]:
		for i: int in SimClock.TICKS_PER_MONTH:
			park.tick()
	assert_eq(q.marketing.to_dict(), p.marketing.to_dict())
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))


func test_free_ride_voucher_rides_free_once() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2))
	park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2))
	assert_true(park.execute(RideArea.ride_open(id)).ok)
	var ride: Ride = park.rides.ride(id)
	Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.intensity_high = 600
	g.max_visit_s = 100000
	g.voucher = "ride:%d:6" % id
	var cash: int = g.cash
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal_id, id)
	var rode: bool = false
	for i: int in 6000:
		park.tick()
		if g.rides_ridden.get(id, 0) > 0:
			rode = true
			break
	assert_true(rode, "rode it")
	assert_eq(g.cash, cash, "paid nothing")
	assert_eq(g.voucher, "", "used up")
	assert_eq(park.finance.source_count("L11", Marketing.SOURCE_BASE + 6, 0), 1)


func test_food_voucher_is_half_price() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.stall_place("burger_stall", 13, 12, 3))
	assert_true(placed.ok, placed.error)
	var s: Stall = park.stalls.stall(int(placed.data["id"]))
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	g.voucher = "food:burger_stall:2"
	assert_eq(park.guests._stall_price_for(g, s), s.price / 2)
	g.voucher = "food:fries_stall:2"
	assert_eq(park.guests._stall_price_for(g, s), s.price)
