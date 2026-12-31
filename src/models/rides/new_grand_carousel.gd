# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Grand Carousel, 5 by 5 tiles. Two storeys under one great canopy. Below,
## painted horses, lions and four swan chariots. Above, balloons and sleighs.
## A mirror drum in the middle, gold poles, a lit fascia between the storeys
## and a sea of bulbs. A winding stair climbs a turret to the upper deck, and
## a fair organ plays at the back. Palette: ruby red, ivory, gold and royal
## blue, with teal and pink for small things.
## Seats: lower 10 horses, 6 lions, 4 chariots of 2 (24); upper 8 balloons and
## 8 sleighs of 2 (24). Parts: 0 the turning decks, 1 and 2 the outer horses
## (bob), 3 and 4 the lions, 5 the swans, 6 and 7 the balloons, 8 and 9 the
## sleighs, 10 the star on the spire (spin), 11 the organ figures (swing).

const U: GDScript = preload("res://src/models/rides/new_util_d.gd")
const DECK_Y: float = 0.4
const R_DECK: float = 9.2
const DRUM_R: float = 2.4
const UP_Y: float = 5.5
const UNDER_Y: float = 5.05
const ROOF_Y: float = 9.7
const OUT_R: float = 7.9
const LION_R: float = 5.5
const SWAN_R: float = 3.7
const BAL_R: float = 6.3
const SLED_R: float = 4.1
const ROOF_R: float = 7.3
const BOB: float = 0.26


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	var lights: Array[Vector3] = []
	_base(base, lights)
	_stair(base, Vector3(-7.7, 0.0, 7.7), PI * 0.75)
	_organ(base, result)
	_booth_corner(base)
	# The turning decks, drum, poles and canopy.
	var spin: MeshKit = MeshKit.new()
	_decks(spin)
	_drum(spin)
	_canopy(spin, lights)
	var places: Array[Dictionary] = []
	for i: int in 10:
		places.append({"kind": "horse", "a": TAU * float(i) / 10.0 + 0.15, "r": OUT_R, "y": 1.55, "grp": i % 2})
	for i2: int in 6:
		places.append({"kind": "lion", "a": TAU * float(i2) / 6.0 + 0.5, "r": LION_R, "y": 1.45, "grp": 2 + i2 % 2})
	for i3: int in 8:
		places.append({"kind": "balloon", "a": TAU * float(i3) / 8.0 + 0.2, "r": BAL_R, "y": UP_Y + 0.55, "grp": 4 + i3 % 2})
	for i4: int in 8:
		places.append({"kind": "sleigh", "a": TAU * (float(i4) + 0.5) / 8.0, "r": SLED_R, "y": UP_Y + 0.3, "grp": 6 + i4 % 2})
	for p: Dictionary in places:
		var pos: Vector3 = Vector3(cos(float(p["a"])) * float(p["r"]), 0.0, sin(float(p["a"])) * float(p["r"]))
		var top: float = UNDER_Y if float(p["y"]) < UP_Y else ROOF_Y - 0.1
		var bottom: float = 0.0 if float(p["y"]) < UP_Y else UP_Y
		var off: float = 0.45 if str(p["kind"]) == "balloon" else (1.0 if str(p["kind"]) == "sleigh" else 0.0)
		_pole(spin, pos + U.forward_tangent(float(p["a"])) * Vector3(0.0, 0.0, off), bottom, top)
	for i5: int in 4:
		var a5: float = TAU * (float(i5) + 0.5) / 4.0 + 0.3
		_pole(spin, Vector3(cos(a5), 0.0, sin(a5)) * SWAN_R, 0.0, UNDER_Y)
	var spin_i: int = ContentUtil.add_part(result, spin, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y, 0.0)), -1, "spin", Vector3.UP, 0.8, 0.0, 0.0)
	# One mesh per group, in the frame of the turning decks.
	var coats: Array[Array] = [["warm", "red", "royal"], ["silver", "royal", "red"], ["wood", "warm", "red"], ["navy", "warm", "royal"], ["warm", "royal", "red"]]
	for g: int in 8:
		var kk: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = []
		var n: int = 0
		for p2: Dictionary in places:
			if int(p2["grp"]) != g:
				continue
			var a: float = float(p2["a"])
			var pos2: Vector3 = Vector3(cos(a) * float(p2["r"]), float(p2["y"]), sin(a) * float(p2["r"]))
			var yaw: Basis = U.forward_tangent(a)
			var xf: Transform3D = Transform3D(yaw, pos2)
			var big: Transform3D = Transform3D(yaw.scaled(Vector3.ONE * 1.33), pos2)
			var at0: int = kk.size()
			match str(p2["kind"]):
				"horse":
					var c: Array = coats[(n + g) % coats.size()]
					_horse(kk, Transform3D.IDENTITY, GentleUtil.gl(str(c[0])), GentleUtil.gl(str(c[1])), GentleUtil.gl(str(c[2])))
					kk.transform_from(at0, big)
					seats.append(Transform3D(yaw, pos2 + Vector3(0.0, 0.34, 0.0)))
				"lion":
					_lion(kk, Transform3D.IDENTITY, GentleUtil.gl("yellow") if n % 2 == 0 else GentleUtil.gl("orange"), GentleUtil.gl("orange") if n % 2 == 0 else GentleUtil.gl("wood"))
					kk.transform_from(at0, Transform3D(yaw.scaled(Vector3.ONE * 1.25), pos2))
					seats.append(Transform3D(yaw, pos2 + yaw * Vector3(0.0, 0.34, 0.1)))
				"balloon":
					_balloon(kk, xf, n)
					seats.append(Transform3D(yaw, pos2 + Vector3(0.0, 0.45, 0.0)))
				_:
					_sleigh(kk, xf, n)
					seats.append(Transform3D(yaw, pos2 + yaw * Vector3(0.0, 0.5, 0.45)))
					seats.append(Transform3D(yaw, pos2 + yaw * Vector3(0.0, 0.5, -0.4)))
			n += 1
		var part: int = ContentUtil.add_part(result, kk, Transform3D.IDENTITY, spin_i, "bob", Vector3.UP, 0.5 + 0.0 * float(g), BOB, 0.5 * float(g % 2))
		for s: Transform3D in seats:
			ContentUtil.add_seat(result, part, s)
	# The swan chariots ride together on their own slower bob.
	var sk: MeshKit = MeshKit.new()
	var swan_seats: Array[Transform3D] = []
	for i6: int in 4:
		var a6: float = TAU * (float(i6) + 0.5) / 4.0 + 0.3
		var yaw6: Basis = U.forward_tangent(a6)
		var pos6: Vector3 = Vector3(cos(a6) * SWAN_R, 0.5, sin(a6) * SWAN_R)
		_chariot(sk, Transform3D(yaw6, pos6), "red" if i6 % 2 == 0 else "royal")
		for sx: float in [-0.28, 0.28]:
			swan_seats.append(Transform3D(yaw6, pos6 + yaw6 * Vector3(sx, 0.52, 0.2)))
	var swan_i: int = ContentUtil.add_part(result, sk, Transform3D.IDENTITY, spin_i, "bob", Vector3.UP, 0.35, 0.2, 0.25)
	for s2: Transform3D in swan_seats:
		ContentUtil.add_seat(result, swan_i, s2)
	# A star on the spire turns against the roof.
	var star: MeshKit = MeshKit.new()
	var top_y: float = _spire_y()
	star.star(Transform3D.IDENTITY, 0.6, 0.12, GentleUtil.gw("yellow"), 6, 0.5)
	star.star(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), 0.6, 0.12, GentleUtil.gw("yellow"), 6, 0.5)
	ContentUtil.add_part(result, star, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y + top_y + 0.8, 0.0)), -1, "spin", Vector3.UP, -1.6, 0.0, 0.0)
	ContentUtil.set_idle(result, result.parts.size() - 1, 1.0)
	ContentUtil.set_idle(result, 0, 1.0)
	ContentUtil.set_idle(result, 1, 1.0)
	lights.append(Vector3(0.0, DECK_Y + top_y + 0.8, 0.0))
	result.lights = lights
	return ContentUtil.finish(result, base)


static func _spire_y() -> float:
	return ROOF_Y + 4.6


# The platform, steps, entrance arch, lamps and bunting.
static func _base(kit: MeshKit, lights: Array[Vector3]) -> void:
	var red: Color = GentleUtil.gl("red")
	var warm: Color = GentleUtil.gl("warm")
	var gold: Color = GentleUtil.mt("gold")
	var royal: Color = GentleUtil.gl("royal")
	var stripes: PackedColorArray = PackedColorArray([warm, GentleUtil.tone(warm, -0.08)])
	var s0: int = kit.size()
	GentleUtil.round_base(kit, 9.75, 24, stripes, GentleUtil.gl("warm"), gold)
	kit.paint_from(s0, 3, red)
	# Front steps and the entrance arch with bulbs.
	kit.stairs(Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, 10.5)), 4.4, 0.36, 0.7, 2, GentleUtil.gl("royal"), gold)
	var arch_xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 9.95))
	kit.arch(arch_xf, 5.2, 5.0, 0.55, 0.5, red, 8)
	var bulbs: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("white")]
	for k: int in 10:
		var t: float = PI * float(k) / 9.0
		var p: Vector3 = Vector3(cos(t) * 2.6, 2.5 + sin(t) * 2.5, 0.28)
		if k < 9:
			U.dot(kit, arch_xf * p, 0.09, bulbs[k % 2])
	kit.star(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.2, 9.95)), 0.55, 0.15, GentleUtil.gw("yellow"), 6, 0.5)
	# Lamps and bunting between the two front ones.
	var tops: Array[Vector3] = []
	for sp: Vector2 in [Vector2(-3.8, 9.8), Vector2(3.8, 9.8), Vector2(8.4, 5.6), Vector2(-9.2, -3.0)]:
		tops.append(GentleUtil.lamp(kit, Vector3(sp.x, 0.36, sp.y), 2.4, gold, GentleUtil.gw("yellow")))
	GentleUtil.bunting(kit, tops[0] + Vector3(0.0, -0.1, 0.0), tops[1] + Vector3(0.0, -0.1, 0.0), 8, 0.5, 0.3, [GentleUtil.c("red"), GentleUtil.c("yellow"), GentleUtil.c("royal"), GentleUtil.c("white")])
	lights.append(tops[2])

	# Flag poles at the two back corners.
	GentleUtil.flag_pole(kit, Vector3(8.0, 0.36, -7.6), 3.4, Vector3(-0.7, 0.0, 0.7).normalized(), GentleUtil.c("royal"), gold)
	GentleUtil.flag_pole(kit, Vector3(-4.0, 0.36, -9.0), 3.4, Vector3(0.7, 0.0, 0.7).normalized(), GentleUtil.c("red"), gold)


# The turning decks: a sunburst lower deck, the upper deck with its fascia of
# bulbs, the underside, the rails.
static func _decks(kit: MeshKit) -> void:
	var red: Color = GentleUtil.gl("red")
	var warm: Color = GentleUtil.gl("warm")
	var royal: Color = GentleUtil.gl("royal")
	var gold: Color = GentleUtil.mt("gold")
	var wood: Color = GentleUtil.gl("wood")
	var planks: PackedColorArray = PackedColorArray([GentleUtil.tone(wood, 0.18), GentleUtil.tone(wood, -0.04)])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(R_DECK, -0.04), Vector2(R_DECK, 0.12)]), 24, gold, false)
	GentleUtil.flat_ring(kit, 0.12, DRUM_R, R_DECK, 24, wood, planks)
	GentleUtil.flat_ring(kit, 0.14, 4.55, 4.75, 24, gold)
	GentleUtil.flat_ring(kit, 0.14, 6.6, 6.8, 24, gold)
	GentleUtil.flat_ring(kit, 0.14, 8.9, 9.1, 24, gold)
	# The upper deck: top, edge, and the fascia band with trim.
	var s0: int = kit.size()
	GentleUtil.flat_ring(kit, UP_Y, DRUM_R, R_DECK, 24, wood, planks)
	GentleUtil.flat_ring(kit, UP_Y + 0.02, 4.55, 4.75, 24, gold)
	GentleUtil.flat_ring(kit, UP_Y + 0.02, 6.6, 6.8, 24, gold)
	# Underside, painted with a ring of gold medallions.
	GentleUtil.flat_ring(kit, UNDER_Y, DRUM_R, R_DECK + 0.25, 24, GentleUtil.tone(warm, -0.1), PackedColorArray([GentleUtil.tone(warm, -0.1), GentleUtil.tone(warm, -0.18)]), false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(R_DECK + 0.25, UNDER_Y), Vector2(R_DECK + 0.45, UNDER_Y + 0.15), Vector2(R_DECK + 0.45, UP_Y + 0.05), Vector2(R_DECK, UP_Y + 0.05)]), 24, warm, false)
	kit.paint_from(s0, 2, red)
	# Gold bands on the fascia and a row of glowing bulbs.
	for y: float in [UNDER_Y + 0.12, UP_Y - 0.12]:
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(R_DECK + 0.47, y - 0.06), Vector2(R_DECK + 0.47, y + 0.06)]), 24, gold, false)
	var cols: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("white")]
	U.dots_ring(kit, (UNDER_Y + UP_Y) * 0.5, R_DECK + 0.5, 18, 0.12, cols)
	# Medallions on the fascia.
	for i: int in 6:
		var a: float = TAU * (float(i) + 0.5) / 6.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var yaw: Basis = Basis(Vector3.UP, atan2(d.x, d.z))
		GentleUtil.bx(kit, Transform3D(yaw, d * (R_DECK + 0.47) + Vector3(0.0, (UNDER_Y + UP_Y) * 0.5, 0.0)), Vector3(0.22, 0.2, 0.04), GentleUtil.gl("royal"))
	# The rail on the upper deck, open at the gangway (front left).
	for i2: int in 18:
		var a2: float = TAU * float(i2) / 18.0
		if absf(angle_difference(a2, PI * 0.75)) < 0.4:
			continue
		var p: Vector3 = Vector3(cos(a2), 0.0, sin(a2)) * (R_DECK - 0.1)
		kit.cylinder(p + Vector3(0.0, UP_Y, 0.0), p + Vector3(0.0, UP_Y + 0.8, 0.0), 0.05, 0.05, 4, gold, false, true)
	GentleUtil.arc_tube(kit, Vector3(0.0, UP_Y + 0.8, 0.0), R_DECK - 0.1, PI * 0.75 + 0.4, PI * 0.75 + TAU - 0.4, 20, 0.05, gold, 4)


# The mirror drum through both storeys.
static func _drum(kit: MeshKit) -> void:
	var red: Color = GentleUtil.gl("red")
	var gold: Color = GentleUtil.mt("gold")
	var silver: Color = GentleUtil.mt("silver")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(DRUM_R + 0.2, 0.12), Vector2(DRUM_R - 0.05, 0.6), Vector2(DRUM_R - 0.1, ROOF_Y - 0.3)]), 10, red, false)
	for st: int in 2:
		var y0: float = 0.9 if st == 0 else UP_Y + 0.5
		var y1: float = UNDER_Y - 0.4 if st == 0 else ROOF_Y - 0.6
		var mid: float = (y0 + y1) * 0.5
		var hh: float = (y1 - y0) * 0.5
		for i: int in 8:
			var a: float = TAU * float(i) / 8.0 + PI / 8.0
			var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
			var yaw: Basis = Basis(Vector3.UP, atan2(out.x, out.z))
			GentleUtil.bx(kit, Transform3D(yaw, out * (DRUM_R - 0.02) + Vector3(0.0, mid, 0.0)), Vector3(0.66, hh, 0.04), gold)
			GentleUtil.bx(kit, Transform3D(yaw, out * (DRUM_R + 0.0) + Vector3(0.0, mid, 0.0)), Vector3(0.54, hh - 0.1, 0.03), silver)
			var b: float = a + PI / 8.0
			var ob: Vector3 = Vector3(cos(b), 0.0, sin(b))
			var yb: Basis = Basis(Vector3.UP, atan2(ob.x, ob.z))
			GentleUtil.bx(kit, Transform3D(yb, ob * (DRUM_R - 0.02) + Vector3(0.0, mid, 0.0)), Vector3(0.5, hh, 0.04), red if (i + st) % 2 == 0 else GentleUtil.gl("royal"))
			GentleUtil.bx(kit, Transform3D(yb, ob * (DRUM_R + 0.01) + Vector3(0.0, mid, 0.0)), Vector3(0.12, hh * 0.8, 0.03), gold)
	# Bulbs round the top and the foot of the drum, and a gold cornice between the storeys.
	var cols: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("pink")]
	U.dots_ring(kit, 0.7, DRUM_R + 0.15, 8, 0.1, cols)
	
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, UNDER_Y - 0.4, 0.0)), PackedVector2Array([Vector2(DRUM_R + 0.1, 0.0), Vector2(DRUM_R + 0.35, 0.2), Vector2(DRUM_R - 0.1, 0.4)]), 10, gold, false)


# The roof: a steep cream cone with a few red stripes, a royal band, gold ribs, a scalloped rim with bulbs and a spire.
static func _canopy(kit: MeshKit, lights: Array[Vector3]) -> void:
	var red: Color = GentleUtil.gl("red")
	var warm: Color = GentleUtil.gl("warm")
	var gold: Color = GentleUtil.mt("gold")
	var stripes: PackedColorArray = PackedColorArray([warm, red, warm, warm])
	var s0: int = kit.size()
	GentleUtil.flat_ring(kit, ROOF_Y, DRUM_R, ROOF_R, 24, GentleUtil.tone(warm, -0.05), PackedColorArray([GentleUtil.tone(warm, -0.05), GentleUtil.tone(warm, -0.12)]), false)
	var prof: Array[Vector2] = [Vector2(ROOF_R, 0.0), Vector2(ROOF_R - 0.2, 0.3), Vector2(5.8, 1.5), Vector2(4.2, 2.9), Vector2(2.6, 4.0), Vector2(1.1, 4.4), Vector2(0.4, 4.6)]
	var pp: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in prof:
		pp.append(v)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, ROOF_Y, 0.0)), pp, 24, warm, false, 0.0, stripes)
	kit.paint_from(s0, 0, warm)
	GentleUtil.scallops(kit, ROOF_Y, ROOF_R, 24, 0.55, [GentleUtil.gl("warm"), GentleUtil.gl("red"), GentleUtil.gl("warm"), GentleUtil.gl("royal")], 0.08)
	var cols: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("white")]
	U.dots_ring(kit, ROOF_Y - 0.5, ROOF_R + 0.15, 14, 0.12, cols)
	# A royal band and gold ribs along the cone.
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0 + TAU / 16.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		for k: int in prof.size() - 1:
			var p0: Vector2 = prof[k]
			var p1: Vector2 = prof[k + 1]
			GentleUtil.rod(kit, out * (p0.x + 0.03) + Vector3(0.0, ROOF_Y + p0.y + 0.03, 0.0), out * (p1.x + 0.03) + Vector3(0.0, ROOF_Y + p1.y + 0.03, 0.0), 0.05, gold, 3)
		var b: float = a + TAU / 16.0
		if i % 2 == 0:
			GentleUtil.flag_pole(kit, Vector3(cos(b) * (ROOF_R + 0.4), ROOF_Y + 0.65, sin(b) * (ROOF_R + 0.4)), 1.0, GentleUtil.tangent(b), GentleUtil.c("red") if i % 4 == 0 else GentleUtil.c("royal"), gold)
	var sy: float = _spire_y()
	kit.sphere(Vector3(0.0, sy, 0.0), 0.4, gold, 6, 4, true)
	kit.cylinder(Vector3(0.0, sy, 0.0), Vector3(0.0, sy + 0.6, 0.0), 0.08, 0.04, 4, gold, false, true)
	lights.append(Vector3(6.2, DECK_Y + ROOF_Y - 0.6, 6.2))
	lights.append(Vector3(-6.2, DECK_Y + UP_Y - 0.6, -6.2))


# A gold pole with a small cap, from y0 to y1.
static func _pole(kit: MeshKit, pos: Vector3, y0: float, y1: float) -> void:
	kit.cylinder(pos + Vector3(0.0, y0, 0.0), pos + Vector3(0.0, y1, 0.0), 0.06, 0.06, 4, GentleUtil.mt("gold"), false, true)


# A painted horse for the middle of a pole. xf puts its middle where the pole is, forward -Z.
static func _horse(kit: MeshKit, xf: Transform3D, coat: Color, mane: Color, blanket: Color) -> void:
	var s0: int = kit.size()
	var gold: Color = GentleUtil.mt("gold")
	var rot: Basis = xf.basis
	kit.sphere(xf * Vector3(0.0, 0.0, 0.0), 1.0, coat, 6, 3, true, Vector3(0.3, 0.32, 0.62) * 1.05, rot)
	kit.sphere(xf * Vector3(0.0, 0.04, -0.45), 1.0, coat, 5, 3, true, Vector3(0.29, 0.34, 0.31) * 1.05, rot)
	kit.sphere(xf * Vector3(0.0, 0.5, -0.68), 1.0, coat, 5, 3, true, Vector3(0.17, 0.42, 0.17) * 1.05, rot * Basis(Vector3.RIGHT, -0.6))
	kit.sphere(xf * Vector3(0.0, 0.9, -1.07), 1.0, coat, 5, 3, true, Vector3(0.15, 0.15, 0.32) * 1.05, rot * Basis(Vector3.RIGHT, -0.45))
	kit.paint_from(s0, 1, coat)
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(xf * Vector3(sx * 0.15, -0.15, -0.42), xf * Vector3(sx * 0.15, -0.72, -0.62), 0.07, 0.05, 3, coat, false, true)
		kit.cylinder(xf * Vector3(sx * 0.15, -0.12, 0.45), xf * Vector3(sx * 0.15, -0.76, 0.6), 0.08, 0.05, 3, coat, false, true)
		kit.cylinder(xf * Vector3(sx * 0.07, 1.0, -0.95), xf * Vector3(sx * 0.08, 1.2, -0.93), 0.05, 0.0, 3, coat, false, true)
	for t: float in [0.3, 0.8]:
		var p: Vector3 = Vector3(0.0, 0.13, -0.4).lerp(Vector3(0.0, 0.88, -0.9), t) + Vector3(0.0, 0.56, 0.82).normalized() * 0.16
		GentleUtil.bx(kit, xf * Transform3D(Basis(Vector3.RIGHT, -0.6), p), Vector3(0.05, 0.13, 0.09), mane)
	kit.cylinder(xf * Vector3(0.0, 0.22, 0.7), xf * Vector3(0.0, -0.4, 1.0), 0.09, 0.0, 3, mane, false, true)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.05)), Vector3(0.32, 0.03, 0.28), blanket)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.37, 0.1)), Vector3(0.2, 0.05, 0.2), GentleUtil.gl("red"))
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, -0.5)), Vector3(0.31, 0.03, 0.05), gold)


# A lion on a pole: a round gold body, a big mane, a tail with a tuft.
static func _lion(kit: MeshKit, xf: Transform3D, coat: Color, mane: Color) -> void:
	var rot: Basis = xf.basis
	var s0: int = kit.size()
	kit.sphere(xf * Vector3(0.0, 0.0, 0.1), 1.0, coat, 6, 3, true, Vector3(0.34, 0.36, 0.62), rot)
	kit.sphere(xf * Vector3(0.0, 0.34, -0.62), 1.0, coat, 5, 3, true, Vector3(0.3, 0.3, 0.3), rot)
	kit.paint_from(s0, 1, coat)
	kit.sphere(xf * Vector3(0.0, 0.42, -0.78), 1.0, mane, 6, 4, true, Vector3(0.52, 0.52, 0.34), rot)
	kit.sphere(xf * Vector3(0.0, 0.34, -0.98), 1.0, GentleUtil.tone(coat, 0.15), 5, 3, true, Vector3(0.24, 0.22, 0.2), rot)
	kit.sphere(xf * Vector3(0.0, 0.26, -1.15), 1.0, GentleUtil.gl("navy"), 4, 2, true, Vector3(0.07, 0.06, 0.05), rot)
	for sx: float in [-1.0, 1.0]:
		kit.sphere(xf * Vector3(sx * 0.13, 0.46, -1.0), 0.045, GentleUtil.gl("navy"), 4, 2, true)
		kit.cylinder(xf * Vector3(sx * 0.18, -0.15, -0.4), xf * Vector3(sx * 0.18, -0.65, -0.6), 0.1, 0.07, 3, coat, false, true)
		kit.cylinder(xf * Vector3(sx * 0.18, -0.15, 0.5), xf * Vector3(sx * 0.18, -0.65, 0.65), 0.1, 0.07, 3, coat, false, true)
	kit.cylinder(xf * Vector3(0.0, 0.1, 0.7), xf * Vector3(0.0, 0.5, 1.15), 0.05, 0.04, 3, coat, false, true)
	kit.sphere(xf * Vector3(0.0, 0.55, 1.2), 0.12, mane, 4, 3, true)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, 0.2)), Vector3(0.3, 0.04, 0.3), GentleUtil.gl("royal"))
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.41, 0.28)), Vector3(0.2, 0.05, 0.2), GentleUtil.gl("red"))


# A balloon basket on a pole, with a striped balloon and ropes. Forward is -Z.
static func _balloon(kit: MeshKit, xf: Transform3D, n: int) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var tones: Array[Array] = [["red", "warm"], ["royal", "yellow"], ["teal", "warm"], ["magenta", "yellow"]]
	var t: Array = tones[n % 4]
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl(str(t[0])), GentleUtil.gl(str(t[1]))])
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), Vector3(0.38, 0.22, 0.4), GentleUtil.gl("wood"))
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, 0.0)), Vector3(0.4, 0.03, 0.42), gold)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.24, 0.3)), Vector3(0.25, 0.12, 0.05), GentleUtil.gl("wood"))
	var env: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.35), Vector2(0.72, 0.9), Vector2(0.62, 1.5), Vector2(0.0, 1.85)])
	kit.lathe(Transform3D(xf.basis, xf * Vector3(0.0, 1.25, 0.0)), env, 6, GentleUtil.gl(str(t[0])), true, 0.0, stripes)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		GentleUtil.rod(kit, xf * Vector3(cos(a) * 0.36, 0.15, sin(a) * 0.36), xf * Vector3(cos(a) * 0.45, 1.3, sin(a) * 0.45), 0.012, GentleUtil.gl("warm"), 3)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), Vector3(0.3, 0.04, 0.3), GentleUtil.gl("royal"))


# A sleigh for two, running along its way. Forward is -Z.
static func _sleigh(kit: MeshKit, xf: Transform3D, n: int) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var body: Color = GentleUtil.gl("red") if n % 2 == 0 else GentleUtil.gl("royal")
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), Vector3(0.5, 0.1, 0.95), gold)
	for sx: float in [-1.0, 1.0]:
		GentleUtil.bx(kit, xf * Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(sx * 0.5, 0.3, 0.05)), Vector3(0.05, 0.25, 0.85), body)
		kit.cylinder(xf * Vector3(sx * 0.42, -0.2, 0.9), xf * Vector3(sx * 0.42, -0.2, -1.0), 0.04, 0.04, 3, gold, false, true)
		kit.sphere(xf * Vector3(sx * 0.42, -0.0, -1.05), 0.12, gold, 4, 3, true)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.92)), Vector3(0.5, 0.35, 0.05), body)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.17, 0.4)), Vector3(0.38, 0.06, 0.3), GentleUtil.gl("warm"))
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.17, -0.4)), Vector3(0.38, 0.06, 0.3), GentleUtil.gl("warm"))
	U.dot(kit, xf * Vector3(0.0, 0.95, 0.95), 0.1, GentleUtil.gw("yellow"))


# A swan chariot (see the old carousel). xf puts its floor at the origin; front toward local -Z.
static func _chariot(kit: MeshKit, xf: Transform3D, tone_key: String) -> void:
	var body: Color = GentleUtil.gl(tone_key)
	var white: Color = GentleUtil.gl("warm")
	var gold: Color = GentleUtil.mt("gold")
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), Vector3(0.52, 0.06, 0.82), gold)
	for sx: float in [-1.0, 1.0]:
		GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(sx * 0.52, 0.28, 0.05)), Vector3(0.06, 0.26, 0.7), body)
		kit.sphere(xf * Vector3(sx * 0.52, 0.34, -0.1), 1.0, white, 5, 3, true, Vector3(0.12, 0.32, 0.55))
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.78)), Vector3(0.52, 0.4, 0.06), body)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.15)), Vector3(0.4, 0.05, 0.5), GentleUtil.gl("navy"))
	GentleUtil.rod(kit, xf * Vector3(0.0, 0.2, -0.72), xf * Vector3(0.0, 0.7, -0.95), 0.1, white, 4)
	GentleUtil.rod(kit, xf * Vector3(0.0, 0.7, -0.95), xf * Vector3(0.0, 1.0, -0.85), 0.085, white, 4)
	kit.sphere(xf * Vector3(0.0, 1.07, -0.88), 0.14, white, 5, 3, true)
	kit.cylinder(xf * Vector3(0.0, 1.05, -1.0), xf * Vector3(0.0, 1.02, -1.22), 0.06, 0.0, 4, GentleUtil.gl("orange"), false, true)


# The winding stair: a gold pole, a spiral of steps, a rail, a landing and a pointed roof.
static func _stair(kit: MeshKit, at: Vector3, face: float) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var red: Color = GentleUtil.gl("red")
	var warm: Color = GentleUtil.gl("warm")
	var top: float = UP_Y + DECK_Y - 0.1
	kit.cylinder(at, at + Vector3(0.0, top + 2.2, 0.0), 0.22, 0.2, 6, gold, false, true)
	kit.lathe(Transform3D(Basis.IDENTITY, at), PackedVector2Array([Vector2(1.5, 0.0), Vector2(1.5, 0.3), Vector2(0.3, 0.4)]), 10, red, false)
	var steps: int = 14
	var turn: float = PI * 3.0
	var prev: Vector3 = Vector3.ZERO
	for i: int in steps:
		var th: float = face + PI + turn * float(i) / float(steps)
		var y: float = 0.4 + (top - 0.4) * float(i + 1) / float(steps)
		var c: Vector3 = at + Vector3(cos(th) * 0.8, y - 0.06, sin(th) * 0.8)
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, -th), c), Vector3(0.55, 0.06, 0.3), red if i % 2 == 0 else warm)
		var rail: Vector3 = at + Vector3(cos(th) * 1.3, y, sin(th) * 1.3)
		kit.cylinder(rail, rail + Vector3(0.0, 0.8, 0.0), 0.03, 0.03, 3, gold, false, true)
		if i > 0:
			GentleUtil.rod(kit, prev + Vector3(0.0, 0.8, 0.0), rail + Vector3(0.0, 0.8, 0.0), 0.04, gold, 3)
		prev = rail
	# Landing with a rail and a pointed roof on four posts, and the gangway to the deck.
	var land: Vector3 = at + Vector3(0.0, top, 0.0)
	kit.cylinder(land, land + Vector3(0.0, 0.1, 0.0), 1.45, 1.45, 8, red, true, false)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		kit.cylinder(land + Vector3(cos(a) * 1.3, 0.1, sin(a) * 1.3), land + Vector3(cos(a) * 1.3, 2.4, sin(a) * 1.3), 0.06, 0.06, 4, gold, false, true)
	kit.cylinder(land + Vector3(0.0, 2.4, 0.0), land + Vector3(0.0, 3.5, 0.0), 1.7, 0.0, 8, red, true, true)
	kit.sphere(land + Vector3(0.0, 3.55, 0.0), 0.16, GentleUtil.gw("yellow"), 5, 3, true)
	var dir: Vector3 = Vector3(cos(face), 0.0, sin(face))
	GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, -face), land + dir * 1.6 + Vector3(0.0, 0.06, 0.0)), Vector3(0.7, 0.05, 0.45), gold)
	for i2: int in 6:
		var a2: float = TAU * float(i2) / 6.0 + 0.3
		U.dot(kit, land + Vector3(cos(a2) * 1.3, 2.3, sin(a2) * 1.3), 0.09, GentleUtil.gw("yellow"))


# A fair organ at the back left: a red cabinet, gold pipes and two drumming figures that swing.
static func _organ(kit: MeshKit, result: ModelResult) -> void:
	var at: Vector3 = Vector3(-7.4, 0.0, -7.6)
	var yaw: Basis = Basis(Vector3.UP, PI * 0.25)
	var xf: Transform3D = Transform3D(yaw, at)
	var red: Color = GentleUtil.gl("red")
	var gold: Color = GentleUtil.mt("gold")
	var royal: Color = GentleUtil.gl("royal")
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 0.0)), Vector3(1.8, 1.0, 0.7), red, 0.04)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), Vector3(1.9, 0.2, 0.8), GentleUtil.gl("wood_dark"), 0.0)
	for k: int in 9:
		var x: float = -1.4 + 0.35 * float(k)
		var h: float = 1.0 + 0.7 * (1.0 - absf(float(k) - 4.0) / 4.0)
		kit.cylinder(xf * Vector3(x, 2.1, 0.55), xf * Vector3(x, 2.1 + h, 0.55), 0.11, 0.11, 5, gold, true, true)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.15, 0.2)), Vector3(1.8, 0.07, 0.5), gold)
	for sx: float in [-1.0, 1.0]:
		U.dot(kit, xf * Vector3(sx * 1.0, 1.6, 0.75), 0.12, GentleUtil.gw("yellow"))
		kit.cylinder(xf * Vector3(sx * 1.9, 0.4, 0.0), xf * Vector3(sx * 1.9, 3.3, 0.0), 0.07, 0.07, 4, gold, false, true)
		U.dot(kit, xf * Vector3(sx * 1.9, 3.35, 0.0), 0.12, GentleUtil.gw("yellow"))
	U.badge_round(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.4, 0.76)), 0.55, royal, GentleUtil.gw("yellow"))
	# Two drummers swing their sticks on the top.
	var fig: MeshKit = MeshKit.new()
	fig.sphere(Vector3(0.0, 0.0, 0.0), 1.0, GentleUtil.gl("warm"), 5, 3, true, Vector3(0.18, 0.22, 0.14))
	fig.sphere(Vector3(0.0, 0.34, 0.0), 0.14, GentleUtil.gl("blush"), 5, 3, true)
	fig.cylinder(Vector3(0.0, 0.42, 0.0), Vector3(0.0, 0.7, 0.0), 0.15, 0.0, 5, royal, false, true)
	fig.cylinder(Vector3(0.18, 0.1, 0.0), Vector3(0.5, 0.35, 0.0), 0.04, 0.03, 3, GentleUtil.gl("warm"), false, true)
	ContentUtil.add_part(result, fig, xf * Transform3D(Basis.IDENTITY, Vector3(-0.9, 2.35, 0.1)), -1, "swing", Vector3.BACK, 1.6, 0.5, 0.0)
	var fig2: MeshKit = MeshKit.new()
	fig2.sphere(Vector3(0.0, 0.0, 0.0), 1.0, GentleUtil.gl("warm"), 5, 3, true, Vector3(0.18, 0.22, 0.14))
	fig2.sphere(Vector3(0.0, 0.34, 0.0), 0.14, GentleUtil.gl("blush"), 5, 3, true)
	fig2.cylinder(Vector3(0.0, 0.42, 0.0), Vector3(0.0, 0.7, 0.0), 0.15, 0.0, 5, red, false, true)
	fig2.cylinder(Vector3(-0.18, 0.1, 0.0), Vector3(-0.5, 0.35, 0.0), 0.04, 0.03, 3, GentleUtil.gl("warm"), false, true)
	ContentUtil.add_part(result, fig2, xf * Transform3D(Basis.IDENTITY, Vector3(0.9, 2.35, 0.1)), -1, "swing", Vector3.BACK, 1.6, 0.5, 0.5)


# The ticket booth at the front right.
static func _booth_corner(kit: MeshKit) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, -0.45), Vector3(7.5, 0.0, 7.6))
	GentleUtil.booth(kit, xf, GentleUtil.gl("royal"), GentleUtil.gl("red"), GentleUtil.gl("red"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	# A tub of flowers beside it.
	var tub: Vector3 = Vector3(5.9, 0.0, 8.4)
	kit.lathe(Transform3D(Basis.IDENTITY, tub), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.55, 0.6), Vector2(0.0, 0.6)]), 6, GentleUtil.gl("red"), true)
	for k: int in 5:
		var a: float = TAU * float(k) / 5.0
		kit.sphere(tub + Vector3(cos(a) * 0.3, 0.8, sin(a) * 0.3), 0.18, GentleUtil.gl(["pink", "yellow", "white", "coral", "magenta"][k]), 4, 3, true)
