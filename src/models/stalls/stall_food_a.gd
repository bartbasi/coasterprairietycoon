# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Meal stalls: burger, pizza, hot dog, fries, chicken, noodles, taco. Each has
## a giant version of its food on the roof.



static func burger(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "gable", "body": StallKit.g(StallKit.P_RED), "awn_a": StallKit.c(StallKit.P_YELLOW), "awn_b": StallKit.c(StallKit.P_WHITE)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_TAN), StallKit.g(StallKit.P_LIME), StallKit.g(StallKit.P_RED)]
	StallBooth.props(kit, dots)
	var o: Vector3 = Vector3(0.0, ry, -0.5)
	var hero_start: int = kit.size()
	var bun: Color = StallKit.g(StallKit.P_TAN)
	# Bottom bun.
	StallKit.spin_shape(kit, o, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.95, 0.0), Vector2(1.15, 0.12), Vector2(1.2, 0.3), Vector2(1.08, 0.4), Vector2(0.0, 0.4)]), 14, bun)
	# Lettuce, frilly.
	StallKit.wavy_disc(kit, o + Vector3(0.0, 0.4, 0.0), 1.28, 0.1, 9.0, 0.07, StallKit.c(StallKit.P_LIME), 27)
	# Tomato slices.
	StallKit.spin_shape(kit, o + Vector3(0.0, 0.47, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.1, 0.0), Vector2(1.12, 0.12), Vector2(0.0, 0.12)]), 14, StallKit.g(StallKit.P_RED), false)
	# Patty.
	StallKit.spin_shape(kit, o + Vector3(0.0, 0.59, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.14, 0.0), Vector2(1.2, 0.12), Vector2(1.16, 0.26), Vector2(0.0, 0.28)]), 14, StallKit.c(StallKit.P_DARKBROWN))
	# Cheese square with drooping corners.
	var cy: float = o.y + 0.88
	var cheese: Color = StallKit.g(StallKit.P_YELLOW)
	var hs: float = 0.85
	kit.box(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(o.x, cy, o.z)), Vector3(hs, 0.03, hs), cheese)
	for k: int in 4:
		var ang: float = PI * 0.5 * float(k)
		var tip_dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var corner: Vector3 = Vector3(o.x, cy, o.z) + tip_dir * hs * sqrt(2.0)
		var e1: Vector3 = Vector3(cos(ang + PI * 0.75), 0.0, sin(ang + PI * 0.75))
		var e2: Vector3 = Vector3(cos(ang - PI * 0.75), 0.0, sin(ang - PI * 0.75))
		var tip: Vector3 = corner + tip_dir * 0.05 + Vector3(0.0, -0.28, 0.0)
		kit.tri_flat(corner + e1 * 0.5, corner + e2 * 0.5, tip, cheese, tip_dir)
		kit.tri_flat(corner + e1 * 0.5, corner + e2 * 0.5, tip, StallKit.tone(cheese, -0.2), -tip_dir)
	# Top bun with a lip and seeds.
	StallKit.spin_shape(kit, o + Vector3(0.0, 0.92, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.1, 0.0), Vector2(1.22, 0.1)]), 14, bun)
	StallKit.dome(kit, o + Vector3(0.0, 1.0, 0.0), 1.22, bun, 14, 5, 0.9)
	for i: int in 16:
		var a: float = TAU * StallKit.rnd(i)
		var rr: float = 0.15 + 0.85 * sqrt(StallKit.rnd(i, 2))
		var yy: float = sqrt(maxf(1.0 - rr * rr, 0.0)) * 0.9 * 1.22 + 0.04
		StallKit.ball(kit, o + Vector3(cos(a) * rr * 1.22, 1.0 + yy, sin(a) * rr * 1.22), 0.07, StallKit.c(StallKit.P_WARM), 5, 3, Vector3(1.0, 0.6, 0.6), Basis(Vector3.UP, a))
	StallKit.scale_about(kit, hero_start, o, 1.2)
	# Sauce bottles on the counter.
	for k: int in 2:
		var bx: float = -0.9 + 0.3 * float(k)
		var bc: Color = StallKit.g(StallKit.P_RED) if k == 0 else StallKit.g(StallKit.P_YELLOW)
		kit.cylinder(Vector3(bx, 1.14, 1.1), Vector3(bx, 1.5, 1.1), 0.1, 0.09, 7, bc, true, true)
		kit.cylinder(Vector3(bx, 1.5, 1.1), Vector3(bx, 1.62, 1.1), 0.09, 0.03, 7, bc, true, true)


static func pizza(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "pyramid", "body": StallKit.g(StallKit.P_LEAF), "awn_a": StallKit.c(StallKit.P_RED), "awn_b": StallKit.c(StallKit.P_WHITE), "top": StallKit.g(StallKit.P_WARM)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_RED), StallKit.g(StallKit.P_LIME)]
	StallBooth.props(kit, dots)
	# Pizza box and peel on the counter.
	kit.block(Vector3(-0.2, 1.14, 1.0), Vector3(0.6, 1.24, 1.4), StallKit.c(StallKit.P_WARM), 0.02, 1)
	kit.block(Vector3(-0.2, 1.24, 1.0), Vector3(0.6, 1.28, 1.4), StallKit.c(StallKit.P_RED))
	# A slice standing on a post, tip down, leaning back a little.
	var slice: MeshKit = MeshKit.new()
	var crust: Color = StallKit.g(StallKit.P_TAN)
	var tri_pts: PackedVector2Array = PackedVector2Array([Vector2(0.0, -1.6), Vector2(-1.35, 1.2), Vector2(1.35, 1.2)])
	StallKit.plate(slice, tri_pts, -0.12, 0.12, crust)
	var cheese: Color = StallKit.g(StallKit.P_YELLOW)
	var inner: PackedVector2Array = PackedVector2Array([Vector2(0.0, -1.38), Vector2(-1.17, 0.95), Vector2(1.17, 0.95)])
	StallKit.plate(slice, inner, 0.1, 0.2, cheese)
	slice.cylinder(Vector3(-1.45, 1.22, 0.0), Vector3(1.45, 1.22, 0.0), 0.3, 0.3, 8, crust, true, true)
	for i: int in 6:
		StallKit.ball(slice, Vector3(-1.2 + 0.48 * float(i), 1.5, 0.0), 0.1, crust, 5, 3)
	# Cheese drips over the edges and the tip.
	StallKit.drip(slice, Vector3(-0.8, 0.0, 0.2), 0.07, 0.4, cheese)
	StallKit.drip(slice, Vector3(0.75, 0.15, 0.2), 0.07, 0.55, cheese)
	StallKit.drip(slice, Vector3(0.1, -1.3, 0.2), 0.09, 0.45, cheese)
	StallKit.drip(slice, Vector3(-0.35, -0.7, 0.2), 0.06, 0.3, cheese)
	StallKit.drip(slice, Vector3(0.45, -0.65, 0.2), 0.06, 0.25, cheese)
	# Pepperoni, olives and basil.
	var pep: Array[Vector2] = [Vector2(-0.45, 0.6), Vector2(0.5, 0.65), Vector2(0.0, 0.0), Vector2(-0.3, -0.55), Vector2(0.35, -0.45)]
	for i: int in pep.size():
		var r: float = 0.27 - 0.01 * float(i)
		StallKit.coin(slice, Vector3(pep[i].x, pep[i].y, 0.25), r, 0.08, StallKit.g(StallKit.P_RED), 12)
		StallKit.ball(slice, Vector3(pep[i].x + 0.08, pep[i].y + 0.05, 0.31), 0.05, StallKit.c("#B01E2A"), 5, 3)
	for p: Vector2 in [Vector2(0.9, 0.7), Vector2(-0.8, 0.85), Vector2(0.25, 0.35)]:
		StallKit.torus(slice, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(p.x, p.y, 0.28)), 0.1, 0.04, StallKit.c(StallKit.P_NAVY), 8, 4)
	for p: Vector2 in [Vector2(-0.1, 0.9), Vector2(0.75, 0.15), Vector2(-0.65, 0.15)]:
		StallKit.ball(slice, Vector3(p.x, p.y, 0.26), 0.17, StallKit.c(StallKit.P_LIME), 6, 3, Vector3(1.0, 0.5, 0.25), Basis(Vector3.BACK, p.x))
	slice.transform_from(0, Transform3D(Basis(Vector3.RIGHT, -0.2) * Basis.from_scale(Vector3(1.1, 1.1, 1.1)), Vector3(0.0, ry + 1.6, -0.5)))
	kit.append_kit(slice)
	kit.cylinder(Vector3(0.0, ry, -0.5), Vector3(0.0, ry + 0.5, -0.5), 0.1, 0.07, 6, StallKit.m(StallKit.P_WHITE))
	kit.cylinder(Vector3(0.0, ry, -0.5), Vector3(0.0, ry + 0.08, -0.5), 0.35, 0.35, 8, StallKit.m(StallKit.P_WHITE))


static func hotdog(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "barrel", "body": StallKit.g(StallKit.P_YELLOW), "awn_a": StallKit.c(StallKit.P_RED), "awn_b": StallKit.c(StallKit.P_WHITE), "trim": StallKit.c(StallKit.P_WARM)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_CORAL), StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_RED)]
	StallBooth.props(kit, dots)
	var o: Vector3 = Vector3(0.0, ry, -0.5)
	var dog_start: int = kit.size()
	var bun: Color = StallKit.g(StallKit.P_TAN)
	for s: float in [-1.0, 1.0]:
		StallKit.ball(kit, o + Vector3(0.0, 0.55, s * 0.42), 0.5, bun, 14, 8, Vector3(3.9, 1.1, 0.9))
	StallKit.ball(kit, o + Vector3(0.0, 0.62, 0.0), 0.42, StallKit.g(StallKit.P_CORAL), 12, 7, Vector3(5.0, 0.95, 0.95))
	# Mustard zigzag and ketchup dots.
	var zig: PackedVector3Array = PackedVector3Array()
	for i: int in 25:
		var x: float = -1.7 + 3.4 * float(i) / 24.0
		var side: float = 0.16 if i % 2 == 0 else -0.16
		var yy: float = 0.62 + 0.4 * sqrt(maxf(1.0 - (x / 2.05) * (x / 2.05), 0.0)) + 0.03
		zig.append(o + Vector3(x, yy, side))
	StallKit.tube(kit, zig, 0.06, StallKit.g(StallKit.P_YELLOW), 5)
	# Toothpick flags in each end.
	for s2: float in [-1.0, 1.0]:
		kit.cylinder(o + Vector3(s2 * 1.7, 0.95, 0.0), o + Vector3(s2 * 1.7, 1.7, 0.0), 0.025, 0.025, 4, StallKit.c(StallKit.P_WARM), false, false)
		kit.tri_flat(o + Vector3(s2 * 1.7, 1.7, 0.0), o + Vector3(s2 * 1.7, 1.45, 0.0), o + Vector3(s2 * 1.7 + s2 * 0.35, 1.58, 0.0), StallKit.g(StallKit.P_RED if s2 < 0.0 else StallKit.P_SKY), Vector3.BACK)
		kit.tri_flat(o + Vector3(s2 * 1.7, 1.7, 0.0), o + Vector3(s2 * 1.7, 1.45, 0.0), o + Vector3(s2 * 1.7 + s2 * 0.35, 1.58, 0.0), StallKit.g(StallKit.P_RED if s2 < 0.0 else StallKit.P_SKY), Vector3.FORWARD)
	StallKit.scale_about(kit, dog_start, o, 1.04)
	# Grill roller on the counter.
	for i: int in 4:
		kit.cylinder(Vector3(-0.8, 1.26, 0.95 + 0.14 * float(i)), Vector3(0.1, 1.26, 0.95 + 0.14 * float(i)), 0.05, 0.05, 6, StallKit.m(StallKit.P_WHITE), true, true)


static func fries(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "parasol", "body": StallKit.g(StallKit.P_YELLOW), "awn_a": StallKit.c(StallKit.P_RED), "awn_b": StallKit.c(StallKit.P_WARM), "trim": StallKit.c(StallKit.P_WARM)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_GOLD), StallKit.g(StallKit.P_RED), StallKit.g(StallKit.P_WHITE)]
	StallBooth.props(kit, dots, StallKit.g(StallKit.P_GOLD))
	var o: Vector3 = Vector3(0.0, ry, -0.5)
	var carton: Color = StallKit.g(StallKit.P_RED)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.85, 0.0), Vector2(1.35, 1.6), Vector2(0.0, 1.6)])
	kit.lathe(Transform3D(Basis(Vector3.UP, PI * 0.25), o), prof, 4, carton, false)
	kit.lathe(Transform3D(Basis(Vector3.UP, PI * 0.25), o), PackedVector2Array([Vector2(0.99, 0.5), Vector2(1.1, 0.85), Vector2(1.14, 0.95), Vector2(1.02, 0.6)]), 4, StallKit.g(StallKit.P_YELLOW), false)
	kit.lathe(Transform3D(Basis(Vector3.UP, PI * 0.25), o + Vector3(0.0, 1.6, 0.0)), PackedVector2Array([Vector2(1.35, -0.05), Vector2(1.45, 0.0), Vector2(1.45, 0.08), Vector2(1.3, 0.08)]), 4, StallKit.g(StallKit.P_YELLOW), false)
	# Fries: sticks of different lengths, leaning a little.
	var fry: Color = StallKit.g(StallKit.P_GOLD)
	for i: int in 22:
		var fx: float = -0.85 + 1.7 * StallKit.rnd(i)
		var fz: float = -0.85 + 1.7 * StallKit.rnd(i, 3)
		var top: float = 2.2 + 1.1 * StallKit.rnd(i, 5)
		var lean: Vector3 = Vector3(fx * 0.25 + (StallKit.rnd(i, 7) - 0.5) * 0.3, 0.0, fz * 0.25 + (StallKit.rnd(i, 9) - 0.5) * 0.3)
		var a: Vector3 = o + Vector3(fx, 1.2, fz)
		var b: Vector3 = o + Vector3(fx, top, fz) + lean
		var col: Color = fry if i % 5 != 0 else StallKit.g(StallKit.P_ORANGE)
		kit.cylinder(a, b, 0.11, 0.11, 4, col, true, false)
	for i: int in 6:
		StallKit.ball(kit, o + Vector3(-0.6 + 0.24 * float(i), 1.7, 0.8 - 0.1 * float(i % 2)), 0.05, StallKit.c(StallKit.P_WHITE), 4, 3)


static func chicken(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "tent", "body": StallKit.g(StallKit.P_CORAL), "trim": StallKit.c(StallKit.P_WARM), "awn_a": StallKit.c(StallKit.P_WARM), "awn_b": StallKit.c(StallKit.P_RED), "roof": StallKit.c(StallKit.P_YELLOW)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_ORANGE), StallKit.g(StallKit.P_GOLD), StallKit.g(StallKit.P_WARM)]
	StallBooth.props(kit, dots)
	# Two crossed drumsticks, meat up, bones crossing low.
	var meat: Color = StallKit.g("#E8902E")
	var crisp: Color = StallKit.g("#B8601C")
	var bone: Color = StallKit.c(StallKit.P_WARM)
	var start: int = kit.size()
	var o: Vector3 = Vector3(0.0, ry + 0.1, -0.35)
	for s: float in [-1.0, 1.0]:
		StallKit.drumstick(kit, Transform3D(Basis(Vector3.BACK, s * 0.5), o + Vector3(-s * 0.15, 0.0, 0.0)), meat, crisp, bone)
	StallKit.scale_about(kit, start, o, 1.0)
	# Rooster weathervane on a post, turning slowly.
	kit.cylinder(Vector3(-1.55, ry, -1.45), Vector3(-1.55, ry + 1.0, -1.45), 0.04, 0.04, 5, StallKit.m(StallKit.P_WHITE))
	var rk: MeshKit = MeshKit.new()
	StallKit.ball(rk, Vector3(0.0, 0.0, 0.0), 0.28, StallKit.g(StallKit.P_RED), 8, 5, Vector3(1.0, 0.9, 1.3))
	StallKit.ball(rk, Vector3(0.0, 0.3, 0.2), 0.18, StallKit.g(StallKit.P_RED), 7, 4)
	rk.cylinder(Vector3(0.0, 0.34, 0.34), Vector3(0.0, 0.3, 0.5), 0.05, 0.0, 4, StallKit.g(StallKit.P_YELLOW), false, false)
	StallKit.ball(rk, Vector3(0.0, 0.5, 0.2), 0.07, StallKit.g(StallKit.P_CORAL), 5, 3, Vector3(0.6, 1.0, 1.0))
	for i: int in 3:
		var tilt: float = -0.5 + 0.5 * float(i)
		StallKit.ball(rk, Vector3(0.0, 0.2 + 0.25 * sin(tilt + 1.0), -0.35 - 0.1 * cos(tilt)), 0.12, StallKit.g(StallKit.P_ORANGE if i != 1 else StallKit.P_YELLOW), 6, 4, Vector3(0.5, 1.6, 0.5), Basis(Vector3.RIGHT, 0.7 - 0.5 * float(i)))
	rk.cylinder(Vector3(0.0, -0.4, 0.0), Vector3(0.0, -0.25, 0.0), 0.04, 0.04, 4, StallKit.m(StallKit.P_WHITE))
	ContentUtil.add_part(res, rk, Transform3D(Basis.IDENTITY, Vector3(-1.55, ry + 1.2, -1.45)), -1, "spin", Vector3.UP, 0.6, 0.0, 0.0)


static func noodle(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "stepped", "body": StallKit.g(StallKit.P_RED), "trim": StallKit.c(StallKit.P_WARM), "awn_a": StallKit.c(StallKit.P_NAVY), "awn_b": StallKit.c(StallKit.P_WARM), "roof": StallKit.g(StallKit.P_NAVY), "top": StallKit.g(StallKit.P_BROWN)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_GOLD), StallKit.g(StallKit.P_PINK), StallKit.g(StallKit.P_LEAF)]
	StallBooth.props(kit, dots)
	# Paper lanterns along the awning.
	for i: int in 4:
		var lx: float = -1.35 + 0.9 * float(i)
		kit.cylinder(Vector3(lx, 1.98, 1.85), Vector3(lx, 1.75, 1.85), 0.01, 0.01, 3, StallKit.c(StallKit.P_NAVY), false, false)
		StallKit.ball(kit, Vector3(lx, 1.55, 1.85), 0.21, StallKit.w(StallKit.P_CORAL), 8, 5, Vector3(1.0, 1.2, 1.0))
	var o: Vector3 = Vector3(0.0, ry, -0.5)
	var white: Color = StallKit.g(StallKit.P_WHITE)
	var bowl: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.62, 0.12), Vector2(1.0, 0.5), Vector2(1.4, 1.1), Vector2(1.48, 1.3), Vector2(1.4, 1.3), Vector2(1.3, 1.1), Vector2(0.0, 1.1)])
	StallKit.spin_shape(kit, o, bowl, 16, white)
	StallKit.spin_shape(kit, o + Vector3(0.0, 0.0, 0.0), PackedVector2Array([Vector2(1.03, 0.55), Vector2(1.18, 0.78), Vector2(1.33, 1.0), Vector2(1.36, 1.05)]), 16, StallKit.g(StallKit.P_ROYAL), true)
	StallKit.spin_shape(kit, o + Vector3(0.0, 1.18, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.34, 0.0), Vector2(1.34, 0.02), Vector2(0.0, 0.02)]), 16, StallKit.g("#E39A3B"), false)
	# Noodle coils, a naruto swirl, egg, seaweed and scallions.
	var nd: Color = StallKit.g("#FFE08A")
	for i: int in 6:
		var coil_y: float = 1.2 + 0.07 * float(i)
		StallKit.torus(kit, Transform3D(Basis(Vector3.RIGHT, 0.12 * sin(float(i) * 2.0)), o + Vector3(0.1 * sin(float(i)), coil_y, 0.1 * cos(float(i)))), 0.95 - 0.1 * float(i), 0.09, nd, 14, 5)
	StallKit.coin(kit, o + Vector3(0.7, 1.52, 0.45), 0.26, 0.07, StallKit.g(StallKit.P_PINK), 12, Basis(Vector3.RIGHT, -0.5))
	StallKit.coin(kit, o + Vector3(0.7, 1.56, 0.45), 0.13, 0.06, StallKit.g(StallKit.P_WHITE), 10, Basis(Vector3.RIGHT, -0.5))
	StallKit.ball(kit, o + Vector3(-0.55, 1.5, 0.5), 0.3, StallKit.g(StallKit.P_WARM), 10, 6, Vector3(1.0, 0.55, 0.8))
	StallKit.ball(kit, o + Vector3(-0.55, 1.62, 0.5), 0.14, StallKit.g(StallKit.P_ORANGE), 8, 4)
	kit.block(o + Vector3(0.2, 1.2, -0.95), o + Vector3(0.95, 2.0, -0.9), StallKit.c("#1F3B2F"))
	for i: int in 7:
		var a: float = TAU * StallKit.rnd(i, 11)
		var rr: float = 0.2 + 0.5 * StallKit.rnd(i, 12)
		StallKit.torus(kit, Transform3D(Basis.IDENTITY, o + Vector3(cos(a) * rr, 1.62, sin(a) * rr - 0.1)), 0.06, 0.025, StallKit.c(StallKit.P_LIME), 6, 4)
	# Chopsticks lifting noodles.
	var sticks: Color = StallKit.c(StallKit.P_BROWN)
	kit.cylinder(o + Vector3(0.3, 1.3, 0.2), o + Vector3(1.6, 2.7, 0.6), 0.035, 0.05, 5, sticks, true, false)
	kit.cylinder(o + Vector3(0.45, 1.3, 0.3), o + Vector3(1.75, 2.7, 0.7), 0.035, 0.05, 5, sticks, true, false)
	var lift: PackedVector3Array = PackedVector3Array([o + Vector3(0.35, 1.5, 0.25), o + Vector3(0.5, 1.9, 0.3), o + Vector3(0.3, 2.2, 0.2), o + Vector3(0.7, 2.3, 0.3), o + Vector3(0.95, 1.9, 0.3)])
	StallKit.tube(kit, StallKit.spline(lift, 6), 0.06, nd, 5)
	# Steam puffs drifting up, one part.
	var sk: MeshKit = MeshKit.new()
	StallKit.steam(sk, Vector3.ZERO, 0.16)
	ContentUtil.add_part(res, sk, Transform3D(Basis.IDENTITY, o + Vector3(-0.3, 2.0, 0.1)), -1, "bob", Vector3.UP, 0.4, 0.2, 0.0)


static func taco(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "pyramid", "body": StallKit.g(StallKit.P_ORANGE), "trim": StallKit.c(StallKit.P_WARM), "awn_a": StallKit.c(StallKit.P_LEAF), "awn_b": StallKit.c(StallKit.P_WARM), "roof": StallKit.c(StallKit.P_LEAF)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_LIME), StallKit.g(StallKit.P_RED)]
	StallBooth.props(kit, dots)
	# Paper flags across the front.
	var flags: Array[Color] = [StallKit.c(StallKit.P_MAGENTA), StallKit.c(StallKit.P_YELLOW), StallKit.c(StallKit.P_MINT), StallKit.c(StallKit.P_SKY), StallKit.c(StallKit.P_CORAL)]
	StallKit.bunting(kit, Vector3(-1.9, 2.55, 1.0), Vector3(1.9, 2.55, 1.0), 10, flags, 0.25, 0.28)
	var o: Vector3 = Vector3(0.0, ry + 1.5, -0.45)
	var taco_start: int = kit.size()
	var shell: Color = StallKit.g(StallKit.P_YELLOW)
	var fold: Color = StallKit.g(StallKit.P_GOLD)
	var r: float = 1.5
	var half_pts: PackedVector2Array = PackedVector2Array()
	for i: int in 13:
		var a: float = PI + PI * float(i) / 12.0
		half_pts.append(Vector2(cos(a) * r, sin(a) * r))
	StallKit.plate(kit, half_pts, 0.45, 0.55, shell, Transform3D(Basis.IDENTITY, o))
	StallKit.plate(kit, half_pts, -0.55, -0.45, shell, Transform3D(Basis.IDENTITY, o))
	for i: int in 12:
		var a0: float = PI + PI * float(i) / 12.0
		var a1: float = PI + PI * float(i + 1) / 12.0
		var p0: Vector3 = Vector3(cos(a0) * r, sin(a0) * r, 0.0)
		var p1: Vector3 = Vector3(cos(a1) * r, sin(a1) * r, 0.0)
		var zo: Vector3 = Vector3(0.0, 0.0, 0.55)
		kit.quad_flat(o + p0 - zo, o + p1 - zo, o + p1 + zo, o + p0 + zo, fold, p0 + p1)
		kit.quad_flat(o + p0 * 0.93 - zo * 0.8, o + p1 * 0.93 - zo * 0.8, o + p1 * 0.93 + zo * 0.8, o + p0 * 0.93 + zo * 0.8, StallKit.tone(fold, -0.15), -(p0 + p1))
	for i: int in 6:
		var a2: float = PI + 0.5 + 2.1 * StallKit.rnd(i, 31)
		StallKit.ball(kit, o + Vector3(cos(a2) * r * 0.8, sin(a2) * r * 0.8, 0.56), 0.08, fold, 5, 3, Vector3(1.0, 1.0, 0.3))
	# Fillings heaped between the plates.
	for i: int in 12:
		var fx: float = -1.3 + 2.6 * float(i) / 11.0
		StallKit.ball(kit, o + Vector3(fx, 0.12 + 0.08 * sin(float(i) * 1.7), 0.0), 0.3, StallKit.c(StallKit.P_LIME if i % 2 == 0 else "#A4D65E"), 7, 5, Vector3(1.0, 0.9, 1.3))
	for i: int in 6:
		var tx: float = -1.1 + 0.45 * float(i)
		kit.box(Transform3D(Basis(Vector3.UP, float(i)), o + Vector3(tx, 0.42, 0.18 * sin(float(i) * 2.0))), Vector3(0.12, 0.12, 0.12), StallKit.g(StallKit.P_RED))
	for i: int in 10:
		var sx: float = -1.2 + 0.27 * float(i)
		kit.box(Transform3D(Basis(Vector3.RIGHT, 0.4) * Basis(Vector3.UP, StallKit.rnd(i)), o + Vector3(sx, 0.5, -0.15 + 0.3 * StallKit.rnd(i, 4))), Vector3(0.14, 0.02, 0.05), StallKit.g(StallKit.P_ORANGE))
	for i: int in 5:
		StallKit.ball(kit, o + Vector3(-1.0 + 0.5 * float(i), 0.0, 0.0), 0.2, StallKit.c("#7A3E22"), 6, 4)
	StallKit.dome(kit, o + Vector3(1.45, 0.3, 0.9), 0.3, StallKit.g(StallKit.P_LIME), 8, 3, 0.8)
	StallKit.scale_about(kit, taco_start, Vector3(0.0, ry, -0.45), 1.3)
	# Salsa bowl and chips on the counter.
	StallKit.spin_shape(kit, Vector3(-0.8, 1.14, 1.05), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.18, 0.0), Vector2(0.28, 0.2), Vector2(0.0, 0.2)]), 8, StallKit.g(StallKit.P_ROYAL), false)
	StallKit.spin_shape(kit, Vector3(-0.8, 1.32, 1.05), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.25, 0.0), Vector2(0.25, 0.02), Vector2(0.0, 0.02)]), 8, StallKit.g(StallKit.P_RED), false)
