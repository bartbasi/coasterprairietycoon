# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Black hole, 8 by 8 tiles, 26 m. A dark ball sits in a stone cup on a twisted
## pylon. A tilted glowing disc wobbles round it and carries three rings of
## benches, each ring turning faster than the one outside it, the middle one
## the other way: 10, 14 and 16 seats (40). Light bends over the ball in two
## arches, and a needle with a spinning star stands on top. Palette: violet,
## magenta, orange and sun for the hot disc, midnight blue and white.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const J: GDScript = preload("res://src/models/rides/new_util_j.gd")

const CY: float = 14.0
const BALL_R: float = 3.6
const TILT: float = 0.38
const DECK_R: float = 15.2
## Rings: inner radius, outer radius, bench radius, benches, spin speed, hot color, cool color.
const RINGS: Array[Dictionary] = [
	{"r0": 5.0, "r1": 7.6, "rp": 6.3, "n": 5, "spd": 0.95, "a": "#E8A000", "b": "#E0641A"},
	{"r0": 8.2, "r1": 11.0, "rp": 9.6, "n": 7, "spd": -0.62, "a": "#E0641A", "b": "#B82878"},
	{"r0": 11.7, "r1": 14.4, "rp": 13.05, "n": 8, "spd": 0.36, "a": "#B82878", "b": "#6A3CC8"},
]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_deck(kit)
	_pylon(kit)
	var night: Color = U.gloss("#0B0B26")
	kit.sphere(Vector3(0.0, CY, 0.0), BALL_R, night, 16, 10)
	# The needle and its star.
	U.tube(kit, Vector3(0.0, CY + BALL_R - 0.2, 0.0), Vector3(0.0, 24.6, 0.0), 0.3, 0.07, U.metal(U.WARM), 8, true)
	for y: float in [CY + 5.5, CY + 8.0]:
		U.tube(kit, Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.3, 0.0), 0.4, 0.4, U.metal(U.GOLD), 8, true)
	var star: MeshKit = MeshKit.new()
	U.star(star, Vector3.ZERO, 1.05, 0.42, 0.18, U.glow(U.SUN), 0.0, 5, 0.0)
	U.star(star, Vector3.ZERO, 1.05, 0.42, 0.18, U.glow(U.PINK), PI * 0.5, 5, 0.0)
	ContentUtil.add_part(result, star, Transform3D(Basis.IDENTITY, Vector3(0.0, 24.8, 0.0)), -1, "spin", Vector3.UP, 1.3, 0.0, 0.0)
	# The disc, tilted, wobbling a little.
	var disc: MeshKit = MeshKit.new()
	_disc(disc)
	J.paint(disc, U.gloss("#0B0B26"), U.gloss(U.VIOLET), U.metal(U.GOLD), U.matte("#1B1546"))
	var w: int = ContentUtil.add_part(result, disc, Transform3D(Basis(Vector3.RIGHT, TILT), Vector3(0.0, CY, 0.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.14, 0.15, 0.0)
	for i: int in RINGS.size():
		var ring: Dictionary = RINGS[i]
		var rk: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = _ring(rk, ring)
		var spd: float = float(ring["spd"])
		var part: int = ContentUtil.add_part(result, rk, Transform3D.IDENTITY, w, "spin", Vector3.UP, spd, 0.0, 0.0)
		for s: Transform3D in seats:
			ContentUtil.add_seat(result, part, s)
	result.lights = [Vector3(0.0, CY, 0.0), Vector3(0.0, 24.8, 0.0), Vector3(8.0, 1.6, 12.0), Vector3(-8.0, 1.6, -12.0)]
	J.floor_from(kit, 0, 0.0)
	J.paint(kit, U.gloss("#0B0B26"), U.gloss(U.VIOLET), U.metal(U.GOLD), U.matte("#1B1546"))
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- the ground

static func _deck(kit: MeshKit) -> void:
	var dark: Color = U.matte("#1B1546")
	var mid: Color = U.matte("#2B2070")
	var white: Color = U.gloss(U.WHITE)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(DECK_R, 0.0), Vector2(DECK_R, 0.3), Vector2(DECK_R - 0.3, 0.5)]), 24, white, true, 0.0, PackedColorArray(), 20.0)
	U.sectors(kit, 0.5, 0.0, DECK_R - 0.3, U.matte("#171238"), dark, 24)
	var cstart: int = kit.size()
	_crater(kit)
	J.floor_from(kit, cstart, 0.45)
	# A gold spiral of rings and a glowing lane, so the floor looks pulled in.
	U.annulus(kit, 0.51, 5.6, 5.8, U.metal(U.GOLD), 24)
	U.annulus(kit, 0.51, 9.0, 9.2, U.metal(U.GOLD), 24)
	U.annulus(kit, 0.51, 12.2, 12.4, U.glow(U.VIOLET), 24)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK), U.glow(U.SKY)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), DECK_R + 0.02, 40, 0.1, cols)
	# Stars sunk in the floor.
	for k: int in 26:
		var a: float = float(k) * 2.399963
		var r: float = 2.0 + 12.4 * sqrt(float(k) / 26.0)
		U.bulb(kit, Vector3(cos(a) * r, 0.55, sin(a) * r), 0.09, cols[k % 3])
	# Front steps, a booth and two lamps.
	U.stairs(kit, Vector3(0.0, 0.0, DECK_R + 0.5), 0.0, 2.2, 3, 0.17, 0.5, mid, white)
	U.booth(kit, Vector3(-5.5, 0.5, 11.8), 0.35, U.gloss(U.VIOLET), U.gloss(U.MAGENTA), white, U.glass(U.SKY), U.glow(U.SUN))
	for sx: float in [-2.2, 2.2]:
		U.lamp(kit, Vector3(sx, 0.5, DECK_R - 0.6), 2.6, U.metal(U.GOLD), U.glow(U.WARM))
	# Low standing stars on masts round the edge, so the edge sparkles at night.
	for k2: int in 6:
		var a2: float = PI * 0.25 + TAU * float(k2) / 6.0
		var base: Vector3 = Vector3(cos(a2) * 14.6, 0.5, sin(a2) * 14.6)
		U.tube(kit, base, base + Vector3(0.0, 3.2 + 0.7 * float(k2 % 3), 0.0), 0.07, 0.05, U.metal(U.WARM), 5, false)
		U.star(kit, base + Vector3(0.0, 3.5 + 0.7 * float(k2 % 3), 0.0), 0.5, 0.22, 0.1, cols[k2 % 3], a2, 5, 0.0)


## Cracked stone with glowing seams, a two step plinth and a ring of space rocks
## with crystals, so the ride stands in a crater and not on a plate.
static func _crater(kit: MeshKit) -> void:
	var stone: Color = U.matte("#3A3270")
	var stone_hi: Color = U.matte("#574BA0")
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(0.0, 1.0), Vector2(4.6, 1.0), Vector2(4.8, 0.5), Vector2(5.0, 0.0)]), 16, stone, false, 0.0, PackedColorArray([stone_hi, stone]))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.0)), PackedVector2Array([Vector2(0.0, 0.9), Vector2(3.4, 0.9), Vector2(3.6, 0.0)]), 14, stone_hi, false)
	U.annulus(kit, 1.51, 4.4, 4.6, U.glow(U.MAGENTA), 24)
	# Glowing seams run out from the plinth.
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0 + 0.13
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		if d.z > 0.7 and absf(d.x) < 0.5:
			continue
		var kink: Vector3 = Vector3(-d.z, 0.0, d.x) * (0.5 if k % 2 == 0 else -0.5)
		U.tube(kit, d * 5.0 + Vector3(0.0, 0.55, 0.0), d * 8.6 + kink + Vector3(0.0, 0.55, 0.0), 0.09, 0.07, U.glow(U.PINK if k % 2 == 0 else U.SKY), 4, false)
		U.tube(kit, d * 8.6 + kink + Vector3(0.0, 0.55, 0.0), d * 12.0 + Vector3(0.0, 0.55, 0.0), 0.07, 0.04, U.glow(U.ORANGE), 4, false)
	# Space rocks and crystals round the rim, with a gap at the steps.
	for k2: int in 9:
		var a2: float = TAU * float(k2) / 9.0 + 0.4
		var c: Vector3 = Vector3(cos(a2) * 12.9, 0.5, sin(a2) * 12.9)
		if c.z > 8.0 and absf(c.x) < 5.0:
			continue
		J.rock(kit, c + Vector3(0.0, 0.9, 0.0), Vector3(1.4, 1.2 + 0.3 * float(k2 % 3), 1.3), stone if k2 % 2 == 0 else stone_hi, 40 + k2)
		for j: int in 2:
			var b: Vector3 = c + Vector3(0.5 * float(j) - 0.25, 1.6, 0.3)
			kit.cylinder(b, b + Vector3(0.2 * float(j), 1.8 + 0.5 * float(k2 % 2), 0.0), 0.3, 0.0, 5, U.glow(U.PINK if j == 0 else U.SKY), false)


static func _pylon(kit: MeshKit) -> void:
	var violet: Color = U.gloss(U.VIOLET)
	var magenta: Color = U.gloss(U.MAGENTA)
	var gold: Color = U.metal(U.GOLD)
	# A twisted column that looks wrung out like a cloth.
	U.spiral_column(kit, 2.4, 10.2, 2.5, 1.0, violet, magenta, 10, 1.1, 0.35)
	for y: float in [2.6, 5.4, 8.0]:
		var r: float = lerpf(2.5, 1.0, (y - 0.5) / 9.7) + 0.14
		U.tube(kit, Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.3, 0.0), r, r, gold, 10, true)
	# The stone cup that holds the ball.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.0, 10.0), Vector2(1.5, 10.5), Vector2(2.3, 11.1), Vector2(2.75, 11.7), Vector2(2.5, 11.8), Vector2(2.1, 11.2), Vector2(1.2, 10.5)]), 12, gold, true)


# ---------------------------------------------------------------- the disc

static func _slab(kit: MeshKit, r0: float, r1: float, y0: float, y1: float, sides: int, ca: Color, cb: Color) -> void:
	var prof: PackedVector2Array = PackedVector2Array([Vector2(r1, y1), Vector2(r0, y1), Vector2(r0, y0), Vector2(r1, y0), Vector2(r1, y1)])
	kit.lathe(Transform3D.IDENTITY, prof, sides, ca, false, 0.0, PackedColorArray([ca, cb]))


## What does not turn: the dark gaps between the rings, the glowing photon
## ring round the ball and the two arches of bent light.
static func _disc(kit: MeshKit) -> void:
	var dark: Color = U.gloss("#0B0B26")
	var violet: Color = U.gloss("#241A66")
	var gold: Color = U.metal(U.GOLD)
	# The dark dish under everything.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(14.5, 0.05), Vector2(14.6, -0.25), Vector2(13.0, -0.7), Vector2(8.0, -0.6), Vector2(4.4, -0.35), Vector2(4.4, 0.0)]), 24, dark, true, 0.0, PackedColorArray([dark, violet]), 40.0)
	# Photon ring, two flat bands of white fire.
	U.annulus(kit, 0.06, 3.9, 4.7, U.glow(U.WHITE), 24)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), 4.3, 0.14, U.glow(U.SKY), 24, 4)
	# Gaps between the rings: a swirl of two glow colors.
	U.sectors(kit, 0.07, 7.6, 8.2, U.glow(U.ORANGE), U.glow(U.SUN), 24)
	U.sectors(kit, 0.07, 11.0, 11.7, U.glow(U.MAGENTA), U.glow(U.ORANGE), 24)
	U.sectors(kit, 0.07, 14.0, 14.5, U.glow(U.VIOLET), U.glow(U.MAGENTA), 24)
	# Gold edge and bulbs.
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 14.5, 0.12, gold, 24, 4)
	var cols: Array[Color] = [U.glow(U.WHITE), U.glow(U.SKY)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), 14.4, 36, 0.1, cols)
	# Two arches of bent light over the ball, in planes at 45 and 135 degrees.
	for k: int in 2:
		var az: float = PI * 0.25 + PI * 0.5 * float(k)
		var dir: Vector3 = Vector3(cos(az), 0.0, sin(az))
		var prev: Vector3 = dir * 4.75
		for i: int in range(1, 13):
			var a: float = PI * float(i) / 12.0
			var p: Vector3 = dir * (4.75 * cos(a)) + Vector3(0.0, 4.75 * sin(a), 0.0)
			if i < 12:
				U.tube(kit, prev, p, 0.09, 0.09, U.glow(U.WHITE) if k == 0 else U.glow(U.SKY), 4, false)
			else:
				U.tube(kit, prev, Vector3(-dir.x * 4.75, 0.0, -dir.z * 4.75), 0.09, 0.09, U.glow(U.WHITE) if k == 0 else U.glow(U.SKY), 4, false)
			prev = p
		for t: float in [0.3, 0.5, 0.7]:
			var ab: float = PI * t
			U.bulb(kit, dir * (4.75 * cos(ab)) + Vector3(0.0, 4.75 * sin(ab), 0.0), 0.2, U.glow(U.WHITE))


## One turning ring: a slab of glowing sectors with benches on it. Seats are
## in the ring's space (turning about Y) and face the way the ring moves.
static func _ring(kit: MeshKit, ring: Dictionary) -> Array[Transform3D]:
	var r0: float = float(ring["r0"])
	var r1: float = float(ring["r1"])
	var rp: float = float(ring["rp"])
	var n: int = int(ring["n"])
	var way: float = signf(float(ring["spd"]))
	var ca: Color = U.glow(str(ring["a"]))
	var cb: Color = U.glow(str(ring["b"]))
	var sides: int = n * 3
	_slab(kit, r0, r1, -0.25, 0.1, sides, ca, cb)
	var gold: Color = U.metal(U.GOLD)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), r1 - 0.08, 0.08, gold, sides * 2, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), r0 + 0.08, 0.08, gold, sides * 2, 4)
	var seats: Array[Transform3D] = []
	var shell: Color = U.gloss("#161648")
	var cush: Color = U.matte(U.WHITE)
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		var p: Vector3 = Vector3(cos(a) * rp, 0.0, sin(a) * rp)
		var dir: Vector3 = Vector3(p.z, 0.0, -p.x).normalized() * way
		var yaw: Basis = ContentUtil.yaw_forward(dir)
		var frame: Transform3D = Transform3D(yaw, p + Vector3(0.0, 0.95, 0.0))
		var got: Array[Transform3D] = J.bench(kit, frame, shell, cush, gold, 2)
		seats.append_array(got)
		# A foot to the slab and a bright nose lamp.
		U.tube(kit, p + Vector3(0.0, 0.1, 0.0), p + Vector3(0.0, 0.62, 0.0), 0.3, 0.4, gold, 8, false)
		U.bulb(kit, frame * Vector3(0.0, -0.3, -0.62), 0.12, ca)
		# A small fin behind the seat, in the ring's second color.
		var back: Vector3 = frame * Vector3(0.0, 0.5, 0.55)
		kit.tri_flat(back + frame.basis * Vector3(0.0, 0.5, 0.0), back + frame.basis * Vector3(0.0, -0.3, 0.0), back + frame.basis * Vector3(0.0, -0.3, 0.9), cb, frame.basis * Vector3(1.0, 0.0, 0.0))
		kit.tri_flat(back + frame.basis * Vector3(0.0, 0.5, 0.0), back + frame.basis * Vector3(0.0, -0.3, 0.0), back + frame.basis * Vector3(0.0, -0.3, 0.9), cb, frame.basis * Vector3(-1.0, 0.0, 0.0))
	return seats
