# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Today's special (FEATURES F22), the guest side: guests score it × 1.3.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## Two burger stalls on the main path: one a tile from the guest, one five.
func _park(special_far: bool) -> Array:
	var park: Park = Fixture.make_park()
	var near: CommandResult = park.execute(RideArea.stall_place("burger_stall", 11, 13, 1))
	var far: CommandResult = park.execute(RideArea.stall_place("burger_stall", 11, 9, 1))
	assert_true(near.ok and far.ok, "stalls placed")
	var a: Stall = park.stalls.stall(int(near.data["id"]))
	var b: Stall = park.stalls.stall(int(far.data["id"]))
	park.stalls.tick(park)
	Fixture.build_fields(park, [a.node, b.node, park.world.gate_node])
	if special_far:
		assert_true(park.execute(ParkArea.stall_special(b.id)).ok)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.max_visit_s = 100000
	g.thirst = 0
	g.restroom = 0
	g.hunger = 750000
	park.guests._decide(park, g, park.clock.tick)
	return [g, a, b]


func test_without_a_special_the_nearer_stall_wins() -> void:
	var got: Array = _park(false)
	var g: Guest = got[0]
	assert_eq(g.goal, Guest.Goal.STALL)
	assert_eq(g.goal_id, (got[1] as Stall).id)


func test_guests_go_further_for_the_special() -> void:
	var got: Array = _park(true)
	var g: Guest = got[0]
	assert_eq(g.goal, Guest.Goal.STALL)
	assert_eq(g.goal_id, (got[2] as Stall).id)
