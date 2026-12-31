# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Candy land set: glossy pink, mint and white with yellow, violet and orange
## sweets, chocolate brown and wafer gold. Walls are 3.0 tall, roofs sit on
## y = 3.0.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const PINK: String = "#FF8FC4"
const HOT: String = "#E83E9C"
const MINT: String = "#4EDBA6"
const CHOC: String = "#7A4A2E"
const WAFER_A: String = "#F3CE8C"
const WAFER_B: String = "#E3B26A"
const SPRINKLES: Array[String] = ["#FF4D5A", "#FFD02E", "#38B6FF", "#4EDBA6", "#8450E6", "#FF9326"]


static func build(id: String, _style: ModelStyle, params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var posts: bool = bool(params.get("posts", true))
	match id:
		"candy_wall_wafer":
			_wall_wafer(kit)
		"candy_wall_frosting":
			_wall_frosting(kit)
		"candy_roof_icing":
			_roof_icing(kit, posts)
		"candy_roof_gumdrop":
			_roof_gumdrop(kit, posts)
		"candy_lollipop":
			_lollipop(kit)
		"candy_cane_arch":
			_cane_arch(kit)
		"candy_cupcake_house":
			_cupcake_house(kit)
		"candy_gummy_bear":
			_gummy_bear(kit)
		"candy_lollipop_tree":
			_lollipop_tree(kit)
		"candy_floss_tree":
			_floss_tree(kit)
		"candy_wall_door":
			_wall_door(kit)
		"candy_wall_window":
			_wall_window(kit)
		"candy_edge_icing":
			_edge_icing(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _sprinkle(kit: MeshKit, p: Vector3, yaw: float, i: int) -> void:
	kit.box(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0.09, 0.025, 0.025), K.gl(SPRINKLES[i % SPRINKLES.size()]), 0.0)


static func _wall_wafer(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.22), Vector3(2.0, 2.65, 0.22), K.mt(WAFER_B), 0.03)
	var cells: Array[Color] = [K.mt(WAFER_A), K.mt("#F8DBA0")]
	K.grid_quad(kit, Vector3(-1.96, 0.1, 0.225), Vector3(1.96, 0.1, 0.225), Vector3(1.96, 2.6, 0.225), Vector3(-1.96, 2.6, 0.225), 5, 10, cells, Vector3.BACK, false, 0.012)
	K.grid_quad(kit, Vector3(-1.96, 0.1, -0.225), Vector3(1.96, 0.1, -0.225), Vector3(1.96, 2.6, -0.225), Vector3(-1.96, 2.6, -0.225), 5, 10, cells, Vector3.FORWARD, false, 0.012)
	# Chocolate coating on top with drips and sprinkles.
	kit.block(Vector3(-2.02, 2.65, -0.3), Vector3(2.02, 3.0, 0.3), K.gl(CHOC), 0.08, 1)
	for i: int in 9:
		var x: float = -1.8 + 0.45 * float(i)
		var len: float = 0.25 + 0.3 * fposmod(float(i) * 0.71, 1.0)
		for zs: float in [1.0, -1.0]:
			kit.cylinder(Vector3(x, 2.7, zs * 0.3), Vector3(x, 2.65 - len, zs * 0.3), 0.07, 0.07, 4, K.gl(CHOC), false, true)
			kit.sphere(Vector3(x, 2.65 - len, zs * 0.3), 0.09, K.gl(CHOC), 5, 3, true)
	for k: int in 12:
		_sprinkle(kit, Vector3(-1.8 + 0.33 * float(k), 3.02, 0.12 * sin(float(k) * 2.0)), float(k) * 1.3, k)
	K.wall_posts(kit, 0.34, K.gl("#FFF1D6"))


static func _wall_frosting(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.3), Vector3(2.0, 0.9, 0.3), K.gl(PINK), 0.1, 1)
	kit.block(Vector3(-2.0, 0.9, -0.3), Vector3(2.0, 1.25, 0.3), K.gl("#FFF1D6"), 0.08, 1)
	kit.block(Vector3(-2.0, 1.25, -0.3), Vector3(2.0, 2.15, 0.3), K.gl(PINK), 0.1, 1)
	kit.block(Vector3(-2.0, 2.15, -0.3), Vector3(2.0, 2.5, 0.3), K.gl("#FFF1D6"), 0.08, 1)
	# White frosting top with round drips.
	kit.block(Vector3(-2.02, 2.5, -0.34), Vector3(2.02, 2.8, 0.34), K.gl("white"), 0.1, 1)
	for i: int in 6:
		var x: float = -1.75 + 0.7 * float(i)
		var len: float = 0.2 + 0.25 * fposmod(float(i) * 0.61, 1.0)
		for zs: float in [1.0, -1.0]:
			kit.cylinder(Vector3(x, 2.6, zs * 0.34), Vector3(x, 2.45 - len, zs * 0.34), 0.09, 0.09, 4, K.gl("white"), false, true)
			kit.sphere(Vector3(x, 2.45 - len, zs * 0.34), 0.11, K.gl("white"), 5, 3, true)
	for j: int in 4:
		var rx: float = -1.5 + 1.0 * float(j)
		kit.sphere(Vector3(rx, 3.0, 0.0), 0.24, K.gl("white"), 7, 5, true, Vector3(1.0, 1.2, 1.0))
		kit.sphere(Vector3(rx, 3.2, 0.0), 0.15, K.gl("white"), 6, 4, true, Vector3(1.0, 1.1, 1.0))
	for ch: float in [-1.2, 1.2]:
		kit.sphere(Vector3(ch, 3.35, 0.0), 0.2, K.gl("red"), 7, 5, true)
		kit.cylinder(Vector3(ch, 3.5, 0.0), Vector3(ch + 0.12, 3.8, 0.0), 0.02, 0.02, 3, K.mt("#3FA34D"), false, true)
	for k: int in 10:
		var zs2: float = 0.32 if k % 2 == 0 else -0.32
		_sprinkle(kit, Vector3(-1.85 + 0.4 * float(k), 0.45 + 0.9 * float((k * 7) % 3), zs2), 0.3 * float(k), k)
	K.wall_posts(kit, 0.35, K.gl("#FFF1D6"))


static func _roof_icing(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.gl("white"), K.gl("hot_pink"))
	kit.block(Vector3(-2.1, 3.0, -2.1), Vector3(2.1, 3.35, 2.1), K.mt(PINK), 0.08, 1)
	# Scalloped white icing around the edge.
	for i: int in 4:
		var t: float = -1.5 + 1.0 * float(i)
		for p: Vector3 in [Vector3(t, 3.0, 2.1), Vector3(t, 3.0, -2.1), Vector3(2.1, 3.0, t), Vector3(-2.1, 3.0, t)]:
			kit.sphere(p + Vector3(0.0, 0.12, 0.0), 0.5, K.gl("white"), 6, 3, true, Vector3(1.0, 0.65, 1.0))
	kit.block(Vector3(-2.0, 3.35, -2.0), Vector3(2.0, 3.45, 2.0), K.mt("white"), 0.04)
	# Piped rosettes: stacked rings that get smaller, with a cherry on the big one.
	var spots: Array[Vector3] = [Vector3(0.0, 3.45, 0.0), Vector3(-1.1, 3.45, -1.1), Vector3(1.1, 3.45, -1.1), Vector3(-1.1, 3.45, 1.1), Vector3(1.1, 3.45, 1.1)]
	for s: int in spots.size():
		var big: float = 0.75 if s == 0 else 0.5
		var cols: Array[String] = [PINK, "white", MINT, "yellow", "violet"]
		for lv: int in (3 if s == 0 else 2):
			var r: float = big * (1.0 - 0.28 * float(lv))
			kit.lathe(Transform3D(Basis.IDENTITY, spots[s] + Vector3(0.0, big * 0.32 * float(lv), 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r * 1.05, big * 0.15), Vector2(r * 0.85, big * 0.34), Vector2(0.0, big * 0.36)]), 7, K.gl(cols[(s + lv) % cols.size()]), true, float(lv) * 0.3)
		if s == 0:
			kit.sphere(spots[s] + Vector3(0.0, big * 1.3, 0.0), 0.26, K.gl("red"), 8, 5, true)
			kit.sphere(spots[s] + Vector3(0.08, big * 1.42, 0.12), 0.07, K.gl("white"), 5, 3, true)
	for k: int in 10:
		_sprinkle(kit, Vector3(-1.8 + 0.4 * float(k), 3.47, -1.6 + 0.9 * float((k * 5) % 4) - 0.2), float(k) * 0.9, k)
	if not posts:
		K.roof_fit(kit, K.gl("white"))


static func _roof_gumdrop(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.gl("white"), K.gl("hot_pink"))
	kit.block(Vector3(-2.15, 3.0, -2.15), Vector3(2.15, 3.3, 2.15), K.mt("#FFF1D6"), 0.08, 1)
	for k: int in 8:
		var t: float = -1.85 + 0.53 * float(k)
		kit.sphere(Vector3(t, 3.0, 2.12), 0.16, K.gl(SPRINKLES[k % 6]), 4, 2, true)
	var cols: Array[String] = ["red", "yellow", MINT, "violet", "orange", PINK, "sky", HOT, "yellow"]
	var n: int = 0
	for gz: int in 3:
		for gx: int in 3:
			var c: Vector3 = Vector3(-1.3 + 1.3 * float(gx), 3.3, -1.3 + 1.3 * float(gz))
			var h: float = 0.62 + 0.2 * float((gx + gz * 2) % 3)
			var col: Color = K.gl(cols[n % cols.size()])
			kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.62, 0.0), Vector2(0.56, h * 0.45), Vector2(0.3, h * 0.88), Vector2(0.0, h)]), 6, col, true)
			if n % 2 == 0:
				K.bulb(kit, c + Vector3(0.18, h * 0.7, 0.3), 0.05, K.gw("white"))
			n += 1
	if not posts:
		K.roof_fit(kit, K.gl("white"))


## A swirl disc facing +Z, both sides, with a rim.
static func _swirl_disc(kit: MeshKit, center: Vector3, r: float, c1: Color, c2: Color) -> void:
	var rings: int = 4
	var cols: PackedColorArray = PackedColorArray([c1, c2])
	for ring: int in rings:
		var r0: float = r * float(ring) / float(rings)
		var r1: float = r * float(ring + 1) / float(rings)
		var ph: float = float(ring) * 0.62
		var front: Transform3D = Transform3D(ContentUtil.face_south(), center + Vector3(0.0, 0.0, 0.07))
		var back: Transform3D = Transform3D(ContentUtil.face_south(), center + Vector3(0.0, 0.0, -0.07))
		kit.lathe(front, PackedVector2Array([Vector2(r1, 0.0), Vector2(r0, 0.0)]), 12, c1, false, ph, cols)
		kit.lathe(back, PackedVector2Array([Vector2(r0, 0.0), Vector2(r1, 0.0)]), 12, c1, false, ph, cols)
	K.torus(kit, center, r, 0.09, K.gl("white"), Vector3.BACK, 16, 5)


static func _lollipop(kit: MeshKit) -> void:
	kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 2.2, 0.0), 0.08, 0.08, 8, K.gl("white"), true, true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.4, 0.2), Vector2(0.0, 0.28)]), 8, K.gl(MINT), true)
	_swirl_disc(kit, Vector3(0.0, 2.95, 0.0), 0.95, K.gl(HOT), K.gl("white"))
	# A bow on the stick.
	for s: float in [-1.0, 1.0]:
		kit.lathe(Transform3D(Basis(Vector3.BACK, s * PI * 0.5), Vector3(0.0, 1.7, 0.1)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.16, 0.12), Vector2(0.22, 0.34), Vector2(0.0, 0.4)]), 6, K.gl("yellow"), true)
	kit.sphere(Vector3(0.0, 1.7, 0.1), 0.1, K.gl("yellow"), 6, 4, true)
	kit.cylinder(Vector3(0.0, 1.7, 0.1), Vector3(-0.1, 1.2, 0.2), 0.03, 0.03, 4, K.gl("yellow"), false, true)
	kit.cylinder(Vector3(0.0, 1.7, 0.1), Vector3(0.12, 1.25, 0.2), 0.03, 0.03, 4, K.gl("yellow"), false, true)


static func _cane_arch(kit: MeshKit) -> void:
	var pts: Array[Vector3] = []
	for i: int in 4:
		pts.append(Vector3(-1.5, 0.0 + 0.6 * float(i), 0.0))
	for j: int in 13:
		var a: float = PI - PI * float(j) / 12.0
		pts.append(Vector3(cos(a) * 1.5, 1.8 + sin(a) * 1.5, 0.0))
	for k: int in range(1, 4):
		pts.append(Vector3(1.5, 1.8 - 0.6 * float(k), 0.0))
	var sc: PackedColorArray = PackedColorArray()
	for s: int in 8:
		sc.append(K.gl("red") if s % 2 == 0 else K.gl("white"))
	for i2: int in pts.size() - 1:
		var a2: Vector3 = pts[i2]
		var b2: Vector3 = pts[i2 + 1]
		if a2.distance_to(b2) < 0.01:
			continue
		var len: float = a2.distance_to(b2)
		kit.lathe(MeshKit.frame_between(a2, b2), PackedVector2Array([Vector2(0.17, 0.0), Vector2(0.17, len * 1.02)]), 8, K.gl("red"), true, float(i2) * 0.55, sc)
	for fx: float in [-1.5, 1.5]:
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(fx, 0.0, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.45, 0.18), Vector2(0.3, 0.38), Vector2(0.0, 0.42)]), 10, K.gl(MINT) if fx < 0.0 else K.gl("yellow"), true)
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.55, -0.05)), 0.32, 0.1, K.gl("yellow"))
	for t: int in 5:
		var a3: float = PI * (0.15 + 0.7 * float(t) / 4.0)
		K.bulb(kit, Vector3(cos(a3) * 1.5, 1.8 + sin(a3) * 1.5, 0.22), 0.08, K.gw(SPRINKLES[t % 6]))


static func _cupcake_house(kit: MeshKit) -> void:
	var sc: PackedColorArray = PackedColorArray()
	for s: int in 16:
		sc.append(K.gl(MINT) if s % 2 == 0 else K.gl("white"))
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(2.4, 0.0), Vector2(3.25, 3.0), Vector2(0.0, 3.0)]), 16, K.gl(MINT), false, 0.0, sc)
	# Frosting swirl in four tiers.
	var tiers: Array[Vector3] = [Vector3(3.45, 3.0, 1.0), Vector3(2.7, 3.85, 0.95), Vector3(1.9, 4.7, 0.9), Vector3(1.1, 5.5, 0.8)]
	for i: int in tiers.size():
		var t: Vector3 = tiers[i]
		var col: Color = K.gl(PINK) if i % 2 == 0 else K.gl("#FFD9EC")
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, t.y, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(t.x * 0.9, 0.0), Vector2(t.x, t.z * 0.3), Vector2(t.x * 0.92, t.z * 0.7), Vector2(t.x * 0.7, t.z), Vector2(0.0, t.z * 1.05)]), 14, col, true, float(i) * 0.4)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.2, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.3, 0.4), Vector2(0.0, 0.8)]), 10, K.gl(PINK), true)
	kit.sphere(Vector3(0.0, 7.1, 0.0), 0.5, K.gl("red"), 10, 7, true)
	kit.sphere(Vector3(0.16, 7.28, 0.22), 0.12, K.gl("white"), 6, 4, true)
	kit.cylinder(Vector3(0.0, 7.55, 0.0), Vector3(0.3, 7.95, 0.0), 0.04, 0.03, 4, K.mt("#3FA34D"), false, true)
	# Door, windows, steps.
	kit.block(Vector3(-0.65, 0.0, 2.35), Vector3(0.65, 1.8, 2.75), K.gl(CHOC), 0.05)
	kit.sphere(Vector3(0.0, 1.8, 2.55), 0.65, K.gl(CHOC), 10, 6, true, Vector3(1.0, 0.8, 0.35))
	kit.sphere(Vector3(0.42, 0.9, 2.78), 0.08, K.me("gold"), 6, 4, true)
	for a: float in [-0.9, 0.9]:
		var p: Vector3 = Vector3(sin(a) * 2.75, 1.9, cos(a) * 2.75)
		kit.cylinder(p, p + Vector3(sin(a), 0.0, cos(a)) * 0.2, 0.45, 0.45, 10, K.gs("#BDEBFF"), true, true)
		K.torus(kit, p + Vector3(sin(a), 0.0, cos(a)) * 0.2, 0.45, 0.08, K.gl("white"), Vector3(sin(a), 0.0, cos(a)), 10, 5)
	kit.cylinder(Vector3(0.0, 0.0, 3.3), Vector3(0.0, 0.16, 3.3), 0.7, 0.7, 10, K.mt(WAFER_A), true, true)
	kit.cylinder(Vector3(0.0, 0.0, 2.95), Vector3(0.0, 0.32, 2.95), 0.6, 0.6, 10, K.mt(WAFER_B), true, true)
	# Gumdrops and sprinkles.
	var cols: Array[String] = ["red", "yellow", "violet", "orange", "sky", "yellow"]
	for g: int in 6:
		var ga: float = 0.9 + float(g) * 0.95
		var gp: Vector3 = Vector3(sin(ga) * 3.2, 0.0, cos(ga) * 3.2)
		kit.lathe(Transform3D(Basis.IDENTITY, gp), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(0.35, 0.3), Vector2(0.0, 0.5)]), 8, K.gl(cols[g]), true)
	for k: int in 10:
		var a2: float = float(k) * 0.65
		_sprinkle(kit, Vector3(cos(a2) * 2.3, 3.95 + 0.0, sin(a2) * 2.3), a2 + 1.0, k)
		kit.sphere(Vector3(cos(a2 + 0.3) * 1.5, 4.9, sin(a2 + 0.3) * 1.5), 0.07, K.me("gold") if k % 2 == 0 else K.gl("white"), 5, 3, true)


static func _gummy_bear(kit: MeshKit) -> void:
	var red: Color = K.gl("#FF4B5E")
	var lite: Color = K.gl("#FF8A96")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 0.0), Vector2(0.85, 0.15), Vector2(0.0, 0.2)]), 10, K.gl("white"), true)
	kit.sphere(Vector3(0.0, 1.0, 0.0), 0.7, red, 9, 6, true, Vector3(1.0, 1.15, 0.9))
	kit.sphere(Vector3(0.0, 1.0, 0.45), 0.4, lite, 8, 5, true, Vector3(1.0, 1.1, 0.5))
	kit.sphere(Vector3(0.0, 2.0, 0.0), 0.5, red, 9, 6, true)
	for ex: float in [-0.36, 0.36]:
		kit.sphere(Vector3(ex, 2.42, -0.02), 0.2, red, 7, 5, true, Vector3(1.0, 1.0, 0.7))
		kit.sphere(Vector3(ex, 2.42, 0.08), 0.11, lite, 7, 5, true, Vector3(1.0, 1.0, 0.5))
	kit.sphere(Vector3(0.0, 1.9, 0.42), 0.22, lite, 8, 6, true, Vector3(1.0, 0.8, 0.8))
	kit.sphere(Vector3(0.0, 1.95, 0.62), 0.07, K.gl("#6A1E3A"), 6, 4, true)
	for ex2: float in [-0.18, 0.18]:
		kit.sphere(Vector3(ex2, 2.1, 0.42), 0.075, K.gl("white"), 7, 5, true)
		kit.sphere(Vector3(ex2, 2.1, 0.48), 0.04, K.gl("#2A2250"), 5, 3, true)
	for k: int in 5:
		var a: float = PI * (0.25 + 0.5 * float(k) / 4.0)
		kit.sphere(Vector3(-cos(a) * 0.18, 1.82 - sin(a) * 0.08, 0.48), 0.025, K.gl("#6A1E3A"), 4, 3, true)
	for sx: float in [-1.0, 1.0]:
		kit.sphere(Vector3(sx * 0.75, 1.3, 0.1), 0.26, red, 7, 5, true, Vector3(0.8, 1.4, 0.8), Basis(Vector3.BACK, sx * 0.5))
		kit.sphere(Vector3(sx * 0.4, 0.35, 0.2), 0.3, red, 7, 5, true, Vector3(1.0, 1.1, 1.2))
	# A glint on the belly and head.
	kit.sphere(Vector3(-0.3, 1.3, 0.55), 0.09, K.gw("white"), 5, 3, true, Vector3(0.6, 1.4, 0.4))
	kit.sphere(Vector3(-0.2, 2.25, 0.4), 0.06, K.gw("white"), 5, 3, true, Vector3(0.6, 1.4, 0.4))


static func _lollipop_tree(kit: MeshKit) -> void:
	var sc: PackedColorArray = PackedColorArray()
	for s: int in 8:
		sc.append(K.gl("white") if s % 2 == 0 else K.gl(HOT))
	var pts: Array[Vector3] = [Vector3(0.0, -0.05, 0.0), Vector3(0.05, 0.6, 0.0), Vector3(-0.04, 1.2, 0.0), Vector3(0.0, 1.8, 0.0), Vector3(0.0, 2.3, 0.0)]
	for i: int in 4:
		var len: float = pts[i].distance_to(pts[i + 1])
		kit.lathe(MeshKit.frame_between(pts[i], pts[i + 1]), PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.1, len * 1.02)]), 8, K.gl("white"), true, float(i) * 0.7, sc)
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in 9:
		var phi: float = PI * float(j) / 8.0
		prof.append(Vector2(0.95 * sin(phi), -0.95 * cos(phi)))
	var sc2: PackedColorArray = PackedColorArray()
	for s2: int in 10:
		sc2.append(K.gl(MINT) if s2 % 2 == 0 else K.gl("white"))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.15, 0.0)), prof, 10, K.gl(MINT), true, 0.0, sc2)
	for g: int in 3:
		var a: float = float(g) * 2.1
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.7, 0.0, sin(a) * 0.7)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.28, 0.0), Vector2(0.24, 0.18), Vector2(0.0, 0.32)]), 7, K.gl(SPRINKLES[g]), true)
	K.bulb(kit, Vector3(0.45, 3.55, 0.75), 0.07, K.gw("white"))


static func _floss_tree(kit: MeshKit) -> void:
	var sc: PackedColorArray = PackedColorArray()
	for s: int in 8:
		sc.append(K.gl("white") if s % 2 == 0 else K.gl(PINK))
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.12, 0.0), Vector2(0.75, 1.9), Vector2(0.0, 1.9)]), 8, K.gl("white"), false, 0.0, sc)
	var blobs: Array[Array] = [
		[Vector3(0.0, 2.9, 0.0), 1.2, "#FFB3D9"], [Vector3(1.1, 2.6, 0.3), 0.8, "#A8DFFF"], [Vector3(-1.0, 2.7, -0.2), 0.85, "#D9B8FF"],
		[Vector3(0.2, 2.5, -1.1), 0.75, "#A8DFFF"], [Vector3(-0.3, 2.5, 1.1), 0.7, "#FFE5A8"], [Vector3(0.1, 3.85, 0.0), 0.85, "#FFB3D9"],
		[Vector3(-0.7, 3.6, 0.5), 0.55, "#D9B8FF"], [Vector3(0.8, 3.7, -0.4), 0.55, "#A8DFFF"],
	]
	for i: int in blobs.size():
		var b: Array = blobs[i]
		K.blob(kit, b[0], float(b[1]), K.mt(str(b[2])), 900 + i, Vector3.ONE, 9, 6, 0.16, -0.12, 0.12)
	for k: int in 8:
		var a: float = float(k) * 2.4
		K.bulb(kit, Vector3(cos(a) * 1.3, 2.7 + 0.15 * float(k), sin(a) * 1.3), 0.07, K.gw("white"))


const WP = preload("res://src/models/scenery/wall_parts.gd")
const CREAM: String = "#FFF1D6"
const WARM: String = "#FFD98A"


## Layers of frosting from x0 to x1, 0.3 half thick, up to y1.
static func _layers(kit: MeshKit, x0: float, x1: float, y1: float) -> void:
	kit.block(Vector3(x0, 0.0, -0.3), Vector3(x1, minf(0.9, y1), 0.3), K.gl(PINK), 0.0)
	if y1 > 0.9:
		kit.block(Vector3(x0, 0.9, -0.3), Vector3(x1, minf(1.25, y1), 0.3), K.gl(CREAM), 0.0)
	if y1 > 1.25:
		kit.block(Vector3(x0, 1.25, -0.3), Vector3(x1, minf(2.15, y1), 0.3), K.gl(PINK), 0.0)
	if y1 > 2.15:
		kit.block(Vector3(x0, 2.15, -0.3), Vector3(x1, y1, 0.3), K.gl(CREAM), 0.0)


## A candy doorway, 2.4 m wide: striped cane pillars, a frosting header with
## gumdrops, a big glowing sugar lamp each side and a warm lit shop behind.
## Open to the ground.
static func _wall_door(kit: MeshKit) -> void:
	_layers(kit, -2.0, -1.2, 2.5)
	_layers(kit, 1.2, 2.0, 2.5)
	kit.block(Vector3(-1.2, 2.2, -0.3), Vector3(1.2, 2.5, 0.3), K.gl(PINK), 0.0)
	kit.block(Vector3(-2.02, 2.5, -0.34), Vector3(2.02, 2.8, 0.34), K.gl("white"), 0.0)
	for sx: float in [-1.2, 1.2]:
		for k: int in 5:
			var c: Color = K.gl("red") if k % 2 == 0 else K.gl("white")
			K.sb(kit, Vector3(sx - 0.12, 0.44 * float(k), -0.32), Vector3(sx + 0.12, 0.44 * float(k + 1), 0.32), c)
	var drops: Array[Color] = [K.gl(MINT), K.gl("yellow"), K.gl(HOT), K.gl("violet"), K.gl("orange"), K.gl(MINT)]
	for j: int in 4:
		var gx: float = -0.9 + 0.6 * float(j)
		for zs: float in [1.0, -1.0]:
			kit.sphere(Vector3(gx, 2.1, 0.3 * zs), 0.11, drops[j], 5, 3, true, Vector3(1.0, 1.2, 1.0))
	for sd: float in [1.0, -1.0]:
		WP.lantern(kit, -1.6, 1.9, 0.26, sd, K.gl("white"), K.gw(WARM))
		WP.lantern(kit, 1.6, 1.9, 0.26, sd, K.gl("white"), K.gw(WARM))
	WP.door_light(kit, 1.08, 2.2, K.gw("#FFE49A"), true, 0.1)
	K.wall_posts(kit, 0.35, K.gl(CREAM))


## A frosting wall with a window framed in white icing with a gumdrop sill,
## a warm lit pane and icing drips on top.
static func _wall_window(kit: MeshKit) -> void:
	_layers(kit, -2.0, 2.0, 2.5)
	kit.block(Vector3(-2.02, 2.5, -0.34), Vector3(2.02, 2.8, 0.34), K.gl("white"), 0.0)
	WP.lit_pane(kit, -0.7, 0.7, 0.95, 2.05, 0.31, K.gw(WARM), K.gl("white"))
	WP.frame(kit, -0.7, 0.7, 0.95, 2.05, 0.35, 0.12, K.gl("white"), false)
	var drops: Array[Color] = [K.gl(MINT), K.gl("yellow"), K.gl(HOT), K.gl("violet"), K.gl("orange")]
	for j: int in 5:
		for zs: float in [1.0, -1.0]:
			kit.sphere(Vector3(-0.6 + 0.3 * float(j), 0.88, 0.37 * zs), 0.11, drops[j], 5, 3, true)
	for i: int in 5:
		var x: float = -1.6 + 0.8 * float(i)
		for zs2: float in [1.0, -1.0]:
			kit.cylinder(Vector3(x, 2.6, 0.34 * zs2), Vector3(x, 2.25, 0.34 * zs2), 0.08, 0.08, 4, K.gl("white"), false, true)
			kit.sphere(Vector3(x, 2.25, 0.34 * zs2), 0.1, K.gl("white"), 5, 2, true)
	K.wall_posts(kit, 0.35, K.gl(CREAM))


## A top trim: a white icing band with round gumdrops in a row and tiny
## sprinkles.
static func _edge_icing(kit: MeshKit) -> void:
	K.sb(kit, Vector3(-2.0, 0.0, -0.2), Vector3(2.0, 0.26, 0.2), K.gl("white"))
	K.sb(kit, Vector3(-2.0, 0.26, -0.15), Vector3(2.0, 0.34, 0.15), K.gl(PINK))
	var drops: Array[Color] = [K.gl(MINT), K.gl("yellow"), K.gl(HOT), K.gl("violet"), K.gl("orange")]
	for i: int in 8:
		var x: float = -1.75 + 0.5 * float(i)
		kit.sphere(Vector3(x, 0.5, 0.0), 0.2, drops[i % 5], 6, 3, true, Vector3(1.0, 1.25, 1.0))
	for k: int in 8:
		_sprinkle(kit, Vector3(-1.5 + 0.43 * float(k), 0.36, 0.1 * sin(float(k) * 2.0)), float(k) * 1.3, k)
