# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The wait for a finish (DESIGN 10.8): what makes it shorter keeps what it
## finds. The guides of a closing's window are the shortest ways back however
## they are worked out; an end boxed in by the player's last pieces gets
## quick looks further back in place of whole closings; the closing after a
## brake run gives up sooner, or starts with the search that found the way
## before; the test of a calming change that is no calmer by its first
## train stops there; and a train that comes into the station too fast gets
## the brakes it needs at once. On beginner coasters
## (tests/track/beginner_eval.gd) each finishes as it did before.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Beginner: GDScript = preload("res://tests/track/beginner_rides.gd")

## The park and ride of the last _finish.
var _park: Park = null
var _ride_id: int = 0


## A window built as a closing builds it, drawn, from the open end of a
## beginner coaster: its guide is the fewest flat pieces back to the station
## from each tile and heading (a breadth-first walk written out here), and
## its drawn guide what a drawn search pays at least (the costs relaxed here
## until none gets lower). Most of the window is far enough from its sides
## that the walk takes each step back as one add (Shared._off): those cells
## and the ones near the sides agree all the same.
func test_the_guides_are_the_shortest_ways_back() -> void:
	var made: Dictionary = Beginner.make(48, "hyper_coaster")
	assert_true(made.has("ride"), "built: %s" % made)
	if not made.has("ride"):
		return
	var p: Park = made["park"]
	var r: Ride = made["ride"]
	for margin: int in [TrackBuilder.CLOSE_MARGIN, TrackCloser.MARGIN]:
		var sh: TrackCloser.Shared = TrackCloser.Shared.new(p, r, 0, margin, {})
		sh.drawn = true
		var guard: int = 0
		while not sh.done and guard < 100000:
			sh.build(1000)
			guard += 1
		assert_true(sh.done, "margin %d: the window is made" % margin)
		assert_true(sh._reach > 0 and sh.w > 2 * sh._reach + 4 and sh.h > 2 * sh._reach + 4, "margin %d: cells well inside the window (%d by %d, reach %d)" % [margin, sh.w, sh.h, sh._reach])
		var bfs: PackedInt32Array = _walk_back(sh, false)
		var paid: PackedInt32Array = _walk_back(sh, true)
		var reached: int = 0
		for v: int in bfs:
			if v >= 0:
				reached += 1
		assert_true(reached > 1000, "margin %d: %d places reach the station" % [margin, reached])
		assert_eq(sh.guide, bfs, "margin %d: the guide" % margin)
		assert_eq(sh.draw_guide, paid, "margin %d: the drawn guide" % margin)


## Ride 48 of the beginner set, a hyper coaster whose last three curves box
## its end in: no way home from it, nor with one or two of them off, while
## with three off the way home is four pieces. Each of those closings looked
## at 34500 nodes, 138000 in all (DESIGN 10.8). Now the first one says so,
## the ends after it get a quick look each, and the third one off is closed
## in full: the same finish, in well under half the nodes.
func test_an_end_boxed_in_by_its_last_pieces_gets_quick_looks_further_back() -> void:
	var f: TrackFinisher = _finish(48, "hyper_coaster")
	if f == null:
		return
	assert_eq(f.take_off, 3, "three of the player's pieces off")
	assert_eq(f.route.size(), 4, "a way home of four")
	assert_true(f.nodes < 60000, "%d nodes, under 60000 (143884 before)" % f.nodes)
	# The first closing found no way and its searches ran out; the next ends
	# had a quick look (the first search alone) each.
	assert_true(f.trace[0].begins_with("off 0: none far"), "the first closing: %s" % f.trace[0])
	for k: int in [1, 2]:
		var line: String = ""
		for t: String in f.trace:
			if t.begins_with("off %d:" % k):
				line = t
		assert_true(line != "" and not line.contains("gentle"), "off %d had a quick look: %s" % [k, line])
	_passes(f)


## Ride 179, a trapdoor coaster: its first finish passes, and a brake run at
## the open end is tried to calm a curve of it. There is no way home from
## the end of that run: the closing from there looked at 34500 nodes before
## it said so. Now it looks at half as many again as the closing of the way
## the run would replace, 11519, and the run is given up as it was then.
func test_a_brake_run_with_no_way_home_is_given_up_sooner() -> void:
	var f: TrackFinisher = _finish(179, "trapdoor_coaster")
	if f == null:
		return
	var said: String = " | ".join(f.trace)
	assert_true(said.contains("brake run of"), "a brake run was tried")
	var gave_up: String = _line(f, "off 0: no way home after")
	assert_true(gave_up != "", "the closing after it gave up")
	assert_true(said.contains("no way home after the lead"), "the run is given up")
	assert_eq(f.take_off, 0, "none of the player's pieces off")
	assert_eq(f.route.size(), 13, "the same way home")
	assert_true(f.nodes < 40000, "%d nodes, under 40000 (49607 before)" % f.nodes)
	_passes(f)


## Ride 151, a bobsled coaster: only the last look found its way home, after
## 18500 nodes of searches that found none. A brake run is tried, and the
## closing from its end starts with the last look: it finds the way it found
## after those searches before, and the finish is the same, 27 pieces. Since
## 2026-12-30 the flat curves of the way lean where that calms them (the
## check named a family no curve has, so none ever did). That takes three
## tests more: two leans are taken back, and one, on the two curves of a
## U-turn, is kept with a trim. The ride that suited no guest (I 15.00)
## suits 45% (I 6.02). Each test of this long ride costs about 7000 nodes:
## 42752 before the leans, 63828 with them.
func test_after_a_way_only_the_last_look_found_the_brake_run_closes_with_it() -> void:
	var f: TrackFinisher = _finish(151, "bobsled_coaster")
	if f == null:
		return
	var closings: PackedStringArray = PackedStringArray()
	for t: String in f.trace:
		if t.begins_with("off ") and t.contains(" nodes ("):
			closings.append(t)
	assert_eq(closings.size(), 2, "the first closing and the one after the run: %s" % [closings])
	if closings.size() != 2:
		return
	assert_true(closings[0].contains("; far "), "the first found its way by the last look: " + closings[0])
	assert_true(" | ".join(f.trace).contains("brake run of"), "a brake run was tried")
	var after: String = closings[1].get_slice(" nodes (", 1)
	assert_true(after.contains("far ") and not after.contains("quick") and not after.contains("gentle") and not after.contains("trims") and not after.contains("plain"), "the one after the run, the last look alone: " + closings[1])
	assert_eq(f.take_off, 0, "none of the player's pieces off")
	assert_eq(f.route.size(), 27, "the same way home")
	assert_eq(f.tests, 6, "six tests, three of them for the leans")
	assert_true(f.nodes < 70000, "%d nodes, under 70000 (63828 with the leans)" % f.nodes)
	assert_true(int(f.guess.get("suits", 0)) > 0, "it suits some guests: %s" % f.guess)
	_passes(f)


## Ride 32, a family coaster with two trains. Its third test, of a brake
## run, is no calmer once the first train is round: the rest of that test,
## the second train's lap, is not run, as it changes nothing. The same
## finish, 40 pieces, which suits 83% of guests.
func test_a_calming_change_no_calmer_by_its_first_train_is_given_up_then() -> void:
	var f: TrackFinisher = _finish(32, "treetop_cycles")
	if f == null:
		return
	assert_true(" | ".join(f.trace).contains("test 3: no calmer once its first train is round"), "the third test stopped")
	assert_eq(f.take_off, 0, "none of the player's pieces off")
	assert_eq(f.route.size(), 40, "the same way home")
	assert_eq(int(f.guess.get("suits", -1)), 83, "the same share of guests")
	assert_true(f.ticks < 11334, "%d ticks, fewer than 11334" % f.ticks)
	_passes(f)


## Ride 136, a launched coaster: the train of its first test comes onto the
## platform at 20.7 m/s and runs off its end. Brakes on the way's last three
## straights bring it in slowly enough, by the speed the test found less
## what each takes off by the guess. They used to go on one a test, and the
## fourth test passed. Now all three go on at once and the second test
## passes: the same finish, 25 pieces, none off, in three tests, not five.
## Since 2026-12-30 a piece whose trim fails its test may still get a brake
## run (a new way home after it can ride better): here that fourth test
## fails too, and the finish stays as it was.
func test_an_overrun_gets_the_brakes_it_needs_at_once() -> void:
	var f: TrackFinisher = _finish(136, "storm_launch")
	if f == null:
		return
	var said: String = " | ".join(f.trace)
	assert_true(said.contains("test 1 failed: overrun at piece 0 | brake on the way's piece 14 | brake on the way's piece 13 | brake on the way's piece 12 | test 2 passed"), "three brakes after the first test")
	assert_eq(f.take_off, 0, "none of the player's pieces off")
	assert_eq(f.route.size(), 25, "the same way home")
	for i: int in [12, 13, 14]:
		assert_true(i < f.route.size() and f.route[i].begins_with("straight:brake"), "a brake on piece %d" % i)
	assert_eq(f.tests, 4, "four tests, where it took five: three, and the brake run after a trim")
	_passes(f)


## Ride 25, a launched coaster: with 19 of the player's pieces off, the
## train comes onto the platform at 19.3 m/s, 371 as v^2, where the
## platform stops 203 (platform_stops2). Every straight of the way home
## braked takes 75 off by the guess, so brakes will not do, and none go on:
## the launch is lowered at once. Brakes used to go on one a test, five of
## them, and none was enough (the test found 329 with all five). The same
## finish, with 20 off, in six tests, not eight, and a seventh since
## 2026-12-30, where two flat curves of the way lean (see ride 151).
func test_an_overrun_brakes_cannot_mend_gets_none() -> void:
	var f: TrackFinisher = _finish(25, "storm_launch")
	if f == null:
		return
	var said: String = " | ".join(f.trace)
	assert_true(said.contains("test 2 failed: overrun at piece 0 | brakes on the way's 10 straights would not bring the train in slowly enough | launch at "), "no brakes, a lower launch")
	assert_false(said.contains("brake on the way's piece"), "no brake put on")
	assert_eq(f.take_off, 20, "20 of the player's pieces off, as before")
	assert_eq(f.route.size(), 35, "the same way home")
	assert_eq(f.tests, 7, "six tests, where it took eight, and one for the leans")
	_passes(f)


## The fastest a train may come onto a platform 24 m long and still stop on
## it, worked by hand: the platform brakes at 4 m/s^2 and friction takes
## 0.12 more, so v^2 falls by 2 (4.12 + 0.0002 v^2) a meter with the drag.
## From v0^2 to 2 m/s at its end, 2^2: v0^2 = (4 + 4.12 / 0.0002)
## e^(2 0.0002 24) - 4.12 / 0.0002 = 20604 e^0.0096 - 20600 = 20604
## (1.0096462) - 20600 = 202.75, 14.24 m/s. With no drag it would be
## 4 + 2 (4.12) 24 = 201.76.
func test_what_a_platform_stops_by_hand() -> void:
	var made: Dictionary = Beginner.make(136, "storm_launch")
	assert_true(made.has("ride"), "built: %s" % made)
	if not made.has("ride"):
		return
	var t: TrackRide = (made["ride"] as Ride).track
	assert_near(t.segments[0].length, 24.0, 0.001, "a platform of six pieces of 4 m")
	assert_near(t.friction, 0.12, 0.0000001, "friction")
	assert_near(t.drag, 0.0002, 0.0000001, "drag")
	assert_near(TrackFinisher.platform_stops2(t), 202.75, 0.01, "v^2 the platform stops")
	var plain: TrackRide = TrackFinisher._copy(t)
	plain.drag = 0.0
	assert_near(TrackFinisher.platform_stops2(plain), 201.76, 0.0001, "with no drag")


## Simple's finish of beginner coaster n of the given type, run to its end,
## or null (and a failure) when the coaster is not built.
func _finish(n: int, type: String) -> TrackFinisher:
	var made: Dictionary = Beginner.make(n, type)
	assert_true(made.has("ride"), "built: %s" % made)
	if not made.has("ride"):
		return null
	var p: Park = made["park"]
	var r: Ride = made["ride"]
	var f: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE)
	var guard: int = 0
	while not f.step() and guard < 1000000:
		guard += 1
	print("    %d: %d nodes, %d ticks, %d tests, off %d, %d pieces: %s" % [n, f.nodes, f.ticks, f.tests, f.take_off, f.route.size(), " | ".join(f.trace).left(700)])
	assert_true(f.done, "%d: over" % n)
	_park = p
	_ride_id = r.id
	return f


## The first trace line of f that starts with start, or "".
func _line(f: TrackFinisher, start: String) -> String:
	for t: String in f.trace:
		if t.begins_with(start):
			return t
	return ""


## The finish of the last _finish passes its test as the park runs it.
func _passes(f: TrackFinisher) -> void:
	assert_true(_park.execute(f.command()).ok, "built")
	Fx.run_test(_park, _ride_id)
	assert_eq(_park.rides.ride(_ride_id).track.test_state, TrackRide.TestState.PASSED, "passed")


## The walk back from the station's end over the window's flat pieces, as
## its guides take it: the fewest pieces (paid false) or what a drawn
## search pays (paid true), -1 where it never comes. Written apart from
## Shared's own walks, the plain way: every step checked against the sides,
## and the drawn costs lowered until none gets lower.
func _walk_back(sh: TrackCloser.Shared, paid: bool) -> PackedInt32Array:
	var w: int = sh.w
	var h: int = sh.h
	var count: int = sh._flat.size()
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(w * h * 4)
	out.fill(-1)
	var gx: int = sh.goal_tile.x - sh.lo.x
	var gy: int = sh.goal_tile.y - sh.lo.y
	if gx < 0 or gy < 0 or gx >= w or gy >= h:
		return out
	var first: int = (gy * w + gx) * 4 + sh.goal_dir
	out[first] = 0
	var queue: PackedInt32Array = PackedInt32Array([first])
	var queued: PackedByteArray = PackedByteArray()
	queued.resize(w * h * 4)
	queued[first] = 1
	var head: int = 0
	while head < queue.size():
		var s: int = queue[head]
		head += 1
		queued[s] = 0
		var d2: int = s % 4
		var x2: int = (s / 4) % w
		var y2: int = (s / 4) / w
		for j: int in count:
			var b: int = (j * 4 + d2) * 3
			var x1: int = x2 + sh._back[b]
			var y1: int = y2 + sh._back[b + 1]
			if x1 < 0 or y1 < 0 or x1 >= w or y1 >= h or sh._land[y1 * w + x1] == 0:
				continue
			var i1: int = (y1 * w + x1) * 4 + sh._back[b + 2]
			var d: int = out[s] + (sh._wt[j] if paid else 1)
			if out[i1] >= 0 and out[i1] <= d:
				continue
			out[i1] = d
			if queued[i1] == 0:
				queued[i1] = 1
				queue.append(i1)
	return out
