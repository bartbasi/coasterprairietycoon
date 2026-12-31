# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The cure for a train too slow for an element (TrackArea.cure): after a
## test that failed because a train rolled back or stalled in a loop, roll,
## corkscrew or other element, how much higher the track before it should
## start. No one tap repair helps there, as a chain cannot go on a loop.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## A small hill, then a large loop it cannot carry the train over. The way
## home is the plain route, as Close finds that no train gets round.
func _too_low(p: Park, hill: int, gentle: bool) -> Ride:
	var ids: Array = Fx.hill(hill)
	ids.append("loop_large_r")
	ids.append("straight")
	return Fx.layout(p, 10, 30, 0, ids, true, gentle)


## By hand: Fx.hill(1) climbs 3 + 2 + 2 = 7 m on its chain and drops the
## same 7 m to the loop, which starts at the ground. With no losses the
## middle of the train could climb back to about 7 m in the loop, plus the
## lift's speed at the crest; friction and drag take a little, so it stops
## near 7 m, far below the top of the large loop, and rolls back. The cure
## is the height still missing, short = top - reach, plus the speed it
## should keep at the top, 3^2 / (2 x 9.81) = 0.46 m, and 15 % more for the
## longer way down: (short + 0.46) x 1.15, rounded up to half a meter.
func test_a_loop_too_big_for_its_hill_asks_for_more_height() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _too_low(p, 1, false)
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	assert_true(t.fail_hazard == TrackRide.Hazard.ROLLED_BACK or t.fail_hazard == TrackRide.Hazard.STALLED,
		"too slow for the loop: %d" % t.fail_hazard)
	assert_true(TrackArea.repair(p, r.id).is_empty(), "no chain helps on a loop")
	var c: Dictionary = TrackArea.cure(p, r.id)
	assert_false(c.is_empty(), "a cure")
	if c.is_empty():
		return
	var loop: int = -1
	for i: int in t.segments.size():
		if t.segments[i].piece == "loop_large_r":
			loop = i
	assert_eq(c["cure"], "element_slow")
	assert_eq(int(c["segment"]), loop, "the loop")
	assert_eq(c["label"], "Start higher before the loop")
	var reach: float = float(t.test_record()["reach"])
	var top: float = t.segments[loop].top
	assert_true(reach > 5.0 and reach < 8.0, "the middle got about 7 m up: %.2f" % reach)
	var short: float = top - reach
	var by_hand: float = ceilf((short + 9.0 / (2.0 * 9.81)) * 1.15 * 2.0 - 0.001) / 2.0
	assert_near(float(c["more_height"]), by_hand, 0.001, "top %.2f, reach %.2f" % [top, reach])
	print("    loop top %.2f m, reach %.2f m, more height %.1f m" % [top, reach, float(c["more_height"])])


## The cure works: the same ride with its hill that much higher gets the
## train round the loop. Each slope_1_1 of the hill climbs 2 m, so the hill
## gets ceil(more_height / 2) more of them; the drop gets as many.
func test_the_height_the_cure_asks_for_is_enough() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _too_low(p, 1, false)
	if r == null:
		fail("built")
		return
	Fx.run_test(p, r.id)
	var c: Dictionary = TrackArea.cure(p, r.id)
	assert_false(c.is_empty(), "a cure")
	if c.is_empty():
		return
	var more: int = ceili(float(c["more_height"]) / 2.0)
	var q: Park = Fx.park(64)
	var higher: Ride = _too_low(q, 1 + more, true)
	assert_not_null(higher, "built %d m higher" % (2 * more))
	if higher == null:
		return
	Fx.run_test(q, higher.id)
	assert_eq(higher.test_fail, "", "round the loop: %s" % higher.test_fail)
	assert_true(TrackArea.cure(q, higher.id).is_empty(), "nothing to cure")


## No cure for a rollback on a plain climb, where the repair puts a chain on
## it, nor for a ride that does not exist. (A test that passed has none: see
## the test above.)
func test_no_cure_outside_an_element() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(6, false)
	ids.append_array(["straight", "curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 6))
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	if r == null:
		fail("built")
		return
	Fx.run_test(p, r.id)
	assert_eq(r.track.fail_hazard, TrackRide.Hazard.ROLLED_BACK, "rolled back on the hill")
	assert_false(TrackArea.repair(p, r.id).is_empty(), "the chain is the repair")
	assert_true(TrackArea.cure(p, r.id).is_empty(), "not an element")
	assert_true(TrackArea.cure(p, 9999).is_empty(), "no such ride")
