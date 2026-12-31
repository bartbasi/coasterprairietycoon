# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Block brakes holding a train back from another (DESIGN 10.6). A held
## block brake never lets a train past its mark: a block too short for the
## train coming onto it stops it harder, and says so (TrackRide.hard_stop_g,
## short_blocks), where before the train ran through and hit the train in
## the station.
##
## The test layout: a 6 tile station, at the back n block brake pieces right
## before it and six level straights before them, a chain hill at the front
## and the plain closing route. Two looping coaster trains. Train B (1)
## stands in the station, so the block past the block brakes is taken.
## Train A (0) comes onto the block brakes at a set speed on the level.
##
## The hand working. A tile is 4 m and the mark is 0.5 m short of the run's
## end, so a train braking from the run's start has d = 4 n - 0.5 m: 3.5,
## 7.5 and 15.5 m for 1, 2 and 4 tiles. While a train is faster than the
## hold's profile, sqrt(2 x 3 x left), the hold brakes at HOLD_GRIP 15 and
## the block brake's trim at BRAKE_DECEL 5 m/s^2, 20 in all. v^2 falls 40 a
## meter and the profile's 6, so the train meets the profile before the mark,
## and stops on it, when v^2 - 6 d <= 34 d: v^2 <= 40 d. A little less, as
## the trim lets go at the release speed, 2 m/s, and from there the hold
## works against the tyres' push, 15 - 2 = 13 m/s^2 (see FAST_RELEASE): the
## last 2^2 of v^2 need 4 / 26 m, not 4 / 40, so v^2 <= 40 d - 4 x (40 / 26
## - 1) = 40 d - 2.15. The most speed a block stops that way: sqrt(137.85) =
## 11.74 m/s on 1 tile, sqrt(297.85) = 17.26 on 2 and sqrt(617.85) = 24.86
## on 4. A faster train is stopped evenly at the mark, at v^2 / 2d in all:
##   12 m/s on 1 tile: 144 / 7 = 20.57 m/s^2, 2.10 g.
##   18 m/s on 1 tile: 324 / 7 = 46.29 m/s^2, 4.72 g.
##   18 m/s on 2 tiles: 324 / 15 = 21.60 m/s^2, 2.20 g.
##   25 m/s on 1 tile: 625 / 7 = 89.29 m/s^2, 9.10 g.
##   25 m/s on 2 tiles: 625 / 15 = 41.67 m/s^2, 4.25 g.
##   25 m/s on 4 tiles: 625 / 31 = 20.16 m/s^2, 2.06 g.
## 9 m/s stops normally on all three, 12 on 2 and 4 tiles, 18 on 4.
## The hard stop is worked out from the speed left after the first
## substep's trim, friction and drag, so its g comes out a little under
## these (9.08 for 9.10), and is checked to 0.05.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## [tiles, m/s, hard stop g or 0 for a normal stop], as worked out above.
const CASES: Array = [
	[1, 9.0, 0.0], [2, 9.0, 0.0], [4, 9.0, 0.0],
	[1, 12.0, 2.10], [2, 12.0, 0.0], [4, 12.0, 0.0],
	[1, 18.0, 4.72], [2, 18.0, 2.20], [4, 18.0, 0.0],
	[1, 25.0, 9.10], [2, 25.0, 4.25], [4, 25.0, 2.06],
]
## Ticks for a stop: well over the 3 s the slowest one takes.
const STOP_TICKS: int = 200

## A block brake set to release trains at 30 m/s (TrackArea.MAX_BRAKE), above
## the speed any train here comes at, does not trim it: its tyres push the
## train on, at LIFT_PUSH 2 m/s^2, while the hold brakes. So the hold has
## 15 - 2 = 13 m/s^2 for the stop: v^2 falls 26 a meter and the profile's 6,
## and the train stops on the profile when v^2 <= 26 d. On 1 tile that is up
## to sqrt(91) = 9.54 m/s, on 2 tiles sqrt(195) = 13.96. A faster train is
## stopped evenly at the mark, at v^2 / 2d in all, the same as with the trim,
## and that counts for the warning too:
##   9 m/s on 1 tile: 81 <= 91, a normal stop.
##   10 m/s on 1 tile: 100 / 7 = 14.29 m/s^2, 1.46 g. With the trim, at the
##     usual release speed, the same train stops normally: 100 <= 140.
##   12 m/s on 1 tile: 144 / 7 = 20.57 m/s^2, 2.10 g.
##   12 m/s on 2 tiles: 144 <= 195, a normal stop.
## The first substep's push makes the g a little over these (1.459 for 1.456).
const FAST_RELEASE: int = 300
const FAST_RELEASE_CASES: Array = [[1, 9.0, 0.0], [1, 10.0, 1.46], [1, 12.0, 2.10], [2, 12.0, 0.0]]


## The test layout with n block brake pieces, or null. release: their speed
## in tenths of m/s, 0 for the usual one.
func _ride(p: Park, n: int, release: int = 0) -> Ride:
	var id: int = Fx.start(p, 30, 40, 0, 1, 6, "looping_coaster")
	if id == 0:
		return null
	var back: Array = Fx.times("block", n) + Fx.times("", 6)
	for mod: Variant in back:
		var res: CommandResult = p.execute(TrackArea.track_build(id, false, "straight", str(mod), release if str(mod) == "block" else 0))
		if not res.ok:
			fail("straight %s refused: %s" % [mod, res.error])
			return null
	var r: Ride = Fx.layout_more(p, p.rides.ride(id), Fx.hill(6) + ["straight", "straight"])
	if r == null:
		return null
	var route: Array = []
	for piece: String in TrackBuilder.find_route(p, r, id, false):
		route.append(piece)
	r = Fx.layout_more(p, r, route)
	if r == null or not r.track.is_circuit_complete():
		fail("the layout does not close")
		return null
	return r


## The first block brake piece: the run nearest the station at the back.
func _run_first(t: TrackRide) -> int:
	for i: int in range(1, t.segments.size()):
		if t.segments[i].flags & TrackSegment.FLAG_BLOCK != 0:
			return i
	return -1


func test_a_held_block_stops_every_train_at_its_mark() -> void:
	for c: Array in CASES:
		_held_stop(int(c[0]), float(c[1]), float(c[2]), 0)


## The block brakes released at FAST_RELEASE: the same stops, and a hard one
## is counted for the warning although nothing trims the train.
func test_a_block_set_faster_than_the_train_still_counts_its_hard_stops() -> void:
	for c: Array in FAST_RELEASE_CASES:
		_held_stop(int(c[0]), float(c[1]), float(c[2]), FAST_RELEASE)


## Train A onto n block brake pieces at speed with train B in the station,
## the pieces at release (see _ride): A stops at the mark, as hard as want_g
## (0 for a normal stop).
func _held_stop(n: int, speed: float, want_g: float, release: int) -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, n, release)
	assert_not_null(r, "the layout")
	if r == null:
		return
	var t: TrackRide = r.track
	t.train_count = 2
	t.reset_trains()
	assert_eq(t.trains.size(), 2, "two trains fit")
	var first: int = _run_first(t)
	var start: float = t.segment_start(first)
	var mark: float = t.segment_start(first + n) - 0.5
	assert_near(mark - start, 4.0 * n - 0.5, 0.001, "d for %d tiles" % n)
	# B in the station, A on the level with its front at the run's start.
	var b: TrackTrain = t.trains[1]
	b.front = t.stop_point()
	b.prev_front = b.front
	b.phase = TrackTrain.Phase.STATION
	var a: TrackTrain = t.trains[0]
	a.front = start
	a.prev_front = start
	a.phase = TrackTrain.Phase.RUN
	a.speed = speed
	var most: float = 0.0
	for k: int in STOP_TICKS:
		t.step()
		most = maxf(most, a.front)
		if t.hazard != TrackRide.Hazard.NONE:
			break
	var label: String = "%d m/s onto %d tile%s%s" % [roundi(speed), n, "" if n == 1 else "s", " released at %d m/s" % (release / 10) if release > 0 else ""]
	print("    %s: stops %.3f m short of the mark, hard stop %.3f g" % [label, mark - a.front, t.hard_stop_g])
	assert_eq(t.hazard, TrackRide.Hazard.NONE, label + ": no crash")
	assert_true(most <= mark + 0.001, "%s: never past the mark (%.3f m over)" % [label, most - mark])
	assert_near(a.front, mark, 0.01, label + ": stopped at the mark")
	assert_near(a.speed, 0.0, 0.001, label + ": standing")
	assert_near(t.hard_stop_g, want_g, 0.05, label + ": how hard")
	assert_eq(t.hard_stop_seg, first if want_g > 0.0 else -1, label + ": which block")


## With the block past it free, a block brake only trims: a fast train runs
## on through, as in the measured lap, and nothing stops hard.
func test_a_free_block_lets_a_fast_train_through() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, 1)
	assert_not_null(r, "the layout")
	if r == null:
		return
	var t: TrackRide = r.track
	t.train_count = 2
	t.reset_trains()
	var first: int = _run_first(t)
	var mark: float = t.segment_start(first + 1) - 0.5
	# B well up the track, so the station block is free.
	var b: TrackTrain = t.trains[1]
	b.front = t.segment_start(8)
	b.prev_front = b.front
	b.phase = TrackTrain.Phase.RUN
	b.speed = 0.0
	b.frozen = true
	var a: TrackTrain = t.trains[0]
	a.front = t.segment_start(first)
	a.prev_front = a.front
	a.phase = TrackTrain.Phase.RUN
	a.speed = 18.0
	var passed: bool = false
	for k: int in 20:
		t.step()
		if a.phase == TrackTrain.Phase.ARRIVE or a.front > mark + 0.5:
			passed = true
			break
	assert_true(passed, "it runs on past the mark")
	assert_eq(t.hard_stop_g, 0.0, "no hard stop")


## The measured lap knows how fast the train came onto each block brake, so
## a block too short for it is named before any guest rides. On the test
## layout with one block brake piece (d = 3.5 m, so up to sqrt(137.85) =
## 11.74 m/s) the train comes down the hill and round to it faster than that.
func test_a_short_block_is_named_after_the_test() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _ride(p, 1)
	assert_not_null(r, "the layout")
	if r == null:
		return
	var t: TrackRide = r.track
	t.reset_trains()
	assert_true(t.short_blocks().is_empty(), "nothing known before a test")
	t.start_test()
	var n: int = 0
	while n < 20000 and t.test_state == TrackRide.TestState.RUNNING:
		t.step()
		n += 1
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "it passes its test")
	var short: Array[Dictionary] = t.short_blocks()
	print("    %s" % str(short))
	assert_eq(short.size(), 1, "one short block")
	if short.size() != 1:
		return
	var s: Dictionary = short[0]
	assert_eq(int(s["segment"]), _run_first(t), "it names the block brake")
	assert_near(float(s["most"]), sqrt(140.0 - 4.0 * (20.0 / 13.0 - 1.0)), 0.001, "the most it stops normally")
	var v: float = float(s["speed"])
	assert_true(v > float(s["most"]), "the train comes faster")
	assert_near(float(s["g"]), v * v / 7.0 / TrackRide.GRAVITY, 0.001, "how hard it stops that train")


## Every ready design whose track takes two or more trains, run with two,
## each train leaving as soon as it may after the design's longest wait
## (max_wait_s), as with a slow queue: the next train comes round while one
## is still loading and waits at the block before the station. No crash
## allowed; the hardest block stop is printed. RUN_MINUTES of park time is
## long enough for a train to come onto every block at least MEETS times:
## each run of block brakes, lift or launch, counted at its first piece.
const RUN_MINUTES: int = 8
const MEETS: int = 3


func test_ready_designs_run_their_trains_together() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.designs.keys()
	ids.sort()
	var ran: int = 0
	for id: Variant in ids:
		var d: TrackDesign = lib.designs[id]
		var doc: Dictionary = d.to_dict()
		# A flat park big enough for the biggest design, as in
		# test_track_designs.gd.
		var p: Park = Fx.park(128, 12)
		var placed: CommandResult = p.execute(DesignArea.design_place(doc, 64, 64, 12, 0))
		assert_true(placed.ok, "%s places: %s %s" % [id, placed.error, placed.data])
		if not placed.ok:
			continue
		var t: TrackRide = p.rides.ride(int(placed.data["id"])).track
		if t.max_trains() < 2:
			continue
		t.train_count = 2
		t.reset_trains()
		var wait: int = ceili(float(doc.get("max_wait_s", 40)) / TrackRide.TICK)
		var stood: PackedInt32Array = PackedInt32Array()
		stood.resize(t.trains.size())
		var laps: int = 0
		# The first piece of each run that makes a block, and how often a
		# train's front came onto it.
		var runs: PackedInt32Array = PackedInt32Array()
		var run_of: PackedInt32Array = PackedInt32Array()
		run_of.resize(t.segments.size())
		run_of.fill(-1)
		var kinds: int = TrackSegment.FLAG_BLOCK | TrackSegment.FLAG_LIFT | TrackSegment.FLAG_LAUNCH
		for i: int in range(1, t.segments.size()):
			var f: int = t.segments[i].flags & kinds
			if f != 0 and t.segments[i - 1].flags & f == 0:
				run_of[i] = runs.size()
				runs.append(i)
		var met: PackedInt32Array = PackedInt32Array()
		met.resize(runs.size())
		var was: PackedInt32Array = PackedInt32Array()
		for tr: TrackTrain in t.trains:
			was.append(t.segment_at(tr.front))
		for tick: int in ceili(RUN_MINUTES * 60.0 / TrackRide.TICK):
			for k: int in t.trains.size():
				if t.trains[k].phase != TrackTrain.Phase.STATION:
					stood[k] = 0
					continue
				stood[k] += 1
				if stood[k] >= wait and t.can_dispatch(k):
					t.dispatch(k)
					laps += 1
			t.step()
			if t.hazard != TrackRide.Hazard.NONE:
				break
			for k: int in t.trains.size():
				var seg: int = t.segment_at(t.trains[k].front)
				if seg != was[k]:
					was[k] = seg
					if run_of[seg] >= 0:
						met[run_of[seg]] += 1
		var fewest: int = 0
		for r: int in runs.size():
			fewest = met[r] if r == 0 else mini(fewest, met[r])
			assert_true(met[r] >= MEETS, "%s: trains came onto the block at piece %d %d times" % [id, runs[r], met[r]])
		print("    %s: %d trains, %d departures, %d blocks met %d times or more, hazard %d, hardest block stop %.2f g" % [id, t.trains.size(), laps, runs.size(), fewest, t.hazard, t.hard_stop_g])
		assert_eq(t.hazard, TrackRide.Hazard.NONE, "%s runs without a crash" % id)
		assert_eq(t.trains.size(), 2, "%s runs two trains" % id)
		ran += 1
	assert_true(ran >= 16, "the designs that take two trains ran: %d" % ran)
