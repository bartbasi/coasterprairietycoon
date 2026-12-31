# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Lava Launcher: a volcano with a pit in its crater and a spire of rock, 45 m
## high, in the middle. A ring car with 16 riders waits in the pit, is shot up
## the spire, bounces, hangs, and falls back. Lava streams glow down the cone,
## smoke rings float round the spire, embers circle the crater. 5 by 5 tiles.
## Palette: dark basalt, lava orange, fire yellow, royal blue, white, smoke.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const G: GDScript = preload("res://src/models/rides/new_util_g.gd")

const TOP: float = 41.5
const RIM_Y: float = 15.5
const FLOOR_Y: float = 11.0
const CAR_Y: float = 11.8
const SHOT: float = 24.0
const CONE: Array[Vector2] = [Vector2(9.4, 0.4), Vector2(8.8, 3.4), Vector2(8.1, 7.0), Vector2(7.5, 10.5), Vector2(7.1, 13.5), Vector2(6.9, 15.2)]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var basalt: Color = U.matte(G.BASALT)
	var basalt_dark: Color = U.matte(G.BASALT_DARK)
	var basalt_light: Color = U.matte(G.BASALT_LIGHT)
	var lava: Color = U.glow(G.LAVA)
	var hot: Color = U.glow(G.LAVA_HOT)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var royal: Color = U.gloss(U.ROYAL)
	var sun: Color = U.gloss(U.SUN)
	var orange: Color = U.gloss(U.ORANGE)
	var steel: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var smoke: Color = U.matte(G.SMOKE)
	var clay: Color = U.gloss(G.CLAY)
	var thatch: Color = U.gloss(G.SAND_DARK)
	var leaf: Color = U.gloss(G.LEAF)
	# --- Ground and cone -----------------------------------------------------
	var earth: Color = U.matte("#8C5A44")
	kit.block(Vector3(-10.0, 0.0, -10.0), Vector3(10.0, 0.25, 10.0), earth, 0.05, 1)
	var s0: int = kit.size()
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.9, 0.0), Vector2(9.9, 0.3), Vector2(9.2, 0.45), Vector2(0.0, 0.45)]), 24, basalt_dark, false)
	kit.grade_from(s0, 0.0, 0.45, basalt_dark, basalt)
	kit.paint_color(3, basalt)
	var s1: int = kit.size()
	var cone: PackedVector2Array = PackedVector2Array(CONE)
	cone.append_array(PackedVector2Array([Vector2(6.6, 15.7), Vector2(6.3, 14.6), Vector2(6.2, FLOOR_Y), Vector2(6.0, FLOOR_Y - 0.4)]))
	kit.lathe(Transform3D.IDENTITY, cone, 22, basalt, false)
	kit.jitter_from(s1, 0.24, 11)
	kit.grade_from(s1, 0.0, 16.0, basalt_dark, basalt_light)
	kit.paint_color(0, basalt)
	# The lava lake in the crater, bright, and the glowing rim.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(6.3, 0.0)]), 20, lava, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + 0.02, 0.0)), PackedVector2Array([Vector2(2.6, 0.0), Vector2(5.0, 0.0)]), 20, hot, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, RIM_Y + 0.1, 0.0)), 6.65, 0.26, lava, 22, 5)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, RIM_Y + 0.5, 0.0)), 6.7, 18, 0.14, [hot, lava] as Array[Color])
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0 + 0.3
		U.ball(kit, Vector3(cos(a) * 4.8, FLOOR_Y + 0.15, sin(a) * 4.8), 0.55, hot, 6, 3, Vector3(1.0, 0.5, 1.0))
	# A pedestal for the car, and a stone ring round the spire.
	kit.cylinder(Vector3(0.0, FLOOR_Y, 0.0), Vector3(0.0, CAR_Y, 0.0), 2.0, 2.0, 12, steel, true, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, CAR_Y - 0.1, 0.0)), 2.0, 0.1, gold, 14, 5)
	# --- The spire ---------------------------------------------------------------
	var s2: int = kit.size()
	var spire: PackedVector2Array = PackedVector2Array()
	for i: int in 21:
		var t: float = float(i) / 20.0
		var r: float = lerpf(1.65, 0.6, t) + 0.08 * sin(t * 40.0)
		spire.append(Vector2(r, lerpf(0.4, TOP, t)))
	spire.append(Vector2(0.3, TOP + 0.6))
	kit.lathe(Transform3D.IDENTITY, spire, 10, basalt, false)
	kit.jitter_from(s2, 0.05, 5)
	kit.grade_from(s2, 0.0, TOP, basalt_dark, basalt_light)
	kit.paint_color(0, basalt)
	# The flame torch on top.
	var fl: PackedVector2Array = PackedVector2Array([Vector2(0.0, TOP), Vector2(1.1, TOP + 0.3), Vector2(0.9, TOP + 1.6), Vector2(0.4, TOP + 2.5), Vector2(0.0, 3.35 + TOP)])
	kit.lathe(Transform3D.IDENTITY, fl, 8, lava, true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, TOP + 0.1), Vector2(0.55, TOP + 0.5), Vector2(0.4, TOP + 1.6), Vector2(0.0, TOP + 2.3)]), 8, hot, true)
	U.ball(kit, Vector3(0.0, TOP + 0.2, 0.0), 0.95, basalt_dark, 8, 4, Vector3(1.0, 0.6, 1.0))
	# Cracks of lava up the spire.
	for k2: int in 3:
		var a2: float = TAU * float(k2) / 3.0 + 0.5
		var pts: Array[Vector3] = []
		var wd: Array[float] = []
		for j: int in 9:
			var tt: float = float(j) / 8.0
			var yy: float = lerpf(14.0, 40.0, tt)
			var rr: float = lerpf(1.65, 0.6, (yy - 0.4) / (TOP - 0.4)) + 0.15
			var aa: float = a2 + 0.5 * sin(tt * 6.0)
			pts.append(Vector3(cos(aa) * rr, yy, sin(aa) * rr))
			wd.append(0.22 * (1.0 - tt * 0.5))
		var side: Vector3 = Vector3(-sin(a2), 0.0, cos(a2))
		G.ribbon(kit, pts, wd, side, lava, Vector3(cos(a2), 0.0, sin(a2)))
	# --- Lava streams down the cone ----------------------------------------------
	for k3: int in 7:
		var a3: float = TAU * float(k3) / 7.0 + 0.2
		var pts2: Array[Vector3] = []
		var wd2: Array[float] = []
		for j2: int in 8:
			var tt2: float = float(j2) / 7.0
			var rr2: float = lerpf(7.0, 9.3, tt2 * tt2 * 0.4 + tt2 * 0.6)
			var yy2: float = lerpf(RIM_Y - 0.1, 0.5, tt2)
			# The cone's height at this radius, a little above it.
			var surf: float = _cone_y(rr2) + 0.45
			var aa2: float = a3 + 0.22 * sin(tt2 * 7.0 + float(k3))
			pts2.append(Vector3(cos(aa2) * rr2, minf(surf, yy2 + 3.0), sin(aa2) * rr2))
			wd2.append(1.5 - 0.6 * tt2 if k3 % 2 == 0 else 1.0 - 0.3 * tt2)
		var side2: Vector3 = Vector3(-sin(a3), 0.0, cos(a3))
		G.ribbon(kit, pts2, wd2, side2, lava if k3 % 2 == 0 else hot, Vector3(cos(a3), 0.6, sin(a3)))
		# A hot pool where each stream ends.
		var endp: Vector3 = pts2[pts2.size() - 1]
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(endp.x * 0.98, 0.44, endp.z * 0.98)), PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.9 if k3 % 2 == 0 else 0.6, 0.03)]), 8, lava, false)
	# --- Rocks round the foot ------------------------------------------------------
	for k4: int in 9:
		var a4: float = TAU * float(k4) / 9.0 + 0.55
		var rr4: float = 9.2 + 0.1 * float(k4 % 2)
		if absf(a4 - PI * 0.5) < 0.5:
			continue
		var big: float = 0.5 + 0.12 * float((k4 * 7) % 3)
		G.rock(kit, Vector3(cos(a4) * rr4, 0.0, sin(a4) * rr4), big, big * 0.2, 0.0, big * 1.1, 6, 2, basalt_dark, basalt_light, 60 + k4, 0.14)
	# Boulders on the crater rim, and violet crystals growing out of the cone.
	for k7: int in 11:
		var a7: float = TAU * float(k7) / 11.0 + 0.2
		var b7: float = 0.7 + 0.35 * float((k7 * 5) % 3)
		G.rock(kit, Vector3(cos(a7) * 7.1, RIM_Y - 0.6, sin(a7) * 7.1), b7, b7 * 0.3, 0.0, b7 * 1.2, 6, 2, basalt_dark, basalt_light, 120 + k7, 0.16)
	var crystal: Color = U.glass(U.VIOLET)
	var crystal_hi: Color = U.gloss(U.PINK)
	for k8: int in 6:
		var a8: float = TAU * float(k8) / 6.0 + 0.75
		var rr8: float = 8.2
		var base8: Vector3 = Vector3(cos(a8) * rr8, _cone_y(rr8) - 0.15, sin(a8) * rr8)
		var out8: Vector3 = Vector3(cos(a8), 0.0, sin(a8))
		for c: int in 3:
			var lean: Vector3 = (Vector3.UP * 1.0 + out8 * (0.5 + 0.4 * float(c)) + Vector3(-out8.z, 0.0, out8.x) * (float(c) - 1.0) * 0.55).normalized()
			var len: float = 1.7 - 0.4 * float(c % 2)
			kit.cylinder(base8, base8 + lean * len, 0.28, 0.07, 6, crystal if c != 1 else crystal_hi, true, false)
			kit.cylinder(base8 + lean * len, base8 + lean * (len + 0.4), 0.07, 0.0, 6, crystal_hi, false, false)
	# Torches on posts round the foot, and cracks of lava in the ground.
	for k9: int in 7:
		var a9: float = TAU * float(k9) / 7.0 + 0.4
		if absf(wrapf(a9 - PI * 0.5, -PI, PI)) < 0.6:
			continue
		var p9: Vector3 = Vector3(cos(a9) * 9.4, 0.4, sin(a9) * 9.4)
		U.tube(kit, p9, p9 + Vector3(0.0, 1.9, 0.0), 0.1, 0.08, steel, 5, false)
		U.ball(kit, p9 + Vector3(0.0, 2.15, 0.0), 0.3, lava, 7, 4, Vector3(1.0, 1.5, 1.0))
		U.ball(kit, p9 + Vector3(0.0, 2.25, 0.0), 0.16, hot, 6, 3, Vector3(1.0, 1.7, 1.0))
		var cr: Array[Vector3] = [Vector3(cos(a9 + 0.2) * 8.4, 0.5, sin(a9 + 0.2) * 8.4), Vector3(cos(a9 + 0.1) * 9.0, 0.5, sin(a9 + 0.1) * 9.0), Vector3(cos(a9 + 0.2) * 9.5, 0.5, sin(a9 + 0.2) * 9.5)]
		G.ribbon(kit, cr, [0.35, 0.22, 0.05] as Array[float], Vector3(-sin(a9), 0.0, cos(a9)), lava, Vector3.UP)
	# Gold bands on the spire, with a ring of glow bulbs on each.
	for k10: int in 4:
		var by: float = 19.0 + 6.7 * float(k10)
		var br: float = lerpf(1.65, 0.6, (by - 0.4) / (TOP - 0.4)) + 0.12
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, by, 0.0)), br, 0.11, gold, 12, 5)
		U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, by + 0.2, 0.0)), br + 0.05, 8, 0.09, [hot, U.glow(U.PINK)] as Array[Color])
	# --- The gate: a cave mouth with torches, steps, sign, lizard ---------------------
	kit.block(Vector3(-1.7, 0.4, 8.4), Vector3(1.7, 3.6, 9.2), basalt_dark, 0.1, 1)
	kit.block(Vector3(-1.2, 0.45, 8.3), Vector3(1.2, 2.9, 9.3), navy, 0.0)
	for sx: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx * 1.9, 0.4, 9.5), Vector3(sx * 1.9, 2.8, 9.5), 0.1, 0.1, steel, 5, false)
		U.ball(kit, Vector3(sx * 1.9, 3.05, 9.5), 0.34, lava, 7, 4, Vector3(1.0, 1.5, 1.0))
		U.ball(kit, Vector3(sx * 1.9, 3.15, 9.5), 0.18, hot, 6, 3, Vector3(1.0, 1.7, 1.0))
	kit.block(Vector3(-2.0, 0.0, 9.3), Vector3(2.0, 0.22, 9.9), basalt_light, 0.04, 1)
	U.sign_board(kit, Vector3(-5.8, 0.4, 9.0), 0.0, 3.6, 0.8, navy, gold, hot, steel)
	U.ball(kit, Vector3(-5.8, 2.0, 9.15), 0.3, hot, 6, 4, Vector3(0.9, 1.4, 0.4))
	# A small salamander on a rock by the stairs, and a marshmallow on a stick.
	G.rock(kit, Vector3(5.0, 0.0, 9.0), 1.0, 0.5, 0.0, 0.7, 6, 2, basalt_dark, basalt_light, 99, 0.1)
	kit.sphere(Vector3(5.0, 0.95, 9.0), 0.34, orange, 8, 5, true, Vector3(1.0, 0.7, 1.7))
	kit.sphere(Vector3(5.0, 1.0, 8.6), 0.22, orange, 8, 5)
	U.ball(kit, Vector3(4.88, 1.15, 8.46), 0.07, white, 4, 3)
	U.ball(kit, Vector3(5.12, 1.15, 8.46), 0.07, white, 4, 3)
	U.ball(kit, Vector3(5.0, 0.98, 9.7), 0.1, sun, 5, 3)
	U.tube(kit, Vector3(6.6, 0.4, 8.6), Vector3(6.0, 1.5, 7.2), 0.03, 0.03, U.matte(U.WARM), 4, false)
	U.ball(kit, Vector3(6.0, 1.55, 7.2), 0.14, white, 6, 3)
	# A village hut in the back corner, and palms in the other three.
	var hp: Vector3 = Vector3(-7.4, 0.0, -7.4)
	kit.cylinder(hp, hp + Vector3(0.0, 1.5, 0.0), 1.3, 1.3, 10, clay, true, false)
	kit.lathe(Transform3D(Basis.IDENTITY, hp + Vector3(0.0, 1.45, 0.0)), PackedVector2Array([Vector2(1.9, 0.0), Vector2(1.5, 0.45), Vector2(0.0, 1.7)]), 10, thatch, false)
	var hd: Vector3 = Vector3(1.0, 0.0, 1.0).normalized()
	kit.box(Transform3D(Basis(Vector3.UP, -atan2(hd.z, hd.x) + PI * 0.5), hp + hd * 1.28 + Vector3(0.0, 0.55, 0.0)), Vector3(0.3, 0.55, 0.12), navy, 0.0)
	U.ball(kit, hp + hd * 1.0 + Vector3(0.9, 1.05, -0.9), 0.2, hot, 6, 4)
	U.ball(kit, hp + Vector3(0.0, 3.35, 0.0), 0.2, hot, 6, 4)
	for pi: int in 3:
		var pp: Vector3 = [Vector3(8.2, 0.0, 7.4), Vector3(-8.2, 0.0, 7.4), Vector3(8.0, 0.0, -7.8)][pi]
		var lean: Vector3 = Vector3(-signf(pp.x) * 0.25, 0.0, -signf(pp.z) * 0.2)
		var t1: Vector3 = pp + Vector3(0.0, 2.2, 0.0) + lean * 1.2
		var t2: Vector3 = t1 + Vector3(0.0, 2.0, 0.0) + lean * 1.6
		U.tube(kit, pp, t1, 0.3, 0.24, U.gloss("#9A6B45"), 6, false)
		U.tube(kit, t1, t2, 0.24, 0.2, U.gloss("#9A6B45"), 6, true)
		for fr: int in 7:
			var fa: float = TAU * float(fr) / 7.0 + float(pi)
			G.spike(kit, t2, Vector3(cos(fa), 0.35 - 0.2 * float(fr % 2), sin(fa)), 2.3, 0.3, leaf if fr % 2 == 0 else lime_leaf(), 4)
		U.ball(kit, t2 + Vector3(0.2, -0.25, 0.1), 0.2, U.gloss("#6B4A2B"), 6, 3)
		U.ball(kit, t2 + Vector3(-0.2, -0.3, -0.1), 0.2, U.gloss("#6B4A2B"), 6, 3)
	kit.paint_color(1, white)
	kit.paint_color(2, sun)
	result.lights = [Vector3(0.0, 4.0, 0.0), Vector3(0.0, RIM_Y + 3.5, 0.0), Vector3(0.0, TOP + 2.0, 0.0), Vector3(0.0, 2.5, 9.6)]
	# --- Parts ----------------------------------------------------------------------------
	# 0: the car, shot up the spire.
	var car: MeshKit = MeshKit.new()
	var glow_b: Color = U.glow(U.SKY)
	# A glowing capsule: a platform with a rounded rim, a capsule column up the middle.
	car.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.2, 0.0), Vector2(3.1, 0.0), Vector2(3.55, 0.3), Vector2(3.55, 0.6), Vector2(3.2, 0.85), Vector2(2.2, 0.85)]), 20, royal, true)
	U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)), 3.5, 0.2, glow_b, 20, 5)
	car.cylinder(Vector3(0.0, 0.8, 0.0), Vector3(0.0, 2.6, 0.0), 2.3, 2.3, 14, royal, true, true)
	U.dome(car, Vector3(0.0, 2.6, 0.0), 2.3, royal, 14, 5, 0.8)
	for g: int in 3:
		U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1 + 0.6 * float(g), 0.0)), 2.32, 0.1, hot if g % 2 == 0 else glow_b, 16, 4)
	U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.6, 0.0)), 2.3, 0.1, gold, 14, 5)
	U.ball(car, Vector3(0.0, 4.4, 0.0), 0.3, hot, 6, 4)
	U.bulb_circle(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0)), 3.58, 20, 0.12, [hot, U.glow(U.SKY)] as Array[Color])
	var seats: Array[Transform3D] = []
	for i2: int in 16:
		var a5: float = TAU * float(i2) / 16.0 + 0.1
		var out: Vector3 = Vector3(cos(a5), 0.0, sin(a5))
		var yaw: Basis = ContentUtil.yaw_forward(out)
		var at: Vector3 = out * 2.95 + Vector3(0.0, 1.0, 0.0)
		U.seat(car, Transform3D(yaw, at), orange if i2 % 2 == 0 else white, steel, 0.52, true)
		seats.append(Transform3D(yaw, at))
		U.tube(car, at + yaw * Vector3(-0.3, 0.2, -0.05), at + yaw * Vector3(-0.3, 1.5, 0.15), 0.04, 0.04, steel, 4, false)
		U.tube(car, at + yaw * Vector3(0.3, 0.2, -0.05), at + yaw * Vector3(0.3, 1.5, 0.15), 0.04, 0.04, steel, 4, false)
		U.tube(car, at + yaw * Vector3(-0.3, 1.5, 0.15), at + yaw * Vector3(0.3, 1.5, 0.15), 0.05, 0.05, steel, 4, false)
	car.paint_color(1, royal)
	var car_i: int = ContentUtil.add_part(result, car, Transform3D(Basis.IDENTITY, Vector3(0.0, CAR_Y, 0.0)), -1, "launch", Vector3.UP, 1.0, SHOT, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, car_i, s)
	# 1 to 3: smoke puffs rising from the crater.
	for k5: int in 3:
		var puff: MeshKit = MeshKit.new()
		for j3: int in 5:
			var ja: float = TAU * float(j3) / 5.0 + float(k5)
			G.cloud(puff, Vector3(cos(ja) * 1.5, 0.5 * float(j3 % 2), sin(ja) * 1.5), 1.5 + 0.2 * float(j3 % 3), smoke if (j3 + k5) % 2 == 0 else U.matte(G.SMOKE_DARK))
		var pi2: int = ContentUtil.add_part(result, puff, Transform3D(Basis.IDENTITY, Vector3(0.0, RIM_Y + 3.5 + 5.0 * float(k5), 0.0)), -1, "bob", Vector3.UP, 0.1 + 0.02 * float(k5), 3.0, 0.33 * float(k5))
		result.parts[pi2]["idle"] = 0.6
	# 4: embers circling the crater.
	var emb: MeshKit = MeshKit.new()
	for k6: int in 9:
		var a6: float = TAU * float(k6) / 9.0
		var rr6: float = 6.6 + 0.7 * float(k6 % 3)
		U.ball(emb, Vector3(cos(a6) * rr6, 0.8 * float(k6 % 4), sin(a6) * rr6), 0.2 + 0.06 * float(k6 % 2), hot if k6 % 2 == 0 else lava, 5, 3)
	ContentUtil.add_part(result, emb, Transform3D(Basis.IDENTITY, Vector3(0.0, RIM_Y + 1.0, 0.0)), -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 0.5
	return ContentUtil.finish(result, kit)


static func lime_leaf() -> Color:
	return U.gloss(G.LIME)


static func _cone_y(r: float) -> float:
	for i: int in CONE.size() - 1:
		if r <= CONE[i].x and r >= CONE[i + 1].x:
			var t: float = (CONE[i].x - r) / (CONE[i].x - CONE[i + 1].x)
			return lerpf(CONE[i].y, CONE[i + 1].y, t)
	return 0.4 if r > CONE[0].x else RIM_Y
