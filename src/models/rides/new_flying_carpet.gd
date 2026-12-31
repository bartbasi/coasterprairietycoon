# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Palace Rug, 5 by 3 tiles. A fringed red and gold carpet hangs from two
## pairs of arms under a striped mast and sweeps in a level circle in front of
## a palace with onion domes, minarets and a lit gateway. 20 seats, ten a side,
## back to back on the carpet. Colors: red, teal, gold, magenta and violet on
## warm cream, with sky water in two small pools.
## Seat order: the ten outer seats, then the ten inner seats.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_b.gd")

const CZ: float = 0.8
const HUB_Y: float = 10.4
const PATH_R: float = 3.5
const CARPET_DROP: float = 5.5
const HALF_LEN: float = 3.9
const HALF_W: float = 1.95


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var lights: Array[Vector3] = []
	var base: MeshKit = MeshKit.new()
	_ground(base)
	_palace(base, lights)
	_mast(base)
	_oasis(base, lights)
	# The crown on top of the mast turns the whole ride.
	var crown: MeshKit = MeshKit.new()
	_crown(crown)
	var crown_i: int = ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, CZ)), -1, "spin", Vector3.UP, 0.55, 0.0, 0.0)
	# The arms sway out a little as one.
	var arms: MeshKit = MeshKit.new()
	_arms(arms)
	var rock_i: int = ContentUtil.add_part(result, arms, Transform3D.IDENTITY, crown_i, "swing", Vector3(0.0, 0.0, 1.0), 0.3, 0.06, 0.0)
	# A level carpet that floats up and down.
	var hang: MeshKit = MeshKit.new()
	_hangers(hang)
	var bob_i: int = ContentUtil.add_part(result, hang, Transform3D(Basis.IDENTITY, Vector3(PATH_R, -CARPET_DROP, 0.0)), rock_i, "bob", Vector3.UP, 0.42, 0.3, 0.0)
	var carpet: MeshKit = MeshKit.new()
	_carpet(carpet)
	var carpet_i: int = ContentUtil.add_part(result, carpet, Transform3D.IDENTITY, bob_i, "swing", Vector3(1.0, 0.0, 0.0), 0.42, 0.06, 0.25)
	for xf: Transform3D in _seat_xfs():
		ContentUtil.add_seat(result, carpet_i, xf)
	for e: float in [-1.0, 1.0]:
		var fr: MeshKit = MeshKit.new()
		_fringe(fr)
		ContentUtil.add_part(result, fr, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, e * (HALF_LEN + 0.2))), carpet_i, "swing", Vector3(1.0, 0.0, 0.0), 0.9, 0.3 * e, 0.0 if e > 0.0 else 0.5)
	# Small things that move: a pennant on the great dome, a wisp of genie smoke
	# and the crescents on the minarets.
	var flag: MeshKit = MeshKit.new()
	U.pennant(flag, Vector3.ZERO, Vector3(1.0, 0.0, 0.0), 1.5, U.matte(U.RED))
	U.pennant(flag, Vector3(0.0, -0.4, 0.0), Vector3(1.0, 0.0, 0.0), 1.1, U.matte(U.SUN))
	ContentUtil.add_part(result, flag, Transform3D(Basis.IDENTITY, Vector3(0.0, 10.6, -4.9)), -1, "swing", Vector3.UP, 0.7, 0.35, 0.0)
	var smoke: MeshKit = MeshKit.new()
	_smoke(smoke)
	ContentUtil.add_part(result, smoke, Transform3D(Basis.IDENTITY, Vector3(2.55, 1.75, -2.6)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.5, 0.35, 0.0)
	for sx: float in [-1.0, 1.0]:
		var cres: MeshKit = MeshKit.new()
		N.crescent(cres, Vector3.ZERO, 0.5, 0.05, U.metal(U.GOLD))
		ContentUtil.add_part(result, cres, Transform3D(Basis.IDENTITY, Vector3(sx * 7.6, 9.5, -5.0)), -1, "spin", Vector3.UP, 1.2 * sx, 0.0, 0.0)
	lights.append(Vector3(0.0, HUB_Y + 1.0, CZ))
	result.lights = N.four(lights)
	N.idle_all(result, 0.5)
	return ContentUtil.finish(result, _paint_base(base))


static func _paint_base(kit: MeshKit) -> MeshKit:
	N.paint(kit, [U.gloss(U.RED), U.gloss(U.TEAL), U.metal(U.GOLD), U.gloss(U.WARM)])
	return kit


# The round deck under the carpet, steps, queue lamps and a rolled carpet stall.
static func _ground(kit: MeshKit) -> void:
	# A palace court: a low platform, mosaic tiles in a checker with a gold
	# border, a star medallion round the mast and low walls with lamp posts.
	var teal: Color = U.gloss(U.TEAL)
	var cream: Color = U.gloss(U.WARM)
	kit.block(Vector3(-5.1, 0.0, -3.7), Vector3(5.1, 0.36, 6.0), cream, 0.05, 1)
	kit.block(Vector3(-5.1, 0.3, -3.7), Vector3(5.1, 0.38, -3.55), U.metal(U.GOLD), 0.0)
	for i: int in 6:
		for j: int in 5:
			if (i + j) % 2 == 0:
				var x0: float = -4.8 + 1.6 * float(i)
				var z0: float = -3.4 + 1.9 * float(j)
				kit.block(Vector3(x0, 0.36, z0), Vector3(x0 + 1.6, 0.375, z0 + 1.9), teal if (i + j) % 4 == 0 else U.gloss(U.VIOLET), 0.0)
	kit.extrude(U.star_outline(3.3, 1.9), 0.375, 0.4, U.gloss(U.GOLD), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, CZ)), true)
	kit.extrude(U.star_outline(2.6, 1.5), 0.4, 0.425, U.gloss(U.RED), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, CZ)), true)
	U.annulus(kit, 0.43, 3.5, 3.6, U.glow(U.SUN), 24, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, CZ)))
	# Low walls along both sides with lit finials.
	for sx: float in [-1.0, 1.0]:
		kit.block(Vector3(sx * 5.1 - 0.15, 0.36, -3.5), Vector3(sx * 5.1 + 0.15, 0.95, 5.7), cream, 0.0)
		for k: int in 4:
			var zk: float = -3.3 + 2.9 * float(k)
			U.ball(kit, Vector3(sx * 5.1, 1.1, zk), 0.22, U.glow(U.SUN) if k % 2 == 0 else U.glow(U.PINK), 5, 3)
	# A market stall at the right front: counter, posts and a striped awning.
	kit.block(Vector3(5.7, 0.0, 4.9), Vector3(7.9, 0.95, 5.7), U.gloss(U.VIOLET), 0.04, 1)
	for px: float in [5.7, 7.9]:
		kit.cylinder(Vector3(px, 0.0, 4.95), Vector3(px, 2.6, 4.95), 0.07, 0.07, 5, U.metal(U.GOLD), false, true)
	for q: int in 5:
		var xa: float = 5.55 + 0.47 * float(q)
		kit.box(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(xa + 0.235, 2.65, 5.45)), Vector3(0.235, 0.04, 0.75), U.gloss(U.RED) if q % 2 == 0 else U.gloss(U.WARM), 0.0)
	for q2: int in 4:
		U.ball(kit, Vector3(5.95 + 0.55 * float(q2), 1.1, 5.3), 0.17, U.gloss([U.RED, U.SUN, U.ORANGE, U.MINT][q2]), 5, 3)
	# Steps at the front, with a lamp on each side.
	U.stairs(kit, Vector3(0.0, 0.0, 6.35), 0.0, 2.6, 2, 0.18, 0.55, U.gloss(U.TEAL), U.gloss(U.WARM))
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	for sx: float in [-1.0, 1.0]:
		N.lantern(kit, Vector3(sx * 1.8, 0.0, 6.0), 1.5, U.metal(U.GOLD), U.glow(U.SUN))
	U.bulb_row(kit, Vector3(-1.8, 1.9, 6.0), Vector3(1.8, 1.9, 6.0), 9, 0.07, bulbs)
	# A tent post and two bales of rolled carpets for sale at the right front.
	var rolls: Array[String] = [U.RED, U.TEAL, U.MAGENTA]
	for i: int in 3:
		var p: Vector3 = Vector3(-5.6 + 0.5 * float(i % 2), 0.32 + 0.45 * float(i / 2), 4.3 + 0.2 * float(i))
		var c: Color = U.matte(rolls[i])
		kit.cylinder(p + Vector3(-0.7, 0.0, 0.0), p + Vector3(0.7, 0.0, 0.0), 0.3, 0.3, 8, c, true, true)
		kit.cylinder(p + Vector3(-0.72, 0.0, 0.0), p + Vector3(-0.6, 0.0, 0.0), 0.2, 0.2, 8, U.matte(U.GOLD), true, true)
		kit.cylinder(p + Vector3(0.6, 0.0, 0.0), p + Vector3(0.72, 0.0, 0.0), 0.2, 0.2, 8, U.matte(U.WARM), true, true)


static func _mast(kit: MeshKit) -> void:
	var cz: float = CZ
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, cz)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.7, 0.0), Vector2(1.55, 0.35), Vector2(1.2, 0.7), Vector2(0.0, 0.7)]), 14, U.gloss(U.GOLD), true)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(1.0, 1.0), Vector2(0.62, HUB_Y - 0.4)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, cz)), prof, 12, U.gloss(U.WARM), false, 0.0, PackedColorArray([U.gloss(U.MAGENTA), U.gloss(U.WARM), U.gloss(U.VIOLET), U.gloss(U.WARM)]))
	for y: float in [3.0, 6.0, 9.0]:
		var r: float = lerpf(1.0, 0.62, (y - 1.0) / (HUB_Y - 1.4)) + 0.05
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, cz)), r, 0.09, U.metal(U.GOLD), 14, 4)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	for i: int in 10:
		var t: float = float(i) / 9.0
		var a: float = t * TAU * 1.6
		var r2: float = lerpf(1.05, 0.68, t) + 0.05
		U.bulb(kit, Vector3(cos(a) * r2, 1.4 + t * (HUB_Y - 2.3), sin(a) * r2 + cz), 0.1, cols[i % 2])
	U.ball(kit, Vector3(0.0, HUB_Y - 0.35, cz), 0.7, U.metal(U.GOLD), 10, 5)


static func _crown(kit: MeshKit) -> void:
	kit.cylinder(Vector3(0.0, -0.4, 0.0), Vector3(0.0, 0.5, 0.0), 1.15, 1.0, 12, U.gloss(U.MAGENTA), true, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.3, 0.0)), 1.15, 0.1, U.metal(U.GOLD), 14, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)), 1.0, 0.09, U.metal(U.GOLD), 14, 4)
	N.onion(kit, Vector3(0.0, 0.5, 0.0), 0.85, 2.2, U.gloss(U.TEAL), U.metal(U.GOLD), 12)
	# Eight lamps round the rim.
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		U.bulb(kit, Vector3(cos(a), 0.1, sin(a)) * 1.2, 0.12, U.glow(U.SUN) if i % 2 == 0 else U.glow(U.PINK))
	N.paint(kit, [U.gloss(U.RED), U.gloss(U.TEAL), U.metal(U.GOLD), U.gloss(U.WARM)])


# Two pairs of arms, one pair to each end of the carpet, with a rung between.
static func _arms(kit: MeshKit) -> void:
	var steel: Color = U.metal(U.NAVY)
	var trim: Color = U.metal("#3B2A66")
	for e: float in [-1.0, 1.0]:
		var ends: Array[Vector3] = []
		for s: float in [-1.0, 1.0]:
			var tip: Vector3 = Vector3(PATH_R + s * 1.75, -CARPET_DROP + 1.15, e * 3.3)
			ends.append(tip)
			U.tube(kit, Vector3(0.0, -0.1, e * 0.18), tip, 0.12, 0.09, trim, 6, true)
			var stripe_a: Vector3 = Vector3(0.0, -0.1, e * 0.18).lerp(tip, 0.3)
			var stripe_b: Vector3 = Vector3(0.0, -0.1, e * 0.18).lerp(tip, 0.38)
			U.tube(kit, stripe_a, stripe_b, 0.15, 0.15, U.metal(U.GOLD), 6, true)
			U.ball(kit, tip, 0.22, steel, 8, 5)
		var mid_a: Vector3 = Vector3(0.0, -0.1, e * 0.18).lerp(ends[0], 0.62)
		var mid_b: Vector3 = Vector3(0.0, -0.1, e * 0.18).lerp(ends[1], 0.62)
		U.tube(kit, mid_a, mid_b, 0.08, 0.08, steel, 6, true)
	U.tube(kit, Vector3(0.0, -0.1, -0.18), Vector3(0.0, -0.1, 0.18), 0.24, 0.24, steel, 8, true)
	N.paint(kit, [U.gloss(U.RED), U.gloss(U.TEAL), steel, U.gloss(U.WARM)])


# Four short gold hangers that rise from the carpet corners to the arms.
static func _hangers(kit: MeshKit) -> void:
	var steel: Color = U.metal(U.NAVY)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot: Vector3 = Vector3(sx * 1.75, 0.2, sz * 3.3)
			U.tube(kit, foot, foot + Vector3(0.0, 0.95, 0.0), 0.06, 0.06, steel, 5, true)
			U.ball(kit, foot, 0.17, steel, 8, 4)
	N.paint(kit, [U.gloss(U.RED), U.gloss(U.TEAL), steel, U.gloss(U.WARM)])


static func _carpet(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var gold: Color = U.gloss(U.GOLD)
	var teal: Color = U.gloss(U.TEAL)
	var cream: Color = U.gloss(U.WARM)
	kit.block(Vector3(-HALF_W, -0.1, -HALF_LEN), Vector3(HALF_W, 0.09, HALF_LEN), red, 0.05, 1)
	# Borders: gold outside, teal inside, with cream dots between.
	var y: float = 0.095
	for z: float in [-1.0, 1.0]:
		kit.block(Vector3(-HALF_W + 0.05, 0.085, z * (HALF_LEN - 0.05) - 0.1), Vector3(HALF_W - 0.05, y + 0.01, z * (HALF_LEN - 0.05) + 0.1), gold, 0.0)
		kit.block(Vector3(-HALF_W + 0.3, 0.085, z * (HALF_LEN - 0.3) - 0.05), Vector3(HALF_W - 0.3, y + 0.015, z * (HALF_LEN - 0.3) + 0.05), teal, 0.0)
	for x: float in [-1.0, 1.0]:
		kit.block(Vector3(x * (HALF_W - 0.05) - 0.1, 0.085, -HALF_LEN + 0.05), Vector3(x * (HALF_W - 0.05) + 0.1, y + 0.01, HALF_LEN - 0.05), gold, 0.0)
		kit.block(Vector3(x * (HALF_W - 0.3) - 0.05, 0.085, -HALF_LEN + 0.3), Vector3(x * (HALF_W - 0.3) + 0.05, y + 0.015, HALF_LEN - 0.3), teal, 0.0)
	# A diamond medallion at each end and a long one in the middle.
	var dia: PackedVector2Array = PackedVector2Array([Vector2(0.0, -0.5), Vector2(0.55, 0.0), Vector2(0.0, 0.5), Vector2(-0.55, 0.0)])
	for z2: float in [-2.9, 2.9]:
		kit.extrude(dia, 0.085, 0.12, cream, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z2)), true)
		kit.extrude(_small(dia), 0.12, 0.135, teal, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z2)), true)
	# The curled ends: a gold roll with the carpet rising to meet it.
	for e: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis(Vector3.RIGHT, e * 0.45), Vector3(0.0, 0.14, e * (HALF_LEN + 0.12))), Vector3(HALF_W, 0.04, 0.22), red, 0.0)
		kit.cylinder(Vector3(-HALF_W, 0.27, e * (HALF_LEN + 0.3)), Vector3(HALF_W, 0.27, e * (HALF_LEN + 0.3)), 0.13, 0.13, 8, gold, true, true)
	# Bulbs along both long edges, for night.
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	for x2: float in [-1.0, 1.0]:
		U.bulb_row(kit, Vector3(x2 * (HALF_W + 0.04), 0.0, -HALF_LEN + 0.2), Vector3(x2 * (HALF_W + 0.04), 0.0, HALF_LEN - 0.2), 11, 0.075, cols)
	# The bolster down the middle with a cushion at each end.
	kit.block(Vector3(-0.4, 0.09, -3.3), Vector3(0.4, 0.6, 3.3), U.gloss(U.VIOLET), 0.12, 1)
	for i: int in 6:
		var z3: float = -2.9 + 1.16 * float(i)
		U.ball(kit, Vector3(0.0, 0.56, z3), 0.2, U.metal(U.GOLD), 6, 3)
	var seat_a: Color = U.gloss(U.GOLD)
	var seat_b: Color = U.gloss(U.MAGENTA)
	var xfs: Array[Transform3D] = _seat_xfs()
	for k: int in xfs.size():
		U.seat(kit, xfs[k], seat_a if k % 2 == 0 else seat_b, U.metal(U.WARM), 0.5, true)
	N.paint(kit, [red, teal, gold, cream])


static func _seat_xfs() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for side: float in [1.0, -1.0]:
		for i: int in 10:
			var z: float = (float(i) - 4.5) * 0.72
			out.append(Transform3D(Basis(Vector3.UP, -PI * 0.5 * side), Vector3(1.05 * side, 0.27, z)))
	return out


static func _fringe(kit: MeshKit) -> void:
	for i: int in 13:
		var x: float = -HALF_W + 0.1 + (HALF_W * 2.0 - 0.2) * float(i) / 12.0
		var c: Color = U.matte(U.GOLD) if i % 2 == 0 else U.matte(U.WARM)
		kit.cylinder(Vector3(x, 0.0, 0.0), Vector3(x, -0.5, 0.0), 0.05, 0.035, 4, c, false, false)
		U.ball(kit, Vector3(x, -0.55, 0.0), 0.09, U.matte(U.RED) if i % 2 == 0 else U.matte(U.TEAL), 5, 3)


static func _smoke(kit: MeshKit) -> void:
	var pts: Array[Vector3] = []
	for i: int in 5:
		var t: float = float(i) / 4.0
		pts.append(Vector3(sin(t * 7.0) * 0.28, t * 2.4, 0.0))
	for i: int in 5:
		var r: float = 0.14 + 0.1 * float(i)
		U.ball(kit, pts[i], r, U.glow(U.MINT), 7, 4)
	U.ball(kit, pts[4] + Vector3(0.0, 0.5, 0.0), 0.5, U.glow(U.MINT), 8, 5)


# The palace along the back: walls, a gateway, three kinds of dome, minarets.
static func _palace(kit: MeshKit, lights: Array[Vector3]) -> void:
	var cream: Color = U.gloss(U.WARM)
	var pink: Color = U.gloss(U.PINK)
	var gold: Color = U.metal(U.GOLD)
	var teal: Color = U.gloss(U.TEAL)
	var win: Color = U.glow(U.SUN)
	var z0: float = -5.8
	var z1: float = -4.0
	kit.block(Vector3(-8.8, 0.0, z0), Vector3(8.8, 0.5, z1 + 0.3), U.gloss(U.TEAL), 0.1, 1)
	kit.block(Vector3(-8.6, 0.5, z0 + 0.1), Vector3(8.6, 3.7, z1), cream, 0.1, 1)
	kit.block(Vector3(-8.7, 3.55, z0), Vector3(8.7, 3.9, z1 + 0.15), gold, 0.08, 1)
	kit.block(Vector3(-8.6, 0.9, z1 - 0.01), Vector3(8.6, 1.1, z1 + 0.12), pink, 0.0)
	# Merlons along the roof edge.
	for i: int in 20:
		var x: float = -8.4 + 0.9 * float(i)
		kit.block(Vector3(x, 3.9, z1 - 0.3), Vector3(x + 0.5, 4.5, z1 + 0.1), cream, 0.0)
	# Arched windows, eight of them, each with a lit pane.
	for i: int in 10:
		var x2: float = -7.2 + 1.6 * float(i)
		if absf(x2) < 2.4:
			continue
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x2, 2.1, z1 + 0.06)), Vector3(0.36, 0.7, 0.05), win, 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x2, 2.9, z1 + 0.06)), Vector3(0.25, 0.1, 0.05), win, 0.0)
		kit.arch(Transform3D(Basis.IDENTITY, Vector3(x2, 1.35, z1 + 0.14)), 0.9, 1.9, 0.1, 0.1, gold, 6)
	# The gateway: a tall portal frame, a pointed arch and a lit door.
	kit.block(Vector3(-1.9, 0.5, z1 - 0.7), Vector3(1.9, 4.6, z1 + 0.05), pink, 0.12, 1)
	kit.block(Vector3(-2.05, 4.3, z1 - 0.8), Vector3(2.05, 4.75, z1 + 0.1), gold, 0.08, 1)
	kit.arch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, z1 - 0.74)), 2.6, 3.7, 0.28, 0.14, gold, 10)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.8, z1 - 0.72)), Vector3(1.05, 1.3, 0.03), U.glow(U.ORANGE), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.55, z1 - 0.72)), Vector3(0.7, 0.35, 0.03), U.glow(U.ORANGE), 0.0)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	U.bulb_row(kit, Vector3(-1.95, 4.5, z1 - 0.85), Vector3(1.95, 4.5, z1 - 0.85), 9, 0.08, cols)
	# Great dome on a drum with eight lit slits.
	kit.cylinder(Vector3(0.0, 4.5, -5.0), Vector3(0.0, 6.0, -5.0), 2.0, 1.9, 12, cream, true, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 6.0, -5.0)), 1.92, 0.1, gold, 14, 4)
	for i2: int in 8:
		var a: float = TAU * float(i2) / 8.0 + 0.4
		kit.box(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * 1.96, 5.25, -5.0 + sin(a) * 1.96)), Vector3(0.12, 0.45, 0.04), win, 0.0)
	N.onion(kit, Vector3(0.0, 6.0, -5.0), 2.2, 4.6, teal, gold, 14)
	lights.append(Vector3(0.0, 7.2, -3.9))
	# Two middle domes.
	for sx: float in [-1.0, 1.0]:
		var cx: float = sx * 4.6
		kit.cylinder(Vector3(cx, 4.5, -4.9), Vector3(cx, 5.3, -4.9), 1.05, 1.05, 10, pink, true, true)
		N.onion(kit, Vector3(cx, 5.3, -4.9), 1.25, 2.8, U.gloss(U.MAGENTA), gold, 10)
		# And a minaret at each end: a ringed shaft, a balcony, a violet dome.
		var mx: float = sx * 7.7
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(mx, 0.0, -5.0)), PackedVector2Array([Vector2(0.95, 0.4), Vector2(0.72, 6.0)]), 10, cream, false, 0.0, PackedColorArray([cream, pink]))
		kit.cylinder(Vector3(mx, 6.0, -5.0), Vector3(mx, 6.3, -5.0), 1.1, 1.1, 10, gold, true, true)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(mx, 6.45, -5.0)), 1.05, 0.07, gold, 12, 4)
		kit.cylinder(Vector3(mx, 6.3, -5.0), Vector3(mx, 7.1, -5.0), 0.62, 0.55, 10, cream, true, true)
		N.onion(kit, Vector3(mx, 7.1, -5.0), 0.95, 2.1, U.gloss(U.VIOLET), gold, 10)
		U.ball(kit, Vector3(mx, 6.4, -4.2), 0.1, U.glow(U.SUN), 5, 3)
		U.ball(kit, Vector3(mx, 6.4, -5.8), 0.1, U.glow(U.SUN), 5, 3)
		lights.append(Vector3(mx, 6.6, -4.2))
	# A cat on the wall, watching the carpet.
	N.cat(kit, Vector3(-5.4, 4.5, -4.2), Vector3(0.3, 0.0, 1.0), U.matte(U.ORANGE), U.matte(U.NAVY))


# Two oasis pools with a palm each, and the genie's lamp by the gateway.
static func _oasis(kit: MeshKit, lights: Array[Vector3]) -> void:
	for sx: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(sx * 7.3, 0.0, 2.2)
		kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.0, 0.0), Vector2(2.05, 0.0), Vector2(2.05, 0.4), Vector2(1.85, 0.46), Vector2(1.85, 0.4)]), 14, U.gloss(U.WARM), true)
		U.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.43, 0.0)), 1.95, 0.07, U.metal(U.GOLD), 14, 4)
		U.annulus(kit, 0.36, 0.0, 1.85, U.gloss(U.SKY), 14, Transform3D(Basis.IDENTITY, c))
		U.annulus(kit, 0.37, 0.7, 0.85, U.glow(U.SKY), 14, Transform3D(Basis.IDENTITY, c))
		N.palm(kit, c + Vector3(sx * 0.9, 0.2, -0.5), 5.6, Vector3(-sx * 0.6, 0.0, 0.4), U.matte("#B0793A"), U.matte(U.MINT), U.matte(U.TEAL))
		N.palm(kit, c + Vector3(-sx * 0.2, 0.2, 1.2), 3.8, Vector3(sx * 0.5, 0.0, 0.3), U.matte("#B0793A"), U.matte(U.TEAL), U.matte(U.MINT))
		lights.append(c + Vector3(0.0, 1.0, 0.0))
	# The lamp: a pedestal and a round gold lamp with a spout and a handle.
	var p: Vector3 = Vector3(3.15, 0.0, -2.6)
	kit.cylinder(p, p + Vector3(0.0, 1.0, 0.0), 0.5, 0.35, 8, U.gloss(U.VIOLET), true, true)
	kit.cylinder(p + Vector3(0.0, 1.0, 0.0), p + Vector3(0.0, 1.1, 0.0), 0.5, 0.5, 8, U.metal(U.GOLD), true, true)
	U.ball(kit, p + Vector3(0.0, 1.4, 0.0), 0.34, U.metal(U.GOLD), 8, 5, Vector3(1.3, 0.8, 1.0))
	kit.cylinder(p + Vector3(-0.3, 1.45, 0.0), p + Vector3(-0.62, 1.7, 0.0), 0.1, 0.05, 5, U.metal(U.GOLD), false, true)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p + Vector3(0.45, 1.5, 0.0)), 0.16, 0.04, U.metal(U.GOLD), 8, 4)
	U.ball(kit, p + Vector3(0.0, 1.72, 0.0), 0.1, U.glow(U.MINT), 5, 3)


static func _small(pts: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		out.append(p * 0.55)
	return out
