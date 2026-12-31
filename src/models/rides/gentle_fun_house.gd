# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Fun house, 3 by 3 tiles, walk through. Sun yellow, coral and teal with white
## and gold. The front is a giant laughing face and its open mouth is the door,
## with a tongue for a ramp. Curly hair on top, a side slide, flags and bunting.

const FACE_Z: float = 4.0
const FACE_Y: float = 4.7
const FACE_R: float = 4.3


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_ground(kit)
	_back(kit)
	_body(kit)
	_face(kit)
	_hair(kit)
	_slide(kit)
	_extras(kit)
	_mirrors(kit)
	# A rolling tunnel drum on the left, and a roving eye on the roof. Both
	# keep moving while the ride waits.
	var dk: MeshKit = MeshKit.new()
	_drum(dk)
	var di: int = ContentUtil.add_part(result, dk, Transform3D(Basis.IDENTITY, Vector3(-5.8, 1.7, -2.4)), -1, "spin", Vector3(0.0, 0.0, 1.0), 0.12, 1.0, 0.0)
	ContentUtil.set_idle(result, di, 1.0)
	var ek: MeshKit = MeshKit.new()
	_eye(ek)
	var ei: int = ContentUtil.add_part(result, ek, Transform3D(Basis.IDENTITY, Vector3(2.3, 8.6, 0.4)), -1, "spin", Vector3(1.0, 0.0, 0.0), 0.2, 1.0, 0.0)
	ContentUtil.set_idle(result, ei, 1.0)
	var hk: MeshKit = MeshKit.new()
	_hand(hk)
	var hi: int = ContentUtil.add_part(result, hk, Transform3D(Basis.IDENTITY, Vector3(-0.8, 7.4, -0.8)), -1, "bob", Vector3.UP, 0.18, 0.9, 0.0)
	ContentUtil.set_idle(result, hi, 1.0)
	result.lights = [Vector3(0.0, 2.0, 4.6), Vector3(-1.6, 6.0, 4.4), Vector3(1.6, 6.0, 4.4), Vector3(0.0, 10.8, -0.5), Vector3(-4.0, 2.0, 5.0), Vector3(4.0, 2.0, 5.0), Vector3(-5.8, 3.0, -2.4), Vector3(5.6, 3.0, 2.0)]
	return ContentUtil.finish(result, kit)


## Big wavy mirrors on the left wall: gold frames round pale blue glass, with
## bent white streaks that make the glass look warped.
static func _mirrors(kit: MeshKit) -> void:
	for i: int in 2:
		var z: float = 0.4 + 2.0 * float(i)
		var pos: Vector3 = Vector3(-4.4, 0.5, z)
		var n: Vector3 = Vector3(-1.0, 0.0, 0.0)
		GentleUtil.flat_shape(kit, _arch(1.8, 3.4), pos, n, 0.16, GentleUtil.mt("gold"))
		GentleUtil.flat_shape(kit, _arch(1.4, 3.0), pos + Vector3(-0.08, 0.2, 0.0), n, 0.12, GentleUtil.gs("sky"))
		for k: int in 3:
			GentleUtil.flat_shape(kit, _arch(0.22, 1.4 - 0.3 * float(k)), pos + Vector3(-0.2, 0.7 + 0.5 * float(k), -0.4 + 0.4 * float(k) * (1.0 if i == 0 else -1.0)), n, 0.04, GentleUtil.gw("white"), Vector3(0.0, cos(0.3), sin(0.3 * (1.0 - 2.0 * float(k % 2)))))


## The tunnel drum: twelve wide slats round a hollow axis in three colors, with
## gold end rings and bulbs. Big enough to read at play zoom.
static func _drum(kit: MeshKit) -> void:
	var cols: Array[Color] = [GentleUtil.c("coral"), GentleUtil.c("yellow"), GentleUtil.c("teal")]
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var b: Basis = Basis(Vector3(0.0, 0.0, 1.0), a)
		GentleUtil.bx(kit, Transform3D(b, b * Vector3(0.0, 1.4, 0.0)), Vector3(0.4, 0.07, 1.6), cols[i % 3])
	for z: float in [-1.6, 1.6]:
		GentleUtil.torus(kit, Transform3D(ContentUtil.face_south(), Vector3(0.0, 0.0, z)), 1.5, 0.12, 12, 4, GentleUtil.mt("gold"))
		for k: int in 6:
			var a2: float = TAU * float(k) / 6.0
			GentleUtil.bulb(kit, Vector3(cos(a2) * 1.5, sin(a2) * 1.5, z + (0.12 if z > 0.0 else -0.12)), 0.11, GentleUtil.gw("yellow"))


## A big white glove on a spring that pops out of the roof.
static func _hand(kit: MeshKit) -> void:
	for k: int in 6:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15 + 0.28 * float(k), 0.0)), 0.28, 0.06, 8, 4, GentleUtil.mt("silver"))
	kit.cylinder(Vector3(0.0, 1.7, 0.0), Vector3(0.0, 2.2, 0.0), 0.5, 0.5, 8, GentleUtil.c("coral"), true, true)
	kit.sphere(Vector3(0.0, 2.8, 0.0), 0.72, GentleUtil.gl("white"), 8, 6, true, Vector3(1.0, 0.9, 0.7))
	for f: int in 4:
		var fx: float = -0.48 + 0.32 * float(f)
		kit.cylinder(Vector3(fx, 3.2, 0.0), Vector3(fx * 1.2, 4.1 + 0.15 * float(f % 2), 0.0), 0.15, 0.13, 6, GentleUtil.gl("white"), true, true)
	kit.cylinder(Vector3(0.6, 2.8, 0.0), Vector3(1.2, 3.5, 0.0), 0.16, 0.13, 6, GentleUtil.gl("white"), true, true)


## A big white eye, its pupil off center, so turning it makes it roll.
static func _eye(kit: MeshKit) -> void:
	kit.sphere(Vector3.ZERO, 0.8, GentleUtil.gl("white"), 10, 7, true)
	kit.sphere(Vector3(0.55, 0.2, 0.28), 0.34, GentleUtil.gl("navy"), 8, 5, true)
	kit.sphere(Vector3(0.84, 0.3, 0.35), 0.09, GentleUtil.gw("white"), 5, 3, true)


static func _ground(kit: MeshKit) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)), Vector3(5.95, 0.15, 5.95), GentleUtil.c("yellow"))
	for i: int in 12:
		var x: float = -5.5 + float(i)
		for j: int in 12:
			if (i + j) % 2 == 0:
				continue
			GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.305, -5.5 + float(j))), Vector3(0.5, 0.005, 0.5), GentleUtil.gl("warm"))


static func _tilt(pivot: Vector3, roll: float, yaw: float) -> Transform3D:
	var r: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3(0.0, 0.0, 1.0), roll)
	return Transform3D(r, pivot - r * pivot)


# A crooked building. The lower floor has stripes on the right, checks on the
# left and a zigzag band at the back. The upper floor is turned against it and
# leans, with dots, odd windows and a wavy roof line.
static func _body(kit: MeshKit) -> void:
	var teal: Color = GentleUtil.c("teal")
	var warm: Color = GentleUtil.c("warm")
	var coral: Color = GentleUtil.c("coral")
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, -0.5)), Vector3(4.4, 1.9, 3.5), teal)
	# Stripes on the right side only.
	for i: int in 9:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(4.42, 2.2, -3.0 + 0.75 * float(i))), Vector3(0.03, 1.8, 0.18), warm)
	# Checks on the left side.
	for r: int in 3:
		for k: int in 8:
			if (r + k) % 2 == 0:
				GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-4.42, 1.2 + 1.0 * float(r), -3.4 + 0.88 * float(k))), Vector3(0.03, 0.4, 0.38), warm)
	# A zigzag band across the back.
	var zig: PackedVector2Array = PackedVector2Array()
	for i2: int in 17:
		zig.append(Vector2(-4.0 + 0.5 * float(i2), 1.0 + 0.5 * float(i2 % 2)))
	for i3: int in 17:
		zig.append(Vector2(4.0 - 0.5 * float(i3), 0.2 + 0.5 * float((16 - i3) % 2)))
	GentleUtil.flat_shape(kit, zig, Vector3(0.0, 2.9, -4.0), Vector3(0.0, 0.0, -1.0), 0.06, coral)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.15, -0.5)), Vector3(4.7, 0.12, 3.8), GentleUtil.c("orange"))
	# Crooked windows and a door on the right wall, all different sizes.
	var wins: Array[Vector4] = [Vector4(-2.9, 1.9, 0.8, 1.4), Vector4(1.7, 1.5, 1.3, 1.1), Vector4(2.9, 2.3, 0.7, 1.0)]
	for i4: int in wins.size():
		var w: Vector4 = wins[i4]
		var tilt: float = 0.25 * (1.0 - 2.0 * float(i4 % 2))
		GentleUtil.flat_shape(kit, _arch(w.z + 0.3, w.w + 0.2), Vector3(4.4, w.y - 0.1, w.x), Vector3(1.0, 0.0, 0.0), 0.12, GentleUtil.mt("gold"), Vector3(0.0, cos(tilt), sin(tilt)))
		GentleUtil.flat_shape(kit, _arch(w.z, w.w), Vector3(4.4, w.y, w.x), Vector3(1.0, 0.0, 0.0), 0.2, GentleUtil.gw("yellow"), Vector3(0.0, cos(tilt), sin(tilt)))
	GentleUtil.flat_shape(kit, _arch(1.3, 2.5), Vector3(4.4, 0.3, -0.9), Vector3(1.0, 0.0, 0.0), 0.14, GentleUtil.c("coral"), Vector3(0.0, cos(-0.12), sin(-0.12)))
	GentleUtil.flat_shape(kit, _arch(0.9, 2.1), Vector3(4.4, 0.3, -0.9), Vector3(1.0, 0.0, 0.0), 0.22, GentleUtil.gw("orange"), Vector3(0.0, cos(-0.12), sin(-0.12)))
	# The upper floor, built straight and then turned and leaned.
	var s2: int = kit.size()
	var yellow: Color = GentleUtil.c("yellow")
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.9, -0.5)), Vector3(3.3, 1.7, 2.6), yellow)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 7.7, -0.5)), Vector3(3.7, 0.14, 3.0), GentleUtil.c("coral"))
	for sx: float in [-3.32, 3.32]:
		for yy: float in [4.9, 6.7]:
			for zz: float in [-2.1, 0.9, 1.7]:
				kit.cylinder(Vector3(sx, yy, zz), Vector3(sx + (0.06 if sx > 0.0 else -0.06), yy, zz), 0.3, 0.3, 8, coral, true, false)
	for xx: float in [-2.4, -0.8, 0.8, 2.4]:
		for yy2: float in [4.9, 6.7]:
			kit.cylinder(Vector3(xx, yy2, -3.12), Vector3(xx, yy2, -3.18), 0.3, 0.3, 8, coral, true, false)
	# The round window the slide leaves from.
	kit.cylinder(Vector3(3.3, 5.5, -0.5), Vector3(3.46, 5.5, -0.5), 0.85, 0.85, 14, GentleUtil.mt("gold"), true, false)
	kit.cylinder(Vector3(3.46, 5.5, -0.5), Vector3(3.52, 5.5, -0.5), 0.66, 0.66, 14, GentleUtil.gw("orange"), true, false)
	GentleUtil.flat_shape(kit, _arch(0.8, 1.5), Vector3(-3.3, 4.6, -1.6), Vector3(-1.0, 0.0, 0.0), 0.14, GentleUtil.gw("yellow"), Vector3(0.0, cos(0.2), sin(0.2)))
	GentleUtil.flat_shape(kit, _arch(1.2, 0.9), Vector3(-3.3, 5.6, 1.0), Vector3(-1.0, 0.0, 0.0), 0.14, GentleUtil.gw("yellow"), Vector3(0.0, cos(-0.3), sin(-0.3)))
	# The wavy roof line: scalloped mounds along the roof.
	for i5: int in 7:
		var x: float = -3.0 + 1.0 * float(i5)
		var hgt: float = 0.75 + 0.45 * float(i5 % 2)
		kit.sphere(Vector3(x, 7.8, -0.5), 0.58, GentleUtil.c("coral" if i5 % 2 == 0 else "orange"), 8, 5, true, Vector3(1.0, hgt / 0.58, 4.6))
	kit.transform_from(s2, _tilt(Vector3(0.0, 4.2, -0.5), 0.09, 0.25))
	GentleUtil.flag_pole(kit, Vector3(-2.6, 8.4, -0.9), 1.6, Vector3(1.0, 0.0, 0.0), GentleUtil.c("yellow"), GentleUtil.mt("gold"))
	for sx2: float in [-4.5, 4.5]:
		for sz: float in [-3.9, 3.2]:
			GentleUtil.flat_shape(kit, PackedVector2Array([Vector2(-0.3, 0.0), Vector2(0.3, 0.0), Vector2(0.0, 0.5)]), Vector3(sx2, 4.3, sz), Vector3(0.0, 0.0, 1.0), 0.05, GentleUtil.c("orange"))
	_stairs(kit)


# Stairs along the back that lead up to nothing: they end in a small landing
# with a rail, high over the ground.
static func _stairs(kit: MeshKit) -> void:
	for i: int in 13:
		var top: float = 0.6 + 0.33 * float(i)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-6.2 + 0.42 * float(i), (top + 0.3) * 0.5, -5.0)), Vector3(0.21, (top - 0.3) * 0.5, 0.6), GentleUtil.c("coral" if i % 2 == 0 else "yellow"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-0.1, 4.78, -5.0)), Vector3(0.7, 0.08, 0.7), GentleUtil.mt("gold"))
	GentleUtil.railing(kit, Vector3(-6.0, 1.1, -5.65), Vector3(-0.8, 5.5, -5.65), 0.8, GentleUtil.mt("gold"), GentleUtil.c("white"), 1.0, 0.04)
	GentleUtil.railing(kit, Vector3(0.6, 4.9, -5.65), Vector3(0.6, 4.9, -4.35), 0.8, GentleUtil.mt("gold"), GentleUtil.c("white"), 0.6, 0.04)


# The laughing face.
static func _face(kit: MeshKit) -> void:
	var c: Vector3 = Vector3(0.0, FACE_Y, FACE_Z)
	kit.cylinder(Vector3(0.0, FACE_Y, 3.1), Vector3(0.0, FACE_Y, FACE_Z), FACE_R, FACE_R, 28, GentleUtil.c("yellow"), true, false)
	GentleUtil.torus(kit, Transform3D(ContentUtil.face_south(), Vector3(0.0, FACE_Y, FACE_Z)), FACE_R, 0.12, 28, 5, GentleUtil.mt("gold"))
	# Laughing eyes: upward arcs, with brows above.
	for s: float in [-1.0, 1.0]:
		_arc(kit, Vector3(s * 1.55, FACE_Y + 1.0, FACE_Z + 0.05), 0.85, 25.0, 155.0, 0.2, GentleUtil.gl("navy"))
		_arc(kit, Vector3(s * 1.55, FACE_Y + 1.9, FACE_Z + 0.05), 1.0, 40.0, 140.0, 0.14, GentleUtil.gl("coral"))
		# Cheeks and happy tears.
		kit.cylinder(Vector3(s * 3.0, FACE_Y - 0.7, FACE_Z), Vector3(s * 3.0, FACE_Y - 0.7, FACE_Z + 0.1), 0.6, 0.6, 12, GentleUtil.gl("pink"), true, false)
		for k: int in 2:
			kit.sphere(Vector3(s * (2.7 + 0.5 * float(k)), FACE_Y + 0.55 - 0.45 * float(k), FACE_Z + 0.12), 0.16, GentleUtil.gl("sky"), 6, 4, true, Vector3(0.8, 1.2, 0.8))
	# A big red nose.
	kit.sphere(Vector3(0.0, FACE_Y - 0.1, FACE_Z + 0.5), 0.72, GentleUtil.gl("red"), 12, 8, true)
	# The mouth: a wide D shape that is the door.
	var mouth: PackedVector2Array = _mouth(2.55, 2.85, 0.0)
	GentleUtil.flat_shape(kit, _offset(mouth, Vector2(0.0, 3.5)), Vector3(0.0, 0.0, FACE_Z - 0.02), Vector3(0.0, 0.0, 1.0), 0.1, GentleUtil.gw("orange"))
	# Lip tube round the mouth.
	var path: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	var m: PackedVector2Array = _offset(_mouth(2.55, 2.85, 0.0), Vector2(0.0, 3.5))
	for i: int in m.size():
		var p: Vector2 = m[i]
		var q: Vector2 = m[(i + 1) % m.size()] - m[(i + m.size() - 1) % m.size()]
		var t: Vector2 = q.normalized()
		path.append(Vector3(p.x, p.y, FACE_Z + 0.08))
		rights.append(Vector3(0.0, 0.0, 1.0))
		ups.append(Vector3(-t.y, t.x, 0.0))
	kit.sweep(path, rights, ups, MeshKit.ring_shape(0.2, 6), Vector2.ZERO, GentleUtil.gl("red"), true, true)
	# Teeth along the top, and a tongue.
	for i2: int in 9:
		var x: float = -2.2 + 0.55 * float(i2)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 3.5 - 0.35, FACE_Z + 0.1)), Vector3(0.24, 0.32, 0.06), GentleUtil.gl("white"))
	for i3: int in 5:
		var x2: float = -1.5 + 0.75 * float(i3)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x2, 0.95, FACE_Z + 0.1)), Vector3(0.26, 0.22, 0.06), GentleUtil.gl("white"))
	# The tongue is the ramp: a flat slab with a round end, out onto the ground.
	var tongue: PackedVector2Array = PackedVector2Array([Vector2(-1.2, FACE_Z - 0.1), Vector2(1.2, FACE_Z - 0.1)])
	for i4: int in 9:
		var a: float = PI * float(i4) / 8.0
		tongue.append(Vector2(cos(a) * 1.2, FACE_Z + 1.3 + sin(a) * 1.2))
	kit.extrude(tongue, 0.3, 0.5, GentleUtil.gl("coral"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, FACE_Z + 1.0)), Vector3(0.05, 0.01, 1.2), GentleUtil.gl("pink"))


# A D shaped mouth outline with its top edge at y 0: flat top, curved bottom.
static func _mouth(half_w: float, depth: float, pad: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var hw: float = half_w + pad
	for i: int in 21:
		var t: float = PI * float(i) / 20.0
		out.append(Vector2(-cos(t) * hw, -sin(t) * (depth + pad)))
	for k: int in 6:
		out.append(Vector2(hw - 2.0 * hw * float(k + 1) / 7.0, 0.0))
	return out


static func _offset(poly: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in poly:
		out.append(p + by)
	return out


static func _arc(kit: MeshKit, center: Vector3, radius: float, a0: float, a1: float, tube: float, col: Color) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for i: int in 13:
		var a: float = deg_to_rad(lerpf(a0, a1, float(i) / 12.0))
		var d: Vector3 = Vector3(cos(a), sin(a), 0.0)
		pts.append(center + d * radius)
		rights.append(d)
		ups.append(Vector3(0.0, 0.0, 1.0))
	kit.sweep(pts, rights, ups, MeshKit.ring_shape(tube, 6), Vector2.ZERO, col, true)
	kit.sphere(pts[0], tube, col, 6, 4, true)
	kit.sphere(pts[12], tube, col, 6, 4, true)


# Curly hair on top of the head.
static func _hair(kit: MeshKit) -> void:
	var tones: Array[String] = ["coral", "teal", "orange", "teal", "coral"]
	for i: int in 11:
		var a: float = deg_to_rad(22.0 + 136.0 * float(i) / 10.0)
		var r: float = FACE_R + 0.15
		var size: float = 0.75 + 0.3 * absf(sin(float(i) * 1.7))
		var pos: Vector3 = Vector3(cos(a) * r, FACE_Y + sin(a) * r, FACE_Z - 0.35)
		kit.sphere(pos, size, GentleUtil.gl(tones[i % 5]), 8, 6, true)


# A fat slide that winds out of the upper window, round the right corner and
# down to the ground.
static func _slide(kit: MeshKit) -> void:
	var cp: Array[Vector3] = [Vector3(2.6, 5.5, -1.4), Vector3(3.2, 5.5, -1.4), Vector3(4.9, 5.0, -2.1), Vector3(6.0, 4.1, -0.6), Vector3(6.1, 3.1, 1.5), Vector3(5.4, 2.1, 3.2), Vector3(5.6, 1.1, 4.9), Vector3(6.3, 0.6, 6.0), Vector3(6.6, 0.55, 6.6)]
	var pts: PackedVector3Array = PackedVector3Array()
	for s: int in range(1, cp.size() - 2):
		for k: int in 7:
			pts.append(cp[s].cubic_interpolate(cp[s + 1], cp[s - 1], cp[s + 2], float(k) / 7.0))
	pts.append(cp[cp.size() - 2])
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for i: int in pts.size():
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var t: Vector3 = (b - a).normalized()
		var r: Vector3 = Vector3.UP.cross(t).normalized()
		rights.append(r)
		ups.append(t.cross(r).normalized())
	var u: PackedVector2Array = PackedVector2Array([Vector2(-0.85, 0.0), Vector2(0.85, 0.0), Vector2(0.85, 0.45), Vector2(0.7, 0.45), Vector2(0.7, 0.12), Vector2(-0.7, 0.12), Vector2(-0.7, 0.45), Vector2(-0.85, 0.45)])
	kit.sweep(pts, rights, ups, u, Vector2(0.0, 0.2), GentleUtil.c("pink"), false)
	for i2: int in range(6, pts.size() - 2, 7):
		GentleUtil.rod(kit, Vector3(pts[i2].x, 0.3, pts[i2].z), pts[i2] - Vector3(0.0, 0.1, 0.0), 0.08, GentleUtil.mt("gold"), 5)


# Bunting from the head to the lamps, a booth and flags.
static func _extras(kit: MeshKit) -> void:
	var l0: Vector3 = GentleUtil.lamp(kit, Vector3(-3.6, 0.3, 5.4), 2.2, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
	var l1: Vector3 = GentleUtil.lamp(kit, Vector3(3.6, 0.3, 5.4), 2.2, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
	var bun: Array[Color] = [GentleUtil.c("coral"), GentleUtil.c("yellow"), GentleUtil.c("teal"), GentleUtil.c("white")]
	GentleUtil.bunting(kit, l0, l1, 14, 0.9, 0.35, bun)
	GentleUtil.bunting(kit, l0, Vector3(-4.3, 8.2, FACE_Z + 0.2), 10, 1.0, 0.35, bun)
	GentleUtil.bunting(kit, l1, Vector3(4.3, 8.2, FACE_Z + 0.2), 10, 1.0, 0.35, bun)
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, 0.3), Vector3(-4.8, 0.3, 4.2)), GentleUtil.gl("coral"), GentleUtil.gl("teal"), GentleUtil.gl("yellow"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))


static func _arch(w: float, h: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([Vector2(-w * 0.5, 0.0), Vector2(w * 0.5, 0.0)])
	var cy: float = h - w * 0.5
	for i: int in 7:
		var t: float = PI * float(i) / 6.0
		out.append(Vector2(cos(t) * w * 0.5, cy + sin(t) * w * 0.5))
	return out


# The back: a stage door with a gold star over it ringed in bulbs, two round
# lit windows with striped awnings and a lamp each side.
static func _back(kit: MeshKit) -> void:
	var z: float = -4.05
	var back: Vector3 = Vector3(0.0, 0.0, -1.0)
	GentleUtil.flat_shape(kit, _arch(1.9, 2.8), Vector3(0.0, 0.3, z), back, 0.14, GentleUtil.gl("coral"))
	GentleUtil.flat_shape(kit, _arch(1.5, 2.5), Vector3(0.0, 0.3, z - 0.1), back, 0.06, GentleUtil.gw("yellow"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, z - 0.6)), Vector3(1.2, 0.04, 0.5), GentleUtil.gl("yellow"))
	GentleUtil.star(kit, Vector3(0.0, 4.6, z - 0.1), back, 0.8, 0.12, GentleUtil.mt("gold"))
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		GentleUtil.bulb(kit, Vector3(cos(a) * 1.05, 4.6 + sin(a) * 1.05, z - 0.14), 0.09, GentleUtil.gw("white"))
	for s: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(s * 3.1, 3.4, z)
		kit.cylinder(c, c + Vector3(0.0, 0.0, -0.2), 0.75, 0.75, 14, GentleUtil.gl("white"), true, false)
		kit.cylinder(c + Vector3(0.0, 0.0, -0.2), c + Vector3(0.0, 0.0, -0.26), 0.58, 0.58, 14, GentleUtil.gw("yellow"), true, false)
		kit.awning(Transform3D(Basis(Vector3.UP, PI), Vector3(s * 3.1, 4.3, z - 0.1)), 1.7, 0.5, 0.2, 4, GentleUtil.gl("coral"), GentleUtil.gl("warm"))
		GentleUtil.lamp(kit, Vector3(s * 1.9, 0.3, z - 0.7), 2.0, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
