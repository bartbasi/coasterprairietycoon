# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## RideStore.probe_ride, the timer hook for tools: it is called once before
## the ride loop and once after each ride's step, and changes nothing.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

## Calls seen by the probe. Members, because a lambda copies its locals.
var _before_loop: int = 0
var _per_ride: Dictionary = {}


func _seen(r: Ride) -> void:
	if r == null:
		_before_loop += 1
	else:
		_per_ride[r.id] = int(_per_ride.get(r.id, 0)) + 1


func _two_rides(probe: Callable) -> Park:
	var p: Park = Fakes.park(5)
	var first: Ride = Fakes.connected_carousel(p)
	var second: int = int(p.execute(RideArea.ride_place("carousel", 20, 20, 0)).data["id"])
	p.execute(RideArea.ride_open(first.id))
	p.execute(RideArea.ride_open(second))
	p.rides.probe_ride = probe
	for i: int in 200:
		p.tick()
	return p


func test_the_ride_probe_sees_every_ride_each_tick_and_changes_nothing() -> void:
	var plain: Park = _two_rides(Callable())
	var probed: Park = _two_rides(_seen)
	assert_eq(SaveStore.state_hash(probed), SaveStore.state_hash(plain))
	assert_eq(_before_loop, 200, "once before the loop each tick")
	assert_eq(probed.rides.ids.size(), 2)
	for id: int in probed.rides.ids:
		assert_eq(int(_per_ride.get(id, 0)), 200, "ride %d once a tick" % id)
