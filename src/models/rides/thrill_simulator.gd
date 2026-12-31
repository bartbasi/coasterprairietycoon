# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Motion simulator: a retro space pod on three hydraulic legs, with a ringed
## planet on its roof and a big windshield. The pod tilts. 8 seats in two rows
## of 4 inside, 2 by 2 tiles. It rolls and pitches hard on its legs. A star
## tunnel glows in the windshield and a round marquee stands at the front. Palette: sky blue, coral, sun yellow, with
## white, gold and a violet planet.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var sky: Color = U.gloss(U.SKY)
	var coral: Color = U.gloss(U.CORAL)
	var sun: Color = U.gloss(U.SUN)
	var white: Color = U.gloss(U.WHITE)
	var violet: Color = U.gloss(U.VIOLET)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.WARM)
	var cols: Array[Color] = [bulb_a, bulb_b]
	var pal: Dictionary = {"a": coral, "b": sky, "c": sun, "bulb": bulb_a, "gold": bulb_b}
	var deck: float = U.round_base(kit, 3.8, pal, 1, 24, 0.0, 3, true, PI * 0.1, false, false)
	var pivot_y: float = 3.3
	# Three hydraulic legs: a steel piston in a colored sleeve, with a ball joint.
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + PI * 0.5 + PI / 3.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var foot: Vector3 = dir * 2.5 + Vector3(0.0, deck, 0.0)
		var head: Vector3 = dir * 1.1 + Vector3(0.0, pivot_y - 0.3, 0.0)
		U.ball(kit, foot, 0.34, white, 10, 5, Vector3(1.0, 0.6, 1.0))
		U.tube(kit, foot, foot.lerp(head, 0.5), 0.26, 0.24, sun, 10, true)
		U.tube(kit, foot.lerp(head, 0.45), head, 0.12, 0.12, steel, 8, true)
		U.tube(kit, foot.lerp(head, 0.1), foot.lerp(head, 0.16), 0.3, 0.3, coral, 10, true)
		U.ball(kit, head, 0.2, gold, 8, 6)
	# A glowing hub ring under the pod.
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 0.1, 0.0)), 1.3, 0.14, U.glow(U.SKY), 18, 5)
	# Boarding steps at the back and a small landing.
	kit.block(Vector3(-0.65, pivot_y - 0.6, 0.95), Vector3(0.65, pivot_y - 0.45, 1.3), white, 0.0)
	U.stairs(kit, Vector3(0.0, deck, 3.45), 0.0, 1.1, 6, 0.4, 0.36, sun, white)
	# The pod, laid along Z with its windshield toward -Z.
	var pod: MeshKit = MeshKit.new()
	var lay: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.0), Vector3(0.0, 1.4, 0.0))
	# Lathe axis is local Y; after turning by +90 about X, local +Y maps to +Z.
	# Profile runs from the nose (-Z) to the tail, so build it tail first in Y.
	var prof: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -2.9), Vector2(0.9, -2.8), Vector2(1.45, -2.4), Vector2(1.75, -1.6), Vector2(1.85, -0.6),
		Vector2(1.85, 1.0), Vector2(1.7, 1.9), Vector2(1.3, 2.45), Vector2(0.7, 2.75), Vector2(0.0, 2.85)])
	pod.lathe(lay, prof, 24, sky, true, 0.0, PackedColorArray(), 40.0)
	# Colored belt rings.
	for yb: float in [-0.9, 1.3]:
		var rb: float = 1.855
		pod.lathe(lay, PackedVector2Array([Vector2(rb, yb), Vector2(rb, yb + 0.35)]), 24, coral if yb < 0.0 else white, false)
	# Windshield: a big glass dome on the nose.
	pod.lathe(lay, PackedVector2Array([Vector2(0.0, -3.15), Vector2(0.6, -3.0), Vector2(1.1, -2.7), Vector2(1.4, -2.3), Vector2(1.5, -2.0)]), 20, U.glass(U.SKY), true)
	U.torus(pod, Transform3D(lay.basis, lay.origin + lay.basis * Vector3(0.0, -2.0, 0.0)), 1.5, 0.09, gold, 20, 5)
	# Portholes on both sides.
	for sx: float in [-1.0, 1.0]:
		for pz: float in [-0.2, 0.9, 2.0]:
			var p: Vector3 = Vector3(sx * 1.84, 1.5, pz)
			U.tube(pod, p, p + Vector3(sx * 0.08, 0.0, 0.0), 0.3, 0.3, gold, 12, true)
			U.tube(pod, p + Vector3(sx * 0.02, 0.0, 0.0), p + Vector3(sx * 0.11, 0.0, 0.0), 0.22, 0.22, U.glass(U.SKY), 12, true)
	# Fins at the tail and a nose beacon.
	for k2: int in 3:
		var fa: float = TAU * float(k2) / 3.0 + PI * 0.5
		var radial: Vector3 = Vector3(cos(fa), sin(fa), 0.0)
		var fin: PackedVector2Array = PackedVector2Array([Vector2(1.0, 1.75), Vector2(2.6, 1.75), Vector2(3.0, 3.0), Vector2(2.5, 3.0)])
		U.plate(pod, fin, 0.16, Transform3D(Basis(Vector3.BACK, radial, Vector3.BACK.cross(radial)), Vector3(0.0, 1.4, 0.0)), coral)
	U.ball(pod, Vector3(0.0, 1.4, -3.25), 0.1, U.glow(U.SUN), 6, 4)
	# A star tunnel glowing inside the windshield: rings that shrink away.
	var ring_cols: Array[Color] = [U.glow(U.SKY), U.glow(U.VIOLET), U.glow(U.PINK), U.glow(U.SUN)]
	for k6: int in 5:
		var rz: float = -2.1 - 0.2 * float(k6)
		U.torus(pod, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 1.4, rz)), 1.2 - 0.2 * float(k6), 0.07, ring_cols[k6 % 4], 18, 4)
	U.star(pod, Vector3(0.0, 1.4, -3.0), 0.5, 0.22, 0.06, U.glow(U.WARM), 0.0, 5, PI * 0.5)
	# The planet on a short mast, with a gold ring and a bulb orbit.
	var pc: Vector3 = Vector3(0.0, 4.55, 0.0)
	U.tube(pod, Vector3(0.0, 3.0, 0.0), pc, 0.12, 0.1, steel, 8, true)
	U.ball(pod, pc + Vector3(0.0, 0.9, 0.0), 1.25, violet, 16, 11)
	var tilt: Basis = Basis(Vector3.BACK, 0.38)
	# The ring and its three moons turn round the planet.
	var orbit: MeshKit = MeshKit.new()
	U.torus(orbit, Transform3D(tilt, Vector3.ZERO), 2.1, 0.12, gold, 28, 5)
	U.torus(orbit, Transform3D(tilt, Vector3.ZERO), 2.45, 0.07, sun, 28, 4)
	for k3: int in 3:
		var ma: float = TAU * float(k3) / 3.0
		U.ball(orbit, tilt * Vector3(cos(ma) * 2.45, 0.0, sin(ma) * 2.45), 0.26, U.glow(U.SUN) if k3 % 2 == 0 else coral, 8, 5)
	# Light bars along the pod's flanks, glowing at night.
	for sx3: float in [-1.0, 1.0]:
		for by: float in [0.65, 2.15]:
			U.tube(pod, Vector3(sx3 * 1.72, by, -1.8), Vector3(sx3 * 1.72, by, 2.0), 0.06, 0.06, U.glow(U.SKY), 6, true)
	# Floor of the cabin and a roof hatch ring so the seats have somewhere to sit.
	pod.block(Vector3(-1.15, 0.0, -1.9), Vector3(1.15, 0.12, 2.0), steel, 0.0)
	# A swivel collar on the legs rolls sideways, and the pod pitches on it.
	var swivel: MeshKit = MeshKit.new()
	U.torus(swivel, Transform3D(Basis.IDENTITY, Vector3.ZERO), 1.25, 0.17, gold, 18, 5)
	for k5: int in 6:
		var sa: float = TAU * float(k5) / 6.0
		U.ball(swivel, Vector3(cos(sa) * 1.25, 0.2, sin(sa) * 1.25), 0.1, U.glow(U.SUN) if k5 % 2 == 0 else U.glow(U.SKY), 6, 4)
	var roll: int = ContentUtil.add_part(result, swivel, Transform3D(Basis.IDENTITY, Vector3(0.0, pivot_y, 0.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.31, 0.4, 0.0)
	var part: int = ContentUtil.add_part(result, pod, Transform3D.IDENTITY, roll, "swing", Vector3.RIGHT, 0.5, 0.5, 0.0)
	ContentUtil.add_part(result, orbit, Transform3D(Basis.IDENTITY, pc + Vector3(0.0, 0.9, 0.0)), part, "spin", Vector3.UP, 1.2, 0.0, 0.0)
	for row: int in 2:
		for k4: int in 4:
			ContentUtil.add_seat(result, part, Transform3D(Basis.IDENTITY, Vector3(-1.05 + 0.7 * float(k4), 0.5, -1.0 + 1.2 * float(row))))
	_bay(result, kit, deck)
	_marquee(kit, deck)
	U.sign_board(kit, Vector3(-2.2, deck, 3.4), 0.5, 2.0, 0.6, U.matte(U.NAVY), gold, bulb_a, steel)
	U.star(kit, Vector3(-2.2 + sin(0.5) * 0.1, deck + 0.97, 3.4 + cos(0.5) * 0.1), 0.3, 0.13, 0.07, U.glow(U.SUN), 0.5)
	result.lights = [Vector3(0.0, pivot_y + 4.0, 0.0), Vector3(0.0, 1.5, 3.5), Vector3(0.0, deck + 2.2, -3.6), Vector3(3.5, deck + 5.5, 0.0), Vector3(2.8, deck + 0.8, 2.0), Vector3(-2.8, deck + 0.8, 2.0), Vector3(0.0, deck + 2.0, -5.2)]
	return ContentUtil.finish(result, kit)


## The launch bay round the pod: a night-blue star-map floor with glowing
## orbits and constellations, a big screen wall behind it and a gantry with a
## turning beacon beside it.
static func _bay(result: ModelResult, kit: MeshKit, deck: float) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1701
	U.annulus(kit, deck + 0.04, 0.05, 3.35, U.matte(U.NAVY), 24)
	for rr: float in [2.2, 3.1]:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 0.06, 0.0)), rr, 0.03, U.glow(U.SKY), 28, 4)
	var stars: Array[Vector3] = []
	for i: int in 16:
		var a: float = rng.randf() * TAU
		var r: float = 1.7 + rng.randf() * 1.4
		var sp: Vector3 = Vector3(cos(a) * r, deck + 0.08, sin(a) * r)
		if sp.z > 2.4 or (sp.x < -1.2 and sp.z > 1.6):
			continue
		stars.append(sp)
		U.ball(kit, sp, 0.07 + 0.05 * rng.randf(), U.glow(U.SUN if i % 3 != 0 else U.WARM), 5, 3)
	for k: int in range(0, stars.size() - 1, 3):
		U.tube(kit, stars[k], stars[k + 1], 0.02, 0.02, U.glow(U.WARM), 4, false)
	# The screen wall behind: a navy slab with a glowing film of a planet.
	var wz: float = -4.3
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 2.3, wz)), Vector3(3.5, 2.3, 0.18), U.matte(U.NAVY))
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 4.65, wz)), Vector3(3.6, 0.1, 0.24), U.metal(U.GOLD))
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 2.5, wz + 0.2)), Vector3(3.0, 1.7, 0.03), U.glow(U.ROYAL))
	U.ball(kit, Vector3(-0.6, deck + 2.7, wz + 0.26), 1.0, U.glow(U.VIOLET), 14, 8, Vector3(1.0, 1.0, 0.1))
	U.torus(kit, Transform3D(Basis(Vector3.BACK, 0.4) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.6, deck + 2.7, wz + 0.3)), 1.55, 0.07, U.glow(U.SUN), 24, 4)
	# A star field that drifts slowly across the screen.
	var fk: MeshKit = MeshKit.new()
	for i2: int in 14:
		var sx: float = -2.4 + 4.8 * rng.randf()
		var sy: float = deck + 1.1 + 2.9 * rng.randf()
		if absf(sx + 0.6) < 1.7 and absf(sy - deck - 2.7) < 1.4:
			continue
		U.ball(fk, Vector3(sx, sy - deck - 2.5, 0.0), 0.06 + 0.05 * rng.randf(), U.glow(U.WARM), 5, 3)
	var fi: int = ContentUtil.add_part(result, fk, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 2.5, wz + 0.25)), -1, "slide", Vector3.RIGHT, 0.08, 0.5, 0.0)
	ContentUtil.set_idle(result, fi, 1.0)
	# The back of the screen: a painted rocket and a scaffold with small lamps.
	var rk: PackedVector2Array = PackedVector2Array([Vector2(0.0, 1.8), Vector2(0.52, 0.6), Vector2(0.52, -0.9), Vector2(1.05, -1.6), Vector2(0.52, -1.35), Vector2(-0.52, -1.35), Vector2(-1.05, -1.6), Vector2(-0.52, -0.9), Vector2(-0.52, 0.6)])
	U.plate(kit, rk, 0.08, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 2.6, wz - 0.4)), U.matte(U.CORAL))
	U.plate(kit, PackedVector2Array([Vector2(-0.28, -1.35), Vector2(0.28, -1.35), Vector2(0.0, -2.2)]), 0.08, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 2.6, wz - 0.42)), U.glow(U.ORANGE))
	U.tube(kit, Vector3(0.0, deck + 3.1, wz - 0.5), Vector3(0.0, deck + 3.1, wz - 0.6), 0.28, 0.28, U.glow(U.SKY), 10, true)
	for gx: float in [-3.3, -2.3, 2.3, 3.3]:
		U.tube(kit, Vector3(gx, deck, wz - 0.4), Vector3(gx, deck + 4.5, wz - 0.4), 0.07, 0.07, U.metal(U.WARM), 6, true)
	for gy: float in [0.6, 1.9, 3.2, 4.4]:
		for gs: float in [-1.0, 1.0]:
			U.tube(kit, Vector3(gs * 3.3, deck + gy, wz - 0.4), Vector3(gs * 2.3, deck + gy, wz - 0.4), 0.06, 0.06, U.metal(U.WARM), 6, true)
			U.ball(kit, Vector3(gs * 2.8, deck + gy + 0.12, wz - 0.4), 0.09, U.glow(U.SUN if int(gy * 10.0) % 2 == 0 else U.WARM), 5, 3)
			U.tube(kit, Vector3(gs * 3.3, deck + gy, wz - 0.4), Vector3(gs * 2.3, deck + gy + 1.2, wz - 0.4), 0.04, 0.04, U.metal(U.WARM), 5, true)
	for i3: int in 5:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(1.4 + 0.3 * float(i3), deck + 0.9, wz + 0.22)), Vector3(0.1, 0.12 + 0.07 * float(i3), 0.02), U.glow(U.ORANGE))
	var bcols: Array[Color] = [U.glow(U.SUN), U.glow(U.WARM)]
	U.bulb_row(kit, Vector3(-3.3, deck + 4.55, wz + 0.3), Vector3(3.3, deck + 4.55, wz + 0.3), 12, 0.07, bcols)
	# The gantry on the right: two posts, a top beam, braces and a platform.
	var warm: Color = U.matte(U.WARM)
	var coral: Color = U.matte(U.CORAL)
	for gz: float in [-1.3, 1.3]:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(3.6, deck + 3.0, gz)), Vector3(0.16, 3.0, 0.16), warm)
		for s: int in 3:
			U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(3.6, deck + 0.8 + 2.0 * float(s), gz)), Vector3(0.18, 0.4, 0.18), coral)
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(3.6, deck + 6.1, 0.0)), Vector3(0.2, 0.15, 1.6), warm)
	U.tube(kit, Vector3(3.6, deck + 0.5, -1.3), Vector3(3.6, deck + 4.0, 1.3), 0.06, 0.06, U.metal(U.WARM), 6, true)
	U.tube(kit, Vector3(3.6, deck + 0.5, 1.3), Vector3(3.6, deck + 4.0, -1.3), 0.06, 0.06, U.metal(U.WARM), 6, true)
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(3.6, deck + 3.0, 0.0)), Vector3(0.5, 0.08, 1.5), coral)
	U.railing(kit, Vector3(3.1, deck + 3.1, -1.5), Vector3(3.1, deck + 3.1, 1.5), 0.7, U.metal(U.GOLD), U.matte(U.WARM), 0.75)
	U.tube(kit, Vector3(3.6, deck + 6.1, 0.0), Vector3(2.9, deck + 5.6, 0.0), 0.07, 0.07, U.metal(U.WARM), 6, true)
	U.ball(kit, Vector3(2.8, deck + 5.55, 0.0), 0.2, U.glow(U.WARM), 8, 5)
	var bk: MeshKit = MeshKit.new()
	U.tube(bk, Vector3(-0.55, 0.0, 0.0), Vector3(0.55, 0.0, 0.0), 0.06, 0.06, U.metal(U.GOLD), 6, true)
	U.ball(bk, Vector3(-0.6, 0.0, 0.0), 0.16, U.glow(U.ORANGE), 8, 5)
	U.ball(bk, Vector3(0.6, 0.0, 0.0), 0.16, U.glow(U.SUN), 8, 5)
	var bi: int = ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, Vector3(3.6, deck + 6.5, 0.0)), -1, "spin", Vector3.UP, 0.4, 1.0, 0.0)
	ContentUtil.set_idle(result, bi, 1.0)


## A round marquee on a post at the front: a rim of bulbs, a rocket and a star.
static func _marquee(kit: MeshKit, deck: float) -> void:
	var base: Vector3 = Vector3(2.7, deck, 3.0)
	var dir: Vector3 = Vector3(0.45, 0.0, 0.9).normalized()
	var right: Vector3 = dir.cross(Vector3.UP).normalized()
	U.tube(kit, base, base + Vector3(0.0, 3.0, 0.0), 0.13, 0.1, U.metal(U.WARM), 8, true)
	var c: Vector3 = base + Vector3(0.0, 3.6, 0.0)
	U.tube(kit, c - dir * 0.1, c + dir * 0.1, 1.05, 1.05, U.matte(U.NAVY), 20, true)
	U.torus(kit, Transform3D(Basis(right, dir, -Vector3.UP), c + dir * 0.1), 1.0, 0.1, U.metal(U.GOLD), 20, 5)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		U.bulb(kit, c + dir * 0.16 + (right * cos(a) + Vector3.UP * sin(a)) * 0.9, 0.08, cols[i % 2])
	U.star(kit, c + dir * 0.18 + Vector3.UP * 0.1, 0.55, 0.25, 0.06, U.glow(U.SUN), atan2(dir.x, dir.z), 5, 0.0)
	U.ball(kit, c + dir * 0.2 - Vector3.UP * 0.5 + right * 0.2, 0.2, U.glow(U.SKY), 8, 5)
