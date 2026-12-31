# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Rocket tower: a fat white and red rocket on a real launch pad, with a gantry,
## fuel tanks, steam vents, a countdown board and light rings that run up the
## body at night. The seat ring climbs the body and drops back. 12 seats,
## 3 by 3 tiles. Paint slots: Rocket red, Seats orange, Trim gold, Tower sky.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const BODY_R: float = 2.0
const H: float = 26.0
const GX: float = 4.7
const GZ: float = -4.5


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var deck: float = _pad(kit)
	_rocket(kit, deck)
	_gantry(kit, deck)
	_yard(kit, deck)
	result.lights = [Vector3(0.0, H + 4.0, 0.0), Vector3(0.0, 1.5, 4.0), Vector3(0.0, H * 0.5, 0.0)]
	var orange: Color = U.gloss(U.ORANGE)
	var white: Color = U.gloss(U.WHITE)
	var steel: Color = U.metal(U.WARM)
	var red: Color = U.gloss(U.RED)
	# The seat ring.
	var car: MeshKit = MeshKit.new()
	U.annulus(car, 0.0, 2.35, 3.7, white, 20)
	U.annulus(car, -0.14, 2.35, 3.7, U.gloss(U.SKY), 20)
	U.wall(car, -0.14, 0.0, 3.7, U.gloss(U.SKY), 20)
	U.wall(car, -0.14, 0.0, 2.35, U.gloss(U.SKY), 20)
	U.torus(car, Transform3D(Basis.IDENTITY, Vector3.ZERO), 3.7, 0.14, red, 20, 6)
	U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.05, 0.0)), 2.85, 0.08, steel, 20, 5)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.ORANGE)]
	U.bulb_circle(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 3.86, 18, 0.08, cols)
	var seat_xf: Array[Transform3D] = []
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var yaw: Basis = ContentUtil.yaw_forward(out)
		var at: Vector3 = out * 3.05 + Vector3(0.0, 0.62, 0.0)
		U.seat(car, Transform3D(yaw, at), orange if i % 2 == 0 else white, steel, 0.55)
		U.tube(car, out * 2.85, out * 2.85 + Vector3(0.0, 2.05, 0.0), 0.04, 0.04, steel, 5, false)
		seat_xf.append(Transform3D(yaw, at))
	var part: int = ContentUtil.add_part(result, car, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.7, 0.0)), -1, "launch", Vector3.UP, 0.25, H - 11.0, 0.0)
	for s: Transform3D in seat_xf:
		ContentUtil.add_seat(result, part, s)
	# Three light rings that rise and fall along the body, and steam at the pad.
	for k: int in 3:
		var rk: MeshKit = MeshKit.new()
		U.torus(rk, Transform3D.IDENTITY, BODY_R + 0.1, 0.09, U.glow(U.SUN) if k % 2 == 0 else U.glow(U.SKY), 18, 4)
		ContentUtil.add_part(result, rk, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 8.0 + 5.0 * float(k), 0.0)), -1, "bob", Vector3.UP, 0.22, 2.2, 0.33 * float(k))
		result.parts[result.parts.size() - 1]["idle"] = 1.0
	for k2: int in 2:
		var sk: MeshKit = MeshKit.new()
		var puff: Color = U.matte(U.WHITE)
		U.ball(sk, Vector3.ZERO, 0.8 - 0.15 * float(k2), puff, 8, 5, Vector3(1.2, 0.8, 1.2))
		U.ball(sk, Vector3(0.6, 0.15, 0.3), 0.5, puff, 7, 4)
		var sa: float = 0.9 + 3.0 * float(k2)
		ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, Vector3(cos(sa) * 3.0, deck + 0.9, sin(sa) * 3.0)), -1, "bob", Vector3.UP, 0.4 + 0.1 * float(k2), 0.7, 0.5 * float(k2))
		result.parts[result.parts.size() - 1]["idle"] = 1.0
	# A beacon on the gantry top.
	var bk: MeshKit = MeshKit.new()
	U.ball(bk, Vector3.ZERO, 0.3, U.glow(U.RED), 8, 5)
	U.tube(bk, Vector3.ZERO, Vector3(1.0, 0.0, 0.0), 0.06, 0.06, U.glow(U.ORANGE), 4, false)
	U.tube(bk, Vector3.ZERO, Vector3(-1.0, 0.0, 0.0), 0.06, 0.06, U.glow(U.ORANGE), 4, false)
	ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, Vector3(GX, deck + H + 3.4, GZ)), -1, "spin", Vector3.UP, 0.8, 0.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 1.0
	return ContentUtil.finish(result, kit)


# The pad: a round concrete slab with a hazard ring, a flame trench and apron.
static func _pad(kit: MeshKit) -> float:
	var conc: Color = U.matte("#8D96B8")
	var deck_y: float = 0.45
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(5.9, 0.0), Vector2(5.9, 0.2), Vector2(5.6, 0.45)]), 24, U.matte("#C6CCE6"), true, 0.0, PackedColorArray(), 20.0)
	U.annulus(kit, deck_y, 2.6, 5.6, conc, 24)
	U.sectors(kit, deck_y + 0.01, 4.6, 5.55, U.matte(U.ORANGE), U.matte("#2A2F55"), 24)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck_y + 0.04, 0.0)), 4.55, 0.08, U.gloss(U.SKY), 24, 4)
	# The flame trench under the rocket: a dark pit ring with glowing coals.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.6, deck_y), Vector2(2.6, 0.1), Vector2(1.4, 0.1)]), 20, U.matte("#2A2F55"), false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck_y + 0.05, 0.0)), 2.62, 0.12, U.metal(U.GOLD), 20, 4)
	for k: int in 10:
		var a: float = TAU * float(k) / 10.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		U.tube(kit, dir * 2.55 + Vector3(0.0, 0.2, 0.0), dir * 3.5 + Vector3(0.0, 0.5, 0.0), 0.34, 0.04, U.glow(U.ORANGE) if k % 2 == 0 else U.glow(U.SUN), 6, false)
	# Cable ducts and lamp posts around the edge.
	for k2: int in 6:
		var a2: float = TAU * (float(k2) + 0.5) / 6.0 + 0.4
		var dir2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		if k2 == 0 or k2 == 5:
			continue
		U.lamp(kit, dir2 * 5.4 + Vector3(0.0, deck_y, 0.0), 2.6, U.metal(U.WARM), U.glow(U.SUN))
	return deck_y


static func _rocket(kit: MeshKit, deck: float) -> void:
	var white: Color = U.gloss(U.WHITE)
	var red: Color = U.gloss(U.RED)
	var sky: Color = U.gloss(U.SKY)
	var steel: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var y0: float = deck + 0.1
	var r: float = BODY_R
	# The engine bell and skirt.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y0, 0.0)), PackedVector2Array([Vector2(1.5, 0.0), Vector2(1.8, 0.8), Vector2(r + 0.05, 1.8), Vector2(r + 0.05, 2.2)]), 18, U.metal("#7A84A8"), true)
	# The body in bands, with a taper to the nose.
	var bands: Array = [[2.2, 8.0, white], [8.0, 9.4, red], [9.4, 18.4, white], [18.4, 19.8, sky], [19.8, 24.0, white], [24.0, 25.2, red]]
	for band: Array in bands:
		var lo: float = float(band[0])
		var hi: float = float(band[1])
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y0 + lo, 0.0)), PackedVector2Array([Vector2(r, 0.0), Vector2(r, hi - lo)]), 18, band[2], false)
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in 9:
		var t: float = float(j) / 8.0
		prof.append(Vector2(r * sqrt(maxf(1.0 - pow(t, 1.6), 0.0)), t * 7.6))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y0 + 25.2, 0.0)), prof, 18, red, true)
	for yy: float in [2.2, 8.0, 9.4, 18.4, 19.8, 24.0]:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y0 + yy, 0.0)), r + 0.02, 0.07, gold, 18, 4)
	# A checker panel of red squares on the lower body.
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0 + 0.2
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		for cy: int in 2:
			var c: Vector3 = Vector3(0.0, y0 + 3.4 + 0.9 * float(cy), 0.0) + dir * (r + 0.02)
			kit.box(Transform3D(ContentUtil.yaw_forward(dir), c), Vector3(0.4, 0.38, 0.04), red if (k + cy) % 2 == 0 else U.gloss("#2A2F55"), 0.0)
	# Glowing round windows on the faces, in rows.
	for k2: int in 5:
		var a2: float = TAU * float(k2) / 5.0 + 0.5
		var dir2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		for wy: float in [11.0, 14.0, 16.5, 21.5, 22.8]:
			var p: Vector3 = Vector3(0.0, y0 + wy, 0.0) + dir2 * (r - 0.02)
			U.tube(kit, p, p + dir2 * 0.2, 0.46, 0.46, steel, 7, false)
			U.tube(kit, p + dir2 * 0.04, p + dir2 * 0.24, 0.34, 0.34, U.glow(U.SKY) if k2 % 2 == 0 else U.glow(U.SUN), 7, true)
	# The big fins low down, and swept stabilizers high up, clear of the seat ring.
	for k3: int in 4:
		var a3: float = PI * 0.5 * float(k3) + PI * 0.25
		var fin: PackedVector2Array = PackedVector2Array([Vector2(r - 0.1, 0.0), Vector2(4.3, 0.0), Vector2(4.3, 0.6), Vector2(r - 0.1, 3.4)])
		U.plate(kit, fin, 0.3, Transform3D(Basis(Vector3.UP, -a3), Vector3(0.0, y0, 0.0)), red)
		var tip: Vector3 = Vector3(cos(a3), 0.0, sin(a3)) * 4.3 + Vector3(0.0, y0 + 0.5, 0.0)
		U.ball(kit, tip, 0.22, U.glow(U.SUN), 7, 4)
		var f2: PackedVector2Array = PackedVector2Array([Vector2(r - 0.1, 0.0), Vector2(4.0, -0.9), Vector2(4.0, 0.0), Vector2(r - 0.1, 3.8)])
		U.plate(kit, f2, 0.26, Transform3D(Basis(Vector3.UP, -a3), Vector3(0.0, y0 + 21.0, 0.0)), red)
		U.ball(kit, Vector3(cos(a3), 0.0, sin(a3)) * 4.0 + Vector3(0.0, y0 + 20.1, 0.0), 0.18, U.glow(U.RED), 6, 4)
	# The nose tip and its lamp.
	var ny: float = y0 + 25.2 + 7.6
	U.ball(kit, Vector3(0.0, ny, 0.0), 0.16, gold, 8, 5)
	U.tube(kit, Vector3(0.0, ny, 0.0), Vector3(0.0, ny + 1.3, 0.0), 0.05, 0.02, steel, 5, true)
	U.ball(kit, Vector3(0.0, ny + 1.35, 0.0), 0.2, U.glow(U.RED), 8, 5)


static func _gantry(kit: MeshKit, deck: float) -> void:
	var sky: Color = U.gloss(U.SKY)
	var white: Color = U.gloss(U.WHITE)
	var steel: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var o: float = 0.8
	var corners: Array[Vector2] = [Vector2(GX - o, GZ - o), Vector2(GX + o, GZ - o), Vector2(GX + o, GZ + o), Vector2(GX - o, GZ + o)]
	var top: float = H + 3.0
	for c: Vector2 in corners:
		U.tube(kit, Vector3(c.x, deck, c.y), Vector3(c.x, deck + top, c.y), 0.16, 0.12, sky, 6, true)
	var level: float = 3.0
	var y: float = deck + 0.2
	var n: int = 0
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.ORANGE)]
	while y + level <= deck + top:
		var y2: float = y + level
		for i: int in 4:
			var c0: Vector2 = corners[i]
			var c1: Vector2 = corners[(i + 1) % 4]
			U.tube(kit, Vector3(c0.x, y2, c0.y), Vector3(c1.x, y2, c1.y), 0.07, 0.07, white, 4, false)
			var lo: Vector3 = Vector3(c0.x, y, c0.y)
			var hi: Vector3 = Vector3(c1.x, y2, c1.y)
			if n % 2 == 1:
				lo = Vector3(c1.x, y, c1.y)
				hi = Vector3(c0.x, y2, c0.y)
			U.tube(kit, lo, hi, 0.05, 0.05, steel, 4, false)
		if n % 3 == 2:
			kit.block(Vector3(GX - o - 0.4, y2 - 0.06, GZ - o - 0.4), Vector3(GX + o + 0.4, y2 + 0.05, GZ + o + 0.4), white)
			U.bulb_row(kit, Vector3(GX - o - 0.4, y2 - 0.05, GZ + o + 0.42), Vector3(GX + o + 0.4, y2 - 0.05, GZ + o + 0.42), 5, 0.07, cols)
		y = y2
		n += 1
	var ty: float = deck + top
	kit.block(Vector3(GX - o - 0.6, ty, GZ - o - 0.6), Vector3(GX + o + 0.6, ty + 0.25, GZ + o + 0.6), white, 0.06, 1)
	U.dome(kit, Vector3(GX, ty + 0.25, GZ), 0.8, U.glass(U.SKY), 12, 5)
	U.tube(kit, Vector3(GX, ty + 0.9, GZ), Vector3(GX, ty + 3.0, GZ), 0.05, 0.03, steel, 5, true)
	# Swing arms that reach to the rocket, both above the highest the seat ring climbs.
	var to_axis: Vector3 = Vector3(-GX, 0.0, -GZ).normalized()
	var reach: float = Vector2(GX, GZ).length() - BODY_R - 0.6
	for ay: float in [H - 1.6, H + 0.8]:
		var a0: Vector3 = Vector3(GX, deck + ay, GZ) + to_axis * 0.9
		var a1: Vector3 = Vector3(GX, deck + ay, GZ) + to_axis * reach
		U.tube(kit, a0, a1, 0.14, 0.14, U.gloss(U.RED), 6, true)
		U.tube(kit, a0 + Vector3(0.0, 0.4, 0.0), a1 + Vector3(0.0, 0.1, 0.0), 0.05, 0.05, steel, 4, false)
		U.ball(kit, a1, 0.2, gold, 7, 4)
		U.bulb_row(kit, a0 + Vector3(0.0, 0.45, 0.0), a1 + Vector3(0.0, 0.15, 0.0), 4, 0.07, cols)
	# A lightning rod flag.
	U.flag_pole(kit, Vector3(GX, ty + 3.0, GZ), 1.5, steel, U.gloss(U.RED), U.matte(U.SUN), Vector3(-1.0, 0.0, 0.3).normalized(), 1.3)


static func _yard(kit: MeshKit, deck: float) -> void:
	var white: Color = U.gloss(U.WHITE)
	var steel: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var sky: Color = U.gloss(U.SKY)
	var orange: Color = U.matte(U.ORANGE)
	# Fuel tanks: two tall cylinders and a sphere on legs, piped to the rocket's foot.
	for tp: Vector3 in [Vector3(-4.4, 0.0, -1.2), Vector3(-3.4, 0.0, -3.4), Vector3(-4.2, 0.0, 2.2)]:
		var b: Vector3 = Vector3(tp.x, deck, tp.z)
		if tp.z > 2.0:
			for lg: int in 3:
				var la: float = TAU * float(lg) / 3.0
				U.tube(kit, b + Vector3(cos(la) * 0.6, 0.0, sin(la) * 0.6), b + Vector3(cos(la) * 0.25, 1.4, sin(la) * 0.25), 0.07, 0.07, steel, 4, false)
			U.ball(kit, b + Vector3(0.0, 2.2, 0.0), 1.0, white, 12, 8)
			U.torus(kit, Transform3D(Basis.IDENTITY, b + Vector3(0.0, 2.2, 0.0)), 1.01, 0.06, orange, 14, 4)
		else:
			U.tube(kit, b, b + Vector3(0.0, 3.0, 0.0), 0.9, 0.9, white, 12, false)
			U.tube(kit, b + Vector3(0.0, 1.0, 0.0), b + Vector3(0.0, 1.5, 0.0), 0.92, 0.92, orange, 12, false)
			U.dome(kit, b + Vector3(0.0, 3.0, 0.0), 0.9, white, 12, 4)
			U.tube(kit, b, b + Vector3(0.0, 0.3, 0.0), 1.0, 0.95, sky, 12, true)
			U.ball(kit, b + Vector3(0.0, 4.0, 0.0), 0.12, U.glow(U.ORANGE), 6, 4)
			U.tube(kit, b + Vector3(0.0, 3.7, 0.0), b + Vector3(0.0, 4.0, 0.0), 0.04, 0.04, steel, 4, false)
		var dir: Vector3 = Vector3(-b.x, 0.0, -b.z).normalized()
		var start: Vector3 = Vector3(b.x, deck + 0.5, b.z) + dir * 1.1
		U.tube(kit, start, Vector3(dir.x * 2.6, deck + 0.35, dir.z * 2.6) + dir * 0.0 + Vector3(0.0, 0.0, 0.0), 0.12, 0.12, gold, 6, true)
	# The countdown board: five big lamps on a post, near the front.
	var cd: Vector3 = Vector3(-5.0, deck, 3.4)
	U.tube(kit, cd, cd + Vector3(0.0, 3.2, 0.0), 0.12, 0.12, steel, 6, true)
	kit.box(Transform3D(Basis(Vector3.UP, 0.5), cd + Vector3(0.0, 3.6, 0.0)), Vector3(0.7, 1.1, 0.12), U.matte(U.NAVY), 0.04)
	var lamp_cols: Array[Color] = [U.glow(U.RED), U.glow(U.RED), U.glow(U.ORANGE), U.glow(U.SUN), U.glow(U.MINT)]
	for q: int in 5:
		var qp: Vector3 = cd + Vector3(0.0, 3.6 + 0.8 - 0.4 * float(q), 0.0)
		U.ball(kit, qp + Vector3(sin(0.5) * 0.2, 0.0, cos(0.5) * 0.2), 0.17, lamp_cols[q], 8, 5)
	# Floodlight masts and a control booth at the front.
	U.booth(kit, Vector3(2.0, deck, 5.2), 0.0, U.gloss(U.SKY), U.gloss(U.RED), white, U.glass(U.SKY), U.glow(U.SUN))
	U.sign_board(kit, Vector3(-1.8, deck, 5.2), 0.0, 2.6, 0.7, U.matte(U.NAVY), gold, U.glow(U.SUN), steel)
	U.star(kit, Vector3(-1.8, deck + 1.07, 5.3), 0.38, 0.17, 0.08, U.glow(U.SUN), 0.0)
	for sx: float in [-1.0, 1.0]:
		U.lamp(kit, Vector3(sx * 5.4, deck, 4.6), 3.4, steel, U.glow(U.SUN))
