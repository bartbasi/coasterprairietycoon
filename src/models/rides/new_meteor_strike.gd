# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Meteor Strike, 8 by 8 tiles, 36 m. Charcoal rock, lava orange and white hot
## sun, with night blue iron. An iron tower stands in a fresh crater with a
## broken rim, high on the far side. Six long lattice arms of iron and rock
## hang from its crown, each ending in a burning rock with cracks of lava and a
## tail of fire, with a pod of six riders slung under it. The arms rise and fall
## one after another while the crown turns. The pods stay level. Rings of light
## run outward over the crater floor.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_i.gd")

const HUB_Y: float = 20.0
const ARM_LEN: float = 19.0
const ARM_START: float = 3.2
const REST: float = 0.23
const SWING: float = 0.84
## Release curve cycles over a run: a slow pull up, a held breath, a hard plunge, then smaller returns.
const CYCLES: float = 3.0
const POD_DROP: float = 2.8
const ROCK_Y: float = 0.9
const ROCK_R: float = 2.2

const ROCK: String = "#4A4048"
const ASH: String = "#7A6E74"
const LAVA: String = "#FF6A1F"
const IRON: String = "#2B3A66"


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_crater(kit)
	_tower(kit)
	kit.paint_color(0, U.matte(ROCK))
	kit.paint_color(1, U.metal(IRON))
	kit.paint_color(2, U.glow(LAVA))
	kit.paint_color(3, U.metal(U.GOLD))
	# 0: the crown turns.
	var hk: MeshKit = MeshKit.new()
	_hub(hk)
	hk.paint_color(1, U.metal(IRON))
	hk.paint_color(3, U.metal(U.GOLD))
	var hub: int = ContentUtil.add_part(result, hk, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3.UP, 0.24, 0.0, 0.0)
	# 1 to 6: the arms.
	for i: int in 6:
		var psi: float = TAU * float(i) / 6.0
		var ak: MeshKit = MeshKit.new()
		_arm(ak, i)
		ak.paint_color(0, U.matte(ROCK))
		ak.paint_color(1, U.metal(IRON))
		ak.paint_color(2, U.glow(LAVA))
		ContentUtil.add_part(result, ak, Transform3D(Basis(Vector3.UP, psi) * Basis(Vector3.BACK, -REST), Vector3.ZERO), hub, "release", Vector3.BACK, CYCLES, SWING, 0.0)
	# 7 to 12: the pods, level at all times, each under a burning rock.
	for i2: int in 6:
		var pk: MeshKit = MeshKit.new()
		var xfs: Array[Transform3D] = _arc_seats()
		_pod(pk, xfs, i2)
		pk.paint_color(0, U.matte(ROCK))
		pk.paint_color(1, U.metal(IRON))
		pk.paint_color(2, U.glow(LAVA))
		pk.paint_color(3, U.metal(U.GOLD))
		var pod: int = ContentUtil.add_part(result, pk, Transform3D(Basis(Vector3.BACK, REST), Vector3(ARM_LEN, 0.0, 0.0)), 1 + i2, "release", Vector3.BACK, CYCLES, -SWING, 0.0)
		N.add_seats(result, pod, xfs)
	# 13 and 14: two rings of light that rise one after the other, so a wave runs outward.
	for k: int in 2:
		var rk: MeshKit = MeshKit.new()
		var r0: float = 4.6 + 2.6 * float(k)
		U.annulus(rk, 0.0, r0, r0 + 0.5, U.glow(U.SUN), 32)
		U.annulus(rk, 0.0, r0 + 0.5, r0 + 0.75, U.glow(LAVA), 32)
		ContentUtil.add_part(result, rk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), -1, "bob", Vector3.UP, 0.4, 0.15, -0.28 * float(k))
	# 15: sparks thrown out of the crater at the plunge. Hidden (scale 0) until the strike.
	var sk: MeshKit = MeshKit.new()
	_sparks(sk)
	ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)), -1, "burst", Vector3.UP, CYCLES, 1.0, 0.0)
	result.lights = [Vector3(0.0, 2.0, 0.0), Vector3(0.0, HUB_Y, 0.0), Vector3(-9.0, 2.0, 9.0), Vector3(9.0, 2.0, 9.0)]
	return ContentUtil.finish(result, kit)


# The crater: a bowl of ash and cracked rock, a broken rim of big rocks that is
# low at the front and high at the back, and ledges of slabs.
static func _crater(kit: MeshKit) -> void:
	var rock: Color = U.matte(ROCK)
	var ash: Color = U.matte(ASH)
	var dark: Color = U.matte("#2B2428")
	N.tiers(kit, [15.4, 11.0] as Array[float], [0.4, 0.55] as Array[float], 30, [dark, U.tone(rock, -0.1)] as Array[Color])
	U.sectors(kit, 0.56, 4.4, 10.6, U.tone(dark, 0.06), U.tone(dark, 0.18), 30)
	U.annulus(kit, 0.57, 2.9, 4.3, U.glow(LAVA), 24)
	U.annulus(kit, 0.58, 2.6, 2.9, U.glow(U.SUN), 24)
	# Cracks of lava running out from the middle, branching once.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 909
	for i: int in 14:
		var a: float = TAU * float(i) / 14.0 + rng.randf() * 0.2
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var s: Vector3 = Vector3(-d.z, 0.0, d.x)
		var p0: Vector3 = d * 4.4 + Vector3(0.0, 0.6, 0.0)
		var p1: Vector3 = d * 7.0 + s * (rng.randf() - 0.5) * 1.2 + Vector3(0.0, 0.6, 0.0)
		var p2: Vector3 = d * 10.0 + s * (rng.randf() - 0.5) * 1.6 + Vector3(0.0, 0.6, 0.0)
		U.tube(kit, p0, p1, 0.14, 0.1, U.glow(LAVA), 4, false)
		U.tube(kit, p1, p2, 0.1, 0.06, U.glow(LAVA), 4, false)
		if i % 2 == 0:
			U.tube(kit, p1, p1 + (d + s * 0.8) * 1.8, 0.06, 0.04, U.glow(U.SUN), 4, false)
	# The broken rim: big rocks, taller on the far side (negative Z), with gaps and lit seams.
	for i2: int in 30:
		var a2: float = TAU * float(i2) / 30.0 + rng.randf() * 0.12
		var back: float = clampf(-sin(a2), 0.0, 1.0)
		if absf(wrapf(a2 - PI * 0.5, -PI, PI)) < 0.3:
			continue
		if i2 % 7 == 3:
			continue
		var r: float = 14.2 + rng.randf() * 1.0
		var h2: float = 0.8 + 1.5 * back * (0.7 + 0.3 * rng.randf())
		var s2: float = 0.9 + rng.randf() * 0.5 + 0.5 * back
		N.rock(kit, Vector3(cos(a2) * r, h2 * 0.45, sin(a2) * r), s2, Vector3(1.15, h2 * 0.55 / s2, 1.0), rock if i2 % 3 != 0 else ash, 300 + i2, 0.2)
		if back > 0.4:
			N.rock(kit, Vector3(cos(a2) * (r + 1.1), 0.3, sin(a2) * (r + 1.1)), s2 * 0.5, Vector3(1.1, 0.6, 1.0), dark, 340 + i2, 0.25)
	N.columns(kit, PI * 1.15, PI * 1.85, 14.8, 7, 1.6, 2.6, 0.6, rock, dark, 901, 0.4, U.glow(LAVA))
	# Slabs: two ledges at the back that step up to the high rim.
	for k: int in 4:
		var ang: float = PI * (1.25 + 0.17 * float(k))
		kit.box(Transform3D(Basis(Vector3.UP, -ang), Vector3(cos(ang) * 14.3, 0.4 + 0.3 * float(k % 2), sin(ang) * 14.3)), Vector3(1.8, 0.4 + 0.3 * float(k % 2), 1.1), U.tone(rock, 0.1), 0.15)
		kit.box(Transform3D(Basis(Vector3.UP, -ang), Vector3(cos(ang) * 14.3, 0.8 + 0.6 * float(k % 2), sin(ang) * 14.3)), Vector3(1.8, 0.04, 1.1), U.glow(LAVA), 0.0)
	# Small broken stones in the bowl, each with a hot seam.
	for i3: int in 9:
		var a3: float = 0.5 + float(i3) * 0.7
		N.rock(kit, Vector3(cos(a3) * 8.6, 0.6, sin(a3) * 8.6), 0.5, Vector3(1.2, 0.4, 1.0), dark, 400 + i3)
	# Front: steps cut into the rim, a booth and a sign, a plank crossing and lamps.
	U.stairs(kit, Vector3(0.0, 0.4, 13.8), 0.0, 3.0, 2, 0.3, 0.55, rock, U.metal(U.GOLD))
	N.planks(kit, 0.0, 9.0, 13.6, 0.62, 2.4, U.matte("#7A4B2E"), U.metal(IRON), 0.4)
	U.booth(kit, Vector3(11.4, 0.4, 11.4), -0.7, U.gloss(U.ORANGE), U.metal(IRON), U.gloss(U.WHITE), U.glass(U.SKY), U.glow(U.SUN))
	U.sign_board(kit, Vector3(-9.5, 0.4, 12.6), 0.0, 3.2, 0.85, U.matte(U.NAVY), U.metal(U.GOLD), U.glow(U.SUN), U.matte(IRON))
	for sx: float in [-5.0, 5.0]:
		U.lamp(kit, Vector3(sx, 0.4, 14.6), 1.5, U.metal(IRON), U.glow(U.SUN))


static func _tower(kit: MeshKit) -> void:
	var iron: Color = U.metal(IRON)
	var gold: Color = U.metal(U.GOLD)
	var rock: Color = U.matte(ROCK)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.4, 0.4), Vector2(2.8, 1.2), Vector2(2.0, 3.0), Vector2(1.3, 8.0), Vector2(1.1, 14.0), Vector2(1.05, HUB_Y - 2.0)]), 12, iron, true, 0.0, PackedColorArray([iron, U.tone(iron, 0.14)]), 50.0)
	for y: float in [4.0, 9.0, 14.0, 18.0]:
		var r: float = lerpf(1.8, 1.1, clampf(y / 18.0, 0.0, 1.0))
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), r + 0.05, 0.16, gold, 12, 5)
		N.rivets(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.12, 0.0)), r + 0.08, 8, 0.07, gold)
	# Four lattice legs: a leg, a brace across and diagonals, with a lit window row.
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + 0.78
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var foot: Vector3 = d * 4.2 + Vector3(0.0, 0.4, 0.0)
		var top: Vector3 = d * 1.2 + Vector3(0.0, 12.0, 0.0)
		U.tube(kit, foot, top, 0.22, 0.16, iron, 6, false)
		for t: float in [0.3, 0.55, 0.8]:
			var p: Vector3 = foot.lerp(top, t)
			var q: Vector3 = Vector3(-d.z, 0.0, d.x)
			U.tube(kit, p + q * 0.5, p - q * 0.5, 0.07, 0.07, iron, 4, false)
		for y2: float in [3.0, 6.5, 11.0]:
			var rr: float = lerpf(2.0, 1.1, clampf(y2 / 14.0, 0.0, 1.0)) + 0.02
			kit.box(Transform3D(Basis(Vector3.UP, -(a + 0.78)), Vector3(cos(a + 0.78) * rr, y2, sin(a + 0.78) * rr)), Vector3(0.05, 0.4, 0.22), U.glow(U.SUN), 0.0)
	N.rock(kit, Vector3(0.0, 0.9, 0.0), 2.3, Vector3(1.5, 0.55, 1.5), rock, 77, 0.15)


# The crown, built round its pivot: a drum, a gold crown and six arm sockets.
static func _hub(kit: MeshKit) -> void:
	var iron: Color = U.metal(IRON)
	var gold: Color = U.metal(U.GOLD)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.9, -2.0), Vector2(2.6, -1.6), Vector2(3.1, -0.6), Vector2(3.1, 0.8), Vector2(2.4, 1.6), Vector2(1.0, 2.2), Vector2(0.0, 2.4)]), 14, iron, true, 0.0, PackedColorArray(), 50.0)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), 3.15, 0.2, gold, 14, 5)
	U.ball(kit, Vector3(0.0, 2.7, 0.0), 0.6, U.glow(U.SUN), 8, 5)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.box(Transform3D(Basis(Vector3.UP, -a), d * 2.9), Vector3(0.7, 0.8, 0.7), gold, 0.06)
		U.ball(kit, d * 2.1 + Vector3(0.0, 1.6, 0.0), 0.2, U.glow(U.CORAL), 6, 4)
		U.ball(kit, d * 3.4 + Vector3(0.0, 0.1, 0.0), 0.22, U.glow(U.SUN), 6, 4)


# One arm along +X from the hub to the pod: a triangular iron lattice with rock
# lumps sitting on it, cracked with lava, and a row of lamps along the top.
static func _arm(kit: MeshKit, idx: int) -> void:
	var iron: Color = U.metal(IRON)
	var x0: float = ARM_START
	var x1: float = ARM_LEN - 1.2
	var chords: Array[Vector3] = [Vector3(0.0, 0.5, 0.0), Vector3(0.0, -0.35, 0.5), Vector3(0.0, -0.35, -0.5)]
	for c: Vector3 in chords:
		U.tube(kit, Vector3(x0, c.y, c.z), Vector3(x1, c.y, c.z), 0.16, 0.13, iron, 5, true)
	var n: int = 9
	for k: int in n:
		var xa: float = lerpf(x0, x1, float(k) / float(n))
		var xb: float = lerpf(x0, x1, float(k + 1) / float(n))
		var top: Vector3 = Vector3((xa + xb) * 0.5, 0.5, 0.0)
		U.tube(kit, Vector3(xa, -0.35, 0.5), top, 0.06, 0.06, iron, 4, false)
		U.tube(kit, top, Vector3(xb, -0.35, 0.5), 0.06, 0.06, iron, 4, false)
		U.tube(kit, Vector3(xa, -0.35, -0.5), top, 0.06, 0.06, iron, 4, false)
		U.tube(kit, Vector3(xa, -0.35, -0.5), Vector3(xa, -0.35, 0.5), 0.06, 0.06, iron, 4, false)
	# Lumps of rock bolted on, with lava in their seams.
	for j: int in 4:
		var xr: float = 6.0 + 3.6 * float(j)
		N.rock(kit, Vector3(xr, 0.15, 0.0), 0.9 + 0.12 * float(j % 2), Vector3(1.5, 0.8, 1.0), U.matte(ROCK), 700 + idx * 7 + j, 0.28)
		U.tube(kit, Vector3(xr - 0.8, 0.45, 0.35), Vector3(xr + 0.8, 0.1, -0.3), 0.07, 0.07, U.glow(LAVA), 4, false)
	for k2: int in 12:
		U.bulb(kit, Vector3(lerpf(x0 + 0.4, x1 - 0.4, float(k2) / 11.0), 0.7, 0.0), 0.11, U.glow(U.SUN) if k2 % 2 == 0 else U.glow(U.CORAL))
	kit.box(Transform3D(Basis.IDENTITY, Vector3(x0, 0.0, 0.0)), Vector3(0.5, 0.75, 0.8), U.metal(U.GOLD), 0.06)


# A pod in the frame of the arm tip, turned level: the meteor above, riders under it.
static func _pod(kit: MeshKit, xfs: Array[Transform3D], idx: int) -> void:
	var iron: Color = U.metal(IRON)
	var gold: Color = U.metal(U.GOLD)
	var floor_y: float = -POD_DROP
	var c: Vector3 = Vector3(0.0, ROCK_Y, 0.0)
	# The meteor: a dark burnt rock over a hot core, cracked with light.
	N.rock(kit, c, ROCK_R, Vector3(1.0, 0.95, 1.0), U.matte(ROCK), 600 + idx, 0.22)
	N.rock(kit, c + Vector3(0.0, -0.2, 0.0), ROCK_R * 0.9, Vector3(1.0, 0.9, 1.0), U.glow(LAVA), 620 + idx, 0.1)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 55 + idx
	for k: int in 5:
		var dir: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.3, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		var prev: Vector3 = c + dir * ROCK_R * 1.02
		for st: int in 3:
			dir = (dir + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.6, 0.6))).normalized()
			var nxt: Vector3 = prev + dir * 0.8
			nxt = c + (nxt - c).normalized() * ROCK_R * 1.02
			U.tube(kit, prev, nxt, 0.1, 0.07, U.glow(U.SUN), 4, false)
			prev = nxt
	# A tail of fire streaming behind (toward +Z of the arm frame) and up.
	var cols: Array[Color] = [U.glow("#E0451A"), U.glow(LAVA), U.glow(U.SUN)]
	for k2: int in 5:
		var a: float = (float(k2) - 2.0) * 0.28
		var dir2: Vector3 = Vector3(sin(a) * 0.6, 0.12, 1.0).normalized()
		var side: Vector3 = Vector3(1.0, 0.0, 0.0)
		N.plume(kit, c + Vector3(sin(a) * ROCK_R * 0.6, 1.1, ROCK_R * 0.75), dir2, Vector3.UP, 6.0 - 1.0 * absf(float(k2) - 2.0), 0.25, 0.9 - 0.15 * absf(float(k2) - 2.0), side, Vector3.UP, cols[k2 % 3], cols[(k2 + 1) % 3], 2, 5, 0.12)
	# Hangers from the rock to the floor of the pod, and the floor.
	U.tube(kit, c + Vector3(0.0, -1.6, 0.0), Vector3(0.0, floor_y, 0.0), 0.32, 0.32, iron, 8, true)
	for k3: int in 6:
		var a2: float = TAU * float(k3) / 6.0 + 0.3 + 0.52
		var d: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		U.tube(kit, c + Vector3(0.0, -1.5, 0.0) + d * 0.5, d * 3.0 + Vector3(0.0, floor_y + 0.1, 0.0), 0.07, 0.07, gold, 4, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y, 0.0)), PackedVector2Array([Vector2(0.0, -0.25), Vector2(3.1, -0.15), Vector2(3.2, 0.0), Vector2(3.1, 0.15), Vector2(0.0, 0.15)]), 16, iron, false)
	U.annulus(kit, floor_y + 0.16, 0.6, 3.1, U.matte("#3B3A4A"), 16)
	var bcols: Array[Color] = [U.glow(U.SUN), U.glow(LAVA)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y + 0.1, 0.0)), 3.22, 20, 0.08, bcols)
	# On the inboard side, where no one sits: a control console with lamps and a fuel drum.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(-1.9, floor_y + 0.55, 0.0)), Vector3(0.5, 0.4, 0.8), iron, 0.06)
	for k4: int in 3:
		U.bulb(kit, Vector3(-1.9, floor_y + 1.0, -0.6 + 0.6 * float(k4)), 0.12, U.glow(U.SUN) if k4 % 2 == 0 else U.glow(U.CORAL))
	kit.cylinder(Vector3(-1.9, floor_y + 0.15, 1.4), Vector3(-1.9, floor_y + 1.0, 1.4), 0.35, 0.35, 7, U.gloss(U.ORANGE), true, true)
	kit.cylinder(Vector3(-1.9, floor_y + 0.15, -1.4), Vector3(-1.9, floor_y + 1.0, -1.4), 0.35, 0.35, 7, U.gloss(U.CORAL), true, true)
	N.draw_seats(kit, xfs, U.gloss(U.ORANGE), U.gloss(U.CORAL), gold, 0.62)


# Six seats on the outer half of the pod, so the arm never passes over a rider.
static func _arc_seats() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k: int in 6:
		var a: float = -1.75 + 0.7 * float(k)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		out.append(Transform3D(ContentUtil.yaw_forward(dir), dir * 2.7 + Vector3(0.0, -POD_DROP + 0.55, 0.0)))
	return out


# A crown of sparks, built at full size: streaks flung out and up from the
# crater floor, each with a bright head. The ride scales it from nothing.
static func _sparks(kit: MeshKit) -> void:
	for i: int in 10:
		var a: float = TAU * float(i) / 10.0 + 0.11 * float(i % 3)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var reach: float = 9.0 + 3.6 * float(i % 4) / 3.0
		var rise: float = 4.0 + 3.2 * float((i * 5) % 7) / 6.0
		var p0: Vector3 = d * 3.2
		var p1: Vector3 = d * (reach * 0.55) + Vector3(0.0, rise * 0.85, 0.0)
		var p2: Vector3 = d * reach + Vector3(0.0, rise * 0.7, 0.0)
		var col: Color = U.glow(U.SUN) if i % 2 == 0 else U.glow(LAVA)
		U.tube(kit, p0, p1, 0.2, 0.14, col, 4, false)
		U.tube(kit, p1, p2, 0.14, 0.05, col, 4, false)
		U.ball(kit, p2, 0.3, U.glow(U.WHITE), 5, 3)
	# A ring of fire on the floor that goes with the strike.
	U.annulus(kit, 0.1, 3.0, 4.2, U.glow(U.SUN), 24)
