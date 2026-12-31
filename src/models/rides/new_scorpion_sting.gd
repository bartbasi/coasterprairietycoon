# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Scorpion Sting, 5 by 5 tiles, 16 m. A giant, friendly scorpion in a
## desert garden. Its long tail whips back and forth over the body, carrying
## a round pod of twenty riders under a striped canopy that stays almost level
## and turns on its own axis, with a sting hanging below. The two claws open
## and close and the movable fingers snap. Red and orange shell, sun yellow
## bands, teal eyes and desert stone.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_f.gd")

const HINGE: Vector3 = Vector3(0.0, 4.9, -6.5)
const TAIL_MID: float = 0.0
const TAIL_AMP: float = 0.35
const TAIL_TIP: Vector3 = Vector3(0.0, 8.9, 5.4)
const POD_DROP: float = 3.3
const SH_Z: float = 1.2


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var red: Color = U.gloss(U.RED)
	var coral: Color = U.gloss(U.CORAL)
	var orange: Color = U.gloss(U.ORANGE)
	var sun: Color = U.gloss(U.SUN)
	var teal: Color = U.gloss(U.TEAL)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.matte(U.NAVY)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var eye: Color = U.glow(U.SUN)
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	var pal: Dictionary = {"a": coral, "b": sun, "c": teal, "bulb": bulbs[0], "gold": bulbs[1]}
	var deck: float = _sand(kit, U.matte(U.SUN).lerp(Color.WHITE, 0.25), U.tone(U.matte(U.ORANGE), -0.45), U.matte(U.WHITE), U.matte(U.ORANGE), U.metal(U.GOLD), bulbs)
	_garden(kit, deck, orange, coral, sun, teal, white, navy, gold, steel, bulbs)
	_body(kit, deck, red, coral, orange, sun, teal, navy, eye, gold)
	var own: Array[Color] = [red, orange, sun, coral]
	# The tail.
	var tail: MeshKit = MeshKit.new()
	_tail(tail, red, orange, sun, gold, steel)
	var t_i: int = ContentUtil.add_part(result, tail, Transform3D(Basis(Vector3.RIGHT, TAIL_MID), HINGE), -1, "swing", Vector3.RIGHT, 0.17, TAIL_AMP, 0.0)
	# A gimbal keeps the pod nearly level while the tail swings.
	var gim: MeshKit = MeshKit.new()
	_gimbal(gim, gold, steel, orange)
	var g_i: int = ContentUtil.add_part(result, gim, Transform3D(Basis(Vector3.RIGHT, -TAIL_MID), TAIL_TIP), t_i, "swing", Vector3.RIGHT, 0.17, -TAIL_AMP * 0.78, 0.0)
	var pod: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = _pod(pod, red, orange, sun, teal, white, gold, steel, bulbs)
	var p_i: int = ContentUtil.add_part(result, pod, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.9, 0.0)), g_i, "spin", Vector3.UP, 0.8, 0.0, 0.0)
	for xf: Transform3D in seats:
		ContentUtil.add_seat(result, p_i, xf)
	# The claws: arm and fixed finger swing about the shoulder, the movable
	# finger snaps on its own hinge.
	for s: float in [-1.0, 1.0]:
		var arm: MeshKit = MeshKit.new()
		_arm(arm, s, red, coral, orange, sun, gold)
		var a_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis.IDENTITY, Vector3(s * 2.5, 3.0, SH_Z)), -1, "swing", Vector3(0.0, s, 0.0), 0.2, 0.12, 0.0)
		var fin: MeshKit = MeshKit.new()
		_finger(fin, s, orange, sun, steel)
		ContentUtil.add_part(result, fin, Transform3D(Basis.IDENTITY, Vector3(s * 1.15, 0.25, 4.3)), a_i, "swing", Vector3(0.0, s, 0.0), 0.4, 0.4, 0.25)
		N.paint(arm, own)
		N.paint(fin, own)
	result.lights = [Vector3(0.0, 4.9, SH_Z + 1.5), Vector3(0.0, deck + 1.4, 8.4), Vector3(0.0, HINGE.y + 5.0, HINGE.z + 3.0)]
	N.paint(kit, own)
	N.paint(tail, own)
	N.paint(gim, own)
	N.paint(pod, own)
	return ContentUtil.finish(result, kit)


# The tail in its own frame (hinge at the origin): a curve of bulbs getting
# smaller, with a spike on every other one.
static func _tail(kit: MeshKit, red: Color, orange: Color, sun: Color, gold: Color, steel: Color) -> void:
	var ctl: Array[Vector3] = [Vector3.ZERO, Vector3(0.0, 3.0, -1.6), Vector3(0.0, 6.5, -1.4), Vector3(0.0, 9.8, 0.4), Vector3(0.0, 12.0, 2.8), Vector3(0.0, 13.2, 4.8), Vector3(0.0, 13.1, 6.8), Vector3(0.0, 12.2, 8.6)]
	var pts: Array[Vector3] = N.spline(ctl, 8)
	var n: int = pts.size()
	for i: int in n:
		var t: float = float(i) / float(n - 1)
		var r: float = lerpf(1.3, 0.8, t)
		if i >= n - 8:
			r *= lerpf(1.0, 0.45, float(i - (n - 8)) / 7.0)
		var c: Color = red if i % 2 == 0 else orange
		U.ball(kit, pts[i], r, c, 10, 6, Vector3(1.0, 1.0, 1.0))
		if i > 0:
			kit.cylinder(pts[i - 1], pts[i], r * 0.85, r * 0.85, 8, sun, false, true)
		if i % 3 == 1 and i < n - 6:
			var d: Vector3 = (pts[mini(i + 1, n - 1)] - pts[i - 1]).normalized()
			var up: Vector3 = Vector3(0.0, d.z, -d.y).normalized()
			N.fang(kit, pts[i] + up * r * 0.8, up, r * 0.28, r * 0.85, sun, 5)
	# The sting: a hooked spike pointing down and back at the end.
	N.fang(kit, pts[n - 1], Vector3(0.0, -0.8, -0.6), 0.32, 1.5, U.glow(U.SUN), 6)
	# The boom the pod hangs from: a rod from the tail down to the gimbal.
	U.tube(kit, Vector3(TAIL_TIP.x, 13.2, TAIL_TIP.z), TAIL_TIP + Vector3(0.0, 0.2, 0.0), 0.34, 0.3, steel, 8, true)
	U.ball(kit, Vector3(TAIL_TIP.x, 13.2, TAIL_TIP.z), 0.6, gold, 8, 5)
	# The hinge: a gold collar and a pin.
	U.tube(kit, Vector3(-0.9, 0.0, 0.0), Vector3(0.9, 0.0, 0.0), 0.55, 0.55, gold, 12, true)
	U.tube(kit, Vector3(-1.4, 0.0, 0.0), Vector3(1.4, 0.0, 0.0), 0.25, 0.25, steel, 8, true)


static func _gimbal(kit: MeshKit, gold: Color, steel: Color, orange: Color) -> void:
	U.torus(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), 0.85, 0.12, gold, 14, 5)
	U.tube(kit, Vector3(-0.95, 0.0, 0.0), Vector3(0.95, 0.0, 0.0), 0.2, 0.2, steel, 8, true)
	U.ball(kit, Vector3.ZERO, 0.45, orange, 8, 5)
	U.tube(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.9, 0.0), 0.3, 0.3, steel, 8, true)


# The pod hangs from the gimbal: canopy, hub, platform, seats and the sting.
static func _pod(kit: MeshKit, red: Color, orange: Color, sun: Color, teal: Color, white: Color, gold: Color, steel: Color, bulbs: Array[Color]) -> Array[Transform3D]:
	var py: float = -POD_DROP
	# Striped canopy.
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.4, 0.0), Vector2(1.4, -0.3), Vector2(2.4, -0.7), Vector2(3.0, -1.1)])
	kit.lathe(Transform3D.IDENTITY, prof, 20, red, false, 0.0, PackedColorArray([red, sun]))
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.0, -1.1), Vector2(3.0, -1.35), Vector2(2.75, -1.35)]), 20, orange, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.22, 0.0)), 3.0, 0.1, gold, 20, 5)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.35, 0.0)), 2.95, 20, 0.09, bulbs)
	U.ball(kit, Vector3(0.0, 0.1, 0.0), 0.5, gold, 8, 5)
	# Hub, supports and platform.
	U.tube(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, py, 0.0), 0.5, 0.65, orange, 10, true)
	for k: int in 5:
		var a: float = TAU * float(k) / 5.0 + 0.3
		U.tube(kit, Vector3(cos(a) * 0.3, -0.2, sin(a) * 0.3), Vector3(cos(a) * 2.9, -1.1, sin(a) * 2.9), 0.07, 0.07, steel, 4, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, py, 0.0)), PackedVector2Array([Vector2(0.65, -0.3), Vector2(2.6, -0.4), Vector2(3.9, -0.25), Vector2(3.95, 0.0)]), 20, white, true, 0.0, PackedColorArray(), 40.0)
	U.sectors(kit, py + 0.01, 0.65, 3.95, teal, U.tone(teal, 0.5), 20)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, py, 0.0)), 3.95, 0.1, gold, 20, 5)
	# The sting under the platform: a hooked spike.
	var sp: Array[Vector3] = [Vector3(0.0, py - 0.3, 0.0), Vector3(0.0, py - 0.9, 0.0), Vector3(0.05, py - 1.4, 0.2), Vector3(0.0, py - 1.8, 0.6)]
	var sting: Array[Vector3] = N.spline(sp, 6)
	for i: int in sting.size() - 1:
		var t: float = float(i) / float(sting.size() - 1)
		kit.cylinder(sting[i], sting[i + 1], lerpf(0.55, 0.04, t), lerpf(0.55, 0.04, t + 0.2), 7, sun if i < 3 else red, false, true)
	U.ball(kit, sting[0], 0.6, red, 8, 5)
	var out: Array[Transform3D] = []
	for i2: int in 20:
		var ang: float = TAU * float(i2) / 20.0
		var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var xf: Transform3D = N.seat_at(dir * 3.0 + Vector3(0.0, py + 0.62, 0.0), dir)
		N.stool(kit, xf, orange if i2 % 2 == 0 else sun, steel, steel, 0.62, 0.46)
		out.append(xf)
	return out


# The body: carapace with spots and eyes, banded abdomen, eight legs.
static func _body(kit: MeshKit, deck: float, red: Color, coral: Color, orange: Color, sun: Color, teal: Color, navy: Color, eye: Color, gold: Color) -> void:
	var cz: float = 0.6
	U.ball(kit, Vector3(0.0, deck + 2.3, cz), 1.0, red, 14, 9, Vector3(3.0, 1.9, 3.3))
	# Spots on the shell.
	for i: int in 9:
		var a: float = TAU * float(i) / 9.0
		var el: float = 0.95
		var p: Vector3 = Vector3(cos(a) * cos(el) * 3.0, sin(el) * 1.9, sin(a) * cos(el) * 3.3)
		U.ball(kit, Vector3(p.x * 1.0, deck + 2.3 + p.y * 1.0, cz + p.z * 1.0), 0.28, sun, 6, 4, Vector3(1.0, 0.55, 1.0))
	for i2: int in 4:
		var a2: float = TAU * float(i2) / 4.0 + 0.4
		U.ball(kit, Vector3(cos(a2) * 1.4, deck + 2.3 + 1.7, cz + sin(a2) * 1.5), 0.3, sun, 6, 4, Vector3(1.0, 0.55, 1.0))
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 2.3 + 0.2, cz)), 3.05, 0.14, sun, 18, 5)
	# Eyes: two big friendly ones, and small ones on the sides.
	for s: float in [-1.0, 1.0]:
		var ep: Vector3 = Vector3(s * 0.95, deck + 4.0, cz + 2.15)
		U.ball(kit, ep, 0.62, eye, 10, 7)
		U.ball(kit, ep + Vector3(s * 0.05, 0.05, 0.5), 0.3, navy, 7, 5)
		U.ball(kit, ep + Vector3(s * 0.1, 0.18, 0.72), 0.09, U.glow(U.WHITE), 4, 3)
		for j: int in 3:
			U.ball(kit, Vector3(s * (1.7 + 0.35 * float(j)), deck + 3.55 - 0.1 * float(j), cz + 2.35 - 0.5 * float(j)), 0.2, eye, 5, 4)
	# A friendly mouth: a smile of small lamps under the eyes.
	for j2: int in 7:
		var u: float = float(j2) / 6.0
		U.bulb(kit, Vector3(lerpf(-0.9, 0.9, u), deck + 2.3 - 0.0 + 0.5 * (1.0 - 4.0 * (u - 0.5) * (u - 0.5)) * 0.0 + 0.55 - 0.45 * sin(u * PI), cz + 3.2), 0.1, U.glow(U.CORAL))
	# Abdomen: banded plates narrowing toward the tail.
	for i3: int in 5:
		var z: float = cz - 3.4 - float(i3) * 0.95
		var y: float = deck + 2.4 + 0.28 * float(i3)
		var c: Color = orange if i3 % 2 == 0 else red
		var w: float = 2.55 - 0.28 * float(i3)
		U.ball(kit, Vector3(0.0, y, z), 1.0, c, 12, 7, Vector3(w, 1.5 - 0.06 * float(i3), 0.78))
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y - 0.1, z + 0.45)), w * 0.9, 0.07, sun, 14, 4)
	# The base of the tail.
	U.ball(kit, HINGE + Vector3(0.0, -0.1, -0.15), 1.35, red, 12, 7)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), HINGE + Vector3(0.0, -0.1, 0.8)), 1.1, 0.09, gold, 14, 4)
	# Legs: four a side, each with a knee and a foot.
	for s2: float in [-1.0, 1.0]:
		for i4: int in 4:
			var lz: float = cz + 2.2 - 1.75 * float(i4)
			var base: Vector3 = Vector3(s2 * 2.3, deck + 1.9, lz)
			var knee: Vector3 = Vector3(s2 * (5.2 + 0.2 * float(i4 % 2)), deck + 4.1 - 0.2 * float(i4), lz + 0.9 + 0.35 * float(i4))
			var foot: Vector3 = Vector3(s2 * (7.5 - 0.15 * float(i4)), deck + 0.15, lz + 2.0 + 0.45 * float(i4))
			U.tube(kit, base, knee, 0.42, 0.34, coral, 8, true)
			U.ball(kit, knee, 0.46, orange, 8, 5)
			U.tube(kit, knee, foot, 0.34, 0.2, coral, 8, true)
			U.ball(kit, foot, 0.28, sun, 7, 4)
			N.fang(kit, foot + Vector3(0.0, 0.1, 0.0), Vector3(s2 * 0.6, -0.1, 0.8), 0.14, 0.7, navy, 4)
			U.ball(kit, base, 0.5, orange, 8, 5)


# A claw arm, around its shoulder, reaching forward (+Z). The hand carries a
# fixed finger on its outer side.
static func _arm(kit: MeshKit, s: float, red: Color, coral: Color, orange: Color, sun: Color, gold: Color) -> void:
	var elbow: Vector3 = Vector3(s * 0.5, 0.3, 2.1)
	U.ball(kit, Vector3.ZERO, 0.75, orange, 10, 6)
	U.tube(kit, Vector3.ZERO, elbow, 0.62, 0.52, coral, 10, true)
	U.ball(kit, elbow, 0.62, orange, 10, 6)
	var hand: Vector3 = Vector3(s * 0.95, 0.25, 3.5)
	U.tube(kit, elbow, hand - Vector3(0.0, 0.0, 0.8), 0.5, 0.55, coral, 10, true)
	U.ball(kit, hand, 1.0, red, 12, 7, Vector3(1.1, 0.95, 1.6))
	U.ball(kit, hand + Vector3(s * 0.1, 0.55, 0.0), 0.35, sun, 6, 4, Vector3(1.0, 0.5, 1.4))
	# The fixed finger curves inward.
	var fp: Array[Vector3] = [hand + Vector3(s * 0.6, 0.0, 1.0), hand + Vector3(s * 0.9, 0.0, 2.1), hand + Vector3(s * 0.55, 0.0, 3.2), hand + Vector3(-s * 0.1, 0.0, 3.9)]
	var curve: Array[Vector3] = N.spline(fp, 6)
	for i: int in curve.size() - 1:
		var t: float = float(i) / float(curve.size() - 1)
		kit.cylinder(curve[i], curve[i + 1], lerpf(0.55, 0.12, t), lerpf(0.55, 0.12, t + 0.2), 7, red, false, true)
		U.ball(kit, curve[i], lerpf(0.55, 0.12, t), red, 7, 4)
	N.fang(kit, curve[curve.size() - 1] + Vector3(0.0, 0.0, 0.1), Vector3(-s * 0.3, 0.0, 1.0), 0.15, 0.5, sun, 4)
	U.ball(kit, hand + Vector3(s * 0.0, 0.0, -0.3), 0.35, gold, 6, 4)


# The movable finger: from its hinge sweeping forward and inward.
static func _finger(kit: MeshKit, s: float, orange: Color, sun: Color, steel: Color) -> void:
	var fp: Array[Vector3] = [Vector3.ZERO, Vector3(-s * 0.15, 0.0, 1.2), Vector3(-s * 0.55, 0.0, 2.4), Vector3(-s * 1.05, 0.0, 3.4), Vector3(-s * 1.45, 0.0, 4.0)]
	var curve: Array[Vector3] = N.spline(fp, 7)
	for i: int in curve.size() - 1:
		var t: float = float(i) / float(curve.size() - 1)
		kit.cylinder(curve[i], curve[i + 1], lerpf(0.5, 0.1, t), lerpf(0.5, 0.1, t + 0.17), 7, orange, false, true)
		U.ball(kit, curve[i], lerpf(0.5, 0.1, t), orange, 7, 4)
	N.fang(kit, curve[curve.size() - 1], Vector3(-s * 0.4, 0.0, 1.0), 0.13, 0.5, sun, 4)
	U.ball(kit, Vector3.ZERO, 0.42, steel, 8, 5)


# Desert stones, a cactus, a lizard and the sign.
static func _garden(kit: MeshKit, deck: float, orange: Color, coral: Color, sun: Color, teal: Color, white: Color, navy: Color, gold: Color, steel: Color, bulbs: Array[Color]) -> void:
	var rock: Color = U.tone(U.gloss(U.CORAL), -0.25)
	var rock2: Color = U.tone(U.gloss(U.ORANGE), -0.1)
	var spots: Array[Vector3] = [Vector3(-8.3, 0.0, 6.4), Vector3(8.4, 0.0, -7.6), Vector3(7.6, 0.0, 7.0), Vector3(-8.0, 0.0, -7.0), Vector3(-1.8, 0.0, 8.4)]
	for i: int in spots.size():
		var p: Vector3 = spots[i]
		var big: float = 1.0 + 0.25 * float(i % 3)
		U.ball(kit, Vector3(p.x, deck + 0.7 * big, p.z), 1.0, rock if i % 2 == 0 else rock2, 8, 5, Vector3(1.2 * big, 0.9 * big, 1.0 * big))
		U.ball(kit, Vector3(p.x + 1.1, deck + 0.4, p.z + 0.5), 0.55, rock2 if i % 2 == 0 else rock, 7, 4, Vector3(1.0, 0.8, 1.0))
	# Cactus.
	var cp: Vector3 = Vector3(-7.2, deck, 3.0)
	var green: Color = U.gloss(U.MINT)
	U.tube(kit, cp, cp + Vector3(0.0, 3.2, 0.0), 0.45, 0.4, green, 8, true)
	U.ball(kit, cp + Vector3(0.0, 3.2, 0.0), 0.4, green, 8, 5)
	U.tube(kit, cp + Vector3(0.0, 1.2, 0.0), cp + Vector3(1.1, 1.2, 0.0), 0.28, 0.28, green, 6, true)
	U.tube(kit, cp + Vector3(1.1, 1.2, 0.0), cp + Vector3(1.1, 2.4, 0.0), 0.28, 0.26, green, 6, true)
	U.ball(kit, cp + Vector3(1.1, 2.45, 0.0), 0.27, green, 6, 4)
	U.tube(kit, cp + Vector3(0.0, 1.8, 0.0), cp + Vector3(-0.9, 1.8, 0.0), 0.26, 0.26, green, 6, true)
	U.tube(kit, cp + Vector3(-0.9, 1.8, 0.0), cp + Vector3(-0.9, 2.7, 0.0), 0.26, 0.24, green, 6, true)
	U.ball(kit, cp + Vector3(-0.9, 2.75, 0.0), 0.25, green, 6, 4)
	U.ball(kit, cp + Vector3(0.0, 3.6, 0.0), 0.2, U.gloss(U.PINK), 6, 4)
	# A little lizard on a rock, with a lamp for an eye.
	var lp: Vector3 = Vector3(8.0, deck + 1.55, -7.3)
	U.ball(kit, lp, 0.32, teal, 8, 5, Vector3(1.0, 0.6, 1.6))
	U.ball(kit, lp + Vector3(0.0, 0.1, 0.5), 0.22, teal, 7, 4)
	U.bulb(kit, lp + Vector3(0.12, 0.25, 0.6), 0.06, U.glow(U.SUN))
	U.tube(kit, lp + Vector3(0.0, 0.0, -0.4), lp + Vector3(0.0, -0.1, -1.1), 0.12, 0.03, teal, 4, false)
	# The sign at the front, between the pillars.
	U.sign_board(kit, Vector3(3.4, deck, 9.0), 0.0, 3.4, 0.9, U.matte(U.NAVY), gold, bulbs[0], steel)
	U.ball(kit, Vector3(3.4, deck + 1.9, 9.2), 0.3, U.glow(U.SUN), 7, 4)
	N.fang(kit, Vector3(3.4, deck + 1.55, 9.2), Vector3(0.0, 1.0, 0.0), 0.16, 0.7, U.glow(U.CORAL), 5)


# The ground: a slab of sand with a sloped edge, dunes, a hollow under the
# beast, a wagon wheel and the bones of an unlucky ox.
static func _sand(kit: MeshKit, sand: Color, dark: Color, bone: Color, wood: Color, gold: Color, bulbs: Array[Color]) -> float:
	var hx: float = 9.7
	var outline: PackedVector2Array = PackedVector2Array()
	var inner: PackedVector2Array = PackedVector2Array()
	var cnt: int = 56
	for i0: int in cnt:
		var a0: float = TAU * float(i0) / float(cnt)
		var sq: float = pow(pow(absf(cos(a0)), 4.0) + pow(absf(sin(a0)), 4.0), 0.25)
		var rr: float = 9.9 / sq + 0.45 * sin(3.0 * a0 + 1.0) + 0.35 * sin(7.0 * a0) - 0.5
		var px: float = clampf(cos(a0) * rr, -10.0, 10.0)
		var pz: float = clampf(sin(a0) * rr, -10.0, 10.0)
		outline.append(Vector2(px, pz))
		inner.append(Vector2(px * 0.965, pz * 0.965))
	kit.extrude(outline, 0.0, 0.26, U.tone(sand, -0.3))
	kit.extrude(inner, 0.26, 0.38, sand)
	# Dunes along the edge, low so the ride stays easy to see.
	var dunes: Array[Vector4] = [Vector4(-6.6, -7.8, 2.4, 0.9), Vector4(6.0, -7.8, 2.4, 1.0), Vector4(-7.2, 1.5, 2.0, 0.8), Vector4(7.4, 3.6, 2.1, 0.85), Vector4(1.5, -8.0, 1.8, 0.7)]
	for i: int in dunes.size():
		var d: Vector4 = dunes[i]
		U.ball(kit, Vector3(d.x, 0.38, d.y), d.z, sand if i % 2 == 0 else U.tone(sand, 0.1), 10, 5, Vector3(1.2, d.w * 0.28, 0.9))
	# The hollow: a dark ring pit with a lip, where he sits.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.38, 0.5)), PackedVector2Array([Vector2(6.2, 0.0), Vector2(5.8, 0.2), Vector2(5.2, 0.22), Vector2(4.9, 0.1), Vector2(0.0, 0.1)]), 24, dark, true)
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0 + 0.2
		U.ball(kit, Vector3(cos(a) * 5.9, 0.62, 0.5 + sin(a) * 5.9), 0.6, U.tone(sand, 0.15), 7, 4, Vector3(1.0, 0.6, 1.0))
	# A wagon wheel half buried in the sand.
	var wc: Vector3 = Vector3(7.0, 1.55, 6.6)
	var tilt: Basis = Basis(Vector3.RIGHT, 1.3) * Basis(Vector3.UP, 0.6)
	U.torus(kit, Transform3D(tilt, wc), 1.4, 0.16, wood, 16, 5)
	U.torus(kit, Transform3D(tilt, wc), 0.38, 0.14, gold, 8, 4)
	for s: int in 6:
		var sa: float = TAU * float(s) / 6.0
		var dv: Vector3 = tilt * Vector3(cos(sa), 0.0, sin(sa))
		U.tube(kit, wc, wc + dv * 1.35, 0.1, 0.09, wood, 5, true)
	# Bones: a skull and a few ribs.
	var sk: Vector3 = Vector3(-6.6, 0.78, 5.4)
	U.ball(kit, sk, 0.6, bone, 9, 6, Vector3(1.2, 0.9, 1.0))
	U.ball(kit, sk + Vector3(0.7, -0.1, 0.1), 0.38, bone, 7, 5, Vector3(1.3, 0.8, 0.9))
	for e: float in [-1.0, 1.0]:
		U.ball(kit, sk + Vector3(0.25, 0.15, e * 0.3), 0.14, U.glow(U.SUN), 5, 4)
		U.tube(kit, sk + Vector3(-0.4, 0.3, e * 0.3), sk + Vector3(-1.2, 1.2, e * 0.7), 0.1, 0.05, bone, 5, true)
	for r: int in 4:
		var rp: Vector3 = Vector3(-4.4 - 0.7 * float(r), 0.4, 7.2 - 0.2 * float(r))
		U.tube(kit, rp, rp + Vector3(0.0, 0.9, 0.7), 0.1, 0.09, bone, 5, true)
		U.tube(kit, rp + Vector3(0.0, 0.9, 0.7), rp + Vector3(0.0, 0.2, 1.5), 0.09, 0.07, bone, 5, true)
	return 0.38
