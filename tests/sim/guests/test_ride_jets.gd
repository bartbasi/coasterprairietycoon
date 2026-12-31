# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Water jets on a coaster's track (FEATURES F20): a rider gets 5 more
## happiness at the exit on a warm day, and nothing extra on a cool one.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## Happiness of one rider right after leaving a short coaster, with or
## without jets on its second piece, at this temperature.
func _happy_after(temperature: int, jets: bool) -> int:
	var p: Park = Fx.park(48, 0)
	var id: int = Fx.start(p, 20, 30, 0, 0, 4)
	assert_true(id != 0, "station")
	if id == 0:
		return -1
	for k: int in 2:
		assert_true(p.execute(TrackArea.track_build(id, true, "straight")).ok, "straight %d" % k)
	var ride: Ride = p.rides.ride(id)
	if jets:
		ride.track.segments[1].fx = TrackSegment.FX_JETS
	p.weather.temperature = temperature
	p.world.add_path(Vector2i(10, 10), 0, -1, PathNode.KIND_PATH, "paved")
	var g: Guest = Fixture.guest_on(p, Vector2i(10, 10))
	g.happiness = 100 * GuestStore.K
	g.state = Guest.State.RIDING
	p.guests.alight(p, g.id, ride)
	return g.happiness


func test_jets_give_5_at_26_degrees_and_nothing_at_20() -> void:
	var plain: int = _happy_after(26, false)
	assert_true(plain > 100 * GuestStore.K, "the ride itself pleased: %d" % plain)
	assert_eq(_happy_after(26, true) - plain, RideStore.JETS_JOY * GuestStore.K, "+5 on a warm day")
	assert_eq(RideStore.JETS_JOY, 5)
	assert_eq(_happy_after(20, true), _happy_after(20, false), "nothing on a cool day")
