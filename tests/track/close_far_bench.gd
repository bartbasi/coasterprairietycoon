# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test: Close circuit (TrackCloser) from ends far from the station,
## the way the track tool runs it: steps of about a frame's share
## (SEARCH_SHARE_US), and the plain search with its last look only after a
## "stall". On the largest flat open park, a looping coaster's station faces east and
## the track runs on from it in six shapes, each at several lengths n:
##   away: n straights on, the end facing away from the station;
##   back: n straights on and a U-turn, the end facing back past it;
##   side: n straights on, a right turn and n / 2 straights, the end facing
##     away to the side;
##   diag: as side, with n straights after the turn: the end lies off on a
##     diagonal, the longest way round for how far off it is (at 34 about
##     59 tiles, inside the reach of Close circuit, TrackQueries.CLOSE_REACH);
##   high: a chain climb of 4, then n straights on at the top, facing away;
##   fast: a chain climb of 4 and a drop of 4 back to the ground, then n
##     straights on, facing away, the train still quick at the end.
## For each it prints how far the end is from where the way home must end
## (in tiles, as the crow flies), whether Close found a way, which kind, its
## pieces, the nodes, the frames and the time, and what each search did.
## From the repo root, one engine at a time:
##   BATCH_OFF=1 bash scripts/cpu.sh 900 --headless --path . --script res://tests/track/close_far_bench.gd
## Optional: SHAPES=away,back (shapes), LENGTHS=10,20 (lengths), TEST=1 (build
## the way home and run the test).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## The search's share of a frame, as in the track tool.
const FRAME_US: int = 8000


func _init() -> void:
	var shapes: PackedStringArray = ["away", "back", "side", "diag", "high", "fast"]
	if OS.get_environment("SHAPES") != "":
		shapes = OS.get_environment("SHAPES").split(",", false)
	var lengths: Array = [10, 20, 40, 60, 80, 100]
	if OS.get_environment("LENGTHS") != "":
		lengths = Array(OS.get_environment("LENGTHS").split(",", false)).map(func(s: String) -> int: return int(s))
	var closed: int = 0
	var tried: int = 0
	for shape: String in shapes:
		for n: int in lengths:
			tried += 1
			closed += 1 if _one(shape, n) else 0
	print("CLOSED %d of %d" % [closed, tried])
	quit()


func _one(shape: String, n: int) -> bool:
	# The largest map (World.MAX_SIZE), the station near its west edge.
	var p: Park = Fx.park(World.MAX_SIZE, 12)
	var id: int = Fx.start(p, 6, 60, 12, 1, 6)
	if id == 0:
		print("%s %d: no station" % [shape, n])
		return false
	var r: Ride = p.rides.ride(id)
	var ids: Array = []
	match shape:
		"high":
			ids = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
			for k: int in n:
				ids.append("straight")
		"fast":
			ids = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"]
			for k: int in n:
				ids.append("straight")
		"back":
			for k: int in n:
				ids.append("straight")
			ids.append_array(["curve_large_r", "curve_large_r"])
		"side", "diag":
			for k: int in n:
				ids.append("straight")
			ids.append("curve_large_r")
			for k: int in (n if shape == "diag" else n / 2):
				ids.append("straight")
		_:
			for k: int in n:
				ids.append("straight")
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "", 0))
		if not res.ok:
			print("%s %d: refused %s %s" % [shape, n, item, res.error])
			return false
	var e: Dictionary = r.track.end_state(true)
	var goal: TrackSegment = r.track.segments[0]
	var far: float = Vector2(e["tile"] - goal.tile_in).length()
	var t0: int = Time.get_ticks_usec()
	var frames: int = 0
	var c: TrackCloser = TrackCloser.new(p, id)
	frames += _run(c)
	var route: PackedStringArray = c.route
	var nodes: int = c.nodes
	var words: String = " | ".join(c.trace)
	if route.is_empty() and c.why == "stall":
		c = TrackCloser.new(p, id, false, true)
		frames += _run(c)
		route = c.route
		nodes += c.nodes
		words += " || plain: " + " | ".join(c.trace)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var line: String = "%s %d: end %s dir %d z %d, %.0f tiles off | %s %d pieces, %d nodes, %d frames, %.0f ms" % [shape, n, e["tile"], int(e["dir"]), int(e["z"]), far,
		c.how if not route.is_empty() else "NOT CLOSED (%s)" % c.why, route.size(), nodes, frames, ms]
	if not route.is_empty() and OS.get_environment("TEST") != "":
		var res2: CommandResult = p.execute(TrackBuilder.route_command(p, id, route))
		if res2.ok and r.track.is_circuit_complete():
			Fx.run_test(p, id)
			line += " | test %s suits %d%%" % ["passes" if r.track.test_state == TrackRide.TestState.PASSED else "fails: " + r.test_fail, RideMath.suits_percent(r.track.intensity, r.track.nausea)]
		else:
			line += " | route refused " + res2.error
	print(line)
	print("    ", words)
	if OS.get_environment("SHOW") != "":
		print("    route: ", " ".join(route))
	return not route.is_empty()


## Steps the closer a frame's share at a time, as the track tool does.
## Returns the frames it took.
func _run(c: TrackCloser) -> int:
	var frames: int = 0
	while not c.finished and frames < 100000:
		frames += 1
		var t0: int = Time.get_ticks_usec()
		while not c.step():
			if Time.get_ticks_usec() - t0 >= FRAME_US:
				break
	return frames
