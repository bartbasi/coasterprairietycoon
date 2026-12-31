# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A small coaster built the way the window builds it, end to end.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func test_small_coaster_builds_closes_and_passes_its_test() -> void:
	var p: Park = Fx.park()
	var id: int = Fx.start(p, 10, 20, 0, 1)
	assert_true(id > 0, "station built")
	if id == 0:
		return
	var log: PackedStringArray = PackedStringArray()
	log.append(Fx.repeat(p, id, 4, 0, 1, 0, "medium", "lift"))
	log.append(Fx.until_level(p, id, 0, 0, 4, "lift"))
	log.append(Fx.repeat(p, id, 4, 0, -1, 0))
	log.append(Fx.until_level(p, id, 0, 0))
	log.append(Fx.repeat(p, id, 3, 1, 0, 1, "large"))
	log.append(Fx.repeat(p, id, 3, 1, 0, 1, "large"))
	log.append(Fx.until_level(p, id, 0, 0))
	var r: Ride = p.rides.ride(id)
	print("  built: ", " | ".join(log))
	var e: Dictionary = r.track.end_state(true)
	print("  end: ", e, " pieces ", r.track.segments.size())
	var close: Dictionary = TrackBuilder.close_circuit(p, id)
	print("  route: ", close.get("commands", []).size(), " pieces")
	assert_false(close.is_empty(), "a closing route exists")
	if close.is_empty():
		return
	var res: CommandResult = p.execute(close)
	assert_true(res.ok, "route builds: " + res.error)
	assert_true(r.track.is_circuit_complete(), "closed")
	# Brakes on the two straights before the station.
	var n: int = r.track.segments.size()
	for i: int in range(n - 1, 0, -1):
		if r.track.segments[i].piece == "straight":
			p.execute(TrackArea.track_modify(id, i, "brake", 40))
			break
	var ticks: int = Fx.run_test(p, id)
	print("  test: ", ticks, " ticks, state ", r.state, " fail '", r.test_fail, "' hazard ", r.track.hazard, " at ", r.track.hazard_segment)
	print("  ", Fx.describe(r.track.measurements))
	print("  ratings E %d I %d N %d why %s" % [r.excitement, r.intensity, r.nausea, r.why])
	assert_eq(r.test_fail, "", "test passes")
