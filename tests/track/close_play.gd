# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Close circuit the way a player gets to it, with the builder's buttons only.
## For every coaster type, seeded tries of: Build station (turned a random
## number of quarters), a lift or a launch, three to six pieces picked from
## the type's own buttons, then the Close circuit button. All of it goes
## through the track tool (TrackTool on a ToolHost with the fake view of
## tests/tools/fakes/rig.gd), on flat open land with nothing in the way. The
## player stops the lift short of the type's limit, takes pieces off with
## Demolish last when stuck, plans a drop when above DROP_ABOVE (and once
## more before Close), mostly goes down when high, holds Build on slopes,
## and taps the button that offers a lift for a climb the train cannot make. The search runs as in the game, a share of each frame.
## Prints a line for every try with no way home or no Close button, then a
## table per type: tries, closed, no Close button, the worst search time,
## and the words shown when there was no way. From the repo root:
##     bash scripts/cpu.sh 1500 --path . --script res://tests/track/close_play.gd
## Optional after "--": types=a,b (only these), n=8 (tries a type), seed=1
## (the first seed), show=1 (every try, not only the ones with no way),
## deep=1 (after no way, whether a plain search with a far larger budget
## finds one), hidden=1 (when Close is not offered only because the end is
## over TrackQueries.CLOSE_RISE above the station, whether the search would
## find a way).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## Tiles a side of the flat land.
const MAP: int = 96
## Screen pixels a tile in the fake view (FakeView.SCALE).
const VIEW_SCALE: float = 40.0
## Milliseconds a frame, for the tool's clock.
const FRAME_MS: int = 16
## Frames a search may take before the try gives up on it.
const MAX_FRAMES: int = 3000
## Meters above the ground (the station's height) where the player plans a
## drop before anything else.
const DROP_ABOVE: int = 20
## Tiles to the edge of the map ahead where the player stops climbing,
## and where the player turns back before any other move.
const EDGE_ROOM: int = 28

var args: Dictionary = {}
## Per type, in the order run: {"tries", "closed", "ms", "frames",
## "no_button", "words": {text: count}}.
var table: Dictionary = {}
var order: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var lib: DefLibrary = Fx.library()
	var types: PackedStringArray = PackedStringArray()
	if args.has("types"):
		types = str(args["types"]).split(",")
	else:
		var ids: Array = lib.rides.keys()
		ids.sort()
		for id: Variant in ids:
			var d: RideDef = lib.rides[id]
			if d.kind == "tracked" and d.category == "coaster":
				types.append(str(id))
	var n: int = int(args.get("n", "8"))
	var first: int = int(args.get("seed", "1"))
	for type: String in types:
		for i: int in n:
			_try(type, first + i)
	_table()
	quit()


func _row_for(type: String) -> Dictionary:
	if not table.has(type):
		table[type] = {"tries": 0, "closed": 0, "ms": 0, "frames": 0, "no_button": 0, "words": {}}
		order.append(type)
	return table[type]


func _end(ride: Ride, front: bool = true) -> Dictionary:
	return ride.track.end_state(front)


## Keys of an options group whose state is "ok", as ints when they look like
## ints, sorted.
func _ok_keys(group: Variant) -> Array:
	var out: Array = []
	if not (group is Dictionary):
		return out
	var keys: Array = (group as Dictionary).keys()
	keys.sort()
	for k: Variant in keys:
		var v: Variant = (group as Dictionary)[k]
		if v is Dictionary and str((v as Dictionary).get("state", "ok")) != "ok":
			continue
		out.append(k)
	return out


func _pick(rng: RandomNumberGenerator, list: Array) -> Variant:
	return list[rng.randi_range(0, list.size() - 1)]


## Tiles from the open end to the edge of the map, straight ahead.
func _room_ahead(ride: Ride) -> int:
	var e: Dictionary = _end(ride)
	var tile: Vector2i = e["tile"]
	match int(e["dir"]):
		0:
			return tile.y
		1:
			return MAP - 1 - tile.x
		2:
			return MAP - 1 - tile.y
	return tile.x


func _last_piece(ride: Ride) -> String:
	var t: TrackRide = ride.track
	if t.segments.is_empty() or t.front_count < 0 or t.front_count >= t.segments.size():
		return "?"
	var seg: TrackSegment = t.segments[t.front_count]
	return seg.piece + (":lift" if seg.flags & TrackSegment.FLAG_LIFT != 0 else "") + (":launch" if seg.flags & TrackSegment.FLAG_LAUNCH != 0 else "")


## Curves to the side the station is on while the open end heads away from
## it (a press may build the bank into a curve first), then Straight again.
## The side is picked once, as a player does: heading straight away, at
## random. Returns the pieces built.
func _turn_back(rng: RandomNumberGenerator, track: TrackTool, ride: Ride) -> PackedStringArray:
	var pieces: PackedStringArray = PackedStringArray()
	var e: Dictionary = _end(ride)
	var ahead: Vector2i = World.DIRS[int(e["dir"])]
	var to: Vector2i = (_end(ride, false)["tile"] as Vector2i) - (e["tile"] as Vector2i)
	var cross: int = ahead.x * to.y - ahead.y * to.x
	var side: int = (1 if cross > 0 else -1) if cross != 0 else (1 if rng.randi_range(0, 1) == 0 else -1)
	for k: int in 6:
		if not track.end_points_away():
			break
		track.select("turn", side)
		var turned: bool = false
		for size: String in ["large", "medium", "small"]:
			track.select("size", size)
			if track.build():
				pieces.append(_last_piece(ride))
				turned = true
				break
		if not turned:
			break
	track.select("turn", 0)
	return pieces


## Down from high up, as a player plans a drop: level out first if still
## climbing or banked, then Down (often steep when the type has it), held
## while the next piece leaves room to level out a few meters above the
## ground, then Flat. When Flat is refused the last two pieces come off and
## Flat is tried again from higher up. Returns the words for the log.
func _drop(rng: RandomNumberGenerator, track: TrackTool, ride: Ride, steep_family: bool) -> String:
	var pieces: PackedStringArray = PackedStringArray()
	if int(_end(ride)["bank"]) != 0:
		track.select("bank", 0)
		if track.build():
			pieces.append(_last_piece(ride))
	if int(_end(ride)["slope"]) > 0:
		track.select("slope", 0)
		for j: int in 6:
			if int(_end(ride)["slope"]) <= 0 or not track.build():
				break
			pieces.append(_last_piece(ride))
	# Heading away from the station (and so toward the edge of the map, past
	# a long lift), a player turns back toward it first.
	pieces.append_array(_turn_back(rng, track, ride))
	if int(_end(ride)["bank"]) != 0:
		track.select("bank", 0)
		if track.build():
			pieces.append(_last_piece(ride))
	# At the large size the slope changes are the long ones (a 52 m way out
	# of a steep drop), so a player picks a smaller size to come down.
	track.select("size", "medium")
	var target: int = rng.randi_range(2, 8)
	track.select("slope", -1)
	if not track.build():
		return "drop: no (%s)" % str(track.readout().get("line1", ""))
	pieces.append(_last_piece(ride))
	var steep: bool = steep_family and rng.randf() < 0.7 and _ok_keys(track.options().get("slopes", {})).has(-2)
	if steep:
		track.select("slope", -2)
	# Meters a piece goes down, and what levelling out takes after it at the
	# medium size: slope_m2_m1 and slope_m1_0 from steep, slope_m1_0 from
	# gentle.
	var each: int = 8 if steep else 2
	var room: int = 15 if steep else 3
	var n: int = 0
	while int(_end(ride)["z"]) - each >= target + room and n < 30:
		if not track.build():
			break
		pieces.append(_last_piece(ride))
		n += 1
	track.select("slope", 0)
	for j: int in 8:
		if int(_end(ride)["slope"]) == 0:
			break
		if track.build():
			pieces.append(_last_piece(ride))
		else:
			track.demolish_last()
			track.demolish_last()
			pieces.append("(demolish last x2)")
	return "drop to %d m: %s" % [int(_end(ride)["z"]), " ".join(pieces)]


func _try(type: String, s: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%s %d" % [type, s])
	var p: Park = Fx.park(MAP)
	var rig: Variant = Rig.new(p)
	var host: ToolHost = rig.host
	@warning_ignore("integer_division")
	var mid: float = (MAP / 2 + 0.5) * VIEW_SCALE
	host.set_free_view(Rect2(mid - 320.0, mid - 320.0, 640.0, 640.0))
	host.start_track(type)
	var track: TrackTool = host.track
	var log: PackedStringArray = PackedStringArray()
	var turns: int = rng.randi_range(0, 3)
	for k: int in turns:
		track.select("turn", 1)
	var row: Dictionary = _row_for(type)
	if not track.build():
		log.append("no station: %s" % str(track.readout().get("line1", "")))
		print("  %s seed %d: %s" % [type, s, " | ".join(log)])
		rig.free_all()
		return
	var ride: Ride = p.rides.ride(track.ride_id)
	var d: RideDef = ride.def
	var fams: Array = d.track.get("families", []) as Array
	var lift: bool = fams.has("chain_lift")
	var launch: bool = fams.has("launch")
	if lift and launch:
		if rng.randi_range(0, 1) == 0:
			lift = false
		else:
			launch = false
	var limit: float = float(d.track.get("max_height", 40.0))
	if launch:
		track.select("modifier", "launch")
		var want: int = rng.randi_range(2, 4)
		var built: int = 0
		while built < want and track.build():
			built += 1
		if str(track.selection.get("modifier", "")) == "launch":
			track.select("modifier", "launch")
		log.append("launch x%d" % built)
	elif lift:
		# Up: the lift comes on by itself on the first climb. A player stops
		# short of the type's limit, picks Flat over the top, and takes a
		# piece off with Demolish last when the top piece leaves no room.
		var target: float = clampf(limit * rng.randf_range(0.3, 0.8), 6.0, maxf(6.0, limit - 14.0))
		var steep: bool = fams.has("steep_slope") and rng.randi_range(0, 1) == 0
		track.select("slope", 1)
		var climb: PackedStringArray = PackedStringArray()
		# A player sees the edge of the map coming and tops out before it, with
		# room left to level out, turn back and drop.
		while float(int(_end(ride)["z"])) < target and climb.size() < 40 and _room_ahead(ride) > EDGE_ROOM:
			if steep and climb.size() == 1:
				track.select("slope", 2)
			if not track.build():
				break
			climb.append(_last_piece(ride))
		track.select("slope", 0)
		for j: int in 8:
			if int(_end(ride)["slope"]) == 0:
				break
			if track.build():
				climb.append(_last_piece(ride))
			else:
				# The top two pieces off, then Flat again from lower down.
				track.demolish_last()
				track.demolish_last()
				climb.append("(demolish last x2)")
		if str(track.selection.get("modifier", "")) == "lift":
			track.select("modifier", "lift")
		log.append("lift to %d m: %s" % [int(_end(ride)["z"]), " ".join(climb)])
	# Three to six pieces from the type's own buttons. A press the builder
	# refuses is followed by another press, as a player does.
	var want_pieces: int = rng.randi_range(3, 6)
	var got: int = 0
	var presses: int = 0
	var refused: int = 0
	var base_count: int = ride.track.segments.size()
	while got < want_pieces and presses < 30:
		presses += 1
		# Four refusals in a row: Demolish last, as a stuck player does, but
		# only a piece of this part.
		if refused >= 4 and ride.track.segments.size() > base_count:
			track.demolish_last()
			log.append("(demolish last)")
			got = maxi(0, got - 1)
			refused = 0
		# Close to the edge of the map, a player turns back toward the station,
		# levelling out first (no curve turns on a steep slope). Where no turn
		# fits, the player takes pieces off and tries again.
		if _room_ahead(ride) <= EDGE_ROOM and track.end_points_away():
			var back: PackedStringArray = PackedStringArray()
			for k: int in 4:
				if k > 0:
					if ride.track.segments.size() <= k + 1:
						break
					for j: int in k:
						track.demolish_last()
					back.append("(demolish last x%d)" % k)
				if int(_end(ride)["slope"]) != 0:
					track.select("turn", 0)
					track.select("slope", 0)
					for j: int in 6:
						if int(_end(ride)["slope"]) == 0 or not track.build():
							break
						back.append(_last_piece(ride))
				var turned: PackedStringArray = _turn_back(rng, track, ride)
				back.append_array(turned)
				if not turned.is_empty():
					break
			log.append("turn back: %s" % (" ".join(back) if not back.is_empty() else "no"))
			got += 1
			continue
		# Above DROP_ABOVE a player plans a drop next.
		if int(_end(ride)["z"]) > DROP_ABOVE:
			log.append(_drop(rng, track, ride, fams.has("steep_slope")))
			got += 1
			continue
		var opts: Dictionary = track.options()
		var r: float = rng.randf()
		var what: String = ""
		var element: String = ""
		if r < 0.3:
			var turn: int = rng.randi_range(-1, 1)
			track.select("turn", turn)
			what = "turn %d" % turn
		elif r < 0.62:
			var slopes: Array = _ok_keys(opts.get("slopes", {}))
			# High up, a player mostly goes down.
			if int(_end(ride)["z"]) > 16 and rng.randf() < 0.7:
				slopes = slopes.filter(func(v: Variant) -> bool: return int(v) < 0)
			if slopes.is_empty():
				continue
			var sl: int = int(_pick(rng, slopes))
			if absi(sl) == 3:
				# Vertical: Up (or Down) steep, then the same again.
				track.select("slope", 2 * signi(sl))
				track.select("slope", 2 * signi(sl))
			else:
				track.select("slope", sl)
			what = "slope %d" % sl
		elif r < 0.77:
			var els: Array = []
			for e: Variant in opts.get("elements", []):
				if str((e as Dictionary).get("state", "")) == "ok":
					els.append(str((e as Dictionary)["id"]))
			if els.is_empty():
				continue
			element = str(_pick(rng, els))
			track.select("element", element)
			what = "element %s" % element
		elif r < 0.87:
			var banks: Array = _ok_keys(opts.get("banks", {}))
			if banks.is_empty():
				continue
			var b: int = int(_pick(rng, banks))
			track.select("bank", b)
			what = "bank %d" % b
		else:
			var sizes: Array = _ok_keys(opts.get("sizes", {}))
			if sizes.is_empty():
				continue
			var size: String = str(_pick(rng, sizes))
			track.select("size", size)
			what = "size %s" % size
		var pieces: PackedStringArray = PackedStringArray()
		# Build is held for a run of slope pieces, tapped once for the rest;
		# an element takes the pieces that lead up to it.
		var taps: int = 1
		if not element.is_empty():
			taps = 5
		elif what.begins_with("slope"):
			taps = rng.randi_range(1, 3)
		for j: int in taps:
			if not bool(track.info().get("ok", false)) or not track.build():
				break
			pieces.append(_last_piece(ride))
			if not element.is_empty() and str(track.selection.get("element", "")).is_empty():
				break
		if pieces.is_empty():
			refused += 1
			log.append("%s: no (%s)" % [what, str(track.readout().get("line1", ""))])
			if not element.is_empty() and str(track.selection.get("element", "")) == element:
				track.select("element", element)
		else:
			refused = 0
			got += 1
			log.append("%s: %s" % [what, " ".join(pieces)])
	# Still high up: down before closing, as a player does.
	if int(_end(ride)["z"]) > DROP_ABOVE:
		log.append(_drop(rng, track, ride, fams.has("steep_slope")))
	var e: Dictionary = _end(ride)
	var b: Dictionary = _end(ride, false)
	var t_e: Vector2i = e["tile"]
	var t_b: Vector2i = b["tile"]
	var end_text: String = "end (%d,%d) z %d dir %d slope %d bank %d, %d pieces, station end (%d,%d) z %d dir %d" % [
		t_e.x, t_e.y, int(e["z"]), int(e["dir"]), int(e["slope"]), int(e["bank"]), ride.track.segments.size(),
		t_b.x, t_b.y, int(b["z"]), int(b["dir"])]
	row["tries"] = int(row["tries"]) + 1
	# A climb the train cannot make shows "Make this climb a lift" where
	# Close would be: a player taps it first.
	if track.context_action() == "lift_climb":
		track.run_context()
		log.append("(Make this climb a lift)")
	var ctx: String = track.context_action()
	if ctx != "close":
		row["no_button"] = int(row["no_button"]) + 1
		var gap: Vector3 = Vector3.ZERO
		var here: Variant = track.queries.build_point(p, ride.id, true).get("pos")
		var there: Variant = track.queries.build_point(p, ride.id, false).get("pos")
		if here is Vector3 and there is Vector3:
			gap = (here as Vector3) - (there as Vector3)
		var why_not: String = "%d m above the station, %d m away" % [roundi(gap.y), roundi(Vector2(gap.x, gap.z).length())]
		var words: String = "(no Close button%s)" % (": " + ctx if not ctx.is_empty() else "")
		(row["words"] as Dictionary)[words] = int((row["words"] as Dictionary).get(words, 0)) + 1
		# With hidden=1: would the search have found a way, had Close been
		# there?
		if str(args.get("hidden", "0")) != "0" and ctx.is_empty() and absf(gap.y) > TrackQueries.CLOSE_RISE and Vector2(gap.x, gap.z).length() <= TrackQueries.CLOSE_REACH:
			var t1: int = Time.get_ticks_msec()
			var hc: TrackCloser = TrackCloser.new(p, ride.id)
			var way: PackedStringArray = hc.run_all()
			why_not += "; the search alone: %s in %d ms (walled \"%s\")" % ["%d pieces" % way.size() if not way.is_empty() else "none",
				Time.get_ticks_msec() - t1, hc.why]
		print("  %s seed %d: %s | %s | %s, %s" % [type, s, " | ".join(log), end_text, words, why_not])
		rig.free_all()
		return
	var before: int = (rig.notices as PackedStringArray).size()
	var ms: int = 0
	var frames: int = 0
	var found: bool = false
	# Close; and when the train stops first, the repair the button then
	# offers, and Close again.
	for round_i: int in 2:
		var t0: int = Time.get_ticks_usec()
		track.run_context()
		frames = 0
		while track.is_searching() and frames < MAX_FRAMES:
			rig.advance(FRAME_MS)
			frames += 1
		ms = (Time.get_ticks_usec() - t0) / 1000
		if ms > int(row["ms"]):
			row["ms"] = ms
			row["frames"] = frames
		found = track.context_action() == "cancel_route"
		if found or round_i == 1 or track.context_action() != "stall_repair":
			break
		track.run_context()
		log.append("(stall repair: %s)" % ("close next" if track.context_action() == "close" else track.context_action()))
		if track.context_action() != "close":
			break
	var closed: bool = false
	if found:
		track.build()
		closed = ride.track.is_circuit_complete()
	if closed:
		row["closed"] = int(row["closed"]) + 1
		if str(args.get("show", "0")) != "0":
			print("  %s seed %d: closed in %d ms, %d frames | %s | %s" % [type, s, ms, frames, " | ".join(log), end_text])
		rig.free_all()
		return
	var said: PackedStringArray = PackedStringArray()
	var notices: PackedStringArray = rig.notices
	for i: int in range(before, notices.size()):
		said.append(notices[i])
	var words2: String = " / ".join(said) if not said.is_empty() else ("(a way, but Build did not close it)" if found else "(nothing said)")
	(row["words"] as Dictionary)[words2] = int((row["words"] as Dictionary).get(words2, 0)) + 1
	# What the search did, from the same start, at once.
	var c: TrackCloser = TrackCloser.new(p, ride.id)
	c.run_all()
	var walled: String = TrackCloser.walled(p, ride)
	print("  %s seed %d: NO WAY in %d ms, %d frames | %s | %s | walled \"%s\", away %s | %s | nodes %d, why \"%s\" | %s" % [
		type, s, ms, frames, " | ".join(log), end_text, walled, str(track.end_points_away()),
		words2, c.nodes, c.why, " ; ".join(c.trace)])
	if str(args.get("deep", "0")) != "0" and walled.is_empty():
		_deep(p, ride)
	if walled == "front":
		_front(p, ride)
	rig.free_all()


## For an end walled in: what the builder says to each piece a search may
## start with there. When the builder takes one, walled was wrong.
func _front(p: Park, ride: Ride) -> void:
	var t: TrackRide = ride.track
	var start: Dictionary = t.end_state(true)
	var goal: TrackSegment = t.segments[t.front_count + 1] if t.back_count > 0 else t.segments[0]
	var said: Dictionary = {}
	var keys: Array[String] = []
	for id: String in TrackCloser.Search.piece_ids(true, int(start["slope"]), int(start["bank"]), goal.slope_in, goal.bank_in):
		var q: TrackPiece = TrackCatalog.piece(id)
		if q == null or q.slope_in != int(start["slope"]) or q.bank_in != int(start["bank"]):
			continue
		if not TrackBuilder.climb_allowed(ride.def, q, true) or not TrackBuilder.piece_allowed(p, ride.def, q):
			continue
		var res: CommandResult = p.check(TrackArea.track_build(ride.id, true, id, "", 0))
		var key: String = "TAKEN" if res.ok else res.error + (" piece %d" % int(res.data["piece"]) if res.data.has("piece") and res.error != "too_high" else "")
		if not said.has(key):
			said[key] = []
			keys.append(key)
		(said[key] as Array).append(id)
	var parts: PackedStringArray = PackedStringArray()
	for key: String in keys:
		parts.append("%s: %s" % [key, " ".join(PackedStringArray(said[key] as Array))])
	print("      front, the builder says: %s" % (" | ".join(parts) if not parts.is_empty() else "no piece a search may use starts here"))


## Whether any way home exists at all, forces left out: a plain search of up
## to 30 pieces in the gentle searches' wider window, with a far larger
## budget than Close has. Prints the track too, to rebuild the case.
func _deep(p: Park, ride: Ride) -> void:
	var t: TrackRide = ride.track
	var ids: PackedStringArray = PackedStringArray()
	for i: int in range(1, t.front_count + 1):
		var seg: TrackSegment = t.segments[i]
		ids.append(seg.piece + (":lift" if seg.flags & TrackSegment.FLAG_LIFT != 0 else "") + (":launch" if seg.flags & TrackSegment.FLAG_LAUNCH != 0 else ""))
	var st: TrackSegment = t.segments[0]
	print("      track: station %s z %d dir %d, %s" % [str(st.tile_in), st.z_in, st.dir_in, " ".join(ids)])
	# [window margin, guide weight]: the plain searches' window and the
	# gentle ones', the guide counted once (the shortest way) or more.
	for setup: Array in [[TrackBuilder.CLOSE_MARGIN, 1], [TrackBuilder.CLOSE_MARGIN, 2], [TrackCloser.MARGIN, 1], [TrackCloser.MARGIN, 2], [TrackCloser.MARGIN, 3]]:
		var t0: int = Time.get_ticks_msec()
		var shared: TrackCloser.Shared = TrackCloser.Shared.new(p, ride, 0, int(setup[0]), {})
		shared.build(1 << 30)
		var srch: TrackCloser.Search = TrackCloser.Search.new(p, ride, shared, false, false, false, false, 0, TrackBuilder.CLOSE_MAX_PIECES, false, 80000)
		srch.guide_weight = int(setup[1])
		var used: int = 0
		while srch.status == TrackCloser.Search.RUNNING:
			used += srch.run(80000)
		var found: bool = srch.status == TrackCloser.Search.FOUND
		print("      deep plain search, margin %d, weight %d: %s after %d nodes, %d ms%s" % [int(setup[0]), int(setup[1]),
			"FOUND %d pieces" % srch.found.size() if found else ("none, out" if srch.exhausted else "none, empty"),
			used, Time.get_ticks_msec() - t0, (": " + " ".join(srch.found)) if found else ""])


func _table() -> void:
	print("")
	print("type | tries | closed | no Close button | worst search | words when not")
	for type: String in order:
		var row: Dictionary = table[type]
		var words: PackedStringArray = PackedStringArray()
		var keys: Array = (row["words"] as Dictionary).keys()
		keys.sort()
		for w: Variant in keys:
			words.append("%dx %s" % [int((row["words"] as Dictionary)[w]), str(w)])
		print("%s | %d | %d | %d | %d ms (%d frames) | %s" % [type, int(row["tries"]), int(row["closed"]), int(row["no_button"]),
			int(row["ms"]), int(row["frames"]), "; ".join(words)])
