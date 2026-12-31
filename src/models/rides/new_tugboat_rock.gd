# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Tugboat Rock, 4 by 2 tiles. A round nosed red and white tugboat with a face
## on its wheelhouse sits on a turntable. It turns, and it rocks bow to stern
## as if over a wave. Smoke puffs from a striped funnel, a flag flaps, gulls
## circle a little lighthouse on the quay. 16 seats in four rows of four.
## Harbor red, cream, sky blue and sun yellow on a painted wave deck.

const U: GDScript = preload("res://src/models/rides/new_util_a.gd")
const TURN_R: float = 3.9
const HALF_W: float = 1.42
const BOW_Z: float = -3.4
const STERN_Z: float = 3.3
const ROWS: int = 4
const BOAT_SCALE: Vector3 = Vector3(1.25, 1.35, 0.9)
const PIVOT_Y: float = 1.9


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_harbor(base)
	_lighthouse(base)
	U.paint_all(base, params, _paint())
	var table: MeshKit = MeshKit.new()
	_turntable(table)
	U.paint_all(table, params, _paint())
	var table_i: int = ContentUtil.add_part(result, table, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), -1, "spin", Vector3.UP, 0.3, 0.0, 0.0)
	# The boat rocks bow to stern about its middle.
	var boat: MeshKit = MeshKit.new()
	_boat(boat)
	boat.transform_from(0, Transform3D(Basis.from_scale(BOAT_SCALE), Vector3.ZERO))
	U.paint_all(boat, params, _paint())
	var boat_i: int = ContentUtil.add_part(result, boat, Transform3D(Basis.IDENTITY, Vector3(0.0, PIVOT_Y, 0.0)), table_i, "swing", Vector3.RIGHT, 0.2, 0.21, 0.0)
	for r: int in ROWS:
		var z: float = 0.15 + 1.05 * float(r)
		var y: float = 0.77 + 0.12 * float(r)
		for c: int in 4:
			ContentUtil.add_seat(result, boat_i, Transform3D(Basis.IDENTITY, Vector3(-0.99 + 0.66 * float(c), y, z) * BOAT_SCALE))
	# Smoke rises from the funnel in three puffs, each on its own beat.
	for k: int in 3:
		var puff: MeshKit = MeshKit.new()
		puff.sphere(Vector3.ZERO, 0.55 + 0.15 * float(k), GentleUtil.gl("white"), 7, 4, true)
		puff.sphere(Vector3(0.28, 0.1, 0.1), 0.22 + 0.06 * float(k), GentleUtil.gl("silver"), 6, 3, true)
		U.idle(result, ContentUtil.add_part(result, puff, Transform3D(Basis.IDENTITY, Vector3(0.1 * float(k), 4.7 + 0.6 * float(k), -2.25)), boat_i, "bob", Vector3.UP, 0.5 + 0.1 * float(k), 0.4, 0.33 * float(k)), 0.7)
	# The flag on the mast flaps from side to side.
	var flag: MeshKit = MeshKit.new()
	GentleUtil.pennant(flag, Vector3.ZERO, Vector3(0.0, 0.0, 1.0), 1.1, 0.55, GentleUtil.c("yellow"))
	GentleUtil.pennant(flag, Vector3(0.0, -0.5, 0.0), Vector3(0.0, 0.0, 1.0), 0.8, 0.4, GentleUtil.c("coral"))
	U.idle(result, ContentUtil.add_part(result, flag, Transform3D(Basis.IDENTITY, Vector3(0.0, 6.2, -1.25)), boat_i, "swing", Vector3.UP, 0.9, 0.35, 0.0), 0.7)
	# Two gulls circle the lighthouse.
	var gulls: MeshKit = MeshKit.new()
	for k: int in 2:
		var ga: float = PI * float(k)
		_gull(gulls, Vector3(cos(ga) * 1.4, 0.15 * float(k), sin(ga) * 1.4), GentleUtil.tangent(ga))
	U.idle(result, ContentUtil.add_part(result, gulls, Transform3D(Basis.IDENTITY, Vector3(6.75, 6.4, 0.0)), -1, "spin", Vector3.UP, 0.9, 0.0, 0.0), 0.5)
	result.lights = [Vector3(6.75, 5.7, 0.0), Vector3(0.0, 3.2, 0.0), Vector3(-6.4, 2.2, 2.5), Vector3(0.0, 1.5, 3.9)]
	return ContentUtil.finish(result, base)


## The four colors the player can change: hull, wave, trim, base.
static func _paint() -> Array[Color]:
	return [GentleUtil.gl("red"), GentleUtil.gl("sky"), GentleUtil.gl("yellow"), GentleUtil.gl("navy")]


## A wavy band lying on the deck: top edge z0 + amp sin, bottom edge lower by w.
static func _wave(kit: MeshKit, x0: float, x1: float, z0: float, w: float, amp: float, length: float, y: float, col: Color) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = maxi(int((x1 - x0) / 0.5), 4)
	for i: int in n + 1:
		var x: float = lerpf(x0, x1, float(i) / float(n))
		out.append(Vector2(x, z0 + amp * sin(TAU * x / length)))
	for i: int in range(n, -1, -1):
		var x2: float = lerpf(x0, x1, float(i) / float(n))
		out.append(Vector2(x2, z0 + w + amp * sin(TAU * x2 / length + 0.6)))
	kit.extrude(out, y, y + 0.03, col, Transform3D.IDENTITY, true)


static func _harbor(kit: MeshKit) -> void:
	# A painted sea: deep blue plate with white foam bands and sky blue waves.
	kit.block(Vector3(-8.0, 0.0, -4.0), Vector3(8.0, 0.22, 4.0), GentleUtil.gl("deep"), 0.05, 1)
	kit.block(Vector3(-5.9, 0.22, -3.9), Vector3(5.9, 0.25, 3.9), GentleUtil.gl("water"), 0.0)
	for i: int in 5:
		var z: float = -3.6 + 1.6 * float(i)
		_wave(kit, -5.8, 5.8, z, 0.28, 0.4, 3.6, 0.25, GentleUtil.gl("white") if i % 2 == 0 else GentleUtil.gl("sky"))
		_wave(kit, -5.8, 5.8, z + 0.55, 0.16, 0.4, 3.6, 0.25, GentleUtil.gl("sky") if i % 2 == 0 else GentleUtil.gl("white"))
	# Quays at both ends, raised, with bollards and crates.
	for s: float in [-1.0, 1.0]:
		var x0: float = 6.0 if s > 0.0 else -8.0
		kit.block(Vector3(x0, 0.0, -4.0), Vector3(x0 + 2.0, 0.6, 4.0), GentleUtil.gl("stone"), 0.05, 1)
		kit.block(Vector3(x0 + 0.1, 0.6, -3.9), Vector3(x0 + 1.9, 0.63, 3.9), GentleUtil.gl("paving"), 0.0)
		for pz: float in [-3.2, 3.2]:
			var bx: float = (6.5 if s > 0.0 else -6.5)
			kit.cylinder(Vector3(bx, 0.6, pz), Vector3(bx, 1.0, pz), 0.16, 0.16, 6, GentleUtil.mt("navy"), true, false)
			kit.sphere(Vector3(bx, 1.02, pz), 0.19, GentleUtil.mt("navy"), 6, 3, true, Vector3(1.0, 0.6, 1.0))
	# Crates and barrels on the left quay, a fishing net bundle, a ring on a post.
	for p: Array in [[-7.2, 0.6, -2.2, 0.5], [-7.2, 0.6, -1.2, 0.4], [-7.4, 1.1, -1.9, 0.35]]:
		kit.box(Transform3D(Basis(Vector3.UP, float(p[0]) * 0.3), Vector3(float(p[0]), float(p[1]) + float(p[3]), float(p[2]))), Vector3(float(p[3]), float(p[3]), float(p[3])), GentleUtil.gl("wood"), 0.03, 1)
	for pz2: float in [0.4, 1.3]:
		kit.cylinder(Vector3(-7.3, 0.63, pz2), Vector3(-7.3, 1.3, pz2), 0.38, 0.38, 8, GentleUtil.gl("wood_dark"), true, true)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(-7.3, 0.95, pz2)), 0.39, 0.04, 8, 3, GentleUtil.mt("gold"))
	# Steps and a gate arch at the front of the turntable.
	# A gangway of planks at the front, level with the turntable.
	for k: int in 3:
		kit.block(Vector3(-1.0, 0.25, 3.5 + 0.17 * float(k)), Vector3(1.0, 0.5, 3.65 + 0.17 * float(k)), GentleUtil.gl("wood") if k % 2 == 0 else GentleUtil.tone(GentleUtil.gl("wood"), 0.2), 0.0)
	for s2: float in [-1.0, 1.0]:
		var tp: Vector3 = GentleUtil.lamp(kit, Vector3(s2 * 2.5, 0.25, 3.15), 1.7, GentleUtil.mt("navy"), GentleUtil.gw("yellow"))
		GentleUtil.rod(kit, tp - Vector3(0.0, 0.7, 0.0), tp - Vector3(0.0, 0.7, 0.0) + Vector3(0.45 * s2, 0.0, 0.0), 0.04, GentleUtil.gl("white"), 4)
		GentleUtil.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), tp + Vector3(0.65 * s2, -0.7, 0.0)), 0.22, 0.07, 8, 3, GentleUtil.gl("red"))
	# Buoys bobbing in the corners of the sea.
	for p2: Vector3 in [Vector3(-5.2, 0.0, 3.2), Vector3(5.0, 0.0, -3.1), Vector3(-5.0, 0.0, -3.3)]:
		kit.sphere(p2 + Vector3(0.0, 0.5, 0.0), 0.38, GentleUtil.gl("red"), 8, 4, true, Vector3(1.0, 1.2, 1.0))
		kit.cylinder(p2 + Vector3(0.0, 0.5, 0.0), p2 + Vector3(0.0, 0.8, 0.0), 0.2, 0.2, 8, GentleUtil.gl("white"), true, false)
		kit.sphere(p2 + Vector3(0.0, 1.1, 0.0), 0.12, GentleUtil.gw("yellow"), 5, 3, true)
		kit.cylinder(p2 + Vector3(0.0, 0.7, 0.0), p2 + Vector3(0.0, 1.0, 0.0), 0.04, 0.04, 4, GentleUtil.mt("navy"), false)


static func _lighthouse(kit: MeshKit) -> void:
	var c: Vector3 = Vector3(6.75, 0.63, 0.0)
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("red"), GentleUtil.gl("white")])
	for k: int in 4:
		var y0: float = 0.0 + 1.1 * float(k)
		var r0: float = 1.0 - 0.1 * float(k)
		var r1: float = 1.0 - 0.1 * float(k + 1)
		kit.lathe(Transform3D(Basis.IDENTITY, c + Vector3(0.0, y0, 0.0)), PackedVector2Array([Vector2(r0, 0.0), Vector2(r1, 1.1)]), 10, GentleUtil.gl("red") if k % 2 == 0 else GentleUtil.gl("white"), true)
	kit.lathe(Transform3D(Basis.IDENTITY, c + Vector3(0.0, 4.4, 0.0)), PackedVector2Array([Vector2(0.85, 0.0), Vector2(0.85, 0.18), Vector2(0.6, 0.18)]), 10, GentleUtil.gl("navy"), false)
	# The lamp room, with the glowing lamp, and a cone roof.
	kit.cylinder(c + Vector3(0.0, 4.58, 0.0), c + Vector3(0.0, 5.3, 0.0), 0.55, 0.55, 8, GentleUtil.gs("sky"), false, true)
	kit.sphere(c + Vector3(0.0, 4.95, 0.0), 0.38, GentleUtil.gw("yellow"), 8, 4, true)
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + 0.78
		GentleUtil.rod(kit, c + Vector3(cos(a) * 0.55, 4.58, sin(a) * 0.55), c + Vector3(cos(a) * 0.55, 5.3, sin(a) * 0.55), 0.04, GentleUtil.gl("navy"), 4)
	kit.cylinder(c + Vector3(0.0, 5.3, 0.0), c + Vector3(0.0, 6.0, 0.0), 0.7, 0.0, 10, GentleUtil.gl("red"), true, true)
	kit.sphere(c + Vector3(0.0, 6.05, 0.0), 0.1, GentleUtil.mt("gold"), 5, 3, true)
	# A little door and a round window, a rock base.
	kit.block(c + Vector3(-0.2, 0.0, 0.85), c + Vector3(0.2, 0.7, 1.0), GentleUtil.gl("wood"), 0.0)
	for i: int in 5:
		var a2: float = TAU * float(i) / 5.0 + 0.3
		U.rock(kit, c + Vector3(cos(a2) * 0.95, 0.0, sin(a2) * 0.95), 0.28, GentleUtil.gl("stone"), GentleUtil.tone(GentleUtil.gl("stone"), 0.4))


static func _turntable(kit: MeshKit) -> void:
	# A round deck painted as a wave: rings of white, sky and teal, with a gold rim.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(TURN_R, 0.0), Vector2(TURN_R, 0.18), Vector2(TURN_R - 0.1, 0.22)]), 20, GentleUtil.mt("gold"), false)
	var rings: Array[String] = ["sky", "white", "teal", "sky", "white"]
	for i: int in 5:
		var r1: float = TURN_R - 0.1 - 0.62 * float(i)
		GentleUtil.flat_ring(kit, 0.22 + 0.004 * float(i), maxf(r1 - 0.62, 0.0), r1, 20, GentleUtil.gl(rings[i]))
	GentleUtil.flat_ring(kit, 0.24, 0.0, 0.85, 12, GentleUtil.gl("yellow"))
	var cols: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("white")]
	GentleUtil.bulbs_ring(kit, Vector3(0.0, 0.26, 0.0), TURN_R - 0.02, 24, 0.07, cols)
	# The pivot post the boat rocks on, with two small cradle arms.
	kit.cylinder(Vector3(0.0, 0.22, 0.0), Vector3(0.0, 1.0, 0.0), 0.55, 0.38, 8, GentleUtil.mt("navy"), true, true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0)), 0.45, 0.07, 8, 4, GentleUtil.mt("gold"))
	# Wave crests round the rim, white caps on blue.
	for i: int in 10:
		var a: float = TAU * (float(i) + 0.5) / 10.0
		var wp: Vector3 = Vector3(cos(a) * 3.55, 0.3, sin(a) * 3.55)
		var wb: Basis = Basis(Vector3.UP, -a)
		kit.sphere(wp, 0.45, GentleUtil.gl("deep"), 7, 3, true, Vector3(0.6, 0.8, 1.1), wb)
		kit.sphere(wp + Vector3(0.0, 0.2, 0.0), 0.3, GentleUtil.gl("white"), 6, 3, true, Vector3(0.6, 0.5, 0.9), wb)


## The tugboat outline in x and z, bow toward -Z, scaled by k about the middle.
static func _outline(k: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var zc: float = BOW_Z + HALF_W
	# Bow: a half circle from the left side round to the right.
	for i: int in 9:
		var a: float = PI + PI * float(i) / 8.0
		out.append(Vector2(cos(a) * HALF_W, zc + sin(a) * HALF_W))
	# Right side down to the stern, round corner.
	var rc: float = 0.5
	out.append(Vector2(HALF_W, STERN_Z - rc))
	out.append(Vector2(HALF_W - rc * 0.15, STERN_Z - rc * 0.45))
	out.append(Vector2(HALF_W - rc * 0.45, STERN_Z - rc * 0.15))
	out.append(Vector2(HALF_W - rc, STERN_Z))
	out.append(Vector2(-HALF_W + rc, STERN_Z))
	out.append(Vector2(-HALF_W + rc * 0.45, STERN_Z - rc * 0.15))
	out.append(Vector2(-HALF_W + rc * 0.15, STERN_Z - rc * 0.45))
	out.append(Vector2(-HALF_W, STERN_Z - rc))
	if k != 1.0:
		var scaled: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in out:
			scaled.append(p * k)
		return scaled
	return out


static func _boat(kit: MeshKit) -> void:
	var o: float = -0.62
	_wave_under(kit, o)
	var red: Color = GentleUtil.gl("red")
	var white: Color = GentleUtil.gl("white")
	var navy: Color = GentleUtil.gl("navy")
	# Hull: red below, a white band, a navy top rail. The model's origin is the pivot.
	kit.extrude(_outline(0.94), o + 0.0, o + 0.55, red, Transform3D.IDENTITY)
	kit.extrude(_outline(1.0), o + 0.55, o + 1.0, white, Transform3D.IDENTITY)
	kit.extrude(_outline(1.04), o + 0.95, o + 1.08, navy, Transform3D.IDENTITY)
	# The deck, warm wood, and a toe rail.
	kit.extrude(_outline(0.93), o + 1.0, o + 1.05, GentleUtil.gl("wood"), Transform3D.IDENTITY)
	var rail: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	var ol: PackedVector2Array = _outline(1.02)
	for p: Vector2 in ol:
		rail.append(Vector3(p.x, o + 1.45, p.y))
		rights.append(Vector3(p.x, 0.0, p.y).normalized())
		ups.append(Vector3.UP)
	# Rail only round the sides and stern; the bow has the cabin.
	var posts: int = 0
	for i: int in ol.size():
		if i % 2 == 0 and ol[i].y > BOW_Z + 1.6:
			kit.cylinder(Vector3(ol[i].x, o + 1.05, ol[i].y), Vector3(ol[i].x, o + 1.45, ol[i].y), 0.035, 0.035, 4, GentleUtil.gl("white"), false, false)
			posts += 1
	for i: int in range(0, ol.size() - 1):
		if ol[i].y > BOW_Z + 1.6 and ol[i + 1].y > BOW_Z + 1.6:
			GentleUtil.rod(kit, rail[i], rail[i + 1], 0.04, GentleUtil.gl("yellow"), 4)
	# Tire fenders round the bow, black rings stuck on the hull.
	for i: int in 7:
		var a: float = PI + PI * (float(i) + 0.5) / 7.0
		var zc: float = BOW_Z + HALF_W
		var fp: Vector3 = Vector3(cos(a) * (HALF_W + 0.04), o + 0.62, zc + sin(a) * (HALF_W + 0.04))
		var face: Basis = Basis(Vector3.UP, -a - PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5)
		kit.torus(Transform3D(face, fp), 0.13, 0.065, GentleUtil.mt("ink"), 8, 3)
	# Life rings on the sides, striped red and white.
	for s: float in [-1.0, 1.0]:
		for z: float in [0.9, 2.4]:
			var lp: Vector3 = Vector3(s * (HALF_W + 0.05), o + 0.72, z)
			var stripes: PackedColorArray = PackedColorArray([red, white])
			kit.torus(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5 * s), lp), 0.24, 0.07, red, 10, 4, stripes)
	# The wheelhouse at the bow: white box, a face, a roof.
	var cz: float = -2.35
	var floor_y: float = o + 1.05
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y + 0.65, cz)), Vector3(1.05, 0.65, 0.85), white, 0.06, 1)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y + 1.36, cz)), Vector3(1.2, 0.07, 1.0), red, 0.03, 1)
	# Two big round eyes for windows, with pupils that look ahead.
	for s2: float in [-1.0, 1.0]:
		var ep: Vector3 = Vector3(s2 * 0.5, floor_y + 0.85, cz - 0.86)
		kit.cylinder(ep + Vector3(0.0, 0.0, 0.06), ep + Vector3(0.0, 0.0, -0.04), 0.36, 0.36, 12, GentleUtil.mt("gold"), true, false)
		kit.sphere(ep + Vector3(0.0, 0.0, -0.05), 0.31, GentleUtil.gl("white"), 8, 4, true, Vector3(1.0, 1.0, 0.45))
		kit.sphere(ep + Vector3(s2 * 0.04, -0.02, -0.17), 0.17, navy, 7, 3, true, Vector3(1.0, 1.0, 0.5))
		kit.sphere(ep + Vector3(s2 * 0.04 + 0.05, 0.05, -0.22), 0.05, GentleUtil.gw("white"), 4, 2, true)
	# A wide smile painted with a rope of small bulbs.
	var prev: Vector3 = Vector3.ZERO
	for i: int in 9:
		var x: float = -0.7 + 1.4 * float(i) / 8.0
		var p2: Vector3 = Vector3(x, floor_y + 0.32 - 0.16 * (1.0 - pow(x / 0.7, 2.0)), cz - 0.87)
		if i > 0:
			GentleUtil.rod(kit, prev, p2, 0.04, red, 4)
		if i % 2 == 0:
			GentleUtil.bulb(kit, p2 + Vector3(0.0, 0.0, -0.04), 0.06, GentleUtil.gw("yellow"))
		prev = p2
	# Side windows and a nose lamp on the roof.
	for s3: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s3 * 1.06, floor_y + 0.75, cz)), Vector3(0.03, 0.22, 0.38), GentleUtil.gs("sky"), 0.0)
	kit.sphere(Vector3(0.0, floor_y + 1.55, cz - 0.6), 0.16, GentleUtil.gw("yellow"), 6, 3, true)
	# The funnel on the roof: red with a white band and black top.
	var fz: float = cz - 0.1
	var fy: float = floor_y + 1.4
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, fy, fz)), PackedVector2Array([Vector2(0.68, 0.0), Vector2(0.62, 1.0), Vector2(0.58, 1.5)]), 10, red, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, fy + 0.6, fz)), PackedVector2Array([Vector2(0.65, 0.0), Vector2(0.63, 0.35)]), 10, white, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, fy + 1.4, fz)), PackedVector2Array([Vector2(0.58, 0.0), Vector2(0.64, 0.22), Vector2(0.4, 0.22)]), 10, navy, false)
	# A mast with a lamp, behind the funnel.
	GentleUtil.rod(kit, Vector3(0.0, fy + 0.0, fz + 0.9), Vector3(0.0, o + 5.2, fz + 0.9), 0.05, GentleUtil.gl("white"), 4)
	# Four rows of benches, each a step higher than the one before.
	for r: int in ROWS:
		var z: float = 0.15 + 1.05 * float(r)
		var y: float = o + 1.05 + 0.12 * float(r) + 0.62
		var col: Color = GentleUtil.gl("yellow") if r % 2 == 0 else GentleUtil.gl("coral")
		# Riser under the row, the seat plank and the backrest.
		kit.block(Vector3(-1.2, o + 1.05, z - 0.3), Vector3(1.2, y - 0.62 + 0.12 * 0.0 + 0.15, z + 0.3), GentleUtil.gl("wood"), 0.0)
		kit.block(Vector3(-1.25, y - 0.5, z - 0.28), Vector3(1.25, y - 0.42, z + 0.3), col, 0.0)
		kit.block(Vector3(-1.25, y - 0.42, z + 0.3), Vector3(1.25, y + 0.15, z + 0.36), col, 0.0)
		for dx: float in [-0.66, 0.0, 0.66]:
			kit.block(Vector3(dx - 0.03, y - 0.42, z - 0.28), Vector3(dx + 0.03, y - 0.28, z + 0.3), navy, 0.0)
	# Anchors painted on the stern, a stripe of bulbs on the rail.
	var stern_bulbs: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("white")]
	GentleUtil.bulbs_line(kit, Vector3(-HALF_W + 0.4, o + 1.45, STERN_Z - 0.05), Vector3(HALF_W - 0.4, o + 1.45, STERN_Z - 0.05), 7, 0.06, stern_bulbs)
	_anchor(kit, Vector3(0.0, o + 0.6, STERN_Z + 0.04))


## A small anchor standing in the XY plane at p, facing +Z.
static func _anchor(kit: MeshKit, p: Vector3) -> void:
	var col: Color = GentleUtil.gl("navy")
	kit.box(Transform3D(Basis.IDENTITY, p), Vector3(0.04, 0.26, 0.03), col, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.18, 0.0)), Vector3(0.16, 0.035, 0.03), col, 0.0)
	GentleUtil.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p + Vector3(0.0, 0.3, 0.0)), 0.06, 0.02, 6, 3, col)
	kit.box(Transform3D(Basis(Vector3(0, 0, 1), 0.7), p + Vector3(-0.13, -0.2, 0.0)), Vector3(0.1, 0.03, 0.03), col, 0.0)
	kit.box(Transform3D(Basis(Vector3(0, 0, 1), -0.7), p + Vector3(0.13, -0.2, 0.0)), Vector3(0.1, 0.03, 0.03), col, 0.0)


static func _gull(kit: MeshKit, p: Vector3, dir: Vector3) -> void:
	var b: Basis = GentleUtil.yaw_to(dir)
	var xf: Transform3D = Transform3D(b, p)
	kit.sphere(xf * Vector3.ZERO, 0.16, GentleUtil.gl("white"), 6, 3, true, Vector3(0.8, 0.8, 1.5))
	kit.sphere(xf * Vector3(0.0, 0.06, -0.26), 0.1, GentleUtil.gl("white"), 5, 3, true)
	kit.cylinder(xf * Vector3(0.0, 0.05, -0.34), xf * Vector3(0.0, 0.03, -0.5), 0.035, 0.0, 4, GentleUtil.gl("orange"), false, false)
	for s: float in [-1.0, 1.0]:
		kit.tri_flat(xf * Vector3(s * 0.08, 0.04, -0.12), xf * Vector3(s * 0.95, 0.16, 0.1), xf * Vector3(s * 0.12, 0.0, 0.2), GentleUtil.gl("white"), Vector3.UP)
		kit.tri_flat(xf * Vector3(s * 0.08, 0.04, -0.12), xf * Vector3(s * 0.95, 0.16, 0.1), xf * Vector3(s * 0.12, 0.0, 0.2), GentleUtil.gl("white"), Vector3.DOWN)
		kit.tri_flat(xf * Vector3(s * 0.8, 0.14, 0.06), xf * Vector3(s * 0.95, 0.16, 0.1), xf * Vector3(s * 0.85, 0.14, 0.2), GentleUtil.gl("navy"), Vector3.UP)
		kit.tri_flat(xf * Vector3(s * 0.8, 0.14, 0.06), xf * Vector3(s * 0.95, 0.16, 0.1), xf * Vector3(s * 0.85, 0.14, 0.2), GentleUtil.gl("navy"), Vector3.DOWN)


## A real swell under the hull. It is part of the boat, so it rocks with it:
## a deep blue mound, a ridge of white crests along both sides that curl up at
## the bow, and spray balls.
static func _wave_under(kit: MeshKit, o: float) -> void:
	var deep: Color = GentleUtil.gl("deep")
	var sky: Color = GentleUtil.gl("sky")
	var white: Color = GentleUtil.gl("white")
	kit.sphere(Vector3(0.0, o - 0.12, 0.0), 1.0, deep, 18, 8, true, Vector3(1.7, 0.42, 3.55))
	kit.sphere(Vector3(0.0, o - 0.02, 0.1), 1.0, sky, 16, 6, true, Vector3(1.55, 0.3, 3.2))
	for s: float in [-1.0, 1.0]:
		for i: int in 9:
			var z: float = -2.6 + 0.65 * float(i)
			var h: float = 0.12 + 0.16 * (0.5 + 0.5 * sin(float(i) * 1.7 + (0.0 if s < 0.0 else 1.4)))
			var x: float = s * (1.55 + 0.12 * sin(float(i) * 1.3))
			kit.sphere(Vector3(x, o + h, z), 0.38, white, 8, 4, true, Vector3(0.9, 0.5 + h, 1.25))
			kit.sphere(Vector3(x + s * 0.2, o + h - 0.1, z + 0.15), 0.2, sky, 6, 3, true, Vector3(1.0, 0.6, 1.2))
	# The bow wave: a white curl that rises and leans back at the front.
	for k: int in 5:
		var a: float = PI + PI * (float(k) + 0.5) / 5.0
		var rp: Vector3 = Vector3(cos(a) * 1.75, o + 0.3 + 0.22 * sin(PI * float(k) / 4.0), BOW_Z + HALF_W + sin(a) * 1.4)
		kit.sphere(rp, 0.42, white, 8, 4, true, Vector3(1.0, 0.9, 1.0))
	kit.sphere(Vector3(0.0, o + 0.75, BOW_Z - 0.1), 0.38, white, 8, 4, true, Vector3(1.6, 0.9, 0.8))
	# A little rolling spray ball at the stern.
	for s2: float in [-1.0, 1.0]:
		kit.sphere(Vector3(s2 * 0.9, o + 0.3, STERN_Z + 0.05), 0.3, white, 7, 3, true)
