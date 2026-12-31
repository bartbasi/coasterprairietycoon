# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Snack and sweet stalls: popcorn, cotton candy, ice cream, donuts, pretzels
## and candy apples.



static func popcorn(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "tent", "body": StallKit.g(StallKit.P_RED), "awn_a": StallKit.c(StallKit.P_RED), "awn_b": StallKit.c(StallKit.P_WARM), "roof": StallKit.c(StallKit.P_YELLOW), "hat": StallKit.c(StallKit.P_RED), "apron": StallKit.c(StallKit.P_RED)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_WARM), StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_RED)]
	StallBooth.props(kit, dots)
	# A glass popcorn machine on the counter.
	kit.block(Vector3(-0.9, 1.14, 0.95), Vector3(0.2, 1.22, 1.4), StallKit.m(StallKit.P_GOLD))
	kit.block(Vector3(-0.86, 1.22, 0.99), Vector3(0.16, 1.9, 1.36), StallKit.gl(StallKit.P_SKY))
	kit.block(Vector3(-0.9, 1.9, 0.95), Vector3(0.2, 1.98, 1.4), StallKit.m(StallKit.P_GOLD))
	for i: int in 10:
		StallKit.ball(kit, Vector3(-0.7 + 0.12 * float(i % 5), 1.3 + 0.12 * float(i / 5), 1.1 + 0.15 * StallKit.rnd(i)), 0.1, StallKit.g(StallKit.P_WARM), 5, 3)
	# Giant bucket with red and white stripes.
	var o: Vector3 = Vector3(0.0, ry, -0.5)
	var start: int = kit.size()
	var stripes: PackedColorArray = PackedColorArray([StallKit.g(StallKit.P_RED), StallKit.g(StallKit.P_WHITE)])
	kit.lathe(Transform3D(Basis.IDENTITY, o), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.85, 0.0), Vector2(1.3, 1.8)]), 16, stripes[0], false, 0.0, stripes)
	StallKit.spin_shape(kit, o + Vector3(0.0, 1.8, 0.0), PackedVector2Array([Vector2(1.28, -0.12), Vector2(1.42, -0.02), Vector2(1.42, 0.1), Vector2(1.3, 0.1)]), 16, StallKit.g(StallKit.P_YELLOW), false)
	# Popcorn heap over the rim.
	var cols: Array[Color] = [StallKit.g(StallKit.P_WARM), StallKit.g(StallKit.P_CREAM), StallKit.g(StallKit.P_YELLOW)]
	for i: int in 44:
		var a: float = TAU * StallKit.rnd(i, 1)
		var rr: float = 1.2 * sqrt(StallKit.rnd(i, 2))
		var h: float = 1.75 + 0.75 * (1.0 - (rr / 1.2) * (rr / 1.2)) + 0.12 * StallKit.rnd(i, 3)
		StallKit.ball(kit, o + Vector3(cos(a) * rr, h, sin(a) * rr), 0.2 + 0.1 * StallKit.rnd(i, 4), cols[i % 3], 5, 3, Vector3(1.0, 0.9, 1.0), Basis(Vector3.UP, a))
	for i: int in 5:
		StallKit.ball(kit, o + Vector3(1.0 + 0.2 * float(i), 0.12, 0.2 * float(i % 3)), 0.12, cols[i % 3], 5, 3)
	StallKit.scale_about(kit, start, o, 1.1)


static func cotton(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "parasol", "body": StallKit.g(StallKit.P_PINK), "awn_a": StallKit.c(StallKit.P_SKY), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_VIOLET), "hat": StallKit.c(StallKit.P_SKY), "apron": StallKit.c(StallKit.P_SKY)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_PINK), StallKit.g(StallKit.P_SKY), StallKit.g(StallKit.P_VIOLET)]
	StallBooth.props(kit, dots)
	# Candy striped stick.
	var stripes: PackedColorArray = PackedColorArray([StallKit.g(StallKit.P_WHITE), StallKit.g(StallKit.P_MAGENTA)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, ry, -0.5)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.15, 1.9)]), 8, stripes[0], false, 0.0, stripes)
	# Cloud of pink and violet puffs on top, turning slowly.
	var cl: MeshKit = MeshKit.new()
	var puffs: Array[Color] = [StallKit.c(StallKit.P_PINK), StallKit.c(StallKit.P_BLUSH), StallKit.c(StallKit.P_VIOLET), StallKit.c("#FFB3E0"), StallKit.c("#C9A5FF")]
	for i: int in 14:
		var a: float = TAU * float(i) / 7.0
		var ring: float = 0.0 if i < 7 else 1.0
		var rr: float = 0.85 - 0.45 * ring
		var yy: float = 0.15 * sin(a * 2.0) + 0.55 * ring
		StallKit.ball(cl, Vector3(cos(a) * rr, yy, sin(a) * rr), 0.52 - 0.08 * ring, puffs[i % 5], 8, 5)
	StallKit.ball(cl, Vector3(0.0, 0.25, 0.0), 0.7, puffs[1], 8, 5)
	StallKit.ball(cl, Vector3(0.0, 1.0, 0.0), 0.4, puffs[0], 8, 5)
	cl.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.3, 1.3, 1.3)), Vector3.ZERO))
	ContentUtil.add_part(res, cl, Transform3D(Basis.IDENTITY, Vector3(0.0, ry + 2.4, -0.5)), -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	# Cones of cotton candy in a rack on the counter.
	kit.block(Vector3(-1.2, 1.14, 0.95), Vector3(0.0, 1.3, 1.35), StallKit.g(StallKit.P_WHITE), 0.02, 1)
	for i: int in 4:
		var cx: Vector3 = Vector3(-1.05 + 0.3 * float(i), 1.3, 1.15)
		kit.cylinder(cx, cx + Vector3(0.0, 0.5, 0.0), 0.04, 0.04, 4, StallKit.c(StallKit.P_WARM), false, false)
		StallKit.ball(kit, cx + Vector3(0.0, 0.65, 0.0), 0.2, puffs[i % 5], 7, 4, Vector3(1.0, 1.2, 1.0))


static func ice_cream(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "barrel", "body": StallKit.g(StallKit.P_MINT), "awn_a": StallKit.c(StallKit.P_PINK), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_BLUSH), "hat": StallKit.c(StallKit.P_PINK), "apron": StallKit.c(StallKit.P_PINK)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_PINK), StallKit.g(StallKit.P_MINT), StallKit.g(StallKit.P_YELLOW)]
	StallBooth.props(kit, dots)
	var o: Vector3 = Vector3(0.0, ry + 0.4, -0.5)
	var start: int = kit.size()
	kit.cylinder(Vector3(0.0, ry, -0.5), o, 0.07, 0.07, 6, StallKit.m(StallKit.P_WHITE))
	# Waffle cone with grid lines.
	var waffle: PackedColorArray = PackedColorArray([StallKit.g("#E8B060"), StallKit.g("#D99A44")])
	kit.lathe(Transform3D(Basis.IDENTITY, o), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 1.7)]), 12, waffle[0], false, 0.0, waffle)
	for k: int in 3:
		var y: float = 0.4 + 0.45 * float(k)
		kit.lathe(Transform3D(Basis.IDENTITY, o), PackedVector2Array([Vector2(0.9 * y / 1.7 + 0.02, y - 0.03), Vector2(0.9 * (y + 0.06) / 1.7 + 0.02, y + 0.03)]), 12, StallKit.g("#B9772E"), false)
	# Scoops with drips.
	var pink: Color = StallKit.g(StallKit.P_PINK)
	var mint: Color = StallKit.g(StallKit.P_MINT)
	var cream: Color = StallKit.g(StallKit.P_WARM)
	var s1: Vector3 = o + Vector3(0.0, 2.2, 0.0)
	StallKit.ball(kit, s1, 0.95, pink, 14, 9)
	StallKit.wavy_disc(kit, o + Vector3(0.0, 1.62, 0.0), 0.98, 0.1, 8.0, 0.14, pink, 24)
	for i: int in 7:
		var a: float = TAU * float(i) / 7.0 + 0.3
		StallKit.drip(kit, o + Vector3(cos(a) * 0.98, 1.66, sin(a) * 0.98), 0.07, 0.15 + 0.25 * StallKit.rnd(i, 3), pink)
	var s2: Vector3 = o + Vector3(0.0, 3.1, 0.0)
	StallKit.ball(kit, s2, 0.72, mint, 12, 8)
	StallKit.wavy_disc(kit, o + Vector3(0.0, 2.72, 0.0), 0.74, 0.08, 7.0, 0.1, mint, 20)
	for i: int in 5:
		var a2: float = TAU * float(i) / 5.0
		StallKit.drip(kit, o + Vector3(cos(a2) * 0.74, 2.76, sin(a2) * 0.74), 0.06, 0.12 + 0.18 * StallKit.rnd(i, 5), mint)
	# Cherry and sprinkles.
	StallKit.ball(kit, o + Vector3(0.0, 3.95, 0.0), 0.22, StallKit.g(StallKit.P_RED), 9, 6)
	var stem: PackedVector3Array = PackedVector3Array([o + Vector3(0.0, 4.1, 0.0), o + Vector3(0.1, 4.35, 0.0), o + Vector3(0.3, 4.5, 0.0)])
	StallKit.tube(kit, StallKit.spline(stem, 4), 0.02, StallKit.c(StallKit.P_LEAF), 4)
	var sprinkle: Array[String] = [StallKit.P_YELLOW, StallKit.P_RED, StallKit.P_SKY, StallKit.P_WHITE, StallKit.P_VIOLET]
	for i: int in 20:
		var a3: float = TAU * StallKit.rnd(i, 7)
		var el: float = 0.2 + 1.1 * StallKit.rnd(i, 8)
		var rr: float = 0.97
		var p: Vector3 = s1 + Vector3(cos(a3) * cos(el) * rr, sin(el) * rr, sin(a3) * cos(el) * rr)
		kit.box(Transform3D(Basis(Vector3.UP, a3 + float(i)), p), Vector3(0.09, 0.025, 0.025), StallKit.g(sprinkle[i % 5]))
	StallKit.scale_about(kit, start, Vector3(0.0, ry, -0.5), 1.1)
	# Small cones on a counter tray.
	for i: int in 3:
		var cx: float = -1.0 + 0.4 * float(i)
		kit.cylinder(Vector3(cx, 1.14, 1.15), Vector3(cx, 1.55, 1.15), 0.0, 0.13, 8, StallKit.g("#E8B060"), false, false)
		StallKit.ball(kit, Vector3(cx, 1.62, 1.15), 0.15, [pink, mint, cream][i], 7, 5)


static func donut(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "stepped", "body": StallKit.g(StallKit.P_WARM), "awn_a": StallKit.c(StallKit.P_MAGENTA), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_SKY), "hat": StallKit.c(StallKit.P_PINK), "apron": StallKit.c(StallKit.P_PINK), "trim": StallKit.c(StallKit.P_WARM)})
	# Sky blue band round the body so the cream wall pops.
	kit.block(Vector3(-1.62, 0.5, -1.77), Vector3(1.62, 0.7, 0.72), StallKit.g(StallKit.P_SKY))
	var dots: Array[Color] = [StallKit.g(StallKit.P_PINK), StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_SKY)]
	StallBooth.props(kit, dots)
	# A stand with two small donuts on the counter.
	for i: int in 2:
		var cx: float = -0.9 + 0.55 * float(i)
		kit.cylinder(Vector3(cx, 1.14, 1.1), Vector3(cx, 1.4, 1.1), 0.05, 0.2, 8, StallKit.m(StallKit.P_WHITE))
		StallKit.torus(kit, Transform3D(Basis.IDENTITY, Vector3(cx, 1.5, 1.1)), 0.2, 0.09, StallKit.g(StallKit.P_PINK if i == 0 else StallKit.P_YELLOW), 12, 6)
	# The giant donut, tilted toward the street, turning on its own axis.
	var dk: MeshKit = MeshKit.new()
	var dough: Color = StallKit.g("#E7A956")
	StallKit.torus(dk, Transform3D.IDENTITY, 1.25, 0.58, dough, 20, 8)
	StallKit.torus(dk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.01, 0.0)), 1.25, 0.63, StallKit.g(StallKit.P_PINK), 20, 8, 0.12, PI - 0.1, 0.3, 4.0)
	var sprinkle: Array[String] = [StallKit.P_YELLOW, StallKit.P_SKY, StallKit.P_WHITE, StallKit.P_MINT, StallKit.P_VIOLET, StallKit.P_ORANGE]
	for i: int in 30:
		var th: float = TAU * StallKit.rnd(i, 1)
		var s: float = 0.4 + 2.1 * StallKit.rnd(i, 2)
		var rr: float = 1.25 + 0.64 * cos(s)
		var p: Vector3 = Vector3(cos(th) * rr, 0.64 * sin(s), sin(th) * rr)
		dk.box(Transform3D(Basis(Vector3.UP, th + float(i) * 2.0), p), Vector3(0.12, 0.03, 0.03), StallKit.g(sprinkle[i % 6]))
	var tilt: Basis = Basis(Vector3.RIGHT, PI * 0.5 - 0.5)
	ContentUtil.add_part(res, dk, Transform3D(tilt, Vector3(0.0, ry + 1.9, -0.5)), -1, "spin", Vector3.UP, 0.4, 0.0, 0.0)
	# A fork-shaped holder: two chrome legs.
	for s2: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(s2 * 0.7, ry, -0.9), Vector3(s2 * 0.1, ry + 1.7, -0.5), 0.07, 0.07, 6, StallKit.m(StallKit.P_WHITE))


static func pretzel(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "gable", "body": StallKit.g(StallKit.P_ROYAL), "awn_a": StallKit.c(StallKit.P_ROYAL), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_SKY), "top": StallKit.g(StallKit.P_TAN), "hat": StallKit.c(StallKit.P_WHITE), "apron": StallKit.c(StallKit.P_SKY)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_TAN), StallKit.g(StallKit.P_WHITE), StallKit.g(StallKit.P_YELLOW)]
	StallBooth.props(kit, dots)
	# Pretzel path in x, y, with a small z lift where the arms cross.
	var ctrl: PackedVector3Array = PackedVector3Array([
		Vector3(-0.78, -0.78, 0.2), Vector3(-0.38, -0.38, 0.2), Vector3(0.0, 0.05, 0.17), Vector3(0.4, 0.55, 0.0), Vector3(0.72, 1.0, 0.0),
		Vector3(1.15, 0.55, 0.0), Vector3(1.08, -0.2, 0.0), Vector3(0.62, -0.9, 0.0), Vector3(0.0, -1.15, 0.0), Vector3(-0.62, -0.9, 0.0),
		Vector3(-1.08, -0.2, 0.0), Vector3(-1.15, 0.55, 0.0), Vector3(-0.72, 1.0, 0.0), Vector3(-0.4, 0.55, 0.0), Vector3(0.0, 0.05, -0.17),
		Vector3(0.38, -0.38, 0.0), Vector3(0.78, -0.78, 0.2)])
	var path: PackedVector3Array = StallKit.spline(ctrl, 4)
	var pk: MeshKit = MeshKit.new()
	StallKit.tube(pk, path, 0.16, StallKit.g("#B8601C"), 6)
	for i: int in 30:
		var idx: int = int(StallKit.rnd(i, 1) * float(path.size() - 1))
		var p: Vector3 = path[idx] + Vector3((StallKit.rnd(i, 2) - 0.5) * 0.2, 0.17 + 0.05 * StallKit.rnd(i, 3), 0.1)
		pk.box(Transform3D(Basis(Vector3.UP, StallKit.rnd(i, 4) * 3.0), p), Vector3(0.05, 0.035, 0.05), StallKit.c(StallKit.P_WHITE))
	ContentUtil.add_part(res, pk, Transform3D(Basis.from_scale(Vector3(1.35, 1.35, 1.35)), Vector3(0.0, ry + 1.75, -0.5)), -1, "swing", Vector3.UP, 0.12, 0.45, 0.0)
	kit.cylinder(Vector3(0.0, ry, -0.5), Vector3(0.0, ry + 0.5, -0.5), 0.07, 0.07, 6, StallKit.m(StallKit.P_WHITE))
	# Mustard cups and a basket of mini pretzels.
	kit.cylinder(Vector3(-0.8, 1.14, 1.1), Vector3(-0.8, 1.4, 1.1), 0.2, 0.28, 8, StallKit.g(StallKit.P_BROWN), true, true)
	for i: int in 3:
		StallKit.torus(kit, Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(-0.8 + 0.06 * float(i), 1.45 + 0.04 * float(i), 1.1)), 0.14, 0.05, StallKit.g("#B8601C"), 10, 5)
	StallKit.spin_shape(kit, Vector3(0.0, 1.14, 1.1), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 0.12), Vector2(0.0, 0.12)]), 6, StallKit.g(StallKit.P_YELLOW), false)


static func candy_apple(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "tent", "body": StallKit.g(StallKit.P_RED), "awn_a": StallKit.c(StallKit.P_RED), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_PINK), "hat": StallKit.c(StallKit.P_PINK), "apron": StallKit.c(StallKit.P_PINK)})
	# White candy cane posts at the corners of the awning.
	for s: float in [-1.0, 1.0]:
		var stripes: PackedColorArray = PackedColorArray([StallKit.g(StallKit.P_WHITE), StallKit.g(StallKit.P_RED)])
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(s * 1.75, 0.09, 1.7)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 1.95)]), 8, stripes[0], false, 0.0, stripes)
		StallKit.ball(kit, Vector3(s * 1.75, 2.08, 1.7), 0.1, StallKit.g(StallKit.P_YELLOW), 6, 4)
	var dots: Array[Color] = [StallKit.g(StallKit.P_RED), StallKit.g(StallKit.P_PINK), StallKit.g(StallKit.P_WHITE)]
	StallBooth.props(kit, dots)
	# Rack of small apples on sticks.
	kit.block(Vector3(-1.0, 1.14, 0.95), Vector3(0.1, 1.36, 1.4), StallKit.c(StallKit.P_BROWN), 0.02, 1)
	for i: int in 6:
		var ax: float = -0.85 + 0.15 * float(i)
		var az: float = 1.05 if i % 2 == 0 else 1.3
		kit.cylinder(Vector3(ax, 1.36, az), Vector3(ax, 1.9, az), 0.02, 0.02, 4, StallKit.c(StallKit.P_WARM), false, false)
		StallKit.ball(kit, Vector3(ax, 1.9, az), 0.16, StallKit.g(StallKit.P_RED), 7, 5)
	# Giant apple on a stick.
	var o: Vector3 = Vector3(0.0, ry + 1.5, -0.5)
	var start: int = kit.size()
	kit.cylinder(Vector3(0.0, ry, -0.5), o, 0.08, 0.08, 6, StallKit.c(StallKit.P_WARM))
	StallKit.ball(kit, o + Vector3(0.0, 1.0, 0.0), 1.25, StallKit.g("#E0202E"), 16, 10, Vector3(1.0, 0.92, 1.0))
	StallKit.ball(kit, o + Vector3(0.0, 1.0, 0.0), 1.255, StallKit.g(StallKit.P_RED), 16, 10, Vector3(0.9, 0.82, 0.9), Basis(Vector3.RIGHT, 0.0))
	# Dimple and stem and leaf.
	kit.cylinder(o + Vector3(0.0, 2.1, 0.0), o + Vector3(0.05, 2.55, 0.0), 0.07, 0.05, 5, StallKit.c(StallKit.P_BROWN))
	StallKit.ball(kit, o + Vector3(0.45, 2.3, 0.0), 0.3, StallKit.c(StallKit.P_LEAF), 6, 4, Vector3(1.3, 0.25, 0.7), Basis(Vector3.BACK, 0.4))
	# White sugar drizzle and a bright highlight dot.
	for k: int in 3:
		var ring_y: float = 1.2 + 0.3 * float(k)
		var rr: float = 1.2 * sqrt(maxf(1.0 - pow((ring_y - 1.0) / 1.15, 2.0), 0.0)) + 0.03
		StallKit.torus(kit, Transform3D(Basis(Vector3.RIGHT, 0.2 * float(k)), o + Vector3(0.0, ring_y, 0.0)), rr, 0.03, StallKit.g(StallKit.P_WHITE), 20, 4, 0.0, TAU, 0.0, 0.0)
	StallKit.ball(kit, o + Vector3(-0.5, 1.7, 0.75), 0.18, StallKit.g(StallKit.P_WHITE), 6, 4, Vector3(1.0, 1.5, 0.5))
	StallKit.scale_about(kit, start, Vector3(0.0, ry, -0.5), 1.1)
