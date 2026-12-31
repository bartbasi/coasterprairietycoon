# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Caterpillar Dash, 4 by 4 tiles. A long smiling caterpillar, ten round
## segments with two riders each, runs round a ring of hills and under big
## leaves. Its body ripples as it crawls. In the middle stands a giant bitten
## apple with a little worm that nods from the bite. Mushrooms, butterflies.
## 20 seats. Leaf green, lime and sun yellow with apple red and mushroom red.

const U: GDScript = preload("res://src/models/rides/new_util_a.gd")
const TRACK_R: float = 5.4
const TRACK_Y: float = 0.35
const UNITS: int = 10
const STEP: float = 0.5236
const BITES: Array[Vector3] = [Vector3(0.62, 0.35, 0.7), Vector3(-0.7, 0.3, -0.65)]


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_ground(base)
	_apple(base)
	_hills(base)
	_leaves(base)
	U.paint_all(base, params, _paint())
	var rotor: MeshKit = MeshKit.new()
	_rotor(rotor)
	U.paint_all(rotor, params, _paint())
	var rotor_i: int = ContentUtil.add_part(result, rotor, Transform3D(Basis.IDENTITY, Vector3(0.0, TRACK_Y, 0.0)), -1, "spin", Vector3.UP, 0.55, 0.0, 0.0)
	var greens: Array[String] = ["yellow", "orange", "pink", "sky", "orange", "pink", "sky", "yellow", "orange", "pink"]
	for i: int in UNITS:
		# Unit 0 is the head, ahead in the way of travel (angles fall as it turns).
		var a: float = PI * 0.5 - STEP * float(i)
		var uk: MeshKit = MeshKit.new()
		var head: bool = i == 0
		var tail: bool = i == UNITS - 1
		_segment(uk, GentleUtil.gl(greens[i]), head, tail)
		var sc: Vector3 = Vector3(1.95, 2.0, 1.5) if head else Vector3(1.3, 1.3, 1.1)
		uk.transform_from(0, Transform3D(Basis.from_scale(sc), Vector3.ZERO))
		U.paint_all(uk, params, _paint_with(GentleUtil.gl(greens[i])))
		var pivot: Transform3D = Transform3D(GentleUtil.yaw_to(GentleUtil.tangent(a)), Vector3(cos(a) * TRACK_R, 0.4, sin(a) * TRACK_R))
		var si: int = ContentUtil.add_part(result, uk, pivot, rotor_i, "bob", Vector3.UP, 0.5, 0.26, float(i) / float(UNITS))
		var sy: float = 1.68 if head else 1.5
		var sz: float = 0.25 if head else 0.1
		ContentUtil.add_seat(result, si, Transform3D(Basis.IDENTITY, Vector3(-0.42, sy, sz) * sc))
		ContentUtil.add_seat(result, si, Transform3D(Basis.IDENTITY, Vector3(0.42, sy, sz) * sc))
	# The worm in the bite nods and looks around.
	var worm: MeshKit = MeshKit.new()
	_worm(worm)
	var bd: Vector3 = BITES[0].normalized()
	var bp: Vector3 = _apple_point(bd)
	var yaw: Basis = Basis(Vector3.UP, atan2(bd.x, bd.z))
	U.idle(result, ContentUtil.add_part(result, worm, Transform3D(yaw, bp + bd * 0.1), -1, "swing", Vector3.RIGHT, 0.4, 0.3, 0.0), 0.5)
	# Two butterflies circle the apple.
	var bf: MeshKit = MeshKit.new()
	for k: int in 2:
		var ba: float = PI * float(k)
		_butterfly(bf, Vector3(cos(ba) * 3.3, 0.5 * float(k), sin(ba) * 3.3), GentleUtil.tangent(ba), "pink" if k == 0 else "sky")
	U.idle(result, ContentUtil.add_part(result, bf, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.6, 0.0)), -1, "spin", Vector3.UP, -0.7, 0.0, 0.0), 0.6)
	result.lights = [Vector3(0.0, 4.5, 0.0), Vector3(0.0, 2.0, -5.4), Vector3(5.4, 2.0, 0.0), Vector3(-5.4, 2.0, 0.0)]
	return ContentUtil.finish(result, base)


## The four colors the player can change: caterpillar, apple, trim, ground.
static func _paint() -> Array[Color]:
	return [GentleUtil.gl("leaf2"), GentleUtil.gl("red"), GentleUtil.gl("yellow"), GentleUtil.gl("grass")]


static func _ground(kit: MeshKit) -> void:
	var grass: PackedColorArray = PackedColorArray([GentleUtil.gl("grass"), GentleUtil.gl("grass2")])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(7.95, 0.0), Vector2(7.95, 0.28), Vector2(7.7, 0.32), Vector2(0.0, 0.32)]), 28, GentleUtil.gl("grass"), false, 0.0, grass)
	# The track: a ring of packed earth with sleepers and two gold rails.
	var sand: Color = ModelStyle.gloss(Color("#EBD9A8"))
	var earth: PackedColorArray = PackedColorArray([sand, GentleUtil.tone(sand, 0.1)])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(6.5, TRACK_Y - 0.02), Vector2(4.3, TRACK_Y - 0.02)]), 40, sand, false, 0.0, earth)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, TRACK_Y, 0.0)), 4.35, 0.07, 40, 4, GentleUtil.mt("gold"))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, TRACK_Y, 0.0)), 6.45, 0.07, 40, 4, GentleUtil.mt("gold"))
	var bulbs: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("mint")]
	GentleUtil.bulbs_ring(kit, Vector3(0.0, TRACK_Y + 0.1, 0.0), 6.55, 36, 0.07, bulbs)
	# Stepping stones across the grass at the front: the way in.
	for k: int in 4:
		kit.cylinder(Vector3(0.3 * sin(float(k) * 2.0), 0.3, 7.4 - 0.45 * float(k)), Vector3(0.3 * sin(float(k) * 2.0), 0.36, 7.4 - 0.45 * float(k)), 0.4, 0.38, 7, GentleUtil.gl("stone"), true, false)


## A point on the apple's skin in direction d (flat).
static func _apple_point(d: Vector3) -> Vector3:
	var n: Vector3 = d.normalized()
	var flat: float = Vector2(n.x, n.z).length()
	var dir: Vector2 = Vector2(n.x, n.z).normalized() if flat > 0.001 else Vector2(0.0, 1.0)
	var target: float = atan2(n.y, flat)
	var best: Vector3 = Vector3(dir.x * 2.5, 2.2, dir.y * 2.5)
	var best_e: float = 9.0
	for p: Vector2 in _apple_profile():
		var e: float = absf(atan2(p.y - 2.3, p.x) - target)
		if e < best_e:
			best_e = e
			best = Vector3(dir.x * p.x, p.y, dir.y * p.x)
	return best


static func _apple_profile() -> Array[Vector2]:
	return [Vector2(0.0, 0.5), Vector2(1.0, 0.55), Vector2(1.7, 0.85), Vector2(2.2, 1.4), Vector2(2.5, 2.2), Vector2(2.55, 3.0), Vector2(2.3, 3.75), Vector2(1.8, 4.3), Vector2(1.2, 4.45), Vector2(0.7, 4.2), Vector2(0.45, 3.85), Vector2(0.0, 3.7)]


## The apple: a lathe made by hand so bites can be pushed out of its skin. A vertex
## that falls inside a bite sphere goes to the sphere's surface and turns flesh colored.
static func _apple(kit: MeshKit) -> void:
	var prof: Array[Vector2] = _apple_profile()
	var sides: int = 20
	var red: Color = GentleUtil.gl("red")
	var flesh: Color = GentleUtil.gl("warm")
	var centers: Array[Vector3] = []
	var radii: Array[float] = [1.15, 1.0]
	for i: int in BITES.size():
		var bp: Vector3 = _apple_point(BITES[i])
		centers.append(bp + BITES[i].normalized() * 0.35)
	# Grass mound under the apple.
	kit.dome(Vector3(0.0, 0.3, 0.0), 3.1, GentleUtil.gl("grass2"), 16, 3, 0.2, true)
	var rows: int = prof.size()
	var grid: Array = []
	var colg: Array = []
	var normg: Array = []
	for j: int in rows:
		var row: PackedVector3Array = PackedVector3Array()
		var crow: PackedColorArray = PackedColorArray()
		var nrow: PackedVector3Array = PackedVector3Array()
		var dprev: Vector2 = prof[maxi(j - 1, 0)]
		var dnext: Vector2 = prof[mini(j + 1, rows - 1)]
		var tan2: Vector2 = dnext - dprev
		var n2: Vector2 = Vector2(tan2.y, -tan2.x).normalized()
		for i2: int in sides + 1:
			var a: float = TAU * float(i2) / float(sides)
			var p: Vector3 = Vector3(prof[j].x * cos(a), prof[j].y, prof[j].x * sin(a))
			var n: Vector3 = Vector3(n2.x * cos(a), n2.y, n2.x * sin(a))
			var c: Color = red
			for b: int in centers.size():
				var d: Vector3 = p - centers[b]
				if d.length() < radii[b]:
					p = centers[b] + d.normalized() * radii[b]
					n = -d.normalized()
					c = flesh
					break
			row.append(p)
			crow.append(c)
			nrow.append(n)
		grid.append(row)
		colg.append(crow)
		normg.append(nrow)
	for j2: int in rows - 1:
		for i3: int in sides:
			var r0: PackedVector3Array = grid[j2]
			var r1: PackedVector3Array = grid[j2 + 1]
			var c0: PackedColorArray = colg[j2]
			var c1: PackedColorArray = colg[j2 + 1]
			var n0: PackedVector3Array = normg[j2]
			var n1: PackedVector3Array = normg[j2 + 1]
			kit.quad(r0[i3], r0[i3 + 1], r1[i3 + 1], r1[i3], n0[i3], n0[i3 + 1], n1[i3 + 1], n1[i3], c0[i3], c0[i3 + 1], c1[i3 + 1], c1[i3])
	# Seeds and a core line inside each bite, and a stem with a leaf.
	for i4: int in centers.size():
		var d4: Vector3 = BITES[i4].normalized()
		var side: Vector3 = d4.cross(Vector3.UP).normalized()
		for s: float in [-0.25, 0.25]:
			kit.sphere(centers[i4] - d4 * 0.55 + side * s + Vector3(0.0, 0.1, 0.0), 0.07, GentleUtil.gl("wood_dark"), 4, 2, true, Vector3(0.7, 1.3, 0.7))
	GentleUtil.rod(kit, Vector3(0.0, 3.75, 0.0), Vector3(0.1, 5.2, 0.0), 0.09, GentleUtil.gl("wood_dark"), 5)
	U.leaf(kit, Vector3(0.1, 5.05, 0.0), 0.5, 1.8, 0.9, 0.2, GentleUtil.gl("leaf"), GentleUtil.gl("lime"))
	# A shine on the apple, so it reads as a glossy fruit.
	kit.sphere(Vector3(-1.2, 3.4, 1.5), 0.3, GentleUtil.gl("blush"), 5, 3, true, Vector3(0.6, 1.2, 0.3))


static func _worm(kit: MeshKit) -> void:
	# Built in the bite's frame: local +Z is out of the apple, origin at the bite.
	var col: Color = GentleUtil.gl("lime")
	var prev: Vector3 = Vector3(0.0, -0.2, -0.3)
	for i: int in 5:
		var t: float = float(i) / 4.0
		var p: Vector3 = Vector3(0.0, 0.1 + 0.95 * t, 0.1 + 0.55 * sin(t * PI * 0.8))
		kit.sphere(p, 0.27 - 0.03 * t, col if i % 2 == 0 else GentleUtil.gl("yellow"), 7, 3, true)
		prev = p
	var head: Vector3 = prev + Vector3(0.0, 0.2, 0.18)
	kit.sphere(head, 0.34, GentleUtil.gl("lime"), 8, 4, true)
	for s: float in [-1.0, 1.0]:
		U.eye(kit, head + Vector3(s * 0.15, 0.1, 0.27), 0.1, Vector3(0.0, 0.0, 1.0), GentleUtil.gl("white"), GentleUtil.gl("navy"))
	var last: Vector3 = Vector3.ZERO
	for i2: int in 5:
		var x: float = -0.14 + 0.28 * float(i2) / 4.0
		var q: Vector3 = head + Vector3(x, -0.08 - 0.06 * (1.0 - pow(x / 0.14, 2.0)), 0.32)
		if i2 > 0:
			GentleUtil.rod(kit, last, q, 0.02, GentleUtil.gl("navy"), 3)
		last = q
	# A little hat: a sprout leaf on the head.
	U.leaf(kit, head + Vector3(0.0, 0.3, 0.0), 1.2, 0.5, 0.25, 0.9, GentleUtil.gl("leaf"), GentleUtil.gl("leaf"))


static func _butterfly(kit: MeshKit, p: Vector3, dir: Vector3, hue: String) -> void:
	var b: Basis = GentleUtil.yaw_to(dir)
	var xf: Transform3D = Transform3D(b, p)
	kit.capsule(xf * Vector3(0.0, 0.0, -0.18), xf * Vector3(0.0, 0.0, 0.18), 0.05, GentleUtil.gl("navy"), 4, 2)
	for s: float in [-1.0, 1.0]:
		kit.tri_flat(xf * Vector3(s * 0.04, 0.02, -0.1), xf * Vector3(s * 0.6, 0.22, -0.28), xf * Vector3(s * 0.55, 0.1, 0.05), GentleUtil.gl(hue), Vector3.UP)
		kit.tri_flat(xf * Vector3(s * 0.04, 0.02, -0.1), xf * Vector3(s * 0.6, 0.22, -0.28), xf * Vector3(s * 0.55, 0.1, 0.05), GentleUtil.gl(hue), Vector3.DOWN)
		kit.tri_flat(xf * Vector3(s * 0.04, 0.0, 0.0), xf * Vector3(s * 0.45, 0.1, 0.05), xf * Vector3(s * 0.3, 0.06, 0.38), GentleUtil.gl("yellow"), Vector3.UP)
		kit.tri_flat(xf * Vector3(s * 0.04, 0.0, 0.0), xf * Vector3(s * 0.45, 0.1, 0.05), xf * Vector3(s * 0.3, 0.06, 0.38), GentleUtil.gl("yellow"), Vector3.DOWN)


static func _mushroom(kit: MeshKit, p: Vector3, h: float, r: float, cap: Color) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(r * 0.42, 0.0), Vector2(r * 0.3, h * 0.5), Vector2(r * 0.28, h)]), 7, GentleUtil.gl("warm"), true)
	kit.dome(p + Vector3(0.0, h * 0.9, 0.0), r, cap, 10, 3, 0.62, true)
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + p.x
		var rr: float = r * 0.62
		kit.sphere(p + Vector3(cos(a) * rr, h * 0.9 + r * 0.4, sin(a) * rr), r * 0.13, GentleUtil.gl("white"), 4, 2, true, Vector3(1.0, 0.5, 1.0))
	kit.sphere(p + Vector3(0.0, h * 0.9 + r * 0.6, 0.0), r * 0.15, GentleUtil.gl("white"), 4, 2, true, Vector3(1.0, 0.5, 1.0))


static func _hills(kit: MeshKit) -> void:
	var specs: Array = [[6.95, 0.0, 0.85, 1.0], [-6.95, 0.0, 0.85, 1.1], [0.0, 6.95, 0.8, 0.9], [0.0, -6.95, 0.85, 1.2], [6.2, 6.2, 1.6, 1.9], [-6.2, 6.2, 1.5, 1.6], [6.2, -6.2, 1.55, 1.8], [-6.2, -6.2, 1.6, 2.0], [7.0, 3.4, 0.75, 0.85], [-7.0, -3.4, 0.75, 0.9], [3.4, -7.0, 0.75, 0.9], [-3.4, 7.0, 0.75, 0.8]]
	var si: int = 0
	for s: Array in specs:
		si += 1
		if si % 2 == 0:
			continue
		var c: Vector3 = Vector3(float(s[0]), 0.3, float(s[1]))
		kit.dome(c, float(s[2]), GentleUtil.gl("grass2"), 10, 4, float(s[3]) / float(s[2]), true)
	# Mushrooms, big on the corner hills and small round the apple.
	_mushroom(kit, Vector3(5.9, 1.7, 5.4), 1.2, 0.9, GentleUtil.gl("red"))
	_mushroom(kit, Vector3(-6.2, 1.6, 6.2), 1.5, 1.1, GentleUtil.gl("orange"))
	_mushroom(kit, Vector3(6.3, 1.9, -6.1), 1.4, 1.0, GentleUtil.gl("magenta"))
	_mushroom(kit, Vector3(-5.9, 2.0, -6.4), 1.6, 1.15, GentleUtil.gl("red"))
	_mushroom(kit, Vector3(6.8, 1.0, 0.1), 0.8, 0.55, GentleUtil.gl("coral"))
	_mushroom(kit, Vector3(-3.4, 0.32, 3.4), 0.7, 0.5, GentleUtil.gl("red"))
	_mushroom(kit, Vector3(3.0, 0.32, -3.2), 0.6, 0.42, GentleUtil.gl("orange"))
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + 0.3
		U.tuft(kit, Vector3(cos(a) * 3.7, 0.32, sin(a) * 3.7), 0.7, GentleUtil.gl("leaf2"), GentleUtil.gl("leaf"))
		U.sunflower(kit, Vector3(cos(a + 0.4) * 7.3, 0.3, sin(a + 0.4) * 7.3), 0.7 + 0.2 * float(i % 3), 0.28, GentleUtil.gl("pink") if i % 2 == 0 else GentleUtil.gl("white"), GentleUtil.gl("yellow"), GentleUtil.gl("leaf"), 0.5)


## Four big leaves held over the track on curved stems.
static func _leaves(kit: MeshKit) -> void:
	for i: int in 4:
		if i % 2 == 1:
			continue
		var a: float = PI * 0.5 * float(i) + 0.55
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-d.z, 0.0, d.x)
		var outer: Vector3 = d * 7.2
		var yaw: float = atan2(-d.z, d.x)
		# Two stems rise from the grass on each side of the track and bend over.
		for s: float in [-1.0, 1.0]:
			GentleUtil.rod(kit, outer + side * s * 1.1 + Vector3(0.0, 0.3, 0.0), outer + side * s * 1.1 - d * 0.3 + Vector3(0.0, 6.4, 0.0), 0.09, GentleUtil.gl("leaf"), 5)
		var hue: Color = GentleUtil.gl("leaf") if i % 2 == 0 else GentleUtil.gl("leaf2")
		# The leaf lies from the outer stems back over the track, tilted a little.
		var from: Vector3 = outer - d * 0.2 + Vector3(0.0, 6.45, 0.0)
		kit.extrude(U.leaf_outline(-4.2, 3.0), 0.0, 0.07, hue, Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), from + Vector3(0.0, 0.0, 0.0)))
		var vein: Vector3 = from + d * -3.9
		GentleUtil.rod(kit, from + Vector3(0.0, 0.1, 0.0), vein + Vector3(0.0, 0.1, 0.0), 0.04, GentleUtil.gl("lime"), 4)
		for k: int in 3:
			var vt: float = 0.25 + 0.2 * float(k)
			var vp: Vector3 = from + d * (-4.2 * vt) + Vector3(0.0, 0.1, 0.0)
			for s2: float in [-1.0, 1.0]:
				GentleUtil.rod(kit, vp, vp + d * -0.7 + side * s2 * 0.8, 0.025, GentleUtil.gl("lime"), 3)
		# A dew drop hangs from the tip of the leaf, glowing at night.
		GentleUtil.bulb(kit, from + d * -4.1 + Vector3(0.0, -0.18, 0.0), 0.12, GentleUtil.gw("mint"))


static func _rotor(kit: MeshKit) -> void:
	# Nothing rides the ground rail but the segments: a thin ring joins their feet so
	# the turning frame reads as one.
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), TRACK_R, 0.05, 40, 3, GentleUtil.mt("gold"))


## One segment, facing local -Z, origin on the track at its middle. A head has a face,
## a tail a pointed tip.
static func _segment(kit: MeshKit, body: Color, head: bool, tail: bool) -> void:
	var cy: float = 0.8
	var rx: float = 1.05 if head else 1.0
	var ry: float = 0.85 if head else 0.72
	var rz: float = 1.2
	kit.sphere(Vector3(0.0, cy, 0.0), 1.0, body, 11, 6, true, Vector3(rx, ry, rz))
	# A band round the middle and spots on the flanks.
	kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, cy - 0.02, 0.0)), 1.0, 0.07, GentleUtil.gl("navy"), 10, 3)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.55, 0.55]:
			kit.sphere(Vector3(s * rx * 0.93, cy + 0.05, z), 0.17, GentleUtil.gl("red"), 5, 2, true, Vector3(0.4, 1.0, 1.0))
		# Little orange feet under the body.
		for z2: float in [-0.5, 0.5]:
			kit.sphere(Vector3(s * 0.58, 0.18, z2), 0.2, GentleUtil.gl("orange"), 5, 3, true, Vector3(1.0, 0.8, 1.2))
	var top: float = cy + ry
	# Two seat pads on the back.
	for s2: float in [-1.0, 1.0]:
		kit.block(Vector3(s2 * 0.42 - 0.27, top - 0.14, -0.12 if not head else 0.0), Vector3(s2 * 0.42 + 0.27, top - 0.04, 0.55), GentleUtil.gl("yellow"), 0.0)
	if head:
		_face(kit, cy, rx, ry, rz)
	if tail:
		kit.cylinder(Vector3(0.0, cy - 0.1, rz * 0.9), Vector3(0.0, cy + 0.15, rz + 0.75), 0.5, 0.0, 8, body, true, true)
		kit.sphere(Vector3(0.0, cy + 0.2, rz + 0.8), 0.14, GentleUtil.gw("yellow"), 5, 3, true)


static func _face(kit: MeshKit, cy: float, rx: float, ry: float, rz: float) -> void:
	for s: float in [-1.0, 1.0]:
		var ep: Vector3 = Vector3(s * 0.46, cy + 0.42, -rz * 0.78)
		kit.sphere(ep, 0.3, GentleUtil.gl("white"), 8, 4, true)
		kit.sphere(ep + Vector3(s * 0.03, -0.02, -0.18), 0.17, GentleUtil.gl("navy"), 6, 3, true)
		kit.sphere(ep + Vector3(s * 0.03 + 0.06, 0.05, -0.27), 0.05, GentleUtil.gw("white"), 4, 2, true)
		kit.sphere(Vector3(s * 0.75, cy - 0.12, -rz * 0.72), 0.14, GentleUtil.gl("blush"), 5, 2, true)
		# Antennae curl up and forward, ending in glowing balls.
		var a0: Vector3 = Vector3(s * 0.3, cy + ry * 0.92, -0.6)
		var a1: Vector3 = Vector3(s * 0.55, cy + ry + 0.8, -0.8)
		var a2: Vector3 = Vector3(s * 0.7, cy + ry + 1.15, -1.3)
		GentleUtil.rod(kit, a0, a1, 0.05, GentleUtil.gl("navy"), 4)
		GentleUtil.rod(kit, a1, a2, 0.045, GentleUtil.gl("navy"), 4)
		kit.sphere(a2, 0.14, GentleUtil.gw("yellow"), 6, 3, true)
	var last: Vector3 = Vector3.ZERO
	for i: int in 7:
		var x: float = -0.5 + 1.0 * float(i) / 6.0
		var p: Vector3 = Vector3(x, cy - 0.12 - 0.17 * (1.0 - pow(x / 0.5, 2.0)), -rz * 0.8 + x * x * 0.4 - 0.12)
		if i > 0:
			GentleUtil.rod(kit, last, p, 0.04, GentleUtil.gl("red"), 4)
		last = p
	kit.sphere(Vector3(0.0, cy + 0.08, -rz * 0.97), 0.13, GentleUtil.gl("orange"), 5, 3, true)


static func _paint_with(body: Color) -> Array[Color]:
	return [body, GentleUtil.gl("red"), GentleUtil.gl("yellow"), GentleUtil.gl("grass")]
