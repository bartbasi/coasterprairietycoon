# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Whose needs a group member counts when it decides (DESIGN 7.7, 7.18): the
## leader of a group walking together counts every member's needs; a member
## off on its own counts only its own, so it never walks off to fix the
## leader's thirst and then buys only for itself.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const K: int = GuestStore.K


func _park() -> Park:
	var park: Park = Fixture.make_park(7)
	var def: ScenarioDef = ScenarioDef.new()
	def.groups = true
	park.scenario.def = def
	var placed: CommandResult = park.execute(RideArea.stall_place("soft_drink_stall", 11, 13, 1))
	assert_true(placed.ok, "stall: %s" % placed.error)
	if placed.ok:
		var stall: Stall = park.stalls.stall(int(placed.data["id"]))
		Fixture.build_fields(park, [stall.node, park.world.gate_node])
	return park


## Two adults, leader first, nobody in need, walking together.
func _pair(park: Park) -> Array[Guest]:
	var out: Array[Guest] = []
	var list: PackedInt32Array = PackedInt32Array()
	for i: int in 2:
		var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
		g.max_visit_s = 100000
		g.hunger = 0
		g.thirst = 0
		g.restroom = 0
		out.append(g)
		list.append(g.id)
	for g: Guest in out:
		g.group_id = list[0]
	out[1].follow = list[0]
	out[1].wake_tick = -1
	park.guests.groups.members[list[0]] = list
	park.guests.groups.sync(park.guests, park, out[0], park.clock.tick)
	return out


func test_a_leader_walking_with_its_group_goes_for_a_member_s_thirst() -> void:
	var park: Park = _park()
	var pair: Array[Guest] = _pair(park)
	pair[1].thirst = 800 * K
	park.guests._decide(park, pair[0], park.clock.tick)
	assert_eq(pair[0].goal, Guest.Goal.STALL, "the leader heads for the drinks for the other member")


## A member off on its own, still on its way to where the group meets, makes
## for the meeting point and not for the leader's thirst. (At the meeting
## point it rejoins, and then the leader decides for the group.)
func test_a_member_on_its_own_does_not_go_for_the_leader_s_thirst() -> void:
	var park: Park = _park()
	var pair: Array[Guest] = _pair(park)
	pair[1].follow = 0
	pair[1].group_wait = GuestGroups.APART
	pair[1].state = Guest.State.WANDERING
	park.guests.groups.meet[pair[0].group_id] = park.world.gate_node
	pair[0].thirst = 800 * K
	park.guests._decide(park, pair[1], park.clock.tick)
	assert_ne(pair[1].goal, Guest.Goal.STALL, "the member does not walk off for the leader's thirst")
	assert_eq(pair[1].goal_node, park.world.gate_node, "it makes for the meeting point")
