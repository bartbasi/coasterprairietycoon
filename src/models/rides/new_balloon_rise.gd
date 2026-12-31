# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Balloon Rise, 4 by 4 tiles. Six patchwork hot air balloons hang from the
## spokes of a crown on a striped mooring mast. The crown climbs the mast and
## turns, the balloons lift off together and swing out, and their burners glow.
## Each basket holds four riders on a ring bench. A windsock tops the mast and a
## little meadow field with a picket fence, a tent and hay bales lies below.
## Seat order: balloon 1 to 6, four seats each.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_b.gd")

const COUNT: int = 6
const HUB_Y: float = 9.0
const LIFT: float = 11.0
const SPOKE_R: float = 5.0
const MAST_H: float = 23.5
const FIELD_R: float = 7.8
const SETS: Array = [
	[U.RED, U.SUN, U.SKY],
	[U.MAGENTA, U.ORANGE, U.TEAL],
	[U.VIOLET, U.MINT, U.CORAL],
]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var lights: Array[Vector3] = []
	var base: MeshKit = MeshKit.new()
	_field(base)
	_mast(base)
	# The crown carriage climbs the mast, and the spoked ring on it turns.
	var carriage: MeshKit = MeshKit.new()
	_carriage(carriage)
	var lift_i: int = ContentUtil.add_part(result, carriage, Transform3D.IDENTITY, -1, "lift", Vector3.UP, 1.0, LIFT, 0.0)
	var spokes: MeshKit = MeshKit.new()
	_spokes(spokes)
	var spin_i: int = ContentUtil.add_part(result, spokes, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), lift_i, "spin", Vector3.UP, 0.42, 0.0, 0.0)
	for i: int in COUNT:
		var bk: MeshKit = MeshKit.new()
		_balloon(bk, i)
		var a: float = TAU * float(i) / float(COUNT)
		var piv: Transform3D = Transform3D(Basis.IDENTITY, Vector3(cos(a) * SPOKE_R, -0.1, sin(a) * SPOKE_R))
		var tangent: Vector3 = Vector3(-sin(a), 0.0, cos(a))
		var part: int = ContentUtil.add_part(result, bk, piv, spin_i, "swing", tangent, 0.28, 0.17, 0.04 * float(i))
		for s: int in 4:
			ContentUtil.add_seat(result, part, _seat_xf(s))
		lights.append(Vector3(cos(a) * SPOKE_R, HUB_Y - 4.4, sin(a) * SPOKE_R))
	var sock: MeshKit = MeshKit.new()
	_windsock(sock)
	ContentUtil.add_part(result, sock, Transform3D(Basis.IDENTITY, Vector3(0.0, MAST_H + 0.4, 0.0)), -1, "swing", Vector3.UP, 0.25, 0.7, 0.0)
	lights.append(Vector3(0.0, MAST_H + 1.2, 0.0))
	var keep: Array[Vector3] = []
	for k: int in [0, 2, 4]:
		keep.append(lights[k])
	keep.append(lights[lights.size() - 1])
	result.lights = keep
	N.paint(base, _slots())
	N.idle_all(result, 0.5)
	return ContentUtil.finish(result, base)


static func _slots() -> Array[Color]:
	return [U.gloss(U.RED), U.matte("#B07A45"), U.metal(U.GOLD), U.matte(U.MINT)]


static func _seat_xf(s: int) -> Transform3D:
	var b: float = PI * 0.25 + PI * 0.5 * float(s)
	return Transform3D(Basis(Vector3.UP, -b - PI * 0.5), Vector3(cos(b) * 0.66, -6.45, sin(b) * 0.66) * 1.2)


# The meadow field: grass, a sand ring path, landing pads, fence, tent, bales.
static func _field(kit: MeshKit) -> void:
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(FIELD_R, 0.0), Vector2(FIELD_R, 0.22), Vector2(FIELD_R - 0.15, 0.4), Vector2(0.0, 0.4)])
	kit.lathe(Transform3D.IDENTITY, prof, 24, U.matte("#66CC70"), true, 0.0, PackedColorArray(), 40.0)
	U.sectors(kit, 0.405, 0.0, FIELD_R - 0.5, U.matte("#66CC70"), U.matte("#7FD985"), 24)
	U.annulus(kit, 0.41, 3.6, 4.2, U.matte("#F2E0B3"), 24)
	U.annulus(kit, 0.41, 5.8, 6.4, U.matte("#F2E0B3"), 24)
	# Landing pads under each balloon: a ring and a white disc.
	for i: int in COUNT:
		var a: float = TAU * float(i) / float(COUNT)
		var c: Vector3 = Vector3(cos(a) * SPOKE_R, 0.0, sin(a) * SPOKE_R)
		U.annulus(kit, 0.42, 0.0, 1.5, U.gloss(U.WARM), 14, Transform3D(Basis.IDENTITY, c))
		U.annulus(kit, 0.43, 1.1, 1.3, U.gloss(SETS[i % 3][0]), 14, Transform3D(Basis.IDENTITY, c))
		# A step by the basket at the outer side.
		var o: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.box(Transform3D(Basis(Vector3.UP, -a), c + o * 1.9 + Vector3(0.0, 0.62, 0.0)), Vector3(0.45, 0.2, 0.7), U.gloss(U.WARM), 0.0)
	# A picket fence ring with a gap at the front.
	for k: int in 30:
		var fa: float = TAU * float(k) / 30.0
		if absf(wrapf(fa - PI * 0.5, -PI, PI)) < 0.32:
			continue
		var p: Vector3 = Vector3(cos(fa) * (FIELD_R - 0.45), 0.4, sin(fa) * (FIELD_R - 0.45))
		kit.box(Transform3D(Basis(Vector3.UP, -fa), p + Vector3(0.0, 0.35, 0.0)), Vector3(0.05, 0.35, 0.2), U.matte(U.WHITE), 0.0)
	# Steps at the gap and a pair of lamps with bunting.
	U.stairs(kit, Vector3(0.0, 0.0, FIELD_R + 0.55), 0.0, 2.2, 2, 0.2, 0.55, U.gloss(U.SKY), U.gloss(U.WARM))
	var tops: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		tops.append(N.lantern(kit, Vector3(sx * 2.0, 0.0, FIELD_R + 0.2), 2.2, U.metal(U.GOLD), U.glow(U.SUN), 0.26))
	var flag_cols: Array[Color] = [U.matte(U.RED), U.matte(U.SUN), U.matte(U.SKY), U.matte(U.MAGENTA)]
	U.bunting(kit, tops[0], tops[1], 0.6, 8, 0.4, flag_cols, U.matte(U.WARM))
	# A striped tent and hay bales in the back right.
	var tp: Vector3 = Vector3(-4.8, 0.4, -4.6)
	var cone: PackedVector2Array = PackedVector2Array([Vector2(1.5, 1.2), Vector2(0.9, 2.3), Vector2(0.0, 3.0)])
	kit.lathe(Transform3D(Basis.IDENTITY, tp), cone, 8, U.matte(U.RED), false, 0.0, PackedColorArray([U.matte(U.RED), U.matte(U.WHITE)]))
	kit.lathe(Transform3D(Basis.IDENTITY, tp), PackedVector2Array([Vector2(1.4, 0.0), Vector2(1.4, 1.2)]), 8, U.matte(U.WHITE), false, 0.0, PackedColorArray([U.matte(U.RED), U.matte(U.WHITE)]))
	kit.lathe(Transform3D(Basis.IDENTITY, tp), PackedVector2Array([Vector2(1.55, 1.2), Vector2(1.5, 1.2)]), 8, U.matte(U.RED), false)
	U.torus(kit, Transform3D(Basis.IDENTITY, tp + Vector3(0.0, 1.2, 0.0)), 1.52, 0.06, U.metal(U.GOLD), 10, 3)
	U.pennant(kit, tp + Vector3(0.0, 3.0, 0.0), Vector3(1.0, 0.0, 0.0), 0.9, U.matte(U.SUN))
	kit.cylinder(tp + Vector3(0.0, 2.9, 0.0), tp + Vector3(0.0, 3.4, 0.0), 0.03, 0.03, 4, U.metal(U.GOLD), false, false)
	for h: int in 3:
		var hp: Vector3 = Vector3(4.6 - 0.2 * float(h), 0.4 + 0.42 * float(h / 2), -4.7 + 0.9 * float(h % 2))
		kit.cylinder(hp + Vector3(0.0, 0.42, -0.5), hp + Vector3(0.0, 0.42, 0.5), 0.42, 0.42, 8, U.matte("#E8C45A"), true, true)
	# Flowers dotted over the grass.
	var fl: Array[String] = [U.RED, U.SUN, U.PINK, U.WHITE]
	for k2: int in 8:
		var ang: float = 0.7 + float(k2) * 2.4
		var rr: float = 2.6 + 0.2 * float(k2 % 3) if k2 % 2 == 0 else 7.0
		var pf: Vector3 = Vector3(cos(ang) * rr, 0.4, sin(ang) * rr)
		kit.cylinder(pf, pf + Vector3(0.0, 0.25, 0.0), 0.02, 0.02, 3, U.matte(U.MINT), false, false)
		kit.sphere(pf + Vector3(0.0, 0.3, 0.0), 0.11, U.matte(fl[k2 % 4]), 5, 2, true)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0)), FIELD_R + 0.02, 20, 0.09, N.cl([U.glow(U.SUN), U.glow(U.SKY), U.glow(U.PINK)]))
	N.paint(kit, _slots())


# The mooring mast: a barber pole tower with rings, a gallery and a ball on top.
static func _mast(kit: MeshKit) -> void:
	kit.cylinder(Vector3(0.0, 0.4, 0.0), Vector3(0.0, 1.0, 0.0), 1.9, 1.5, 12, U.gloss(U.WARM), true, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.95, 0.0)), 1.5, 0.1, U.metal(U.GOLD), 12, 4)
	U.spiral_column(kit, 1.0, MAST_H, 1.4, 0.55, U.gloss(U.RED), U.gloss(U.WARM), 10, 1.0, 0.3)
	for y: float in [4.0, 8.0, 12.0, 16.0, 20.0]:
		var r: float = lerpf(1.4, 0.55, (y - 1.0) / (MAST_H - 1.0))
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), r + 0.05, 0.07, U.metal(U.GOLD), 12, 3)
	# Rails on the mast that the carriage slides on: four gold strips.
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		for y2: float in [3.0, 9.0, 15.0, 21.0]:
			var r2: float = lerpf(1.4, 0.55, (y2 - 1.0) / (MAST_H - 1.0)) + 0.04
			U.bulb(kit, Vector3(cos(a) * r2, y2, sin(a) * r2), 0.09, U.glow(U.SUN))
	kit.cylinder(Vector3(0.0, MAST_H - 0.1, 0.0), Vector3(0.0, MAST_H + 0.4, 0.0), 0.5, 0.3, 10, U.metal(U.GOLD), true, true)
	# Ribbons streaming from the mast head.
	var rib: Array[String] = [U.RED, U.SUN, U.TEAL, U.MAGENTA, U.SKY, U.ORANGE]
	for q: int in 6:
		var qa: float = TAU * float(q) / 6.0
		U.pennant(kit, Vector3(cos(qa) * 0.45, MAST_H - 0.6 - 0.35 * float(q % 3), sin(qa) * 0.45), Vector3(cos(qa), -0.35, sin(qa)).normalized(), 2.6, U.matte(rib[q]))


static func _carriage(kit: MeshKit) -> void:
	# A thick collar round the mast, with the crown above it.
	kit.cylinder(Vector3(0.0, HUB_Y - 0.6, 0.0), Vector3(0.0, HUB_Y + 0.9, 0.0), 1.05, 0.95, 12, U.gloss(U.MAGENTA), true, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y - 0.6, 0.0)), 1.05, 0.1, U.metal(U.GOLD), 12, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y + 0.85, 0.0)), 0.95, 0.09, U.metal(U.GOLD), 12, 4)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		U.bulb(kit, Vector3(cos(a) * 1.06, HUB_Y + 0.15, sin(a) * 1.06), 0.1, U.glow(U.SUN) if i % 2 == 0 else U.glow(U.PINK))
	N.paint(kit, _slots())


# The spoked ring: six spokes from the hub to the balloon tops, cables above.
static func _spokes(kit: MeshKit) -> void:
	var steel: Color = U.metal(U.GOLD)
	var trim: Color = U.gloss(U.MAGENTA)
	kit.cylinder(Vector3(0.0, 0.5, 0.0), Vector3(0.0, 1.5, 0.0), 0.9, 0.6, 10, trim, true, true)
	U.ball(kit, Vector3(0.0, 1.8, 0.0), 0.5, steel, 10, 5)
	kit.cylinder(Vector3(0.0, 2.0, 0.0), Vector3(0.0, 2.8, 0.0), 0.05, 0.02, 4, steel, false, false)
	U.star(kit, Vector3(0.0, 3.0, 0.0), 0.5, 0.2, 0.08, U.glow(U.SUN), 0.0)
	U.star(kit, Vector3(0.0, 3.0, 0.0), 0.5, 0.2, 0.08, U.glow(U.SUN), PI * 0.5)
	for i: int in COUNT:
		var a: float = TAU * float(i) / float(COUNT)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var tip: Vector3 = d * SPOKE_R + Vector3(0.0, 0.0, 0.0)
		U.tube(kit, d * 0.8 + Vector3(0.0, 0.3, 0.0), tip + Vector3(0.0, 0.1, 0.0), 0.2, 0.14, trim, 8, true)
		U.tube(kit, d * 1.6 + Vector3(0.0, 0.25, 0.0), d * 1.9 + Vector3(0.0, 0.22, 0.0), 0.23, 0.23, U.gloss(U.WARM), 8, true)
		U.cable(kit, Vector3(0.0, 2.5, 0.0), tip + Vector3(0.0, 0.2, 0.0), 0.2, steel, 5, 0.03)
	N.paint(kit, _slots())


# One balloon, hanging from its pivot at the top: envelope of patches, mouth
# ring, burner with a flame, cables and a wicker basket with a ring bench.
static func _balloon(kit: MeshKit, i: int) -> void:
	var set_cols: Array = SETS[i % 3]
	var pa: Color = U.gloss(set_cols[(0 + i / 3) % 3])
	var pb: Color = U.gloss(set_cols[(1 + i / 3) % 3])
	var pc: Color = U.gloss(set_cols[(2 + i / 3) % 3])
	var low: PackedColorArray = PackedColorArray([pa, pb, pc, pa, pb, pc, pa, pb, pc, pa, pb, pc])
	var mid: PackedColorArray = PackedColorArray([pb, pc, pa, pb, pc, pa, pb, pc, pa, pb, pc, pa])
	var up: PackedColorArray = PackedColorArray([pc, pa, pb, pc, pa, pb, pc, pa, pb, pc, pa, pb])
	var pts: Array[Vector2] = [Vector2(0.62, -4.55), Vector2(0.95, -4.3), Vector2(1.5, -3.75), Vector2(1.85, -3.05), Vector2(1.98, -2.15), Vector2(1.86, -1.2), Vector2(1.45, -0.5), Vector2(0.8, -0.14), Vector2(0.0, 0.0)]
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([pts[0], pts[1], pts[2], pts[3]]), 12, pa, true, 0.0, low, 60.0)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([pts[3], pts[4], pts[5]]), 12, pa, true, 0.0, mid, 60.0)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([pts[5], pts[6], pts[7], pts[8]]), 12, pa, true, 0.0, up, 60.0)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -2.15, 0.0)), PackedVector2Array([Vector2(1.99, -0.07), Vector2(2.03, 0.0), Vector2(1.99, 0.07)]), 12, U.metal(U.GOLD), true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -4.55, 0.0)), PackedVector2Array([Vector2(0.62, -0.08), Vector2(0.7, 0.0), Vector2(0.62, 0.08)]), 10, U.metal(U.GOLD), true)
	# A skirt of pennants round the mouth, and a top cap.
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		var p0: Vector3 = Vector3(cos(a) * 0.66, -4.55, sin(a) * 0.66)
		var p1: Vector3 = Vector3(cos(a + 0.5) * 0.66, -4.55, sin(a + 0.5) * 0.66)
		var tip: Vector3 = Vector3(cos(a + 0.25) * 0.72, -4.95, sin(a + 0.25) * 0.72)
		kit.tri_flat(p0, p1, tip, U.matte(U.RED), Vector3(cos(a + 0.25), 0.0, sin(a + 0.25)))
		kit.tri_flat(p0, p1, tip, U.matte(U.RED), -Vector3(cos(a + 0.25), 0.0, sin(a + 0.25)))
	U.ball(kit, Vector3(0.0, 0.05, 0.0), 0.2, U.metal(U.GOLD), 8, 4)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.1, 0.0)), 0.2, 0.04, U.metal(U.GOLD), 8, 3)
	# Stars on two sides: bright patches.
	for s: float in [0.6]:
		var nrm: Vector3 = Vector3(cos(s), 0.0, sin(s))
		N.star_plate(kit, nrm * 2.0 + Vector3(0.0, -2.15, 0.0), nrm, 0.5, U.matte(U.WHITE))
	# The burner: a pole, a coil and a flame in the mouth.
	kit.cylinder(Vector3(0.0, -6.2, 0.0), Vector3(0.0, -4.15, 0.0), 0.1, 0.1, 6, U.metal(U.WARM), false, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -4.3, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.22, 0.05), Vector2(0.28, 0.4), Vector2(0.12, 0.85), Vector2(0.0, 1.15)]), 7, U.glow(U.ORANGE), true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -4.3, 0.0)), PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.12, 0.1), Vector2(0.14, 0.4), Vector2(0.0, 0.7)]), 6, U.glow(U.SUN), true)
	# Four cables from the mouth ring to the basket posts.
	for k2: int in 4:
		var b: float = PI * 0.25 + PI * 0.5 * float(k2)
		U.tube(kit, Vector3(cos(b) * 0.62, -4.5, sin(b) * 0.62), Vector3(cos(b) * 1.1, -6.05, sin(b) * 1.1), 0.035, 0.035, U.metal(U.WARM), 4, false)
	# The basket: woven in two browns, a rim, a ring bench, sandbags, a lantern.
	var weave_a: Color = U.matte("#B07A45")
	var weave_b: Color = U.matte("#8E5A2C")
	var band: PackedColorArray = PackedColorArray([weave_a, weave_b])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -7.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.95, 0.0), Vector2(1.1, 0.15), Vector2(1.18, 1.1)]), 10, weave_a, false, 0.0, band)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -7.1, 0.0)), PackedVector2Array([Vector2(1.14, 0.55), Vector2(1.17, 0.7)]), 10, pa, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -6.0, 0.0)), PackedVector2Array([Vector2(1.13, -0.08), Vector2(1.22, 0.0), Vector2(1.13, 0.08)]), 10, U.matte("#D9A66A"), true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -7.0, 0.0)), PackedVector2Array([Vector2(1.0, 0.0), Vector2(1.0, 0.4), Vector2(0.4, 0.4)]), 10, U.matte("#D9A66A"), false)
	for k3: int in 4:
		var c: float = PI * 0.25 + PI * 0.5 * float(k3)
		U.tube(kit, Vector3(cos(c) * 1.1, -7.0, sin(c) * 1.1), Vector3(cos(c) * 1.1, -6.0, sin(c) * 1.1), 0.05, 0.05, U.matte("#6B4220"), 4, false)
	for k4: int in 2:
		var d: float = PI * float(k4) + 0.2
		var sp: Vector3 = Vector3(cos(d) * 1.3, -6.7, sin(d) * 1.3)
		U.tube(kit, sp + Vector3(0.0, 0.25, 0.0), Vector3(cos(d) * 1.18, -6.05, sin(d) * 1.18), 0.015, 0.015, U.matte(U.WARM), 3, false)
		kit.sphere(sp, 0.2, U.matte("#E6D6B0"), 6, 3, true, Vector3(1.0, 1.2, 1.0))
	# Four seats: drawn here, placed by the caller with _seat_xf.
	for s2: int in 4:
		U.seat(kit, Transform3D(_seat_xf(s2).basis, _seat_xf(s2).origin / 1.2), pa if s2 % 2 == 0 else pb, U.metal(U.WARM), 0.46, true)
	# A little lantern on the rim.
	kit.sphere(Vector3(0.0, -5.85, 1.22), 0.14, U.glow(U.SUN), 5, 3, true)
	# A motif of its own on both faces, a different one on every balloon.
	var motif: PackedVector2Array = U.star_outline(0.75, 0.35 if i != 3 else 0.55, 3 + i)
	for sd: float in [0.6, 0.6 + PI]:
		var nrm: Vector3 = Vector3(cos(sd), 0.0, sin(sd))
		kit.plate(Transform3D(Basis.looking_at(-nrm, Vector3.UP), nrm * 1.97 + Vector3(0.0, -2.15, 0.0)), motif, 0.06, U.glow(U.WHITE) if i % 2 == 0 else U.gloss(U.WHITE))
	# Bigger than it should be, because it is the star of the ride.
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.2, 1.2, 1.2)), Vector3.ZERO))
	N.paint(kit, [pa, weave_a, U.metal(U.GOLD), U.matte(U.MINT)])


static func _windsock(kit: MeshKit) -> void:
	kit.cylinder(Vector3(0.0, -0.4, 0.0), Vector3(0.0, 0.5, 0.0), 0.04, 0.04, 4, U.metal(U.GOLD), true, false)
	U.torus(kit, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.4, 0.2, 0.0)), 0.3, 0.03, U.metal(U.GOLD), 8, 3)
	var cone: PackedVector2Array = PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.22, 1.0), Vector2(0.14, 2.0), Vector2(0.06, 2.6)])
	var st: PackedColorArray = PackedColorArray([U.matte(U.RED), U.matte(U.WHITE)])
	kit.lathe(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.4, 0.2, 0.0)), cone, 8, U.matte(U.RED), false, 0.0, st)
	U.ball(kit, Vector3(0.0, 0.55, 0.0), 0.1, U.glow(U.RED), 6, 3)
