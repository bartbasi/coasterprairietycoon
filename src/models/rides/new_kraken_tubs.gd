# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Kraken Tubs, 4 by 4 tiles. A friendly purple kraken sits on a rock in a round
## pond, with big eyes, pink cheeks and a smile, and a little fountain from its
## head. It turns slowly. Its six curling arms rise and fall one after the other
## and each holds a wooden wash tub with four riders, and every tub spins.
## Colors: violet, teal, sun, coral, sky and pink on warm white and wood.
## Seat order: tub 1 to 6, four seats each.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_b.gd")

const ARMS: int = 6
const POND_R: float = 7.8
const ROCK_TOP: float = 1.6
const ARM_ROOT_R: float = 1.9
const ARM_LEN: float = 5.0
const TUB_COLORS: Array[String] = [U.TEAL, U.SUN, U.CORAL, U.SKY, U.PINK, U.MINT]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var lights: Array[Vector3] = []
	var base: MeshKit = MeshKit.new()
	_pond(base, lights)
	var body: MeshKit = MeshKit.new()
	_body(body)
	var body_i: int = ContentUtil.add_part(result, body, Transform3D(Basis.IDENTITY, Vector3(0.0, ROCK_TOP, 0.0)), -1, "spin", Vector3.UP, 0.3, 0.0, 0.0)
	for i: int in ARMS:
		var a: float = TAU * float(i) / float(ARMS) + 0.4
		var ak: MeshKit = MeshKit.new()
		_arm(ak)
		var piv: Transform3D = Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * ARM_ROOT_R, 0.5, sin(a) * ARM_ROOT_R))
		var arm_i: int = ContentUtil.add_part(result, ak, piv, body_i, "swing", Vector3(0.0, 0.0, 1.0), 0.22, 0.26, float(i) / float(ARMS))
		var tk: MeshKit = MeshKit.new()
		_tub(tk, i)
		var tub_i: int = ContentUtil.add_part(result, tk, Transform3D(Basis.IDENTITY, Vector3(ARM_LEN, 1.0, 0.0)), arm_i, "spin", Vector3.UP, 0.9 if i % 2 == 0 else -0.9, 0.0, 0.0)
		for s: int in 4:
			ContentUtil.add_seat(result, tub_i, _seat_xf(s))
		if i % 2 == 0:
			lights.append(Vector3(cos(a) * 5.0, 4.0, sin(a) * 5.0))
	# A rubber duck bobbing in the pond.
	var duck: MeshKit = MeshKit.new()
	_duck(duck)
	ContentUtil.add_part(result, duck, Transform3D(Basis(Vector3.UP, 2.4), Vector3(-6.0, 0.55, 3.8)), -1, "bob", Vector3.UP, 0.4, 0.1, 0.0)
	lights.append(Vector3(0.0, ROCK_TOP + 4.5, 0.0))
	result.lights = N.four(lights)
	N.paint(base, _slots())
	N.idle_all(result, 0.5)
	return ContentUtil.finish(result, base)


static func _slots() -> Array[Color]:
	return [U.gloss(U.VIOLET), U.gloss(U.TEAL), U.gloss(U.SUN), U.matte("#C58B4A")]


static func _seat_xf(s: int) -> Transform3D:
	var b: float = PI * 0.25 + PI * 0.5 * float(s)
	return Transform3D(Basis(Vector3.UP, -b + PI * 0.5), Vector3(cos(b) * 0.6, 0.52, sin(b) * 0.6))


static func _water(hex: String) -> Color:
	return ModelStyle.flow(U.lin(hex))


# The pond with a stone curb and the rock the kraken sits on, a dock, a crab.
static func _pond(kit: MeshKit, lights: Array[Vector3]) -> void:
	var stone: Color = U.gloss(U.WARM)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(POND_R + 0.35, 0.0), Vector2(POND_R + 0.35, 0.5), Vector2(POND_R - 0.15, 0.55), Vector2(POND_R - 0.15, 0.3), Vector2(0.0, 0.3)])
	kit.lathe(Transform3D.IDENTITY, prof, 24, stone, true, 0.0, PackedColorArray([stone, U.tone(stone, -0.08)]), 45.0)
	U.annulus(kit, 0.31, 0.0, POND_R - 0.15, _water("#2BB6D8"), 24)
	U.annulus(kit, 0.32, 6.2, 6.5, U.glow(U.WHITE), 24)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.MINT)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.58, 0.0)), POND_R + 0.12, 40, 0.1, cols)
	# Beach rocks and sand dunes along the back rim, with a few shells.
	for b: int in 11:
		var ba: float = PI + 0.15 + float(b) * 0.27
		var br: float = POND_R + 0.15 + 0.2 * sin(float(b) * 1.9)
		var bs: float = 0.55 + 0.25 * cos(float(b) * 2.1)
		kit.sphere(Vector3(cos(ba) * br, 0.5 + bs * 0.25, sin(ba) * br), bs, U.gloss("#8A74D6") if b % 3 != 0 else U.gloss(U.WARM), 6, 3, true, Vector3(1.0, 0.7, 1.0))
		if b % 4 == 1:
			kit.sphere(Vector3(cos(ba) * (br - 0.3), 1.0 + bs * 0.7, sin(ba) * (br - 0.3)), 0.16, U.glow(U.PINK), 5, 2, true)
	# The rock: a mound with barnacles and a sunken anchor.
	var rock: Color = U.gloss("#7E6BC9")
	var rp: PackedVector2Array = PackedVector2Array([Vector2(3.0, 0.3), Vector2(2.9, 0.9), Vector2(2.4, 1.3), Vector2(1.95, ROCK_TOP), Vector2(0.0, ROCK_TOP)])
	kit.lathe(Transform3D.IDENTITY, rp, 10, rock, true, 0.0, PackedColorArray([rock, U.tone(rock, 0.1), rock, U.tone(rock, -0.1), U.tone(rock, 0.06)]), 60.0)
	for k: int in 8:
		var a: float = float(k) * 0.8
		U.ball(kit, Vector3(cos(a) * 2.5, 0.8 + 0.15 * float(k % 3), sin(a) * 2.5), 0.2, U.matte(U.PINK), 5, 3)
	# An anchor leaning on the rock.
	var an: Vector3 = Vector3(2.3, 0.4, 1.8)
	kit.cylinder(an, an + Vector3(0.0, 1.5, 0.0), 0.07, 0.07, 5, U.metal("#4A5476"), true, false)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), an + Vector3(0.0, 1.55, 0.0)), 0.16, 0.04, U.metal("#4A5476"), 8, 3)
	kit.cylinder(an + Vector3(-0.4, 0.5, 0.0), an + Vector3(0.4, 0.5, 0.0), 0.06, 0.06, 5, U.metal("#4A5476"), true, false)
	U.tube(kit, an + Vector3(0.0, 0.0, 0.0), an + Vector3(0.45, 0.35, 0.0), 0.06, 0.05, U.metal("#4A5476"), 5, false)
	U.tube(kit, an + Vector3(0.0, 0.0, 0.0), an + Vector3(-0.45, 0.35, 0.0), 0.06, 0.05, U.metal("#4A5476"), 5, false)
	# Seaweed on the pond edge of the rock.
	for k2: int in 4:
		var ak: float = 1.0 + float(k2) * 1.6
		var pts: Array[Vector3] = []
		for q: int in 5:
			var t: float = float(q) / 4.0
			pts.append(Vector3(cos(ak) * 2.95 + sin(t * 5.0) * 0.2, 0.5 + t * 1.8, sin(ak) * 2.95 + cos(t * 4.0) * 0.2))
		N.tube_path(kit, pts, 0.1, 0.04, U.gloss(U.MINT), 4, false)
	# A little striped buoy or two.
	for bp: Vector3 in [Vector3(5.8, 0.4, -3.2), Vector3(-4.2, 0.4, -5.8)]:
		var st: PackedColorArray = PackedColorArray([U.gloss(U.RED), U.gloss(U.WHITE)])
		kit.lathe(Transform3D(Basis.IDENTITY, bp), PackedVector2Array([Vector2(0.15, -0.05), Vector2(0.4, 0.2), Vector2(0.3, 0.6), Vector2(0.05, 0.8)]), 8, U.gloss(U.RED), true, 0.0, st)
		U.ball(kit, bp + Vector3(0.0, 0.9, 0.0), 0.1, U.glow(U.RED), 5, 3)
		lights.append(bp + Vector3(0.0, 0.9, 0.0))
	# The dock at the front: planks, posts, rope, a crate, a crab and a gull.
	var wood: Color = U.matte("#C58B4A")
	var wood2: Color = U.matte("#A8713A")
	for p: int in 7:
		var z: float = 6.9 + 0.32 * float(p)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, z)), Vector3(1.7, 0.08, 0.15), wood if p % 2 == 0 else wood2, 0.0)
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 1.6, 0.45, 7.9)), Vector3(0.1, 0.1, 1.1), wood2, 0.0)
		for pz: float in [7.0, 8.9]:
			U.tube(kit, Vector3(sx * 1.75, 0.2, pz), Vector3(sx * 1.75, 1.7, pz), 0.12, 0.12, wood2, 6, true)
			U.ball(kit, Vector3(sx * 1.75, 1.72, pz), 0.14, U.metal(U.GOLD), 6, 3)
	U.cable(kit, Vector3(-1.75, 1.5, 7.0), Vector3(-1.75, 1.5, 8.9), 0.3, U.matte(U.WARM), 5, 0.04)
	U.cable(kit, Vector3(1.75, 1.5, 7.0), Vector3(1.75, 1.5, 8.9), 0.3, U.matte(U.WARM), 5, 0.04)
	var lamp: Vector3 = N.lantern(kit, Vector3(-1.75, 1.7, 7.0), 0.5, U.metal(U.GOLD), U.glow(U.SUN), 0.2)
	lights.append(lamp)
	# Life ring on the near right post.
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.75, 1.05, 7.0 - 0.18)), 0.3, 0.1, U.gloss(U.RED), 10, 4)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.75, 1.05, 7.0 - 0.19)), 0.3, 0.102, U.gloss(U.WHITE), 10, 4)
	# A crate and a crab.
	kit.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.0, 0.9, 8.4)), Vector3(0.35, 0.3, 0.35), wood, 0.03)
	kit.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.0, 0.9, 8.4)), Vector3(0.37, 0.05, 0.37), wood2, 0.0)
	var crab: Vector3 = Vector3(-0.6, 0.63, 8.2)
	U.ball(kit, crab + Vector3(0.0, 0.1, 0.0), 0.2, U.gloss(U.RED), 7, 4, Vector3(1.4, 0.7, 1.0))
	for s: float in [-1.0, 1.0]:
		U.ball(kit, crab + Vector3(s * 0.35, 0.25, 0.15), 0.1, U.gloss(U.RED), 5, 3, Vector3(1.0, 1.0, 1.3))
		U.ball(kit, crab + Vector3(s * 0.08, 0.28, 0.12), 0.05, U.matte(U.WHITE), 4, 2)
		U.ball(kit, crab + Vector3(s * 0.08, 0.3, 0.15), 0.025, U.matte(U.NAVY), 4, 2)
	N.gull(kit, Vector3(-1.75, 1.86, 8.9), Vector3(0.3, 0.0, 1.0), 0.9)
	# Steps down to the dock at the pond's rim.
	U.bulb_row(kit, Vector3(-1.7, 0.55, 6.8), Vector3(1.7, 0.55, 6.8), 8, 0.06, [U.glow(U.SUN), U.glow(U.PINK)] as Array[Color])
	N.paint(kit, _slots())


# The kraken from the rock up: mantle, face, spots, a spout.
static func _body(kit: MeshKit) -> void:
	var skin: Color = U.gloss(U.VIOLET)
	var light: Color = U.gloss("#A98BF2")
	var prof: PackedVector2Array = PackedVector2Array([Vector2(1.5, 0.0), Vector2(1.85, 0.4), Vector2(2.05, 1.1), Vector2(2.0, 1.9), Vector2(1.75, 2.7), Vector2(1.25, 3.4), Vector2(0.65, 3.85), Vector2(0.0, 4.0)])
	kit.lathe(Transform3D.IDENTITY, prof, 14, skin, true, 0.0, PackedColorArray(), 70.0)
	# Spots on the back and sides.
	for k: int in 14:
		var a: float = 2.4 + float(k) * 0.42
		var y: float = 0.9 + 0.2 * float(k % 5) * 0.9
		var r: float = _body_r(y)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		U.ball(kit, d * (r + 0.0) + Vector3(0.0, y, 0.0), 0.2 + 0.06 * float(k % 3), light, 6, 3)
	# The face, on the front (+Z): eyes, pupils, brows, blush and a smile.
	for s: float in [-1.0, 1.0]:
		var ec: Vector3 = Vector3(s * 0.88, 2.15, 1.72)
		U.ball(kit, ec, 0.52, U.gloss(U.WHITE), 10, 6, Vector3(1.0, 1.1, 0.7))
		U.ball(kit, ec + Vector3(-s * 0.04, -0.02, 0.3), 0.3, U.matte(U.NAVY), 8, 5, Vector3(1.0, 1.1, 0.6))
		U.ball(kit, ec + Vector3(-s * 0.12, 0.12, 0.5), 0.13, U.glow(U.WHITE), 6, 3)
		U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), ec + Vector3(0.0, 0.0, 0.33)), 0.5, 0.05, U.glow(U.SKY), 10, 3)
		var brow: Vector3 = ec + Vector3(0.0, 0.65, 0.12)
		kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), s * 0.35), brow), Vector3(0.38, 0.07, 0.07), U.gloss("#5B38B0"), 0.0)
		U.ball(kit, Vector3(s * 1.5, 1.45, 1.35), 0.28, U.matte(U.PINK), 7, 4, Vector3(1.0, 0.8, 0.5))
	var smile: Array[Vector3] = []
	for q: int in 7:
		var x: float = -0.6 + 0.2 * float(q)
		var y2: float = 1.05 + 0.5 * (x / 0.6) * (x / 0.6)
		smile.append(Vector3(x, y2, sqrt(maxf(_body_r(y2) * _body_r(y2) - x * x, 0.1)) + 0.02))
	N.tube_path(kit, smile, 0.07, 0.07, U.matte("#4B2A8C"), 5, true)
	U.ball(kit, Vector3(0.0, 0.9, sqrt(_body_r(0.9) * _body_r(0.9)) - 0.1), 0.12, U.matte(U.PINK), 5, 3, Vector3(1.6, 0.7, 0.8))
	# A back ridge of three triangles.
	for k2: int in 3:
		var yy: float = 1.2 + 0.9 * float(k2)
		var rr: float = _body_r(yy)
		kit.tri_flat(Vector3(0.0, yy + 0.4, -rr - 0.7), Vector3(0.0, yy - 0.3, -rr + 0.1), Vector3(0.0, yy + 0.7, -rr + 0.05), U.gloss(U.MAGENTA), Vector3.RIGHT)
		kit.tri_flat(Vector3(0.0, yy + 0.4, -rr - 0.7), Vector3(0.0, yy - 0.3, -rr + 0.1), Vector3(0.0, yy + 0.7, -rr + 0.05), U.gloss(U.MAGENTA), Vector3.LEFT)
	# Fountain from the head: a ring of water jets that arch out and fall.
	kit.cylinder(Vector3(0.0, 3.9, 0.0), Vector3(0.0, 4.4, 0.0), 0.32, 0.22, 8, light, true, true)
	var jet: Color = _water("#6FD3F5")
	kit.cylinder(Vector3(0.0, 4.35, 0.0), Vector3(0.0, 6.2, 0.0), 0.12, 0.08, 6, jet, false, true)
	for k3: int in 5:
		var a3: float = TAU * float(k3) / 5.0
		var d3: Vector3 = Vector3(cos(a3), 0.0, sin(a3))
		var pts: Array[Vector3] = []
		for q2: int in 5:
			var t: float = float(q2) / 4.0
			pts.append(Vector3(0.0, 4.3, 0.0) + d3 * (1.1 * t) + Vector3(0.0, 1.5 * sin(t * PI) + 0.4 * t, 0.0))
		N.tube_path(kit, pts, 0.08, 0.05, jet, 5, false)
		U.ball(kit, pts[4] + Vector3(0.0, -0.1, 0.0), 0.09, U.glass(U.WHITE), 5, 3)
	U.ball(kit, Vector3(0.0, 6.3, 0.0), 0.26, U.glow(U.WHITE), 6, 3)
	N.paint(kit, _slots())


static func _body_r(y: float) -> float:
	# The mantle radius at a height, from the lathe profile above.
	var pts: Array[Vector2] = [Vector2(0.0, 1.5), Vector2(0.4, 1.85), Vector2(1.1, 2.05), Vector2(1.9, 2.0), Vector2(2.7, 1.75), Vector2(3.4, 1.25), Vector2(3.85, 0.65), Vector2(4.0, 0.0)]
	for i: int in pts.size() - 1:
		if y >= pts[i].x and y <= pts[i + 1].x:
			var t: float = (y - pts[i].x) / (pts[i + 1].x - pts[i].x)
			return lerpf(pts[i].y, pts[i + 1].y, t) + 0.02
	return 1.5


# One arm in its own frame: +X runs out from the root, a gentle S in plan, a
# rise at the end, suckers underneath and three fingers cupping the tub.
static func _arm(kit: MeshKit) -> void:
	var skin: Color = U.gloss(U.VIOLET)
	var pink: Color = U.matte(U.PINK)
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var n: int = 5
	for i: int in n + 1:
		var t: float = float(i) / float(n)
		pts.append(Vector3(ARM_LEN * t, -0.1 + 0.9 * t * t * t - 0.3 * sin(t * PI), 0.55 * sin(t * PI * 1.4)))
		radii.append(lerpf(0.8, 0.28, pow(t, 0.8)))
	for i2: int in n:
		kit.cylinder(pts[i2], pts[i2 + 1], radii[i2], radii[i2 + 1], 6, skin, false, true)
	U.ball(kit, pts[0], radii[0], skin, 8, 4)
	# Suckers along the underside.
	for i3: int in range(1, n, 2):
		var p: Vector3 = pts[i3] + Vector3(0.0, -radii[i3] * 0.85, 0.0)
		U.ball(kit, p + Vector3(0.0, 0.0, radii[i3] * 0.45), radii[i3] * 0.32, pink, 5, 3)
		U.ball(kit, p - Vector3(0.0, 0.0, radii[i3] * 0.45), radii[i3] * 0.32, pink, 5, 3)
	# Three fingers curl up round the tub from the tip.
	var tip: Vector3 = pts[n]
	for f: int in 3:
		var a: float = PI * 0.5 + TAU * float(f) / 3.0
		var fp: Array[Vector3] = [tip, tip + Vector3(cos(a) * 0.6, 0.15, sin(a) * 0.6), tip + Vector3(cos(a) * 1.0, 0.55, sin(a) * 1.0), tip + Vector3(cos(a) * 1.1 - sin(a) * 0.1, 0.95, sin(a) * 1.1)]
		N.tube_path(kit, fp, 0.28, 0.11, skin, 6, false)
		U.ball(kit, fp[3], 0.1, pink, 5, 3)
	N.paint(kit, _slots())


# A wash tub: wooden staves in the tub's color and warm white, two metal hoops,
# a seat platform, handles, soap foam over the rim and two floating bubbles.
static func _tub(kit: MeshKit, i: int) -> void:
	var col: Color = U.gloss(TUB_COLORS[i])
	var cream: Color = U.gloss(U.WARM)
	var staves: PackedColorArray = PackedColorArray([col, cream])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.04, 0.0), Vector2(1.2, 0.2), Vector2(1.34, 1.0)]), 12, col, false, 0.0, staves)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.26, 1.0), Vector2(1.16, 1.0), Vector2(1.0, 0.4)]), 12, U.tone(col, 0.5), false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.04, 0.38), Vector2(1.04, 0.36), Vector2(0.0, 0.36)]), 12, U.tone(col, 0.3), false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), 1.22, 0.05, U.metal(U.GOLD), 12, 3)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.78, 0.0)), 1.3, 0.05, U.metal(U.GOLD), 12, 3)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0)), 1.34, 0.07, U.metal(U.WARM), 12, 4)
	for s: float in [-1.0, 1.0]:
		U.torus(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5), Vector3(s * 1.4, 0.72, 0.0)), 0.2, 0.04, U.metal(U.GOLD), 8, 3)
	# Foam over the rim and a soap bar.
	for k: int in 5:
		var a: float = 0.9 + float(k) * 1.2
		U.ball(kit, Vector3(cos(a) * 1.38, 1.05, sin(a) * 1.38), 0.18 + 0.05 * float(k % 2), U.matte(U.WHITE), 6, 3)
	# Bubbles that float above.
	U.ball(kit, Vector3(0.95, 2.6, 0.5), 0.2, U.glass(U.WHITE), 6, 3)
	U.ball(kit, Vector3(-0.8, 3.0, -0.4), 0.2, U.glow(U.SKY), 6, 3)
	for s2: int in 4:
		U.seat(kit, _seat_xf(s2), col if s2 % 2 == 0 else U.gloss(U.WHITE), U.metal(U.WARM), 0.5, true)
	N.paint(kit, [col, U.gloss(U.TEAL), U.metal(U.GOLD), cream])


static func _duck(kit: MeshKit) -> void:
	var yel: Color = U.gloss(U.SUN)
	U.ball(kit, Vector3(0.0, 0.0, 0.0), 0.4, yel, 8, 5, Vector3(1.0, 0.8, 1.3))
	U.ball(kit, Vector3(0.0, 0.5, -0.3), 0.26, yel, 8, 5)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, -0.58)), Vector3(0.12, 0.04, 0.12), U.matte(U.ORANGE), 0.0)
	for s: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(s * 0.1, 0.58, -0.5), 0.04, U.matte(U.NAVY), 4, 2)
	kit.tri_flat(Vector3(0.0, 0.2, 0.45), Vector3(0.0, 0.6, 0.5), Vector3(0.0, 0.1, 0.1), yel, Vector3.RIGHT)
	kit.tri_flat(Vector3(0.0, 0.2, 0.45), Vector3(0.0, 0.6, 0.5), Vector3(0.0, 0.1, 0.1), yel, Vector3.LEFT)
