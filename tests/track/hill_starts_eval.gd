# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test: coasters started by hand on the hills of real parks, the way a
## new player starts one, and what Finish it for me does with each.
## QA=1: the finger tester's start in Pinecone Hollow (QA seventh round,
## finding 6): the Junior Coaster at the bot's five spots, each way the station
## can face, Up with the chain and five Builds, Right and three Builds, as the
## track tool picks the pieces (TrackBuilder.next_piece), then Simple, Gentle
## and Wild.
## Otherwise: STARTS starts (15) in each of Pinecone Hollow, Copperbluff
## Quarry, Frostline Lodge and Cinderpeak Caldera, at owned spots near a path
## with a hill in front: a coaster type open on day one, the station, 0 to 3
## straights, a climb of 2 to 8 pieces with the chain on, then nothing, a
## level top, a drop or one curve. A piece the park refuses ends the start
## there, as the red ghost would. Then Simple. For each no, DIAG=1 tries it
## again with all the land owned, with no height limit, with building under
## the ground allowed, and with all three, to say what stops it.
## AROUND=1: the finger tester's start (QA=1, without the turn) at each of
## the 5 by 5 tiles around three of the bot's spots, (20, 30), (34, 14) and
## (30, 24), each way the station faces: 300 tries, of which 255 stations
## fit. Up with the chain and five Builds, then Simple.
## TEST=1 builds each finish found and runs its test.
##
## The three sets of the review of 2026-12-30, each with the tool's rule
## (no RIM) and with the rim rule (RIM=1 or RIM=2, see below). Run from the
## repo root, one engine at a time, and compare the last lines (TOTAL, QA
## TOTAL, AROUND TOTAL and GHOST):
##   57 starts:  BATCH_OFF=1 bash scripts/cpu.sh 1500 --headless --path . --script res://tests/track/hill_starts_eval.gd
##   255 starts: AROUND=1 BATCH_OFF=1 bash scripts/cpu.sh 1500 --headless --path . --script res://tests/track/hill_starts_eval.gd
##   QA 20:      QA=1 BATCH_OFF=1 bash scripts/cpu.sh 900 --headless --path . --script res://tests/track/hill_starts_eval.gd
## and the same three with RIM=1 (or RIM=2) put in front, for example:
##   RIM=1 AROUND=1 BATCH_OFF=1 bash scripts/cpu.sh 1500 --headless --path . --script res://tests/track/hill_starts_eval.gd
## What they gave on 2026-12-30, at 49367b4 with the gate plinth of
## ride_area.gd (PLINTH_MAX 2) in the working tree, twice. Only the gate
## counts ("both gates", the last number of the GHOST line) hang on the gate
## rule: at 49367b4 alone they were 48, 54 and 3 with no RIM. "warned" counts
## stations that fit: the ghost is not asked where the station is refused.
##   57 starts:  found 49, warned 8, FALSE 0, both gates 49.
##               RIM=1 and RIM=2: found 50, warned 7, raised 5, both gates 49.
##   255 starts: 255 stations fit, found 95, warned 154, FALSE 0, both gates 87.
##               RIM=1: found 125, warned 105, raised 74, both gates 95.
##               RIM=2: found 133, warned 77, raised 127, both gates 95.
##   QA 20:      12 stations fit, Simple found 4, warned 7, FALSE 0, both gates 4.
##               RIM=1: found 5, warned 4, raised 6. RIM=2: found 6, warned 3,
##               raised 7. Both gates 4 each.
## The times in the GHOST line are not counts: they change from run to run.
## PARKS=s03_pinecone_hollow,... picks the parks, ONLY=n one start by number,
## ONE=park,x,y,dir,type,straights,climb,end[,drop,curve] one start as given.
## TRACE=1 prints the finisher's trace for each no.
## RIM=n tries a rule the track tool does not use (review of 2026-12-30): the
## station also stands level with the tile just behind it or just ahead of
## it when that is up to n meters higher (_base). 0, the default, is the
## tool's rule, the highest ground under the station. The starts are picked
## with 0 either way, so two runs compare the same starts. The rule is out
## (2026-12-30): most starts it brought home had no room for gates.
## Each start also says what the station ghost said (TrackCloser.station_walled)
## and how long that took; a warned start is tried with Gentle and Wild as
## well, and one any style brings home is a FALSE warning. A start brought
## home is built and counts the gate spots beside its station.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const PARKS: PackedStringArray = ["s03_pinecone_hollow", "s07_copperbluff_quarry", "s12_frostline_lodge", "s16_cinderpeak_caldera"]
const LENGTH: int = 6
## A start's hill: the corners in front of the station, AHEAD tiles past its
## end and SIDE tiles to each side, differ by RELIEF meters or more.
const AHEAD: int = 12
const SIDE: int = 5
const RELIEF: int = 4
## A start's station is this near a path tile, as a player builds by the
## paths guests walk.
const NEAR_PATH: int = 12
## Half the starts have STEEP meters or more in front; starts are SPREAD
## tiles apart at least.
const STEEP: int = 8
const SPREAD: int = 5

var _lib: DefLibrary
var _diag: bool = false
var _test: bool = false
var _rim: int = 0
## Over all starts: station ghosts asked, warned, warned yet brought home,
## the slowest and the total time of the asking in microseconds, stations
## the rim raised, starts brought home with room for both gates.
var _asked: int = 0
var _warned: int = 0
var _false: int = 0
var _slowest_us: int = 0
var _total_us: int = 0
var _raised: int = 0
var _gated: int = 0


func _init() -> void:
	_lib = Fx.library()
	_diag = OS.get_environment("DIAG") != ""
	_test = OS.get_environment("TEST") != ""
	_rim = int(OS.get_environment("RIM")) if OS.get_environment("RIM") != "" else 0
	if OS.get_environment("QA") != "":
		_qa()
	elif OS.get_environment("AROUND") != "":
		_around()
	elif OS.get_environment("ONE") != "":
		# ONE=park,x,y,dir,type,straights,climb,end[,drop,curve]: that start.
		var a: PackedStringArray = OS.get_environment("ONE").split(",")
		var plan: Array = [int(a[5]), int(a[6]), int(a[7]), int(a[8]) if a.size() > 8 else 1, int(a[9]) if a.size() > 9 else 0]
		print(_one(a[0], Vector3i(int(a[1]), int(a[2]), int(a[3])), a[4], plan)["text"])
		if OS.get_environment("NEAR") != "":
			_near_map(_load(a[0]), Vector2i(int(a[1]), int(a[2])), int(OS.get_environment("NEAR")))
	else:
		_starts()
	quit()


func _load(park_id: String) -> Park:
	var p: Park = Park.new(_lib, 1)
	p.scenario.start(p, _lib.scenario(park_id))
	return p


## The far end of the park path from the gate (the bot's anchor).
static func _anchor(p: Park) -> Vector2i:
	var gate: Vector2i = p.world.gate_tile
	var best: Vector2i = gate
	var best_d: int = -1
	for id: int in p.world.paths.ids:
		var n: PathNode = p.world.paths.node(id)
		if n.kind != PathNode.KIND_PATH:
			continue
		var d: int = absi(n.tile.x - gate.x) + absi(n.tile.y - gate.y)
		if d > best_d:
			best_d = d
			best = n.tile
	return best


## The station command for a station of LENGTH tiles centered on a tile, as
## the track tool makes it (_station_command) when rim is 0.
static func _station(p: Park, def_id: String, center: Vector2i, dir: int, rim: int = 0) -> Dictionary:
	@warning_ignore("integer_division")
	var first: Vector2i = center - World.DIRS[dir] * ((LENGTH - 1) / 2)
	return TrackArea.track_start(def_id, first.x, first.y, _base(p.world, first, dir, LENGTH, rim), dir, LENGTH)


## The top of the highest ground under a station, and with rim above 0 the
## top of the tile just behind it or just ahead of it when that is higher by
## rim meters or less.
static func _base(w: World, first: Vector2i, dir: int, length: int, rim: int) -> int:
	var base: int = 0
	for k: int in length:
		var t: Vector2i = first + World.DIRS[dir] * k
		if w.in_map(t):
			base = maxi(base, w.tile_top(t))
	var top: int = base
	if rim > 0:
		for t: Vector2i in [first - World.DIRS[dir], first + World.DIRS[dir] * length]:
			if w.in_map(t) and w.tile_top(t) > base and w.tile_top(t) <= base + rim:
				top = maxi(top, w.tile_top(t))
	return top


## What the station ghost says for a start, asked before the station is
## built, with how long it took in microseconds as "us".
static func _ghost(p: Park, cmd: Dictionary) -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var said: Dictionary = TrackCloser.station_walled(p, cmd)
	said["us"] = Time.get_ticks_usec() - t0
	return said


## The first station_walled of a run takes about half a second while the
## engine warms up: asked once, not counted, so the times are the ghost's.
static func _warm() -> void:
	_ghost(Fx.park(), TrackArea.track_start("junior_coaster", 30, 30, 0, 0, 6))


## Counts a ghost into the totals once its station is built, and gives back
## what it said without the time: {} when it does not warn.
func _counted(said: Dictionary) -> Dictionary:
	var us: int = int(said.get("us", 0))
	_asked += 1
	_total_us += us
	_slowest_us = maxi(_slowest_us, us)
	var out: Dictionary = said.duplicate()
	out.erase("us")
	if not out.is_empty():
		_warned += 1
	return out


## The gate spots beside a ride's station that the park's check passes now.
static func _gate_spots(p: Park, r: Ride) -> int:
	var n: int = 0
	for cand: Array in GateTool.candidates(p, r, 0):
		var t: Vector2i = cand[0]
		if p.check(RideArea.ride_gate(r.id, "entrance", t.x, t.y, int(cand[1]), 0)).ok:
			n += 1
	return n


## The totals line for the ghost, the rim and the gates.
func _ghost_totals() -> String:
	return "GHOST asked %d, warned %d, FALSE %d, slowest %.2f ms, mean %.3f ms; rim %d raised %d; home with room for both gates %d" % [_asked, _warned, _false,
		float(_slowest_us) / 1000.0, float(_total_us) / 1000.0 / maxf(1.0, float(_asked)), _rim, _raised, _gated]


func _qa() -> void:
	var placed: int = 0
	var simple: int = 0
	var any: int = 0
	_warm()
	var probe: Park = _load("s03_pinecone_hollow")
	var a: Vector2i = _anchor(probe)
	print("QA park s03 %dx%d, anchor %s, gate %s, cash $%d" % [probe.world.width, probe.world.height, str(a), str(probe.world.gate_tile), probe.finance.cash / 100])
	_land_map(probe)
	var spots: Array[Vector2i] = [Vector2i(22, 40), Vector2i(20, 30), Vector2i(34, 14), Vector2i(30, 24), a + Vector2i(-18, -2)]
	for spot: Vector2i in spots:
		for dir: int in 4:
			var p: Park = _load("s03_pinecone_hollow")
			var cmd: Dictionary = _station(p, "junior_coaster", spot, dir, _rim)
			var asked: Dictionary = _ghost(p, cmd)
			var res: CommandResult = p.execute(cmd)
			if not res.ok:
				print("QA spot %s dir %d (corner %d): station refused %s %s" % [str(spot), dir, p.world.corner(spot.x, spot.y), res.error, str(res.data)])
				continue
			placed += 1
			if int(cmd["z"]) != int(_station(p, "junior_coaster", spot, dir)["z"]):
				_raised += 1
			var ghost: Dictionary = _counted(asked)
			var r: Ride = p.rides.ride(int(res.data.get("id", 0)))
			var said: PackedStringArray = PackedStringArray()
			var sel: Dictionary = TrackBuilder.target(0, 1, 0, "medium", "", "lift")
			for k: int in 5:
				said.append(_tool_build(p, r, sel))
			sel = TrackBuilder.target(1, 1, 0, "medium", "", "lift")
			for k: int in 3:
				said.append(_tool_build(p, r, sel))
			var e: Dictionary = r.track.end_state(true)
			if not ghost.is_empty():
				print("QA spot %s dir %d: the station ghost says %s by %s" % [str(spot), dir, ghost["end"], ghost["by"]])
			print("QA spot %s dir %d: station z %d, built %s; end %s z %d slope %d, top %.1f m over the station, ground there %d, owned ahead %d of 8" % [str(spot), dir, r.track.station_z, " ".join(said), str(e["tile"]), int(e["z"]), int(e["slope"]), r.track.top() - float(r.track.station_z), p.world.tile_top(e["tile"]), _owned_ahead(p, e["tile"], int(e["dir"]), 8)])
			var home: TrackFinisher = null
			for style: int in [TrackFinisher.Style.SIMPLE, TrackFinisher.Style.GENTLE, TrackFinisher.Style.WILD]:
				var f: TrackFinisher = _finish(p, r, style)
				print("    %s: %s" % [TrackFinisher.Style.keys()[style], _result(p, r, f)])
				if not f.route.is_empty() and home == null:
					home = f
				if not f.route.is_empty() and style == TrackFinisher.Style.SIMPLE:
					simple += 1
			if home != null and not ghost.is_empty():
				_false += 1
				print("    FALSE warning: the ghost said %s by %s" % [ghost["end"], ghost["by"]])
			if home != null:
				var done: CommandResult = p.execute(home.command())
				var gates: int = _gate_spots(p, r) if done.ok and r.track.is_circuit_complete() else -1
				if gates >= 2:
					_gated += 1
				print("    built %s, gate spots %d" % [str(done.ok), gates])
			if home != null:
				any += 1
			if _diag:
				_diagnose(p, r)
	print("QA TOTAL rim %d: %d stations of 20, Simple found %d, some style found %d" % [_rim, placed, simple, any])
	print(_ghost_totals())


## The 255 starts (AROUND=1): see the top of this file.
func _around() -> void:
	var placed: int = 0
	var found: int = 0
	_warm()
	for spot: Vector2i in [Vector2i(20, 30), Vector2i(34, 14), Vector2i(30, 24)]:
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				for dir: int in 4:
					var center: Vector2i = spot + Vector2i(dx, dy)
					var p: Park = _load("s03_pinecone_hollow")
					var cmd: Dictionary = _station(p, "junior_coaster", center, dir, _rim)
					var old_z: int = int(_station(p, "junior_coaster", center, dir)["z"])
					var asked: Dictionary = _ghost(p, cmd)
					var res: CommandResult = p.execute(cmd)
					if not res.ok:
						print("AROUND %s dir %d z %d: refused %s" % [str(center), dir, int(cmd["z"]), res.error])
						continue
					placed += 1
					if int(cmd["z"]) != old_z:
						_raised += 1
					var ghost: Dictionary = _counted(asked)
					var r: Ride = p.rides.ride(int(res.data.get("id", 0)))
					var built: int = 0
					var sel: Dictionary = TrackBuilder.target(0, 1, 0, "medium", "", "lift")
					for k: int in 5:
						var c: Dictionary = TrackBuilder.next_piece(p, r.id, true, sel)
						if not c.is_empty() and p.execute(c).ok:
							built += 1
					var f: TrackFinisher = _finish(p, r, TrackFinisher.Style.SIMPLE)
					var home: String = "Simple" if not f.route.is_empty() else ""
					if f.route.is_empty() and not ghost.is_empty():
						for style: int in [TrackFinisher.Style.GENTLE, TrackFinisher.Style.WILD]:
							if not _finish(p, r, style).route.is_empty():
								home = TrackFinisher.Style.keys()[style]
								break
					var said: String = ""
					if not f.route.is_empty():
						found += 1
						var done: CommandResult = p.execute(f.command())
						var gates: int = _gate_spots(p, r) if done.ok and r.track.is_circuit_complete() else -1
						if gates >= 2:
							_gated += 1
						said = "found %d, gates %d" % [f.route.size(), gates]
					else:
						said = "NO why '%s' walled '%s'" % [f.why, TrackCloser.walled(p, r)]
					var words: String = "" if ghost.is_empty() else "GHOST %s by %s, " % [ghost["end"], ghost["by"]]
					if not ghost.is_empty() and home != "":
						_false += 1
						words += "FALSE (%s brings it home), " % home
					print("AROUND %s dir %d z %d%s: %s%d climbs built; %s, %d nodes" % [str(center), dir, int(cmd["z"]), " (was %d)" % old_z if int(cmd["z"]) != old_z else "", words, built, said, f.nodes])
	print("AROUND TOTAL rim %d: placed %d, found %d" % [_rim, placed, found])
	print(_ghost_totals())


## Builds the piece the track tool would for this selection, and says what
## happened: the piece id, or "x" and the refusal.
func _tool_build(p: Park, r: Ride, sel: Dictionary) -> String:
	var cmd: Dictionary = TrackBuilder.next_piece(p, r.id, true, sel)
	if cmd.is_empty():
		return "(none)"
	var res: CommandResult = p.execute(cmd)
	var id: String = str(cmd.get("piece", "?"))
	if str(cmd.get("modifier", "")) != "":
		id += ":" + str(cmd["modifier"])
	return id if res.ok else "x%s(%s)" % [id, res.error]


static func _owned_ahead(p: Park, tile: Vector2i, dir: int, n: int) -> int:
	var c: int = 0
	for k: int in range(1, n + 1):
		if p.world.is_owned(tile + World.DIRS[dir] * k):
			c += 1
	return c


## Runs a finisher of a style to its end. Gentle and Wild start from Simple's
## finish, as the track tool hands it over.
func _finish(p: Park, r: Ride, style: int) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(p, r.id, style)
	if style != TrackFinisher.Style.SIMPLE:
		var simple: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE)
		while not simple.step(1000000):
			pass
		f.base = simple.base_out()
	while not f.step(1000000):
		pass
	return f


func _result(p: Park, r: Ride, f: TrackFinisher) -> String:
	if f.route.is_empty():
		return "NO why '%s' walled '%s' by '%s' off %d nodes %d" % [f.why, TrackCloser.walled(p, r), TrackCloser.walled_by(p, r), f.take_off, f.nodes]
	return "found %d pieces, off %d, nodes %d%s" % [f.route.size(), f.take_off, f.nodes, " (plain)" if f.plain else ""]


## A rough map of the park: per 4 by 4 tiles, the top corner in meters, "."
## where none of it is owned.
static func _land_map(p: Park) -> void:
	var w: World = p.world
	for y: int in range(0, w.height, 4):
		var row: String = ""
		for x: int in range(0, w.width, 4):
			var own: bool = false
			var top: int = 0
			for dy: int in 4:
				for dx: int in 4:
					var t: Vector2i = Vector2i(x + dx, y + dy)
					if w.in_map(t):
						own = own or w.is_owned(t)
						top = maxi(top, w.tile_top(t))
			row += (" %2d" % top) if own else "  ."
		print("MAP %3d %s" % [y, row])


## The land around a tile, a character a tile: "." not owned, "~" water,
## "P" path, "T" scenery, "R" a ride, stall or gate, else the top corner in
## meters as 0-9 then a-z (10 to 35) and "+" above.
static func _near_map(p: Park, at: Vector2i, r: int) -> void:
	var w: World = p.world
	print("NEAR %s, x from %d" % [str(at), at.x - r])
	for y: int in range(at.y - r, at.y + r + 1):
		var row: String = ""
		for x: int in range(at.x - r, at.x + r + 1):
			var t: Vector2i = Vector2i(x, y)
			var c: String = " "
			if not w.in_map(t) or not w.is_owned(t):
				c = "."
			elif w.is_water(t):
				c = "~"
			else:
				var b: Dictionary = w.element_blocker(t, 0, World.MAX_BOX)
				if not b.is_empty():
					c = ["P", "R", "#", "R", "T", "R"][int(b["kind"])]
				else:
					var h: int = w.tile_top(t)
					c = str(h) if h < 10 else (char(87 + h) if h < 36 else "+")
			if t == at:
				c = "@"
			row += c
		print("NEAR %4d %s" % [y, row])


## Tries a no again with one thing changed at a time, and all of them, and
## says which let Simple find a way: "land" all owned, "height" no limit,
## "ground" building under the ground allowed.
func _diagnose(p: Park, r: Ride) -> void:
	var owned: PackedByteArray = p.world.owned.duplicate()
	var limit: Variant = r.def.track.get("max_height")
	var out: PackedStringArray = PackedStringArray()
	for change: String in ["land", "height", "ground", "all"]:
		if change == "land" or change == "all":
			p.world.set_owned_rect(Rect2i(0, 0, p.world.width, p.world.height), true)
		if change == "height" or change == "all":
			r.def.track["max_height"] = 200
		if change == "ground" or change == "all":
			p.world.underground = true
		var f: TrackFinisher = _finish(p, r, TrackFinisher.Style.SIMPLE)
		out.append("%s %s" % [change, "yes %d off %d" % [f.route.size(), f.take_off] if not f.route.is_empty() else "no (" + f.why + ")"])
		p.world.owned = owned.duplicate()
		p.world.land_version += 1
		r.def.track["max_height"] = limit
		p.world.underground = false
	print("    DIAG ", ", ".join(out))


## The player spots of one park: the station's tiles owned, dry and the check
## passing, near a path, a hill in front, and the first 4 tiles in front owned.
func _spots(p: Park, def_id: String) -> Array[Vector3i]:
	var w: World = p.world
	var near: PackedByteArray = PackedByteArray()
	near.resize(w.width * w.height)
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n.kind != PathNode.KIND_PATH:
			continue
		for y: int in range(maxi(0, n.tile.y - NEAR_PATH), mini(w.height, n.tile.y + NEAR_PATH + 1)):
			for x: int in range(maxi(0, n.tile.x - NEAR_PATH), mini(w.width, n.tile.x + NEAR_PATH + 1)):
				near[y * w.width + x] = 1
	var out: Array[Vector3i] = []
	for y: int in range(0, w.height, 2):
		for x: int in range(0, w.width, 2):
			if near[y * w.width + x] == 0:
				continue
			for dir: int in 4:
				var center: Vector2i = Vector2i(x, y)
				var cmd: Dictionary = _station(p, def_id, center, dir)
				var first: Vector2i = Vector2i(int(cmd["x"]), int(cmd["y"]))
				var fwd: Vector2i = World.DIRS[dir]
				var ok: bool = true
				for k: int in LENGTH + 4:
					var t: Vector2i = first + fwd * k
					if not w.in_map(t) or not w.is_owned(t) or w.is_water(t):
						ok = false
						break
				if not ok or _relief(p, first, dir) < RELIEF:
					continue
				if p.check(cmd).ok:
					out.append(Vector3i(x, y, dir))
	return out


## How much the corners differ in front of a station starting at first.
static func _relief(p: Park, first: Vector2i, dir: int) -> int:
	var w: World = p.world
	var fwd: Vector2i = World.DIRS[dir]
	var side: Vector2i = World.DIRS[(dir + 1) % 4]
	var lo: int = 1 << 20
	var hi: int = -1
	for a: int in range(0, LENGTH + AHEAD):
		for b: int in range(-SIDE, SIDE + 1):
			var t: Vector2i = first + fwd * a + side * b
			if not w.in_map(t):
				continue
			lo = mini(lo, w.tile_low(t))
			hi = maxi(hi, w.tile_top(t))
	return hi - lo if hi >= 0 else 0


func _types(p: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var ids: PackedStringArray = PackedStringArray(_lib.rides.keys())
	ids.sort()
	for id: String in ids:
		var def: RideDef = _lib.rides[id]
		if def.kind != "tracked" or def.category != "coaster" or def.track.has("modes"):
			continue
		var fam: Array = def.track.get("families", [])
		if not fam.has("station") or not fam.has("chain_lift") or not fam.has("gentle_slope"):
			continue
		if RideArea.is_available(p, id):
			out.append(id)
	return out


func _starts() -> void:
	var parks: PackedStringArray = PARKS
	if OS.get_environment("PARKS") != "":
		parks = OS.get_environment("PARKS").split(",", false)
	var per: int = int(OS.get_environment("STARTS")) if OS.get_environment("STARTS") != "" else 15
	var only: int = int(OS.get_environment("ONLY")) if OS.get_environment("ONLY") != "" else -1
	var tally: Dictionary = {}
	var whys: Dictionary = {}
	var n: int = 0
	var began: int = Time.get_ticks_msec()
	for park_id: String in parks:
		var probe: Park = _load(park_id)
		var types: PackedStringArray = _types(probe)
		if types.is_empty():
			print("PARK %s: no coaster with a chain open on day one" % park_id)
			continue
		var spots: Array[Vector3i] = _spots(probe, types[0])
		print("PARK %s %dx%d cash $%d, types %s, %d spots" % [park_id, probe.world.width, probe.world.height, probe.finance.cash / 100, ", ".join(types), spots.size()])
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash(park_id)
		# Half the starts on steep ground (STEEP meters or more in front),
		# where there is any.
		var steep: Array[Vector3i] = []
		for s: Vector3i in spots:
			@warning_ignore("integer_division")
			var first: Vector2i = Vector2i(s.x, s.y) - World.DIRS[s.z] * ((LENGTH - 1) / 2)
			if _relief(probe, first, s.z) >= STEEP:
				steep.append(s)
		print("  %d of them steep" % steep.size())
		var picked: Array[Vector3i] = []
		var tries: int = 0
		while picked.size() < per and tries < 5000 and not spots.is_empty():
			tries += 1
			var pool: Array[Vector3i] = steep if picked.size() % 2 == 0 and not steep.is_empty() else spots
			var s: Vector3i = pool[rng.randi_range(0, pool.size() - 1)]
			var far: bool = true
			for q: Vector3i in picked:
				if absi(q.x - s.x) + absi(q.y - s.y) < SPREAD:
					far = false
					break
			if far:
				picked.append(s)
		for s: Vector3i in picked:
			var type: String = types[rng.randi_range(0, types.size() - 1)]
			var plan: Array = _plan(rng)
			if only >= 0 and n != only:
				n += 1
				continue
			var line: Dictionary = _one(park_id, s, type, plan)
			var key: String = str(line["key"])
			tally[key] = int(tally.get(key, 0)) + 1
			if key == "no":
				var why: String = str(line["why"])
				whys[why] = int(whys.get(why, 0)) + 1
			print("%d %s %s: %s" % [n, park_id.substr(0, 3), type, line["text"]])
			n += 1
	var parts: PackedStringArray = PackedStringArray()
	for k: String in ["found", "found_bare", "no", "station"]:
		parts.append("%s %d" % [k, int(tally.get(k, 0))])
	var why_parts: PackedStringArray = PackedStringArray()
	var keys: Array = whys.keys()
	keys.sort()
	for k: Variant in keys:
		why_parts.append("%s %d" % [k, whys[k]])
	print("TOTAL %d starts in %.0f s: %s; no by why: %s" % [n, float(Time.get_ticks_msec() - began) / 1000.0, ", ".join(parts), ", ".join(why_parts)])
	print(_ghost_totals())


## A start's plan: [straights, climb pieces, end], end 0 nothing (on the
## climb), 1 level top, 2 a drop, 3 one curve.
static func _plan(rng: RandomNumberGenerator) -> Array:
	return [rng.randi_range(0, 3), rng.randi_range(2, 8), rng.randi_range(0, 3), rng.randi_range(1, 3), rng.randi_range(0, 3)]


func _one(park_id: String, s: Vector3i, type: String, plan: Array) -> Dictionary:
	var p: Park = _load(park_id)
	var start: Dictionary = _station(p, type, Vector2i(s.x, s.y), s.z, _rim)
	var old_z: int = int(_station(p, type, Vector2i(s.x, s.y), s.z)["z"])
	var asked: Dictionary = _ghost(p, start)
	var res: CommandResult = p.execute(start)
	if not res.ok:
		return {"key": "station", "text": "station refused %s" % res.error}
	if int(start["z"]) != old_z:
		_raised += 1
	var ghost: Dictionary = _counted(asked)
	var r: Ride = p.rides.ride(int(res.data.get("id", 0)))
	var ids: Array = []
	for k: int in int(plan[0]):
		ids.append("straight")
	ids.append("slope_0_1:lift")
	for k: int in int(plan[1]) - 1:
		ids.append("slope_1_1:lift")
	match int(plan[2]):
		1:
			ids.append("slope_1_0:lift")
		2:
			ids.append("slope_1_0:lift")
			ids.append("slope_0_m1")
			for k: int in int(plan[3]) - 1:
				ids.append("slope_m1_m1")
			ids.append("slope_m1_0")
		3:
			ids.append("slope_1_0:lift")
			var hand: String = "l" if int(plan[4]) % 2 == 0 else "r"
			ids.append("curve_%s_%s" % ["small" if int(plan[4]) >= 2 else "medium", hand])
	var built: PackedStringArray = PackedStringArray()
	var stop: String = ""
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		var mod: String = parts[1] if parts.size() > 1 else ""
		var piece: TrackPiece = TrackCatalog.piece(parts[0])
		if piece != null and mod == "lift" and not TrackBuilder.modifier_fits(r.def, piece, true, "lift"):
			mod = ""
		var b: CommandResult = p.execute(TrackArea.track_build(r.id, true, parts[0], mod, 0))
		if not b.ok:
			stop = "%s refused %s" % [parts[0], b.error]
			break
		built.append(str(item))
	var shape: String = ("GHOST %s by %s; " % [ghost["end"], ghost["by"]] if not ghost.is_empty() else "") + ("z %d not %d; " % [int(start["z"]), old_z] if int(start["z"]) != old_z else "") + "at %d,%d dir %d relief %d: %d straight, climb %d, end %s%s; built %d of %d%s" % [s.x, s.y, s.z,
		_relief(p, Vector2i(int(start["x"]), int(start["y"])), s.z), int(plan[0]), int(plan[1]), ["none", "level", "drop", "curve"][int(plan[2])],
		"" if int(plan[2]) != 2 else " %d" % int(plan[3]), built.size(), ids.size(), "" if stop == "" else " (" + stop + ")"]
	var e: Dictionary = r.track.end_state(true)
	shape += "; end z %d over %d ground, %.1f m up, top limit %d, owned ahead %d of 8" % [int(e["z"]), p.world.tile_top(e["tile"]),
		float(int(e["z"]) - r.track.station_z), int(r.def.track.get("max_height", 0)), _owned_ahead(p, e["tile"], int(e["dir"]), 8)]
	var t0: int = Time.get_ticks_msec()
	var f: TrackFinisher = _finish(p, r, TrackFinisher.Style.SIMPLE)
	var ms: int = Time.get_ticks_msec() - t0
	if f.route.is_empty() and not ghost.is_empty():
		# A warned start: would Gentle or Wild bring it home?
		for style: int in [TrackFinisher.Style.GENTLE, TrackFinisher.Style.WILD]:
			var other: TrackFinisher = _finish(p, r, style)
			if not other.route.is_empty():
				_false += 1
				print("FALSE warning: %s brings home %s" % [TrackFinisher.Style.keys()[style], shape])
				break
	if not f.route.is_empty() and not ghost.is_empty():
		_false += 1
		print("FALSE warning: Simple brings home %s" % shape)
	if f.route.is_empty():
		var why: String = f.why if f.why != "" else "none"
		var walled: String = TrackCloser.walled(p, r)
		if walled != "":
			walled += " by " + TrackCloser.walled_by(p, r)
		var text: String = "%s | NO why '%s' walled '%s' nodes %d %d ms; behind the station %s, in front %s" % [shape, why, walled, f.nodes, ms, _behind(p, r), _ahead(p, r)]
		print(text)
		if OS.get_environment("TRACE") != "":
			print("    finisher: ", " | ".join(f.trace))
		if _diag:
			_diagnose(p, r)
		return {"key": "no", "why": why + ("/" + walled if walled != "" else ""), "text": "(above)"}
	var text2: String = "%s | found %d pieces off %d nodes %d %d ms" % [shape, f.route.size(), f.take_off, f.nodes, ms]
	var done: CommandResult = p.execute(f.command())
	if done.ok and r.track.is_circuit_complete():
		var gates: int = _gate_spots(p, r)
		if gates >= 2:
			_gated += 1
		text2 += ", gate spots %d" % gates
		if _test:
			Fx.run_test(p, r.id)
			text2 += ", test %s %s" % ["passed" if r.track.test_state == TrackRide.TestState.PASSED else "FAILED", r.test_fail]
	else:
		text2 += ", build refused %s" % done.error
	return {"key": "found" if not built.is_empty() else "found_bare", "text": text2}


## What stands on the tile behind the station, at its height: "clear", or
## the world's blocker.
static func _behind(p: Park, r: Ride) -> String:
	var seg: TrackSegment = r.track.segments[0]
	return _what(p, seg.tile_in - World.DIRS[seg.dir_in], seg.z_in)


static func _ahead(p: Park, r: Ride) -> String:
	var e: Dictionary = r.track.end_state(true)
	return _what(p, e["tile"], int(e["z"]))


static func _what(p: Park, tile: Vector2i, z: int) -> String:
	var b: Dictionary = p.world.blocker(tile, z, z + 3)
	if b.is_empty():
		return "clear at %s" % str(tile)
	if b.has("reason"):
		return "%s at %s (ground %d, track %d)" % [b["reason"], str(tile), p.world.tile_top(tile), z]
	return "%s %d at %s" % [["path", "ride", "track", "stall", "scenery", "gate"][int(b["kind"])], int(b["id"]), str(tile)]
