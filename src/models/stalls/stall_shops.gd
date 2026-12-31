# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Gift shops: balloons, hats, T-shirts, plush toys and sunglasses.



static func balloon(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "parasol", "body": StallKit.g(StallKit.P_SKY), "awn_a": StallKit.c(StallKit.P_CORAL), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_WHITE), "hat": StallKit.c(StallKit.P_YELLOW), "apron": StallKit.c(StallKit.P_CORAL)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_RED), StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_MINT)]
	StallBooth.props(kit, dots)
	# A bunch of party balloons tied to a weight on the right side of the roof.
	var tie: Vector3 = Vector3(1.3, ry + 0.12, 0.1)
	kit.cylinder(tie - Vector3(0.0, 0.12, 0.0), tie, 0.18, 0.14, 6, StallKit.m(StallKit.P_WHITE))
	var bal: Array[String] = [StallKit.P_RED, StallKit.P_YELLOW, StallKit.P_MINT, StallKit.P_VIOLET, StallKit.P_PINK, StallKit.P_SKY]
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var top: Vector3 = tie + Vector3(cos(a) * 0.35, 1.5 + 0.2 * float(i % 3), sin(a) * 0.3)
		kit.cylinder(tie, top - Vector3(0.0, 0.3, 0.0), 0.008, 0.008, 3, StallKit.c(StallKit.P_WHITE), false, false)
		StallKit.ball(kit, top, 0.3, StallKit.g(bal[i]), 8, 5, Vector3(1.0, 1.2, 1.0))
		kit.cylinder(top - Vector3(0.0, 0.34, 0.0), top - Vector3(0.0, 0.3, 0.0), 0.04, 0.0, 4, StallKit.g(bal[i]), false, false)
	# The hot air balloon floats above the roof.
	var bk: MeshKit = MeshKit.new()
	var gores: PackedColorArray = PackedColorArray([StallKit.g(StallKit.P_RED), StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_SKY), StallKit.g(StallKit.P_MINT), StallKit.g(StallKit.P_VIOLET), StallKit.g(StallKit.P_ORANGE)])
	var env: PackedVector2Array = PackedVector2Array([Vector2(0.4, 0.0), Vector2(0.62, 0.4), Vector2(1.05, 1.0), Vector2(1.3, 1.8), Vector2(1.25, 2.5), Vector2(0.9, 3.1), Vector2(0.4, 3.45), Vector2(0.0, 3.55)])
	bk.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), env, 12, gores[0], false, 0.0, gores)
	StallKit.torus(bk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), 0.42, 0.06, StallKit.m(StallKit.P_GOLD), 12, 4)
	StallKit.torus(bk, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.15, 0.0)), 1.12, 0.05, StallKit.g(StallKit.P_WHITE), 20, 4)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			bk.cylinder(Vector3(s * 0.38, 0.05, t * 0.38), Vector3(s * 0.28, -0.9, t * 0.28), 0.02, 0.02, 3, StallKit.c(StallKit.P_BROWN), false, false)
	bk.block(Vector3(-0.35, -1.45, -0.35), Vector3(0.35, -0.85, 0.35), StallKit.c(StallKit.P_TAN), 0.03, 1)
	bk.block(Vector3(-0.38, -0.95, -0.38), Vector3(0.38, -0.85, 0.38), StallKit.c(StallKit.P_BROWN))
	StallKit.bulb(bk, Vector3(0.0, 0.25, 0.0), 0.12, StallKit.w(StallKit.P_ORANGE))
	ContentUtil.add_part(res, bk, Transform3D(Basis.IDENTITY, Vector3(-0.35, ry + 2.1, -0.55)), -1, "bob", Vector3.UP, 0.15, 0.18, 0.0)
	# Balloons on strings along the counter.
	for i: int in 4:
		var bx: float = -1.2 + 0.3 * float(i)
		kit.cylinder(Vector3(bx, 1.14, 1.2), Vector3(bx, 1.5, 1.2), 0.008, 0.008, 3, StallKit.c(StallKit.P_WHITE), false, false)
		StallKit.ball(kit, Vector3(bx, 1.7, 1.2), 0.2, StallKit.g(bal[i + 2]), 7, 5, Vector3(1.0, 1.2, 1.0))


static func hat(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "stepped", "body": StallKit.g(StallKit.P_VIOLET), "awn_a": StallKit.c(StallKit.P_MINT), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_PINK), "hat": StallKit.c(StallKit.P_MAGENTA), "apron": StallKit.c(StallKit.P_MINT)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_MAGENTA), StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_SKY)]
	StallBooth.props(kit, dots)
	# Hat stands on the counter: a party hat and a top hat.
	kit.cylinder(Vector3(-0.9, 1.14, 1.1), Vector3(-0.9, 1.45, 1.1), 0.06, 0.06, 5, StallKit.m(StallKit.P_WHITE))
	var stripes: PackedColorArray = PackedColorArray([StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_MAGENTA)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(-0.9, 1.45, 1.1)), PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.0, 0.55)]), 8, stripes[0], false, 0.0, stripes)
	StallKit.ball(kit, Vector3(-0.9, 2.02, 1.1), 0.07, StallKit.g(StallKit.P_WHITE), 6, 4)
	kit.cylinder(Vector3(-0.2, 1.14, 1.1), Vector3(-0.2, 1.45, 1.1), 0.06, 0.06, 5, StallKit.m(StallKit.P_WHITE))
	kit.cylinder(Vector3(-0.2, 1.45, 1.1), Vector3(-0.2, 1.8, 1.1), 0.16, 0.16, 10, StallKit.g(StallKit.P_NAVY), true, true)
	kit.cylinder(Vector3(-0.2, 1.45, 1.1), Vector3(-0.2, 1.47, 1.1), 0.26, 0.26, 10, StallKit.g(StallKit.P_NAVY), true, true)
	kit.cylinder(Vector3(-0.2, 1.5, 1.1), Vector3(-0.2, 1.6, 1.1), 0.165, 0.165, 10, StallKit.g(StallKit.P_RED), false, true)
	# Giant straw sun hat with a ribbon and a flower, cocked toward the street.
	var hk: MeshKit = MeshKit.new()
	var straw: PackedColorArray = PackedColorArray([StallKit.c("#F2D06B"), StallKit.c("#E5BC4F")])
	hk.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.9, -0.05), Vector2(2.1, 0.25), Vector2(2.0, 0.28), Vector2(1.9, 0.0), Vector2(1.0, 0.1)]), 20, straw[0], false, 0.0, straw)
	hk.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.0, 0.05), Vector2(0.95, 0.8), Vector2(0.75, 1.2), Vector2(0.0, 1.25)]), 20, straw[0], false, 0.0, straw)
	hk.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.01, 0.1), Vector2(1.0, 0.42), Vector2(0.97, 0.43), Vector2(0.96, 0.1)]), 20, StallKit.g(StallKit.P_MAGENTA), true)
	hk.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.015, 0.1), Vector2(1.015, 0.2)]), 20, StallKit.g(StallKit.P_MAGENTA), true)
	for i: int in 5:
		var a: float = float(i) / 5.0 * TAU
		StallKit.ball(hk, Vector3(cos(a) * 0.2 + 0.85, 0.4 + sin(a) * 0.2, 0.95), 0.14, StallKit.g(StallKit.P_WHITE), 6, 4)
	StallKit.ball(hk, Vector3(0.85, 0.4, 0.98), 0.12, StallKit.g(StallKit.P_YELLOW), 6, 4)
	var tilt: Basis = Basis(Vector3.RIGHT, 0.55) * Basis(Vector3.UP, -0.2)
	hk.transform_from(0, Transform3D(tilt, Vector3(0.0, ry + 0.95, -0.5)))
	kit.append_kit(hk)


static func tshirt(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "gable", "body": StallKit.g(StallKit.P_ROYAL), "awn_a": StallKit.c(StallKit.P_RED), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_YELLOW), "hat": StallKit.c(StallKit.P_YELLOW), "apron": StallKit.c(StallKit.P_YELLOW)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_RED), StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_SKY)]
	StallBooth.props(kit, dots)
	# Folded shirts on the counter.
	var fold: Array[String] = [StallKit.P_RED, StallKit.P_MINT, StallKit.P_YELLOW, StallKit.P_PINK]
	for i: int in 4:
		kit.block(Vector3(-1.2, 1.14 + 0.1 * float(i), 0.95), Vector3(-0.3, 1.24 + 0.1 * float(i), 1.4), StallKit.c(fold[i]), 0.03, 1)
	# A clothes line of mini shirts along the roof edge.
	var flags: Array[Color] = [StallKit.c(StallKit.P_RED), StallKit.c(StallKit.P_MINT), StallKit.c(StallKit.P_YELLOW), StallKit.c(StallKit.P_PINK), StallKit.c(StallKit.P_SKY)]
	StallKit.bunting(kit, Vector3(-1.9, 2.5, 1.0), Vector3(1.9, 2.5, 1.0), 8, flags, 0.2, 0.3)
	# The big shirt on a hanger, swinging from a post.
	var sk: MeshKit = MeshKit.new()
	var outline: PackedVector2Array = PackedVector2Array([
		Vector2(-0.4, 1.45), Vector2(-1.15, 1.2), Vector2(-1.95, 0.6), Vector2(-1.6, 0.05), Vector2(-1.15, 0.35), Vector2(-1.15, -1.5),
		Vector2(1.15, -1.5), Vector2(1.15, 0.35), Vector2(1.6, 0.05), Vector2(1.95, 0.6), Vector2(1.15, 1.2), Vector2(0.4, 1.45),
		Vector2(0.25, 1.15), Vector2(0.0, 1.0), Vector2(-0.25, 1.15)])
	var shift: Vector2 = Vector2(0.0, -1.95)
	var moved: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in outline:
		moved.append(p + shift)
	StallKit.plate(sk, moved, -0.1, 0.1, StallKit.g(StallKit.P_MAGENTA))
	# Sleeve cuffs and a white collar.
	StallKit.plate(sk, PackedVector2Array([Vector2(-1.95, 0.6) + shift, Vector2(-1.6, 0.05) + shift, Vector2(-1.5, 0.12) + shift, Vector2(-1.85, 0.68) + shift]), -0.11, 0.11, StallKit.g(StallKit.P_WHITE))
	StallKit.plate(sk, PackedVector2Array([Vector2(1.95, 0.6) + shift, Vector2(1.85, 0.68) + shift, Vector2(1.5, 0.12) + shift, Vector2(1.6, 0.05) + shift]), -0.11, 0.11, StallKit.g(StallKit.P_WHITE))
	var collar: PackedVector3Array = PackedVector3Array([Vector3(-0.4, 1.45 + shift.y, 0.11), Vector3(-0.25, 1.15 + shift.y, 0.11), Vector3(0.0, 1.0 + shift.y, 0.11), Vector3(0.25, 1.15 + shift.y, 0.11), Vector3(0.4, 1.45 + shift.y, 0.11)])
	StallKit.tube(sk, StallKit.spline(collar, 4), 0.05, StallKit.g(StallKit.P_WHITE), 5)
	# Star on the chest.
	var star: PackedVector2Array = PackedVector2Array()
	for i: int in 10:
		var r: float = 0.55 if i % 2 == 0 else 0.24
		var a: float = PI * 0.5 + TAU * float(i) / 10.0
		star.append(Vector2(cos(a) * r, sin(a) * r) + Vector2(0.0, -0.45 + shift.y + 0.0))
	StallKit.plate(sk, star, 0.1, 0.17, StallKit.g(StallKit.P_YELLOW))
	# Hanger: hook and two wires to the shoulders.
	var hook: PackedVector3Array = PackedVector3Array([Vector3(0.0, -0.45, 0.0), Vector3(0.0, -0.2, 0.0), Vector3(0.0, 0.0, 0.0), Vector3(0.18, 0.12, 0.0), Vector3(0.22, 0.3, 0.0)])
	StallKit.tube(sk, StallKit.spline(hook, 4), 0.04, StallKit.m(StallKit.P_WHITE), 5)
	for s: float in [-1.0, 1.0]:
		sk.cylinder(Vector3(0.0, -0.45, 0.0), Vector3(s * 1.1, -0.75, 0.0), 0.035, 0.035, 4, StallKit.m(StallKit.P_WHITE), false, false)
	ContentUtil.add_part(res, sk, Transform3D(Basis.IDENTITY, Vector3(0.0, ry + 4.3, -0.5)), -1, "swing", Vector3.BACK, 0.2, 0.09, 0.0)
	kit.cylinder(Vector3(0.0, ry, -0.5), Vector3(0.0, ry + 4.3, -0.5), 0.07, 0.07, 6, StallKit.m(StallKit.P_WHITE))
	kit.block(Vector3(-0.25, ry + 4.3, -0.55), Vector3(0.35, ry + 4.37, -0.45), StallKit.m(StallKit.P_WHITE))


static func plush(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "tent", "body": StallKit.g(StallKit.P_PINK), "awn_a": StallKit.c(StallKit.P_MAGENTA), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_MINT), "hat": StallKit.c(StallKit.P_MAGENTA), "apron": StallKit.c(StallKit.P_MAGENTA)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_TAN), StallKit.g(StallKit.P_PINK), StallKit.g(StallKit.P_SKY)]
	StallBooth.props(kit, dots)
	# Little bears on the counter.
	var fur: Color = StallKit.c("#F0A55A")
	var snout: Color = StallKit.c("#FFE7BF")
	for i: int in 3:
		var bx: float = -1.2 + 0.4 * float(i)
		var bc: Color = [fur, StallKit.c(StallKit.P_PINK), StallKit.c(StallKit.P_SKY)][i]
		StallKit.ball(kit, Vector3(bx, 1.3, 1.1), 0.17, bc, 7, 5)
		StallKit.ball(kit, Vector3(bx, 1.55, 1.1), 0.13, bc, 7, 5)
		StallKit.ball(kit, Vector3(bx - 0.1, 1.66, 1.1), 0.05, bc, 5, 3)
		StallKit.ball(kit, Vector3(bx + 0.1, 1.66, 1.1), 0.05, bc, 5, 3)
		StallKit.ball(kit, Vector3(bx, 1.52, 1.22), 0.05, snout, 5, 3)
	# The big bear sitting on the roof. The invented name is Bumble.
	var o: Vector3 = Vector3(0.0, ry, -0.55)
	var bear_start: int = kit.size()
	StallKit.ball(kit, o + Vector3(0.0, 0.9, 0.0), 1.0, fur, 14, 10, Vector3(1.0, 1.0, 0.9))
	StallKit.ball(kit, o + Vector3(0.0, 0.85, 0.5), 0.72, snout, 12, 8, Vector3(1.0, 1.05, 0.5))
	var heart: PackedVector2Array = PackedVector2Array()
	for i: int in 20:
		var t: float = TAU * float(i) / 20.0
		heart.append(Vector2(0.025 * 16.0 * pow(sin(t), 3.0), 0.025 * (13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))))
	StallKit.plate(kit, heart, 0.0, 0.05, StallKit.g(StallKit.P_MAGENTA), Transform3D(Basis.IDENTITY, o + Vector3(0.0, 0.9, 0.78)))
	# Feet.
	for s: float in [-1.0, 1.0]:
		StallKit.ball(kit, o + Vector3(s * 0.62, 0.22, 0.75), 0.45, fur, 10, 7, Vector3(0.9, 0.75, 1.15))
		StallKit.ball(kit, o + Vector3(s * 0.62, 0.3, 1.12), 0.27, StallKit.c(StallKit.P_PINK), 8, 5, Vector3(1.0, 0.5, 0.35), Basis(Vector3.RIGHT, -0.4))
	# Head.
	var hd: Vector3 = o + Vector3(0.0, 2.35, 0.1)
	StallKit.ball(kit, hd, 0.88, fur, 14, 10)
	for s: float in [-1.0, 1.0]:
		StallKit.ball(kit, hd + Vector3(s * 0.7, 0.68, -0.05), 0.35, fur, 8, 6)
		StallKit.ball(kit, hd + Vector3(s * 0.7, 0.68, 0.08), 0.22, StallKit.c(StallKit.P_PINK), 7, 5, Vector3(1.0, 1.0, 0.4))
		StallKit.ball(kit, hd + Vector3(s * 0.33, 0.13, 0.75), 0.11, StallKit.c(StallKit.P_NAVY), 7, 5)
		StallKit.ball(kit, hd + Vector3(s * 0.3, 0.17, 0.84), 0.035, StallKit.g(StallKit.P_WHITE), 4, 3)
		StallKit.ball(kit, hd + Vector3(s * 0.55, -0.12, 0.62), 0.14, StallKit.c(StallKit.P_PINK), 6, 4, Vector3(1.0, 0.7, 0.5))
	StallKit.ball(kit, hd + Vector3(0.0, -0.18, 0.62), 0.42, snout, 10, 7, Vector3(1.1, 0.8, 0.9))
	StallKit.ball(kit, hd + Vector3(0.0, -0.05, 0.99), 0.14, StallKit.g(StallKit.P_NAVY), 7, 5, Vector3(1.3, 0.9, 0.9))
	kit.cylinder(hd + Vector3(0.0, -0.18, 0.95), hd + Vector3(0.0, -0.36, 0.98), 0.02, 0.02, 4, StallKit.c(StallKit.P_NAVY), false, false)
	# Bow tie.
	var bow: Color = StallKit.g(StallKit.P_MAGENTA)
	for s: float in [-1.0, 1.0]:
		kit.tri_flat(o + Vector3(0.0, 1.62, 0.8), o + Vector3(s * 0.5, 1.9, 0.78), o + Vector3(s * 0.5, 1.34, 0.78), bow, Vector3.BACK)
		kit.tri_flat(o + Vector3(0.0, 1.62, 0.8), o + Vector3(s * 0.5, 1.9, 0.78), o + Vector3(s * 0.5, 1.34, 0.78), StallKit.tone(bow, -0.2), Vector3.FORWARD)
	StallKit.ball(kit, o + Vector3(0.0, 1.62, 0.82), 0.12, StallKit.g(StallKit.P_YELLOW), 6, 4)
	# Left arm down, right arm waves.
	StallKit.ball(kit, o + Vector3(-1.0, 1.0, 0.35), 0.38, fur, 9, 6, Vector3(0.8, 1.5, 0.8), Basis(Vector3.BACK, -0.25))
	StallKit.scale_about(kit, bear_start, o, 1.15)
	var ak: MeshKit = MeshKit.new()
	StallKit.ball(ak, Vector3(0.45, 0.2, 0.0), 0.38, fur, 9, 6, Vector3(1.5, 0.8, 0.8), Basis(Vector3.BACK, 0.4))
	StallKit.ball(ak, Vector3(0.78, 0.28, 0.1), 0.2, StallKit.c(StallKit.P_PINK), 7, 5, Vector3(0.5, 1.0, 1.0))
	ContentUtil.add_part(res, ak, Transform3D(Basis.IDENTITY, o + Vector3(0.85, 1.35, 0.2)), -1, "swing", Vector3.BACK, 0.5, 0.45, 0.0)


static func sunglasses(kit: MeshKit, res: ModelResult) -> void:
	var ry: float = StallBooth.build(kit, {"shape": "barrel", "body": StallKit.g(StallKit.P_TEAL), "awn_a": StallKit.c(StallKit.P_YELLOW), "awn_b": StallKit.c(StallKit.P_WHITE), "roof": StallKit.c(StallKit.P_CORAL), "hat": StallKit.c(StallKit.P_CORAL), "apron": StallKit.c(StallKit.P_CORAL)})
	var dots: Array[Color] = [StallKit.g(StallKit.P_MAGENTA), StallKit.g(StallKit.P_YELLOW), StallKit.g(StallKit.P_NAVY)]
	StallBooth.props(kit, dots)
	# Rack of small sunglasses on the counter.
	kit.cylinder(Vector3(-0.7, 1.14, 1.1), Vector3(-0.7, 1.7, 1.1), 0.05, 0.05, 5, StallKit.m(StallKit.P_WHITE))
	kit.block(Vector3(-1.0, 1.7, 1.05), Vector3(-0.4, 1.75, 1.15), StallKit.m(StallKit.P_WHITE))
	for s: float in [-1.0, 1.0]:
		StallKit.disc(kit, Vector3(-0.7 + s * 0.13, 1.55, 1.2), 0.1, 0.03, StallKit.g(StallKit.P_NAVY), 8)
	# Giant sunglasses facing front.
	var gk: MeshKit = MeshKit.new()
	var frame: Color = StallKit.g(StallKit.P_MAGENTA)
	var lens_col: Color = StallKit.gl("#2B3A8C")
	for s: float in [-1.0, 1.0]:
		var outer: PackedVector2Array = PackedVector2Array()
		var inner: PackedVector2Array = PackedVector2Array()
		for i: int in 20:
			var a: float = TAU * float(i) / 20.0
			var ex: float = cos(a)
			var ey: float = sin(a)
			var squash: float = 1.0 - 0.18 * maxf(ey, 0.0) * 0.0
			outer.append(Vector2(s * 1.05 + ex * 0.98, ey * 0.78 * squash))
			inner.append(Vector2(s * 1.05 + ex * 0.8, ey * 0.62 * squash))
		StallKit.plate(gk, outer, -0.1, 0.1, frame)
		StallKit.plate(gk, inner, 0.1, 0.14, lens_col)
		# Highlight streaks.
		var sx: float = s * 1.05
		StallKit.plate(gk, PackedVector2Array([Vector2(sx - 0.45, 0.35), Vector2(sx - 0.25, 0.4), Vector2(sx - 0.55, -0.2), Vector2(sx - 0.65, -0.12)]), 0.14, 0.17, StallKit.g(StallKit.P_WHITE))
		StallKit.plate(gk, PackedVector2Array([Vector2(sx - 0.1, 0.32), Vector2(sx, 0.34), Vector2(sx - 0.2, 0.0), Vector2(sx - 0.28, 0.02)]), 0.14, 0.17, StallKit.g(StallKit.P_WHITE))
	# Bridge and arms.
	var bridge: PackedVector3Array = PackedVector3Array([Vector3(-0.2, 0.1, 0.0), Vector3(0.0, 0.25, 0.0), Vector3(0.2, 0.1, 0.0)])
	StallKit.tube(gk, StallKit.spline(bridge, 4), 0.1, frame, 6)
	for s: float in [-1.0, 1.0]:
		gk.block(Vector3(s * 2.0 - 0.07, -0.1, -1.4), Vector3(s * 2.0 + 0.07, 0.15, 0.0), frame)
	var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.15) * Basis.from_scale(Vector3(0.88, 0.88, 0.88)), Vector3(0.0, ry + 1.3, -0.2))
	gk.transform_from(0, xf)
	kit.append_kit(gk)
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(s * 0.8, ry, -0.3), Vector3(s * 0.8, ry + 0.7, -0.25), 0.07, 0.07, 5, StallKit.m(StallKit.P_WHITE))
	# A sparkle on the lens, a glowing four point star.
	var sp: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.5), Vector2(0.08, 0.08), Vector2(0.5, 0.0), Vector2(0.08, -0.08), Vector2(0.0, -0.5), Vector2(-0.08, -0.08), Vector2(-0.5, 0.0), Vector2(-0.08, 0.08)])
	var spk: MeshKit = MeshKit.new()
	StallKit.plate(spk, sp, 0.0, 0.05, StallKit.w(StallKit.P_WARM))
	ContentUtil.add_part(res, spk, Transform3D(Basis.from_scale(Vector3(1.4, 1.4, 1.4)), Vector3(-1.9, ry + 2.6, 0.0)), -1, "spin", Vector3.BACK, 1.6, 0.0, 0.0)
	# A small palm tree at the back corner.
	var trunk: PackedVector3Array = StallKit.spline(PackedVector3Array([Vector3(1.55, ry, -1.5), Vector3(1.5, ry + 0.8, -1.5), Vector3(1.35, ry + 1.6, -1.45), Vector3(0.95, ry + 2.2, -1.1)]), 4)
	StallKit.tube(kit, trunk, 0.11, StallKit.c(StallKit.P_BROWN), 5, 0.7)
	var crown: Vector3 = Vector3(0.95, ry + 2.25, -1.1)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var d: Vector3 = Vector3(cos(a), -0.35, sin(a))
		var leaf_pts: PackedVector3Array = PackedVector3Array([crown, crown + d * 0.4 + Vector3(0.0, 0.25, 0.0), crown + d * 0.7 + Vector3(0.0, 0.1, 0.0), crown + d * 0.95 + Vector3(0.0, -0.3, 0.0)])
		StallKit.tube(kit, StallKit.spline(leaf_pts, 3), 0.07, StallKit.c(StallKit.P_LEAF), 4, 0.3)
		StallKit.ball(kit, crown + d * 0.55 + Vector3(0.0, 0.05, 0.0), 0.25, StallKit.c(StallKit.P_LIME), 6, 3, Vector3(1.6, 0.12, 0.5), Basis(Vector3.UP, -a))
