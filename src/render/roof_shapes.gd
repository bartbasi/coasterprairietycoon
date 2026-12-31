# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Roofs that join (docs/art/STYLE.md, "Roofs that join"). Roofs on walls of
## the same item at the same height on neighboring tiles are drawn as one
## roof over the whole house, the way path pieces pick their shape from their
## neighbors. Drawing only: the park, its saves and its rules never see it.
##
## Each tile still draws one mesh, chosen from a small set built on demand
## by src/models/scenery/roof_join.gd from a shape key, turned a quarter turn
## at a time and lifted to its height. Pure functions of the tiles: the same
## house always gives the same keys, chimneys and flags.
##
## Gable kinds: every largest rectangle of the house gets a gable along its
## longer side; deeper than 4 tiles it gets two or more ridges side by side.
## The roof is the highest of those gables, so an L or a T closes with
## valleys. The pitch is 0.75 (0.5625 when a ridge spans 4 tiles), so a ridge
## stays at most 4.5 m over the eave.
## Tent kinds: the house is cut into rectangles of at most 4 by 4 tiles, each
## a tent with one tip, meeting in gutters.
## Flat kinds: one deck with a border on the outside only; the jungle slab
## steps up toward the middle. Their decoration is spread over the house by
## each tile's place.

const RoofJoin = preload("res://src/models/scenery/roof_join.gd")

## The most tiles one joined roof takes. A bigger area draws tile by tile.
const LIMIT: int = 400
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const TILE: float = 4.0
const PITCH: float = 0.75
const PITCH_DEEP: float = 0.5625
## Highest tip of a tent over the eave, meters.
const TENT_CAP: float = 4.5
## The three sample points along each local side, in a fixed order round
## the tile (north, east, south, west), as (i, j) steps of 2 m from the middle.
const SIDE_POINTS: Array = [
	[Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)],
	[Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)],
	[Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1)],
	[Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)],
]
## Off draws every roof alone, as before (for pictures that compare).
static var enabled: bool = true
## The eight neighbors in local order: N, NE, E, SE, S, SW, W, NW.
const RING: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]


## How a roof item is drawn when it joins its neighbors, or {} when it
## stands alone and draws as before. {"join": shape key for the model params,
## "rot": quarter turns, "lift": meters to raise it, "decos": [[deco key,
## Vector3 (x, height over the eave, z) in world meters, yaw, scale], ...]}.
## The decorations of a house come with one of its tiles. memo is shared over
## one rebuild, so each house is worked out once. Pure.
static func tile_info(p: Park, id: int, memo: Dictionary) -> Dictionary:
	if memo.has(id):
		return memo[id]
	if not enabled:
		return {}
	var w: World = p.world
	var rec: Dictionary = w.scenery_item(id)
	var model: String = model_of(p, rec)
	if model.is_empty():
		memo[id] = {}
		return {}
	var def_id: String = str(rec["def"])
	var z: int = int(rec.get("z", 0))
	var start: Vector2i = rec["tile"]
	var ids: Dictionary[Vector2i, int] = {start: id}
	var tiles: Array[Vector2i] = [start]
	var at: int = 0
	while at < tiles.size():
		var t: Vector2i = tiles[at]
		at += 1
		for d: Vector2i in DIRS:
			var n: Vector2i = t + d
			if ids.has(n):
				continue
			var other: int = roof_at(p, n, def_id, z)
			if other == 0:
				continue
			ids[n] = other
			tiles.append(n)
		if tiles.size() > LIMIT:
			break
	if tiles.size() == 1 or tiles.size() > LIMIT:
		for t: Vector2i in tiles:
			memo[ids[t]] = {}
		return {}
	tiles.sort_custom(_before)
	var hint: int = int(w.scenery_item(ids[tiles[0]]).get("rot", 0))
	var shape: Dictionary = shape_region(model, tiles, hint)
	var per: Dictionary = shape["tiles"]
	var house: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in tiles:
		house.append(ids[t])
	for t: Vector2i in tiles:
		var a: Array = per[t]
		memo[ids[t]] = {"join": a[0], "rot": a[1], "lift": a[2], "decos": [], "house": house}
	for d: Array in shape["decos"]:
		var p3: Vector3 = d[1]
		var home: Vector2i = Vector2i(floori(p3.x / TILE), floori(p3.z / TILE))
		if not ids.has(home):
			home = tiles[0]
		(memo[ids[home]]["decos"] as Array).append(d)
	return memo[id]


## The model id of a roof record that may join, or "" (a roof on posts, an
## edge piece, a big item or a roof kind that stands alone). Pure.
static func model_of(p: Park, rec: Dictionary) -> String:
	if rec.is_empty() or not rec.has("roof") or rec.has("edge") or int(rec.get("size", 1)) != 1:
		return ""
	var def: SceneryDef = p.defs.scenery_item(str(rec.get("def", ""))) if p.defs != null else null
	if def == null or RoofJoin.family(def.model).is_empty():
		return ""
	return def.model


## The id of a roof on walls of def_id with its box from z on tile n, or 0.
static func roof_at(p: Park, n: Vector2i, def_id: String, z: int) -> int:
	var w: World = p.world
	for e: Dictionary in w.elements_at(n):
		if int(e["kind"]) != World.EL_SCENERY or int(e["from"]) != z:
			continue
		var rec: Dictionary = w.scenery_item(int(e["id"]))
		if str(rec.get("def", "")) == def_id and rec.has("roof") and not rec.has("edge") and int(rec.get("size", 1)) == 1:
			return int(e["id"])
	return 0


## Every tile of a roof on walls that may join, in the houses that touch
## these tiles or their neighbors: what to draw again when they change.
## memo as in tile_info(). Pure.
static func houses_near(p: Park, tiles: Array[Vector2i], memo: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary[Vector2i, bool] = {}
	var found: Dictionary[int, bool] = {}
	var w: World = p.world
	for t0: Vector2i in tiles:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var t: Vector2i = t0 + Vector2i(dx, dy)
				if seen.has(t) or not w.in_map(t):
					continue
				seen[t] = true
				for e: Dictionary in w.elements_at(t):
					var id: int = int(e["id"])
					if int(e["kind"]) != World.EL_SCENERY or found.has(id):
						continue
					if model_of(p, w.scenery_item(id)).is_empty():
						continue
					var info: Dictionary = tile_info(p, id, memo)
					found[id] = true
					out.append(w.scenery_item(id)["tile"])
					if info.is_empty():
						continue
					for other: int in info.get("house", PackedInt32Array()):
						if not found.has(other):
							found[other] = true
							out.append(w.scenery_item(other)["tile"])
	return out


static func _before(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)


## The shapes of one house of a roof model over these tiles (any order, no
## repeats). hint: the quarter turn of its first tile, which picks the ridge
## of a square gable house. {"tiles": {tile: [shape key, rot, lift]},
## "decos": [...] as in tile_info()}. Pure.
static func shape_region(model: String, tiles: Array[Vector2i], hint: int = 0) -> Dictionary:
	var fam: String = RoofJoin.family(model)
	var set: Dictionary[Vector2i, bool] = {}
	for t: Vector2i in tiles:
		set[t] = true
	var sorted: Array[Vector2i] = tiles.duplicate()
	sorted.sort_custom(_before)
	var out: Dictionary = {"tiles": {}, "decos": []}
	match fam:
		"G":
			_gables(model, sorted, set, hint, out)
		"T":
			_tents(model, sorted, set, out)
		"F":
			_flats(model, sorted, set, out)
		"S":
			_steps(model, sorted, set, out)
	return out


# Heights ----------------------------------------------------------------------

## A part of a sloped roof: [x0, z0, x1, z1] in meters, kind (0 a gable with
## its ridge along x, 1 along z, 2 a tent), and its pitch or tent height.
static func _part_h(part: Array, q: Vector2) -> float:
	var kind: int = part[4]
	if kind == 2:
		var hw: float = (float(part[2]) - float(part[0])) * 0.5
		var hd: float = (float(part[3]) - float(part[1])) * 0.5
		var cx: float = float(part[0]) + hw
		var cz: float = float(part[1]) + hd
		return float(part[5]) * maxf(0.0, 1.0 - maxf(absf(q.x - cx) / hw, absf(q.y - cz) / hd))
	var c: float = q.y if kind == 0 else q.x
	var a: float = float(part[1]) if kind == 0 else float(part[0])
	var b: float = float(part[3]) if kind == 0 else float(part[2])
	return float(part[5]) * maxf(0.0, minf(c - a, b - c))


## The roof height over the eave at q (meters) as drawn on tile t: the
## highest of the parts that cover t.
static func _h(parts: Array, of: Dictionary, t: Vector2i, q: Vector2) -> float:
	var best: float = 0.0
	for i: int in of.get(t, PackedInt32Array()):
		best = maxf(best, _part_h(parts[i], q))
	return best


static func _point(t: Vector2i, ij: Vector2) -> Vector2:
	return Vector2(float(t.x) * TILE + 2.0 + 2.0 * ij.x, float(t.y) * TILE + 2.0 + 2.0 * ij.y)


## A local step (i, j) turned r quarter turns, as the instance basis turns
## the mesh (Basis(UP, r * PI / 2) takes (x, z) to (z, -x)).
static func turn(r: int, v: Vector2i) -> Vector2i:
	var o: Vector2i = v
	for k: int in posmod(r, 4):
		o = Vector2i(o.y, -o.x)
	return o


static func turnf(r: int, v: Vector2) -> Vector2:
	var o: Vector2 = v
	for k: int in posmod(r, 4):
		o = Vector2(o.y, -o.x)
	return o


static func _side_of(v: Vector2i) -> int:
	return DIRS.find(v)


# Gables -----------------------------------------------------------------------

static func _gables(model: String, tiles: Array[Vector2i], set: Dictionary[Vector2i, bool], hint: int, out: Dictionary) -> void:
	var rects: Array[Rect2i] = max_rects(tiles, set)
	var allowed: Array[Dictionary] = wings(rects, hint)
	var strips: Array = []
	var deep: bool = false
	for ri: int in rects.size():
		var r: Rect2i = rects[ri]
		var along_x: bool = _along_x(r, hint)
		var depth: int = r.size.y if along_x else r.size.x
		var at: int = 0
		for d: int in split(depth):
			if d == 4:
				deep = true
			if along_x:
				strips.append([r.position.x * TILE, (r.position.y + at) * TILE, r.end.x * TILE, (r.position.y + at + d) * TILE, 0, ri])
			else:
				strips.append([(r.position.x + at) * TILE, r.position.y * TILE, (r.position.x + at + d) * TILE, r.end.y * TILE, 1, ri])
			at += d
	var s: float = PITCH_DEEP if deep else PITCH
	var parts: Array = []
	for st: Array in strips:
		parts.append([st[0], st[1], st[2], st[3], st[4], s])
	var of: Dictionary = _cover(parts, tiles)
	# A wing's roof runs into a bigger roof up to its ridge, and no further.
	for t: Vector2i in tiles:
		var kept: PackedInt32Array = PackedInt32Array()
		for i: int in of[t]:
			if allowed[int(strips[i][5])].has(t):
				kept.append(i)
		of[t] = kept
	_sloped_keys("G", tiles, set, parts, of, out)
	_gable_decos(model, tiles, set, parts, of, out)


static func _along_x(r: Rect2i, hint: int) -> bool:
	return r.size.x > r.size.y or (r.size.x == r.size.y and posmod(hint, 2) == 0)


## For each rectangle, the tiles its gable covers. Where a smaller wing
## (shallower, else shorter, else later) overlaps a bigger rectangle, the
## wing keeps only the bigger one's half nearest the side it leaves by, so
## its roof meets the bigger roof in valleys up to that ridge and never
## comes out on the far side. Pure.
static func wings(rects: Array[Rect2i], hint: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Rect2i in rects:
		var d: Dictionary = {}
		for y: int in range(r.position.y, r.end.y):
			for x: int in range(r.position.x, r.end.x):
				d[Vector2i(x, y)] = true
		out.append(d)
	for a: int in rects.size():
		for b: int in rects.size():
			if a == b or not rects[a].intersects(rects[b]) or not _smaller(rects[a], rects[b], a, b, hint):
				continue
			var ra: Rect2i = rects[a]
			var rb: Rect2i = rects[b]
			var cut: Rect2i = ra.intersection(rb)
			var cx: float = float(rb.position.x + rb.end.x) * 0.5
			var cz: float = float(rb.position.y + rb.end.y) * 0.5
			var west: bool = ra.position.x < rb.position.x
			var east: bool = ra.end.x > rb.end.x
			var north: bool = ra.position.y < rb.position.y
			var south: bool = ra.end.y > rb.end.y
			for y: int in range(cut.position.y, cut.end.y):
				for x: int in range(cut.position.x, cut.end.x):
					var px: float = float(x) + 0.5
					var pz: float = float(y) + 0.5
					var keep: bool = true
					if west != east:
						keep = keep and (px <= cx if west else px >= cx)
					if north != south:
						keep = keep and (pz <= cz if north else pz >= cz)
					if not keep:
						out[a].erase(Vector2i(x, y))
	return out


## True when rectangle a is the wing of b: shallower, else shorter, else
## later in the list.
static func _smaller(a: Rect2i, b: Rect2i, ia: int, ib: int, hint: int) -> bool:
	var da: int = a.size.y if _along_x(a, hint) else a.size.x
	var db: int = b.size.y if _along_x(b, hint) else b.size.x
	if da != db:
		return da < db
	var la: int = maxi(a.size.x, a.size.y)
	var lb: int = maxi(b.size.x, b.size.y)
	if la != lb:
		return la < lb
	return ia > ib


## Every largest rectangle of tiles inside the set (none can grow by a row
## or a column). Pure.
static func max_rects(tiles: Array[Vector2i], set: Dictionary[Vector2i, bool]) -> Array[Rect2i]:
	var right: Dictionary[Vector2i, int] = {}
	var down: Dictionary[Vector2i, int] = {}
	for t: Vector2i in tiles:
		right[t] = _run(set, t, Vector2i(1, 0))
		down[t] = _run(set, t, Vector2i(0, 1))
	var out: Array[Rect2i] = []
	for t: Vector2i in tiles:
		var mw: int = right[t]
		var h: int = 1 << 20
		for w: int in range(1, mw + 1):
			h = mini(h, down[Vector2i(t.x + w - 1, t.y)])
			# Grows right while the next column is as tall.
			var nxt: Vector2i = Vector2i(t.x + w, t.y)
			if w < mw and down[nxt] >= h:
				continue
			var left: Vector2i = Vector2i(t.x - 1, t.y)
			if set.has(left) and down[left] >= h:
				continue
			var up: Vector2i = Vector2i(t.x, t.y - 1)
			if set.has(up) and right[up] >= w:
				continue
			out.append(Rect2i(t, Vector2i(w, h)))
	return out


static func _run(set: Dictionary[Vector2i, bool], t: Vector2i, d: Vector2i) -> int:
	var n: int = 0
	var at: Vector2i = t
	while set.has(at):
		n += 1
		at += d
	return n


## A run of n tiles cut into parts of at most 4, as even as can be, the
## bigger ones first. Pure.
static func split(n: int) -> Array[int]:
	if n <= 4:
		return [n]
	var k: int = ceili(float(n) / 4.0)
	@warning_ignore("integer_division")
	var base: int = n / k
	var extra: int = n % k
	var out: Array[int] = []
	for i: int in k:
		out.append(base + (1 if i < extra else 0))
	return out


## For each tile, the parts that cover it.
static func _cover(parts: Array, tiles: Array[Vector2i]) -> Dictionary:
	var of: Dictionary = {}
	for t: Vector2i in tiles:
		var list: PackedInt32Array = PackedInt32Array()
		var c: Vector2 = Vector2((float(t.x) + 0.5) * TILE, (float(t.y) + 0.5) * TILE)
		for i: int in parts.size():
			var pa: Array = parts[i]
			if c.x > float(pa[0]) and c.x < float(pa[2]) and c.y > float(pa[1]) and c.y < float(pa[3]):
				list.append(i)
		of[t] = list
	return of


# Tents ------------------------------------------------------------------------

static func _tents(model: String, tiles: Array[Vector2i], set: Dictionary[Vector2i, bool], out: Dictionary) -> void:
	var parts: Array = []
	for r: Rect2i in cut_rects(tiles, set):
		var x: int = r.position.x
		for w: int in split(r.size.x):
			var z: int = r.position.y
			for d: int in split(r.size.y):
				var top: float = minf(TENT_CAP, 1.5 * float(mini(w, d)) + 0.25)
				parts.append([x * TILE, z * TILE, (x + w) * TILE, (z + d) * TILE, 2, top])
				z += d
			x += w
	var of: Dictionary = _cover(parts, tiles)
	_sloped_keys("T", tiles, set, parts, of, out)
	# One flag on the biggest tent (nearest the middle), a tip on the rest.
	var mid: Vector2 = _middle(tiles)
	var main: int = 0
	for i: int in parts.size():
		if _tent_better(parts[i], parts[main], mid):
			main = i
	var y0: float = RoofJoin.surface_y(model) - 3.0
	for i: int in parts.size():
		var pa: Array = parts[i]
		var c: Vector2 = Vector2((float(pa[0]) + float(pa[2])) * 0.5, (float(pa[1]) + float(pa[3])) * 0.5)
		var key: String = "D:main" if i == main else "D:tip"
		(out["decos"] as Array).append([key, Vector3(c.x, y0 + float(pa[5]), c.y), 0.0, 1.0])


static func _tent_better(a: Array, b: Array, mid: Vector2) -> bool:
	var area_a: float = (float(a[2]) - float(a[0])) * (float(a[3]) - float(a[1]))
	var area_b: float = (float(b[2]) - float(b[0])) * (float(b[3]) - float(b[1]))
	if absf(area_a - area_b) > 0.01:
		return area_a > area_b
	var ca: Vector2 = Vector2((float(a[0]) + float(a[2])) * 0.5, (float(a[1]) + float(a[3])) * 0.5)
	var cb: Vector2 = Vector2((float(b[0]) + float(b[2])) * 0.5, (float(b[1]) + float(b[3])) * 0.5)
	var da: float = ca.distance_squared_to(mid)
	var db: float = cb.distance_squared_to(mid)
	if absf(da - db) > 0.01:
		return da < db
	return ca.y < cb.y or (ca.y == cb.y and ca.x < cb.x)


## The tiles cut into rectangles: from the first tile not yet taken (by row,
## then column) as wide as it goes, then as deep as whole rows go. Pure.
static func cut_rects(tiles: Array[Vector2i], set: Dictionary[Vector2i, bool]) -> Array[Rect2i]:
	var taken: Dictionary[Vector2i, bool] = {}
	var out: Array[Rect2i] = []
	for t: Vector2i in tiles:
		if taken.has(t):
			continue
		var w: int = 0
		while set.has(t + Vector2i(w, 0)) and not taken.has(t + Vector2i(w, 0)):
			w += 1
		var h: int = 1
		while true:
			var full: bool = true
			for i: int in w:
				var c: Vector2i = t + Vector2i(i, h)
				if not set.has(c) or taken.has(c):
					full = false
					break
			if not full:
				break
			h += 1
		for j: int in h:
			for i: int in w:
				taken[t + Vector2i(i, j)] = true
		out.append(Rect2i(t, Vector2i(w, h)))
	return out


static func _middle(tiles: Array[Vector2i]) -> Vector2:
	var lo: Vector2i = tiles[0]
	var hi: Vector2i = tiles[0]
	for t: Vector2i in tiles:
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	return Vector2((float(lo.x) + float(hi.x) + 1.0) * TILE * 0.5, (float(lo.y) + float(hi.y) + 1.0) * TILE * 0.5)


# Keys of sloped tiles ---------------------------------------------------------

## Works out each tile's key: its nine heights (corners, sides and middle,
## relative to its lowest), and for each side whether it is outside (then the
## eave's height under it), joins on smoothly, or steps down to the
## neighbor's heights, with the ridges, valleys and gutters along it (both
## tiles beside a shared ridge draw it, so turned copies stay alike). The
## turn that gives the smallest key is used, so turned repeats of a shape
## share one mesh.
static func _sloped_keys(fam: String, tiles: Array[Vector2i], set: Dictionary[Vector2i, bool], parts: Array, of: Dictionary, out: Dictionary) -> void:
	var per: Dictionary = out["tiles"]
	for t: Vector2i in tiles:
		var own: Dictionary[Vector2i, float] = {}
		var base: float = INF
		for j: int in range(-1, 2):
			for i: int in range(-1, 2):
				var v: float = _h(parts, of, t, _point(t, Vector2(i, j)))
				own[Vector2i(i, j)] = v
				base = minf(base, v)
		# World sides: kind, neighbor heights on the edge, flags per half.
		var kinds: Array[String] = []
		var nvals: Array[Dictionary] = []
		var flags: Array[Dictionary] = []
		for ws: int in 4:
			var d: Vector2i = DIRS[ws]
			var n: Vector2i = t + d
			var vals: Dictionary[Vector2i, float] = {}
			var fl: Dictionary[Vector2, String] = {}
			var kind: String = "o"
			if set.has(n):
				kind = "c"
				for pt: Vector2i in SIDE_POINTS[ws]:
					var v: float = _h(parts, of, n, _point(t, Vector2(pt)))
					vals[pt] = v
					if absf(v - own[pt]) > 0.005:
						kind = "s"
				if kind == "c":
					var pts: Array = SIDE_POINTS[ws]
					for k: int in 2:
						var mid: Vector2 = (Vector2(pts[k]) + Vector2(pts[k + 1])) * 0.5
						var m: Vector2 = _point(t, mid)
						var dv: Vector2 = Vector2(d) * 0.5
						var hm: float = _h(parts, of, t, m)
						var hin: float = _h(parts, of, t, m - dv)
						var hout: float = _h(parts, of, n, m + dv)
						var f: String = "-"
						if hm > hin + 0.02 and hm > hout + 0.02:
							f = "r"
						elif hm < 0.005 and hin > 0.02 and hout > 0.02:
							f = "g"
						elif hm < hin - 0.02 and hm < hout - 0.02:
							f = "v"
						fl[mid] = f
			kinds.append(kind)
			nvals.append(vals)
			flags.append(fl)
		var best: String = ""
		var best_r: int = 0
		for r: int in 4:
			var key: String = fam + ":"
			var hs: PackedStringArray = PackedStringArray()
			for j: int in range(-1, 2):
				for i: int in range(-1, 2):
					hs.append(str(roundi((own[turn(r, Vector2i(i, j))] - base) * 100.0)))
			key += ",".join(hs)
			for ls: int in 4:
				var ws: int = _side_of(turn(r, DIRS[ls]))
				var pts: Array = SIDE_POINTS[ls]
				var s: String = kinds[ws]
				if s == "o":
					s += str(roundi(-base * 100.0))
				elif s == "s":
					var sv: PackedStringArray = PackedStringArray()
					for pt: Vector2i in pts:
						sv.append(str(roundi((float(nvals[ws][turn(r, pt)]) - base) * 100.0)))
					s += ",".join(sv)
				s += "+"
				for k: int in 2:
					var mid: Vector2 = (Vector2(pts[k]) + Vector2(pts[k + 1])) * 0.5
					s += str(flags[ws].get(turnf(r, mid), "-"))
				key += "/" + s
			if best.is_empty() or key < best:
				best = key
				best_r = r
		per[t] = [best, best_r, base]


# Decorations of gable houses -------------------------------------------------

## One chimney and one vane (or what the theme has instead) per house, on
## its highest ridge nearest the middle. Pure.
static func _gable_decos(model: String, tiles: Array[Vector2i], set: Dictionary[Vector2i, bool], parts: Array, of: Dictionary, out: Dictionary) -> void:
	var mid: Vector2 = _middle(tiles)
	var top: float = -1.0
	var best: Vector2 = Vector2.ZERO
	var best_t: Vector2i = tiles[0]
	for t: Vector2i in tiles:
		for j: int in range(-1, 2):
			for i: int in range(-1, 2):
				var q: Vector2 = _point(t, Vector2(i, j))
				var v: float = _h(parts, of, t, q)
				var better: bool = v > top + 0.01
				if not better and absf(v - top) <= 0.01:
					var dq: float = q.distance_squared_to(mid)
					var db: float = best.distance_squared_to(mid)
					better = dq < db - 0.01 or (absf(dq - db) <= 0.01 and (q.y < best.y or (q.y == best.y and q.x < best.x)))
				if better:
					top = v
					best = q
					best_t = t
	# The ridge runs where the height stays: along x or along z.
	var along: Vector2 = Vector2(1, 0)
	var hx: float = _h_any(parts, of, set, best + Vector2(1.0, 0.0))
	var hz: float = _h_any(parts, of, set, best + Vector2(0.0, 1.0))
	if absf(hz - top) < absf(hx - top):
		along = Vector2(0, 1)
	var across: Vector2 = Vector2(along.y, along.x)
	var decos: Array = out["decos"]
	var kinds: Array[String] = RoofJoin.gable_decos(model)
	var taken: Array[Vector2i] = []
	for k: String in kinds:
		var q: Vector2 = best
		var yaw: float = 0.0
		match k:
			"D:chim":
				q = _inside(set, best, along * 1.6 - across * 1.4, along * -1.6 - across * 1.4)
			"D:vane":
				q = _inside(set, best, along * -1.6, along * 1.6)
			"D:side":
				q = _inside(set, best, across * 1.9 + along * 0.6, across * -1.9 + along * 0.6)
				# Faces down the slope, away from the ridge.
				var dn: Vector2 = (q - best).normalized()
				yaw = atan2(dn.x, dn.y)
		var t: Vector2i = Vector2i(floori(q.x / TILE), floori(q.y / TILE))
		if not set.has(t):
			t = best_t
		var h: float = _h(parts, of, t, q)
		decos.append([k, Vector3(q.x, h, q.y), yaw, 1.0])
		taken.append(t)
	if kinds.has("D:chim"):
		_more_chimneys(tiles, set, parts, of, top, across, taken, decos)


## A house of more than 23 tiles gets one more chimney for about every 16
## tiles, spread along its ridges: each goes on the ridge tile farthest from
## the chimneys and the vane it already has, never on a tile next to one of
## them. No random source, so the same house always gets the same chimneys.
static func _more_chimneys(tiles: Array[Vector2i], set: Dictionary[Vector2i, bool], parts: Array, of: Dictionary, top: float, across: Vector2, taken: Array[Vector2i], decos: Array) -> void:
	@warning_ignore("integer_division")
	var want: int = (tiles.size() + 8) / 16 - 1
	if want <= 0:
		return
	# Ridge tiles: their highest point is near the top of the house.
	var ridge: Array[Vector2i] = []
	var peaks: Array[Vector2] = []
	for t: Vector2i in tiles:
		var hi: float = -1.0
		var at: Vector2 = _point(t, Vector2.ZERO)
		for j: int in range(-1, 2):
			for i: int in range(-1, 2):
				var q: Vector2 = _point(t, Vector2(i, j))
				var v: float = _h(parts, of, t, q)
				if v > hi + 0.01:
					hi = v
					at = q
		if hi >= top - 0.6:
			ridge.append(t)
			peaks.append(at)
	for n: int in want:
		var pick: int = -1
		var pick_d: float = -1.0
		for r: int in ridge.size():
			var t: Vector2i = ridge[r]
			var d: float = INF
			for u: Vector2i in taken:
				if maxi(absi(t.x - u.x), absi(t.y - u.y)) < 2:
					d = -1.0
					break
				d = minf(d, Vector2(t - u).length_squared())
			if d < 0.0:
				continue
			var better: bool = pick < 0 or d > pick_d + 0.001
			if not better and absf(d - pick_d) <= 0.001:
				var p: Vector2i = ridge[pick]
				better = t.y < p.y or (t.y == p.y and t.x < p.x)
			if better:
				pick = r
				pick_d = d
		if pick < 0:
			return
		var tile: Vector2i = ridge[pick]
		taken.append(tile)
		var q: Vector2 = _inside(set, peaks[pick], -across * 1.4, across * 1.4)
		var tq: Vector2i = Vector2i(floori(q.x / TILE), floori(q.y / TILE))
		if not set.has(tq):
			tq = tile
		decos.append(["D:chim", Vector3(q.x, _h(parts, of, tq, q), q.y), 0.0, 1.0])


## best + a when that point is over the house, else best + b, else best.
static func _inside(set: Dictionary[Vector2i, bool], best: Vector2, a: Vector2, b: Vector2) -> Vector2:
	for off: Vector2 in [a, b]:
		var q: Vector2 = best + off
		if set.has(Vector2i(floori(q.x / TILE), floori(q.y / TILE))):
			return q
	return best


static func _h_any(parts: Array, of: Dictionary, set: Dictionary[Vector2i, bool], q: Vector2) -> float:
	var t: Vector2i = Vector2i(floori(q.x / TILE), floori(q.y / TILE))
	return _h(parts, of, t, q) if set.has(t) else -1.0


# Flat and stepped roofs ------------------------------------------------------

## Flat kinds: per tile which local sides are outside and which corners turn
## inward, and the spread decorations. Pure.
static func _flats(model: String, tiles: Array[Vector2i], set: Dictionary[Vector2i, bool], out: Dictionary) -> void:
	var per: Dictionary = out["tiles"]
	for t: Vector2i in tiles:
		var best: String = ""
		var best_r: int = 0
		for r: int in 4:
			var key: String = "F:"
			for ls: int in 4:
				key += "0" if set.has(t + turn(r, DIRS[ls])) else "1"
			key += ":"
			for c: int in [7, 1, 3, 5]:
				key += "1" if _concave(set, t, turn(r, RING[c])) else "0"
			if best.is_empty() or key < best:
				best = key
				best_r = r
		per[t] = [best, best_r, 0.0]
	_spread(model, tiles, set, RoofJoin.deck_top(model) - 3.0, {}, out)


## True when the diagonal neighbor is not roof while both tiles beside it are.
static func _concave(set: Dictionary[Vector2i, bool], t: Vector2i, diag: Vector2i) -> bool:
	return set.has(t + Vector2i(diag.x, 0)) and set.has(t + Vector2i(0, diag.y)) and not set.has(t + diag)


## The jungle slab: each tile steps up by its distance from the outside (at
## most two steps), the eight neighbors' steps in its key. Pure.
static func _steps(model: String, tiles: Array[Vector2i], set: Dictionary[Vector2i, bool], out: Dictionary) -> void:
	var level: Dictionary[Vector2i, int] = levels(tiles, set)
	var per: Dictionary = out["tiles"]
	var top_t: Vector2i = tiles[0]
	var mid: Vector2 = _middle(tiles)
	for t: Vector2i in tiles:
		var best: String = ""
		var best_r: int = 0
		for r: int in 4:
			var key: String = "S:%d" % level[t]
			for k: int in 8:
				var n: Vector2i = t + turn(r, RING[k])
				key += "," + str(level.get(n, -1))
			if best.is_empty() or key < best:
				best = key
				best_r = r
		per[t] = [best, best_r, 0.0]
		var c: Vector2 = _point(t, Vector2.ZERO)
		var ct: Vector2 = _point(top_t, Vector2.ZERO)
		if level[t] > level[top_t] or (level[t] == level[top_t] and c.distance_squared_to(mid) < ct.distance_squared_to(mid) - 0.01):
			top_t = t
	var y: float = RoofJoin.step_top(level[top_t]) - 3.0
	var c0: Vector2 = _point(top_t, Vector2.ZERO)
	(out["decos"] as Array).append(["D:main", Vector3(c0.x, y, c0.y), 0.0, 1.0])
	var skip: Dictionary = {top_t: true}
	var tops: Dictionary = {}
	for t: Vector2i in tiles:
		tops[t] = RoofJoin.step_top(level[t]) - 3.0
	_spread(model, tiles, set, 0.0, skip, out, tops)


## Steps from the outside for each tile, at most RoofJoin.STEPS. Pure.
static func levels(tiles: Array[Vector2i], set: Dictionary[Vector2i, bool]) -> Dictionary[Vector2i, int]:
	var level: Dictionary[Vector2i, int] = {}
	var front: Array[Vector2i] = []
	for t: Vector2i in tiles:
		for d: Vector2i in RING:
			if not set.has(t + d):
				level[t] = 0
				front.append(t)
				break
	var at: int = 0
	while at < front.size():
		var t: Vector2i = front[at]
		at += 1
		for d: Vector2i in RING:
			var n: Vector2i = t + d
			if set.has(n) and not level.has(n):
				level[n] = level[t] + 1
				front.append(n)
	for t: Vector2i in tiles:
		level[t] = mini(level.get(t, 0), RoofJoin.STEPS)
	return level


## Decorations spread over a flat house by each tile's place: some tiles get
## one of the theme's small pieces, a little off the middle and turned, so
## they never line up tile by tile; the house's main piece sits on the tile
## nearest its middle. Pure.
static func _spread(model: String, tiles: Array[Vector2i], set: Dictionary[Vector2i, bool], y: float, skip: Dictionary, out: Dictionary, tops: Dictionary = {}) -> void:
	var decos: Array = out["decos"]
	var kinds: Array[String] = RoofJoin.spread_decos(model)
	var mid: Vector2 = _middle(tiles)
	var main_t: Vector2i = tiles[0]
	if RoofJoin.has_main(model) and skip.is_empty():
		for t: Vector2i in tiles:
			var c: Vector2 = _point(t, Vector2.ZERO)
			var cm: Vector2 = _point(main_t, Vector2.ZERO)
			if c.distance_squared_to(mid) < cm.distance_squared_to(mid) - 0.01:
				main_t = t
		var c0: Vector2 = _point(main_t, Vector2.ZERO)
		decos.append(["D:main", Vector3(c0.x, y, c0.y), 0.0, 1.0])
		skip = {main_t: true}
	if kinds.is_empty():
		return
	for t: Vector2i in tiles:
		if skip.has(t):
			continue
		var hsh: int = spot_hash(t)
		var pick: int = hsh % (kinds.size() + RoofJoin.skips(model))
		if pick >= kinds.size():
			continue
		var c: Vector2 = _point(t, Vector2.ZERO)
		var off: Vector2 = Vector2(float((hsh >> 4) % 9) - 4.0, float((hsh >> 8) % 9) - 4.0) * 0.14
		# Keep clear of the border on outside sides.
		for ws: int in 4:
			if not set.has(t + DIRS[ws]):
				var d: Vector2 = Vector2(DIRS[ws])
				if off.dot(d) > 0.0:
					off -= d * off.dot(d)
		var yaw: float = float((hsh >> 12) % 360) * PI / 180.0
		var sc: float = 0.85 + 0.05 * float((hsh >> 20) % 6)
		var hy: float = float(tops.get(t, y))
		decos.append([kinds[pick], Vector3(c.x + off.x, hy, c.y + off.y), yaw, sc])


## A fixed number from a tile's place, the same every time. Pure.
static func spot_hash(t: Vector2i) -> int:
	var h: int = (t.x * 374761393 + t.y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)
