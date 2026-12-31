# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Close circuit on the layouts a beginner builds: the Clover Meadow case the
## lead found, then seeded random ones (a station, a climb on the lift, a turn
## at the top, a drop, sometimes a turn or a trim brake at the bottom) of
## every coaster type, on land with bumps and trees, some in tight spots. For
## each it times the search, builds the way home, runs the test and says
## whether guests would ride it. From the repo root:
##     bash scripts/cpu.sh 900 --path . --script res://tests/track/close_bench.gd
## Optional after "--": n=30 (random layouts), seed=1 (the first seed),
## clover=0 (leave the Clover case out), show=1 (every route's pieces),
## reps=3 (each search three times, keeping the least times: the ones the
## machine's other work disturbed least).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Designs: GDScript = preload("res://tests/track/test_track_designs.gd")

## The lead's case (2026-12-24): station at (32, 35) facing north.
const CLOVER_PIECES: PackedStringArray = ["straight", "slope_0_1_long:lift", "slope_1_1:lift", "slope_1_1:lift",
	"slope_1_0_long:lift", "bank_0_r1", "curve_large_r_b1", "curve_large_r_b1", "bank_r1_0", "slope_0_m1_long",
	"slope_m1_m1", "slope_m1_m1"]
const TREES: PackedStringArray = ["tree_maple", "tree_birch", "tree_blossom"]
## The search's share of a frame, as in the track tool (SEARCH_SHARE_US).
const FRAME_US: int = 8000

var args: Dictionary = {}
var rows: Array[Dictionary] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if str(args.get("clover", "1")) != "0":
		_clover()
	if args.has("seeds"):
		for one: String in str(args["seeds"]).split(","):
			_random(int(one))
		_table()
		quit()
		return
	var want: int = int(args.get("n", "30"))
	var s: int = int(args.get("seed", "1"))
	var tries: int = 0
	while rows.size() < want + (2 if str(args.get("clover", "1")) != "0" else 0) and tries < want * 4:
		_random(s)
		s += 1
		tries += 1
	_table()
	quit()


# The Clover case ------------------------------------------------------------------

func _clover_park(lib: DefLibrary) -> Park:
	var p: Park = Park.new(lib, 11)
	p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
	p.finance.add(p, "L01", 100000000)
	return p


func _clover() -> void:
	var lib: DefLibrary = Fx.library()
	for trim: bool in [false, true]:
		var p: Park = _clover_park(lib)
		var at: Vector2i = Vector2i(32, 35)
		var z: int = 0
		for i: int in 6:
			z = maxi(z, p.world.tile_top(at + World.DIRS[0] * i))
		var res: CommandResult = p.execute(TrackArea.track_start("looping_coaster", at.x, at.y, z, 0, 6))
		if not res.ok:
			print("clover: no station: ", res.error)
			return
		var id: int = int(res.data["id"])
		for item: String in CLOVER_PIECES:
			var parts: PackedStringArray = item.split(":")
			var built: CommandResult = p.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else ""))
			if not built.ok:
				print("clover: %s refused: %s" % [item, built.error])
				return
		if trim:
			# A trim brake first, as a player might add to slow the train.
			Fx.until_level(p, id, 0, 0)
			p.execute(TrackArea.track_build(id, true, "straight", "brake", 60))
		_close(p, id, "clover+trim" if trim else "clover", "looping_coaster")


# Random beginner layouts -------------------------------------------------------

func _random(s: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = s
	var types: Array = Designs.TYPES
	var type: String = str((types[rng.randi() % types.size()] as Array)[0])
	var p: Park = Fx.park(64)
	# Bumps in the land.
	for b: int in rng.randi_range(0, 3):
		var c: Vector2i = Vector2i(rng.randi_range(8, 56), rng.randi_range(8, 56))
		var r: float = rng.randf_range(4.0, 9.0)
		var h: float = rng.randf_range(1.0, 4.0)
		for y: int in range(c.y - 10, c.y + 11):
			for x: int in range(c.x - 10, c.x + 11):
				var d: float = Vector2(x - c.x, y - c.y).length()
				if d < r:
					p.world.set_corner(x, y, maxi(p.world.corner(x, y), roundi(h * (1.0 - d / r))))
	# The station, somewhere on the middle of the map.
	var tight: bool = rng.randf() < 0.5
	var dir: int = rng.randi_range(0, 3)
	var at: Vector2i = Vector2i(rng.randi_range(22, 42), rng.randi_range(22, 42))
	var length: int = rng.randi_range(4, 7)
	var z: int = 0
	for i: int in length:
		z = maxi(z, p.world.tile_top(at + World.DIRS[dir] * i))
	var res: CommandResult = p.execute(TrackArea.track_start(type, at.x, at.y, z, dir, length))
	if not res.ok:
		return
	var id: int = int(res.data["id"])
	var r_: Ride = p.rides.ride(id)
	var t: TrackRide = r_.track
	# Trees: many and close in a tight spot, a few far off in a wide one.
	var count: int = rng.randi_range(40, 70) if tight else rng.randi_range(8, 20)
	var reach: int = 9 if tight else 16
	@warning_ignore("integer_division")
	var center: Vector2i = at + World.DIRS[dir] * (length / 2)
	for k: int in count:
		var tile: Vector2i = center + Vector2i(rng.randi_range(-reach, reach), rng.randi_range(-reach, reach))
		if not p.world.in_map(tile):
			continue
		var low: int = p.world.tile_low(tile)
		if p.world.is_clear(tile, low, low + 8):
			p.world.add_scenery(TREES[k % TREES.size()], tile, 1, 0, low, low + 8, 0, 0, 0, true)
	var side: int = 1 if rng.randf() < 0.5 else -1
	for i: int in rng.randi_range(0, 2):
		Fx.build(p, id, 0, 0, 0)
	# The climb, on the lift.
	var climb: int = rng.randi_range(6, mini(20, int(TrackArea._f(r_.def.track, "max_height", 20.0)) - 2))
	var guard: int = 0
	while int(t.end_state(true)["z"]) < z + climb and guard < 14:
		var got: String = Fx.build(p, id, 0, 1, 0, "medium", "", "lift")
		if got == "" or got.begins_with("!"):
			return
		guard += 1
	Fx.until_level(p, id, 0, 0, 4, "lift")
	# The turn at the top: half way round, or a quarter, at a size the type has.
	var sizes: PackedStringArray = PackedStringArray()
	for size: String in ["small", "medium", "large"]:
		if TrackBuilder.size_allowed(r_.def, size):
			sizes.append(size)
	var size: String = sizes[rng.randi() % sizes.size()]
	var bank: int = 0
	if rng.randf() < 0.5 and TrackBuilder.bank_allowed(r_.def, 1):
		bank = side
	var quarters: int = 2 if rng.randf() < 0.75 else 1
	var start_dir: int = int(t.end_state(true)["dir"])
	var goal_dir: int = (start_dir + side * quarters + 4) % 4
	guard = 0
	while guard < 6 and int(t.end_state(true)["dir"]) != goal_dir:
		var got: String = Fx.build(p, id, side, 0, bank, size)
		if got == "" or got.begins_with("!"):
			return
		guard += 1
	Fx.until_level(p, id, 0, 0)
	# The drop, down to a few meters over the station.
	var stop: int = z + rng.randi_range(0, 6)
	guard = 0
	while int(t.end_state(true)["z"]) > stop + 4 and guard < 12:
		var got: String = Fx.build(p, id, 0, -1, 0)
		if got == "" or got.begins_with("!"):
			break
		guard += 1
	Fx.until_level(p, id, 0, 0)
	if rng.randf() < 0.3:
		# A turn at the bottom, flat, at the size picked above. At speed that
		# can be rough before the way home starts: the table marks it.
		Fx.build(p, id, side, 0, 0, size)
		Fx.until_level(p, id, 0, 0)
	if rng.randf() < 0.25:
		p.execute(TrackArea.track_build(id, true, "straight", "brake", 60))
	if t.is_circuit_complete() or t.segments.size() < 6:
		return
	_close(p, id, "seed %d%s" % [s, " tight" if tight else ""], type)


# Closing and judging --------------------------------------------------------------

func _close(p: Park, id: int, label: String, type: String) -> void:
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	var row: Dictionary = {"label": label, "type": type, "v": t.end_speed(), "found": false, "ok": false, "ms": 0, "why": ""}
	var pre: Dictionary = t.walk_from(1)
	row["pre"] = float(pre["g_lat"]) > TrackCloser.RIDE.x or float(pre["g_vert"]) > TrackCloser.RIDE.y or float(pre["g_vert_min"]) < TrackCloser.RIDE.z
	if str(args.get("diag", "0")) != "0":
		_diag(p, r)
	if str(args.get("parts", "0")) != "0":
		_parts(p, r)
	# The search as the track tool runs it: steps until its share of a frame
	# is used, frame after frame. Times the worst frame and the worst single
	# step; then builds the same command close_circuit gives.
	var closer: TrackCloser = null
	for rep_i: int in maxi(1, int(args.get("reps", "1"))):
		var t0: int = Time.get_ticks_usec()
		var c: TrackCloser = TrackCloser.new(p, id)
		var worst_frame: int = 0
		var worst_step: int = 0
		var frames: int = 0
		var worst_at: String = ""
		var done: bool = false
		while not done:
			var f0: int = Time.get_ticks_usec()
			frames += 1
			while true:
				var what: String = "%s%s%s" % [TrackCloser.Phase.keys()[c._phase], " make" if c._needs_search else "", " search" if c._search != null else ""]
				var s0: int = Time.get_ticks_usec()
				done = c.step()
				var now: int = Time.get_ticks_usec()
				if now - s0 > worst_step:
					worst_at = "%s -> %s" % [what, TrackCloser.Phase.keys()[c._phase]]
				worst_step = maxi(worst_step, now - s0)
				if done or now - f0 >= FRAME_US:
					break
			worst_frame = maxi(worst_frame, Time.get_ticks_usec() - f0)
		var ms: int = (Time.get_ticks_usec() - t0) / 1000
		if closer == null:
			closer = c
			row["ms"] = ms
			row["frame"] = worst_frame
			row["step"] = worst_step
			row["frames"] = frames
			row["worst_at"] = worst_at
		else:
			row["ms"] = mini(int(row["ms"]), ms)
			row["frame"] = mini(int(row["frame"]), worst_frame)
			if worst_step < int(row["step"]):
				row["step"] = worst_step
				row["worst_at"] = worst_at
	row["how"] = closer.how
	row["trace"] = " | ".join(closer.trace)
	var close: Dictionary = TrackBuilder.route_command(p, id, closer.route)
	rows.append(row)
	if close.is_empty():
		row["why"] = "no route"
		return
	row["found"] = true
	var ids: PackedStringArray = PackedStringArray()
	for c: Variant in close.get("commands", []):
		var d: Dictionary = c
		ids.append(str(d["piece"]) + (":" + str(d["modifier"]) if str(d["modifier"]) != "" else ""))
	row["route"] = " ".join(ids)
	row["n"] = ids.size()
	if not p.execute(close).ok or not t.is_circuit_complete():
		row["why"] = "does not build"
		return
	Fx.run_test(p, id)
	var m: RideMeasurements = t.measurements
	var i_hi: float = 10.0
	for e: Variant in Designs.TYPES:
		if str((e as Array)[0]) == type:
			i_hi = float(((e as Array)[3] as Array)[3])
	row["I"] = r.intensity / 100.0
	row["lat"] = m.g_lateral if m != null else 0.0
	row["gv"] = m.g_vertical_max if m != null else 0.0
	var bad: PackedStringArray = PackedStringArray()
	if r.test_fail != "":
		bad.append(r.test_fail)
	for line: String in r.why:
		if line.contains("Lateral") or line.contains("Vertical forces") or line.contains("Negative g"):
			bad.append(line)
	if r.intensity / 100.0 > i_hi:
		bad.append("I %.2f over %.1f" % [r.intensity / 100.0, i_hi])
	row["ok"] = bad.is_empty()
	row["why"] = "; ".join(bad)
	if bool(row["pre"]):
		row["why"] = "(rough before closing) " + str(row["why"])
	if str(args.get("prof", "0")) != "0":
		var j0: int = Time.get_ticks_usec()
		var j: Dictionary = TrackCloser.judge(t, PackedStringArray())
		print("    judge of the closed track: %d us %s" % [Time.get_ticks_usec() - j0, str(j)])


func _table() -> void:
	print("")
	print("%-18s %-22s %5s %-9s %4s %6s %5s %5s %6s %6s %6s %6s %s" % ["case", "type", "v", "found", "n", "I", "lat", "g_v", "ms", "frames", "frame", "step", "result"])
	var found: int = 0
	var ok: int = 0
	var worst: int = 0
	var worst_frame: int = 0
	var worst_step: int = 0
	for row: Dictionary in rows:
		found += 1 if bool(row["found"]) else 0
		ok += 1 if bool(row["ok"]) else 0
		worst = maxi(worst, int(row["ms"]))
		worst_frame = maxi(worst_frame, int(row.get("frame", 0)))
		worst_step = maxi(worst_step, int(row.get("step", 0)))
		print("%-18s %-22s %5.1f %-9s %4d %6.2f %5.2f %5.2f %6d %6d %6.1f %6.1f %s" % [row["label"], row["type"], row["v"], str(row.get("how", "yes" if row["found"] else "no")),
			int(row.get("n", 0)), float(row.get("I", 0.0)), float(row.get("lat", 0.0)), float(row.get("gv", 0.0)), int(row["ms"]), int(row.get("frames", 0)),
			float(row.get("frame", 0)) / 1000.0, float(row.get("step", 0)) / 1000.0, "rideable" if row["ok"] else str(row["why"])])
		if str(args.get("show", "0")) != "0":
			if row.has("route"):
				print("    ", row["route"])
			print("    ", row.get("trace", ""), "; worst step at ", row.get("worst_at", ""))
	print("")
	print("CLOSE BENCH: %d cases, %d found, %d rideable, worst search %d ms, worst frame %.1f ms, worst step %.1f ms" % [rows.size(), found, ok, worst, worst_frame / 1000.0, worst_step / 1000.0])


## How long the parts of the search take on this layout, in microseconds.
func _parts(p: Park, r: Ride) -> void:
	var t0: int = Time.get_ticks_usec()
	var sh: TrackCloser.Shared = TrackCloser.Shared.new(p, r, 0, TrackCloser.MARGIN, {})
	var made: int = Time.get_ticks_usec() - t0
	var worst: int = 0
	var calls: int = 0
	var total: int = 0
	var stage_us: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
	while not sh.done:
		var stage: int = sh._stage
		var s0: int = Time.get_ticks_usec()
		sh.build(TrackCloser.STEP)
		var dt: int = Time.get_ticks_usec() - s0
		worst = maxi(worst, dt)
		total += dt
		calls += 1
		stage_us[mini(stage, 4)] += dt
	print("  shared stages: %s" % str(stage_us))
	print("  shared: new %d, build %d calls, %d in all, worst call %d (window %dx%d)" % [made, calls, total, worst, sh.w, sh.h])
	for cfg: Array in [["plain", false, false, false, false, 20], ["gentle", true, true, false, true, 30], ["trims", true, false, true, true, 30]]:
		var s1: int = Time.get_ticks_usec()
		var s: TrackCloser.Search = TrackCloser.Search.new(p, r, sh, cfg[1], cfg[2], cfg[3], cfg[4], 0, cfg[5], false, 1500)
		var setup: int = Time.get_ticks_usec() - s1
		var w2: int = 0
		var runs: int = 0
		var tot2: int = 0
		var spikes: PackedStringArray = PackedStringArray()
		while s.status != TrackCloser.Search.EMPTY and runs < int(args.get("runs", "1500")):
			var size0: int = s.n_x.size()
			var s2: int = Time.get_ticks_usec()
			s.run(1)
			var dt2: int = Time.get_ticks_usec() - s2
			w2 = maxi(w2, dt2)
			tot2 += dt2
			runs += 1
			if dt2 > 1500:
				spikes.append("%d us at %d->%d nodes, best %d, seen %d" % [dt2, size0, s.n_x.size(), s._best.size(), s._seen.size()])
		print("    spikes: ", "; ".join(spikes))
		var c0: int = Time.get_ticks_usec()
		var nb: int = s._bx.size()
		s._bx.clear()
		var c1: int = Time.get_ticks_usec()
		var nbest: int = s._best.size()
		s._best.clear()
		var c2: int = Time.get_ticks_usec()
		s._e_node.clear()
		s._tail_of.clear()
		var c3: int = Time.get_ticks_usec()
		s = null
		var c4: int = Time.get_ticks_usec()
		print("    free: boxes %d (%d) us, best %d (%d) us, buckets %d us, the rest %d us" % [c1 - c0, nb, c2 - c1, nbest, c3 - c2, c4 - c3])
		print("  %s: new %d, %d runs of %d nodes, %d in all (%.0f per node), worst run %d" % [cfg[0], setup, runs, TrackCloser.STEP, tot2, float(tot2) / maxf(1.0, float(s.popped)), w2])
	var j0: int = Time.get_ticks_usec()
	TrackCloser.judge(r.track, PackedStringArray(["straight"]))
	print("  judge: %d" % (Time.get_ticks_usec() - j0))


## Why a search might stop at once: the ends, the guide and the height table.
func _diag(p: Park, r: Ride) -> void:
	var t: TrackRide = r.track
	var start: Dictionary = t.end_state(true)
	var goal: TrackSegment = t.segments[t.front_count + 1] if t.back_count > 0 else t.segments[0]
	print("  end %s, goal tile %s dir %d z %d slope %d bank %d, hangs %s, above %.1f below %.1f" % [str(start), str(goal.tile_in), goal.dir_in, goal.z_in, goal.slope_in, goal.bank_in, str(t.hangs()), t.clearance_above(), t.clearance_below()])
	var flat: Array[TrackPiece] = []
	var moves: Array[TrackPiece] = []
	for id: String in ["straight", "slope_0_1", "slope_1_1", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_0", "curve_small_l", "curve_small_r", "curve_medium_l", "curve_medium_r", "curve_large_l", "curve_large_r"]:
		var pc: TrackPiece = TrackCatalog.piece(id)
		if pc != null and TrackBuilder.climb_allowed(r.def, pc, true) and TrackBuilder.piece_allowed(p, r.def, pc):
			moves.append(pc)
			if pc.slope_in == 0 and pc.slope_out == 0:
				flat.append(pc)
	var names: PackedStringArray = PackedStringArray()
	for pc: TrackPiece in moves:
		names.append(pc.id)
	print("  moves: ", " ".join(names))
	var st: Vector2i = start["tile"]
	var lo: Vector2i = Vector2i(mini(goal.tile_in.x, st.x), mini(goal.tile_in.y, st.y)) - Vector2i(10, 10)
	var hi: Vector2i = Vector2i(maxi(goal.tile_in.x, st.x), maxi(goal.tile_in.y, st.y)) + Vector2i(10, 10)
	var w: int = hi.x - lo.x + 1
	var guide: PackedInt32Array = TrackBuilder._guide(p.world, flat, lo, w, hi.y - lo.y + 1, goal.tile_in, goal.dir_in)
	print("  guide at the end: %d" % guide[((st.y - lo.y) * w + st.x - lo.x) * 4 + int(start["dir"])])
