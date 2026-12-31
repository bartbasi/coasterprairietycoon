# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A tap on a guest aboard a ride, or inside a walk-through, opens the ride's
## page: the guest is part of the ride then (QA tenth round, a tap on a full
## hedge maze opened a guest). A guest on a path or in a queue is picked.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

var rig: Variant


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _guest(p: Park, id: int, state: Guest.State, ride_id: int) -> void:
	var g: Guest = Guest.new()
	g.id = id
	g.state = state
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride_id
	p.guests.by_id[id] = g
	p.guests.ids.append(id)


func test_a_guest_on_a_ride_opens_the_ride() -> void:
	var p: Park = Fx.park(64, 0)
	var res: CommandResult = p.execute(RideArea.ride_place("hedge_maze", 20, 20, 0))
	if not res.ok:
		fail("placed: %s" % res.error)
		return
	var ride_id: int = int(res.data["id"])
	_guest(p, 501, Guest.State.RIDING, ride_id)
	_guest(p, 502, Guest.State.QUEUING, ride_id)
	_guest(p, 503, Guest.State.WALKING, ride_id)
	rig = Rig.new(p)
	rig.view.things[Vector2i(22, 22)] = {"kind": "guest", "id": 501}
	rig.view.things[Vector2i(22, 26)] = {"kind": "guest", "id": 502}
	rig.view.things[Vector2i(30, 30)] = {"kind": "guest", "id": 503}
	rig.tap(Vector2i(22, 22))
	rig.tap(Vector2i(22, 26))
	rig.tap(Vector2i(30, 30))
	assert_eq(rig.picks, [["ride", ride_id], ["guest", 502], ["guest", 503]], "aboard: the ride; in line or walking: the guest")
