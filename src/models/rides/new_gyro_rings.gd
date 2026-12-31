# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Gyro Rings, 3 by 3 tiles, 11 m. An armillary sphere: three nested golden
## rings, each turning about its own axis, with eight riders on a disc in the
## middle around a glowing crystal. The outer ring turns about X on two
## pylons, the middle about Y, the inner about Z, so every ring stays on its
## own sphere and none can touch another. Gold, navy, violet and sky blue with
## magenta seats.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_f.gd")

const HUB: float = 6.45
const R1: float = 5.05
const R2: float = 4.0
const R3: float = 3.0
const DISC_R: float = 2.3


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var gold: Color = U.metal(U.GOLD)
	var sun: Color = U.metal(U.SUN)
	var copper: Color = U.metal(U.ORANGE)
	var navy: Color = U.gloss(U.NAVY)
	var violet: Color = U.gloss(U.VIOLET)
	var sky: Color = U.gloss(U.SKY)
	var magenta: Color = U.gloss(U.MAGENTA)
	var white: Color = U.gloss(U.WHITE)
	var steel: Color = U.metal(U.WARM)
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.SKY)]
	var deck: float = _terrace(kit, gold, sun, sky, navy, white, steel, violet, bulbs)
	_base(kit, deck, gold, sun, sky, magenta, white, steel, navy, violet, bulbs)
	_pylons(kit, deck, violet, white, gold, sun, sky, magenta, bulbs)
	# A compass star on the deck turns slowly under the rings.
	var star: MeshKit = MeshKit.new()
	star.extrude(U.star_outline(3.3, 1.2, 8), 0.0, 0.05, gold)
	star.extrude(U.star_outline(2.0, 0.8, 8), 0.05, 0.09, sky, Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3.ZERO))
	ContentUtil.add_part(result, star, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 0.22, 0.0)), -1, "spin", Vector3.UP, 0.35, 0.0, 0.0)
	# The outer ring turns about X.
	var outer: MeshKit = MeshKit.new()
	_outer(outer, gold, sun, navy, sky, bulbs, steel)
	var o_i: int = ContentUtil.add_part(result, outer, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB, 0.0)), -1, "spin", Vector3.RIGHT, 0.45, 0.0, 0.0)
	var middle: MeshKit = MeshKit.new()
	_middle(middle, copper, sun, navy, magenta, bulbs, steel)
	var m_i: int = ContentUtil.add_part(result, middle, Transform3D.IDENTITY, o_i, "spin", Vector3.UP, -0.7, 0.0, 0.0)
	var inner: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = _inner(inner, sun, gold, navy, sky, magenta, white, steel, bulbs)
	var i_i: int = ContentUtil.add_part(result, inner, Transform3D.IDENTITY, m_i, "spin", Vector3.BACK, 1.0, 0.0, 0.0)
	for xf: Transform3D in seats:
		ContentUtil.add_seat(result, i_i, xf)
	result.lights = [Vector3(0.0, HUB + 0.9, 0.0), Vector3(0.0, 1.3, 4.6)]
	var own: Array[Color] = [gold, copper, violet, navy]
	N.paint(kit, own)
	N.paint(outer, own)
	N.paint(middle, own)
	N.paint(inner, own)
	N.paint(star, own)
	return ContentUtil.finish(result, kit)


# The outer ring in the XY plane, with the two axles along X and the pins that
# carry the middle ring at its top and bottom.
static func _outer(kit: MeshKit, gold: Color, sun: Color, navy: Color, sky: Color, bulbs: Array[Color], steel: Color) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	N.band(kit, xf, R1, 1.0, 0.55, gold, 36)
	N.band(kit, xf, R1 + 0.2, 0.55, 0.16, U.glow(U.SUN), 36)
	for s: float in [-1.0, 1.0]:
		N.band(kit, Transform3D(xf.basis, Vector3(0.0, 0.0, s * 1.0)), R1, 0.06, 0.62, navy, 36)
	N.studs(kit, xf, R1 + 0.32, 16, 0.18, bulbs)
	# Axles to the pylons.
	for s2: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(s2 * (R1 - 0.3), 0.0, 0.0), Vector3(s2 * 5.2, 0.0, 0.0), 0.34, 0.34, steel, 12, true)
		U.tube(kit, Vector3(s2 * (R1 + 0.2), 0.0, 0.0), Vector3(s2 * (R1 + 0.5), 0.0, 0.0), 0.5, 0.5, gold, 14, true)
		# Pins for the middle ring, up and down.
		U.tube(kit, Vector3(0.0, s2 * (R2 - 0.3), 0.0), Vector3(0.0, s2 * (R1 - 0.1), 0.0), 0.3, 0.3, steel, 10, true)
		U.tube(kit, Vector3(0.0, s2 * (R1 - 0.45), 0.0), Vector3(0.0, s2 * (R1 + 0.1), 0.0), 0.5, 0.5, gold, 12, true)
		U.ball(kit, Vector3(0.0, s2 * (R2 + 0.02), 0.0), 0.26, sky, 8, 5)


# The middle ring in the YZ plane, with pins along Z for the inner ring.
static func _middle(kit: MeshKit, copper: Color, sun: Color, navy: Color, magenta: Color, bulbs: Array[Color], steel: Color) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO)
	N.band(kit, xf, R2, 0.85, 0.5, magenta, 32)
	N.band(kit, xf, R2 + 0.18, 0.45, 0.16, U.glow(U.MAGENTA), 32)
	for s: float in [-1.0, 1.0]:
		N.band(kit, Transform3D(xf.basis, Vector3(s * 0.85, 0.0, 0.0)), R2, 0.06, 0.56, navy, 32)
	N.studs(kit, xf, R2 + 0.28, 12, 0.16, bulbs, 0.2)
	for s2: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(0.0, 0.0, s2 * (R3 - 0.3)), Vector3(0.0, 0.0, s2 * (R2 - 0.1)), 0.28, 0.28, steel, 10, true)
		U.tube(kit, Vector3(0.0, 0.0, s2 * (R2 - 0.4)), Vector3(0.0, 0.0, s2 * (R2 + 0.2)), 0.46, 0.46, copper, 12, true)
		U.ball(kit, Vector3(0.0, 0.0, s2 * (R3 + 0.05)), 0.24, magenta, 8, 5)


# The inner ring in the XZ plane, and the disc with the seats and a crystal.
static func _inner(kit: MeshKit, sun: Color, gold: Color, navy: Color, sky: Color, magenta: Color, white: Color, steel: Color, bulbs: Array[Color]) -> Array[Transform3D]:
	N.band(kit, Transform3D.IDENTITY, R3, 0.7, 0.45, sky, 28)
	N.band(kit, Transform3D.IDENTITY, R3 + 0.16, 0.4, 0.14, U.glow(U.SKY), 28)
	for s: float in [-1.0, 1.0]:
		N.band(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, s * 0.7, 0.0)), R3, 0.05, 0.5, navy, 28)
	N.studs(kit, Transform3D.IDENTITY, R3 + 0.25, 10, 0.15, bulbs, 0.1)
	# The disc: a navy floor with a gold edge, four spokes to the ring.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.3), Vector2(DISC_R - 0.1, -0.3), Vector2(DISC_R, -0.15), Vector2(DISC_R, 0.0), Vector2(0.0, 0.0)]), 24, navy, true, 0.0, PackedColorArray(), 40.0)
	U.sectors(kit, 0.01, 0.55, DISC_R - 0.1, sky, U.tone(sky, 0.5), 16)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.08, 0.0)), DISC_R, 0.1, gold, 24, 5)
	for k: int in 4:
		var a: float = PI * 0.25 + PI * 0.5 * float(k)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		U.tube(kit, d * (DISC_R - 0.1) + Vector3(0.0, -0.1, 0.0), d * (R3 - 0.1) + Vector3(0.0, -0.1, 0.0), 0.12, 0.12, steel, 6, true)
	# The crystal in the middle.
	U.ball(kit, Vector3(0.0, 0.0, 0.0), 0.46, U.glow(U.SKY), 10, 6)
	U.ball(kit, Vector3(0.0, 0.0, 0.0), 0.62, U.glass(U.SKY), 10, 6)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 0.64, 0.05, gold, 14, 4)
	var out: Array[Transform3D] = []
	for i: int in 8:
		var ang: float = TAU * float(i) / 8.0
		var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var xf: Transform3D = N.seat_at(dir * 1.5 + Vector3(0.0, 0.62, 0.0), dir)
		N.stool(kit, xf, magenta if i % 2 == 0 else white, steel, steel, 0.62, 0.5)
		out.append(xf)
	return out


# Pylons, finials, the entrance sign and a little armillary sculpture.
static func _pylons(kit: MeshKit, deck: float, violet: Color, white: Color, gold: Color, sun: Color, sky: Color, magenta: Color, bulbs: Array[Color]) -> void:
	for sx: float in [-1.0, 1.0]:
		var top: Vector3 = Vector3(sx * 6.0, HUB, 0.0)
		for sz: float in [-1.0, 1.0]:
			var foot: Vector3 = Vector3(sx * 4.5, deck, sz * 2.4)
			U.tube(kit, foot, top, 0.36, 0.28, violet, 10, true)
			U.tube(kit, foot.lerp(top, 0.24), foot.lerp(top, 0.3), 0.36, 0.35, white, 10, true)
			for q: int in 6:
				U.bulb(kit, foot.lerp(top, 0.12 + 0.12 * float(q)) + Vector3(sx * 0.3, 0.0, 0.0), 0.09, bulbs[q % 2])
			U.ball(kit, foot + Vector3(0.0, 0.1, 0.0), 0.6, white, 10, 5, Vector3(1.0, 0.5, 1.0))
		U.tube(kit, Vector3(sx * 5.2, deck + 2.4, -1.7), Vector3(sx * 5.2, deck + 2.4, 1.7), 0.14, 0.14, gold, 8, true)
		kit.block(Vector3(sx * 5.6 - 0.45, HUB - 0.7, -0.6), Vector3(sx * 5.6 + 0.45, HUB + 0.7, 0.6), magenta, 0.12, 1)
		U.tube(kit, Vector3(sx * 5.1, HUB, 0.0), Vector3(sx * 5.6, HUB, 0.0), 0.5, 0.5, gold, 12, true)
		U.dome(kit, Vector3(sx * 6.0, HUB, 0.0), 0.45, sun, 12, 5)


static func _base(kit: MeshKit, deck: float, gold: Color, sun: Color, sky: Color, magenta: Color, white: Color, steel: Color, navy: Color, violet: Color, bulbs: Array[Color]) -> void:
	# The sign.
	U.sign_board(kit, Vector3(3.1, deck, 4.5), -0.4, 3.0, 0.8, U.matte(U.NAVY), gold, bulbs[0], steel)
	U.star(kit, Vector3(3.1 - sin(0.4) * 0.12, deck + 1.47, 4.5 + cos(0.4) * 0.12), 0.38, 0.17, 0.08, U.glow(U.SUN), -0.4, 8)


# The ground is an observatory terrace: two octagonal stone tiers, a star map
# inlaid in the floor, a low balustrade with a gap at the front, a brass globe
# on a plinth and a telescope on a tripod. Returns the floor height.
static func _terrace(kit: MeshKit, gold: Color, sun: Color, sky: Color, navy: Color, white: Color, steel: Color, violet: Color, bulbs: Array[Color]) -> float:
	var oct: Basis = Basis(Vector3.UP, PI / 8.0)
	kit.lathe(Transform3D(oct, Vector3.ZERO), PackedVector2Array([Vector2(0.0, 0.0), Vector2(6.0, 0.0), Vector2(5.9, 0.3), Vector2(0.0, 0.3)]), 8, U.tone(violet, -0.25), false)
	kit.lathe(Transform3D(oct, Vector3.ZERO), PackedVector2Array([Vector2(0.0, 0.3), Vector2(5.5, 0.3), Vector2(5.4, 0.55), Vector2(0.0, 0.55)]), 8, navy, false)
	# Inlaid star map: a gold ring, a star, and small stars as dots of light.
	U.annulus(kit, 0.56, 4.9, 5.1, gold, 32)
	U.annulus(kit, 0.56, 3.9, 4.0, sky, 32)
	kit.extrude(U.star_outline(4.4, 1.7, 8), 0.55, 0.58, U.tone(sky, -0.2))
	kit.extrude(U.star_outline(2.2, 0.9, 8), 0.58, 0.6, gold, Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3.ZERO))
	for i: int in 14:
		var a: float = TAU * float(i) / 14.0 + 0.2
		var rr: float = 4.4 + 0.2 * sin(float(i) * 2.0)
		U.bulb(kit, Vector3(cos(a) * rr, 0.6, sin(a) * rr), 0.09, bulbs[i % 2])
	# The brass globe on a plinth, with a ring.
	var gp: Vector3 = Vector3(-3.9, 0.55, 3.7)
	kit.lathe(Transform3D(Basis.IDENTITY, gp), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.6, 0.0), Vector2(0.5, 0.3), Vector2(0.28, 0.9), Vector2(0.0, 0.9)]), 10, violet, true)
	var gc: Vector3 = gp + Vector3(0.0, 1.75, 0.0)
	U.ball(kit, gc, 0.85, U.metal(U.GOLD), 14, 9)
	U.ball(kit, gc + Vector3(0.3, 0.4, 0.55), 0.3, U.gloss(U.MINT), 6, 4, Vector3(1.0, 0.6, 0.4))
	U.torus(kit, Transform3D(Basis(Vector3.BACK, 0.45), gc), 1.05, 0.06, sun, 20, 4)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.45), gc), 1.05, 0.06, white, 20, 4)
	U.ball(kit, gc + Vector3(0.0, 1.1, 0.0), 0.12, U.glow(U.SKY), 6, 4)
	U.bulb_row(kit, Vector3(-1.3, 0.2, 6.02), Vector3(1.3, 0.2, 6.02), 5, 0.08, bulbs)
	return 0.55
