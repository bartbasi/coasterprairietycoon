# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Circus tent, 4 by 4 tiles, a show. Coral red, sun yellow and royal blue with
## white and gold. A two tier big top with a scalloped skirt, pennants and
## bunting all round, a star on the peak, a bulb arch over the door, an
## elephant balancing on a ball and a bunch of balloons. No seats.

const WALL_R: float = 6.9
const WALL_H: float = 3.3


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_plaza(kit)
	_tent(kit)
	_door(kit)
	_ring(kit)
	_back(kit)
	_wagon(kit, Vector3(-5.6, 0.2, -5.0))
	_cannon(kit, Vector3(5.6, 0.2, -5.0))
	_lanterns(kit)
	# The elephant rocks on its ball, the balloons bob and the star on the peak
	# turns. All three keep moving while the ride waits.
	var ep: Vector3 = Vector3(5.2, 0.2, 5.3)
	var ek: MeshKit = _elephant(kit, ep)
	var ei: int = ContentUtil.add_part(result, ek, Transform3D(Basis.IDENTITY, ep + Vector3(0.0, 1.6, 0.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.25, 0.1, 0.0)
	ContentUtil.set_idle(result, ei, 1.0)
	var bk: MeshKit = MeshKit.new()
	_balloons(bk, Vector3.ZERO)
	var bi: int = ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, Vector3(-5.6, 0.2, 5.4)), -1, "bob", Vector3.UP, 0.3, 0.25, 0.0)
	ContentUtil.set_idle(result, bi, 1.0)
	var sk: MeshKit = MeshKit.new()
	GentleUtil.star(sk, Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, 1.0), 0.8, 0.1, GentleUtil.gw("yellow"))
	GentleUtil.star(sk, Vector3(-0.05, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 0.8, 0.1, GentleUtil.gw("yellow"))
	var peak: float = 0.32 + WALL_H + 2.6 + 1.5 + 3.4
	var si: int = ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, Vector3(0.0, peak + 1.7, 0.0)), -1, "spin", Vector3.UP, 0.25, 1.0, 0.0)
	ContentUtil.set_idle(result, si, 1.0)
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, -0.4), Vector3(6.6, 0.2, -1.5)), GentleUtil.gl("royal"), GentleUtil.gl("red"), GentleUtil.gl("yellow"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	# Lights reach 9 m, so they sit near the middle: one pool round the tent.
	result.lights = [Vector3(0.0, 4.5, 0.0), Vector3(0.0, 3.0, 4.8), Vector3(-4.2, 3.0, -2.5), Vector3(4.2, 3.0, -2.5), Vector3(0.0, 3.0, -4.6), Vector3(-4.2, 3.0, 2.5)]
	return ContentUtil.finish(result, kit)


static func _plaza(kit: MeshKit) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), Vector3(7.95, 0.1, 7.95), GentleUtil.c("yellow"))
	for i: int in 16:
		for j: int in 16:
			var x: float = -7.5 + float(i)
			var z: float = -7.5 + float(j)
			if x * x + z * z < 7.2 * 7.2 or (i + j) % 2 == 1:
				continue
			GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.205, z)), Vector3(0.5, 0.005, 0.5), GentleUtil.c("warm"))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), PackedVector2Array([Vector2(7.3, 0.0), Vector2(7.3, 0.12), Vector2(0.0, 0.12)]), 24, GentleUtil.gl("royal"), false)


static func _tent(kit: MeshKit) -> void:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.c("red"), GentleUtil.c("warm")])
	var y0: float = 0.32
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y0, 0.0)), PackedVector2Array([Vector2(WALL_R, 0.0), Vector2(WALL_R, WALL_H)]), 24, GentleUtil.c("red"), false, 0.0, stripes)
	# Lit arched windows round the wall, so the whole tent glows at night.
	for w: int in 14:
		var aw: float = TAU * (float(w) + 0.5) / 14.0
		if absf(sin(aw)) > 0.8 and absf(cos(aw)) < 0.5:
			continue
		var wo: Vector3 = Vector3(cos(aw), 0.0, sin(aw))
		GentleUtil.flat_shape(kit, _arch(1.0, 1.9), Vector3(wo.x * (WALL_R + 0.02), y0 + 0.5, wo.z * (WALL_R + 0.02)), wo, 0.1, GentleUtil.gw("orange"), Vector3.UP)
	# The skirt, sloping up to the upper drum.
	var top: float = y0 + WALL_H
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, top, 0.0)), PackedVector2Array([Vector2(WALL_R + 0.6, 0.0), Vector2(WALL_R, 0.15), Vector2(3.2, 2.6)]), 24, GentleUtil.c("red"), false, 0.0, stripes)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, top, 0.0)), WALL_R + 0.6, 0.12, 24, 5, GentleUtil.mt("gold"))
	GentleUtil.scallops(kit, top, WALL_R + 0.6, 24, 0.7, [GentleUtil.gl("yellow"), GentleUtil.gl("royal")], 0.1)
	# Upper drum with a band of yellow, then the peaked cone.
	var d0: float = top + 2.6
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, d0, 0.0)), PackedVector2Array([Vector2(3.2, 0.0), Vector2(3.2, 1.5)]), 16, GentleUtil.c("yellow"), false, 0.0, PackedColorArray([GentleUtil.c("yellow"), GentleUtil.c("warm")]))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, d0, 0.0)), 3.2, 0.1, 16, 5, GentleUtil.mt("gold"))
	var d1: float = d0 + 1.5
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, d1, 0.0)), PackedVector2Array([Vector2(3.6, 0.0), Vector2(3.2, 0.12), Vector2(0.3, 3.4)]), 16, GentleUtil.c("red"), false, 0.0, stripes)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, d1, 0.0)), 3.6, 0.1, 16, 5, GentleUtil.mt("gold"))
	GentleUtil.scallops(kit, d1, 3.6, 16, 0.5, [GentleUtil.gl("royal"), GentleUtil.gl("yellow")], 0.08)
	var peak: float = d1 + 3.4
	GentleUtil.rod(kit, Vector3(0.0, peak, 0.0), Vector3(0.0, peak + 1.8, 0.0), 0.08, GentleUtil.mt("gold"), 5)
	kit.sphere(Vector3(0.0, peak + 0.1, 0.0), 0.28, GentleUtil.mt("gold"), 8, 5, true)
	GentleUtil.pennant(kit, Vector3(0.0, peak + 1.3, 0.0), Vector3(1.0, 0.0, 0.0), 1.6, 0.6, GentleUtil.c("royal"))
	# Glowing arched slits round the upper drum, so the tent glows from inside.
	for k: int in 10:
		var ak: float = TAU * (float(k) + 0.5) / 10.0
		var out: Vector3 = Vector3(cos(ak), 0.0, sin(ak))
		GentleUtil.flat_shape(kit, _arch(0.7, 1.05), Vector3(out.x * 3.22, d0 + 0.25, out.z * 3.22), out, 0.08, GentleUtil.gw("orange"), Vector3.UP)
	# A ring of bulbs on the upper cone edge.
	for i: int in 16:
		var a: float = TAU * (float(i) + 0.5) / 16.0
		GentleUtil.bulb(kit, Vector3(cos(a) * 3.65, d1 - 0.35, sin(a) * 3.65), 0.12, GentleUtil.gw("yellow"))


# The door: a dark opening, a gold arch with bulbs, a star and carpet.
static func _door(kit: MeshKit) -> void:
	var z: float = WALL_R + 0.05
	GentleUtil.flat_shape(kit, _arch(3.0, 3.1), Vector3(0.0, 0.32, z), Vector3(0.0, 0.0, 1.0), 0.2, GentleUtil.gl("navy"))
	GentleUtil.flat_shape(kit, _arch(2.3, 2.7), Vector3(0.0, 0.32, z + 0.1), Vector3(0.0, 0.0, 1.0), 0.16, GentleUtil.gw("orange"))
	var s: MeshKit = MeshKit.new()
	GentleUtil.arc_xy(s, Vector3(0.0, 1.9, 0.0), 1.75, 0.0, 180.0, 14, 0.14, GentleUtil.mt("gold"))
	kit.append_kit(s, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, z + 0.3)))
	for i: int in 13:
		var a: float = PI * float(i) / 12.0
		GentleUtil.bulb(kit, Vector3(cos(a) * 1.95, 0.32 + 1.9 + sin(a) * 1.95, z + 0.32), 0.1, GentleUtil.gw("white" if i % 2 == 0 else "yellow"))
	for sx: float in [-1.75, 1.75]:
		GentleUtil.rod(kit, Vector3(sx, 0.32, z + 0.3), Vector3(sx, 2.22, z + 0.3), 0.14, GentleUtil.mt("gold"), 6)
	GentleUtil.star(kit, Vector3(0.0, 0.32 + 4.3, z + 0.35), Vector3(0.0, 0.0, 1.0), 0.7, 0.12, GentleUtil.gw("yellow"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, z + 1.0)), Vector3(1.0, 0.015, 1.1), GentleUtil.gl("red"))
	for sx2: float in [-1.4, 1.4]:
		for dz: float in [0.3, 1.9]:
			GentleUtil.rod(kit, Vector3(sx2, 0.3, z + dz), Vector3(sx2, 1.0, z + dz), 0.05, GentleUtil.mt("gold"), 5)
			kit.sphere(Vector3(sx2, 1.05, z + dz), 0.09, GentleUtil.mt("gold"), 5, 3, true)
		GentleUtil.rod(kit, Vector3(sx2, 0.95, z + 0.3), Vector3(sx2, 0.95, z + 1.9), 0.035, GentleUtil.gl("red"), 4)


# The back: a stage flap with a gold arch, a lit star, bulbs and two lamps.
static func _back(kit: MeshKit) -> void:
	var z: float = -(WALL_R + 0.05)
	GentleUtil.flat_shape(kit, _arch(2.2, 2.6), Vector3(0.0, 0.32, z), Vector3(0.0, 0.0, -1.0), 0.2, GentleUtil.gl("navy"))
	GentleUtil.flat_shape(kit, _arch(1.7, 2.2), Vector3(0.0, 0.32, z - 0.1), Vector3(0.0, 0.0, -1.0), 0.16, GentleUtil.gw("orange"))
	for i: int in 9:
		var a: float = PI * float(i) / 8.0
		GentleUtil.bulb(kit, Vector3(cos(a) * 1.5, 0.32 + 1.8 + sin(a) * 1.5, z - 0.3), 0.1, GentleUtil.gw("white" if i % 2 == 0 else "yellow"))
	GentleUtil.star(kit, Vector3(0.0, 0.32 + 3.9, z - 0.3), Vector3(0.0, 0.0, -1.0), 0.6, 0.12, GentleUtil.gw("yellow"))
	for sx: float in [-2.6, 2.6]:
		GentleUtil.lamp(kit, Vector3(sx, 0.32, z - 0.6), 2.4, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))


static func _arch(w: float, h: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([Vector2(-w * 0.5, 0.0), Vector2(w * 0.5, 0.0)])
	var cy: float = h - w * 0.5
	for i: int in 7:
		var t: float = PI * float(i) / 6.0
		out.append(Vector2(cos(t) * w * 0.5, cy + sin(t) * w * 0.5))
	return out


# Pennant poles and bunting all round the skirt.
static func _ring(kit: MeshKit) -> void:
	var top: float = 0.32 + WALL_H
	var pcols: Array[String] = ["yellow", "royal", "white"]
	var posts: Array[Vector3] = []
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0 + TAU / 24.0
		var base: Vector3 = Vector3(cos(a) * (WALL_R + 0.55), top + 0.1, sin(a) * (WALL_R + 0.55))
		GentleUtil.flag_pole(kit, base, 1.8, GentleUtil.tangent(a), GentleUtil.c(pcols[i % 3]), GentleUtil.mt("gold"))
		posts.append(base + Vector3(0.0, 1.5, 0.0))
	var bun: Array[Color] = [GentleUtil.c("red"), GentleUtil.c("yellow"), GentleUtil.c("royal"), GentleUtil.c("white")]
	for i2: int in 12:
		GentleUtil.bunting(kit, posts[i2], posts[(i2 + 1) % 12], 6, 0.5, 0.3, bun)


static func _elephant(kit: MeshKit, p: Vector3) -> MeshKit:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("red"), GentleUtil.gl("warm"), GentleUtil.gl("yellow"), GentleUtil.gl("warm")])
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in 9:
		var phi: float = PI * float(j) / 8.0
		prof.append(Vector2(0.8 * sin(phi), 0.8 - 0.8 * cos(phi)))
	kit.lathe(Transform3D(Basis.IDENTITY, p), prof, 12, GentleUtil.gl("red"), true, 0.0, stripes)
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.1, 0.0)), Vector3(0.9, 0.1, 0.9), GentleUtil.gl("royal"))
	# The elephant, facing the camera (south).
	var blue: Color = GentleUtil.gl("sky")
	var yaw: Basis = Basis(Vector3.UP, PI)
	var o: Vector3 = Vector3.ZERO
	var e: MeshKit = MeshKit.new()
	e.sphere(Vector3(0.0, 0.85, 0.0), 1.0, blue, 10, 7, true, Vector3(0.6, 0.62, 0.9))
	e.sphere(Vector3(0.0, 1.25, -0.9), 0.5, blue, 9, 6, true)
	for s: float in [-1.0, 1.0]:
		e.sphere(Vector3(s * 0.55, 1.3, -0.85), 1.0, GentleUtil.gl("pink"), 8, 6, true, Vector3(0.07, 0.45, 0.4))
		e.sphere(Vector3(s * 0.2, 1.38, -1.35), 0.06, GentleUtil.gl("navy"), 5, 4, true)
		e.cylinder(Vector3(s * 0.22, 0.98, -1.28), Vector3(s * 0.3, 0.72, -1.62), 0.06, 0.0, 5, GentleUtil.gl("white"), false, true)
		for z2: float in [-0.5, 0.5]:
			e.cylinder(Vector3(s * 0.35, 0.7, z2), Vector3(s * 0.35, 0.0, z2 + (0.1 if z2 < 0.0 else -0.1)), 0.2, 0.18, 6, blue, true, true)
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	var path: Array[Vector3] = [Vector3(0.0, 1.05, -1.35), Vector3(0.0, 0.7, -1.75), Vector3(0.0, 0.4, -1.85), Vector3(0.0, 0.3, -2.1), Vector3(0.0, 0.55, -2.35), Vector3(0.0, 0.95, -2.3)]
	for q: Vector3 in path:
		pts.append(q)
		rights.append(Vector3.RIGHT)
		ups.append(Vector3.UP)
	e.sweep(pts, rights, ups, MeshKit.ring_shape(0.15, 6), Vector2.ZERO, blue, true)
	e.cylinder(Vector3(0.0, 1.5, -0.95), Vector3(0.0, 2.25, -1.0), 0.3, 0.0, 8, GentleUtil.gl("coral"), true, true)
	e.sphere(Vector3(0.0, 2.28, -1.0), 0.1, GentleUtil.gl("yellow"), 6, 4, true)
	e.cylinder(Vector3(0.0, 0.95, 0.85), Vector3(0.0, 0.55, 1.05), 0.06, 0.03, 4, blue, false, true)
	e.transform_from(0, Transform3D(yaw, Vector3.ZERO))
	return e


static func _balloons(kit: MeshKit, p: Vector3) -> void:
	var _unused: Vector3 = p
	p = Vector3.ZERO
	kit.sphere(p + Vector3(0.0, 0.15, 0.0), 0.28, GentleUtil.mt("gold"), 7, 5, true)
	var tones: Array[String] = ["red", "yellow", "sky", "magenta", "mint", "orange", "coral"]
	for i: int in 7:
		var a: float = TAU * float(i) / 7.0
		var h: float = 3.6 + 0.5 * float(i % 3)
		var top: Vector3 = p + Vector3(cos(a) * 0.9, h, sin(a) * 0.9)
		GentleUtil.rod(kit, p + Vector3(0.0, 0.3, 0.0), top - Vector3(0.0, 0.65, 0.0), 0.012, GentleUtil.c("warm"), 3)
		kit.sphere(top, 0.62, GentleUtil.gl(tones[i]), 9, 7, true, Vector3(0.85, 1.0, 0.85))
		kit.cylinder(top - Vector3(0.0, 0.62, 0.0), top - Vector3(0.0, 0.76, 0.0), 0.08, 0.02, 4, GentleUtil.gl(tones[i]), false, true)


## A striped circus wagon: a box body, a round roof, wheels, a glowing window and
## a step.
static func _wagon(kit: MeshKit, p: Vector3) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, 0.7), p)
	var w: MeshKit = MeshKit.new()
	for i: int in 6:
		GentleUtil.bx(w, Transform3D(Basis.IDENTITY, Vector3(-1.25 + 0.5 * float(i), 1.35, 0.0)), Vector3(0.25, 0.75, 0.95), GentleUtil.c("red" if i % 2 == 0 else "warm"))
	GentleUtil.bx(w, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)), Vector3(1.6, 0.12, 1.0), GentleUtil.mt("gold"))
	w.lathe(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -PI * 0.5), Vector3(-1.5, 2.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.8, 1.0), Vector2(0.55, 2.0), Vector2(0.0, 3.0)]), 8, GentleUtil.c("yellow"), true)
	GentleUtil.flat_shape(w, _arch(0.8, 0.9), Vector3(0.0, 1.0, 0.96), Vector3(0.0, 0.0, 1.0), 0.08, GentleUtil.gw("orange"))
	GentleUtil.star(w, Vector3(0.0, 1.6, 0.97), Vector3(0.0, 0.0, 1.0), 0.28, 0.05, GentleUtil.gw("yellow"))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			w.cylinder(Vector3(sx * 1.0, 0.5, sz * 1.0), Vector3(sx * 1.0, 0.5, sz * 1.12), 0.5, 0.5, 10, GentleUtil.c("royal"), true, false)
			w.cylinder(Vector3(sx * 1.0, 0.5, sz * 1.12), Vector3(sx * 1.0, 0.5, sz * 1.16), 0.15, 0.15, 6, GentleUtil.mt("gold"), true, false)
	kit.append_kit(w, xf)


## A circus cannon on a cart. The barrel is striped, the muzzle shows a star.
static func _cannon(kit: MeshKit, p: Vector3) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, -2.4), p)
	var c: MeshKit = MeshKit.new()
	GentleUtil.bx(c, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)), Vector3(1.0, 0.15, 0.55), GentleUtil.c("royal"))
	for s: float in [-1.0, 1.0]:
		c.cylinder(Vector3(0.1, 0.65, s * 0.6), Vector3(0.1, 0.65, s * 0.72), 0.65, 0.65, 12, GentleUtil.c("red"), true, false)
		c.cylinder(Vector3(0.1, 0.65, s * 0.72), Vector3(0.1, 0.65, s * 0.78), 0.2, 0.2, 6, GentleUtil.mt("gold"), true, false)
	var dir: Vector3 = Vector3(cos(0.7), sin(0.7), 0.0)
	var base: Vector3 = Vector3(-0.8, 0.95, 0.0)
	c.cylinder(base, base + dir * 1.6, 0.42, 0.34, 10, GentleUtil.c("yellow"), true, true)
	c.cylinder(base + dir * 0.5, base + dir * 0.75, 0.46, 0.46, 10, GentleUtil.c("red"), true, true)
	c.cylinder(base + dir * 1.1, base + dir * 1.35, 0.4, 0.4, 10, GentleUtil.c("royal"), true, true)
	c.cylinder(base + dir * 1.6, base + dir * 1.64, 0.3, 0.3, 10, GentleUtil.gw("orange"), true, false)
	c.sphere(base + dir * 2.0, 0.28, GentleUtil.gw("yellow"), 6, 4, true)
	kit.append_kit(c, xf)


## Lamp posts round the tent, except at the door, so the tent has a lit ring.
static func _lanterns(kit: MeshKit) -> void:
	for i: int in 10:
		var a: float = TAU * (float(i) + 0.5) / 10.0 + 0.2
		var q: Vector3 = Vector3(cos(a) * 7.7, 0.0, sin(a) * 7.7)
		if q.z > 5.2 and absf(q.x) < 4.0:
			continue
		if q.x > 4.2 and q.z > 3.8 or q.x < -4.2 and q.z > 3.8 or q.x > 4.5 and q.z < -3.5 or q.x < -4.5 and q.z < -3.5:
			continue
		GentleUtil.lamp(kit, Vector3(q.x, 0.2, q.z), 2.4, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
