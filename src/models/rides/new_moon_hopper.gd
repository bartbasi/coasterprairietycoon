# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Moon Hopper, 4 by 4 tiles. A big cratered moon fills the middle, half in
## sunlight and half in shadow, with a small landing craft and a flag on top.
## Six wheeled moon buggies with solar roofs bound round it on a turning track
## in long slow hops. A radar dish turns on the craft. A little green alien
## peeps out of a crater and a wedge of cheese lies by the rim. 18 seats, three
## to a buggy.
## Colors: orange, sky, mint, magenta, sun and coral buggies on a pale violet moon.
## Seat order: buggy 1 to 6, three seats each, left to right.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_b.gd")

const BUGGIES: int = 6
const TRACK_IN: float = 4.0
const TRACK_OUT: float = 6.0
const BUGGY_R: float = 5.0
const FLOOR_R: float = 7.6
const FLOOR_TOP: float = 0.3
const TRACK_TOP: float = 0.5
const HOP_BASE: float = 0.95
const HOP: float = 0.85
const MOON_R: float = 3.3
const MOON_Y: float = 4.25
const TOP_Y: float = 7.55
const BODY: Array[String] = [U.ORANGE, U.SKY, U.MINT, U.MAGENTA, U.SUN, U.CORAL]
const TRIM: Array[String] = [U.WHITE, U.WHITE, U.NAVY, U.SUN, U.NAVY, U.WHITE]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var lights: Array[Vector3] = []
	var base: MeshKit = MeshKit.new()
	_floor(base)
	_moon(base, lights)
	_scenes(base)
	var track: MeshKit = MeshKit.new()
	_track(track)
	var track_i: int = ContentUtil.add_part(result, track, Transform3D.IDENTITY, -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	var made: Dictionary = {}
	for i: int in BUGGIES:
		var a: float = TAU * float(i) / float(BUGGIES) + 0.2
		var bk: MeshKit = MeshKit.new()
		_buggy(bk, i)
		var dir: Vector3 = Vector3(sin(a), 0.0, -cos(a))
		var piv: Transform3D = Transform3D(N.facing(dir), Vector3(cos(a) * BUGGY_R, TRACK_TOP + HOP_BASE, sin(a) * BUGGY_R))
		var part: int = ContentUtil.add_part(result, bk, piv, track_i, "bob", Vector3.UP, 0.2 + 0.02 * float(i % 3), HOP, float(i) / float(BUGGIES))
		for s: int in 3:
			ContentUtil.add_seat(result, part, _seat_xf(s))
		made[i] = part
		if i % 3 == 0:
			lights.append(Vector3(cos(a) * BUGGY_R, 2.0, sin(a) * BUGGY_R))
	# The dish on the lander turns, and a whip antenna sways.
	var dish: MeshKit = MeshKit.new()
	_dish(dish)
	dish.transform_from(0, Transform3D(Basis.from_scale(Vector3(0.55, 0.55, 0.55)), Vector3.ZERO))
	ContentUtil.add_part(result, dish, Transform3D(Basis.IDENTITY, Vector3(0.0, TOP_Y + 1.45, 0.0)), -1, "spin", Vector3.UP, 0.9, 0.0, 0.0)
	var whip: MeshKit = MeshKit.new()
	U.tube(whip, Vector3.ZERO, Vector3(0.0, 2.0, 0.0), 0.03, 0.015, U.metal(U.WHITE), 4, false)
	U.ball(whip, Vector3(0.0, 2.05, 0.0), 0.1, U.glow(U.RED), 6, 3)
	ContentUtil.add_part(result, whip, Transform3D(Basis.IDENTITY, Vector3(-0.55, TOP_Y + 0.9, 0.35)), -1, "swing", Vector3(1.0, 0.0, 0.0), 0.6, 0.12, 0.0)
	# The alien in its crater, and the flag.
	var alien: MeshKit = MeshKit.new()
	_alien(alien)
	ContentUtil.add_part(result, alien, Transform3D(Basis(Vector3.UP, 0.9), _polar(200.0, 6.8) + Vector3(0.0, FLOOR_TOP - 0.45, 0.0)), -1, "bob", Vector3.UP, 0.3, 0.42, 0.0)
	var flag: MeshKit = MeshKit.new()
	U.pennant(flag, Vector3.ZERO, Vector3(1.0, 0.0, 0.0), 1.4, U.matte(U.WHITE))
	U.pennant(flag, Vector3(0.0, -0.1, 0.0), Vector3(0.7, 0.0, 0.0), 0.9, U.matte(U.RED))
	U.star(flag, Vector3(0.5, -0.05, 0.0), 0.25, 0.1, 0.05, U.matte(U.NAVY), 0.0)
	ContentUtil.add_part(result, flag, Transform3D(Basis.IDENTITY, Vector3(1.05, TOP_Y + 2.05, 0.2)), -1, "swing", Vector3.UP, 0.5, 0.3, 0.0)
	lights.append(Vector3(0.0, MOON_Y + 1.0, 0.0))
	result.lights = N.four(lights)
	N.paint(base, _slots())
	N.idle_all(result, 0.4)
	return ContentUtil.finish(result, base)


static func _slots() -> Array[Color]:
	return [U.gloss(U.ORANGE), U.metal(U.WHITE), U.metal(U.GOLD), U.gloss("#CFC9F0")]


static func _polar(deg: float, r: float) -> Vector3:
	var a: float = deg_to_rad(deg)
	return Vector3(cos(a) * r, 0.0, sin(a) * r)


static func _seat_xf(s: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3((float(s) - 1.0) * 0.52, 1.0, 0.15))


# The moon: a pale violet round plinth with a lit rim, steps and craters.
static func _floor(kit: MeshKit) -> void:
	var dust: Color = U.matte("#9E96C8")
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(FLOOR_R, 0.0), Vector2(FLOOR_R, 0.16), Vector2(FLOOR_R - 0.14, FLOOR_TOP), Vector2(0.0, FLOOR_TOP)])
	kit.lathe(Transform3D.IDENTITY, prof, 24, dust, true, 0.0, PackedColorArray(), 40.0)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE), U.glow(U.MINT)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), FLOOR_R + 0.02, 40, 0.1, cols)
	# Speckled dust: slightly darker sectors.
	U.sectors(kit, FLOOR_TOP + 0.005, 2.7, FLOOR_R - 0.15, U.matte("#8E86BC"), U.matte("#A9A1D2"), 24)
	U.stairs(kit, Vector3(0.0, 0.0, 8.15), 0.0, 2.4, 2, 0.15, 0.55, U.gloss(U.VIOLET), U.gloss(U.WHITE))
	for sx: float in [-1.0, 1.0]:
		var top: Vector3 = N.lantern(kit, Vector3(sx * 2.0, 0.0, 7.85), 1.6, U.metal(U.WHITE), U.glow(U.SKY), 0.28)
		U.ball(kit, top + Vector3(0.0, 0.4, 0.0), 0.1, U.glow(U.RED), 6, 3)
	# Craters: a raised pale rim, a dark floor, a ring of lit beads.
	var spots: Array[Vector3] = [Vector3(200.0, 6.8, 0.75), Vector3(95.0, 6.85, 0.55), Vector3(300.0, 6.8, 0.7), Vector3(150.0, 3.2, 0.6), Vector3(340.0, 3.1, 0.55), Vector3(250.0, 3.15, 0.5), Vector3(40.0, 3.1, 0.6)]
	for sp: Vector3 in spots:
		var c: Vector3 = _polar(sp.x, sp.y)
		var r: float = sp.z
		U.annulus(kit, FLOOR_TOP + 0.02, 0.0, r, U.matte("#7C6CC0"), 10, Transform3D(Basis.IDENTITY, c))
		U.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, FLOOR_TOP, 0.0)), r + 0.12, 0.12, U.matte("#E9E4FA"), 12, 4)
		for k: int in 6:
			var a: float = TAU * float(k) / 6.0
			U.bulb(kit, c + Vector3(cos(a) * (r + 0.12), FLOOR_TOP + 0.12, sin(a) * (r + 0.12)), 0.06, U.glow(U.SKY))
	# A rocky berm all round the edge, open only at the steps, with tall rocks at the back.
	for rb: int in 22:
		var ra: float = TAU * float(rb) / 22.0
		if absf(wrapf(ra - PI * 0.5, -PI, PI)) < 0.32:
			continue
		var rr: float = FLOOR_R - 0.1 + 0.25 * sin(float(rb) * 2.7)
		var back: float = clampf(-sin(ra), 0.0, 1.0)
		var rs: float = 0.55 + 0.25 * cos(float(rb) * 1.9) + 0.5 * back
		var tone: Color = U.matte("#7D74AE") if rb % 3 != 0 else U.matte("#B3ABDA")
		kit.sphere(Vector3(cos(ra) * rr, FLOOR_TOP + rs * 0.35, sin(ra) * rr), rs, tone, 6, 3, true, Vector3(1.0, 0.85 + 0.5 * back, 1.0))
	# Boulders, a few.
	for b: int in 7:
		var ba: float = float(b) * 0.9 + 0.3
		var br: float = 7.1 if b % 2 == 0 else 2.9
		var p: Vector3 = Vector3(cos(ba) * br, FLOOR_TOP, sin(ba) * br)
		U.ball(kit, p + Vector3(0.0, 0.1, 0.0), 0.3 + 0.05 * float(b % 3), U.matte("#A79BDD"), 6, 3, Vector3(1.0, 0.7, 1.1))


static func _scenes(kit: MeshKit) -> void:
	# The cheese wedge by a crater, with three holes.
	var c: Vector3 = _polar(330.0, 6.9) + Vector3(0.0, FLOOR_TOP, 0.0)
	var wedge: PackedVector2Array = PackedVector2Array([Vector2(-0.45, -0.3), Vector2(0.45, -0.3), Vector2(0.45, 0.3)])
	kit.extrude(wedge, 0.0, 0.4, U.gloss(U.SUN), Transform3D(Basis(Vector3.UP, 0.6), c))
	for h: int in 3:
		var hp: Vector3 = c + Basis(Vector3.UP, 0.6) * Vector3(0.18 + 0.1 * float(h), 0.41, -0.1 + 0.12 * float(h))
		U.ball(kit, hp, 0.07, U.matte(U.ORANGE), 5, 2, Vector3(1.0, 0.2, 1.0))
	# The crater of the alien is dark inside: a lid of dark violet over the floor.
	var ac: Vector3 = _polar(200.0, 6.8)
	kit.cylinder(ac + Vector3(0.0, 0.0, 0.0), ac + Vector3(0.0, FLOOR_TOP + 0.015, 0.0), 0.7, 0.7, 10, U.matte("#4B3A8C"), true, false)


# The moon: a dark sphere with a bright half, craters on both halves, on a
# gold stand. A small lander sits on top.
static func _moon(kit: MeshKit, lights: Array[Vector3]) -> void:
	var gold: Color = U.metal(U.GOLD)
	var silver: Color = U.metal("#E4EAF6")
	var dark: Color = U.metal("#6B7494")
	var lit: Vector3 = Vector3(0.72, 0.3, -0.62).normalized()
	var center: Vector3 = Vector3(0.0, MOON_Y, 0.0)
	# Stand: a collar and a short post.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.3, FLOOR_TOP), Vector2(2.2, FLOOR_TOP + 0.3), Vector2(1.3, FLOOR_TOP + 0.55), Vector2(1.2, MOON_Y - MOON_R + 0.5)]), 14, gold, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_TOP + 0.35, 0.0)), 2.2, 0.1, U.glow(U.SKY), 24, 4)
	kit.sphere(center, MOON_R, U.matte("#4A4690"), 20, 12, true)
	# The sunlit half: a hemisphere whose pole points at the light.
	var xa: Vector3 = Vector3.UP.cross(lit).normalized()
	var za: Vector3 = lit.cross(xa).normalized()
	var hb: Basis = Basis(xa, lit, za)
	var hp: PackedVector2Array = PackedVector2Array()
	for k: int in 9:
		var an: float = PI * 0.5 * float(8 - k) / 8.0
		hp.append(Vector2(sin(an) * MOON_R * 1.012, cos(an) * MOON_R * 1.012))
	kit.lathe(Transform3D(hb, center), hp, 22, U.matte("#F2ECD6"), true, 0.0, PackedColorArray(), 70.0)
	# Craters: a flat dark dish and a raised rim, turned to the surface.
	var spots: Array[Vector3] = [Vector3(0.7, 0.45, 0.8), Vector3(0.3, 0.2, 1.0), Vector3(1.0, 0.1, 0.3), Vector3(0.85, 0.8, -0.1), Vector3(-0.1, 0.7, 0.8), Vector3(0.45, -0.3, 1.0), Vector3(-0.9, 0.3, 0.45), Vector3(-0.7, 0.2, -0.8), Vector3(0.0, 0.2, -1.0), Vector3(0.9, 0.2, -0.7), Vector3(-0.4, 0.9, -0.3), Vector3(-1.0, -0.2, -0.2), Vector3(0.5, 0.95, 0.35)]
	var sizes: Array[float] = [0.75, 0.5, 0.6, 0.55, 0.45, 0.5, 0.65, 0.6, 0.5, 0.55, 0.5, 0.45, 0.4]
	for c: int in spots.size():
		var d: Vector3 = spots[c].normalized()
		var rx: Vector3 = (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).cross(d).normalized()
		var rz: Vector3 = d.cross(rx).normalized()
		var rot: Basis = Basis(rx, d, rz)
		var sun_side: bool = d.dot(lit) > 0.0
		var floor_c: Color = U.matte("#C9BE9A") if sun_side else U.matte("#2E2A66")
		var rim_c: Color = U.matte("#FFFFFF") if sun_side else U.matte("#7C76C4")
		var rc: float = sizes[c]
		kit.sphere(center + d * MOON_R * 1.005, rc, floor_c, 10, 3, true, Vector3(1.0, 0.12, 1.0), rot)
		U.torus(kit, Transform3D(rot, center + d * MOON_R * 1.01), rc, 0.1, rim_c, 12, 4)
	# The landing craft on top: four legs, a gold body, a window and a dish mast.
	var tp: Vector3 = Vector3(0.0, TOP_Y - 0.1, 0.0)
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		var dd: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var foot: Vector3 = tp + dd * 1.0 + Vector3(0.0, -0.1, 0.0)
		kit.cylinder(foot, foot + Vector3(0.0, 0.08, 0.0), 0.28, 0.24, 8, silver, true, true)
		U.tube(kit, tp + dd * 0.4 + Vector3(0.0, 0.95, 0.0), foot + Vector3(0.0, 0.08, 0.0), 0.07, 0.06, silver, 5, true)
	kit.lathe(Transform3D(Basis.IDENTITY, tp), PackedVector2Array([Vector2(0.5, 0.4), Vector2(0.75, 0.7), Vector2(0.75, 1.15), Vector2(0.55, 1.45), Vector2(0.0, 1.5)]), 8, gold, false, 0.0, PackedColorArray([gold, U.tone(gold, 0.18)]))
	kit.box(Transform3D(Basis.IDENTITY, tp + Vector3(0.0, 0.95, 0.76)), Vector3(0.3, 0.2, 0.06), U.glass(U.NAVY), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, tp + Vector3(0.0, 0.95, 0.8)), Vector3(0.2, 0.12, 0.04), U.glow(U.SUN), 0.0)
	kit.cylinder(tp + Vector3(0.0, 1.45, 0.0), tp + Vector3(0.0, 1.8, 0.0), 0.06, 0.05, 5, silver, true, true)
	U.ball(kit, tp + Vector3(-0.8, 0.9, 0.0), 0.18, silver, 6, 3)
	U.ball(kit, tp + Vector3(0.8, 0.9, 0.0), 0.18, silver, 6, 3)
	# The flag pole beside it.
	kit.cylinder(Vector3(1.05, TOP_Y - 0.15, 0.2), Vector3(1.05, TOP_Y + 2.1, 0.2), 0.045, 0.035, 5, U.metal(U.WHITE), true, false)
	U.ball(kit, Vector3(1.05, TOP_Y + 2.15, 0.2), 0.08, gold, 6, 3)
	lights.append(Vector3(0.0, TOP_Y + 1.0, 0.8))
	lights.append(Vector3(1.8, MOON_Y + 0.5, 2.6))


static func _track(kit: MeshKit) -> void:
	var ring: PackedVector2Array = PackedVector2Array([Vector2(TRACK_OUT, FLOOR_TOP), Vector2(TRACK_OUT, TRACK_TOP), Vector2(TRACK_IN, TRACK_TOP), Vector2(TRACK_IN, FLOOR_TOP)])
	kit.lathe(Transform3D.IDENTITY, ring, 24, U.gloss("#5A4FA6"), true, 0.0, PackedColorArray(), 40.0)
	U.sectors(kit, TRACK_TOP + 0.01, TRACK_IN + 0.15, TRACK_OUT - 0.15, U.matte("#7F73C8"), U.matte("#9488DC"), 24)
	U.annulus(kit, TRACK_TOP + 0.02, TRACK_OUT - 0.15, TRACK_OUT, U.metal(U.GOLD), 24)
	U.annulus(kit, TRACK_TOP + 0.02, TRACK_IN, TRACK_IN + 0.15, U.metal(U.GOLD), 24)
	# Two lines of light along the track, and a few bumps that the buggies hop.
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, TRACK_TOP + 0.05, 0.0)), TRACK_OUT - 0.07, 30, 0.07, cols)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, TRACK_TOP + 0.05, 0.0)), TRACK_IN + 0.07, 24, 0.07, cols)
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0 + 0.5
		U.ball(kit, Vector3(cos(a) * BUGGY_R, TRACK_TOP, sin(a) * BUGGY_R), 0.38, U.matte("#B3A9EA"), 6, 3, Vector3(1.0, 0.35, 1.0))
	N.paint(kit, _slots())


# One buggy, facing -Z. Six fat wheels, a frame, a bench for three, a dash,
# a solar roof on four posts, lights, a cargo box and an antenna with a flag.
static func _buggy(kit: MeshKit, i: int) -> void:
	var body: Color = U.gloss(BODY[i])
	var trim: Color = U.gloss(TRIM[i])
	var tire: Color = U.matte("#2D3256")
	var hub: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WHITE)
	for sx: float in [-1.0, 1.0]:
		for wz: float in [-1.1, 0.0, 1.1]:
			var wc: Vector3 = Vector3(sx * 1.0, 0.0, wz)
			U.tube(kit, wc + Vector3(-0.17, 0.0, 0.0), wc + Vector3(0.17, 0.0, 0.0), 0.42, 0.42, tire, 8, true)
			U.tube(kit, wc + Vector3(sx * 0.17, 0.0, 0.0), wc + Vector3(sx * 0.2, 0.0, 0.0), 0.2, 0.2, hub, 6, true)
		# Mudguard over the three wheels.
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx * 1.0, 0.5, 0.0)), Vector3(0.22, 0.04, 1.6), body)
	U.tube(kit, Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 0.06, 0.06, steel, 5, false)
	# Frame and floor.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, 0.0)), Vector3(0.82, 0.13, 1.5), body, 0.06)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, -1.2)), Vector3(0.7, 0.12, 0.4), trim, 0.05)
	kit.box(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.0, 0.95, -1.45)), Vector3(0.62, 0.04, 0.22), U.glass(U.SKY), 0.0)
	# Nose lights.
	for sx2: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(sx2 * 0.5, 0.65, -1.62), 0.14, U.glow(U.WHITE), 6, 3)
		U.ball(kit, Vector3(sx2 * 0.5, 0.65, 1.55), 0.1, U.glow(U.RED), 5, 3)
	# Cargo box at the back with a canister.
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.95, 1.1)), Vector3(0.6, 0.22, 0.28), trim)
	kit.cylinder(Vector3(-0.3, 1.17, 1.1), Vector3(0.3, 1.17, 1.1), 0.12, 0.12, 6, steel, true, true)
	# The bench: three seats. The dash in front of the riders.
	for s: int in 3:
		U.seat(kit, _seat_xf(s), U.gloss(U.WHITE) if s != 1 else trim, steel, 0.5, true)
	# Four roof posts and the solar roof.
	for sx3: float in [-0.85, 0.85]:
		for pz: float in [-0.7, 0.7]:
			U.tube(kit, Vector3(sx3, 0.9, pz), Vector3(sx3, 2.15, pz), 0.045, 0.045, steel, 4, false)
	U.bx(kit, Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0.0, 2.2, 0.0)), Vector3(1.05, 0.05, 0.95), U.metal(U.GOLD))
	for px: int in 3:
		U.bx(kit, Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3((float(px) - 1.0) * 0.66, 2.26, 0.0)), Vector3(0.3, 0.025, 0.85), U.glass("#1F3FA8"))
	# Antenna with a little flag.
	U.tube(kit, Vector3(0.7, 0.95, 1.4), Vector3(0.7, 2.6, 1.4), 0.025, 0.015, steel, 4, false)
	U.pennant(kit, Vector3(0.7, 2.55, 1.4), Vector3(0.0, 0.0, 1.0), 0.6, U.matte(U.RED if i % 2 == 0 else U.SUN))
	N.paint(kit, [body, steel, hub, U.gloss("#CFC9F0")])


static func _earth(kit: MeshKit) -> void:
	var r: float = 1.2
	kit.sphere(Vector3.ZERO, r, U.gloss(U.ROYAL), 14, 9, true)
	var land: Array[Vector3] = [Vector3(0.9, 0.3, 0.3), Vector3(-0.5, 0.7, 0.5), Vector3(0.2, -0.6, -0.8), Vector3(-0.8, -0.2, 0.6), Vector3(0.1, 0.95, -0.3), Vector3(-0.3, -0.9, 0.3)]
	for k: int in land.size():
		var d: Vector3 = land[k].normalized()
		var ref: Vector3 = Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
		var xa: Vector3 = ref.cross(d).normalized()
		var za: Vector3 = d.cross(xa).normalized()
		var rot: Basis = Basis(xa, d, za)
		var green: Color = U.gloss(U.MINT) if k % 2 == 0 else U.gloss(U.TEAL)
		kit.sphere(d * r * 0.97, r * (0.42 if k < 4 else 0.3), green, 8, 4, true, Vector3(1.0, 0.3, 1.2), rot)
		kit.sphere(d.rotated(xa, 0.55) * r * 1.0, r * 0.2, U.gloss(U.WHITE), 6, 3, true, Vector3(1.5, 0.3, 0.8), rot)
		U.bulb(kit, d.rotated(za, 0.5) * r * 1.0, 0.05, U.glow(U.SUN))
	# A gold ring cradle round the middle.
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3.ZERO), r + 0.28, 0.04, U.metal(U.GOLD), 18, 4)
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.4, 1.4, 1.4)), Vector3.ZERO))
	N.paint(kit, _slots())


static func _dish(kit: MeshKit) -> void:
	kit.cylinder(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.2, 0.0), 0.28, 0.2, 8, U.metal(U.GOLD), true, true)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.04), Vector2(0.8, 0.2), Vector2(0.95, 0.38), Vector2(0.88, 0.4), Vector2(0.7, 0.26), Vector2(0.3, 0.1), Vector2(0.0, 0.08)])
	kit.lathe(Transform3D(Basis(Vector3.FORWARD, 0.65), Vector3(0.0, 0.5, 0.0)), prof, 12, U.metal(U.WHITE), true, 0.0, PackedColorArray(), 70.0)
	kit.cylinder(Vector3(0.0, 0.5, 0.0), Vector3(0.45, 1.2, 0.0), 0.025, 0.025, 4, U.metal(U.GOLD), false, false)
	U.ball(kit, Vector3(0.45, 1.25, 0.0), 0.08, U.glow(U.RED), 5, 3)


static func _alien(kit: MeshKit) -> void:
	var skin: Color = U.gloss(U.MINT)
	U.ball(kit, Vector3(0.0, 0.5, 0.0), 0.4, skin, 10, 6, Vector3(1.0, 1.1, 1.0))
	for s: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(s * 0.17, 0.58, -0.32), 0.14, U.matte(U.NAVY), 6, 4, Vector3(1.0, 1.3, 0.6))
		U.ball(kit, Vector3(s * 0.15, 0.62, -0.4), 0.04, U.matte(U.WHITE), 4, 2)
		U.tube(kit, Vector3(s * 0.15, 0.85, 0.0), Vector3(s * 0.3, 1.2, 0.0), 0.025, 0.02, skin, 4, false)
		U.ball(kit, Vector3(s * 0.3, 1.25, 0.0), 0.08, U.glow(U.PINK), 5, 3)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, -0.36)), Vector3(0.09, 0.015, 0.03), U.matte(U.NAVY), 0.0)
	# Hands holding the rim.
	for s2: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(s2 * 0.6, 0.25, -0.1), 0.1, skin, 5, 3)
