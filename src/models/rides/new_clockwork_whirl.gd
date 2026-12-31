# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Clockwork Whirl, 4 by 4 tiles, 10 m. One big brass gear with eight riders
## turns round a clock tower and drives four small gears with four riders each.
## The teeth mesh: the small gears turn the other way at exactly 24 over 14 of
## the big one's speed. The tower has a clock face on every side, minute hands
## that run, and a cuckoo house on top that turns while its bird pops out and
## in. A boiler puffs steam by the rear steps. 24 seats. Palette: brass,
## copper, verdigris teal and cream.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const C: GDScript = preload("res://src/models/rides/new_util_c.gd")

const HALF: float = 8.0
const GEAR_Y: float = 0.9
const GEAR_T: float = 0.8
const BIG_R: float = 3.6
const BIG_N: int = 24
const SMALL_R: float = 2.1
const SMALL_N: int = 14
const CENTER_DIST: float = 5.7
const BIG_SPEED: float = 0.34
const FACE_Y: float = 5.75
const CUBE: float = 1.45
const ROOF_Y: float = 7.2
const TW_XZ: float = 1.2
const TW_Y: float = 1.45
const FACE_W: float = 0.42 + (FACE_Y - 0.42) * TW_Y
const ROOF_W: float = 0.42 * (1.0 - TW_Y) + ROOF_Y * TW_Y


static func _pnt(k: MeshKit) -> void:
	C.paint(k, U.metal(C.COPPER), U.gloss(U.TEAL), U.metal(U.GOLD), U.gloss(U.WHITE))


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_base(kit)
	var t0: int = kit.size()
	_tower(kit)
	kit.transform_from(t0, Transform3D(Basis.from_scale(Vector3(TW_XZ, TW_Y, TW_XZ)), Vector3(0.0, 0.42 * (1.0 - TW_Y), 0.0)))
	_boiler(kit)
	_pnt(kit)
	# The big gear and its eight riders.
	var big: MeshKit = MeshKit.new()
	_gear_top(big, BIG_R, BIG_N, 0.0, U.metal("#7E93AA"), U.metal(U.GOLD), true)
	_pnt(big)
	var big_i: int = ContentUtil.add_part(result, big, Transform3D(Basis.IDENTITY, Vector3(0.0, GEAR_Y, 0.0)), -1, "spin", Vector3.UP, BIG_SPEED, 0.0, 0.0)
	for k: int in 8:
		var a: float = TAU * (float(k) + 0.5) / 8.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		ContentUtil.add_seat(result, big_i, Transform3D(ContentUtil.yaw_forward(out), out * 2.7 + Vector3(0.0, GEAR_T + 0.22, 0.0)))
	# Four small gears, each turning the other way, meshed tooth for tooth.
	for q: int in 4:
		var phi: float = PI * 0.25 + PI * 0.5 * float(q)
		var phase: float = fposmod(phi + PI - PI / float(SMALL_N), TAU / float(SMALL_N))
		var sg: MeshKit = MeshKit.new()
		_gear_top(sg, SMALL_R, SMALL_N, phase, U.metal(C.COPPER) if q % 2 == 0 else U.metal("#7E93AA"), U.metal("#5B6B7E") if q % 2 == 0 else U.metal(U.GOLD), false)
		_pnt(sg)
		var at: Vector3 = Vector3(cos(phi) * CENTER_DIST, GEAR_Y, sin(phi) * CENTER_DIST)
		var si: int = ContentUtil.add_part(result, sg, Transform3D(Basis.IDENTITY, at), -1, "spin", Vector3.UP, -BIG_SPEED * float(BIG_N) / float(SMALL_N), 0.0, 0.0)
		for k2: int in 4:
			var a2: float = TAU * (float(k2) + 0.5) / 4.0 + phi
			var out2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
			ContentUtil.add_seat(result, si, Transform3D(ContentUtil.yaw_forward(out2), out2 * 1.2 + Vector3(0.0, GEAR_T + 0.22, 0.0)))
	# Minute hands on the four faces.
	for f: int in 4:
		var yaw: Basis = Basis(Vector3.UP, PI * 0.5 * float(f))
		var hk: MeshKit = MeshKit.new()
		var hand: Color = U.matte(U.NAVY)
		hk.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0)), Vector3(0.05, 0.5, 0.025), hand, 0.0)
		hk.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.2, 0.0)), Vector3(0.09, 0.2, 0.025), hand, 0.0)
		U.ball(hk, Vector3(0.0, 0.0, 0.02), 0.1, U.gloss(U.RED), 6, 4)
		_pnt(hk)
		ContentUtil.set_idle(result, ContentUtil.add_part(result, hk, Transform3D(yaw.scaled(Vector3(1.4, 1.4, 1.0)), yaw * Vector3(0.0, FACE_W, CUBE * TW_XZ + 0.12)), -1, "spin", Vector3(0.0, 0.0, 1.0), -1.1 - 0.0 * float(f), 0.0, 0.0), 1)
	# The cuckoo house turns, the bird slides out of its door.
	var hs: MeshKit = MeshKit.new()
	_cuckoo(hs)
	_pnt(hs)
	var house_i: int = ContentUtil.add_part(result, hs, Transform3D(Basis.IDENTITY, Vector3(0.0, ROOF_W + 1.2, 0.0)), -1, "spin", Vector3.UP, 0.3, 0.0, 0.0)
	var bk: MeshKit = MeshKit.new()
	_bird(bk)
	_pnt(bk)
	ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.35)), house_i, "slide", Vector3(0.0, 0.0, 1.0), 0.6, 0.5, 0.25)
	# Steam puffs over the boiler stack.
	for p: int in 2:
		var pk: MeshKit = MeshKit.new()
		U.ball(pk, Vector3.ZERO, 0.42 + 0.14 * float(p), U.gloss(U.WHITE), 8, 5)
		U.ball(pk, Vector3(0.3, 0.2, 0.1), 0.26, U.gloss(U.WHITE), 7, 4)
		ContentUtil.set_idle(result, ContentUtil.add_part(result, pk, Transform3D(Basis.IDENTITY, Vector3(-2.1 + 0.2 * float(p), 4.4 + 0.5 * float(p), -6.6)), -1, "bob", Vector3.UP, 0.5 + 0.2 * float(p), 0.5, 0.5 * float(p)), 1)
	result.lights = [Vector3(0.0, 5.75, 0.0), Vector3(4.0, 2.5, 4.0), Vector3(-4.0, 2.5, -4.0), Vector3(0.0, 9.0, 0.0)]
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- gears

## The gear with its deck, rivets and (for the big one) a rim of bulbs. Origin
## at the bottom of the gear, on its axis.
static func _gear_top(kit: MeshKit, r: float, n: int, phase: float, body: Color, tooth: Color, big: bool) -> void:
	C.gear(kit, r, n, GEAR_T, body, tooth, phase)
	var teal: Color = U.gloss(U.TEAL)
	var cream: Color = U.gloss(U.WARM)
	var inner: float = 1.25 if big else 0.5
	U.sectors(kit, GEAR_T + 0.01, inner, r - 0.3, teal, U.tone(teal, 0.28), n if big else 12, phase)
	U.annulus(kit, GEAR_T + 0.02, r - 0.45, r - 0.3, cream, 20)
	U.annulus(kit, GEAR_T + 0.02, r - 0.3, r - 0.14, U.metal(U.GOLD), 20)
	var rivets: int = 12 if big else 8
	for k: int in rivets:
		var a: float = TAU * float(k) / float(rivets) + phase
		U.ball(kit, Vector3(cos(a), 0.0, sin(a)) * (r - 0.62) + Vector3(0.0, GEAR_T + 0.04, 0.0), 0.1, U.metal(U.WARM), 5, 3)
	if not big:
		U.dome(kit, Vector3(0.0, GEAR_T, 0.0), 0.5, U.metal(U.GOLD), 10, 4, 0.8)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, GEAR_T + 0.8, 0.0)), 0.8, 0.05, U.metal(U.GOLD), 12, 4)
		for k2: int in 4:
			var a2: float = TAU * float(k2) / 4.0 + phase
			U.tube(kit, Vector3(cos(a2) * 0.8, GEAR_T, sin(a2) * 0.8), Vector3(cos(a2) * 0.8, GEAR_T + 0.8, sin(a2) * 0.8), 0.045, 0.045, U.metal(U.GOLD), 4, false)
	var seat_cols: Array[Color] = [teal, cream]
	var seat_n: int = 8 if big else 4
	var seat_r: float = 2.7 if big else 1.2
	for k3: int in seat_n:
		var a3: float = TAU * (float(k3) + 0.5) / float(seat_n) + (0.0 if big else 0.0)
		if not big:
			a3 = TAU * (float(k3) + 0.5) / 4.0
		var out: Vector3 = Vector3(cos(a3), 0.0, sin(a3))
		U.seat(kit, Transform3D(ContentUtil.yaw_forward(out), out * seat_r + Vector3(0.0, GEAR_T + 0.22, 0.0)), seat_cols[k3 % 2], U.metal(U.GOLD), 0.6)


# ---------------------------------------------------------------- ground

static func _base(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	kit.block(Vector3(-HALF, 0.0, -HALF), Vector3(HALF, 0.22, HALF), white, 0.08, 1)
	kit.block(Vector3(-HALF + 0.12, 0.22, -HALF + 0.12), Vector3(HALF - 0.12, 0.42, HALF - 0.12), U.gloss(C.STONE_DARK))
	for i0: int in 8:
		for j0: int in 8:
			if (i0 + j0) % 2 == 0:
				kit.block(Vector3(-HALF + 0.4 + float(i0) * 1.9, 0.42, -HALF + 0.4 + float(j0) * 1.9), Vector3(-HALF + 2.3 + float(i0) * 1.9, 0.43, -HALF + 2.3 + float(j0) * 1.9), U.gloss(C.STONE), 0.0)
	# Brass rings on the floor under every gear, a cream checker round the edge.
	var gold: Color = U.metal(U.GOLD)
	U.annulus(kit, 0.43, BIG_R + 0.35, BIG_R + 0.5, gold, 24)
	for q: int in 4:
		var phi: float = PI * 0.25 + PI * 0.5 * float(q)
		var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(cos(phi) * CENTER_DIST, 0.0, sin(phi) * CENTER_DIST))
		U.annulus(kit, 0.43, SMALL_R + 0.35, SMALL_R + 0.5, gold, 16, xf)
		# A drum under each small gear.
		kit.lathe(xf, PackedVector2Array([Vector2(0.9, 0.42), Vector2(0.9, GEAR_Y)]), 10, U.metal(C.COPPER), false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.9, 0.42), Vector2(1.9, GEAR_Y + 0.1)]), 12, U.metal(C.COPPER), false)
	var bc: Array[Color] = [U.glow(U.SUN), U.glow(U.SKY)]
	for z2: float in [-HALF - 0.02, HALF + 0.02]:
		U.bulb_row(kit, Vector3(-HALF + 0.4, 0.14, z2), Vector3(HALF - 0.4, 0.14, z2), 9, 0.08, bc)
	for x2: float in [-HALF - 0.02, HALF + 0.02]:
		U.bulb_row(kit, Vector3(x2, 0.14, -HALF + 0.4), Vector3(x2, 0.14, HALF - 0.4), 9, 0.08, bc)
	# Steps at the front, lamps, a booth.
	U.stairs(kit, Vector3(0.0, 0.0, HALF + 1.1), 0.0, 2.6, 2, 0.21, 0.55, U.gloss(U.TEAL), white)
	for sx: float in [-1.8, 1.8]:
		U.lamp(kit, Vector3(sx, 0.42, HALF - 0.6), 2.0, gold, U.glow(U.SUN))
	U.booth(kit, Vector3(HALF - 1.2, 0.42, HALF - 1.2), PI * 0.25 * -1.0 + PI * 0.0, U.gloss(U.TEAL), U.metal(C.COPPER), white, U.glass(U.SKY), U.glow(U.SUN))
	# Two big cogs stand half sunk in the floor at the sides, like sculptures.
	for s: float in [-1.0, 1.0]:
		var start: int = kit.size()
		C.gear(kit, 1.5, 12, 0.5, U.metal("#5B6B7E"), U.metal(C.COPPER_DARK), 0.0)
		kit.transform_from(start, Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, 0.0), Vector3(s * (HALF - 0.7) + s * 0.25, 1.85, 0.0)))
		U.tube(kit, Vector3(s * (HALF - 0.7), 1.85, 0.0), Vector3(s * (HALF - 1.3), 1.85, 0.0), 0.2, 0.2, gold, 8, true)


# ---------------------------------------------------------------- tower

static func _tower(kit: MeshKit) -> void:
	var cream: Color = U.gloss(U.WARM)
	var teal: Color = U.gloss(U.TEAL)
	var gold: Color = U.metal(U.GOLD)
	var cop: Color = U.metal(C.COPPER)
	# Shaft up through the big gear: cream with teal bands and arched windows.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.55, 0.42), Vector2(1.55, 4.3)]), 16, cream, true)
	for y: float in [1.9, 3.0, 4.2]:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), 1.57, 0.1, teal if y < 4.0 else gold, 16, 4)
	for q: int in 4:
		var yaw: Basis = Basis(Vector3.UP, PI * 0.5 * float(q) + PI * 0.25)
		kit.box(Transform3D(yaw, yaw * Vector3(0.0, 3.6, 1.56)), Vector3(0.22, 0.34, 0.05), U.glow(U.SUN), 0.0)
		kit.box(Transform3D(yaw, yaw * Vector3(0.0, 3.6, 1.55)), Vector3(0.3, 0.42, 0.03), gold, 0.0)
	# The clock cube: teal, gold edged, a face on each side.
	kit.block(Vector3(-CUBE, 4.3, -CUBE), Vector3(CUBE, 7.2, CUBE), teal, 0.1, 1)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			U.tube(kit, Vector3(sx * CUBE, 4.3, sz * CUBE), Vector3(sx * CUBE, 7.2, sz * CUBE), 0.1, 0.1, gold, 5, true)
	for f: int in 4:
		var yaw2: Basis = Basis(Vector3.UP, PI * 0.5 * float(f))
		var face: Vector3 = yaw2 * Vector3(0.0, FACE_Y, CUBE + 0.04)
		var fx: Transform3D = Transform3D(yaw2 * Basis(Vector3.RIGHT, PI * 0.5), face)
		kit.lathe(fx, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.08, 0.0)]), 16, U.glow(U.WARM), false)
		kit.lathe(fx, PackedVector2Array([Vector2(1.08, 0.0), Vector2(0.0, 0.0)]), 16, U.glow(U.WARM), false)
		U.torus(kit, Transform3D(fx.basis, face), 1.12, 0.09, gold, 16, 4)
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0
			var big: bool = k % 2 == 0
			kit.box(Transform3D(yaw2 * Basis(Vector3.BACK, a), yaw2 * Vector3(sin(a) * 0.88, FACE_Y + cos(a) * 0.88, CUBE + 0.08)), Vector3(0.05 if big else 0.03, 0.12 if big else 0.07, 0.02), U.matte(U.NAVY), 0.0)
		# The hour hand stands at a different hour on each face.
		var ha: float = PI * 0.5 * float(f) + 0.5
		kit.box(Transform3D(yaw2 * Basis(Vector3.BACK, ha), yaw2 * Vector3(-sin(ha) * 0.3, FACE_Y + cos(ha) * 0.3, CUBE + 0.09)), Vector3(0.07, 0.3, 0.02), U.matte(U.NAVY), 0.0)
	# Pyramid roof in copper, a gold ball.
	kit.lathe(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0.0, ROOF_Y, 0.0)), PackedVector2Array([Vector2(CUBE * 1.5, 0.0), Vector2(CUBE * 1.4, 0.2), Vector2(0.3, 1.0)]), 4, cop, false)
	U.torus(kit, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0.0, ROOF_Y + 0.05, 0.0)), CUBE * 1.5, 0.08, gold, 4, 4)
	# A mouse waits on the shaft's plinth, with a wedge of cheese.
	var m: Vector3 = Vector3(1.0, 1.0, 1.1)
	C.ell(kit, m + Vector3(0.0, 0.14, 0.0), 0.2, 0.14, 0.3, U.gloss("#B8B8C8"), 8, 5)
	U.ball(kit, m + Vector3(0.0, 0.2, -0.28), 0.12, U.gloss("#B8B8C8"), 7, 4)
	for s: float in [-1.0, 1.0]:
		U.ball(kit, m + Vector3(s * 0.1, 0.34, -0.26), 0.08, U.gloss(U.PINK), 5, 3)
	U.ball(kit, m + Vector3(0.0, 0.2, -0.4), 0.04, U.matte(U.NAVY), 4, 3)
	U.tube(kit, m + Vector3(0.0, 0.1, 0.3), m + Vector3(0.2, 0.05, 0.7), 0.025, 0.02, U.gloss(U.PINK), 4, false)
	kit.box(Transform3D(Basis(Vector3.UP, 0.5), m + Vector3(-0.45, 0.1, -0.2)), Vector3(0.2, 0.1, 0.14), U.gloss(U.SUN), 0.0)


static func _boiler(kit: MeshKit) -> void:
	var cop: Color = U.metal(C.COPPER)
	var gold: Color = U.metal(U.GOLD)
	var at: Vector3 = Vector3(0.0, 1.5, -6.6)
	var xf: Transform3D = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)
	kit.lathe(xf, PackedVector2Array([Vector2(0.0, -1.75), Vector2(0.7, -1.7), Vector2(0.95, -1.4), Vector2(0.95, 1.4), Vector2(0.7, 1.7), Vector2(0.0, 1.75)]), 14, cop, true)
	for x: float in [-1.0, 0.0, 1.0]:
		kit.lathe(Transform3D(Basis(Vector3.BACK, PI * 0.5), at + Vector3(x * 0.9, 0.0, 0.0)), PackedVector2Array([Vector2(0.97, -0.08), Vector2(0.97, 0.08)]), 14, gold, false)
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 1.1, 0.7, -6.6)), Vector3(0.18, 0.3, 0.9), U.matte(U.NAVY), 0.0)
	U.tube(kit, Vector3(-1.2, 2.3, -6.6), Vector3(-1.2, 3.7, -6.6), 0.2, 0.28, gold, 8, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(-1.2, 3.7, -6.6)), 0.3, 0.08, cop, 10, 4)
	# Gauge on the front.
	var g: Vector3 = Vector3(0.4, 1.9, -5.68)
	kit.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), g), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.0)]), 12, U.gloss(U.WHITE), false)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), g), 0.4, 0.06, gold, 12, 4)
	kit.box(Transform3D(Basis(Vector3.BACK, -0.9), g + Vector3(0.07, 0.07, 0.03)), Vector3(0.025, 0.2, 0.015), U.matte(U.RED), 0.0)
	# A whistle and a valve wheel.
	U.tube(kit, Vector3(1.0, 2.3, -6.6), Vector3(1.0, 2.8, -6.6), 0.09, 0.09, gold, 5, true)
	U.ball(kit, Vector3(1.0, 2.9, -6.6), 0.16, U.gloss(U.RED), 7, 4)


# ---------------------------------------------------------------- cuckoo house

static func _cuckoo(kit: MeshKit) -> void:
	var cream: Color = U.gloss(U.WARM)
	var wood: Color = U.matte(C.BROWN)
	var cop: Color = U.metal(C.COPPER)
	var gold: Color = U.metal(U.GOLD)
	kit.block(Vector3(-0.85, -0.1, -0.7), Vector3(0.85, 1.05, 0.7), wood, 0.06, 1)
	# Gable roof: two sloped boards, scalloped.
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis(Vector3.BACK, -s * 0.62), Vector3(s * 0.52, 1.45, 0.0)), Vector3(0.72, 0.07, 0.9), cop, 0.0)
	C.tri2(kit, Vector3(-0.95, 1.05, 0.7), Vector3(0.95, 1.05, 0.7), Vector3(0.0, 1.72, 0.7), U.gloss(U.SUN))
	C.tri2(kit, Vector3(-0.95, 1.05, -0.7), Vector3(0.95, 1.05, -0.7), Vector3(0.0, 1.72, -0.7), U.gloss(U.SUN))
	U.ball(kit, Vector3(0.0, 1.85, 0.0), 0.12, gold, 6, 4)
	# Doors front and back, round windows on the sides.
	for z: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, z * 0.71)), Vector3(0.3, 0.3, 0.03), U.matte(U.NAVY), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, z * 0.72)), Vector3(0.4, 0.07, 0.05), gold, 0.0)
		for sx: float in [-0.5, 0.5]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(sx, 0.55, z * 0.71)), Vector3(0.08, 0.3, 0.03), U.gloss(U.TEAL), 0.0)
	for s2: float in [-1.0, 1.0]:
		kit.lathe(Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.IDENTITY, Vector3(s2 * 0.86, 0.5, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.28, 0.0)]), 8, U.glow(U.SUN), false)
	# Hanging pinecone weights on chains.
	for z2: float in [-0.35, 0.35]:
		U.tube(kit, Vector3(0.0, -0.1, z2), Vector3(0.0, -0.5, z2), 0.02, 0.02, gold, 4, false)
		C.ell(kit, Vector3(0.0, -0.7, z2), 0.12, 0.2, 0.12, wood, 6, 4)


## The little cuckoo, in the house's frame, facing out at +Z.
static func _bird(kit: MeshKit) -> void:
	var body: Color = U.gloss(U.CORAL)
	C.ell(kit, Vector3.ZERO, 0.22, 0.2, 0.26, body, 8, 5)
	U.ball(kit, Vector3(0.0, 0.2, 0.12), 0.14, body, 7, 4)
	C.tri2(kit, Vector3(0.0, 0.2, 0.24), Vector3(0.0, 0.16, 0.24), Vector3(0.0, 0.18, 0.44), U.gloss(U.SUN))
	for s: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(s * 0.07, 0.25, 0.21), 0.035, U.matte(U.NAVY), 4, 3)
		C.tri2(kit, Vector3(s * 0.2, 0.0, -0.05), Vector3(s * 0.2, 0.0, 0.12), Vector3(s * 0.35, -0.08, 0.02), U.gloss(U.SKY))
	C.tri2(kit, Vector3(0.0, 0.1, -0.2), Vector3(0.0, -0.05, -0.2), Vector3(0.0, 0.25, -0.5), U.gloss(U.SKY))
