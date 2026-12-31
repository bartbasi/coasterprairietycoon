# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Double Blast: two fat coil towers, one orange and copper, one royal blue and
## silver, each wearing a thundercloud with glowing eyes for a head. A girder
## bridge joins them high up and a plasma ball on it throws bolts to both
## heads. A broad bright ring of 12 riders rides each tower: the orange one is
## fired up and bounces, the blue one climbs, waits and drops. Ground: a power
## station with insulators, cables, two pylons, transformers and a control
## house. 6 by 3 tiles. Palette: orange, copper, royal, silver, sun, violet.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const H: GDScript = preload("res://src/models/rides/new_util_h2.gd")
const H1: GDScript = preload("res://src/models/rides/new_util_h.gd")

const TX: float = 6.6
const GROUND: float = 0.5
const TOWER_TOP: float = 46.0
const CORE_R: float = 2.6
const WIND_R: float = 2.95
const HOLE_R: float = 3.2
const RING_OUT: float = 5.2
const SEAT_R: float = 4.3
const BASE_Y: float = 4.2
const RISE: float = 32.0
const BRIDGE_Y: float = 41.6

## A glass insulator stack: a core with a few umbrella discs.
static func insulator(kit: MeshKit, base: Vector3, h: float, r: float, disc: Color, core: Color, discs: int = 3) -> void:
	U.tube(kit, base, base + Vector3(0.0, h, 0.0), r * 0.32, r * 0.32, core, 5, false)
	for i: int in discs:
		var y: float = base.y + h * (0.15 + 0.7 * float(i) / float(maxi(discs - 1, 1)))
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(base.x, y, base.z)), PackedVector2Array([Vector2(r * 0.32, 0.0), Vector2(r, 0.04), Vector2(r * 0.4, 0.2)]), 6, disc, true)
	U.ball(kit, base + Vector3(0.0, h + 0.1, 0.0), r * 0.4, core, 5, 3)


## One coil tower: body, white bands, a thread of winding and a head flange.
static func tower(kit: MeshKit, cx: float, body: Color, band: Color, wind: Color, flange: Color) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, 0.0)), PackedVector2Array([Vector2(0.0, GROUND), Vector2(CORE_R, GROUND), Vector2(CORE_R, TOWER_TOP - 0.4), Vector2(0.0, TOWER_TOP - 0.4)]), 10, body, true)
	var wprof: PackedVector2Array = PackedVector2Array()
	var y: float = 7.0
	while y < TOWER_TOP - 4.0:
		wprof.append(Vector2(CORE_R - 0.05, y))
		wprof.append(Vector2(WIND_R, y + 0.45))
		wprof.append(Vector2(CORE_R - 0.05, y + 0.9))
		y += 3.4
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, 0.0)), wprof, 10, wind, true)
	for by: float in [4.5, 12.0, 20.0, 28.0, 36.0]:
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, 0.0)), PackedVector2Array([Vector2(CORE_R - 0.05, by), Vector2(WIND_R + 0.05, by + 0.25), Vector2(WIND_R + 0.05, by + 1.25), Vector2(CORE_R - 0.05, by + 1.5)]), 10, band, true)
	# The head flange under the cloud.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, TOWER_TOP - 0.4, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(2.6, 0.0), Vector2(3.6, 0.35), Vector2(3.6, 0.7), Vector2(2.4, 1.1), Vector2(0.0, 1.1)]), 14, flange, true)


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var orange: Color = U.gloss(U.ORANGE)
	var royal: Color = U.gloss(U.ROYAL)
	var sky: Color = U.gloss(U.SKY)
	var sun: Color = U.gloss(U.SUN)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var violet: Color = U.gloss(U.VIOLET)
	var coral: Color = U.gloss(U.CORAL)
	var copper: Color = U.metal("#D2783A")
	var silver: Color = U.metal("#B9C7E8")
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var dark_steel: Color = U.metal("#4A4F78")
	var lit_sun: Color = U.glow(U.SUN)
	var lit_sky: Color = U.glow(U.SKY)
	var lit_vio: Color = U.glow("#B79BFF")
	var lit_white: Color = U.glow(U.WHITE)
	var lit_coral: Color = U.glow(U.CORAL)
	var slab: Color = U.matte("#B4B9CB")
	var slab_dk: Color = U.matte("#8E94AD")
	var cream: Color = U.matte("#E8E2D0")
	var teal_g: Color = U.glass(U.TEAL)
	var yellow: Color = U.gloss(U.SUN)
	var black: Color = U.matte("#2A2A3A")
	# ---- The power station ------------------------------------------------------
	kit.block(Vector3(-12.2, 0.0, -6.2), Vector3(12.2, GROUND, 6.2), slab, 0.0, 1)
	kit.block(Vector3(-11.6, GROUND, -5.6), Vector3(11.6, GROUND + 0.06, 5.6), slab_dk, 0.0, 1)
	for hz: float in [-6.0, 6.0]:
		for hi: int in 12:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(-11.0 + float(hi) * 2.0, GROUND + 0.05, hz)), Vector3(1.0, 0.05, 0.22), yellow if hi % 2 == 0 else black, 0.0)
	for s: float in [-1.0, 1.0]:
		var fire: bool = s < 0.0
		var fired_t: bool = fire
		var body: Color = orange if fire else royal
		var wind: Color = copper if fire else silver
		var cx: float = TX * s
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cx, GROUND, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(5.0, 0.0), Vector2(5.0, 0.5), Vector2(4.5, 1.0), Vector2(4.0, 1.5), Vector2(0.0, 1.5)]), 8, slab_dk, false)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(cx, GROUND + 0.6, 0.0)), 5.02, 0.12, lit_sun if fire else lit_sky, 18, 4)
		tower(kit, cx, body, white, wind, navy)
		# Dashed glowing lines up the tower.
		for gl: int in 1:
			var ga: float = TAU * float(gl) + (0.5 if fire else 1.1)
			var gp: Vector3 = Vector3(cx + cos(ga) * (WIND_R + 0.06), 0.0, sin(ga) * (WIND_R + 0.06))
			var gy: float = 7.0
			while gy < TOWER_TOP - 5.0:
				U.tube(kit, gp + Vector3(0.0, gy, 0.0), gp + Vector3(0.0, gy + 0.9, 0.0), 0.1, 0.1, lit_sun if fire else lit_sky, 4, false)
				gy += 3.4
		# The head: a thundercloud with glowing eyes and brows.
		var cc: Color = U.matte("#5A3A6A") if fire else U.matte("#3A3F7A")
		var cm: Color = U.matte("#8A5A86") if fire else U.matte("#6670B0")
		var cp: Color = U.matte("#E6C9D6") if fire else U.matte("#CFD8F0")
		H.cloud(kit, Vector3(cx, TOWER_TOP + 0.4, 0.0), 5.0, 6.4, cc, cm, cp, lit_coral if fire else lit_sky, 31 if fire else 32, 3)
		var eye: Color = lit_sun if fire else lit_white
		for ez: float in [-1.0, 1.0]:
			kit.sphere(Vector3(cx + ez * 1.7, TOWER_TOP + 3.9, 4.2), 1.0, eye, 8, 5, true, Vector3(0.9, 1.2, 0.4))
			kit.sphere(Vector3(cx + ez * 1.7 + ez * 0.08, TOWER_TOP + 3.8, 4.5), 0.42, black, 6, 4, true, Vector3(0.9, 1.1, 0.4))
			kit.box(Transform3D(Basis(Vector3.BACK, -ez * 0.35), Vector3(cx + ez * 1.5, TOWER_TOP + 5.0, 3.5)), Vector3(1.1, 0.22, 0.25), black, 0.05)
		U.plate(kit, H.zig_outline(1.4, 0.5, 3, 0.3, 90 if fire else 91), 0.2, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(cx, TOWER_TOP + 1.8, 4.3)), eye)
		# A lightning rod on the crown.
		U.tube(kit, Vector3(cx, TOWER_TOP + 5.5, 0.0), Vector3(cx, TOWER_TOP + 8.6, 0.0), 0.16, 0.06, steel, 6, true)
		U.ball(kit, Vector3(cx, TOWER_TOP + 8.8, 0.0), 0.35, lit_sun if fire else lit_sky, 6, 4)
		# Stairs up to the loading deck beside the ring, at the front.
		var rise_dir: float = -1.0 if fired_t else 1.0
		var foot_x: float = 2.4 * rise_dir
		var top_x: float = foot_x + rise_dir * 6.0
		U.stairs(kit, Vector3(foot_x, GROUND, 5.5), -rise_dir * PI * 0.5, 1.0, 14, 0.265, 0.42, slab, navy)
		kit.block(Vector3(minf(top_x, top_x + rise_dir * 2.2), GROUND, 5.0), Vector3(maxf(top_x, top_x + rise_dir * 2.2), BASE_Y - 0.1, 5.9), slab, 0.0, 1)
		U.railing(kit, Vector3(foot_x, GROUND, 5.0), Vector3(top_x, BASE_Y - 0.1, 5.0), 0.9, white, body, 1.2)
		U.railing(kit, Vector3(foot_x, GROUND, 5.9), Vector3(top_x, BASE_Y - 0.1, 5.9), 0.9, white, body, 1.2)
		# A transformer at the back with fins and three bushings.
		var tp: Vector3 = Vector3(cx + 1.0 * s, GROUND, -5.5)
		kit.block(tp + Vector3(-1.5, 0.0, -0.7), tp + Vector3(1.5, 1.9, 0.7), cream, 0.0, 1)
		for fi: int in 2:
			kit.box(Transform3D(Basis.IDENTITY, tp + Vector3(-1.0 + float(fi) * 0.4, 0.95, 0.78)), Vector3(0.05, 0.8, 0.12), steel, 0.0)
		for bi: int in 3:
			U.tube(kit, tp + Vector3(-0.9 + float(bi) * 0.9, 1.9, 0.0), tp + Vector3(-0.9 + float(bi) * 0.9, 2.9, 0.0), 0.12, 0.12, teal_g if fire else cream, 5, true)
		U.plate(kit, H1.bolt_outline(0.55), 0.08, Transform3D(Basis.IDENTITY, tp + Vector3(0.0, 1.0, 0.76)), lit_sun if fire else lit_sky)
	# The bridge: a deep girder with a window row, one half orange, one blue.
	kit.block(Vector3(-5.4, BRIDGE_Y, -1.3), Vector3(0.0, BRIDGE_Y + 2.8, 1.3), orange, 0.0, 1)
	kit.block(Vector3(0.0, BRIDGE_Y, -1.3), Vector3(5.4, BRIDGE_Y + 2.8, 1.3), royal, 0.0, 1)
	kit.block(Vector3(-5.5, BRIDGE_Y + 2.6, -1.5), Vector3(5.5, BRIDGE_Y + 3.0, 1.5), white, 0.0, 1)
	kit.block(Vector3(-5.5, BRIDGE_Y - 0.2, -1.5), Vector3(5.5, BRIDGE_Y + 0.3, 1.5), navy, 0.0, 1)
	for wi: int in 7:
		var wx: float = -4.5 + float(wi) * 1.5
		for wz: float in [-1.32, 1.32]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(wx, BRIDGE_Y + 1.5, wz)), Vector3(0.45, 0.6, 0.04), lit_sun if wx < 0.0 else lit_sky, 0.0)
	# The plasma ball on a copper stand, with bolts to both heads.
	kit.cylinder(Vector3(0.0, BRIDGE_Y + 3.0, 0.0), Vector3(0.0, BRIDGE_Y + 7.2, 0.0), 0.9, 0.6, 10, copper, true, true)
	for pr: int in 3:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, BRIDGE_Y + 3.6 + float(pr) * 1.0, 0.0)), 0.78 - 0.08 * float(pr), 0.12, gold, 12, 4)
	var ball_c: Vector3 = Vector3(0.0, BRIDGE_Y + 8.8, 0.0)
	kit.sphere(ball_c, 1.2, lit_vio, 12, 8)
	kit.sphere(ball_c, 0.8, lit_white, 8, 6)
	for bs: float in [-1.0, 1.0]:
		var head_c: Vector3 = Vector3(bs * (TX - 2.8), TOWER_TOP + 3.0, 0.0)
		var dirb: Vector3 = (ball_c - head_c)
		var lenb: float = dirb.length()
		var db: Vector3 = dirb.normalized()
		var yv: Vector3 = -db
		var xv: Vector3 = yv.cross(Vector3.BACK).normalized()
		var bb: Basis = Basis(xv, yv, xv.cross(yv).normalized())
		U.plate(kit, H.zig_outline(lenb, 0.9, 5, 0.5, 50 + int(bs)), 0.34, Transform3D(bb, head_c.lerp(ball_c, 0.5)), lit_sun if bs < 0.0 else lit_sky)
		U.plate(kit, H.zig_outline(lenb * 0.8, 0.55, 4, 0.5, 60 + int(bs)), 0.3, Transform3D(bb * Basis(Vector3.UP, 0.0), head_c.lerp(ball_c, 0.5) + Vector3(0.0, 0.0, 0.5)), lit_white)
	# One great bolt over the top between the two crowns.
	var tcrown_l: Vector3 = Vector3(-TX + 1.0, TOWER_TOP + 7.2, 0.0)
	var tcrown_r: Vector3 = Vector3(TX - 1.0, TOWER_TOP + 7.0, 0.0)
	var bigv: Vector3 = tcrown_r - tcrown_l
	var bigb: Basis = Basis(Vector3.BACK, atan2(bigv.y, bigv.x) + PI * 0.5)
	U.plate(kit, H.zig_outline(bigv.length(), 1.0, 8, 0.7, 77), 0.3, Transform3D(bigb, tcrown_l.lerp(tcrown_r, 0.5)), lit_vio)
	# Cables from each tower foot to the control house, in the trench.
	for cs: float in [-1.0, 1.0]:
		for cz: float in [-0.5, 0.5]:
			U.tube(kit, Vector3(cs * (TX - 3.6), GROUND + 0.2, cz), Vector3(cs * 1.5, GROUND + 0.2, cz), 0.16, 0.16, copper if cs < 0.0 else silver, 6, true)
			for cl: int in 4:
				kit.box(Transform3D(Basis.IDENTITY, Vector3(cs * (2.6 + float(cl) * 0.95), GROUND + 0.2, cz)), Vector3(0.1, 0.22, 0.26), black, 0.02)
	# The control house in the middle: long and narrow, with a mast.
	kit.block(Vector3(-1.1, GROUND, -3.6), Vector3(1.1, GROUND + 3.0, 2.0), cream, 0.0, 1)
	kit.block(Vector3(-1.3, GROUND + 3.0, -3.8), Vector3(1.3, GROUND + 3.35, 2.2), U.gloss(U.CORAL), 0.0, 1)
	kit.block(Vector3(-1.0, GROUND + 3.35, -3.0), Vector3(1.0, GROUND + 3.8, 1.4), U.gloss(U.SKY), 0.0, 1)
	for wz2: float in [-2.6, -1.0, 0.6]:
		for wxs: float in [-1.11, 1.11]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(wxs, GROUND + 1.9, wz2)), Vector3(0.04, 0.5, 0.45), lit_sun, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, GROUND + 1.0, 2.02)), Vector3(0.55, 0.95, 0.04), navy, 0.02)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, GROUND + 2.6, 2.04)), Vector3(0.9, 0.35, 0.04), lit_sun, 0.0)
	U.tube(kit, Vector3(0.0, GROUND + 3.8, -1.0), Vector3(0.0, GROUND + 7.5, -1.0), 0.1, 0.05, steel, 6, true)
	U.ball(kit, Vector3(0.0, GROUND + 7.7, -1.0), 0.25, lit_coral, 6, 4)
	kit.dome(Vector3(0.0, GROUND + 5.4, -1.0) + Vector3(0.4, 0.0, 0.0), 0.8, white, 10, 4, 0.5)
	# Two pylons at the back corners with cables strung between.
	for ps: float in [-1.0, 1.0]:
		var pb: Vector3 = Vector3(ps * 10.7, GROUND, -5.4)
		for lx: float in [-1.0, 1.0]:
			U.tube(kit, pb + Vector3(lx * 1.0, 0.0, 0.0), pb + Vector3(lx * 0.4, 17.0, 0.0), 0.2, 0.12, dark_steel, 5, false)
		for ly: float in [3.0, 7.5, 12.0]:
			U.tube(kit, pb + Vector3(-lerpf(1.0, 0.4, ly / 17.0), ly, 0.0), pb + Vector3(lerpf(1.0, 0.4, ly / 17.0), ly, 0.0), 0.1, 0.1, steel, 4, false)
	for cy: float in [12.0]:
		for cx2: float in [-0.5, 0.5]:
			U.cable(kit, Vector3(-10.7 + cx2, cy, -5.4), Vector3(10.7 + cx2, cy, -5.4), 3.0, black, 8, 0.07)
	# Entrance: a booth and a sign with a bolt.
	U.booth(kit, Vector3(0.0, GROUND, 5.4), 0.0, white, coral, sun, U.glass(U.SKY), lit_sun)
	U.sign_board(kit, Vector3(0.0, GROUND, 3.4), 0.0, 2.4, 0.9, navy, gold, lit_sun, steel)
	U.plate(kit, H1.bolt_outline(0.4), 0.1, Transform3D(Basis.IDENTITY, Vector3(-0.5, GROUND + 1.47, 3.56)), lit_sun)
	U.plate(kit, H1.bolt_outline(0.4), 0.1, Transform3D(Basis.IDENTITY, Vector3(0.5, GROUND + 1.47, 3.56)), lit_sky)
	H.paint(kit, [orange, royal, sun, slab] as Array[Color])
	result.lights = [Vector3(0.0, BRIDGE_Y + 9.0, 0.0), Vector3(-TX, 24.0, 0.0), Vector3(TX, 24.0, 0.0), Vector3(0.0, 2.0, 4.0)]
	# ---- Parts: the two cars ----------------------------------------------------------
	for s2: float in [-1.0, 1.0]:
		var fired: bool = s2 < 0.0
		var body2: Color = orange if fired else royal
		var trim2: Color = sun if fired else sky
		var lit2: Color = lit_sun if fired else lit_sky
		var car: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = []
		# The collar on the tower, a thick closed loop with a glowing belt.
		car.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(HOLE_R, -1.7), Vector2(3.8, -1.7), Vector2(3.9, -1.5), Vector2(3.9, 0.7), Vector2(3.8, 0.9), Vector2(HOLE_R, 0.9), Vector2(HOLE_R, -1.7)]), 16, white, true)
		U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.4, 0.0)), 3.92, 0.17, body2, 16, 5)
		U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), 3.92, 0.12, lit2, 16, 4)
		# The deck: a bright dish with a thick underside.
		U.sectors(car, 0.0, 3.7, RING_OUT - 0.1, body2, white, 16)
		car.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(RING_OUT - 0.1, 0.0), Vector2(RING_OUT, -0.15), Vector2(RING_OUT - 0.5, -0.95), Vector2(3.4, -1.05)]), 16, navy, true)
		U.annulus(car, 0.02, SEAT_R + 0.6, SEAT_R + 0.74, trim2, 16)
		U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), RING_OUT - 0.05, 0.2, gold, 16, 5)
		U.bulb_circle(car, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.2, 0.0)), RING_OUT + 0.16, 16, 0.12, [lit2, lit_white] as Array[Color])
		U.bulb_circle(car, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.7, 0.0)), RING_OUT - 0.6, 12, 0.11, [lit_vio, lit2] as Array[Color])
		U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.0, 0.0)), RING_OUT - 1.0, 0.2, lit2, 20, 4)
		# The canopy ring on twelve posts, with flames or bolts standing on it.
		var can_y: float = 2.9
		U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, can_y, 0.0)), RING_OUT - 0.2, 0.26, body2, 14, 4)
		U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, can_y + 0.3, 0.0)), RING_OUT - 0.2, 0.1, trim2, 14, 4)
		for pk: int in 6:
			var pa: float = TAU * (float(pk) + 0.5) / 6.0
			var pd: Vector3 = Vector3(cos(pa), 0.0, sin(pa))
			U.tube(car, pd * (RING_OUT - 0.2), pd * (RING_OUT - 0.2) + Vector3(0.0, can_y, 0.0), 0.12, 0.12, steel, 6, true)
			var fk: float = 1.5 + 0.5 * float(pk % 2)
			var tfm: Transform3D = Transform3D(Basis(Vector3.UP, -pa + PI * 0.5), pd * (RING_OUT - 0.2) + Vector3(0.0, can_y + 0.25, 0.0))
			if fired:
				var fo: PackedVector2Array = H1.flame_outline(1.1, fk)
				U.plate(car, fo, 0.2, tfm, lit_coral if pk % 2 == 0 else lit_sun)
			else:
				var zo: PackedVector2Array = H.zig_outline(fk, 0.5, 3, 0.25, 70 + pk)
				for zi: int in zo.size():
					zo[zi] += Vector2(0.0, fk * 0.5)
				U.plate(car, zo, 0.2, tfm, lit_sky if pk % 2 == 0 else lit_white)
			U.bulb(car, pd * (RING_OUT + 0.1) + Vector3(0.0, can_y, 0.0), 0.15, lit2)
		for i2: int in 12:
			var a2: float = TAU * float(i2) / 12.0
			var o: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
			var at: Vector3 = o * SEAT_R + Vector3(0.0, 0.05, 0.0)
			var sxf: Transform3D = H1.seat_at(at, o)
			H1.seat(car, sxf, white if i2 % 2 == 0 else trim2, navy, 0.6, false)
			seats.append(sxf)
		H.paint(car, [orange, royal, sun, slab] as Array[Color])
		var piv: Transform3D = Transform3D(Basis.IDENTITY, Vector3(TX * s2, BASE_Y, 0.0))
		var car_i: int = -1
		if fired:
			car_i = ContentUtil.add_part(result, car, piv, -1, "launch", Vector3.UP, 0.0, RISE, 0.0)
		else:
			car_i = ContentUtil.add_part(result, car, piv, -1, "drop", Vector3.UP, 0.0, RISE * 0.9, 0.0)
		for xf2: Transform3D in seats:
			ContentUtil.add_seat(result, car_i, xf2)
	# Sparks circle the neck under each head.
	for s3: float in [-1.0, 1.0]:
		var sp: MeshKit = MeshKit.new()
		U.torus(sp, Transform3D.IDENTITY, 4.4, 0.09, lit_vio, 18, 4)
		for q: int in 6:
			var qa: float = TAU * float(q) / 6.0
			sp.sphere(Vector3(cos(qa) * 4.4, 0.0, sin(qa) * 4.4), 0.34, lit_sun if s3 < 0.0 else lit_sky, 6, 4)
		var sp_i: int = ContentUtil.add_part(result, sp, Transform3D(Basis.IDENTITY, Vector3(TX * s3, TOWER_TOP + 1.9, 0.0)), -1, "spin", Vector3.UP, 1.7 * -s3, 0.0, 0.0)
		ContentUtil.set_idle(result, sp_i, 1.0)
	return ContentUtil.finish(result, kit)
