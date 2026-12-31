# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Great pendulum: the pendulum of a giant grandfather clock. A tall orange case
## stands behind the swing with a glowing clock face, hands, big gears and an
## owl on the crown. The magenta arm swings in front of the face and the
## gondola at its end is a turning clock dial with 40 seats. 6 by 6 tiles.
## Paint: Base white (clock face, dial), Frame orange (case, frame), Trim gold,
## Arm magenta.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const AXLE: float = 13.0
const ARM: float = 10.0
const WALL_Z: float = -6.4


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var orange: Color = U.gloss(U.ORANGE)
	var magenta: Color = U.gloss(U.MAGENTA)
	var sun: Color = U.gloss(U.SUN)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var wood: Color = U.matte(E.WOOD)
	var navy: Color = U.gloss(U.NAVY)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	_floor(kit)
	_case(kit)
	var owl: MeshKit = MeshKit.new()
	_owl(owl)
	var o: Vector3 = Vector3(0.0, 22.0, WALL_Z - 1.1)
	for i: int in owl.verts.size():
		kit.verts.append(o + (owl.verts[i] - Vector3(0.0, 23.4, WALL_Z - 1.1)) * 0.62)
		kit.norms.append(owl.norms[i])
		kit.cols.append(owl.cols[i])
	# The front gate: two leaning legs at the front meet at the axle bearing.
	for sx: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(sx * 8.2, 0.42, 5.6)
		var top: Vector3 = Vector3(sx * 0.7, AXLE, 5.6)
		U.tube(kit, foot, top, 0.6, 0.38, orange, 8, true)
		U.tube(kit, foot.lerp(top, 0.3), foot.lerp(top, 0.36), 0.6, 0.6, gold, 8, true)
		for k: int in 8:
			U.bulb(kit, foot.lerp(top, 0.1 + 0.8 * float(k) / 7.0) + Vector3(0.0, 0.0, 0.6), 0.14, cols[k % 2])
		U.ball(kit, foot + Vector3(0.0, 0.1, 0.0), 0.8, white, 8, 4, Vector3(1.0, 0.45, 1.0))
	U.tube(kit, Vector3(-3.4, 4.4, 5.6), Vector3(3.4, 4.4, 5.6), 0.2, 0.2, steel, 6, true)
	kit.block(Vector3(-1.0, AXLE - 0.8, 5.0), Vector3(1.0, AXLE + 0.7, 6.2), orange, 0.1, 1)
	U.dome(kit, Vector3(0.0, AXLE + 0.7, 5.6), 0.8, gold, 10, 4)
	# The axle from the case wall to the front bearing.
	U.tube(kit, Vector3(0.0, AXLE, WALL_Z + 0.2), Vector3(0.0, AXLE, 5.6), 0.4, 0.4, steel, 8, true)
	# Face and hands.
	_face(kit)
	var hand_h: MeshKit = MeshKit.new()
	U.plate(hand_h, PackedVector2Array([Vector2(-0.3, -0.8), Vector2(0.3, -0.8), Vector2(0.2, 3.0), Vector2(0.0, 3.8), Vector2(-0.2, 3.0)]), 0.3, Transform3D.IDENTITY, navy)
	U.ball(hand_h, Vector3.ZERO, 0.55, gold, 8, 4)
	var hand_m: MeshKit = MeshKit.new()
	U.plate(hand_m, PackedVector2Array([Vector2(-0.22, -1.0), Vector2(0.22, -1.0), Vector2(0.12, 4.4), Vector2(0.0, 5.3), Vector2(-0.12, 4.4)]), 0.3, Transform3D.IDENTITY, navy)
	U.ball(hand_m, Vector3(0.0, 4.6, 0.0), 0.28, U.glow(U.SUN), 6, 3)
	ContentUtil.add_part(result, hand_h, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), 2.3), Vector3(0.0, AXLE, WALL_Z + 0.55)), -1, "spin", Vector3(0.0, 0.0, 1.0), -0.004, 0.0, 0.0)
	ContentUtil.add_part(result, hand_m, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -0.6), Vector3(0.0, AXLE, WALL_Z + 0.75)), -1, "spin", Vector3(0.0, 0.0, 1.0), -0.03, 0.0, 0.0)
	# Two big gears on the case, turning against each other.
	var g1: MeshKit = MeshKit.new()
	_gear(g1, 2.6, 3.2, 14, U.metal(U.GOLD), navy)
	ContentUtil.add_part(result, g1, Transform3D(Basis.IDENTITY, Vector3(-7.2, 5.4, WALL_Z + 0.5)), -1, "spin", Vector3(0.0, 0.0, 1.0), 0.07, 0.0, 0.0)
	var g2: MeshKit = MeshKit.new()
	_gear(g2, 1.8, 2.3, 10, U.metal(U.GOLD), navy)
	ContentUtil.add_part(result, g2, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), 0.15), Vector3(-3.05, 3.8, WALL_Z + 0.5)), -1, "spin", Vector3(0.0, 0.0, 1.0), -0.1, 0.0, 0.0)
	# The arm: two magenta beams, rungs, medallions and a counterweight.
	var arm_kit: MeshKit = MeshKit.new()
	for z2: float in [-1.3, 1.3]:
		U.tube(arm_kit, Vector3(0.0, 0.0, z2), Vector3(0.0, -ARM, z2), 0.4, 0.34, magenta, 8, true)
		U.tube(arm_kit, Vector3(0.0, 0.0, z2), Vector3(0.0, 3.0, z2), 0.34, 0.4, magenta, 8, true)
		for q: float in [-2.0, -5.0, -8.0]:
			U.tube(arm_kit, Vector3(0.0, q, z2), Vector3(0.0, q - 0.4, z2), 0.46, 0.46, gold, 8, true)
	for k2: int in 4:
		var ry: float = -2.0 - float(k2) * 2.0
		U.tube(arm_kit, Vector3(0.0, ry, -1.3), Vector3(0.0, ry, 1.3), 0.1, 0.1, steel, 5, true)
	for z3: float in [-2.1, 2.1]:
		U.tube(arm_kit, Vector3(0.0, 0.0, z3 - signf(z3) * 0.7), Vector3(0.0, 0.0, z3), 1.2, 1.2, gold, 12, true)
		U.star(arm_kit, Vector3(0.0, 0.0, z3 + signf(z3) * 0.12), 0.9, 0.45, 0.14, U.glow(U.SUN), 0.0 if z3 > 0.0 else PI)
	# The bob: a big gold disc over the axle, as on a real pendulum.
	U.tube(arm_kit, Vector3(0.0, 2.6, -1.3), Vector3(0.0, 2.6, 1.3), 1.5, 1.5, gold, 14, true)
	U.tube(arm_kit, Vector3(0.0, 2.6, 1.3), Vector3(0.0, 2.6, 1.4), 1.0, 1.0, U.glow(U.SUN), 12, true)
	U.tube(arm_kit, Vector3(0.0, 2.6, -1.3), Vector3(0.0, 2.6, -1.4), 1.0, 1.0, U.glow(U.SUN), 12, true)
	var arm_i: int = ContentUtil.add_part(result, arm_kit, Transform3D(Basis.IDENTITY, Vector3(0.0, AXLE, 0.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.14, 0.8, 0.0)
	# The gondola: a clock dial. White and orange sectors, twelve glowing hour
	# marks, a gold rim, hands in the middle, and the seats round it.
	var gon: MeshKit = MeshKit.new()
	var r: float = 4.3
	U.sectors(gon, 0.4, 0.0, r - 0.2, white, orange, 24)
	U.annulus(gon, 0.41, r - 0.9, r - 0.6, magenta, 20)
	gon.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -1.3), Vector2(1.0, -1.1), Vector2(2.4, -0.6), Vector2(r - 0.1, 0.0), Vector2(r, 0.4)]), 20, orange, true)
	U.torus(gon, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.4, 0.0)), r, 0.16, gold, 20, 5)
	for h: int in 12:
		var a: float = TAU * float(h) / 12.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		U.bx(gon, Transform3D(Basis(Vector3.UP, -a), dir * (r + 0.25) + Vector3(0.0, 0.25, 0.0)), Vector3(0.28, 0.12, 0.1), U.glow(U.SUN) if h % 3 != 0 else U.glow(U.PINK))
	U.dome(gon, Vector3(0.0, 0.4, 0.0), 0.8, gold, 10, 4)
	U.plate(gon, PackedVector2Array([Vector2(-0.1, 0.0), Vector2(0.1, 0.0), Vector2(0.05, 0.9), Vector2(-0.05, 0.9)]), 0.1, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0)), navy)
	U.ball(gon, Vector3(0.0, 1.3, 0.0), 0.22, U.glow(U.WARM), 6, 3)
	U.railing_ring(gon, 0.4, r - 0.3, 0.7, 16, white, orange)
	var gon_seats: Array[Transform3D] = []
	for ring: Vector2 in [Vector2(3.4, 24.0), Vector2(2.1, 16.0)]:
		for i: int in int(ring.y):
			var a2: float = TAU * float(i) / ring.y
			var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
			var yaw: Basis = ContentUtil.yaw_forward(out)
			var at: Vector3 = out * ring.x + Vector3(0.0, 0.62, 0.0)
			U.seat(gon, Transform3D(yaw, at), magenta if i % 2 == 0 else white, steel, 0.5 if ring.x > 2.5 else 0.42)
			gon_seats.append(Transform3D(yaw, at))
	var gon_i: int = ContentUtil.add_part(result, gon, Transform3D(Basis.IDENTITY, Vector3(0.0, -ARM - 0.4, 0.0)), arm_i, "spin", Vector3.UP, 0.7, 0.0, 0.0)
	for s: Transform3D in gon_seats:
		ContentUtil.add_seat(result, gon_i, s)
	# Sign by the steps.
	U.sign_board(kit, Vector3(-4.2, 0.42, 9.6), 0.0, 3.2, 0.8, U.matte(U.NAVY), gold, cols[0], steel)
	U.star(kit, Vector3(-4.2, 0.42 + 1.47, 9.72), 0.4, 0.18, 0.08, U.glow(U.SUN), 0.0)
	result.lights = [Vector3(0.0, AXLE, WALL_Z + 1.0), Vector3(0.0, 24.0, WALL_Z + 1.0), Vector3(-8.0, 3.0, 9.0), Vector3(8.0, 3.0, 9.0)]
	E.idle_all(result)
	var _w: Color = wood
	var _s: Color = sun
	return ContentUtil.finish(result, kit)


## The floor: a parquet of two woods with a big brass gear inlaid in the middle,
## a brass edge and steps at the front.
static func _floor(kit: MeshKit) -> void:
	var wood_a: Color = U.matte(E.WOOD)
	var wood_b: Color = U.matte(E.WOOD_L)
	var gold: Color = U.metal(U.GOLD)
	kit.block(Vector3(-11.6, 0.0, -11.6), Vector3(11.6, 0.3, 11.6), U.gloss(U.NAVY), 0.1, 1)
	for i: int in 8:
		for j: int in 8:
			var col: Color = wood_a if (i + j) % 2 == 0 else wood_b
			kit.block(Vector3(-11.2 + 2.8 * float(i), 0.3, -11.2 + 2.8 * float(j)), Vector3(-8.6 + 2.8 * float(i), 0.4, -8.6 + 2.8 * float(j)), col, 0.0)
	kit.extrude(E.gear_outline(5.0, 5.9, 20), 0.0, 0.1, gold, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)))
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0)), 3.6, 0.1, gold, 20, 3)
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0
		U.bulb(kit, Vector3(cos(a), 0.0, sin(a)) * 4.4 + Vector3(0.0, 0.56, 0.0), 0.13, U.glow(U.SUN) if k % 3 else U.glow(U.PINK))
	U.stairs(kit, Vector3(0.0, 0.0, 12.0), 0.0, 3.6, 2, 0.2, 0.5, U.gloss(U.WARM), gold)


## The case: a tall orange cabinet behind the swing with a crown, side
## columns and a base.
static func _case(kit: MeshKit) -> void:
	var orange: Color = U.gloss(U.ORANGE)
	var gold: Color = U.metal(U.GOLD)
	var dark: Color = U.tone(orange, -0.3)
	var z0: float = WALL_Z - 2.2
	var z1: float = WALL_Z
	kit.block(Vector3(-9.2, 0.4, z0), Vector3(9.2, 3.2, z1 + 0.5), dark, 0.12, 1)
	kit.block(Vector3(-9.6, 3.2, z0 - 0.1), Vector3(9.6, 3.6, z1 + 0.7), gold, 0.06, 1)
	kit.block(Vector3(-8.6, 3.6, z0), Vector3(8.6, 19.8, z1), orange, 0.1, 1)
	# The back of the case: two tall door panels in a gold frame, with hinges,
	# a keyhole and a ring of small lamps.
	for dx: float in [-4.2, 4.2]:
		kit.block(Vector3(dx - 3.3, 4.6, z0 - 0.08), Vector3(dx + 3.3, 18.6, z0 + 0.05), dark, 0.05, 1)
		kit.block(Vector3(dx - 3.5, 4.4, z0 - 0.14), Vector3(dx + 3.5, 4.8, z0 + 0.0), gold, 0.03, 1)
		kit.block(Vector3(dx - 3.5, 18.4, z0 - 0.14), Vector3(dx + 3.5, 18.8, z0 + 0.0), gold, 0.03, 1)
		kit.block(Vector3(dx - 3.5, 4.4, z0 - 0.14), Vector3(dx - 3.1, 18.8, z0 + 0.0), gold, 0.03, 1)
		kit.block(Vector3(dx + 3.1, 4.4, z0 - 0.14), Vector3(dx + 3.5, 18.8, z0 + 0.0), gold, 0.03, 1)
		U.ball(kit, Vector3(dx - signf(dx) * 0.7, 11.0, z0 - 0.3), 0.35, gold, 6, 3)
		U.ball(kit, Vector3(dx - signf(dx) * 0.7, 10.2, z0 - 0.25), 0.18, U.glow(U.SUN), 5, 3)
		for hy: float in [6.5, 16.5]:
			U.tube(kit, Vector3(dx + signf(dx) * 3.3, hy, z0 - 0.2), Vector3(dx + signf(dx) * 3.3, hy + 0.9, z0 - 0.2), 0.16, 0.16, gold, 5, true)
	# Side columns, fluted with gold rings, and a cornice.
	for sx: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx * 8.9, 3.6, z1 + 0.1), Vector3(sx * 8.9, 20.0, z1 + 0.1), 0.8, 0.8, orange, 10, true)
		for h: float in [5.0, 9.0, 13.0, 17.0]:
			U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(sx * 8.9, h, z1 + 0.1)), 0.84, 0.12, gold, 10, 3)
		U.ball(kit, Vector3(sx * 8.9, 20.5, z1 + 0.1), 0.95, gold, 8, 4)
		U.bulb_row(kit, Vector3(sx * 8.9 + 0.0, 4.0, z1 + 0.95), Vector3(sx * 8.9, 19.6, z1 + 0.95), 10, 0.14, E.cl([U.glow(U.SUN), U.glow(U.PINK)]))
	kit.block(Vector3(-9.6, 19.8, z0 - 0.2), Vector3(9.6, 20.4, z1 + 0.8), gold, 0.06, 1)
	# The crown: a half round pediment with a gold edge.
	var arc: PackedVector2Array = PackedVector2Array()
	for k: int in 13:
		var a: float = PI * float(k) / 12.0
		arc.append(Vector2(cos(a) * 7.0, 20.4 + sin(a) * 1.7))
	U.plate(kit, arc, 2.2, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z1 - 1.1)), orange)
	for k2: int in 12:
		var a0: float = PI * float(k2) / 12.0
		var a1: float = PI * float(k2 + 1) / 12.0
		U.tube(kit, Vector3(cos(a0) * 7.0, 20.4 + sin(a0) * 1.7, z1 + 0.1), Vector3(cos(a1) * 7.0, 20.4 + sin(a1) * 1.7, z1 + 0.1), 0.2, 0.2, gold, 4, true)
		if k2 % 2 == 0:
			U.bulb(kit, Vector3(cos(a0) * 6.4, 20.4 + sin(a0) * 1.4, z1 + 0.3), 0.14, U.glow(U.SUN))
	# A little round window in the crown, glowing like a moon.
	U.tube(kit, Vector3(0.0, 21.0, z1 + 0.1), Vector3(0.0, 21.0, z1 + 0.25), 0.9, 0.9, U.glow(U.WARM), 14, true)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 21.0, z1 + 0.2)), 0.95, 0.12, gold, 14, 3)


static func _face(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var navy: Color = U.gloss(U.NAVY)
	var fz: float = WALL_Z + 0.02
	var fx: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, AXLE, fz + 0.05))
	kit.cylinder(Vector3(0.0, AXLE, fz), Vector3(0.0, AXLE, fz + 0.3), 6.4, 6.4, 24, white, true, true)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, AXLE, fz + 0.3)), 6.4, 0.28, gold, 24, 5)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, AXLE, fz + 0.32)), 4.0, 0.08, gold, 20, 3)
	for h: int in 12:
		var a: float = TAU * float(h) / 12.0 - PI * 0.5
		var c: Vector3 = Vector3(cos(a) * 5.3, AXLE - sin(a) * 5.3 * -1.0, fz + 0.38)
		c = Vector3(cos(a) * 5.3, AXLE + sin(a) * 5.3, fz + 0.38)
		var big: bool = h % 3 == 0
		U.bx(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), a + PI * 0.5), c), Vector3(0.14 if not big else 0.28, 0.5 if not big else 0.62, 0.1), U.glow(U.SUN) if not big else U.glow(U.PINK))
	var _f: Transform3D = fx
	var _n: Color = navy


static func _owl(kit: MeshKit) -> void:
	var brown: Color = U.matte(E.WOOD)
	var cream: Color = U.gloss(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var p: Vector3 = Vector3(0.0, 23.4, WALL_Z - 1.1)
	# Body, belly, head, wings, ear tufts, beak and two big glowing eyes.
	U.ball(kit, p + Vector3(0.0, 1.2, 0.0), 1.9, brown, 10, 6, Vector3(1.0, 1.25, 0.95))
	U.ball(kit, p + Vector3(0.0, 0.9, 0.9), 1.3, cream, 9, 5, Vector3(0.95, 1.1, 0.5))
	U.ball(kit, p + Vector3(0.0, 3.9, 0.1), 1.45, brown, 10, 6, Vector3(1.15, 0.9, 0.95))
	for sx: float in [-1.0, 1.0]:
		kit.tri_flat(p + Vector3(sx * 1.8, 2.8, 0.1), p + Vector3(sx * 2.7, 0.3, -0.2), p + Vector3(sx * 1.6, 0.1, 0.4), U.tone(brown, -0.2), Vector3(sx, 0.0, 0.5))
		kit.tri_flat(p + Vector3(sx * 1.8, 2.8, 0.1), p + Vector3(sx * 1.6, 0.1, 0.4), p + Vector3(sx * 2.7, 0.3, -0.2), U.tone(brown, -0.2), Vector3(-sx, 0.0, -0.5))
		kit.tri_flat(p + Vector3(sx * 0.7, 5.0, 0.0), p + Vector3(sx * 1.5, 5.0, 0.0), p + Vector3(sx * 1.4, 6.1, 0.0), brown, Vector3(0.0, 0.0, 1.0))
		kit.tri_flat(p + Vector3(sx * 0.7, 5.0, 0.0), p + Vector3(sx * 1.4, 6.1, 0.0), p + Vector3(sx * 1.5, 5.0, 0.0), brown, Vector3(0.0, 0.0, -1.0))
		U.ball(kit, p + Vector3(sx * 0.75, 4.1, 1.05), 0.62, U.gloss(U.WHITE), 8, 4)
		U.ball(kit, p + Vector3(sx * 0.75, 4.1, 1.45), 0.4, U.glow(U.SUN), 7, 4)
		U.ball(kit, p + Vector3(sx * 0.75, 4.1, 1.78), 0.18, U.matte(U.NAVY), 5, 3)
		U.tube(kit, p + Vector3(sx * 0.6, 0.0, 0.3), p + Vector3(sx * 0.6, -1.2, 0.5), 0.2, 0.2, gold, 4, false)
	kit.tri_flat(p + Vector3(-0.3, 3.7, 1.6), p + Vector3(0.3, 3.7, 1.6), p + Vector3(0.0, 3.1, 2.1), gold, Vector3(0.0, 0.0, 1.0))
	kit.tri_flat(p + Vector3(-0.3, 3.7, 1.6), p + Vector3(0.0, 3.1, 2.1), p + Vector3(0.3, 3.7, 1.6), gold, Vector3(0.0, 0.0, -1.0))


static func _gear(kit: MeshKit, r_root: float, r_tip: float, teeth: int, col: Color, hole: Color) -> void:
	U.plate(kit, E.gear_outline(r_root, r_tip, teeth), 0.5, Transform3D.IDENTITY, col)
	for k: int in 5:
		var a: float = TAU * float(k) / 5.0
		U.tube(kit, Vector3(cos(a), sin(a), 0.0) * r_root * 0.6, Vector3(cos(a), sin(a), 0.55) * r_root * 0.6, r_root * 0.2, r_root * 0.2, hole, 6, true)
	U.tube(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.7), r_root * 0.25, r_root * 0.25, U.gloss(U.ORANGE), 8, true)
	U.ball(kit, Vector3(0.0, 0.0, 0.8), r_root * 0.12, U.glow(U.SUN), 6, 3)
