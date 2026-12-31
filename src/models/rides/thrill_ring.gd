# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Rising ring: a sunrise. The wheel is the sun, with a crown of rays, and it
## climbs on its boom out of a sea of clouds while a half sun glows on the
## horizon behind it. 8 pods of 5 seats, 5 by 5 tiles.
## Paint: Ring orange, Seats violet, Trim gold, Tower sky blue.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const HUB_Y: float = 7.8
const SUN_Z: float = -8.7


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var sky: Color = U.gloss(U.SKY)
	var orange: Color = U.gloss(U.ORANGE)
	var violet: Color = U.gloss(U.VIOLET)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.ORANGE)]
	var deck: float = _clouds(kit)
	_horizon(kit, deck)
	_rainbow(kit, deck)
	# Two leaning legs form a gate, with the boom axle between their tops.
	for sx: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(sx * 3.8, deck, 0.0)
		var top: Vector3 = Vector3(sx * 1.4, HUB_Y, 0.0)
		U.tube(kit, foot, top, 0.6, 0.42, sky, 12, true)
		U.tube(kit, foot + Vector3(0.0, 0.0, 1.3), top, 0.36, 0.3, sky, 10, true)
		U.tube(kit, foot + Vector3(0.0, 0.0, -1.3), top, 0.36, 0.3, sky, 10, true)
		for t: float in [0.2, 0.5]:
			U.tube(kit, foot.lerp(top, t), foot.lerp(top, t + 0.05), 0.6 - 0.15 * t, 0.6 - 0.15 * (t + 0.05), white, 12, true)
		for k: int in 9:
			U.bulb(kit, foot.lerp(top, 0.1 + 0.8 * float(k) / 8.0) + Vector3(0.0, 0.0, 0.62), 0.13, cols[k % 2])
		kit.block(Vector3(sx * 1.4 - 0.65, HUB_Y - 0.65, -0.65), Vector3(sx * 1.4 + 0.65, HUB_Y + 0.6, 0.65), orange, 0.12, 1)
		U.dome(kit, Vector3(sx * 1.4, HUB_Y + 0.6, 0.0), 0.6, gold, 12, 5)
	U.tube(kit, Vector3(-1.5, HUB_Y, 0.0), Vector3(1.5, HUB_Y, 0.0), 0.34, 0.34, steel, 12, true)
	var boom: MeshKit = MeshKit.new()
	U.tube(boom, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.8, 0.0), 0.8, 0.8, orange, 16, true)
	U.torus(boom, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 0.8, 0.12, gold, 16, 5)
	var tilt: int = ContentUtil.add_part(result, boom, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "swing", Vector3.RIGHT, 0.08, 1.3, 0.0)
	var wheel: MeshKit = MeshKit.new()
	var wy: float = 0.8
	# Hub: a round sun with a gold dome and a glowing face.
	U.sectors(wheel, wy + 0.1, 0.0, 2.4, violet, sky, 16)
	U.wall(wheel, wy, wy + 0.1, 2.4, white, 16)
	U.torus(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, wy + 0.1, 0.0)), 2.4, 0.14, gold, 20, 5)
	U.dome(wheel, Vector3(0.0, wy + 0.1, 0.0), 1.2, U.glow(U.SUN), 14, 6)
	U.torus(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, wy + 0.5, 0.0)), 1.0, 0.1, gold, 16, 4)
	U.star(wheel, Vector3(0.0, wy + 1.55, 0.0), 0.7, 0.32, 0.14, gold, 0.0, 8)
	var rim_r: float = 5.9
	U.torus(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, wy + 0.05, 0.0)), rim_r, 0.2, orange, 32, 6)
	U.torus(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, wy + 0.05, 0.0)), 3.5, 0.12, white, 24, 5)
	# The crown: sixteen rays outside the rim, orange and glowing in turn.
	for r: int in 16:
		var ra: float = TAU * (float(r) + 0.5) / 16.0
		var rd: Vector3 = Vector3(cos(ra), 0.0, sin(ra))
		var rt: Vector3 = Vector3(-rd.z, 0.0, rd.x)
		var tip: float = 7.9 if r % 2 == 0 else 7.2
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(rd.x * 6.35 + rt.x * 0.55, rd.z * 6.35 + rt.z * 0.55),
			Vector2(rd.x * tip, rd.z * tip),
			Vector2(rd.x * 6.35 - rt.x * 0.55, rd.z * 6.35 - rt.z * 0.55)])
		wheel.extrude(pts, wy - 0.1, wy + 0.2, U.glow(U.SUN) if r % 2 == 0 else orange, Transform3D.IDENTITY)
	for b: int in 32:
		var ba: float = TAU * float(b) / 32.0
		U.bulb(wheel, Vector3(cos(ba), 0.0, sin(ba)) * (rim_r + 0.18) + Vector3(0.0, wy + 0.3, 0.0), 0.1, cols[b % 2])
	var seats: Array[Transform3D] = []
	var pod_cols: Array[Color] = [orange, sky, violet]
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var tangent: Vector3 = Vector3(-out.z, 0.0, out.x)
		var yaw: Basis = ContentUtil.yaw_forward(out)
		U.tube(wheel, out * 2.1 + Vector3(0.0, wy + 0.1, 0.0), out * 5.5 + Vector3(0.0, wy + 0.1, 0.0), 0.16, 0.16, steel, 6, true)
		var pos: Vector3 = out * 5.6 + Vector3(0.0, wy - 0.05, 0.0)
		var pc: Color = pod_cols[i % 3]
		wheel.box(Transform3D(yaw, pos), Vector3(1.6, 0.1, 0.62), pc, 0.04, 1)
		wheel.box(Transform3D(yaw, pos - out * 0.1 + Vector3(0.0, -0.18, 0.0)), Vector3(1.4, 0.1, 0.5), white, 0.04, 1)
		wheel.box(Transform3D(yaw, pos - out * 0.55 + Vector3(0.0, 0.5, 0.0)), Vector3(1.6, 0.55, 0.07), pc, 0.04, 1)
		for sgn: float in [-1.0, 1.0]:
			wheel.box(Transform3D(yaw, pos + tangent * sgn * 1.6 + Vector3(0.0, 0.3, 0.0)), Vector3(0.07, 0.3, 0.6), white)
			U.bulb(wheel, pos - out * 0.55 + tangent * sgn * 1.58 + Vector3(0.0, 1.1, 0.0), 0.12, cols[i % 2])
		U.tube(wheel, pos + out * 0.55 + tangent * -1.55 + Vector3(0.0, 0.1, 0.0), pos + out * 0.55 + tangent * -1.55 + Vector3(0.0, 0.7, 0.0), 0.04, 0.04, steel, 4, false)
		U.tube(wheel, pos + out * 0.55 + tangent * 1.55 + Vector3(0.0, 0.1, 0.0), pos + out * 0.55 + tangent * 1.55 + Vector3(0.0, 0.7, 0.0), 0.04, 0.04, steel, 4, false)
		U.tube(wheel, pos + out * 0.55 + tangent * -1.55 + Vector3(0.0, 0.7, 0.0), pos + out * 0.55 + tangent * 1.55 + Vector3(0.0, 0.7, 0.0), 0.04, 0.04, steel, 4, false)
		for k2: int in 5:
			var off: Vector3 = tangent * (-1.2 + 0.6 * float(k2))
			var xf: Transform3D = Transform3D(yaw, pos + off + Vector3(0.0, 0.12, 0.0))
			U.seat(wheel, xf, pc if k2 % 2 == 0 else white, steel, 0.46, false)
			seats.append(xf)
	var wheel_i: int = ContentUtil.add_part(result, wheel, Transform3D.IDENTITY, tilt, "spin", Vector3.UP, 0.9, 0.0, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, wheel_i, s)
	U.sign_board(kit, Vector3(-4.8, deck, 7.4), 0.5, 3.0, 0.8, U.matte(U.NAVY), gold, cols[0], steel)
	U.star(kit, Vector3(-4.8 + sin(0.5) * 0.12, deck + 1.47, 7.4 + cos(0.5) * 0.12), 0.38, 0.17, 0.08, U.glow(U.SUN), 0.5, 8)
	result.lights = [Vector3(0.0, HUB_Y + 1.0, 0.0), Vector3(0.0, 4.0, SUN_Z + 1.0)]
	E.idle_all(result)
	return ContentUtil.finish(result, kit)


## A sea of clouds: a low white bank, a higher one inside it, puffs round the
## edge and a few drifting out. Returns the deck height.
static func _clouds(kit: MeshKit) -> float:
	var cloud: Color = U.matte(U.WARM)
	var shade: Color = U.matte("cfe3ff")
	var pink: Color = U.matte(U.PINK)
	var gold: Color = U.metal(U.GOLD)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.2, 0.0), Vector2(9.2, 0.5), Vector2(8.6, 0.9)]), 24, shade, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(8.6, 0.9), Vector2(7.6, 1.15), Vector2(0.0, 1.2)]), 24, cloud, false)
	for k: int in 18:
		var a: float = TAU * float(k) / 18.0
		var rr: float = 7.9 + 0.3 * sin(float(k) * 2.3)
		var big: float = 1.2 + 0.4 * sin(float(k) * 1.7)
		U.ball(kit, Vector3(cos(a) * rr, 0.7, sin(a) * rr), big, cloud if k % 3 else pink, 8, 4, Vector3(1.0, 0.7, 1.0))
		U.ball(kit, Vector3(cos(a + 0.1) * (rr - 1.4), 1.2, sin(a + 0.1) * (rr - 1.4)), big * 0.7, cloud, 8, 4, Vector3(1.0, 0.6, 1.0))
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.25, 0.0)), 7.4, 0.1, gold, 24, 3)
	# Low drifts on the deck, kept clear of the legs and the steps.
	for k3: int in 14:
		var a3: float = TAU * (float(k3) + 0.4) / 14.0
		var r3: float = 5.4 + 1.3 * sin(float(k3) * 2.9)
		var p3: Vector3 = Vector3(cos(a3) * r3, 1.15, sin(a3) * r3)
		if absf(p3.x) < 5.0 and absf(p3.z) < 2.0 or (p3.z > 8.0 and absf(p3.x) < 2.6):
			continue
		U.ball(kit, p3, 1.1 + 0.3 * sin(float(k3)), cloud if k3 % 4 else shade, 8, 4, Vector3(1.0, 0.4, 1.0))
	U.stairs(kit, Vector3(0.0, 0.0, 9.6), 0.0, 3.0, 4, 0.3, 0.6, cloud, gold)
	return 1.2


## The half sun on the horizon behind the ride, with a fan of rays.
static func _horizon(kit: MeshKit, deck: float) -> void:
	var sun: Color = U.glow(U.CORAL)
	var ray_a: Color = U.glow(U.ORANGE)
	var ray_b: Color = U.metal(U.GOLD)
	var c: Vector3 = Vector3(0.0, deck - 0.2, SUN_Z)
	var disc: PackedVector2Array = PackedVector2Array()
	for k: int in 17:
		var a: float = PI * float(k) / 16.0
		disc.append(Vector2(cos(a) * 4.8, sin(a) * 4.8))
	U.plate(kit, disc, 0.5, Transform3D(Basis.IDENTITY, c), sun)
	for r: int in 13:
		var a2: float = PI * (float(r) + 0.5) / 13.0
		var d: Vector2 = Vector2(cos(a2), sin(a2))
		var t: Vector2 = Vector2(-d.y, d.x)
		var tip: float = 9.2 if r % 2 == 0 else 8.0
		var pts: PackedVector2Array = PackedVector2Array([d * 5.3 - t * 0.5, d * tip, d * 5.3 + t * 0.5])
		U.plate(kit, pts, 0.4, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.0, 0.0)), ray_a if r % 2 == 0 else ray_b)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0.0, 0.0, 0.3)), 4.9, 0.14, ray_b, 24, 4)
	# Cloud puffs hide the lower edge of the sun.
	for k2: int in 9:
		var x: float = -8.0 + 2.0 * float(k2)
		U.ball(kit, Vector3(x, deck + 0.3, SUN_Z + 0.4), 1.5 + 0.4 * sin(float(k2)), U.matte(U.WARM), 8, 4, Vector3(1.0, 0.8, 0.9))


## A small rainbow by the steps: six bands on an arch.
static func _rainbow(kit: MeshKit, deck: float) -> void:
	var bands: Array[Color] = [U.gloss(U.RED), U.gloss(U.ORANGE), U.gloss(U.SUN), U.gloss(U.MINT), U.gloss(U.SKY), U.gloss(U.VIOLET)]
	for b: int in bands.size():
		var r: float = 3.6 - 0.34 * float(b)
		for k: int in 10:
			var a0: float = PI * float(k) / 10.0
			var a1: float = PI * float(k + 1) / 10.0
			var p0: Vector3 = Vector3(5.8 + cos(a0) * r, deck + sin(a0) * r * 0.9, 7.0)
			var p1: Vector3 = Vector3(5.8 + cos(a1) * r, deck + sin(a1) * r * 0.9, 7.0)
			U.tube(kit, p0, p1, 0.2, 0.2, bands[b], 5, true)
