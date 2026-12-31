# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The staff panel tip "Give your mechanics an area near the rides"
## (StaffStore.mechanic_zone_tip).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _hire(park: Park, kind: String) -> StaffMember:
	var result: CommandResult = park.execute(StaffArea.staff_hire(kind))
	assert_true(result.ok, "hired: %s" % result.error)
	return park.staff.member(int(result.data.get("id", 0))) if result.ok else null


## A park with two rides whose exits are span tiles apart.
func _park(span: int) -> Park:
	var park: Park = Fixture.make_park()
	for x: int in [2, 16]:
		var placed: CommandResult = park.execute(RideArea.ride_place("carousel", x, 2, 0))
		assert_true(placed.ok, placed.error)
	park.rides.ride(park.rides.ids[0]).exit = Vector2i(1, 1)
	park.rides.ride(park.rides.ids[1]).exit = Vector2i(1 + span, 3)
	return park


func test_two_mechanics_without_zones_in_a_spread_park() -> void:
	var park: Park = _park(StaffStore.ZONE_TIP_SPAN)
	_hire(park, "mechanic")
	assert_false(StaffStore.mechanic_zone_tip(park), "one mechanic covers it all anyway")
	_hire(park, "mechanic")
	_hire(park, "handyman")
	assert_true(StaffStore.mechanic_zone_tip(park))


func test_a_zone_ends_the_tip() -> void:
	var park: Park = _park(StaffStore.ZONE_TIP_SPAN)
	var m: StaffMember = _hire(park, "mechanic")
	_hire(park, "mechanic")
	if m == null:
		return
	m.zone = PackedInt32Array([0])
	assert_false(StaffStore.mechanic_zone_tip(park))


func test_rides_close_together_need_no_zones() -> void:
	var park: Park = _park(StaffStore.ZONE_TIP_SPAN - 1)
	_hire(park, "mechanic")
	_hire(park, "mechanic")
	assert_false(StaffStore.mechanic_zone_tip(park))
