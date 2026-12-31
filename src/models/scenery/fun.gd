# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Pieces that make a park feel lived in, and are fun to place: a popcorn cart
## prop, a balloon arch, bunting between poles, a photo wall with holes for
## faces, a giant chair, three hedge animals, a fountain, a small stage and
## three roofs that stand over paths on their own posts (roofs sit on y = 3.0,
## so the posts here go from the ground to 3.0). Origin at the middle of the
## footprint on the ground, front +Z.

const K = preload("res://src/models/scenery/scenery_kit.gd")


static func build(id: String, _style: ModelStyle, _params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	match id:
		"popcorn_cart_prop":
			_popcorn_cart(kit)
		"balloon_arch":
			_balloon_arch(kit)
		"bunting_line":
			_bunting_line(kit)
		"photo_wall":
			_photo_wall(kit)
		"giant_chair":
			_giant_chair(kit)
		"hedge_rabbit":
			_hedge_rabbit(kit)
		"hedge_swan":
			_hedge_swan(kit)
		"hedge_elephant":
			_hedge_elephant(kit)
		"fountain_dancing":
			_fountain_dancing(kit)
		"stage_small":
			_stage(kit)
		"roof_path_shelter":
			_roof_shelter(kit)
		"roof_path_pergola":
			_roof_pergola(kit)
		"roof_path_glass":
			_roof_glass(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _flow(key: String) -> Color:
	return ModelStyle.flow(K.col(key))


# Popcorn cart ----------------------------------------------------------------

static func _popcorn_cart(kit: MeshKit) -> void:
	# Body, a counter with a rolled edge, and two big wheels.
	kit.block(Vector3(-0.5, 0.4, -0.38), Vector3(0.5, 0.95, 0.38), K.gl("red"), 0.05)
	kit.block(Vector3(-0.55, 0.92, -0.42), Vector3(0.55, 1.0, 0.42), K.gl("warm_white"), 0.03)
	kit.block(Vector3(-0.5, 0.45, 0.38), Vector3(0.5, 0.55, 0.4), K.gl("warm_white"), 0.0)
	kit.pictogram(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.4)), 0.19, K.gl("warm_white"), K.mt("red"), "star", K.me("gold"))
	for sx: float in [-1.0, 1.0]:
		var wk: MeshKit = MeshKit.new()
		K.wheel(wk, Vector3.ZERO, 0.4, 0.09, K.gl("navy"), K.me("gold"), 6)
		kit.append_kit(wk, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx * 0.57, 0.4, -0.05)))
	# Handle and a little foot at the front.
	kit.cylinder(Vector3(0.0, 0.5, -0.38), Vector3(0.0, 0.72, -0.8), 0.03, 0.03, 5, K.me("navy"), false, false)
	kit.cylinder(Vector3(-0.35, 0.0, 0.5), Vector3(-0.35, 0.4, 0.4), 0.03, 0.03, 4, K.me("navy"), false, false)
	kit.cylinder(Vector3(0.35, 0.0, 0.5), Vector3(0.35, 0.4, 0.4), 0.03, 0.03, 4, K.me("navy"), false, false)
	# Glass case with popcorn heaped over the top.
	kit.block(Vector3(-0.45, 1.0, -0.35), Vector3(0.45, 1.45, 0.35), K.gs("sky"), 0.03)
	var pop: Array[String] = ["warm_white", "#FFE9A8", "warm_white", "#FFDB7A"]
	for i: int in 12:
		var a: float = float(i) * 2.399
		var r: float = 0.1 + 0.3 * sqrt(float(i) / 12.0)
		kit.sphere(Vector3(cos(a) * r * 1.2, 1.5 + 0.08 * float(i % 3), sin(a) * r * 0.9), 0.12, K.mt(pop[i % 4]), 5, 3, true)
	# Pole and a striped umbrella.
	kit.cylinder(Vector3(0.0, 1.0, -0.15), Vector3(0.0, 2.2, -0.15), 0.03, 0.03, 5, K.me("gold"), false, false)
	var stripes: PackedColorArray = PackedColorArray([K.gl("red"), K.gl("warm_white")])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, -0.15)), PackedVector2Array([Vector2(0.8, 0.0), Vector2(0.76, 0.06), Vector2(0.4, 0.28), Vector2(0.0, 0.4)]), 8, K.gl("red"), true, 0.0, stripes)
	kit.sphere(Vector3(0.0, 2.42, -0.15), 0.07, K.me("gold"), 5, 3, true)
	for k: int in 8:
		var ang: float = TAU * float(k) / 8.0
		K.bulb(kit, Vector3(cos(ang) * 0.78, 1.99, -0.15 + sin(ang) * 0.78), 0.045, K.gw("yellow"))
	# Spilled kernels on the ground.
	for p: Vector3 in [Vector3(0.7, 0.04, 0.7), Vector3(0.45, 0.04, 0.85), Vector3(0.85, 0.04, 0.45)]:
		kit.sphere(p, 0.07, K.mt("warm_white"), 5, 3, true)


# Balloon arch -----------------------------------------------------------------

static func _balloon_arch(kit: MeshKit) -> void:
	var cols: Array[String] = ["red", "orange", "yellow", "mint", "sky", "violet", "hot_pink"]
	var cx: float = 0.0
	var n: int = 12
	for i: int in n:
		var t: float = float(i) / float(n - 1)
		var a: float = PI * t
		var px: float = cos(a) * 1.55 + cx
		var py: float = 0.5 + sin(a) * 2.5
		var c0: Color = K.gl(cols[i % cols.size()])
		var c1: Color = K.gl(cols[(i + 3) % cols.size()])
		kit.sphere(Vector3(px, py, 0.2), 0.46, c0, 6, 4, true, Vector3(1.0, 1.15, 1.0))
		kit.sphere(Vector3(px * 1.04 + 0.1, py + 0.12, -0.25), 0.38, c1, 6, 4, true, Vector3(1.0, 1.15, 1.0))
	# Little white balloons tucked in between.
	for j: int in n - 1:
		var t2: float = (float(j) + 0.5) / float(n - 1)
		var a2: float = PI * t2
		kit.sphere(Vector3(cos(a2) * 1.55, 0.5 + sin(a2) * 2.5, 0.0), 0.2, K.gl("warm_white"), 5, 3, true)
	# A ribbon running through them, and a heavy base at each end.
	var prev: Vector3 = Vector3(1.55, 0.5, 0.0)
	for k: int in range(1, 13):
		var a3: float = PI * float(k) / 12.0
		var p: Vector3 = Vector3(cos(a3) * 1.55, 0.5 + sin(a3) * 2.5, 0.0)
		kit.cylinder(prev, p, 0.02, 0.02, 3, K.gl("gold"), false, false)
		prev = p
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 1.55, 0.0, 0.0), Vector3(sx * 1.55, 0.3, 0.0), 0.28, 0.2, 8, K.gl("stone"), true, true)
		kit.cylinder(Vector3(sx * 1.55, 0.3, 0.0), Vector3(sx * 1.55, 0.55, 0.0), 0.04, 0.04, 4, K.me("gold"), false, false)
		for k2: int in 3:
			var ang: float = float(k2) * 2.1 + sx
			kit.cylinder(Vector3(sx * 1.55, 0.3, 0.0), Vector3(sx * 1.55 + cos(ang) * 0.35, 0.05, sin(ang) * 0.35), 0.012, 0.012, 3, K.gl("hot_pink"), false, false)


# Bunting between poles --------------------------------------------------------

static func _bunting_line(kit: MeshKit) -> void:
	for sx: float in [-1.9, 1.9]:
		for j: int in 6:
			var y: float = float(j) * 0.55
			kit.cylinder(Vector3(sx, y, 0.0), Vector3(sx, y + 0.55, 0.0), 0.08 - 0.003 * float(j), 0.08 - 0.003 * float(j + 1), 6, K.gl("red") if j % 2 == 0 else K.gl("warm_white"), false, true)
		kit.sphere(Vector3(sx, 3.35, 0.0), 0.14, K.me("gold"), 7, 5, true)
		kit.cylinder(Vector3(sx, 0.0, 0.0), Vector3(sx, 0.18, 0.0), 0.16, 0.12, 6, K.gl("navy"), true, true)
	var flags: Array[Color] = [K.mt("coral"), K.mt("yellow"), K.mt("sky"), K.mt("mint"), K.mt("hot_pink"), K.mt("orange")]
	K.bunting(kit, Vector3(-1.9, 3.3, 0.0), Vector3(1.9, 3.3, 0.0), 0.5, 10, flags, 0.6)
	var flags2: Array[Color] = [K.mt("warm_white"), K.mt("red"), K.mt("royal")]
	K.bunting(kit, Vector3(-1.9, 2.7, 0.0), Vector3(1.9, 2.7, 0.0), 0.35, 8, flags2, 0.45)
	var bulbs: Array[Color] = [K.gw("yellow"), K.gw("hot_pink"), K.gw("sky")]
	K.bulb_string(kit, Vector3(-1.9, 3.25, 0.0), Vector3(1.9, 3.25, 0.0), 0.5, 10, bulbs, 0.06)
	# A pennant on each pole top.
	for sx2: float in [-1.0, 1.0]:
		var top: Vector3 = Vector3(sx2 * 1.9, 3.5, 0.0)
		kit.tri_flat(top, top + Vector3(0.0, 0.35, 0.0), top + Vector3(-sx2 * 0.55, 0.17, 0.0), K.mt("red"), Vector3.BACK)
		kit.tri_flat(top, top + Vector3(0.0, 0.35, 0.0), top + Vector3(-sx2 * 0.55, 0.17, 0.0), K.mt("red"), Vector3.FORWARD)


# Photo wall -----------------------------------------------------------------------

static func _photo_wall(kit: MeshKit) -> void:
	var holes: Array[Vector3] = [Vector3(-0.75, 1.75, 0.32), Vector3(0.75, 1.75, 0.32)]
	var board: Color = K.gl("sky")
	var y0: float = 0.2
	var rows: int = 15
	var hh: float = 2.8 / float(rows)
	for i: int in rows:
		var ya: float = y0 + float(i) * hh
		var ym: float = ya + hh * 0.5
		var cuts: Array[Vector2] = []
		for h: Vector3 in holes:
			var dy: float = ym - h.y
			if absf(dy) < h.z:
				var hw: float = sqrt(h.z * h.z - dy * dy)
				cuts.append(Vector2(h.x - hw, h.x + hw))
		var x: float = -1.6
		for cut: Vector2 in cuts:
			if cut.x - x > 0.01:
				kit.block(Vector3(x, ya, -0.05), Vector3(cut.x, ya + hh, 0.05), board, 0.0)
			x = cut.y
		if 1.6 - x > 0.01:
			kit.block(Vector3(x, ya, -0.05), Vector3(1.6, ya + hh, 0.05), board, 0.0)
	# Frame and bulbs.
	kit.block(Vector3(-1.72, 0.12, -0.09), Vector3(-1.6, 3.08, 0.09), K.gl("yellow"), 0.02)
	kit.block(Vector3(1.6, 0.12, -0.09), Vector3(1.72, 3.08, 0.09), K.gl("yellow"), 0.02)
	kit.block(Vector3(-1.72, 3.0, -0.09), Vector3(1.72, 3.12, 0.09), K.gl("yellow"), 0.02)
	kit.block(Vector3(-1.72, 0.12, -0.09), Vector3(1.72, 0.22, 0.09), K.gl("yellow"), 0.02)
	for i2: int in 9:
		K.bulb(kit, Vector3(-1.5 + 0.375 * float(i2), 3.15, 0.1), 0.06, K.gw("warm_white"))
	# Scenery behind the cartoon figures: hill, sun, clouds.
	kit.plate(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.06)), PackedVector2Array([Vector2(-1.6, 0.0), Vector2(-1.6, 0.35), Vector2(-0.7, 0.55), Vector2(0.4, 0.3), Vector2(1.0, 0.5), Vector2(1.6, 0.35), Vector2(1.6, 0.0)]), 0.02, K.mt("leaf_mid"))
	kit.plate(Transform3D(Basis.IDENTITY, Vector3(-1.15, 2.65, 0.06)), MeshKit.star_outline(0.4, 0.26, 10), 0.02, K.gl("sun"))
	for c: Vector3 in [Vector3(0.2, 2.65, 0.06), Vector3(1.1, 2.45, 0.06)]:
		for k: int in 3:
			kit.cylinder(c + Vector3(float(k) * 0.22 - 0.22, 0.02 * float(k % 2), 0.0), c + Vector3(float(k) * 0.22 - 0.22, 0.02 * float(k % 2), 0.04), 0.15 + 0.04 * float(k % 2), 0.15 + 0.04 * float(k % 2), 8, K.gl("white"), true, false)
	# Left figure: a strongman in a striped swimsuit, hole for the face.
	var lx: float = -0.75
	for s: int in 5:
		var sx: float = lx - 0.45 + 0.18 * float(s)
		kit.block(Vector3(sx, 0.55, 0.06), Vector3(sx + 0.18, 1.3, 0.1), K.gl("red") if s % 2 == 0 else K.gl("warm_white"), 0.0)
	kit.block(Vector3(lx - 0.4, 0.3, 0.06), Vector3(lx - 0.05, 0.55, 0.1), K.mt("#F2B98F"), 0.0)
	kit.block(Vector3(lx + 0.05, 0.3, 0.06), Vector3(lx + 0.4, 0.55, 0.1), K.mt("#F2B98F"), 0.0)
	kit.sphere(Vector3(lx - 0.62, 1.1, 0.1), 0.17, K.mt("#F2B98F"), 7, 4, true)
	kit.sphere(Vector3(lx + 0.62, 1.1, 0.1), 0.17, K.mt("#F2B98F"), 7, 4, true)
	kit.cylinder(Vector3(lx - 0.72, 1.28, 0.12), Vector3(lx + 0.72, 1.28, 0.12), 0.04, 0.04, 5, K.me("navy"), false, false)
	for sxd: float in [-0.75, 0.75]:
		kit.sphere(Vector3(lx + sxd, 1.28, 0.12), 0.15, K.me("navy"), 7, 5, true)
	kit.block(Vector3(lx - 0.1, 1.05, 0.1), Vector3(lx + 0.1, 1.2, 0.14), K.mt("#F2B98F"), 0.0)
	# Right figure: a princess in a big dress and a pointed hat.
	var rx: float = 0.75
	kit.plate(Transform3D(Basis.IDENTITY, Vector3(rx, 0.0, 0.06)), PackedVector2Array([Vector2(-0.18, 1.3), Vector2(0.18, 1.3), Vector2(0.62, 0.3), Vector2(-0.62, 0.3)]), 0.04, K.gl("violet"))
	kit.plate(Transform3D(Basis.IDENTITY, Vector3(rx, 0.0, 0.09)), PackedVector2Array([Vector2(-0.62, 0.3), Vector2(0.62, 0.3), Vector2(0.66, 0.2), Vector2(-0.66, 0.2)]), 0.04, K.gl("hot_pink"))
	kit.plate(Transform3D(Basis.IDENTITY, Vector3(rx, 0.0, 0.09)), PackedVector2Array([Vector2(-0.2, 1.2), Vector2(0.2, 1.2), Vector2(0.15, 1.05), Vector2(-0.15, 1.05)]), 0.04, K.gl("yellow"))
	kit.plate(Transform3D(Basis.IDENTITY, Vector3(rx, 0.0, 0.06)), PackedVector2Array([Vector2(-0.3, 2.1), Vector2(0.3, 2.1), Vector2(0.0, 3.0)]), 0.04, K.gl("hot_pink"))
	kit.sphere(Vector3(rx, 3.0, 0.07), 0.07, K.me("gold"), 5, 3, true)
	kit.star(Transform3D(Basis.IDENTITY, Vector3(rx, 2.35, 0.1)), 0.1, 0.03, K.me("gold"))
	# Gold rings round the holes.
	for h2: Vector3 in holes:
		K.torus(kit, Vector3(h2.x, h2.y, 0.07), h2.z + 0.04, 0.035, K.me("gold"), Vector3.BACK, 14, 4)
	# Two struts and feet behind.
	for sx3: float in [-1.2, 1.2]:
		K.beam(kit, Vector3(sx3, 0.3, 0.1), Vector3(sx3, 2.6, 0.1), 0.0, K.mt("navy"))
		K.beam(kit, Vector3(sx3, 2.4, -0.05), Vector3(sx3, 0.0, -1.2), 0.05, K.mt("trunk_dark"))
		kit.block(Vector3(sx3 - 0.2, 0.0, -1.4), Vector3(sx3 + 0.2, 0.08, -0.9), K.mt("trunk_dark"), 0.0)
	# Footprints in the grass in front: two painted boards on the ground.
	for sx4: float in [-0.75, 0.75]:
		kit.block(Vector3(sx4 - 0.4, 0.0, 0.5), Vector3(sx4 + 0.4, 0.03, 1.2), K.mt("sun"), 0.0)
		kit.sphere(Vector3(sx4, 0.04, 0.85), 0.2, K.mt("orange"), 6, 3, true, Vector3(1.0, 0.2, 1.4))


# Giant chair ----------------------------------------------------------------------

static func _giant_chair(kit: MeshKit) -> void:
	var slat: Color = K.gl("warm_white")
	var trim: Color = K.gl("mint")
	var tilt: Basis = Basis(Vector3.RIGHT, -0.28)
	# Seat slats, a little sloped.
	for i: int in 8:
		var z: float = -0.7 + 0.2 * float(i)
		kit.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 1.1 - 0.02 * float(i) + 0.0, z + 0.2)), Vector3(0.75, 0.05, 0.095), slat, 0.01)
	# Back: a fan of tall slats with a rounded top.
	for j: int in 9:
		var x: float = -0.72 + 0.18 * float(j)
		var h: float = 1.55 + 0.42 * (1.0 - pow(absf(x) / 0.8, 2.0))
		var c: Color = slat if j % 2 == 0 else trim
		kit.box(Transform3D(tilt, Vector3(x, 1.5 + h * 0.5 - 0.3, -0.8 - h * 0.14)), Vector3(0.085, h * 0.5, 0.045), c, 0.01)
	# Arms: wide planks on posts, with a cup holder hole look (a ring).
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.95, 1.55, 0.05)), Vector3(0.2, 0.05, 0.75), slat, 0.01)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.95, 1.3, 0.55)), Vector3(0.07, 0.3, 0.07), trim, 0.01)
		kit.box(Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(sx * 0.95, 1.2, -0.55)), Vector3(0.07, 0.4, 0.07), trim, 0.01)
		# Legs.
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.7, 0.55, 0.65)), Vector3(0.09, 0.55, 0.09), trim, 0.01)
		kit.box(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(sx * 0.7, 0.55, -0.6)), Vector3(0.09, 0.58, 0.09), trim, 0.01)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.7, 0.18, 0.0)), Vector3(0.07, 0.04, 0.7), trim, 0.01)
	# A cushion with polka dots and a giant mug on the arm.
	kit.block(Vector3(-0.6, 1.14, -0.45), Vector3(0.6, 1.32, 0.35), K.gl("hot_pink"), 0.07)
	for d: Vector2 in [Vector2(-0.35, -0.2), Vector2(0.0, 0.1), Vector2(0.35, -0.2), Vector2(-0.3, 0.2), Vector2(0.3, 0.2)]:
		kit.sphere(Vector3(d.x, 1.32, d.y), 0.07, K.gl("warm_white"), 5, 3, true, Vector3(1.0, 0.4, 1.0))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.95, 1.6, 0.05)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.16, 0.0), Vector2(0.18, 0.3), Vector2(0.0, 0.3)]), 8, K.gl("sky"), true)
	K.torus(kit, Vector3(1.15, 1.78, 0.05), 0.09, 0.025, K.gl("sky"), Vector3.BACK, 8, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.95, 1.88, 0.05)), PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.0, 0.0)]), 8, K.mt("#7A4A2E"), false)
	# A climbing vine with flowers up the front leg.
	var vine: PackedVector3Array = PackedVector3Array([Vector3(-0.72, 0.0, 0.75), Vector3(-0.6, 0.4, 0.78), Vector3(-0.8, 0.8, 0.72), Vector3(-0.95, 1.2, 0.66), Vector3(-0.98, 1.65, 0.6)])
	K.path_tube(kit, vine, 0.03, 0.02, K.mt("leaf"), 5)
	for k: int in 5:
		kit.sphere(vine[k] + Vector3(0.08, 0.0, 0.06), 0.1, K.mt("pink") if k % 2 == 0 else K.mt("sun"), 5, 3, true)
		K.blob(kit, vine[k] + Vector3(-0.06, 0.04, 0.05), 0.1, K.mt("leaf_mid"), 31 + k, Vector3(1.0, 0.7, 1.0), 5, 3)


# Hedge animals ---------------------------------------------------------------------

static func _topiary(kit: MeshKit, p: Vector3, r: float, scale: Vector3, seed_value: int, light: bool = false) -> void:
	var c: Color = K.mt("leaf_mid") if light else K.mt("leaf")
	K.blob(kit, p, r, c, seed_value, scale, 8, 5, 0.035, -0.28, 0.18)


static func _topiary_base(kit: MeshKit) -> void:
	kit.cylinder(Vector3.ZERO, Vector3(0.0, 0.28, 0.0), 0.85, 0.78, 10, K.gl("coral"), true, true)
	kit.cylinder(Vector3(0.0, 0.28, 0.0), Vector3(0.0, 0.34, 0.0), 0.88, 0.88, 10, K.gl("warm_white"), true, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, 0.0)), PackedVector2Array([Vector2(0.8, 0.0), Vector2(0.0, 0.02)]), 10, K.mt("#6B4A34"), false)


static func _eye(kit: MeshKit, p: Vector3) -> void:
	kit.sphere(p, 0.07, K.mt("white"), 5, 3, true)
	kit.sphere(p + Vector3(0.0, 0.0, 0.04), 0.04, K.mt("navy"), 4, 3, true)


static func _hedge_rabbit(kit: MeshKit) -> void:
	_topiary_base(kit)
	_topiary(kit, Vector3(0.0, 0.95, -0.1), 0.62, Vector3(1.0, 1.1, 1.05), 1)
	_topiary(kit, Vector3(0.0, 1.8, 0.15), 0.42, Vector3(1.0, 0.95, 1.0), 2, true)
	for sx: float in [-1.0, 1.0]:
		var ear: Basis = Basis(Vector3.BACK, -sx * 0.18)
		kit.sphere(Vector3(sx * 0.2, 2.45, 0.1), 0.17, K.mt("leaf"), 7, 5, true, Vector3(0.6, 2.3, 0.4), ear)
		kit.sphere(Vector3(sx * 0.2, 2.45, 0.2), 0.1, K.mt("pink"), 6, 4, true, Vector3(0.5, 2.0, 0.2), ear)
		_topiary(kit, Vector3(sx * 0.28, 0.5, 0.45), 0.2, Vector3(0.9, 0.8, 1.3), 3 + int(sx))
		_eye(kit, Vector3(sx * 0.17, 1.9, 0.5))
	_topiary(kit, Vector3(0.0, 0.8, -0.65), 0.22, Vector3.ONE, 5, true)
	kit.sphere(Vector3(0.0, 1.75, 0.55), 0.07, K.mt("hot_pink"), 5, 3, true)
	_topiary(kit, Vector3(0.0, 1.15, 0.5), 0.2, Vector3(1.4, 0.9, 0.9), 6)
	kit.sphere(Vector3(0.0, 1.35, 0.62), 0.09, K.mt("coral"), 5, 3, true)


static func _hedge_swan(kit: MeshKit) -> void:
	_topiary_base(kit)
	# A deep boat body, a tail that sweeps up and two big wings held high.
	_topiary(kit, Vector3(0.0, 0.9, -0.05), 0.6, Vector3(1.0, 0.8, 1.45), 11)
	_topiary(kit, Vector3(0.0, 1.35, -0.72), 0.26, Vector3(0.55, 0.5, 1.3), 12, true)
	for sx: float in [-1.0, 1.0]:
		for k: int in 3:
			var wb: Basis = Basis(Vector3.BACK, sx * (0.55 + 0.1 * float(k)))
			kit.sphere(Vector3(sx * (0.5 + 0.1 * float(k)), 1.45 + 0.12 * float(k), -0.15 - 0.2 * float(k)), 0.4 - 0.04 * float(k), K.mt("leaf") if k != 1 else K.mt("leaf_mid"), 7, 5, true, Vector3(0.2, 1.2, 1.1), wb)
	# A thick S neck that rises and bends back, then a head looking down.
	var neck: PackedVector3Array = PackedVector3Array([Vector3(0.0, 1.1, 0.45), Vector3(0.0, 1.4, 0.82), Vector3(0.0, 1.9, 0.92), Vector3(0.0, 2.35, 0.68), Vector3(0.0, 2.55, 0.35), Vector3(0.0, 2.45, 0.15)])
	K.path_tube(kit, neck, 0.2, 0.12, K.mt("leaf"), 8)
	for i: int in range(1, neck.size() - 1):
		_topiary(kit, neck[i], 0.24 - 0.025 * float(i), Vector3.ONE, 20 + i, i % 2 == 0)
	_topiary(kit, Vector3(0.0, 2.45, 0.2), 0.27, Vector3(0.9, 0.9, 1.2), 30, true)
	kit.cylinder(Vector3(0.0, 2.4, 0.36), Vector3(0.0, 2.18, 0.78), 0.14, 0.03, 6, K.gl("orange"), true, true)
	for sx2: float in [-1.0, 1.0]:
		_eye(kit, Vector3(sx2 * 0.2, 2.52, 0.3))
	kit.sphere(Vector3(0.0, 1.0, 0.78), 0.1, K.mt("hot_pink"), 5, 3, true)


static func _hedge_elephant(kit: MeshKit) -> void:
	_topiary_base(kit)
	_topiary(kit, Vector3(0.0, 1.25, -0.25), 0.7, Vector3(0.9, 0.85, 1.0), 31)
	for lp: Vector2 in [Vector2(-0.38, 0.2), Vector2(0.38, 0.2), Vector2(-0.38, -0.65), Vector2(0.38, -0.65)]:
		_topiary(kit, Vector3(lp.x, 0.72, lp.y), 0.28, Vector3(1.0, 1.5, 1.0), 32 + int(lp.x * 10.0 + lp.y * 7.0), true)
	_topiary(kit, Vector3(0.0, 1.85, 0.4), 0.46, Vector3(1.0, 1.0, 1.0), 40)
	for sx: float in [-1.0, 1.0]:
		var ear: Basis = Basis(Vector3.UP, sx * 0.35)
		kit.sphere(Vector3(sx * 0.6, 1.9, 0.3), 0.36, K.mt("leaf_mid"), 8, 5, true, Vector3(0.22, 1.1, 0.95), ear)
		_eye(kit, Vector3(sx * 0.22, 2.0, 0.83))
		kit.cylinder(Vector3(sx * 0.18, 1.55, 0.8), Vector3(sx * 0.3, 1.3, 1.08), 0.07, 0.025, 5, K.gl("warm_white"), false, true)
	# Trunk curling up, a flower on the tip.
	var trunk: Array[Vector3] = [Vector3(0.0, 1.65, 0.8), Vector3(0.0, 1.3, 0.98), Vector3(0.0, 0.95, 1.0), Vector3(0.0, 0.75, 0.85), Vector3(0.0, 0.8, 0.65)]
	for i: int in trunk.size():
		_topiary(kit, trunk[i], 0.22 - 0.015 * float(i), Vector3.ONE, 50 + i)
	kit.sphere(Vector3(0.0, 0.95, 0.5), 0.11, K.mt("hot_pink"), 6, 4, true)
	kit.sphere(Vector3(0.0, 0.95, 0.56), 0.05, K.mt("sun"), 5, 3, true)
	# Small tail.
	_topiary(kit, Vector3(0.0, 1.0, -0.85), 0.12, Vector3(0.7, 1.6, 0.7), 60)


# Dancing fountain ---------------------------------------------------------------------

static func _fountain_dancing(kit: MeshKit) -> void:
	var stone: Color = K.mt("stone_warm")
	# Wide low basin with a lit rim.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.85, 0.0), Vector2(1.9, 0.45), Vector2(1.6, 0.45), Vector2(1.6, 0.3), Vector2(0.0, 0.3)]), 14, stone, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, 0.0)), PackedVector2Array([Vector2(1.6, 0.0), Vector2(0.0, 0.0)]), 14, _flow("teal"), false)
	for i: int in 14:
		var a: float = TAU * float(i) / 14.0
		var c: Color = K.gl("mint") if i % 2 == 0 else K.gl("sky")
		kit.block(Vector3(cos(a) * 1.75 - 0.14, 0.44, sin(a) * 1.75 - 0.14), Vector3(cos(a) * 1.75 + 0.14, 0.5, sin(a) * 1.75 + 0.14), c, 0.0)
	for i2: int in 7:
		var a2: float = TAU * float(i2) / 7.0 + 0.2
		K.bulb(kit, Vector3(cos(a2) * 1.45, 0.38, sin(a2) * 1.45), 0.09, K.gw("hot_pink" if i2 % 2 == 0 else "yellow"))
	# The tall middle jet, with a bright droplet crown.
	kit.cylinder(Vector3(0.0, 0.3, 0.0), Vector3(0.0, 3.4, 0.0), 0.1, 0.035, 6, _flow("white"), false, true)
	kit.sphere(Vector3(0.0, 3.5, 0.0), 0.2, _flow("sky"), 7, 4, true)
	for k: int in 5:
		var ka: float = TAU * float(k) / 5.0
		K.arc(kit, Vector3(0.0, 3.4, 0.0), Vector3(cos(ka) * 0.7, 1.6, sin(ka) * 0.7), 0.5, 0.04, _flow("water"), 4)
	# Eight jets that lean out, tall and short in turn, and arc into the basin.
	for j: int in 8:
		var ja: float = TAU * float(j) / 8.0 + 0.2
		var tall: bool = j % 2 == 0
		var h: float = 2.3 if tall else 1.3
		var foot: Vector3 = Vector3(cos(ja) * 0.75, 0.3, sin(ja) * 0.75)
		var tip: Vector3 = Vector3(cos(ja) * (0.95 if tall else 1.1), h, sin(ja) * (0.95 if tall else 1.1))
		kit.cylinder(foot, tip, 0.065, 0.03, 5, _flow("white"), false, true)
		kit.sphere(tip, 0.1, _flow("water"), 5, 3, true)
		var land: Vector3 = Vector3(cos(ja) * 1.45, 0.34, sin(ja) * 1.45)
		K.arc(kit, tip, land, 0.35 if tall else 0.2, 0.035, _flow("water"), 4)
	# Low fans that sweep across the middle, a new play each side.
	for f: int in 4:
		var fa: float = TAU * float(f) / 4.0 + 0.6
		var from: Vector3 = Vector3(cos(fa) * 0.3, 0.35, sin(fa) * 0.3)
		var to: Vector3 = Vector3(cos(fa + 1.4) * 1.3, 0.34, sin(fa + 1.4) * 1.3)
		K.arc(kit, from, to, 1.1, 0.04, _flow("sky"), 5)


# Small stage ---------------------------------------------------------------------------------

static func _stage(kit: MeshKit) -> void:
	# Deck with a bright front, steps on the left.
	kit.block(Vector3(-1.8, 0.0, -1.1), Vector3(1.8, 0.6, 1.2), K.gl("royal"), 0.03)
	kit.block(Vector3(-1.85, 0.6, -1.15), Vector3(1.85, 0.7, 1.25), K.gl("warm_white"), 0.03)
	for i: int in 6:
		var x: float = -1.5 + 0.6 * float(i)
		kit.block(Vector3(x, 0.1, 1.2), Vector3(x + 0.3, 0.5, 1.23), K.gl("yellow") if i % 2 == 0 else K.gl("hot_pink"), 0.0)
		K.bulb(kit, Vector3(x + 0.15, 0.7, 1.3), 0.06, K.gw("yellow"))
	kit.stairs(Transform3D(Basis.IDENTITY, Vector3(1.4, 0.0, 1.5)), 0.8, 0.7, 0.2, 3, K.gl("warm_white"))
	# Posts and a curved header with a valance, a star badge on top.
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 1.7, 0.7, -0.95), Vector3(sx * 1.7, 3.3, -0.95), 0.1, 0.1, 8, K.gl("mint"), true, true)
		kit.sphere(Vector3(sx * 1.7, 3.35, -0.95), 0.14, K.me("gold"), 7, 5, true)
	kit.block(Vector3(-1.85, 3.05, -1.05), Vector3(1.85, 3.4, -0.85), K.gl("coral"), 0.04)
	kit.awning(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.1, -0.85)), 3.7, 0.8, 0.25, 12, K.gl("red"), K.gl("warm_white"))
	kit.star(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.75, -0.95)), 0.4, 0.1, K.me("gold"))
	# Backdrop with stars, and curtains tied back.
	kit.block(Vector3(-1.65, 0.7, -1.02), Vector3(1.65, 3.05, -0.95), K.gl("navy"), 0.0)
	for sp: Vector3 in [Vector3(-1.0, 2.4, 0.0), Vector3(0.1, 2.7, 0.0), Vector3(1.0, 2.2, 0.0), Vector3(-0.2, 1.8, 0.0), Vector3(0.8, 1.5, 0.0), Vector3(-1.2, 1.4, 0.0)]:
		kit.star(Transform3D(Basis.IDENTITY, Vector3(sp.x, sp.y, -0.92)), 0.14, 0.02, K.gw("yellow"))
	for sx2: float in [-1.0, 1.0]:
		var top: Vector3 = Vector3(sx2 * 1.55, 3.0, -0.8)
		K.cloth(kit, top + Vector3(-0.28 * sx2, 0.0, 0.0), top + Vector3(0.28 * sx2, 0.0, 0.0), 2.0, K.gl("red"), 0.05, false)
		kit.sphere(top + Vector3(0.0, -1.05, 0.0), 0.08, K.me("gold"), 5, 3, true)
	# A spotlight bar and cans.
	kit.cylinder(Vector3(-1.4, 2.95, 0.0), Vector3(1.4, 2.95, 0.0), 0.03, 0.03, 5, K.me("navy"), false, false)
	for lx: float in [-0.9, 0.0, 0.9]:
		kit.cylinder(Vector3(lx, 2.95, 0.0), Vector3(lx, 2.75, 0.5), 0.1, 0.17, 7, K.me("navy"), true, true)
		kit.sphere(Vector3(lx, 2.74, 0.55), 0.1, K.gw("warm_white"), 6, 4, true)
	# Mic stand, two speakers, a stool.
	kit.cylinder(Vector3(0.0, 0.7, 0.45), Vector3(0.0, 1.65, 0.45), 0.02, 0.02, 4, K.me("navy"), false, false)
	kit.sphere(Vector3(0.0, 1.72, 0.45), 0.07, K.gl("hot_pink"), 6, 4, true)
	kit.cylinder(Vector3(-0.25, 0.7, 0.45), Vector3(0.25, 0.7, 0.45), 0.02, 0.02, 4, K.me("navy"), false, false)
	for sx3: float in [-1.0, 1.0]:
		kit.block(Vector3(sx3 * 1.45 - 0.22, 0.7, 0.2), Vector3(sx3 * 1.45 + 0.22, 1.5, 0.65), K.gl("navy"), 0.04)
		kit.cylinder(Vector3(sx3 * 1.45, 1.15, 0.65), Vector3(sx3 * 1.45, 1.15, 0.68), 0.15, 0.15, 8, K.gl("warm_white"), true, false)
		kit.cylinder(Vector3(sx3 * 1.45, 0.9, 0.65), Vector3(sx3 * 1.45, 0.9, 0.68), 0.07, 0.07, 6, K.gl("warm_white"), true, false)


# Roofs over paths ---------------------------------------------------------------------------

static func _posts(kit: MeshKit, c: Color, cap: Color, h: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(sx * 1.85, 0.0, sz * 1.85)
			kit.cylinder(p, p + Vector3(0.0, 0.22, 0.0), 0.2, 0.16, 8, K.gl("stone"), true, true)
			kit.cylinder(p + Vector3(0.0, 0.2, 0.0), p + Vector3(0.0, h, 0.0), 0.1, 0.09, 8, c, false, true)
			kit.sphere(p + Vector3(0.0, h, 0.0), 0.15, cap, 7, 5, true)


static func _roof_shelter(kit: MeshKit) -> void:
	_posts(kit, K.gl("white"), K.me("gold"), 2.9)
	var y0: float = 3.0
	var h: float = 2.1
	var apex: Vector3 = Vector3(0.0, 4.35, 0.0)
	var corners: Array[Vector3] = [Vector3(-h, y0, h), Vector3(h, y0, h), Vector3(h, y0, -h), Vector3(-h, y0, -h)]
	for i: int in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var out: Vector3 = ((a + b) * 0.5 - Vector3(0.0, y0, 0.0)).normalized()
		for s: int in 6:
			var p: Vector3 = a.lerp(b, float(s) / 6.0)
			var q: Vector3 = a.lerp(b, float(s + 1) / 6.0)
			var c: Color = K.mt("mint") if s % 2 == 0 else K.mt("warm_white")
			kit.tri_flat(apex, p, q, c, out + Vector3.UP * 0.8)
			var tip: Vector3 = (p + q) * 0.5 + Vector3(0.0, -0.3, 0.0) + out * 0.08
			kit.tri_flat(p, q, tip, c, out)
			kit.tri_flat(p, q, tip, c, -out)
	kit.block(Vector3(-h, y0 - 0.06, -h), Vector3(h, y0 + 0.02, h), K.mt("teal"), 0.0)
	kit.sphere(apex + Vector3(0.0, 0.05, 0.0), 0.2, K.me("gold"), 7, 5, true)
	kit.cylinder(apex, apex + Vector3(0.0, 0.6, 0.0), 0.03, 0.02, 4, K.me("gold"), false, false)
	kit.tri_flat(apex + Vector3(0.0, 0.6, 0.0), apex + Vector3(0.0, 0.25, 0.0), apex + Vector3(0.5, 0.43, 0.0), K.mt("coral"), Vector3.BACK)
	kit.tri_flat(apex + Vector3(0.0, 0.6, 0.0), apex + Vector3(0.0, 0.25, 0.0), apex + Vector3(0.5, 0.43, 0.0), K.mt("coral"), Vector3.FORWARD)
	# A lantern hanging from the middle.
	kit.cylinder(Vector3(0.0, y0 - 0.06, 0.0), Vector3(0.0, 2.7, 0.0), 0.02, 0.02, 4, K.me("navy"), false, false)
	kit.sphere(Vector3(0.0, 2.5, 0.0), 0.2, K.gw("warm_white"), 7, 5, true, Vector3(1.0, 1.2, 1.0))


static func _roof_pergola(kit: MeshKit) -> void:
	_posts(kit, K.mt("#B97A47"), K.mt("trunk_dark"), 3.0)
	var wood: Color = K.mt("#B97A47")
	# Beams across and slats along.
	for sz: float in [-1.85, 1.85]:
		kit.block(Vector3(-2.05, 2.95, sz - 0.1), Vector3(2.05, 3.2, sz + 0.1), wood, 0.02)
	for i: int in 7:
		var z: float = -1.8 + 0.6 * float(i)
		kit.block(Vector3(-2.0, 3.2, z - 0.06), Vector3(2.0, 3.32, z + 0.06), wood, 0.0)
	for j: int in 3:
		var x: float = -1.2 + 1.2 * float(j)
		kit.block(Vector3(x - 0.05, 3.32, -1.9), Vector3(x + 0.05, 3.42, 1.9), K.mt("trunk_dark"), 0.0)
	# Vines grow along the three long slats, with strands of leaves and
	# violet blossoms hanging through the gaps.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	for j2: int in 3:
		var vx: float = -1.2 + 1.2 * float(j2)
		for k: int in 5:
			var vz: float = -1.6 + 0.8 * float(k) + rng.randf_range(-0.12, 0.12)
			K.blob(kit, Vector3(vx + rng.randf_range(-0.12, 0.12), 3.45, vz), 0.26, K.mt("leaf_mid") if (k + j2) % 2 == 0 else K.mt("leaf"), 70 + k + j2 * 7, Vector3(1.1, 0.6, 1.2), 6, 4, 0.12)
	for k2: int in 7:
		var q: Vector3 = Vector3(rng.randf_range(-1.7, 1.7), 3.2, rng.randf_range(-1.6, 1.6))
		var len: float = 0.55 + 0.25 * float(k2 % 3)
		kit.cylinder(q, q + Vector3(0.0, -len, 0.0), 0.012, 0.012, 3, K.mt("leaf"), false, false)
		for m: int in 3:
			var my: float = -0.15 - (len - 0.15) * float(m) / 2.0
			var c: Color = K.mt("violet") if k2 % 2 == 0 else K.mt("hot_pink")
			if m == 0:
				c = K.mt("leaf_mid")
			kit.sphere(q + Vector3(0.0, my, 0.0), 0.1 - 0.015 * float(m), c, 5, 3, true, Vector3(1.0, 1.2, 1.0))
	# Fairy lights in the roof.
	var bulbs: Array[Color] = [K.gw("warm_white"), K.gw("yellow")]
	K.bulb_string(kit, Vector3(-1.9, 2.9, -1.2), Vector3(1.9, 2.9, -1.2), 0.2, 8, bulbs, 0.05)
	K.bulb_string(kit, Vector3(-1.9, 2.9, 1.2), Vector3(1.9, 2.9, 1.2), 0.2, 8, bulbs, 0.05)


static func _roof_glass(kit: MeshKit) -> void:
	_posts(kit, K.me("navy"), K.me("gold"), 2.95)
	var y0: float = 3.0
	var rise: float = 1.2
	var half: float = 2.0
	var ribs: int = 5
	var segs: int = 8
	var rib_pts: Array = []
	for r: int in ribs:
		var z: float = lerpf(-1.9, 1.9, float(r) / float(ribs - 1))
		var pts: Array[Vector3] = []
		for s: int in segs + 1:
			var a: float = PI * float(s) / float(segs)
			pts.append(Vector3(-cos(a) * half, y0 + sin(a) * rise, z))
		rib_pts.append(pts)
		for s2: int in segs:
			kit.cylinder(pts[s2], pts[s2 + 1], 0.06, 0.06, 5, K.me("navy"), false, false)
	# Glass panes between the ribs.
	for r2: int in ribs - 1:
		for s3: int in segs:
			var a0: Vector3 = rib_pts[r2][s3]
			var a1: Vector3 = rib_pts[r2][s3 + 1]
			var b0: Vector3 = rib_pts[r2 + 1][s3]
			var b1: Vector3 = rib_pts[r2 + 1][s3 + 1]
			var up: Vector3 = ((a0 + a1 + b0 + b1) * 0.25 - Vector3(0.0, y0 - 0.2, (a0.z + b0.z) * 0.5)).normalized()
			var c: Color = K.gs("sky") if (r2 + s3) % 2 == 0 else K.gs("#BDEBFF")
			kit.quad_flat(a0, a1, b1, b0, c, up)
			kit.quad_flat(a0, a1, b1, b0, c, -up)
	# Eave beams and a ridge cap.
	for sx: float in [-half, half]:
		kit.block(Vector3(sx - 0.07, y0 - 0.08, -1.95), Vector3(sx + 0.07, y0 + 0.06, 1.95), K.me("navy"), 0.0)
	kit.cylinder(Vector3(0.0, y0 + rise + 0.08, -1.95), Vector3(0.0, y0 + rise + 0.08, 1.95), 0.07, 0.07, 6, K.me("gold"), true, false)
	for sz: float in [-1.95, 1.95]:
		kit.sphere(Vector3(0.0, y0 + rise + 0.12, sz), 0.13, K.me("gold"), 6, 4, true)
	# A glowing lamp inside.
	kit.cylinder(Vector3(0.0, y0 + rise - 0.1, 0.0), Vector3(0.0, y0 + 0.2, 0.0), 0.02, 0.02, 4, K.me("navy"), false, false)
	kit.sphere(Vector3(0.0, y0 + 0.05, 0.0), 0.18, K.gw("warm_white"), 7, 5, true)
