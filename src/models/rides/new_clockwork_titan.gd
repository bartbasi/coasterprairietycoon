# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Clockwork Titan, 7 by 7 tiles, 34 m. Brass and copper with verdigris teal,
## deep blue iron and a warm glow. A giant of brass rises from the waist out of
## a machine garden of gears. He turns his body, lifts both arms and holds
## two baskets of 16 riders upright overhead while they spin. A gauge on his
## belly swings, a key turns on his back, a gear turns under the glass dome of
## his head, steam puffs from his funnel and pistons pump at his waist.
## The face: two round glowing eyes in brass rims, a frowning brow, a funnel
## nose and a smile of small lights.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_i.gd")

const WAIST: float = 7.0
const SHOULDER_Y: float = 19.0
const SHOULDER_X: float = 4.7
const UPPER: float = 6.0
const FORE: float = 4.2
const REST: float = 0.61
const LIFT: float = 1.9
const NECK_Y: float = 20.6

const NAVY_IRON: String = "#2E3F73"
const DARK: String = "#2A2F55"
const BRASS: String = "#FFC93C"
const COPPER: String = "#F2803A"
const VERDI: String = "#2FB5A0"


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_garden(kit)
	_hips(kit)
	kit.paint_color(1, U.metal(BRASS))
	kit.paint_color(2, U.metal(COPPER))
	kit.paint_color(3, U.gloss(VERDI))
	# 0: the body above the waist turns.
	var tk: MeshKit = MeshKit.new()
	_torso(tk)
	tk.paint_color(0, U.metal(BRASS))
	tk.paint_color(1, U.metal(COPPER))
	tk.paint_color(3, U.gloss(VERDI))
	var torso: int = ContentUtil.add_part(result, tk, Transform3D(Basis.IDENTITY, Vector3(0.0, WAIST, 0.0)), -1, "swing", Vector3.UP, 0.09, 1.2, 0.0)
	# 1 to 6: two arms, two forearms that hold their hands upright, two baskets.
	for sgn: float in [1.0, -1.0]:
		var ak: MeshKit = MeshKit.new()
		_arm(ak, sgn)
		ak.paint_color(0, U.metal(BRASS))
		ak.paint_color(1, U.metal(COPPER))
		ContentUtil.add_part(result, ak, Transform3D(Basis(Vector3.BACK, -sgn * REST), Vector3(sgn * SHOULDER_X, SHOULDER_Y - WAIST, 0.0)), torso, "tilt", Vector3.BACK, 0.28, sgn * LIFT, 0.0)
	# Forearms and baskets go in after both arms, so the order of the parts is plain.
	for sgn2: float in [1.0, -1.0]:
		var arm_i: int = 1 if sgn2 > 0.0 else 2
		var fk: MeshKit = MeshKit.new()
		_forearm(fk, sgn2)
		fk.paint_color(0, U.metal(BRASS))
		fk.paint_color(1, U.metal(COPPER))
		var fore: int = ContentUtil.add_part(result, fk, Transform3D(Basis(Vector3.BACK, sgn2 * (REST + PI * 0.5)), Vector3(sgn2 * UPPER, 0.0, 0.0)), arm_i, "tilt", Vector3.BACK, 0.28, -sgn2 * LIFT, 0.0)
		var bk: MeshKit = MeshKit.new()
		var xfs: Array[Transform3D] = N.ring_seats(16, 2.1, 0.95, true, 0.2)
		_basket(bk, xfs)
		bk.transform_from(0, Transform3D(Basis.from_scale(Vector3.ONE * 1.33), Vector3.ZERO))
		for xi: int in xfs.size():
			xfs[xi] = Transform3D(xfs[xi].basis, xfs[xi].origin * 1.33)
		bk.paint_color(0, U.metal(BRASS))
		bk.paint_color(1, U.metal(COPPER))
		bk.paint_color(3, U.gloss(VERDI))
		var basket: int = ContentUtil.add_part(result, bk, Transform3D(Basis(Vector3.BACK, -sgn2 * PI * 0.5), Vector3(sgn2 * FORE, 0.0, 0.0)), fore, "spin", Vector3.UP, 0.7 * sgn2, 0.0, 0.0)
		N.add_seats(result, basket, xfs)
	# 7: the head nods.
	var hk: MeshKit = MeshKit.new()
	_head(hk)
	hk.paint_color(0, U.metal(BRASS))
	hk.paint_color(1, U.metal(COPPER))
	hk.paint_color(3, U.gloss(VERDI))
	var head: int = ContentUtil.add_part(result, hk, Transform3D(Basis.IDENTITY, Vector3(0.0, NECK_Y - WAIST, 0.2)), torso, "swing", Vector3.RIGHT, 0.12, 0.07, 0.0)
	result.parts[head]["idle"] = 0.8
	# 8: the needle of the belly gauge.
	var nk: MeshKit = MeshKit.new()
	_needle(nk)
	ContentUtil.add_part(result, nk, Transform3D(Basis.IDENTITY, Vector3(0.0, 12.6 - WAIST, 3.65)), torso, "swing", Vector3.BACK, 0.32, 1.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 0.8
	# 9 and 10: steam from the funnel.
	for k: int in 2:
		var sk: MeshKit = MeshKit.new()
		var col: Color = U.matte("#F4FAFF")
		U.ball(sk, Vector3.ZERO, 0.75 - 0.15 * float(k), col, 7, 4, Vector3(1.2, 0.85, 1.2))
		U.ball(sk, Vector3(0.5, -0.2, 0.2), 0.45, col, 7, 4)
		ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, Vector3(-1.4, 6.8 + 1.0 * float(k), -1.4)), head, "bob", Vector3.UP, 0.5 + 0.2 * float(k), 0.6, 0.45 * float(k))
	# 11: the key on his back.
	var kk: MeshKit = MeshKit.new()
	_key(kk)
	ContentUtil.add_part(result, kk, Transform3D(Basis.IDENTITY, Vector3(0.0, 14.4 - WAIST, -4.4)), torso, "spin", Vector3.BACK, 0.9, 0.0, 0.0)
	# 12: a gear turns under the glass of his head.
	var gk: MeshKit = MeshKit.new()
	N.cog(gk, Transform3D.IDENTITY, 0.8, 1.05, 8, 0.25, U.metal(COPPER), U.metal(BRASS))
	N.cog(gk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 0.5, 0.65, 6, 0.4, U.metal(BRASS), U.metal(COPPER), 0.2)
	ContentUtil.add_part(result, gk, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.9, 0.0)), head, "spin", Vector3.UP, -1.6, 0.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 0.8
	# 13: two pistons pump at the waist.
	var pk: MeshKit = MeshKit.new()
	_pistons(pk)
	ContentUtil.add_part(result, pk, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.8, 0.0)), -1, "bob", Vector3.UP, 0.5, 0.45, 0.0)
	# 14 and 15: the gears behind the chest glass.
	var cgk: MeshKit = MeshKit.new()
	N.cog(cgk, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.95, 1.25, 10, 0.22, U.metal(COPPER), U.metal(BRASS))
	ContentUtil.add_part(result, cgk, Transform3D(Basis.IDENTITY, Vector3(-0.55, 9.3, 4.15)), torso, "spin", Vector3.BACK, 0.5, 0.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 0.8
	var sgk: MeshKit = MeshKit.new()
	N.cog(sgk, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.4, 0.62, 6, 0.22, U.metal(BRASS), U.metal(COPPER), 0.3)
	ContentUtil.add_part(result, sgk, Transform3D(Basis.IDENTITY, Vector3(0.85, 8.9, 4.15)), torso, "spin", Vector3.BACK, -0.83, 0.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 0.8
	result.lights = [Vector3(0.0, 22.4, 4.5), Vector3(0.0, 12.6, 5.0), Vector3(-9.0, 2.5, 9.0), Vector3(9.0, 2.5, 9.0)]
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- the machine garden

static func _garden(kit: MeshKit) -> void:
	var iron: Color = U.matte(NAVY_IRON)
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	var verdi: Color = U.gloss(VERDI)
	N.tiers(kit, [13.2, 7.2] as Array[float], [0.6, 1.2] as Array[float], 28, [iron, U.tone(iron, 0.12)] as Array[Color])
	U.sectors(kit, 0.61, 7.4, 12.4, U.tone(iron, 0.08), U.tone(iron, 0.22), 24)
	U.annulus(kit, 0.62, 12.5, 12.9, brass, 28)
	U.annulus(kit, 1.21, 6.6, 7.0, brass, 28)
	U.sectors(kit, 1.21, 5.6, 6.5, U.tone(copper, -0.2), U.tone(copper, -0.4), 16)
	U.stairs(kit, Vector3(0.0, 0.6, 7.9), 0.0, 3.0, 2, 0.3, 0.6, iron, brass)
	_gear_wall(kit)
	N.rivets(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, 0.0)), 12.7, 28, 0.09, brass)
	# Pressure tanks along the front, with gauges and pipes up into the hip.
	for i2: int in 6:
		var a: float = PI * (0.28 + 0.44 * float(i2) / 5.0)
		if i2 == 2 or i2 == 3:
			continue
		var p: Vector3 = Vector3(cos(a) * 10.2, 0.6, sin(a) * 10.2)
		kit.cylinder(p, p + Vector3(0.0, 2.6, 0.0), 0.95, 0.95, 8, verdi, true, true)
		U.dome(kit, p + Vector3(0.0, 2.6, 0.0), 0.95, brass, 8, 3)
		U.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.5, 0.0)), 0.97, 0.08, brass, 8, 4)
		var gp: Vector3 = p + Vector3(cos(a) * 0.96, 1.5, sin(a) * 0.96)
		U.ball(kit, gp, 0.3, U.glass(U.WHITE), 6, 3, Vector3(1.0, 1.0, 0.4))
		U.ball(kit, p + Vector3(0.0, 3.5, 0.0), 0.2, U.glow(U.SUN) if i2 % 2 == 0 else U.glow(U.CORAL), 7, 4)
		var pipe_top: Vector3 = Vector3(cos(a) * 4.7, 5.2, sin(a) * 4.7)
		U.tube(kit, p + Vector3(0.0, 3.5, 0.0), p + Vector3(-cos(a) * 1.8, 5.0, -sin(a) * 1.8), 0.22, 0.22, copper, 6, false)
		U.tube(kit, p + Vector3(-cos(a) * 1.8, 5.0, -sin(a) * 1.8), pipe_top, 0.22, 0.22, copper, 6, false)
	# Steps, a booth and a sign at the front.
	U.stairs(kit, Vector3(0.0, 0.0, 14.0), 0.0, 2.6, 2, 0.3, 0.6, iron, brass)
	U.booth(kit, Vector3(9.6, 0.6, 8.8), -0.7, U.gloss(U.TEAL), U.metal(COPPER), U.gloss(U.WHITE), U.glass(U.SKY), U.glow(U.SUN))
	U.sign_board(kit, Vector3(-9.0, 0.6, 9.6), 0.0, 3.2, 0.85, U.matte(U.NAVY), brass, U.glow(U.SUN), iron)
	N.cog(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-9.0, 0.6 + 1.62, 9.75)), 0.34, 0.46, 8, 0.12, U.glow(U.SUN), U.glow(U.ORANGE))
	for sx: float in [-6.0, 6.0]:
		U.lamp(kit, Vector3(sx, 0.6, 12.2), 3.0, brass, U.glow(U.SUN))


# The hips: the lower body, held fast. A drum, bands of rivets and a belt of plates.
static func _hips(kit: MeshKit) -> void:
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	var verdi: Color = U.gloss(VERDI)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(5.4, 0.6), Vector2(5.2, 1.4), Vector2(4.5, 3.2), Vector2(4.2, 5.4), Vector2(4.4, WAIST - 0.4), Vector2(4.2, WAIST - 0.05)]), 14, brass, true, 0.0, PackedColorArray(), 40.0)
	for y: float in [1.2, 3.0, 5.0]:
		var r: float = 5.4 - 0.18 * y
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), r, 0.2, copper, 14, 4)
		N.rivets(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.14, 0.0)), r + 0.1, 10, 0.1, brass)
	# Panels of verdigris at the front and back.
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0 + 0.2
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.box(Transform3D(Basis(Vector3.UP, -a), dir * 4.5 + Vector3(0.0, 3.6, 0.0)), Vector3(0.14, 1.1, 0.75), verdi, 0.04)
	# A skirt of dark iron plates round the hips.
	for k2: int in 12:
		var a2: float = TAU * float(k2) / 12.0
		var d2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		kit.box(Transform3D(Basis(Vector3.UP, -a2), d2 * 5.25 + Vector3(0.0, 1.5, 0.0)), Vector3(0.22, 0.85, 0.7), U.metal(DARK), 0.05)
	# The furnace in the belly: a big warm window with a brass grille, front and back.
	for sz: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.9, sz * 4.45)), Vector3(1.6, 1.3, 0.1), U.glow(U.ORANGE), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.4, sz * 4.5)), Vector3(1.0, 0.5, 0.08), U.glow(U.SUN), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.3, sz * 4.4)), Vector3(1.9, 0.14, 0.2), brass, 0.03)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, sz * 4.4)), Vector3(1.9, 0.14, 0.2), brass, 0.03)
		for i: int in 7:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(-1.5 + 0.5 * float(i), 3.9, sz * 4.6)), Vector3(0.06, 1.4, 0.06), brass, 0.0)


# ---------------------------------------------------------------- moving parts

# The torso, built with the waist at the origin (it turns about it).
static func _torso(kit: MeshKit) -> void:
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	var verdi: Color = U.gloss(VERDI)
	var iron: Color = U.matte(NAVY_IRON)
	var y0: float = 0.0
	# The chest: a barrel, a little flatter front to back.
	var prof: PackedVector2Array = PackedVector2Array([Vector2(4.2, y0), Vector2(4.3, y0 + 1.5), Vector2(4.8, y0 + 4.0), Vector2(5.0, y0 + 7.0), Vector2(4.6, y0 + 10.0), Vector2(3.4, y0 + 11.6), Vector2(2.0, y0 + 12.4), Vector2(1.5, y0 + 13.4)])
	var sides: PackedColorArray = PackedColorArray([brass, brass, copper, brass])
	kit.lathe(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.8)), Vector3.ZERO), prof, 14, brass, true, 0.0, sides, 60.0)
	# Bands.
	for yy: float in [1.2, 5.4, 9.4]:
		var r: float = 4.4 + 0.1 * yy * (1.0 if yy < 6.0 else -0.5)
		U.torus(kit, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.8)), Vector3(0.0, yy, 0.0)), r, 0.18, copper, 16, 5)
	# The belly plate and gauge at the front, the back plate at the rear.
	for sz: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.6, sz * 3.8)), Vector3(2.6, 2.4, 0.14), copper, 0.05)
		N.rivets(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 5.6, sz * 3.9)), 2.9, 10, 0.08, brass)
	# The gauge: a gold ring, a glass face with ticks and a red zone.
	var g: Vector3 = Vector3(0.0, 5.6, 3.78)
	U.tube(kit, g, g + Vector3(0.0, 0.0, 0.2), 1.6, 1.6, brass, 12, true)
	U.tube(kit, g + Vector3(0.0, 0.0, 0.2), g + Vector3(0.0, 0.0, 0.3), 1.35, 1.35, U.matte(U.WARM), 12, true)
	for i: int in 5:
		var a: float = PI * (1.1 + 0.8 * float(i) / 4.0 + 0.0)
		var d: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var col: Color = U.matte(U.RED) if i >= 7 else U.matte(U.NAVY)
		kit.box(Transform3D(Basis(Vector3.BACK, a), g + Vector3(0.0, 0.0, 0.34) + d * 1.1), Vector3(0.14, 0.04, 0.03), col, 0.0)
	U.ball(kit, g + Vector3(0.0, 0.0, 0.42), 0.18, brass, 7, 4)
	# Shoulders: balls with gear rings, and the neck collar.
	for sx: float in [-1.0, 1.0]:
		var sp: Vector3 = Vector3(sx * SHOULDER_X, SHOULDER_Y - WAIST, 0.0)
		U.ball(kit, sp, 2.15, U.metal(DARK), 10, 6)
		N.cog(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), sp + Vector3(0.0, 0.0, 0.0)), 1.7, 2.15, 9, 0.3, copper, verdi)
		U.tube(kit, sp + Vector3(sx * 0.5, 1.9, 0.0), sp + Vector3(sx * 0.5, 3.2, 0.0), 0.34, 0.34, copper, 7, true)
		U.dome(kit, sp + Vector3(sx * 0.5, 3.2, 0.0), 0.5, brass, 8, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 13.2, 0.0)), 1.7, 0.4, copper, 14, 6)
	# A porthole in the chest: gears turn behind the glass, with a warm light.
	var wc: Vector3 = Vector3(0.0, 9.2, 0.0)
	kit.cylinder(wc + Vector3(0.0, 0.0, 2.6), wc + Vector3(0.0, 0.0, 4.0), 2.0, 2.0, 12, brass, true, false)
	kit.cylinder(wc + Vector3(0.0, 0.0, 3.98), wc + Vector3(0.0, 0.0, 4.02), 1.9, 1.9, 12, U.glow(U.ORANGE), true, false)
	kit.cylinder(wc + Vector3(0.0, 0.0, 4.4), wc + Vector3(0.0, 0.0, 4.46), 1.95, 1.95, 12, U.glass(U.SKY), true, false)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), wc + Vector3(0.0, 0.0, 4.45)), 2.0, 0.17, copper, 12, 4)
	N.rivets(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), wc + Vector3(0.0, 0.0, 4.5)), 2.2, 10, 0.1, brass)
	# Pipes round the chest from the waist to the shoulders.
	for sx2: float in [-1.0, 1.0]:
		var prev: Vector3 = Vector3(sx2 * 3.9, 1.5, 3.0)
		for i2: int in 3:
			var t: float = float(i2 + 1) / 3.0
			var p: Vector3 = Vector3(sx2 * (3.9 + 0.3 * sin(t * PI)), 1.5 + 9.5 * t, 3.0 - 1.0 * t)
			U.tube(kit, prev, p, 0.2, 0.2, verdi, 6, false)
			prev = p
	# Little lamps on the back of the shoulders.
	for sx3: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(sx3 * 3.0, 11.6, -2.6), 0.3, U.glow(U.SUN), 7, 4)
	# Steam vent pipes at the sides, capped.
	for sx4: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx4 * 4.9, 3.0, -1.0), Vector3(sx4 * 5.6, 3.0, -1.0), 0.42, 0.42, iron, 7, true)
		U.tube(kit, Vector3(sx4 * 5.6, 3.0, -1.0), Vector3(sx4 * 5.6, 4.6, -1.0), 0.28, 0.28, brass, 7, true)
		U.ball(kit, Vector3(sx4 * 5.6, 4.7, -1.0), 0.38, brass, 8, 5)


# An upper arm along +X (for sgn 1) or -X (for sgn -1) from the shoulder pivot.
static func _arm(kit: MeshKit, sgn: float) -> void:
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	var verdi: Color = U.gloss(VERDI)
	var dark: Color = U.metal(DARK)
	var a: Vector3 = Vector3(sgn * 1.4, 0.0, 0.0)
	var b: Vector3 = Vector3(sgn * (UPPER - 0.5), 0.0, 0.0)
	U.tube(kit, a, b, 1.7, 1.4, brass, 10, true)
	for t: float in [0.25, 0.5, 0.75]:
		var p: Vector3 = a.lerp(b, t)
		U.tube(kit, p - Vector3(sgn * 0.2, 0.0, 0.0), p + Vector3(sgn * 0.2, 0.0, 0.0), 1.9 - 0.3 * t, 1.9 - 0.3 * t, dark, 10, true)
		N.rivets(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), p + Vector3(sgn * 0.2, 0.0, 0.0)), 1.9 - 0.3 * t, 6, 0.1, brass)
	# Two pistons along the arm and a row of lamps on top.
	for z: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sgn * 1.9, -0.6, z * 1.75), Vector3(sgn * 5.4, -0.6, z * 1.75), 0.2, 0.2, verdi, 6, true)
		U.tube(kit, Vector3(sgn * 1.9, -0.6, z * 1.75), Vector3(sgn * 3.6, -0.6, z * 1.75), 0.36, 0.36, copper, 7, true)
	for i: int in 5:
		U.bulb(kit, Vector3(sgn * (2.3 + 0.75 * float(i)), 1.72 - 0.08 * float(i), 0.0), 0.13, U.glow(U.SUN) if i % 2 == 0 else U.glow(U.CORAL))
	for t4: float in [0.35, 0.62, 0.88]:
		U.torus(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), a.lerp(b, t4) + Vector3(sgn * 0.3, 0.0, 0.0)), 1.9 - 0.3 * t4, 0.07, U.glow(U.SUN), 12, 4)
	for i4: int in 2:
		U.bulb(kit, Vector3(sgn * (2.8 + 1.8 * float(i4)), -1.7, 0.0), 0.14, U.glow(U.MINT) if i4 % 2 == 0 else U.glow(U.CORAL))
	U.ball(kit, Vector3(sgn * UPPER, 0.0, 0.0), 1.5, dark, 8, 5)
	N.cog(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sgn * UPPER, 0.0, 1.3)), 1.0, 1.35, 8, 0.25, copper, brass)
	N.cog(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sgn * UPPER, 0.0, -1.3)), 1.0, 1.35, 8, 0.25, copper, brass)


# A forearm: along local +X for the left and -X for the right, ending in a hand.
static func _forearm(kit: MeshKit, sgn: float) -> void:
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	var dark: Color = U.metal(DARK)
	# The forearm frame is turned so that local +X (left) or local -X (right) points up.
	var a: Vector3 = Vector3(sgn * 0.6, 0.0, 0.0)
	var b: Vector3 = Vector3(sgn * (FORE - 0.5), 0.0, 0.0)
	U.tube(kit, a, b, 1.25, 1.0, copper, 9, true)
	U.tube(kit, Vector3(sgn * 1.2, 0.0, 0.0), Vector3(sgn * 1.6, 0.0, 0.0), 1.45, 1.45, dark, 10, true)
	U.tube(kit, Vector3(sgn * 2.7, 0.0, 0.0), Vector3(sgn * 3.0, 0.0, 0.0), 1.2, 1.2, brass, 10, true)
	U.torus(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sgn * 2.1, 0.0, 0.0)), 1.18, 0.07, U.glow(U.SUN), 12, 4)
	for i5: int in 2:
		U.bulb(kit, Vector3(sgn * (1.2 + 0.9 * float(i5)), 1.3 - 0.1 * float(i5), 0.0), 0.13, U.glow(U.CORAL))
	# A broad hand under the basket: a palm and six thick fingers spread beneath it, with the tips curling up.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(sgn * (FORE - 0.5), 0.0, 0.0)), Vector3(0.4, 1.6, 1.6), brass, 0.12)
	for k: int in 6:
		var f: float = TAU * float(k) / 6.0 + 0.3
		kit.box(Transform3D(Basis(Vector3.RIGHT, f), Vector3(sgn * (FORE - 0.5), cos(f) * 2.3, sin(f) * 2.3)), Vector3(0.28, 1.0, 0.45), brass, 0.1)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sgn * (FORE - 0.15), cos(f) * 3.4, sin(f) * 3.4)), Vector3(0.6, 0.42, 0.42), dark, 0.1)


# The basket in its own frame (up is +Y): a floor, a woven band, a column with a lamp and frame.
static func _basket(kit: MeshKit, xfs: Array[Transform3D]) -> void:
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	var verdi: Color = U.gloss(VERDI)
	var weave: PackedColorArray = PackedColorArray([U.matte("#C98A4B"), U.matte("#A86B34")])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.6, 0.0), Vector2(2.8, 0.25), Vector2(3.1, 0.7), Vector2(3.15, 1.3), Vector2(3.0, 1.35), Vector2(2.7, 0.3), Vector2(0.0, 0.3)]), 12, U.matte("#C98A4B"), false, 0.0, weave)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.32, 0.0)), 3.08, 0.12, brass, 12, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, 0.0)), 2.9, 0.1, copper, 12, 4)
	# The column with a lit top, and an umbrella frame over the riders' heads.
	U.tube(kit, Vector3(0.0, 0.3, 0.0), Vector3(0.0, 3.2, 0.0), 0.5, 0.35, verdi, 7, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.0)), 0.52, 0.1, brass, 10, 4)
	U.ball(kit, Vector3(0.0, 3.35, 0.0), 0.4, U.glow(U.SUN), 8, 5)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + 0.78
		var rim: Vector3 = Vector3(cos(a) * 2.8, 2.55, sin(a) * 2.8)
		U.tube(kit, Vector3(0.0, 3.1, 0.0), rim, 0.07, 0.07, brass, 4, false)
		U.tube(kit, rim, Vector3(cos(a) * 2.9, 0.4, sin(a) * 2.9), 0.08, 0.08, brass, 4, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.55, 0.0)), 2.8, 0.07, brass, 12, 4)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.55, 0.0)), 2.8, 8, 0.1, cols)
	N.draw_seats(kit, xfs, verdi, U.gloss(U.SUN), brass, 0.58)


# The head, built round its pivot at the base of the neck, looking along +Z.
static func _head(kit: MeshKit) -> void:
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	var verdi: Color = U.gloss(VERDI)
	var iron: Color = U.matte(NAVY_IRON)
	var c: Vector3 = Vector3(0.0, 2.2, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, c), Vector3(2.5, 2.1, 2.2), brass, 0.5, 1)
	U.tube(kit, Vector3(0.0, -0.4, 0.0), Vector3(0.0, 0.5, 0.0), 1.2, 1.3, copper, 10, true)
	# A brow ridge, riveted, with a frown.
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis(Vector3.BACK, sx * 0.22), c + Vector3(sx * 1.42, 1.5, 2.1)), Vector3(1.2, 0.24, 0.3), copper, 0.06)
		# The eye: a gold rim, a white ball, a bright iris and a dark pupil.
		var ep: Vector3 = c + Vector3(sx * 1.42, 0.3, 2.05)
		U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), ep + Vector3(0.0, 0.0, 0.2)), 1.08, 0.2, brass, 12, 4)
		U.ball(kit, ep + Vector3(0.0, 0.0, 0.1), 1.0, U.matte(U.WARM), 12, 7)
		U.ball(kit, ep + Vector3(0.0, 0.0, 0.62), 0.64, U.glow(U.SUN), 9, 5)
		U.ball(kit, ep + Vector3(0.0, 0.0, 0.95), 0.34, U.matte(U.NAVY), 6, 4)
		U.ball(kit, ep + Vector3(sx * 0.18, 0.26, 1.0), 0.12, U.matte(U.WHITE), 4, 3)
		# A cog for an ear.
		N.cog(kit, Transform3D(Basis(Vector3.BACK, -sx * PI * 0.5), c + Vector3(sx * 2.55, 0.0, -0.1)), 0.95, 1.25, 6, 0.3, copper, verdi)
	# A jaw: a broad plate with a chin, hanging under the face, with teeth above and below.
	kit.box(Transform3D(Basis.IDENTITY, c + Vector3(0.0, -2.45, 1.0)), Vector3(2.3, 0.45, 1.5), copper, 0.2)
	kit.box(Transform3D(Basis(Vector3.RIGHT, -0.3), c + Vector3(0.0, -2.75, 2.35)), Vector3(1.5, 0.4, 0.4), brass, 0.12)
	for t2: int in 7:
		kit.box(Transform3D(Basis.IDENTITY, c + Vector3(-1.5 + 0.5 * float(t2), -1.62, 2.3)), Vector3(0.19, 0.22, 0.1), U.matte(U.WARM), 0.0)
	for t3: int in 6:
		kit.box(Transform3D(Basis.IDENTITY, c + Vector3(-1.25 + 0.5 * float(t3), -1.98, 2.3)), Vector3(0.19, 0.2, 0.1), U.matte(U.WARM), 0.0)
	for sx3: float in [-1.0, 1.0]:
		kit.cylinder(c + Vector3(sx3 * 2.3, -1.9, 0.9), c + Vector3(sx3 * 2.6, -1.9, 0.9), 0.4, 0.4, 7, brass, true, true)
	# A funnel nose.
	kit.cylinder(c + Vector3(0.0, -0.1, 2.1), c + Vector3(0.0, -0.45, 3.1), 0.5, 0.28, 9, copper, true, true)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0.0, -0.45, 3.1)), 0.3, 0.07, brass, 10, 4)
	# The smile: a curve of small glowing lights over a dark grille.
	kit.box(Transform3D(Basis.IDENTITY, c + Vector3(0.0, -1.4, 2.12)), Vector3(1.7, 0.4, 0.06), iron, 0.0)
	for i: int in 5:
		var d: float = float(i) * 1.4 - 2.8
		U.bulb(kit, c + Vector3(d * 0.5, -1.0 - 0.3 + 0.06 * d * d * 0.5, 2.2), 0.13, U.glow(U.SUN))
	for i2: int in 3:
		kit.box(Transform3D(Basis.IDENTITY, c + Vector3(-1.25 + 0.5 * float(i2), -1.45, 2.17)), Vector3(0.05, 0.3, 0.04), brass, 0.0)
	# The glass dome with a gear under it, and two antennae with lit tips.
	U.dome(kit, c + Vector3(0.0, 2.1, 0.0), 1.6, U.glass(U.SKY), 12, 4, 0.9)
	U.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 2.1, 0.0)), 1.6, 0.14, brass, 12, 4)
	for sx2: float in [-1.0, 1.0]:
		U.tube(kit, c + Vector3(sx2 * 1.9, 2.0, 0.6), c + Vector3(sx2 * 2.3, 3.6, 0.6), 0.06, 0.05, brass, 4, false)
		U.ball(kit, c + Vector3(sx2 * 2.3, 3.7, 0.6), 0.18, U.glow(U.CORAL), 6, 4)
	# The funnel at the back and its flared rim.
	U.tube(kit, c + Vector3(-1.4, 1.8, -1.4), c + Vector3(-1.4, 4.0, -1.4), 0.55, 0.45, copper, 9, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(-1.4, 4.0, -1.4)), 0.55, 0.14, brass, 10, 5)
	

static func _needle(kit: MeshKit) -> void:
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)), Vector3(0.05, 0.7, 0.03), U.matte(U.RED), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.2, 0.0)), Vector3(0.09, 0.25, 0.03), U.matte(U.NAVY), 0.0)


# The winding key on his back: a stem and two big gold loops.
static func _key(kit: MeshKit) -> void:
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	kit.cylinder(Vector3(0.0, 0.0, 0.4), Vector3(0.0, 0.0, -1.6), 0.32, 0.32, 8, brass, true, true)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -1.6)), Vector3(0.6, 0.6, 0.18), copper, 0.04)
	for s: float in [-1.0, 1.0]:
		U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 1.4, 0.0, -1.7)), 0.8, 0.22, brass, 8, 4)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -1.7)), Vector3(1.2, 0.2, 0.2), brass, 0.04)
	U.ball(kit, Vector3(0.0, 0.0, -1.95), 0.3, U.glow(U.SUN), 5, 3)


# Two rods and pads at the waist, drawn in the part's frame (origin at y 1.8).
static func _pistons(kit: MeshKit) -> void:
	var brass: Color = U.metal(BRASS)
	var verdi: Color = U.gloss(VERDI)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(s * 4.5, 0.0, z * 2.0)
			kit.cylinder(p + Vector3(0.0, -0.9, 0.0), p + Vector3(0.0, 0.9, 0.0), 0.2, 0.2, 6, brass, true, true)
			kit.cylinder(p + Vector3(0.0, 0.5, 0.0), p + Vector3(0.0, 0.9, 0.0), 0.34, 0.34, 7, verdi, true, true)


# The wall of great gears behind the giant: a brick backdrop with three turning wheels set into it.
static func _gear_wall(kit: MeshKit) -> void:
	var brick: Color = U.matte("#8A4B3A")
	var brass: Color = U.metal(BRASS)
	var copper: Color = U.metal(COPPER)
	var dark: Color = U.metal(DARK)
	var verdi: Color = U.gloss(VERDI)
	for i: int in 9:
		var x: float = -8.0 + 2.0 * float(i)
		var h: float = 5.2 + 0.8 * sin(float(i) * 1.7)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.6 + h * 0.5, -12.7)), Vector3(0.98, h * 0.5, 0.6), brick if i % 2 == 0 else U.tone(brick, -0.12), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.2, -12.7)), Vector3(9.2, 0.22, 0.8), dark, 0.05)
	var xf0: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	N.cog(kit, Transform3D(xf0, Vector3(-4.2, 3.5, -11.9)), 2.5, 3.1, 14, 0.4, copper, brass)
	N.cog(kit, Transform3D(xf0, Vector3(5.0, 4.0, -11.9)), 2.6, 3.2, 14, 0.4, verdi, copper, 0.1)
	for sx: float in [-8.6, 8.6]:
		kit.cylinder(Vector3(sx, 0.6, -11.5), Vector3(sx, 8.8, -11.5), 0.6, 0.5, 8, dark, true, true)
		U.ball(kit, Vector3(sx, 9.1, -11.5), 0.4, U.glow(U.CORAL), 6, 4)
		U.ball(kit, Vector3(sx, 9.1, -11.5), 0.4, U.glow(U.SUN), 6, 3)
