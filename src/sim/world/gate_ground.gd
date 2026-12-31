# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GateGround
extends RefCounted
## The land a ride's gate needs changed before a queue or path can leave it
## (QA tenth round, finding 2). Pure: it reads the park and makes one
## land_shape command, priced as the Land tool prices it (LandArea).
##
## For a gate spot (its tile, the way it faces and the station's level) it
## works out the fewest corners to move, straight out from the gate:
## - the gate's tile: every corner into the plinth's range, from PLINTH_MAX
##   below the level up to the level (RideArea.plinth_site);
## - the tile in front: no corner above the level, so a flat piece fits;
## - then, while the ground still rises above the way, a ramp up of one
##   path step a tile (PathNode.SLOPE_RISE): the far corners of each tile no
##   higher than the ramp's top. It ends on the first tile past the one in
##   front where a flat piece, or a ramp up of one step, fits as the ground
##   is: the way goes on from there over the ground.
## At most MAX_TILES tiles in all. A tile that is not the park's, has water,
## a path, a stall, the park gate, or another ride on it or beside it is not
## changed: the spot gives up and says what is in the way.
##
## Several spots (an entrance and an exit) go into one command: each corner
## gets the range every spot allows, and two that do not overlap give up.
@warning_ignore_start("integer_division")

## Gate tile, the tile in front and the ramp, together.
const MAX_TILES: int = 6

## Why a spot gives up, as codes for the words: "owned" (land the park does
## not own), "water", "path" (a path or queue there), "ride" (another ride's
## track or supports on or beside it), "stall", "gate" (the park gate),
## "steep" (the hill keeps rising past MAX_TILES), "clash" (two spots want
## one corner at heights that do not meet), "land" (the Land rules refuse
## it: data "error" and "name" say why), "none" (nothing needs to change).


## The level a station's gates stand at, as RideLink.gates_of gives it.
static func level_of(ride: Ride, station: int) -> int:
	if station <= 0 or ride.track == null:
		return ride.base_z
	return ride.track.station_ground(station)


## What one gate spot needs: {"ok": bool, "ranges": Dictionary (corner key
## to Vector2i(lo, hi)), "tiles": Array[Vector2i] (in order out from the
## gate), "why": code, "name": the thing in the way, "tile": where}. ok with
## empty ranges when nothing needs to change. Pure.
static func spot(park: Park, ride_id: int, tile: Vector2i, dir: int, level: int) -> Dictionary:
	var w: World = park.world
	var row: int = w.width + 1
	var ranges: Dictionary = {}
	var tiles: Array[Vector2i] = []
	var out: Dictionary = {"ok": false, "ranges": ranges, "tiles": tiles, "why": "", "name": "", "tile": tile}
	if dir < 0 or dir > 3 or not w.in_map(tile):
		out["why"] = "owned"
		return out
	var step: Vector2i = World.DIRS[dir]
	# The gate's tile: into the plinth's range.
	_want(w, ranges, tile, [0, 1, 2, 3], level - RideArea.PLINTH_MAX, level)
	tiles.append(tile)
	# The tile in front, and the ramp while the ground rises above the way.
	var h: int = level
	var t: Vector2i = tile + step
	var first: bool = true
	while true:
		if not w.in_map(t):
			out["why"] = "owned"
			out["tile"] = t
			return out
		if not first and _fits(w, t, dir, h):
			break
		if tiles.size() >= MAX_TILES:
			out["why"] = "steep"
			out["tile"] = t
			return out
		if first:
			# A flat piece at the gate's level: no corner above it.
			_want_edge(w, ranges, t, dir, -1000, h)
			_want_edge(w, ranges, t, (dir + 2) % 4, -1000, h)
			first = false
		else:
			# A ramp up from h: the far corners no higher than its top.
			_want_edge(w, ranges, t, dir, -1000, h + PathNode.SLOPE_RISE)
			h += PathNode.SLOPE_RISE
		tiles.append(t)
		t += step
	# Only the corners that really move count; the tiles they touch must be
	# free of what may not be moved.
	var moved: Array[int] = []
	for key: Variant in _sorted_keys(ranges):
		var k: int = int(key)
		var r: Vector2i = ranges[k]
		var now: int = w.corners[k]
		if now < r.x or now > r.y:
			moved.append(k)
	for k: int in moved:
		var cx: int = k % row
		var cy: int = k / row
		for ty: int in [cy - 1, cy]:
			for tx: int in [cx - 1, cx]:
				var at: Vector2i = Vector2i(tx, ty)
				if not w.in_map(at):
					continue
				var why: Dictionary = _in_the_way(park, ride_id, at)
				if not why.is_empty():
					out["why"] = why["why"]
					out["name"] = why.get("name", "")
					out["tile"] = at
					return out
	out["ok"] = true
	if moved.is_empty():
		out["why"] = "none"
	return out


## One land_shape command for the spots given (each a spot() result), with
## its price and what it moves: {"ok": bool, "command": Dictionary ({} when
## nothing moves), "cost": int (cents), "tiles": int (tiles whose ground
## changes), "why": code, "name", "tile", "error" (the Land code when it
## refuses), "changes": every corner it moves, pushed ones too, as
## [cx, cy, old, new] for World.ghost_ground}. Pure.
static func plan(park: Park, spots: Array) -> Dictionary:
	var w: World = park.world
	var row: int = w.width + 1
	var out: Dictionary = {"ok": false, "command": {}, "cost": 0, "tiles": 0, "why": "", "name": "", "tile": Vector2i(-1, -1), "error": "", "changes": []}
	var merged: Dictionary = {}
	for s: Variant in spots:
		var one: Dictionary = s
		if not bool(one.get("ok", false)):
			out["why"] = one.get("why", "")
			out["name"] = one.get("name", "")
			out["tile"] = one.get("tile", Vector2i(-1, -1))
			return out
		var ranges: Dictionary = one["ranges"]
		for key: Variant in _sorted_keys(ranges):
			var k: int = int(key)
			var r: Vector2i = ranges[k]
			var had: Vector2i = merged.get(k, Vector2i(-1000, 1000))
			var both: Vector2i = Vector2i(maxi(had.x, r.x), mini(had.y, r.y))
			if both.x > both.y:
				out["why"] = "clash"
				out["tile"] = Vector2i(k % row, k / row)
				return out
			merged[k] = both
	var corners: Array = []
	var touched: Dictionary[Vector2i, bool] = {}
	for key: Variant in _sorted_keys(merged):
		var k: int = int(key)
		var r: Vector2i = merged[k]
		var now: int = w.corners[k]
		var to: int = clampi(now, r.x, r.y)
		if to == now:
			continue
		var cx: int = k % row
		var cy: int = k / row
		corners.append([cx, cy, to])
		for ty: int in [cy - 1, cy]:
			for tx: int in [cx - 1, cx]:
				if w.in_map(Vector2i(tx, ty)):
					touched[Vector2i(tx, ty)] = true
	if corners.is_empty():
		out["ok"] = true
		out["why"] = "none"
		return out
	var cmd: Dictionary = LandArea.shape(corners)
	var res: CommandResult = park.check(cmd)
	out["command"] = cmd
	out["cost"] = res.cost
	out["tiles"] = touched.size()
	if not res.ok:
		out["why"] = "land"
		out["error"] = res.error
		var b: Variant = res.data.get("blocker")
		out["name"] = str((b as Dictionary).get("name", "")) if b is Dictionary else ""
		var at: Variant = res.data.get("tile")
		out["tile"] = at if at is Vector2i else Vector2i(-1, -1)
		return out
	out["changes"] = res.data.get("corners", [])
	out["ok"] = true
	return out


## A flat piece at h, or a ramp up from h going dir, fits on t with no more
## change: its near corners are the far ones of the tile before, held at h
## or lower already, so only its far corners count. Pure.
static func _fits(w: World, t: Vector2i, dir: int, h: int) -> bool:
	var far: Vector2i = w.edge_corners(t, dir)
	return maxi(far.x, far.y) <= h + PathNode.SLOPE_RISE


## What on tile at stops the ground there from moving: {} when nothing. The
## ride's own station, gates and track may be there: the Land rules judge
## those (a station that rests on the ground refuses the change).
static func _in_the_way(park: Park, ride_id: int, at: Vector2i) -> Dictionary:
	var w: World = park.world
	if not w.is_owned(at):
		return {"why": "owned"}
	if w.is_water(at):
		return {"why": "water"}
	if at == w.gate_tile:
		return {"why": "gate"}
	for e: Dictionary in w.elements_at(at):
		var kind: int = int(e["kind"])
		var id: int = int(e["id"])
		match kind:
			World.EL_PATH:
				return {"why": "path"}
			World.EL_STALL:
				var s: Stall = park.stalls.stall(id)
				return {"why": "stall", "name": s.name if s != null else ""}
			World.EL_GATE:
				return {"why": "gate"}
			World.EL_RIDE, World.EL_TRACK:
				if id != ride_id:
					var r: Ride = park.rides.ride(id)
					return {"why": "ride", "name": r.name if r != null else ""}
	return {}


## Every corner of t into [lo, hi]; corners (0 NW, 1 NE, 2 SW, 3 SE) listed.
static func _want(w: World, ranges: Dictionary, t: Vector2i, which: Array, lo: int, hi: int) -> void:
	var row: int = w.width + 1
	for i: Variant in which:
		var c: Vector2i = t + Vector2i(int(i) % 2, int(i) / 2)
		_narrow(ranges, c.y * row + c.x, lo, hi)


## The two corners of t on its edge facing dir into [lo, hi].
static func _want_edge(w: World, ranges: Dictionary, t: Vector2i, dir: int, lo: int, hi: int) -> void:
	var row: int = w.width + 1
	var a: Vector2i
	var b: Vector2i
	match dir:
		0:
			a = t
			b = t + Vector2i(1, 0)
		1:
			a = t + Vector2i(1, 0)
			b = t + Vector2i(1, 1)
		2:
			a = t + Vector2i(0, 1)
			b = t + Vector2i(1, 1)
		_:
			a = t
			b = t + Vector2i(0, 1)
	_narrow(ranges, a.y * row + a.x, lo, hi)
	_narrow(ranges, b.y * row + b.x, lo, hi)


static func _narrow(ranges: Dictionary, key: int, lo: int, hi: int) -> void:
	var had: Vector2i = ranges.get(key, Vector2i(-1000, 1000))
	ranges[key] = Vector2i(maxi(had.x, lo), mini(had.y, hi))


## A Dictionary's int keys, lowest first, so nothing hangs on its order.
static func _sorted_keys(d: Dictionary) -> Array:
	var keys: Array = d.keys()
	keys.sort()
	return keys
