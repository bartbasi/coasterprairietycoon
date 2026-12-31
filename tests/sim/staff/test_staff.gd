# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Hiring, firing, wages, handymen and mechanics (DESIGN 12, ECONOMY 7).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _hire(park: Park, kind: String) -> StaffMember:
	var result: CommandResult = park.execute(StaffArea.staff_hire(kind))
	assert_true(result.ok, "hired: %s" % result.error)
	return park.staff.member(int(result.data.get("id", 0))) if result.ok else null


func test_hire_charges_the_fee_and_starts_at_the_gate() -> void:
	var park: Park = Fixture.make_park()
	var cash: int = park.finance.cash
	assert_eq(park.check(StaffArea.staff_hire("handyman")).cost, 5000)
	var m: StaffMember = _hire(park, "handyman")
	assert_eq(park.finance.cash, cash - 5000)
	assert_eq(park.finance.source_total("L29", m.id, 0), -5000)
	assert_eq(m.node, park.world.gate_node)
	assert_eq(park.check(StaffArea.staff_hire("security")).error, "not_available")
	assert_eq(park.check(StaffArea.staff_hire("juggler")).error, "bad_value")
	assert_eq(park.check({"type": "staff_hire", "kind": 5}).error, "bad_value")


func test_no_hiring_with_cash_below_zero() -> void:
	var park: Park = Fixture.make_park()
	park.finance.add(park, "L33", -park.finance.cash - 100)
	assert_eq(park.check(StaffArea.staff_hire("mechanic")).error, "no_cash")


func test_fire_removes_and_releases_its_ride() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "mechanic")
	var ride: Ride = Ride.new()
	ride.id = 9
	ride.mechanic = m.id
	park.rides.by_id[9] = ride
	park.rides.ids.append(9)
	m.job = "repair"
	m.job_target = 9
	assert_true(park.execute(StaffArea.staff_fire(m.id)).ok)
	assert_null(park.staff.member(m.id))
	assert_eq(ride.mechanic, 0)
	assert_eq(park.check(StaffArea.staff_fire(m.id)).error, "unknown_id")
	assert_eq(park.check({"type": "staff_fire", "id": "x"}).error, "unknown_id")


func test_wages_total_the_monthly_amount() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "handyman")
	for day: int in 8:
		park.clock.tick = day * SimClock.TICKS_PER_DAY + SimClock.TICKS_PER_DAY - 1
		park.staff.end_day(park)
	assert_eq(park.finance.source_total("L28", m.id, 0), -12000, "the monthly wage exactly")
	assert_eq(park.staff.wage("mechanic", 1), 20000)
	assert_eq(park.staff.wage("mechanic", 3), 29000)


func test_handyman_sweeps_vomit_first() -> void:
	var park: Park = Fixture.make_park()
	var near: int = Fixture.node_at(park, Vector2i(12, 18))
	var far: int = Fixture.node_at(park, Vector2i(12, 10))
	park.world.add_litter(near, 1)
	park.world.add_vomit(far, 1)
	var m: StaffMember = _hire(park, "handyman")
	Fixture.run(park, 30)
	assert_eq(m.job, "sweep")
	assert_eq(m.job_target, far, "vomit within 15 tiles beats nearer litter")
	for i: int in 3000:
		park.tick()
		if park.world.paths.node(far).vomit == 0:
			break
	assert_eq(park.world.paths.node(far).vomit, 0, "swept")
	assert_true(m.jobs_done >= 1)


func test_handyman_empties_a_full_bin() -> void:
	var park: Park = Fixture.make_park()
	var node: int = Fixture.node_at(park, Vector2i(12, 16))
	park.world.set_item(node, 1, "litter_bin", true, 0, 0)
	park.world.paths.node(node).item_fill[1] = PathNode.BIN_SIZE
	_hire(park, "handyman")
	for i: int in 2000:
		park.tick()
		if park.world.paths.node(node).item_fill[1] == 0:
			break
	assert_eq(park.world.paths.node(node).item_fill[1], 0)


func _carousel(park: Park) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	if not placed.ok:
		fail("carousel not placed: %s" % placed.error)
		return null
	var id: int = int(placed.data["id"])
	park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2))
	park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2))
	park.execute(RideArea.ride_open(id))
	return park.rides.ride(id)


func test_mechanic_answers_a_breakdown_and_repairs() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var m: StaffMember = _hire(park, "mechanic")
	ride.state = Ride.State.BROKEN
	ride.breakdown = "B6"
	ride.broke_tick = park.clock.tick
	ride.condition = 20
	for i: int in 3000:
		park.tick()
		if ride.state == Ride.State.OPEN:
			break
	assert_eq(ride.state, Ride.State.OPEN, "repaired")
	assert_eq(ride.condition, 85, "level 1 repair condition")
	assert_eq(ride.mechanic, 0)
	assert_eq(m.jobs_done, 1)


func test_mechanic_inspects_a_due_ride() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	park.clock.tick = 5 * SimClock.TICKS_PER_DAY
	ride.last_inspection_tick = 0
	ride.condition = 50
	_hire(park, "mechanic")
	for i: int in 3000:
		park.tick()
		if ride.condition == 100:
			break
	assert_eq(ride.condition, 100, "inspected")
	assert_eq(ride.state, Ride.State.OPEN, "stays open while inspected")


func test_staff_save_round_trip() -> void:
	var park: Park = Fixture.make_park()
	_hire(park, "handyman")
	_hire(park, "mechanic")
	park.world.add_litter(Fixture.node_at(park, Vector2i(12, 12)), 2)
	Fixture.run(park, 157)
	var saved: Dictionary = park.staff.to_dict()
	var text: String = JSON.stringify(saved, "", true, true)
	var copy: StaffStore = StaffStore.new()
	assert_true(copy.from_dict(park, JSON.parse_string(text)))
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text)
	assert_false(copy.from_dict(park, {"members": "nope"}), "bad shape refused")
	assert_true(copy.from_dict(park, {"members": [{"id": 1.5, "kind": "handyman"}, {"id": 3, "kind": "wizard"}]}))
	assert_eq(copy.ids.size(), 0, "bad members dropped")


func test_idle_handyman_sees_work_freed_by_a_firing() -> void:
	var park: Park = Fixture.make_park()
	var node: int = Fixture.node_at(park, Vector2i(12, 9))
	park.world.add_litter(node, 2)
	var a: StaffMember = _hire(park, "handyman")
	Fixture.run(park, 30)
	assert_eq(a.job_target, node)
	var b: StaffMember = _hire(park, "handyman")
	Fixture.run(park, 200)
	assert_eq(b.job, "", "nothing left for the second one")
	park.execute(StaffArea.staff_fire(a.id))
	Fixture.run(park, 200)
	assert_eq(b.job_target, node, "the freed job is taken up")


func test_idle_handyman_sees_litter_a_guest_drops() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "handyman")
	Fixture.run(park, 200)
	assert_eq(m.job, "", "a clean park")
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 10))
	g.container = true
	g.container_s = GuestStore.BIN_LOOK_S - 1
	Fixture.run(park, 40)
	var node: int = Fixture.node_at(park, Vector2i(12, 10))
	assert_true(park.world.paths.node(node).litter > 0 or m.job == "sweep", "litter dropped")
	Fixture.run(park, 200)
	assert_true(m.job == "sweep" or m.jobs_done > 0, "the idle handyman goes for it")


func test_hiring_is_allowed_with_less_cash_than_the_fee() -> void:
	var park: Park = Fixture.make_park()
	park.finance.add(park, "L33", -park.finance.cash + 100)
	assert_true(park.check(StaffArea.staff_hire("handyman")).ok, "cash 1.00, fee 50.00: allowed (DESIGN 13.6)")
	assert_true(park.execute(StaffArea.staff_hire("handyman")).ok)
	assert_eq(park.finance.cash, 100 - 5000)
	assert_eq(park.execute(StaffArea.staff_hire("handyman")).error, "no_cash", "refused once below zero")
