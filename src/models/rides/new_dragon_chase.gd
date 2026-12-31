# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Dragon Chase, 5 by 5 tiles, 10 m. A long green dragon runs round a grassy
## ring below a castle keep and chases its own tail. Eight body segments carry
## three riders each. Every segment rises and sinks on a golden piston, one
## after the other, so a hump runs down the dragon's back as it goes round.
## Wings flap, eyes glow, smoke puffs from the nostrils. The keep has a flag,
## glowing windows, turrets and a heap of gold at the door. 24 seats. Palette:
## emerald, gold, red and cream with warm stone.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const C: GDScript = preload("res://src/models/rides/new_util_c.gd")

const RING_R: float = 7.1
const PODIUM_Y: float = 1.2
const BASE_Y: float = 2.8
const STEP: float = TAU / 11.0
const BOBS: float = 0.6
const POLE: float = 2.2
const BODIES: int = 8
const HEAD_K: float = 1.15
const LIME: String = "#8FD36A"


static func _green() -> Color:
	return U.gloss(C.EMERALD)


static func _dark() -> Color:
	return U.tone(U.gloss(C.EMERALD), -0.22)


static func _pnt(k: MeshKit) -> void:
	C.paint(k, _green(), U.gloss(U.RED), U.metal(U.GOLD), U.gloss(LIME))


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_ground(kit)
	_keep(kit)
	_pnt(kit)
	# The ring the whole dragon turns on.
	var ring: MeshKit = MeshKit.new()
	U.torus(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, PODIUM_Y + 0.06, 0.0)), RING_R, 0.08, U.glow(U.SUN), 36, 4)
	_pnt(ring)
	var spin_i: int = ContentUtil.add_part(result, ring, Transform3D.IDENTITY, -1, "spin", Vector3.UP, 0.45, 0.0, 0.0)
	# Head first, then eight bodies, then the tail. Positions run on to larger
	# angles because the ring turns toward smaller ones.
	var head_i: int = _add_piece(result, spin_i, 0, 0)
	_wings_and_smoke(result, head_i)
	for i: int in range(1, BODIES + 1):
		_add_piece(result, spin_i, i, 1)
	_add_piece(result, spin_i, BODIES + 1, 2)
	result.lights = [Vector3(0.0, 7.0, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(0.0, 2.5, 8.8), Vector3(0.0, 2.5, -8.8)]
	return ContentUtil.finish(result, kit)


## One piece of the dragon: kind 0 head, 1 body with riders, 2 tail.
static func _add_piece(result: ModelResult, parent: int, index: int, kind: int) -> int:
	var a: float = STEP * float(index)
	var fwd: Vector3 = Vector3(sin(a), 0.0, -cos(a))
	var k: MeshKit = MeshKit.new()
	_pole(k)
	match kind:
		0:
			var hs: int = k.size()
			_head(k)
			k.transform_from(hs, Transform3D(Basis.from_scale(Vector3(HEAD_K, HEAD_K, HEAD_K)), Vector3.ZERO))
		1:
			_body(k, index)
		_:
			_tail(k)
	_pnt(k)
	var pivot: Transform3D = Transform3D(ContentUtil.yaw_forward(fwd), Vector3(cos(a) * RING_R, BASE_Y, sin(a) * RING_R))
	var phase: float = fposmod(-0.095 * float(index), 1.0)
	var part: int = ContentUtil.add_part(result, k, pivot, parent, "bob", Vector3.UP, 0.5, BOBS, phase)
	if kind == 1:
		for sx: float in [-0.78, 0.0, 0.78]:
			ContentUtil.add_seat(result, part, Transform3D(Basis.IDENTITY, Vector3(sx, 1.2, 0.15)))
	return part


# ---------------------------------------------------------------- ground and keep

static func _ground(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.7, 0.0), Vector2(9.7, 0.16), Vector2(9.55, 0.24), Vector2(9.55, 0.3)]), 28, white, true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(9.5, 0.26), Vector2(9.5, 0.42), Vector2(0.0, 0.42)]), 28, U.gloss(U.WARM), false)
	var bc: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), 9.72, 30, 0.1, bc)
	# The green ring the dragon rides over: slopes, a grass top in two greens, a gold track line.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(9.4, 0.42), Vector2(9.1, 0.75), Vector2(8.8, PODIUM_Y), Vector2(8.6, PODIUM_Y)]), 28, U.gloss("#4FB65A"), true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(5.2, 0.42), Vector2(5.4, 0.85), Vector2(5.65, PODIUM_Y), Vector2(5.6, PODIUM_Y)]), 28, U.gloss("#4FB65A"), true)
	U.sectors(kit, PODIUM_Y, 5.6, 8.6, U.gloss(LIME), U.tone(U.gloss(LIME), 0.18), 22)
	U.annulus(kit, PODIUM_Y + 0.01, 6.55, 6.7, U.gloss(U.WARM), 28)
	U.annulus(kit, PODIUM_Y + 0.01, 7.5, 7.65, U.gloss(U.WARM), 28)
	# Rocks and flowers on the slopes.
	for k: int in 9:
		var ang: float = TAU * (float(k) + 0.3) / 9.0
		if absf(wrapf(ang - PI * 0.5, -PI, PI)) < 0.45:
			continue
		var p: Vector3 = Vector3(cos(ang) * 9.1, 0.6, sin(ang) * 9.1)
		C.ell(kit, p, 0.55, 0.38, 0.5, U.gloss(C.STONE), 7, 4)
		U.ball(kit, p + Vector3(0.45, -0.05, 0.2), 0.28, U.gloss(C.STONE_DARK), 6, 4)
		var flowers: Array[Color] = [U.gloss(U.PINK), U.gloss(U.SUN), U.gloss(U.WHITE)]
		var fl: Color = flowers[k % 3]
		U.ball(kit, p + Vector3(-0.5, 0.0, -0.2), 0.14, fl, 5, 3)
	# Stairs to the ring at the front, with lamps.
	U.stairs(kit, Vector3(0.0, 0.0, 9.7), 0.0, 3.0, 3, 0.26, 0.55, U.gloss(U.WARM), white)
	for sx: float in [-2.1, 2.1]:
		U.lamp(kit, Vector3(sx, 0.42, 9.2), 2.1, U.metal(U.GOLD), U.glow(U.SUN))
	U.booth(kit, Vector3(6.6, 0.42, 6.6), -PI * 0.25, U.gloss(U.RED), U.gloss(U.SUN), white, U.glass(U.SKY), U.glow(U.SUN))


static func _keep(kit: MeshKit) -> void:
	var stone: Color = U.gloss(C.STONE)
	var dark: Color = U.gloss(C.STONE_DARK)
	var gold: Color = U.metal(U.GOLD)
	var bands: PackedColorArray = PackedColorArray([stone, U.tone(stone, -0.08)])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.6, 0.42), Vector2(2.35, 1.0), Vector2(2.0, 1.4), Vector2(1.9, 5.9), Vector2(2.3, 6.2), Vector2(2.35, 6.8)]), 16, stone, true, 0.0, bands)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.35, 6.8), Vector2(1.85, 6.8)]), 16, dark, false)
	for k: int in 12:
		var a: float = TAU * (float(k) + 0.5) / 12.0
		kit.box(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 2.2, 7.1, sin(a) * 2.2)), Vector3(0.13, 0.35, 0.28), stone, 0.0)
	# The roof: red tiles in stripes, a gold ball, a flag in the wind.
	var tiles: PackedColorArray = PackedColorArray([U.gloss(U.RED), U.gloss(U.CORAL)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.8, 0.0)), PackedVector2Array([Vector2(2.0, 0.0), Vector2(1.7, 0.7), Vector2(0.9, 1.7), Vector2(0.0, 2.4)]), 16, U.gloss(U.RED), true, 0.0, tiles)
	U.tube(kit, Vector3(0.0, 9.0, 0.0), Vector3(0.0, 9.9, 0.0), 0.05, 0.04, U.metal(U.WARM), 5, true)
	U.ball(kit, Vector3(0.0, 9.15, 0.0), 0.2, gold, 7, 4)
	U.pennant(kit, Vector3(0.0, 9.7, 0.0), Vector3(0.8, 0.0, 0.5).normalized(), 1.7, U.gloss(U.SUN))
	# Three turrets with cone roofs.
	for t: int in 3:
		var ta: float = TAU * float(t) / 3.0 + 0.5
		var tp: Vector3 = Vector3(cos(ta) * 2.7, 0.0, sin(ta) * 2.7)
		kit.lathe(Transform3D(Basis.IDENTITY, tp), PackedVector2Array([Vector2(0.95, 0.42), Vector2(0.8, 4.5), Vector2(1.0, 4.7)]), 10, stone, true, 0.0, bands)
		kit.lathe(Transform3D(Basis.IDENTITY, tp + Vector3(0.0, 4.7, 0.0)), PackedVector2Array([Vector2(1.15, 0.0), Vector2(0.0, 1.9)]), 10, U.gloss(U.SUN) if t % 2 == 0 else U.gloss(U.ORANGE), true)
		U.ball(kit, tp + Vector3(0.0, 6.65, 0.0), 0.12, gold, 5, 3)
		kit.box(Transform3D(Basis(Vector3.UP, -ta), tp + Vector3(cos(ta) * 0.8, 3.0, sin(ta) * 0.8)), Vector3(0.08, 0.3, 0.2), U.glow(U.SUN), 0.0)
	# Windows round the keep, glowing.
	for r: float in [3.8, 5.4]:
		for q: int in 6:
			var wa: float = TAU * (float(q) + (0.5 if r > 5.0 else 0.0)) / 6.0 + 0.2
			var wp: Vector3 = Vector3(cos(wa) * 1.93, r, sin(wa) * 1.93)
			kit.box(Transform3D(Basis(Vector3.UP, -wa), wp), Vector3(0.05, 0.38, 0.22), U.glow(U.SUN), 0.0)
			kit.box(Transform3D(Basis(Vector3.UP, -wa), wp + Vector3(cos(wa) * -0.01, 0.0, sin(wa) * -0.01)), Vector3(0.04, 0.46, 0.3), gold, 0.0)
	# The door at the front, a drawbridge and the hoard.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 1.98)), Vector3(0.75, 1.1, 0.12), U.matte(C.BROWN_DARK), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.7, 1.98)), Vector3(0.45, 0.2, 0.1), U.matte(C.BROWN_DARK), 0.0)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 0.62, 3.3)), Vector3(0.85, 0.07, 1.5), U.matte(C.BROWN), 0.0)
	U.dome(kit, Vector3(1.4, 0.42, 3.4), 1.0, gold, 10, 4, 0.55)
	U.dome(kit, Vector3(-1.2, 0.42, 3.7), 0.7, U.metal(U.SUN), 8, 3, 0.5)
	for k2: int in 6:
		var ca: float = float(k2) * 1.1
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(1.4 + cos(ca) * 1.3, 0.43, 3.4 + sin(ca) * 1.3)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.18, 0.0), Vector2(0.18, 0.04), Vector2(0.0, 0.04)]), 6, gold, false)
	kit.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.6, 0.72, 3.9)), Vector3(0.4, 0.3, 0.28), U.matte(C.BROWN), 0.0)
	kit.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.6, 1.06, 3.9)), Vector3(0.42, 0.06, 0.3), gold, 0.0)


# ---------------------------------------------------------------- the dragon

## The golden piston under a piece, from the body down into the ring.
static func _pole(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	U.tube(kit, Vector3(0.0, -POLE, 0.0), Vector3(0.0, -0.4, 0.0), 0.36, 0.36, U.metal(U.WARM), 8, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.1, 0.0)), 0.38, 0.07, gold, 8, 4)


## A body ellipsoid lying along Z with scaled, banded scales.
static func _scales(kit: MeshKit, center: Vector3, length: float, width: float, height: float, bands: int, flip: bool) -> void:
	var rot: Basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(width, 1.0, height))
	var sides: int = 12
	for b: int in bands:
		var y0: float = -length + 2.0 * length * float(b) / float(bands)
		var y1: float = -length + 2.0 * length * float(b + 1) / float(bands)
		var prof: PackedVector2Array = PackedVector2Array()
		for j: int in 3:
			var y: float = lerpf(y0, y1, float(j) / 2.0)
			prof.append(Vector2(sqrt(maxf(0.02, 1.0 - pow(y / (length + 0.02), 2.0))), y))
		var back: Color = _green() if (b % 2 == 0) != flip else _dark()
		var belly: Color = U.metal(U.GOLD) if b % 2 == 0 else U.tone(U.metal(U.GOLD), 0.2)
		var cols: PackedColorArray = PackedColorArray()
		for i: int in sides:
			var s: float = sin(TAU * (float(i) + 0.5) / float(sides))
			cols.append(belly if s > 0.35 else back)
		kit.lathe(Transform3D(rot, center), prof, sides, back, true, 0.0, cols)


static func _body(kit: MeshKit, index: int) -> void:
	var gold: Color = U.metal(U.GOLD)
	_scales(kit, Vector3.ZERO, 1.95, 1.35, 0.95, 4, index % 2 == 1)
	# Collar rings at both ends, like joints.
	for z: float in [-1.7, 1.7]:
		kit.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.35, 1.0, 0.95)), Vector3(0.0, 0.0, z)), PackedVector2Array([Vector2(0.7, -0.08), Vector2(0.7, 0.08)]), 12, gold, false)
	# Back plates before and after the saddle.
	var plate: Color = U.glow(U.ORANGE) if index % 2 == 0 else U.glow(U.CORAL)
	for z2: float in [-1.5, 1.5]:
		C.tri2(kit, Vector3(0.0, 0.62, z2 - 0.4), Vector3(0.0, 0.62, z2 + 0.4), Vector3(0.0, 1.6, z2 + 0.15), plate)
	# The saddle, a rail across the front and the seats' own seat shells.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.98, 0.1)), Vector3(1.2, 0.07, 0.72), U.gloss(U.RED), 0.04)
	for sx: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx * 1.1, 1.0, -0.55), Vector3(sx * 1.1, 1.7, -0.55), 0.05, 0.05, gold, 5, false)
	U.tube(kit, Vector3(-1.1, 1.7, -0.55), Vector3(1.1, 1.7, -0.55), 0.05, 0.05, gold, 5, true)
	var sx_list: Array[float] = [-0.78, 0.0, 0.78]
	for i2: int in 3:
		U.seat(kit, Transform3D(Basis.IDENTITY, Vector3(sx_list[i2], 1.2, 0.15)), U.gloss(U.RED) if i2 % 2 == 0 else U.gloss(U.WARM), gold, 0.66, false)
	# Little spikes along both flanks.
	for z3: float in [-0.9, 0.0, 0.9]:
		for s: float in [-1.0, 1.0]:
			C.tri2(kit, Vector3(s * 1.28, -0.1, z3 - 0.25), Vector3(s * 1.28, -0.1, z3 + 0.25), Vector3(s * 1.6, 0.15, z3), U.gloss(U.SUN))


static func _tail(kit: MeshKit) -> void:
	_scales(kit, Vector3.ZERO, 1.6, 1.0, 0.75, 4, true)
	# A tapering tail that curls up, ending in a spade, pointing back at the head.
	var pts: Array[Vector3] = [Vector3(0.0, 0.0, 1.4), Vector3(0.0, 0.1, 1.9), Vector3(0.0, 0.35, 2.3), Vector3(0.0, 0.8, 2.6)]
	var radii: Array[float] = [0.6, 0.45, 0.3, 0.2]
	for i: int in pts.size() - 1:
		U.tube(kit, pts[i], pts[i + 1], radii[i], radii[i + 1], _green() if i % 2 == 0 else _dark(), 8, false)
		U.ball(kit, pts[i + 1], radii[i + 1], _green() if i % 2 == 0 else _dark(), 7, 4)
	var tip: Vector3 = pts[3]
	C.tri2(kit, tip, tip + Vector3(0.55, 0.3, 0.45), tip + Vector3(0.0, 0.7, 0.9), U.gloss(U.RED))
	C.tri2(kit, tip, tip + Vector3(-0.55, 0.3, 0.45), tip + Vector3(0.0, 0.7, 0.9), U.gloss(U.RED))
	C.tri2(kit, tip, tip + Vector3(0.55, 0.3, 0.45), tip + Vector3(0.0, -0.1, 0.9), U.gloss(U.ORANGE))
	C.tri2(kit, tip, tip + Vector3(-0.55, 0.3, 0.45), tip + Vector3(0.0, -0.1, 0.9), U.gloss(U.ORANGE))
	for z: float in [-0.9, -0.1, 0.7]:
		C.tri2(kit, Vector3(0.0, 0.38 - 0.1 * z * 0.3, z - 0.3), Vector3(0.0, 0.38, z + 0.3), Vector3(0.0, 1.0, z + 0.1), U.gloss(U.ORANGE))


## The head, the neck and the mane, in the piece's frame, facing -Z.
static func _head(kit: MeshKit) -> void:
	var green: Color = _green()
	var dark: Color = _dark()
	var gold: Color = U.metal(U.GOLD)
	var cream: Color = U.gloss(U.WARM)
	_scales(kit, Vector3(0.0, 0.0, 0.3), 1.5, 1.2, 0.9, 4, false)
	# Neck: three links rising and leaning forward.
	var neck: Array[Vector3] = [Vector3(0.0, 0.3, -1.0), Vector3(0.0, 0.85, -1.5), Vector3(0.0, 1.45, -1.9), Vector3(0.0, 1.8, -2.2)]
	var nr: Array[float] = [0.7, 0.6, 0.55, 0.52]
	for i: int in 3:
		U.tube(kit, neck[i], neck[i + 1], nr[i], nr[i + 1], green if i % 2 == 0 else dark, 10, false)
		U.ball(kit, neck[i + 1], nr[i + 1], green if i % 2 == 0 else dark, 9, 5)
		U.torus(kit, Transform3D(Basis.looking_at(neck[i + 1] - neck[i], Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), neck[i + 1]), nr[i + 1] + 0.02, 0.05, gold, 10, 4)
	# Belly scales on the front of the neck.
	for i2: int in 3:
		var m: Vector3 = (neck[i2] + neck[i2 + 1]) * 0.5
		C.ell(kit, m + Vector3(0.0, -0.05, -nr[i2] * 0.7), 0.3, 0.2, 0.15, gold, 7, 4)
	# Mane: red and orange spikes down the back of the neck.
	for i3: int in 6:
		var t: float = float(i3) / 5.0
		var p: Vector3 = neck[0].lerp(neck[3], t) + Vector3(0.0, nr[mini(i3 / 2, 3)] * 0.85, 0.45)
		C.tri2(kit, p + Vector3(0.0, 0.0, -0.25), p + Vector3(0.0, 0.0, 0.25), p + Vector3(0.0, 0.7, 0.35), U.gloss(U.RED) if i3 % 2 == 0 else U.gloss(U.ORANGE))
	# The skull, snout and jaw.
	var sk: Vector3 = Vector3(0.0, 1.95, -2.5)
	C.ell(kit, sk, 0.78, 0.68, 0.95, green, 12, 7)
	C.ell(kit, sk + Vector3(0.0, -0.18, -0.95), 0.52, 0.38, 0.82, green, 10, 6)
	C.ell(kit, sk + Vector3(0.0, -0.58, -0.85), 0.42, 0.17, 0.78, gold, 9, 5)
	C.ell(kit, sk + Vector3(0.0, -0.47, -0.95), 0.28, 0.07, 0.55, U.gloss(U.RED), 7, 3)
	# Teeth along the upper jaw.
	for k: int in 5:
		for s: float in [-1.0, 1.0]:
			var tp: Vector3 = sk + Vector3(s * 0.42, -0.5, -0.5 - 0.35 * float(k))
			C.tri2(kit, tp + Vector3(0.0, 0.0, 0.07), tp + Vector3(0.0, 0.0, -0.07), tp + Vector3(0.0, -0.2, 0.0), cream)
	# Nostrils.
	for s2: float in [-1.0, 1.0]:
		U.ball(kit, sk + Vector3(s2 * 0.2, -0.02, -1.7), 0.09, U.matte(U.NAVY), 5, 3)
		# Glowing eyes with a dark slit, brows, cheek spikes and horns.
		var e: Vector3 = sk + Vector3(s2 * 0.6, 0.2, -0.45)
		U.ball(kit, e, 0.22, U.glow(U.SUN), 8, 5)
		C.ell(kit, e + Vector3(s2 * 0.1, 0.0, -0.1), 0.06, 0.17, 0.05, U.matte(U.NAVY), 5, 3)
		C.ell_b(kit, e + Vector3(s2 * 0.05, 0.28, -0.05), Basis(Vector3.BACK, s2 * 0.4), 0.3, 0.09, 0.28, dark, 7, 4)
		C.tri2(kit, sk + Vector3(s2 * 0.7, -0.25, 0.0), sk + Vector3(s2 * 0.68, -0.05, 0.3), sk + Vector3(s2 * 1.1, -0.35, 0.55), U.gloss(U.ORANGE))
		U.tube(kit, sk + Vector3(s2 * 0.4, 0.5, 0.2), sk + Vector3(s2 * 0.62, 1.05, 0.65), 0.17, 0.09, cream, 6, true)
		U.tube(kit, sk + Vector3(s2 * 0.62, 1.05, 0.65), sk + Vector3(s2 * 0.5, 1.5, 1.1), 0.09, 0.03, gold, 5, true)
	C.ell(kit, sk + Vector3(0.0, 0.18, -1.5), 0.2, 0.1, 0.15, dark, 6, 3)


static func _wings_and_smoke(result: ModelResult, head_i: int) -> void:
	for s: float in [-1.0, 1.0]:
		var wk: MeshKit = MeshKit.new()
		_wing(wk, s)
		_pnt(wk)
		ContentUtil.add_part(result, wk, Transform3D(Basis.from_scale(Vector3(1.3, 1.3, 1.3)), Vector3(s * 0.7, 1.25, -1.4)), head_i, "swing", Vector3(0.0, 0.0, 1.0), 0.9, 0.55, 0.0 if s > 0.0 else 0.5)
	var sm: MeshKit = MeshKit.new()
	for k: int in 3:
		U.ball(sm, Vector3(0.0, 0.25 * float(k), -0.5 * float(k)), 0.2 + 0.1 * float(k), U.gloss(U.WARM), 7, 4)
	_pnt(sm)
	ContentUtil.set_idle(result, ContentUtil.add_part(result, sm, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.3, -5.2)), head_i, "bob", Vector3(0.0, 0.7, -0.7), 0.7, 0.3, 0.0), 1)


## One wing from its shoulder, out along side * X, swept back.
static func _wing(kit: MeshKit, s: float) -> void:
	var bone: Color = U.gloss(U.WARM)
	var skin: Color = U.gloss(U.RED)
	var skin2: Color = U.gloss(U.ORANGE)
	var wrist: Vector3 = Vector3(s * 1.5, 1.2, 0.2)
	U.tube(kit, Vector3.ZERO, wrist, 0.17, 0.12, bone, 6, true)
	U.ball(kit, wrist, 0.17, U.metal(U.GOLD), 6, 4)
	var tips: Array[Vector3] = [Vector3(s * 2.9, 0.9, -0.2), Vector3(s * 3.0, 0.1, 1.2), Vector3(s * 2.1, -0.3, 2.1)]
	var prev: Vector3 = Vector3(0.0, -0.1, 1.6)
	for i: int in tips.size():
		U.tube(kit, wrist, tips[i], 0.09, 0.04, bone, 5, true)
		C.tri2(kit, wrist, prev, tips[i], skin if i % 2 == 0 else skin2)
		prev = tips[i]
	C.tri2(kit, Vector3.ZERO, Vector3(0.0, -0.1, 1.6), tips[2], skin2)
	C.tri2(kit, Vector3.ZERO, wrist, tips[0], skin)
