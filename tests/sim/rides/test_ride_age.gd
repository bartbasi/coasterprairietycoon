# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Age and repairs (DESIGN 9.9 and 9.11, changed 2026-12-24): age costs at most
## 8 points of reliability, and a repair counts as an inspection that leaves
## the condition at 85, 92 or 100 by the mechanic's level.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func test_young_rides_age_as_before() -> void:
	# Years 1 and 2 keep the old 0.3 points a month.
	for months: int in 27:
		assert_eq(RideMath.reliability(95, months), (950 - 3 * months) / 10, "month %d" % months)


func test_age_costs_at_most_eight_points() -> void:
	assert_eq(RideMath.reliability(95, 26), 87)
	assert_eq(RideMath.reliability(95, 27), 87)
	assert_eq(RideMath.reliability(95, 60), 87)
	assert_eq(RideMath.reliability(95, 120), 87)
	assert_eq(RideMath.reliability(98, 1200), 90)


func test_old_rides_still_break_more_than_new_ones() -> void:
	var fresh: int = RideMath.breakdown_chance(RideMath.reliability(95, 0), 100, 1)
	var old: int = RideMath.breakdown_chance(RideMath.reliability(95, 120), 100, 1)
	assert_eq(fresh, 15000)
	assert_eq(old, 39000)
	assert_true(old > 2 * fresh, "an old ride breaks well over twice as often")


func test_a_ride_ten_years_old_reads_eight_points_down() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	r.age_start = 120
	r.opened_tick = p.clock.tick
	assert_eq(r.age_months(p.clock.tick), 120)
	assert_eq(p.rides.reliability(p, r), r.def.reliability - 8)


func test_repair_condition_by_level() -> void:
	assert_eq(RideStore.REPAIR_CONDITION, PackedInt32Array([85, 92, 100]))
	for level: int in [1, 2, 3]:
		var p: Park = Fixture.make_park()
		var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 13, 10, 0))
		assert_true(placed.ok, placed.error)
		var r: Ride = p.rides.ride(int(placed.data["id"]))
		var hired: CommandResult = p.execute(StaffArea.staff_hire("mechanic"))
		assert_true(hired.ok, hired.error)
		if r == null or not hired.ok:
			return
		var m: StaffMember = p.staff.member(int(hired.data["id"]))
		m.level = level
		r.state = Ride.State.BROKEN
		r.breakdown = "B2"
		r.condition = 30
		r.mechanic = m.id
		p.clock.tick += 9 * SimClock.TICKS_PER_DAY
		p.rides.finish_repair(p, r)
		assert_eq(r.condition, [85, 92, 100][level - 1], "level %d" % level)
		# A repair counts as an inspection: not due for another interval.
		assert_eq(r.last_inspection_tick, p.clock.tick)
		assert_false(p.rides.is_inspection_due(p, r))
