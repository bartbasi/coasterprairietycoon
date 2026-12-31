# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Patrol zones (DESIGN 12.7), training (12.6, ECONOMY 7) and handyman duties
## (12.2).
##
## The fixture map is 24 by 24 tiles, so 6 by 6 zone cells. The main path runs
## along x = 12 (cell x 3) from y = 8 to the gate at y = 20, and a cross path
## along y = 14 (cell y 3) from x = 4 to x = 20.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _hire(park: Park, kind: String) -> StaffMember:
	var result: CommandResult = park.execute(StaffArea.staff_hire(kind))
	assert_true(result.ok, "hired: %s" % result.error)
	return park.staff.member(int(result.data.get("id", 0))) if result.ok else null


func _ok(park: Park, command: Dictionary) -> void:
	var result: CommandResult = park.execute(command)
	assert_true(result.ok, "%s: %s" % [command["type"], result.error])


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


# ---------------------------------------------------------------- zones


func test_zone_commands_check_their_cells() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "handyman")
	assert_eq(StaffStore.zone_grid(park), Vector2i(6, 6))
	assert_eq(park.check(StaffArea.staff_zone(m.id, [[6, 0]])).error, "off_map")
	assert_eq(park.check(StaffArea.staff_zone(m.id, [[1]])).error, "bad_value")
	assert_eq(park.check(StaffArea.staff_zone(m.id, [[1.5, 2]])).error, "bad_value")
	assert_eq(park.check({"type": "staff_zone", "id": m.id}).error, "bad_value")
	assert_eq(park.check(StaffArea.staff_zone(99, [])).error, "unknown_id")
	_ok(park, StaffArea.staff_zone(m.id, [[3, 2], [1, 3], [3, 2]]))
	assert_eq(park.staff.zone_cells(m.id), [Vector2i(3, 2), Vector2i(1, 3)] as Array[Vector2i], "ascending, no repeats")
	assert_true(StaffStore.in_zone(m, Vector2i(12, 8)))
	assert_true(StaffStore.in_zone(m, Vector2i(7, 15)))
	assert_false(StaffStore.in_zone(m, Vector2i(8, 15)))
	_ok(park, StaffArea.staff_zone(m.id, []))
	assert_true(StaffStore.in_zone(m, Vector2i(23, 23)), "empty is the whole park")


func test_zone_copy_goes_to_the_same_kind_only() -> void:
	var park: Park = Fixture.make_park()
	var a: StaffMember = _hire(park, "handyman")
	var b: StaffMember = _hire(park, "handyman")
	var c: StaffMember = _hire(park, "mechanic")
	_ok(park, StaffArea.staff_zone(a.id, [[1, 3]]))
	assert_eq(park.check(StaffArea.staff_zone_copy(a.id, [b.id, c.id])).error, "wrong_kind")
	assert_eq(park.check(StaffArea.staff_zone_copy(a.id, [77])).error, "unknown_id")
	_ok(park, StaffArea.staff_zone_copy(a.id, [b.id]))
	assert_eq(park.staff.zone_cells(b.id), [Vector2i(1, 3)] as Array[Vector2i])
	assert_true(c.zone.is_empty())


func test_a_zoned_handyman_takes_jobs_only_inside() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "handyman")
	_ok(park, StaffArea.staff_zone(m.id, [[1, 3]]))
	var outside: int = Fixture.node_at(park, Vector2i(12, 18))
	park.world.add_litter(outside, 5)
	Fixture.run(park, 400)
	assert_ne(m.job_target, outside, "litter outside the zone is left")
	var inside: int = Fixture.node_at(park, Vector2i(5, 14))
	park.world.add_litter(inside, 1)
	# Guests raise this when they drop litter; a test that drops it must too.
	park.guests.dirt_made += 1
	for i: int in 4000:
		park.tick()
		if park.world.paths.node(inside).litter == 0:
			break
	assert_eq(park.world.paths.node(inside).litter, 0, "swept inside the zone")
	assert_eq(park.world.paths.node(outside).litter, 5)


func test_a_zoned_member_walks_to_its_zone_and_stays() -> void:
	var park: Park = Fixture.make_park()
	park.staff.vandalism = true
	var guard: StaffMember = _hire(park, "security")
	_ok(park, StaffArea.staff_zone(guard.id, [[1, 3]]))
	var arrived: int = -1
	for i: int in 6000:
		park.tick()
		var tile: Vector2i = park.world.paths.node(guard.node).tile
		if arrived < 0 and StaffStore.in_zone(guard, tile):
			arrived = i
		elif arrived >= 0 and not StaffStore.in_zone(guard, tile):
			fail("left its zone for %s at tick %d" % [str(tile), i])
			return
	assert_true(arrived >= 0, "got there")
	assert_true(park.staff.deterred(Vector2i(5, 14)), "its square goes with it")


func test_a_breakdown_calls_the_zoned_mechanic_first() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var a: StaffMember = _hire(park, "mechanic")
	var b: StaffMember = _hire(park, "mechanic")
	var exit_cell: Vector2i = park.world.paths.node(ride.exit_node).tile / StaffStore.ZONE_CELL
	_ok(park, StaffArea.staff_zone(b.id, [[exit_cell.x, exit_cell.y]]))
	Fixture.build_fields(park, [ride.exit_node])
	ride.state = Ride.State.BROKEN
	ride.breakdown = "B6"
	ride.broke_tick = park.clock.tick
	Fixture.run(park, 40)
	assert_eq(ride.mechanic, b.id, "the zone holding the exit beats a free mechanic with no zone")
	assert_ne(a.job, "repair")


func test_with_no_fitting_zone_any_mechanic_answers() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var a: StaffMember = _hire(park, "mechanic")
	_ok(park, StaffArea.staff_zone(a.id, [[0, 0]]))
	Fixture.build_fields(park, [ride.exit_node])
	ride.state = Ride.State.BROKEN
	ride.breakdown = "B6"
	ride.broke_tick = park.clock.tick
	Fixture.run(park, 40)
	assert_eq(ride.mechanic, a.id, "the last fallback: any free mechanic")


func test_a_zoned_mechanic_inspects_only_inside() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	park.clock.tick = 5 * SimClock.TICKS_PER_DAY
	ride.last_inspection_tick = 0
	ride.condition = 50
	var m: StaffMember = _hire(park, "mechanic")
	_ok(park, StaffArea.staff_zone(m.id, [[0, 0]]))
	Fixture.run(park, 1500)
	assert_eq(ride.condition, 50, "not its zone")
	_ok(park, StaffArea.staff_zone(m.id, []))
	for i: int in 3000:
		park.tick()
		if ride.condition == 100:
			break
	assert_eq(ride.condition, 100, "inspected once the zone allows")


# ---------------------------------------------------------------- duties


func test_duties_switch_jobs_off() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "handyman")
	assert_true(StaffStore.has_duty(m, "mow_grass"), "all on at hire")
	assert_eq(park.check(StaffArea.staff_duty(m.id, "juggle", false)).error, "bad_value")
	assert_eq(park.check({"type": "staff_duty", "id": m.id, "duty": "sweep_litter", "on": 0}).error, "bad_value")
	_ok(park, StaffArea.staff_duty(m.id, "sweep_litter", false))
	_ok(park, StaffArea.staff_duty(m.id, "empty_bins", false))
	_ok(park, StaffArea.staff_duty(m.id, "repair_items", false))
	assert_false(StaffStore.has_duty(m, "sweep_litter"))
	assert_true(StaffStore.has_duty(m, "sweep_vomit"))
	var litter: int = Fixture.node_at(park, Vector2i(12, 18))
	park.world.add_litter(litter, 4)
	var bin: int = Fixture.node_at(park, Vector2i(12, 17))
	park.world.set_item(bin, 1, "litter_bin", true, 0, 0)
	park.world.paths.node(bin).item_fill[1] = 40
	var bench: int = Fixture.node_at(park, Vector2i(12, 16))
	park.world.set_item(bench, 1, "bench", false, 0, 0, 1)
	park.world.break_item(bench, 1)
	Fixture.run(park, 600)
	assert_eq(m.job, "", "every job here is switched off")
	var vomit: int = Fixture.node_at(park, Vector2i(12, 15))
	park.world.add_litter(vomit, 2)
	park.world.add_vomit(vomit, 1)
	park.guests.dirt_made += 1
	for i: int in 3000:
		park.tick()
		if park.world.paths.node(vomit).vomit == 0:
			break
	assert_eq(park.world.paths.node(vomit).vomit, 0, "vomit is still swept")
	assert_eq(park.world.paths.node(vomit).litter, 2, "but not the litter beside it")
	_ok(park, StaffArea.staff_duty(m.id, "repair_items", true))
	for i: int in 3000:
		park.tick()
		if park.world.item_works(bench, 1):
			break
	assert_true(park.world.item_works(bench, 1), "repairs once switched back on")


func test_duties_are_for_handymen() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "mechanic")
	assert_eq(park.check(StaffArea.staff_duty(m.id, "sweep_litter", false)).error, "wrong_kind")


# ---------------------------------------------------------------- training


func test_training_costs_a_fee_and_a_day_and_raises_the_level() -> void:
	var park: Park = Fixture.make_park()
	park.staff.vandalism = true
	var guard: StaffMember = _hire(park, "security")
	Fixture.run(park, 400)
	var cash: int = park.finance.cash
	assert_eq(park.check(StaffArea.staff_train(guard.id)).cost, 30000)
	_ok(park, StaffArea.staff_train(guard.id))
	assert_eq(park.finance.cash, cash - 30000)
	assert_eq(park.finance.source_total("L29", guard.id, 0), -5000 - 30000)
	assert_eq(park.check(StaffArea.staff_train(guard.id)).error, "training")
	assert_true(StaffStore.is_training(guard))
	var away_from: int = -1
	var back: int = -1
	for i: int in 3 * SimClock.TICKS_PER_DAY:
		park.tick()
		if away_from < 0 and StaffStore.is_away(guard):
			away_from = park.clock.tick
			assert_eq(guard.node, park.world.gate_node, "leaves at the entrance")
			assert_false(park.staff.deterred(Fixture.GATE), "no cover while away")
		if away_from >= 0 and not StaffStore.is_away(guard):
			back = park.clock.tick
			break
	assert_true(away_from >= 0, "went away")
	assert_eq(back - away_from, SimClock.TICKS_PER_DAY, "for one day")
	assert_eq(guard.level, 2)
	assert_false(StaffStore.is_training(guard))
	assert_eq(guard.cover_r, 8, "a level 2 guard covers 8 tiles")
	assert_eq(park.staff.wage("security", guard.level), 18000)
	assert_eq(park.check(StaffArea.staff_train(guard.id)).cost, 60000)
	_ok(park, StaffArea.staff_train(guard.id))
	for i: int in 3 * SimClock.TICKS_PER_DAY:
		park.tick()
		if guard.level == 3:
			break
	assert_eq(guard.level, 3)
	assert_eq(park.check(StaffArea.staff_train(guard.id)).error, "max_level")


func test_no_training_with_cash_below_zero() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "handyman")
	park.finance.add(park, "L33", -park.finance.cash - 100)
	assert_eq(park.check(StaffArea.staff_train(m.id)).error, "no_cash")
	assert_eq(park.check(StaffArea.staff_train(42)).error, "unknown_id")


func test_a_mechanic_in_training_is_not_called() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var m: StaffMember = _hire(park, "mechanic")
	_ok(park, StaffArea.staff_train(m.id))
	ride.state = Ride.State.BROKEN
	ride.breakdown = "B6"
	ride.broke_tick = park.clock.tick
	Fixture.run(park, 200)
	assert_eq(ride.mechanic, 0, "nobody free")
	assert_true(StaffStore.is_training(m))
	for i: int in 3 * SimClock.TICKS_PER_DAY:
		park.tick()
		if ride.state == Ride.State.OPEN:
			break
	assert_eq(ride.state, Ride.State.OPEN, "repaired after training")
	assert_eq(ride.condition, 92, "at the level 2 repair condition")


# ---------------------------------------------------------------- save


func test_zones_duties_and_training_save_and_play_on() -> void:
	var park: Park = Fixture.make_park()
	var h: StaffMember = _hire(park, "handyman")
	var t: StaffMember = _hire(park, "mechanic")
	_ok(park, StaffArea.staff_zone(h.id, [[1, 3], [3, 4]]))
	_ok(park, StaffArea.staff_duty(h.id, "empty_bins", false))
	park.world.add_litter(Fixture.node_at(park, Vector2i(6, 14)), 3)
	Fixture.run(park, 300)
	_ok(park, StaffArea.staff_train(t.id))
	Fixture.run(park, 500)
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	assert_eq(q.staff.zone_cells(h.id), park.staff.zone_cells(h.id))
	assert_false(StaffStore.has_duty(q.staff.member(h.id), "empty_bins"))
	for i: int in 2 * SimClock.TICKS_PER_DAY:
		park.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park), "plays on the same")
	assert_eq(q.staff.member(t.id).level, 2)


func test_bad_saved_zones_and_duties_fall_back() -> void:
	var park: Park = Fixture.make_park()
	var h: StaffMember = _hire(park, "handyman")
	var data: Dictionary = park.staff.to_dict()
	data["members"][0]["zone"] = [5, 5, 2, -1]
	data["members"][0]["duties"] = 999
	var copy: StaffStore = StaffStore.new()
	assert_true(copy.from_dict(park, data))
	assert_true(copy.member(h.id).zone.is_empty(), "a bad zone is the whole park")
	assert_eq(copy.member(h.id).duties, StaffStore.ALL_DUTIES)
	data["members"][0]["zone"] = [9, 5, 5]
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.member(h.id).zone, PackedInt32Array([5, 9]), "sorted, no repeats")
