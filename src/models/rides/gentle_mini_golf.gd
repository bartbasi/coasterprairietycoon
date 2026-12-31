# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Mini golf, 4 by 4 tiles, walk through. Lime felt, sun yellow and sky blue
## with coral, white and gold. A winding course with colored bumper boards, a
## windmill whose sails turn, a smoking volcano, a whale you putt into, a
## lighthouse, palms and flags. No seats.

const TOP: float = 0.3


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_course(kit)
	_edges(kit)
	_windmill(kit, Vector3(0.0, TOP, -5.6))
	_volcano(result, kit, Vector3(-2.2, TOP, -1.9))
	_whale(result, kit, Vector3(1.6, TOP, 1.8))
	_lighthouse(result, kit, Vector3(-3.0, TOP, 5.5))
	_extras(kit)
	_clubhouse(kit, Vector3(-3.3, TOP, 7.2))
	_lamps(kit)
	var sails: MeshKit = MeshKit.new()
	_sails(sails)
	sails.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.3, 1.3, 1.3)), Vector3.ZERO))
	var si: int = ContentUtil.add_part(result, sails, Transform3D(Basis.IDENTITY, Vector3(0.0, TOP + 5.2, -4.3)), -1, "spin", Vector3(0.0, 0.0, 1.0), 0.8, 0.0, 0.0)
	ContentUtil.set_idle(result, si, 1.0)
	result.lights = [Vector3(0.0, 5.0, -4.4), Vector3(-3.0, 6.0, 5.5), Vector3(-2.2, 4.2, -1.9), Vector3(1.6, 3.0, 1.8), Vector3(-3.3, 2.5, 7.0), Vector3(5.5, 2.5, 0.0)]
	return ContentUtil.finish(result, kit)


static func _course(kit: MeshKit) -> void:
	# A coral frame with a white rim and a teal felt bed, so the course stands
	# out from the grass. The lanes are bright lime on top of it.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), Vector3(7.95, 0.12, 7.95), GentleUtil.c("coral"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.245, 0.0)), Vector3(7.95, 0.01, 7.95), GentleUtil.gl("white"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.26, 0.0)), Vector3(7.5, 0.02, 7.5), GentleUtil.c("teal"))
	var zc: Array[float] = [-5.6, -1.9, 1.8, 5.5]
	for z: float in zc:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.29, z)), Vector3(6.6, 0.025, 1.1), GentleUtil.c("lime"))
		# Mowing stripes on the felt.
		for i: int in 6:
			GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-5.5 + 2.2 * float(i), 0.318, z)), Vector3(0.55, 0.004, 1.1), GentleUtil.c("leaf2"))
	# Connectors: right, left, right.
	for c: Vector3 in [Vector3(5.5, 0.29, -3.75), Vector3(-5.5, 0.29, -0.05), Vector3(5.5, 0.29, 3.65)]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, c), Vector3(1.1, 0.025, 1.95), GentleUtil.c("lime"))
	# Tee mats and holes with flags.
	for t: Vector3 in [Vector3(-5.8, 0.0, -5.6), Vector3(5.8, 0.0, -1.9), Vector3(-5.8, 0.0, 1.8), Vector3(5.8, 0.0, 5.5)]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(t.x, 0.32, t.z)), Vector3(0.45, 0.01, 0.6), GentleUtil.gl("red"))
		kit.sphere(Vector3(t.x, 0.42, t.z), 0.1, GentleUtil.gl("white"), 6, 4, true)
	var flags: Array[String] = ["red", "yellow", "sky", "coral"]
	var holes: Array[Vector3] = [Vector3(4.2, 0.0, -5.6), Vector3(-4.6, 0.0, -1.9), Vector3(4.8, 0.0, 1.8), Vector3(-5.9, 0.0, 5.5)]
	for i2: int in 4:
		var h: Vector3 = holes[i2]
		kit.cylinder(Vector3(h.x, 0.31, h.z), Vector3(h.x, 0.34, h.z), 0.5, 0.5, 12, GentleUtil.gl("navy"), true, false)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(h.x, 0.34, h.z)), 0.52, 0.06, 12, 4, GentleUtil.gw("yellow"))
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(h.x, 0.32, h.z)), 0.75, 0.04, 12, 4, GentleUtil.gl("white"))
		GentleUtil.flag_pole(kit, Vector3(h.x, 0.3, h.z), 3.0, Vector3(1.0, 0.0, 0.3).normalized(), GentleUtil.c(flags[i2]), GentleUtil.mt("gold"))


# Colored bumper boards along the lane edges.
static func _edges(kit: MeshKit) -> void:
	var tones: Array[String] = ["white", "coral", "white", "sky", "white", "yellow"]
	var runs: Array[Array] = [
		[Vector3(-6.7, 0, -6.7), Vector3(6.7, 0, -6.7)],
		[Vector3(-6.7, 0, -4.5), Vector3(4.4, 0, -4.5)],
		[Vector3(-6.7, 0, -3.0), Vector3(4.4, 0, -3.0)],
		[Vector3(-4.4, 0, -0.8), Vector3(6.7, 0, -0.8)],
		[Vector3(-4.4, 0, 0.7), Vector3(6.7, 0, 0.7)],
		[Vector3(-6.7, 0, 2.9), Vector3(4.4, 0, 2.9)],
		[Vector3(-6.7, 0, 4.4), Vector3(4.4, 0, 4.4)],
		[Vector3(-6.7, 0, 6.7), Vector3(6.7, 0, 6.7)],
		[Vector3(6.7, 0, -6.7), Vector3(6.7, 0, -0.8)],
		[Vector3(4.4, 0, -4.5), Vector3(4.4, 0, -3.0)],
		[Vector3(-6.7, 0, -3.0), Vector3(-6.7, 0, -6.7)],
		[Vector3(-6.7, 0, -0.8), Vector3(-6.7, 0, 0.7)],
		[Vector3(-4.4, 0, -0.8), Vector3(-4.4, 0, 0.7)],
		[Vector3(6.7, 0, 0.7), Vector3(6.7, 0, 6.7)],
		[Vector3(4.4, 0, 2.9), Vector3(4.4, 0, 4.4)],
		[Vector3(-6.7, 0, 4.4), Vector3(-6.7, 0, 6.7)],
		[Vector3(-6.7, 0, 2.9), Vector3(-6.7, 0, 0.7)],
	]
	var idx: int = 0
	for r: Array in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var segs: int = maxi(1, int(round(a.distance_to(b) / 1.8)))
		for k: int in segs:
			var p0: Vector3 = a.lerp(b, float(k) / float(segs))
			var p1: Vector3 = a.lerp(b, float(k + 1) / float(segs))
			var mid: Vector3 = (p0 + p1) * 0.5
			var d: Vector3 = p1 - p0
			var half: Vector3 = Vector3(d.length() * 0.5 - 0.02, 0.22, 0.12)
			var basis: Basis = Basis(Vector3.UP, 0.0 if absf(d.x) > absf(d.z) else PI * 0.5)
			GentleUtil.bx(kit, Transform3D(basis, Vector3(mid.x, TOP + 0.2, mid.z)), half, GentleUtil.c(tones[idx % tones.size()]) if tones[idx % tones.size()] == "coral" else GentleUtil.gl(tones[idx % tones.size()]))
			idx += 1


static func _windmill(kit: MeshKit, p: Vector3) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(1.6, 0.0), Vector2(1.25, 0.3), Vector2(0.95, 5.2), Vector2(1.1, 5.3), Vector2(0.0, 5.3)]), 8, GentleUtil.c("warm"), false, PI / 8.0, PackedColorArray([GentleUtil.c("warm"), GentleUtil.c("warm"), GentleUtil.c("pink"), GentleUtil.c("warm")]))
	kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, 5.25, 0.0)), PackedVector2Array([Vector2(1.3, 0.0), Vector2(0.0, 1.9)]), 8, GentleUtil.gl("red"), false, PI / 8.0)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 5.26, 0.0)), 1.2, 0.07, 8, 5, GentleUtil.mt("gold"))
	# The tunnel for the ball through the foot of the windmill.
	GentleUtil.flat_shape(kit, _arch(1.5, 1.5), p + Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 1.0), 0.15, GentleUtil.gl("navy"))
	GentleUtil.flat_shape(kit, _arch(2.0, 1.9), p + Vector3(0.0, 0.0, 0.95), Vector3(0.0, 0.0, 1.0), 0.1, GentleUtil.gl("yellow"))
	for sy: float in [2.6, 3.6]:
		GentleUtil.flat_shape(kit, _arch(0.5, 0.7), p + Vector3(0.0, sy, 0.9), Vector3(0.0, 0.0, 1.0), 0.1, GentleUtil.gw("yellow"))
	kit.sphere(p + Vector3(0.0, 5.4, 0.9), 0.22, GentleUtil.mt("gold"), 7, 5, true)
	for sx: float in [-1.0, 1.0]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, p + Vector3(sx * 0.9, 0.9, 1.2)), Vector3(0.15, 0.6, 0.15), GentleUtil.gl("yellow"))


# The four sails, turning about the hub (the part pivot).
static func _sails(kit: MeshKit) -> void:
	kit.sphere(Vector3.ZERO, 0.3, GentleUtil.mt("gold"), 8, 5, true)
	for k: int in 4:
		var ang: float = 0.3 + PI * 0.5 * float(k)
		var d: Vector3 = Vector3(-sin(ang), cos(ang), 0.0)
		var basis: Basis = Basis(Vector3(0.0, 0.0, 1.0), ang)
		GentleUtil.rod(kit, d * 0.2, d * 2.8, 0.06, GentleUtil.mt("gold"), 4)
		var side: Vector3 = Vector3(cos(ang), sin(ang), 0.0)
		GentleUtil.bx(kit, Transform3D(basis, d * 1.7 + side * 0.34 + Vector3(0.0, 0.0, 0.0)), Vector3(0.3, 1.0, 0.04), GentleUtil.c("coral") if k % 2 == 0 else GentleUtil.gl("sky"))
		for i: int in 4:
			GentleUtil.bx(kit, Transform3D(basis, d * (0.85 + 0.5 * float(i)) + side * 0.34 + Vector3(0.0, 0.0, 0.05)), Vector3(0.3, 0.02, 0.02), GentleUtil.gl("white"))


static func _arch(w: float, h: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([Vector2(-w * 0.5, 0.0), Vector2(w * 0.5, 0.0)])
	var cy: float = h - w * 0.5
	for i: int in 7:
		var t: float = PI * float(i) / 6.0
		out.append(Vector2(cos(t) * w * 0.5, cy + sin(t) * w * 0.5))
	return out


# A volcano with lava, a glowing crater and smoke.
static func _volcano(result: ModelResult, kit: MeshKit, p: Vector3) -> void:
	var rays: PackedColorArray = PackedColorArray([GentleUtil.c("coral"), GentleUtil.c("orange"), GentleUtil.c("coral"), GentleUtil.c("red")])
	kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(2.1, 0.0), Vector2(1.8, 0.7), Vector2(1.25, 2.0), Vector2(0.85, 3.0), Vector2(0.65, 3.0)]), 12, GentleUtil.c("coral"), true, 0.0, rays)
	kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, 3.0, 0.0)), PackedVector2Array([Vector2(0.65, 0.0), Vector2(0.5, -0.1), Vector2(0.0, -0.1)]), 12, GentleUtil.gw("orange"), false)
	for k: int in 4:
		var a: float = 0.5 + TAU * float(k) / 4.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		GentleUtil.rod(kit, p + d * 0.75 + Vector3(0.0, 2.95, 0.0), p + d * 1.45 + Vector3(0.0, 1.5, 0.0), 0.1, GentleUtil.gw("yellow"), 4)
		GentleUtil.rod(kit, p + d * 1.45 + Vector3(0.0, 1.5, 0.0), p + d * 1.85 + Vector3(0.0, 0.5, 0.0), 0.12, GentleUtil.gw("orange"), 4)
	var smoke: MeshKit = MeshKit.new()
	for i: int in 3:
		smoke.sphere(Vector3(0.1 * float(i), 0.65 * float(i), -0.1 * float(i)), 0.4 + 0.18 * float(i), GentleUtil.c("white"), 8, 5, true)
	var vi: int = ContentUtil.add_part(result, smoke, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 3.6, 0.0)), -1, "bob", Vector3.UP, 0.2, 0.3, 0.0)
	ContentUtil.set_idle(result, vi, 1.0)
	# Rocks with the tunnel for the ball on the lane side.
	GentleUtil.flat_shape(kit, _arch(1.3, 1.3), p + Vector3(0.0, 0.0, 1.95), Vector3(0.0, 0.0, 1.0), 0.12, GentleUtil.gl("navy"))
	for sx: float in [-1.0, 1.0]:
		kit.sphere(p + Vector3(sx * 1.2, 0.35, 1.9), 0.45, GentleUtil.c("stone"), 6, 4, true, Vector3(1.0, 0.8, 1.0))


# A whale with an open mouth, a water spout and a tail.
static func _whale(result: ModelResult, kit: MeshKit, p: Vector3) -> void:
	var blue: Color = GentleUtil.gl("sky")
	kit.sphere(p + Vector3(0.0, 1.2, 0.0), 1.0, blue, 10, 6, true, Vector3(2.7, 1.25, 1.4))
	kit.sphere(p + Vector3(0.4, 0.8, 0.0), 1.0, GentleUtil.gl("white"), 8, 5, true, Vector3(2.4, 0.8, 1.32))
	kit.sphere(p + Vector3(-2.4, 1.7, 0.0), 0.8, blue, 7, 4, true, Vector3(1.5, 0.7, 0.7))
	# Tail rising from the back, with a fluke. It swings a little.
	var tk: MeshKit = MeshKit.new()
	GentleUtil.rod(tk, Vector3.ZERO, Vector3(-1.1, 1.1, 0.0), 0.5, blue, 8)
	var fluke: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.7, 0.6), Vector2(1.5, 0.5), Vector2(1.2, 0.0), Vector2(0.4, -0.2), Vector2(0.0, -0.2)])
	var full: PackedVector2Array = PackedVector2Array()
	for q: Vector2 in fluke:
		full.append(q)
	for i: int in range(fluke.size() - 2, 0, -1):
		full.append(Vector2(-fluke[i].x, fluke[i].y))
	GentleUtil.flat_shape(tk, full, Vector3(-1.25, 1.1, 0.0), Vector3(0.0, 0.0, 1.0), 0.14, blue, Vector3(-0.7, 0.7, 0.0))
	var ti: int = ContentUtil.add_part(result, tk, Transform3D(Basis.IDENTITY, p + Vector3(-2.2, 1.4, 0.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.3, 0.15, 0.0)
	ContentUtil.set_idle(result, ti, 1.0)
	# Mouth, eye, cheek, flipper.
	GentleUtil.flat_shape(kit, _arch(1.4, 1.2), p + Vector3(3.1, 0.4, 0.0), Vector3(1.0, 0.0, 0.0), 0.1, GentleUtil.gl("navy"))
	for s: float in [-1.0, 1.0]:
		kit.sphere(p + Vector3(2.3, 1.7, s * 1.0), 0.26, GentleUtil.gl("white"), 6, 4, true)
		kit.sphere(p + Vector3(2.45, 1.72, s * 1.15), 0.14, GentleUtil.gl("navy"), 6, 4, true)
		kit.sphere(p + Vector3(2.4, 1.1, s * 1.15), 0.2, GentleUtil.gl("pink"), 6, 4, true, Vector3(1.0, 0.8, 0.4))
		kit.sphere(p + Vector3(0.5, 0.7, s * 1.5), 0.6, blue, 6, 3, true, Vector3(1.0, 0.25, 0.5), Basis(Vector3.UP, s * 0.5))
	# The spout bobs up and down.
	var sk: MeshKit = MeshKit.new()
	GentleUtil.rod(sk, Vector3.ZERO, Vector3(0.0, 1.2, 0.0), 0.1, GentleUtil.gs("water"), 5)
	for i2: int in 5:
		var a2: float = TAU * float(i2) / 5.0
		sk.sphere(Vector3(cos(a2) * 0.45, 1.0 + sin(a2 * 2.0) * 0.1, sin(a2) * 0.45), 0.13, GentleUtil.gl("white"), 5, 3, true)
	sk.sphere(Vector3(0.0, 1.4, 0.0), 0.2, GentleUtil.gl("white"), 6, 4, true)
	var pi: int = ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, p + Vector3(1.2, 2.3, 0.0)), -1, "bob", Vector3.UP, 0.35, 0.2, 0.0)
	ContentUtil.set_idle(result, pi, 1.0)


# A tall striped lighthouse. The lamp is lit and its two beams turn.
static func _lighthouse(result: ModelResult, kit: MeshKit, p: Vector3) -> void:
	var h: float = 6.2
	for k: int in 4:
		var y0: float = h * float(k) / 4.0
		var y1: float = h * float(k + 1) / 4.0
		var r0: float = lerpf(1.1, 0.7, float(k) / 4.0)
		var r1: float = lerpf(1.1, 0.7, float(k + 1) / 4.0)
		kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, y0, 0.0)), PackedVector2Array([Vector2(r0, 0.0), Vector2(r1, y1 - y0)]), 10, GentleUtil.gl("red") if k % 2 == 0 else GentleUtil.gl("white"), true)
	kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, h, 0.0)), PackedVector2Array([Vector2(1.0, 0.0), Vector2(1.0, 0.15), Vector2(0.75, 0.2), Vector2(0.0, 0.2)]), 10, GentleUtil.mt("gold"), false)
	GentleUtil.ring_railing(kit, Vector3(p.x, p.y + h + 0.2, p.z), 0.95, 0.5, 8, 0.0, 0.0, GentleUtil.mt("gold"), GentleUtil.mt("gold"))
	kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, h + 0.2, 0.0)), PackedVector2Array([Vector2(0.55, 0.0), Vector2(0.55, 0.8)]), 10, GentleUtil.gw("yellow"), false)
	kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, h + 1.0, 0.0)), PackedVector2Array([Vector2(0.75, 0.0), Vector2(0.0, 0.8)]), 10, GentleUtil.gl("red"), false)
	GentleUtil.flat_shape(kit, _arch(0.7, 1.1), p + Vector3(0.0, 0.0, 1.05), Vector3(0.0, 0.0, 1.0), 0.1, GentleUtil.gl("navy"))
	var bk: MeshKit = MeshKit.new()
	for s: float in [-1.0, 1.0]:
		bk.cylinder(Vector3(s * 0.4, 0.0, 0.0), Vector3(s * 3.2, 0.0, 0.0), 0.12, 0.5, 8, GentleUtil.gw("warm"), false, true)
	var bi: int = ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, p + Vector3(0.0, h + 0.6, 0.0)), -1, "spin", Vector3.UP, 0.3, 1.0, 0.0)
	ContentUtil.set_idle(result, bi, 1.0)


# Palms, a giant golf ball sign and a ticket booth at the entrance.
static func _extras(kit: MeshKit) -> void:
	for pp: Vector3 in [Vector3(7.1, TOP, -3.7), Vector3(-7.1, TOP, 0.1), Vector3(7.1, TOP, 7.0)]:
		var top: Vector3 = pp + Vector3(0.5, 3.4, 0.0)
		kit.cylinder(pp, pp + Vector3(0.25, 1.8, 0.0), 0.2, 0.16, 6, GentleUtil.c("wood"), true, true)
		kit.cylinder(pp + Vector3(0.25, 1.8, 0.0), top, 0.16, 0.12, 6, GentleUtil.c("wood"), false, true)
		for k: int in 6:
			var a: float = TAU * float(k) / 6.0
			var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
			kit.sphere(top + d * 0.7 + Vector3(0.0, -0.15, 0.0), 0.7, GentleUtil.gl("leaf2" if k % 2 == 0 else "leaf"), 5, 3, true, Vector3(1.0, 0.18, 0.4), Basis(Vector3.UP, -a))
		kit.sphere(top + Vector3(0.0, -0.1, 0.0), 0.2, GentleUtil.gl("orange"), 5, 3, true)
	# The golf ball on a tee.
	kit.cylinder(Vector3(-6.9, TOP, 7.0), Vector3(-6.9, TOP + 1.0, 7.0), 0.05, 0.3, 6, GentleUtil.gl("red"), true, true)
	kit.sphere(Vector3(-6.9, TOP + 1.8, 7.0), 0.85, GentleUtil.gl("white"), 9, 6, true)
	for i: int in 8:
		var a2: float = TAU * float(i) / 8.0
		kit.sphere(Vector3(-6.9 + cos(a2) * 0.74, TOP + 1.8 + 0.25 * sin(a2 * 3.0), 7.0 + sin(a2) * 0.74), 0.09, GentleUtil.gl("sky"), 5, 3, true)
	GentleUtil.bunting(kit, Vector3(-5.0, 2.6, 7.2), Vector3(-6.9, 2.8, 7.0), 6, 0.3, 0.25, [GentleUtil.c("coral"), GentleUtil.c("yellow"), GentleUtil.c("sky"), GentleUtil.c("white")])


## A small clubhouse at the front: a cabin with a pitched roof, a lit door and
## windows, a porch and a golf ball sign.
static func _clubhouse(kit: MeshKit, p: Vector3) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.0, 0.0)), Vector3(1.7, 1.0, 0.7), GentleUtil.c("yellow"))
	GentleUtil.flat_shape(kit, PackedVector2Array([Vector2(-1.95, 0.0), Vector2(1.95, 0.0), Vector2(0.0, 1.1)]), p + Vector3(0.0, 2.0, -0.85), Vector3(0.0, 0.0, 1.0), 1.7, GentleUtil.c("sky"))
	GentleUtil.flat_shape(kit, _arch(0.7, 1.4), p + Vector3(0.0, 0.0, 0.7), Vector3(0.0, 0.0, 1.0), 0.08, GentleUtil.gw("orange"))
	for sx: float in [-1.05, 1.05]:
		GentleUtil.flat_shape(kit, _arch(0.6, 0.8), p + Vector3(sx, 0.7, 0.7), Vector3(0.0, 0.0, 1.0), 0.08, GentleUtil.gw("yellow"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.75, 0.8)), Vector3(1.8, 0.05, 0.3), GentleUtil.mt("gold"))
	kit.sphere(p + Vector3(0.0, 2.9, 0.0), 0.4, GentleUtil.gl("white"), 8, 5, true)
	GentleUtil.rod(kit, p + Vector3(0.0, 2.1, 0.0), p + Vector3(0.0, 2.6, 0.0), 0.05, GentleUtil.mt("gold"), 4)


## Lamp posts on the edge strip round the course.
static func _lamps(kit: MeshKit) -> void:
	for q: Vector3 in [Vector3(-7.45, TOP, -5.8), Vector3(7.45, TOP, -0.4), Vector3(-7.45, TOP, 3.6), Vector3(7.45, TOP, 3.8)]:
		GentleUtil.lamp(kit, q, 2.2, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
