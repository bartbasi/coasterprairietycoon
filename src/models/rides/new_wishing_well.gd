# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Wishing Well Drop, 6 by 6 tiles, 42 m. Mint, emerald, warm stone and wood
## with gold and a coral roof. A tall stone shaft stands in the middle of a
## round well wall of piers and arches. A ring shaped wooden bucket, 20 riders
## on its outside, climbs the shaft, waits under a crooked well roof with a
## windlass and a pail on a rope, and drops past the wall into green light and
## mist. Small things: a frog with a gold crown on the wall, gold coins and lily
## pads at the bottom, a swinging lantern, fireflies that circle the well, a
## wish star on every side of the bucket and up the shaft.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_i.gd")

const SHAFT_TOP: float = 32.0
const WALL_IN: float = 6.4
const WALL_OUT: float = 8.4
const WALL_TOP: float = 3.55
const FLOOR_Y: float = 0.35
const BUCKET_Y: float = 0.5
const RISE: float = 27.8
const SEAT_R: float = 4.85

const STONE: String = "#D9CDB8"
const MOSS: String = "#2E8B57"
const WOOD: String = "#B5733C"


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_plaza(kit)
	_wall(kit)
	_pit(kit)
	_shaft(kit)
	_top(kit)
	_garden(kit)
	kit.paint_color(0, U.matte(STONE))
	kit.paint_color(2, U.gloss(U.CORAL))
	kit.paint_color(3, U.metal(U.GOLD))
	# 0: the bucket, with its riders.
	var bk: MeshKit = MeshKit.new()
	var xfs: Array[Transform3D] = N.ring_seats(20, SEAT_R, 0.62, true)
	_bucket(bk, xfs)
	bk.paint_color(1, U.matte(WOOD))
	bk.paint_color(3, U.metal(U.GOLD))
	var bucket: int = ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, Vector3(0.0, BUCKET_Y, 0.0)), -1, "drop", Vector3.UP, 1.0, RISE, 0.0)
	N.add_seats(result, bucket, xfs)
	# 1: the windlass turns while the bucket climbs.
	var wk: MeshKit = MeshKit.new()
	_windlass(wk)
	ContentUtil.add_part(result, wk, Transform3D(Basis.IDENTITY, Vector3(0.0, SHAFT_TOP + 4.2, 2.2)), -1, "spin", Vector3.RIGHT, 1.1, 0.0, 0.0)
	# 2: the pail on its rope swings under the windlass.
	var pk: MeshKit = MeshKit.new()
	_pail(pk)
	ContentUtil.add_part(result, pk, Transform3D(Basis.IDENTITY, Vector3(0.0, SHAFT_TOP + 4.2, 2.2)), -1, "swing", Vector3.BACK, 0.25, 0.12, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 0.6
	# 3: a green lantern swings from the roof.
	var lk: MeshKit = MeshKit.new()
	_lantern(lk)
	ContentUtil.add_part(result, lk, Transform3D(Basis.IDENTITY, Vector3(3.7, SHAFT_TOP + 5.6, 1.9)), -1, "swing", Vector3.BACK, 0.3, 0.2, 0.3)
	# 4 to 6: puffs of mist rise from the well.
	for k: int in 5:
		var mk: MeshKit = MeshKit.new()
		_mist(mk, k)
		var a: float = 0.8 + 1.25 * float(k)
		ContentUtil.add_part(result, mk, Transform3D(Basis.IDENTITY, Vector3(cos(a) * 7.4, WALL_TOP + 1.0, sin(a) * 7.4)), -1, "bob", Vector3.UP, 0.32 + 0.05 * float(k), 0.6, 0.2 * float(k))
		result.parts[result.parts.size() - 1]["idle"] = 1.0
	# 7: fireflies drift round the well.
	var fk: MeshKit = MeshKit.new()
	for i: int in 6:
		var a2: float = TAU * float(i) / 6.0
		var yy: float = 4.4 + 1.8 * sin(float(i) * 1.7)
		U.bulb(fk, Vector3(cos(a2) * 10.2, yy, sin(a2) * 10.2), 0.16, U.glow(U.SUN) if i % 2 == 0 else U.glow(U.MINT))
	ContentUtil.add_part(result, fk, Transform3D.IDENTITY, -1, "spin", Vector3.UP, 0.3, 0.0, 0.0)
	result.lights = [Vector3(0.0, 2.0, 0.0), Vector3(0.0, SHAFT_TOP + 4.0, 0.0), Vector3(-8.0, 3.4, 8.0), Vector3(8.0, 3.4, 8.0)]
	return ContentUtil.finish(result, kit)


static func _shaft_r(y: float) -> float:
	return lerpf(2.5, 1.8, clampf(y / SHAFT_TOP, 0.0, 1.0))


# ---------------------------------------------------------------- the ground

static func _plaza(kit: MeshKit) -> void:
	var a: Color = U.matte(STONE)
	var b: Color = U.tone(a, -0.16)
	var c: Color = U.tone(a, 0.22)
	var gold: Color = U.metal(U.GOLD)
	var wood: Color = U.matte(WOOD)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(11.9, 0.0), Vector2(11.9, 0.2), Vector2(11.6, FLOOR_Y), Vector2(0.0, FLOOR_Y)]), 30, b, false)
	# Paving round the wall, then a stone kerb, a ring of water, another kerb and a rim of grass.
	U.sectors(kit, FLOOR_Y + 0.01, 8.4, 9.2, a, c, 30)
	U.sectors(kit, FLOOR_Y + 0.01, 10.7, 11.7, U.matte("#4FB04F"), U.matte("#63BF4B"), 30)
	U.annulus(kit, FLOOR_Y + 0.03, 9.2, 10.6, ModelStyle.flow(U.lin(U.MINT)), 30)
	for rk: float in [9.2, 10.6]:
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(rk - 0.2, FLOOR_Y), Vector2(rk - 0.2, 0.7), Vector2(rk + 0.2, 0.7), Vector2(rk + 0.2, FLOOR_Y)]), 30, c, false)
		U.annulus(kit, 0.71, rk - 0.2, rk + 0.2, U.tone(c, 0.1), 30)
	# A plank bridge over the water to the door in the wall, with gold rails.
	N.planks(kit, 0.0, 8.5, 11.8, 0.78, 2.2, wood, gold)
	# Lily pads with flowers, and reeds along the outer kerb.
	for i: int in 9:
		var ang: float = 0.35 + float(i) * 0.7
		if absf(wrapf(ang - PI * 0.5, -PI, PI)) < 0.32:
			continue
		var rr: float = 9.6 + 0.7 * float((i * 3) % 3) * 0.5
		var p: Vector3 = Vector3(cos(ang) * rr, FLOOR_Y + 0.05, sin(ang) * rr)
		kit.cylinder(p, p + Vector3(0.0, 0.05, 0.0), 0.5, 0.5, 8, U.matte("#3FA34D"), true, false)
		if i % 2 == 0:
			kit.sphere(p + Vector3(0.1, 0.18, 0.0), 0.16, U.matte(U.PINK), 5, 3, true)
	for i2: int in 8:
		var ang2: float = 0.2 + float(i2) * 0.78
		if absf(wrapf(ang2 - PI * 0.5, -PI, PI)) < 0.4:
			continue
		var q: Vector3 = Vector3(cos(ang2) * 10.85, 0.7, sin(ang2) * 10.85)
		for k: int in 3:
			U.tube(kit, q + Vector3(0.12 * float(k), 0.0, 0.1 * float(k)), q + Vector3(0.18 * float(k) - 0.1, 1.2 + 0.3 * float(k), 0.12), 0.05, 0.02, U.matte("#2E8B57"), 4, false)
	# Mossy rocks, flower beds and two benches on the grass.
	for i3: int in 5:
		var ang3: float = 0.5 + float(i3) * 1.2
		if absf(wrapf(ang3 - PI * 0.5, -PI, PI)) < 0.5:
			continue
		N.rock(kit, Vector3(cos(ang3) * 11.2, 0.75, sin(ang3) * 11.2), 0.55 + 0.12 * float(i3 % 3), Vector3(1.3, 0.8, 1.0), U.matte("#8E8A7A") if i3 % 2 == 0 else U.matte("#6E8A62"), 90 + i3)
		kit.sphere(Vector3(cos(ang3) * 11.2, 1.15, sin(ang3) * 11.2), 0.3, U.matte(MOSS), 5, 3, true, Vector3(1.4, 0.5, 1.4))
	var flower_cols: Array[Color] = [U.matte(U.PINK), U.matte(U.SUN), U.matte(U.CORAL), U.matte(U.VIOLET)]
	for i4: int in 5:
		var ang4: float = 1.3 + float(i4) * 0.9
		for k2: int in 5:
			var fp: Vector3 = Vector3(cos(ang4 + 0.07 * float(k2)) * (11.1 + 0.2 * float(k2 % 2)), FLOOR_Y + 0.15, sin(ang4 + 0.07 * float(k2)) * (11.1 + 0.2 * float(k2 % 2)))
			kit.sphere(fp, 0.17, flower_cols[(i4 + k2) % 4], 5, 3, true)
	for ang5: float in [0.62, 2.55]:
		var bp: Vector3 = Vector3(cos(ang5) * 11.15, FLOOR_Y, sin(ang5) * 11.15)
		var bb: Basis = Basis(Vector3.UP, -ang5 + PI * 0.5)
		kit.box(Transform3D(bb, bp + Vector3(0.0, 0.55, 0.0)), Vector3(0.8, 0.06, 0.28), wood, 0.0)
		kit.box(Transform3D(bb, bp + Vector3(0.0, 0.95, -0.28)), Vector3(0.8, 0.22, 0.04), wood, 0.0)
		for sx: float in [-0.6, 0.6]:
			kit.box(Transform3D(bb, bp + bb * Vector3(sx, 0.27, 0.0)), Vector3(0.06, 0.27, 0.24), U.tone(wood, -0.2), 0.0)


# The well wall: a low sill, eight piers with arched gaps between, and a top
# course with a round coping. The door faces the front.
static func _wall(kit: MeshKit) -> void:
	var tones: Array[Color] = [U.matte(STONE), U.tone(U.matte(STONE), -0.1), U.tone(U.matte(STONE), 0.15)]
	var mid: float = 0.5 * (WALL_IN + WALL_OUT)
	var n: int = 20
	var sill_h: float = 0.85
	var top_h: float = 0.9
	var top0: float = WALL_TOP - top_h
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		var gap: float = absf(wrapf(a - PI * 0.5, -PI, PI))
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var basis: Basis = Basis(Vector3.UP, -a)
		if gap > 0.4:
			kit.box(Transform3D(basis, dir * mid + Vector3(0.0, FLOOR_Y + sill_h * 0.5, 0.0)), Vector3(1.0, sill_h * 0.5 - 0.01, 1.05), tones[i % 3], 0.0)
		kit.box(Transform3D(basis, dir * mid + Vector3(0.0, top0 + top_h * 0.5, 0.0)), Vector3(1.0, top_h * 0.5 - 0.01, 1.05), tones[(i + 1) % 3], 0.0)
	for k: int in 8:
		var a2: float = PI * 0.5 + TAU * (float(k) + 0.5) / 8.0
		var dir2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var basis2: Basis = Basis(Vector3.UP, -a2)
		var y0: float = FLOOR_Y + sill_h
		var rows: int = 2
		var h: float = (top0 - y0) / float(rows)
		for r: int in rows:
			kit.box(Transform3D(basis2, dir2 * mid + Vector3(0.0, y0 + h * (float(r) + 0.5), 0.0)), Vector3(1.0, h * 0.5 - 0.01, 0.85), tones[(k + r) % 3], 0.0)
		U.ball(kit, dir2 * (WALL_OUT - 0.1) + Vector3(0.0, WALL_TOP + 0.95, 0.0), 0.32, U.glow(U.MINT), 8, 5)
		kit.cylinder(dir2 * (WALL_OUT - 0.1) + Vector3(0.0, WALL_TOP + 0.55, 0.0), dir2 * (WALL_OUT - 0.1) + Vector3(0.0, WALL_TOP + 0.75, 0.0), 0.2, 0.12, 6, U.metal(U.GOLD), true, true)
	# Green light pours out of the well: a ring of lamps on the coping and slim beams of light.
	var lip: Array[Color] = [U.glow(U.MINT), U.glow("#7FF0C8")]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, WALL_TOP + 0.62, 0.0)), 6.75, 24, 0.1, lip)
	for kb: int in 8:
		var ab: float = PI * 0.5 + TAU * float(kb) / 8.0
		var bpos: Vector3 = Vector3(cos(ab) * 6.9, WALL_TOP + 0.6, sin(ab) * 6.9)
		kit.cylinder(bpos, bpos + Vector3(0.0, 5.0 + 1.5 * float(kb % 3), 0.0), 0.28, 0.05, 5, U.glow("#7FF0C8"), false, false)
	var cap: Color = U.tone(U.matte(STONE), 0.25)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(WALL_IN - 0.05, WALL_TOP - 0.05), Vector2(WALL_IN - 0.05, WALL_TOP + 0.3), Vector2(WALL_IN + 0.25, WALL_TOP + 0.55), Vector2(WALL_OUT - 0.25, WALL_TOP + 0.55), Vector2(WALL_OUT + 0.05, WALL_TOP + 0.3), Vector2(WALL_OUT + 0.05, WALL_TOP - 0.05)]), 26, cap, true, 0.0, PackedColorArray(), 70.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var top: float = WALL_TOP + 0.55
	for i2: int in 6:
		var ang: float = rng.randf() * TAU
		var rr: float = 7.1 + rng.randf() * 0.6
		kit.sphere(Vector3(cos(ang) * rr, top, sin(ang) * rr), 0.32 + rng.randf() * 0.15, U.matte(MOSS), 6, 3, true, Vector3(1.5, 0.5, 1.5))
	for i3: int in 6:
		var ang2: float = 0.5 + float(i3) * 1.0 + 1.0
		var dir3: Vector3 = Vector3(cos(ang2), 0.0, sin(ang2))
		var p: Vector3 = dir3 * (WALL_OUT + 0.1) + Vector3(0.0, WALL_TOP + 0.2, 0.0)
		for k2: int in 3:
			kit.sphere(p + Vector3(0.0, -0.5 * float(k2), 0.0), 0.26 - 0.03 * float(k2), U.matte("#3FA34D") if k2 % 2 == 0 else U.matte(MOSS), 5, 3, true)
	# A frog with a gold crown on the front left of the rim.
	var fa: float = PI * 0.5 + 0.7
	var fp: Vector3 = Vector3(cos(fa) * mid, top, sin(fa) * mid)
	var face: Vector3 = Vector3(cos(fa), 0.0, sin(fa))
	var side: Vector3 = face.cross(Vector3.UP).normalized()
	var green: Color = U.gloss(U.MINT)
	U.ball(kit, fp + Vector3(0.0, 0.5, 0.0), 0.62, green, 10, 6, Vector3(1.0, 0.85, 1.1))
	U.ball(kit, fp + Vector3(0.0, 0.64, 0.0) + face * 0.42, 0.45, green, 9, 5, Vector3(1.0, 0.8, 1.0))
	for s: float in [-1.0, 1.0]:
		var ep: Vector3 = fp + Vector3(0.0, 1.05, 0.0) + face * 0.42 + side * s * 0.28
		N.eye(kit, ep, 0.19, face, U.matte(U.WHITE), U.matte(U.SUN), U.matte(U.NAVY))
		U.ball(kit, fp + Vector3(0.0, 0.1, 0.0) + face * 0.32 + side * s * 0.48, 0.22, U.tone(green, -0.12), 7, 4, Vector3(1.0, 0.5, 1.5))
	U.tube(kit, fp + Vector3(0.0, 0.54, 0.0) + face * 0.78 - side * 0.3, fp + Vector3(0.0, 0.54, 0.0) + face * 0.78 + side * 0.3, 0.03, 0.03, U.matte(U.NAVY), 4, false)
	for k3: int in 5:
		var ca: float = TAU * float(k3) / 5.0
		var cp: Vector3 = fp + Vector3(0.0, 1.22, 0.0) + face * 0.4 + (side * cos(ca) + face * sin(ca)) * 0.16
		kit.cylinder(cp, cp + Vector3(0.0, 0.22, 0.0), 0.055, 0.0, 4, U.metal(U.GOLD), false, false)


static func _pit(kit: MeshKit) -> void:
	var y: float = FLOOR_Y - 0.04
	U.annulus(kit, y, 2.4, 3.4, U.glow(U.MINT), 24)
	U.annulus(kit, y, 3.4, 4.8, U.glow("#7FF0C8"), 24)
	U.annulus(kit, y, 4.8, 5.9, U.glow(U.MINT), 24)
	U.annulus(kit, y, 5.9, 6.42, U.glow("#2FC48A"), 24)
	for i: int in 7:
		var a: float = 0.4 + float(i) * 0.9
		var r: float = 4.0 + 1.5 * float(i % 2)
		kit.cylinder(Vector3(cos(a) * r, y + 0.02, sin(a) * r), Vector3(cos(a) * r, y + 0.06, sin(a) * r), 0.55, 0.55, 8, U.matte(MOSS), true, false)
	for i2: int in 6:
		var a2: float = 0.2 + float(i2) * 1.05
		var r2: float = 3.2 + 0.9 * float(i2 % 4)
		var p: Vector3 = Vector3(cos(a2) * r2, y + 0.04, sin(a2) * r2)
		kit.cylinder(p, p + Vector3(0.0, 0.05, 0.0), 0.22, 0.22, 7, U.metal(U.GOLD), true, false)


# The shaft: brick courses in two tones, each turned half a stone from the one below,
# with mint bands, a winding vine and wish stars.
static func _shaft(kit: MeshKit) -> void:
	var a: Color = U.matte(STONE)
	var b: Color = U.tone(a, -0.14)
	var courses: int = 16
	var h: float = (SHAFT_TOP - FLOOR_Y) / float(courses)
	for c: int in courses:
		var y0: float = FLOOR_Y + h * float(c)
		var cols: PackedColorArray = PackedColorArray([a, b])
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(_shaft_r(y0), y0), Vector2(_shaft_r(y0 + h), y0 + h)]), 14, a, false, float(c % 2) * PI / 14.0, cols)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.9, FLOOR_Y), Vector2(2.9, 0.75), Vector2(2.6, 1.1), Vector2(2.45, 1.2)]), 14, U.tone(a, 0.1), true)
	for y: float in [6.0, 14.0, 22.0, 30.0]:
		var r: float = _shaft_r(y)
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r + 0.02, y - 0.7), Vector2(r + 0.2, y - 0.5), Vector2(r + 0.2, y + 0.5), Vector2(r + 0.02, y + 0.7)]), 14, U.gloss(U.MINT), false, 0.0, PackedColorArray([U.gloss(U.MINT), U.gloss(U.TEAL)]))
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y - 0.8, 0.0)), r + 0.06, 0.14, U.metal(U.GOLD), 14, 5)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.8, 0.0)), r + 0.06, 0.14, U.metal(U.GOLD), 14, 5)
	for k: int in 4:
		var ang: float = TAU * float(k) / 4.0 + 0.4
		for y2: float in [12.0, 24.0]:
			var rr: float = _shaft_r(y2) + 0.02
			var aa: float = ang + y2 * 0.05
			U.star(kit, Vector3(cos(aa) * rr, y2, sin(aa) * rr), 0.95, 0.42, 0.14, U.glow(U.SUN), PI * 0.5 - aa)
	for i: int in 14:
		var yy: float = 1.8 + 2.2 * float(i)
		var ang2: float = float(i) * 0.8
		var rr2: float = _shaft_r(yy) + 0.18
		var col: Color = U.matte("#3FA34D") if i % 2 == 0 else U.matte("#63BF4B")
		kit.sphere(Vector3(cos(ang2) * rr2, yy, sin(ang2) * rr2), 0.4, col, 5, 3, true, Vector3(1.0, 0.8, 1.0))
		if i % 4 == 0:
			U.bulb(kit, Vector3(cos(ang2 + 0.3) * (rr2 + 0.15), yy + 0.3, sin(ang2 + 0.3) * (rr2 + 0.15)), 0.12, U.glow(U.SUN))


# The top: a wide deck, two timber posts, the crooked gable roof and the roof's gold.
static func _top(kit: MeshKit) -> void:
	var a: Color = U.matte(STONE)
	var wood: Color = U.matte(WOOD)
	var wood_d: Color = U.tone(wood, -0.25)
	var gold: Color = U.metal(U.GOLD)
	var d: float = SHAFT_TOP
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.9, d - 0.4), Vector2(4.8, d - 0.2), Vector2(4.9, d + 0.3), Vector2(4.6, d + 0.6), Vector2(0.0, d + 0.6)]), 12, U.tone(a, -0.05), true, 0.0, PackedColorArray(), 40.0)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, d + 0.1, 0.0)), 4.85, 0.16, gold, 16, 5)
	U.railing_ring(kit, d + 0.6, 4.45, 0.9, 16, U.gloss(U.WHITE), gold)
	var floor_top: float = d + 0.6
	var post_top: float = d + 5.0
	for sx: float in [-4.1, 4.1]:
		for sz: float in [-3.3, 3.3]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(sx, (floor_top + post_top) * 0.5, sz)), Vector3(0.36, (post_top - floor_top) * 0.5, 0.36), wood, 0.06)
			kit.sphere(Vector3(sx, post_top + 0.2, sz), 0.34, gold, 7, 4, true)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx, post_top - 0.2, 0.0)), Vector3(0.28, 0.28, 3.6), wood_d, 0.05)
	# Four guide cables from the roof beams to the base, close outside the shaft. The bucket rides them on gold rollers.
	for cx: float in [-2.0, 2.0]:
		for cz: float in [-2.0, 2.0]:
			U.tube(kit, Vector3(cx, 0.75, cz), Vector3(cx, post_top - 0.2, cz), 0.07, 0.07, U.metal(U.GOLD), 4, false)
			U.tube(kit, Vector3(cx, post_top - 0.2, cz), Vector3(cx, post_top - 0.2, signf(cz) * 3.3), 0.1, 0.1, wood_d, 4, false)
	for sz2: float in [-3.3, 3.3]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, post_top - 0.2, sz2)), Vector3(4.4, 0.28, 0.28), wood_d, 0.05)
	# The roof: shingle rows that step out as they come down, built flat and then turned crooked.
	var s: int = kit.size()
	var pivot: Vector3 = Vector3(0.0, post_top, 0.0)
	var ridge_y: float = post_top + 3.3
	var half_run: float = 4.7
	var slope: float = atan2(ridge_y - post_top + 0.5, half_run + 0.4)
	var rows: int = 8
	for side: float in [-1.0, 1.0]:
		for r: int in rows:
			var t0: float = float(r) / float(rows)
			var t1: float = float(r + 1) / float(rows)
			var p0: Vector3 = Vector3(0.0, ridge_y, 0.0).lerp(Vector3(0.0, post_top - 0.5, side * (half_run + 0.4)), t0)
			var p1: Vector3 = Vector3(0.0, ridge_y, 0.0).lerp(Vector3(0.0, post_top - 0.5, side * (half_run + 0.4)), t1)
			var mid: Vector3 = (p0 + p1) * 0.5
			var half_len: float = p0.distance_to(p1) * 0.5
			var tilt: Basis = Basis(Vector3.RIGHT, side * slope)
			mid += tilt * Vector3(0.0, 0.05 * float(r), 0.0)
			var col: Color = U.gloss(U.CORAL) if r % 2 == 0 else U.tone(U.gloss(U.RED), -0.12)
			kit.box(Transform3D(tilt, mid + Vector3(0.0, 0.0, 0.0)), Vector3(5.7, 0.16, half_len + 0.45), col, 0.0)
			# A dark lip along the lower edge of each row of shingles, and a seam down the middle of some.
			kit.box(Transform3D(tilt, mid + Basis(Vector3.RIGHT, side * slope) * Vector3(0.0, -0.08, side * (half_len + 0.3))), Vector3(5.7, 0.09, 0.14), U.tone(col, -0.38), 0.0)
			# A few mossy patches that sit on the shingles.
			if (r + (1 if side > 0.0 else 0)) % 3 == 1:
				var mx: float = -3.2 + 2.1 * float((r * 2) % 4)
				kit.box(Transform3D(tilt, mid + Vector3(mx, 0.2, 0.0)), Vector3(1.0, 0.07, half_len * 0.8), U.matte("#5FA64A"), 0.0)
	for sx2: float in [-1.0, 1.0]:
		kit.tri_flat(Vector3(sx2 * 5.2, post_top - 0.4, -half_run - 0.2), Vector3(sx2 * 5.2, post_top - 0.4, half_run + 0.2), Vector3(sx2 * 5.2, ridge_y, 0.0), wood_d, Vector3(sx2, 0.0, 0.0))
		kit.tri_flat(Vector3(sx2 * 5.2, post_top - 0.4, half_run + 0.2), Vector3(sx2 * 5.2, post_top - 0.4, -half_run - 0.2), Vector3(sx2 * 5.2, ridge_y, 0.0), wood_d, Vector3(-sx2, 0.0, 0.0))
		kit.sphere(Vector3(sx2 * 5.9, ridge_y + 0.1, 0.0), 0.45, gold, 8, 5, true)
		kit.cylinder(Vector3(sx2 * 5.9, ridge_y + 0.3, 0.0), Vector3(sx2 * 5.9, ridge_y + 2.0, 0.0), 0.12, 0.02, 5, gold, true, true)
		kit.cylinder(Vector3(sx2 * 5.25, post_top + 1.3, 0.0), Vector3(sx2 * 5.35, post_top + 1.3, 0.0), 0.8, 0.8, 10, gold, true, false)
		kit.cylinder(Vector3(sx2 * 5.33, post_top + 1.3, 0.0), Vector3(sx2 * 5.43, post_top + 1.3, 0.0), 0.6, 0.6, 10, U.glow(U.MINT), true, false)
	for rs: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis(Vector3.RIGHT, rs * slope), Vector3(0.0, ridge_y + 0.22, rs * 0.42)), Vector3(5.9, 0.2, 0.75), U.gloss(U.WHITE), 0.0)
	kit.cylinder(Vector3(-5.9, ridge_y + 0.45, 0.0), Vector3(5.9, ridge_y + 0.45, 0.0), 0.3, 0.3, 7, gold, true, true)
	# Lamps along both eaves and the ridge.
	N.bulb_line(kit, [Vector3(-5.6, post_top - 0.2, half_run + 0.7), Vector3(5.6, post_top - 0.2, half_run + 0.7)] as Array[Vector3], 9, 0.12, U.glow(U.SUN), U.glow(U.MINT))
	N.bulb_line(kit, [Vector3(-5.6, post_top - 0.2, -half_run - 0.7), Vector3(5.6, post_top - 0.2, -half_run - 0.7)] as Array[Vector3], 9, 0.12, U.glow(U.MINT), U.glow(U.SUN))
	N.bulb_line(kit, [Vector3(-5.6, ridge_y + 0.5, 0.0), Vector3(5.6, ridge_y + 0.5, 0.0)] as Array[Vector3], 8, 0.12, U.glow(U.SUN), U.glow(U.CORAL))
	N.turn_from(kit, s, pivot, Basis(Vector3(0.0, 0.0, 1.0), 0.1) * Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, 0.1))
	U.star(kit, Vector3(0.0, ridge_y + 1.4, 0.0), 0.9, 0.4, 0.12, U.glow(U.SUN), 0.0)
	U.star(kit, Vector3(0.0, ridge_y + 1.4, 0.0), 0.9, 0.4, 0.12, U.glow(U.SUN), PI * 0.5)


static func _garden(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	var white: Color = U.gloss(U.WHITE)
	var tops: Array[Vector3] = []
	for i: int in 6:
		var a: float = PI * 0.5 + TAU * (float(i) + 0.5) / 6.0
		var base: Vector3 = Vector3(cos(a) * 10.3, FLOOR_Y, sin(a) * 10.3)
		U.tube(kit, base, base + Vector3(0.0, 3.2, 0.0), 0.12, 0.09, U.matte(WOOD), 6, true)
		U.ball(kit, base + Vector3(0.0, 3.55, 0.0), 0.34, U.glow(U.MINT), 8, 5)
		kit.cylinder(base + Vector3(0.0, 3.85, 0.0), base + Vector3(0.0, 4.1, 0.0), 0.3, 0.05, 6, gold, true, true)
		tops.append(base + Vector3(0.0, 3.1, 0.0))
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.MINT)]
	for i2: int in 6:
		U.bulb_swag(kit, tops[i2], tops[(i2 + 1) % 6], 0.7, 4, 0.1, cols)
	U.booth(kit, Vector3(8.2, FLOOR_Y, 7.4), -0.5, U.gloss(U.MINT), U.gloss(U.CORAL), white, U.glass(U.SKY), U.glow(U.SUN))
	U.sign_board(kit, Vector3(-6.2, FLOOR_Y, 10.0), 0.0, 3.0, 0.8, U.matte(U.NAVY), gold, U.glow(U.SUN), U.matte(WOOD))
	U.star(kit, Vector3(-6.2, FLOOR_Y + 1.47, 10.1), 0.42, 0.19, 0.08, U.glow(U.SUN), 0.0)


# ---------------------------------------------------------------- moving parts

# The bucket: a barrel with a hole for the shaft, hoops, a seat ledge and wish stars.
static func _bucket(kit: MeshKit, xfs: Array[Transform3D]) -> void:
	var wood: Color = U.matte(WOOD)
	var staves: PackedColorArray = PackedColorArray([wood, U.tone(wood, -0.18)])
	var prof: PackedVector2Array = PackedVector2Array([
		Vector2(3.1, 0.0), Vector2(4.2, 0.0), Vector2(4.35, 0.3), Vector2(4.5, 0.9), Vector2(4.53, 1.5), Vector2(4.42, 2.1), Vector2(4.25, 2.6), Vector2(3.95, 2.7), Vector2(3.1, 2.7), Vector2(3.1, 0.0)])
	kit.lathe(Transform3D.IDENTITY, prof, 24, wood, false, 0.0, staves)
	var gold: Color = U.metal(U.GOLD)
	for y: float in [0.3, 1.45, 2.5]:
		var r: float = 4.2 + 0.33 * sin(y / 2.7 * PI)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), r + 0.06, 0.11, gold, 24, 4)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.0, 0.02), Vector2(5.7, 0.02), Vector2(5.7, 0.2), Vector2(4.0, 0.2)]), 28, U.tone(wood, -0.1), false)
	U.annulus(kit, 0.21, 4.0, 5.7, U.tone(wood, 0.15), 28)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, 0.0)), 5.72, 0.1, gold, 28, 5)
	var cols: Array[Color] = [U.glow(U.MINT), U.glow(U.SUN)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), 5.84, 24, 0.09, cols)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.3, 1.9), Vector2(4.46, 2.0), Vector2(4.46, 2.3), Vector2(4.3, 2.4)]), 28, U.gloss(U.MINT), false, 0.0, PackedColorArray([U.gloss(U.MINT), U.gloss(U.TEAL)]))
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0 + 0.26
		U.star(kit, Vector3(cos(a) * 4.5, 2.15, sin(a) * 4.5), 0.46, 0.21, 0.09, U.glow(U.SUN), PI * 0.5 - a)
	for rk: int in 4:
		var ra: float = PI * 0.25 + PI * 0.5 * float(rk)
		for ry: float in [0.15, 2.55]:
			U.ball(kit, Vector3(cos(ra) * 3.05, ry, sin(ra) * 3.05), 0.22, gold, 5, 3)
	N.draw_seats(kit, xfs, U.gloss(U.TEAL), U.gloss(U.MINT), gold, 0.62)


static func _windlass(kit: MeshKit) -> void:
	var wood: Color = U.matte(WOOD)
	var gold: Color = U.metal(U.GOLD)
	kit.cylinder(Vector3(-4.6, 0.0, 0.0), Vector3(4.6, 0.0, 0.0), 0.62, 0.62, 10, wood, true, true)
	# The rope wound round the drum, in coils.
	for x: float in [-2.6, -2.1, -1.6, -1.1, -0.6, -0.1, 0.4, 0.9, 1.4, 1.9, 2.4]:
		U.torus(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.0, 0.0)), 0.66, 0.1, U.matte("#E8D3A8"), 10, 4)
	# A big crank wheel at each end, with spokes, a rim and a handle.
	for sx: float in [-1.0, 1.0]:
		var cx: float = sx * 5.2
		kit.cylinder(Vector3(sx * 4.4, 0.0, 0.0), Vector3(cx + sx * 0.2, 0.0, 0.0), 0.2, 0.2, 6, gold, true, true)
		U.torus(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(cx, 0.0, 0.0)), 1.6, 0.14, gold, 14, 4)
		for k: int in 6:
			var a: float = TAU * float(k) / 6.0
			U.tube(kit, Vector3(cx, 0.0, 0.0), Vector3(cx, sin(a) * 1.6, cos(a) * 1.6), 0.09, 0.09, wood, 4, false)
		U.ball(kit, Vector3(cx, 0.0, 0.0), 0.34, gold, 7, 4)
		kit.cylinder(Vector3(cx, 1.6, 0.0), Vector3(cx + sx * 0.9, 1.6, 0.0), 0.12, 0.12, 5, wood, true, true)
		U.ball(kit, Vector3(cx + sx * 1.0, 1.6, 0.0), 0.3, U.gloss(U.CORAL), 7, 4)
		U.bulb(kit, Vector3(cx, 0.0, 1.6), 0.13, U.glow(U.SUN))
		U.bulb(kit, Vector3(cx, 0.0, -1.6), 0.13, U.glow(U.MINT))


# A pail on a rope from the windlass: the sign of a well.
static func _pail(kit: MeshKit) -> void:
	var wood: Color = U.matte(WOOD)
	var gold: Color = U.metal(U.GOLD)
	var rope: Color = U.matte("#E8D3A8")
	U.tube(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -2.2, 0.0), 0.15, 0.15, rope, 6, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -2.3, 0.0)), 0.22, 0.07, gold, 8, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -3.3, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.75, 0.0), Vector2(0.95, 1.15), Vector2(0.85, 1.2), Vector2(0.0, 1.0)]), 12, wood, false, 0.0, PackedColorArray([wood, U.tone(wood, -0.18)]))
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -2.95, 0.0)), 0.88, 0.06, gold, 12, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -2.4, 0.0)), 0.95, 0.06, gold, 12, 4)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, -2.1, 0.0)), 0.92, 0.05, gold, 12, 4)
	U.annulus(kit, -2.2, 0.0, 0.82, U.glow(U.MINT), 12)


static func _lantern(kit: MeshKit) -> void:
	U.tube(kit, Vector3.ZERO, Vector3(0.0, -1.2, 0.0), 0.03, 0.03, U.matte(WOOD), 4, false)
	kit.cylinder(Vector3(0.0, -1.3, 0.0), Vector3(0.0, -1.2, 0.0), 0.3, 0.1, 6, U.metal(U.GOLD), true, true)
	U.ball(kit, Vector3(0.0, -1.75, 0.0), 0.42, U.glow(U.MINT), 8, 5, Vector3(1.0, 1.2, 1.0))
	kit.cylinder(Vector3(0.0, -2.2, 0.0), Vector3(0.0, -2.05, 0.0), 0.12, 0.3, 6, U.metal(U.GOLD), true, true)


static func _mist(kit: MeshKit, k: int) -> void:
	var col: Color = U.matte("#E8FFF4")
	U.ball(kit, Vector3.ZERO, 1.0 + 0.12 * float(k), col, 7, 4, Vector3(1.4, 0.8, 1.2))
	U.ball(kit, Vector3(1.1, -0.1, 0.3), 0.7, col, 6, 4, Vector3(1.3, 0.8, 1.0))
