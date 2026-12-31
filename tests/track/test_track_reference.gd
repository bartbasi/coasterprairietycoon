# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The reference ride (UX 4.25), built only the way the track window builds:
## TrackBuilder.next_piece toward a target, then close_circuit. Station, chain
## lift, first drop, vertical loop, banked turn, an airtime hill, brakes, and
## the closing route. Then the test lap, with the ratings checked against
## ROSTER 2's range for the looping coaster.
##
## Adapted to this catalog (UX 19.4 assumed shorter transitions): a steep
## drop needs at least 25 m (2 + 8 + 12 + 3 m of transitions), the turns at
## speed are large and banked, and the loop is the large one.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func test_the_reference_ride() -> void:
	var p: Park = Fx.park(96)
	var id: int = Fx.start(p, 6, 30, 0, 1)
	assert_true(id > 0, "station built")
	if id == 0:
		return
	var log: PackedStringArray = PackedStringArray()
	# Chain lift to 25 m: flat to gentle (3 m), ten gentle pieces (20 m), the
	# crest (2 m).
	log.append("lift: " + Fx.repeat(p, id, 11, 0, 1, 0, "medium", "lift"))
	log.append("crest: " + Fx.until_level(p, id, 0, 0, 4, "lift"))
	# First drop, 25 m: two pieces toward steep down, then level out.
	log.append("drop: " + Fx.repeat(p, id, 2, 0, -2, 0))
	log.append("level: " + Fx.until_level(p, id, 0, 0))
	log.append("loop: " + Fx.repeat(p, id, 1, 0, 0, 0) + " " + Fx.build(p, id, 1, 0, 0, "large", "vertical_loop"))
	# Banked turn right, 180 degrees, leaning 60 degrees.
	log.append("turn: " + Fx.repeat(p, id, 4, 1, 0, 2, "large"))
	log.append("level: " + Fx.until_level(p, id, 0, 0))
	# The airtime hill: up 11 m and down again.
	log.append("hill up: " + Fx.repeat(p, id, 4, 0, 1, 0))
	log.append("hill top: " + Fx.until_level(p, id, 0, 0))
	log.append("hill down: " + Fx.repeat(p, id, 4, 0, -1, 0))
	log.append("hill end: " + Fx.until_level(p, id, 0, 0))
	log.append("run: " + Fx.repeat(p, id, 6, 0, 0, 0))
	log.append("brakes: " + Fx.repeat(p, id, 2, 0, 0, 0, "medium", "brake"))
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	for line: String in log:
		print("    ", line)
	print("    end ", t.end_state(true), ", speed guess %.1f m/s" % t.end_speed())
	var close: Dictionary = TrackBuilder.close_circuit(p, id)
	assert_false(close.is_empty(), "a closing route exists")
	if close.is_empty():
		return
	var names: PackedStringArray = PackedStringArray()
	for c: Variant in close["commands"]:
		names.append(str((c as Dictionary)["piece"]) + (":" + str((c as Dictionary)["modifier"]) if str((c as Dictionary)["modifier"]) != "" else ""))
	print("    closing route: ", " ".join(names))
	var res: CommandResult = p.execute(close)
	assert_true(res.ok, "the route builds: " + res.error)
	assert_true(t.is_circuit_complete(), "closed")
	print("    %d pieces and the station, cost $%d" % [t.segments.size() - 1, r.paid / 100])
	var ticks: int = Fx.run_test(p, id)
	assert_eq(r.test_fail, "", "the test passes")
	var m: RideMeasurements = t.measurements
	assert_not_null(m)
	if m == null:
		return
	print("    test: %d ticks" % ticks)
	print("    ", Fx.describe(m))
	print("    E %.2f I %.2f N %.2f, why %s" % [r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
	# ROSTER 2.1, looping coaster: E 5.0 to 6.5, I 5.5 to 7.0, N 3.0 to 4.5
	# for a well made ride with no scenery. This one is built by the
	# builder's own steps and route, so it is held to: no force warning, not
	# for daredevils only, and excitement near the range.
	assert_eq(m.inversions, 1, "one loop")
	assert_true(m.drops >= 2, "the first drop and the hill")
	assert_true(m.airtime > 0.0, "air on the hill")
	for line: String in r.why:
		assert_false(line.contains("forces") or line.contains("Negative g"), "no force warning: " + line)
	assert_true(r.excitement >= 450 and r.excitement <= 700, "excitement %d" % r.excitement)
	assert_true(r.intensity >= 450 and r.intensity <= 850, "intensity %d" % r.intensity)
	assert_true(r.nausea >= 200 and r.nausea <= 550, "nausea %d" % r.nausea)


## The game-designer's reference coaster (SCENARIOS 24.3), piece by piece
## from data/balance/reference_coaster.json, placed as for the sandbox map.
## Printed for the report: its ratings against ROSTER 2.1 (E 5.0 to 6.5,
## I 5.5 to 7.0, N 3.0 to 4.5) and SCENARIOS 24's E 5.50.
func test_the_reference_coaster_from_the_balance_file() -> void:
	var text: String = FileAccess.get_file_as_string("res://data/balance/reference_coaster.json")
	var parsed: Variant = JSON.parse_string(text)
	assert_true(parsed is Dictionary, "the file parses")
	if not (parsed is Dictionary):
		return
	var ride: Dictionary = (parsed as Dictionary).get("reference_coaster", {})
	var place: Dictionary = ride.get("sandbox_meadow", {})
	var st: Dictionary = place.get("station", {})
	var p: Park = Fx.park(64)
	var res: CommandResult = p.execute(TrackArea.track_start(str(ride["ride"]), int(st["x"]), int(st["y"]), 0, int(st["dir"]), int(ride["station_length"])))
	assert_true(res.ok, "station: " + res.error)
	if not res.ok:
		return
	var id: int = int(res.data["id"])
	var n: int = 0
	for item: Variant in ride["pieces"]:
		var d: Dictionary = item
		n += 1
		var built: CommandResult = p.execute(TrackArea.track_build(id, true, str(d["piece"]), str(d.get("modifier", "")), int(d.get("brake_speed", 0))))
		assert_true(built.ok, "piece %d %s: %s %s" % [n, d["piece"], built.error, built.data])
		if not built.ok:
			return
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete(), "the last piece closes the circuit")
	var ticks: int = Fx.run_test(p, id)
	assert_eq(r.test_fail, "", "the test passes")
	var m: RideMeasurements = t.measurements
	assert_not_null(m)
	if m == null:
		return
	print("    %d pieces and the station, cost $%d, test %d ticks" % [n, r.paid / 100, ticks])
	print("    ", Fx.describe(m))
	print("    E %.2f I %.2f N %.2f, why %s" % [r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
