# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Snow Sleds, 5 by 5 tiles. Six bright sleds ride a snowy ring that turns one
## way and then back, round a three peaked alp with a tiny chalet that smokes,
## pines and a lantern on the top. The ring runs through a tunnel of ice. Each
## sled bounces over the bumps and holds four riders. A penguin waddles by the
## steps and a snowman watches. Colors: red, teal, sun, magenta, sky and orange
## sleds on white snow, ice blue and dark pine.
## Seat order: sled 1 to 6, four seats each, front row first.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_b.gd")

const SLEDS: int = 6
const FIELD_R: float = 9.9
const RING_IN: float = 5.2
const RING_OUT: float = 8.4
const RING_MID: float = 6.8
const RING_TOP: float = 0.5
const TUNNEL_A: float = 5.5
const SLED_COLORS: Array[String] = [U.RED, U.TEAL, U.SUN, U.MAGENTA, U.SKY, U.ORANGE]
const SNOW: String = "#F4F8FF"
const SNOW_SHADE: String = "#D6E6FF"
const ICE: String = "#9FDDFF"
const PINE: String = "#1E8C73"


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var lights: Array[Vector3] = []
	var base: MeshKit = MeshKit.new()
	_field(base, lights)
	_alp(base, lights)
	_tunnel(base, lights)
	var ring: MeshKit = MeshKit.new()
	_ring(ring)
	var ring_i: int = ContentUtil.add_part(result, ring, Transform3D.IDENTITY, -1, "swing", Vector3.UP, 0.035, TAU * 0.78, 0.0)
	for i: int in SLEDS:
		var a: float = TAU * float(i) / float(SLEDS) + 0.2
		var sk: MeshKit = MeshKit.new()
		_sled(sk, i)
		var dir: Vector3 = Vector3(sin(a), 0.0, -cos(a))
		var piv: Transform3D = Transform3D(N.facing(dir), Vector3(cos(a) * RING_MID, RING_TOP + 0.25, sin(a) * RING_MID))
		var part: int = ContentUtil.add_part(result, sk, piv, ring_i, "bob", Vector3.UP, 0.55 + 0.04 * float(i % 3), 0.22, 0.31 * float(i))
		for s: int in 4:
			ContentUtil.add_seat(result, part, _seat_xf(s))
	# Smoke from the chalet chimney and a waddling penguin.
	var smoke: MeshKit = MeshKit.new()
	for k: int in 4:
		U.ball(smoke, Vector3(0.18 * sin(float(k) * 2.2), 0.45 * float(k), 0.0), 0.2 + 0.08 * float(k), U.matte("#FFFFFF"), 7, 4)
	ContentUtil.add_part(result, smoke, Transform3D(Basis.IDENTITY, Vector3(-1.45, 4.3, 3.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.4, 0.3, 0.0)
	var peng: MeshKit = MeshKit.new()
	_penguin(peng)
	ContentUtil.add_part(result, peng, Transform3D(Basis(Vector3.UP, 0.5), Vector3(4.2, 0.4, 7.9)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.9, 0.22, 0.0)
	result.lights = N.four(lights)
	N.paint(base, _slots())
	N.idle_all(result, 0.4)
	return ContentUtil.finish(result, base)


static func _slots() -> Array[Color]:
	return [U.gloss(U.RED), U.matte("#B07A45"), U.gloss(U.SKY), U.matte(SNOW)]


static func _seat_xf(s: int) -> Transform3D:
	var row: int = s / 2
	var col: int = s % 2
	var z: float = -0.45 if row == 0 else 0.7
	return Transform3D(Basis.IDENTITY, Vector3((float(col) - 0.5) * 0.62, 0.58 + 0.08 * float(row), z) * 1.25)


# The field: a snow disc, a rim of ice blocks with a gap at the front, steps.
static func _field(kit: MeshKit, lights: Array[Vector3]) -> void:
	var snow: Color = U.matte(SNOW)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(FIELD_R, 0.0), Vector2(FIELD_R, 0.3), Vector2(FIELD_R - 0.2, 0.42), Vector2(0.0, 0.42)])
	kit.lathe(Transform3D.IDENTITY, prof, 24, snow, true, 0.0, PackedColorArray(), 40.0)
	U.sectors(kit, 0.43, 0.0, FIELD_R - 0.3, U.matte(SNOW), U.matte(SNOW_SHADE), 24)
	# Ice blocks along the rim, each a little different.
	var cols: Array[Color] = [U.glass(ICE), U.glass("#C8EEFF")]
	for k: int in 30:
		var a: float = TAU * float(k) / 30.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.3:
			continue
		var p: Vector3 = Vector3(cos(a) * (FIELD_R - 0.35), 0.55 + 0.1 * float(k % 3), sin(a) * (FIELD_R - 0.35))
		kit.box(Transform3D(Basis(Vector3.UP, -a), p), Vector3(0.3, 0.3 + 0.1 * float(k % 3), 0.5), cols[k % 2], 0.06)
		if k % 3 == 0:
			U.ball(kit, p + Vector3(0.0, 0.45, 0.0), 0.1, U.glow(U.SKY), 5, 3)
	U.stairs(kit, Vector3(0.0, 0.0, FIELD_R + 0.7), 0.0, 2.4, 2, 0.2, 0.6, U.matte(SNOW_SHADE), U.glass(ICE))
	# Candy lamps by the steps.
	for sx: float in [-1.0, 1.0]:
		var top: Vector3 = N.lantern(kit, Vector3(sx * 2.0, 0.0, FIELD_R + 0.3), 1.9, U.metal(U.RED), U.glow(U.SUN), 0.26)
		lights.append(top)
	# Pines: three cones with snow on top, a few in the outer field.
	var pines: Array[Vector3] = [Vector3(-7.2, 0.4, -3.0), Vector3(-6.0, 0.4, -6.1), Vector3(-3.0, 0.4, -8.0), Vector3(7.0, 0.4, -2.8), Vector3(3.5, 0.4, -8.4), Vector3(-8.2, 0.4, 2.0), Vector3(8.4, 0.4, 3.0)]
	for k2: int in pines.size():
		_pine(kit, pines[k2], 2.8 + 0.4 * float(k2 % 3))
	# The snowman by the steps, in a scarf.
	var sm: Vector3 = Vector3(-6.2, 0.4, 6.4)
	U.ball(kit, sm + Vector3(0.0, 0.55, 0.0), 0.6, snow, 9, 5)
	U.ball(kit, sm + Vector3(0.0, 1.35, 0.0), 0.43, snow, 9, 5)
	U.ball(kit, sm + Vector3(0.0, 1.95, 0.0), 0.32, snow, 9, 5)
	U.torus(kit, Transform3D(Basis.IDENTITY, sm + Vector3(0.0, 1.72, 0.0)), 0.34, 0.09, U.gloss(U.RED), 8, 4)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.1), sm + Vector3(0.18, 1.55, 0.3)), Vector3(0.07, 0.25, 0.04), U.gloss(U.RED), 0.0)
	kit.cylinder(sm + Vector3(0.0, 1.95, 0.3), sm + Vector3(0.0, 1.9, 0.75), 0.06, 0.01, 4, U.matte(U.ORANGE), false, false)
	for s: float in [-1.0, 1.0]:
		U.ball(kit, sm + Vector3(s * 0.13, 2.05, 0.28), 0.04, U.matte(U.NAVY), 4, 2)
		kit.cylinder(sm + Vector3(s * 0.5, 1.4, 0.0), sm + Vector3(s * 1.0, 1.75, 0.0), 0.03, 0.02, 4, U.matte("#7A4A22"), false, false)
	kit.cylinder(sm + Vector3(0.0, 2.2, 0.0), sm + Vector3(0.0, 2.55, 0.0), 0.22, 0.22, 8, U.matte(U.NAVY), true, false)
	kit.cylinder(sm + Vector3(0.0, 2.2, 0.0), sm + Vector3(0.0, 2.24, 0.0), 0.36, 0.36, 8, U.matte(U.NAVY), true, false)
	N.paint(kit, _slots())


static func _pine(kit: MeshKit, p: Vector3, h: float) -> void:
	var green: Color = U.matte(PINE)
	kit.cylinder(p, p + Vector3(0.0, 0.7, 0.0), 0.16, 0.14, 5, U.matte("#7A4A22"), false, false)
	for k: int in 3:
		var y: float = 0.5 + h * 0.26 * float(k)
		var r: float = 1.15 - 0.3 * float(k)
		kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, y, 0.0)), PackedVector2Array([Vector2(r, 0.0), Vector2(r * 0.55, h * 0.18), Vector2(0.0, h * 0.5)]), 7, green, false, 0.0, PackedColorArray([green, U.tone(green, 0.12)]))
		kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, y + h * 0.2, 0.0)), PackedVector2Array([Vector2(r * 0.42, 0.0), Vector2(0.0, h * 0.3)]), 7, U.matte(SNOW), false)


# The alp: rock below, snow above, three peaks, a lit star on the top, the chalet.
static func _alp(kit: MeshKit, lights: Array[Vector3]) -> void:
	var rock: Color = U.matte("#7A72B8")
	var rock2: Color = U.matte("#6A62A6")
	var snow: PackedColorArray = PackedColorArray([U.matte(SNOW), U.matte(SNOW_SHADE), U.matte(SNOW), U.matte("#E8F1FF")])
	var rocks: PackedColorArray = PackedColorArray([rock, rock2, rock, U.tone(rock, 0.1)])
	# Main peak: rock to 3.4 m, snow above.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.5, 0.3), Vector2(3.9, 1.4), Vector2(3.0, 3.1), Vector2(2.7, 3.6)]), 8, rock, false, 0.0, rocks)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.75, 3.5), Vector2(2.1, 5.0), Vector2(1.2, 6.6), Vector2(0.55, 7.6), Vector2(0.0, 8.0)]), 8, U.matte(SNOW), false, 0.0, snow)
	for k: int in 4:
		var a: float = float(k) * PI * 0.5 + 0.4
		U.ball(kit, Vector3(cos(a) * 2.5, 3.5, sin(a) * 2.5), 0.45, U.matte(SNOW), 6, 3, Vector3(1.2, 0.7, 1.2))
	# Two lesser peaks.
	for pk: Vector3 in [Vector3(-2.9, 0.0, -2.5), Vector3(3.0, 0.0, -1.8)]:
		var hh: float = 5.2 if pk.x < 0.0 else 4.3
		kit.lathe(Transform3D(Basis.IDENTITY, pk), PackedVector2Array([Vector2(2.4, 0.3), Vector2(1.9, hh * 0.35), Vector2(1.45, hh * 0.52)]), 7, rock, false, 0.0, rocks)
		kit.lathe(Transform3D(Basis.IDENTITY, pk), PackedVector2Array([Vector2(1.5, hh * 0.5), Vector2(0.9, hh * 0.78), Vector2(0.0, hh)]), 7, U.matte(SNOW), false, 0.0, snow)
	# The star on the summit.
	kit.cylinder(Vector3(0.0, 7.9, 0.0), Vector3(0.0, 8.5, 0.0), 0.05, 0.04, 4, U.metal(U.GOLD), false, false)
	U.star(kit, Vector3(0.0, 8.9, 0.0), 0.5, 0.2, 0.08, U.glow(U.SUN), 0.0)
	U.star(kit, Vector3(0.0, 8.9, 0.0), 0.5, 0.2, 0.08, U.glow(U.SUN), PI * 0.5)
	lights.append(Vector3(0.0, 8.9, 0.0))
	# The chalet on a terrace at the front left.
	var c: Vector3 = Vector3(-2.15, 1.4, 3.0)
	kit.block(c + Vector3(-1.6, -0.2, -1.2), c + Vector3(1.6, 0.1, 1.2), U.matte(SNOW_SHADE), 0.05, 1)
	var logs: PackedColorArray = PackedColorArray([U.matte("#C58B4A"), U.matte("#A8713A")])
	for k2: int in 4:
		kit.box(Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.3 + 0.38 * float(k2), 0.0)), Vector3(1.15, 0.2, 0.9), logs[k2 % 2], 0.06)
	kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), 0.6), c + Vector3(-0.5, 2.15, 0.0)), Vector3(0.75, 0.07, 1.1), U.matte(U.RED), 0.0)
	kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -0.6), c + Vector3(0.5, 2.15, 0.0)), Vector3(0.75, 0.07, 1.1), U.matte(U.RED), 0.0)
	kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), 0.6), c + Vector3(-0.5, 2.23, 0.0)), Vector3(0.7, 0.05, 1.12), U.matte(SNOW), 0.0)
	kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -0.6), c + Vector3(0.5, 2.23, 0.0)), Vector3(0.7, 0.05, 1.12), U.matte(SNOW), 0.0)
	kit.tri_flat(c + Vector3(-1.2, 1.85, 0.95), c + Vector3(1.2, 1.85, 0.95), c + Vector3(0.0, 2.65, 0.95), logs[0], Vector3.BACK)
	kit.tri_flat(c + Vector3(-1.2, 1.85, -0.95), c + Vector3(1.2, 1.85, -0.95), c + Vector3(0.0, 2.65, -0.95), logs[0], Vector3.FORWARD)
	kit.box(Transform3D(Basis.IDENTITY, c + Vector3(0.7, 2.7, -0.2)), Vector3(0.2, 0.5, 0.2), U.matte("#8E5A2C"), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, c + Vector3(0.7, 3.25, -0.2)), Vector3(0.26, 0.05, 0.26), U.matte(SNOW), 0.0)
	# Lit windows and a door.
	for wx: float in [-0.6, 0.6]:
		kit.box(Transform3D(Basis.IDENTITY, c + Vector3(wx, 1.1, 0.92)), Vector3(0.28, 0.28, 0.04), U.glow(U.SUN), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, c + Vector3(wx, 1.1, 0.9)), Vector3(0.34, 0.34, 0.03), U.matte("#6B4220"), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, c + Vector3(wx, 1.1, 0.935)), Vector3(0.025, 0.28, 0.03), U.matte("#6B4220"), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.55, 0.92)), Vector3(0.27, 0.5, 0.04), U.matte("#7A3F2A"), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, c + Vector3(1.28, 1.0, 0.0)), Vector3(0.03, 0.28, 0.4), U.glow(U.SUN), 0.0)
	lights.append(c + Vector3(0.0, 1.2, 1.4))
	var bulbs: Array[Color] = [U.glow(U.RED), U.glow(U.SUN), U.glow(U.MINT)]
	U.bulb_swag(kit, c + Vector3(-1.2, 1.9, 1.05), c + Vector3(1.2, 1.9, 1.05), 0.25, 7, 0.06, bulbs)
	# A firewood stack, a little sign and a sled leaning on the wall.
	for fw: int in 3:
		kit.cylinder(c + Vector3(-1.4, 0.2 + 0.2 * float(fw), 0.3), c + Vector3(-1.4, 0.2 + 0.2 * float(fw), 0.9), 0.1, 0.1, 5, U.matte("#B07A45"), true, false)
	N.paint(kit, _slots())


# The tunnel of ice: a thick arch of snow with an ice ring at each mouth.
static func _tunnel(kit: MeshKit, lights: Array[Vector3]) -> void:
	var center: Vector3 = Vector3(cos(TUNNEL_A) * RING_MID, 0.0, sin(TUNNEL_A) * RING_MID)
	var radial: Vector3 = Vector3(cos(TUNNEL_A), 0.0, sin(TUNNEL_A))
	var tangent: Vector3 = Vector3(-sin(TUNNEL_A), 0.0, cos(TUNNEL_A))
	var xf: Transform3D = Transform3D(Basis(radial, tangent, -Vector3.UP), center)
	_arch(kit, xf, 3.55, 4.5, 1.8, 3.1, 2.6, U.matte(SNOW))
	_arch(kit, xf, 2.35, 3.6, 1.75, 3.05, 3.2, U.glass(ICE))
	# A glowing strip over each mouth and a pine on the mound.
	for e: float in [-1.0, 1.0]:
		var at: Vector3 = center + tangent * e * 1.62 + Vector3(0.0, 3.25, 0.0)
		U.ball(kit, at, 0.18, U.glow(U.SKY), 6, 3)
		U.ball(kit, center + tangent * e * 1.62 + radial * 1.6 + Vector3(0.0, 2.6, 0.0), 0.14, U.glow(U.WHITE), 5, 3)
		U.ball(kit, center + tangent * e * 1.62 - radial * 1.6 + Vector3(0.0, 2.6, 0.0), 0.14, U.glow(U.WHITE), 5, 3)
	_pine(kit, center + Vector3(0.0, 4.2, 0.0) + radial * 0.2, 1.8)
	lights.append(center + Vector3(0.0, 1.5, 0.0))


# A half ellipse arch (outer and inner) extruded along the tangent.
static func _arch(kit: MeshKit, xf: Transform3D, rx_o: float, ry_o: float, rx_i: float, ry_i: float, length: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = 10
	for k: int in n + 1:
		var a: float = PI - PI * float(k) / float(n)
		pts.append(Vector2(cos(a) * rx_o, -sin(a) * ry_o))
	for k2: int in n + 1:
		var a2: float = PI * float(k2) / float(n)
		pts.append(Vector2(cos(a2) * rx_i, -sin(a2) * ry_i))
	kit.extrude(pts, -length * 0.5, length * 0.5, col, xf, true)


# The turning ring: snow white with sky blue stripes, edge lamps.
static func _ring(kit: MeshKit) -> void:
	var prof: PackedVector2Array = PackedVector2Array([Vector2(RING_OUT, 0.3), Vector2(RING_OUT, RING_TOP), Vector2(RING_IN, RING_TOP), Vector2(RING_IN, 0.3)])
	kit.lathe(Transform3D.IDENTITY, prof, 24, U.gloss(U.SKY), true, 0.0, PackedColorArray(), 40.0)
	U.sectors(kit, RING_TOP + 0.01, RING_IN + 0.2, RING_OUT - 0.2, U.matte(SNOW), U.matte("#E3EFFF"), 24)
	U.annulus(kit, RING_TOP + 0.02, RING_OUT - 0.2, RING_OUT, U.gloss(U.RED), 24)
	U.annulus(kit, RING_TOP + 0.02, RING_IN, RING_IN + 0.2, U.gloss(U.RED), 24)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, RING_TOP + 0.06, 0.0)), RING_OUT - 0.1, 36, 0.07, cols)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, RING_TOP + 0.06, 0.0)), RING_IN + 0.1, 28, 0.07, cols)
	# Snow bumps over the track in the sled's path.
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0 + 0.1
		U.ball(kit, Vector3(cos(a) * RING_MID, RING_TOP, sin(a) * RING_MID), 0.45, U.matte(SNOW_SHADE), 6, 3, Vector3(1.0, 0.3, 1.0))
	N.paint(kit, _slots())


# A sled facing -Z: two curled runners, slats, a seat bench of two rows,
# a front board with a star and a rope.
static func _sled(kit: MeshKit, i: int) -> void:
	var body: Color = U.gloss(SLED_COLORS[i])
	var steel: Color = U.metal(U.WARM)
	var wood: Color = U.matte("#C58B4A")
	for sx: float in [-1.0, 1.0]:
		var run: Array[Vector3] = [Vector3(sx * 0.68, -0.22, 1.7), Vector3(sx * 0.68, -0.22, 0.4), Vector3(sx * 0.68, -0.22, -1.2), Vector3(sx * 0.68, -0.05, -1.75), Vector3(sx * 0.68, 0.38, -1.95), Vector3(sx * 0.68, 0.62, -1.85)]
		N.tube_path(kit, run, 0.07, 0.06, steel, 5, false)
		for z: float in [-1.0, 0.1, 1.2]:
			U.tube(kit, Vector3(sx * 0.68, -0.2, z), Vector3(sx * 0.68, 0.28, z), 0.05, 0.05, steel, 4, false)
	# Deck slats across.
	for k: int in 5:
		var z2: float = -1.3 + 0.7 * float(k)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, z2)), Vector3(0.88, 0.06, 0.28), body if k % 2 == 0 else U.tone(body, 0.2), 0.02)
	# Front board, curved up, with a star.
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 0.52, -1.5)), Vector3(0.86, 0.34, 0.05), body, 0.04)
	N.star_plate(kit, Vector3(0.0, 0.55, -1.56), Vector3(0.0, 0.5, -0.85).normalized(), 0.22, U.matte(U.WHITE))
	# Back rest for the rear row, and a rope loop in front.
	kit.box(Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0.0, 0.95, 1.28)), Vector3(0.88, 0.3, 0.06), body, 0.04)
	U.cable(kit, Vector3(-0.6, 0.62, -1.88), Vector3(0.6, 0.62, -1.88), 0.12, U.matte(U.WARM), 4, 0.03)
	for s: int in 4:
		U.seat(kit, Transform3D(Basis.IDENTITY, _seat_xf(s).origin / 1.25), U.gloss(U.WHITE) if s % 3 == 0 else U.gloss(U.WARM), steel, 0.52, s < 2)
	# A little fur pompom on each side of the rear.
	for sx2: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(sx2 * 0.9, 0.5, 1.2), 0.14, U.matte(U.WHITE), 6, 3)
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.25, 1.25, 1.25)), Vector3.ZERO))
	N.paint(kit, [body, U.matte("#B07A45"), steel, U.matte(SNOW)])


static func _penguin(kit: MeshKit) -> void:
	var ink: Color = U.gloss(U.NAVY)
	var white: Color = U.gloss(U.WHITE)
	U.ball(kit, Vector3(0.0, 0.5, 0.0), 0.36, ink, 8, 5, Vector3(1.0, 1.4, 0.9))
	U.ball(kit, Vector3(0.0, 0.48, -0.12), 0.28, white, 8, 5, Vector3(1.0, 1.4, 0.7))
	U.ball(kit, Vector3(0.0, 1.05, -0.02), 0.22, ink, 7, 4)
	kit.cylinder(Vector3(0.0, 1.03, -0.2), Vector3(0.0, 1.0, -0.4), 0.06, 0.01, 4, U.matte(U.ORANGE), false, false)
	for s: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(s * 0.09, 1.1, -0.17), 0.04, white, 4, 2)
		kit.tri_flat(Vector3(s * 0.34, 0.8, 0.0), Vector3(s * 0.34, 0.35, 0.0), Vector3(s * 0.55, 0.3, 0.0), ink, Vector3.BACK)
		kit.tri_flat(Vector3(s * 0.34, 0.8, 0.0), Vector3(s * 0.34, 0.35, 0.0), Vector3(s * 0.55, 0.3, 0.0), ink, Vector3.FORWARD)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.15, 0.02, -0.1)), Vector3(0.1, 0.02, 0.16), U.matte(U.ORANGE), 0.0)
