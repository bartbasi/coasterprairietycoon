# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Spooky hollow set, the friendly kind: dusky purple, pumpkin orange, moon
## yellow and glowing green. Crooked and cute, nothing frightening. Walls are
## 3.0 tall, roofs sit on y = 3.0.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const WOOD: String = "#6B5A8C"
const WOOD_D: String = "#4A3B6B"
const WOOD_L: String = "#8774AA"
const BRICK_A: String = "#9A5E8E"
const BRICK_B: String = "#B0719F"
const BRICK_C: String = "#7F4C7A"
const SLATE_A: String = "#4F4390"
const SLATE_B: String = "#6256B0"
const SLATE_C: String = "#3E3475"
const PUMPKIN: String = "#FF8A1F"
const GLOW_G: String = "#8CFF8A"
const MOON: String = "#FFE98A"


static func build(id: String, _style: ModelStyle, params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var posts: bool = bool(params.get("posts", true))
	match id:
		"spooky_wall_crooked":
			_wall_crooked(kit)
		"spooky_wall_brick":
			_wall_brick(kit)
		"spooky_roof_slate":
			_roof_slate(kit, posts)
		"spooky_roof_patched":
			_roof_patched(kit, posts)
		"spooky_ghost":
			_ghost(kit)
		"spooky_pumpkins":
			_pumpkins(kit)
		"spooky_lantern":
			_lantern(kit)
		"spooky_cauldron":
			_cauldron(kit)
		"spooky_twisted_tree":
			_twisted_tree(kit)
		"spooky_willow":
			_willow(kit)
		"spooky_wall_door":
			_wall_door(kit)
		"spooky_edge_gutter":
			_edge_gutter(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


## A flat cut-out shape standing upright: outline is (x, height) points, the
## board is thick along Z and centered on z.
static func _board(kit: MeshKit, outline: PackedVector2Array, thick: float, z: float, c: Color) -> void:
	var up: Basis = Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))
	kit.extrude(outline, -thick * 0.5, thick * 0.5, c, Transform3D(up, Vector3(0.0, 0.0, z)))


static func _wall_crooked(kit: MeshKit) -> void:
	var tones: Array[String] = [WOOD, WOOD_D, WOOD_L, WOOD]
	for i: int in 11:
		var x: float = -1.85 + 0.37 * float(i)
		var lean: float = 0.07 * sin(float(i) * 2.3) + 0.03
		var top: float = 2.75 + 0.2 * sin(float(i) * 1.7 + 1.0)
		if i == 6:
			top = 2.1
		var base: Transform3D = Transform3D(Basis(Vector3.BACK, lean), Vector3(x, 0.0, 0.0))
		var c: Color = K.mt(tones[i % 4])
		kit.box(Transform3D(base.basis, base.origin + base.basis * Vector3(0.0, top * 0.5 - 0.1, 0.0)), Vector3(0.16, top * 0.5 + 0.1, 0.06), c, 0.0)
		var tip: Vector3 = base.origin + base.basis * Vector3(0.0, top, 0.0)
		var l: Vector3 = base.origin + base.basis * Vector3(-0.16, top, 0.0)
		var r: Vector3 = base.origin + base.basis * Vector3(0.16, top, 0.0)
		var peak: Vector3 = tip + base.basis * Vector3(0.0, 0.22, 0.0)
		for zf: float in [0.061, -0.061]:
			kit.tri_flat(l + Vector3(0.0, 0.0, zf), r + Vector3(0.0, 0.0, zf), peak + Vector3(0.0, 0.0, zf), c, Vector3(0.0, 0.0, signf(zf)))
	K.beam(kit, Vector3(-2.0, 0.6, 0.1), Vector3(2.0, 0.8, 0.1), 0.07, K.mt(WOOD_D))
	K.beam(kit, Vector3(-2.0, 1.9, 0.1), Vector3(2.0, 1.75, 0.1), 0.07, K.mt(WOOD_D))
	K.beam(kit, Vector3(-2.0, 0.6, -0.1), Vector3(2.0, 0.8, -0.1), 0.07, K.mt(WOOD_D))
	# A glowing moon sign nailed on, and a post at each end.
	kit.sphere(Vector3(0.7, 1.35, 0.1), 0.28, K.gw(MOON), 10, 7, true, Vector3(1.0, 1.0, 0.25))
	kit.sphere(Vector3(0.82, 1.4, 0.15), 0.23, K.mt(WOOD), 10, 7, true, Vector3(1.0, 1.0, 0.25))
	for sx: float in [-2.0, 2.0]:
		kit.block(Vector3(sx - 0.1, 0.0, -0.14), Vector3(sx + 0.1, 3.0, 0.14), K.mt(WOOD_D), 0.0)
		kit.sphere(Vector3(sx, 3.05, 0.0), 0.14, K.gl(PUMPKIN), 7, 5, true)
	K.wall_posts(kit, 0.2, K.mt(WOOD_D))


static func _wall_brick(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.25), Vector3(2.0, 2.8, 0.25), K.mt("#5E3A66"), 0.04)
	var cols: Array[Color] = [K.mt(BRICK_A), K.mt(BRICK_B), K.mt(BRICK_C), K.mt(BRICK_A)]
	K.bricks(kit, -2.0, 2.0, 0.0, 2.8, 0.255, true, 0.5, 0.2, 0.04, cols)
	K.bricks(kit, -2.0, 2.0, 0.0, 2.8, -0.255, false, 0.5, 0.2, 0.04, cols)
	# Crooked cap stones.
	for i: int in 8:
		var x: float = -1.75 + 0.5 * float(i)
		var lift: float = 0.08 * sin(float(i) * 2.1)
		kit.box(Transform3D(Basis(Vector3.BACK, 0.12 * sin(float(i) * 1.9)), Vector3(x, 2.9 + lift, 0.0)), Vector3(0.24, 0.1, 0.3), K.mt("#C8B6DE"), 0.0)
	# A glowing arched window with a cross bar.
	kit.block(Vector3(-0.4, 0.9, 0.25), Vector3(0.4, 1.9, 0.29), K.gw("orange"), 0.0)
	kit.sphere(Vector3(0.0, 1.9, 0.27), 0.4, K.gw("orange"), 10, 6, true, Vector3(1.0, 0.7, 0.1))
	K.sb(kit, Vector3(-0.04, 0.9, 0.29), Vector3(0.04, 2.15, 0.33), K.mt(WOOD_D))
	K.sb(kit, Vector3(-0.4, 1.4, 0.29), Vector3(0.4, 1.46, 0.33), K.mt(WOOD_D))
	K.sb(kit, Vector3(-0.5, 0.82, 0.25), Vector3(0.5, 0.9, 0.4), K.mt("#C8B6DE"))
	# Ivy creeping up one side.
	for j: int in 6:
		K.blob(kit, Vector3(1.55 + 0.06 * float(j % 2), 0.4 + 0.45 * float(j), 0.28), 0.22, K.mt("#4FB06A"), 80 + j, Vector3(1.0, 1.0, 0.6), 6, 4, 0.1, -0.2, 0.1)
	for j2: int in 3:
		K.blob(kit, Vector3(-1.7, 0.3 + 0.4 * float(j2), -0.28), 0.2, K.mt("#4FB06A"), 90 + j2, Vector3(1.0, 1.0, 0.6), 6, 4, 0.1, -0.2, 0.1)
	K.wall_posts(kit, 0.34, K.mt(WOOD_D))


static func _roof_slate(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("trunk_dark"), K.mt("stone_dark"))
	var cols: Array[Color] = [K.mt(SLATE_A), K.mt(SLATE_B), K.mt(SLATE_C), K.mt(SLATE_A)]
	var rz: float = 2.2
	# The ridge is kinked in the middle so the roof looks bent.
	var xs: Array[float] = [-2.2, 0.1, 2.2]
	var ys: Array[float] = [4.35, 4.95, 4.5]
	var slope_from: int = kit.cols.size()
	for i: int in 2:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		K.grid_quad(kit, Vector3(x0, 3.0, rz), Vector3(x1, 3.0, rz), Vector3(x1, ys[i + 1], 0.0), Vector3(x0, ys[i], 0.0), 6, 5, cols, Vector3(0.0, 1.0, 1.0), true, 0.01)
		K.grid_quad(kit, Vector3(x0, 3.0, -rz), Vector3(x1, 3.0, -rz), Vector3(x1, ys[i + 1], 0.0), Vector3(x0, ys[i], 0.0), 6, 5, cols, Vector3(0.0, 1.0, -1.0), true, 0.01)
		K.underlay(kit, Vector3(x0, 3.0, rz), Vector3(x1, 3.0, rz), Vector3(x1, ys[i + 1], 0.0), Vector3(x0, ys[i], 0.0), K.mt("#2B2250"), Vector3(0.0, 1.0, 1.0))
		K.underlay(kit, Vector3(x0, 3.0, -rz), Vector3(x1, 3.0, -rz), Vector3(x1, ys[i + 1], 0.0), Vector3(x0, ys[i], 0.0), K.mt("#2B2250"), Vector3(0.0, 1.0, -1.0))
		kit.cylinder(Vector3(x0, ys[i] + 0.04, 0.0), Vector3(x1, ys[i + 1] + 0.04, 0.0), 0.13, 0.13, 6, K.mt(WOOD_D), true, true)
	K.paint_shades(kit, slope_from, cols)
	kit.tri_flat(Vector3(-2.2, 3.0, rz), Vector3(-2.2, 3.0, -rz), Vector3(-2.2, ys[0], 0.0), K.mt(WOOD_D), Vector3.LEFT)
	kit.tri_flat(Vector3(2.2, 3.0, rz), Vector3(2.2, 3.0, -rz), Vector3(2.2, ys[2], 0.0), K.mt(WOOD_D), Vector3.RIGHT)
	# A crooked chimney with a puff of glowing green smoke.
	kit.box(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(1.1, 4.5, -0.9)), Vector3(0.28, 0.9, 0.28), K.mt(BRICK_A), 0.0)
	kit.box(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0.88, 5.45, -0.9)), Vector3(0.36, 0.08, 0.36), K.mt("#C8B6DE"), 0.0)
	kit.sphere(Vector3(0.75, 5.85, -0.9), 0.28, K.gw(GLOW_G), 8, 6, true)
	kit.sphere(Vector3(0.55, 6.35, -0.9), 0.2, K.gw(GLOW_G), 7, 5, true)
	kit.sphere(Vector3(0.4, 6.7, -0.9), 0.13, K.gw(GLOW_G), 6, 4, true)
	# Bat shaped weathervane.
	kit.cylinder(Vector3(-1.4, ys[0] + 0.3, 0.0), Vector3(-1.4, ys[0] + 1.0, 0.0), 0.03, 0.03, 4, K.me("gold"), false, true)
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(-1.4, ys[0] + 1.2, -0.03)), 0.22, 0.06, K.gw(MOON), 5)
	if not posts:
		K.roof_fit(kit, K.mt("trunk_dark"))


static func _roof_patched(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("trunk_dark"), K.mt("stone_dark"))
	var cols: Array[Color] = [K.mt("#4A3F96"), K.mt("#5B4AA8"), K.mt("#3E3475"), K.mt("#E58A2E"), K.mt("#4A3F96"), K.mt("#5B4AA8"), K.mt("#3E3475"), K.mt("#2FAEA6"), K.mt("#4A3F96"), K.mt("#3E3475"), K.mt("#B04E9A"), K.mt("#5B4AA8"), K.mt("#D6A83A")]
	var hx: float = 2.2
	var rz: float = 2.2
	var ridge: float = 4.5
	var slope_from: int = kit.cols.size()
	K.grid_quad(kit, Vector3(-hx, 3.0, rz), Vector3(hx, 3.0, rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), 6, 7, cols, Vector3(0.0, 1.0, 1.0), true, 0.012)
	K.grid_quad(kit, Vector3(-hx, 3.0, -rz), Vector3(hx, 3.0, -rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), 6, 7, cols, Vector3(0.0, 1.0, -1.0), true, 0.012)
	# The purple slates take a player color, the bright patches stay.
	K.paint_shades(kit, slope_from, [cols[0], cols[1], cols[2]])
	for side: float in [1.0, -1.0]:
		K.underlay(kit, Vector3(-hx, 3.0, rz * side), Vector3(hx, 3.0, rz * side), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), K.mt("#2B2250"), Vector3(0.0, 1.0, side))
	kit.quad_flat(Vector3(-hx, 3.0, rz), Vector3(hx, 3.0, rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), K.mt("#2B2250"), Vector3.DOWN)
	kit.tri_flat(Vector3(-hx, 3.0, rz), Vector3(-hx, 3.0, -rz), Vector3(-hx, ridge, 0.0), K.mt(WOOD_D), Vector3.LEFT)
	kit.tri_flat(Vector3(hx, 3.0, rz), Vector3(hx, 3.0, -rz), Vector3(hx, ridge, 0.0), K.mt(WOOD_D), Vector3.RIGHT)
	kit.cylinder(Vector3(-hx, ridge + 0.04, 0.0), Vector3(hx, ridge + 0.04, 0.0), 0.12, 0.12, 6, K.mt(WOOD_D), true, true)
	# Stitches across two patches and a round glowing attic window.
	for i: int in 6:
		K.sb(kit, Vector3(-1.5 + 0.12 * float(i), 3.5 + 0.1 * float(i), 1.28), Vector3(-1.44 + 0.12 * float(i), 3.62 + 0.1 * float(i), 1.31), K.mt("#FFF6E5"))
	kit.cylinder(Vector3(0.6, 3.95, 0.95), Vector3(0.6, 3.95, 1.1), 0.34, 0.34, 10, K.gw(MOON), true, true)
	K.torus(kit, Vector3(0.6, 3.95, 1.1), 0.34, 0.06, K.mt(WOOD_D), Vector3.BACK, 10, 4)
	K.sb(kit, Vector3(0.57, 3.62, 1.1), Vector3(0.63, 4.28, 1.14), K.mt(WOOD_D))
	K.sb(kit, Vector3(0.27, 3.92, 1.1), Vector3(0.93, 3.98, 1.14), K.mt(WOOD_D))
	# A pumpkin sitting on the ridge.
	kit.sphere(Vector3(1.3, ridge + 0.3, 0.0), 0.3, K.gl(PUMPKIN), 8, 6, true, Vector3(1.2, 0.9, 1.2))
	kit.cylinder(Vector3(1.3, ridge + 0.55, 0.0), Vector3(1.32, ridge + 0.75, 0.0), 0.05, 0.04, 4, K.mt("#3FA34D"), true, true)
	if not posts:
		K.roof_fit(kit, K.mt("trunk_dark"))


static func _ghost(kit: MeshKit) -> void:
	# A glowing cut-out ghost on two stakes.
	var ghost_start: int = kit.size()
	var outline: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		var a: float = PI * float(i) / 8.0
		outline.append(Vector2(cos(a) * 0.7, 2.2 + sin(a) * 0.7))
	outline.append(Vector2(-0.72, 1.0))
	for k: int in 6:
		var x: float = -0.72 + 1.44 * float(k + 1) / 7.0
		outline.append(Vector2(x, 0.65 if k % 2 == 0 else 0.35))
	outline.append(Vector2(0.72, 1.0))
	# Reverse to keep a simple loop: left side down, bottom wave, right side up.
	var ordered: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in outline:
		ordered.append(p)
	for sx: float in [-0.4, 0.4]:
		K.sb(kit, Vector3(sx - 0.05, 0.0, -0.12), Vector3(sx + 0.05, 1.0, -0.06), K.mt(WOOD_D))
	_board(kit, ordered, 0.16, 0.0, K.gw("#E8DFFF"))
	# Face: big eyes, a smile and rosy cheeks, on the front.
	for ex: float in [-0.25, 0.25]:
		kit.sphere(Vector3(ex, 2.3, 0.09), 0.14, K.gl("#2A2250"), 8, 6, true, Vector3(0.9, 1.3, 0.3))
		kit.sphere(Vector3(ex + 0.03, 2.35, 0.12), 0.04, K.gl("white"), 5, 3, true)
	for k2: int in 5:
		var t: float = float(k2) / 4.0
		var a2: float = PI * (0.15 + 0.7 * t)
		kit.sphere(Vector3(-cos(a2) * 0.28, 1.95 - sin(a2) * 0.18 + 0.12, 0.09), 0.045, K.gl("#2A2250"), 5, 3, true)
	for cx: float in [-0.5, 0.5]:
		kit.sphere(Vector3(cx, 2.05, 0.09), 0.1, K.gl("hot_pink"), 6, 4, true, Vector3(1.2, 0.8, 0.3))
	# Little arms that stick out.
	for sx2: float in [-1.0, 1.0]:
		kit.sphere(Vector3(sx2 * 0.78, 1.7, 0.0), 0.15, K.gw("#E8DFFF"), 7, 5, true)
	kit.transform_from(ghost_start, Transform3D(Basis.from_scale(Vector3(1.25, 1.25, 1.25)), Vector3(0.0, 0.0, 0.0)))


static func _pumpkins(kit: MeshKit) -> void:
	_pumpkin(kit, Vector3(-0.35, 0.0, 0.1), 0.55, 0.0)
	_pumpkin(kit, Vector3(0.55, 0.0, 0.25), 0.42, 0.7)
	_pumpkin(kit, Vector3(0.15, 0.0, -0.55), 0.4, 1.4)
	_pumpkin(kit, Vector3(-0.1, 0.62, 0.0), 0.38, 2.1)
	# Jack-o-lantern face on the big one, glowing.
	var f: Vector3 = Vector3(-0.35, 0.0, 0.1)
	for ex: float in [-0.16, 0.16]:
		kit.tri_flat(Vector3(f.x + ex - 0.09, f.y + 0.62, f.z + 0.53), Vector3(f.x + ex + 0.09, f.y + 0.62, f.z + 0.53), Vector3(f.x + ex, f.y + 0.8, f.z + 0.53), K.gw(MOON), Vector3.BACK)
	for k: int in 5:
		var x: float = f.x - 0.2 + 0.1 * float(k)
		var y: float = f.y + 0.4 if k % 2 == 0 else f.y + 0.3
		kit.quad_flat(Vector3(x, y, f.z + 0.54), Vector3(x + 0.1, y, f.z + 0.54), Vector3(x + 0.1, y - 0.1, f.z + 0.54), Vector3(x, y - 0.1, f.z + 0.54), K.gw(MOON), Vector3.BACK)
	# Curly vine and leaves.
	var vine: PackedVector3Array = PackedVector3Array([Vector3(0.9, 0.05, -0.3), Vector3(1.1, 0.05, 0.1), Vector3(0.95, 0.05, 0.5), Vector3(0.7, 0.05, 0.6)])
	K.path_tube(kit, vine, 0.04, 0.025, K.mt("#3FA34D"), 4)
	for lp: Vector3 in [Vector3(1.0, 0.12, 0.0), Vector3(0.85, 0.12, 0.55)]:
		kit.sphere(lp, 0.2, K.mt("#4FB06A"), 6, 3, true, Vector3(1.0, 0.25, 1.0))


static func _pumpkin(kit: MeshKit, at: Vector3, r: float, seed_angle: float) -> void:
	var st: int = kit.size()
	kit.sphere(at + Vector3(0.0, r * 0.82, 0.0), r, K.gl(PUMPKIN), 12, 7, true, Vector3(1.0, 0.82, 1.0))
	for i: int in range(st, kit.verts.size()):
		var p: Vector3 = kit.verts[i] - at
		var ang: float = atan2(p.z, p.x) + seed_angle
		var f: float = 1.0 + 0.07 * cos(ang * 8.0)
		kit.verts[i] = at + Vector3(p.x * f, p.y, p.z * f)
		var t: float = clampf(p.y / (r * 1.7), 0.0, 1.0)
		kit.cols[i] = K.sh(K.gl(PUMPKIN), -0.35).lerp(K.sh(K.gl(PUMPKIN), 0.1), t)
	kit.cylinder(at + Vector3(0.0, r * 1.5, 0.0), at + Vector3(0.05, r * 1.5 + 0.2, 0.0), 0.07, 0.05, 5, K.mt("#3FA34D"), true, true)


static func _lantern(kit: MeshKit) -> void:
	var post: PackedVector3Array = PackedVector3Array([Vector3(0.0, -0.1, 0.0), Vector3(0.08, 1.0, 0.0), Vector3(-0.06, 2.1, 0.0), Vector3(0.05, 3.1, 0.0)])
	K.path_tube(kit, post, 0.16, 0.1, K.mt(WOOD_D), 6)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.3, 0.25), Vector2(0.0, 0.3)]), 8, K.mt(WOOD_L), true)
	# Hook arm and the hanging lantern.
	var arm: PackedVector3Array = PackedVector3Array([Vector3(0.05, 3.0, 0.0), Vector3(0.05, 3.5, 0.0), Vector3(0.4, 3.65, 0.0), Vector3(0.8, 3.5, 0.0)])
	K.path_tube(kit, arm, 0.06, 0.04, K.mt(WOOD_D), 5)
	kit.cylinder(Vector3(0.8, 3.5, 0.0), Vector3(0.8, 3.2, 0.0), 0.02, 0.02, 4, K.me("#8FA0C4"), false, true)
	var c: Vector3 = Vector3(0.8, 2.9, 0.0)
	kit.block(c - Vector3(0.22, 0.28, 0.22), c + Vector3(0.22, 0.28, 0.22), K.gw("#FFB347"), 0.0)
	for sx: float in [-0.22, 0.22]:
		for sz: float in [-0.22, 0.22]:
			K.sb(kit, c + Vector3(sx - 0.025, -0.3, sz - 0.025), c + Vector3(sx + 0.025, 0.3, sz + 0.025), K.mt(WOOD_D))
	kit.lathe(Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.3, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.32, 0.0), Vector2(0.0, 0.25)]), 4, K.mt(WOOD_D), false, PI * 0.25)
	kit.cylinder(c + Vector3(0.0, -0.32, 0.0), c + Vector3(0.0, -0.4, 0.0), 0.22, 0.12, 4, K.mt(WOOD_D), true, false)
	# A tiny ghost wisp riding the lantern.
	kit.sphere(Vector3(0.8, 2.2, 0.0), 0.13, K.gw("#E8DFFF"), 7, 5, true, Vector3(1.0, 1.3, 1.0))


static func _cauldron(kit: MeshKit) -> void:
	var iron: Color = K.gl("#2E2650")
	# Logs and flames.
	for i: int in 4:
		var a: float = PI * 0.5 * float(i) + 0.3
		kit.cylinder(Vector3(cos(a) * 1.3, 0.15, sin(a) * 1.3), Vector3(-cos(a) * 1.3, 0.15, -sin(a) * 1.3), 0.14, 0.12, 6, K.mt("#6B4A3A"), true, true)
	for f: int in 6:
		var a2: float = TAU * float(f) / 6.0
		var d: float = 0.5 if f % 2 == 0 else 0.25
		kit.cylinder(Vector3(cos(a2) * d, 0.2, sin(a2) * d), Vector3(cos(a2) * d * 0.5, 0.9 + 0.3 * float(f % 3), sin(a2) * d * 0.5), 0.22, 0.0, 5, K.gw("orange") if f % 2 == 0 else K.gw("yellow"), true, false)
	# Legs, belly and rim.
	for l: int in 3:
		var a3: float = TAU * float(l) / 3.0 + 0.5
		kit.cylinder(Vector3(cos(a3) * 0.7, 0.0, sin(a3) * 0.7), Vector3(cos(a3) * 0.85, 0.9, sin(a3) * 0.85), 0.14, 0.1, 5, iron, true, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.6, 0.0), Vector2(1.1, 0.5), Vector2(1.35, 1.0), Vector2(1.3, 1.5), Vector2(1.38, 1.6), Vector2(1.2, 1.65), Vector2(1.12, 1.55)]), 14, iron, true)
	K.torus(kit, Vector3(0.0, 2.35, 0.0), 1.27, 0.09, K.me("#6C6296"), Vector3.UP, 14, 4)
	# Bright brew with bubbles.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, 0.0)), PackedVector2Array([Vector2(1.15, 0.0), Vector2(0.0, 0.06)]), 14, K.gw(GLOW_G), true)
	var bub: Array[Vector3] = [Vector3(-0.4, 2.35, 0.2), Vector3(0.3, 2.4, -0.3), Vector3(0.5, 2.32, 0.4), Vector3(-0.1, 2.5, -0.1), Vector3(-0.6, 2.3, -0.5)]
	var sizes: Array[float] = [0.22, 0.17, 0.12, 0.1, 0.14]
	for i2: int in bub.size():
		kit.sphere(bub[i2], sizes[i2], K.gw("#C9FFC0"), 7, 5, true)
	for j: int in 3:
		kit.sphere(Vector3(0.3 - 0.35 * float(j), 3.2 + 0.5 * float(j), 0.1 * float(j)), 0.25 - 0.04 * float(j), K.mt("#E8DFFF"), 7, 5, true)
	# A long wooden spoon and a handle hook.
	K.beam(kit, Vector3(-0.2, 2.0, 0.1), Vector3(1.0, 3.6, 0.5), 0.05, K.mt(WOOD_L))
	for hx: float in [-1.0, 1.0]:
		K.torus(kit, Vector3(hx * 1.36, 2.0, 0.0), 0.15, 0.04, iron, Vector3.RIGHT, 8, 4)


static func _twisted_tree(kit: MeshKit) -> void:
	var bark: Color = K.mt("#5E4A82")
	var bark_l: Color = K.mt("#7C66A6")
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in 8:
		var t: float = float(i) / 7.0
		pts.append(Vector3(0.45 * sin(t * 6.0) * (1.0 - t * 0.4), -0.1 + 4.2 * t, 0.45 * cos(t * 6.0) * (1.0 - t * 0.4)))
	K.path_tube(kit, pts, 0.5, 0.15, bark, 7)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 0.0), Vector2(0.55, 0.35), Vector2(0.4, 0.7)]), 7, bark, true)
	# Reaching branches, each a short curved tube.
	var tips: Array[Vector3] = [Vector3(1.7, 4.4, 0.6), Vector3(-1.6, 4.9, -0.4), Vector3(0.5, 5.5, 1.7), Vector3(-0.3, 4.2, -1.8), Vector3(1.2, 5.2, -1.2), Vector3(-1.4, 3.6, 1.3)]
	for k: int in tips.size():
		var start: Vector3 = pts[3 + k % 4]
		var mid: Vector3 = start.lerp(tips[k], 0.5) + Vector3(0.0, 0.5, 0.0)
		K.path_tube(kit, PackedVector3Array([start, mid, tips[k]]), 0.16, 0.04, bark_l if k % 2 == 0 else bark, 5)
		# Twigs and a few orange leaves.
		var d: Vector3 = (tips[k] - mid).normalized()
		K.path_tube(kit, PackedVector3Array([mid, mid + Vector3(d.z, 0.5, -d.x) * 0.6]), 0.05, 0.02, bark, 4)
		kit.sphere(tips[k] + Vector3(0.0, 0.1, 0.0), 0.2, K.mt("orange"), 6, 4, true, Vector3(1.0, 0.6, 1.0))
		kit.sphere(mid + Vector3(0.0, 0.25, 0.0), 0.15, K.mt("#FFB347"), 6, 4, true, Vector3(1.0, 0.6, 1.0))
	# A knot hole with two friendly glowing eyes, and a hanging lantern.
	kit.sphere(Vector3(0.0, 1.2, 0.62), 0.3, K.mt("#2A2250"), 8, 6, true, Vector3(0.8, 1.1, 0.3))
	kit.sphere(Vector3(-0.08, 1.25, 0.76), 0.05, K.gw(MOON), 5, 3, true)
	kit.sphere(Vector3(0.1, 1.25, 0.76), 0.05, K.gw(MOON), 5, 3, true)
	kit.cylinder(tips[0] + Vector3(-0.4, -0.2, 0.0), tips[0] + Vector3(-0.4, -0.75, 0.0), 0.015, 0.015, 3, K.me("#8FA0C4"), false, true)
	kit.block(tips[0] + Vector3(-0.55, -1.1, -0.15), tips[0] + Vector3(-0.25, -0.75, 0.15), K.gw("#FFB347"), 0.0)


static func _willow(kit: MeshKit) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.65, 0.0), Vector2(0.4, 0.4), Vector2(0.3, 1.4), Vector2(0.24, 3.0)]), 7, K.mt("#6A5690"), true)
	var blobs: Array[Array] = [[Vector3(0.0, 4.2, 0.0), 1.9, "#3AA49A"], [Vector3(1.0, 3.9, 0.5), 1.3, "#2F9890"], [Vector3(-1.0, 4.0, -0.4), 1.3, "#4DB8A6"], [Vector3(0.0, 4.9, 0.2), 1.1, "#7ADBB8"]]
	for i: int in blobs.size():
		var b: Array = blobs[i]
		K.blob(kit, b[0], float(b[1]), K.mt(str(b[2])), 700 + i, Vector3(1.2, 0.7, 1.2), 8, 5)
	# Hanging ribbons of leaves.
	for k: int in 36:
		var a: float = float(k) * 2.399
		var r: float = 0.9 + 1.2 * fposmod(float(k) * 0.618, 1.0)
		var len: float = 1.9 + 1.3 * fposmod(float(k) * 0.37, 1.0)
		var top: Vector3 = Vector3(cos(a) * r, 3.7 + 0.6 * (1.0 - r / 2.1), sin(a) * r)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-out.z, 0.0, out.x) * 0.11
		var c: Color = K.mt("#5CC9A6") if k % 3 == 0 else (K.mt("#3DB39A") if k % 3 == 1 else K.mt("#8EE0B8"))
		var prev: Vector3 = top
		for seg: int in range(1, 4):
			var t: float = float(seg) / 3.0
			var p: Vector3 = top + out * (0.35 * sin(t * PI * 0.8)) + Vector3(0.0, -len * t, 0.0)
			var w: float = 1.0 - 0.6 * t
			kit.quad_flat(prev - side * (1.0 - 0.6 * float(seg - 1) / 3.0 * 0.0), prev + side, p + side * w, p - side * w, c, out)
			kit.quad_flat(prev - side, prev + side, p + side * w, p - side * w, c, -out)
			prev = p
	for f: int in 6:
		var fa: float = float(f) * 1.1
		kit.sphere(Vector3(cos(fa) * 2.2, 1.0 + 0.4 * float(f % 3), sin(fa) * 2.2), 0.07, K.gw(MOON), 5, 3, true)


const WP = preload("res://src/models/scenery/wall_parts.gd")


## Crooked boards from x0 to x1, each leaning a little, 2.3 to 2.75 tall.
static func _boards(kit: MeshKit, x0: float, x1: float, seed_value: int) -> void:
	var tones: Array[String] = [WOOD, WOOD_D, WOOD_L, WOOD]
	var n: int = int(roundf((x1 - x0) / 0.2))
	for i: int in n:
		var x: float = x0 + 0.1 + 0.2 * float(i)
		var lean: float = 0.06 * sin(float(i + seed_value) * 2.3)
		var top: float = 2.5 + 0.22 * sin(float(i + seed_value) * 1.7)
		var c: Color = K.mt(tones[i % 4])
		kit.box(Transform3D(Basis(Vector3.BACK, lean), Vector3(x, top * 0.5, 0.0)), Vector3(0.1, top * 0.5, 0.07), c, 0.0)
		for zf: float in [0.071, -0.071]:
			kit.tri_flat(Vector3(x - 0.1, top, zf), Vector3(x + 0.1, top, zf), Vector3(x, top + 0.2, zf), c, Vector3(0.0, 0.0, signf(zf)))


## A crooked doorway, 2.4 m wide, under a pointed gable of leaning beams, with
## a green lit hall behind, one warped leaf ajar and a glowing pumpkin lamp each
## side. Open to the ground.
static func _wall_door(kit: MeshKit) -> void:
	_boards(kit, -2.0, -1.2, 0)
	_boards(kit, 1.2, 2.0, 3)
	# A peaked frame over the opening, both faces.
	for zs: float in [1.0, -1.0]:
		var z: float = 0.1 * zs
		K.beam(kit, Vector3(-1.3, 2.3, z), Vector3(0.0, 3.0, z), 0.07, K.mt(WOOD_D))
		K.beam(kit, Vector3(1.3, 2.3, z), Vector3(0.0, 3.0, z), 0.07, K.mt(WOOD_D))
		K.sb(kit, Vector3(-1.3, 2.3, minf(z - 0.03, z + 0.03)), Vector3(1.3, 2.4, maxf(z - 0.03, z + 0.03)), K.mt(WOOD_D))
	for sx: float in [-1.2, 1.2]:
		K.sb(kit, Vector3(sx - 0.09, 0.0, -0.14), Vector3(sx + 0.09, 2.4, 0.14), K.mt(WOOD_D))
	# A warped door leaf, ajar on the left.
	var yaw: Basis = Basis(Vector3.UP, -0.45)
	kit.box(Transform3D(yaw, Vector3(-1.2 + 0.5 * cos(0.45), 1.1, 0.22 + 0.5 * sin(0.45))), Vector3(0.5, 1.1, 0.04), K.mt(WOOD_L), 0.0)
	# Pumpkin lamps on posts, glowing orange.
	for sd: float in [1.0, -1.0]:
		for lx: float in [-1.6, 1.6]:
			K.sb(kit, Vector3(lx - 0.04, 0.0, 0.3 * sd - 0.04), Vector3(lx + 0.04, 1.2, 0.3 * sd + 0.04), K.mt(WOOD_D))
			kit.sphere(Vector3(lx, 1.38, 0.3 * sd), 0.22, K.gw("#FFA23A"), 6, 3, true, Vector3(1.0, 0.85, 1.0))
	WP.door_light(kit, 1.11, 2.3, K.gw("#B8FFB0"), true, 0.1)
	K.wall_posts(kit, 0.24, K.mt(WOOD_D))


## A top trim: a crooked gutter of slate with little pumpkin finials and three
## spouts, standing on the wall top.
static func _edge_gutter(kit: MeshKit) -> void:
	K.sb(kit, Vector3(-2.0, 0.0, -0.16), Vector3(2.0, 0.14, 0.16), K.mt(WOOD_D))
	K.sb(kit, Vector3(-2.0, 0.14, 0.1), Vector3(2.0, 0.34, 0.16), K.mt(SLATE_B))
	K.sb(kit, Vector3(-2.0, 0.14, -0.16), Vector3(2.0, 0.34, -0.1), K.mt(SLATE_B))
	for i: int in 5:
		var x: float = -1.6 + 0.8 * float(i)
		kit.box(Transform3D(Basis(Vector3.BACK, 0.12 * sin(float(i) * 2.0)), Vector3(x, 0.52, 0.0)), Vector3(0.05, 0.18, 0.05), K.mt(WOOD_D), 0.0)
		kit.sphere(Vector3(x, 0.78, 0.0), 0.17, K.gl(PUMPKIN), 6, 3, true, Vector3(1.0, 0.85, 1.0))
	for sx: float in [-1.2, 0.0, 1.2]:
		kit.tri_flat(Vector3(sx - 0.1, 0.14, 0.17), Vector3(sx + 0.1, 0.14, 0.17), Vector3(sx, -0.1, 0.17), K.mt(SLATE_C), Vector3.BACK)
		kit.tri_flat(Vector3(sx - 0.1, 0.14, -0.17), Vector3(sx + 0.1, 0.14, -0.17), Vector3(sx, -0.1, -0.17), K.mt(SLATE_C), Vector3.FORWARD)
