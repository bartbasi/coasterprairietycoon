# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Western mining town set: sun baked sand and adobe, weathered planks, rusty
## tin, turquoise paint and a little gold. Walls are 3.0 tall, roofs sit on
## y = 3.0.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const SAND: String = "#EBC98F"
const ADOBE: String = "#E3A06A"
const ADOBE_D: String = "#C97F4E"
const BOARD_A: String = "#B07A4E"
const BOARD_B: String = "#8E5F3B"
const BOARD_C: String = "#C99565"
const RUST: String = "#C8603A"
const TURQ: String = "#2EC4B6"


static func build(id: String, _style: ModelStyle, params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var posts: bool = bool(params.get("posts", true))
	match id:
		"west_wall_plank":
			_wall_plank(kit)
		"west_wall_adobe":
			_wall_adobe(kit)
		"west_roof_tin":
			_roof_tin(kit, posts)
		"west_roof_shingle":
			_roof_shingle(kit, posts)
		"west_water_tower":
			_water_tower(kit)
		"west_store_front":
			_store_front(kit)
		"west_ore_cart":
			_ore_cart(kit)
		"west_barrels":
			_barrels(kit)
		"west_cactus":
			_cactus(kit)
		"west_dry_pine":
			_dry_pine(kit)
		"west_wall_door":
			_wall_door(kit)
		"west_wall_window_plank":
			_wall_window_plank(kit)
		"west_edge_false_front":
			_edge_false_front(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _wall_plank(kit: MeshKit) -> void:
	var tones: Array[Color] = [K.mt(BOARD_A), K.mt(BOARD_B), K.mt(BOARD_C)]
	for i: int in 8:
		var y0: float = 0.375 * float(i)
		var c: Color = tones[i % 3]
		var off: float = 0.02 * float((i * 5) % 3 - 1)
		K.sb(kit, Vector3(-2.0, y0 + 0.01, -0.12 + off), Vector3(2.0, y0 + 0.365, 0.12 + off), c)
	for x: float in [-1.7, 0.0, 1.7]:
		K.sb(kit, Vector3(x - 0.1, 0.0, 0.12), Vector3(x + 0.1, 3.0, 0.2), K.mt(BOARD_B))
		K.sb(kit, Vector3(x - 0.1, 0.0, -0.2), Vector3(x + 0.1, 3.0, -0.12), K.mt(BOARD_B))
	K.beam(kit, Vector3(-1.6, 0.2, 0.22), Vector3(-0.1, 2.8, 0.22), 0.09, K.mt(BOARD_C))
	K.beam(kit, Vector3(1.6, 0.2, 0.22), Vector3(0.1, 2.8, 0.22), 0.09, K.mt(BOARD_C))
	K.sb(kit, Vector3(-2.02, 0.0, -0.22), Vector3(-1.9, 3.0, 0.22), K.mt("#6E4429"))
	K.sb(kit, Vector3(1.9, 0.0, -0.22), Vector3(2.02, 3.0, 0.22), K.mt("#6E4429"))
	# A turquoise painted board with a gold nail row.
	K.sb(kit, Vector3(-1.5, 1.2, 0.22), Vector3(1.5, 1.7, 0.26), K.gl(TURQ))
	for i2: int in 7:
		kit.sphere(Vector3(-1.35 + 0.45 * float(i2), 1.45, 0.28), 0.045, K.me("gold"), 5, 3, true)
	K.wall_posts(kit, 0.26, K.mt("#6E4429"))


static func _wall_adobe(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.3), Vector3(2.0, 2.85, 0.3), K.mt(SAND), 0.12)
	kit.block(Vector3(-2.0, 0.0, -0.33), Vector3(2.0, 0.45, 0.33), K.mt(ADOBE), 0.1)
	kit.block(Vector3(-2.02, 2.7, -0.34), Vector3(2.02, 3.0, 0.34), K.mt(ADOBE), 0.12)
	# Log ends poking through the top.
	for i: int in 7:
		var x: float = -1.8 + 0.6 * float(i)
		kit.cylinder(Vector3(x, 2.5, -0.4), Vector3(x, 2.5, 0.4), 0.09, 0.09, 6, K.mt("#8E5F3B"), true, true)
	# Window with turquoise shutters and a flower pot.
	K.sb(kit, Vector3(-0.5, 1.0, 0.3), Vector3(0.5, 2.0, 0.33), K.mt("#3B2A3F"))
	K.sb(kit, Vector3(-0.62, 0.95, 0.3), Vector3(-0.5, 2.05, 0.38), K.gl(TURQ))
	K.sb(kit, Vector3(0.5, 0.95, 0.3), Vector3(0.62, 2.05, 0.38), K.gl(TURQ))
	K.sb(kit, Vector3(-0.55, 0.9, 0.3), Vector3(0.55, 1.0, 0.5), K.mt("#8E5F3B"))
	kit.sphere(Vector3(-0.2, 1.12, 0.42), 0.12, K.mt("coral"), 5, 3, true)
	kit.sphere(Vector3(0.15, 1.1, 0.42), 0.12, K.mt("yellow"), 5, 3, true)
	# Chili string beside the window.
	for j: int in 5:
		kit.sphere(Vector3(1.1, 2.1 - 0.2 * float(j), 0.36), 0.07, K.gl("red"), 5, 3, true, Vector3(0.7, 1.5, 0.7))
	K.wall_posts(kit, 0.35, K.mt("#6E4429"))


static func _roof_tin(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("trunk"), K.mt("#7A3E1E"))
	# Matte and a little deep: a flat metal slope lights up whole and goes white.
	var tin: Array[Color] = [K.mt("#A9B8CE"), K.mt("#93A5C0"), K.mt("#B6C4D8"), K.mt(RUST), K.mt("#9DAEC6")]
	var hx: float = 2.2
	var rz: float = 2.2
	var ridge: float = 4.4
	var slope_from: int = kit.cols.size()
	for i: int in 12:
		var x0: float = -hx + (2.0 * hx) * float(i) / 12.0
		var x1: float = -hx + (2.0 * hx) * float(i + 1) / 12.0
		var c: Color = tin[i % 2] if i != 7 else tin[3]
		kit.quad_flat(Vector3(x0, 3.0, rz), Vector3(x1, 3.0, rz), Vector3(x1, ridge, 0.0), Vector3(x0, ridge, 0.0), c, Vector3(0.0, 1.0, 1.0))
		kit.quad_flat(Vector3(x0, 3.0, -rz), Vector3(x1, 3.0, -rz), Vector3(x1, ridge, 0.0), Vector3(x0, ridge, 0.0), c, Vector3(0.0, 1.0, -1.0))
		# Wavy lip at the eave.
		var yl: float = 2.9 if i % 2 == 0 else 3.0
		kit.quad_flat(Vector3(x0, yl, rz), Vector3(x1, yl, rz), Vector3(x1, 3.0, rz), Vector3(x0, 3.0, rz), c, Vector3.BACK)
		kit.quad_flat(Vector3(x0, yl, -rz), Vector3(x1, yl, -rz), Vector3(x1, 3.0, -rz), Vector3(x0, 3.0, -rz), c, Vector3.FORWARD)
	# The blue sheets take a player color, the one rusty sheet stays.
	K.paint_shades(kit, slope_from, [tin[0], tin[1]])
	kit.cylinder(Vector3(-hx, ridge + 0.03, 0.0), Vector3(hx, ridge + 0.03, 0.0), 0.1, 0.1, 6, K.me("#8E9AB0"), true, true)
	K.sb(kit, Vector3(-hx, 3.0, -rz - 0.03), Vector3(-hx + 0.05, 3.0 + 0.01, rz + 0.03), K.mt(BOARD_B))
	# Stovepipe with a cap.
	kit.cylinder(Vector3(1.0, 3.6, -0.9), Vector3(1.0, 5.2, -0.9), 0.16, 0.16, 8, K.me("#4B5A78"), true, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(1.0, 5.2, -0.9)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.0, 0.25)]), 8, K.me(RUST), false)
	if not posts:
		K.roof_fit(kit, K.mt("trunk"))


static func _roof_shingle(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("trunk"), K.mt("#7A3E1E"))
	var cols: Array[Color] = [K.mt(BOARD_A), K.mt(BOARD_B), K.mt(BOARD_C), K.mt("#A06A43")]
	var hx: float = 2.2
	var rz: float = 2.2
	var ridge: float = 4.3
	var slope_from: int = kit.cols.size()
	K.grid_quad(kit, Vector3(-hx, 3.0, rz), Vector3(hx, 3.0, rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), 7, 9, cols, Vector3(0.0, 1.0, 1.0), true, 0.01)
	K.grid_quad(kit, Vector3(-hx, 3.0, -rz), Vector3(hx, 3.0, -rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), 7, 9, cols, Vector3(0.0, 1.0, -1.0), true, 0.01)
	K.underlay(kit, Vector3(-hx, 3.0, rz), Vector3(hx, 3.0, rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), K.mt("#5E3A24"), Vector3(0.0, 1.0, 1.0))
	K.underlay(kit, Vector3(-hx, 3.0, -rz), Vector3(hx, 3.0, -rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), K.mt("#5E3A24"), Vector3(0.0, 1.0, -1.0))
	kit.tri_flat(Vector3(-hx, 3.0, rz), Vector3(-hx, 3.0, -rz), Vector3(-hx, ridge, 0.0), K.mt(BOARD_B), Vector3.LEFT)
	kit.tri_flat(Vector3(hx, 3.0, rz), Vector3(hx, 3.0, -rz), Vector3(hx, ridge, 0.0), K.mt(BOARD_B), Vector3.RIGHT)
	kit.cylinder(Vector3(-hx - 0.05, ridge + 0.04, 0.0), Vector3(hx + 0.05, ridge + 0.04, 0.0), 0.13, 0.13, 6, K.mt("#7A4B2D"), true, true)
	# Small dormer window with a turquoise frame.
	K.sb(kit, Vector3(-0.5, 3.4, 1.0), Vector3(0.5, 4.05, 1.5), K.mt(BOARD_C))
	kit.tri_flat(Vector3(-0.55, 4.05, 1.55), Vector3(0.55, 4.05, 1.55), Vector3(0.0, 4.5, 1.55), K.gl(TURQ), Vector3.BACK)
	K.sb(kit, Vector3(-0.3, 3.55, 1.5), Vector3(0.3, 3.95, 1.53), K.gw("#FFD98A"))
	# The boards of the slopes, gables and dormer take a player color.
	K.paint_shades(kit, slope_from, cols)
	if not posts:
		K.roof_fit(kit, K.mt("trunk"))


static func _water_tower(kit: MeshKit) -> void:
	var wood: Color = K.mt(BOARD_B)
	var legs: Array[Vector2] = [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(1.6, 1.6), Vector2(-1.6, 1.6)]
	for i: int in 4:
		var p: Vector2 = legs[i]
		K.beam(kit, Vector3(p.x * 1.3, 0.0, p.y * 1.3), Vector3(p.x * 0.85, 5.0, p.y * 0.85), 0.16, K.mt("#7A4B2D"))
		var q: Vector2 = legs[(i + 1) % 4]
		K.beam(kit, Vector3(p.x * 1.1, 1.0, p.y * 1.1), Vector3(q.x * 0.98, 3.0, q.y * 0.98), 0.06, wood)
		K.beam(kit, Vector3(q.x * 1.1, 1.0, q.y * 1.1), Vector3(p.x * 0.98, 3.0, p.y * 0.98), 0.06, wood)
	kit.block(Vector3(-1.5, 4.9, -1.5), Vector3(1.5, 5.2, 1.5), K.mt(BOARD_A), 0.06)
	# Barrel tank with iron hoops.
	var st: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.2, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.45, 0.0), Vector2(1.6, 0.8), Vector2(1.65, 1.6), Vector2(1.6, 2.4), Vector2(1.45, 3.1)]), 14, K.mt(BOARD_C), true)
	kit.grade_from(st, 5.2, 8.3, K.sh(K.mt(BOARD_C), -0.25), K.sh(K.mt(BOARD_C), 0.05))
	for hy: float in [5.6, 6.5, 7.4, 8.0]:
		var rr: float = 1.6 + 0.05 * sin((hy - 5.2) / 3.1 * PI) + 0.02
		K.torus(kit, Vector3(0.0, hy, 0.0), rr, 0.06, K.me("#5A6894"), Vector3.UP, 14, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 8.3, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.85, 0.0), Vector2(1.5, 0.35), Vector2(0.9, 1.1), Vector2(0.0, 1.8)]), 14, K.gl(RUST), true)
	kit.sphere(Vector3(0.0, 10.15, 0.0), 0.13, K.me("gold"), 6, 4, true)
	# Pipe and spout, a ladder, and a painted band.
	kit.cylinder(Vector3(1.1, 5.2, 0.0), Vector3(1.1, 4.0, 0.0), 0.1, 0.1, 6, K.me("#5A6894"), false, true)
	kit.cylinder(Vector3(1.1, 4.0, 0.0), Vector3(1.9, 3.7, 0.0), 0.1, 0.1, 6, K.me("#5A6894"), false, true)
	for j: int in 10:
		K.sb(kit, Vector3(-0.5, 0.3 + 0.5 * float(j), 1.55), Vector3(0.5, 0.35 + 0.5 * float(j), 1.6), wood)
	K.sb(kit, Vector3(-0.5, 0.0, 1.5), Vector3(-0.44, 5.0, 1.6), wood)
	K.sb(kit, Vector3(0.44, 0.0, 1.5), Vector3(0.5, 5.0, 1.6), wood)
	var band: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.7, 0.0)), PackedVector2Array([Vector2(1.66, 0.0), Vector2(1.66, 0.5)]), 14, K.gl(TURQ), true)
	kit.shade_base_from(band, 6.6, 6.7, 1.0)


static func _store_front(kit: MeshKit) -> void:
	# Tall false front with a stepped top.
	kit.block(Vector3(-1.85, 0.0, -1.2), Vector3(1.85, 2.8, -1.05), K.mt(BOARD_C), 0.03)
	kit.block(Vector3(-1.2, 2.8, -1.2), Vector3(1.2, 3.5, -1.05), K.mt(BOARD_C), 0.03)
	kit.block(Vector3(-0.7, 3.5, -1.2), Vector3(0.7, 3.9, -1.05), K.mt(BOARD_C), 0.03)
	K.sb(kit, Vector3(-1.9, 0.0, -1.22), Vector3(-1.75, 2.85, -1.0), K.mt(BOARD_B))
	K.sb(kit, Vector3(1.75, 0.0, -1.22), Vector3(1.9, 2.85, -1.0), K.mt(BOARD_B))
	# Sign.
	kit.block(Vector3(-1.5, 2.35, -1.05), Vector3(1.5, 3.15, -0.95), K.gl(TURQ), 0.03)
	for i: int in 5:
		K.sb(kit, Vector3(-1.1 + 0.5 * float(i), 2.55, -0.95), Vector3(-0.8 + 0.5 * float(i), 2.95, -0.9), K.me("gold"))
	# Doors, windows with shutters, boardwalk, porch roof and posts.
	K.sb(kit, Vector3(-0.35, 0.3, -1.05), Vector3(-0.02, 1.5, -1.0), K.mt(BOARD_B))
	K.sb(kit, Vector3(0.02, 0.3, -1.05), Vector3(0.35, 1.5, -1.0), K.mt(BOARD_B))
	for wx: float in [-1.3, 1.3]:
		K.sb(kit, Vector3(wx - 0.3, 0.8, -1.05), Vector3(wx + 0.3, 1.7, -1.0), K.gw("#FFD98A"))
		K.sb(kit, Vector3(wx - 0.42, 0.75, -1.05), Vector3(wx - 0.3, 1.75, -0.95), K.gl(RUST))
		K.sb(kit, Vector3(wx + 0.3, 0.75, -1.05), Vector3(wx + 0.42, 1.75, -0.95), K.gl(RUST))
	kit.block(Vector3(-1.9, 0.0, -1.0), Vector3(1.9, 0.18, 1.5), K.mt(BOARD_A), 0.02)
	for k: int in 7:
		K.sb(kit, Vector3(-1.9, 0.18, -1.0 + 0.36 * float(k)), Vector3(1.9, 0.19, -0.68 + 0.36 * float(k)), K.mt(BOARD_B))
	for px: float in [-1.75, 1.75]:
		kit.cylinder(Vector3(px, 0.18, 1.3), Vector3(px, 2.5, 1.3), 0.1, 0.1, 6, K.mt("#7A4B2D"), true, true)
	var a: Vector3 = Vector3(-1.95, 2.9, -1.05)
	var b: Vector3 = Vector3(1.95, 2.9, -1.05)
	var c: Vector3 = Vector3(1.95, 2.45, 1.5)
	var d: Vector3 = Vector3(-1.95, 2.45, 1.5)
	var tin: Array[Color] = [K.me("#D7DFEA"), K.me("#B9C6D8")]
	K.grid_quad(kit, d, c, b, a, 1, 12, tin, Vector3.UP, false)
	kit.quad_flat(a, b, c, d, K.me("#8E9AB0"), Vector3.DOWN)
	# Barrel and a hanging lantern.
	kit.cylinder(Vector3(-1.4, 0.18, 0.9), Vector3(-1.4, 0.9, 0.9), 0.3, 0.3, 8, K.mt(BOARD_B), true, true)
	K.torus(kit, Vector3(-1.4, 0.45, 0.9), 0.3, 0.03, K.me("#5A6894"), Vector3.UP, 8, 4)
	K.torus(kit, Vector3(-1.4, 0.75, 0.9), 0.3, 0.03, K.me("#5A6894"), Vector3.UP, 8, 4)
	kit.sphere(Vector3(0.0, 2.25, 1.3), 0.14, K.gw("yellow"), 6, 4, true)


static func _ore_cart(kit: MeshKit) -> void:
	for x: float in [-0.5, 0.5]:
		kit.block(Vector3(x - 0.05, 0.0, -1.5), Vector3(x + 0.05, 0.1, 1.5), K.me("#5A6894"), 0.0)
	for i: int in 6:
		K.sb(kit, Vector3(-0.8, 0.0, -1.4 + 0.55 * float(i)), Vector3(0.8, 0.06, -1.2 + 0.55 * float(i)), K.mt(BOARD_B))
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.45, 0.45]:
			kit.cylinder(Vector3(sx - 0.07, 0.3, sz), Vector3(sx + 0.07, 0.3, sz), 0.2, 0.2, 8, K.me("#3C4668"), true, true)
	var st: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.7, 0.0), Vector2(0.9, 0.7), Vector2(0.0, 0.7)]), 4, K.gl(RUST), false, PI * 0.25)
	kit.shade_base_from(st, 0.3, 0.6, 0.7)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.0)), PackedVector2Array([Vector2(0.84, 0.0), Vector2(0.96, 0.0), Vector2(0.96, 0.16), Vector2(0.84, 0.16)]), 4, K.me("#5A6894"), false, PI * 0.25)
	for p: Vector3 in [Vector3(-0.2, 1.1, 0.1), Vector3(0.25, 1.15, -0.15), Vector3(0.1, 1.2, 0.3), Vector3(-0.3, 1.15, -0.3), Vector3(0.35, 1.1, 0.35)]:
		kit.sphere(p, 0.22, K.me("gold"), 6, 4, false, Vector3(1.0, 0.8, 1.0))
	kit.sphere(Vector3(0.0, 1.3, 0.0), 0.24, K.mt("#A99BC4"), 6, 4, false)


static func _barrels(kit: MeshKit) -> void:
	for p: Array in [[Vector3(-0.5, 0.0, 0.3), 0.4], [Vector3(0.45, 0.0, 0.45), 0.38], [Vector3(0.0, 0.0, -0.45), 0.4]]:
		_barrel(kit, p[0], float(p[1]))
	_barrel(kit, Vector3(0.0, 1.0, -0.4), 0.34)
	# A little crate with an X brace.
	K.sb(kit, Vector3(0.55, 0.0, -0.9), Vector3(1.3, 0.75, -0.2), K.mt(BOARD_C))
	K.beam(kit, Vector3(0.58, 0.05, -0.18), Vector3(1.27, 0.7, -0.18), 0.04, K.mt(BOARD_B))
	K.beam(kit, Vector3(1.27, 0.05, -0.18), Vector3(0.58, 0.7, -0.18), 0.04, K.mt(BOARD_B))


static func _barrel(kit: MeshKit, at: Vector3, r: float) -> void:
	var st: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, at), PackedVector2Array([Vector2(0.0, 0.0), Vector2(r * 0.85, 0.0), Vector2(r * 1.05, 0.45), Vector2(r * 0.85, 1.0), Vector2(0.0, 1.0)]), 10, K.mt(BOARD_A), true)
	kit.shade_base_from(st, at.y, at.y + 0.4, 0.7)
	for hy: Array in [[0.1, 0.88], [0.45, 1.06], [0.85, 0.9]]:
		kit.lathe(Transform3D(Basis.IDENTITY, at + Vector3(0.0, float(hy[0]), 0.0)), PackedVector2Array([Vector2(r * float(hy[1]) + 0.02, 0.0), Vector2(r * float(hy[1]) + 0.02, 0.06)]), 10, K.me("#5A6894"), true)


static func _cactus(kit: MeshKit) -> void:
	var skin: Color = K.mt("#3FB86B")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.9, 0.15), Vector2(0.0, 0.25)]), 8, K.mt(SAND), true)
	var st: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.34, 0.0), Vector2(0.36, 0.6), Vector2(0.34, 2.4), Vector2(0.28, 2.9), Vector2(0.14, 3.15), Vector2(0.0, 3.2)]), 6, skin, true)
	kit.grade_from(st, 0.1, 3.3, K.sh(skin, -0.2), K.sh(skin, 0.12))
	# Two arms with elbows.
	for s: float in [-1.0, 1.0]:
		var y0: float = 1.1 if s < 0.0 else 1.6
		var pts: PackedVector3Array = PackedVector3Array([Vector3(s * 0.2, y0, 0.0), Vector3(s * 0.65, y0 + 0.05, 0.0), Vector3(s * 0.8, y0 + 0.4, 0.0), Vector3(s * 0.8, y0 + 1.0, 0.0)])
		K.path_tube(kit, pts, 0.16, 0.14, skin, 5)
		kit.sphere(pts[3], 0.14, K.sh(skin, 0.1), 5, 3, true)
	kit.sphere(Vector3(0.0, 3.3, 0.0), 0.15, K.mt("hot_pink"), 5, 3, true)
	for p: Vector3 in [Vector3(0.7, 0.2, 0.5), Vector3(-0.7, 0.18, -0.4)]:
		kit.sphere(p, 0.2, K.mt("#B8A58C"), 5, 3, false, Vector3(1.0, 0.7, 1.0))


static func _dry_pine(kit: MeshKit) -> void:
	var bark: Color = K.mt("#8A6247")
	var trunk: PackedVector3Array = PackedVector3Array([Vector3(0.0, -0.1, 0.0), Vector3(0.1, 1.2, 0.05), Vector3(-0.15, 2.4, -0.1), Vector3(0.2, 3.5, 0.0), Vector3(0.1, 4.4, 0.1)])
	K.path_tube(kit, trunk, 0.32, 0.12, bark, 7)
	var pads: Array[Array] = [[Vector3(-1.2, 2.9, 0.4), 0.9], [Vector3(1.2, 3.4, -0.3), 0.85], [Vector3(0.1, 4.6, 0.1), 1.0], [Vector3(-0.8, 3.9, -0.8), 0.7], [Vector3(0.9, 2.4, 1.0), 0.65]]
	for p: Array in pads:
		var c: Vector3 = p[0]
		var r: float = float(p[1])
		var from: Vector3 = Vector3(0.0, c.y - 0.7, 0.0)
		kit.cylinder(from + Vector3(trunk[2].x, 0.0, trunk[2].z) * 0.5, c, 0.07, 0.04, 5, bark, false, true)
		K.blob(kit, c, r, K.mt("#6FA84E"), int(c.x * 10.0 + 40.0), Vector3(1.3, 0.45, 1.3), 8, 5, 0.1, -0.3, 0.2)
		K.blob(kit, c + Vector3(0.0, 0.18, 0.0), r * 0.7, K.mt("#8FC85A"), int(c.z * 10.0 + 70.0), Vector3(1.2, 0.4, 1.2), 7, 4, 0.1, -0.2, 0.2)
	kit.cylinder(Vector3(0.0, 0.2, 0.0), Vector3(0.0, 0.5, 0.0), 0.5, 0.35, 7, K.mt(SAND), true, true)


const WP = preload("res://src/models/scenery/wall_parts.gd")


## Boards of a plank wall from x0 to x1 and rows r0 to r1 (0.375 tall each).
static func _boards(kit: MeshKit, x0: float, x1: float, r0: int, r1: int) -> void:
	var tones: Array[Color] = [K.mt(BOARD_A), K.mt(BOARD_B), K.mt(BOARD_C)]
	for i: int in range(r0, r1):
		var y0: float = 0.375 * float(i)
		K.sb(kit, Vector3(x0, y0 + 0.01, -0.12), Vector3(x1, y0 + 0.365, 0.12), tones[i % 3])


## A saloon front with a wide opening (2.4 m, over a path): swinging half doors
## (one pushed ajar), a painted sign with a gold star above, a lantern each
## side. Open at the foot, so guests see through.
static func _wall_door(kit: MeshKit) -> void:
	_boards(kit, -2.0, -1.2, 0, 8)
	_boards(kit, 1.2, 2.0, 0, 8)
	_boards(kit, -1.2, 1.2, 6, 8)
	# The sign board over the door.
	K.sb(kit, Vector3(-1.0, 2.15, 0.12), Vector3(1.0, 2.55, 0.17), K.gl(TURQ))
	K.sb(kit, Vector3(-1.0, 2.15, -0.17), Vector3(1.0, 2.55, -0.12), K.gl(TURQ))
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.35, 0.2)), 0.16, 0.03, K.me("gold"))
	K.star(kit, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 2.35, -0.2)), 0.16, 0.03, K.me("gold"))
	for sx: float in [-1.2, 1.2]:
		K.sb(kit, Vector3(sx - 0.07, 0.0, -0.15), Vector3(sx + 0.07, 2.25, 0.15), K.mt("#6E4429"))
	# The left half door hangs shut, the right one is pushed open.
	for k: int in 4:
		var y: float = 0.65 + 0.26 * float(k)
		K.sb(kit, Vector3(-1.13, y, 0.03), Vector3(-0.05, y + 0.21, 0.07), K.mt(BOARD_C))
		kit.box(Transform3D(Basis(Vector3.UP, 0.6), Vector3(1.13 - 0.54 * cos(0.6), y + 0.105, 0.09 + 0.54 * sin(0.6))), Vector3(0.54, 0.105, 0.02), K.mt(BOARD_C), 0.0)
	for sd: float in [1.0, -1.0]:
		WP.lantern(kit, -1.6, 1.9, 0.12, sd, K.me("#4D4048"), K.gw("orange"))
		WP.lantern(kit, 1.6, 1.9, 0.12, sd, K.me("#4D4048"), K.gw("orange"))
	WP.door_light(kit, 1.13, 2.25, K.gw("#FFE49A"), true, 0.1)
	K.wall_posts(kit, 0.26, K.mt("#6E4429"))


## A plank wall with a window: one shutter open, one shut, a flower box and a
## lit pane.
static func _wall_window_plank(kit: MeshKit) -> void:
	_boards(kit, -2.0, 2.0, 0, 3)
	_boards(kit, -2.0, 2.0, 6, 8)
	_boards(kit, -2.0, -0.7, 3, 6)
	_boards(kit, 0.7, 2.0, 3, 6)
	WP.lit_pane(kit, -0.7, 0.7, 1.125, 2.25, 0.05, K.gw("#FFD98A"), K.mt("#6E4429"))
	WP.frame(kit, -0.7, 0.7, 1.125, 2.25, 0.14, 0.08, K.mt("#6E4429"))
	for sd: float in [1.0, -1.0]:
		var z: float = 0.14 * sd
		# The left shutter shut across the pane, the right one swung open.
		K.sb(kit, Vector3(-0.7, 1.125, minf(z, z + 0.04 * sd)), Vector3(-0.1, 2.25, maxf(z, z + 0.04 * sd)), K.gl(TURQ))
		kit.box(Transform3D(Basis(Vector3.UP, 0.7 * sd), Vector3(0.93, 1.69, 0.33 * sd)), Vector3(0.3, 0.56, 0.02), K.gl(TURQ), 0.0)
		K.sb(kit, Vector3(-0.6, 0.95, minf(z, z + 0.2 * sd)), Vector3(0.6, 1.1, maxf(z, z + 0.2 * sd)), K.mt(BOARD_B))
		kit.sphere(Vector3(-0.3, 1.18, z + 0.1 * sd), 0.11, K.mt("coral"), 5, 3, true)
		kit.sphere(Vector3(0.1, 1.17, z + 0.1 * sd), 0.11, K.mt("yellow"), 5, 3, true)
		kit.sphere(Vector3(0.45, 1.18, z + 0.1 * sd), 0.11, K.mt("hot_pink"), 5, 3, true)
	K.wall_posts(kit, 0.26, K.mt("#6E4429"))


## A top trim: a false front, a plank board stepped up toward the middle with a
## painted sign and a gold star. Up to 1 m tall.
static func _edge_false_front(kit: MeshKit) -> void:
	var tones: Array[Color] = [K.mt(BOARD_A), K.mt(BOARD_B), K.mt(BOARD_C)]
	K.sb(kit, Vector3(-2.0, 0.0, -0.1), Vector3(2.0, 0.3, 0.1), tones[1])
	K.sb(kit, Vector3(-1.9, 0.3, -0.09), Vector3(1.9, 0.55, 0.09), tones[0])
	K.sb(kit, Vector3(-1.5, 0.55, -0.09), Vector3(1.5, 0.78, 0.09), tones[2])
	K.sb(kit, Vector3(-0.9, 0.78, -0.09), Vector3(0.9, 1.0, 0.09), tones[1])
	for zs: float in [1.0, -1.0]:
		var z0: float = 0.09 * zs
		var z1: float = 0.14 * zs
		K.sb(kit, Vector3(-0.7, 0.33, minf(z0, z1)), Vector3(0.7, 0.75, maxf(z0, z1)), K.gl(TURQ))
		K.star(kit, Transform3D(Basis(Vector3.UP, 0.0 if zs > 0.0 else PI), Vector3(0.0, 0.54, 0.16 * zs)), 0.15, 0.03, K.me("gold"))
	for sx: float in [-1.6, 1.6]:
		K.sb(kit, Vector3(sx - 0.06, 0.55, -0.1), Vector3(sx + 0.06, 0.95, 0.1), K.mt("#6E4429"))
		kit.sphere(Vector3(sx, 0.98, 0.0), 0.08, K.me("gold"), 5, 3, true)
