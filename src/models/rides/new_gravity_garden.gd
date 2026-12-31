# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Gravity garden, 7 by 7 tiles. Leaf green and mint with lotus pink, sun
## yellow and stone. A tall lotus stem turns on a rock island in a ring pond.
## Three long stalks carry three lily pad discs. Each pad tips on its own
## gimbal and spins its own way, and a frog sits in the middle of each. A giant
## lotus blooms on the top of the stem. Waterfalls pour from the island and
## from three rocks on the outer bank into the pond. A hump bridge leads to the
## island. Seat order: pad by pad, 12 seats each round the ring, starting at
## the front.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const STEM_Y: float = 2.4
const ARM_R: float = 8.2
const PAD_R: float = 3.6
const ARM_H: Array[float] = [2.8, 4.0, 5.2]
const TILT: Array[float] = [0.5, -0.45, 0.55]
const SPIN: Array[float] = [1.0, -1.25, 0.8]
const PAD_ANGLE: Array[float] = [PI * 0.5, PI * 0.5 + TAU / 3.0, PI * 0.5 + 2.0 * TAU / 3.0]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var cols: Array[Color] = [U.gloss(E.LEAF), U.gloss(U.MINT), U.gloss(U.PINK), U.gloss(E.STONE)]
	_ground(kit)
	_island(kit)
	_bank(kit)
	_bridge(kit)
	E.paint(kit, cols)
	var stem: MeshKit = MeshKit.new()
	_stem(stem)
	E.paint(stem, cols)
	var stem_i: int = ContentUtil.add_part(result, stem, Transform3D(Basis.IDENTITY, Vector3(0.0, STEM_Y, 0.0)), -1, "spin", Vector3.UP, 0.3, 0.0, 0.0)
	for p: int in 3:
		var a: float = PAD_ANGLE[p]
		var pivot: Vector3 = Vector3(cos(a) * ARM_R, ARM_H[p], sin(a) * ARM_R)
		# Local X points out along the stalk, local Z is the tangent.
		var frame: Basis = Basis(Vector3.UP, -a)
		var gim: MeshKit = MeshKit.new()
		_gimbal(gim)
		E.paint(gim, cols)
		var gim_i: int = ContentUtil.add_part(result, gim, Transform3D(frame, pivot), stem_i, "tilt", Vector3(0.0, 0.0, 1.0), 0.22, TILT[p], float(p) * 0.4)
		var pad: MeshKit = MeshKit.new()
		_pad(pad, p)
		E.paint(pad, cols)
		var pad_i: int = ContentUtil.add_part(result, pad, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), gim_i, "spin", Vector3.UP, SPIN[p], 0.0, 0.0)
		for k: int in 12:
			var b: float = TAU * float(k) / 12.0 + PI * 0.5
			var out: Vector3 = Vector3(cos(b), 0.0, sin(b))
			ContentUtil.add_seat(result, pad_i, Transform3D(ContentUtil.yaw_forward(out), out * 2.45 + Vector3(0.0, 0.7, 0.0)))
		var frog: MeshKit = MeshKit.new()
		_frog(frog, p)
		ContentUtil.add_part(result, frog, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0)), pad_i, "bob", Vector3.UP, 0.5 + 0.1 * float(p), 0.1, float(p) / 3.0)
	result.lights = [Vector3(0.0, 15.0, 0.0), Vector3(0.0, 2.0, 0.0), Vector3(11.0, 1.4, -6.0), Vector3(-11.0, 1.4, -6.0)]
	return ContentUtil.finish(result, kit)


# ----------------------------------------------------------------- ground, pond, island

static func _ground(kit: MeshKit) -> void:
	var stone: Color = U.gloss(E.STONE)
	var grass: Color = U.matte(E.LEAF_L)
	var navy: Color = U.gloss(U.NAVY)
	# Outer bank: stone ring with lawn, a pond ring inside it.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(13.6, 0.0), Vector2(13.6, 0.4), Vector2(13.3, 0.5), Vector2(12.9, 0.5)]), 28, stone, true)
	U.annulus(kit, 0.5, 11.4, 12.9, grass, 28)
	U.annulus(kit, 0.51, 12.6, 12.9, U.matte(E.LEAF), 28)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(11.7, 0.0), Vector2(11.7, 0.55), Vector2(11.4, 0.6), Vector2(11.2, 0.5)]), 28, stone, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(11.4, 0.0), Vector2(11.4, 0.1), Vector2(4.4, 0.1)]), 28, navy, false)
	# Water, with a white foam ring along the island.
	var w: Color = E.water("#38B6FF")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(11.3, 0.36), Vector2(4.5, 0.36)]), 28, w, false)
	# Bulbs along the outer curb.
	var cols: Array[Color] = [U.glow(U.PINK), U.glow(U.SUN), U.glow(U.MINT)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), 13.66, 40, 0.1, cols)
	# Floating pads and lotus flowers on the pond.
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0 + 0.2 * sin(float(k))
		var r: float = 5.6 + 5.0 * fposmod(float(k) * 0.37, 1.0)
		var c: Vector3 = Vector3(cos(a) * r, 0.37, sin(a) * r)
		kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.55, 0.0), Vector2(0.55, 0.03), Vector2(0.0, 0.03)]), 8, U.gloss(E.LEAF), false)
		if k % 3 == 0:
			for pt: int in 6:
				var pa: float = TAU * float(pt) / 6.0
				U.ball(kit, c + Vector3(cos(pa) * 0.17, 0.14, sin(pa) * 0.17), 0.14, U.gloss(U.PINK), 5, 3, Vector3(0.7, 1.5, 0.7))
			U.ball(kit, c + Vector3(0.0, 0.12, 0.0), 0.1, U.glow(U.SUN), 5, 3)


static func _rock(kit: MeshKit, c: Vector3, r: float, sy: float, seed_v: int, col: Color) -> void:
	var start: int = kit.size()
	kit.sphere(c, r, col, 9, 6, true, Vector3(1.0, sy, 1.0))
	kit.jitter_from(start, r * 0.14, seed_v)


static func _fall(kit: MeshKit, center: Vector3, outward: Vector3, width: float, top_y: float, bottom_y: float) -> void:
	var side: Vector3 = Vector3(-outward.z, 0.0, outward.x)
	var a: Vector3 = center + side * width * 0.5 + Vector3(0.0, top_y, 0.0)
	var b: Vector3 = center - side * width * 0.5 + Vector3(0.0, top_y, 0.0)
	var c: Vector3 = center - side * width * 0.5 + Vector3(0.0, bottom_y, 0.0) + outward * 0.35
	var d: Vector3 = center + side * width * 0.5 + Vector3(0.0, bottom_y, 0.0) + outward * 0.35
	kit.quad_flat(a, b, c, d, E.water("#7DD6FF"), outward)
	# A white foam bush where it lands.
	U.ball(kit, center + outward * 0.5 + Vector3(0.0, bottom_y + 0.1, 0.0), width * 0.42, U.gloss(U.WHITE), 8, 4, Vector3(1.0, 0.35, 1.0))


static func _island(kit: MeshKit) -> void:
	var rock: Color = U.gloss("#C8B8A6")
	var dark: Color = U.gloss("#9C8A84")
	var leaf: Color = U.gloss(E.LEAF)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(4.5, 0.0), Vector2(4.5, 0.5), Vector2(4.2, 1.4), Vector2(3.3, 1.6), Vector2(3.1, 2.3), Vector2(0.0, 2.3)]), 14, rock, false, 0.0, PackedColorArray([rock, dark]))
	# Boulders round the foot, ferns and a pool on top.
	for k: int in 9:
		var a: float = TAU * float(k) / 9.0 + 0.3
		_rock(kit, Vector3(cos(a) * 4.5, 0.55, sin(a) * 4.5), 0.85 + 0.2 * float(k % 3), 0.8, 40 + k, rock if k % 2 == 0 else dark)
	var w: Color = E.water("#7DD6FF")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.0, 2.32), Vector2(1.2, 2.32)]), 14, w, false)
	for k2: int in 3:
		var fa: float = TAU * (float(k2) + 0.5) / 3.0 + 0.6
		var out: Vector3 = Vector3(cos(fa), 0.0, sin(fa))
		_fall(kit, out * 3.2, out, 1.1, 2.0, 0.37)
		# Gap in the rim where the water goes over: a little stone lip.
		kit.box(Transform3D(Basis(Vector3.UP, -fa), out * 3.1 + Vector3(0.0, 2.1, 0.0)), Vector3(0.1, 0.12, 0.7), dark, 0.0)
	for k3: int in 7:
		var ra: float = TAU * float(k3) / 7.0 + 0.1
		var rr: float = 2.0 + 0.5 * float(k3 % 2)
		for f: int in 5:
			var fa2: float = TAU * float(f) / 5.0
			var tip: Vector3 = Vector3(cos(ra) * rr + cos(fa2) * 0.55, 2.3 + 0.5, sin(ra) * rr + sin(fa2) * 0.55)
			kit.tri_flat(Vector3(cos(ra) * rr, 2.3, sin(ra) * rr) + Vector3(0.0, 0.0, 0.1), Vector3(cos(ra) * rr, 2.3, sin(ra) * rr) - Vector3(0.0, 0.0, 0.1), tip, leaf, Vector3.UP)
			kit.tri_flat(Vector3(cos(ra) * rr, 2.3, sin(ra) * rr) + Vector3(0.0, 0.0, 0.1), Vector3(cos(ra) * rr, 2.3, sin(ra) * rr) - Vector3(0.0, 0.0, 0.1), tip, leaf, Vector3.DOWN)
	# A mossy ring round the stem base.
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.35, 0.0)), 1.1, 0.25, U.gloss(E.LEAF_D), 12, 5)


static func _bank(kit: MeshKit) -> void:
	var rock: Color = U.gloss("#C8B8A6")
	var dark: Color = U.gloss("#9C8A84")
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + PI / 6.0 + PI * 0.5 + 0.15
		var out_in: Vector3 = -Vector3(cos(a), 0.0, sin(a))
		var c: Vector3 = Vector3(cos(a) * 12.4, 0.5, sin(a) * 12.4)
		_rock(kit, c + Vector3(0.0, 1.0, 0.0), 1.9, 1.1, 10 + k, rock)
		_rock(kit, c + Vector3(0.0, 2.2, 0.0), 1.3, 1.1, 20 + k, dark)
		_rock(kit, c + Vector3(-sin(a) * 1.7, 0.6, cos(a) * 1.7), 1.0, 0.9, 30 + k, dark)
		_rock(kit, c + Vector3(sin(a) * 1.7, 0.6, -cos(a) * 1.7), 1.0, 0.9, 50 + k, rock)
		_fall(kit, c + out_in * 1.2, out_in, 1.0, 2.7, 0.37)
		# A small lantern on each rock and a bush.
		U.ball(kit, c + Vector3(0.0, 3.5, 0.0), 0.3, U.glow(U.PINK), 7, 4)
		U.tube(kit, c + Vector3(0.0, 3.1, 0.0), c + Vector3(0.0, 3.3, 0.0), 0.04, 0.04, U.metal(U.GOLD), 4, false)
		U.ball(kit, c + Vector3(sin(a) * 1.7, 1.4, -cos(a) * 1.7), 0.7, U.gloss(E.LEAF), 8, 5, Vector3(1.0, 0.8, 1.0))
		U.ball(kit, c + Vector3(-sin(a) * 1.7, 1.3, cos(a) * 1.7), 0.6, U.gloss(E.LEAF_L), 8, 5, Vector3(1.0, 0.8, 1.0))
		if k == 0:
			E.gull(kit, c + Vector3(0.2, 3.1, 0.2), a, 0.9)


static func _bridge(kit: MeshKit) -> void:
	# A hump bridge from the front gate (z = 12.4) to the island (z = 4.4).
	var wood: Color = U.matte(E.WOOD_L)
	var wood_d: Color = U.matte(E.WOOD)
	var pink: Color = U.gloss(U.PINK)
	var gold: Color = U.metal(U.GOLD)
	var n: int = 16
	var z0: float = 12.2
	var z1: float = 4.6
	var prev_l: Vector3 = Vector3.ZERO
	var prev_r: Vector3 = Vector3.ZERO
	for i: int in n + 1:
		var t: float = float(i) / float(n)
		var z: float = lerpf(z0, z1, t)
		var y: float = 0.55 + 1.0 * sin(PI * t)
		var p: Vector3 = Vector3(0.0, y, z)
		if i < n:
			var t2: float = float(i + 1) / float(n)
			var y2: float = 0.55 + 1.0 * sin(PI * t2)
			var slope: float = atan2(y2 - y, absf(lerpf(z0, z1, t2) - z))
			var depth: float = absf(z1 - z0) / float(n) * 0.5
			kit.box(Transform3D(Basis(Vector3.RIGHT, slope), Vector3(0.0, (y + y2) * 0.5, (z + lerpf(z0, z1, t2)) * 0.5)), Vector3(1.4, 0.08, depth + 0.02), wood if i % 2 == 0 else wood_d, 0.0)
		for sx: float in [-1.0, 1.0]:
			var q: Vector3 = Vector3(sx * 1.4, y, z)
			if i % 2 == 0:
				U.tube(kit, q, q + Vector3(0.0, 0.9, 0.0), 0.05, 0.05, gold, 4, false)
				if i % 4 == 0:
					U.ball(kit, q + Vector3(0.0, 1.0, 0.0), 0.14, U.glow(U.PINK), 6, 4)
			if i > 0:
				var pv: Vector3 = prev_l if sx < 0.0 else prev_r
				U.tube(kit, pv + Vector3(0.0, 0.9, 0.0), q + Vector3(0.0, 0.9, 0.0), 0.05, 0.05, pink, 4, false)
			if sx < 0.0:
				prev_l = q
			else:
				prev_r = q
	# Beams under the bridge, so it stands on the water.
	for sx2: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx2 * 1.2, 0.2, z0), Vector3(sx2 * 1.2, 0.7, 11.4), 0.12, 0.12, wood_d, 5, false)
	# The gate: two lotus pillars and a pink arch, with a sign.
	for sx3: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx3 * 2.2, 0.5, 12.8), Vector3(sx3 * 2.2, 3.3, 12.8), 0.22, 0.18, U.gloss(E.LEAF), 8, true)
		U.ball(kit, Vector3(sx3 * 2.2, 3.6, 12.8), 0.5, pink, 9, 6, Vector3(1.0, 1.3, 1.0))
		U.ball(kit, Vector3(sx3 * 2.2, 4.3, 12.8), 0.12, U.glow(U.SUN), 6, 4)
	for k: int in 9:
		var t3: float = float(k) / 8.0
		var arc: Vector3 = Vector3(lerpf(-2.2, 2.2, t3), 3.3 + 0.7 * sin(PI * t3), 12.8)
		U.ball(kit, arc, 0.22, U.glow(U.PINK) if k % 2 == 0 else U.glow(U.SUN), 6, 4)
		if k > 0:
			var t4: float = float(k - 1) / 8.0
			U.tube(kit, Vector3(lerpf(-2.2, 2.2, t4), 3.3 + 0.7 * sin(PI * t4), 12.8), arc, 0.08, 0.08, U.gloss(E.LEAF), 5, false)
	U.sign_board(kit, Vector3(5.0, 0.5, 12.6), 0.0, 2.6, 0.7, U.matte(U.NAVY), gold, U.glow(U.SUN), U.matte(E.WOOD))
	U.ball(kit, Vector3(5.0, 0.5 + 0.7 + 0.38, 12.72), 0.2, U.gloss(U.PINK), 8, 5, Vector3(1.0, 0.7, 1.0))


# ----------------------------------------------------------------- the turning stem

static func _stem(kit: MeshKit) -> void:
	var green: Color = U.gloss(U.MINT)
	var green_d: Color = U.gloss(E.LEAF)
	var gold: Color = U.metal(U.GOLD)
	U.spiral_column(kit, 0.0, 11.5, 0.95, 0.6, green, green_d, 10, 1.0, 0.3)
	# Collars where the stalks leave, and leaves along the stem.
	for h: float in ARM_H:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, h - STEM_Y, 0.0)), 0.95, 0.2, gold, 14, 5)
	for k: int in 7:
		var y: float = 0.9 + 1.35 * float(k)
		var a: float = float(k) * 2.4
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var s: Vector3 = Vector3(-d.z, 0.0, d.x)
		var root: Vector3 = d * 0.7 + Vector3(0.0, y, 0.0)
		var tip: Vector3 = d * 2.1 + Vector3(0.0, y + 0.35, 0.0)
		kit.tri_flat(root, root + d * 0.8 + s * 0.45, tip, U.gloss(E.LEAF_L), Vector3.UP)
		kit.tri_flat(root, root + d * 0.8 - s * 0.45, tip, U.gloss(E.LEAF_L), Vector3.UP)
		kit.tri_flat(root, root + d * 0.8 + s * 0.45, tip, U.gloss(E.LEAF_D), Vector3.DOWN)
		kit.tri_flat(root, root + d * 0.8 - s * 0.45, tip, U.gloss(E.LEAF_D), Vector3.DOWN)
	# The stalks: three long curves from the stem to the gimbals.
	for p: int in 3:
		var a2: float = PAD_ANGLE[p]
		var d2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var h2: float = ARM_H[p] - STEM_Y
		var prev: Vector3 = d2 * 0.9 + Vector3(0.0, h2, 0.0)
		for i: int in 8:
			var t: float = float(i + 1) / 8.0
			var pt: Vector3 = d2 * lerpf(0.9, ARM_R, t) + Vector3(0.0, h2 + 0.9 * sin(PI * t) - 0.1 * t, 0.0)
			U.tube(kit, prev, pt, lerpf(0.34, 0.26, t), lerpf(0.34, 0.26, t + 0.1), green if i % 2 == 0 else green_d, 8, false)
			prev = pt
		# A small flower bud on each stalk, halfway.
		var mid: Vector3 = d2 * 4.5 + Vector3(0.0, h2 + 1.2, 0.0)
		U.ball(kit, mid, 0.32, U.gloss(U.PINK), 8, 5, Vector3(1.0, 1.3, 1.0))
	# The lotus bloom on top.
	var base_y: float = 11.0
	for ring: int in 2:
		var count: int = 10 - 2 * ring
		for k2: int in count:
			var a3: float = TAU * float(k2) / float(count) + 0.3 * float(ring)
			var lean: float = 0.9 - 0.4 * float(ring)
			var petal: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.55, 0.5), Vector2(0.6, 1.6), Vector2(0.0, 3.1), Vector2(-0.6, 1.6), Vector2(-0.55, 0.5)])
			var pc: Color = U.gloss(U.PINK) if (k2 + ring) % 2 == 0 else U.gloss(U.WHITE)
			_petal(kit, Vector3(cos(a3) * 0.7, base_y + 0.4 * float(ring), sin(a3) * 0.7), a3, lean, petal, 0.12, pc)
	kit.cylinder(Vector3(0.0, base_y - 0.2, 0.0), Vector3(0.0, base_y + 2.2, 0.0), 0.5, 0.85, 10, U.gloss(U.SUN), true, true)
	U.ball(kit, Vector3(0.0, base_y + 2.4, 0.0), 0.7, U.glow(U.SUN), 10, 6)
	for k3: int in 8:
		var a4: float = TAU * float(k3) / 8.0
		U.bulb(kit, Vector3(cos(a4) * 0.8, base_y + 2.3, sin(a4) * 0.8), 0.1, U.glow(U.PINK))
	E.gull(kit, Vector3(0.0, base_y + 3.15, 0.0), 0.0, 0.9)


static func _gimbal(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	var green: Color = U.gloss(U.MINT)
	# The stalk ends in a bowl under the pad, a ring round it (the gimbal) and
	# two pins along the tangent.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -1.1), Vector2(0.5, -1.0), Vector2(1.0, -0.6), Vector2(1.5, -0.1), Vector2(0.0, -0.1)]), 12, green, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.3, 0.0)), 1.45, 0.14, gold, 14, 5)
	for sz: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(0.0, -0.3, sz * 1.0), Vector3(0.0, -0.3, sz * 1.7), 0.14, 0.14, gold, 6, true)
		U.ball(kit, Vector3(0.0, -0.3, sz * 1.75), 0.22, gold, 7, 4)


static func _pad(kit: MeshKit, index: int) -> void:
	var leaf: Color = U.gloss(E.LEAF)
	var leaf_l: Color = U.gloss(E.LEAF_L)
	var pink: Color = U.gloss(U.PINK)
	var gold: Color = U.metal(U.GOLD)
	var tones: Array[Color] = [U.gloss(U.PINK), U.gloss(U.SUN), U.gloss(U.WHITE)]
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.1), Vector2(PAD_R - 0.4, -0.1), Vector2(PAD_R, 0.1), Vector2(PAD_R, 0.14)]), 18, leaf, true)
	U.sectors(kit, 0.14, 0.5, PAD_R, leaf_l, leaf, 18)
	U.annulus(kit, 0.15, 1.3, 1.45, U.glow(U.PINK), 18)
	U.annulus(kit, 0.15, 3.0, 3.1, U.gloss(U.WHITE), 18)
	var rim_cols: Array[Color] = [U.glow(U.PINK), U.glow(U.SUN), U.glow(U.WHITE)]
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, 0.0)), PAD_R, 0.13, rim_cols[index], 18, 4)
	# Petals as a fence round the rim, alternating two colors.
	for k: int in 12:
		var a: float = TAU * (float(k) + 0.5) / 12.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var petal: PackedVector2Array = PackedVector2Array([Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(0.5, 0.55), Vector2(0.0, 1.0), Vector2(-0.5, 0.55)])
		_petal(kit, out * (PAD_R - 0.15) + Vector3(0.0, 0.14, 0.0), a, 0.0, petal, 0.1, pink if k % 2 == 0 else tones[index])
	# Centre: a seed pod with a ring of glow beads.
	kit.cylinder(Vector3(0.0, 0.14, 0.0), Vector3(0.0, 0.7, 0.0), 0.75, 0.55, 12, gold, true, true)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 0.0)), 0.45, 8, 0.07, E.cl([U.glow(U.PINK), U.glow(U.SUN)]))
	for k2: int in 12:
		var b: float = TAU * float(k2) / 12.0 + PI * 0.5
		var out2: Vector3 = Vector3(cos(b), 0.0, sin(b))
		U.seat(kit, Transform3D(ContentUtil.yaw_forward(out2), out2 * 2.45 + Vector3(0.0, 0.7, 0.0)), U.gloss(U.SUN) if k2 % 2 == 0 else U.gloss(U.MINT), U.metal(U.WARM), 0.5)


static func _frog(kit: MeshKit, index: int) -> void:
	var body: Color = U.gloss(E.LEAF_L) if index != 1 else U.gloss(U.SUN)
	U.ball(kit, Vector3(0.0, 0.8, 0.0), 0.3, body, 8, 5, Vector3(1.0, 0.8, 1.15))
	for sx: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(sx * 0.14, 1.1, -0.12), 0.12, U.glow(U.WHITE), 6, 4)
		U.ball(kit, Vector3(sx * 0.14, 1.12, -0.19), 0.05, U.matte(U.NAVY), 5, 3)
		U.ball(kit, Vector3(sx * 0.26, 0.65, 0.12), 0.13, body, 6, 4, Vector3(1.0, 0.7, 1.4))
	U.ball(kit, Vector3(0.0, 0.7, -0.28), 0.13, U.glow(U.PINK), 5, 3)
	U.ball(kit, Vector3(0.0, 0.95, 0.0), 0.12, U.glow(U.MINT), 5, 3)


## A flat petal standing at origin, its width along the tangent at angle a and
## its length leaning outward by lean from straight up.
static func _petal(kit: MeshKit, origin: Vector3, a: float, lean: float, outline: PackedVector2Array, thick: float, col: Color) -> void:
	var xa: Vector3 = Vector3(-sin(a), 0.0, cos(a))
	var ya: Vector3 = Vector3(cos(a) * sin(lean), cos(lean), sin(a) * sin(lean))
	var za: Vector3 = xa.cross(ya)
	U.plate(kit, outline, thick, Transform3D(Basis(xa, ya, za), origin), col)
