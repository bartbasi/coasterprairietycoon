# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Thunder Claw: a steel eagle's claw on a short feathered arm between two
## storm pylons. Six talons close round a ring of 24 riders. The arm swings
## ever higher, goes over the top and calms down, while the claw turns.
## 5 by 5 tiles. Palette: violet, royal, sun yellow, white, navy, steel.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const G: GDScript = preload("res://src/models/rides/new_util_g.gd")

const AXLE_Y: float = 9.4
const REACH: float = 6.6
const PYLON_X: float = 7.6


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var violet: Color = U.gloss(U.VIOLET)
	var royal: Color = U.gloss(U.ROYAL)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var sun: Color = U.gloss(U.SUN)
	var steel: Color = U.metal(U.WARM)
	var dark_steel: Color = U.metal("#C9CFDF")
	var gold: Color = U.metal(U.GOLD)
	var bolt: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.SKY)
	var pal: Dictionary = {"a": navy, "b": violet, "c": sun, "bulb": bolt, "gold": bulb_b}
	var deck: float = _crag(kit, pal)
	# Two storm pylons, tapering lattices with a crown of glowing rings.
	for sx: float in [-1.0, 1.0]:
		G.lattice(kit, Vector3(sx * PYLON_X, deck + 0.5, 0.0), 14.5, 1.3, 0.55, 6, royal, white, steel, navy, 0.2)
		kit.block(Vector3(sx * PYLON_X - 1.9, deck, -1.9), Vector3(sx * PYLON_X + 1.9, deck + 0.5, 1.9), navy, 0.1, 1)
		U.dome(kit, Vector3(sx * PYLON_X, deck + 14.9, 0.0), 0.85, violet, 12, 5)
		U.tube(kit, Vector3(sx * PYLON_X, deck + 15.4, 0.0), Vector3(sx * PYLON_X, 18.4, 0.0), 0.16, 0.06, steel, 5, true)
		for cr: int in 6:
			var cy: float = deck + 15.5 + 0.45 * float(cr)
			U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(sx * PYLON_X, cy, 0.0)), 0.85 - 0.1 * float(cr), 0.09, gold if cr % 2 == 0 else bolt, 12, 4)
		U.ball(kit, Vector3(sx * PYLON_X, 18.55, 0.0), 0.3, bolt, 8, 5)
		# A zigzag bolt on the inner side, glowing.
		var bx: float = sx * (PYLON_X - 1.0)
		var pts: Array[Vector3] = [Vector3(bx, 14.8, 0.0), Vector3(bx - sx * 0.9, 13.0, 0.0), Vector3(bx - sx * 0.1, 12.3, 0.0), Vector3(bx - sx * 1.1, 10.8, 0.0)]
		var wd: Array[float] = [0.35, 0.3, 0.3, 0.12]
		G.ribbon(kit, pts, wd, Vector3.BACK, bolt, Vector3.RIGHT)
		G.ribbon(kit, pts, wd, Vector3.BACK, bolt, Vector3.LEFT)
		# Tiny storm cloud on a pole, in the back corner of each pylon.
		G.cloud(kit, Vector3(sx * (PYLON_X + 1.4), 16.2, -1.2), 0.8, U.matte("#6A6FB8"))
		U.bulb_row(kit, Vector3(sx * PYLON_X + 1.35, deck + 2.0, 1.35), Vector3(sx * PYLON_X + 0.6, deck + 13.0, 0.6), 6, 0.11, [bolt, bulb_b] as Array[Color])
	U.tube(kit, Vector3(-PYLON_X, AXLE_Y, 0.0), Vector3(PYLON_X, AXLE_Y, 0.0), 0.32, 0.32, dark_steel, 8, true)
	for sx2: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx2 * (PYLON_X - 1.1), AXLE_Y, 0.0), Vector3(sx2 * (PYLON_X - 2.0), AXLE_Y, 0.0), 0.9, 0.9, 12, violet, true, true)
		kit.cylinder(Vector3(sx2 * (PYLON_X - 1.9), AXLE_Y, 0.0), Vector3(sx2 * (PYLON_X - 2.1), AXLE_Y, 0.0), 0.6, 0.6, 10, gold, true, true)
	# Boarding landing and stairs, in front of the claw.
	kit.block(Vector3(-1.4, deck, 4.7), Vector3(3.4, 2.9, 6.7), white, 0.1, 1)
	kit.block(Vector3(-1.5, 2.9, 4.6), Vector3(3.5, 3.05, 6.8), sun, 0.03, 1)
	U.stairs(kit, Vector3(1.0, deck, 9.7), 0.0, 1.8, 10, 0.225, 0.3, royal, white)
	U.railing(kit, Vector3(-1.5, 3.05, 4.6), Vector3(-1.5, 3.05, 6.8), 0.9, white, violet, 1.0)
	U.railing(kit, Vector3(3.5, 3.05, 4.6), Vector3(3.5, 3.05, 6.8), 0.9, white, violet, 1.0)
	U.sign_board(kit, Vector3(-5.4, deck, 8.0), 0.0, 3.6, 0.8, navy, gold, bolt, steel)
	U.star(kit, Vector3(-5.4, deck + 1.47, 8.12), 0.36, 0.16, 0.06, bolt, 0.0, 5)
	kit.paint_color(1, white)
	kit.paint_color(2, sun)
	kit.paint_color(3, navy)
	result.lights = [Vector3(-PYLON_X, 18.0, 0.0), Vector3(PYLON_X, 18.0, 0.0), Vector3(0.0, 12.0, 0.0), Vector3(1.0, 3.6, 5.8)]
	# The arm: a feathered steel leg with a counterweight above the axle.
	var arm: MeshKit = MeshKit.new()
	var shaft_end: float = -(REACH - 3.7)
	U.tube(arm, Vector3(0.0, 3.0, 0.0), Vector3(0.0, shaft_end, 0.0), 0.55, 0.45, dark_steel, 10, true)
	arm.cylinder(Vector3(-1.3, 0.0, 0.0), Vector3(1.3, 0.0, 0.0), 1.1, 1.1, 14, white, true, true)
	arm.cylinder(Vector3(-1.45, 0.0, 0.0), Vector3(1.45, 0.0, 0.0), 0.55, 0.55, 10, gold, true, true)
	# Feather trousers: rows of overlapping petals round the upper leg.
	for row: int in 3:
		var py: float = -1.4 - float(row) * 1.0
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0 + float(row) * 0.4
			var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
			var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
			var p0: Vector3 = dir * 0.5 + side * 0.4 + Vector3(0.0, py, 0.0)
			var p1: Vector3 = dir * 0.5 - side * 0.4 + Vector3(0.0, py, 0.0)
			var p2: Vector3 = dir * (1.0 - 0.15 * float(row)) + Vector3(0.0, py - 1.2, 0.0)
			var fc: Color = gold if (k + row) % 2 == 0 else white
			arm.tri_flat(p0, p1, p2, fc, dir)
			arm.tri_flat(p0, p1, p2, fc, -dir)
	U.ball(arm, Vector3(0.0, 3.6, 0.0), 0.95, gold, 10, 6)
	U.ball(arm, Vector3(0.0, 3.6, 0.0), 0.6, bolt, 8, 5)
	for sxx: float in [-1.0, 1.0]:
		G.ribbon(arm, [Vector3(sxx * 0.4, 3.0, 0.0), Vector3(sxx * 1.2, 4.0, 0.0), Vector3(sxx * 0.7, 4.8, 0.0)] as Array[Vector3], [0.5, 0.4, 0.05] as Array[float], Vector3.BACK, bolt, Vector3.RIGHT)
	for sb: float in [-0.75, 0.75]:
		U.bulb_row(arm, Vector3(sb, 2.4, 0.0), Vector3(sb, shaft_end + 0.4, 0.0), 6, 0.11, [bolt, bulb_b] as Array[Color])
	arm.paint_color(0, violet)
	var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis.IDENTITY, Vector3(0.0, AXLE_Y, 0.0)), -1, "loop", Vector3.RIGHT, 0.17, 1.0, 0.0)
	# The claw: platform, 24 seats, a central post, six talons from the hub.
	var gon: MeshKit = MeshKit.new()
	gon.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.35), Vector2(2.2, -0.35), Vector2(3.5, -0.1), Vector2(3.6, 0.3), Vector2(0.0, 0.4)]), 20, white, true)
	U.torus(gon, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), 3.6, 0.13, gold, 20, 6)
	U.sectors(gon, 0.42, 0.9, 3.4, sun, white, 20)
	U.bulb_circle(gon, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 3.62, 20, 0.1, [bolt, bulb_b] as Array[Color])
	U.tube(gon, Vector3(0.0, 0.4, 0.0), Vector3(0.0, 3.7, 0.0), 0.5, 0.42, steel, 10, true)
	gon.dome(Vector3(0.0, 3.3, 0.0), 1.05, gold, 12, 5)
	U.ball(gon, Vector3(0.0, 3.9, 0.0), 0.5, gold, 8, 5)
	var seats: Array[Transform3D] = []
	for ring: Vector2 in [Vector2(2.7, 16.0), Vector2(1.45, 8.0)]:
		for i: int in int(ring.y):
			var a2: float = TAU * float(i) / ring.y + 0.1
			var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
			var yaw: Basis = ContentUtil.yaw_forward(out)
			var at: Vector3 = out * ring.x + Vector3(0.0, 0.62, 0.0)
			U.seat(gon, Transform3D(yaw, at), U.gloss(U.ORANGE) if i % 2 == 0 else sun, steel, 0.5 if ring.x > 2.0 else 0.42)
			seats.append(Transform3D(yaw, at))
	# Talons: each a tapering curl of tubes, tipped in gold.
	var path: Array[Vector2] = [Vector2(0.6, 3.5), Vector2(2.3, 3.75), Vector2(3.9, 2.8), Vector2(4.6, 1.0), Vector2(4.4, -0.6), Vector2(3.5, -1.6), Vector2(2.6, -1.9)]
	for t: int in 6:
		var ta: float = TAU * float(t) / 6.0 + PI / 6.0 + 0.1
		var dir2: Vector3 = Vector3(cos(ta), 0.0, sin(ta))
		for j: int in path.size() - 1:
			var p: Vector2 = path[j]
			var q: Vector2 = path[j + 1]
			var f0: float = float(j) / float(path.size() - 1)
			var f1: float = float(j + 1) / float(path.size() - 1)
			var r0: float = lerpf(0.55, 0.14, f0)
			var r1: float = lerpf(0.55, 0.14, f1)
			U.tube(gon, dir2 * p.x + Vector3(0.0, p.y, 0.0), dir2 * q.x + Vector3(0.0, q.y, 0.0), r0, r1, gold if j < 4 else steel, 7, false)
			U.ball(gon, dir2 * q.x + Vector3(0.0, q.y, 0.0), r1 * 1.3, bolt if j % 2 == 0 else gold, 7, 4)
		G.spike(gon, dir2 * 2.6 + Vector3(0.0, -1.9, 0.0), (dir2 * -0.7 + Vector3(0.0, -0.3, 0.0)).normalized(), 0.9, 0.12, bolt, 4)
	gon.paint_color(1, sun)
	var gon_i: int = ContentUtil.add_part(result, gon, Transform3D(Basis.IDENTITY, Vector3(0.0, -REACH, 0.0)), arm_i, "spin", Vector3.UP, 0.8, 0.0, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, gon_i, s)
	# Glow rings turning on top of each pylon.
	for sx3: float in [-1.0, 1.0]:
		var ring: MeshKit = MeshKit.new()
		ring.torus(Transform3D.IDENTITY, 1.1, 0.07, bolt, 14, 4)
		for k2: int in 3:
			var ka: float = TAU * float(k2) / 3.0
			U.ball(ring, Vector3(cos(ka) * 1.1, 0.0, sin(ka) * 1.1), 0.2, U.glow(U.PINK), 6, 3)
		ContentUtil.add_part(result, ring, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(sx3 * PYLON_X, deck + 16.2, 0.0)), -1, "spin", Vector3.UP, 2.4 * sx3, 0.0, 0.0)
	return ContentUtil.finish(result, kit)


## The storm crag: a rock plateau of slate blue stone, with glowing bolts
## inlaid in the floor, spiky outcrops round the edge, puddles and a booth.
static func _crag(kit: MeshKit, pal: Dictionary) -> float:
	var deck: float = 0.8
	var slate: Color = U.matte("#A3A9BD")
	var slate_dark: Color = U.matte("#7B8199")
	var slate_light: Color = U.matte("#CDD2E0")
	var bolt: Color = pal["bulb"]
	var s0: int = kit.size()
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.9, 0.0), Vector2(9.7, 0.3), Vector2(9.1, deck - 0.05), Vector2(0.0, deck - 0.05)]), 20, slate_dark, false)
	kit.jitter_from(s0, 0.1, 21)
	kit.grade_from(s0, 0.0, deck, slate_dark, slate)
	kit.paint_color(3, slate)
	# The top: a slightly lighter disc, with four zigzag bolts inlaid.
	var s1: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, deck - 0.05, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.1, 0.0)]), 20, slate_light, false)
	kit.paint_color(0, slate_light, false, s1)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + 0.4
		var pts: Array[Vector3] = []
		var wd: Array[float] = []
		for j: int in 6:
			var r: float = 1.6 + float(j) * 1.3
			var aa: float = a + (0.16 if j % 2 == 0 else -0.16)
			pts.append(Vector3(cos(aa) * r, deck + 0.02, sin(aa) * r))
			wd.append(0.34 - 0.04 * float(j))
		G.ribbon(kit, pts, wd, Vector3(-sin(a), 0.0, cos(a)), bolt, Vector3.UP)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck, 0.0)), 9.1, 0.14, U.metal(U.GOLD), 20, 5)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 0.05, 0.0)), 8.85, 30, 0.1, [bolt, pal["gold"]] as Array[Color])
	# Spiky outcrops round the foot, and glowing crystals between them.
	for i: int in 9:
		var ao: float = TAU * float(i) / 9.0 + 0.2
		if absf(wrapf(ao - PI * 0.5, -PI, PI)) < 0.55:
			continue
		var h: float = 1.8 + 1.3 * float((i * 5) % 3)
		G.rock(kit, Vector3(cos(ao) * 9.3, 0.0, sin(ao) * 9.3), 0.9 + 0.2 * float(i % 2), 0.12, 0.0, h, 6, 3, slate_dark, slate_light, 70 + i, 0.14)
		U.ball(kit, Vector3(cos(ao + 0.2) * 9.2, 0.5, sin(ao + 0.2) * 9.2), 0.3, bolt, 6, 4, Vector3(1.0, 1.6, 1.0))
	# Puddles that catch the sky, a booth, and a flag.
	for pd: Vector3 in [Vector3(-4.0, 0.0, -5.2), Vector3(3.6, 0.0, -4.4), Vector3(5.8, 0.0, 3.4)]:
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(pd.x, deck + 0.015, pd.z)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.1, 0.0)]), 10, U.glass(U.SKY), false)
	U.booth(kit, Vector3(5.8, deck, 5.8), 0.2, U.gloss(U.WHITE), U.gloss(U.VIOLET), U.gloss(U.SUN), U.glass(U.SKY), bolt)
	return deck
