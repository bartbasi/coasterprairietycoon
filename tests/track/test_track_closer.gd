# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Close circuit as a first-time player meets it (TrackCloser): the way home
## is judged by the real walk of the train, prefers gentle ways, uses trim
## brakes and the chain only where the train needs them, and runs a slice at
## a time with the same result however it is sliced (UX 4.16, DESIGN 10.8).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

## The lead's case (2026-12-24), on Clover Meadow: the station at (32, 35)
## facing north, a lift up the long slopes, a banked turn back at the top,
## and the start of the drop.
const CLOVER: PackedStringArray = ["straight", "slope_0_1_long:lift", "slope_1_1:lift", "slope_1_1:lift",
	"slope_1_0_long:lift", "bank_0_r1", "curve_large_r_b1", "curve_large_r_b1", "bank_r1_0", "slope_0_m1_long",
	"slope_m1_m1", "slope_m1_m1"]

var _p: Park = null


## Builds the Clover case in _p; with trim, the drop runs out level and a
## trim brake at 6 m/s follows. Returns the ride, or null.
func _clover(trim: bool) -> Ride:
	var lib: DefLibrary = Fx.library()
	_p = Park.new(lib, 11)
	_p.scenario.start(_p, lib.scenarios["clover_meadow_slice"])
	_p.finance.add(_p, "L01", 100000000)
	var at: Vector2i = Vector2i(32, 35)
	var z: int = 0
	for i: int in 6:
		z = maxi(z, _p.world.tile_top(at + World.DIRS[0] * i))
	var res: CommandResult = _p.execute(TrackArea.track_start("looping_coaster", at.x, at.y, z, 0, 6))
	assert_true(res.ok, "station: " + res.error)
	if not res.ok:
		return null
	var id: int = int(res.data["id"])
	for item: String in CLOVER:
		var parts: PackedStringArray = item.split(":")
		var built: CommandResult = _p.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else ""))
		assert_true(built.ok, "%s: %s" % [item, built.error])
		if not built.ok:
			return null
	if trim:
		Fx.until_level(_p, id, 0, 0)
		assert_true(_p.execute(TrackArea.track_build(id, true, "straight", "brake", 60)).ok, "the trim brake")
	return _p.rides.ride(id)


## Builds the route, runs the test, and checks the train gets home and stops.
func _build_and_test(r: Ride, route: PackedStringArray) -> void:
	var close: Dictionary = TrackBuilder.route_command(_p, r.id, route)
	var check: CommandResult = _p.check(close)
	assert_true(check.ok, "the route can be built: " + check.error)
	if not check.ok:
		return
	assert_true(_p.execute(close).ok)
	assert_true(r.track.is_circuit_complete(), "closed")
	Fx.run_test(_p, r.id)
	print("    ", Fx.describe(r.track.measurements))
	print("    E %.2f I %.2f N %.2f, why %s" % [r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
	assert_eq(r.test_fail, "", "the test passes")
	assert_false(r.track.overran(), "it stops in the station")


## The station sits at 12 m and the drop stops at 18 m, heading south four
## tiles east of the platform's end, at about 11.8 m/s. The way home loses
## 6 m and turns half way round, and the park's land stops at row 41.
## Before, the shortest way took a hump and a small curve at about 15.5 m/s:
## 15.5^2 x 0.211 / 9.81 = 5.2 g sideways, intensity 15. At the foot of a
## straight 6 m drop the train runs at sqrt(11.8^2 + 2 x 9.81 x 6) = 16 m/s
## less friction, and there is no room for a turn of banked large curves
## (each is 5 by 5 tiles) between the drop and the edge of the land. So the
## way home brakes to 6 m/s (CLOSE_BRAKE_SPEED) after the drop and turns
## there: a small curve at 7 m/s pushes 7^2 x 0.211 / 9.81 = 1.05 g, a
## medium one 7^2 x 0.127 / 9.81 = 0.63 g. Guests ride it: no warning of
## forces, intensity under the looping coaster's usual 7.
func test_the_clover_case_closes_with_a_ride_guests_take() -> void:
	var r: Ride = _clover(false)
	if r == null:
		return
	var closer: TrackCloser = TrackCloser.new(_p, r.id)
	var route: PackedStringArray = closer.run_all()
	print("    %s: %s" % [closer.how, " ".join(route)])
	print("    ", " | ".join(closer.trace))
	assert_false(route.is_empty(), "a way home")
	assert_true(" ".join(route).contains(":brake"), "it brakes before the turns")
	_build_and_test(r, route)
	var m: RideMeasurements = r.track.measurements
	assert_not_null(m, "measured")
	if m == null:
		return
	assert_true(m.g_lateral <= 1.4, "no sideways warning: %.2f g" % m.g_lateral)
	assert_true(r.intensity <= 700, "intensity %.2f, at most 7" % (r.intensity / 100.0))
	for line: String in r.why:
		assert_false(line.contains("Lateral") or line.contains("Vertical forces"), line)


## The same with a trim brake at the end of the drop, as a player might add:
## the train leaves it at 6 m/s, level, 15 m up, and the station is 3 m
## lower. Flat to flat a gentle drop is at least 5 m (slope_0_m1 2 m and
## slope_m1_0 3 m), and the ground is at 12 m all round, so the way home
## must climb first: 5 m up (3 + 2) and 8 m down (2 + 6), or the like. A
## climb of 5 m wants v^2 = 2 x 9.81 x 5 = 98, so 9.9 m/s, and the train
## has 6 m/s: before, it rolled back. Now the climb goes on the chain (4.5
## m/s), and the train gets home and stops.
func test_after_a_trim_brake_the_climb_home_goes_on_the_chain() -> void:
	var r: Ride = _clover(true)
	if r == null:
		return
	var closer: TrackCloser = TrackCloser.new(_p, r.id)
	var route: PackedStringArray = closer.run_all()
	print("    %s: %s" % [closer.how, " ".join(route)])
	print("    ", " | ".join(closer.trace))
	assert_false(route.is_empty(), "a way home")
	assert_true(" ".join(route).contains(":lift"), "the climb is on the chain")
	_build_and_test(r, route)


## However the work is sliced, the same track gives the same way home: every
## budget counts nodes, never time. And a step looks at no more nodes than
## it is given, so the track tool can spread the search over frames.
func test_the_same_route_however_the_search_is_sliced() -> void:
	var r: Ride = _clover(false)
	if r == null:
		return
	var whole: TrackCloser = TrackCloser.new(_p, r.id)
	var route: PackedStringArray = whole.run_all()
	assert_false(route.is_empty(), "a way home")
	for size: int in [1, TrackCloser.STEP, 37]:
		var sliced: TrackCloser = TrackCloser.new(_p, r.id)
		var steps: int = 0
		var most: int = 0
		var before: int = 0
		while not sliced.step(size) and steps < 200000:
			steps += 1
			most = maxi(most, sliced.nodes - before)
			before = sliced.nodes
		assert_eq(sliced.route, route, "steps of %d" % size)
		assert_eq(sliced.how, whole.how, "steps of %d: the same choice" % size)
		assert_true(most <= size, "steps of %d look at %d nodes at most" % [size, most])
		assert_true(steps > 20, "steps of %d: spread over %d steps" % [size, steps])
	# close_circuit builds the same command.
	assert_eq(TrackBuilder.close_circuit(_p, r.id), TrackBuilder.route_command(_p, r.id, route))


## A place where no way home can exist says so in the first step: when no
## piece fits at the open end (here it faces the edge of the map), and when
## nothing can end at the station (a tree stands right behind it). A place
## with room at both ends goes on to search.
func test_a_walled_in_end_says_so_at_once() -> void:
	_p = Fx.park()
	var edge: int = Fx.start(_p, 20, 5, 0, 0)
	assert_true(edge > 0, "a station whose open end faces the map's edge")
	var front: TrackCloser = TrackCloser.new(_p, edge)
	assert_true(front.step(), "done in one step")
	assert_eq(front.why, "front")
	assert_eq(front.how, "none")
	assert_true(front.route.is_empty(), "no way home")
	assert_eq(front.nodes, 0, "no search")
	var id: int = Fx.start(_p, 40, 30, 0, 0)
	assert_true(id > 0, "a station in the open")
	assert_eq(Fx.build(_p, id, 0, 0, 0), "straight")
	assert_eq(Fx.build(_p, id, 0, 0, 0), "straight")
	var open: TrackCloser = TrackCloser.new(_p, id)
	open.step()
	assert_eq(open.why, "", "room at both ends")
	assert_false(open.finished, "it goes on to search")
	var behind: Vector2i = Vector2i(40, 31)
	_p.world.add_scenery("tree_maple", behind, 1, 0, 0, 8, 0, 0, 0, true)
	var station: TrackCloser = TrackCloser.new(_p, id)
	assert_true(station.step(), "done in one step")
	assert_eq(station.why, "station")
	assert_true(station.route.is_empty(), "no way home")
	assert_eq(station.trace, PackedStringArray(["walled at the station"]))
	assert_true(TrackBuilder.close_circuit(_p, id).is_empty(), "close_circuit finds nothing either")


## An end no train reaches as built. The hill climbs 3 + 4 x 2 + 2 = 13 m
## with no chain. The train leaves the platform at 2 m/s, the platform
## pushing while its rear is on it, so it gets about 1.2 m up (7.5 m into
## the first climb, where the rear leaves, plus 2^2 / (2 x 9.81) = 0.2 m) and
## stops on the climb, far short of the top. The one tap fix puts the chain
## on the hill. Close does not stop there: it judges the way home as if the
## hill had the chain (lifted), the ride it will be once the chain is on,
## and the walk on that copy gets the train home. Built as it is, the test
## fails on the hill; its repair puts the chain on, and the test passes.
## The same track with the chain from the start closes the same way.
func test_an_end_no_train_reaches_is_closed_as_if_the_climb_had_the_chain() -> void:
	_p = Fx.park()
	var climb: Array = ["slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0"]
	var ids: Array = climb.duplicate()
	ids.append_array(["straight", "straight"])
	var r: Ride = Fx.layout(_p, 10, 30, 0, ids, false)
	assert_not_null(r, "no chain")
	if r == null:
		return
	assert_eq(TrackCloser.walled(_p, r), "stall", "no train gets to the end")
	var stop: int = int(r.track.guess()["stall_at"])
	assert_true(stop >= 1 and stop <= climb.size(), "it stops on the hill: piece %d" % stop)
	var fix: Dictionary = TrackArea.stall_repair(_p, r.id)
	assert_eq(str(fix.get("label", "")), "Make this climb a lift")
	assert_eq(int(fix.get("pieces", 0)), climb.size(), "the whole hill")
	var chained: PackedInt32Array = PackedInt32Array()
	var copy: TrackRide = TrackCloser.lifted_copy(_p, r, chained)
	assert_not_null(copy, "the chain carries the train there")
	assert_eq(chained, PackedInt32Array([1, 2, 3, 4, 5, 6]), "the whole hill, as the fix")
	assert_eq(r.track.segments[1].flags, 0, "the real track keeps no chain")
	var c: TrackCloser = TrackCloser.new(_p, r.id)
	c.step()
	assert_eq(c.why, "", "no stall: the search goes on")
	assert_false(c.finished, "it goes on to search")
	var route: PackedStringArray = c.run_all()
	print("    %s: %s" % [c.how, " ".join(route)])
	print("    ", " | ".join(c.trace))
	assert_false(route.is_empty(), "a way home")
	assert_eq(c.lifted, chained, "the pieces it took the chain on")
	assert_true(c.how != "none", "a judged way")
	assert_eq(TrackBuilder.close_circuit(_p, r.id), TrackBuilder.route_command(_p, r.id, route), "close_circuit finds the same")
	# The same place in a park of its own, with the chain built on.
	var lifted: Array = []
	for id: String in climb:
		lifted.append(id + ":lift")
	lifted.append_array(["straight", "straight"])
	var p2: Park = Fx.park()
	var r2: Ride = Fx.layout(p2, 10, 30, 0, lifted, false)
	assert_not_null(r2, "with the chain")
	if r2 == null:
		return
	var c2: TrackCloser = TrackCloser.new(p2, r2.id)
	c2.step()
	assert_eq(c2.why, "", "the train gets there")
	assert_eq(c2.lifted, PackedInt32Array(), "nothing to take the chain on")
	assert_false(c2.finished, "it goes on to search")
	var route2: PackedStringArray = c2.run_all()
	assert_eq(route2, route, "the same way home as with the chain taken on")
	assert_eq(c2.how, c.how)
	# Built as it is, the test fails on the hill; its repair is the chain.
	assert_true(_p.execute(TrackBuilder.route_command(_p, r.id, route)).ok, "the way home builds")
	assert_true(r.track.is_circuit_complete())
	Fx.run_test(_p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain yet")
	var repair: Dictionary = TrackArea.repair(_p, r.id)
	assert_eq(str(repair.get("label", "")), "Make this climb a lift")
	if repair.is_empty():
		return
	assert_true(_p.execute(repair["command"]).ok, "the repair")
	Fx.run_test(_p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, r.test_fail)


## A stall no chain mends: a type with no chain lift. Close says so in the
## first step, with no search, and the track tool runs the plain search.
func test_an_end_no_train_reaches_and_no_chain_mends_says_so_at_once() -> void:
	_p = Fx.park()
	var r: Ride = Fx.layout(_p, 10, 30, 0, ["slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "straight"], false, true, "storm_launch")
	assert_not_null(r, "a launched type, no launch")
	if r == null:
		return
	var chained: PackedInt32Array = PackedInt32Array()
	assert_null(TrackCloser.lifted_copy(_p, r, chained), "no chain on this type")
	var c: TrackCloser = TrackCloser.new(_p, r.id)
	assert_true(c.step(), "done in one step")
	assert_eq(c.why, "stall")
	assert_eq(c.how, "none")
	assert_true(c.route.is_empty(), "no way home")
	assert_eq(c.nodes, 0, "no search")
	assert_eq(c.lifted, PackedInt32Array())
	assert_true(TrackBuilder.close_circuit(_p, r.id).is_empty(), "close_circuit finds nothing either")


## What a first-timer builds on Clover Meadow: up on the chain, the chain off
## for the long piece that levels out, a banked turn and the start of the
## drop. The rear of the train left the chain before the train was over the
## top, so it stopped with its front in the turn, and Close offered to carry
## the lift over the top first. Now the lift's drive carries the train on
## over the piece that levels out and the banked turn (DESIGN 9.14): the
## train gets to the end, there is nothing to repair, and Close finds a way
## home at once.
func test_a_lift_short_of_the_crest_is_carried_over_before_close() -> void:
	var lib: DefLibrary = Fx.library()
	_p = Park.new(lib, 7)
	_p.scenario.start(_p, lib.scenarios["clover_meadow_slice"])
	_p.finance.add(_p, "L01", 100000000)
	var at: Vector2i = Vector2i(32, 35)
	var st: CommandResult = _p.execute(TrackArea.track_start("looping_coaster", at.x, at.y, _p.world.tile_top(at), 0, 6))
	assert_true(st.ok, st.error)
	if not st.ok:
		return
	var id: int = int(st.data["id"])
	for item: String in ["straight", "slope_0_1_long:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0_long", "bank_0_r1",
			"curve_large_r_b1", "curve_large_r_b1", "bank_r1_0", "slope_0_m1_long", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"]:
		var parts: PackedStringArray = item.split(":")
		assert_true(_p.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "")).ok, item)
	var r: Ride = _p.rides.ride(id)
	assert_eq(r.track.lift_driven(), PackedInt32Array([5, 6, 7, 8, 9]), "the drive takes the piece that levels out and the turn")
	assert_eq(TrackCloser.walled(_p, r), "", "the train gets to the end")
	assert_true(TrackArea.stall_repair(_p, id).is_empty(), "nothing to repair")
	assert_false(TrackBuilder.close_circuit(_p, id).is_empty(), "Close finds a way home")


## A shuttle never closes: its two ends climb away from the station and it
## is finished with TrackArea.track_finish. The closing search says so at
## once and finds nothing, as close_circuit always has, so the track tool's
## search (a TrackCloser a slice at a time) can never build a twin spike
## into a circuit that will not run. The play-through found that one
## (tests/track/close_play.gd).
func test_a_shuttle_is_never_closed() -> void:
	_p = Fx.park()
	var r: Ride = Fx.layout(_p, 20, 30, 0, ["straight", "straight", "curve_medium_r", "curve_medium_r", "straight"], false, true, "twin_spike")
	assert_not_null(r, "a twin spike")
	if r == null:
		return
	assert_true(r.track.shuttle(), "it runs as a shuttle")
	assert_eq(TrackCloser.walled(_p, r), "shuttle")
	var c: TrackCloser = TrackCloser.new(_p, r.id)
	assert_true(c.finished, "done before any step")
	assert_eq(c.why, "shuttle")
	assert_true(c.run_all().is_empty(), "no way home")
	assert_eq(c.nodes, 0, "no search")
	assert_true(TrackBuilder.close_circuit(_p, r.id).is_empty(), "close_circuit finds nothing either")
	assert_true(TrackCloser.new(_p, r.id, false).run_all().is_empty(), "nor the plain search")


## An end at the type's height limit that still climbs has no first piece:
## the search keeps the whole track within the limit from its first piece,
## so walled says "front" at once and the builder says to take a piece off.
## The junior coaster may reach 16 m. Up from the station at 0 m:
## slope_0_1 climbs 3 m, each slope_1_1 2 m. After five of them the end is
## at 13 m and slope_1_0 levels it out at 15 m, under the limit. After six
## it is at 15 m, and every piece from a gentle climb goes at least 2 m
## higher: 17 m is over 16. The play-through found that one too
## (tests/track/close_play.gd): Close said "Turn toward the station first".
func test_an_end_at_the_height_limit_still_climbing_is_walled() -> void:
	_p = Fx.park()
	var ids: Array = ["slope_0_1:lift"]
	for i: int in 5:
		ids.append("slope_1_1:lift")
	var under: Ride = Fx.layout(_p, 10, 20, 0, ids, false, true, "junior_coaster")
	assert_not_null(under, "five gentle climbs")
	if under == null:
		return
	assert_eq([int(under.track.end_state(true)["z"]), int(under.track.end_state(true)["slope"])], [13, 1])
	assert_ne(TrackCloser.walled(_p, under), "front", "13 m: slope_1_0 levels out at 15 m")
	ids.append("slope_1_1:lift")
	var at: Ride = Fx.layout(_p, 10, 40, 0, ids, false, true, "junior_coaster")
	assert_not_null(at, "six gentle climbs")
	if at == null:
		return
	assert_eq([int(at.track.end_state(true)["z"]), int(at.track.end_state(true)["slope"])], [15, 1])
	assert_eq(TrackCloser.walled(_p, at), "front")
	var c: TrackCloser = TrackCloser.new(_p, at.id)
	assert_true(c.run_all().is_empty(), "no way home")
	assert_eq(c.why, "front")
	assert_eq(c.nodes, 0, "no search")


## A case from the play-through (tests/track/close_play.gd, spinning
## coaster, seed 7): the station faces west from (50, 48), a lift up to 9 m,
## two s-bends and a lean to the left, so the end is 23 tiles west of the
## station, 9 m up and heading away. A way home has to turn round, come back
## past the station on the other side and turn in from the east. Before the
## lift's drive, the cars crawled along the level top and every search but
## the last look (TrackCloser.FAR) ran out. Now the drive keeps them at the
## lift's 3 m/s over the s-bends (DESIGN 10.1) and the searches before it
## find a way of up to 20 pieces, which builds and closes the circuit. The
## last look is still proven by the next test, from high up.
func test_a_way_home_from_far_out_heading_away() -> void:
	_p = Fx.park(96)
	var r: Ride = null
	var id: int = Fx.start(_p, 50, 48, 0, 3, 6, "spinning_coaster")
	assert_true(id > 0, "the station")
	if id == 0:
		return
	r = Fx.layout_more(_p, _p.rides.ride(id), ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "sbend_r", "straight", "straight",
		"sbend_r", "bank_0_l1"])
	assert_not_null(r, "the track")
	if r == null:
		return
	var e: Dictionary = r.track.end_state(true)
	assert_eq([e["tile"], int(e["z"]), int(e["dir"]), int(e["bank"])], [Vector2i(28, 46), 9, 3, -1], "the end, heading away")
	var c: TrackCloser = TrackCloser.new(_p, id)
	var route: PackedStringArray = c.run_all()
	print("    %s: %s | %s" % [c.how, " ".join(route), " ; ".join(c.trace)])
	assert_false(route.is_empty(), "a way home")
	assert_true(route.size() <= TrackBuilder.CLOSE_MAX_PIECES + TrackCloser.TAIL_MAX, "up to 20 pieces, and brakes in line with the station: %d" % route.size())
	assert_true(_p.execute(TrackBuilder.route_command(_p, id, route)).ok, "it builds")
	assert_true(r.track.is_circuit_complete(), "the circuit is closed")


## From the far side of the largest map. The station faces east near the
## west edge, at (6, 60), 12 m up on flat ground, and 80 straights run on
## from it: the end is at (92, 60), 86 tiles from where the way home must
## end, heading away. A straight goes one tile and a large curve about three
## to the side and three on (its next tile), so the shortest way home is
## some 26 pieces of curves. The plain searches stop at 20 pieces
## (TrackBuilder.CLOSE_MAX_PIECES) and the gentle ones, which may go to 30
## (WAY_PIECES), run out of nodes first: before, none found a way and Close
## said it was too far. Now the last look may take as many pieces as its
## guide counts and FAR_SLACK more, up to FAR_MAX_PIECES (Search.stretch),
## and finds one (on the bench, tests/track/close_far_bench.gd, 26 pieces in
## 40 nodes of its own), which builds and closes the circuit.
func test_from_the_far_side_of_the_largest_map_the_last_look_goes_further() -> void:
	_p = Fx.park(World.MAX_SIZE, 12)
	var id: int = Fx.start(_p, 6, 60, 12, 1, 6)
	assert_true(id > 0, "the station")
	if id == 0:
		return
	var r: Ride = Fx.layout_more(_p, _p.rides.ride(id), Fx.times("straight", 80))
	assert_not_null(r, "the track")
	if r == null:
		return
	var e: Dictionary = r.track.end_state(true)
	assert_eq([e["tile"], int(e["z"]), int(e["dir"])], [Vector2i(92, 60), 12, 1], "the end, far off, heading away")
	var c: TrackCloser = TrackCloser.new(_p, id)
	var route: PackedStringArray = c.run_all()
	print("    %s, %d pieces, %d nodes | %s" % [c.how, route.size(), c.nodes, " ; ".join(c.trace)])
	assert_false(route.is_empty(), "a way home: %s" % " ; ".join(c.trace))
	assert_true(route.size() > TrackBuilder.CLOSE_MAX_PIECES, "longer than a plain search may go: %d" % route.size())
	assert_true(route.size() <= TrackCloser.FAR_MAX_PIECES, "within the last look's limit: %d" % route.size())
	var far: String = ""
	for line: String in c.trace:
		if line.begins_with("far "):
			far = line
	# The way it found, or the same with brakes at its end (_rough_choices).
	var found: int = int(far.get_slice(" found ", 1)) if far.contains(" found ") else 0
	assert_true(found > TrackBuilder.CLOSE_MAX_PIECES and found <= route.size(), "the last look found it: %s" % far)
	assert_true(_p.execute(TrackBuilder.route_command(_p, id, route)).ok, "it builds")
	assert_true(r.track.is_circuit_complete(), "the circuit is closed")


## From high up the last look gets FAR_HIGH_EXTRA more nodes. The wooden
## coaster of tests/track/close_play.gd, seed 7: up 30 m on the lift, down to
## 4 m, a second lift climb with three small right turns on it, then down to
## 21 m. The end is at (50, 49), two tiles from the station and heading away
## from it. Before, every search ran out (34500 nodes, 12000 of them in the
## last look) and Close said "Turn toward the station first". A plain search
## like the last look (margin 10, guide counted twice) finds a 14 piece way
## after 17533 nodes, so the 16000 + 8000 a 21 m end gets now (21 m is
## CLOSE_HIGH, 12 m, or more above the station) is enough, where FAR_BUDGET
## alone is not.
func test_from_high_up_the_last_look_looks_longer() -> void:
	_p = Fx.park(96)
	var id: int = Fx.start(_p, 48, 50, 0, 0, 6, "wooden_coaster")
	assert_true(id > 0, "the station")
	if id == 0:
		return
	var pieces: Array = ["slope_0_1_long:lift"]
	pieces.append_array(Fx.times("slope_1_1:lift", 10))
	pieces.append_array(["slope_1_0_long:lift", "bank_0_l1", "curve_large_l_b1", "curve_large_l_b1", "bank_l1_0", "slope_0_m1_long"])
	pieces.append_array(Fx.times("slope_m1_m1", 8))
	pieces.append_array(["slope_m1_0_long", "slope_0_1_long:lift", "slope_1_1:lift", "slope_1_1:lift", "curve_small_r_up", "curve_small_r_up",
		"curve_small_r_up", "slope_1_0:lift", "slope_0_m1", "slope_m1_0", "slope_0_m1", "slope_m1_0"])
	var r: Ride = Fx.layout_more(_p, _p.rides.ride(id), pieces)
	assert_not_null(r, "the track")
	if r == null:
		return
	var e: Dictionary = r.track.end_state(true)
	assert_eq([e["tile"], int(e["z"]), int(e["dir"]), int(e["slope"])], [Vector2i(50, 49), 21, 1, 0], "the end, 21 m up, heading away")
	assert_eq(TrackCloser.walled(_p, r), "", "the train gets there and has room")
	var c: TrackCloser = TrackCloser.new(_p, id)
	var route: PackedStringArray = c.run_all()
	print("    %s, %d nodes: %s | %s" % [c.how, c.nodes, " ".join(route), " ; ".join(c.trace)])
	assert_false(route.is_empty(), "a way home: %s" % " ; ".join(c.trace))
	assert_true(_p.execute(TrackBuilder.route_command(_p, id, route)).ok, "it builds")
	assert_true(r.track.is_circuit_complete(), "the circuit is closed")


## An end going down too low to level out has no way home: a way home ends
## level at the station, and nothing goes below the bottom of the map. From
## gentle down the least drop to level is slope_m1_0's 3 m. Down from a
## raised station with slope_0_m1 and slope_m1_m1: when the end is at 2 m,
## 1 m short, walled says "low" at once; at 3 m slope_m1_0 levels it out
## at 0 m, so it does not. Before, the search ran and Close said "Turn
## toward the station first" (tests/track/close_play.gd).
func test_an_end_diving_too_low_to_level_out_is_walled() -> void:
	_p = Fx.park()
	var drop: int = -(TrackCatalog.piece("slope_0_m1").rise + TrackCatalog.piece("slope_m1_m1").rise)
	assert_eq(TrackCatalog.piece("slope_m1_0").rise, -3, "the least drop to level from gentle down")
	for row: Array in [[2, 20, true], [3, 40, false]]:
		var id: int = Fx.start(_p, 10, int(row[1]), int(row[0]) + drop, 1)
		assert_true(id > 0, "a station %d m up" % (int(row[0]) + drop))
		if id == 0:
			continue
		var r: Ride = Fx.layout_more(_p, _p.rides.ride(id), ["slope_0_m1", "slope_m1_m1"])
		assert_not_null(r, "down to %d m" % row[0])
		if r == null:
			continue
		var e: Dictionary = r.track.end_state(true)
		assert_eq([int(e["z"]), int(e["slope"])], [int(row[0]), -1])
		var w: String = TrackCloser.walled(_p, r)
		if bool(row[2]):
			assert_eq(w, "low", "2 m up, going down")
		else:
			assert_false(w in ["low", "front"], "3 m up: slope_m1_0 levels out at 0 m, not %s" % w)


## At the type's height limit exactly, a level end still takes a level
## piece: the builder allows a span of up to the limit plus 1 cm
## (TrackArea), so walled must not call the end walled in. The soapbox derby
## may reach 12 m: two climbs of 3 + 2 and 3 + 2 + 2 m from a station at 0 m
## end level at 12 m.
func test_a_level_end_at_the_height_limit_is_not_walled() -> void:
	_p = Fx.park()
	var id: int = Fx.start(_p, 10, 20, 0, 1, 6, "soapbox_derby")
	assert_true(id > 0, "the station")
	if id == 0:
		return
	var r: Ride = Fx.layout_more(_p, _p.rides.ride(id), ["slope_0_1:lift", "slope_1_0:lift", "slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift"])
	assert_not_null(r, "up to 12 m")
	if r == null:
		return
	var e: Dictionary = r.track.end_state(true)
	assert_eq([int(e["z"]), int(e["slope"])], [12, 0])
	assert_true(_p.check(TrackArea.track_build(id, true, "straight", "", 0)).ok, "the builder takes a straight there")
	assert_ne(TrackCloser.walled(_p, r), "front", "nor is the end walled in")


## Hanging cars count: an end going down where every next piece would put
## them below the bottom of the map is walled "low", though the track itself
## could still level out above it. The suspended coaster goes down from a
## raised station with slope_0_m1, then slope_m1_m1 for as long as the
## builder takes one. There the builder refuses slope_m1_m1 and slope_m1_0
## as too low, because the cars hang below the rail, while the rail alone
## would level out 3 m lower, still above 0.
func test_an_end_whose_hanging_cars_would_go_under_the_map_is_walled_low() -> void:
	_p = Fx.park()
	var id: int = Fx.start(_p, 10, 20, 20, 1, 6, "suspended_coaster")
	assert_true(id > 0, "a raised station")
	if id == 0:
		return
	var r: Ride = _p.rides.ride(id)
	assert_true(r.track.hangs(), "the cars hang")
	assert_not_null(Fx.layout_more(_p, r, ["slope_0_m1"]), "the first piece down")
	var built: int = 0
	while built < 30 and _p.check(TrackArea.track_build(id, true, "slope_m1_m1", "", 0)).ok:
		assert_true(_p.execute(TrackArea.track_build(id, true, "slope_m1_m1", "", 0)).ok)
		built += 1
	var e: Dictionary = r.track.end_state(true)
	print("    down %d pieces to %d m, the cars hang %.2f m below" % [built + 1, int(e["z"]), r.track.clearance_below()])
	assert_eq(int(e["slope"]), -1, "still going down")
	assert_true(int(e["z"]) >= 3, "the rail alone levels out at %d m" % (int(e["z"]) - 3))
	for piece: String in ["slope_m1_m1", "slope_m1_0"]:
		assert_eq(_p.check(TrackArea.track_build(id, true, piece, "", 0)).error, "too_low", piece)
	assert_eq(TrackCloser.walled(_p, r), "low")


## A boxed in end, near the station, says "dead_end" once every search has
## emptied its list: none ran out of nodes and none dropped a place for the
## piece limit. Two ends from the play-through (tests/track/close_play.gd):
## a spiral of three small banked curves at the top of a 10 m lift that ends
## facing its own lift, and a coaster with no lift whose whole track is on
## the ground, ending 12 tiles past the station facing its front. Even a
## search with a far larger budget and window finds nothing from either.
## An end far away (a straight run of 75 pieces) is not a dead end either.
## Before, it found no way, as the piece limit dropped its places, and Close
## said "far". Now the last look may go as far as its guide says the way home
## is (Search.stretch) and finds one: see also
## test_from_the_far_side_of_the_largest_map_the_last_look_goes_further.
func test_a_boxed_in_end_near_the_station_is_a_dead_end() -> void:
	# [type, station tile, station heading, pieces, the end, why]
	var cases: Array = [
		["looping_coaster", Vector2i(48, 50), 0, ["slope_0_1_long:lift", "slope_1_0_long:lift", "bank_0_l1", "curve_small_l_b1", "curve_small_l_b1", "curve_small_l_b1"], [Vector2i(47, 35), 10, 1], "dead_end"],
		["outrider_coaster", Vector2i(46, 48), 1, ["bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_medium_l", "curve_medium_l", "curve_medium_l"], [Vector2i(57, 49), 0, 3], "dead_end"],
		["looping_coaster", Vector2i(10, 48), 1, Fx.times("straight", 75), [Vector2i(91, 48), 0, 1], ""],
	]
	for c: Array in cases:
		_p = Fx.park(96)
		var at: Vector2i = c[1]
		var id: int = Fx.start(_p, at.x, at.y, 0, int(c[2]), 6, str(c[0]))
		assert_true(id > 0, "the station")
		if id == 0:
			continue
		var r: Ride = Fx.layout_more(_p, _p.rides.ride(id), c[3])
		assert_not_null(r, "built")
		if r == null:
			continue
		var e: Dictionary = r.track.end_state(true)
		assert_eq([e["tile"], int(e["z"]), int(e["dir"])], c[4], "the end")
		assert_eq(TrackCloser.walled(_p, r), "", "room for a first piece")
		var closer: TrackCloser = TrackCloser.new(_p, r.id)
		var route: PackedStringArray = closer.run_all()
		print("    %s: \"%s\", %d nodes | %s" % [r.def.id, closer.why, closer.nodes, " ; ".join(closer.trace)])
		if str(c[5]) == "":
			assert_false(route.is_empty(), "a way home from far off")
		else:
			assert_true(route.is_empty(), "no way home")
		assert_eq(closer.why, str(c[5]))
		assert_true(closer.nodes > 0, "it searched")


## When every search runs out before it finds a way ("far"), the builder
## says how to make the way shorter: turn first when the end heads away
## from the station, come down first when it is high above it, else build
## closer (TrackTool.FAR_WORDS).
func test_a_way_too_long_to_find_has_words_that_say_what_to_do() -> void:
	var cases: Array = [
		[["straight", "straight", "straight"], TrackTool.FAR_TURN_WORDS],
		[["straight", "curve_small_r", "curve_small_r"], TrackTool.FAR_WORDS],
		[["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift",
			"curve_small_r", "curve_small_r"], TrackTool.FAR_HIGH_WORDS],
	]
	for c: Array in cases:
		var park: Park = Fx.park()
		var rig: Variant = Rig.new(park)
		var host: ToolHost = rig.host
		var id: int = Fx.start(park, 30, 30, 0, 1, 3)
		var r: Ride = Fx.layout_more(park, park.rides.ride(id), c[0])
		assert_not_null(r, "built")
		if r != null:
			host.edit_track(id)
			var track: TrackTool = host.track
			track._search_why = "far"
			assert_eq(track._no_way_back(), str(c[1]), "end %s, station z %d" % [r.track.end_state(true), r.track.station_z])
		rig.free_all()


## A judge a slice at a time (judge_begin, then judge_on) says what one
## judge says (judge), however small the slices: the walk over the whole
## track keeps its place between them (TrackRide.walk_on). The way home the
## closer found for the Clover case is judged here.
func test_a_judge_in_slices_says_what_one_judge_says() -> void:
	var r: Ride = _clover(false)
	if r == null:
		return
	var route: PackedStringArray = TrackCloser.new(_p, r.id).run_all()
	assert_false(route.is_empty(), "a way home")
	var t: TrackRide = TrackFinisher._copy(r.track)
	var part: Dictionary = t.walk_from(0)
	var whole: Dictionary = TrackCloser.judge(t, route, {}, part, _p.world)
	assert_true(bool(whole["ok"]), "the way rides: %s" % whole)
	for size: int in [1, 7, TrackCloser.WALK_SLICE]:
		var job: TrackCloser.Judging = TrackCloser.judge_begin(t, route, {}, part, _p.world)
		var slices: int = 1
		while not TrackCloser.judge_on(job, size) and slices < 1000000:
			slices += 1
		assert_eq(job.out, whole, "slices of %d steps" % size)
		if size == 1:
			assert_true(slices > 50, "spread over %d slices" % slices)


## The walk of the train over a track a slice at a time (walk_begin, then
## walk_on) ends with what the walk at once finds (walk_from).
func test_a_walk_in_slices_is_the_walk_at_once() -> void:
	var r: Ride = _clover(false)
	if r == null:
		return
	var whole: Dictionary = r.track.walk_from(0)
	for size: int in [1, 13]:
		var w: TrackRide.WalkState = r.track.walk_begin(0)
		var slices: int = 1
		while not r.track.walk_on(w, size) and slices < 1000000:
			slices += 1
		assert_true(w.done, "done")
		assert_eq(w.out, whole, "slices of %d steps" % size)
		assert_true(slices > 1, "spread over %d slices" % slices)


## Where the park allows building under the ground, Close circuit's own
## search keeps above it when a way there exists, as Simple does: a tunnel
## mouth costs the search as much as UNDER_COST pieces. The ground here is
## 12 m up and the bare hill ends 13 m above the station's level.
func test_close_circuit_keeps_above_the_ground() -> void:
	_p = Fx.park(64, 12)
	_p.world.underground = true
	var ids: Array = ["slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "straight"]
	var r: Ride = Fx.layout(_p, 10, 30, 12, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	var closer: TrackCloser = TrackCloser.new(_p, r.id)
	var route: PackedStringArray = closer.run_all()
	assert_false(route.is_empty(), "a way home: " + closer.why)
	var under: int = 0
	for seg: TrackSegment in TrackBuilder.preview_finish(_p, TrackArea.track_batch(r.id, TrackBuilder.route_command(_p, r.id, route).get("commands", []))):
		if TrackCloser.in_ground(_p.world, seg):
			under += 1
	assert_eq(under, 0, "no piece in the ground: %s" % " ".join(route))
