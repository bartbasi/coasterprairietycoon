# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Bumper cars, 4 by 4 tiles. Violet, orange and sky with white and gold. A
## glowing floor grid, padded walls, a high striped canopy over the two back
## sides (the front stays open so the cars show), a wire ceiling and a big
## lightning bolt sign over the gate. Ten round cars with two seats each, every one in its own lane
## so they never pass through each other. Seat order: car by car.

const HALF: float = 7.7
const FLOOR_Y: float = 0.35
const GRID_Y: float = 6.6
const CAR_TONES: Array[String] = ["red", "yellow", "leaf", "teal", "orange", "magenta", "teal", "red", "magenta", "orange"]


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_floor(kit)
	_walls(kit)
	_frame(kit)
	_canopy(kit)
	_sign(kit)
	# Lanes: 4 columns and 3 rows, the two cells beside the gate stay empty.
	var xs: Array[float] = [-5.4, -1.8, 1.8, 5.4]
	var zs: Array[float] = [-4.8, 0.0, 4.8]
	var cell: int = 0
	for row: int in 3:
		for col: int in 4:
			if row == 2 and (col == 1 or col == 2):
				continue
			var pos: Vector3 = Vector3(xs[col], FLOOR_Y, zs[row])
			var sideways: bool = (cell % 3) == 1
			var yaw: float = PI * 0.5 if sideways else 0.0
			var amount: float = 0.5 if sideways else 1.1
			var car: MeshKit = MeshKit.new()
			_car(car, CAR_TONES[cell])
			var part: int = ContentUtil.add_part(result, car, Transform3D(Basis(Vector3.UP, yaw), pos), -1, "slide", Vector3(0.0, 0.0, 1.0), 0.28 + 0.04 * float(cell % 4), amount, float(cell) * 0.17)
			for sx: float in [-0.38, 0.38]:
				ContentUtil.add_seat(result, part, Transform3D(Basis.IDENTITY, Vector3(sx, 0.72, 0.1)))
			cell += 1
	_front(kit)
	# A spinning star beacon over the sign and two flags, all alive while the hall waits.
	var beacon: MeshKit = MeshKit.new()
	GentleUtil.star(beacon, Vector3.ZERO, Vector3(0.0, 0.0, 1.0), 1.3, 0.12, GentleUtil.gw("yellow"))
	GentleUtil.star(beacon, Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, -1.0), 1.3, 0.12, GentleUtil.gw("orange"))
	GentleUtil.rod(beacon, Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 0.0), 0.08, GentleUtil.mt("gold"), 4)
	var bi: int = ContentUtil.add_part(result, beacon, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + GRID_Y + 4.8, HALF)), -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	result.parts[bi]["idle"] = 1.0
	for fx: float in [-1.0, 1.0]:
		var fl: MeshKit = MeshKit.new()
		GentleUtil.pennant(fl, Vector3.ZERO, Vector3(fx, 0.0, 0.0), 1.8, 0.6, GentleUtil.c("pink" if fx < 0.0 else "mint"))
		GentleUtil.rod(fl, Vector3(0.0, -1.2, 0.0), Vector3(0.0, 0.2, 0.0), 0.04, GentleUtil.mt("gold"), 4)
		var fi: int = ContentUtil.add_part(result, fl, Transform3D(Basis.IDENTITY, Vector3(fx * 2.1, FLOOR_Y + GRID_Y + 8.6, HALF)), -1, "swing", Vector3.UP, 0.45, 0.4, 0.25 if fx > 0.0 else 0.0)
		result.parts[fi]["idle"] = 0.9
	result.lights = [Vector3(0.0, 11.0, HALF), Vector3(-HALF, 7.8, -HALF), Vector3(HALF, 7.8, -HALF), Vector3(-HALF, 7.8, HALF), Vector3(HALF, 7.8, HALF)]
	return ContentUtil.finish(result, kit)


# The pavilion front: two striped pylons with caps, a valance of scallops over
# the gate and a chasing marquee, so the hall has a real entrance.
static func _front(kit: MeshKit) -> void:
	var h: float = GRID_Y + 3.4
	for sx: float in [-2.3, 2.3]:
		for k: int in 8:
			var y0: float = FLOOR_Y + h * float(k) / 8.0
			GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(sx, y0 + h / 16.0, HALF + 0.25)), Vector3(0.38, h / 16.0, 0.5), GentleUtil.gl("orange") if k % 2 == 0 else GentleUtil.gl("white"))
		kit.sphere(Vector3(sx, FLOOR_Y + h + 0.5, HALF + 0.25), 0.55, GentleUtil.gw("yellow"), 8, 5, true)
		GentleUtil.bulbs_line(kit, Vector3(sx + 0.42, FLOOR_Y + 0.5, HALF + 0.75), Vector3(sx + 0.42, FLOOR_Y + h - 0.3, HALF + 0.75), 8, 0.09, [GentleUtil.gw("pink"), GentleUtil.gw("sky")])
	# Scalloped valance across the gate.
	for k2: int in 8:
		var x: float = -1.9 + 0.54 * float(k2)
		kit.sphere(Vector3(x + 0.2, FLOOR_Y + 3.9, HALF + 0.3), 0.38, GentleUtil.gl("orange") if k2 % 2 == 0 else GentleUtil.gl("white"), 6, 3, true, Vector3(1.0, 0.8, 0.5))
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + 4.3, HALF + 0.3)), Vector3(2.0, 0.12, 0.3), GentleUtil.mt("gold"))
	# A little car emblem on the sign: body, wheels and two glowing lamps.
	var ey: float = FLOOR_Y + GRID_Y + 2.0
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, ey + 0.2, HALF + 0.2)), Vector3(0.6, 0.2, 0.04), GentleUtil.gw("orange"))
	for wx: float in [-0.35, 0.35]:
		kit.cylinder(Vector3(wx, ey - 0.05, HALF + 0.2), Vector3(wx, ey - 0.05, HALF + 0.24), 0.17, 0.17, 8, GentleUtil.gw("white"), true, true)


# The floor: a violet stage with a glowing grid and a gold medallion star.
static func _floor(kit: MeshKit) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.17, 0.0)), Vector3(HALF + 0.3, 0.17, HALF + 0.3), GentleUtil.gl("violet"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + 0.01, 0.0)), Vector3(HALF - 0.45, 0.01, HALF - 0.45), GentleUtil.gl("royal"))
	for i: int in 7:
		var v: float = -6.0 + 2.0 * float(i)
		var glow: Color = GentleUtil.gw("sky") if i % 2 == 0 else GentleUtil.gw("pink")
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(v, FLOOR_Y + 0.025, 0.0)), Vector3(0.05, 0.005, HALF - 0.5), glow)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + 0.025, v)), Vector3(HALF - 0.5, 0.005, 0.05), glow)
	GentleUtil.star(kit, Vector3(0.0, FLOOR_Y + 0.03, 0.0), Vector3.UP, 1.6, 0.02, GentleUtil.mt("gold"), Vector3(0.0, 0.0, -1.0))
	# Gate steps on the south side.
	GentleUtil.stairs(kit, Transform3D.IDENTITY, HALF + 0.9, 1.5, 2, 0.17, 0.3, GentleUtil.gl("warm"), GentleUtil.mt("gold"))


# Padded walls in orange and white with a gap at the south gate.
static func _walls(kit: MeshKit) -> void:
	for side: int in 4:
		var yaw: Basis = Basis(Vector3.UP, PI * 0.5 * float(side))
		for i: int in 8:
			var along: float = -HALF + 0.5 + (HALF * 2.0 - 1.0) * (float(i) + 0.5) / 8.0
			if side == 0 and absf(along) < 1.9:
				continue
			var col: Color = GentleUtil.gl("orange") if i % 2 == 0 else GentleUtil.gl("white")
			GentleUtil.bv(kit, Transform3D(yaw, yaw * Vector3(along, FLOOR_Y + 0.45, HALF - 0.1)), Vector3(0.9, 0.45, 0.28), col)
		# A slim rail on top of each side.
	GentleUtil.rod(kit, Vector3(-HALF, FLOOR_Y + 0.95, -HALF + 0.1), Vector3(HALF, FLOOR_Y + 0.95, -HALF + 0.1), 0.05, GentleUtil.mt("gold"), 4)
	GentleUtil.rod(kit, Vector3(-HALF, FLOOR_Y + 0.95, HALF - 0.1), Vector3(-1.9, FLOOR_Y + 0.95, HALF - 0.1), 0.05, GentleUtil.mt("gold"), 4)
	GentleUtil.rod(kit, Vector3(1.9, FLOOR_Y + 0.95, HALF - 0.1), Vector3(HALF, FLOOR_Y + 0.95, HALF - 0.1), 0.05, GentleUtil.mt("gold"), 4)
	GentleUtil.rod(kit, Vector3(-HALF + 0.1, FLOOR_Y + 0.95, -HALF), Vector3(-HALF + 0.1, FLOOR_Y + 0.95, HALF), 0.05, GentleUtil.mt("gold"), 4)
	GentleUtil.rod(kit, Vector3(HALF - 0.1, FLOOR_Y + 0.95, -HALF), Vector3(HALF - 0.1, FLOOR_Y + 0.95, HALF), 0.05, GentleUtil.mt("gold"), 4)


# Four pillars, a beam frame and a wire grid ceiling.
static func _frame(kit: MeshKit) -> void:
	var tall: float = GRID_Y + 0.7
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(sx * HALF, FLOOR_Y, sz * HALF)
			kit.cylinder(p, p + Vector3(0.0, tall, 0.0), 0.38, 0.3, 10, GentleUtil.gl("violet"), true, true)
			GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.2, 0.0)), 0.36, 0.08, 10, 5, GentleUtil.mt("gold"))
			GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, tall - 0.4, 0.0)), 0.3, 0.08, 10, 5, GentleUtil.mt("gold"))
			kit.sphere(p + Vector3(0.0, tall + 0.2, 0.0), 0.34, GentleUtil.gw("yellow"), 8, 5, true)
	for z: float in [-HALF, HALF]:
		GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + GRID_Y + 0.4, z)), Vector3(HALF + 0.3, 0.22, 0.22), GentleUtil.gl("orange"))
	for x: float in [-HALF, HALF]:
		GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(x, FLOOR_Y + GRID_Y + 0.4, 0.0)), Vector3(0.22, 0.22, HALF + 0.3), GentleUtil.gl("orange"))
	var y: float = FLOOR_Y + GRID_Y
	for i: int in 9:
		var v: float = -HALF + (HALF * 2.0) * float(i) / 8.0
		GentleUtil.rod(kit, Vector3(v, y, -HALF), Vector3(v, y, HALF), 0.035, GentleUtil.mt("gold"), 4)
		GentleUtil.rod(kit, Vector3(-HALF, y, v), Vector3(HALF, y, v), 0.035, GentleUtil.mt("gold"), 4)
	# A string of bulbs along the front and back beams.
	var warm: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("white"), GentleUtil.gw("pink"), GentleUtil.gw("sky")]
	GentleUtil.bulbs_line(kit, Vector3(-HALF, y + 0.4, HALF + 0.28), Vector3(HALF, y + 0.4, HALF + 0.28), 22, 0.1, warm)
	GentleUtil.bulbs_line(kit, Vector3(-HALF, y + 0.4, -HALF - 0.28), Vector3(HALF, y + 0.4, -HALF - 0.28), 22, 0.1, warm)


# The canopy: a high, narrow striped roof edge all the way round, leaning in,
# with a lit scalloped lip. The middle stays open, so the cars show from every
# turn of the camera. Posts stand at the corners and the middles. Each side is
# built along the north edge and turned by a quarter.
static func _canopy(kit: MeshKit) -> void:
	var base: float = FLOOR_Y
	var y_out: float = base + 10.8
	var y_in: float = base + 9.6
	var depth: float = 2.3
	var n: int = 12
	var span: float = HALF * 2.0 + 1.6
	var e: float = HALF + 0.8
	for side: int in 4:
		var rot: Basis = Basis(Vector3.UP, PI * 0.5 * float(side))
		var lift: float = 0.03 * float(side)
		for i: int in n:
			var u0: float = -e + span * float(i) / float(n)
			var u1: float = -e + span * float(i + 1) / float(n)
			var col: Color = GentleUtil.gl("orange") if i % 2 == 0 else GentleUtil.gl("white")
			var p0: Vector3 = rot * Vector3(u0, y_out + lift, -e)
			var p1: Vector3 = rot * Vector3(u1, y_out + lift, -e)
			var p2: Vector3 = rot * Vector3(u1, y_in + lift, -e + depth)
			var p3: Vector3 = rot * Vector3(u0, y_in + lift, -e + depth)
			kit.quad_flat(p0, p1, p2, p3, col, Vector3.UP)
			kit.quad_flat(p0, p1, p2, p3, GentleUtil.tone(col, -0.2), Vector3.DOWN)
			var mid: Vector3 = (p2 + p3) * 0.5
			kit.sphere(mid + Vector3(0.0, -0.2, 0.0), 0.5, col, 6, 3, true, Vector3(1.2, 0.6, 0.6) if side % 2 == 0 else Vector3(0.6, 0.6, 1.2))
			GentleUtil.bulb(kit, mid + Vector3(0.0, -0.55, 0.0), 0.14, GentleUtil.gw("yellow") if i % 2 == 0 else GentleUtil.gw("pink"))
		for k: int in 1:
			var u: float = -HALF + (HALF * 2.0) * float(k) / 4.0 - (0.0 if k > 0 else 0.0)
			var foot: Vector3 = rot * Vector3(u if k > 0 else -HALF - 0.8, base, -HALF - 0.8)
			var top: Vector3 = foot + Vector3(0.0, y_out - base - 0.1, 0.0)
			kit.cylinder(foot, top, 0.2, 0.16, 8, GentleUtil.gl("violet"), true, true)
			GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, foot + Vector3(0.0, 1.0, 0.0)), 0.2, 0.06, 8, 4, GentleUtil.mt("gold"))
		GentleUtil.rod(kit, rot * Vector3(-e, y_out + 0.05, -e), rot * Vector3(e, y_out + 0.05, -e), 0.11, GentleUtil.mt("gold"), 5)
	# Wires across near two edges with eight lit stars hung from them. The
	# middle stays free.
	for xx: float in [-HALF + 1.4, HALF - 1.4]:
		GentleUtil.rod(kit, Vector3(xx, y_in, -e + depth), Vector3(xx, y_in, e - depth), 0.03, GentleUtil.mt("silver"), 4)
		for j: int in 4:
			var zz: float = [-HALF + 1.0, -HALF + 3.2, HALF - 3.2, HALF - 1.0][j]
			var hang: Vector3 = Vector3(xx, base + 8.2, zz)
			GentleUtil.rod(kit, Vector3(xx, y_in, zz), hang, 0.025, GentleUtil.mt("silver"), 4)
			GentleUtil.star(kit, hang, Vector3.UP, 0.9, 0.04, GentleUtil.gw("yellow" if j % 2 == 0 else "pink"), Vector3(0.0, 0.0, -1.0))


# The lightning bolt sign over the gate.
static func _sign(kit: MeshKit) -> void:
	var y: float = FLOOR_Y + GRID_Y + 0.62
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y + 1.4, HALF)), Vector3(3.6, 1.4, 0.16), GentleUtil.gl("violet"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y + 1.4, HALF + 0.12)), Vector3(3.4, 1.2, 0.04), GentleUtil.gl("royal"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.02, HALF)), Vector3(3.6, 0.07, 0.2), GentleUtil.mt("gold"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y + 2.8, HALF)), Vector3(3.6, 0.07, 0.2), GentleUtil.mt("gold"))
	var bolt: PackedVector2Array = PackedVector2Array([Vector2(0.15, 1.0), Vector2(-0.5, 0.0), Vector2(-0.1, 0.0), Vector2(-0.3, -1.0), Vector2(0.5, 0.1), Vector2(0.08, 0.1), Vector2(0.45, 1.0)])
	var scaled: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in bolt:
		scaled.append(p * 1.1)
	for s: float in [-1.0, 1.0]:
		GentleUtil.flat_shape(kit, scaled, Vector3(s * 2.2, y + 1.4, HALF + 0.14), Vector3(0.0, 0.0, 1.0), 0.14, GentleUtil.gw("yellow"))
	GentleUtil.star(kit, Vector3(0.0, y + 1.4, HALF + 0.14), Vector3(0.0, 0.0, 1.0), 1.0, 0.14, GentleUtil.gw("orange"))
	for i: int in 17:
		var x: float = -3.4 + 0.425 * float(i)
		var col: Color = GentleUtil.gw("white") if i % 2 == 0 else GentleUtil.gw("pink")
		GentleUtil.bulb(kit, Vector3(x, y + 0.22, HALF + 0.2), 0.08, col)
		GentleUtil.bulb(kit, Vector3(x, y + 2.58, HALF + 0.2), 0.08, col)
	GentleUtil.flag_pole(kit, Vector3(-3.4, y + 2.8, HALF), 1.6, Vector3(-1.0, 0.0, 0.0), GentleUtil.c("orange"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(3.4, y + 2.8, HALF), 1.6, Vector3(1.0, 0.0, 0.0), GentleUtil.c("sky"), GentleUtil.mt("gold"))
	# A giant lit lightning bolt standing on the sign, seen from both sides.
	var big: PackedVector2Array = PackedVector2Array()
	for p2: Vector2 in bolt:
		big.append(p2 * 2.2)
	GentleUtil.flat_shape(kit, big, Vector3(0.0, y + 5.4, HALF), Vector3(0.0, 0.0, 1.0), 0.3, GentleUtil.gw("yellow"))
	GentleUtil.flat_shape(kit, big, Vector3(0.0, y + 5.4, HALF - 0.05), Vector3(0.0, 0.0, 1.0), 0.2, GentleUtil.gw("orange"))
	# A ticket booth by the gate.
	GentleUtil.booth(kit, Transform3D(Basis.IDENTITY, Vector3(-4.2, 0.0, HALF + 1.4)), GentleUtil.gl("orange"), GentleUtil.gl("violet"), GentleUtil.gl("sky"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	var l0: Vector3 = GentleUtil.lamp(kit, Vector3(-1.9, 0.0, HALF + 1.4), 1.8, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
	var l1: Vector3 = GentleUtil.lamp(kit, Vector3(1.9, 0.0, HALF + 1.4), 1.8, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
	GentleUtil.bunting(kit, l0, l1, 8, 0.4, 0.3, [GentleUtil.c("orange"), GentleUtil.c("sky"), GentleUtil.c("pink"), GentleUtil.c("white")])


# One round car. The pivot is at floor level, the front is -Z, two riders sit
# side by side. A pole reaches up to the ceiling wires.
static func _car(kit: MeshKit, tone_key: String) -> void:
	var start: int = kit.size()
	var body: Color = GentleUtil.gl(tone_key)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), 0.9, 0.17, 12, 6, GentleUtil.mt("navy"))
	for rb: int in 6:
		var ra: float = TAU * float(rb) / 6.0 + 0.3
		kit.sphere(Vector3(cos(ra) * 0.9, 0.22, sin(ra) * 0.9), 0.2, GentleUtil.gl("navy"), 6, 3, true, Vector3(1.0, 0.9, 1.0))
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.8, 0.1), Vector2(0.98, 0.35), Vector2(0.88, 0.62), Vector2(0.6, 0.74), Vector2(0.0, 0.74)]), 12, body, true)
	# Seats, a dash and a steering wheel with a hub.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.88, 0.5)), Vector3(0.62, 0.22, 0.1), GentleUtil.tone(body, -0.35))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.76, 0.1)), Vector3(0.6, 0.05, 0.28), GentleUtil.tone(body, -0.35))
	GentleUtil.bx(kit, Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0.0, 0.8, -0.5)), Vector3(0.62, 0.15, 0.04), GentleUtil.gs("sky"))
	GentleUtil.torus(kit, Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0.0, 0.8, -0.3)), 0.14, 0.03, 8, 4, GentleUtil.mt("gold"))
	# Big googly headlights with pupils, so a car has a face from far away.
	for sx: float in [-0.32, 0.32]:
		kit.sphere(Vector3(sx, 0.58, -0.86), 0.27, GentleUtil.gl("white"), 8, 5, true)
		kit.sphere(Vector3(sx, 0.58, -1.1), 0.11, GentleUtil.gl("navy"), 6, 4, true)
		kit.sphere(Vector3(sx, 0.45, 0.92), 0.12, GentleUtil.gw("red"), 5, 3, true)
	# A bold stripe over the hood and the roof of the cabin in a second color.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.76, -0.5)), Vector3(0.3, 0.03, 0.2), GentleUtil.gl("warm"))
	GentleUtil.star(kit, Vector3(0.0, 0.79, -0.5), Vector3.UP, 0.22, 0.03, GentleUtil.gw("white"), Vector3(0.0, 0.0, -1.0))
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(1.45, 1.45, 1.45)), Vector3.ZERO))
	# The pole and a spark where it touches the wires.
	GentleUtil.rod(kit, Vector3(0.0, 0.9, 0.78), Vector3(0.0, GRID_Y, 0.78), 0.035, GentleUtil.mt("silver"), 4)
	kit.sphere(Vector3(0.0, GRID_Y, 0.78), 0.22, GentleUtil.gw("yellow"), 6, 4, true)
	GentleUtil.star(kit, Vector3(0.0, GRID_Y + 0.04, 0.78), Vector3.UP, 1.0, 0.03, GentleUtil.gw("white"), Vector3(0.0, 0.0, -1.0))
	GentleUtil.star(kit, Vector3(0.0, GRID_Y - 0.04, 0.78), Vector3.UP, 0.7, 0.03, GentleUtil.gw("sky"), Vector3(1.0, 0.0, 0.0))
	# A little flag on a rod at the back of the car.
	GentleUtil.rod(kit, Vector3(0.0, 0.9, 1.0), Vector3(0.0, 2.3, 1.0), 0.03, GentleUtil.mt("gold"), 4)
	GentleUtil.pennant(kit, Vector3(0.0, 2.3, 1.0), Vector3(1.0, 0.0, 0.0), 0.9, 0.35, GentleUtil.c(tone_key))
