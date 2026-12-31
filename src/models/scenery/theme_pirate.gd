# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Pirate cove set: sea teal, dark ship wood, sail cream with red, brass gold
## and sand. Walls are 3.0 tall, roofs sit on y = 3.0.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const WOOD_D: String = "#6A3F2A"
const WOOD_M: String = "#8A5636"
const WOOD_L: String = "#A8714A"
const SEA: String = "#1FA9B8"
const IRON: String = "#46557A"
const SAND: String = "#F2D9A0"
const SAIL: String = "#FFF3D9"


static func build(id: String, _style: ModelStyle, params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var posts: bool = bool(params.get("posts", true))
	match id:
		"pirate_wall_hull":
			_wall_hull(kit)
		"pirate_wall_harbor":
			_wall_harbor(kit)
		"pirate_roof_thatch":
			_roof_thatch(kit, posts)
		"pirate_roof_sail":
			_roof_sail(kit, posts)
		"pirate_anchor":
			_anchor(kit)
		"pirate_cannon":
			_cannon(kit)
		"pirate_chest":
			_chest(kit)
		"pirate_shipwreck":
			_shipwreck(kit)
		"pirate_palm":
			_palm(kit, 0.0)
		"pirate_palm_lean":
			_palm(kit, 1.0)
		"pirate_wall_door":
			_wall_door(kit)
		"pirate_wall_window":
			_wall_window(kit)
		"pirate_edge_rail":
			_edge_rail(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _wall_hull(kit: MeshKit) -> void:
	var tones: Array[Color] = [K.mt(WOOD_M), K.mt(WOOD_D), K.mt(WOOD_L)]
	for i: int in 8:
		var y0: float = 0.34 * float(i)
		K.sb(kit, Vector3(-2.0, y0 + 0.01, -0.18), Vector3(2.0, y0 + 0.33, 0.18), tones[i % 3])
	# A teal stripe and a gold rail.
	K.sb(kit, Vector3(-2.0, 1.02, 0.18), Vector3(2.0, 1.2, 0.2), K.gl(SEA))
	K.sb(kit, Vector3(-2.0, 1.02, -0.2), Vector3(2.0, 1.2, -0.18), K.gl(SEA))
	kit.block(Vector3(-2.0, 2.72, -0.26), Vector3(2.0, 2.9, 0.26), K.gl(WOOD_D), 0.03)
	K.sb(kit, Vector3(-2.0, 2.9, -0.06), Vector3(2.0, 3.0, 0.06), K.me("gold"))
	for x: float in [-1.9, -0.65, 0.65, 1.9]:
		K.sb(kit, Vector3(x - 0.07, 0.0, 0.18), Vector3(x + 0.07, 2.72, 0.24), K.mt(WOOD_D))
	# Portholes with brass rims.
	for px: float in [-1.28, 0.0, 1.28]:
		kit.cylinder(Vector3(px, 1.85, 0.18), Vector3(px, 1.85, 0.27), 0.3, 0.3, 10, K.gw("#FFD98A"), true, true)
		K.torus(kit, Vector3(px, 1.85, 0.27), 0.3, 0.06, K.me("gold"), Vector3.BACK, 10, 4)
		kit.cylinder(Vector3(px, 1.85, -0.18), Vector3(px, 1.85, -0.27), 0.3, 0.3, 10, K.gw("#FFD98A"), true, true)
		K.torus(kit, Vector3(px, 1.85, -0.27), 0.3, 0.06, K.me("gold"), Vector3.BACK, 10, 4)
	K.wall_posts(kit, 0.3, K.mt(WOOD_D))


static func _wall_harbor(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.3), Vector3(2.0, 2.7, 0.3), K.mt("#8EA3BE"), 0.05)
	var blocks: Array[Color] = [K.mt("#A9BAD0"), K.mt("#97ACC6"), K.mt("#B8C6DA"), K.mt("#8398B4")]
	K.bricks(kit, -2.0, 2.0, 0.0, 2.7, 0.305, true, 0.8, 0.45, 0.05, blocks)
	K.bricks(kit, -2.0, 2.0, 0.0, 2.7, -0.305, false, 0.8, 0.45, 0.05, blocks)
	kit.block(Vector3(-2.05, 2.7, -0.38), Vector3(2.05, 3.0, 0.38), K.mt("#D5DEEA"), 0.06)
	# Moss and barnacles at the foot, a mooring post and a rope coil.
	for i: int in 5:
		K.blob(kit, Vector3(-1.6 + 0.8 * float(i), 0.12, 0.3), 0.28, K.mt("#4FB387"), 5 + i, Vector3(1.4, 0.5, 0.8), 6, 4, 0.1, -0.2, 0.1)
	kit.cylinder(Vector3(1.4, 3.0, 0.0), Vector3(1.4, 3.5, 0.0), 0.2, 0.17, 8, K.gl("navy"), true, true)
	kit.sphere(Vector3(1.4, 3.55, 0.0), 0.24, K.gl("navy"), 8, 5, true, Vector3(1.0, 0.7, 1.0))
	K.torus(kit, Vector3(1.4, 3.15, 0.0), 0.21, 0.05, K.mt("#E0C48A"), Vector3.UP, 10, 4)
	K.torus(kit, Vector3(1.4, 3.27, 0.0), 0.21, 0.05, K.mt("#E0C48A"), Vector3.UP, 10, 4)
	for j: int in 3:
		K.torus(kit, Vector3(-1.1, 3.08 + 0.08 * float(j), 0.0), 0.28 - 0.04 * float(j), 0.05, K.mt("#E0C48A"), Vector3.UP, 10, 4)
	K.wall_posts(kit, 0.35, K.mt(WOOD_D))


## A lean-to of golden thatch that rises toward the back, with a shaggy edge.
static func _roof_thatch(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("trunk_dark"), K.me("gold"))
	var cols: Array[Color] = [K.mt("#F0CF7A"), K.mt("#E0B55A"), K.mt("#F7DE96"), K.mt("#D9A84A")]
	var hx: float = 2.2
	var zf: float = 2.2
	var zb: float = -2.2
	var yf: float = 3.0
	var yb: float = 4.5
	var slope_from: int = kit.cols.size()
	K.grid_quad(kit, Vector3(-hx, yf, zf), Vector3(hx, yf, zf), Vector3(hx, yb, zb), Vector3(-hx, yb, zb), 6, 10, cols, Vector3(0.0, 1.0, 0.5), true, 0.01)
	K.underlay(kit, Vector3(-hx, yf, zf), Vector3(hx, yf, zf), Vector3(hx, yb, zb), Vector3(-hx, yb, zb), K.mt("#B88A3A"), Vector3(0.0, 1.0, 0.5))
	kit.quad_flat(Vector3(-hx, yf, zf), Vector3(hx, yf, zf), Vector3(hx, yb, zb), Vector3(-hx, yb, zb), K.mt("#8A5636"), Vector3.DOWN)
	kit.tri_flat(Vector3(-hx, yf, zf), Vector3(-hx, yf, zb), Vector3(-hx, yb, zb), K.mt("#D9A84A"), Vector3.LEFT)
	kit.tri_flat(Vector3(hx, yf, zf), Vector3(hx, yf, zb), Vector3(hx, yb, zb), K.mt("#D9A84A"), Vector3.RIGHT)
	kit.tri_flat(Vector3(-hx, yf, zf), Vector3(-hx, yf, zb), Vector3(-hx, yb, zb), K.mt("#8A5636"), Vector3.RIGHT)
	kit.tri_flat(Vector3(hx, yf, zf), Vector3(hx, yf, zb), Vector3(hx, yb, zb), K.mt("#8A5636"), Vector3.LEFT)
	for i: int in 20:
		var x: float = -hx + 0.22 * float(i)
		var len: float = 0.3 + 0.12 * float((i * 7) % 3)
		kit.tri_flat(Vector3(x, yf + 0.02, zf), Vector3(x + 0.22, yf + 0.02, zf), Vector3(x + 0.11, yf - len, zf + 0.1), cols[i % cols.size()], Vector3(0.0, -0.3, 1.0))
		kit.tri_flat(Vector3(x, yf + 0.02, zf), Vector3(x + 0.22, yf + 0.02, zf), Vector3(x + 0.11, yf - len, zf + 0.1), K.mt("#8A5636"), Vector3(0.0, 0.3, -1.0))
	# The thatch, its sides and its shaggy edge take a player color.
	K.paint_shades(kit, slope_from, cols)
	kit.cylinder(Vector3(-hx, yb + 0.05, zb), Vector3(hx, yb + 0.05, zb), 0.14, 0.14, 6, K.mt("#B88A4A"), true, true)
	for px: float in [-2.0, 2.0]:
		kit.sphere(Vector3(px, yb + 0.15, zb), 0.13, K.me("gold"), 6, 4, true)
	if not posts:
		K.roof_fit(kit, K.mt("trunk_dark"))


## A sail pitched like a tent around a short mast, with a flag on top.
static func _roof_sail(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("trunk_dark"), K.me("gold"))
	var h: float = 2.15
	var y0: float = 3.0
	var apex: Vector3 = Vector3(0.0, 4.7, 0.0)
	var corners: Array[Vector3] = [Vector3(-h, y0, h), Vector3(h, y0, h), Vector3(h, y0, -h), Vector3(-h, y0, -h)]
	for i: int in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var out: Vector3 = ((a + b) * 0.5 - Vector3(0.0, y0, 0.0)).normalized()
		for s: int in 4:
			var cc: Color = K.mt(SAIL) if (s + i) % 2 == 0 else K.mt("#F0535A")
			var u0: float = float(s) / 4.0
			var u1: float = float(s + 1) / 4.0
			for r: int in 3:
				var v0: float = float(r) / 3.0
				var v1: float = float(r + 1) / 3.0
				var p00: Vector3 = _sail_pt(a, b, apex, out, u0, v0)
				var p10: Vector3 = _sail_pt(a, b, apex, out, u1, v0)
				var p11: Vector3 = _sail_pt(a, b, apex, out, u1, v1)
				var p01: Vector3 = _sail_pt(a, b, apex, out, u0, v1)
				kit.quad_flat(p00, p10, p11, p01, cc, out + Vector3.UP * 0.7)
	kit.cylinder(Vector3(0.0, 4.5, 0.0), Vector3(0.0, 5.6, 0.0), 0.08, 0.06, 6, K.mt(WOOD_D), true, true)
	kit.cylinder(Vector3(-0.0, 5.3, -0.7), Vector3(0.0, 5.3, 0.7), 0.05, 0.05, 5, K.mt(WOOD_D), true, true)
	K.cloth(kit, Vector3(0.0, 5.55, 0.0), Vector3(0.0, 5.55, -0.8), 0.4, K.mt("#22305C"), 0.04, true)
	kit.sphere(Vector3(0.0, 5.65, 0.0), 0.1, K.me("gold"), 6, 4, true)
	if not posts:
		K.roof_fit(kit, K.mt("trunk_dark"))


static func _sail_pt(a: Vector3, b: Vector3, apex: Vector3, out: Vector3, u: float, v: float) -> Vector3:
	var base: Vector3 = a.lerp(b, u)
	var p: Vector3 = base.lerp(apex, v)
	return p + out * (0.22 * sin(PI * u) * sin(PI * minf(v * 0.9 + 0.05, 1.0)))


static func _anchor(kit: MeshKit) -> void:
	var iron: Color = K.me(IRON)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.9, 0.15), Vector2(0.0, 0.3)]), 10, K.mt(SAND), true)
	var st: int = kit.size()
	kit.cylinder(Vector3(0.0, 0.2, 0.0), Vector3(0.0, 2.3, 0.0), 0.09, 0.08, 6, iron, true, true)
	kit.cylinder(Vector3(-0.5, 1.95, 0.0), Vector3(0.5, 1.95, 0.0), 0.06, 0.06, 5, iron, true, true)
	kit.sphere(Vector3(-0.52, 1.95, 0.0), 0.09, iron, 6, 4, true)
	kit.sphere(Vector3(0.52, 1.95, 0.0), 0.09, iron, 6, 4, true)
	K.torus(kit, Vector3(0.0, 2.45, 0.0), 0.17, 0.045, iron, Vector3.BACK, 10, 4)
	var arc: PackedVector3Array = PackedVector3Array()
	for i: int in 8:
		var a: float = deg_to_rad(-160.0 + 140.0 * float(i) / 7.0)
		arc.append(Vector3(cos(a) * 0.62, 0.95 + sin(a) * 0.62 + 0.2, 0.0))
	K.path_tube(kit, arc, 0.09, 0.09, iron, 6)
	for e: float in [-1.0, 1.0]:
		var tip: Vector3 = arc[0] if e < 0.0 else arc[7]
		kit.cylinder(tip + Vector3(e * 0.05, 0.1, 0.0), tip + Vector3(e * 0.22, 0.3, 0.0), 0.15, 0.0, 4, iron, true, false)
	# Tilt the whole anchor a little so it looks half buried.
	kit.transform_from(st, Transform3D(Basis(Vector3.BACK, 0.18), Vector3.ZERO))
	for y: float in [0.8, 1.0, 1.2]:
		K.torus(kit, Vector3(0.0, y, 0.0) + Vector3(0.0, 0.0, 0.0), 0.11, 0.045, K.mt("#E0C48A"), Vector3.UP, 8, 4)
	K.torus(kit, Vector3(0.65, 0.15, 0.55), 0.3, 0.07, K.mt("#E0C48A"), Vector3.UP, 10, 4)
	K.torus(kit, Vector3(0.65, 0.25, 0.55), 0.24, 0.07, K.mt("#E0C48A"), Vector3.UP, 10, 4)


static func _cannon(kit: MeshKit) -> void:
	var wood: Color = K.mt(WOOD_M)
	# Carriage: two cheeks and a bed.
	for sx: float in [-0.38, 0.38]:
		K.sb(kit, Vector3(sx - 0.08, 0.3, -0.8), Vector3(sx + 0.08, 0.75, 0.8), wood)
	K.sb(kit, Vector3(-0.38, 0.3, 0.2), Vector3(0.38, 0.4, 0.5), K.mt(WOOD_D))
	K.sb(kit, Vector3(-0.38, 0.3, -0.7), Vector3(0.38, 0.45, -0.55), K.mt(WOOD_D))
	for sx2: float in [-0.55, 0.55]:
		var st: int = kit.size()
		K.wheel(kit, Vector3.ZERO, 0.38, 0.12, K.mt(WOOD_L), K.me("gold"), 6)
		kit.transform_from(st, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx2, 0.38, 0.1)))
	# Barrel tilted up toward the front.
	var bs: int = kit.size()
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.25), Vector2(0.14, -0.2), Vector2(0.3, 0.0), Vector2(0.28, 0.4), Vector2(0.22, 1.2), Vector2(0.2, 1.55), Vector2(0.27, 1.6), Vector2(0.27, 1.72), Vector2(0.2, 1.74), Vector2(0.0, 1.74)]), 10, K.me(IRON), true)
	for y: float in [0.45, 1.1]:
		K.torus(kit, Vector3(0.0, y, 0.0), 0.27 - (y - 0.45) * 0.08, 0.035, K.me("gold"), Vector3.UP, 10, 4)
	kit.transform_from(bs, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(70.0)), Vector3(0.0, 0.85, -0.55)))
	# Cannonballs.
	for p: Vector3 in [Vector3(-0.8, 0.15, 0.9), Vector3(-0.55, 0.15, 0.95), Vector3(-0.68, 0.15, 0.7), Vector3(-0.68, 0.38, 0.85)]:
		kit.sphere(p, 0.15, K.me("#2B3558"), 7, 5, true)


static func _chest(kit: MeshKit) -> void:
	kit.block(Vector3(-0.85, 0.0, -0.55), Vector3(0.85, 0.7, 0.55), K.mt(WOOD_M), 0.05)
	for x: float in [-0.6, 0.6]:
		K.sb(kit, Vector3(x - 0.07, -0.01, -0.57), Vector3(x + 0.07, 0.72, 0.57), K.me("gold"))
	K.sb(kit, Vector3(-0.87, 0.3, -0.57), Vector3(0.87, 0.4, 0.57), K.me("gold"))
	# Open lid, tilted back, made from a half round prism.
	var outline: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		var a: float = PI * float(i) / 8.0
		outline.append(Vector2(cos(a) * 0.55, sin(a) * 0.5))
	var shape: Basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
	var lid: Transform3D = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-110.0)), Vector3(0.0, 0.7, -0.55)) * Transform3D(shape, Vector3(0.0, 0.0, 0.55))
	kit.extrude(outline, -0.85, 0.85, K.mt(WOOD_L), lid)
	# Gold heap.
	for k: int in 18:
		var a2: float = float(k) * 2.4
		var rr: float = 0.5 * sqrt(float(k) / 18.0)
		var y: float = 0.72 + 0.28 * (1.0 - rr / 0.5)
		kit.sphere(Vector3(cos(a2) * rr * 1.5, y + 0.03 * float(k % 3), sin(a2) * rr * 0.9), 0.15, K.me("gold"), 6, 3, true, Vector3(1.0, 0.55, 1.0))
	# Gems and a pearl string spilling out the front.
	kit.sphere(Vector3(0.35, 1.05, 0.2), 0.09, K.gw("hot_pink"), 5, 2, true)
	kit.sphere(Vector3(-0.3, 1.05, 0.0), 0.09, K.gw("mint"), 5, 2, true)
	kit.sphere(Vector3(0.0, 1.12, -0.2), 0.09, K.gw("sky"), 5, 2, true)
	for j: int in 6:
		kit.sphere(Vector3(-0.4 + 0.18 * float(j), 0.1 + 0.1 * float(j % 2), 0.7 + 0.1 * float(j % 3)), 0.07, K.gl("warm_white"), 5, 3, true)
	for j2: int in 5:
		kit.sphere(Vector3(0.5 + 0.2 * float(j2), 0.06, 0.65 + 0.15 * float(j2 % 2)), 0.09, K.me("gold"), 6, 3, true, Vector3(1.0, 0.5, 1.0))


static func _shipwreck(kit: MeshKit) -> void:
	var hull: int = kit.size()
	var rows: int = 3
	var stations: int = 8
	var sides: Array[float] = [1.0, -1.0]
	var top_y: float = 2.6
	for sgn: float in sides:
		for j: int in rows:
			for k: int in stations - 1:
				var p00: Vector3 = _hull_pt(sgn, k, j, rows, stations, top_y)
				var p10: Vector3 = _hull_pt(sgn, k + 1, j, rows, stations, top_y)
				var p11: Vector3 = _hull_pt(sgn, k + 1, j + 1, rows, stations, top_y)
				var p01: Vector3 = _hull_pt(sgn, k, j + 1, rows, stations, top_y)
				var tone: Color = K.mt(WOOD_M) if (j + k) % 2 == 0 else K.mt(WOOD_L)
				if j == 1:
					tone = K.mt(WOOD_D) if k % 2 == 0 else K.mt(WOOD_M)
				kit.quad_flat(p00, p10, p11, p01, tone, Vector3(sgn, 0.2, 0.0))
				kit.quad_flat(p00, p10, p11, p01, K.sh(K.mt(WOOD_D), -0.1), Vector3(-sgn, -0.2, 0.0))
	# Deck planks.
	for k2: int in stations - 1:
		var za: Vector3 = _hull_pt(1.0, k2, 1, rows, stations, top_y)
		var zb: Vector3 = _hull_pt(1.0, k2 + 1, 1, rows, stations, top_y)
		var ya: Vector3 = _hull_pt(-1.0, k2, 1, rows, stations, top_y)
		var yb: Vector3 = _hull_pt(-1.0, k2 + 1, 1, rows, stations, top_y)
		kit.quad_flat(za, zb, yb, ya, K.mt(WOOD_L) if k2 % 2 == 0 else K.mt(WOOD_M), Vector3.UP)
	# Gold rail and bare ribs at the broken stern.
	for sgn2: float in sides:
		for k3: int in stations - 1:
			var ra: Vector3 = _hull_pt(sgn2, k3, rows, rows, stations, top_y)
			var rb: Vector3 = _hull_pt(sgn2, k3 + 1, rows, rows, stations, top_y)
			kit.cylinder(ra, rb, 0.09, 0.09, 5, K.me("gold") if k3 < 3 else K.mt(WOOD_D), false, true)
		for z: float in [-1.4, -2.2, -3.0]:
			var kk: int = clampi(int((3.4 - z) / (6.4 / 7.0)), 0, stations - 1)
			var base: Vector3 = _hull_pt(sgn2, kk, 0, rows, stations, top_y)
			var topp: Vector3 = _hull_pt(sgn2, kk, rows, rows, stations, top_y)
			K.beam(kit, base, topp + Vector3(sgn2 * 0.1, 0.9, 0.0), 0.1, K.mt(WOOD_D))
	# Mast with a torn sail.
	kit.cylinder(Vector3(0.0, 0.9, 0.6), Vector3(0.1, 6.0, 0.2), 0.2, 0.14, 7, K.mt(WOOD_D), true, true)
	K.beam(kit, Vector3(-1.6, 5.0, 0.28), Vector3(1.7, 5.15, 0.2), 0.08, K.mt(WOOD_D))
	K.cloth(kit, Vector3(-1.5, 4.95, 0.3), Vector3(1.6, 5.1, 0.25), 1.9, K.mt(SAIL), 0.18, true)
	K.cloth(kit, Vector3(-0.4, 4.9, 0.32), Vector3(0.6, 4.95, 0.3), 1.9, K.mt("#F0535A"), 0.1, true)
	kit.cylinder(Vector3(0.1, 5.9, 0.2), Vector3(-1.8, 2.1, 1.3), 0.03, 0.03, 4, K.mt("#E0C48A"), false, true)
	kit.cylinder(Vector3(0.1, 5.9, 0.2), Vector3(1.8, 2.4, 1.0), 0.03, 0.03, 4, K.mt("#E0C48A"), false, true)
	# A carved swan neck for a figurehead.
	var neck: PackedVector3Array = PackedVector3Array([Vector3(0.0, 2.1, 3.2), Vector3(0.0, 2.6, 3.7), Vector3(0.0, 3.3, 3.8), Vector3(0.0, 3.8, 3.5)])
	K.path_tube(kit, neck, 0.17, 0.1, K.me("gold"), 6)
	kit.sphere(Vector3(0.0, 3.85, 3.4), 0.2, K.me("gold"), 8, 6, true)
	kit.cylinder(Vector3(0.0, 3.82, 3.5), Vector3(0.0, 3.75, 3.85), 0.07, 0.0, 5, K.gl("orange"), true, true)
	kit.transform_from(hull, Transform3D(Basis(Vector3.BACK, 0.1) * Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.05, 0.0)))
	# Sand drift, rocks and small things on the beach.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(3.8, 0.0), Vector2(3.3, 0.25), Vector2(2.0, 0.7), Vector2(0.0, 0.9)]), 14, K.mt(SAND), true)
	for p: Vector3 in [Vector3(2.9, 0.2, 2.6), Vector3(-3.0, 0.2, 2.2), Vector3(3.2, 0.2, -2.5)]:
		K.blob(kit, p, 0.55, K.mt("#9DA9C4"), int(p.x * 3.0 + 9.0), Vector3(1.2, 0.8, 1.0), 6, 4, 0.12, -0.3, 0.1)
	kit.sphere(Vector3(-2.2, 0.3, 3.2), 0.28, K.gl("coral"), 6, 4, true, Vector3(1.0, 0.5, 1.0))
	kit.sphere(Vector3(-1.9, 0.3, 3.5), 0.14, K.gl("coral"), 5, 3, true)


## A point on the hull: side sign, station k along the length, row j up.
static func _hull_pt(sgn: float, k: int, j: int, rows: int, stations: int, top_y: float) -> Vector3:
	var z: float = 3.4 - float(k) * (6.4 / float(stations - 1))
	var w: float = 2.0 * pow(clampf((3.4 - z) / 4.0, 0.0, 1.0), 0.6)
	var t: float = float(j) / float(rows)
	var y: float = 0.2 + t * (top_y + 0.6 * (z / 3.4))
	var x: float = w * (0.55 + 0.45 * t)
	return Vector3(sgn * x, y, z)


static func _palm(kit: MeshKit, lean: float) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in 9:
		var t: float = float(i) / 8.0
		pts.append(Vector3(lean * 1.1 * t * t - lean * 0.5, -0.1 + 4.3 * t, 0.15 * sin(t * 3.0)))
	for i2: int in [0, 2, 4, 6]:
		var r0: float = lerpf(0.3, 0.17, float(i2) / 8.0)
		var r1: float = lerpf(0.3, 0.17, float(i2 + 2) / 8.0)
		var c: Color = K.mt("#B58A5A") if i2 % 2 == 0 else K.mt("#9C7048")
		kit.cylinder(pts[i2], pts[i2 + 2], r0, r1, 6, c, false, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.3, 0.3), Vector2(0.28, 0.5)]), 6, K.mt("#9C7048"), true)
	var top: Vector3 = pts[8]
	var dark: Color = K.mt("#2E8B57")
	var light: Color = K.mt("#7ED957")
	for k: int in 9:
		var a: float = TAU * float(k) / 9.0 + 0.3 + lean * 0.4
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var long_leaf: float = 1.9 + 0.2 * float(k % 3)
		K.frond(kit, top, d, long_leaf, 0.42, 0.9, 1.8 + 0.2 * float(k % 2), dark if k % 2 == 0 else K.mt("#3FA34D"), light, 3)
	for k2: int in 2:
		var a2: float = float(k2) * 2.1
		kit.sphere(top + Vector3(cos(a2) * 0.22, -0.2, sin(a2) * 0.22), 0.16, K.mt("#7A4B2D"), 5, 3, true)


const WP = preload("res://src/models/scenery/wall_parts.gd")
const WARM: String = "#FFD98A"


## Hull planks of a ship wall (six courses, 0.4533 tall) from x0 to x1, courses c0 to c1.
static func _planks(kit: MeshKit, x0: float, x1: float, c0: int, c1: int) -> void:
	var tones: Array[Color] = [K.mt(WOOD_M), K.mt(WOOD_D), K.mt(WOOD_L)]
	for i: int in range(c0, c1):
		var y0: float = 0.4533 * float(i)
		K.sb(kit, Vector3(x0, y0 + 0.01, -0.18), Vector3(x1, y0 + 0.44, 0.18), tones[i % 3])


## The top of a ship wall: a dark wale and a gold rail along the whole length.
static func _wale(kit: MeshKit) -> void:
	K.sb(kit, Vector3(-2.0, 2.72, -0.26), Vector3(2.0, 2.9, 0.26), K.gl(WOOD_D))
	K.sb(kit, Vector3(-2.0, 2.9, -0.06), Vector3(2.0, 3.0, 0.06), K.me("gold"))


## A gangway hatch, 2.4 m wide: a ship's wheel over the opening, a hatch leaf
## ajar, a big lantern each side and a lit cabin behind. Open to the ground.
static func _wall_door(kit: MeshKit) -> void:
	_planks(kit, -2.0, -1.2, 0, 6)
	_planks(kit, 1.2, 2.0, 0, 6)
	_planks(kit, -1.2, 1.2, 5, 6)
	_wale(kit)
	for sx: float in [-1.2, 1.2]:
		K.sb(kit, Vector3(sx - 0.1, 0.0, -0.24), Vector3(sx + 0.1, 2.72, 0.24), K.mt(WOOD_D))
	# A ship's wheel over the opening, on both faces.
	for zs: float in [1.0, -1.0]:
		K.torus(kit, Vector3(0.0, 2.5, 0.27 * zs), 0.21, 0.04, K.me("gold"), Vector3.BACK, 8, 4)
		K.sb(kit, Vector3(-0.2, 2.47, 0.24 * zs - 0.02), Vector3(0.2, 2.53, 0.24 * zs + 0.02), K.me("gold"))
		K.sb(kit, Vector3(-0.03, 2.3, 0.24 * zs - 0.02), Vector3(0.03, 2.7, 0.24 * zs + 0.02), K.me("gold"))
	# A hatch leaf swung ajar on the right.
	var yaw: Basis = Basis(Vector3.UP, 0.4)
	kit.box(Transform3D(yaw, Vector3(1.2 - 0.5 * cos(0.4), 1.15, 0.2 + 0.5 * sin(0.4))), Vector3(0.5, 1.15, 0.04), K.mt(WOOD_L), 0.0)
	kit.box(Transform3D(yaw, Vector3(1.2 - 0.5 * cos(0.4), 1.15, 0.2 + 0.5 * sin(0.4))), Vector3(0.51, 0.05, 0.06), K.me("gold"), 0.0)
	for sd: float in [1.0, -1.0]:
		WP.lantern(kit, -1.6, 1.9, 0.24, sd, K.me("gold"), K.gw(WARM))
		WP.lantern(kit, 1.6, 1.9, 0.24, sd, K.me("gold"), K.gw(WARM))
	WP.door_light(kit, 1.1, 2.27, K.gw("#FFE49A"), true, 0.1)
	K.wall_posts(kit, 0.3, K.mt(WOOD_D))


## A stern cabin window: a wide brass framed pane with four bars, a sill and a
## lantern each side. The pane glows warm.
static func _wall_window(kit: MeshKit) -> void:
	_planks(kit, -2.0, -0.9, 0, 6)
	_planks(kit, 0.9, 2.0, 0, 6)
	_planks(kit, -0.9, 0.9, 0, 2)
	_planks(kit, -0.9, 0.9, 5, 6)
	_wale(kit)
	WP.lit_pane(kit, -0.9, 0.9, 0.9, 2.27, 0.1, K.gw(WARM), K.me("gold"), false)
	for i: int in 3:
		var x: float = -0.45 + 0.45 * float(i)
		K.sb(kit, Vector3(x - 0.03, 0.9, -0.14), Vector3(x + 0.03, 2.27, 0.14), K.me("gold"))
	K.sb(kit, Vector3(-0.9, 1.55, -0.14), Vector3(0.9, 1.61, 0.14), K.me("gold"))
	WP.frame(kit, -0.9, 0.9, 0.9, 2.27, 0.16, 0.09, K.me("gold"))
	for sd: float in [1.0, -1.0]:
		WP.lantern(kit, -1.45, 1.9, 0.18, sd, K.me("gold"), K.gw(WARM))
		WP.lantern(kit, 1.45, 1.9, 0.18, sd, K.me("gold"), K.gw(WARM))
	K.wall_posts(kit, 0.3, K.mt(WOOD_D))


## A top trim: a ship's rail with turned balusters, a gold cap rail, a ball on
## each end post and a glowing lantern on the middle.
static func _edge_rail(kit: MeshKit) -> void:
	K.sb(kit, Vector3(-2.0, 0.0, -0.16), Vector3(2.0, 0.12, 0.16), K.gl(WOOD_D))
	K.sb(kit, Vector3(-2.0, 0.8, -0.14), Vector3(2.0, 0.92, 0.14), K.me("gold"))
	for i: int in 9:
		var x: float = -1.7 + 0.425 * float(i)
		K.sb(kit, Vector3(x - 0.05, 0.12, -0.05), Vector3(x + 0.05, 0.8, 0.05), K.mt(WOOD_L))
	for sx: float in [-2.0, 2.0]:
		K.sb(kit, Vector3(sx - 0.1, 0.0, -0.1), Vector3(sx + 0.1, 0.9, 0.1), K.mt(WOOD_D))
		kit.sphere(Vector3(sx, 0.98, 0.0), 0.1, K.me("gold"), 5, 2, true)
	K.sb(kit, Vector3(-0.04, 0.92, -0.04), Vector3(0.04, 0.96, 0.04), K.me("gold"))
	kit.sphere(Vector3(0.0, 0.96, 0.0), 0.13, K.gw(WARM), 5, 2, true)
