# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test: Finish it for me in each style (Simple, Gentle, Wild) on
## coasters a player has half built, for every coaster type a player can
## build (QA ninth round, finding 4). STARTS starts a type (8), every other
## one on flat ground and the rest on rolling hills, on open owned land 64
## by 64 tiles, as big as a sandbox park. Each start is laid as a player
## lays one with the track tool (TrackBuilder.next_piece): 0 to 2
## straights, Up with the chain 3 to 6 times, level, Down until near the
## ground, level, 0 to 2 straights, one or two turns, 0 to 2 straights, 5
## to 15 pieces in all. A piece the park refuses ends the start there, as
## the red ghost would. As a player starts in the open, the station faces a
## way with room ahead and the start stays away from the edge (EDGE and the
## rest), and a station spot the station ghost warns about
## (TrackCloser.station_walled) is passed over; a start that breaks these
## is laid again from another spot.
## Then Simple, and Gentle and Wild from Simple's finish as the track tool
## hands it over (base_out), each timed. For each style it says whether it
## found a finish of its own (not plain), whether that differs from
## Simple's, its pieces and ratings, and why not when not, from the
## finisher's trace: how each candidate ended.
## Run from the repo root, one engine at a time:
##   BATCH_OFF=1 bash scripts/cpu.sh 3000 --headless --path . --script res://tests/track/style_starts_eval.gd
## TYPES=a,b picks the types, STARTS=n the starts a type from start FROM
## (0), ONLY=type:k,type:k those starts, TRACE=1 prints the trace of each style,
## WAY=1 the route of each finish,
## TEST=1 builds each finish on its own copy and runs its test, KEYS=1
## prints each finish's key (to prove two runs give the same finishes),
## SIMPLE=1 runs Simple alone. Simple's line has its price (what Build
## would charge, less what the pieces taken off pay back), and with TRACE=1
## its trace.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## How the finisher names the candidate that changes Simple's way.
const CHANGED: String = "Simple's way changed"
const SIMPLE: int = TrackFinisher.Style.SIMPLE
const GENTLE: int = TrackFinisher.Style.GENTLE
const WILD: int = TrackFinisher.Style.WILD
const SIZE: int = 64
## The station's middle stays EDGE tiles from the edge and faces a way with
## AHEAD tiles to the edge at least; every piece of the start stays
## SIDE_ROOM tiles from the edge, its open end END_ROOM.
const EDGE: int = 14
const AHEAD: int = 34
const SIDE_ROOM: int = 8
const END_ROOM: int = 14
const LENGTH: int = 6
## The rolling hills: corner height AMP * (2 + sin + sin), so 0 to 4 AMP m.
const AMP: float = 4.0

var _lib: DefLibrary
var _trace: bool = false
var _way: bool = false
var _test: bool = false
var _keys: bool = false
var _simple_only: bool = false


func _init() -> void:
	_lib = Fx.library()
	TrackCatalog.ids()
	_trace = OS.get_environment("TRACE") != ""
	_way = OS.get_environment("WAY") != ""
	_test = OS.get_environment("TEST") != ""
	_keys = OS.get_environment("KEYS") != ""
	_simple_only = OS.get_environment("SIMPLE") != ""
	var types: PackedStringArray = _types()
	if OS.get_environment("TYPES") != "":
		types = OS.get_environment("TYPES").split(",", false)
	var per: int = int(OS.get_environment("STARTS")) if OS.get_environment("STARTS") != "" else 8
	var only: PackedStringArray = OS.get_environment("ONLY").split(",", false)
	var from: int = int(OS.get_environment("FROM")) if OS.get_environment("FROM") != "" else 0
	var began: int = Time.get_ticks_msec()
	var rows: PackedStringArray = PackedStringArray()
	var all: Dictionary = {}
	for type: String in types:
		var tally: Dictionary = {}
		for k: int in range(from, from + per):
			if not only.is_empty() and not only.has("%s:%d" % [type, k]):
				continue
			var one: Dictionary = _one(type, k)
			_add(tally, one)
		if tally.is_empty():
			continue
		rows.append(_row(type, tally))
		_add(all, tally)
	print("")
	print("TABLE type: starts | Simple found | Gentle own, differs (of them Simple's way changed) | Wild own, differs (changed) | style ms mean, max | why not (Gentle; Wild)")
	for row: String in rows:
		print(row)
	print(_row("ALL", all))
	print("TOTAL %.0f s" % (float(Time.get_ticks_msec() - began) / 1000.0))
	quit()


## Adds the counts of one into into; a key ending in _max keeps the largest.
static func _add(into: Dictionary, one: Dictionary) -> void:
	for key: String in one.keys():
		if key.ends_with("_max"):
			into[key] = maxi(int(into.get(key, 0)), int(one[key]))
		else:
			into[key] = int(into.get(key, 0)) + int(one[key])


## Every coaster type a player can build and close: tracked, a coaster,
## with a station, and not a shuttle.
func _types() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for id: Variant in _lib.rides.keys():
		var def: RideDef = _lib.rides[id]
		if def == null or def.kind != "tracked" or def.category != "coaster" or def.track.has("modes"):
			continue
		if not (def.track.get("families", []) as Array).has("station"):
			continue
		out.append(str(id))
	out.sort()
	return out


func _row(type: String, t: Dictionary) -> String:
	var n: int = int(t.get("starts", 0))
	var whys: PackedStringArray = PackedStringArray()
	for style: String in ["g", "w"]:
		var parts: PackedStringArray = PackedStringArray()
		var keys: Array = t.keys()
		keys.sort()
		for key: Variant in keys:
			var s: String = str(key)
			if s.begins_with(style + "why_"):
				parts.append("%s %d" % [s.trim_prefix(style + "why_"), int(t[key])])
		whys.append(", ".join(parts) if not parts.is_empty() else "-")
	var styled: int = maxi(1, int(t.get("g_runs", 0)) + int(t.get("w_runs", 0)))
	return "TYPE %-22s %2d | S %2d | G %2d, %2d (%2d) | W %2d, %2d (%2d) | %5d, %5d ms | %s; %s" % [type, n, int(t.get("s_found", 0)),
		int(t.get("g_own", 0)), int(t.get("g_differs", 0)), int(t.get("g_kept", 0)), int(t.get("w_own", 0)), int(t.get("w_differs", 0)), int(t.get("w_kept", 0)),
		int(t.get("style_ms", 0)) / styled, int(t.get("style_ms_max", 0)), whys[0], whys[1]]


## A park for start k: flat, or rolling hills, all owned, with plenty of cash.
static func _park(hill: bool, rng: RandomNumberGenerator) -> Park:
	var p: Park = Fx.park(SIZE)
	if not hill:
		return p
	var fx: float = rng.randf_range(0.09, 0.12)
	var fy: float = rng.randf_range(0.08, 0.11)
	var px: float = rng.randf_range(0.0, TAU)
	var py: float = rng.randf_range(0.0, TAU)
	for y: int in SIZE + 1:
		for x: int in SIZE + 1:
			p.world.set_corner(x, y, roundi(AMP * (2.0 + sin(x * fx + px) + sin(y * fy + py))))
	return p


## The top of the highest ground under a station, as the track tool puts it.
static func _base(w: World, first: Vector2i, dir: int) -> int:
	var base: int = 0
	for k: int in LENGTH:
		base = maxi(base, w.tile_top(first + World.DIRS[dir] * k))
	return base


## Lays one start and finishes it in the three styles. Returns its counts.
func _one(type: String, k: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [type, k])
	var hill: bool = k % 2 == 1
	var p: Park = null
	var r: Ride = null
	var laid: PackedStringArray = PackedStringArray()
	var plan: Dictionary = {}
	for attempt: int in 40:
		var seed_now: int = rng.randi()
		var made: Dictionary = _lay(type, hill, seed_now)
		if made.is_empty():
			continue
		p = made["park"]
		r = made["ride"]
		laid = made["laid"]
		plan = made["plan"]
		if laid.size() >= 5:
			break
		p = null
	if p == null:
		print("%s %d %s: no start of 5 pieces or more" % [type, k, "hill" if hill else "flat"])
		return {"starts": 1, "no_start": 1}
	var e: Dictionary = r.track.end_state(true)
	var head: String = "%s %d %s at %s dir %d: %s; %d pieces, end z %d over ground %d, slope %d" % [type, k, "hill" if hill else "flat", str(plan["at"]), int(plan["dir"]),
		" ".join(laid), laid.size(), int(e["z"]), p.world.tile_top(e["tile"]), int(e["slope"])]
	print(head)
	var out: Dictionary = {"starts": 1}
	var t0: int = Time.get_ticks_usec()
	var f0: TrackFinisher = _run(p, r, SIMPLE, {})
	var ms0: int = (Time.get_ticks_usec() - t0) / 1000
	var price: int = -1
	if not f0.route.is_empty():
		var checked: CommandResult = p.check(f0.command())
		price = checked.cost - checked.refund if checked.ok else -1
	print("    SIMPLE: %s, %d ms%s, price %d" % [_said(f0), ms0, _forces_said(f0), price])
	# What the finish's second line says where the ride is rough.
	if f0.guess.has("rough"):
		print("        SAYS ", ToolText.finish_line2(f0.take_off, f0.guess))
	if _trace:
		print("        TRACE ", " | ".join(f0.trace))
	if _way:
		print("        WAY %d off: %s" % [f0.take_off, " ".join(f0.route)])
	if not f0.route.is_empty():
		out["s_found"] = 1
	var base: Dictionary = f0.base_out()
	for style: int in ([] if _simple_only else [GENTLE, WILD]):
		var key: String = "g" if style == GENTLE else "w"
		var t1: int = Time.get_ticks_usec()
		var f: TrackFinisher = _run(p, r, style, base)
		var ms: int = (Time.get_ticks_usec() - t1) / 1000
		out[key + "_runs"] = 1
		out["style_ms"] = int(out.get("style_ms", 0)) + ms
		out["style_ms_max"] = maxi(int(out.get("style_ms_max", 0)), ms)
		var own: bool = not f.route.is_empty() and not f.plain
		var differs: bool = own and f.finish_key() != f0.finish_key()
		if own:
			out[key + "_own"] = 1
		if differs:
			out[key + "_differs"] = 1
		if own and f.trace.has("the one kept aside"):
			out[key + "_kept"] = 1
		var why: String = "" if own else _why(f)
		if why != "":
			out[key + "why_" + why] = 1
		print("    %s: %s, %d ms%s%s" % [TrackFinisher.Style.keys()[style], _said(f), ms, "" if why == "" else ", why " + why, "" if not f.out_of_nodes else ", out of nodes"])
		print("        %s" % _outcomes(f))
		if _trace:
			print("        TRACE ", " | ".join(f.trace))
		if _way and own:
			print("        WAY %d off: %s" % [f.take_off, " ".join(f.route)])
		if _keys:
			print("        KEY ", f.finish_key())
	if _keys:
		print("    KEY SIMPLE ", f0.finish_key())
	if _test:
		for style: int in [SIMPLE, GENTLE, WILD]:
			print("    TEST %s: %s" % [TrackFinisher.Style.keys()[style], _built_test(type, hill, plan, style)])
	return out


## The start laid on a fresh park from its seed: {"park", "ride", "laid",
## "plan"}, or {} when the station does not fit.
func _lay(type: String, hill: bool, seed_now: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_now
	var p: Park = _park(hill, rng)
	var def: RideDef = _lib.rides[type]
	var center: Vector2i = Vector2i(rng.randi_range(EDGE, SIZE - 1 - EDGE), rng.randi_range(EDGE, SIZE - 1 - EDGE))
	# The station faces a way with room ahead, as a player starts one in the
	# open: a way with AHEAD tiles or more to the edge, picked at random.
	var dirs: Array[int] = []
	for d: int in 4:
		if _room_ahead(center, d) >= AHEAD:
			dirs.append(d)
	if dirs.is_empty():
		return {}
	var dir: int = dirs[rng.randi_range(0, dirs.size() - 1)]
	@warning_ignore("integer_division")
	var first: Vector2i = center - World.DIRS[dir] * ((LENGTH - 1) / 2)
	var cmd: Dictionary = TrackArea.track_start(type, first.x, first.y, _base(p.world, first, dir), dir, LENGTH)
	# A player moves a station the ghost warns about (no track can come back
	# to it there).
	if not TrackCloser.station_walled(p, cmd).is_empty():
		return {}
	var res: CommandResult = p.execute(cmd)
	if not res.ok:
		return {}
	var r: Ride = p.rides.ride(int(res.data.get("id", 0)))
	var fam: Array = def.track.get("families", [])
	var sizes: Array = def.track.get("curve_sizes", ["medium"])
	var steep: bool = fam.has("steep_slope") and rng.randf() < 0.4
	var straights: int = rng.randi_range(0, 2)
	var ups: int = rng.randi_range(3, 6)
	var turns: int = rng.randi_range(1, 2)
	var tail: int = rng.randi_range(0, 2)
	var hand: int = -1 if rng.randf() < 0.5 else 1
	var size: String = str(sizes[rng.randi_range(0, sizes.size() - 1)])
	var laid: PackedStringArray = PackedStringArray()
	var presses: Array[Dictionary] = []
	for i: int in straights:
		presses.append(TrackBuilder.target(0, 0, 0))
	for i: int in ups:
		presses.append(TrackBuilder.target(0, 2 if steep else 1, 0, "medium", "", "lift"))
	presses.append({"level": true})
	presses.append({"down": -2 if steep else -1})
	presses.append({"level": true})
	for i: int in rng.randi_range(0, 2):
		presses.append(TrackBuilder.target(0, 0, 0))
	for i: int in turns:
		presses.append(TrackBuilder.target(hand, 0, 0, size))
		if i == 0 and turns == 2 and rng.randf() < 0.5:
			presses.append(TrackBuilder.target(0, 0, 0))
	for i: int in tail:
		presses.append(TrackBuilder.target(0, 0, 0))
	var stop: bool = false
	for press: Dictionary in presses:
		if stop or laid.size() >= 15:
			break
		if press.has("level"):
			# Build until the end is level, as a player taps Straight.
			for j: int in 4:
				var es: Dictionary = r.track.end_state(true)
				if int(es["slope"]) == 0 or laid.size() >= 15:
					break
				if not _press(p, r, TrackBuilder.target(0, 0, 0), laid):
					stop = true
					break
		elif press.has("down"):
			# Down until the end is near the ground.
			for j: int in 12:
				var es: Dictionary = r.track.end_state(true)
				var ground: int = p.world.tile_top(es["tile"])
				if int(es["z"]) - ground <= 3 + absi(int(es["slope"])) * 2 or laid.size() >= 15:
					break
				if not _press(p, r, TrackBuilder.target(0, int(press["down"]), 0), laid):
					stop = true
					break
		elif not _press(p, r, press, laid):
			stop = true
	# Away from the edge: every piece at least SIDE_ROOM tiles from it, the
	# open end END_ROOM tiles.
	var e: Dictionary = r.track.end_state(true)
	if _edge_distance(e["tile"]) < END_ROOM:
		return {}
	for seg: TrackSegment in r.track.segments:
		if _edge_distance(seg.tile_in) < SIDE_ROOM:
			return {}
	return {"park": p, "ride": r, "laid": laid, "plan": {"at": center, "dir": dir, "seed": seed_now}}


## Tiles from a tile to the nearest edge of the map.
static func _edge_distance(t: Vector2i) -> int:
	return mini(mini(t.x, t.y), mini(SIZE - 1 - t.x, SIZE - 1 - t.y))


## Tiles from a tile to the edge of the map going one way (World.DIRS).
static func _room_ahead(t: Vector2i, d: int) -> int:
	match d:
		0:
			return t.y
		1:
			return SIZE - 1 - t.x
		2:
			return SIZE - 1 - t.y
	return t.x


## One Build press of the track tool. False when the park refuses it.
func _press(p: Park, r: Ride, target: Dictionary, laid: PackedStringArray) -> bool:
	var cmd: Dictionary = TrackBuilder.next_piece(p, r.id, true, target)
	if cmd.is_empty():
		return false
	var res: CommandResult = p.execute(cmd)
	if not res.ok:
		return false
	var id: String = str(cmd.get("piece", "?"))
	if str(cmd.get("modifier", "")) != "":
		id += ":" + str(cmd["modifier"])
	laid.append(id)
	return true


## Runs a finisher to its end, a style from Simple's finish handed over.
static func _run(p: Park, r: Ride, style: int, base: Dictionary) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(p, r.id, style)
	if style != SIMPLE and not base.is_empty():
		f.base = base.duplicate(true)
	while not f.step(1000000):
		pass
	return f


static func _said(f: TrackFinisher) -> String:
	if f.route.is_empty():
		return "NO (%s), %d nodes" % [f.why, f.nodes]
	var g: Dictionary = f.guess
	return "%d pieces%s%s, E %d I %d N %d suits %d%s, %d nodes" % [f.route.size(), ", %d off" % f.take_off if f.take_off > 0 else "", " PLAIN %s" % f.plain_why if f.plain else "",
		int(g.get("excitement", -1)), int(g.get("intensity", -1)), int(g.get("nausea", -1)), int(g.get("suits", -1)), "" if bool(g.get("passes", false)) else " FAILS", f.nodes]


## Where Simple's finish pushes riders hardest, by its test: the player's
## part (own) and the way home (added), sideways, up and down in g, and
## which of them is past the warning limits, if any.
static func _forces_said(f: TrackFinisher) -> String:
	var sp: Dictionary = f._simple.get("forces", {})
	if sp.is_empty():
		return ""
	var own: Vector3 = sp["own"]
	var added: Vector3 = sp["added"]
	var past: PackedStringArray = PackedStringArray()
	for part: Array in [["own", own], ["added", added]]:
		var v: Vector3 = part[1]
		if v.x > TrackRatings.G_LAT_LIMIT or v.y > TrackRatings.G_UP_LIMIT or v.z < TrackRatings.G_DOWN_LIMIT:
			past.append(str(part[0]))
	return ", own %.2f %.2f %.2f added %.2f %.2f %.2f%s" % [own.x, own.y, own.z, added.x, added.y, added.z, "" if past.is_empty() else ", past the limits: " + " ".join(past)]


## Why a style has no finish of its own, in one word, from its trace: the
## outcome most of its candidates came to.
static func _why(f: TrackFinisher) -> String:
	if f.route.is_empty():
		return "no_way"
	var o: Dictionary = _outcome_counts(f)
	var judged: int = int(o.get("ok", 0))
	for key: Variant in o.keys():
		if str(key).begins_with("fault_"):
			judged += int(o[key])
	if f.out_of_nodes and judged == 0:
		return "nodes"
	var best: String = ""
	for key: String in ["no_lead", "no_home", "test", "skip", "guess", "fault_excite", "fault_suits", "fault_rough", "fault_wild", "fault_intense", "fault_limits", "fault_other", "dear", "same"]:
		if int(o.get(key, 0)) > int(o.get(best, 0)):
			best = key
	return best if best != "" else "other"


## How the candidates of the style ended, from the trace: "no_lead" (no
## block of the plan went in), "no_home" (no way home after the lead),
## "skip" or "guess" (ruled out by the guess, not tested), "test" (its test
## failed and no mend helped), a fault of what the style promises
## ("fault_excite", "fault_suits", ...), "ok" (taken or kept), "same"
## (already shown).
static func _outcome_counts(f: TrackFinisher) -> Dictionary:
	var o: Dictionary = {}
	var in_style: bool = false
	var pre: String = ""
	for line: String in f.trace:
		if line.begins_with("simple: passes"):
			in_style = true
			continue
		if not in_style:
			continue
		var key: String = ""
		var changed: bool = line.begins_with(CHANGED)
		if changed:
			pre = "r_"
		elif line.begins_with("plan "):
			pre = ""
		if line == "no way home after the lead":
			key = "no_home"
		elif line == "the lead fails its test" or line.begins_with("offers the first way"):
			key = "test"
		elif changed and line.ends_with(" kept aside"):
			key = "ok"
		elif changed and (line.contains("nothing to change") or line.contains("does not lay again") or line.contains("does not go on") or line.ends_with("too long for one command")):
			key = "none"
		elif changed and line.begins_with(CHANGED + ": " + CHANGED + ":"):
			key = ""
		elif changed or (line.begins_with("plan ") and line.contains(" blocks")):
			var said: String = line.get_slice(": ", 1) if line.contains(": ") else ""
			if line.ends_with("the same lead as the whole plan"):
				key = ""
			elif line.ends_with(" taken") or line.ends_with(" kept") or line.ends_with("passes, not better"):
				key = "ok"
			elif line.ends_with("already shown"):
				key = "same"
			elif line.contains("by the guess, not tested"):
				key = "guess" if said.begins_with("excitement") else "skip"
			elif said.begins_with("excitement"):
				key = "fault_excite"
			elif said.begins_with("suits"):
				key = "fault_suits"
			elif said.begins_with("rougher"):
				key = "fault_rough"
			elif said.begins_with("nothing wild"):
				key = "fault_wild"
			elif said.begins_with("intensity"):
				key = "fault_intense"
			elif said.begins_with("past the warning"):
				key = "fault_limits"
			elif line.contains(" in at ") or line.contains(" first,") or line.ends_with(" first"):
				key = ""
			elif line.contains(" out (") or line.contains("can not level out") or said == "":
				key = "no_lead"
			else:
				key = "fault_other"
		if key != "":
			o[pre + key] = int(o.get(pre + key, 0)) + 1
	return o


static func _outcomes(f: TrackFinisher) -> String:
	var o: Dictionary = _outcome_counts(f)
	var keys: Array = o.keys()
	keys.sort()
	var parts: PackedStringArray = PackedStringArray()
	for k: Variant in keys:
		parts.append("%s %d" % [k, int(o[k])])
	return "candidates: " + (", ".join(parts) if not parts.is_empty() else "none")


## The start laid again on its own park, the style's finish built and its
## test run: what the test says.
func _built_test(type: String, hill: bool, plan: Dictionary, style: int) -> String:
	var made: Dictionary = _lay(type, hill, int(plan["seed"]))
	if made.is_empty():
		return "no start"
	var p: Park = made["park"]
	var r: Ride = made["ride"]
	var f0: TrackFinisher = _run(p, r, SIMPLE, {})
	var f: TrackFinisher = f0 if style == SIMPLE else _run(p, r, style, f0.base_out())
	if f.route.is_empty():
		return "no finish"
	var done: CommandResult = p.execute(f.command())
	if not done.ok:
		return "build refused %s" % done.error
	if not r.track.is_circuit_complete():
		return "not closed"
	Fx.run_test(p, r.id)
	var passed: bool = r.track.test_state == TrackRide.TestState.PASSED
	return "%s, E %d I %d N %d" % ["passed" if passed else "FAILED " + str(r.test_fail), r.excitement if passed else -1, r.intensity if passed else -1, r.nausea if passed else -1]
