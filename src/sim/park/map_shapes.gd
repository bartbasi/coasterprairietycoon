# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name MapShapes
extends RefCounted
## Soft shapes for the map recipe (SCENARIOS 27): a rectangle ("area"), an
## ellipse, or a band along a line whose width may change along it, each with
## an edge that may wander a little by a seed. ScenarioState builds the map
## with them and the small map pictures draw with them, so both agree.
##
## Pure. The math uses only + - * / and sqrt on floats, which give the same
## bits on every device, and an integer hash for the wander. No sin, cos or
## pow, whose last bits differ between devices.
##
## Shape keys of an entry (exactly one):
## - "area": [x0, y0, x1, y1], whole tiles, both ends included.
## - "ellipse": [cx, cy, rx, ry]: center on the corner grid (as hills), radii
##   in tiles. A tile is inside when its center is.
## - "line": [[x, y, width], ...]: 2 to 64 points on the corner grid, may lie
##   off the map; width is the full width in tiles at that point and changes
##   evenly to the next one. The ends are round.
## Optional on every entry: "wander" (0 to 4 tiles the edge may move in or
## out) and "seed" (for the wander; else the map's "seed", else 0).

const SHAPE_KEYS: PackedStringArray = ["area", "ellipse", "line"]
const MAX_POINTS: int = 64
const MAX_WIDTH: int = 64
const MAX_RADIUS: int = 128
const MAX_WANDER: int = 4
const MAX_SEED: int = 2147483647
const MAX_TERRACES: int = 64
const MAX_SLOPE: int = 32
## Points and centers may lie this far off the map.
const LO: int = -256
const HI: int = 512
## The wander repeats its pattern every NOISE_CELL tiles, with a finer layer
## at half that.
const NOISE_CELL: int = 4
const FAR: float = 1.0e9

enum Kind { NONE, AREA, ELLIPSE, LINE }


## The seed of an entry: its own, else the map's, else 0. Pure.
static func seed_of(entry: Dictionary, map: Dictionary) -> int:
	return SimRead.int_at(entry, "seed", 0, MAX_SEED, SimRead.int_at(map, "seed", 0, MAX_SEED, 0))


## What is wrong with the shape keys of an entry, or "". The caller checks the
## entry's other keys (with "skip" for these). Pure.
static func shape_problem(entry: Dictionary) -> String:
	var found: int = 0
	for key: String in SHAPE_KEYS:
		if entry.has(key):
			found += 1
	if found != 1:
		return "needs exactly one of area, ellipse or line"
	if entry.has("area"):
		var r: Variant = SimRead.ints(entry["area"], 0, World.MAX_SIZE, 4)
		if r == null or (r as PackedInt32Array).size() != 4 or r[0] > r[2] or r[1] > r[3]:
			return "area must be [x0, y0, x1, y1] with x0 <= x1 and y0 <= y1"
	if entry.has("ellipse"):
		var e: Variant = SimRead.ints(entry["ellipse"], LO, HI, 4)
		if e == null or (e as PackedInt32Array).size() != 4 or e[2] < 1 or e[3] < 1 or e[2] > MAX_RADIUS or e[3] > MAX_RADIUS:
			return "ellipse must be [cx, cy, rx, ry] with radii from 1 to %d" % MAX_RADIUS
	if entry.has("line"):
		var line: Variant = entry["line"]
		if not (line is Array) or (line as Array).size() < 2 or (line as Array).size() > MAX_POINTS:
			return "line must be a list of 2 to %d points" % MAX_POINTS
		for i: int in (line as Array).size():
			var p: Variant = SimRead.ints(line[i], LO, HI, 3)
			if p == null or (p as PackedInt32Array).size() != 3 or p[2] < 1 or p[2] > MAX_WIDTH:
				return "line[%d] must be [x, y, width] with width from 1 to %d" % [i, MAX_WIDTH]
	if entry.has("wander") and not SimRead.is_int_in(entry["wander"], 0, MAX_WANDER):
		return "wander must be a whole number from 0 to %d" % MAX_WANDER
	if entry.has("seed") and not SimRead.is_int_in(entry["seed"], 0, MAX_SEED):
		return "seed must be a whole number from 0 to %d" % MAX_SEED
	return ""


## The shape of an entry, read: {"kind": Kind, "p": PackedInt32Array,
## "wander": int, "seed": int}. Kind.NONE when it does not read. Pure.
static func read(entry: Dictionary, map: Dictionary) -> Dictionary:
	var out: Dictionary = {"kind": Kind.NONE, "p": PackedInt32Array(), "wander": 0, "seed": seed_of(entry, map)}
	if shape_problem(entry) != "":
		return out
	out["wander"] = SimRead.int_at(entry, "wander", 0, MAX_WANDER, 0)
	if entry.has("area"):
		out["kind"] = Kind.AREA
		out["p"] = SimRead.ints(entry["area"], 0, World.MAX_SIZE, 4)
	elif entry.has("ellipse"):
		out["kind"] = Kind.ELLIPSE
		out["p"] = SimRead.ints(entry["ellipse"], LO, HI, 4)
	else:
		out["kind"] = Kind.LINE
		var flat: PackedInt32Array = PackedInt32Array()
		for p: Variant in entry["line"]:
			flat.append_array(SimRead.ints(p, LO, HI, 3))
		out["p"] = flat
	return out


## The box of corner coordinates [x0, y0, x1, y1] the shape can reach, grown
## by grow tiles, clipped to a map of w by h tiles. x1 < x0 when empty. Pure.
static func bounds(shape: Dictionary, w: int, h: int, grow: int) -> PackedInt32Array:
	var p: PackedInt32Array = shape["p"]
	var box: PackedInt32Array = PackedInt32Array([0, 0, -1, -1])
	match int(shape["kind"]):
		Kind.AREA:
			box = PackedInt32Array([p[0], p[1], p[2] + 1, p[3] + 1])
		Kind.ELLIPSE:
			box = PackedInt32Array([p[0] - p[2], p[1] - p[3], p[0] + p[2], p[1] + p[3]])
		Kind.LINE:
			box = PackedInt32Array([HI, HI, LO, LO])
			for i: int in range(0, p.size(), 3):
				var r: int = (p[i + 2] + 1) / 2
				box[0] = mini(box[0], p[i] - r)
				box[1] = mini(box[1], p[i + 1] - r)
				box[2] = maxi(box[2], p[i] + r)
				box[3] = maxi(box[3], p[i + 1] + r)
		_:
			return box
	var g: int = grow + int(shape["wander"]) + 1
	return PackedInt32Array([maxi(0, box[0] - g), maxi(0, box[1] - g), mini(w, box[2] + g), mini(h, box[3] + g)])


## Distance in tiles from the point (x, y), on the corner grid, to the
## shape's edge: below 0 inside, above 0 outside, the wander included. For an
## ellipse it is a close estimate, exact on its axes. Pure.
static func distance(shape: Dictionary, x: float, y: float) -> float:
	var p: PackedInt32Array = shape["p"]
	var d: float = FAR
	match int(shape["kind"]):
		Kind.AREA:
			var ex: float = maxf(float(p[0]) - x, x - float(p[2] + 1))
			var ey: float = maxf(float(p[1]) - y, y - float(p[3] + 1))
			if ex <= 0.0 and ey <= 0.0:
				d = maxf(ex, ey)
			else:
				var ox: float = maxf(ex, 0.0)
				var oy: float = maxf(ey, 0.0)
				d = sqrt(ox * ox + oy * oy)
		Kind.ELLIPSE:
			d = _ellipse(x - float(p[0]), y - float(p[1]), float(p[2]), float(p[3]))
		Kind.LINE:
			for i: int in range(0, p.size() - 3, 3):
				d = minf(d, _segment(x, y, p, i))
		_:
			return FAR
	var wander: int = int(shape["wander"])
	if wander > 0:
		d += float(wander) * noise(int(shape["seed"]), x, y)
	return d


## 1 for each tile of a w by h map inside the shape (its center), else 0,
## row by row. Pure.
static func tile_mask(shape: Dictionary, w: int, h: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(w * h)
	if int(shape["kind"]) == Kind.NONE:
		return out
	var field: PackedFloat64Array = _field(shape, w, h, w, h, 0.5, 0)
	for i: int in w * h:
		if field[i] <= 0.0:
			out[i] = 1
	return out


## Distances (wander included) at the points (x + offset, y + offset) for x
## below cols and y below rows; FAR beyond the shape's reach plus grow tiles.
## A line is worked piece by piece over each piece's own box, so a long band
## costs little. Pure.
static func _field(shape: Dictionary, w: int, h: int, cols: int, rows: int, offset: float, grow: int) -> PackedFloat64Array:
	var out: PackedFloat64Array = PackedFloat64Array()
	out.resize(cols * rows)
	out.fill(FAR)
	var kind: int = int(shape["kind"])
	if kind == Kind.NONE:
		return out
	var boxes: Array[PackedInt32Array] = []
	var p: PackedInt32Array = shape["p"]
	if kind == Kind.LINE:
		for i: int in range(0, p.size() - 3, 3):
			var piece: Dictionary = {"kind": Kind.LINE, "p": p.slice(i, i + 6), "wander": shape["wander"], "seed": shape["seed"]}
			boxes.append(bounds(piece, w, h, grow))
	else:
		boxes.append(bounds(shape, w, h, grow))
	var raw: Dictionary = {"kind": kind, "p": p, "wander": 0, "seed": 0}
	var reached: PackedByteArray = PackedByteArray()
	reached.resize(cols * rows)
	for k: int in boxes.size():
		var box: PackedInt32Array = boxes[k]
		for y: int in range(box[1], mini(rows - 1, box[3]) + 1):
			for x: int in range(box[0], mini(cols - 1, box[2]) + 1):
				var px: float = float(x) + offset
				var py: float = float(y) + offset
				var d: float = _segment(px, py, p, k * 3) if kind == Kind.LINE else distance(raw, px, py)
				var i: int = y * cols + x
				out[i] = minf(out[i], d)
				reached[i] = 1
	var wander: int = int(shape["wander"])
	if wander > 0:
		for i: int in cols * rows:
			if reached[i] == 1:
				out[i] += float(wander) * noise(int(shape["seed"]), float(i % cols) + offset, float(i / cols) + offset)
	return out


## The corners of a w by h map (row by row, w + 1 by h + 1) with a terrace:
## corners inside the shape at height z, those within slope tiles outside it
## blended evenly from z back to their own height, rounded to the nearest
## meter, halves up. Others keep theirs. Returns a new array. Pure.
static func terrace(corners: PackedInt32Array, w: int, h: int, shape: Dictionary, z: int, slope: int) -> PackedInt32Array:
	var out: PackedInt32Array = corners.duplicate()
	if int(shape["kind"]) == Kind.NONE or corners.size() != (w + 1) * (h + 1):
		return out
	var field: PackedFloat64Array = _field(shape, w, h, w + 1, h + 1, 0.0, slope)
	for i: int in field.size():
		var d: float = field[i]
		if d <= 0.0:
			out[i] = z
		elif d < float(slope):
			var old: float = float(corners[i])
			out[i] = int(floorf(old + (float(z) - old) * (1.0 - d / float(slope)) + 0.5))
	return out


## The corners with every terrace of a map recipe's "terraces" list, in
## order (SCENARIOS 27.5). An entry with no "z" or no shape is skipped.
## Returns a new array. Pure.
static func apply_terraces(corners: PackedInt32Array, w: int, h: int, map: Dictionary) -> PackedInt32Array:
	var out: PackedInt32Array = corners.duplicate()
	for item: Variant in SimRead.array_at(map, "terraces", MAX_TERRACES):
		if not (item is Dictionary) or not (item as Dictionary).has("z"):
			continue
		var shape: Dictionary = read(item, map)
		var z: int = SimRead.int_at(item, "z", 0, World.MAX_HEIGHT, 0)
		var slope: int = SimRead.int_at(item, "slope", 0, MAX_SLOPE, 0)
		out = terrace(out, w, h, shape, z, slope)
	return out


## Value noise from -1 to 1 at a point in tiles, from the seed: a smooth
## pattern every NOISE_CELL tiles plus a finer one at half the size and half
## the strength. Pure.
static func noise(seed_value: int, x: float, y: float) -> float:
	var coarse: float = _layer(seed_value, x / float(NOISE_CELL), y / float(NOISE_CELL))
	var fine: float = _layer(seed_value + 7919, x * 2.0 / float(NOISE_CELL), y * 2.0 / float(NOISE_CELL))
	return (coarse * 2.0 + fine) / 3.0


static func _layer(seed_value: int, x: float, y: float) -> float:
	var x0: float = floorf(x)
	var y0: float = floorf(y)
	var fx: float = x - x0
	var fy: float = y - y0
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var ix: int = int(x0)
	var iy: int = int(y0)
	var a: float = _corner_value(seed_value, ix, iy)
	var b: float = _corner_value(seed_value, ix + 1, iy)
	var c: float = _corner_value(seed_value, ix, iy + 1)
	var d: float = _corner_value(seed_value, ix + 1, iy + 1)
	var top: float = a + (b - a) * fx
	var bottom: float = c + (d - c) * fx
	return top + (bottom - top) * fy


## A value from -1 to 1 for a lattice point. 31-bit steps, so nothing
## overflows. Pure.
static func _corner_value(seed_value: int, ix: int, iy: int) -> float:
	var m: int = 0x7fffffff
	var hv: int = (seed_value & m) ^ 0x5bd1e995
	hv = (hv * 1103515245 + (ix + 4096)) & m
	hv ^= hv >> 13
	hv = (hv * 1103515245 + (iy + 4096)) & m
	hv ^= hv >> 16
	hv = (hv * 1103515245 + 12345) & m
	hv ^= hv >> 11
	return float(hv % 2001 - 1000) / 1000.0


## Signed distance to an ellipse with radii rx and ry, the point given from
## its center. The estimate k0 (k0 - 1) / k1. Pure.
static func _ellipse(dx: float, dy: float, rx: float, ry: float) -> float:
	if dx == 0.0 and dy == 0.0:
		return -minf(rx, ry)
	var ax: float = dx / rx
	var ay: float = dy / ry
	var k0: float = sqrt(ax * ax + ay * ay)
	var bx: float = dx / (rx * rx)
	var by: float = dy / (ry * ry)
	var k1: float = sqrt(bx * bx + by * by)
	return k0 * (k0 - 1.0) / k1


## Signed distance to the band piece from point i to point i + 1 (a flat
## list of [x, y, width] triples). Pure.
static func _segment(x: float, y: float, p: PackedInt32Array, i: int) -> float:
	var ax: float = float(p[i])
	var ay: float = float(p[i + 1])
	var vx: float = float(p[i + 3]) - ax
	var vy: float = float(p[i + 4]) - ay
	var len2: float = vx * vx + vy * vy
	var t: float = 0.0
	if len2 > 0.0:
		t = clampf(((x - ax) * vx + (y - ay) * vy) / len2, 0.0, 1.0)
	var cx: float = ax + vx * t - x
	var cy: float = ay + vy * t - y
	var width: float = float(p[i + 2]) + float(p[i + 5] - p[i + 2]) * t
	return sqrt(cx * cx + cy * cy) - width * 0.5
