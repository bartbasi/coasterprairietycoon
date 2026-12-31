# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The tick to the last bit (TrackRide.step). Ten rides, each of a kind the
## tick treats in its own way, run TICKS ticks each (the last 3000): their
## test, and from the end of it on, every train sent off again as soon as it
## may go. After each tick the front, speed and phase of every train go into
## one SHA-256 digest, and at the end what the test found: its state,
## ratings, fault and every measurement. PINS holds the digests the code of
## main 019ea2f gave (2026-12-29), before the tick worked out what its
## substeps ask once a tick and looked for each train first where it was a
## substep before, so the faster tick is proven to move every train the very
## same way; the last ride's is from main 011983b. The rides are built from
## lists of pieces, not by a search, so only the pieces, the types and the
## physics count. When one of those changes on purpose, put the new digest
## from the failure here.
##
## The rides: a super hybrid with two trains, block brakes, a trim brake, the
## chain and an overbanked turn; a launched coaster with a loop and banked
## turns; a shuttle with two spikes and brakes; the trapdoor, with the chain,
## a block brake and sixteen brakes; a water coaster through a splash pool
## (the water drags at the hulls); a log flume, two boats on the current,
## through its pool; a mini railway, two trains under power; a coaster whose
## seats spin; a suspended coaster whose cars swing out on the turns; and
## three trains that wait in turn at the top of the chain, at a block brake
## two straights before the station and at the run of two block brakes at
## it, and are let go again (the first train too, in its test), long enough
## for the test to end, so the measurements count.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TICKS: int = 2400

## Name, type, park size, the station (6 tiles) at x and y heading east on
## the ground, trains, launch speed in m/s, and the pieces in building
## order: + at the front, - at the back, then the piece, its modifier and
## its brake speed in tenths of m/s, and *n for n of them in a row. Then
## the ticks to run, when not TICKS.
const RIDES: Array = [
	["blocks", "super_hybrid", 96, 30, 40, 2, 0.0, [
		"-straight:block:0*2 -straight::0*6 +slope_0_1:lift:0 +slope_1_1:lift:0*12 +slope_1_0:lift:0",
		"+slope_0_m1::0 +slope_m1_m1::0*12 +slope_m1_0::0 +straight::0 +slope_0_1::0 +overbank_r::0",
		"+slope_m1_0::0 +straight:brake:80 +straight::0 +curve_large_r::0 +curve_large_l::0",
		"+curve_large_r::0 +curve_large_l::0*2 +curve_large_r::0 +curve_small_l::0 +curve_large_r::0",
		"+curve_large_l::0 +curve_large_r::0*2 +curve_large_l::0 +curve_small_r::0 +curve_large_r::0",
		"+straight::0"]],
	["launch", "launched_coaster", 96, 10, 30, 1, 24.0, [
		"+straight:launch:0*6 +slope_0_1::0 +slope_1_1::0*2 +slope_1_0::0 +slope_0_m1::0",
		"+slope_m1_m1::0*2 +slope_m1_0::0 +straight::0 +loop_medium_r::0 +straight::0*2",
		"+straight:brake:60 +bank_0_r1::0 +bank_r1_r2::0 +curve_large_r_b2::0*2 +bank_r2_r1::0",
		"+bank_r1_0::0 +straight:brake:60 +straight::0*2 +straight:brake:60 +curve_large_r::0",
		"+curve_large_l::0 +curve_large_r::0 +curve_large_l::0 +curve_small_l::0 +curve_medium_r::0",
		"+straight::0*3 +bank_0_l1::0 +bank_l1_0::0 +straight::0*3 +curve_medium_l::0",
		"+curve_small_l::0"]],
	["shuttle", "twin_spike", 64, 20, 30, 1, 12.0, [
		"-straight:brake:30*2 -slope_0_1::0 -slope_1_2::0 -slope_2_2::0*3 +straight:launch:0*4",
		"+slope_0_1::0 +slope_1_2::0 +slope_2_2::0*3"]],
	["trapdoor", "trapdoor_coaster", 96, 24, 40, 1, 0.0, [
		"+straight::0 +slope_0_1:lift:0 +slope_1_2:lift:0 +slope_2_2:lift:0*4 +slope_2_1:lift:0",
		"+slope_1_0:lift:0 +curve_large_r::0*2 +straight::0 +straight:block:20 +tilt_drop::0",
		"+slope_m3_m2::0 +slope_m2_m2::0 +slope_m2_m1::0 +slope_m1_m1::0*3 +slope_m1_0::0",
		"+straight:brake:120*16 +straight::0 +lean_curve_large_r_b2::0*2 +straight::0*5",
		"+straight:brake:30*4"]],
	["water", "water_coaster", 96, 4, 30, 1, 0.0, [
		"+slope_0_1:lift:0 +slope_1_1:lift:0*6 +slope_1_0:lift:0 +slope_0_m1::0 +slope_m1_m1::0*6",
		"+slope_m1_0::0 +straight::0*2 +splash_pool::0 +straight::0*2 +lean_curve_large_r_b1::0*2",
		"+lean_curve_large_l_b1::0 +lean_curve_large_r_b1::0*2 +lean_curve_large_l_b1::0",
		"+lean_curve_large_r_b1::0 +straight::0*2 +lean_curve_large_l_b1::0",
		"+lean_curve_medium_r_b1::0 +lean_curve_medium_l_b1::0 +curve_large_l::0",
		"+lean_curve_medium_l_b1::0"]],
	["flume", "log_flume", 96, 20, 40, 2, 0.0, [
		"+straight::0 +slope_0_1:lift:0 +slope_1_1:lift:0*5 +slope_1_0:lift:0 +straight::0",
		"+curve_medium_r::0 +slope_0_m2::0 +slope_m2_m1_short::0 +slope_m1_0::0 +splash_pool::0",
		"+straight::0 +curve_medium_r::0 +straight::0*2 +curve_medium_r::0 +curve_medium_l::0",
		"+curve_medium_r::0 +curve_medium_l::0 +curve_small_l::0 +curve_small_r::0 +curve_medium_r::0",
		"+curve_small_l::0 +curve_small_r::0 +curve_medium_r::0"]],
	["railway", "mini_railway", 96, 20, 40, 2, 0.0, [
		"+straight::0*2 +slope_0_1::0 +slope_1_0::0 +straight::0 +slope_0_m1::0 +slope_m1_0::0",
		"+straight::0 +curve_large_r::0*2 +straight::0*3 +curve_large_l::0 +curve_large_r::0*2",
		"+curve_large_l::0 +curve_large_r::0*2 +straight::0"]],
	["spin", "somersault_coaster", 96, 10, 30, 1, 0.0, [
		"+slope_0_1:lift:0 +slope_1_1:lift:0*6 +slope_1_0:lift:0 +slope_0_m1::0 +slope_m1_m1::0*6",
		"+slope_m1_0::0 +straight::0 +curve_medium_r::0 +straight::0 +curve_medium_l::0",
		"+straight::0*2 +lean_curve_large_r_b2::0*3 +lean_curve_large_l_b2::0",
		"+lean_curve_large_r_b2::0 +lean_curve_large_l_b2::0*2 +lean_curve_large_r_b2::0",
		"+lean_curve_large_l_b2::0 +lean_curve_large_r_b2::0 +lean_curve_medium_r_b2::0*2",
		"+lean_curve_medium_l_b2::0*2 +straight::0 +lean_curve_medium_r_b2::0*2 +straight:brake:30"]],
	["swing", "suspended_coaster", 96, 10, 30, 1, 0.0, [
		"+slope_0_1:lift:0 +slope_1_1:lift:0*5 +slope_1_0:lift:0 +slope_0_m1::0 +slope_m1_m1::0*5",
		"+slope_m1_0::0 +straight::0 +curve_medium_r::0 +curve_medium_l::0 +curve_medium_r::0",
		"+straight::0*2 +straight:brake:60 +curve_large_r::0*2 +curve_large_l::0*2",
		"+curve_large_r::0*2 +curve_large_l::0 +curve_large_r::0 +curve_small_r::0"]],
	["waits", "looping_coaster", 96, 30, 40, 3, 0.0, [
		"-straight:block:0*2 -straight::0*2 -straight:block:60 +slope_0_1:lift:0 +slope_1_1:lift:0*5",
		"+slope_1_0:lift:0 +slope_0_m1::0 +slope_m1_m1::0*5 +slope_m1_0::0 +curve_small_l::0*2",
		"+straight::0 +curve_medium_r::0 +curve_medium_l::0 +curve_large_l::0 +curve_large_r::0",
		"+curve_large_l::0 +curve_large_r::0*2 +curve_medium_l::0 +curve_small_r::0*2"], 3000],
]

## The digest of each ride, by its name, from the code of main 019ea2f, and
## the last from main 011983b.
const PINS: Dictionary = {
	"blocks": "d283329fc9260b18d4a7f942a235e41043f8b1bc52baf8e5bf66e84a4c5cdf3a",
	"launch": "18a9a6535a0225bec25bdd59fc300f4d366afcf193fec6b1f244baa79845efc5",
	"shuttle": "6d39bdb643565e9f83e7707e3686e78b30e734f3719b7c48ebaa36c1575a32f8",
	"trapdoor": "700547fb5adb78a5c92c83ef4c9ecbe5ff2e9151c5cd1335e3786a73a57ef509",
	"water": "63c7a26304ea9e60ddb1e85d69cf50cd6fc0e2b5975e806deb998a7cd26c5e42",
	"flume": "d3869ac109ef45dc3db13a4d45706f469014d80f59e9a60323d2138d921cbefd",
	"railway": "2bf42dca39283f3427a78dee9139bb7bb2be837b26ecd25314b6b94115c7f3c4",
	"spin": "b6c5ee7b08e19f22467e81894fdc9b785011decee93778dc3a63649de60ac7f8",
	"swing": "d9442cb279ad5dddf39340c37c2ab2b23268cfcced6b16bc794e5ac970ff4691",
	"waits": "d7c2ba9b3601a7d8ceaaf16e4b63a51e041f9bbb1c1c9659bd6a8f3c43952ba9",
}


func test_every_ride_moves_as_it_did_to_the_last_bit() -> void:
	for spec: Array in RIDES:
		var name: String = spec[0]
		var t0: int = Time.get_ticks_msec()
		var got: String = _digest(spec)
		print("    %s: %s, %d ms" % [name, got, Time.get_ticks_msec() - t0])
		assert_eq(got, str(PINS.get(name, "")), "%s: every front, speed, phase and measurement" % name)


## The ride of spec built, run and summed up as a SHA-256 digest in hex, or
## "" (and a failure) when it does not build.
func _digest(spec: Array) -> String:
	var name: String = spec[0]
	var p: Park = Fx.park(int(spec[2]))
	var id: int = Fx.start(p, int(spec[3]), int(spec[4]), 0, 1, 6, str(spec[1]))
	if id == 0:
		fail("%s: the station" % name)
		return ""
	for token: String in " ".join(PackedStringArray(spec[7])).split(" ", false):
		var count: int = 1
		var item: String = token
		var star: int = token.find("*")
		if star >= 0:
			count = int(token.substr(star + 1))
			item = token.substr(0, star)
		var parts: PackedStringArray = item.substr(1).split(":")
		for k: int in count:
			var res: CommandResult = p.execute(TrackArea.track_build(id, item.begins_with("+"), parts[0], parts[1], int(parts[2])))
			if not res.ok:
				fail("%s: %s refused: %s" % [name, item, res.error])
				return ""
	var t: TrackRide = p.rides.ride(id).track
	t.launch_speed = float(spec[6])
	if t.operation == "shuttle":
		assert_true(p.execute(TrackArea.track_finish(id)).ok, "%s: done" % name)
	else:
		assert_true(t.is_circuit_complete(), "%s: closed" % name)
	if int(spec[5]) > 1:
		assert_true(p.execute(TrackArea.track_trains(id, int(spec[5]), t.cars)).ok, "%s: %d trains" % [name, int(spec[5])])
	t.reset_trains()
	t.start_test()
	var values: PackedFloat64Array = PackedFloat64Array()
	# The ticks a train ends standing still on the track, each train counted.
	var still: int = 0
	for tick: int in (int(spec[8]) if spec.size() > 8 else TICKS):
		if t.test_state != TrackRide.TestState.RUNNING:
			for k: int in t.trains.size():
				if t.can_dispatch(k):
					t.dispatch(k)
		t.step()
		for tr: TrackTrain in t.trains:
			values.append(tr.front)
			values.append(tr.speed)
			values.append(float(tr.phase))
			if tr.phase == TrackTrain.Phase.RUN and tr.speed == 0.0:
				still += 1
	values.append_array(PackedFloat64Array([float(t.test_state), float(t.excitement), float(t.intensity), float(t.nausea), float(t.fail_hazard), float(t.hazard_segment), t.hard_stop_g]))
	var m: RideMeasurements = t.measurements
	if m != null:
		values.append_array(PackedFloat64Array([m.top_speed, m.average_speed, m.g_vertical_max, m.g_vertical_min, m.g_lateral, m.airtime, float(m.drops), m.biggest_drop,
			float(m.inversions), m.length, m.lap_time, m.max_height, m.splash_speed, float(m.flips)]))
	print("    %s: test %d, E %d I %d N %d, %d train ticks standing still, %s" % [name, t.test_state, t.excitement, t.intensity, t.nausea, still, Fx.describe(m)])
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(values.to_byte_array())
	return ctx.finish().hex_encode()
