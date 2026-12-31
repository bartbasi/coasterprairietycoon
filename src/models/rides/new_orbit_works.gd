# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Orbit works, 8 by 8 tiles. Brass, navy and cream with copper, ocean blue,
## violet and a burning sun. A clockwork model of the solar system: four
## planets hang from four brass arms of different length and height on one
## tall mast, each arm turning at its own speed. Round each planet turns a
## ring of riders, and two of the planets carry a moon with six riders that
## circles them. The sun on top of the mast burns and a gold armillary turns
## round it. Gears turn on the floor, a clock gate stands at the front.
## Seat order: planet 1 to 4 (ring seats, then the moon of that planet), at
## each ring or moon round the circle starting at the front.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const SUN_Y: float = 23.6
const MAST_TOP: float = 22.8

## Per planet: orbit radius, arm height, planet radius, drop from the arm to the
## planet center, seat ring radius, seats, moon orbit radius (0 none), arm speed,
## ring speed, moon speed.
const PLANETS: Array[Dictionary] = [
	{"r": 5.2, "h": 4.4, "rp": 1.8, "drop": 2.2, "ring": 2.45, "n": 8, "moon": 0.0, "arm": 0.42, "spin": 0.7, "ms": 0.0},
	{"r": 8.0, "h": 11.0, "rp": 2.55, "drop": 3.0, "ring": 3.2, "n": 10, "moon": 5.3, "arm": -0.30, "spin": -0.6, "ms": 0.55},
	{"r": 9.0, "h": 17.5, "rp": 2.85, "drop": 3.3, "ring": 3.5, "n": 10, "moon": 5.6, "arm": 0.22, "spin": 0.5, "ms": -0.5},
	{"r": 12.8, "h": 20.3, "rp": 2.25, "drop": 2.7, "ring": 2.9, "n": 8, "moon": 0.0, "arm": -0.16, "spin": -0.8, "ms": 0.0},
]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var cols: Array[Color] = [U.gloss(U.ROYAL), U.metal(E.BRASS), U.gloss(U.WARM), U.gloss(U.NAVY)]
	_base(kit)
	_mast(kit)
	_gate(kit)
	E.paint(kit, cols)
	# The sun and the armillary.
	var sun: MeshKit = MeshKit.new()
	_sun(sun)
	E.paint(sun, cols)
	ContentUtil.add_part(result, sun, Transform3D(Basis.IDENTITY, Vector3(0.0, SUN_Y, 0.0)), -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	var arm_k: MeshKit = MeshKit.new()
	_armillary(arm_k)
	E.paint(arm_k, cols)
	ContentUtil.add_part(result, arm_k, Transform3D(Basis.IDENTITY, Vector3(0.0, SUN_Y, 0.0)), -1, "spin", Vector3(0.3, 1.0, 0.1).normalized(), -0.6, 0.0, 0.0)
	# Planets, rings and moons.
	for i: int in 4:
		var d: Dictionary = PLANETS[i]
		var r: float = d["r"]
		var h: float = d["h"]
		var drop: float = d["drop"]
		var arm: MeshKit = MeshKit.new()
		_arm(arm, i)
		E.paint(arm, cols)
		var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis(Vector3.UP, float(i) * 1.7), Vector3(0.0, h, 0.0)), -1, "spin", Vector3.UP, float(d["arm"]), 0.0, 0.0)
		var ring: MeshKit = MeshKit.new()
		_ring(ring, i)
		E.paint(ring, cols)
		var ring_i: int = ContentUtil.add_part(result, ring, Transform3D(Basis.IDENTITY, Vector3(r, -drop, 0.0)), arm_i, "spin", Vector3.UP, float(d["spin"]), 0.0, 0.0)
		var n: int = d["n"]
		for k: int in n:
			var a: float = TAU * float(k) / float(n) + PI * 0.5
			var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
			ContentUtil.add_seat(result, ring_i, Transform3D(ContentUtil.yaw_forward(out), out * float(d["ring"]) + Vector3(0.0, 0.62, 0.0)))
		if float(d["moon"]) > 0.0:
			var moon: MeshKit = MeshKit.new()
			_moon(moon, float(d["moon"]), i)
			E.paint(moon, cols)
			var moon_i: int = ContentUtil.add_part(result, moon, Transform3D(Basis.IDENTITY, Vector3(r, -drop - (float(d["rp"]) + 0.3), 0.0)), arm_i, "spin", Vector3.UP, float(d["ms"]), 0.0, 0.0)
			for k2: int in 6:
				var b: float = TAU * float(k2) / 6.0 + PI * 0.5
				var out2: Vector3 = Vector3(cos(b), 0.0, sin(b))
				ContentUtil.add_seat(result, moon_i, Transform3D(ContentUtil.yaw_forward(out2), Vector3(float(d["moon"]), 0.0, 0.0) + out2 * 0.9 + Vector3(0.0, 0.64, 0.0)))
	# Clock gate hand and a turning gear.
	var hand: MeshKit = MeshKit.new()
	_hand(hand)
	ContentUtil.add_part(result, hand, Transform3D(Basis.IDENTITY, Vector3(0.0, 6.4, 15.3)), -1, "spin", Vector3(0.0, 0.0, 1.0), -0.5, 0.0, 0.0)
	var ga: MeshKit = MeshKit.new()
	_gear(ga, 2.2, 2.6, 16, U.metal(E.BRASS), U.gloss(U.NAVY))
	ContentUtil.add_part(result, ga, Transform3D(Basis.IDENTITY, Vector3(-11.0, 0.5, 11.5)), -1, "spin", Vector3.UP, 0.4, 0.0, 0.0)
	result.lights = [Vector3(0.0, SUN_Y, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(-3.8, 3.0, 14.3), Vector3(3.8, 3.0, 14.3)]
	return ContentUtil.finish(result, kit)


# ----------------------------------------------------------------- base, mast, gate

static func _base(kit: MeshKit) -> void:
	var brass: Color = U.metal(E.BRASS)
	var navy: Color = U.gloss(U.NAVY)
	var warm: Color = U.gloss(U.WARM)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(15.8, 0.0), Vector2(15.8, 0.3), Vector2(15.4, 0.45), Vector2(15.0, 0.45), Vector2(0.0, 0.45)]), 28, brass, true)
	U.annulus(kit, 0.46, 0.0, 14.9, navy, 22)
	# Levels: a low stone step round the edge, a water channel between the
	# third and fourth orbit, a raised dais under the mast, and rocks with crystals.
	var stone: Color = U.gloss(E.STONE)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(16.1, 0.0), Vector2(16.1, 0.18), Vector2(15.95, 0.26), Vector2(15.7, 0.3), Vector2(15.7, 0.0)]), 28, stone, true)
	U.annulus(kit, 0.47, 11.3, 11.9, E.water("#3FB6E8"), 22)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.47, 0.0)), 11.3, 0.1, stone, 22, 3)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.47, 0.0)), 11.9, 0.1, stone, 22, 3)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.6, 0.45), Vector2(3.4, 0.9), Vector2(0.0, 0.9)]), 20, brass, true)
	U.annulus(kit, 0.91, 2.6, 3.3, navy, 20)
	var rock_cols: Array[Color] = [U.gloss(E.STONE_D), U.gloss(E.STONE), U.gloss("#7C7FA8")]
	var crys: Array[Color] = [U.glow(U.SKY), U.glow(U.PINK), U.glow(U.MINT)]
	for q: int in 3:
		var qa: float = 3.7 + float(q) * 1.1
		var qc: Vector3 = Vector3(cos(qa), 0.0, sin(qa)) * 13.6
		kit.sphere(qc + Vector3(0.0, 0.3, 0.0), 1.5, rock_cols[q], 7, 4, false, Vector3(1.3, 0.8, 1.0), Basis(Vector3.UP, qa))
		for c: int in 2:
			var ca: float = float(c) * 2.1 + float(q)
			var cb: Vector3 = qc + Vector3(cos(ca) * 0.5, 0.9, sin(ca) * 0.5)
			kit.cylinder(cb, cb + Vector3(cos(ca) * 0.25, 1.1 + 0.3 * float(c), sin(ca) * 0.25), 0.22, 0.0, 5, crys[(q + c) % 3], false, false)
	# The four orbits, inlaid, with a small plate where each planet's name would be.
	for d: Dictionary in PLANETS:
		var r: float = d["r"]
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 0.0)), r, 0.16, brass, 24, 3)
		var a: float = float(PLANETS.find(d)) * 1.9 + 0.5
		U.ball(kit, Vector3(cos(a) * r, 0.55, sin(a) * r), 0.3, brass, 8, 4, Vector3(1.0, 0.4, 1.0))
	# Stars in the floor.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var star_cols: Array[Color] = [U.glow(U.WHITE), U.glow(U.SUN), U.glow(U.SKY), U.glow(U.PINK)]
	for k: int in 16:
		var ra: float = rng.randf_range(2.0, 14.0)
		var ang: float = rng.randf() * TAU
		if absf(wrapf(ang - PI * 0.5, -PI, PI)) < 0.35 and ra > 8.0:
			continue
		U.bulb(kit, Vector3(cos(ang) * ra, 0.52, sin(ang) * ra), 0.13, star_cols[k % 4])
	# Four-point stars inlaid in glow, and a clock face round the rim: strokes for the hours.
	for k3: int in 7:
		var sa: float = 0.9 + float(k3) * 0.85
		var sr: float = 8.5 + 1.1 * float(k3 % 3)
		if absf(wrapf(sa - PI * 0.5, -PI, PI)) < 0.4:
			continue
		var sp: Vector3 = Vector3(cos(sa) * sr, 0.5, sin(sa) * sr)
		U.bx(kit, Transform3D(Basis(Vector3.UP, sa), sp), Vector3(0.45, 0.03, 0.06), U.glow(U.SKY))
		U.bx(kit, Transform3D(Basis(Vector3.UP, sa + PI * 0.5), sp), Vector3(0.3, 0.03, 0.06), U.glow(U.SKY))
	var cream: Color = U.gloss(U.WARM)
	for h: int in 12:
		var ha: float = TAU * float(h) / 12.0
		if absf(wrapf(ha - PI * 0.5, -PI, PI)) < 0.5:
			continue
		var strokes: int = 1 + (h % 3)
		for st: int in strokes:
			var off: float = (float(st) - float(strokes - 1) * 0.5) * 0.22
			var rr: float = 14.4
			var pos: Vector3 = Vector3(cos(ha) * rr, 0.48, sin(ha) * rr) + Vector3(-sin(ha), 0.0, cos(ha)) * off
			U.bx(kit, Transform3D(Basis(Vector3.UP, -ha), pos), Vector3(0.38, 0.025, 0.05), cream if h % 3 != 0 else U.metal(U.GOLD))
	# A ring of bulbs along the curb, and cream posts with gold caps.
	var bc: Array[Color] = [U.glow(U.SUN), U.glow(U.ORANGE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, 0.0)), 15.86, 20, 0.1, bc)
	for k2: int in 8:
		var pa: float = TAU * (float(k2) + 0.5) / 8.0
		if absf(wrapf(pa - PI * 0.5, -PI, PI)) < 0.5:
			continue
		var base: Vector3 = Vector3(cos(pa) * 14.9, 0.45, sin(pa) * 14.9)
		U.tube(kit, base, base + Vector3(0.0, 1.4, 0.0), 0.2, 0.16, warm, 8, true)
		U.ball(kit, base + Vector3(0.0, 1.55, 0.0), 0.3, brass, 8, 5)
		U.ball(kit, base + Vector3(0.0, 1.95, 0.0), 0.16, U.glow(U.SUN), 6, 4)
	# Two static gears next to the moving ones, half sunk in the floor.
	_static_gear(kit, Vector3(-12.2, 0.46, 3.0), 2.4, 3.0, 14, U.metal(E.COPPER))
	_static_gear(kit, Vector3(12.8, 0.46, -2.0), 2.0, 2.5, 14, U.metal(E.BRASS))
	_static_gear(kit, Vector3(-6.8, 0.46, 11.5), 1.65, 2.0, 12, U.metal(E.COPPER))
	# Steps at the front and a booth.
	U.stairs(kit, Vector3(0.0, 0.0, 15.7), 0.0, 3.2, 2, 0.22, 0.5, warm, brass)
	U.booth(kit, Vector3(9.0, 0.45, 11.8), -0.5, U.gloss(U.ROYAL), brass, warm, U.glass(U.SKY), U.glow(U.SUN))
	E.gull(kit, Vector3(9.0, 0.45 + 2.3, 11.8), 0.4, 1.0)


static func _static_gear(kit: MeshKit, c: Vector3, r_root: float, r_tip: float, teeth: int, col: Color) -> void:
	var outline: PackedVector2Array = _gear_outline(r_root, r_tip, teeth)
	kit.extrude(outline, 0.0, 0.18, col, Transform3D(Basis.IDENTITY, c))
	U.ball(kit, c + Vector3(0.0, 0.2, 0.0), 0.5, U.metal(E.BRASS), 8, 4, Vector3(1.0, 0.5, 1.0))
	U.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.2, 0.0)), r_root * 0.6, 0.07, U.gloss(U.NAVY), 14, 4)


static func _gear_outline(r_root: float, r_tip: float, teeth: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var step: float = TAU / float(teeth)
	for i: int in teeth:
		var a: float = step * float(i)
		for p: Vector2 in [Vector2(-0.32, r_root), Vector2(-0.16, r_tip), Vector2(0.16, r_tip), Vector2(0.32, r_root)]:
			var ang: float = a + p.x * step
			out.append(Vector2(cos(ang), sin(ang)) * p.y)
	return out


static func _gear(kit: MeshKit, r_root: float, r_tip: float, teeth: int, col: Color, hole: Color) -> void:
	kit.extrude(_gear_outline(r_root, r_tip, teeth), 0.0, 0.2, col, Transform3D.IDENTITY)
	var holes: int = 5
	for k: int in holes:
		var a: float = TAU * float(k) / float(holes)
		var c: Vector3 = Vector3(cos(a), 0.0, sin(a)) * r_root * 0.58
		kit.lathe(Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.21, 0.0)), PackedVector2Array([Vector2(r_root * 0.22, 0.0), Vector2(0.0, 0.0)]), 8, hole, false)
	U.annulus(kit, 0.21, 0.0, r_root * 0.22, U.gloss(E.STONE), 10)
	U.ball(kit, Vector3(0.0, 0.3, 0.0), r_root * 0.16, U.glow(U.SUN), 7, 4, Vector3(1.0, 0.6, 1.0))
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), r_root * 0.86, 0.06, U.metal(U.GOLD), 18, 4)


static func _mast(kit: MeshKit) -> void:
	var brass: Color = U.metal(E.BRASS)
	var copper: Color = U.metal(E.COPPER)
	var cream: Color = U.gloss(U.WARM)
	var navy: Color = U.gloss(U.NAVY)
	# A stepped foot with a ring of organ pipes and gauges.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(2.6, 0.0), Vector2(2.6, 0.5), Vector2(2.2, 0.8), Vector2(1.4, 1.1), Vector2(1.2, 1.9), Vector2(0.0, 1.9)]), 16, navy, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.95, 0.0)), 2.3, 0.14, brass, 18, 5)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0 + 0.2
		var p: Vector3 = Vector3(cos(a), 0.0, sin(a)) * 2.0
		var h: float = 2.0 + 0.5 * float(k % 3)
		U.tube(kit, p + Vector3(0.0, 0.5, 0.0), p + Vector3(0.0, 0.5 + h, 0.0), 0.2, 0.2, copper if k % 2 == 0 else brass, 8, true)
		U.ball(kit, p + Vector3(0.0, 0.5 + h + 0.12, 0.0), 0.15, U.glow(U.ORANGE), 6, 3)
	for k2: int in 4:
		var ga: float = TAU * float(k2) / 4.0 + 0.8
		var gp: Vector3 = Vector3(cos(ga), 0.0, sin(ga)) * 1.55 + Vector3(0.0, 1.9, 0.0)
		var gb: Basis = Basis(Vector3.UP, -ga + PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5)
		kit.lathe(Transform3D(gb, gp), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(0.4, 0.1), Vector2(0.0, 0.1)]), 10, cream, false)
		U.tube(kit, gp + gb * Vector3(0.0, 0.14, 0.0), gp + gb * Vector3(0.18, 0.14, -0.2), 0.02, 0.02, U.matte(U.RED), 3, false)
	# The mast: a spiral of brass and copper with bearing collars where each arm turns.
	U.spiral_column(kit, 2.4, MAST_TOP, 1.0, 0.55, brass, copper, 12, 1.0, 0.35)
	for d: Dictionary in PLANETS:
		var h: float = d["h"]
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, h, 0.0)), 1.0, 0.22, U.metal(U.GOLD), 16, 5)
		kit.cylinder(Vector3(0.0, h - 0.5, 0.0), Vector3(0.0, h + 0.5, 0.0), 0.86, 0.86, 12, navy, true, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, MAST_TOP, 0.0)), 0.6, 0.2, U.metal(U.GOLD), 12, 5)
	kit.cylinder(Vector3(0.0, MAST_TOP - 0.1, 0.0), Vector3(0.0, SUN_Y, 0.0), 0.45, 0.35, 10, brass, true, true)


static func _gate(kit: MeshKit) -> void:
	var brass: Color = U.metal(E.BRASS)
	var navy: Color = U.gloss(U.NAVY)
	var cream: Color = U.gloss(U.WARM)
	var royal: Color = U.gloss(U.ROYAL)
	# Two pillars with gear medallions, a cream clock face between them.
	for s: float in [-1.0, 1.0]:
		kit.block(Vector3(s * 4.0 - 0.6, 0.45, 14.7), Vector3(s * 4.0 + 0.6, 5.2, 15.9), royal, 0.08, 1)
		kit.block(Vector3(s * 4.0 - 0.8, 5.2, 14.5), Vector3(s * 4.0 + 0.8, 5.5, 16.1), brass, 0.05, 1)
		U.ball(kit, Vector3(s * 4.0, 5.9, 15.3), 0.35, U.glow(U.SUN), 8, 5)
		kit.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 4.0, 3.2, 15.92)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.45, 0.05), Vector2(0.0, 0.05)]), 10, brass, false)
		kit.lathe(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(s * 4.0, 3.2, 14.68)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.45, 0.05), Vector2(0.0, 0.05)]), 10, brass, false)
	kit.block(Vector3(-4.8, 5.0, 14.8), Vector3(4.8, 5.4, 15.8), navy, 0.06, 1)
	# The clock: a rimmed disc facing both ways, twelve bulbs for the hours.
	for z: float in [-1.0, 1.0]:
		kit.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * z), Vector3(0.0, 6.4, 15.3 + z * 0.24)), PackedVector2Array([Vector2(1.8, 0.0), Vector2(0.0, 0.0)]), 20, cream, false)
		kit.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * z), Vector3(0.0, 6.4, 15.3 + z * 0.24)), PackedVector2Array([Vector2(1.85, -0.02), Vector2(1.85, 0.05), Vector2(1.7, 0.05)]), 20, brass, false)
		for h: int in 12:
			var ha: float = TAU * float(h) / 12.0
			U.bulb(kit, Vector3(cos(ha) * 1.5, 6.4 + sin(ha) * 1.5, 15.3 + z * 0.3), 0.1, U.glow(U.ROYAL) if h % 3 == 0 else U.glow(U.SUN))
	kit.cylinder(Vector3(0.0, 6.4, 15.05), Vector3(0.0, 6.4, 15.55), 1.86, 1.86, 20, navy, false, true)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 6.4, 15.3)), 1.88, 0.14, brass, 20, 5)
	# Lamps on the pillars, bunting of little flags down to the curb.
	var flag_cols: Array[Color] = [U.matte(U.ORANGE), U.matte(U.SKY), U.matte(U.SUN), U.matte(U.PINK)]
	U.bunting(kit, Vector3(-4.0, 5.9, 15.3), Vector3(-12.0, 1.6, 10.5), 1.2, 12, 0.5, flag_cols, U.gloss(U.WHITE))
	U.bunting(kit, Vector3(4.0, 5.9, 15.3), Vector3(12.0, 1.6, 10.5), 1.2, 12, 0.5, flag_cols, U.gloss(U.WHITE))


static func _hand(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	for z: float in [-1.0, 1.0]:
		U.plate(kit, PackedVector2Array([Vector2(-0.08, -0.4), Vector2(0.08, -0.4), Vector2(0.06, 1.4), Vector2(0.0, 1.6), Vector2(-0.06, 1.4)]), 0.06, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z * 0.32)), gold)
		U.plate(kit, PackedVector2Array([Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.9), Vector2(-0.07, 0.9)]), 0.06, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), 2.2), Vector3(0.0, 0.0, z * 0.37)), U.gloss(U.RED))
		U.ball(kit, Vector3(0.0, 0.0, z * 0.4), 0.14, gold, 7, 4)


# ----------------------------------------------------------------- the sun

static func _sun(kit: MeshKit) -> void:
	U.ball(kit, Vector3.ZERO, 1.75, U.glow(U.ORANGE), 14, 9)
	U.ball(kit, Vector3.ZERO, 1.85, U.glow(U.SUN), 12, 7, Vector3(1.0, 0.7, 1.0))
	# Flames: fourteen cones, long and short in turn, red and yellow.
	for k: int in 14:
		var a: float = TAU * float(k) / 14.0
		var tilt: float = 0.25 if k % 2 == 0 else 0.0
		var d: Vector3 = Vector3(cos(a) * cos(tilt), sin(tilt) + (0.0 if k % 2 == 0 else 0.0), sin(a) * cos(tilt)).normalized()
		var len: float = 1.0 if k % 2 == 0 else 0.65
		var col: Color = U.glow(U.RED) if k % 2 == 0 else U.glow(U.SUN)
		kit.cylinder(d * 1.4, d * (2.3 + len * 1.2), 0.62, 0.02, 6, col, false, false)
	# A cap of flame up top.
	kit.cylinder(Vector3(0.0, 1.4, 0.0), Vector3(0.0, 3.0, 0.0), 0.7, 0.02, 7, U.glow(U.RED), false, false)
	U.ball(kit, Vector3(0.0, 0.2, 0.0), 0.55, U.glow(U.WHITE), 8, 5, Vector3(1.0, 0.4, 1.0))


static func _armillary(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3.ZERO), 2.5, 0.09, gold, 28, 4)
	U.torus(kit, Transform3D(Basis(Vector3.FORWARD, 0.6), Vector3.ZERO), 2.9, 0.09, U.metal(E.COPPER), 28, 4)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.UP, 1.0), Vector3.ZERO), 3.2, 0.07, gold, 30, 4)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		U.ball(kit, Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5).rotated(Vector3.RIGHT, 0.9) , 0.22, U.glow(U.SKY) if k == 0 else (U.glow(U.PINK) if k == 1 else U.glow(U.MINT)), 7, 4)


# ----------------------------------------------------------------- planets

## One band of color round a sphere of radius r at c, from latitude a0 to a1.
static func _band(kit: MeshKit, c: Vector3, r: float, a0: float, a1: float, col: Color) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	var steps: int = 2
	for j: int in steps + 1:
		var lat: float = lerpf(a0, a1, float(j) / float(steps))
		prof.append(Vector2(r * cos(lat), r * sin(lat)))
	kit.lathe(Transform3D(Basis.IDENTITY, c), prof, 12, col, true, 0.0, PackedColorArray(), 89.0)


static func _planet(kit: MeshKit, c: Vector3, r: float, bands: Array[Color]) -> void:
	var n: int = bands.size()
	for b: int in n:
		var a0: float = -PI * 0.5 + PI * float(b) / float(n)
		var a1: float = -PI * 0.5 + PI * float(b + 1) / float(n)
		_band(kit, c, r, a0, a1, bands[b])
	# A brass belt and rivets, so it reads as built, not grown.
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, 0.12), c), r + 0.04, 0.1, U.glow(U.SUN), 14, 4)


## Arm along +X from its pivot, with the planet hanging at (r, -drop, 0).
static func _arm(kit: MeshKit, i: int) -> void:
	var d: Dictionary = PLANETS[i]
	var r: float = d["r"]
	var drop: float = d["drop"]
	var rp: float = d["rp"]
	var brass: Color = U.metal(E.BRASS)
	var copper: Color = U.metal(E.COPPER)
	var navy: Color = U.gloss(U.NAVY)
	# A truss: a top tube, two side tubes, rungs, and a hub cog.
	U.tube(kit, Vector3(1.0, 0.0, 0.0), Vector3(r, 0.0, 0.0), 0.2, 0.18, brass, 8, true)
	for sz: float in [-0.42, 0.42]:
		U.tube(kit, Vector3(1.0, -0.3, sz), Vector3(r, -0.3, sz), 0.07, 0.07, copper, 5, false)
	var n: int = int(floor((r - 1.2) / 0.9))
	for k: int in n:
		var x: float = 1.3 + 0.9 * float(k)
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, -0.15, 0.0)), Vector3(0.05, 0.05, 0.45), copper)
	# Planet colors differ: copper, ocean, gold, ice.
	var at: Vector3 = Vector3(r, -drop, 0.0)
	var palettes: Array[PackedStringArray] = [
		PackedStringArray(["#B8602E", "#F59A3B", "#FFE3B0", "#F59A3B", "#B8602E"]),
		PackedStringArray(["#1B4FD8", "#4A9BFF", "#1B4FD8", "#4A9BFF", "#17B8C4", "#2FA0FF", "#1B4FD8"]),
		PackedStringArray(["#E8A81C", "#FFAA1E", "#FFF0B0", "#FFAA1E", "#E8A81C"]),
		PackedStringArray(["#7B4FD6", "#FF4F9A", "#FFE3F0", "#FF4F9A", "#7B4FD6"]),
	]
	var pal: Array[Color] = []
	for k: int in palettes[i].size():
		pal.append(U.glow(palettes[i][k]) if k % 2 == 1 else U.gloss(palettes[i][k]))
	_planet(kit, at, rp, pal)
	# Strut down to the planet's pole, ball joints at both ends.
	U.tube(kit, Vector3(r, 0.0, 0.0), Vector3(r, -drop + rp, 0.0), 0.14, 0.14, brass, 6, true)
	U.ball(kit, Vector3(r, 0.0, 0.0), 0.3, U.metal(U.GOLD), 8, 5)
	U.ball(kit, Vector3(r, -drop + rp + 0.1, 0.0), 0.22, U.metal(U.GOLD), 7, 4)
	# Hub cog on the arm, and a glow bead at the arm tip.
	kit.cylinder(Vector3(1.0, 0.28, 0.0), Vector3(1.0, 0.4, 0.0), 0.85, 0.85, 10, U.metal(U.GOLD), true, true)
	U.ball(kit, Vector3(r + 0.1, 0.35, 0.0), 0.12, U.glow(U.SUN), 6, 3)
	match i:
		0:
			# Mercury-like: a pair of tiny craters and a chimney with smoke.
			U.tube(kit, at + Vector3(0.0, rp - 0.05, 0.5), at + Vector3(0.0, rp + 0.45, 0.5), 0.14, 0.12, navy, 6, true)
		1:
			# Land: three green continents, a white cloud.
			for k2: int in 3:
				var a: float = float(k2) * 2.3
				var dir: Vector3 = Vector3(cos(a), 0.15 * float(k2 - 1), sin(a)).normalized()
				kit.sphere(at + dir * rp * 0.98, 0.7, U.gloss(E.LEAF), 8, 4, true, Vector3(1.0, 1.0, 0.4), Basis.looking_at(dir, Vector3.UP))
		2:
			var rb: Basis = Basis(Vector3(0.0, 0.0, 1.0), 0.22)
			var ring_a: PackedVector2Array = PackedVector2Array([Vector2(rp * 1.35, 0.0), Vector2(rp * 1.85, 0.0)])
			var ring_b: PackedVector2Array = PackedVector2Array([Vector2(rp * 1.85, 0.0), Vector2(rp * 1.35, 0.0)])
			kit.lathe(Transform3D(rb, at), ring_a, 20, U.glow("#FFAA1E"), false)
			kit.lathe(Transform3D(rb, at), ring_b, 20, U.glow("#FFAA1E"), false)
			kit.lathe(Transform3D(rb, at + rb * Vector3(0.0, 0.02, 0.0)), PackedVector2Array([Vector2(rp * 1.6, 0.0), Vector2(rp * 1.7, 0.0)]), 20, U.gloss("#C77B2A"), false)
		_:
			for k3: int in 5:
				var a3: float = float(k3) * 1.26
				kit.tri_flat(at + Vector3(cos(a3), 0.5, sin(a3)) * rp * 0.9, at + Vector3(cos(a3 + 0.3), 0.55, sin(a3 + 0.3)) * rp * 0.95, at + Vector3(cos(a3 + 0.15), 1.4, sin(a3 + 0.15)) * rp * 0.95, U.gloss(U.WHITE), Vector3(cos(a3), 0.3, sin(a3)))


## The ring of riders: a deck with a brass rim, bulbs and eight to ten seats.
static func _ring(kit: MeshKit, i: int) -> void:
	var d: Dictionary = PLANETS[i]
	var rp: float = d["rp"]
	var rr: float = d["ring"]
	var n: int = d["n"]
	var outer: float = rr + 0.6
	var brass: Color = U.metal(E.BRASS)
	var tones: Array[Color] = [U.gloss(U.ORANGE), U.gloss(U.SKY), U.gloss(U.SUN), U.gloss(U.PINK)]
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(rp + 0.35, -0.2), Vector2(outer - 0.1, -0.2), Vector2(outer, -0.1), Vector2(outer, 0.0), Vector2(rp + 0.35, 0.0)]), 16, brass, true)
	U.sectors(kit, 0.01, rp + 0.35, outer - 0.1, tones[i], U.gloss(U.WARM), 2 * n)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0)), outer, 0.08, brass, 20, 4)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), outer + 0.02, n, 0.14, E.cl([U.glow(U.SUN), U.glow(U.PINK)]))
	for k: int in n:
		var a: float = TAU * float(k) / float(n) + PI * 0.5
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		U.seat(kit, Transform3D(ContentUtil.yaw_forward(out), out * rr + Vector3(0.0, 0.62, 0.0)), U.gloss(U.ROYAL) if k % 2 == 0 else U.gloss(U.WARM), U.metal(U.WARM), 0.5, false)


## A moon on a spoke under the ring plane, circling the planet at radius rm.
static func _moon(kit: MeshKit, rm: float, i: int) -> void:
	var brass: Color = U.metal(E.BRASS)
	var cream: Color = U.gloss(U.WARM)
	var grey: Color = U.gloss("#CFC8E8")
	U.tube(kit, Vector3(0.6, -1.15, 0.0), Vector3(rm, -1.15, 0.0), 0.12, 0.12, brass, 6, true)
	for sz: float in [-0.25, 0.25]:
		U.tube(kit, Vector3(1.0, -1.15, sz), Vector3(rm, -1.15, sz * 1.5), 0.05, 0.05, U.metal(E.COPPER), 4, false)
	U.tube(kit, Vector3(rm, -1.15, 0.0), Vector3(rm, -0.5, 0.0), 0.16, 0.16, brass, 6, true)
	U.tube(kit, Vector3(0.0, -1.15, 0.0), Vector3(0.0, 0.3, 0.0), 0.25, 0.25, brass, 8, true)
	U.ball(kit, Vector3(rm, -0.6, 0.0), 0.95, grey, 12, 7, Vector3(1.0, 0.8, 1.0))
	# Craters.
	for k: int in 3:
		var a: float = float(k) * 1.3
		U.ball(kit, Vector3(rm + cos(a) * 0.82, -0.7 + 0.2 * sin(float(k)), sin(a) * 0.82), 0.2, U.gloss("#A79FD0"), 6, 3, Vector3(1.0, 1.0, 1.0))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(rm, 0.0, 0.0)), PackedVector2Array([Vector2(0.4, -0.12), Vector2(1.3, -0.12), Vector2(1.38, -0.05), Vector2(1.38, 0.0), Vector2(0.4, 0.0)]), 14, brass, true)
	U.sectors(kit, 0.01, 0.4, 1.3, U.gloss(U.SKY) if i == 1 else U.gloss(U.PINK), cream, 12, 0.0, Transform3D(Basis.IDENTITY, Vector3(rm, 0.0, 0.0)))
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(rm, 0.0, 0.0)), 1.4, 6, 0.12, E.cl([U.glow(U.SUN), U.glow(U.SKY)]))
	U.ball(kit, Vector3(rm, 0.25, 0.0), 0.28, U.glow(U.SUN), 7, 4)
	for k2: int in 6:
		var b: float = TAU * float(k2) / 6.0 + PI * 0.5
		var out: Vector3 = Vector3(cos(b), 0.0, sin(b))
		U.seat(kit, Transform3D(ContentUtil.yaw_forward(out), Vector3(rm, 0.0, 0.0) + out * 0.9 + Vector3(0.0, 0.64, 0.0)), U.gloss(U.ROYAL) if k2 % 2 == 0 else cream, U.metal(U.WARM), 0.5, false)
