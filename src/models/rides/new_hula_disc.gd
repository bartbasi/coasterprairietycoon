# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Hula Disc, 4 by 4 tiles, 8 m. A big flower-garland disc wobbles round a
## volcano with a glowing crater. 28 riders sit on big flowers round its edge
## facing out. Palms lean over the deck, torches burn round a grass skirt base.
## Smoke puffs and embers rise from the crater. Palette: hibiscus pink, orange,
## sun yellow, emerald, lava red and dark rock.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const C: GDScript = preload("res://src/models/rides/new_util_c.gd")

const PIVOT_Y: float = 1.5
const DISC_Y: float = 1.2
const WOBBLE: float = 0.115
const CRATER_Y: float = 5.6
const CONE_Y: Array[float] = [0.4, 1.0, 2.2, 3.6, 4.8, 5.5, 5.75]
const CONE_R: Array[float] = [3.4, 3.0, 2.45, 2.0, 1.65, 1.5, 1.4]
const DISC_R: float = 6.0
const COLUMN_TOP: float = 3.6
const SEATS: int = 28
const SEAT_R: float = 4.9


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_base(kit)
	_volcano(kit)
	# The gimbal: a gold ring that tips one way (part A), carrying the column
	# that tips the other way (part B). Together the hub wobbles round.
	var ring: MeshKit = MeshKit.new()
	U.torus(ring, Transform3D.IDENTITY, 1.15, 0.13, U.metal(U.GOLD), 16, 6)
	for s: float in [-1.0, 1.0]:
		U.ball(ring, Vector3(s * 1.15, 0.0, 0.0), 0.22, U.metal(U.GOLD), 8, 5)
	_pnt(ring)
	var a_i: int = ContentUtil.add_part(result, ring, Transform3D(Basis.IDENTITY, Vector3(0.0, PIVOT_Y, 0.0)), -1, "swing", Vector3(1.0, 0.0, 0.0), 0.3, WOBBLE, 0.0)
	var col: MeshKit = MeshKit.new()
	_column(col)
	_pnt(col)
	var b_i: int = ContentUtil.add_part(result, col, Transform3D.IDENTITY, a_i, "swing", Vector3(0.0, 0.0, 1.0), 0.3, WOBBLE, 0.25)
	# The disc.
	var disc: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = _disc(disc)
	_pnt(disc)
	var d_i: int = ContentUtil.add_part(result, disc, Transform3D(Basis.IDENTITY, Vector3(0.0, DISC_Y, 0.0)), b_i, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, d_i, s)
	# Smoke puffs and embers rise from the crater, each on its own beat.
	for k: int in 3:
		var puff: MeshKit = MeshKit.new()
		U.ball(puff, Vector3.ZERO, 0.42 + 0.12 * float(k), U.matte("#D8D2E4") if k != 1 else U.matte("#B9B2C8"), 8, 5)
		U.ball(puff, Vector3(0.35, 0.12, 0.1), 0.3 + 0.08 * float(k), U.matte("#EDE8F4"), 7, 4)
		ContentUtil.set_idle(result, ContentUtil.add_part(result, puff, Transform3D(Basis.IDENTITY, Vector3(0.12 * float(k) - 0.1, CRATER_Y + 0.9 + 0.55 * float(k), 0.0)), -1, "bob", Vector3.UP, 0.4 + 0.07 * float(k), 0.35, 0.33 * float(k)), 1.0)
	for k2: int in 2:
		var em: MeshKit = MeshKit.new()
		for q: int in 3:
			U.ball(em, Vector3(cos(float(q) * 2.1) * 0.5, 0.35 * float(q), sin(float(q) * 2.1) * 0.5), 0.1, U.glow(U.ORANGE) if q % 2 == 0 else U.glow(U.SUN), 5, 3)
		ContentUtil.set_idle(result, ContentUtil.add_part(result, em, Transform3D(Basis.IDENTITY, Vector3(0.0, CRATER_Y + 0.4, 0.0)), -1, "spin", Vector3.UP, 1.3 * (1.0 if k2 == 0 else -0.8), 0.0, 0.0), 1.0)
	result.lights = [Vector3(0.0, CRATER_Y + 0.5, 0.0), Vector3(5.5, 3.0, 0.0), Vector3(-5.5, 3.0, 0.0), Vector3(0.0, 3.0, -5.5)]
	_pnt(kit)
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- base

static func _pnt(k: MeshKit) -> void:
	C.paint(k, U.gloss(U.MAGENTA), U.gloss(U.ORANGE), U.metal(U.GOLD), U.gloss(U.WHITE))


static func _base(kit: MeshKit) -> void:
	var wood: Color = U.matte(C.BROWN)
	var wood_dark: Color = U.matte(C.BROWN_DARK)
	var green: Color = U.gloss(C.EMERALD)
	var pal: Dictionary = {"a": U.gloss(U.TEAL), "b": U.gloss(C.SAND), "c": U.gloss(U.ORANGE), "bulb": U.glow(U.PINK), "gold": U.glow(U.SUN)}
	U.round_base(kit, 7.3, pal, 2, 24, 0.9, 0, true, 0.0, true, false)
	# A sand beach round the base, with a turquoise lagoon and white foam beyond it.
	U.annulus(kit, 0.03, 7.2, 8.9, U.gloss(C.SAND), 32)
	var lag: Color = U.gloss(C.AQUA)
	var lag2: Color = U.glass(U.SKY)
	var foam: Color = U.gloss(U.WHITE)
	for j: int in 32:
		var b0: float = TAU * float(j) / 32.0
		var b1: float = TAU * float(j + 1) / 32.0
		if absf(wrapf((b0 + b1) * 0.5 - PI * 0.5, -PI, PI)) < 0.55:
			continue
		var wob: float = 0.25 * sin(float(j) * 1.3)
		var r0: float = 7.9 + wob
		var q0: Vector3 = Vector3(cos(b0) * r0, 0.07, sin(b0) * r0)
		var q1: Vector3 = Vector3(cos(b1) * r0, 0.07, sin(b1) * r0)
		var q2: Vector3 = Vector3(cos(b0) * 8.95, 0.07, sin(b0) * 8.95)
		var q3: Vector3 = Vector3(cos(b1) * 8.95, 0.07, sin(b1) * 8.95)
		var lc: Color = lag if j % 2 == 0 else lag2
		C.tri2(kit, q0, q1, q2, lc)
		C.tri2(kit, q1, q3, q2, lc)
		var f0: Vector3 = Vector3(cos(b0) * (r0 - 0.12), 0.09, sin(b0) * (r0 - 0.12))
		var f1: Vector3 = Vector3(cos(b1) * (r0 - 0.12), 0.09, sin(b1) * (r0 - 0.12))
		C.tri2(kit, f0, f1, q0, foam)
		C.tri2(kit, f1, q1, q0, foam)
	# Shells and a starfish on the sand.
	for sh: int in 5:
		var sa: float = 1.2 + 0.42 * float(sh)
		var sp: Vector3 = Vector3(cos(sa) * 7.6, 0.05, sin(sa) * 7.6)
		C.ell(kit, sp + Vector3(0.0, 0.06, 0.0), 0.16, 0.08, 0.12, U.gloss(U.PINK) if sh % 2 == 0 else U.gloss(U.WHITE), 6, 3)
	U.star(kit, Vector3(-2.6, 0.06, 7.9), 0.34, 0.16, 0.05, U.gloss(U.ORANGE), 0.3, 5, PI * 0.5)
	# A grass skirt hangs from the rim of the base, yellow and green strands.
	var strands: int = 60
	for i: int in strands:
		var a0: float = TAU * float(i) / float(strands)
		var a1: float = TAU * (float(i) + 0.9) / float(strands)
		if absf(wrapf(a0 - PI * 0.5, -PI, PI)) < 0.28:
			continue
		var col: Color = U.gloss(U.SUN) if i % 2 == 0 else green
		var r: float = 7.38
		var p0: Vector3 = Vector3(cos(a0) * r, 0.36, sin(a0) * r)
		var p1: Vector3 = Vector3(cos(a1) * r, 0.36, sin(a1) * r)
		var p2: Vector3 = Vector3(cos((a0 + a1) * 0.5) * (r + 0.28), 0.0, sin((a0 + a1) * 0.5) * (r + 0.28))
		C.tri2(kit, p0, p1, p2, col)
	# Palms lean over the deck from four corners.
	for k: int in 4:
		var a: float = PI * 0.5 + (0.9 + 0.62 * float(k % 2)) * (1.0 if k < 2 else -1.0) + (0.0 if k % 2 == 0 else 0.0)
		var at: Vector3 = Vector3(cos(a) * 7.4, 0.42, sin(a) * 7.4)
		C.palm(kit, at, 6.4, -at, wood, green, U.gloss(C.EMERALD_DARK), U.matte(C.BROWN_DARK))
		if k == 0:
			_parrot(kit, at + Vector3(-at.x * 0.04, 6.3, -at.z * 0.04))
	# Tiki torches round the rim.
	for k2: int in 8:
		var a2: float = TAU * (float(k2) + 0.5) / 8.0
		if absf(wrapf(a2 - PI * 0.5, -PI, PI)) < 0.6:
			continue
		var at2: Vector3 = Vector3(cos(a2) * 6.9, 0.42, sin(a2) * 6.9)
		U.tube(kit, at2, at2 + Vector3(0.0, 1.9, 0.0), 0.1, 0.07, wood_dark, 6, true)
		U.tube(kit, at2 + Vector3(0.0, 1.8, 0.0), at2 + Vector3(0.0, 2.15, 0.0), 0.12, 0.2, U.metal(U.GOLD), 7, true)
		var fl: Color = U.glow(U.ORANGE)
		var fl2: Color = U.glow(U.SUN)
		for q: int in 3:
			var qa: float = TAU * float(q) / 3.0
			var base: Vector3 = at2 + Vector3(0.0, 2.15, 0.0)
			C.tri2(kit, base + Vector3(cos(qa) * 0.16, 0.0, sin(qa) * 0.16), base + Vector3(-sin(qa) * 0.16, 0.0, cos(qa) * 0.16), base + Vector3(0.0, 0.7, 0.0), fl)
		C.tri2(kit, at2 + Vector3(-0.08, 2.15, 0.0), at2 + Vector3(0.08, 2.15, 0.0), at2 + Vector3(0.0, 2.55, 0.0), fl2)
	# A tiki sign by the steps, a surfboard against the booth, a crab, a pineapple.
	U.sign_board(kit, Vector3(-2.6, 0.2, 8.2), 0.0, 2.2, 0.8, wood_dark, U.metal(U.GOLD), U.glow(U.SUN), wood)
	C.ell(kit, Vector3(-2.6, 1.78, 8.3), 0.28, 0.28, 0.1, U.gloss(U.MAGENTA), 8, 5)
	for s: float in [-1.0, 1.0]:
		C.ell(kit, Vector3(-2.6 + s * 0.38, 1.82, 8.3), 0.1, 0.1, 0.05, U.gloss(U.WHITE), 6, 4)
	_crab(kit, Vector3(2.7, 0.0, 8.1))
	C.ell(kit, Vector3(3.6, 0.5, 8.0), 0.3, 0.42, 0.3, U.gloss(U.SUN), 8, 5)
	for k3: int in 5:
		var pa: float = TAU * float(k3) / 5.0
		C.tri2(kit, Vector3(3.6 + cos(pa) * 0.12, 0.88, 8.0 + sin(pa) * 0.12), Vector3(3.6 - sin(pa) * 0.1, 0.88, 8.0 + cos(pa) * 0.1), Vector3(3.6 + cos(pa) * 0.3, 1.5, 8.0 + sin(pa) * 0.3), green)


static func _parrot(kit: MeshKit, p: Vector3) -> void:
	C.ell(kit, p + Vector3(0.0, 0.18, 0.0), 0.16, 0.24, 0.16, U.gloss(U.RED), 8, 5)
	U.ball(kit, p + Vector3(0.0, 0.5, 0.0), 0.13, U.gloss(U.RED), 8, 5)
	C.ell(kit, p + Vector3(0.0, 0.5, -0.15), 0.05, 0.07, 0.08, U.gloss(U.SUN), 5, 3)
	U.ball(kit, p + Vector3(0.1, 0.54, -0.06), 0.035, U.matte(U.NAVY), 4, 3)
	C.tri2(kit, p + Vector3(0.0, 0.1, 0.1), p + Vector3(0.0, -0.1, 0.12), p + Vector3(0.0, -0.4, 0.4), U.gloss(U.ROYAL))
	C.tri2(kit, p + Vector3(0.14, 0.3, 0.0), p + Vector3(0.14, 0.05, 0.1), p + Vector3(0.3, 0.1, 0.0), U.gloss(U.ROYAL))


static func _crab(kit: MeshKit, p: Vector3) -> void:
	var red: Color = U.gloss(U.RED)
	C.ell(kit, p + Vector3(0.0, 0.22, 0.0), 0.32, 0.17, 0.24, red, 8, 5)
	for s: float in [-1.0, 1.0]:
		U.ball(kit, p + Vector3(s * 0.45, 0.4, -0.28), 0.14, red, 6, 4)
		U.tube(kit, p + Vector3(s * 0.28, 0.25, -0.05), p + Vector3(s * 0.45, 0.35, -0.28), 0.04, 0.04, red, 4, false)
		U.ball(kit, p + Vector3(s * 0.1, 0.45, -0.18), 0.06, U.gloss(U.WHITE), 5, 3)
		for l: int in 3:
			U.tube(kit, p + Vector3(s * 0.25, 0.18, -0.1 + 0.1 * float(l)), p + Vector3(s * 0.52, 0.0, -0.1 + 0.12 * float(l)), 0.025, 0.025, red, 4, false)


# ---------------------------------------------------------------- volcano

## The volcano the disc wobbles round: dark rock with lighter streaks, glowing
## lava runs down the flanks, a lit crater with a rim, and a few green shrubs.
static func _volcano(kit: MeshKit) -> void:
	var rock: Color = U.matte("#5B4A5C")
	var rock2: Color = U.matte("#7A6676")
	var sides: PackedColorArray = PackedColorArray([rock, rock2, rock, rock, rock2, rock, rock2, rock])
	var prof: PackedVector2Array = PackedVector2Array()
	for k: int in CONE_Y.size():
		prof.append(Vector2(CONE_R[k], CONE_Y[k]))
	kit.lathe(Transform3D.IDENTITY, prof, 16, rock, true, 0.0, sides, 50.0)
	# Crater: a rim, the lava pool and a glowing core.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.4, 5.75), Vector2(1.2, 5.8), Vector2(1.0, 5.4)]), 16, U.matte("#8E7A8A"), true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.02, 5.42), Vector2(0.0, 5.48)]), 16, U.glow(U.ORANGE), false)
	U.ball(kit, Vector3(0.0, 5.55, 0.0), 0.65, U.glow(U.SUN), 8, 4, Vector3(1.0, 0.4, 1.0))
	# Lava streams down the flanks, glowing, each ending in a fat drop.
	var ang: Array[float] = [0.4, 1.7, 2.9, 4.1, 5.3]
	for i: int in ang.size():
		var a: float = ang[i]
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var lens: float = 1.7 + 0.6 * float(i % 3)
		var ys: Array[float] = [5.7, 5.7 - lens * 0.4, 5.7 - lens * 0.8, 5.7 - lens]
		var pts: Array[Vector3] = []
		for y: float in ys:
			pts.append(d * (_cone_r(y) + 0.06) + Vector3(0.0, y, 0.0))
		for k: int in 3:
			var side: Vector3 = Vector3(-d.z, 0.0, d.x) * 0.1 * float(k)
			U.tube(kit, pts[k] + side, pts[k + 1] - side, 0.24 - 0.04 * float(k), 0.2 - 0.04 * float(k), U.glow(U.ORANGE) if k % 2 == 0 else U.glow(U.RED), 6, true)
		U.ball(kit, pts[3] + d * 0.05, 0.3, U.glow(U.ORANGE), 6, 4, Vector3(1.0, 0.8, 1.0))
	# A few boulders and green shrubs at the foot.
	for b: int in 6:
		var ba: float = 0.6 + 1.05 * float(b)
		U.ball(kit, Vector3(cos(ba) * 3.2, 0.6, sin(ba) * 3.2), 0.45 + 0.12 * float(b % 3), rock2, 6, 3, Vector3(1.0, 0.8, 1.0))
	for s: int in 4:
		var sa: float = 0.2 + 1.6 * float(s)
		U.ball(kit, Vector3(cos(sa) * 3.0, 0.8, sin(sa) * 3.0), 0.34, U.gloss(C.EMERALD), 6, 4, Vector3(1.0, 0.7, 1.0))
		U.ball(kit, Vector3(cos(sa + 0.12) * 3.05, 1.0, sin(sa + 0.12) * 3.05), 0.12, U.gloss(U.PINK), 4, 3)


## The radius of the cone at height y.
static func _cone_r(y: float) -> float:
	for k: int in CONE_Y.size() - 1:
		if y <= CONE_Y[k + 1]:
			return lerpf(CONE_R[k], CONE_R[k + 1], clampf((y - CONE_Y[k]) / (CONE_Y[k + 1] - CONE_Y[k]), 0.0, 1.0))
	return CONE_R[CONE_R.size() - 1]


# ---------------------------------------------------------------- the hub

## The column, in the frame of the tilting hub (origin at the pivot). It
## sits inside the volcano, so it is only a plain steel core.
static func _column(kit: MeshKit) -> void:
	kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), 0.7, 0.7, 10, U.metal(U.GOLD), true, true)


# ---------------------------------------------------------------- disc

## The flower disc. Returns the seats in the disc's frame.
static func _disc(kit: MeshKit) -> Array[Transform3D]:
	var pink: Color = U.gloss(U.MAGENTA)
	var hot: Color = U.gloss(U.PINK)
	var orange: Color = U.gloss(U.ORANGE)
	var sun: Color = U.gloss(U.SUN)
	var gold: Color = U.metal(U.GOLD)
	var wood: Color = U.matte(C.BROWN)
	# Body: a shallow bowl, wood under, with the rim.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.0, -0.62), Vector2(1.5, -0.62), Vector2(1.9, -0.55), Vector2(3.6, -0.4), Vector2(5.5, -0.2), Vector2(DISC_R - 0.05, 0.05), Vector2(DISC_R, 0.3)]), 24, wood, true)
	# Top: twelve petals, pink and hot pink, with an orange band for the riders.
	U.sectors(kit, 0.4, 1.0, DISC_R - 0.2, pink, hot, 24)
	U.annulus(kit, 0.41, 4.35, 5.45, orange, 24)
	U.annulus(kit, 0.42, 4.35, 4.45, sun, 24)
	U.annulus(kit, 0.42, 5.35, 5.45, sun, 24)
	U.annulus(kit, 0.42, 1.0, 1.3, sun, 24)
	# The lei: a garland round the rim in pink, white, yellow and orange flowers.
	var lei: PackedColorArray = PackedColorArray([pink, U.gloss(U.WHITE), sun, orange, hot, U.gloss(U.WHITE)])
	kit.torus(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, 0.0)), DISC_R, 0.2, pink, 24, 6, lei)
	# Grab ring.
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, 0.0)), 4.0, 0.07, gold, 24, 5)
	for k: int in 8:
		var a: float = TAU * (float(k) + 0.5) / 8.0
		U.tube(kit, Vector3(cos(a) * 4.0, 0.4, sin(a) * 4.0), Vector3(cos(a) * 4.0, 1.1, sin(a) * 4.0), 0.06, 0.06, gold, 5, false)
	# Bulbs round the top edge and under the rim.
	var cols: Array[Color] = [U.glow(U.PINK), U.glow(U.SUN)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), DISC_R - 0.1, 28, 0.1, cols)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.4, 0.0)), DISC_R - 0.45, 28, 0.12, cols, 0.1)
	var seats: Array[Transform3D] = []
	for i: int in SEATS:
		var a2: float = TAU * float(i) / float(SEATS)
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var yaw: Basis = ContentUtil.yaw_forward(out)
		var at: Vector3 = out * SEAT_R + Vector3(0.0, 0.62, 0.0)
		U.seat(kit, Transform3D(yaw, at), U.gloss(U.SUN), gold, 0.58)
		_flower(kit, Transform3D(yaw, at), i)
		seats.append(Transform3D(yaw, at))
	return seats


# ---------------------------------------------------------------- flowers

## A big flower behind each rider: six petals round a sun yellow middle, fixed to
## the back of the seat. The seat frame faces forward (-Z); the flower stands
## behind it (+Z).
static func _flower(kit: MeshKit, xf: Transform3D, i: int) -> void:
	var cols: Array[Color] = [U.gloss(U.MAGENTA), U.gloss(U.ORANGE), U.gloss(U.WHITE), U.gloss(U.PINK)]
	var petal: Color = cols[i % 4]
	var heart: Color = U.gloss(U.SUN)
	var cp: Vector3 = Vector3(0.0, 0.95, 0.46)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0 + 0.3
		var pc: Vector3 = cp + Vector3(cos(a) * 0.42, sin(a) * 0.42, 0.0)
		var rot: Basis = Basis(Vector3(0.0, 0.0, 1.0), a)
		kit.sphere(xf * pc, 0.3, petal, 6, 3, true, Vector3(1.0, 0.7, 0.28), xf.basis * rot)
	kit.sphere(xf * cp, 0.24, heart, 8, 4, true, Vector3(1.0, 1.0, 0.55), xf.basis)
