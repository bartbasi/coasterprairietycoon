# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Near Miss: two huge bowls of riders swing across the middle of the park,
## one of fire (flames along its rim, red to yellow) and one of ice (crystals
## along its rim, royal blue to white). Each hangs from one strong pylon: the
## fire bowl from a torch, the ice bowl from an ice spire. The pylons stand
## side by side in the gap between the two swing planes, so the bowls pass on
## either side of them and never touch. The ground is split in half: cracked
## lava rock with glowing seams, and frost, a frozen pond and crystals. 8 by 5
## tiles. Palette: red, orange, sun, royal, sky, white and basalt.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const H: GDScript = preload("res://src/models/rides/new_util_h2.gd")
const H1: GDScript = preload("res://src/models/rides/new_util_h.gd")

const GROUND: float = 0.5
const XA: float = 3.9
const ZC: float = 6.8
const AX: float = 19.0
const ARM: float = 12.4
const BOWL_R: float = 4.5
const SEAT_R: float = 3.4
const SWING: float = 0.75
const SPEED: float = 0.13


## A fan of upright flame petals round a point, facing outward.
static func flame_crown(kit: MeshKit, c: Vector3, r: float, count: int, w: float, h: float, cols: Array[Color], phase: float = 0.0) -> void:
	for i: int in count:
		var a: float = phase + TAU * float(i) / float(count)
		var hh: float = h * (0.75 + 0.25 * float((i * 3) % 4) / 3.0)
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5 - a), c + Vector3(cos(a) * r, 0.0, sin(a) * r))
		U.plate(kit, H1.flame_outline(w, hh), 0.22, xf, cols[i % cols.size()])


## The torch pylon: a banded shaft, a flared cup full of flames and a thick
## axle that reaches out along dz (-1 or 1) to the arm.
static func torch(kit: MeshKit, cx: float, dz: float, dark: Color, red: Color, copper: Color, gold: Color, lit_a: Color, lit_b: Color, lit_c: Color, steel: Color) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, GROUND, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(3.6, 0.0), Vector2(3.6, 0.5), Vector2(3.0, 1.2), Vector2(2.4, 1.9), Vector2(0.0, 1.9)]), 10, dark, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + 0.5, 0.0)), 3.55, 0.14, lit_a, 20, 4)
	# The shaft, striped like a wrapped handle.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + 1.9, 0.0)), PackedVector2Array([Vector2(1.55, 0.0), Vector2(1.35, 6.0), Vector2(1.15, 14.0), Vector2(1.05, 18.4)]), 10, red, false, 0.0, PackedColorArray([red, dark]))
	for ry: float in [3.5, 8.0, 12.5, 16.0]:
		var rr: float = lerpf(1.45, 1.1, (ry - 1.9) / 16.5)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + ry, 0.0)), rr + 0.04, 0.16, copper, 14, 5)
		U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + ry + 0.3, 0.0)), rr + 0.22, 10, 0.1, [lit_a, lit_b] as Array[Color])
	# The cup: flared, copper outside, glowing inside, a crown of flames.
	var cup_y: float = GROUND + 20.3
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, cup_y, 0.0)), PackedVector2Array([Vector2(0.0, -0.4), Vector2(1.25, -0.4), Vector2(1.5, 0.6), Vector2(2.4, 1.8), Vector2(3.1, 3.0), Vector2(2.8, 3.1), Vector2(2.3, 2.4), Vector2(0.0, 2.1)]), 12, copper, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(cx, cup_y + 3.05, 0.0)), 3.0, 0.16, gold, 16, 5)
	kit.sphere(Vector3(cx, cup_y + 2.6, 0.0), 2.0, lit_b, 10, 6, true, Vector3(1.0, 0.55, 1.0))
	flame_crown(kit, Vector3(cx, cup_y + 2.8, 0.0), 2.1, 8, 2.3, 5.4, [lit_a, lit_b] as Array[Color], 0.2)
	flame_crown(kit, Vector3(cx, cup_y + 3.0, 0.0), 0.9, 5, 1.9, 6.8, [lit_b, lit_c] as Array[Color], 0.5)
	# The axle, braced from the shaft.
	var ay: float = GROUND + AX
	U.tube(kit, Vector3(cx, ay, 0.0), Vector3(cx, ay, dz * (ZC + 0.2)), 0.85, 0.85, steel, 10, true)
	U.tube(kit, Vector3(cx, ay, dz * 2.0), Vector3(cx, ay, dz * 4.0), 1.0, 1.0, gold, 10, true)
	U.tube(kit, Vector3(cx, ay - 3.0, dz * 0.8), Vector3(cx, ay - 0.5, dz * 4.6), 0.4, 0.4, dark, 8, true)
	kit.block(Vector3(cx - 0.9, ay - 1.8, minf(0.0, dz * 3.0)), Vector3(cx + 0.9, ay + 0.2, maxf(0.0, dz * 3.0)), red, 0.12, 1)
	for gz: float in [1.0, 3.0, 5.0]:
		U.bulb(kit, Vector3(cx + 0.95, ay, dz * gz), 0.17, lit_a)
		U.bulb(kit, Vector3(cx - 0.95, ay, dz * gz), 0.17, lit_a)


## The ice spire: a faceted column that narrows to a point, crystals round
## the foot, and the same thick axle.
static func spire(kit: MeshKit, cx: float, dz: float, deep: Color, ice: Color, snow: Color, lit_a: Color, lit_b: Color, steel: Color, gold: Color) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, GROUND, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(3.6, 0.0), Vector2(3.6, 0.5), Vector2(3.0, 1.2), Vector2(2.4, 1.9), Vector2(0.0, 1.9)]), 6, snow, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + 0.5, 0.0)), 3.55, 0.14, lit_a, 18, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + 1.9, 0.0)), PackedVector2Array([Vector2(1.6, 0.0), Vector2(1.4, 6.0), Vector2(1.25, 14.0), Vector2(1.15, 18.4), Vector2(0.95, 22.0), Vector2(0.0, 28.0)]), 6, ice, false, 0.0, PackedColorArray([ice, snow, deep]))
	for ry: float in [4.0, 9.0, 14.0]:
		var rr: float = lerpf(1.55, 1.2, (ry - 1.9) / 16.5)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + ry, 0.0)), rr + 0.06, 0.18, snow, 6, 4)
		U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + ry + 0.35, 0.0)), rr + 0.26, 8, 0.1, [lit_a, lit_b] as Array[Color])
	# Crystals sprouting along the swing, never toward the rings (only along x).
	for k: int in 6:
		var kx: float = 1.5 if k % 2 == 0 else -1.5
		var kb: Vector3 = Vector3(cx + kx, GROUND + 1.0 + float(k / 2) * 1.6, float(k % 3 - 1) * 0.5)
		H1.crystal(kit, kb, 3.0 + float(k / 2) * 0.8, 0.55, ice if k % 2 == 0 else lit_b, Vector3(kx * 0.6, 0.0, 0.0), 6)
	# A crown of shards at the tip.
	for k2: int in 5:
		var kc: float = TAU * float(k2) / 5.0
		H1.crystal(kit, Vector3(cx + cos(kc) * 0.6, GROUND + 21.5 + float(k2 % 2) * 1.0, sin(kc) * 0.6), 4.6, 0.5, lit_b if k2 % 2 == 0 else lit_a, Vector3(cos(kc) * 1.2, 0.0, sin(kc) * 1.2), 6)
	var ay: float = GROUND + AX
	U.tube(kit, Vector3(cx, ay, 0.0), Vector3(cx, ay, dz * (ZC + 0.2)), 0.85, 0.85, steel, 10, true)
	U.tube(kit, Vector3(cx, ay, dz * 2.0), Vector3(cx, ay, dz * 4.0), 1.0, 1.0, gold, 10, true)
	U.tube(kit, Vector3(cx, ay - 3.0, dz * 0.8), Vector3(cx, ay - 0.5, dz * 4.6), 0.4, 0.4, deep, 8, true)
	kit.block(Vector3(cx - 0.9, ay - 1.8, minf(0.0, dz * 3.0)), Vector3(cx + 0.9, ay + 0.2, maxf(0.0, dz * 3.0)), ice, 0.12, 1)
	for gz: float in [1.0, 3.0, 5.0]:
		U.bulb(kit, Vector3(cx + 0.95, ay, dz * gz), 0.17, lit_b)
		U.bulb(kit, Vector3(cx - 0.95, ay, dz * gz), 0.17, lit_b)


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var red: Color = U.gloss(U.RED)
	var coral: Color = U.gloss(U.CORAL)
	var orange: Color = U.gloss(U.ORANGE)
	var sun: Color = U.gloss(U.SUN)
	var royal: Color = U.gloss(U.ROYAL)
	var sky: Color = U.gloss(U.SKY)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var gold: Color = U.metal(U.GOLD)
	var copper: Color = U.metal("#D2783A")
	var steel: Color = U.metal(U.WARM)
	var silver: Color = U.metal("#B9C7E8")
	var basalt: Color = U.matte("#3B2F3A")
	var basalt_hi: Color = U.matte("#54424A")
	var frost: Color = U.matte("#E4F1FF")
	var frost_dk: Color = U.matte("#B8D6F2")
	var ice_deep: Color = U.gloss("#2A8AE0")
	var ice_pale: Color = U.gloss("#BFE6FF")
	var lava_a: Color = U.glow(U.CORAL)
	var lava_b: Color = U.glow(U.SUN)
	var lava_c: Color = U.glow(U.ORANGE)
	var ice_a: Color = U.glow(U.SKY)
	var ice_b: Color = U.glow(U.WHITE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2211
	# ---- The split ground -------------------------------------------------------
	kit.block(Vector3(-16.2, 0.0, -10.2), Vector3(0.0, GROUND, 10.2), basalt, 0.18, 1)
	kit.block(Vector3(0.0, 0.0, -10.2), Vector3(16.2, GROUND, 10.2), frost_dk, 0.18, 1)
	kit.block(Vector3(-15.6, GROUND, -9.6), Vector3(-0.5, GROUND + 0.1, 9.6), basalt_hi, 0.03, 1)
	kit.block(Vector3(0.5, GROUND, -9.6), Vector3(15.6, GROUND + 0.1, 9.6), frost, 0.03, 1)
	# The seam: black stepping stones with glowing gaps on one side, frost on the other.
	for si: int in 14:
		var sz: float = -9.0 + float(si) * 1.38
		kit.box(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), Vector3(-0.2 + rng.randf_range(-0.2, 0.2), GROUND + 0.18, sz)), Vector3(0.55, 0.2, 0.5), U.matte("#2A2230"), 0.0)
		kit.box(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), Vector3(0.7 + rng.randf_range(-0.2, 0.2), GROUND + 0.16, sz + 0.5)), Vector3(0.4, 0.16, 0.4), ice_pale, 0.0)
	# Lava: glowing cracks that wander across the dark half.
	for ln: int in 10:
		var pos: Vector3 = Vector3(rng.randf_range(-14.0, -3.0), GROUND + 0.12, rng.randf_range(-8.5, 8.5))
		var ang: float = rng.randf() * TAU
		for sg: int in 6:
			var ll: float = 1.1 + rng.randf() * 1.0
			var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			var mid: Vector3 = pos + dir * ll * 0.5
			if mid.x < -1.2 and mid.x > -15.0 and absf(mid.z) < 9.3 and mid.distance_to(Vector3(-XA, mid.y, 0.0)) > 4.2:
				kit.box(Transform3D(Basis(Vector3.UP, -ang), mid), Vector3(ll * 0.5, 0.04, 0.3 if sg % 2 == 0 else 0.2), lava_a if sg % 3 != 0 else lava_b, 0.0)
			pos += dir * ll
			ang += rng.randf_range(-0.8, 0.8)
	# A river of lava along the seam, with steam where it meets the frost.
	for ri: int in 14:
		var rz: float = -9.0 + float(ri) * 1.38
		var rx: float = -1.3 + 0.35 * sin(float(ri) * 0.9)
		kit.box(Transform3D(Basis(Vector3.UP, 0.15 * sin(float(ri))), Vector3(rx, GROUND + 0.12, rz)), Vector3(0.62, 0.05, 0.78), lava_a, 0.0)
		kit.box(Transform3D(Basis(Vector3.UP, 0.15 * sin(float(ri))), Vector3(rx, GROUND + 0.16, rz)), Vector3(0.28, 0.05, 0.7), lava_b, 0.0)
		if ri % 3 == 1:
			kit.sphere(Vector3(rx + 0.9, GROUND + 0.9, rz), 0.8, U.matte(U.WHITE), 8, 5, true, Vector3(1.0, 0.8, 1.0))
			kit.sphere(Vector3(rx + 1.3, GROUND + 1.6, rz + 0.2), 0.55, U.matte("#EAF1FF"), 7, 4)
	# A pool of lava round the torch's foot, and dark rocks.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(-XA, GROUND + 0.1, 0.0)), PackedVector2Array([Vector2(3.6, 0.02), Vector2(4.8, 0.07), Vector2(6.4, 0.02)]), 22, lava_c, false)
	for rk: int in 14:
		var ra: float = TAU * float(rk) / 14.0 + rng.randf() * 0.3
		var rr: float = 5.2 + rng.randf() * 1.4
		var rh: float = 0.5 + rng.randf() * 0.9
		kit.box(Transform3D(Basis(Vector3.UP, ra) * Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3)), Vector3(-XA + cos(ra) * rr, GROUND + rh * 0.5, sin(ra) * rr * 0.9)), Vector3(0.6 + rng.randf() * 0.5, rh, 0.5 + rng.randf() * 0.4), basalt if rk % 3 != 0 else basalt_hi, 0.04)
	for fx: float in [-13.4]:
		for fz: float in [-8.8, 8.8]:
			H1.flame_bowl(kit, Vector3(fx, GROUND, fz), 1.8, copper, basalt, lava_a, lava_b)
	for sp: int in 5:
		var spx: float = -13.4 + float(sp) * 2.2
		var sph: float = 1.6 + rng.randf() * 1.4
		kit.cylinder(Vector3(spx, GROUND, -9.0 + rng.randf() * 0.4), Vector3(spx + 0.2, GROUND + sph, -9.0), 0.8, 0.0, 6, basalt_hi, true, false)
		U.ball(kit, Vector3(spx + 0.2, GROUND + sph + 0.05, -9.0), 0.22, lava_b, 6, 4)
	# Lava lakes with a bright core, and basalt columns in the far corner.
	for lk: Array in [[-10.0, -6.0, 2.6, 1.6, 0.3], [-11.5, 5.0, 3.0, 1.8, -0.4], [-6.2, 7.2, 1.8, 1.1, 0.2]]:
		var lc2: Vector3 = Vector3(float(lk[0]), GROUND + 0.13, float(lk[1]))
		var lb: Basis = Basis(Vector3.UP, float(lk[4]))
		kit.box(Transform3D(lb, lc2), Vector3(float(lk[2]), 0.04, float(lk[3])), lava_c, 0.0)
		kit.box(Transform3D(lb, lc2 + Vector3(0.0, 0.03, 0.0)), Vector3(float(lk[2]) * 0.62, 0.04, float(lk[3]) * 0.6), lava_a, 0.0)
		kit.box(Transform3D(lb, lc2 + Vector3(0.0, 0.06, 0.0)), Vector3(float(lk[2]) * 0.28, 0.04, float(lk[3]) * 0.3), lava_b, 0.0)
	for bc: int in 9:
		var bx: float = -15.0 + float(bc % 3) * 1.15 + float(bc / 3) * 0.5
		var bz: float = -9.0 + float(bc / 3) * 1.1
		var bh: float = 1.6 + float((bc * 5) % 4) * 0.9
		kit.cylinder(Vector3(bx, GROUND, bz), Vector3(bx + 0.1, GROUND + bh, bz), 0.62, 0.55, 6, basalt_hi if bc % 2 == 0 else basalt, true, false)
		kit.cylinder(Vector3(bx + 0.1, GROUND + bh, bz), Vector3(bx + 0.1, GROUND + bh + 0.06, bz), 0.5, 0.5, 6, lava_c if bc % 3 == 0 else basalt, true, false)
	# Ice: a frozen pond, snow mounds and crystal clusters.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(XA, GROUND + 0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.02), Vector2(5.4, 0.02)]), 22, U.glass(U.SKY), false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(XA, GROUND + 0.12, 0.0)), 5.5, 0.18, U.matte(U.WHITE), 22, 4)
	for cl: int in 12:
		var ca: float = TAU * float(cl) / 12.0 + 0.2
		var cr: float = 6.4 + rng.randf() * 1.2
		var cb: Vector3 = Vector3(XA + cos(ca) * cr, GROUND, sin(ca) * cr * 0.9)
		if absf(cb.x) < 1.6 or cb.x > 15.0 or absf(cb.z) > 9.4:
			continue
		H1.crystal(kit, cb, 1.2 + rng.randf() * 2.2, 0.35 + rng.randf() * 0.25, ice_pale if cl % 2 == 0 else ice_deep, Vector3(cos(ca) * 0.4, 0.0, sin(ca) * 0.4), 6)
	for mk: int in 5:
		var mx: float = 3.0 + float(mk) * 2.8
		var mz: float = -8.2 + float(mk % 2) * 0.5
		kit.dome(Vector3(mx, GROUND, mz), 1.5, U.matte(U.WHITE), 10, 4, 0.5)
	for ik: int in 5:
		kit.box(Transform3D(Basis(Vector3.UP, 0.3 * float(ik)), Vector3(8.0 + float(ik) * 1.6, GROUND + 0.4, 8.6 - float(ik % 2) * 0.6)), Vector3(0.6, 0.45, 0.55), ice_pale, 0.0)
	for fk: int in 3:
		H1.crystal(kit, Vector3(14.6, GROUND, -7.0 + float(fk) * 3.0), 3.0 + float(fk) * 0.8, 0.5, ice_deep, Vector3(-0.5, 0.0, 0.0), 6)
	for ik2: int in 6:
		var ix: float = 11.0 + float(ik2 % 3) * 1.5
		var iz: float = -8.4 + float(ik2 / 3) * 1.6
		H1.crystal(kit, Vector3(ix, GROUND, iz), 3.6 + float((ik2 * 7) % 4) * 1.1, 0.8, ice_pale if ik2 % 2 == 0 else ice_deep, Vector3(0.4, 0.0, 0.2), 6)
	# The two pylons, side by side in the gap between the swing planes.
	torch(kit, -XA, -1.0, basalt, red, copper, gold, lava_a, lava_b, lava_c, steel)
	spire(kit, XA, 1.0, ice_deep, ice_pale, white, ice_a, ice_b, silver, gold)
	# The front: a booth and a sign with a flame and a crystal.
	U.booth(kit, Vector3(-0.2, GROUND, 8.8), 0.0, white, coral, sun, U.glass(U.SKY), lava_b)
	U.sign_board(kit, Vector3(0.0, GROUND, 6.6), 0.0, 4.6, 1.0, navy, gold, lava_b, steel)
	var sf: PackedVector2Array = H1.flame_outline(0.7, 1.1)
	for i3: int in sf.size():
		sf[i3] += Vector2(0.0, -0.55)
	U.plate(kit, sf, 0.12, Transform3D(Basis.IDENTITY, Vector3(-1.2, GROUND + 1.55, 6.78)), lava_a)
	H1.crystal(kit, Vector3(1.2, GROUND + 1.0, 6.78), 1.1, 0.22, ice_a, Vector3.ZERO, 6)
	U.star(kit, Vector3(0.0, GROUND + 1.55, 6.78), 0.5, 0.22, 0.1, lava_b, 0.0)
	H.paint(kit, [red, royal, sun, basalt] as Array[Color])
	result.lights = [Vector3(-XA, 25.0, 0.0), Vector3(XA, 25.0, 0.0), Vector3(-8.0, 3.0, 0.0), Vector3(8.0, 3.0, 0.0)]
	# ---- Parts: arm, bowl, arm, bowl ------------------------------------------------
	for s: float in [-1.0, 1.0]:
		var fire: bool = s < 0.0
		var body: Color = red if fire else royal
		var second: Color = orange if fire else sky
		var trim: Color = sun if fire else white
		var lit1: Color = lava_a if fire else ice_a
		var lit2: Color = lava_b if fire else ice_b
		var bulbs: Array[Color] = [lit1, lit2]
		var zc: float = ZC * s
		# The arm: one thick beam from the axle to the bowl, with a counterweight above.
		var arm: MeshKit = MeshKit.new()
		arm.cylinder(Vector3(0.0, -ARM + 1.6, 0.0), Vector3(0.0, 0.0, 0.0), 0.8, 1.05, 12, body, true, true)
		for q: float in [-2.4, -5.2, -8.0]:
			U.tube(arm, Vector3(0.0, q, 0.0), Vector3(0.0, q - 0.5, 0.0), 1.0 - 0.02 * absf(q), 1.0 - 0.02 * absf(q), trim, 12, true)
		arm.block(Vector3(-0.8, -ARM + 1.2, -0.8), Vector3(0.8, -ARM + 2.0, 0.8), navy, 0.12, 1)
		for zm: float in [-1.05, 1.05]:
			U.tube(arm, Vector3(0.0, 0.0, zm - signf(zm) * 0.12), Vector3(0.0, 0.0, zm + signf(zm) * 0.12), 1.55, 1.55, gold, 16, true)
			U.star(arm, Vector3(0.0, 0.0, zm + signf(zm) * 0.18), 0.95, 0.42, 0.12, lit2, 0.0 if zm > 0.0 else PI)
		arm.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0), 1.05, 0.8, 10, body, true, true)
		U.ball(arm, Vector3(0.0, 3.4, 0.0), 1.0, gold, 10, 6)
		U.ball(arm, Vector3(0.0, 3.4, 0.0), 0.62, lit1, 8, 5)
		for zf: float in [-1.12, 1.12]:
			if fire:
				var pf: PackedVector2Array = H1.flame_outline(0.8, 2.2)
				for i4: int in pf.size():
					pf[i4] += Vector2(0.0, -1.1)
				U.plate(arm, pf, 0.1, Transform3D(Basis.IDENTITY, Vector3(0.0, -5.0, zf)), lava_a)
			else:
				H1.crystal(arm, Vector3(0.0, -6.2, zf), 2.4, 0.3, ice_a, Vector3.ZERO, 6)
		H.paint(arm, [red, royal, sun, basalt] as Array[Color])
		var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis.IDENTITY, Vector3(XA * s, AX + GROUND, zc)), -1, "swing", Vector3.BACK, SPEED, SWING, 0.0 if fire else 0.5)
		# The bowl: a deep closed hull, a bright deck, flames or crystals on the rim.
		var bowl: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = []
		var h0: int = bowl.size()
		bowl.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -2.5), Vector2(1.0, -2.4), Vector2(2.1, -1.95), Vector2(3.2, -1.15), Vector2(3.95, -0.4), Vector2(BOWL_R, 0.0)]), 22, body, true)
		bowl.grade_from(h0, -2.5, 0.0, body if fire else ice_deep, sun if fire else ice_pale)
		U.sectors(bowl, 0.0, 1.5, BOWL_R - 0.1, second, trim, 22)
		U.annulus(bowl, 0.02, SEAT_R + 0.45, SEAT_R + 0.65, body, 22)
		U.torus(bowl, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)), BOWL_R - 0.05, 0.3, gold if fire else silver, 22, 6)
		U.torus(bowl, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.9, 0.0)), 3.65, 0.14, lit2, 20, 4)
		# The heart: a glowing dome in the middle on a collar.
		bowl.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.6, 0.0), Vector2(1.5, 0.5), Vector2(1.1, 0.9), Vector2(0.0, 1.0)]), 14, body, true)
		bowl.sphere(Vector3(0.0, 1.0, 0.0), 0.9, lit1, 10, 6)
		bowl.sphere(Vector3(0.0, 1.0, 0.0), 0.5, lit2, 8, 5)
		U.bulb_circle(bowl, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), BOWL_R + 0.12, 28, 0.12, bulbs)
		U.bulb_circle(bowl, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.08, 0.0)), 1.65, 8, 0.11, bulbs)
		if fire:
			flame_crown(bowl, Vector3(0.0, 0.1, 0.0), BOWL_R - 0.1, 14, 2.4, 3.4, [lit1, lit2, lava_c] as Array[Color], 0.0)
		else:
			for k: int in 14:
				var ka: float = TAU * float(k) / 14.0
				var kb: Vector3 = Vector3(cos(ka) * (BOWL_R - 0.02), 0.1, sin(ka) * (BOWL_R - 0.02))
				H1.crystal(bowl, kb, 2.8 if k % 2 == 0 else 1.9, 0.42, ice_a if k % 3 != 0 else ice_b, Vector3(cos(ka) * 0.5, 0.0, sin(ka) * 0.5), 6)
			for k2: int in 10:
				var ka2: float = TAU * (float(k2) + 0.5) / 10.0
				var top: Vector3 = Vector3(cos(ka2) * 3.2, -1.3, sin(ka2) * 3.2)
				bowl.cylinder(top, top + Vector3(0.0, -2.0 - float(k2 % 3) * 0.6, 0.0), 0.34, 0.0, 6, ice_pale, false, true)
		for i5: int in 20:
			var a2: float = TAU * float(i5) / 20.0
			var o: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
			var sxf: Transform3D = H1.seat_at(o * SEAT_R + Vector3(0.0, 0.18, 0.0), o)
			H1.seat(bowl, sxf, white if i5 % 2 == 0 else second, navy, 0.5)
			seats.append(sxf)
		H.paint(bowl, [red, royal, sun, basalt] as Array[Color])
		var bowl_i: int = ContentUtil.add_part(result, bowl, Transform3D(Basis.IDENTITY, Vector3(0.0, -ARM, 0.0)), arm_i, "spin", Vector3.UP, 0.9 if fire else -0.9, 0.0, 0.0)
		for sxf2: Transform3D in seats:
			ContentUtil.add_seat(result, bowl_i, sxf2)
	return ContentUtil.finish(result, kit)


