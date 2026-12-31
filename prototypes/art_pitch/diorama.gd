# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Builds the pitch diorama in one art direction: a 24 by 24 tile patch with a
## hill, a pond, paths and a queue, a steel coaster, a carousel, a food stall,
## furniture, plants and guests. Everything is made in code. The same layout is
## used for every style; only shapes, colors and shading change.

const Kit = preload("res://prototypes/art_pitch/kit.gd")
const Styles = preload("res://prototypes/art_pitch/styles.gd")
const Track = preload("res://prototypes/art_pitch/track.gd")
const Shaders = preload("res://prototypes/art_pitch/shaders.gd")

const TILES: int = 24
const TILE: float = 4.0
const WATER_Y: float = -0.5
const BASE_Y: float = -5.0
const SIZE: float = 96.0
const CAROUSEL: Vector3 = Vector3(66.0, 0.0, 78.0)
const STALL: Vector3 = Vector3(38.0, 0.0, 66.0)

var style: Dictionary
var mats: Dictionary
var track: Track
var root: Node3D
var heights: PackedInt32Array = PackedInt32Array()
## 1 for a path tile, 2 for a queue tile.
var path_tiles: Dictionary[Vector2i, int] = {}
var blocked: Dictionary[Vector2i, bool] = {}
var batches: Dictionary[String, Kit] = {}
var guest_xf: Array[Transform3D] = []
var guest_data: Array[Color] = []
var halos: Array[Vector4] = []
var lamp_spots: Array[Vector3] = []
var beds: Array[Rect2] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var stats: Dictionary = {}

# Style knobs, read once.
var _round: float
var _detail: int
var _sides: int
var _ssides: int
var _post: float
var _top: float


func _init(style_id: String) -> void:
	style = Styles.get_style(style_id)
	_round = float(style["round"])
	_detail = int(style["detail"])
	_sides = int(style["tube_sides"])
	_ssides = int(style["sphere_sides"])
	_post = float(style["post"])
	_top = float(style["path_top"])
	rng.seed = 20261207


func c(key: String) -> Color:
	return Styles.lin(style, key)


func k(group: String, kind: String = "solid") -> Kit:
	var key: String = group + "/" + kind
	if not batches.has(key):
		batches[key] = Kit.new()
	return batches[key]


## Bevel radius for a part whose smallest half size is h.
func bev(h: float) -> float:
	match str(style["id"]):
		"a":
			return h * 0.42
		"c":
			return minf(0.03, h * 0.2)
	return 0.0


func bk(h: float) -> int:
	if str(style["id"]) == "a":
		return 2 if h > 0.3 else 1
	return 1


func is_a() -> bool:
	return str(style["id"]) == "a"


func is_b() -> bool:
	return str(style["id"]) == "b"


func is_c() -> bool:
	return str(style["id"]) == "c"


## A box in the style's shape language.
func sbox(kit: Kit, xf: Transform3D, half: Vector3, col: Color) -> void:
	var m: float = minf(half.x, minf(half.y, half.z))
	kit.box(xf, half, col, bev(m), bk(m))


func sblock(kit: Kit, lo: Vector3, hi: Vector3, col: Color) -> void:
	sbox(kit, Transform3D(Basis.IDENTITY, (lo + hi) * 0.5), (hi - lo).abs() * 0.5, col)


func build() -> Node3D:
	root = Node3D.new()
	root.name = "Diorama_" + str(style["id"])
	mats = Shaders.make(style)
	_heights()
	_mark_tiles()
	track = Track.new()
	_terrain()
	_water()
	_paths()
	_queue()
	_coaster()
	_station()
	_train()
	_carousel()
	_stall()
	_furniture()
	_beds()
	_plants()
	_guests()
	_finish()
	return root


# Terrain ---------------------------------------------------------------------

func hc(cx: int, cz: int) -> int:
	return heights[clampi(cz, 0, TILES) * (TILES + 1) + clampi(cx, 0, TILES)]


func _heights() -> void:
	heights.resize((TILES + 1) * (TILES + 1))
	for cz: int in TILES + 1:
		for cx: int in TILES + 1:
			var h: int = 0
			# Hill in the near left corner.
			var d: float = Vector2(cx - 3, cz - 23).length()
			if cz >= 19 and cx <= 8:
				var t: float = clampf((5.5 - d) / 5.0, 0.0, 1.0)
				h = int(round(6.0 * t * t * (3.0 - 2.0 * t)))
			# Pond on the right.
			# Pond on the right: two overlapping ellipses for a less even shore.
			var wx: float = float(cx) * TILE
			var wz: float = float(cz) * TILE
			var pd: float = minf(
				pow((wx - 83.0) / 10.0, 2.0) + pow((wz - 25.0) / 11.0, 2.0),
				pow((wx - 76.0) / 7.0, 2.0) + pow((wz - 38.0) / 6.5, 2.0))
			if pd < 0.4:
				h = -2
			elif pd < 0.95:
				h = -1
			heights[cz * (TILES + 1) + cx] = h


func _split_main(cx: int, cz: int) -> bool:
	# True when the tile splits along the corner (0,0) to (1,1) diagonal.
	return absi(hc(cx, cz) - hc(cx + 1, cz + 1)) <= absi(hc(cx + 1, cz) - hc(cx, cz + 1))


func height_at(x: float, z: float) -> float:
	var cx: int = clampi(int(floor(x / TILE)), 0, TILES - 1)
	var cz: int = clampi(int(floor(z / TILE)), 0, TILES - 1)
	var u: float = clampf(x / TILE - float(cx), 0.0, 1.0)
	var v: float = clampf(z / TILE - float(cz), 0.0, 1.0)
	var h00: float = hc(cx, cz)
	var h10: float = hc(cx + 1, cz)
	var h01: float = hc(cx, cz + 1)
	var h11: float = hc(cx + 1, cz + 1)
	if _split_main(cx, cz):
		if u >= v:
			return h00 + (h10 - h00) * u + (h11 - h10) * v
		return h00 + (h11 - h01) * u + (h01 - h00) * v
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)


func _mark_tiles() -> void:
	for tx: int in range(1, 23):
		path_tiles[Vector2i(tx, 17)] = 1
	for tz: int in range(12, 17):
		path_tiles[Vector2i(22, tz)] = 1
	for tz: int in range(18, 24):
		path_tiles[Vector2i(11, tz)] = 1
	for tz: int in range(14, 17):
		path_tiles[Vector2i(13, tz)] = 1
	for tx: int in range(10, 13):
		for tz: int in range(14, 17):
			path_tiles[Vector2i(tx, tz)] = 2
	for t: Vector2i in path_tiles:
		blocked[t] = true
	for tx: int in range(8, 14):
		for tz: int in range(11, 14):
			blocked[Vector2i(tx, tz)] = true
	for tx: int in range(15, 18):
		for tz: int in range(18, 21):
			blocked[Vector2i(tx, tz)] = true
	blocked[Vector2i(9, 16)] = true
	for tz: int in TILES:
		for tx: int in TILES:
			if hc(tx, tz) < 0 or hc(tx + 1, tz) < 0 or hc(tx, tz + 1) < 0 or hc(tx + 1, tz + 1) < 0:
				blocked[Vector2i(tx, tz)] = true


func _corner_normal(cx: int, cz: int) -> Vector3:
	var dx: float = float(hc(cx + 1, cz) - hc(cx - 1, cz)) / (2.0 * TILE)
	var dz: float = float(hc(cx, cz + 1) - hc(cx, cz - 1)) / (2.0 * TILE)
	return Vector3(-dx, 1.0, -dz).normalized()


func _ground_color(cx: int, cz: int, tx: int, tz: int) -> Color:
	var h: int = hc(cx, cz)
	var slope: float = 1.0 - _corner_normal(cx, cz).y
	var col: Color
	if is_a():
		col = c("grass") if (tx + tz) % 2 == 0 else c("grass2")
		col = col.lerp(c("grass_hi"), clampf(float(h) / 6.0, 0.0, 1.0) * 0.8)
		col = col.lerp(c("slope"), clampf(slope * 6.0, 0.0, 0.6))
		if h < 0:
			col = c("sand")
	elif is_b():
		col = c("grass")
		if h >= 4:
			col = c("grass_hi")
		if h < 0:
			col = c("sand")
	else:
		var n: float = float(hash([cx, cz, 7]) & 255) / 255.0
		col = c("grass").lerp(c("grass2"), n)
		col = col.lerp(c("grass_hi"), clampf(float(h) / 6.0, 0.0, 1.0) * 0.6)
		col = col.lerp(c("slope"), clampf(slope * 5.0, 0.0, 0.7))
		if tz % 2 == 0:
			col = col.lightened(0.03)
		if h < 0:
			col = c("sand").lerp(c("soil"), 0.3 if h < -1 else 0.0)
	return col


func _terrain() -> void:
	var kit: Kit = k("terrain", "thin")
	var flat: bool = bool(style["terrain_flat"])
	for tz: int in TILES:
		for tx: int in TILES:
			var p: Array[Vector3] = []
			var n: Array[Vector3] = []
			var col: Array[Color] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var cx: int = tx + corner.x
				var cz: int = tz + corner.y
				p.append(Vector3(float(cx) * TILE, float(hc(cx, cz)), float(cz) * TILE))
				n.append(_corner_normal(cx, cz))
				col.append(_ground_color(cx, cz, tx, tz))
			if is_b():
				# Flat tiles in the poster: one color per tile.
				var tile_col: Color = c("grass")
				if hc(tx, tz) < 0 and hc(tx + 1, tz) < 0 and hc(tx, tz + 1) < 0 and hc(tx + 1, tz + 1) < 0:
					tile_col = c("sand")
				col = [tile_col, tile_col, tile_col, tile_col]
			var tris: Array[Vector3i] = []
			if _split_main(tx, tz):
				tris = [Vector3i(0, 1, 3), Vector3i(0, 3, 2)]
			else:
				tris = [Vector3i(0, 1, 2), Vector3i(1, 3, 2)]
			for t: Vector3i in tris:
				if flat:
					kit.tri_flat(p[t.x], p[t.y], p[t.z], col[t.x], Vector3.UP)
				else:
					kit.tri(p[t.x], p[t.y], p[t.z], n[t.x], n[t.y], n[t.z], col[t.x], col[t.y], col[t.z])
	_sides_and_base(kit)


func _sides_and_base(kit: Kit) -> void:
	# The four cut faces of the diorama block.
	var edges: Array[Array] = [
		[Vector2i(0, 0), Vector2i(1, 0), Vector3(0, 0, -1)],
		[Vector2i(TILES, 0), Vector2i(0, 1), Vector3(1, 0, 0)],
		[Vector2i(0, TILES), Vector2i(1, 0), Vector3(0, 0, 1)],
		[Vector2i(0, 0), Vector2i(0, 1), Vector3(-1, 0, 0)],
	]
	for e: Array in edges:
		var start: Vector2i = e[0]
		var step: Vector2i = e[1]
		var out: Vector3 = e[2]
		for i: int in TILES:
			var c0: Vector2i = start + step * i
			var c1: Vector2i = c0 + step
			var t0: Vector3 = Vector3(c0.x * TILE, hc(c0.x, c0.y), c0.y * TILE)
			var t1: Vector3 = Vector3(c1.x * TILE, hc(c1.x, c1.y), c1.y * TILE)
			var bands: Array[Array] = []
			if is_c():
				bands = [[0.0, 0.25, c("grass")], [0.25, -2.6, c("soil")], [-2.6, BASE_Y, c("soil2")]]
			elif is_b():
				bands = [[0.0, 0.18, c("ink")], [0.18, BASE_Y, c("soil")]]
			else:
				bands = [[0.0, BASE_Y, c("soil")]]
			for b: Array in bands:
				var top0: float = _band_y(t0.y, float(b[0]))
				var top1: float = _band_y(t1.y, float(b[0]))
				var bot0: float = _band_y(t0.y, float(b[1]))
				var bot1: float = _band_y(t1.y, float(b[1]))
				if top0 - bot0 < 0.001 and top1 - bot1 < 0.001:
					continue
				var col: Color = b[2]
				kit.quad_flat(Vector3(t0.x, top0, t0.z), Vector3(t1.x, top1, t1.z), Vector3(t1.x, bot1, t1.z), Vector3(t0.x, bot0, t0.z), col, out)
	if is_a():
		# A painted board under the toy, with soft edges.
		var board: Kit = k("terrain", "solid")
		board.block(Vector3(-1.6, BASE_Y - 1.4, -1.6), Vector3(SIZE + 1.6, BASE_Y + 0.02, SIZE + 1.6), c("base"), 0.7, 2)


## Height of a band edge. Positive spec means a depth below the top, negative
## or zero means an absolute height (clamped below the top).
func _band_y(top: float, spec: float) -> float:
	if spec >= 0.0:
		return top - spec
	return minf(top, spec)


func _water() -> void:
	# Water color follows the distance to the shore, not the raw depth, so the
	# pond darkens smoothly toward the middle on this coarse terrain.
	var kit: Kit = k("water", "water")
	var x0: float = 68.0
	var z0: float = 12.0
	var nx: int = 28
	var nz: int = 36
	var ground: PackedFloat32Array = PackedFloat32Array()
	for iz: int in nz + 1:
		for ix: int in nx + 1:
			ground.append(height_at(x0 + float(ix), z0 + float(iz)))
	var shore: PackedVector2Array = PackedVector2Array()
	for iz: int in nz + 1:
		for ix: int in nx + 1:
			if ground[iz * (nx + 1) + ix] < WATER_Y:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var jx: int = ix + d.x
				var jz: int = iz + d.y
				if jx < 0 or jz < 0 or jx > nx or jz > nz:
					continue
				if ground[jz * (nx + 1) + jx] < WATER_Y:
					# The shore lies between the two points, where the terrain
					# crosses the water level.
					var ga: float = ground[iz * (nx + 1) + ix]
					var gb: float = ground[jz * (nx + 1) + jx]
					var t: float = (ga - WATER_Y) / maxf(ga - gb, 0.001)
					shore.append(Vector2(x0 + float(ix) + float(d.x) * t, z0 + float(iz) + float(d.y) * t))
	var alpha: PackedFloat32Array = PackedFloat32Array()
	for iz: int in nz + 1:
		for ix: int in nx + 1:
			if ground[iz * (nx + 1) + ix] >= WATER_Y:
				alpha.append(0.0)
				continue
			var best: float = 99.0
			var p: Vector2 = Vector2(x0 + float(ix), z0 + float(iz))
			for q: Vector2 in shore:
				best = minf(best, p.distance_to(q))
			alpha.append(clampf(best / 7.0, 0.0, 1.0))
	for iz: int in nz:
		for ix: int in nx:
			var ids: Array[int] = [iz * (nx + 1) + ix, iz * (nx + 1) + ix + 1, (iz + 1) * (nx + 1) + ix + 1, (iz + 1) * (nx + 1) + ix]
			var any_wet: bool = false
			for id: int in ids:
				if ground[id] < WATER_Y + 0.05:
					any_wet = true
			if not any_wet:
				continue
			var pts: Array[Vector3] = []
			var cols: Array[Color] = []
			for id: int in ids:
				var gx: int = id % (nx + 1)
				var gz: int = int(id / float(nx + 1))
				pts.append(Vector3(x0 + float(gx), WATER_Y, z0 + float(gz)))
				cols.append(Color(0, 0, 0, alpha[id]))
			kit.quad(pts[0], pts[1], pts[2], pts[3], Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, cols[0], cols[1], cols[2], cols[3])


# Paths and queue ---------------------------------------------------------------

func _paths() -> void:
	var kit: Kit = k("paths", "thin")
	var edge: Kit = k("paths", "thin")
	for t: Vector2i in path_tiles:
		var x0: float = float(t.x) * TILE
		var z0: float = float(t.y) * TILE
		var col: Color = c("path")
		if is_c():
			var n: float = float(hash([t.x, t.y, 3]) & 255) / 255.0
			col = col.lerp(c("path_edge"), n * 0.18)
		if is_a():
			var inset: float = 0.07
			kit.block(Vector3(x0 + inset, -0.3, z0 + inset), Vector3(x0 + TILE - inset, _top, z0 + TILE - inset), col if (t.x + t.y) % 2 == 0 else col.lerp(c("path_edge"), 0.25), 0.14, 1)
		else:
			kit.block(Vector3(x0, -0.3, z0), Vector3(x0 + TILE, _top, z0 + TILE), col)
		if is_a():
			continue
		# Curbs or ink edges where a path meets grass.
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = t + dir
			if path_tiles.has(nb):
				continue
			if _station_edge(t, nb):
				continue
			var w: float = 0.16 if is_b() else 0.22
			var h: float = _top + (0.02 if is_b() else 0.07)
			var ecol: Color = c("path_edge")
			var lo: Vector3
			var hi: Vector3
			if dir.x != 0:
				var xe: float = x0 + (TILE if dir.x > 0 else 0.0)
				lo = Vector3(xe - w * 0.5, -0.2, z0)
				hi = Vector3(xe + w * 0.5, h, z0 + TILE)
			else:
				var ze: float = z0 + (TILE if dir.y > 0 else 0.0)
				lo = Vector3(x0, -0.2, ze - w * 0.5)
				hi = Vector3(x0 + TILE, h, ze + w * 0.5)
			edge.block(lo, hi, ecol)


func _station_edge(t: Vector2i, nb: Vector2i) -> bool:
	# No curb where the queue or exit meet the station platform.
	return nb.y == 13 and t.y == 14 and t.x >= 10 and t.x <= 13


func _railing(kit: Kit, a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	var count: int = maxi(1, int(ceil(length / 2.0)))
	var post_h: float = 1.0
	var pc: Color = c("queue_post")
	var rc: Color = c("queue_rail")
	for i: int in count + 1:
		var p: Vector3 = a.lerp(b, float(i) / float(count))
		if is_a():
			kit.cyl(p, p + Vector3(0, post_h, 0), 0.11, 0.11, 8, pc)
			kit.sphere(p + Vector3(0, post_h + 0.05, 0), 0.16, pc, 8, 5)
		elif is_b():
			kit.cyl(p, p + Vector3(0, post_h, 0), 0.06, 0.06, 5, pc, true, false)
		else:
			kit.cyl(p, p + Vector3(0, post_h, 0), 0.035, 0.035, 6, pc)
	var up: Vector3 = Vector3(0, post_h * 0.88, 0)
	if is_a():
		kit.cyl(a + up, b + up, 0.08, 0.08, 8, rc)
	elif is_b():
		var mid: Vector3 = (a + b) * 0.5 + up
		var dir: Vector3 = (b - a).normalized()
		var xf: Transform3D = Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), mid)
		kit.box(xf, Vector3(length * 0.5, 0.06, 0.05), rc)
	else:
		kit.cyl(a + up, b + up, 0.025, 0.025, 6, rc)
		kit.cyl(a + up * 0.5, b + up * 0.5, 0.02, 0.02, 6, rc)


func _queue() -> void:
	var kit: Kit = k("queue")
	var y: float = _top
	var lines: Array[Array] = [
		[Vector3(43, y, 64), Vector3(52, y, 64)],
		[Vector3(40, y, 60), Vector3(49, y, 60)],
		[Vector3(40, y, 68), Vector3(48, y, 68)],
		[Vector3(40, y, 56.4), Vector3(40, y, 68)],
		[Vector3(52, y, 56.4), Vector3(52, y, 68)],
	]
	for line: Array in lines:
		_railing(kit, line[0], line[1])


# Coaster -----------------------------------------------------------------------

func _gauge() -> float:
	return 0.62 if is_a() else (0.58 if is_b() else 0.55)


func _rail_r() -> float:
	return 0.17 if is_a() else (0.13 if is_b() else 0.085)


func _spine_y() -> float:
	return -0.62 if is_a() else -0.55


func _spine_r() -> float:
	return 0.32 if is_a() else (0.21 if is_b() else 0.19)


func _circle(center: Vector2, r: float, sides: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in sides:
		var a: float = TAU * float(i) / float(sides) + PI / float(sides)
		out.append(center + Vector2(cos(a), sin(a)) * r)
	return out


func _coaster() -> void:
	var rails: Kit = k("track")
	var thin: Kit = k("track", "thin")
	var g: float = _gauge()
	var rr: float = _rail_r()
	var sy: float = _spine_y()
	var sr: float = _spine_r()
	var smooth: bool = not is_b()
	rails.sweep(track.pos, track.right, track.up, _circle(Vector2(-g, 0), rr, _sides), Vector2(-g, 0), c("rail"), smooth, true)
	rails.sweep(track.pos, track.right, track.up, _circle(Vector2(g, 0), rr, _sides), Vector2(g, 0), c("rail"), smooth, true)
	if is_b():
		var sq: PackedVector2Array = PackedVector2Array([Vector2(-sr, sy - sr), Vector2(sr, sy - sr), Vector2(sr, sy + sr), Vector2(-sr, sy + sr)])
		rails.sweep(track.pos, track.right, track.up, sq, Vector2(0, sy), c("spine"), false, true)
	else:
		rails.sweep(track.pos, track.right, track.up, _circle(Vector2(0, sy), sr, _sides + 2), Vector2(0, sy), c("spine"), true, true)
	# Ties.
	var step: float = 1.6 if is_a() else (1.4 if is_b() else 1.0)
	var total: float = track.length()
	var d: float = 0.0
	while d < total:
		var f: Transform3D = track.frame_at(d)
		_tie(thin if not is_a() else rails, f, g, rr, sy, sr)
		d += step
	# Chain on the lift and fins on the brake run.
	var lift_p: PackedVector3Array = PackedVector3Array()
	var lift_r: PackedVector3Array = PackedVector3Array()
	var lift_u: PackedVector3Array = PackedVector3Array()
	for i: int in track.pos.size():
		if track.part[i] == Track.Part.LIFT:
			lift_p.append(track.pos[i])
			lift_r.append(track.right[i])
			lift_u.append(track.up[i])
	var chain: PackedVector2Array = PackedVector2Array([Vector2(-0.1, -0.12), Vector2(0.1, -0.12), Vector2(0.1, 0.03), Vector2(-0.1, 0.03)])
	thin.sweep(lift_p, lift_r, lift_u, chain, Vector2(0, -0.05), c("chain"), false)
	if is_c():
		# A catwalk with a hand rail beside the lift.
		var walk: PackedVector2Array = PackedVector2Array([Vector2(g + 0.25, -0.32), Vector2(g + 0.7, -0.32), Vector2(g + 0.7, -0.28), Vector2(g + 0.25, -0.28)])
		thin.sweep(lift_p, lift_r, lift_u, walk, Vector2(g + 0.47, -0.3), c("chain").lerp(c("support_foot"), 0.25), false)
		var hand: PackedVector2Array = _circle(Vector2(g + 0.75, 0.55), 0.025, 5)
		thin.sweep(lift_p, lift_r, lift_u, hand, Vector2(g + 0.75, 0.55), c("support"), true)
		var i: int = 0
		while i < lift_p.size():
			var base: Vector3 = lift_p[i] + lift_r[i] * (g + 0.75) + lift_u[i] * -0.3
			thin.cyl(base, base + lift_u[i] * 0.85, 0.02, 0.02, 4, c("support"), false)
			i += 4
	d = 0.5
	while d < 6.0:
		var f: Transform3D = track.frame_at(d)
		var half: Vector3 = Vector3(0.05, 0.12, 0.55)
		thin.box(f.translated_local(Vector3(-0.18, 0.02, 0)), half, c("brake"))
		thin.box(f.translated_local(Vector3(0.18, 0.02, 0)), half, c("brake"))
		d += 1.2
	_supports()
	_track_lights()


func _tie(kit: Kit, f: Transform3D, g: float, rr: float, sy: float, sr: float) -> void:
	var col: Color = c("tie")
	if is_a():
		sbox(kit, f, Vector3(g, 0.11, 0.16), col)
		sbox(kit, f.translated_local(Vector3(0, sy * 0.5, 0)), Vector3(0.12, absf(sy) * 0.5, 0.12), col)
	elif is_b():
		kit.box(f.translated_local(Vector3(0, -rr * 0.6, 0)), Vector3(g + rr * 0.6, 0.06, 0.07), col)
		var l: Vector3 = f * Vector3(-g, -rr * 0.6, 0)
		var r: Vector3 = f * Vector3(g, -rr * 0.6, 0)
		var s: Vector3 = f * Vector3(0, sy, 0)
		kit.cyl(l, s, 0.05, 0.05, 4, col, false, false)
		kit.cyl(r, s, 0.05, 0.05, 4, col, false, false)
	else:
		var l: Vector3 = f * Vector3(-g, -rr * 0.5, 0)
		var r: Vector3 = f * Vector3(g, -rr * 0.5, 0)
		var s: Vector3 = f * Vector3(0, sy, 0)
		kit.cyl(l, r, 0.035, 0.035, 4, col, false, false)
		kit.cyl(l, s, 0.03, 0.03, 4, col, false, false)
		kit.cyl(r, s, 0.03, 0.03, 4, col, false, false)


func _supports() -> void:
	var kit: Kit = k("supports")
	var thin: Kit = k("supports", "thin")
	var sy: float = _spine_y()
	var sr: float = _spine_r()
	var next_d: float = 0.0
	var spacing: float = 4.5 if not is_c() else 4.0
	for i: int in track.pos.size():
		var p: int = track.part[i]
		if p == Track.Part.STATION or p == Track.Part.BRAKE or p == Track.Part.LOOP:
			continue
		if track.dist[i] < next_d:
			continue
		if track.up[i].y < 0.55:
			continue
		next_d = track.dist[i] + spacing
		var top: Vector3 = track.pos[i] + track.up[i] * (sy - sr * 0.8)
		var ground: float = height_at(top.x, top.z)
		if top.y - ground < 0.5:
			continue
		var side: Vector3 = Vector3(track.right[i].x, 0, track.right[i].z).normalized()
		_column(kit, thin, Vector3(top.x, ground, top.z), top, side)
	# The loop: two side columns and a goal post frame over the top.
	for th: float in [PI * 0.5, PI * 1.5]:
		var best: int = 0
		var best_err: float = 99.0
		for i: int in track.pos.size():
			if track.loop_theta[i] >= 0.0 and absf(track.loop_theta[i] - th) < best_err:
				best_err = absf(track.loop_theta[i] - th)
				best = i
		var top: Vector3 = track.pos[best] + track.up[best] * (sy - sr * 0.8)
		var ground: float = height_at(top.x, top.z)
		_column(kit, thin, Vector3(top.x, ground, top.z), top, Vector3(0, 0, 1))
	var top_i: int = 0
	var top_err: float = 99.0
	for i: int in track.pos.size():
		if track.loop_theta[i] >= 0.0 and absf(track.loop_theta[i] - PI) < top_err:
			top_err = absf(track.loop_theta[i] - PI)
			top_i = i
	var tp: Vector3 = track.pos[top_i] + track.up[top_i] * (sy - sr)
	var beam_y: float = tp.y + 0.15
	var za: float = Track.LOOP_Z - 0.6
	var zb: float = Track.LOOP_Z + Track.LOOP_SHIFT + 0.6
	var pa: Vector3 = Vector3(tp.x, height_at(tp.x, za), za)
	var pb: Vector3 = Vector3(tp.x, height_at(tp.x, zb), zb)
	_column(kit, thin, pa, Vector3(pa.x, beam_y, pa.z), Vector3(1, 0, 0))
	_column(kit, thin, pb, Vector3(pb.x, beam_y, pb.z), Vector3(1, 0, 0))
	var r: float = _col_r() * 0.9
	if is_b():
		kit.box(Transform3D(Basis.IDENTITY, Vector3(tp.x, beam_y, (za + zb) * 0.5)), Vector3(r, r, (zb - za) * 0.5 + r), c("support"))
	else:
		kit.cyl(Vector3(tp.x, beam_y, za - r), Vector3(tp.x, beam_y, zb + r), r, r, _sides, c("support"))
	# Short posts under the station track.
	var x: float = 26.5
	while x < 56.0:
		var top: Vector3 = Vector3(x, Track.STATION_Y + sy - sr * 0.8, 50.0)
		kit.cyl(Vector3(x, 0.0, 50.0), top, _col_r() * 0.8, _col_r() * 0.8, 6, c("support"), true, not is_b())
		x += 3.0


func _col_r() -> float:
	return 0.42 if is_a() else (0.2 if is_b() else 0.13)


func _column(kit: Kit, thin: Kit, foot: Vector3, top: Vector3, side: Vector3) -> void:
	var h: float = top.y - foot.y
	var r: float = _col_r()
	var col: Color = c("support")
	if is_a():
		var s: int = kit.size()
		kit.cyl(foot, top, r, r * 0.85, 12, col)
		kit.shade_base_from(s, foot.y, foot.y + 2.0, 0.8)
		var prof: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.95, 0), Vector2(1.0, 0.14), Vector2(0.86, 0.36), Vector2(0.5, 0.48), Vector2(0, 0.5)])
		kit.lathe(Transform3D(Basis.IDENTITY, foot - Vector3(0, 0.05, 0)), prof, 14, c("support_foot"))
		kit.sphere(top, r * 1.2, col, 10, 6)
		return
	if is_b():
		kit.cyl(foot, top, r, r, 6, col, true, false)
		kit.block(foot + Vector3(-0.42, -0.1, -0.42), foot + Vector3(0.42, 0.28, 0.42), c("support_foot"))
		return
	# Miniature: tall columns become braced towers with two legs.
	thin.block(foot + Vector3(-0.32, -0.1, -0.32), foot + Vector3(0.32, 0.22, 0.32), c("support_foot"))
	if h < 6.0:
		kit.cyl(foot, top, r, r, 8, col)
		kit.cyl(top - Vector3(0, 0.15, 0), top + Vector3(0, 0.05, 0), r * 1.5, r * 1.5, 8, col)
		return
	var spread: float = 0.55 + h * 0.06
	var la: Vector3 = foot - side * spread
	var lb: Vector3 = foot + side * spread
	var ta: Vector3 = top - side * 0.35
	var tb: Vector3 = top + side * 0.35
	thin.block(lb + Vector3(-0.32, -0.1, -0.32), lb + Vector3(0.32, 0.22, 0.32), c("support_foot"))
	thin.block(la + Vector3(-0.32, -0.1, -0.32), la + Vector3(0.32, 0.22, 0.32), c("support_foot"))
	kit.cyl(la, ta, r, r * 0.8, 8, col)
	kit.cyl(lb, tb, r, r * 0.8, 8, col)
	kit.cyl(ta, tb, r * 0.8, r * 0.8, 8, col)
	var levels: int = int(h / 3.2)
	var prev_a: Vector3 = la
	var prev_b: Vector3 = lb
	for j: int in range(1, levels + 1):
		var t: float = float(j) / float(levels + 1)
		var pa: Vector3 = la.lerp(ta, t)
		var pb: Vector3 = lb.lerp(tb, t)
		thin.cyl(pa, pb, 0.05, 0.05, 5, col, false)
		thin.cyl(prev_a, pb, 0.035, 0.035, 4, col, false)
		prev_a = pa
		prev_b = pb


func _track_lights() -> void:
	var bulbs: Kit = k("lights", "bulb")
	var g: float = _gauge()
	var r: float = 0.13 if is_a() else (0.11 if is_b() else 0.075)
	var col: Color = c("ride_bulb")
	var last: float = -10.0
	for i: int in track.pos.size():
		var p: int = track.part[i]
		if p != Track.Part.LOOP and p != Track.Part.LIFT:
			continue
		if track.dist[i] - last < 1.6:
			continue
		last = track.dist[i]
		for s: float in [-1.0, 1.0]:
			var pos: Vector3 = track.pos[i] + track.right[i] * s * (g + 0.28) + track.up[i] * -0.1
			bulbs.sphere(pos, r, col, 6, 4)


# Station -----------------------------------------------------------------------

func _station() -> void:
	var kit: Kit = k("station")
	var thin: Kit = k("station", "thin")
	var deck_y: float = 0.62
	sblock(kit, Vector3(32, -0.2, 51.6), Vector3(56, deck_y, 56.0), c("deck"))
	if not is_a():
		thin.block(Vector3(32, -0.2, 51.58), Vector3(56, deck_y - 0.12, 51.62), c("deck_side"))
	sblock(kit, Vector3(26, -0.2, 48.4), Vector3(56, 0.18, 51.6), c("deck_side"))
	# Step from the queue up to the platform.
	sblock(kit, Vector3(40.2, -0.2, 55.8), Vector3(43.8, 0.4, 56.9), c("deck"))
	# Fence on the near edge of the platform.
	var fence_parts: Array[Vector2] = [Vector2(32.3, 40.0), Vector2(44.0, 52.0)]
	for span: Vector2 in fence_parts:
		var a: Vector3 = Vector3(span.x, deck_y, 55.8)
		var b: Vector3 = Vector3(span.y, deck_y, 55.8)
		_fence(kit, a, b)
	# Back wall behind the track.
	sblock(kit, Vector3(32, 0.0, 47.6), Vector3(56, 1.3, 48.1), c("deck_side"))
	# Roof on posts along the back.
	var roof_y: float = 5.0
	for x: float in [33.0, 39.0, 45.0, 51.0, 55.0]:
		var pr: float = 0.24 if is_a() else (0.14 if is_b() else 0.09)
		kit.cyl(Vector3(x, 1.3, 47.85), Vector3(x, roof_y, 47.85), pr, pr, 10 if not is_b() else 6, c("post_col"), true, not is_b())
		if is_c():
			# A thin cantilever beam under the roof.
			thin.cyl(Vector3(x, roof_y - 0.05, 47.85), Vector3(x, roof_y - 0.05, 52.9), 0.06, 0.06, 6, c("post_col"))
			thin.cyl(Vector3(x, 3.2, 47.85), Vector3(x, roof_y - 0.1, 51.0), 0.04, 0.04, 5, c("post_col"))
	if is_a():
		kit.block(Vector3(31.4, roof_y, 46.9), Vector3(56.6, roof_y + 0.7, 53.4), c("roof"), 0.32, 2)
		# Painted stripes across the roof.
		var sx: float = 32.6
		while sx < 56.0:
			kit.block(Vector3(sx, roof_y + 0.62, 47.3), Vector3(sx + 1.1, roof_y + 0.74, 53.0), c("roof2"), 0.05, 1)
			sx += 2.4
		# A row of round scallops on the front edge.
		var x: float = 31.9
		var i: int = 0
		while x < 56.4:
			kit.sphere(Vector3(x, roof_y + 0.05, 53.35), 0.42, c("roof2") if i % 2 == 0 else c("fence"), 10, 6, true, Vector3(1, 0.7, 0.6))
			x += 1.0
			i += 1
	elif is_b():
		kit.block(Vector3(31.4, roof_y, 46.9), Vector3(56.6, roof_y + 0.45, 53.2), c("roof"))
		var x: float = 31.4
		var i: int = 0
		while x < 56.5:
			var col: Color = c("roof2") if i % 2 == 0 else c("roof")
			thin.block(Vector3(x, roof_y - 0.55, 53.15), Vector3(minf(x + 1.26, 56.6), roof_y, 53.25), col)
			x += 1.26
			i += 1
	else:
		kit.block(Vector3(31.4, roof_y, 46.9), Vector3(56.6, roof_y + 0.18, 53.2), c("roof"))
		thin.block(Vector3(31.4, roof_y - 0.25, 53.15), Vector3(56.6, roof_y + 0.22, 53.25), c("roof2"))
		# Standing seams on the roof.
		var x: float = 32.0
		while x < 56.4:
			thin.block(Vector3(x - 0.03, roof_y + 0.18, 46.9), Vector3(x + 0.03, roof_y + 0.24, 53.2), c("roof").lerp(Color.WHITE, 0.2))
			x += 0.8
	# Operator hut on the platform.
	sblock(kit, Vector3(32.4, deck_y, 52.6), Vector3(34.6, deck_y + 2.2, 55.2), c("roof2") if not is_b() else c("deck"))
	sblock(kit, Vector3(32.2, deck_y + 2.2, 52.4), Vector3(34.8, deck_y + 2.5, 55.4), c("post_col"))
	# Bulbs under the roof edge.
	var bulbs: Kit = k("lights", "bulb")
	var bx: float = 32.0
	while bx < 56.2:
		bulbs.sphere(Vector3(bx, roof_y - (0.75 if is_b() else 0.15), 53.25), 0.12 if not is_c() else 0.08, c("bulb"), 6, 4)
		bx += 1.5
	for x: float in [36.0, 42.0, 48.0, 54.0]:
		lamp_spots.append(Vector3(x, deck_y + 0.02, 54.2))


func _fence(kit: Kit, a: Vector3, b: Vector3) -> void:
	var col: Color = c("fence")
	var length: float = a.distance_to(b)
	var n: int = maxi(1, int(ceil(length / 1.5)))
	for i: int in n + 1:
		var p: Vector3 = a.lerp(b, float(i) / float(n))
		if is_a():
			kit.cyl(p, p + Vector3(0, 0.9, 0), 0.1, 0.1, 8, col)
		else:
			kit.cyl(p, p + Vector3(0, 0.95, 0), 0.05 if is_b() else 0.03, 0.05 if is_b() else 0.03, 5, col, true, not is_b())
	var h: float = 0.9 if is_a() else 0.95
	kit.cyl(a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.09 if is_a() else (0.06 if is_b() else 0.03), 0.09 if is_a() else (0.06 if is_b() else 0.03), 6, col, true, not is_b())
	if is_c():
		kit.cyl(a + Vector3(0, 0.5, 0), b + Vector3(0, 0.5, 0), 0.02, 0.02, 5, col)


# Train ---------------------------------------------------------------------------

func _train() -> void:
	var kit: Kit = k("train")
	var thin: Kit = k("train", "thin")
	var g: float = _gauge()
	var rr: float = _rail_r()
	var car_len: float = 2.6
	var front: float = 52.5 - 26.0
	for i: int in 4:
		var d: float = front - float(i) * (car_len + 0.25)
		var f: Transform3D = track.frame_at(d)
		_car(kit, thin, f, g, rr, i == 0)
		for row: int in 2:
			for side: int in 2:
				if (i * 4 + row * 2 + side) % 5 == 4:
					continue
				var local: Vector3 = Vector3(-0.32 + 0.64 * float(side), 0.05, -0.45 + 1.0 * float(row))
				_add_guest(f * Transform3D(Basis(Vector3.UP, PI), local), 0.95)


func _car(kit: Kit, thin: Kit, f: Transform3D, g: float, rr: float, lead: bool) -> void:
	var body: Color = c("train_body")
	var trim: Color = c("train_trim")
	var seat: Color = c("train_seat")
	var dark: Color = c("train_dark")
	# Wheel blocks that hug each rail, front and back.
	for zz: float in [-0.85, 0.85]:
		for s: float in [-1.0, 1.0]:
			thin.box(f.translated_local(Vector3(s * g, rr * 0.3, zz)), Vector3(0.1, rr + 0.12, 0.28), dark)
		thin.box(f.translated_local(Vector3(0, rr + 0.18, zz)), Vector3(g, 0.06, 0.12), dark)
	if is_a():
		sbox(kit, f.translated_local(Vector3(0, 0.72, 0)), Vector3(0.78, 0.36, 1.2), body)
		sbox(kit, f.translated_local(Vector3(0, 0.86, -0.42)), Vector3(0.6, 0.2, 0.26), seat)
		sbox(kit, f.translated_local(Vector3(0, 0.86, 0.55)), Vector3(0.6, 0.2, 0.26), seat)
		kit.sphere(f * Vector3(-0.78, 0.72, 0), 0.2, trim, 8, 5)
		kit.sphere(f * Vector3(0.78, 0.72, 0), 0.2, trim, 8, 5)
		if lead:
			kit.sphere(f * Vector3(0, 0.7, -1.25), 0.62, trim, 12, 7, true, Vector3(1.15, 0.65, 0.75))
	elif is_b():
		kit.box(f.translated_local(Vector3(0, 0.72, 0)), Vector3(0.74, 0.34, 1.2), body)
		thin.box(f.translated_local(Vector3(0, 0.72, 0)), Vector3(0.76, 0.08, 1.21), trim)
		kit.box(f.translated_local(Vector3(0, 1.08, -0.2)), Vector3(0.6, 0.06, 0.1), seat)
		kit.box(f.translated_local(Vector3(0, 1.08, 0.75)), Vector3(0.6, 0.06, 0.1), seat)
		if lead:
			kit.box(f.translated_local(Vector3(0, 0.62, -1.38)), Vector3(0.62, 0.26, 0.2), trim)
	else:
		kit.box(f.translated_local(Vector3(0, 0.58, 0)), Vector3(0.72, 0.22, 1.22), body, 0.05, 1)
		thin.box(f.translated_local(Vector3(0, 0.82, 0)), Vector3(0.73, 0.03, 1.23), trim)
		for zz: float in [-0.25, 0.75]:
			kit.box(f.translated_local(Vector3(0, 1.0, zz)), Vector3(0.62, 0.32, 0.07), seat, 0.03, 1)
			for s: float in [-0.32, 0.32]:
				kit.box(f.translated_local(Vector3(s, 1.38, zz)), Vector3(0.12, 0.1, 0.07), seat, 0.03, 1)
			thin.box(f.translated_local(Vector3(0, 1.05, zz - 0.42)), Vector3(0.55, 0.03, 0.03), Color(0.6, 0.6, 0.62))
		if lead:
			kit.box(f.translated_local(Vector3(0, 0.6, -1.36)), Vector3(0.62, 0.2, 0.16), trim, 0.05, 1)


# Carousel ------------------------------------------------------------------------

func _carousel() -> void:
	var kit: Kit = k("carousel")
	var thin: Kit = k("carousel", "thin")
	var ctr: Vector3 = CAROUSEL
	var base_h: float = 0.55
	var sides: int = 24 if is_a() else (12 if is_b() else 32)
	var smooth: bool = not is_b()
	if is_a():
		var prof: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(5.6, 0), Vector2(5.85, 0.12), Vector2(5.92, 0.3), Vector2(5.8, 0.48), Vector2(5.5, base_h), Vector2(0, base_h)])
		kit.lathe(Transform3D(Basis.IDENTITY, ctr), prof, sides, c("car_base"), true)
		kit.lathe(Transform3D(Basis.IDENTITY, ctr + Vector3(0, base_h - 0.02, 0)), PackedVector2Array([Vector2(5.2, 0), Vector2(5.2, 0.06), Vector2(0, 0.06)]), sides, c("car_floor"), true)
	else:
		kit.lathe(Transform3D(Basis.IDENTITY, ctr), PackedVector2Array([Vector2(0, 0), Vector2(5.8, 0), Vector2(5.8, base_h), Vector2(0, base_h)]), sides, c("car_base"), smooth)
		kit.lathe(Transform3D(Basis.IDENTITY, ctr + Vector3(0, base_h, 0)), PackedVector2Array([Vector2(5.4, 0), Vector2(5.4, 0.04), Vector2(0, 0.04)]), sides, c("car_floor"), smooth)
		if is_c():
			kit.lathe(Transform3D(Basis.IDENTITY, ctr), PackedVector2Array([Vector2(6.3, 0), Vector2(6.3, 0.22), Vector2(5.8, 0.22)]), sides, c("deck_side"), true)
	var floor_y: float = base_h + 0.06
	var canopy_y: float = 4.4
	# Center drum.
	var drum_r: float = 0.95 if is_a() else (0.75 if is_b() else 0.6)
	kit.cyl(ctr + Vector3(0, floor_y, 0), ctr + Vector3(0, canopy_y, 0), drum_r, drum_r, sides >> 1, c("car_center"), false, smooth)
	if not is_b():
		for yy: float in [1.4, 3.2]:
			kit.cyl(ctr + Vector3(0, yy, 0), ctr + Vector3(0, yy + 0.18, 0), drum_r + 0.06, drum_r + 0.06, sides >> 1, c("car_trim"), true, smooth)
	# Horses on poles.
	var rings: Array[Vector2] = [Vector2(4.2, 10.0 if is_a() else 12.0)]
	if is_c():
		rings.append(Vector2(2.7, 8.0))
	var horse_cols: PackedColorArray = Styles.lin_list(style, "horses")
	var idx: int = 0
	for ring: Vector2 in rings:
		var count: int = int(ring.y)
		for i: int in count:
			var a: float = TAU * float(i) / float(count) + (0.2 if ring.x < 3.0 else 0.0)
			var p: Vector3 = ctr + Vector3(cos(a) * ring.x, 0, sin(a) * ring.x)
			var pole_r: float = 0.08 if is_a() else (0.05 if is_b() else 0.03)
			thin.cyl(p + Vector3(0, floor_y, 0), p + Vector3(0, canopy_y, 0), pole_r, pole_r, 6, c("car_pole"), false)
			var lift: float = 1.25 + 0.3 * sin(float(i) * 1.9 + ring.x)
			var tangent: Vector3 = Vector3(-sin(a), 0, cos(a))
			var outward: Vector3 = Vector3(cos(a), 0, sin(a))
			var basis: Basis = Basis(outward, Vector3.UP, -tangent)
			_horse(kit, Transform3D(basis, p + Vector3(0, floor_y + lift, 0)), horse_cols[idx % horse_cols.size()])
			idx += 1
	# Canopy.
	var stripes: PackedColorArray = PackedColorArray([c("canopy1"), c("canopy2")])
	if is_a():
		var prof: PackedVector2Array = PackedVector2Array([Vector2(6.3, canopy_y - 0.05), Vector2(6.35, canopy_y + 0.25), Vector2(5.4, canopy_y + 0.95), Vector2(3.8, canopy_y + 1.6), Vector2(2.0, canopy_y + 2.05), Vector2(0.6, canopy_y + 2.25), Vector2(0, canopy_y + 2.28)])
		kit.lathe(Transform3D(Basis.IDENTITY, ctr), prof, 16, c("canopy1"), true, 0.0, stripes, 60.0)
		kit.lathe(Transform3D(Basis.IDENTITY, ctr), PackedVector2Array([Vector2(0, canopy_y - 0.05), Vector2(6.3, canopy_y - 0.05)]), 16, c("canopy2"), true)
		for i: int in 16:
			var a: float = TAU * (float(i) + 0.5) / 16.0
			kit.sphere(ctr + Vector3(cos(a) * 6.3, canopy_y - 0.1, sin(a) * 6.3), 0.34, c("car_trim"), 8, 5)
		kit.sphere(ctr + Vector3(0, canopy_y + 2.55, 0), 0.5, c("car_trim"), 10, 6)
	elif is_b():
		var prof: PackedVector2Array = PackedVector2Array([Vector2(6.2, canopy_y), Vector2(6.2, canopy_y + 0.35), Vector2(0, canopy_y + 2.3)])
		kit.lathe(Transform3D(Basis.IDENTITY, ctr), prof, 12, c("canopy1"), false, 0.0, stripes)
		kit.lathe(Transform3D(Basis.IDENTITY, ctr), PackedVector2Array([Vector2(0, canopy_y), Vector2(6.2, canopy_y)]), 12, c("canopy2"), false)
		# Pennants under the rim.
		for i: int in 24:
			var a0: float = TAU * float(i) / 24.0
			var a1: float = TAU * float(i + 1) / 24.0
			var p0: Vector3 = ctr + Vector3(cos(a0) * 6.12, canopy_y + 0.02, sin(a0) * 6.12)
			var p1: Vector3 = ctr + Vector3(cos(a1) * 6.12, canopy_y + 0.02, sin(a1) * 6.12)
			var am: float = (a0 + a1) * 0.5
			var tip: Vector3 = ctr + Vector3(cos(am) * 6.12, canopy_y - 0.65, sin(am) * 6.12)
			var out: Vector3 = Vector3(cos(am), 0, sin(am))
			thin.tri_flat(p0, p1, tip, c("car_trim") if i % 2 == 0 else c("canopy1"), out)
			thin.tri_flat(p0, p1, tip, c("car_trim") if i % 2 == 0 else c("canopy1"), -out)
		kit.cyl(ctr + Vector3(0, canopy_y + 2.2, 0), ctr + Vector3(0, canopy_y + 3.1, 0), 0.08, 0.0, 5, c("ink"), true, false)
		thin.tri_flat(ctr + Vector3(0, canopy_y + 3.0, 0), ctr + Vector3(0, canopy_y + 2.6, 0), ctr + Vector3(0.9, canopy_y + 2.8, -0.9), c("canopy1"), Vector3(1, 0, 1))
		thin.tri_flat(ctr + Vector3(0, canopy_y + 3.0, 0), ctr + Vector3(0, canopy_y + 2.6, 0), ctr + Vector3(0.9, canopy_y + 2.8, -0.9), c("canopy1"), Vector3(-1, 0, -1))
	else:
		var prof: PackedVector2Array = PackedVector2Array([Vector2(6.1, canopy_y + 0.1), Vector2(6.1, canopy_y + 0.45), Vector2(4.0, canopy_y + 1.25), Vector2(1.5, canopy_y + 2.05), Vector2(0.25, canopy_y + 2.35), Vector2(0, canopy_y + 2.4)])
		kit.lathe(Transform3D(Basis.IDENTITY, ctr), prof, 32, c("canopy1"), true, 0.0, stripes, 40.0)
		kit.lathe(Transform3D(Basis.IDENTITY, ctr), PackedVector2Array([Vector2(0, canopy_y + 0.1), Vector2(6.1, canopy_y + 0.1)]), 32, c("canopy2"), true)
		# Scalloped valance: small half discs round the rim.
		for i: int in 32:
			var a0: float = TAU * float(i) / 32.0
			var a1: float = TAU * float(i + 1) / 32.0
			var col: Color = c("canopy1") if i % 2 == 0 else c("canopy2")
			var steps: int = 5
			for j: int in steps:
				var t0: float = float(j) / float(steps)
				var t1: float = float(j + 1) / float(steps)
				var b0: float = lerpf(a0, a1, t0)
				var b1: float = lerpf(a0, a1, t1)
				var top0: Vector3 = ctr + Vector3(cos(b0) * 6.11, canopy_y + 0.12, sin(b0) * 6.11)
				var top1: Vector3 = ctr + Vector3(cos(b1) * 6.11, canopy_y + 0.12, sin(b1) * 6.11)
				var dip0: float = sin(t0 * PI) * 0.32
				var dip1: float = sin(t1 * PI) * 0.32
				var bot0: Vector3 = top0 - Vector3(0, dip0 + 0.02, 0)
				var bot1: Vector3 = top1 - Vector3(0, dip1 + 0.02, 0)
				var out: Vector3 = Vector3(cos(b0), 0, sin(b0))
				thin.quad_flat(top0, top1, bot1, bot0, col, out)
				thin.quad_flat(top0, top1, bot1, bot0, col, -out)
		kit.cyl(ctr + Vector3(0, canopy_y + 2.3, 0), ctr + Vector3(0, canopy_y + 3.2, 0), 0.05, 0.02, 6, c("car_trim"))
		kit.sphere(ctr + Vector3(0, canopy_y + 3.2, 0), 0.15, c("car_trim"), 8, 5)
		# A low rail round the ride with a gap for the entrance.
		for i: int in 28:
			var a0: float = TAU * float(i) / 30.0 + PI * 1.6
			var a1: float = TAU * float(i + 1) / 30.0 + PI * 1.6
			var p0: Vector3 = ctr + Vector3(cos(a0) * 7.0, 0.0, sin(a0) * 7.0)
			var p1: Vector3 = ctr + Vector3(cos(a1) * 7.0, 0.0, sin(a1) * 7.0)
			thin.cyl(p0, p0 + Vector3(0, 0.75, 0), 0.03, 0.03, 5, c("fence"))
			thin.cyl(p0 + Vector3(0, 0.72, 0), p1 + Vector3(0, 0.72, 0), 0.025, 0.025, 5, c("fence"))
	# Bulbs round the rim.
	var bulbs: Kit = k("lights", "bulb")
	var bulb_count: int = 32 if is_c() else 24
	for i: int in bulb_count:
		var a: float = TAU * float(i) / float(bulb_count)
		var rim: float = 6.25 if is_a() else 6.15
		var yy: float = canopy_y + (0.32 if is_c() else 0.2)
		bulbs.sphere(ctr + Vector3(cos(a) * rim, yy, sin(a) * rim), 0.1 if not is_c() else 0.07, c("ride_bulb"), 6, 4)
	lamp_spots.append(ctr + Vector3(0, floor_y + 0.02, 0))


func _horse(kit: Kit, xf: Transform3D, col: Color) -> void:
	# Local: z forward is -z, x is outward.
	var saddle: Color = c("saddle")
	if is_a():
		kit.sphere(xf * Vector3(0, 0, 0), 0.4, col, 10, 6, true, Vector3(0.7, 0.75, 1.5), xf.basis)
		kit.sphere(xf * Vector3(0, 0.45, -0.6), 0.28, col, 8, 5, true, Vector3(0.75, 1.0, 1.2), xf.basis)
		kit.sphere(xf * Vector3(0, 0.3, 0.05), 0.2, saddle, 8, 5, true, Vector3(1.3, 0.6, 1.3), xf.basis)
		for lz: float in [-0.35, 0.35]:
			kit.cyl(xf * Vector3(0, -0.15, lz), xf * Vector3(0, -0.6, lz * 1.3), 0.09, 0.08, 6, col)
		return
	if is_b():
		kit.box(xf, Vector3(0.2, 0.22, 0.55), col)
		kit.box(xf.translated_local(Vector3(0, 0.38, -0.55)) * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3.ZERO), Vector3(0.14, 0.3, 0.14), col)
		kit.box(xf.translated_local(Vector3(0, 0.62, -0.75)), Vector3(0.13, 0.12, 0.24), col)
		kit.box(xf.translated_local(Vector3(0, 0.24, 0.05)), Vector3(0.22, 0.05, 0.2), saddle)
		for lz: float in [-0.4, 0.4]:
			kit.box(xf.translated_local(Vector3(0, -0.4, lz)), Vector3(0.08, 0.25, 0.07), col)
		return
	kit.box(xf, Vector3(0.15, 0.17, 0.5), col, 0.06, 1)
	kit.box(xf.translated_local(Vector3(0, 0.32, -0.5)) * Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3.ZERO), Vector3(0.09, 0.24, 0.1), col, 0.03, 1)
	kit.box(xf.translated_local(Vector3(0, 0.52, -0.68)), Vector3(0.08, 0.08, 0.2), col, 0.03, 1)
	kit.box(xf.translated_local(Vector3(0, 0.19, 0.02)), Vector3(0.16, 0.03, 0.16), saddle)
	for lz: float in [-0.38, 0.38]:
		for lx: float in [-0.08, 0.08]:
			kit.box(xf.translated_local(Vector3(lx, -0.38, lz)), Vector3(0.035, 0.24, 0.035), col)
	kit.box(xf.translated_local(Vector3(0, 0.05, 0.56)) * Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3.ZERO), Vector3(0.04, 0.18, 0.04), c("train_dark"))


# Stall ---------------------------------------------------------------------------

func _stall() -> void:
	var kit: Kit = k("stall")
	var thin: Kit = k("stall", "thin")
	# Built with its front toward local -z, then turned to face the path.
	var t: Transform3D = Transform3D(Basis(Vector3.UP, PI), STALL)
	sblock(kit, t * Vector3(-1.6, -0.1, -1.2), t * Vector3(1.6, 2.6, 1.6), c("stall_body"))
	# Counter on the path side.
	sblock(kit, t * Vector3(-1.45, -0.1, -1.75), t * Vector3(1.45, 1.05, -1.15), c("stall_trim"))
	sblock(kit, t * Vector3(-1.55, 1.05, -1.9), t * Vector3(1.55, 1.18, -1.1), c("stall_trim") if not is_b() else c("deck"))
	# Serving window.
	thin.block(t * Vector3(-1.2, 1.2, -1.24), t * Vector3(1.2, 2.2, -1.19), c("train_dark"))
	# Roof.
	sblock(kit, t * Vector3(-1.85, 2.6, -1.45), t * Vector3(1.85, 2.88, 1.85), c("stall_roof"))
	# Striped awning over the counter.
	var stripes: int = 6
	for i: int in stripes:
		var x0: float = -1.75 + 3.5 * float(i) / float(stripes)
		var x1: float = -1.75 + 3.5 * float(i + 1) / float(stripes)
		var col: Color = c("awning1") if i % 2 == 0 else c("awning2")
		var back: Vector3 = Vector3((x0 + x1) * 0.5, 2.5, -1.3)
		var front: Vector3 = Vector3((x0 + x1) * 0.5, 2.05, -2.45)
		var dir: Vector3 = (front - back).normalized()
		var xf: Transform3D = t * Transform3D(Basis(Vector3.RIGHT, dir.cross(Vector3.RIGHT).normalized(), dir), (back + front) * 0.5)
		var half: Vector3 = Vector3((x1 - x0) * 0.5, 0.05, back.distance_to(front) * 0.5)
		if is_a():
			kit.box(xf, half, col, 0.04, 1)
			kit.sphere(t * (front + Vector3(0, -0.08, 0)), (x1 - x0) * 0.5, col, 10, 5, true, Vector3(1, 0.55, 0.5))
		else:
			kit.box(xf, half, col)
			# A pointed or scalloped hem.
			var p0: Vector3 = t * Vector3(x0, 2.05, -2.45)
			var p1: Vector3 = t * Vector3(x1, 2.05, -2.45)
			var tip: Vector3 = t * Vector3((x0 + x1) * 0.5, 1.75 if is_b() else 1.85, -2.45)
			thin.tri_flat(p0, p1, tip, col, Vector3(0, 0, 1))
			thin.tri_flat(p0, p1, tip, col, Vector3(0, 0, -1))
	# Sign: a round board on a post with a cone and scoop on its face.
	var sign_l: Vector3 = Vector3(0, 4.0, 0.0)
	var post_r: float = 0.08 if not is_a() else 0.14
	kit.cyl(t * Vector3(0, 2.88, 0), t * sign_l, post_r, post_r, 6, c("post_col"), true, not is_b())
	var face: Basis = t.basis * Basis(Vector3.RIGHT, Vector3(0, 0, -1), Vector3.UP)
	var disc_r: float = 0.85 if not is_c() else 0.7
	var depth: float = 0.22 if is_a() else (0.14 if is_b() else 0.08)
	var disc_prof: PackedVector2Array = PackedVector2Array([Vector2(0, -depth), Vector2(disc_r, -depth), Vector2(disc_r, depth), Vector2(0, depth)])
	if is_a():
		disc_prof = PackedVector2Array([Vector2(0, -depth), Vector2(disc_r - 0.1, -depth), Vector2(disc_r, -depth * 0.4), Vector2(disc_r, depth * 0.4), Vector2(disc_r - 0.1, depth), Vector2(0, depth)])
	kit.lathe(Transform3D(face, t * sign_l), disc_prof, 20 if not is_b() else 10, c("sign"), not is_b())
	if is_c():
		kit.lathe(Transform3D(face, t * sign_l), PackedVector2Array([Vector2(disc_r, -depth - 0.01), Vector2(disc_r + 0.06, -depth - 0.01), Vector2(disc_r + 0.06, depth + 0.01), Vector2(disc_r, depth + 0.01)]), 20, c("stall_trim"))
	var fz: float = -depth - 0.02
	kit.cyl(t * Vector3(0, 4.05, fz - 0.06), t * Vector3(0, 3.45, fz - 0.06), 0.26, 0.02, 8 if not is_b() else 5, c("icon1"), true, not is_b())
	kit.sphere(t * Vector3(0, 4.2, fz - 0.08), 0.27, c("icon2"), 10 if not is_b() else 7, 6 if not is_b() else 4, not is_b())
	# Bulbs along the awning hem.
	var bulbs: Kit = k("lights", "bulb")
	for i: int in 7:
		var x: float = -1.75 + 3.5 * float(i) / 6.0
		bulbs.sphere(t * Vector3(x, 2.0, -2.5), 0.08 if not is_a() else 0.1, c("bulb"), 6, 4)
	var halo_p: Vector3 = t * Vector3(0, 4.0, fz - 0.3)
	halos.append(Vector4(halo_p.x, halo_p.y, halo_p.z, 2.4))
	lamp_spots.append(t * Vector3(0, _top + 0.02, -3.0))


# Furniture -----------------------------------------------------------------------

func _furniture() -> void:
	var benches: Array[Vector4] = [
		Vector4(28, _top, 71.15, PI), Vector4(58, _top, 71.15, PI), Vector4(80, _top, 68.85, 0.0),
		Vector4(90, _top, 48.85, PI), Vector4(44.85, _top, 86, PI * 0.5), Vector4(16, _top, 68.85, 0.0),
	]
	for b: Vector4 in benches:
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, b.w), Vector3(b.x, b.y, b.z))
		_bench(xf)
		_bin(xf * Vector3(1.4, 0, 0.05))
	var lamps: Array[Vector3] = [
		Vector3(10, _top, 68.5), Vector3(22, _top, 71.5), Vector3(34, _top, 68.5), Vector3(48.6, _top, 71.5),
		Vector3(60, _top, 68.5), Vector3(72, _top, 71.5), Vector3(84, _top, 68.5), Vector3(43.5, _top, 80),
		Vector3(48.5, _top, 92), Vector3(88.5, _top, 56), Vector3(52.5, _top, 60),
	]
	for p: Vector3 in lamps:
		_lamp(p)


func _bench(xf: Transform3D) -> void:
	var kit: Kit = k("furniture")
	var thin: Kit = k("furniture", "thin")
	var wood: Color = c("bench_wood")
	var metal: Color = c("bench_metal")
	if is_a():
		sbox(kit, xf.translated_local(Vector3(0, 0.5, 0)), Vector3(0.85, 0.1, 0.28), wood)
		sbox(kit, xf.translated_local(Vector3(0, 0.88, 0.26)), Vector3(0.85, 0.2, 0.07), wood)
		for x: float in [-0.65, 0.65]:
			sbox(kit, xf.translated_local(Vector3(x, 0.22, 0.02)), Vector3(0.1, 0.24, 0.26), metal)
		return
	if is_b():
		for zz: float in [-0.15, 0.1]:
			kit.box(xf.translated_local(Vector3(0, 0.48, zz)), Vector3(0.85, 0.04, 0.1), wood)
		kit.box(xf.translated_local(Vector3(0, 0.85, 0.27)), Vector3(0.85, 0.12, 0.04), wood)
		for x: float in [-0.7, 0.7]:
			kit.box(xf.translated_local(Vector3(x, 0.42, 0.05)), Vector3(0.05, 0.42, 0.25), metal)
		return
	for zz: float in [-0.18, -0.06, 0.06, 0.18]:
		thin.box(xf.translated_local(Vector3(0, 0.46, zz)), Vector3(0.85, 0.02, 0.045), wood)
	for yy: float in [0.7, 0.86]:
		thin.box(xf.translated_local(Vector3(0, yy, 0.27)), Vector3(0.85, 0.05, 0.015), wood)
	for x: float in [-0.72, 0.72]:
		thin.box(xf.translated_local(Vector3(x, 0.22, 0.0)), Vector3(0.025, 0.22, 0.22), metal)
		thin.box(xf.translated_local(Vector3(x, 0.66, 0.26)), Vector3(0.025, 0.26, 0.025), metal)
		thin.box(xf.translated_local(Vector3(x, 0.62, 0.0)), Vector3(0.025, 0.02, 0.25), metal)


func _bin(p: Vector3) -> void:
	var kit: Kit = k("furniture")
	if is_a():
		var prof: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.3, 0), Vector2(0.36, 0.08), Vector2(0.36, 0.72), Vector2(0, 0.72)])
		kit.lathe(Transform3D(Basis.IDENTITY, p), prof, 12, c("bin"))
		kit.sphere(p + Vector3(0, 0.75, 0), 0.38, c("bin_lid"), 12, 6, true, Vector3(1, 0.45, 1))
	elif is_b():
		kit.cyl(p, p + Vector3(0, 0.8, 0), 0.26, 0.3, 7, c("bin"), true, false)
		kit.cyl(p + Vector3(0, 0.8, 0), p + Vector3(0, 0.95, 0), 0.32, 0.18, 7, c("bin_lid"), true, false)
	else:
		kit.cyl(p, p + Vector3(0, 0.82, 0), 0.22, 0.24, 10, c("bin"))
		kit.cyl(p + Vector3(0, 0.82, 0), p + Vector3(0, 0.9, 0), 0.26, 0.24, 10, c("bin_lid"))


func _lamp(p: Vector3) -> void:
	var kit: Kit = k("furniture")
	var thin: Kit = k("furniture", "thin")
	var bulbs: Kit = k("lights", "bulb")
	var post: Color = c("lamp_post")
	var head: Vector3
	if is_a():
		kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0, 0), Vector2(0.32, 0), Vector2(0.34, 0.15), Vector2(0.15, 0.3), Vector2(0.13, 2.7), Vector2(0.24, 2.8), Vector2(0.0, 2.85)]), 10, post)
		head = p + Vector3(0, 3.15, 0)
		bulbs.sphere(head, 0.4, c("lamp_head"), 12, 7)
		kit.sphere(head + Vector3(0, 0.38, 0), 0.16, post, 8, 4)
		halos.append(Vector4(head.x, head.y, head.z, 3.4))
	elif is_b():
		kit.cyl(p, p + Vector3(0, 3.0, 0), 0.08, 0.06, 5, post, true, false)
		kit.block(p + Vector3(-0.22, -0.02, -0.22), p + Vector3(0.22, 0.3, 0.22), post)
		head = p + Vector3(0, 3.3, 0)
		bulbs.block(head - Vector3(0.18, 0.25, 0.18), head + Vector3(0.18, 0.22, 0.18), c("lamp_head"))
		kit.block(head + Vector3(-0.24, 0.22, -0.24), head + Vector3(0.24, 0.3, 0.24), post)
		kit.cyl(head + Vector3(0, 0.3, 0), head + Vector3(0, 0.62, 0), 0.25, 0.0, 4, post, true, false)
		halos.append(Vector4(head.x, head.y, head.z, 2.8))
	else:
		kit.cyl(p, p + Vector3(0, 0.35, 0), 0.1, 0.07, 8, post)
		kit.cyl(p, p + Vector3(0, 3.6, 0), 0.045, 0.035, 6, post)
		thin.cyl(p + Vector3(0, 3.55, 0), p + Vector3(0.45, 3.6, 0), 0.025, 0.025, 5, post)
		head = p + Vector3(0.45, 3.35, 0)
		bulbs.sphere(head, 0.13, c("lamp_head"), 8, 5, true, Vector3(1, 1.4, 1))
		kit.cyl(head + Vector3(0, 0.15, 0), head + Vector3(0, 0.3, 0), 0.18, 0.04, 8, post)
		halos.append(Vector4(head.x, head.y, head.z, 2.2))
	lamp_spots.append(Vector3(head.x, _top + 0.02, head.z))


# Plants --------------------------------------------------------------------------

func _near_track(x: float, z: float, clearance: float) -> bool:
	for i: int in range(0, track.pos.size(), 2):
		var p: Vector3 = track.pos[i]
		if Vector2(p.x - x, p.z - z).length() < clearance:
			return true
	return false


func _free_spot(x: float, z: float, clearance: float) -> bool:
	if x < 1.5 or z < 1.5 or x > SIZE - 1.5 or z > SIZE - 1.5:
		return false
	for dx: float in [-clearance, 0.0, clearance]:
		for dz: float in [-clearance, 0.0, clearance]:
			var t: Vector2i = Vector2i(int(floor((x + dx) / TILE)), int(floor((z + dz) / TILE)))
			if blocked.has(t):
				return false
	if height_at(x, z) < 0.0:
		return false
	for bed: Rect2 in beds:
		if bed.grow(clearance).has_point(Vector2(x, z)):
			return false
	return not _near_track(x, z, clearance + 2.2)


## Raised flower beds beside the paths.
func _beds() -> void:
	beds = [Rect2(40.4, 77.0, 3.0, 12.0), Rect2(48.6, 77.0, 3.0, 12.0), Rect2(74.0, 72.6, 10.0, 2.6), Rect2(6.0, 64.6, 12.0, 2.8)]
	var kit: Kit = k("plants")
	var thin: Kit = k("plants", "thin")
	var flowers: PackedColorArray = Styles.lin_list(style, "flower")
	for bed: Rect2 in beds:
		var lo: Vector3 = Vector3(bed.position.x, -0.2, bed.position.y)
		var hi: Vector3 = Vector3(bed.end.x, 0.35, bed.end.y)
		if is_a():
			kit.block(lo, hi, c("support"), 0.18, 1)
		elif is_b():
			kit.block(lo, hi, c("bench_wood"))
		else:
			thin.block(lo, hi, c("path_edge"))
		thin.block(lo + Vector3(0.18, 0.0, 0.18), Vector3(bed.end.x - 0.18, 0.4, bed.end.y - 0.18), c("soil2"))
		var step: float = 0.55 if is_a() else (0.6 if is_b() else 0.4)
		var x: float = bed.position.x + 0.45
		var row: int = 0
		while x < bed.end.x - 0.3:
			var z: float = bed.position.y + 0.45
			while z < bed.end.y - 0.3:
				var col: Color = flowers[(row + int(z * 3.0)) % flowers.size()] if not is_b() else flowers[row % flowers.size()]
				var p: Vector3 = Vector3(x + rng.randf_range(-0.06, 0.06), 0.55, z + rng.randf_range(-0.06, 0.06))
				if is_a():
					thin.sphere(p + Vector3(0, 0.05, 0), 0.24, col, 7, 4)
				elif is_b():
					thin.sphere(p, 0.26, col, 5, 3, false)
				else:
					thin.sphere(p - Vector3(0, 0.08, 0), 0.2, c("bush"), 5, 3, false)
					thin.sphere(p + Vector3(0, 0.08, 0), 0.11, col, 5, 3, false)
				z += step
			x += step
			row += 1


func _plants() -> void:
	var trees: Array[Vector3] = []
	var spots: Array[Vector2] = []
	# Trees in groups, not a scatter.
	var groves: Array[Vector4] = [
		Vector4(12, 84, 11, 10), Vector4(10, 8, 9, 7), Vector4(88, 6, 8, 5), Vector4(84, 84, 11, 8),
		Vector4(46, 28, 10, 7), Vector4(4, 40, 5, 3), Vector4(58, 90, 6, 4), Vector4(80, 58, 7, 4),
		Vector4(28, 30, 7, 4), Vector4(14, 58, 8, 5), Vector4(36, 92, 5, 3), Vector4(94, 50, 4, 2),
		Vector4(54, 18, 5, 3),
	]
	for grove: Vector4 in groves:
		var placed: int = 0
		var tries: int = 0
		while placed < int(grove.w) and tries < 300:
			tries += 1
			var a: float = rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * grove.z
			var x: float = grove.x + cos(a) * r
			var z: float = grove.y + sin(a) * r
			if not _free_spot(x, z, 1.4):
				continue
			var ok: bool = true
			for s: Vector2 in spots:
				if s.distance_to(Vector2(x, z)) < 4.2:
					ok = false
					break
			if not ok:
				continue
			spots.append(Vector2(x, z))
			var kind: int = 0
			var hgt: float = height_at(x, z)
			if hgt >= 2.0 or grove.y < 12.0:
				kind = 1
			elif rng.randf() < 0.35:
				kind = 2
			_tree(Vector3(x, hgt, z), kind, 0.85 + rng.randf() * 0.35)
			placed += 1
	# Bushes along path edges and round the rides.
	var bush_count: int = 0
	var tries: int = 0
	while bush_count < 72 and tries < 4000:
		tries += 1
		var x: float = rng.randf() * SIZE
		var z: float = rng.randf() * SIZE
		var t: Vector2i = Vector2i(int(x / TILE), int(z / TILE))
		var near_path: bool = false
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if path_tiles.has(t + dir):
				near_path = true
		if not near_path and rng.randf() < 0.75:
			continue
		if not _free_spot(x, z, 0.7):
			continue
		var ok: bool = true
		for s: Vector2 in spots:
			if s.distance_to(Vector2(x, z)) < 2.2:
				ok = false
				break
		if not ok:
			continue
		spots.append(Vector2(x, z))
		_bush(Vector3(x, height_at(x, z), z), 0.8 + rng.randf() * 0.4)
		bush_count += 1
	stats["trees"] = spots.size() - bush_count
	stats["bushes"] = bush_count


func _tree(p: Vector3, kind: int, s: float) -> void:
	var kit: Kit = k("plants")
	var trunk: Color = c("trunk")
	var hue: float = rng.randf_range(-0.04, 0.04)
	if is_a():
		match kind:
			0:
				kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 2.0 * s, 0), 0.28 * s, 0.22 * s, 10, trunk)
				var st: int = kit.size()
				kit.sphere(p + Vector3(0, 3.2 * s, 0), 1.65 * s, c("tree_a"), 14, 8)
				kit.shade_base_from(st, p.y + 1.6 * s, p.y + 4.2 * s, 0.82)
			1:
				kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 1.2 * s, 0), 0.26 * s, 0.22 * s, 10, trunk)
				for j: int in 3:
					var y: float = (1.0 + float(j) * 1.25) * s
					var r: float = (1.55 - float(j) * 0.4) * s
					var prof: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(r * 0.9, 0), Vector2(r, 0.18 * s), Vector2(r * 0.5, 1.0 * s), Vector2(0.12, 1.55 * s), Vector2(0, 1.6 * s)])
					kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0, y, 0)), prof, 12, c("tree_b").lerp(c("grass_hi"), float(j) * 0.12))
			_:
				kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 1.8 * s, 0), 0.26 * s, 0.2 * s, 10, trunk)
				for off: Vector3 in [Vector3(0, 2.9, 0), Vector3(0.9, 2.4, 0.4), Vector3(-0.7, 2.5, -0.5)]:
					kit.sphere(p + off * s, (1.25 if off.x == 0.0 else 0.85) * s, c("tree_c"), 12, 7)
		return
	if is_b():
		match kind:
			0:
				kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 1.8 * s, 0), 0.2 * s, 0.15 * s, 5, trunk, true, false)
				kit.sphere(p + Vector3(0, 3.1 * s, 0), 1.7 * s, c("tree_b"), 7, 5, false)
			1:
				kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 1.0 * s, 0), 0.2 * s, 0.15 * s, 5, trunk, true, false)
				for j: int in 3:
					var y: float = (0.9 + float(j) * 1.3) * s
					var r: float = (1.7 - float(j) * 0.45) * s
					kit.cyl(p + Vector3(0, y, 0), p + Vector3(0, y + 1.9 * s, 0), r, 0.0, 6, c("tree_c"), true, false)
			_:
				kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 1.4 * s, 0), 0.16 * s, 0.12 * s, 5, trunk, true, false)
				kit.sphere(p + Vector3(0, 3.6 * s, 0), 1.0 * s, c("tree_a"), 7, 6, false, Vector3(1, 2.4, 1))
		return
	# Miniature: irregular shapes with a dark base and a lighter crown.
	match kind:
		0:
			kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 2.6 * s, 0), 0.16 * s, 0.08 * s, 6, trunk)
			var st: int = kit.size()
			for off: Vector3 in [Vector3(0, 3.3, 0), Vector3(0.8, 2.8, 0.3), Vector3(-0.6, 2.9, -0.5), Vector3(0.1, 2.6, 0.8), Vector3(-0.2, 4.0, 0.1)]:
				kit.sphere(p + off * s, 1.05 * s, c("tree_b"), 7, 5, false)
			kit.jitter_from(st, 0.22 * s, int(p.x * 13.0 + p.z))
			kit.grade_from(st, p.y + 1.8 * s, p.y + 5.0 * s, c("tree_b").darkened(0.35), c("tree_b").lerp(c("grass_hi"), 0.35 + hue))
		1:
			kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 1.2 * s, 0), 0.15 * s, 0.1 * s, 6, trunk)
			var st: int = kit.size()
			for j: int in 5:
				var y: float = (0.8 + float(j) * 0.95) * s
				var r: float = (1.6 - float(j) * 0.3) * s
				kit.cyl(p + Vector3(0, y, 0), p + Vector3(0, y + 1.5 * s, 0), r, 0.05, 9, c("tree_a"), true, false)
			kit.jitter_from(st, 0.14 * s, int(p.x * 7.0 + p.z * 3.0))
			kit.grade_from(st, p.y + 0.8 * s, p.y + 6.0 * s, c("tree_a").darkened(0.35), c("tree_a").lightened(0.15))
		_:
			kit.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 4.2 * s, 0), 0.11 * s, 0.05 * s, 6, Color(0.82, 0.8, 0.76))
			var st: int = kit.size()
			for off: Vector3 in [Vector3(0, 4.3, 0), Vector3(0.55, 3.4, 0.2), Vector3(-0.5, 3.7, -0.3), Vector3(0.1, 3.0, -0.5)]:
				kit.sphere(p + off * s, 0.75 * s, c("tree_c"), 7, 5, false, Vector3(1, 1.3, 1))
			kit.jitter_from(st, 0.18 * s, int(p.z * 11.0 + p.x))
			kit.grade_from(st, p.y + 2.4 * s, p.y + 5.2 * s, c("tree_c").darkened(0.3), c("tree_c").lightened(0.12))


func _bush(p: Vector3, s: float) -> void:
	var kit: Kit = k("plants")
	var col: Color = c("bush") if rng.randf() < 0.6 else c("bush2")
	if is_a():
		for off: Vector3 in [Vector3(0, 0.45, 0), Vector3(0.55, 0.3, 0.2), Vector3(-0.45, 0.32, -0.25)]:
			kit.sphere(p + off * s, (0.62 if off.x == 0.0 else 0.45) * s, col, 10, 6)
		if rng.randf() < 0.5:
			var fl: PackedColorArray = Styles.lin_list(style, "flower")
			for j: int in 3:
				var a: float = rng.randf() * TAU
				kit.sphere(p + Vector3(cos(a) * 0.45, 0.85, sin(a) * 0.45) * s, 0.13 * s, fl[j % fl.size()], 6, 4)
	elif is_b():
		kit.sphere(p + Vector3(0, 0.2, 0), 0.75 * s, col, 7, 4, false, Vector3(1.2, 0.8, 1.0))
	else:
		var st: int = kit.size()
		for off: Vector3 in [Vector3(0, 0.4, 0), Vector3(0.5, 0.28, 0.2), Vector3(-0.4, 0.3, -0.25)]:
			kit.sphere(p + off * s, 0.5 * s, col, 6, 4, false)
		kit.jitter_from(st, 0.12 * s, int(p.x * 5.0 + p.z * 17.0))
		kit.grade_from(st, p.y, p.y + 1.0 * s, col.darkened(0.35), col.lightened(0.1))
		if rng.randf() < 0.5:
			var fl: PackedColorArray = Styles.lin_list(style, "flower")
			for j: int in 5:
				var a: float = rng.randf() * TAU
				kit.sphere(p + Vector3(cos(a) * 0.5, 0.7 + rng.randf() * 0.15, sin(a) * 0.5) * s, 0.07, fl[j % fl.size()], 5, 3, false)


# Guests --------------------------------------------------------------------------

func _add_guest(xf: Transform3D, scale: float) -> void:
	var gs: float = float(style["guest_scale"]) * scale
	var basis: Basis = xf.basis.orthonormalized() * Basis.from_scale(Vector3(gs, gs, gs))
	guest_xf.append(Transform3D(basis, xf.origin))
	var data: Color = Color(
		float(rng.randi_range(0, 11)),
		float(rng.randi_range(0, 7)),
		float(rng.randi_range(0, 3)),
		float(rng.randi_range(0, 5)))
	guest_data.append(data)


func _standing(p: Vector3, facing: float, child: bool = false) -> void:
	var s: float = 0.72 if child else rng.randf_range(0.94, 1.06)
	_add_guest(Transform3D(Basis(Vector3.UP, facing), p), s)


func _guests() -> void:
	# The queue, front to back.
	var line: PackedVector3Array = PackedVector3Array([
		Vector3(42, 0, 57.2), Vector3(42, 0, 58), Vector3(50.6, 0, 58), Vector3(50.6, 0, 62),
		Vector3(41.4, 0, 62), Vector3(41.4, 0, 66), Vector3(50, 0, 66), Vector3(50, 0, 69)])
	var d: float = 0.0
	var spacing: float = 0.9
	var count: int = 0
	var seg: int = 0
	var seg_d: float = 0.0
	while seg < line.size() - 1 and count < 30:
		var a: Vector3 = line[seg]
		var b: Vector3 = line[seg + 1]
		var length: float = a.distance_to(b)
		if seg_d > length:
			seg_d -= length
			seg += 1
			continue
		var p: Vector3 = a.lerp(b, seg_d / length)
		var dir: Vector3 = (a - b).normalized()
		var facing: float = atan2(dir.x, dir.z)
		var jitter: Vector3 = Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
		_standing(Vector3(p.x, _top, p.z) + jitter, facing + rng.randf_range(-0.4, 0.4), rng.randf() < 0.18)
		count += 1
		seg_d += spacing + rng.randf_range(-0.1, 0.25)
		d += spacing
	# Waiting on the platform.
	for x: float in [44.6, 46.3, 47.1, 49.4, 50.2, 52.6]:
		_standing(Vector3(x, 0.62, 52.6 + rng.randf_range(0.0, 0.6)), PI + rng.randf_range(-0.3, 0.3))
	# At the stall.
	_standing(Vector3(37.2, _top, 69.0), PI)
	_standing(Vector3(38.7, _top, 68.9), PI + 0.1)
	_standing(Vector3(38.0, _top, 70.0), PI, true)
	# Watching the carousel.
	for x: float in [62.5, 63.4, 69.5]:
		_standing(Vector3(x, _top, 71.3), rng.randf_range(-0.3, 0.3))
	# Walking on the paths, often in small groups.
	var placed: Array[Vector3] = guest_positions()
	var tiles: Array[Vector2i] = []
	for t: Vector2i in path_tiles:
		if path_tiles[t] == 1:
			tiles.append(t)
	var walkers: int = 0
	var tries: int = 0
	while walkers < 42 and tries < 2000:
		tries += 1
		var t: Vector2i = tiles[rng.randi_range(0, tiles.size() - 1)]
		var p: Vector3 = Vector3(float(t.x) * TILE + rng.randf_range(0.7, TILE - 0.7), _top, float(t.y) * TILE + rng.randf_range(0.7, TILE - 0.7))
		var ok: bool = true
		for q: Vector3 in placed:
			if Vector2(q.x - p.x, q.z - p.z).length() < 1.1:
				ok = false
				break
		for q: Vector3 in lamp_spots:
			if Vector2(q.x - p.x, q.z - p.z).length() < 0.8:
				ok = false
		if not ok:
			continue
		var along_x: bool = path_tiles.has(t + Vector2i(1, 0)) or path_tiles.has(t + Vector2i(-1, 0))
		var facing: float = (PI * 0.5 if along_x else 0.0) + (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.35, 0.35)
		var group: int = 1 if rng.randf() < 0.5 else rng.randi_range(2, 3)
		for j: int in group:
			var side: Vector3 = Vector3(cos(facing), 0, -sin(facing)) * 0.55 * float(j)
			var gp: Vector3 = p + side
			var gt: Vector2i = Vector2i(int(floor(gp.x / TILE)), int(floor(gp.z / TILE)))
			if path_tiles.get(gt, 0) != 1:
				continue
			_standing(gp, facing, j > 0 and rng.randf() < 0.4)
			placed.append(gp)
			walkers += 1
	stats["guests"] = guest_xf.size()


func guest_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for xf: Transform3D in guest_xf:
		out.append(xf.origin)
	return out


## The guest figure. Vertex colors mark the part: red shirt, green trousers,
## blue skin, black hair. The guest shader swaps in each guest's own colors.
func guest_mesh() -> ArrayMesh:
	var kit: Kit = Kit.new()
	var shirt: Color = Color(1, 0, 0)
	var legs: Color = Color(0, 1, 0)
	var skin: Color = Color(0, 0, 1)
	var hair: Color = Color(0, 0, 0)
	if is_a():
		# A peg figure: round body, round head, a little cap of hair.
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.23, 0.08), Vector2(0.22, 0.55)]), 8, legs)
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.22, 0.55), Vector2(0.27, 0.68), Vector2(0.27, 0.98), Vector2(0.2, 1.12), Vector2(0.0, 1.16)]), 8, shirt)
		kit.sphere(Vector3(0, 1.38, 0), 0.23, skin, 8, 5)
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0, 1.38, 0)), PackedVector2Array([Vector2(0.245, 0.02), Vector2(0.2, 0.15), Vector2(0.1, 0.23), Vector2(0, 0.25)]), 8, hair)
	elif is_b():
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.36, 0)), Vector3(0.17, 0.36, 0.11), legs)
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.22, 0.7), Vector2(0.27, 1.2), Vector2(0.0, 1.22)]), 4, shirt, false, PI * 0.25)
		kit.sphere(Vector3(0, 1.43, 0), 0.19, skin, 6, 4, false)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 1.58, 0.02)), Vector3(0.17, 0.06, 0.16), hair)
	else:
		for s: float in [-0.08, 0.08]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(s, 0.42, 0)), Vector3(0.065, 0.42, 0.07), legs)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0, 1.1, 0)), Vector3(0.18, 0.28, 0.1), shirt, 0.04, 1)
		for s: float in [-0.23, 0.23]:
			kit.box(Transform3D(Basis(Vector3.FORWARD, s * 0.25), Vector3(s, 1.05, 0)), Vector3(0.045, 0.3, 0.05), shirt)
		kit.sphere(Vector3(0, 1.52, 0), 0.12, skin, 8, 5)
		kit.sphere(Vector3(0, 1.57, 0.01), 0.125, hair, 8, 3, true, Vector3(1, 0.7, 1))
	stats["guest_tris"] = kit.tri_count()
	return kit.build(bool(style["outline"]))


# Scene ---------------------------------------------------------------------------

func _finish() -> void:
	var tri_total: int = 0
	var instances: int = 0
	var outlined_tris: int = 0
	for key: String in batches:
		var kit: Kit = batches[key]
		if kit.tri_count() == 0:
			continue
		var kind: String = key.get_slice("/", 1)
		var outline: bool = bool(style["outline"]) and kind == "solid"
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = key.replace("/", "_")
		mi.mesh = kit.build(outline)
		mi.material_override = mats[kind]
		if kind == "water" or kind == "pool":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		tri_total += kit.tri_count()
		if outline:
			outlined_tris += kit.tri_count()
		instances += 1
	# Light pools on the ground, seen only at dusk.
	var pools: Kit = Kit.new()
	var pool_col: Color = c("pool")
	for p: Vector3 in lamp_spots:
		var r: float = 4.2 if not is_b() else 3.4
		if p.distance_to(CAROUSEL) < 1.0:
			r = 6.5
		pools.pool(p, r, pool_col, 24)
	var pmi: MeshInstance3D = MeshInstance3D.new()
	pmi.name = "pools"
	pmi.mesh = pools.build(false)
	pmi.material_override = mats["pool"]
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pmi)
	tri_total += pools.tri_count()
	# Guests.
	var gm: ArrayMesh = guest_mesh()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = gm
	mm.instance_count = guest_xf.size()
	for i: int in guest_xf.size():
		mm.set_instance_transform(i, guest_xf[i])
		mm.set_instance_custom_data(i, guest_data[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "guests"
	mmi.multimesh = mm
	mmi.material_override = mats["guest"]
	root.add_child(mmi)
	# Halos round the lamp heads.
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1, 1)
	var hm: MultiMesh = MultiMesh.new()
	hm.transform_format = MultiMesh.TRANSFORM_3D
	hm.mesh = quad
	hm.instance_count = halos.size()
	for i: int in halos.size():
		var h: Vector4 = halos[i]
		hm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(h.w, h.w, h.w)), Vector3(h.x, h.y, h.z)))
	var hmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	hmi.name = "halos"
	hmi.multimesh = hm
	hmi.material_override = mats["halo"]
	hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hmi)
	stats["static_tris"] = tri_total
	stats["outlined_tris"] = outlined_tris
	stats["mesh_instances"] = instances + 3
	stats["guest_total_tris"] = int(stats["guest_tris"]) * guest_xf.size()
	stats["halos"] = halos.size()
	stats["track_m"] = snappedf(track.length(), 0.1)
