# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park's own finish of a half built coaster (TrackFinisher, Bart
## 2026-12-28). Simple, the default, takes the plainest way home and puts in
## what the train needs to get there: the chain on a climb it stops on,
## brakes where it comes in too fast. Where no way home exists from the open
## end it takes off as few of the player's last pieces as it must, never the
## station. The guess comes from the real test on a copy, the whole finish is
## one undo, and the result is the same however the work is sliced.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Beginner: GDScript = preload("res://tests/track/beginner_rides.gd")

## A hill with no chain: 3 + 4 x 2 + 2 = 13 m up on gentle slopes. The train
## leaves the platform at 2 m/s and stops about 1.2 m up (see the closer's
## test of the same hill), far short of the top.
const BARE_HILL: Array = ["slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0"]

var _p: Park = null


## The hill above with two straights after it, from a station at (10, 30)
## heading east on a flat 64 by 64 park.
func _bare_hill() -> Ride:
	_p = Fx.park()
	var ids: Array = BARE_HILL.duplicate()
	ids.append_array(["straight", "straight"])
	return Fx.layout(_p, 10, 30, 0, ids, false)


## The closer's boxed in end (test_track_closer.gd): a station at (48, 50)
## facing north, up 6 m on the long slopes, and three small banked curves
## left that wind it in beside its own climb at (47, 35), 10 m up, heading
## east. No first piece is blocked, but every way from there runs into the
## climb, the curves or the ground. lift false: the climb has no chain.
func _boxed_in(lift: bool) -> Ride:
	_p = Fx.park(96)
	var id: int = Fx.start(_p, 48, 50, 0, 0, 6, "looping_coaster")
	if id == 0:
		return null
	var mod: String = ":lift" if lift else ""
	return Fx.layout_more(_p, _p.rides.ride(id), ["slope_0_1_long" + mod, "slope_1_0_long" + mod, "bank_0_l1", "curve_small_l_b1", "curve_small_l_b1", "curve_small_l_b1"])


## Runs a finish to its end with steps of budget nodes.
func _finish(r: Ride, budget: int = TrackFinisher.STEP, style: int = TrackFinisher.Style.SIMPLE, which: int = 0) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, style, which)
	var guard: int = 0
	while not f.step(budget) and guard < 10000000:
		guard += 1
	print("    off %d, chain on %s, %d pieces: %s" % [f.take_off, f.lifted, f.route.size(), " ".join(f.route)])
	print("    ", " | ".join(f.trace))
	return f


## What the real test of the finished ride says, as the guess holds it.
func _real(r: Ride, pieces: int) -> Dictionary:
	var passed: bool = r.track.test_state == TrackRide.TestState.PASSED
	return {"passes": passed, "excitement": r.excitement if passed else -1, "intensity": r.intensity if passed else -1,
		"nausea": r.nausea if passed else -1, "suits": maxi(RideMath.suits_percent(r.intensity, r.nausea), 0) if passed else -1, "pieces": pieces}


## Every piece of the track as it stands: id, modifier flags, brake speed and
## what it cost, in ride order, and the counts of each end.
func _shape(r: Ride) -> Array:
	var out: Array = [r.track.front_count, r.track.back_count, r.track.loose_count, r.track.train_count]
	for seg: TrackSegment in r.track.segments:
		out.append([seg.piece, seg.flags, seg.brake_speed, seg.cost])
	return out


## The hill no train gets over as built. Simple puts the chain on the whole
## hill, as the one tap fix would (TrackRide.climb_without_lift), finds the
## way home, and the real test passes. The guess is what the test on the
## copy found, and the real test finds the same: the copy runs the same
## trains over the same pieces.
func test_simple_puts_the_chain_on_the_climb_and_passes() -> void:
	var r: Ride = _bare_hill()
	assert_not_null(r, "built")
	if r == null:
		return
	assert_eq(TrackCloser.walled(_p, r), "stall", "no train gets to the end as built")
	var f: TrackFinisher = _finish(r)
	assert_true(f.done)
	assert_eq(f.why, "")
	assert_false(f.route.is_empty(), "a way home")
	assert_eq(f.take_off, 0, "nothing comes off")
	assert_eq(f.lifted, PackedInt32Array([1, 2, 3, 4, 5, 6]), "the chain on the whole hill")
	assert_true(bool(f.guess.get("passes", false)), "it says it passes: %s" % f.guess)
	assert_eq(int(f.guess.get("pieces", -1)), f.route.size())
	var cmd: Dictionary = f.command()
	assert_eq(str(cmd.get("type", "")), "track_batch", "one command")
	var res: CommandResult = _p.execute(cmd)
	assert_true(res.ok, "it builds: " + res.error)
	if not res.ok:
		return
	assert_true(r.track.is_circuit_complete(), "closed")
	for k: int in range(1, 7):
		assert_true(r.track.segments[k].flags & TrackSegment.FLAG_LIFT != 0, "the chain on piece %d" % k)
	Fx.run_test(_p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)
	assert_eq(f.guess, _real(r, f.route.size()), "the guess is the test")


## The same finish however the work is sliced: one node a step, a few, the
## track tool's step, or all at once.
func test_the_same_finish_however_it_is_sliced() -> void:
	for boxed: bool in [false, true]:
		var r: Ride = _boxed_in(false) if boxed else _bare_hill()
		assert_not_null(r, "built")
		if r == null:
			return
		var whole: TrackFinisher = _finish(r, 1000000)
		for budget: int in [1, 3, TrackFinisher.STEP, 37]:
			var f: TrackFinisher = TrackFinisher.new(_p, r.id)
			var steps: int = 0
			while not f.step(budget):
				steps += 1
			assert_eq(f.route, whole.route, "the route, %d a step" % budget)
			assert_eq(f.take_off, whole.take_off, "what comes off, %d a step" % budget)
			assert_eq(f.lifted, whole.lifted, "the chain, %d a step" % budget)
			assert_eq(f.guess, whole.guess, "the guess, %d a step" % budget)
			assert_eq(f.nodes, whole.nodes, "the work, %d a step" % budget)
			assert_eq(f.trace, whole.trace, "every part, %d a step" % budget)
			assert_true(budget >= 1000 or steps > 1, "sliced")


## The same after a brake run (TrackFinisher.BRAKE_RUN_LOOK), on two of the
## beginner coasters of tests/track/beginner_eval.gd. Ride 179, a trapdoor
## coaster: no way home from the end of its run, and the closing from there
## stops at its limit to the node, all at once as at the track tool's step.
## Ride 151, a bobsled: the closing after its run starts with the last look.
## A step of 1 or 3 nodes never goes past the limit, and the bare hill and
## the boxed in end above slice every other part of a finish that finely, so
## those sizes add nothing here.
func test_the_same_finish_after_a_brake_run_however_it_is_sliced() -> void:
	for spec: Array in [[179, "trapdoor_coaster", [TrackFinisher.STEP, 37]], [151, "bobsled_coaster", [TrackFinisher.STEP]]]:
		var made: Dictionary = Beginner.make(int(spec[0]), str(spec[1]))
		assert_true(made.has("ride"), "%d built: %s" % [int(spec[0]), made])
		if not made.has("ride"):
			return
		_p = made["park"]
		var r: Ride = made["ride"]
		var whole: TrackFinisher = _finish(r, 1000000)
		assert_true(" | ".join(whole.trace).contains("brake run of"), "%d: a brake run is tried" % int(spec[0]))
		for budget: int in spec[2]:
			var f: TrackFinisher = _finish(r, budget)
			assert_eq(f.route, whole.route, "%d: the route, %d a step" % [int(spec[0]), budget])
			assert_eq(f.take_off, whole.take_off, "%d: what comes off, %d a step" % [int(spec[0]), budget])
			assert_eq(f.lifted, whole.lifted, "%d: the chain, %d a step" % [int(spec[0]), budget])
			assert_eq(f.guess, whole.guess, "%d: the guess, %d a step" % [int(spec[0]), budget])
			assert_eq(f.nodes, whole.nodes, "%d: the work, %d a step" % [int(spec[0]), budget])
			assert_eq(f.trace, whole.trace, "%d: every part, %d a step" % [int(spec[0]), budget])


## A boxed in end: the finish takes off the player's last pieces, as few as
## it must. With one piece fewer off, the closing search finds no way. The
## climb has no chain, so the batch also puts the chain on, then takes the
## pieces off and builds the way home, as one command. Its one undo gives
## back every piece as it was, with its modifier and cost, and every cent.
func test_pieces_come_off_only_as_needed_and_one_undo_puts_all_back() -> void:
	var r: Ride = _boxed_in(false)
	assert_not_null(r, "built")
	if r == null:
		return
	var plain: TrackCloser = TrackCloser.new(_p, r.id)
	assert_true(plain.run_all().is_empty(), "no way home from the end as it is: " + plain.why)
	var f: TrackFinisher = _finish(r)
	assert_false(f.route.is_empty(), "a way home: " + f.why)
	assert_true(f.take_off >= 1, "pieces come off")
	assert_true(f.take_off < r.track.front_count, "not all of them")
	assert_eq(f.lifted, PackedInt32Array([1, 2]), "the chain on the climb")
	assert_true(bool(f.guess.get("passes", false)), "it passes: %s" % f.guess)
	# One piece fewer off, and the search finds nothing.
	var fewer: TrackRide = TrackFinisher._copy(r.track)
	for i: int in f.take_off - 1:
		fewer.remove_last(true)
	var short: TrackCloser = TrackCloser.new(_p, r.id, true, false, fewer)
	assert_true(short.run_all().is_empty(), "with %d off there is no way: %s" % [f.take_off - 1, short.why])
	var before: Array = _shape(r)
	var cash: int = _p.finance.cash
	var paid: int = r.paid
	var res: CommandResult = _p.execute(f.command())
	assert_true(res.ok, "it builds: " + res.error)
	if not res.ok:
		return
	assert_true(r.track.is_circuit_complete(), "closed")
	assert_true(r.track.segments[1].flags & TrackSegment.FLAG_LIFT != 0, "the chain is on")
	Fx.run_test(_p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)
	assert_eq(f.guess, _real(r, f.route.size()), "the guess is the test")
	assert_eq(res.inverse.size(), 1, "one undo")
	var back: CommandResult = _p.execute(res.inverse[0])
	assert_true(back.ok, "the undo: " + back.error)
	assert_eq(_shape(r), before, "every piece back as it was")
	assert_eq(_p.finance.cash, cash, "every cent back")
	assert_eq(r.paid, paid, "and what the ride cost")


## Never the station: a lone station whose open end faces the map's edge has
## no way home, and nothing of the player's to take off. A station with a
## tree right behind it, where the way home must end, has none either,
## whatever comes off. Both say why, with no command.
func test_the_station_never_comes_off() -> void:
	_p = Fx.park()
	var edge: int = Fx.start(_p, 20, 5, 0, 0)
	assert_true(edge > 0, "the station")
	var f: TrackFinisher = _finish(_p.rides.ride(edge))
	assert_true(f.route.is_empty(), "no way home")
	assert_eq(f.why, "front")
	assert_eq(f.take_off, 0)
	assert_true(f.command().is_empty(), "no command")
	var id: int = Fx.start(_p, 40, 30, 0, 0)
	assert_eq(Fx.build(_p, id, 0, 0, 0), "straight")
	assert_eq(Fx.build(_p, id, 0, 0, 0), "straight")
	_p.world.add_scenery("tree_maple", Vector2i(40, 31), 1, 0, 0, 8, 0, 0, 0, true)
	var g: TrackFinisher = _finish(_p.rides.ride(id))
	assert_true(g.route.is_empty(), "no way home")
	assert_eq(g.why, "station")
	assert_true(g.command().is_empty(), "no command")
	assert_eq(_p.rides.ride(id).track.front_count, 2, "nothing taken off")


## A train that cannot get over an element the player built: a 7 m chain
## hill gives sqrt(2 x 9.81 x 7) = 11.7 m/s at its foot, at best, and a
## medium loop needs far more to get round (TrackCatalog: 5 tiles long and
## about 12 m tall: 2 x 9.81 x 12 = 235 > 11.7^2 = 137). No chain mends it,
## since the hill has the chain all the way. So the loop and everything
## after it come off at once, and the way home starts where the drop ends.
func test_an_element_no_train_gets_over_comes_off() -> void:
	_p = Fx.park()
	var ids: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_m1", "slope_m1_0", "straight", "loop_medium_r", "straight", "straight"]
	var r: Ride = Fx.layout(_p, 10, 30, 0, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	assert_eq(TrackCloser.walled(_p, r), "stall", "no train gets round the loop")
	var f: TrackFinisher = _finish(r)
	assert_false(f.route.is_empty(), "a way home: " + f.why)
	assert_eq(f.take_off, 3, "the loop and the two straights after it")
	assert_true(bool(f.guess.get("passes", false)), "it passes: %s" % f.guess)
	var res: CommandResult = _p.execute(f.command())
	assert_true(res.ok, "it builds: " + res.error)
	if not res.ok:
		return
	Fx.run_test(_p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)
	assert_eq(f.guess, _real(r, f.route.size()), "the guess is the test")


## The way home stays on the park's land and off its paths: the park owns a
## 26 by 26 tile square around the coaster, and a path runs across the
## land just east of the hill. The command passes the park's own checks,
## every new piece stands on owned land, and none stands on the path at
## its height.
func test_the_way_home_keeps_to_the_land_and_off_the_paths() -> void:
	var r: Ride = _bare_hill()
	assert_not_null(r, "built")
	if r == null:
		return
	_p.world.set_owned_rect(Rect2i(0, 0, 64, 64), false)
	_p.world.set_owned_rect(Rect2i(4, 20, 26, 26), true)
	var path: Array[Vector2i] = []
	for y: int in range(20, 46):
		var tile: Vector2i = Vector2i(27, y)
		_p.world.add_path(tile, 0, -1, PathNode.KIND_PATH, "paved")
		path.append(tile)
	var count: int = r.track.segments.size()
	var f: TrackFinisher = _finish(r)
	assert_false(f.route.is_empty(), "a way home: " + f.why)
	assert_true(bool(f.guess.get("passes", false)), "it passes: %s" % f.guess)
	var cmd: Dictionary = f.command()
	assert_true(_p.check(cmd).ok, "the park takes it: " + _p.check(cmd).error)
	assert_true(_p.execute(cmd).ok, "built")
	assert_true(r.track.is_circuit_complete(), "closed")
	for i: int in range(count - f.take_off, r.track.segments.size()):
		for box: Array in r.track.segments[i].boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			assert_true(_p.world.is_owned(tile), "piece %d on owned land at %s" % [i, tile])
			assert_false(path.has(tile) and int(box[2]) < 4, "piece %d not on the path at %s" % [i, tile])


## The ghost and the words of a finish: TrackBuilder.preview_finish draws
## the pieces the finish builds where they will stand once its pieces come
## off, and changes nothing. adds names what goes in besides track: the
## chain, numbered as the player sees the pieces (segment index + 1), and
## the brakes and pieces off.
func test_the_ghost_of_a_finish_and_what_it_adds() -> void:
	var r: Ride = _boxed_in(false)
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = _finish(r)
	assert_false(f.route.is_empty(), "a way home: " + f.why)
	var before: Array = _shape(r)
	var ghost: Array[TrackSegment] = TrackBuilder.preview_finish(_p, f.command())
	assert_eq(ghost.size(), f.route.size(), "a ghost piece for each piece built")
	assert_eq(_shape(r), before, "the track is as it was")
	var cut: TrackRide = TrackFinisher._copy(r.track)
	for i: int in f.take_off:
		cut.remove_last(true)
	if not ghost.is_empty():
		assert_eq(ghost[0].tile_in, cut.end_state(true)["tile"] as Vector2i, "the ghost starts where the cut track ends")
		assert_eq(ghost[0].piece, f.route[0].get_slice(":", 0), "with the first piece of the way")
	var chain: PackedInt32Array = PackedInt32Array()
	for k: int in f.lifted:
		chain.append(k + 1)
	var brakes: int = 0
	for i: int in f.route.size():
		if f.route[i].ends_with(":lift"):
			chain.append(cut.front_count + 2 + i)
		elif f.route[i].ends_with(":brake"):
			brakes += 1
	assert_eq(f.adds.get("chain", PackedInt32Array()), chain, "the chain, by the pieces' numbers")
	assert_eq(int(f.adds.get("brakes", -1)), brakes, "the brakes")
	assert_eq(int(f.adds.get("off", -1)), f.take_off, "the pieces off")
	assert_eq(float(f.adds.get("launch", -1.0)), 0.0, "the launch as it is")
	assert_true(TrackBuilder.preview_finish(_p, {"type": "track_build"}).is_empty(), "only a batch")


## Simple draws its way home as a person would: from four straights out of
## a station on open ground, heading away from it, it goes round in one
## direction, with no zigzag and no hill, on level track.
func test_simple_draws_its_way_home() -> void:
	_p = Fx.park()
	var r: Ride = Fx.layout(_p, 20, 30, 0, Fx.times("straight", 4), false)
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = _finish(r)
	assert_false(f.route.is_empty(), "a way home: " + f.why)
	var turns: Vector4i = TrackFinisher.shape_of(f.route)
	assert_eq(turns.x, 4, "four curves round")
	assert_eq(turns.y, 0, "all one way")
	assert_eq(turns.w, 0, "no hill")
	assert_true(bool(f.guess.get("passes", false)), "it passes: %s" % f.guess)


## Simple, Gentle and Wild exist: the screen offers the choice.
func test_simple_gentle_and_wild_are_ready() -> void:
	var ready: Array[int] = TrackFinisher.styles_ready()
	assert_eq(ready.size(), 3, "three styles")
	assert_eq(ready[0], TrackFinisher.Style.SIMPLE, "Simple first, the default")
	assert_eq(ready[1], TrackFinisher.Style.GENTLE, "then Gentle")
	assert_eq(ready[2], TrackFinisher.Style.WILD, "then Wild")


## A trim brake of a way home keeps the speed its item names
## ("straight:brake:85" is 8.5 m/s, held to 1 m/s at least); every other
## brake gets the way home's speeds, as before: the run that ends at the
## station 3 m/s (TrackBuilder.CLOSE_FINAL_BRAKE), any other 6 m/s
## (CLOSE_BRAKE_SPEED). The command builds them so.
func test_a_trim_brake_keeps_its_own_speed() -> void:
	var r: Ride = _bare_hill()
	assert_not_null(r, "built")
	if r == null:
		return
	var way: PackedStringArray = PackedStringArray(["straight:brake:85", "straight:brake", "curve_small_r", "straight:brake", "straight:brake"])
	assert_eq(Array(TrackBuilder.route_brakes(r.track, way)), [85, 60, 0, 30, 30], "the trim, a brake on the way, the curve, the run home")
	assert_eq(TrackBuilder.trim_of("straight:brake:5"), 10, "held to 1 m/s")
	assert_eq(TrackBuilder.trim_of("straight:brake"), -1, "no speed named")
	assert_eq(TrackBuilder.trim_of("straight"), -1, "no brake")
	var builds: Array = TrackBuilder.route_command(_p, r.id, way)["commands"]
	assert_eq(int((builds[0] as Dictionary)["brake_speed"]), 85, "the command keeps the trim's speed")
	assert_eq(int((builds[4] as Dictionary)["brake_speed"]), 30, "and the run home's")


## A trim on one of the player's own pieces is on the finished copy at its
## speed, and the ride's own track is left as it was.
func test_the_finished_copy_has_the_trims() -> void:
	var r: Ride = _bare_hill()
	assert_not_null(r, "built")
	if r == null:
		return
	var n: int = r.track.front_count
	var copy: TrackRide = TrackFinisher.finished_copy(r.track, PackedInt32Array(), PackedStringArray(), 0, PackedInt32Array([n]), PackedInt32Array([55]))
	assert_true(copy.segments[n].flags & TrackSegment.FLAG_BRAKE != 0, "a brake on the copy")
	assert_eq(copy.segments[n].brake_speed, 55, "at its speed")
	assert_eq(r.track.segments[n].flags & TrackSegment.FLAG_BRAKE, 0, "none on the ride")


## The finish is calmed to the higher of the rest's own peaks and what any
## way home may push (TrackFinisher.FREE), with FORCE_ROOM to spare:
## sideways max(0.2, 0.6) + 0.05, into the seat max(1.3, 1.8) + 0.05, and
## at the least min(0.8, 0.2) - 0.05. Roughness counts only what goes past,
## sideways times 1.5 as the ratings count it: (1.65 - 0.65) x 1.5 = 1.5.
func test_the_calm_limits() -> void:
	var own: Vector3 = Vector3(0.2, 1.3, 0.8)
	var lim: Vector3 = TrackFinisher.calm_limits(own)
	assert_near(lim.x, 0.65, 0.001, "sideways")
	assert_near(lim.y, 1.85, 0.001, "into the seat")
	assert_near(lim.z, 0.15, 0.001, "at the least")
	assert_near(TrackFinisher.roughness({"own": own, "added": Vector3(0.6, 1.8, 0.3)}), 0.0, 0.001, "inside")
	assert_near(TrackFinisher.roughness({"own": own, "added": Vector3(1.65, 1.8, 0.3)}), 1.5, 0.001, "past sideways")


## The finisher calms its own way to the limits the closer draws a calm way
## home by, so the two agree on what calm is.
func test_the_finish_and_the_closer_agree_on_calm() -> void:
	assert_eq(TrackFinisher.FREE, TrackCloser.CALM_FREE, "what any way home may push")
	assert_near(TrackFinisher.FORCE_ROOM, TrackCloser.CALM_ROOM, 0.0001, "the room past it")


## A planning copy that keeps guess()'s memo forgets it on refresh() (review
## R9-L1). The copy has no version of its own to tell a change by. Without
## the chain the train stalls on the bare hill; with the chain put on the
## copy's climb and refresh() called, the next guess walks afresh and gets
## the train over the top.
func test_a_memo_copy_forgets_its_memo_on_refresh() -> void:
	var r: Ride = _bare_hill()
	assert_not_null(r, "built")
	if r == null:
		return
	var copy: TrackRide = r.track.plan_copy()
	copy.guess_memo = true
	assert_true(bool(copy.guess()["stalls"]), "no chain: it stalls")
	for i: int in range(1, BARE_HILL.size() + 1):
		var seg: TrackSegment = copy.segments[i].copy()
		seg.flags |= TrackSegment.FLAG_LIFT
		copy.segments[i] = seg
	copy.refresh()
	assert_false(bool(copy.guess()["stalls"]), "with the chain it gets over")
	assert_eq(r.track.segments[1].flags & TrackSegment.FLAG_LIFT, 0, "the ride itself has no chain")


## Where the park allows building under the ground, Simple's way home stays
## above it when a way there exists (Bart's pictures, 2026-12-28: a way that
## dipped into a tunnel on flat land). Here the ground is 12 m up, so there
## is room below it, and the bare hill ends 13 m above the station's level:
## the way comes down to that level and stays there. adds says how many of
## its pieces go into the ground: none.
func test_simple_stays_above_the_ground() -> void:
	_p = Fx.park(64, 12)
	_p.world.underground = true
	var ids: Array = BARE_HILL.duplicate()
	ids.append_array(["straight", "straight"])
	var r: Ride = Fx.layout(_p, 10, 30, 12, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = _finish(r)
	assert_false(f.route.is_empty(), "a way home")
	assert_eq(int(f.adds.get("under", -1)), 0, "no piece in the ground")
	var under: int = 0
	for seg: TrackSegment in TrackBuilder.preview_finish(_p, f.command()):
		for box: Array in seg.boxes:
			if Underground.box_state(_p.world, box) != Underground.SURFACE:
				under += 1
				break
	assert_eq(under, 0, "as the ground says")


## adds["under"] counts the pieces of the way home that go into the ground
## (TrackCloser.in_ground), as the ghost of the finish shows them: here a way
## from a station on ground 12 m up runs 9 m down into it, where the park
## allows building under the ground. It is worked out before the finish is
## done, so it must not wait for command().
func test_adds_counts_the_pieces_in_the_ground() -> void:
	_p = Fx.park(64, 12)
	_p.world.underground = true
	var r: Ride = Fx.layout(_p, 10, 30, 12, ["straight", "straight"], false)
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = TrackFinisher.new(_p, r.id)
	f._way = PackedStringArray(["slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight"])
	f._take({"passes": false, "excitement": -1, "intensity": -1, "nausea": -1, "suits": -1, "pieces": 6})
	assert_false(f.done, "what it adds comes in a step of its own")
	f.step()
	assert_true(f.done, "taken")
	var under: int = 0
	for seg: TrackSegment in TrackBuilder.preview_finish(_p, f.command()):
		if TrackCloser.in_ground(_p.world, seg):
			under += 1
	assert_true(under >= 3, "the way goes into the ground: %d pieces" % under)
	assert_eq(int(f.adds.get("under", -1)), under, "adds counts them")


## Where no way home passes its test, the first one whose test failed is
## offered with what failed (_fault), so the card says before Build that it
## will not pass, and why (ToolText.finish_fail_words).
func test_the_offer_that_fails_its_test_says_what_failed() -> void:
	_p = Fx.park(64, 12)
	var r: Ride = Fx.layout(_p, 10, 30, 12, ["straight", "straight"], false)
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = TrackFinisher.new(_p, r.id)
	var way: PackedStringArray = PackedStringArray(["slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight"])
	f._fallback = {"k": 0, "way": way, "chain": PackedInt32Array(), "launch": 0, "fail": "overrun"}
	f._give_up()
	f.step()
	assert_true(f.done, "offered")
	assert_eq(f.route, way, "the way that failed")
	assert_false(bool(f.guess.get("passes", true)), "it does not pass")
	assert_eq(str(f.guess.get("fail", "")), "overrun", "what failed")
	assert_eq(ToolText.finish_line2(f.take_off, f.guess, true), "Will not pass: the train comes in too fast.")


## A lead (with_lead) goes on a copy of the track at its front end, its trim
## brakes at their own speeds, and leaves the track as it was.
func test_a_lead_goes_on_a_copy_with_its_trims() -> void:
	var r: Ride = _bare_hill()
	assert_not_null(r, "built")
	if r == null:
		return
	var before: Array = _shape(r)
	var n: int = r.track.front_count
	var t: TrackRide = TrackFinisher.with_lead(r.track, PackedStringArray(["straight:brake:52", "straight:brake:52", "straight"]))
	assert_eq(t.front_count, n + 3, "three pieces on")
	for k: int in [n + 1, n + 2]:
		assert_true(t.segments[k].flags & TrackSegment.FLAG_BRAKE != 0, "piece %d brakes" % k)
		assert_eq(t.segments[k].brake_speed, 52, "piece %d at 5.2 m/s" % k)
	assert_eq(t.segments[n + 3].flags & TrackSegment.FLAG_BRAKE, 0, "a plain straight last")
	assert_eq(_shape(r), before, "the track as it was")
