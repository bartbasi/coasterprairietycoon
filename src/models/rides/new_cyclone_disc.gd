# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Cyclone Disc, 7 by 3 tiles, 12 m. A wide disc with 28 riders facing out
## races up and down a long curved half pipe, swinging up to sixty degrees
## each way while it spins. The pipe is striped in storm blues and white like
## a swirl, with lightning on its walls and a funnel cloud turning on a tower
## at each end. Royal blue, violet, white and sun yellow.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_f.gd")

const R: float = 10.0
const FLOOR_Y: float = 0.95
const D: float = 8.85
const PHI_PIPE: float = 1.55
const TH: float = 12.0
const XT: float = 12.6
const PHI_SWING: float = 1.42
const HALF_Z: float = 4.8
const DISC_R: float = 3.8


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var royal: Color = U.gloss(U.ROYAL)
	var violet: Color = U.gloss(U.VIOLET)
	var white: Color = U.gloss(U.WHITE)
	var sun: Color = U.gloss(U.SUN)
	var navy: Color = U.gloss(U.NAVY)
	var sky: Color = U.gloss(U.SKY)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.SKY)]
	var pal: Dictionary = {"a": violet, "b": royal, "c": sun, "bulb": bulbs[0], "gold": bulbs[1]}
	var deck: float = U.rect_base(kit, 13.8, 5.9, pal, true)
	var yc: float = deck + FLOOR_Y + R - 0.45
	_pipe(kit, deck, yc, royal, violet, white, sun, navy, sky, steel, bulbs)
	_dock(kit, deck, sun, white, royal, steel, gold, bulbs)
	for s: float in [-1.0, 1.0]:
		_tower(kit, deck, s, violet, white, royal, sun, gold, steel, bulbs)
		var fun: MeshKit = MeshKit.new()
		_funnel(fun, white, violet, sky, sun)
		ContentUtil.add_part(result, fun, Transform3D(Basis.IDENTITY, Vector3(s * XT, deck + TH + 0.6, 0.0)), -1, "spin", Vector3.UP, 1.6 * s, 0.0, 0.0)
		for k: int in 2:
			var cloud: MeshKit = MeshKit.new()
			U.ball(cloud, Vector3.ZERO, 0.75, white, 8, 5, Vector3(1.4, 0.8, 1.0))
			U.ball(cloud, Vector3(0.7, -0.1, 0.2), 0.55, white, 8, 5, Vector3(1.3, 0.8, 1.0))
			U.ball(cloud, Vector3(-0.7, -0.15, -0.1), 0.5, U.tone(white, -0.12), 8, 5, Vector3(1.3, 0.8, 1.0))
			ContentUtil.add_part(result, cloud, Transform3D(Basis.IDENTITY, Vector3(s * XT + (1.2 if k == 0 else -1.2), deck + TH + 7.6 + 0.5 * float(k), 0.4 - 0.8 * float(k))), -1, "bob", Vector3.UP, 0.25 + 0.07 * float(k), 0.35, 0.4 * float(k))
	# The bogie swings about the middle of the pipe's curve.
	var bogie: MeshKit = MeshKit.new()
	_bogie(bogie, steel, gold, navy, royal)
	var b_i: int = ContentUtil.add_part(result, bogie, Transform3D(Basis.IDENTITY, Vector3(0.0, yc, 0.0)), -1, "swing", Vector3.BACK, 0.14, PHI_SWING, 0.0)
	var disc: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = _disc(disc, royal, violet, white, sun, sky, gold, steel, navy, bulbs)
	var d_i: int = ContentUtil.add_part(result, disc, Transform3D(Basis.IDENTITY, Vector3(0.0, -D, 0.0)), b_i, "spin", Vector3.UP, 1.4, 0.0, 0.0)
	for xf: Transform3D in seats:
		ContentUtil.add_seat(result, d_i, xf)
	result.lights = [Vector3(-XT, deck + TH + 1.6, 0.0), Vector3(XT, deck + TH + 1.6, 0.0), Vector3(0.0, deck + 4.0, 5.0)]
	var own: Array[Color] = [royal, white, sun, violet]
	N.paint(kit, own)
	N.paint(bogie, own)
	N.paint(disc, own)
	return ContentUtil.finish(result, kit)


static func _arc(radius: float, phi0: float, phi1: float, n: int, yc: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in n + 1:
		var f: float = lerpf(phi0, phi1, float(i) / float(n))
		out.append(Vector2(radius * sin(f), yc - radius * cos(f)))
	return out


# The half pipe: a shell of colored slabs in a swirl, white side frames with
# lamps, lightning on the frames, and columns under it.
static func _pipe(kit: MeshKit, deck: float, yc: float, royal: Color, violet: Color, white: Color, sun: Color, navy: Color, sky: Color, steel: Color, bulbs: Array[Color]) -> void:
	var seg: int = 20
	var bands: int = 4
	var bw: float = HALF_Z * 2.0 / float(bands)
	var pal: Array[Color] = [royal, violet, white, sky]
	var inner: PackedVector2Array = _arc(R, -PHI_PIPE, PHI_PIPE, seg, yc)
	var outer: PackedVector2Array = _arc(R + 0.45, -PHI_PIPE, PHI_PIPE, seg, yc)
	for b: int in bands:
		var z: float = -HALF_Z + bw * (float(b) + 0.5)
		for i: int in seg:
			var poly: PackedVector2Array = PackedVector2Array([inner[i], inner[i + 1], outer[i + 1], outer[i]])
			var c: Color = pal[(i + b * 2) % 3 if (i + b) % 5 != 0 else 3]
			U.plate(kit, poly, bw, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), c)
	# Side frames, wider than the shell, with the lamps along the inside edge.
	var frame_in: PackedVector2Array = _arc(R + 0.45, -PHI_PIPE, PHI_PIPE, seg, yc)
	var frame_out: PackedVector2Array = _arc(R + 1.1, -PHI_PIPE, PHI_PIPE, seg, yc)
	for sz: float in [-1.0, 1.0]:
		for i2: int in seg:
			var poly2: PackedVector2Array = PackedVector2Array([frame_in[i2], frame_in[i2 + 1], frame_out[i2 + 1], frame_out[i2]])
			U.plate(kit, poly2, 0.42, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, sz * (HALF_Z + 0.21))), white if i2 % 2 == 0 else U.tone(white, -0.08))
		var lamp_arc: PackedVector2Array = _arc(R - 0.05, -PHI_PIPE + 0.05, PHI_PIPE - 0.05, 30, yc)
		for k: int in lamp_arc.size():
			U.bulb(kit, Vector3(lamp_arc[k].x, lamp_arc[k].y, sz * (HALF_Z + 0.1)), 0.17, bulbs[k % 2])
		# Lightning bolts on the frame.
		for bx: float in [-6.3, 0.0, 6.3]:
			var by: float = yc - sqrt(R * R - bx * bx) + 2.0
			var bolt: PackedVector2Array = PackedVector2Array([Vector2(0.5, 1.2), Vector2(-0.2, 0.1), Vector2(0.25, 0.1), Vector2(-0.5, -1.2), Vector2(0.45, -0.1), Vector2(0.0, -0.1)])
			U.plate(kit, bolt, 0.1, Transform3D(Basis.IDENTITY, Vector3(bx, by + 0.4, sz * (HALF_Z + 0.5))), U.glow(U.SUN))
	# Columns under the shell.
	var phis: Array[float] = [-1.45, -1.15, -0.85, -0.55, -0.25, 0.0, 0.25, 0.55, 0.85, 1.15, 1.45]
	for phi: float in phis:
		var ux: float = (R + 0.45) * sin(phi)
		var uy: float = yc - (R + 0.45) * cos(phi) + 0.05
		for zz: float in [-HALF_Z + 0.5, 0.0, HALF_Z - 0.5]:
			U.tube(kit, Vector3(ux, deck, zz), Vector3(ux, uy, zz), 0.26, 0.22, navy if zz == 0.0 else white, 8, true)
		U.tube(kit, Vector3(ux, uy - 0.5, -HALF_Z + 0.5), Vector3(ux, uy - 0.5, HALF_Z - 0.5), 0.14, 0.14, steel, 6, true)


static func _bogie(kit: MeshKit, steel: Color, gold: Color, navy: Color, royal: Color) -> void:
	var y0: float = -R
	kit.block(Vector3(-1.1, y0 + 0.28, -1.5), Vector3(1.1, y0 + 0.62, 1.5), royal, 0.08, 1)
	for sx: float in [-0.8, 0.8]:
		kit.cylinder(Vector3(sx, y0 + 0.3, -1.7), Vector3(sx, y0 + 0.3, 1.7), 0.32, 0.32, 10, navy, true, true)
		for sz: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(sx, y0 + 0.3, sz * 1.72), Vector3(sx, y0 + 0.3, sz * 1.8), 0.17, 0.17, 6, gold, true, false)
	U.tube(kit, Vector3(0.0, y0 + 0.6, 0.0), Vector3(0.0, -D - 0.3, 0.0), 0.5, 0.42, steel, 10, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y0 + 0.65, 0.0)), 0.52, 0.1, gold, 10, 4)


# The disc, around its axle: a flat plate with a storm pattern, a raised inner
# ring, 18 seats outside and 10 inside, all facing out.
static func _disc(kit: MeshKit, royal: Color, violet: Color, white: Color, sun: Color, sky: Color, gold: Color, steel: Color, navy: Color, bulbs: Array[Color]) -> Array[Transform3D]:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.45, -0.38), Vector2(DISC_R - 0.2, -0.38), Vector2(DISC_R, -0.18), Vector2(DISC_R, 0.0), Vector2(0.0, 0.0)]), 24, navy, true, 0.0, PackedColorArray(), 30.0)
	U.sectors(kit, 0.02, 2.3, DISC_R - 0.15, sun, white, 24)
	U.sectors(kit, 0.03, 2.3, DISC_R - 0.15, violet, sky, 8, 0.4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), DISC_R, 0.12, gold, 24, 5)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), DISC_R + 0.12, 32, 0.17, bulbs)
	# Raised inner ring.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.5, 0.0), Vector2(2.3, 0.0), Vector2(2.3, 0.34), Vector2(0.5, 0.34)]), 20, sun, false)
	U.sectors(kit, 0.35, 0.5, 2.3, royal, white, 20)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, 0.0)), 2.3, 0.07, gold, 20, 4)
	# The hub: a glowing orb in a cage.
	U.ball(kit, Vector3(0.0, 0.5, 0.0), 0.4, U.glow(U.SKY), 10, 6)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), 0.48, 0.05, gold, 12, 4)
	var out: Array[Transform3D] = []
	for i: int in 18:
		var a: float = TAU * float(i) / 18.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var xf: Transform3D = N.seat_at(dir * 3.0 + Vector3(0.0, 0.62, 0.0), dir)
		N.stool(kit, xf, sun if i % 2 == 0 else white, steel, steel, 0.62, 0.5)
		out.append(xf)
	for j: int in 10:
		var a2: float = TAU * (float(j) + 0.5) / 10.0
		var dir2: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var xf2: Transform3D = N.seat_at(dir2 * 1.75 + Vector3(0.0, 0.34 + 0.62, 0.0), dir2)
		N.stool(kit, xf2, white if j % 2 == 0 else sky, steel, steel, 0.62, 0.44)
		out.append(xf2)
	return out


# A whirlwind: a stack of slices that widen upward and drift round a spiral,
# with a rope of puffs winding up the outside, so it reads as twisting when it
# turns. Ends in a glowing eye at the narrow bottom.
static func _funnel(kit: MeshKit, white: Color, violet: Color, sky: Color, sun: Color) -> void:
	var n: int = 13
	for i: int in n:
		var t: float = float(i) / float(n - 1)
		var r: float = 0.3 + 2.0 * pow(t, 1.3)
		var y: float = t * 4.6
		var a: float = float(i) * 0.75
		var drift: float = 0.35 * t
		var c: Color = white if i % 2 == 0 else violet
		U.ball(kit, Vector3(cos(a) * drift, y, sin(a) * drift), r, c, 9, 4, Vector3(1.0, 0.45, 1.0))
		var pa: float = float(i) * 1.15
		U.ball(kit, Vector3(cos(pa) * (r + 0.1 + drift), y + 0.1, sin(pa) * (r + 0.1 + drift)), 0.3 + 0.2 * t, sky if i % 3 == 0 else white, 6, 3)
	U.ball(kit, Vector3(0.0, -0.1, 0.0), 0.35, U.glow(U.SUN), 6, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.6, 0.0)), 2.3, 0.1, U.glow(U.SKY), 16, 4)


# A tower at each end of the pipe, with a platform for the funnel and a rod.
static func _tower(kit: MeshKit, deck: float, s: float, violet: Color, white: Color, royal: Color, sun: Color, gold: Color, steel: Color, bulbs: Array[Color]) -> void:
	var x0: float = s * XT
	for sz: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(x0 + s * 0.9, deck, sz * 4.2)
		var top: Vector3 = Vector3(x0, deck + TH, sz * 0.9)
		U.tube(kit, foot, top, 0.5, 0.34, violet, 10, true)
		U.tube(kit, foot.lerp(top, 0.2), foot.lerp(top, 0.27), 0.5, 0.48, white, 10, true)
		for q: int in 6:
			U.bulb(kit, foot.lerp(top, 0.12 + 0.13 * float(q)) + Vector3(s * 0.4, 0.0, 0.0), 0.09, bulbs[q % 2])
		U.ball(kit, foot + Vector3(0.0, 0.1, 0.0), 0.7, white, 10, 5, Vector3(1.0, 0.45, 1.0))
	U.tube(kit, Vector3(x0 + s * 0.6, deck + 4.5, -3.0), Vector3(x0 + s * 0.6, deck + 4.5, 3.0), 0.16, 0.16, steel, 8, true)
	kit.block(Vector3(x0 - 1.2, deck + TH, -1.2), Vector3(x0 + 1.2, deck + TH + 0.35, 1.2), royal, 0.06, 1)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(x0, deck + TH + 0.35, 0.0)), 1.2, 0.08, gold, 14, 4)
	U.tube(kit, Vector3(x0, deck + TH + 0.35, 0.0), Vector3(x0, deck + TH + 0.6, 0.0), 0.5, 0.3, gold, 8, true)


static func _dock(kit: MeshKit, deck: float, sun: Color, white: Color, royal: Color, steel: Color, gold: Color, bulbs: Array[Color]) -> void:
	var top: float = deck + 1.55
	kit.block(Vector3(-3.4, deck, 4.2), Vector3(3.4, top, 5.7), white, 0.08, 1)
	for i: int in 6:
		var x0: float = -3.3 + float(i) * 1.1
		kit.block(Vector3(x0, top, 4.3), Vector3(x0 + 1.1, top + 0.02, 5.6), sun if i % 2 == 0 else U.tone(sun, 0.55), 0.0)
	U.bulb_row(kit, Vector3(-3.3, deck + 0.8, 4.14), Vector3(3.3, deck + 0.8, 4.14), 9, 0.08, bulbs)
	U.stairs(kit, Vector3(6.1, deck, 4.95), PI * 0.5, 1.6, 5, 0.31, 0.5, sun, white)
	U.railing(kit, Vector3(-3.3, top, 4.3), Vector3(3.3, top, 4.3), 0.9, white, royal, 1.1)
	U.railing(kit, Vector3(-3.3, top, 4.3), Vector3(-3.3, top, 5.6), 0.9, white, royal, 1.1)
	U.sign_board(kit, Vector3(-8.0, deck, 4.6), 0.0, 3.4, 0.8, U.matte(U.NAVY), gold, bulbs[0], steel)
