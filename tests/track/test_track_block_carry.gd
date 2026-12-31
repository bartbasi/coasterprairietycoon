# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A block brake on level track near the ground (QA third round, finding 1).
## A junior coaster as a player builds it: a station, a chain lift up 9 m, a
## medium right turn, a drop to the ground, level track with more turns,
## closed. With one level straight swapped for a block brake it failed its
## test: "A train stalled", with advice about the lift.
##
## Why it stalled, by hand. Friction F = 0.12 m/s^2, drag D = 0.0002 per
## (m/s)^2. Off the lift at 3 m/s and down the 9 m drop,
## v^2 = 3^2 + 2 x 9.81 x 9 = 186, less what friction and drag take on the
## way: about 175 at the block (13.2 m/s). A block brake trims at 5 m/s^2
## while any car is on it: over a 1 tile block that is 4 m plus the 10 m
## train, so with friction v^2 falls by 2 x 5.12 x 14 = 143 and the train
## leaves at about sqrt(32) = 5.6 m/s. On the level friction and drag stop
## it within ln((F + D v^2) / F) / (2 D) = ln(1.053) / 0.0004 = 129 m. The
## level after the block is 147.8 m long, and the front has to cover
## 137.8 m of it to come into the station, so the train stopped some 10 m
## short. Nothing in the advice about the lift could help. From the
## block's release speed, 2 m/s, a train coasts only
## 4 / (2 x (0.12 + 0.0008)) = 16.6 m on the level.
##
## The rule now (TrackRide._carry_at): a block brake has drive tyres along
## the level track after it, as the station has after its platform. They
## push a train that moves on up to the release speed, so the train above
## rolls the last part at 2 m/s and comes in. A climb after the brake can
## still stop a train, and then the test card says the block brake is why.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## Ticks for one test run: every lap here is well under two minutes.
const TEST_TICKS: int = 2400
## Ticks for a test run with two trains. Each train rolls the 147.8 m home
## from the block brake at 2 m/s, 74 s, and each waits at the block brake
## for the other to leave the station, so the test takes about 4 minutes.
const TWO_TRAIN_TICKS: int = 7200
## The pieces up to the bottom of the first drop, after the station.
const LIFT_AND_DROP: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift",
	"curve_medium_r", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"]
## Level track after the drop and back into the station: the second
## straight is piece 11. The way home, from the second medium right turn on,
## is the one the plain closing search found for the QA layout before the
## change, built here piece by piece so the layout stays put.
const LEVEL: Array = ["straight", "straight", "straight", "straight", "straight", "curve_medium_r",
	"straight", "straight", "straight", "curve_medium_r", "curve_medium_l", "curve_medium_r", "curve_medium_l",
	"curve_medium_r", "straight", "straight", "curve_medium_r"]
## LEVEL up to the end of its last straight before the way home.
const OPEN: int = 9


## The junior coaster: the station at (30, 40) heading east, LIFT_AND_DROP,
## then the pieces after, then, when it is still open and close is true,
## the plain closing route. null with a failure when it does not build.
func _junior(p: Park, after: Array, close: bool = true) -> Ride:
	var id: int = Fx.start(p, 30, 40, 0, 1, 6, "junior_coaster")
	if id == 0:
		fail("the station")
		return null
	var pieces: Array = LIFT_AND_DROP.duplicate()
	pieces.append_array(after)
	var r: Ride = Fx.layout_more(p, p.rides.ride(id), pieces)
	if r == null:
		fail("the layout does not build")
		return null
	if not close or r.track.is_circuit_complete():
		return r
	var route: Array = []
	for piece: String in TrackBuilder.find_route(p, r, id, false):
		route.append(piece)
	r = Fx.layout_more(p, r, route)
	if r == null or not r.track.is_circuit_complete():
		fail("the layout does not close")
		return null
	return r


## The first count pieces of LEVEL, with piece 11 and the n - 1 after it
## made block brakes.
func _with_block(n: int, count: int = LEVEL.size()) -> Array:
	var out: Array = LEVEL.slice(0, count)
	for i: int in n:
		out[1 + i] = "straight:block"
	return out


## The first and last piece of the last run of block brakes, or (-1, -1).
func _block_run(t: TrackRide) -> Vector2i:
	var run: Vector2i = Vector2i(-1, -1)
	for i: int in range(1, t.segments.size()):
		if t.segments[i].flags & TrackSegment.FLAG_BLOCK != 0:
			if run.y != i - 1:
				run.x = i
			run.y = i
	return run


## Runs the track's own test to its end, train watch watched. Returns
## [the test state, the lowest speed that train had while running with its
## rear between from and to, in meters along the track].
func _test(t: TrackRide, from: float, to: float, watch: int = 0, ticks: int = TEST_TICKS) -> Array:
	t.reset_trains()
	t.start_test()
	var n: int = 0
	var least: float = 1.0e9
	var span: float = t.train_length()
	while n < ticks and t.test_state == TrackRide.TestState.RUNNING:
		t.step()
		n += 1
		var tr: TrackTrain = t.trains[watch]
		var rear: float = tr.front - span
		if tr.phase == TrackTrain.Phase.RUN and rear >= from and rear < to:
			least = minf(least, tr.speed)
	return [t.test_state, least]


func test_the_junior_coaster_passes_with_and_without_its_block_brake() -> void:
	var p: Park = Fx.park(96)
	var plain: Ride = _junior(p, LEVEL)
	if plain == null:
		return
	var free: Array = _test(plain.track, 0.0, 0.0)
	assert_eq(free[0], TrackRide.TestState.PASSED, "without the block brake it passes")
	var q: Park = Fx.park(96)
	var braked: Ride = _junior(q, _with_block(1))
	if braked == null:
		return
	var t: TrackRide = braked.track
	var run: Vector2i = _block_run(t)
	assert_eq(run, Vector2i(11, 11), "one block brake piece, the 12th")
	var from: float = t.segment_start(run.y + 1)
	assert_near(t.length() - from, 147.8, 0.1, "the level from the block brake to the station")
	var got: Array = _test(t, from, t.length())
	print("    with the block brake: state %d, hazard %d at piece %d, lowest speed after it %.3f m/s" % [got[0], t.fail_hazard, t.hazard_segment, got[1]])
	assert_eq(got[0], TrackRide.TestState.PASSED, "with the block brake it passes too")
	# From 5.6 m/s down to the release speed within
	# ln((F + D x 32) / (F + D x 4)) / (2 D) = 113 m, then held there.
	assert_near(float(got[1]), 2.0, 0.001, "the tyres hold the release speed")


## The same ride before it is closed, with a 3 tile block brake: 12 m of
## block plus the 10 m train take 2 x 5 x 22 = 220 off v^2, more than the
## 175 - 2^2 = 171 it has above the release speed's, so the train leaves at
## 2 m/s exactly. After it the open track has a straight, a medium turn and 3
## more straights on the level, 32.6 m. The middle of the train reaches the
## open end when the rear is 27.6 m past the block, and from 2 m/s it would
## have stopped after 16.6 m. The builder's guess, the walk the closing
## search judges a way with, and the closing search itself all count the
## tyres now: none of them says it stalls, and the closed ride passes with
## the release speed held. A climb after the stretch still stops it: from
## 2 m/s a train rises 2^2 / (2 x 9.81) = 0.2 m, and the first slope piece
## climbs 3 m.
func test_the_builder_and_the_closer_count_the_tyres() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _junior(p, _with_block(3, OPEN), false)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_false(t.is_circuit_complete(), "still open")
	assert_near(t.end_carry(), 2.0, 0.0001, "the front end is on the tyres' stretch")
	var g: Dictionary = t.guess()
	assert_false(bool(g["stalls"]), "the guess does not stall on the level")
	assert_near(float(g["speed"]), 2.0, 0.001, "and keeps the release speed to the end")
	var one_more: Dictionary = t.guess(TrackCatalog.piece("straight"))
	assert_false(bool(one_more["stalls"]), "nor with one more straight")
	assert_near(float(one_more["speed"]), 2.0, 0.001, "the tyres reach over it")
	var climb: Dictionary = t.guess(TrackCatalog.piece("slope_0_1"))
	assert_true(bool(climb["stalls"]), "a climb after them still stops it")
	assert_eq(int(climb["stall_at"]), t.front_count + 1, "on the climb")
	var walk: Dictionary = t.walk_from(0)
	assert_false(bool(walk["stalls"]), "the walk does not stall")
	assert_near(float(walk["speed"]), 2.0, 0.001, "the walk keeps the release speed")
	var cmd: Dictionary = TrackBuilder.close_circuit(p, r.id)
	assert_false(cmd.is_empty(), "the gentle closing search finds a way home")
	if cmd.is_empty():
		return
	var closed: CommandResult = p.execute(cmd)
	assert_true(closed.ok, "the way home builds: " + closed.error)
	assert_true(t.is_circuit_complete(), "closed")
	var run: Vector2i = _block_run(t)
	assert_eq(run, Vector2i(11, 13), "the block run")
	var got: Array = _test(t, t.segment_start(run.y + 1), t.length())
	assert_eq(got[0], TrackRide.TestState.PASSED, "the closed ride passes")
	assert_near(float(got[1]), 2.0, 0.001, "at the release speed on the level after the block")


## The open end's speeds (end_carry, end_tyres, end_lift_carry) wait for a
## refresh: after a piece goes on with none (add_segment(..., false), as a
## finish's lead lays its pieces) the track's lengths are a piece short,
## and on a track with no back pieces reading them at the open end would
## go past their end. They say 0 then, as walk_begin does (review R12-L3).
## After the refresh they say the tyres' speed again: the straight is level
## and on their stretch.
func test_the_end_speeds_wait_for_a_refresh() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _junior(p, _with_block(3, OPEN), false)
	if r == null:
		return
	var t: TrackRide = r.track.plan_copy()
	assert_eq(t.back_count, 0, "no back pieces")
	assert_near(t.end_carry(), 2.0, 0.0001, "on the tyres' stretch")
	t.add_segment(t.make_segment(TrackCatalog.piece("straight"), true), true, false)
	assert_eq(t.end_carry(), 0.0, "end_carry waits")
	assert_eq(t.end_tyres(), 0.0, "end_tyres waits")
	assert_eq(t.end_lift_carry(), 0.0, "end_lift_carry waits")
	t.refresh()
	assert_near(t.end_carry(), 2.0, 0.0001, "after the refresh, on the stretch still")


## Two trains on LEVEL with the 3 tile block brake: the block brake is the
## third block (station, lift top, block brake), room for two. Each train
## waits DWELL_S in the station, then goes when the block ahead is free.
## The lap is slow, the last 140 m of it at 2 m/s after the block brake, so
## RUN_MINUTES gives each train time for 3 departures and more.
const DWELL_S: float = 10.0
const RUN_MINUTES: int = 12


func test_two_trains_share_the_junior_coaster() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _junior(p, _with_block(3))
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.max_trains(), 2, "room for two trains")
	assert_true(p.execute(TrackArea.track_trains(r.id, 2, t.cars)).ok, "two trains")
	t.reset_trains()
	assert_eq(t.trains.size(), 2, "two trains on the track")
	var stood: PackedInt32Array = PackedInt32Array([0, 0])
	var went: PackedInt32Array = PackedInt32Array([0, 0])
	var wait: int = ceili(DWELL_S / TrackRide.TICK)
	for tick: int in ceili(RUN_MINUTES * 60.0 / TrackRide.TICK):
		for k: int in 2:
			if t.trains[k].phase != TrackTrain.Phase.STATION:
				stood[k] = 0
				continue
			stood[k] += 1
			if stood[k] >= wait and t.can_dispatch(k):
				t.dispatch(k)
				went[k] += 1
		t.step()
		if t.hazard != TrackRide.Hazard.NONE:
			break
	print("    two trains: %d and %d departures, hazard %d, hardest block stop %.2f g" % [went[0], went[1], t.hazard, t.hard_stop_g])
	assert_eq(t.hazard, TrackRide.Hazard.NONE, "no stall, rollback or crash")
	assert_true(went[0] >= 3 and went[1] >= 3, "both trains go round again and again")


## A ride with a hill after the level, built with the chain on the hill and
## closed, then changed as a player would: the chain taken off the hill and
## piece 11, the second straight after the first drop, made a block brake or
## trims. The hill climbs 11 m, more than the 9 m lift, so even the full
## speed off the drop does not carry a train over it without the chain:
## 175 / (2 x 9.81) = 8.9 m at most, less after friction.
const HILL: Array = ["straight", "straight", "straight", "straight",
	"slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight"]
## The straight that becomes brakes.
const BRAKE_AT: int = 11


## The hill ride with the chain off its hill and piece BRAKE_AT changed to
## modifier at brake_speed, then tested as the player tests it. null when it
## does not build.
func _hill_ride(p: Park, modifier: String, brake_speed: int) -> Ride:
	var r: Ride = _junior(p, HILL)
	if r == null:
		return null
	var t: TrackRide = r.track
	for i: int in range(BRAKE_AT + 1, t.segments.size()):
		if t.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
			var off: CommandResult = p.execute(TrackArea.track_modify(r.id, i, "", 0))
			assert_true(off.ok, "chain off piece %d: %s" % [i, off.error])
	if modifier != "":
		var on: CommandResult = p.execute(TrackArea.track_modify(r.id, BRAKE_AT, modifier, brake_speed))
		assert_true(on.ok, "%s on piece %d: %s" % [modifier, BRAKE_AT, on.error])
	Fx.run_test(p, r.id, TEST_TICKS)
	return r


func test_a_hill_after_a_block_brake_still_stops_the_train_and_the_card_says_why() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _hill_ride(p, "block", 0)
	if r == null:
		return
	assert_false(r.test_fail.is_empty(), "the test fails")
	print("    block brake, then the hill: " + r.test_fail)
	var cure: Dictionary = TrackArea.cure(p, r.id)
	assert_eq(str(cure.get("cure", "")), "brake_slow", "the block brake is why")
	assert_eq(str(cure.get("brakes", "")), "block", "a block brake")
	assert_eq(int(cure.get("segment", -1)), BRAKE_AT, "named by its piece")
	assert_eq(ToolText.cure_words(p, r.id),
		"The train leaves the block brake on piece 12 too slowly. Put the brake higher up, or lower the hills after it.", "the card's words")


func test_trims_that_slowed_the_train_are_named_and_others_are_not() -> void:
	var p: Park = Fx.park(96)
	# Trims at 6 m/s take the train off the drop down to 6 m/s: it climbs
	# 6^2 / (2 x 9.81) = 1.8 m of the 11.
	var slowed: Ride = _hill_ride(p, "brake", 60)
	if slowed == null:
		return
	assert_false(slowed.test_fail.is_empty(), "the test fails after the trims")
	print("    trims, then the hill: " + slowed.test_fail)
	var cure: Dictionary = TrackArea.cure(p, slowed.id)
	assert_eq(str(cure.get("cure", "")), "brake_slow", "the trims are why")
	assert_eq(str(cure.get("brakes", "")), "trim", "trim brakes")
	assert_eq(int(cure.get("segment", -1)), BRAKE_AT, "named by their piece")
	assert_eq(ToolText.cure_words(p, slowed.id),
		"The brakes on piece 12 slow the train too much. Set them faster, or lower the hills after them.", "the card's words")
	# Trims at 25 m/s never touch a train that comes at 13.2 m/s. It still
	# rolls back from the 11 m hill, and the cure does not blame them: the
	# lift comes before them, so the card keeps its usual advice.
	var q: Park = Fx.park(96)
	var idle: Ride = _hill_ride(q, "brake", 250)
	if idle == null:
		return
	assert_false(idle.test_fail.is_empty(), "the test fails at the hill")
	print("    idle trims, then the hill: " + idle.test_fail)
	assert_eq(str(TrackArea.cure(q, idle.id).get("cure", "")), "", "no cure blames the idle trims")
	assert_eq(ToolText.cure_words(q, idle.id), "", "no cure words")


## Too many trains for the blocks: a reason of its own, with the number the
## track takes now, and its words. The junior coaster's type allows 3.
func test_more_trains_than_the_blocks_allow_say_so() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _junior(p, LEVEL)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.type_trains_max(), 3, "the type's most")
	assert_eq(t.max_trains(), 1, "the station and the lift top: room for one")
	var two: CommandResult = p.check(TrackArea.track_trains(r.id, 2, t.cars))
	assert_eq(two.error, "trains_need_block", "a second train needs a block brake")
	assert_eq(int(two.data.get("max", 0)), 1, "one train for now")
	assert_eq(ToolText.reason(p, two), "More trains need a block brake. The most it can run now is 1.", "in words")
	assert_eq(p.check(TrackArea.track_trains(r.id, 4, t.cars)).error, "bad_value", "more than the type allows")
	assert_eq(p.check(TrackArea.track_trains(r.id, 0, t.cars)).error, "bad_value", "no trains at all")
	var on: CommandResult = p.execute(TrackArea.track_modify(r.id, 11, "block", 0))
	assert_true(on.ok, "a block brake: " + on.error)
	assert_eq(t.max_trains(), 2, "room for two now")
	assert_true(p.check(TrackArea.track_trains(r.id, 2, t.cars)).ok, "two trains")
	var three: CommandResult = p.check(TrackArea.track_trains(r.id, 3, t.cars))
	assert_eq(three.error, "trains_need_block", "a third needs another")
	assert_eq(int(three.data.get("max", 0)), 2, "two for now")
	assert_eq(ToolText.reason(p, three), "More trains need a block brake. The most it can run now is 2.", "in words")


## A closing route often ends in trims (TrackBuilder.CLOSE_BRAKE_SPEED), and
## a player may swap a straight before them for a block brake. One train
## runs through the block brake and keeps enough speed. A second train
## waits at it, leaves at 2 m/s, and the tyres used to stop at the trim:
## past it the train coasted 2^2 / (2 x 0.1208) = 16.6 m and stood still,
## a breakdown on every lap. Here the trim (8 m/s) is piece 16, 28.6 m past
## the block brake, and 115.2 m of level track follow it to the station.
## The tyres reach past trims now, no faster than their set speed, so the
## train held at the block brake rolls home at 2 m/s.
func test_a_trim_after_the_block_brake_does_not_strand_the_train_it_held() -> void:
	var p: Park = Fx.park(96)
	var pieces: Array = _with_block(1)
	pieces[6] = "straight:brake"
	var r: Ride = _junior(p, pieces)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.segments[16].flags & TrackSegment.FLAG_BRAKE != 0, "piece 16 is a trim")
	assert_near(t.length() - t.segment_start(17), 115.2, 0.1, "the level from the trim to the station")
	assert_true(p.execute(TrackArea.track_trains(r.id, 2, t.cars)).ok, "two trains")
	# Train 1 starts at the block brake's mark and waits there for train 0
	# to leave the station.
	var got: Array = _test(t, t.segment_start(12), t.length(), 1, TWO_TRAIN_TICKS)
	print("    two trains, a trim after the block brake: state %d, hazard %d at piece %d, lowest speed of the held train after it %.3f m/s" % [got[0], t.fail_hazard, t.hazard_segment, got[1]])
	assert_eq(got[0], TrackRide.TestState.PASSED, "both trains come round")
	assert_near(float(got[1]), 2.0, 0.001, "the held train rolls home at the release speed, past the trim too")
	# A trim set slower than the release speed, 1 m/s: the train crosses it
	# at 1 m/s, as the tyres push no faster there, and after it they bring it
	# back up to 2 m/s.
	var slow: CommandResult = p.execute(TrackArea.track_modify(r.id, 16, "brake", 10))
	assert_true(slow.ok, "the trim at 1 m/s: " + slow.error)
	var again: Array = _test(t, t.segment_start(12), t.length(), 1, TWO_TRAIN_TICKS)
	print("    the trim at 1 m/s: state %d, lowest speed of the held train %.3f m/s" % [again[0], again[1]])
	assert_eq(again[0], TrackRide.TestState.PASSED, "both trains still come round")
	assert_near(float(again[1]), 1.0, 0.001, "no faster than the trim over it")


## The release speed at its highest, 30 m/s (TrackArea.MAX_BRAKE). The block
## brake's own tyres push a train it lets go while any car is still on it,
## up to the release speed. The tyres after it push no faster than CARRY_MAX,
## 4 m/s, so the brake is no booster. From its mark, 0.5 m before the end of
## the 4 m piece, the 10 m train goes 10.5 m before its rear is off the
## block brake: pushed at 2 m/s^2 less friction, v^2 = 2 x 1.88 x 10.5 = 39.5,
## about 6.3 m/s. Friction and drag take that down to 4 m/s within
## ln((F + 39.5 D) / (F + 16 D)) / (2 D) = ln(1.038) / 0.0004 = 94 m of the
## 147.8 m level, and from there the tyres keep it at 4 m/s.
## A block brake that releases at 30 m/s never trims a train that comes at
## 13.2 m/s, so it stops a train it holds against its tyres' push, with
## 15 - 2 = 13 m/s^2: normally from up to sqrt(2 x 13 x 3.5) = 9.54 m/s on
## its 3.5 m to the mark. The first train comes onto it at 13.2 m/s while
## the second still rolls home, and is stopped evenly at the mark at
## 175 / 7 = 25.0 m/s^2, 2.55 g, which the warning counts.
func test_the_tyres_push_no_faster_than_4_m_s_whatever_the_release_speed() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _junior(p, ["straight"], false)
	if r == null:
		return
	var t: TrackRide = r.track
	var built: CommandResult = p.execute(TrackArea.track_build(r.id, true, "straight", "block", TrackArea.MAX_BRAKE))
	assert_true(built.ok, "a block brake at the highest release speed: " + built.error)
	assert_near(t.end_carry(), TrackRide.CARRY_MAX, 0.0001, "the builder counts 4 m/s after it, not 30")
	r = Fx.layout_more(p, r, LEVEL.slice(2))
	if r == null:
		fail("the rest of the level")
		return
	assert_true(t.is_circuit_complete(), "closed")
	assert_eq(_block_run(t), Vector2i(11, 11), "one block brake piece, the 12th")
	assert_true(p.execute(TrackArea.track_trains(r.id, 2, t.cars)).ok, "two trains")
	t.reset_trains()
	t.start_test()
	var from: float = t.segment_start(12)
	var span: float = t.train_length()
	var top: float = 0.0
	var rose_above: float = 0.0
	var least_after: float = 1.0e9
	var reached: bool = false
	var before: float = t.trains[1].speed
	var rear_before: float = t.trains[1].front - span
	var n: int = 0
	while n < TWO_TRAIN_TICKS and t.test_state == TrackRide.TestState.RUNNING:
		t.step()
		n += 1
		var tr: TrackTrain = t.trains[1]
		var rear: float = tr.front - span
		if tr.phase == TrackTrain.Phase.RUN and rear >= from and rear < t.length():
			top = maxf(top, tr.speed)
			# Faster than a tick before, with the rear off the block brake
			# the whole tick: only the tyres after it push here.
			if tr.speed > before + 1.0e-9 and rear_before >= from:
				rose_above = maxf(rose_above, tr.speed)
			if tr.speed <= TrackRide.CARRY_MAX + 0.001:
				reached = true
			if reached:
				least_after = minf(least_after, tr.speed)
		before = tr.speed
		rear_before = rear
	print("    release at 30 m/s: state %d, hazard %d, the held train %.2f m/s off the block brake, faster than a tick before on the level at %.4f m/s at most (0: never), and once at 4 m/s %.4f at least; hardest block stop %.2f g" % [t.test_state, t.hazard, top, rose_above, least_after, t.hard_stop_g])
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "both trains come round")
	assert_near(top, 6.3, 0.1, "off the block brake at its own tyres' speed")
	assert_true(rose_above <= TrackRide.CARRY_MAX + 1.0e-6, "on the level the tyres push it to 4 m/s at most")
	assert_true(reached, "it slows to 4 m/s on the level")
	assert_near(least_after, TrackRide.CARRY_MAX, 0.001, "and the tyres keep it there")
	assert_near(t.hard_stop_g, 2.55, 0.05, "the held stop counts for the warning")
	assert_eq(t.hard_stop_seg, 11, "at the block brake")
	var short: Array[Dictionary] = t.short_blocks()
	assert_eq(short.size(), 1, "the builder names the block brake too short")
	if short.size() == 1:
		assert_eq(int(short[0]["segment"]), 11, "the block brake")
		assert_near(float(short[0]["most"]), sqrt(91.0), 0.001, "the most it stops normally, with no trim")


## Block brakes still to be researched, as in a campaign park: the builder
## does not offer them, so the reason says so, and as the junior coaster has
## a chain lift, that another lift would make room too. Once researched, the
## usual reason.
func test_more_trains_while_block_brakes_wait_on_research() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _junior(p, LEVEL)
	if r == null:
		return
	var t: TrackRide = r.track
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.research = PackedStringArray(["block_brakes"])
	p.scenario.def = scenario
	assert_eq(TrackBuilder.family_state(p, r.def, "block_brakes"), "research", "block brakes wait on research")
	var two: CommandResult = p.check(TrackArea.track_trains(r.id, 2, t.cars))
	assert_eq(two.error, "trains_need_block_research", "a second train needs a block brake not researched yet")
	assert_eq(int(two.data.get("max", 0)), 1, "one train for now")
	assert_true(bool(two.data.get("lift", false)), "the type has a chain lift")
	assert_eq(ToolText.reason(p, two),
		"More trains need a block brake, and that is not researched yet. The most it can run now is 1. Another lift would make room for one more.", "in words")
	assert_eq(ToolText.reason(p, CommandResult.failure("trains_need_block_research", {"max": 1, "lift": false})),
		"More trains need a block brake, and that is not researched yet. The most it can run now is 1.", "no word of a lift for a type without one")
	p.research.done.append("block_brakes")
	assert_eq(TrackBuilder.family_state(p, r.def, "block_brakes"), "ok", "researched")
	var again: CommandResult = p.check(TrackArea.track_trains(r.id, 2, t.cars))
	assert_eq(again.error, "trains_need_block", "the usual reason")
	assert_eq(ToolText.reason(p, again), "More trains need a block brake. The most it can run now is 1.", "in words")


## A type with no block brakes, the toboggan run, makes room for more trains
## with more lifts: the top of each lift is a block too (DESIGN 10.6). So
## its reason names the lift.
func test_more_trains_on_a_toboggan_need_another_lift() -> void:
	var p: Park = Fx.park(96)
	var id: int = Fx.start(p, 30, 40, 0, 1, 6, "toboggan_run")
	if id == 0:
		fail("the station")
		return
	var r: Ride = Fx.layout_more(p, p.rides.ride(id), Fx.hill(2))
	if r == null:
		fail("the hill")
		return
	var route: Array = []
	for piece: String in TrackBuilder.find_route(p, r, id, false):
		route.append(piece)
	r = Fx.layout_more(p, r, route)
	if r == null or not r.track.is_circuit_complete():
		fail("the toboggan does not close")
		return
	var t: TrackRide = r.track
	assert_eq(t.type_trains_max(), 8, "the type's most")
	assert_eq(t.max_trains(), 1, "the station and the lift top: room for one")
	var two: CommandResult = p.check(TrackArea.track_trains(id, 2, t.cars))
	assert_eq(two.error, "trains_need_lift", "a second sled needs another lift")
	assert_eq(int(two.data.get("max", 0)), 1, "one for now")
	assert_eq(ToolText.reason(p, two), "More trains need another lift. The most it can run now is 1.", "in words")
	assert_eq(p.check(TrackArea.track_trains(id, 9, t.cars)).error, "bad_value", "more than the type allows")
