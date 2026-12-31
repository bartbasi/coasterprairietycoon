# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Observation tower, 3 by 3 tiles. Mint, coral and sun yellow with white and
## gold. A white column wrapped in candy stripes, a saucer crown with a
## beacon star, and a ring cabin with 30 seats that rises and turns.

const LIFT_Y: float = 2.0
const RISE: float = 22.0


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_ground(kit)
	_column(kit)
	_crown(kit)
	var lift: MeshKit = MeshKit.new()
	_collar(lift)
	var lift_i: int = ContentUtil.add_part(result, lift, Transform3D(Basis.IDENTITY, Vector3(0.0, LIFT_Y, 0.0)), -1, "lift", Vector3.UP, 0.1, RISE, 0.0)
	# The beacon star on top turns.
	var beacon: MeshKit = MeshKit.new()
	GentleUtil.star(beacon, Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, 1.0), 1.4, 0.15, GentleUtil.gw("yellow"))
	GentleUtil.star(beacon, Vector3(-0.05, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 1.4, 0.15, GentleUtil.gw("yellow"))
	GentleUtil.bulb(beacon, Vector3(0.0, 1.4, 0.0), 0.2, GentleUtil.gw("white"))
	ContentUtil.add_part(result, beacon, Transform3D(Basis.IDENTITY, Vector3(0.0, 34.0, 0.0)), -1, "spin", Vector3.UP, 1.0, 0.0, 0.0)
	var cab: MeshKit = MeshKit.new()
	_cabin(cab)
	var cab_i: int = ContentUtil.add_part(result, cab, Transform3D.IDENTITY, lift_i, "spin", Vector3.UP, 0.15, 0.0, 0.0)
	for i: int in 30:
		var a: float = TAU * float(i) / 30.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		ContentUtil.add_seat(result, cab_i, Transform3D(ContentUtil.yaw_forward(out), out * 2.3 + Vector3(0.0, 0.3, 0.0)))
	result.lights = [Vector3(0.0, 35.6, 0.0), Vector3(0.0, 28.5, 3.4), Vector3(-4.3, 2.8, 5.0)]
	return ContentUtil.finish(result, kit)


# Round base, boarding platform with steps, railing, booth, lamps and flags.
static func _ground(kit: MeshKit) -> void:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("mint"), GentleUtil.gl("warm")])
	GentleUtil.round_base(kit, 5.4, 24, stripes, GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	# The boarding platform, an octagon with a mint band and a gold edge.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.9, 0.36), Vector2(3.9, 1.35), Vector2(3.95, 1.45), Vector2(3.95, 1.6), Vector2(0.0, 1.6)]), 12, GentleUtil.gl("warm"), false, 0.0, PackedColorArray([GentleUtil.gl("warm"), GentleUtil.gl("mint")]))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.0)), 3.9, 0.07, 12, 5, GentleUtil.mt("gold"))
	GentleUtil.flat_ring(kit, 1.62, 1.2, 3.7, 12, GentleUtil.gl("sky"), PackedColorArray([GentleUtil.gl("sky"), GentleUtil.gl("white")]))
	GentleUtil.stairs(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36 - 0.0, 0.0)), 5.8, 1.3, 5, 0.25, 0.4, GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	GentleUtil.ring_railing(kit, Vector3(0.0, 1.6, 0.0), 3.7, 0.8, 24, PI * 0.5 - 0.5, PI * 0.5 + 0.5, GentleUtil.mt("gold"), GentleUtil.gl("white"))
	var tops: Array[Vector3] = []
	for sx: float in [-2.0, 2.0]:
		tops.append(GentleUtil.lamp(kit, Vector3(sx, 0.36, 5.9), 1.6, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	GentleUtil.bunting(kit, tops[0] + Vector3(0.0, -0.1, 0.0), tops[1] + Vector3(0.0, -0.1, 0.0), 8, 0.4, 0.3, [GentleUtil.c("mint"), GentleUtil.c("coral"), GentleUtil.c("yellow"), GentleUtil.c("white")])
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, 0.3), Vector3(-4.5, 0.0, 4.4)), GentleUtil.gl("coral"), GentleUtil.gl("mint"), GentleUtil.gl("yellow"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(4.7, 0.0, 4.4), 3.4, Vector3(-0.7, 0.0, -0.7).normalized(), GentleUtil.c("coral"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(-5.1, 0.0, -3.4), 3.4, Vector3(0.7, 0.0, 0.7).normalized(), GentleUtil.c("yellow"), GentleUtil.mt("gold"))
	# A signal globe on each side of the platform.
	for sx2: float in [-3.0, 3.0]:
		kit.sphere(Vector3(sx2, 1.6 + 0.9, 0.0), 0.2, GentleUtil.gw("coral"), 6, 4, true)
		GentleUtil.rod(kit, Vector3(sx2, 1.6, 0.0), Vector3(sx2, 2.6, 0.0), 0.05, GentleUtil.mt("gold"), 4)


# The tall white column with two helical stripes and gold collars.
static func _column(kit: MeshKit) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.5, 0.3), Vector2(1.5, 1.6), Vector2(1.0, 2.0), Vector2(0.8, 27.8)]), 16, GentleUtil.gl("white"), true)
	for strand: int in 2:
		var pts: PackedVector3Array = PackedVector3Array()
		var rights: PackedVector3Array = PackedVector3Array()
		var ups: PackedVector3Array = PackedVector3Array()
		var steps: int = 70
		for i: int in steps + 1:
			var t: float = float(i) / float(steps)
			var y: float = 3.0 + 23.0 * t
			var rad: float = lerpf(1.0, 0.8, (y - 2.0) / 25.8) + 0.03
			var a: float = TAU * 3.0 * t + PI * float(strand)
			var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
			pts.append(out * rad + Vector3(0.0, y, 0.0))
			rights.append(out)
			ups.append(Vector3.UP)
		var shape: PackedVector2Array = PackedVector2Array([Vector2(0.0, -0.3), Vector2(0.12, -0.3), Vector2(0.12, 0.3), Vector2(0.0, 0.3)])
		kit.sweep(pts, rights, ups, shape, Vector2(0.06, 0.0), GentleUtil.gl("mint") if strand == 0 else GentleUtil.gl("coral"), false)
	for yy: float in [6.0, 12.0, 18.0, 24.0]:
		var r: float = lerpf(1.0, 0.8, (yy - 2.0) / 25.8)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, yy, 0.0)), r + 0.05, 0.12, 16, 5, GentleUtil.mt("gold"))


# The saucer crown, glass band, striped cap, antenna and beacon star.
static func _crown(kit: MeshKit) -> void:
	# A wide flying saucer on a thin stem: the outline that says "observation
	# tower" from far away, unlike the other tall rides.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.9, 27.4), Vector2(3.0, 27.9), Vector2(5.3, 28.5), Vector2(5.25, 28.7), Vector2(0.0, 28.7)]), 24, GentleUtil.gl("mint"), true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 28.7, 0.0)), PackedVector2Array([Vector2(4.3, 0.0), Vector2(4.3, 1.0)]), 24, GentleUtil.gs("sky"), false)
	for i: int in 24:
		var a: float = TAU * float(i) / 24.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		GentleUtil.rod(kit, out * 4.33 + Vector3(0.0, 28.7, 0.0), out * 4.33 + Vector3(0.0, 29.7, 0.0), 0.07, GentleUtil.mt("gold"), 4)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 28.55, 0.0)), 5.25, 0.12, 24, 5, GentleUtil.mt("gold"))
	for i2: int in 24:
		var a2: float = TAU * (float(i2) + 0.5) / 24.0
		GentleUtil.bulb(kit, Vector3(cos(a2) * 5.4, 28.45, sin(a2) * 5.4), 0.13, GentleUtil.gw("yellow") if i2 % 2 == 0 else GentleUtil.gw("white"))
	var cap: PackedColorArray = PackedColorArray([GentleUtil.gl("coral"), GentleUtil.gl("warm")])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 29.7, 0.0)), PackedVector2Array([Vector2(4.6, 0.0), Vector2(4.3, 0.12), Vector2(2.4, 1.3), Vector2(0.3, 2.3)]), 24, GentleUtil.gl("coral"), true, 0.0, cap)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 29.7, 0.0)), 4.6, 0.1, 24, 5, GentleUtil.mt("gold"))
	GentleUtil.rod(kit, Vector3(0.0, 31.9, 0.0), Vector3(0.0, 33.4, 0.0), 0.07, GentleUtil.mt("gold"), 5)
	kit.sphere(Vector3(0.0, 32.0, 0.0), 0.3, GentleUtil.mt("gold"), 8, 5, true)


# The collar that rides the column, in the lift part (origin at the cabin floor).
static func _collar(kit: MeshKit) -> void:
	kit.cylinder(Vector3(0.0, -0.3, 0.0), Vector3(0.0, 1.3, 0.0), 1.25, 1.25, 16, GentleUtil.gl("coral"), true, true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 0.0)), 1.25, 0.08, 16, 5, GentleUtil.mt("gold"))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.3, 0.0)), 1.25, 0.08, 16, 5, GentleUtil.mt("gold"))


# The ring cabin: floor, seat ring, glass band, canopy with scallops and bulbs.
static func _cabin(kit: MeshKit) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.2, 0.0), Vector2(3.0, 0.0), Vector2(3.0, 0.3), Vector2(1.2, 0.3)]), 30, GentleUtil.gl("white"), false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.0, 0.0), Vector2(3.08, 0.0), Vector2(3.08, 0.3)]), 30, GentleUtil.mt("gold"), false)
	GentleUtil.flat_ring(kit, 0.31, 1.3, 3.0, 30, GentleUtil.gl("sky"), PackedColorArray([GentleUtil.gl("sky"), GentleUtil.gl("white")]))
	# The seat ring and a low wall.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.95, 0.3), Vector2(1.95, 0.5), Vector2(2.6, 0.5), Vector2(2.6, 0.3)]), 30, GentleUtil.gl("yellow"), false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), PackedVector2Array([Vector2(3.0, 0.0), Vector2(3.0, 0.8), Vector2(2.9, 0.8), Vector2(2.9, 0.0)]), 30, GentleUtil.gl("coral"), false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, 0.0)), PackedVector2Array([Vector2(2.95, 0.0), Vector2(2.95, 0.4)]), 30, GentleUtil.gs("sky"), false)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.0)), 2.95, 0.05, 30, 4, GentleUtil.mt("gold"))
	for i: int in 15:
		var a: float = TAU * float(i) / 15.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		GentleUtil.rod(kit, out * 2.95 + Vector3(0.0, 1.1, 0.0), out * 2.95 + Vector3(0.0, 2.6, 0.0), 0.06, GentleUtil.mt("gold"), 4)
	# Canopy.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.55, 0.0)), PackedVector2Array([Vector2(3.3, 0.0), Vector2(3.15, 0.15), Vector2(1.25, 0.55)]), 30, GentleUtil.gl("coral"), false, 0.0, PackedColorArray([GentleUtil.gl("coral"), GentleUtil.gl("warm")]))
	GentleUtil.flat_ring(kit, 2.55, 1.25, 3.3, 30, GentleUtil.gl("sky"), PackedColorArray(), false)
	GentleUtil.scallops(kit, 2.55, 3.3, 30, 0.3, [GentleUtil.gl("yellow"), GentleUtil.gl("coral")], 0.05)
	for i2: int in 30:
		var a2: float = TAU * (float(i2) + 0.5) / 30.0
		GentleUtil.bulb(kit, Vector3(cos(a2) * 3.36, 2.3, sin(a2) * 3.36), 0.08, GentleUtil.gw("yellow"))
