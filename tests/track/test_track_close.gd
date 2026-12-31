# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Closing the circuit brings the train home safely: gentle forces at the
## speed the train has there, and brakes before the station when it would
## come in too fast (DESIGN 9.12, UX 4.16).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func _ids(close: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for c: Variant in close.get("commands", []):
		var d: Dictionary = c
		out.append(str(d["piece"]) + (":%s %d" % [d["modifier"], int(d["brake_speed"])] if str(d["modifier"]) != "" else ""))
	return out


## Closes the ride, checks the route is built and paid as one batch, runs
## the test and returns the route's piece ids.
func _close_and_test(p: Park, id: int) -> PackedStringArray:
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	print("    end ", t.end_state(true), ", speed guess %.1f m/s" % t.end_speed())
	var t0: int = Time.get_ticks_msec()
	var close: Dictionary = TrackBuilder.close_circuit(p, id)
	var ms: int = Time.get_ticks_msec() - t0
	assert_false(close.is_empty(), "a route")
	if close.is_empty():
		return PackedStringArray()
	var ids: PackedStringArray = _ids(close)
	print("    route in %d ms: %s" % [ms, " ".join(ids)])
	var check: CommandResult = p.check(close)
	assert_true(check.ok, "the route can be built: " + check.error)
	var paid: int = r.paid
	assert_true(p.execute(close).ok)
	assert_true(r.paid - paid == int(check.data["cost"]), "the brakes are in the route's price")
	Fx.run_test(p, id)
	print("    ", Fx.describe(t.measurements))
	print("    E %.2f I %.2f N %.2f, why %s" % [r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
	assert_eq(r.test_fail, "", "the test passes")
	assert_false(t.overran())
	return ids


## The first coaster a new player makes: a lift to 25 m that turns back at
## the top, the steep drop, a loop, then Close circuit. After the loop the
## train runs at about sqrt(2 x 9.81 x 25) = 22 m/s less losses, far more
## than the platform can stop (sqrt(2^2 + 2 x 4 x 24) = 14 m/s), and far too
## fast for a medium curve (22^2 x 0.127 / 9.81 = 6.3 g sideways). The route
## brakes, then takes its curves gently: nothing in it warns of forces (the
## loop's own vertical g at 22 m/s may).
func test_closing_after_a_loop_brakes_and_turns_gently() -> void:
	var p: Park = Fx.park(96)
	var id: int = Fx.start(p, 10, 40, 0, 1)
	Fx.repeat(p, id, 11, 0, 1, 0, "medium", "lift")
	Fx.until_level(p, id, 0, 0, 4, "lift")
	Fx.repeat(p, id, 2, -1, 0, 0, "medium")
	Fx.repeat(p, id, 2, 0, -2, 0)
	Fx.until_level(p, id, 0, 0)
	Fx.repeat(p, id, 1, 0, 0, 0)
	Fx.build(p, id, 1, 0, 0, "medium", "vertical_loop")
	var t: TrackRide = p.rides.ride(id).track
	assert_true(t.end_speed() > 15.0, "fast after the loop")
	var ids: PackedStringArray = _close_and_test(p, id)
	assert_true(" ".join(ids).contains("brake"), "the route has brakes")
	var m: RideMeasurements = t.measurements
	if m != null:
		assert_true(m.g_lateral <= 1.4, "no sideways warning: %.2f g" % m.g_lateral)
	for line: String in p.rides.ride(id).why:
		assert_false(line.contains("Lateral"), line)


## The hard case: the same ride in one straight line, so the way back is
## 37 tiles long and starts at 22 m/s. No gentle route of 20 pieces exists
## (braking to a gentle speed takes 5 or more straights), so the route is the
## shortest one, ending in brakes in line with the station. It may be harsh,
## and the test says so, but the train comes home and stops.
func test_closing_a_long_way_back_still_brings_the_train_home() -> void:
	var p: Park = Fx.park(96)
	var id: int = Fx.start(p, 10, 40, 0, 1)
	Fx.repeat(p, id, 11, 0, 1, 0, "medium", "lift")
	Fx.until_level(p, id, 0, 0, 4, "lift")
	Fx.repeat(p, id, 2, 0, -2, 0)
	Fx.until_level(p, id, 0, 0)
	Fx.repeat(p, id, 1, 0, 0, 0)
	Fx.build(p, id, 1, 0, 0, "medium", "vertical_loop")
	var ids: PackedStringArray = _close_and_test(p, id)
	assert_true(" ".join(ids).contains("brake"), "the route has brakes")


## A new player's first coaster on the sandbox map, built through the track
## window's buttons (tests/ui/shots.gd, "coaster"): the station facing east
## at (30, 47), five rows north of the end of the park's path, a short lift
## (only its second piece chained), a dip, a straight and three large right
## turns leaning 30 degrees, ending heading north at 11.6 m/s. Then Close
## circuit. The train must not come round a flat medium curve at that speed
## (11.6^2 x 0.127 / 9.81 = 1.7 g sideways), so the route brakes first or
## leans into its turns. And it must leave guests a short walk to the
## station: from beside the platform on the path's side it was 3 steps to the
## path before closing.
func test_a_first_coaster_closes_gently_and_guests_can_still_walk_to_it() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 7)
	p.scenario.start(p, lib.scenarios["sandbox_meadow"])
	# Clear of the hill the sandbox gained at (58, 44).
	var at: Vector2i = Vector2i(26, 47)
	var res: CommandResult = p.execute(TrackArea.track_start("looping_coaster", at.x, at.y, p.world.tile_top(at), 1, 6))
	assert_true(res.ok, "station: " + res.error)
	if not res.ok:
		return
	var id: int = int(res.data["id"])
	var t: TrackRide = p.rides.ride(id).track
	for item: String in ["slope_0_1", "slope_1_1:lift", "slope_1_1", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "bank_0_r1", "curve_large_r_b1", "curve_large_r_b1", "curve_large_r_b1"]:
		var parts: PackedStringArray = item.split(":")
		var built: CommandResult = p.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else ""))
		assert_true(built.ok, "%s: %s" % [item, built.error])
		if not built.ok:
			return
	var before: Vector2i = _walks(p, t)
	var ids: PackedStringArray = _close_and_test(p, id)
	var after: Vector2i = _walks(p, t)
	print("    walk to a path from the north side %d, south side %d steps; before closing %d and %d" % [after.x, after.y, before.x, before.y])
	assert_true(t.measurements != null and t.measurements.g_lateral < 1.4, "sideways under 1.4 g")
	if t.measurements != null:
		print("    route: %s, %.2f g sideways" % [" ".join(ids), t.measurements.g_lateral])
	var best: int = after.x if after.y < 0 or (after.x >= 0 and after.x < after.y) else after.y
	assert_true(best >= 0 and best <= 15, "a walk of 15 steps at most from one side")


## The fewest steps from a tile two beside the platform (in front of a gate
## there) to a tile with a path, over tiles where a path may be laid, on the
## left (x) and the right (y) side; -1 where none is in 60 steps.
func _walks(p: Park, t: TrackRide) -> Vector2i:
	var fwd: Vector2i = World.DIRS[t.station_dir]
	var side: Vector2i = World.DIRS[(t.station_dir + 1) % 4]
	var out: PackedInt32Array = PackedInt32Array([-1, -1])
	for s: int in 2:
		var steps: Dictionary[Vector2i, int] = {}
		var queue: Array[Vector2i] = []
		for i: int in t.station_length:
			var start: Vector2i = t.station_tile + fwd * i + side * (2 if s == 1 else -2)
			steps[start] = 0
			queue.append(start)
		var head: int = 0
		while head < queue.size() and out[s] < 0:
			var tile: Vector2i = queue[head]
			head += 1
			if steps[tile] >= 60:
				break
			for k: int in 4:
				var next: Vector2i = tile + World.DIRS[k]
				if steps.has(next) or not p.world.in_map(next):
					continue
				if not p.world.paths.ids_at(next).is_empty():
					out[s] = steps[tile] + 1
					break
				if p.check(WorldArea.path_place([[next.x, next.y, p.world.tile_low(next), -1]], PathNode.KIND_PATH, "paved")).ok:
					steps[next] = steps[tile] + 1
					queue.append(next)
	return Vector2i(out[0], out[1])


## The end is 25 m up at the top of the lift, 20 tiles east of a station
## near the west edge of the map, heading away from it. A way home has to
## turn round, come down and back past the station, and turn in from the
## west. This test used to say no way exists here: the searches for the
## shortest way and the gentle ones run out of nodes first. The last look
## (TrackCloser.FAR, which counts its guide twice) finds one, and it builds
## and closes the circuit.
func test_a_way_from_the_top_of_the_lift_comes_from_the_last_look() -> void:
	var p: Park = Fx.park(96)
	var id: int = Fx.start(p, 10, 40, 0, 1)
	Fx.repeat(p, id, 11, 0, 1, 0, "medium", "lift")
	Fx.until_level(p, id, 0, 0, 4, "lift")
	var t0: int = Time.get_ticks_msec()
	var c: TrackCloser = TrackCloser.new(p, id)
	var route: PackedStringArray = c.run_all()
	print("    %s, %d ms: %s | %s" % [c.how, Time.get_ticks_msec() - t0, " ".join(route), " ; ".join(c.trace)])
	assert_false(route.is_empty(), "a way home")
	var far: bool = false
	for line: String in c.trace:
		far = far or (line.begins_with("far ") and line.contains("found"))
	assert_true(far, "the last look found it: %s" % " ; ".join(c.trace))
	assert_true(p.execute(TrackBuilder.route_command(p, id, route)).ok, "it builds")
	assert_true(p.rides.ride(id).track.is_circuit_complete(), "the circuit is closed")


## A station at the map's west edge facing east: the way into it would have
## to come from off the map. The guide sees that before the search starts,
## so Close circuit says no at once instead of using its whole budget (about
## a second, before).
func test_no_route_into_a_station_at_the_map_edge_stops_at_once() -> void:
	var p: Park = Fx.park(96)
	var id: int = Fx.start(p, 0, 40, 0, 1)
	Fx.repeat(p, id, 3, 0, 0, 0)
	Fx.repeat(p, id, 2, 1, 0, 0, "large")
	var t0: int = Time.get_ticks_msec()
	var close: Dictionary = TrackBuilder.close_circuit(p, id)
	var ms: int = Time.get_ticks_msec() - t0
	print("    no route, %d ms" % ms)
	assert_true(close.is_empty())
	assert_true(ms < 200, "at once: %d ms" % ms)


## Brakes that end the route, right before the station, are set to 3 m/s;
## brakes earlier in the route to 6 m/s, which a train can coast on from.
func test_final_brakes_are_slow_and_earlier_ones_are_trim_speed() -> void:
	var p: Park = Fx.park(96)
	var id: int = Fx.start(p, 10, 40, 0, 1)
	Fx.repeat(p, id, 11, 0, 1, 0, "medium", "lift")
	Fx.until_level(p, id, 0, 0, 4, "lift")
	Fx.repeat(p, id, 2, 0, -2, 0)
	Fx.until_level(p, id, 0, 0)
	var close: Dictionary = TrackBuilder.close_circuit(p, id)
	var commands: Array = close.get("commands", [])
	var final: bool = true
	for i: int in range(commands.size() - 1, -1, -1):
		var c: Dictionary = commands[i]
		var brake: bool = str(c["modifier"]) == "brake"
		final = final and brake
		if brake:
			assert_eq(int(c["brake_speed"]), 30 if final else 60, "brake %d" % i)
	print("    route: ", " ".join(_ids(close)))


## The tiles beside the station's platform, where the gates go, and paths
## with the tiles next to them, are kept clear when there is a choice.
func test_the_route_keeps_clear_of_the_station_sides_and_paths() -> void:
	var p: Park = Fx.park()
	var id: int = Fx.start(p, 10, 20, 0, 1)
	var t: TrackRide = p.rides.ride(id).track
	p.world.add_path(Vector2i(30, 30), 0, -1, PathNode.KIND_PATH, "paved")
	var keep: Dictionary = TrackBuilder._keep_clear(p, t, Vector2i(0, 0), Vector2i(63, 63))
	for i: int in 6:
		assert_true(keep.has(Vector2i(10 + i, 19)) and keep.has(Vector2i(10 + i, 18)), "north side %d" % i)
		assert_true(keep.has(Vector2i(10 + i, 21)) and keep.has(Vector2i(10 + i, 22)), "south side %d" % i)
	assert_false(keep.has(Vector2i(10, 20)), "not the platform itself")
	assert_true(keep.has(Vector2i(30, 30)) and keep.has(Vector2i(31, 30)) and keep.has(Vector2i(30, 29)), "the path and next to it")
	assert_false(keep.has(Vector2i(32, 30)))
	# Low over a kept tile counts; high over it does not.
	var low: Array = [[10, 19, 0, 4, 1]]
	var high: Array = [[10, 19, 8, 12, 9]]
	assert_true(TrackBuilder._near(p, keep, low))
	assert_false(TrackBuilder._near(p, keep, high))


## The search keeps one way into each place at each cost and learns only
## when it takes that way off the list whether it hits something. A clear
## route of the same cost was then lost: home 4 tiles west of the station's
## end and 10 rows south of it, heading west, the six piece route (large
## curve right, straight, large curve right, three straights) builds and
## closes, yet 80000 nodes found nothing. When the first search finds no
## route, a second one keeps every way of the same cost.
func test_a_clear_route_of_the_same_cost_is_not_lost() -> void:
	var p: Park = Fx.park(128)
	var ids: Array = Fx.hill(7)
	ids.append_array(["straight", "loop_medium_r", "straight", "straight:brake", "straight:brake"])
	ids.append_array(["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"])
	var r: Ride = Fx.layout(p, 24, 40, 0, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	while int((r.track.end_state(true)["tile"] as Vector2i).x) > 26:
		assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok, "the way home")
	for i: int in 6:
		assert_true(p.execute(TrackArea.track_build(r.id, true, "straight", "brake", 80)).ok, "brakes home")
	assert_eq(r.track.end_state(true)["tile"], Vector2i(20, 50), "home where the first search loses its way")
	var spent: PackedInt32Array = PackedInt32Array([0])
	var walk: Dictionary = TrackBuilder._walkway(p, r.track)
	assert_true(TrackBuilder._search(p, r, r.id, false, 0, TrackBuilder.CLOSE_FIRST_BUDGET, spent, walk).is_empty(), "the first search alone finds none")
	var t0: int = Time.get_ticks_msec()
	var ids2: PackedStringArray = _close_and_test(p, r.id)
	print("    found %s in %d ms" % [" ".join(ids2), Time.get_ticks_msec() - t0])
	assert_true(ids2.size() > 0 and ids2.size() <= 8, "a short route")
	assert_true(r.track.is_circuit_complete(), "closed")


## A train that must lose height on the way home (DESIGN 10.6, UX 4.16): a
## chain lift to 3 + 3 x 2 + 2 = 11 m, a wide turn back at the top, and the
## way home beside the station, 11 m up. The lift's drive keeps the train at
## the lift's 4.5 m/s along that level top (DESIGN 9.14), up to the trim
## brake at its end, set to 6 m/s, which it does not need.
## The shortest route drops the 11 m first and turns at the foot, where the
## train runs at about sqrt(4.5^2 + 2 x 9.81 x 11) = 15.4 m/s: a large curve
## there pushes 15.4^2 x 0.0704 / 9.81 = 1.7 g sideways, so it is too rough.
## A brake on its last straight takes v^2 down by 2 x 5 x (4 + 7.5) = 115 to
## about 11 m/s, 0.9 g in the curves: with brakes at its end it is gentle.
## (Before the drive the train crawled along the top at 1.3 m/s, under the
## closing search's 1.5 m/s floor, so that route counted as rough.) The
## gentle search, guided by the 11 m it must lose (5 slope pieces at least),
## finds its route in its first share of the budget, and the route brakes
## early enough before the curves.
func test_a_train_high_up_brakes_before_the_curves_home() -> void:
	var p: Park = Fx.park(96)
	var ids: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight"]
	var r: Ride = Fx.layout(p, 10, 40, 0, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	Fx.layout_more(p, r, ["curve_large_r", "curve_large_r"])
	for i: int in 40:
		if (r.track.end_state(true)["tile"] as Vector2i).x <= 20:
			break
		p.execute(TrackArea.track_build(r.id, true, "straight"))
	p.execute(TrackArea.track_build(r.id, true, "straight", "brake", 60))
	assert_eq(int(r.track.end_state(true)["z"]), 11, "11 m up")
	var walk: Dictionary = TrackBuilder._walkway(p, r.track)
	var spent: PackedInt32Array = PackedInt32Array([0])
	var plain: PackedStringArray = TrackBuilder._search(p, r, r.id, false, 0, TrackBuilder.CLOSE_FIRST_BUDGET, spent, walk)
	print("    the shortest route: ", " ".join(plain))
	assert_false(TrackBuilder._route_gentle(r.track, plain, TrackBuilder.CLOSE_LIMITS[0]), "the shortest route is too rough")
	var braked: PackedStringArray = TrackBuilder._brake_home(r.track, plain)
	assert_true(TrackBuilder._route_gentle(r.track, braked, TrackBuilder.CLOSE_LIMITS[0]), "with brakes at its end it is gentle: " + " ".join(braked))
	var first: PackedStringArray = TrackBuilder._search(p, r, r.id, true, 0, TrackBuilder.CLOSE_GENTLE_BUDGET, spent, walk)
	assert_false(first.is_empty(), "a gentle route in the first share")
	assert_true(TrackBuilder._route_gentle(r.track, first, TrackBuilder.CLOSE_LIMITS[0]), "and it is gentle: " + " ".join(first))
	assert_true(TrackBuilder._route_gentle(r.track, TrackBuilder.find_route(p, r, r.id), TrackBuilder.CLOSE_LIMITS[0]), "a gentle route")
	var route: PackedStringArray = _close_and_test(p, r.id)
	assert_true(" ".join(route).contains("brake"), "the route has brakes")
	var m: RideMeasurements = r.track.measurements
	if m != null:
		assert_true(m.g_lateral <= 1.4, "no sideways warning: %.2f g" % m.g_lateral)


## A boat ride that ends a meter or two above or below its station still
## closes (the ui-dev's finger runs). Flat to flat, a gentle slope always
## takes 5 m or more: down 2 + 3 m, or up 3 + 2 m on the chain, plus 2 m for
## each gentle tile between. So 2 m above takes down 7 and up 5 on the
## chain; 1 m above takes two climbs of 5 and a drop of 9, or the like. Boats
## climb only on the chain, so the route puts it on every climb. Each route
## is built and the test passes.
func test_boats_close_small_height_gaps_up_and_down() -> void:
	var up5: Array = ["slope_0_1:lift", "slope_1_0:lift"]
	var up7: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
	var up9: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
	var down5: Array = ["slope_0_m1", "slope_m1_0"]
	var down7: Array = ["slope_0_m1", "slope_m1_m1", "slope_m1_0"]
	var down9: Array = ["slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"]
	# [what, station height, pieces, how far above the station they end]
	var cases: Array = [
		["2 m above", 0, ["straight"] + up7 + ["straight"] + down5 + ["straight"], 2],
		["1 m above", 0, ["straight"] + up5 + ["straight"] + up5 + ["straight"] + down9 + ["straight"], 1],
		["1 m below", 8, ["straight"] + up9 + ["straight"] + down5 + ["straight"] + down5 + ["straight"], -1],
		["2 m below", 8, ["straight"] + up5 + ["straight"] + down7 + ["straight"], -2],
	]
	for c: Array in cases:
		print("  log flume ending %s its station" % c[0])
		var p: Park = Fx.park(96)
		var z: int = int(c[1])
		if z > 0:
			# The station on a raised bank, so the channel can end lower.
			for x: int in range(26, 38):
				for y: int in range(37, 45):
					p.world.set_corner(x, y, z)
		var r: Ride = Fx.layout(p, 30, 40, z, c[2], false, true, "log_flume")
		assert_not_null(r, "%s: built" % c[0])
		if r == null:
			continue
		assert_eq(int(r.track.end_state(true)["z"]) - z, int(c[3]), "%s: where it ends" % c[0])
		var ids: PackedStringArray = _close_and_test(p, r.id)
		for id: String in ids:
			var piece: TrackPiece = TrackCatalog.piece(id.split(":")[0])
			if piece != null and (piece.slope_in > 0 or piece.slope_out > 0):
				assert_true(id.contains(":lift"), "%s: the climb %s has the chain" % [c[0], id])
