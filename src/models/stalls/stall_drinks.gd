# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Drink stalls: soft drinks, lemonade, coffee and hot chocolate.


## The back of a stall that is one big object (lemon, cup): crates or sacks, a
## painted board facing the back, and a small striped parasol. Everything stays
## under 2.7 m and inside the tile.
static func _back_yard(kit: MeshKit, wood: Color, goods: Color, board: Color, edge: Color, picture: Color, para_a: Color, para_b: Color, sacks: bool) -> void:
	var y: float = 0.12
	for i: int in 2:
		var cx: float = -1.35 + 0.72 * float(i)
		if sacks:
			kit.block(Vector3(cx - 0.3, y, -1.95), Vector3(cx + 0.3, y + 0.62, -1.45), goods, 0.12, 2)
			StallKit.ball(kit, Vector3(cx, y + 0.7, -1.7), 0.14, goods, 6, 4)
			kit.cylinder(Vector3(cx - 0.14, y + 0.6, -1.7), Vector3(cx + 0.14, y + 0.6, -1.7), 0.03, 0.03, 5, wood)
		else:
			StallKit.crate(kit, Vector3(cx, y, -1.7), Vector3(0.32, 0.2, 0.26), wood, goods)
	if not sacks:
		StallKit.crate(kit, Vector3(-1.0, y + 0.4, -1.7), Vector3(0.3, 0.18, 0.24), wood, goods)
	# The board: two posts, a frame and a picture on both faces.
	var bx: float = 0.85
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(bx + s * 0.62, y, -1.8), Vector3(bx + s * 0.62, y + 1.4, -1.8), 0.05, 0.05, 5, wood)
	kit.block(Vector3(bx - 0.78, y + 0.7, -1.87), Vector3(bx + 0.78, y + 1.75, -1.73), edge, 0.03, 1)
	kit.block(Vector3(bx - 0.68, y + 0.8, -1.9), Vector3(bx + 0.68, y + 1.65, -1.7), board, 0.02, 1)
	for s2: float in [-1.0, 1.0]:
		var zz: float = -1.8 + s2 * 0.12
		if sacks:
			kit.cylinder(Vector3(bx, y + 0.93, zz), Vector3(bx, y + 1.35, zz), 0.2, 0.3, 8, picture, true, false)
			StallKit.torus(kit, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(bx + 0.3, y + 1.15, zz)), 0.1, 0.035, picture, 8, 4)
			StallKit.ball(kit, Vector3(bx - 0.08, y + 1.55, zz), 0.06, picture, 5, 3)
			StallKit.ball(kit, Vector3(bx + 0.08, y + 1.5, zz), 0.05, picture, 5, 3)
		else:
			StallKit.ball(kit, Vector3(bx, y + 1.22, zz), 0.34, picture, 10, 6, Vector3(1.35, 1.0, 0.35))
			StallKit.ball(kit, Vector3(bx + 0.4, y + 1.22, zz), 0.07, picture, 5, 3, Vector3(1.0, 0.8, 0.5))
			StallKit.ball(kit, Vector3(bx - 0.4, y + 1.22, zz), 0.07, picture, 5, 3, Vector3(1.0, 0.8, 0.5))
			StallKit.ball(kit, Vector3(bx + 0.12, y + 1.62, zz), 0.14, StallKit.c(StallKit.P_LEAF), 5, 3, Vector3(1.5, 0.4, 0.5))
	# A small striped parasol over the crates.
	kit.cylinder(Vector3(-0.95, y, -1.35), Vector3(-0.95, y + 2.0, -1.35), 0.04, 0.04, 5, StallKit.m(StallKit.P_WHITE))
	var cols: PackedColorArray = PackedColorArray([para_a, para_b, para_a, para_b, para_a, para_b])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(-0.95, y + 1.95, -1.35)), PackedVector2Array([Vector2(0.95, 0.0), Vector2(0.55, 0.12), Vector2(0.0, 0.4)]), 6, para_a, false, 0.0, cols)



static func soft_drink(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "barrel", "body": StallKit.g(StallKit.P_ROYAL), "awn_a": StallKit.c(StallKit.P_RED), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_SKY), "hat": StallKit.c(StallKit.P_RED), "apron": StallKit.c(StallKit.P_RED)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_RED), StallKit.g(StallKit.P_ORANGE), StallKit.g(StallKit.P_LIME)]
	StallBooth.props(kit, dots)
	# Dispenser with three taps on the counter.
	kit.block(Vector3(-1.0, 1.14, 0.95), Vector3(0.1, 1.9, 1.35), StallKit.m(StallKit.P_WHITE), 0.03, 1)
	var tap_cols: Array[String] = [StallKit.P_RED, StallKit.P_ORANGE, StallKit.P_LIME]
	for i: int in 3:
		var tx: float = -0.8 + 0.3 * float(i)
		kit.cylinder(Vector3(tx, 1.4, 1.35), Vector3(tx, 1.4, 1.48), 0.05, 0.05, 6, StallKit.m(StallKit.P_WHITE))
		StallKit.ball(kit, Vector3(tx, 1.62, 1.36), 0.08, StallKit.g(tap_cols[i]), 6, 4)
		StallKit.bulb(kit, Vector3(tx, 1.78, 1.36), 0.05, StallKit.w(tap_cols[i]))
	# Giant cup with a lid and a bendy straw.
	var o: Vector3 = Vector3(0.0, ry, -0.5)
	var start: int = kit.size()
	StallKit.spin_shape(kit, o, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.8, 0.0), Vector2(1.0, 1.1), Vector2(1.2, 2.4)]), 16, StallKit.g(StallKit.P_RED))
	StallKit.spin_shape(kit, o, PackedVector2Array([Vector2(0.92, 0.85), Vector2(1.01, 1.12), Vector2(1.08, 1.5), Vector2(1.14, 1.85)]), 16, StallKit.g(StallKit.P_WHITE))
	StallKit.spin_shape(kit, o + Vector3(0.0, 2.4, 0.0), PackedVector2Array([Vector2(1.2, -0.05), Vector2(1.34, 0.0), Vector2(1.34, 0.1), Vector2(1.18, 0.14)]), 16, StallKit.g(StallKit.P_WHITE))
	StallKit.dome(kit, o + Vector3(0.0, 2.5, 0.0), 1.18, StallKit.gl(StallKit.P_SKY), 16, 4, 0.35)
	var straw: PackedVector3Array = PackedVector3Array([o + Vector3(0.2, 2.45, 0.1), o + Vector3(0.3, 3.3, 0.0), o + Vector3(0.4, 3.9, -0.1), o + Vector3(0.9, 4.2, -0.1), o + Vector3(1.2, 4.0, -0.1)])
	StallKit.tube(kit, StallKit.spline(straw, 6), 0.09, StallKit.g(StallKit.P_YELLOW), 6)
	for i: int in 5:
		StallKit.ball(kit, o + Vector3(0.25 + 0.04 * float(i), 2.8 + 0.3 * float(i), 0.0), 0.095, StallKit.g(StallKit.P_WHITE), 6, 4, Vector3(1.0, 0.7, 1.0))
	StallKit.scale_about(kit, start, Vector3(0.0, ry, -0.5), 0.95)
	# Fizz bubbles drifting up.
	var bk: MeshKit = MeshKit.new()
	for i: int in 4:
		StallKit.ball(bk, Vector3(0.3 * sin(float(i) * 2.0), 0.35 * float(i), 0.2 * cos(float(i))), 0.12 - 0.015 * float(i), StallKit.gl(StallKit.P_SKY), 6, 4)
	ContentUtil.add_part(res, bk, Transform3D(Basis.IDENTITY, Vector3(-1.5, ry + 1.6, -0.6)), -1, "bob", Vector3.UP, 0.35, 0.25, 0.0)


static func lemonade(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "parasol", "body": StallKit.g(StallKit.P_YELLOW), "awn_a": StallKit.c(StallKit.P_YELLOW), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_LIME), "hat": StallKit.c(StallKit.P_YELLOW), "apron": StallKit.c(StallKit.P_LIME)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_WHITE), StallKit.g(StallKit.P_LIME)]
	StallBooth.props(kit, dots, StallKit.g(StallKit.P_YELLOW))
	# Glass pitcher with lemon slices on the counter.
	kit.cylinder(Vector3(-0.7, 1.14, 1.1), Vector3(-0.7, 1.7, 1.1), 0.2, 0.24, 8, StallKit.gl(StallKit.P_YELLOW), true, false)
	for i: int in 3:
		StallKit.coin(kit, Vector3(-0.7 + 0.05 * float(i), 1.45 + 0.1 * float(i), 1.3), 0.12, 0.04, StallKit.g(StallKit.P_YELLOW), 8)
	# A whole lemon: ellipsoid with two nubs and a leaf.
	var o: Vector3 = Vector3(-0.55, ry + 0.95, -0.55)
	var start: int = kit.size()
	var lemon: Color = StallKit.g("#FFE22E")
	StallKit.ball(kit, o, 0.95, lemon, 14, 9, Vector3(1.3, 1.0, 1.0), Basis(Vector3.BACK, 0.35))
	var dir: Vector3 = Basis(Vector3.BACK, 0.35) * Vector3.RIGHT
	StallKit.ball(kit, o + dir * 1.25, 0.24, lemon, 8, 5, Vector3(1.4, 1.0, 1.0), Basis(Vector3.BACK, 0.35))
	StallKit.ball(kit, o - dir * 1.25, 0.2, lemon, 8, 5, Vector3(1.4, 1.0, 1.0), Basis(Vector3.BACK, 0.35))
	StallKit.ball(kit, o + dir * 1.1 + Vector3(0.1, 0.5, 0.2), 0.4, StallKit.g(StallKit.P_LEAF), 7, 4, Vector3(1.4, 0.2, 0.8), Basis(Vector3.BACK, 0.8))
	for i: int in 12:
		var a: float = TAU * StallKit.rnd(i, 1)
		var e: float = 0.1 + 1.0 * StallKit.rnd(i, 2)
		StallKit.ball(kit, o + Basis(Vector3.BACK, 0.35) * Vector3(cos(a) * cos(e) * 1.2, sin(e) * 0.9, sin(a) * cos(e) * 0.9 + 0.1), 0.045, StallKit.g("#E8C400"), 4, 3)
	StallKit.scale_about(kit, start, Vector3(0.0, ry, -0.5), 1.0)
	_back_yard(kit, StallKit.c(StallKit.P_BROWN), StallKit.g("#FFE22E"), StallKit.c(StallKit.P_WARM), StallKit.c(StallKit.P_LEAF), StallKit.g("#FFE22E"), StallKit.c(StallKit.P_LEAF), StallKit.c(StallKit.P_WHITE), false)
	# A turning lemon slice standing at the front right.
	var sk: MeshKit = MeshKit.new()
	StallKit.spin_shape(sk, Vector3.ZERO, PackedVector2Array([Vector2(0.0, -0.06), Vector2(0.98, -0.06), Vector2(1.04, 0.0), Vector2(0.98, 0.06), Vector2(0.0, 0.06)]), 18, StallKit.g(StallKit.P_YELLOW), false)
	StallKit.spin_shape(sk, Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.07), Vector2(0.88, 0.07), Vector2(0.88, 0.08), Vector2(0.0, 0.08)]), 18, StallKit.g(StallKit.P_WHITE), false)
	for k: int in 8:
		var a0: float = TAU * float(k) / 8.0 + 0.07
		var a1: float = a0 + TAU / 8.0 - 0.14
		var pa: Vector3 = Vector3(cos(a0) * 0.78, 0.09, sin(a0) * 0.78)
		var pb: Vector3 = Vector3(cos(a1) * 0.78, 0.09, sin(a1) * 0.78)
		sk.tri_flat(Vector3(0.0, 0.09, 0.0), pa, pb, StallKit.g("#FFF08A"), Vector3.UP)
		sk.tri_flat(Vector3(0.0, 0.09, 0.0), pa, pb, StallKit.g("#FFF08A"), Vector3.DOWN)
	ContentUtil.add_part(res, sk, Transform3D(StallKit.face_front(), Vector3(1.25, ry + 1.2, 0.1)), -1, "spin", Vector3.UP, -0.5, 0.0, 0.0)
	kit.cylinder(Vector3(1.25, ry, 0.1), Vector3(1.25, ry + 1.2, 0.1), 0.06, 0.06, 5, StallKit.m(StallKit.P_WHITE))


static func coffee(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "gable", "body": StallKit.g("#8A4B2A"), "trim": StallKit.c(StallKit.P_WARM), "awn_a": StallKit.c(StallKit.P_BROWN), "awn_b": StallKit.c(StallKit.P_WARM), "roof": StallKit.c(StallKit.P_TAN), "top": StallKit.g(StallKit.P_DARKBROWN), "hat": StallKit.c(StallKit.P_BROWN), "apron": StallKit.c(StallKit.P_BROWN)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_BROWN), StallKit.g(StallKit.P_WARM), StallKit.g(StallKit.P_TAN)]
	StallBooth.props(kit, dots)
	# Espresso machine on the counter.
	kit.block(Vector3(-1.1, 1.14, 0.95), Vector3(0.0, 1.8, 1.35), StallKit.m(StallKit.P_WHITE), 0.04, 1)
	StallKit.disc(kit, Vector3(-0.55, 1.6, 1.37), 0.14, 0.04, StallKit.g(StallKit.P_WARM))
	kit.block(Vector3(-0.95, 1.3, 1.1), Vector3(-0.25, 1.36, 1.5), StallKit.m(StallKit.P_GOLD))
	StallKit.bulb(kit, Vector3(-0.9, 1.7, 1.37), 0.05, StallKit.w(StallKit.P_RED))
	# Coffee beans in a pile.
	for i: int in 7:
		StallKit.ball(kit, Vector3(0.3 + 0.12 * float(i % 4), 1.2 + 0.08 * float(i / 4), 1.1 + 0.1 * StallKit.rnd(i)), 0.07, StallKit.c(StallKit.P_DARKBROWN), 5, 3, Vector3(1.0, 0.7, 0.7))
	# Giant cup and saucer.
	var o: Vector3 = Vector3(0.0, ry, -0.5)
	var start: int = kit.size()
	var white: Color = StallKit.g(StallKit.P_WHITE)
	StallKit.spin_shape(kit, o, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.4, 0.0), Vector2(1.75, 0.1), Vector2(1.75, 0.14), Vector2(0.0, 0.2)]), 20, white)
	StallKit.spin_shape(kit, o + Vector3(0.0, 0.12, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.95, 0.25), Vector2(1.25, 1.45), Vector2(1.3, 1.55), Vector2(1.2, 1.55), Vector2(1.15, 1.45), Vector2(0.0, 1.4)]), 20, white)
	StallKit.spin_shape(kit, o + Vector3(0.0, 0.12, 0.0), PackedVector2Array([Vector2(1.02, 0.5), Vector2(1.1, 0.9), Vector2(1.18, 1.3), Vector2(1.22, 1.36)]), 20, StallKit.g(StallKit.P_SKY))
	StallKit.spin_shape(kit, o + Vector3(0.0, 1.6, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.17, 0.0), Vector2(1.17, 0.02), Vector2(0.0, 0.02)]), 20, StallKit.g("#7A4A2B"), false)
	var heart: PackedVector2Array = PackedVector2Array()
	for i: int in 24:
		var t: float = TAU * float(i) / 24.0
		heart.append(Vector2(0.55 * pow(sin(t), 3.0), 0.55 * (13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) / 16.0 * -1.0))
	kit.extrude(heart, o.y + 1.63, o.y + 1.66, StallKit.g(StallKit.P_WARM), Transform3D(Basis(Vector3.UP, 0.4), Vector3(o.x, 0.0, o.z + 0.0)))
	StallKit.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), o + Vector3(1.3, 0.95, 0.0)), 0.42, 0.11, white, 12, 6)
	StallKit.scale_about(kit, start, Vector3(0.0, ry, -0.5), 1.1)
	_back_yard(kit, StallKit.c(StallKit.P_BROWN), StallKit.g("#B98A5A"), StallKit.c(StallKit.P_DARKBROWN), StallKit.c(StallKit.P_TAN), StallKit.g(StallKit.P_WARM), StallKit.c(StallKit.P_TAN), StallKit.c(StallKit.P_WARM), true)
	# Steam, curling up.
	var sk: MeshKit = MeshKit.new()
	StallKit.steam(sk, Vector3.ZERO, 0.2)
	StallKit.steam(sk, Vector3(0.7, 0.1, 0.0), 0.15)
	ContentUtil.add_part(res, sk, Transform3D(Basis.IDENTITY, o + Vector3(-0.4, 2.0, 0.0)), -1, "bob", Vector3.UP, 0.35, 0.22, 0.0)


static func hot_chocolate(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "pyramid", "body": StallKit.g("#9A5A34"), "trim": StallKit.c(StallKit.P_WARM), "awn_a": StallKit.c(StallKit.P_RED), "awn_b": StallKit.c(StallKit.P_WARM), "roof": StallKit.c(StallKit.P_WHITE), "hat": StallKit.c(StallKit.P_RED), "apron": StallKit.c(StallKit.P_RED)})
	# Log bands across the cabin front and sides.
	for i: int in 4:
		var y: float = 0.4 + 0.5 * float(i)
		kit.block(Vector3(-1.62, y, -1.77), Vector3(1.62, y + 0.1, -1.53), StallKit.c(StallKit.P_DARKBROWN))
		kit.block(Vector3(1.38, y, -1.77), Vector3(1.62, y + 0.1, 0.72), StallKit.c(StallKit.P_DARKBROWN))
		kit.block(Vector3(-1.62, y, -1.77), Vector3(-1.38, y + 0.1, 0.72), StallKit.c(StallKit.P_DARKBROWN))
	# Icicles hanging from the snowy roof edge, and a snow cap.
	kit.block(Vector3(-1.95, ry, -2.0), Vector3(1.95, ry + 0.12, 1.0), StallKit.c(StallKit.P_WHITE), 0.05, 1)
	for i: int in 9:
		var ix: float = -1.7 + 0.425 * float(i)
		kit.cylinder(Vector3(ix, 2.62, 0.98), Vector3(ix, 2.62 - 0.12 - 0.12 * StallKit.rnd(i), 0.98), 0.05, 0.0, 5, StallKit.gl(StallKit.P_WHITE), false, true)
	var dots: Array[Color] = [StallKit.g(StallKit.P_BROWN), StallKit.g(StallKit.P_WHITE), StallKit.g(StallKit.P_RED)]
	StallBooth.props(kit, dots)
	# Giant mug with whipped cream, marshmallows and a candy cane.
	var o: Vector3 = Vector3(0.0, ry + 0.12, -0.5)
	var start: int = kit.size()
	var mug: Color = StallKit.g(StallKit.P_RED)
	StallKit.spin_shape(kit, o, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.1, 0.0), Vector2(1.18, 0.1), Vector2(1.2, 1.7), Vector2(1.1, 1.75), Vector2(1.0, 1.7), Vector2(0.0, 1.6)]), 18, mug)
	StallKit.spin_shape(kit, o, PackedVector2Array([Vector2(1.11, 0.35), Vector2(1.185, 0.45), Vector2(1.19, 0.75), Vector2(1.11, 0.65)]), 18, StallKit.g(StallKit.P_WHITE), true)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0 + 0.2
		StallKit.ball(kit, o + Vector3(cos(a) * 1.2, 1.15, sin(a) * 1.2), 0.09, StallKit.g(StallKit.P_WHITE), 5, 3, Vector3(1.0, 1.0, 1.0))
	StallKit.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), o + Vector3(1.3, 0.9, 0.0)), 0.45, 0.13, mug, 14, 6)
	StallKit.spin_shape(kit, o + Vector3(0.0, 1.6, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.04), Vector2(0.0, 0.04)]), 18, StallKit.g("#5A2E1B"), false)
	var cream: Color = StallKit.g(StallKit.P_WHITE)
	StallKit.ball(kit, o + Vector3(0.0, 1.75, 0.0), 0.85, cream, 14, 6, Vector3(1.0, 0.45, 1.0))
	StallKit.ball(kit, o + Vector3(0.0, 2.1, 0.0), 0.6, cream, 12, 6, Vector3(1.0, 0.55, 1.0))
	StallKit.ball(kit, o + Vector3(0.0, 2.4, 0.0), 0.38, cream, 10, 5, Vector3(1.0, 0.7, 1.0))
	StallKit.ball(kit, o + Vector3(0.0, 2.65, 0.0), 0.15, cream, 8, 4, Vector3(0.8, 1.5, 0.8))
	for i: int in 5:
		var a2: float = TAU * float(i) / 5.0 + 0.4
		kit.box(Transform3D(Basis(Vector3.UP, a2) * Basis(Vector3.RIGHT, 0.2), o + Vector3(cos(a2) * 0.9, 1.95, sin(a2) * 0.9)), Vector3(0.17, 0.17, 0.17), StallKit.g(StallKit.P_WARM), 0.05, 1)
	var cane: PackedVector3Array = PackedVector3Array([o + Vector3(0.7, 1.6, 0.4), o + Vector3(0.9, 2.5, 0.3), o + Vector3(1.1, 3.0, 0.2), o + Vector3(1.5, 3.15, 0.2), o + Vector3(1.7, 2.85, 0.2)])
	var cp: PackedVector3Array = StallKit.spline(cane, 6)
	for i: int in cp.size() - 1:
		var cc: Color = StallKit.g(StallKit.P_RED) if (i / 2) % 2 == 0 else StallKit.g(StallKit.P_WHITE)
		kit.cylinder(cp[i], cp[i + 1], 0.07, 0.07, 6, cc, false, true)
	StallKit.scale_about(kit, start, Vector3(0.0, ry, -0.5), 1.1)
	var sk: MeshKit = MeshKit.new()
	StallKit.steam(sk, Vector3.ZERO, 0.17)
	ContentUtil.add_part(res, sk, Transform3D(Basis.IDENTITY, o + Vector3(-0.75, 3.0, 0.0)), -1, "bob", Vector3.UP, 0.3, 0.2, 0.0)
