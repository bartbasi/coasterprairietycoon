# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ember Bird, 7 by 7 tiles, 30 m. Red, coral, orange and sun with gold, on dark
## volcanic stone. A giant burning bird soars round a twisted nest tower. Its
## two swept wings are decks with 16 seats each and beat up and down, with
## the feather tips a beat behind. The bird banks, the boom rises and falls,
## the tail sways, the head nods and the crest of flame ripples. A chick
## chirps in the nest, three eggs glow, embers rise and a brazier balances
## the boom.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_i.gd")

const HUB_Y: float = 20.8
const ARM_X: float = 2.0
const REACH: float = 15.0
const MAST_DROP: float = 5.2
const SWEEP: float = 0.5
const NEST_Y: float = 22.6

const BASALT: String = "#3B2D3A"
const EMBER: String = "#7A4A48"
const DEEP_RED: String = "#B3262E"


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_ground(kit)
	_tower(kit)
	_nest(kit)
	kit.paint_color(0, U.matte(BASALT))
	kit.paint_color(3, U.metal(U.GOLD))
	# 0: the rotor turns round the tower.
	var rk: MeshKit = MeshKit.new()
	_rotor(rk)
	var rotor: int = ContentUtil.add_part(result, rk, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3.UP, 0.45, 0.0, 0.0)
	# 1: the boom rises and falls.
	var ak: MeshKit = MeshKit.new()
	_arm(ak)
	var arm: int = ContentUtil.add_part(result, ak, Transform3D(Basis.IDENTITY, Vector3(ARM_X, 0.0, 0.0)), rotor, "swing", Vector3.BACK, 0.11, 0.1, 0.0)
	# 2: the bird, hung from the end of the boom, banking.
	var bk: MeshKit = MeshKit.new()
	_body(bk)
	bk.paint_color(0, U.gloss(U.RED))
	bk.paint_color(1, U.gloss(U.ORANGE))
	bk.paint_color(3, U.metal(U.GOLD))
	var bird: int = ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, Vector3(REACH - ARM_X, -1.4, 0.0)), arm, "tilt", Vector3.BACK, 0.3, 0.42, 0.0)
	var body: Vector3 = Vector3(0.0, -MAST_DROP, 0.0)
	# 3 and 4: the wings, 16 seats each, and 5 and 6: their feather tips.
	for sgn: float in [1.0, -1.0]:
		var wk: MeshKit = MeshKit.new()
		var xfs: Array[Transform3D] = _wing(wk, sgn)
		wk.paint_color(0, U.gloss(U.RED))
		wk.paint_color(1, U.gloss(U.ORANGE))
		wk.paint_color(3, U.metal(U.GOLD))
		var yaw: Basis = Basis(Vector3.UP, -sgn * SWEEP)
		var axis_l: Vector3 = Vector3(sgn * sin(SWEEP), 0.0, cos(SWEEP))
		var ph: float = 0.0 if sgn > 0.0 else 0.5
		var wing: int = ContentUtil.add_part(result, wk, Transform3D(yaw, body + Vector3(sgn * 2.1, 0.8, -0.4)), bird, "swing", axis_l, 0.3, 0.4, ph)
		N.add_seats(result, wing, xfs)
		var tk: MeshKit = MeshKit.new()
		_tip(tk, sgn)
		ContentUtil.add_part(result, tk, Transform3D(Basis(Vector3.UP, sgn * SWEEP), Vector3(sgn * 8.6, 0.0, -0.6)), wing, "swing", Vector3.BACK, 0.3, 0.3, ph - 0.1)
	# 7: the tail fan sways.
	var tail: MeshKit = MeshKit.new()
	_tail(tail)
	ContentUtil.add_part(result, tail, Transform3D(Basis.IDENTITY, body + Vector3(0.0, 0.3, 3.4)), bird, "swing", Vector3.RIGHT, 0.3, 0.14, 0.3)
	result.parts[result.parts.size() - 1]["idle"] = 0.6
	# 8: the head nods; 9: the crest ripples above it.
	var hk: MeshKit = MeshKit.new()
	_head(hk)
	hk.transform_from(0, Transform3D(Basis.from_scale(Vector3.ONE * 1.4), Vector3.ZERO))
	hk.paint_color(0, U.gloss(U.RED))
	hk.paint_color(3, U.metal(U.GOLD))
	var head: int = ContentUtil.add_part(result, hk, Transform3D(Basis.IDENTITY, body + Vector3(0.0, 1.1, -3.0)), bird, "swing", Vector3.RIGHT, 0.3, 0.1, 0.6)
	result.parts[head]["idle"] = 0.5
	var ck: MeshKit = MeshKit.new()
	_crest(ck)
	ck.transform_from(0, Transform3D(Basis.from_scale(Vector3.ONE * 1.4), Vector3.ZERO))
	ContentUtil.add_part(result, ck, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.3, -1.7)), head, "swing", Vector3.RIGHT, 0.6, 0.16, 0.0)
	# 10 to 12: embers rise from the nest.
	for k: int in 3:
		var ek: MeshKit = MeshKit.new()
		U.ball(ek, Vector3.ZERO, 0.28 - 0.05 * float(k), U.glow(U.ORANGE) if k % 2 == 0 else U.glow(U.SUN), 7, 4)
		var a: float = 1.3 + 2.1 * float(k)
		ContentUtil.add_part(result, ek, Transform3D(Basis.IDENTITY, Vector3(cos(a) * 3.2, NEST_Y + 3.4 + float(k), sin(a) * 3.2)), -1, "bob", Vector3.UP, 0.5 + 0.12 * float(k), 1.4, 0.3 * float(k))
	result.lights = [Vector3(0.0, 27.0, 0.0), Vector3(0.0, 4.0, 0.0), Vector3(9.0, 2.5, 9.0), Vector3(-9.0, 2.5, 9.0)]
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- the ground

static func _ground(kit: MeshKit) -> void:
	var bas: Color = U.matte(BASALT)
	var warm: Color = U.matte(EMBER)
	var gold: Color = U.metal(U.GOLD)
	N.tiers(kit, [13.2, 10.2, 6.2] as Array[float], [0.5, 1.3, 2.1] as Array[float], 30, [bas, U.tone(bas, 0.08), U.tone(bas, 0.16)] as Array[Color])
	U.sectors(kit, 0.51, 10.4, 12.4, warm, U.tone(warm, 0.18), 30)
	U.sectors(kit, 1.31, 6.4, 10.0, U.tone(warm, -0.1), U.tone(warm, 0.08), 30)
	U.annulus(kit, 0.52, 12.55, 12.9, gold, 30)
	# A moat of lava round the dais, and a plank bridge over it at the front.
	U.annulus(kit, 0.53, 10.5, 11.7, U.glow(U.ORANGE), 30)
	U.annulus(kit, 0.54, 10.2, 10.5, U.glow(U.SUN), 30)
	N.planks(kit, 0.0, 9.9, 12.9, 1.0, 2.2, U.matte("#7A4B2E"), U.metal(U.GOLD))
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 13.1)), Vector3(1.3, 0.1, 0.3), U.matte("#7A4B2E"), 0.0)
	U.stairs(kit, Vector3(0.0, 1.3, 6.6), 0.0, 2.4, 2, 0.4, 0.6, U.matte(EMBER), gold)
	# The ring round the tower foot.
	U.annulus(kit, 2.12, 2.1, 2.5, U.glow(U.ORANGE), 24)
	U.annulus(kit, 2.13, 5.6, 5.9, gold, 30)
	# Glowing lava cracks across the dais.
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0 + 0.1
		var d0: float = 6.8 + 0.5 * float(i % 3)
		var d1: float = 9.8 - 0.4 * float((i * 5) % 4)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var p0: Vector3 = dir * d0 + Vector3(0.0, 1.34, 0.0)
		var p1: Vector3 = dir * (d0 + d1) * 0.5 + side * 0.5 + Vector3(0.0, 1.34, 0.0)
		var p2: Vector3 = dir * d1 + Vector3(0.0, 1.34, 0.0)
		U.tube(kit, p0, p1, 0.1, 0.07, U.glow(U.ORANGE), 4, false)
		U.tube(kit, p1, p2, 0.07, 0.04, U.glow(U.ORANGE), 4, false)
	# Basalt columns in a crescent behind, with lit caps, and rocks on the dais.
	N.columns(kit, PI * 1.08, PI * 1.92, 12.2, 15, 2.5, 7.0, 0.85, bas, U.matte("#58414B"), 811, 0.5, U.glow(U.ORANGE))
	N.columns(kit, PI * 1.2, PI * 1.8, 9.4, 9, 1.0, 3.2, 0.6, U.matte("#58414B"), bas, 812, 1.3, U.glow(U.CORAL))
	# Eight braziers on the rim, each with a flame.
	for i2: int in 8:
		var a2: float = TAU * (float(i2) + 0.5) / 8.0
		if absf(wrapf(a2 - PI * 0.5, -PI, PI)) < 0.4 or (a2 > PI * 1.05 and a2 < PI * 1.95):
			continue
		var p: Vector3 = Vector3(cos(a2) * 12.2, 0.5, sin(a2) * 12.2)
		kit.cylinder(p, p + Vector3(0.0, 1.0, 0.0), 0.28, 0.2, 7, gold, true, true)
		kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.0, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.05), Vector2(0.75, 0.45), Vector2(0.62, 0.5), Vector2(0.0, 0.2)]), 8, gold, true)
		_flame(kit, p + Vector3(0.0, 1.35, 0.0), 1.9, 0.5, i2)
	for i3: int in 7:
		var a3: float = 0.3 + float(i3) * 0.9
		if absf(wrapf(a3 - PI * 0.5, -PI, PI)) < 0.6:
			continue
		N.rock(kit, Vector3(cos(a3) * 8.2, 1.7, sin(a3) * 8.2), 0.7 + 0.15 * float(i3 % 3), Vector3(1.2, 0.8, 1.0), bas if i3 % 2 == 0 else U.matte("#58414B"), 500 + i3)
	# Front: steps, a booth and a sign, with a flame on the sign.
	U.stairs(kit, Vector3(0.0, 0.0, 14.0), 0.0, 2.4, 2, 0.25, 0.6, U.matte(EMBER), gold)
	U.booth(kit, Vector3(9.8, 0.5, 8.6), -0.7, U.gloss(U.RED), U.gloss(U.SUN), U.gloss(U.WHITE), U.glass(U.SKY), U.glow(U.SUN))
	U.sign_board(kit, Vector3(-9.2, 0.5, 9.4), 0.0, 3.2, 0.85, U.matte(U.NAVY), gold, U.glow(U.ORANGE), U.matte(BASALT))
	_mini_flame(kit, Vector3(-9.2, 0.5 + 1.62, 9.5))


static func _flame(kit: MeshKit, base: Vector3, h: float, w: float, seed_value: int) -> void:
	var cols: Array[Color] = [U.glow(U.RED), U.glow(U.ORANGE), U.glow(U.SUN)]
	for k: int in 3:
		var a: float = float(k) * 2.1 + float(seed_value)
		var dir: Vector3 = Vector3(sin(a) * 0.3, 1.0, cos(a) * 0.3).normalized()
		var side: Vector3 = Vector3(cos(a), 0.0, -sin(a))
		N.plume(kit, base + Vector3(sin(a) * 0.12, 0.0, cos(a) * 0.12), dir, side, h * (1.0 - 0.2 * float(k)), 0.5, w * (1.0 - 0.18 * float(k)), side, Vector3(cos(a + 1.57), 0.0, sin(a + 1.57)), cols[k], cols[k], 99, 4, 0.1)


static func _mini_flame(kit: MeshKit, at: Vector3) -> void:
	var cols: Array[Color] = [U.glow(U.RED), U.glow(U.ORANGE), U.glow(U.SUN)]
	for k: int in 3:
		N.plume(kit, at + Vector3(0.0, -0.35, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.2 - 0.2 * float(k), 0.0, 0.0), 0.7 - 0.12 * float(k), 0.4, 0.2, Vector3.RIGHT, Vector3.BACK, cols[k], cols[k], 99, 3, 0.05)


# ---------------------------------------------------------------- the tower and nest

static func _tower(kit: MeshKit) -> void:
	var a: Color = U.matte(DEEP_RED)
	var b: Color = U.matte("#E86A2F")
	var gold: Color = U.metal(U.GOLD)
	U.spiral_column(kit, 0.5, 22.0, 1.9, 1.3, a, b, 10, 1.5, 0.35)
	# Roots: six flame shaped buttresses that curl up the foot of the trunk.
	for i: int in 6:
		var ang: float = TAU * float(i) / 6.0
		var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		N.plume(kit, dir * 4.6 + Vector3(0.0, 2.1, 0.0), Vector3(-dir.x * 0.55, 0.85, -dir.z * 0.55), side, 6.2, 0.25, 0.95, side, dir, U.gloss(U.ORANGE) if i % 2 == 0 else U.gloss(U.CORAL), U.gloss(U.SUN), 4, 6, 0.5)
	for y: float in [4.0, 9.0, 14.0, 19.0]:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), 1.75 - 0.4 * y / 22.0, 0.17, gold, 14, 5)
	# Glowing slits in a spiral.
	for i2: int in 12:
		var yy: float = 2.0 + 1.6 * float(i2)
		var ang2: float = float(i2) * 1.3
		var r: float = lerpf(1.9, 1.3, yy / 22.0) + 0.03
		kit.box(Transform3D(Basis(Vector3.UP, -ang2), Vector3(cos(ang2) * r, yy, sin(ang2) * r)), Vector3(0.06, 0.6, 0.15), U.glow(U.ORANGE), 0.0)


static func _nest(kit: MeshKit) -> void:
	var wood: Color = U.matte("#7A4B2E")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 321
	# A bowl of glowing straw and a rim of twigs.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, NEST_Y - 0.9, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.5, 0.0), Vector2(2.8, 0.5), Vector2(3.5, 1.4), Vector2(3.2, 1.5), Vector2(2.6, 0.9), Vector2(0.0, 0.8)]), 14, wood, true)
	U.annulus(kit, NEST_Y - 0.1, 0.0, 2.7, U.glow(U.SUN), 14)
	for i: int in 34:
		var a: float = TAU * float(i) / 34.0 + rng.randf() * 0.1
		var r0: float = 2.4 + rng.randf() * 0.4
		var r1: float = 3.5 + rng.randf() * 0.7
		var y0: float = NEST_Y - 0.5 + rng.randf() * 0.5
		var y1: float = y0 + 0.7 + rng.randf() * 0.9
		var a1: float = a + 0.55 + rng.randf() * 0.5
		U.tube(kit, Vector3(cos(a) * r0, y0, sin(a) * r0), Vector3(cos(a1) * r1, y1, sin(a1) * r1), 0.12, 0.09, wood if i % 3 != 0 else U.tone(wood, 0.2), 4, false)
	# Three eggs, gold and coral and sun.
	var egg_cols: Array[Color] = [U.metal(U.GOLD), U.gloss(U.CORAL), U.glow(U.SUN)]
	for k: int in 3:
		var ea: float = TAU * float(k) / 3.0 + 0.4
		var ep: Vector3 = Vector3(cos(ea) * 1.35, NEST_Y + 0.4, sin(ea) * 1.35)
		U.ball(kit, ep, 0.55, egg_cols[k], 9, 6, Vector3(0.85, 1.2, 0.85))
		U.bulb(kit, ep + Vector3(0.0, 0.25, 0.4), 0.1, U.glow(U.SUN))
	# A chick in the middle with its beak wide open.
	var c: Vector3 = Vector3(0.0, NEST_Y + 0.7, 0.2)
	U.ball(kit, c, 0.85, U.gloss(U.SUN), 10, 6)
	U.ball(kit, c + Vector3(0.0, 0.95, 0.15), 0.6, U.gloss(U.SUN), 9, 6)
	for s: float in [-1.0, 1.0]:
		N.eye(kit, c + Vector3(s * 0.3, 1.15, -0.4), 0.2, Vector3(s * 0.25, 0.0, -1.0), U.matte(U.WHITE), U.matte(U.NAVY), U.matte(U.NAVY))
	kit.cylinder(c + Vector3(0.0, 1.0, -0.5), c + Vector3(0.0, 1.15, -1.25), 0.3, 0.05, 6, U.gloss(U.ORANGE), true, true)
	kit.cylinder(c + Vector3(0.0, 0.8, -0.5), c + Vector3(0.0, 0.65, -1.15), 0.24, 0.04, 6, U.gloss(U.RED), true, true)
	for k2: int in 3:
		N.plume(kit, c + Vector3(float(k2 - 1) * 0.15, 1.5, 0.15), Vector3(float(k2 - 1) * 0.3, 1.0, 0.2), Vector3.BACK, 0.7, 0.5, 0.12, Vector3.RIGHT, Vector3.BACK, U.glow(U.ORANGE), U.glow(U.SUN), 2, 3, 0.05)
	# Flames above the nest, rising from the rim.
	for k3: int in 7:
		var fa: float = TAU * float(k3) / 7.0
		var dir: Vector3 = Vector3(cos(fa) * 0.28, 1.0, sin(fa) * 0.28).normalized()
		var side: Vector3 = Vector3(-sin(fa), 0.0, cos(fa))
		var col: Color = U.glow(U.ORANGE) if k3 % 2 == 0 else U.glow(U.RED)
		N.plume(kit, Vector3(cos(fa) * 2.6, NEST_Y + 0.4, sin(fa) * 2.6), dir, Vector3(cos(fa), 0.0, sin(fa)), 4.0 + 1.0 * float(k3 % 3), -0.7, 0.55, side, Vector3(cos(fa), 0.0, sin(fa)), col, U.glow(U.SUN), 3, 6, 0.12)


# ---------------------------------------------------------------- moving parts

static func _rotor(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	var red: Color = U.gloss(U.RED)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.35, -1.0), Vector2(2.2, -0.7), Vector2(2.3, 0.8), Vector2(1.5, 1.4), Vector2(1.35, 1.4)]), 14, red, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.7, 0.0)), 2.2, 0.16, gold, 14, 5)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0)), 2.3, 0.16, gold, 14, 5)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.ORANGE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), 2.32, 14, 0.12, cols)
	# A hinge block for the boom and a counterweight brazier on the other side.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(2.0, 0.0, 0.0)), Vector3(0.45, 0.75, 0.9), gold, 0.06)
	U.tube(kit, Vector3(-2.0, 0.0, 0.0), Vector3(-5.6, -0.3, 0.0), 0.34, 0.3, red, 8, true)
	var bowl: Vector3 = Vector3(-6.0, -0.3, 0.0)
	kit.lathe(Transform3D(Basis.IDENTITY, bowl), PackedVector2Array([Vector2(0.0, -0.7), Vector2(0.7, -0.5), Vector2(1.3, 0.1), Vector2(1.2, 0.2), Vector2(0.0, -0.1)]), 10, gold, true)
	_flame(kit, bowl + Vector3(0.0, 0.1, 0.0), 2.4, 0.7, 4)
	U.ball(kit, bowl + Vector3(0.0, -0.8, 0.0), 0.5, red, 8, 5)


static func _arm(kit: MeshKit) -> void:
	var dark: Color = U.metal("#3A2230")
	var gold: Color = U.metal(U.GOLD)
	var end: Vector3 = Vector3(REACH - ARM_X, -1.4, 0.0)
	U.tube(kit, Vector3.ZERO, end, 0.26, 0.2, dark, 7, true)
	var dir: Vector3 = end.normalized()
	for t: float in [0.25, 0.5, 0.75]:
		var p: Vector3 = Vector3.ZERO.lerp(end, t)
		kit.cylinder(p - dir * 0.12, p + dir * 0.12, 0.36, 0.36, 8, gold, true, true)
	U.ball(kit, end, 0.42, gold, 8, 5)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	for i2: int in 18:
		var q: Vector3 = Vector3.ZERO.lerp(end, (float(i2) + 0.5) / 18.0)
		U.bulb(kit, q + Vector3(0.0, -0.3, 0.0), 0.1, cols[i2 % 2])


# The body: an egg, a gold breast, a neck, legs and the mast with its collar.
static func _body(kit: MeshKit) -> void:
	var b: Vector3 = Vector3(0.0, -MAST_DROP, 0.0)
	var red: Color = U.gloss(U.RED)
	var gold: Color = U.metal(U.GOLD)
	U.ball(kit, b, 1.0, U.glow(U.RED), 14, 8, Vector3(2.4, 2.2, 3.4))
	U.ball(kit, b + Vector3(0.0, -0.2, -1.9), 1.0, U.glow(U.ORANGE), 12, 7, Vector3(1.25, 1.2, 1.4))
	# Chest feathers that hang down and back.
	for i: int in 7:
		var x: float = (float(i) - 3.0) * 0.36
		N.plume(kit, b + Vector3(x, -0.35, -2.6 + absf(x) * 0.6), Vector3(x * 0.3, -0.7, 0.7), Vector3.BACK, 1.5, 0.3, 0.3, Vector3.RIGHT, Vector3.DOWN, U.gloss(U.ORANGE), U.gloss(U.CORAL), 2, 3, 0.1)
	# The neck, bending up toward the head.
	U.ball(kit, b + Vector3(0.0, 1.0, -3.2), 1.5, U.glow(U.RED), 11, 7)
	U.ball(kit, b + Vector3(0.0, 2.1, -3.6), 1.2, U.glow(U.RED), 11, 7)
	U.ball(kit, b + Vector3(0.0, 0.8, -3.1), 0.85, U.glow(U.ORANGE), 9, 6, Vector3(1.0, 1.0, 0.9))
	# Legs tucked, with three toes each.
	for s: float in [-1.0, 1.0]:
		var hip: Vector3 = b + Vector3(s * 0.8, -1.1, -0.3)
		var knee: Vector3 = hip + Vector3(s * 0.15, -0.55, -0.65)
		var foot: Vector3 = knee + Vector3(0.0, -0.55, 0.25)
		U.tube(kit, hip, knee, 0.3, 0.2, gold, 7, true)
		U.tube(kit, knee, foot, 0.2, 0.14, gold, 6, true)
		for k: int in 3:
			var toe: Vector3 = foot + Vector3((float(k) - 1.0) * 0.28, -0.2, -0.55)
			U.tube(kit, foot, toe, 0.09, 0.04, gold, 4, false)
	# The mast from the back to the hinge, a collar and a glow ball.
	U.tube(kit, b + Vector3(0.0, 1.1, 0.4), Vector3.ZERO, 0.45, 0.32, gold, 8, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, b + Vector3(0.0, 2.3, 0.28)), 0.46, 0.1, red, 10, 5)
	U.ball(kit, Vector3.ZERO, 0.4, U.glow(U.SUN), 8, 5)
	# A saddle of feathers on the back, where the mast is fixed.
	for i2: int in 5:
		var xx: float = (float(i2) - 2.0) * 0.5
		N.plume(kit, b + Vector3(xx, 1.2, 0.9), Vector3(xx * 0.5, 0.3, 1.0), Vector3.UP, 2.1, 0.4, 0.4, Vector3.RIGHT, Vector3.UP, U.gloss(U.RED), U.gloss(U.ORANGE), 2, 4, 0.1)


# The head, built round the head pivot (the base of the neck). Looks along -Z.
static func _head(kit: MeshKit) -> void:
	var h: Vector3 = Vector3(0.0, 1.6, -1.3)
	U.ball(kit, h, 1.2, U.glow(U.GOLD), 12, 8, Vector3(1.0, 0.95, 1.1))
	U.ball(kit, h + Vector3(0.0, -0.35, -0.55), 0.8, U.glow(U.SUN), 10, 6, Vector3(1.0, 0.8, 1.0))
	# Beak: a thick base, a long hooked point, and a lower half, a little open.
	kit.cylinder(h + Vector3(0.0, -0.1, -0.9), h + Vector3(0.0, -0.3, -2.3), 0.62, 0.12, 8, U.glow(U.ORANGE), true, true)
	kit.cylinder(h + Vector3(0.0, -0.3, -2.3), h + Vector3(0.0, -0.95, -2.2), 0.16, 0.0, 6, U.glow(U.ORANGE), true, true)
	kit.cylinder(h + Vector3(0.0, -0.55, -0.8), h + Vector3(0.0, -0.75, -2.0), 0.4, 0.07, 7, U.gloss(U.SUN), true, true)
	for s: float in [-1.0, 1.0]:
		var ep: Vector3 = h + Vector3(s * 0.88, 0.32, -0.45)
		N.eye(kit, ep, 0.44, Vector3(s * 0.55, 0.0, -0.85), U.matte(U.WHITE), U.glow(U.SUN), U.matte(U.NAVY))
		# A brow that frowns a little, and a cheek of coral.
		kit.box(Transform3D(Basis(Vector3.UP, s * 0.45) * Basis(Vector3.BACK, -s * 0.35), ep + Vector3(0.0, 0.52, -0.1)), Vector3(0.55, 0.09, 0.27), U.gloss(U.ORANGE), 0.03)
		U.ball(kit, h + Vector3(s * 1.0, -0.35, -0.25), 0.4, U.glow(U.CORAL), 8, 5)
		U.bulb(kit, h + Vector3(s * 0.28, -0.1, -2.0), 0.08, U.matte(U.NAVY))
	# A ruff of gold feathers under the chin.
	for i: int in 5:
		var x: float = (float(i) - 2.0) * 0.38
		N.plume(kit, h + Vector3(x, -0.8, -0.2), Vector3(x * 0.4, -1.0, 0.3), Vector3.BACK, 1.1, 0.3, 0.26, Vector3.RIGHT, Vector3.BACK, U.gloss(U.SUN), U.gloss(U.ORANGE), 2, 3, 0.08)


# The crest: seven plumes of fire that sweep back and up.
static func _crest(kit: MeshKit) -> void:
	var cols: Array[Color] = [U.glow(U.RED), U.glow(U.ORANGE), U.glow(U.SUN)]
	for i: int in 9:
		var x: float = (float(i) - 4.0) * 0.27
		var up: float = 1.0 - absf(float(i) - 4.0) * 0.1
		var dir: Vector3 = Vector3(x * 0.7, up, 0.65).normalized()
		var length: float = 3.6 + 0.8 * (4.0 - absf(float(i) - 4.0))
		N.plume(kit, Vector3(x * 0.5, 0.0, 0.1), dir, Vector3.BACK, length, 0.9, 0.42, Vector3.RIGHT, Vector3(0.0, 0.2, -1.0), cols[(i % 2) + 1], cols[2], 2, 6, 0.1)


# The tail: seven long feathers in a fan, each with a lit jewel at its tip.
static func _tail(kit: MeshKit) -> void:
	# Three broad bands: red below, orange, and a yellow one on top, each ending in lit points.
	var cols: Array[Color] = [U.gloss(U.RED), U.gloss(U.ORANGE), U.gloss(U.SUN)]
	var tips: Array[Color] = [U.glow(U.ORANGE), U.glow(U.SUN), U.glow(U.SUN)]
	for i: int in 3:
		var ang: float = (float(i) - 1.0) * 0.3
		var dir: Vector3 = Vector3(sin(ang), 0.1, cos(ang)).normalized()
		var side: Vector3 = Vector3(cos(ang), 0.0, -sin(ang))
		var length: float = 13.0 - 2.0 * absf(float(i) - 1.0)
		var spine: PackedVector3Array = N.arc_points(Vector3(0.0, 0.2 * float(i), 0.2), dir, Vector3.DOWN, length, 0.45, 8)
		N.leaf(kit, spine, N.leaf_widths(8, 2.6 - 0.3 * float(i)), side, Vector3.UP, 0.22, cols[i], tips[i], 3)
		var end: Vector3 = spine[spine.size() - 1]
		U.ball(kit, end - dir * 1.0 + Vector3(0.0, 0.2, 0.0), 0.5, tips[i], 7, 4)


# One wing: the deck with seats, a gold leading edge, and the inner feathers.
# Built in the wing frame (x runs out along the wing, turned back by SWEEP).
static func _wing(kit: MeshKit, sgn: float) -> Array[Transform3D]:
	var gold: Color = U.metal(U.GOLD)
	# The wing is a closed broad surface: dark red near the body, an orange band, yellow tips.
	var base_pts: Array[Vector2] = [Vector2(0.0, -1.9), Vector2(3.0, -2.9), Vector2(6.0, -2.7), Vector2(8.3, -1.5), Vector2(8.5, 0.5), Vector2(6.4, 2.2), Vector2(3.2, 3.0), Vector2(0.0, 2.5)]
	var mid_pts: Array[Vector2] = [Vector2(3.4, -2.95), Vector2(6.0, -2.75), Vector2(8.35, -1.5), Vector2(8.55, 0.5), Vector2(6.4, 2.25), Vector2(3.4, 3.05)]
	var tip_pts: Array[Vector2] = [Vector2(6.4, -2.8), Vector2(8.4, -1.5), Vector2(8.6, 0.5), Vector2(6.5, 2.3)]
	var layers: Array = [base_pts, mid_pts, tip_pts]
	var lcol: Array[Color] = [U.gloss("#9E1F2A"), U.gloss(U.ORANGE), U.gloss(U.SUN)]
	var y0: Array[float] = [-0.3, -0.12, 0.0]
	var y1: Array[float] = [-0.1, 0.02, 0.14]
	for li: int in layers.size():
		var outline: PackedVector2Array = PackedVector2Array()
		for q: Vector2 in layers[li]:
			outline.append(Vector2(q.x * sgn, q.y))
		kit.extrude(outline, y0[li], y1[li], lcol[li], Transform3D.IDENTITY, true)
	# The leading edge: a thick gold bone, with a row of lamps along it.
	var bone: Array[Vector3] = [Vector3(0.1, 0.12, -1.9), Vector3(1.6, 0.16, -2.6), Vector3(3.6, 0.18, -3.05), Vector3(5.8, 0.18, -2.95), Vector3(7.6, 0.16, -2.35), Vector3(9.0, 0.1, -1.3)]
	var bpts: Array[Vector3] = []
	for b: Vector3 in bone:
		bpts.append(Vector3(b.x * sgn, b.y + 0.2, b.z))
	for i: int in bone.size() - 1:
		U.tube(kit, Vector3(bone[i].x * sgn, bone[i].y, bone[i].z), Vector3(bone[i + 1].x * sgn, bone[i + 1].y, bone[i + 1].z), 0.26, 0.26, gold, 6, false)
		U.ball(kit, Vector3(bone[i].x * sgn, bone[i].y, bone[i].z), 0.28, gold, 6, 4)
	N.bulb_line(kit, bpts, 2, 0.12, U.glow(U.SUN), U.glow(U.ORANGE))
	var out_l: Vector3 = Vector3(sgn, 0.0, 0.0)
	var aft_l: Vector3 = Vector3(sgn * sin(SWEEP), 0.0, cos(SWEEP))
	# Only the trailing edge is split into feathers.
	var fc: Array[Color] = [U.gloss(U.RED), U.gloss(U.ORANGE), U.gloss(U.SUN)]
	for i2: int in 9:
		var t: float = float(i2) / 8.0
		var base: Vector3 = Vector3((0.8 + 7.4 * t) * sgn, -0.05, 2.5 + 0.3 * sin(t * PI) - 0.5 * t)
		var ang: float = 0.15 + 0.5 * t
		var d: Vector3 = (Vector3(0.0, 0.0, 1.0) * cos(ang) + out_l * sin(ang)).normalized()
		var side: Vector3 = d.cross(Vector3.UP).normalized()
		N.plume(kit, base, d, Vector3.UP, 3.6 - 1.0 * absf(t - 0.4), 0.3, 1.1, side, Vector3.UP, fc[(i2 / 3) % 3], U.glow(U.SUN) if i2 % 2 == 0 else U.glow(U.ORANGE), 2, 5, 0.1)
	# A ridge of upright feathers along the front of the seats.
	for i3: int in 5:
		var rb: Vector3 = Vector3((1.4 + 1.5 * float(i3)) * sgn, 0.05, -2.45 - 0.1 * float(i3))
		N.plume(kit, rb, out_l, Vector3.UP, 3.0, 0.9, 0.75, Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0), U.gloss(U.SUN), U.glow(U.SUN), 2, 5, 0.1)
	# Seats: four rows of four, riders looking forward.
	var xfs: Array[Transform3D] = []
	var forward: Vector3 = -aft_l
	var face: Basis = ContentUtil.yaw_forward(forward)
	for r: int in 4:
		var z: float = -1.75 + 1.17 * float(r)
		for c: int in 4:
			var x: float = 1.75 + 1.25 * float(c)
			xfs.append(Transform3D(face, Vector3(x * sgn, 0.7, z)))
	N.draw_seats(kit, xfs, U.gloss(U.SUN), U.gloss(U.CORAL), gold, 0.62)
	return xfs


# The feather tip of a wing, in bird aligned axes at the tip of the deck.
static func _tip(kit: MeshKit, sgn: float) -> void:
	var out: Vector3 = Vector3(sgn, 0.0, 0.0)
	var aft: Vector3 = Vector3(0.0, 0.0, 1.0)
	for i: int in 7:
		var a: float = -0.05 + 0.2 * float(i)
		var dir: Vector3 = (out * cos(a) + aft * sin(a) + Vector3(0.0, 0.04, 0.0)).normalized()
		var side: Vector3 = dir.cross(Vector3.UP).normalized()
		var col: Color = U.gloss(U.ORANGE) if i % 2 == 0 else U.gloss(U.SUN)
		N.plume(kit, Vector3(0.0, 0.0, float(i) * 0.55 - 1.9), dir, Vector3.UP, 5.2 - 0.35 * float(i), 0.5, 1.15, side, Vector3.UP, col, U.glow(U.SUN), 2, 6, 0.12)