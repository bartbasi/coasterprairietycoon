# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sky needle, 7 by 7 tiles, 112 m. A white and sky blue needle with gold
## bands rises out of a round station to a lantern and a spinning beacon. A
## gold ring of 18 seats climbs it slowly while it turns. A red ring of 18
## seats runs up three slim cables to the top hat, waits, and drops past the
## gold ring. Two rings of cloud drift round the shaft. Palette: white, sky,
## gold, red, coral and navy.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const J: GDScript = preload("res://src/models/rides/new_util_j.gd")

const PLAZA_R: float = 13.3
const SHAFT_Y0: float = 1.2
const SHAFT_Y1: float = 106.0
const SHAFT_R0: float = 3.75
const SHAFT_R1: float = 0.9
const CABLE_R: float = 7.6
const A_REST: float = 9.8
const A_RISE: float = 52.0
const B_REST: float = 2.6
const B_RISE: float = 95.0
const HAT_Y: float = 101.5


static func shaft_r(y: float) -> float:
	return lerpf(SHAFT_R0, SHAFT_R1, clampf((y - SHAFT_Y0) / (SHAFT_Y1 - SHAFT_Y0), 0.0, 1.0))


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_plaza(kit)
	_station(kit)
	_shaft(kit)
	_platforms(kit)
	_hat(kit)
	# The gold ring: a collar that climbs, and on it a ring of seats that turns.
	var collar: MeshKit = MeshKit.new()
	U.tube(collar, Vector3(0.0, -0.9, 0.0), Vector3(0.0, 0.9, 0.0), 4.0, 4.0, U.metal(U.GOLD), 14, true)
	U.torus(collar, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), 4.0, 0.14, U.gloss(U.WHITE), 14, 4)
	U.torus(collar, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.9, 0.0)), 4.0, 0.14, U.gloss(U.WHITE), 14, 4)
	var a_lift: int = ContentUtil.add_part(result, collar, Transform3D(Basis.IDENTITY, Vector3(0.0, A_REST, 0.0)), -1, "lift", Vector3.UP, 1.0, A_RISE, 0.0)
	var a_ring: MeshKit = MeshKit.new()
	var a_seats: Array[Transform3D] = _ring_a(a_ring)
	J.paint(a_ring, U.gloss(U.SUN), U.gloss(U.CORAL), U.metal(U.GOLD), U.gloss(U.WHITE))
	var a_spin: int = ContentUtil.add_part(result, a_ring, Transform3D.IDENTITY, a_lift, "spin", Vector3.UP, 0.16, 0.0, 0.0)
	for s: Transform3D in a_seats:
		ContentUtil.add_seat(result, a_spin, s)
	# The red ring, guided on three cables, that climbs and drops.
	var b_ring: MeshKit = MeshKit.new()
	var b_seats: Array[Transform3D] = _ring_b(b_ring)
	J.paint(b_ring, U.gloss(U.RED), U.gloss(U.WHITE), U.metal(U.GOLD), U.matte(U.NAVY))
	var b_drop: int = ContentUtil.add_part(result, b_ring, Transform3D(Basis.IDENTITY, Vector3(0.0, B_REST, 0.0)), -1, "drop", Vector3.UP, 1.0, B_RISE, 0.0)
	for s2: Transform3D in b_seats:
		ContentUtil.add_seat(result, b_drop, s2)
	# The beacon on the spire.
	var beacon: MeshKit = MeshKit.new()
	_beacon(beacon)
	ContentUtil.set_idle(result, ContentUtil.add_part(result, beacon, Transform3D(Basis.IDENTITY, Vector3(0.0, 110.8, 0.0)), -1, "spin", Vector3.UP, 1.9, 0.0, 0.0), 0.5)
	# Two rings of cloud round the shaft, drifting slowly the other way round.
	for k: int in 2:
		var cl: MeshKit = MeshKit.new()
		_clouds(cl, k)
		ContentUtil.add_part(result, cl, Transform3D(Basis.IDENTITY, Vector3(0.0, 40.0 + 38.0 * float(k), 0.0)), -1, "spin", Vector3.UP, 0.07 if k == 0 else -0.05, 0.0, 0.0)
	result.lights = [Vector3(0.0, 110.8, 0.0), Vector3(0.0, 104.0, 0.0), Vector3(0.0, 4.0, 8.0), Vector3(0.0, 60.0, 0.0)]
	J.paint(kit, U.gloss(U.WHITE), U.gloss(U.SKY), U.metal(U.GOLD), U.matte("#2B3E7A"))
	J.floor_from(kit, 0, 0.0)
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- the ground

static func _plaza(kit: MeshKit) -> void:
	var navy: Color = U.matte("#2B3E7A")
	var sky: Color = U.matte("#5AA9F0")
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(PLAZA_R, 0.0), Vector2(PLAZA_R, 0.3), Vector2(PLAZA_R - 0.3, 0.5)]), 24, white, true, 0.0, PackedColorArray(), 20.0)
	U.sectors(kit, 0.5, 0.0, PLAZA_R - 0.3, U.matte("#C9BBA0"), U.matte("#B5A68C"), 24)
	# A garden terrace: a lawn ring, flower beds, round bushes and a low wall.
	U.annulus(kit, 0.53, 7.4, 11.6, U.matte("#4FA84A"), 24)
	var flowers: Array[Color] = [U.matte(U.RED), U.matte(U.SUN), U.matte(U.PINK), U.matte(U.WHITE)]
	for g: int in 14:
		var ga: float = TAU * float(g) / 14.0 + 0.2
		var gp: Vector3 = Vector3(cos(ga), 0.0, sin(ga))
		if gp.z > 0.8 and absf(gp.x) < 0.5:
			continue
		if g % 2 == 0:
			kit.sphere(gp * 9.5 + Vector3(0.0, 1.2, 0.0), 1.1, U.matte("#2F8A3E"), 8, 4)
			kit.sphere(gp * 9.5 + Vector3(0.0, 2.2, 0.0), 0.5, flowers[(g / 2) % 4], 6, 3)
		else:
			for f: int in 3:
				kit.sphere(gp * (8.6 + 1.1 * float(f)) + Vector3(0.0, 0.75, 0.0), 0.32, flowers[(g + f) % 4], 5, 3)
	U.annulus(kit, 0.53, 11.6, 11.9, U.matte("#8E7F66"), 24)
	U.annulus(kit, 0.6, 11.8, 12.1, U.matte("#8E7F66"), 24)
	U.annulus(kit, 0.51, 10.3, 10.5, gold, 24)
	U.annulus(kit, 0.51, 6.2, 6.4, U.glow(U.SKY), 24)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), PLAZA_R + 0.02, 44, 0.1, cols)
	U.stairs(kit, Vector3(0.0, 0.0, PLAZA_R + 0.5), 0.0, 2.4, 3, 0.17, 0.5, sky, white)
	for sx: float in [-2.4, 2.4]:
		U.lamp(kit, Vector3(sx, 0.5, PLAZA_R - 0.8), 2.8, gold, U.glow(U.WARM))
	U.sign_board(kit, Vector3(7.0, 0.5, 9.5), -0.7, 3.6, 0.9, navy, gold, U.glow(U.SUN), U.metal(U.WARM))
	var b: Basis = Basis(Vector3.UP, -0.7)
	kit.pictogram(Transform3D(b, Vector3(7.0, 2.6, 9.5) + b * Vector3(0.0, 0.0, 0.13)), 0.65, U.matte(U.SKY), U.matte(U.WHITE), "arrow", gold)
	# Three mooring posts for the cables of the red ring.
	for k: int in 3:
		var a: float = PI * 0.5 + TAU * float(k) / 3.0
		var p: Vector3 = Vector3(cos(a), 0.0, sin(a)) * CABLE_R
		U.tube(kit, p + Vector3(0.0, 0.5, 0.0), p + Vector3(0.0, 1.9, 0.0), 0.55, 0.4, gold, 8, true)
		kit.sphere(p + Vector3(0.0, 2.0, 0.0), 0.5, U.gloss(U.RED), 8, 4)
		U.tube(kit, p + Vector3(0.0, 2.0, 0.0), p + Vector3(0.0, HAT_Y, 0.0), 0.11, 0.11, U.metal(U.WARM), 4, false)


static func _station(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	var sky: Color = U.gloss(U.SKY)
	var gold: Color = U.metal(U.GOLD)
	var navy: Color = U.gloss("#2B3E7A")
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(5.4, 0.0), Vector2(5.4, 4.6), Vector2(5.8, 4.7), Vector2(5.8, 5.2)]), 16, white, false, 0.0, PackedColorArray([white, sky]))
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0 + 0.2
		var n: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.box(Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z) + PI), n * 5.42 + Vector3(0.0, 3.0, 0.0)), Vector3(0.45, 0.9, 0.06), U.glass(U.SUN), 0.0)
	kit.dome(Vector3(0.0, 5.7, 0.0), 5.8, U.glass(U.SKY), 16, 5, 0.5, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.7, 0.0)), 5.8, 0.2, gold, 16, 4)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.6, 5.45)), Vector3(1.3, 2.0, 0.12), gold)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, 5.52)), Vector3(1.05, 1.8, 0.08), navy)


# ---------------------------------------------------------------- the needle

static func _shaft(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	var sky: Color = U.gloss(U.SKY)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	# A flared foot.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(5.4, 0.5), Vector2(4.7, 1.0), Vector2(4.2, 1.8), Vector2(SHAFT_R0, 3.2)]), 12, white, true, 0.0, PackedColorArray([white, sky]))
	# The shaft in 4 m drums, white and sky, each turned a little from the one below.
	U.spiral_column(kit, SHAFT_Y0 + 1.8, SHAFT_Y1, shaft_r(SHAFT_Y0 + 1.8), SHAFT_R1, white, sky, 12, 4.0, 0.3)
	for y: float in [18.0, 36.0, 54.0]:
		var r: float = shaft_r(y) + 0.12
		U.tube(kit, Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.45, 0.0), r, r, gold, 12, true)
	# The spire.
	U.tube(kit, Vector3(0.0, SHAFT_Y1 - 0.2, 0.0), Vector3(0.0, 110.4, 0.0), SHAFT_R1, 0.1, gold, 8, true)
	# Three bands of light run up the shaft.
	for k0: int in 3:
		var a0: float = TAU * float(k0) / 3.0 + 1.6
		for j0: int in 12:
			var ya: float = 6.0 + float(j0) * 8.2
			var yb: float = ya + 6.4
			var ra: float = shaft_r(ya) + 0.08
			var rb: float = shaft_r(yb) + 0.08
			U.tube(kit, Vector3(cos(a0) * ra, ya, sin(a0) * ra), Vector3(cos(a0) * rb, yb, sin(a0) * rb), 0.3, 0.26, U.glow(U.SKY), 4, false)
	# Bulbs up three sides, for the night.
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.WHITE), U.glow(U.SKY)]
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + 0.5
		for j: int in 11:
			var y2: float = 12.0 + float(j) * 8.6
			var r2: float = shaft_r(y2) + 0.05
			U.bulb(kit, Vector3(cos(a) * r2, y2, sin(a) * r2), 0.12, cols[(j + k) % 3])


static func _platforms(kit: MeshKit) -> void:
	# Three round viewing platforms on the upper shaft, above the climb of the gold ring.
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var navy: Color = U.gloss("#2B3E7A")
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.SKY), U.glow(U.WHITE)]
	for k: int in 3:
		var y: float = 68.0 + 12.0 * float(k)
		var r: float = shaft_r(y) + 1.9
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), PackedVector2Array([Vector2(shaft_r(y) + 0.1, -1.0), Vector2(r * 0.7, -0.9), Vector2(r, -0.35), Vector2(r, 0.0), Vector2(shaft_r(y), 0.0)]), 16, white, true, 0.0, PackedColorArray([white, navy]), 40.0)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), r, 0.16, gold, 16, 4)
		U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y - 0.5, 0.0)), r + 0.05, 10, 0.2, cols)
		U.railing_ring(kit, y, r - 0.15, 0.7, 16, white, gold)


static func _hat(kit: MeshKit) -> void:
	# A great crown at the top: a wide saucer deck, a glass drum, twelve gold prongs and a lit coronet.
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var navy: Color = U.gloss("#2B3E7A")
	var blue: Color = U.gloss("#3E5AB0")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.0, HAT_Y - 1.3), Vector2(6.0, HAT_Y - 1.1), Vector2(12.6, HAT_Y - 0.5), Vector2(13.0, HAT_Y), Vector2(12.4, HAT_Y + 0.4), Vector2(6.0, HAT_Y + 0.6), Vector2(1.0, HAT_Y + 0.8)]), 24, navy, true, 0.0, PackedColorArray([navy, blue]), 40.0)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, HAT_Y + 0.2, 0.0)), 12.8, 0.25, gold, 24, 4)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, HAT_Y - 0.4, 0.0)), 12.9, 24, 0.22, cols)
	U.railing_ring(kit, HAT_Y + 0.5, 12.0, 0.9, 30, white, gold)
	for k: int in 3:
		var a: float = PI * 0.5 + TAU * float(k) / 3.0
		var p: Vector3 = Vector3(cos(a), 0.0, sin(a)) * CABLE_R
		U.ball(kit, p + Vector3(0.0, HAT_Y - 1.3, 0.0), 0.55, gold, 8, 5)
	# The glass drum and its dome.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, HAT_Y + 0.6, 0.0)), PackedVector2Array([Vector2(5.6, 0.0), Vector2(5.6, 3.0)]), 16, U.glass(U.SUN), false)
	for k3: int in 8:
		var a3: float = TAU * float(k3) / 8.0
		U.tube(kit, Vector3(cos(a3) * 5.65, HAT_Y + 0.6, sin(a3) * 5.65), Vector3(cos(a3) * 5.65, HAT_Y + 3.6, sin(a3) * 5.65), 0.2, 0.2, gold, 5, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, HAT_Y + 3.6, 0.0)), 5.65, 0.25, gold, 16, 4)
	kit.dome(Vector3(0.0, HAT_Y + 3.6, 0.0), 5.6, white, 16, 4, 0.45, true)
	# Twelve prongs that lean in from the rim, tipped with light.
	for k2: int in 12:
		var a2: float = TAU * float(k2) / 12.0
		var d: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var tall: float = 8.0 if k2 % 2 == 0 else 6.2
		U.tube(kit, d * 11.6 + Vector3(0.0, HAT_Y + 0.6, 0.0), d * (8.4 if k2 % 2 == 0 else 9.4) + Vector3(0.0, HAT_Y + tall, 0.0), 0.34, 0.16, gold, 5, false)
		U.ball(kit, d * (8.4 if k2 % 2 == 0 else 9.4) + Vector3(0.0, HAT_Y + tall + 0.2, 0.0), 0.45, U.glow(U.SUN if k2 % 4 == 0 else U.WHITE), 6, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, HAT_Y + 5.4, 0.0)), 9.0, 0.16, U.glow(U.SKY), 24, 3)


static func _beacon(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	U.ball(kit, Vector3.ZERO, 0.55, U.glow(U.WHITE), 10, 6)
	U.torus(kit, Transform3D.IDENTITY, 0.6, 0.07, gold, 10, 4)
	for s: float in [-1.0, 1.0]:
		var dir: Vector3 = Vector3(s, 0.0, 0.0)
		kit.tri_flat(dir * 0.5 + Vector3(0.0, 0.25, 0.0), dir * 0.5 + Vector3(0.0, -0.25, 0.0), dir * 10.0, U.glow(U.SUN), Vector3.UP)
		kit.tri_flat(dir * 0.5 + Vector3(0.0, 0.25, 0.0), dir * 0.5 + Vector3(0.0, -0.25, 0.0), dir * 10.0, U.glow(U.SUN), Vector3.DOWN)
		U.ball(kit, dir * 10.0, 0.3, U.glow(U.WHITE), 6, 4)


static func _clouds(kit: MeshKit, k: int) -> void:
	# Three broad flat clouds at different heights.
	var white: Color = U.matte(U.WHITE)
	var shade: Color = U.matte("#E6EEFB")
	var heights: Array[float] = [-6.0, 1.0, 8.0]
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + 1.1 * float(k)
		var c: Vector3 = Vector3(cos(a) * 13.0, heights[(i + k) % 3], sin(a) * 13.0)
		J.puff(kit, c, 4.6 + 0.6 * float((i + k) % 2), white if i % 2 == 0 else shade, 6, 0.5)


# ---------------------------------------------------------------- the two rings

## The gold ring, 18 seats in six benches of three, facing out. The part's
## origin is the middle of the ring on the shaft.
static func _ring_a(kit: MeshKit) -> Array[Transform3D]:
	var gold: Color = U.metal(U.GOLD)
	var sun: Color = U.gloss(U.SUN)
	var coral: Color = U.gloss(U.CORAL)
	var white: Color = U.gloss(U.WHITE)
	# A floor of sunburst sectors with a rail, and spokes to the collar.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(6.2, -0.35), Vector2(6.2, -0.1), Vector2(4.2, -0.1), Vector2(4.0, -0.8), Vector2(3.0, -0.9)]), 18, sun, true, 0.0, PackedColorArray([sun, coral]), 40.0)
	U.sectors(kit, -0.09, 3.9, 6.15, sun, U.tone(sun, 0.5), 18)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.2, 0.0)), 6.2, 0.14, gold, 18, 4)
	U.railing_ring(kit, -0.1, 6.05, 0.7, 36, white, gold)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0 + PI / 6.0
		U.tube(kit, Vector3(cos(a) * 2.6, 0.2, sin(a) * 2.6), Vector3(cos(a) * 4.2, -0.5, sin(a) * 4.2), 0.2, 0.28, gold, 6, false)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.55, 0.0)), 6.25, 24, 0.12, cols)
	var seats: Array[Transform3D] = []
	for k2: int in 6:
		var a2: float = TAU * float(k2) / 6.0
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var frame: Transform3D = Transform3D(ContentUtil.yaw_forward(out), out * 4.9 + Vector3(0.0, 0.8, 0.0))
		var got: Array[Transform3D] = J.bench(kit, frame, coral if k2 % 2 == 0 else sun, white, gold, 3)
		seats.append_array(got)
		# A small lamp post on the rail between benches.
		var a3: float = a2 + PI / 6.0
		var q: Vector3 = Vector3(cos(a3), 0.0, sin(a3)) * 6.05
		U.lamp(kit, q + Vector3(0.0, -0.1, 0.0), 1.5, gold, U.glow(U.WARM))
	return seats


## The red ring: nine benches of two, facing out, riding three sleeves on the
## cables. The part's origin is the middle of the ring on the shaft.
static func _ring_b(kit: MeshKit) -> Array[Transform3D]:
	var gold: Color = U.metal(U.GOLD)
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.matte("#2B3E7A")
	kit.torus(Transform3D.IDENTITY, CABLE_R, 0.5, red, 18, 6, PackedColorArray([red, white]))
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(CABLE_R + 2.3, -0.3), Vector2(CABLE_R + 2.3, 0.0), Vector2(CABLE_R + 0.3, 0.0), Vector2(CABLE_R + 0.2, -0.8), Vector2(CABLE_R - 0.4, -0.7)]), 18, red, true, 0.0, PackedColorArray([red, white]), 40.0)
	U.sectors(kit, 0.01, CABLE_R + 0.3, CABLE_R + 2.25, navy, U.matte("#4A62B0"), 18)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), CABLE_R + 2.3, 0.14, gold, 18, 4)
	U.railing_ring(kit, 0.0, CABLE_R + 2.15, 0.7, 36, white, gold)
	for k: int in 3:
		var a: float = PI * 0.5 + TAU * float(k) / 3.0
		var p: Vector3 = Vector3(cos(a), 0.0, sin(a)) * CABLE_R
		# A sleeve that slides on the cable.
		U.tube(kit, p + Vector3(0.0, -1.3, 0.0), p + Vector3(0.0, 1.5, 0.0), 0.42, 0.42, gold, 8, true)
		U.tube(kit, p + Vector3(0.0, 1.5, 0.0), p + Vector3(0.0, 1.9, 0.0), 0.55, 0.55, red, 8, true)
	var cols: Array[Color] = [U.glow(U.RED), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.0)), CABLE_R + 2.4, 27, 0.12, cols)
	var seats: Array[Transform3D] = []
	for k2: int in 9:
		var a2: float = TAU * float(k2) / 9.0 + 0.2
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var frame: Transform3D = Transform3D(ContentUtil.yaw_forward(out), out * (CABLE_R + 1.05) + Vector3(0.0, 0.8, 0.0))
		var got: Array[Transform3D] = J.bench(kit, frame, red if k2 % 2 == 0 else white, navy if k2 % 2 == 0 else red, gold, 2)
		seats.append_array(got)
	return seats
