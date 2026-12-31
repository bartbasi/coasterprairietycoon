# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Airship Swing, 5 by 5 tiles, 15 m. A verdigris mooring mast with a crown that
## rises up its shaft and turns. Six copper airships hang from the arms on
## chains. As the crown picks up speed they swing out, each with a gondola of
## four riders and a tail propeller that spins. 24 seats. Palette: copper,
## verdigris teal, cream and gold, with a bright stripe on every envelope.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const C: GDScript = preload("res://src/models/rides/new_util_c.gd")

const SHIPS: int = 6
const ARM_R: float = 6.2
const MAST_TOP: float = 8.6
const CROWN_Y: float = 1.5
const LIFT: float = 1.4
const SHIP_K: float = 1.35
const SHIP_V: Vector3 = Vector3(1.5, 1.35, 0.8)
const NOSE_OUT: float = 0.35
const STRIPES: Array[String] = [U.SKY, U.CORAL, U.MINT, U.SUN, U.PINK, U.VIOLET]


static func _copper() -> Color:
	return U.gloss(C.COPPER)


static func _pnt(k: MeshKit) -> void:
	C.paint(k, U.gloss(C.COPPER), U.gloss(U.WARM), U.metal(U.GOLD), U.gloss(U.TEAL))


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_plaza(kit)
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(0.78, 1.0, 0.78)), Vector3.ZERO))
	_mast(kit)
	_pnt(kit)
	# The inner mast slides up inside the outer one and carries the crown.
	var inner: MeshKit = MeshKit.new()
	U.tube(inner, Vector3(0.0, -3.4, 0.0), Vector3(0.0, 1.5, 0.0), 0.62, 0.62, U.metal(C.COPPER), 10, false)
	U.torus(inner, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.45, 0.0)), 0.7, 0.12, U.metal(U.GOLD), 10, 4)
	U.torus(inner, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.0, 0.0)), 0.66, 0.08, U.metal(U.GOLD), 10, 4)
	_pnt(inner)
	var lift_i: int = ContentUtil.add_part(result, inner, Transform3D(Basis.IDENTITY, Vector3(0.0, MAST_TOP, 0.0)), -1, "lift", Vector3.UP, 0.0, LIFT, 0.0)
	var crown: MeshKit = MeshKit.new()
	_crown(crown)
	_pnt(crown)
	var crown_i: int = ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, Vector3(0.0, CROWN_Y, 0.0)), lift_i, "spin", Vector3.UP, 0.62, 0.0, 0.0)
	for i: int in SHIPS:
		var a: float = TAU * float(i) / float(SHIPS) + PI / 6.0
		var fwd0: Vector3 = Vector3(sin(a), 0.0, -cos(a))
		var fwd: Vector3 = fwd0 * cos(NOSE_OUT) + Vector3(cos(a), 0.0, sin(a)) * sin(NOSE_OUT)
		var sk: MeshKit = MeshKit.new()
		_ship(sk, STRIPES[i])
		sk.transform_from(0, Transform3D(Basis.from_scale(SHIP_V), Vector3.ZERO))
		_pnt(sk)
		var pivot: Transform3D = Transform3D(ContentUtil.yaw_forward(fwd), Vector3(cos(a) * ARM_R, -0.35, sin(a) * ARM_R))
		var ship_i: int = ContentUtil.add_part(result, sk, pivot, crown_i, "tilt", Vector3(0.0, 0.0, 1.0), 0.0, 0.5, float(i % 2) * 0.1)
		for sx: float in [-0.5, 0.5]:
			for sz: float in [-0.5, 0.85]:
				ContentUtil.add_seat(result, ship_i, Transform3D(Basis.IDENTITY, Vector3(sx, -5.3, sz) * SHIP_V))
		var pk: MeshKit = MeshKit.new()
		_prop(pk)
		pk.transform_from(0, Transform3D(Basis.from_scale(SHIP_V), Vector3.ZERO))
		_pnt(pk)
		ContentUtil.set_idle(result, ContentUtil.add_part(result, pk, Transform3D(Basis.IDENTITY, Vector3(0.0, -3.0, 3.3) * SHIP_V), ship_i, "spin", Vector3(0.0, 0.0, 1.0), 12.0 if i % 2 == 0 else -12.0, 0.0, 0.0), 1)
	result.lights = [Vector3(0.0, 5.0, 0.0), Vector3(0.0, 11.0, 0.0), Vector3(6.0, 2.5, 6.0), Vector3(-6.0, 2.5, -6.0)]
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- the ground

static func _plaza(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	var wood: Color = U.matte("#4F5668")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.0, 0.0), Vector2(9.0, 0.16), Vector2(8.85, 0.26), Vector2(8.85, 0.4)]), 28, white, true)
	# A wooden dock deck of radial planks, a teal band and a copper rail.
	U.sectors(kit, 0.42, 0.0, 8.4, wood, U.tone(wood, 0.08), 36)
	for d: int in 12:
		var da: float = TAU * float(d) / 12.0
		for rr: float in [1.8, 3.8, 5.8, 7.4]:
			kit.box(Transform3D(Basis(Vector3.UP, -da), Vector3(cos(da) * rr, 0.43, sin(da) * rr)), Vector3(0.5, 0.01, 0.09), white, 0.0)
	U.annulus(kit, 0.43, 8.4, 8.85, U.gloss(U.TEAL), 28)
	U.annulus(kit, 0.44, 3.0, 3.12, U.metal(U.GOLD), 28)
	U.annulus(kit, 0.44, 6.0, 6.12, U.metal(U.GOLD), 28)
	U.railing_ring(kit, 0.42, 8.5, 0.85, 36, white, U.metal(C.COPPER), PI * 0.5, 0.3)
	var bc: Array[Color] = [U.glow(U.SUN), U.glow(U.SKY)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.0)), 9.02, 24, 0.1, bc)
	U.stairs(kit, Vector3(0.0, 0.0, 9.6), 0.0, 3.0, 2, 0.21, 0.55, U.gloss(U.TEAL), white)
	U.booth(kit, Vector3(5.6, 0.42, 5.6), -PI * 0.25, U.gloss(U.TEAL), U.metal(C.COPPER), white, U.glass(U.SKY), U.glow(U.SUN))
	# Clouds drift round the dock: clusters of soft white puffs.
	for k: int in 12:
		var a: float = TAU * (float(k) + 0.4) / 12.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.35:
			continue
		var c0: Vector3 = Vector3(cos(a) * 9.3, 0.5, sin(a) * 9.3)
		U.ball(kit, c0, 0.95, white, 7, 4)
		U.ball(kit, c0 + Vector3(cos(a + 1.57) * 0.9, -0.15, sin(a + 1.57) * 0.9), 0.7, white, 6, 4)
	# A mooring mast: a steel tower with a cradle, a red light on top.
	var mm: Vector3 = Vector3(-6.4, 0.42, -5.8)
	var steel: Color = U.metal("#9AA8BA")
	for k4: int in 3:
		var a4: float = TAU * float(k4) / 3.0
		U.tube(kit, mm + Vector3(cos(a4) * 0.5, 0.0, sin(a4) * 0.5), mm + Vector3(cos(a4) * 0.15, 4.2, sin(a4) * 0.15), 0.07, 0.05, steel, 4, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, mm + Vector3(0.0, 1.8, 0.0)), 0.34, 0.04, steel, 8, 3)
	U.torus(kit, Transform3D(Basis.IDENTITY, mm + Vector3(0.0, 3.2, 0.0)), 0.22, 0.04, steel, 8, 3)
	U.ball(kit, mm + Vector3(0.0, 4.35, 0.0), 0.2, U.glow(U.RED), 6, 4)
	U.ball(kit, mm + Vector3(0.0, 4.9, 0.0), 0.0001 + 0.14, U.glow(U.SUN), 5, 3)
	# A few barrels and a coil of rope.
	for p: Vector3 in [Vector3(-6.0, 0.42, 6.0), Vector3(-6.7, 0.42, 5.2), Vector3(-5.2, 0.42, 6.7)]:
		kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0.36, 0.0), Vector2(0.45, 0.4), Vector2(0.36, 0.8)]), 8, U.matte(C.BROWN_DARK), true)
		U.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.25, 0.0)), 0.43, 0.04, U.metal(U.GOLD), 8, 3)
		U.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.58, 0.0)), 0.43, 0.04, U.metal(U.GOLD), 8, 3)
	# A moored toy airship on a post by the steps, waving a flag.
	var post: Vector3 = Vector3(-4.2, 0.42, 8.2)
	U.tube(kit, post, post + Vector3(0.0, 2.2, 0.0), 0.07, 0.07, U.metal(U.WARM), 5, true)
	U.ball(kit, post + Vector3(0.0, 2.25, 0.0), 0.13, U.metal(U.GOLD), 6, 4)
	var env: Vector3 = post + Vector3(0.0, 2.9, 0.0)
	C.ell(kit, env, 0.5, 0.5, 1.15, U.gloss(U.CORAL), 10, 6)
	kit.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), env + Vector3(0.0, 0.0, 0.0)), PackedVector2Array([Vector2(0.5, -0.2), Vector2(0.5, 0.2)]), 10, U.metal(U.GOLD), false)
	C.tri2(kit, env + Vector3(0.0, 0.2, 0.9), env + Vector3(0.0, 0.2, 1.4), env + Vector3(0.0, 0.8, 1.3), U.gloss(U.WARM))
	C.tri2(kit, env + Vector3(0.0, -0.2, 0.9), env + Vector3(0.0, -0.2, 1.4), env + Vector3(0.0, -0.8, 1.3), U.gloss(U.WARM))
	kit.box(Transform3D(Basis.IDENTITY, env + Vector3(0.0, -0.62, 0.0)), Vector3(0.2, 0.12, 0.35), _copper(), 0.0)
	U.tube(kit, env + Vector3(0.0, -0.5, 0.0), post + Vector3(0.0, 2.3, 0.0), 0.03, 0.03, U.metal(U.WARM), 4, false)
	# A wind sock by the booth.
	var sock: Vector3 = Vector3(6.2, 0.42, 6.0)
	U.tube(kit, sock, sock + Vector3(0.0, 3.0, 0.0), 0.06, 0.05, U.metal(U.WARM), 5, true)
	var cols: Array[Color] = [U.gloss(U.RED), U.gloss(U.WHITE)]
	for k: int in 4:
		var c0: Vector3 = sock + Vector3(0.12 * float(k), 3.0 - 0.02 * float(k), 0.0)
		U.tube(kit, c0, c0 + Vector3(0.12, -0.02, 0.0), 0.2 - 0.03 * float(k), 0.17 - 0.03 * float(k), cols[k % 2], 6, false)


## The outer mast: a tapering verdigris shaft with gold bands, portholes and a
## gallery ring with a gull on the rail.
static func _mast(kit: MeshKit) -> void:
	var teal: Color = U.gloss(U.TEAL)
	var gold: Color = U.metal(U.GOLD)
	var r0: float = 1.7
	var r1: float = 0.95
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.2, 0.0), Vector2(2.2, 0.55), Vector2(r0, 0.7)]), 14, U.gloss(U.WARM), true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r0, 0.42), Vector2(r1, MAST_TOP)]), 14, teal, true, 0.0, PackedColorArray([teal, U.tone(teal, 0.12)]))
	for y: float in [1.3, 3.4, 5.6, 8.0]:
		var r: float = lerpf(r0, r1, (y - 0.42) / (MAST_TOP - 0.42))
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), r + 0.04, 0.1, gold, 14, 4)
	# A cap on the outer shaft.
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, MAST_TOP, 0.0)), r1 + 0.1, 0.16, gold, 14, 4)
	# Gallery ring, with a railing and four lamps.
	var gy: float = 4.6
	var gr: float = lerpf(r0, r1, (gy - 0.42) / (MAST_TOP - 0.42))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, gy, 0.0)), PackedVector2Array([Vector2(gr, 0.0), Vector2(2.5, 0.1), Vector2(2.5, 0.3), Vector2(gr, 0.3)]), 14, U.gloss(U.WARM), false)
	U.railing_ring(kit, gy + 0.3, 2.35, 0.7, 14, U.gloss(U.WHITE), U.metal(C.COPPER))
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		U.lamp(kit, Vector3(cos(a) * 2.3, gy + 0.3, sin(a) * 2.3), 1.1, U.metal(U.GOLD), U.glow(U.SUN))
	# Portholes on four sides at two heights.
	for row: float in [2.4, 7.0]:
		var rr: float = lerpf(r0, r1, (row - 0.42) / (MAST_TOP - 0.42))
		for q: int in 4:
			var yaw: Basis = Basis(Vector3.UP, TAU * float(q) / 4.0)
			var xf: Transform3D = Transform3D(yaw * Basis(Vector3.RIGHT, PI * 0.5), yaw * Vector3(0.0, row, rr - 0.0))
			kit.lathe(xf, PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.4, 0.1)]), 8, U.glow(U.SUN), false)
			kit.lathe(xf, PackedVector2Array([Vector2(0.4, 0.1), Vector2(0.5, 0.06), Vector2(0.5, 0.0)]), 8, gold, false)
	# A gull on the gallery rail.
	var g: Vector3 = Vector3(2.0, gy + 1.0, 1.2)
	C.ell(kit, g + Vector3(0.0, 0.2, 0.0), 0.2, 0.18, 0.34, U.gloss(U.WHITE), 8, 5)
	U.ball(kit, g + Vector3(0.0, 0.46, -0.28), 0.12, U.gloss(U.WHITE), 7, 4)
	C.tri2(kit, g + Vector3(0.0, 0.44, -0.38), g + Vector3(0.0, 0.4, -0.38), g + Vector3(0.0, 0.42, -0.58), U.gloss(U.ORANGE))
	for s: float in [-1.0, 1.0]:
		C.tri2(kit, g + Vector3(s * 0.15, 0.3, 0.05), g + Vector3(s * 0.15, 0.3, -0.2), g + Vector3(s * 0.35, 0.15, 0.2), U.gloss(U.SKY))
	U.ball(kit, g + Vector3(0.0, 0.5, -0.31), 0.03, U.matte(U.NAVY), 4, 3)


# ---------------------------------------------------------------- the crown

static func _crown(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	var teal: Color = U.gloss(U.TEAL)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.55, -0.55), Vector2(1.55, 0.2), Vector2(1.15, 0.9), Vector2(0.55, 1.5), Vector2(0.2, 1.8)]), 12, _copper(), true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), 1.58, 0.14, gold, 12, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.0)), 1.56, 0.1, gold, 12, 4)
	U.tube(kit, Vector3(0.0, 1.7, 0.0), Vector3(0.0, 3.2, 0.0), 0.1, 0.06, U.metal(U.WARM), 6, true)
	U.ball(kit, Vector3(0.0, 3.25, 0.0), 0.2, gold, 8, 5)
	U.pennant(kit, Vector3(0.0, 3.0, 0.0), Vector3(1.0, 0.0, 0.0), 1.6, U.gloss(U.RED))
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.SKY)]
	for i: int in SHIPS:
		var a: float = TAU * float(i) / float(SHIPS) + PI / 6.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var tip: Vector3 = d * ARM_R + Vector3(0.0, -0.35, 0.0)
		U.tube(kit, d * 1.4 + Vector3(0.0, -0.1, 0.0), tip, 0.22, 0.17, teal, 8, true)
		U.tube(kit, d * 1.4 + Vector3(0.0, -0.1, 0.0), d * 3.0 + Vector3(0.0, -0.22, 0.0), 0.25, 0.22, U.tone(teal, 0.2), 8, false)
		U.ball(kit, tip + Vector3(0.0, 0.05, 0.0), 0.3, gold, 8, 5)
		U.cable(kit, Vector3(0.0, 2.9, 0.0), tip + Vector3(0.0, 0.3, 0.0), 0.12, U.metal(U.WARM), 5, 0.04)
		for k: int in 2:
			U.bulb(kit, d * (2.6 + 1.6 * float(k)) + Vector3(0.0, -0.5, 0.0), 0.09, cols[(i + k) % 2])
		# A band of bunting to the next arm.
		var a2: float = TAU * float((i + 1) % SHIPS) / float(SHIPS) + PI / 6.0
		var tip2: Vector3 = Vector3(cos(a2), 0.0, sin(a2)) * ARM_R + Vector3(0.0, 0.0, 0.0)
		var flag: Array[Color] = [U.gloss(STRIPES[i]), U.gloss(U.WHITE), U.gloss(STRIPES[(i + 1) % SHIPS])]
		U.bunting(kit, tip + Vector3(0.0, 0.1, 0.0) + (tip2 - tip) * 0.1, tip + Vector3(0.0, 0.1, 0.0) + (tip2 - tip) * 0.9, 0.5, 5, 0.45, flag, U.matte(U.WARM))


# ---------------------------------------------------------------- an airship

## One airship, hanging from its origin. Nose to -Z, tail to +Z.
static func _ship(kit: MeshKit, stripe: String) -> void:
	var cop: Color = _copper()
	var acc: Color = U.glow(stripe)
	var gold: Color = U.metal(U.GOLD)
	var cy: float = -3.0
	var half: float = 2.85
	# Envelope: a lathe laid along Z, gores in two colors.
	var prof: PackedVector2Array = PackedVector2Array()
	var n: int = 7
	for j: int in n + 1:
		var y: float = -half + 2.0 * half * float(j) / float(n)
		prof.append(Vector2(1.05 * sqrt(maxf(0.0, 1.0 - pow(y / (half + 0.05), 2.0))), y))
	var lay: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	kit.lathe(Transform3D(lay, Vector3(0.0, cy, 0.0)), prof, 8, cop, true, 0.0, PackedColorArray([cop, acc]))
	for y2: float in [-1.5, 0.0, 1.5]:
		var rr: float = 1.05 * sqrt(maxf(0.0, 1.0 - pow(y2 / (half + 0.05), 2.0)))
		kit.lathe(Transform3D(lay, Vector3(0.0, cy, 0.0)), PackedVector2Array([Vector2(rr + 0.03, y2 - 0.1), Vector2(rr + 0.03, y2 + 0.1)]), 8, gold, false)
	U.ball(kit, Vector3(0.0, cy, -half - 0.02), 0.14, gold, 6, 4)
	# Four tail fins.
	var fin_cols: Array[Color] = [acc, U.gloss(U.WARM)]
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		var d: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var root0: Vector3 = Vector3(0.0, cy, 1.3) + d * 0.7
		var root1: Vector3 = Vector3(0.0, cy, 2.55) + d * 0.35
		var tip: Vector3 = Vector3(0.0, cy, 2.95) + d * 1.5
		C.tri2(kit, root0, root1, tip, fin_cols[k % 2])
		C.tri2(kit, root0, tip, Vector3(0.0, cy, 2.1) + d * 1.5, fin_cols[k % 2])
	# Chains from the arm to the envelope.
	for z: float in [-1.5, 1.5]:
		U.tube(kit, Vector3.ZERO, Vector3(0.0, cy + 1.0, z), 0.05, 0.05, U.metal(U.WARM), 4, false)
		U.ball(kit, Vector3(0.0, cy + 1.02, z), 0.1, gold, 5, 3)
	U.ball(kit, Vector3.ZERO, 0.17, gold, 6, 4)
	# The gondola: an open basket with a rim, four seats, a lamp at the nose.
	var gy: float = -5.8
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, gy, 0.2)), Vector3(0.95, 0.38, 1.7), cop, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, gy + 0.4, 0.2)), Vector3(1.02, 0.05, 1.77), gold, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, gy - 0.1, -1.6)), Vector3(0.45, 0.28, 0.25), acc, 0.05)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, gy + 0.2, 0.2)), Vector3(0.9, 0.05, 1.65), U.gloss(U.WARM), 0.0)
	for sx: float in [-0.9, 0.9]:
		for sz: float in [-1.35, 1.7]:
			U.tube(kit, Vector3(sx, gy + 0.3, sz), Vector3(sx * 0.6, cy - 1.0, sz * 0.7), 0.05, 0.05, U.metal(U.WARM), 4, false)
	for sx2: float in [-0.5, 0.5]:
		for sz2: float in [-0.5, 0.85]:
			U.seat(kit, Transform3D(Basis.IDENTITY, Vector3(sx2, -5.3, sz2)), U.gloss(U.WARM) if sz2 < 0.0 else acc, gold, 0.8)
	U.ball(kit, Vector3(0.0, gy - 0.05, -1.95), 0.15, U.glow(U.SUN), 6, 4)
	# Tail mount for the propeller.
	U.tube(kit, Vector3(0.0, cy, 2.75), Vector3(0.0, cy, 3.2), 0.18, 0.1, gold, 6, true)


## The pusher propeller, at its hub.
static func _prop(kit: MeshKit) -> void:
	var col: Color = U.gloss(U.WARM)
	U.ball(kit, Vector3.ZERO, 0.17, U.metal(U.GOLD), 6, 4)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		var d: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var s: Vector3 = Vector3(-d.y, d.x, 0.0)
		C.tri2(kit, d * 0.12 + s * 0.14, d * 0.12 - s * 0.14, d * 1.05, col)
		U.ball(kit, d * 1.05, 0.07, U.gloss(U.RED), 4, 3)
