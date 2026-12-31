# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Bumper boats, 5 by 5 tiles. Aqua, coral and sun yellow with white and gold.
## A round pool with a striped rim, a fountain island in the middle, a wooden
## pier with a booth and flags, and five round inflatable boats that circle on
## three lanes, so they never touch. 10 seats, 2 to a boat. Seat order: boat
## by boat.

const WATER_Y: float = 0.55
const POOL_R: float = 8.5
const LANES: Array[float] = [3.4, 6.3]
const BOAT_SCALE: float = 1.45


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_pool(kit)
	_island(kit)
	_pier(kit)
	_rim_posts(kit)
	var tones: Array[String] = ["coral", "yellow", "mint", "magenta", "orange"]
	# Lane, start angle, speed (radians per second at full speed), tone.
	var plan: Array[Array] = [
			[0, 0.5, 0.36, 0], [0, 0.5 + PI, 0.36, 1], [1, 0.0, -0.24, 2], [1, TAU / 3.0, -0.24, 3], [1, 2.0 * TAU / 3.0, -0.24, 4],
	]
	for i: int in plan.size():
		var lane: int = int(plan[i][0])
		var a: float = float(plan[i][1])
		var speed: float = float(plan[i][2])
		var orbit: MeshKit = MeshKit.new()
		var orbit_i: int = ContentUtil.add_part(result, orbit, Transform3D(Basis.IDENTITY, Vector3(0.0, WATER_Y, 0.0)), -1, "spin", Vector3.UP, speed, 0.0, 0.0)
		var boat: MeshKit = MeshKit.new()
		_boat(boat, tones[int(plan[i][3])])
		var heading: Vector3 = GentleUtil.tangent(a) * signf(speed)
		var xf: Transform3D = Transform3D(GentleUtil.yaw_to(heading), Vector3(cos(a) * LANES[lane], 0.0, sin(a) * LANES[lane]))
		var part: int = ContentUtil.add_part(result, boat, xf, orbit_i, "bob", Vector3.UP, 0.35 + 0.05 * float(i), 0.06, 0.2 * float(i))
		for sx: float in [-0.3, 0.3]:
			ContentUtil.add_seat(result, part, Transform3D(Basis.IDENTITY, Vector3(sx * BOAT_SCALE, 0.62, 0.22)))
	result.lights = [Vector3(0.0, 2.4, 0.0), Vector3(-2.0, 2.6, 9.4), Vector3(2.0, 2.6, 9.4)]
	return ContentUtil.finish(result, kit)


static func _pool(kit: MeshKit) -> void:
	# Rim: white sides, a top ring striped in two colors.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.6, 0.0), Vector2(9.6, 0.5), Vector2(9.7, 0.55), Vector2(9.7, 0.9)]), 32, GentleUtil.gl("warm"), false)
	GentleUtil.flat_ring(kit, 0.9, POOL_R + 0.1, 9.7, 32, GentleUtil.gl("teal"), PackedColorArray([GentleUtil.gl("teal"), GentleUtil.gl("yellow")]))
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(POOL_R + 0.1, 0.9), Vector2(POOL_R + 0.1, WATER_Y - 0.02)]), 32, GentleUtil.gl("white"), false)
	# Water: a deep center fading to shallow, with foam lines.
	GentleUtil.flat_ring(kit, WATER_Y, 0.0, POOL_R + 0.1, 32, GentleUtil.gl("water"))
	GentleUtil.flat_ring(kit, WATER_Y + 0.005, 0.0, 6.0, 32, GentleUtil.gl("deep"))
	GentleUtil.flat_ring(kit, WATER_Y + 0.01, 0.0, 5.2, 32, GentleUtil.gl("water"))
	GentleUtil.flat_ring(kit, WATER_Y + 0.015, 0.0, 3.6, 32, GentleUtil.gl("deep"))
	GentleUtil.flat_ring(kit, WATER_Y + 0.02, 0.0, 3.4, 32, GentleUtil.gl("water"))
	for r: float in [3.65, 5.6, 7.4]:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, WATER_Y + 0.03, 0.0)), r, 0.03, 32, 3, GentleUtil.gl("white"))
	# Lily pads and a few flowers near the rim.
	for i: int in 6:
		var a: float = 0.5 + 1.0 * float(i) + 0.3 * float(i % 2)
		var rr: float = 7.9
		var p: Vector3 = Vector3(cos(a) * rr, WATER_Y + 0.03, sin(a) * rr)
		kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0.45, 0.0), Vector2(0.0, 0.03)]), 8, GentleUtil.gl("leaf2"), false)
		kit.sphere(p + Vector3(0.1, 0.1, 0.0), 0.12, GentleUtil.c("blossom"), 5, 3, true)


# A round island with a tiered fountain and a ring of jets.
static func _island(kit: MeshKit) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, WATER_Y - 0.1, 0.0)), PackedVector2Array([Vector2(1.7, 0.0), Vector2(1.5, 0.6), Vector2(0.0, 0.6)]), 14, GentleUtil.gl("warm"), false)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, WATER_Y + 0.5, 0.0)), 1.55, 0.08, 14, 5, GentleUtil.mt("gold"))
	var y: float = WATER_Y + 0.5
	kit.cylinder(Vector3(0.0, y, 0.0), Vector3(0.0, y + 1.9, 0.0), 0.3, 0.2, 8, GentleUtil.gl("white"), true, true)
	var bowl: PackedColorArray = PackedColorArray([GentleUtil.gl("teal"), GentleUtil.gl("warm")])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.3, 0.0)), PackedVector2Array([Vector2(1.2, 0.35), Vector2(1.0, 0.1), Vector2(0.6, 0.0), Vector2(0.0, 0.0)]), 12, GentleUtil.gl("teal"), true, 0.0, bowl)
	GentleUtil.flat_ring(kit, y + 0.5, 0.0, 1.0, 12, GentleUtil.gl("water"))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y + 1.3, 0.0)), PackedVector2Array([Vector2(0.7, 0.3), Vector2(0.55, 0.1), Vector2(0.3, 0.0), Vector2(0.0, 0.0)]), 12, GentleUtil.gl("yellow"), true)
	GentleUtil.flat_ring(kit, y + 1.58, 0.0, 0.62, 12, GentleUtil.gl("water"))
	# The jet and falling drops.
	GentleUtil.rod(kit, Vector3(0.0, y + 1.7, 0.0), Vector3(0.0, y + 3.2, 0.0), 0.07, GentleUtil.gs("water"), 5)
	kit.sphere(Vector3(0.0, y + 3.3, 0.0), 0.2, GentleUtil.gl("white"), 7, 5, true)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		kit.sphere(Vector3(cos(a) * 0.5, y + 2.7 - 0.25 * float(k % 2), sin(a) * 0.5), 0.1, GentleUtil.gl("white"), 5, 3, true)
		GentleUtil.rod(kit, Vector3(cos(a) * 0.15, y + 3.2, sin(a) * 0.15), Vector3(cos(a) * 0.55, y + 2.4, sin(a) * 0.55), 0.03, GentleUtil.gs("water"), 3)
	GentleUtil.star(kit, Vector3(0.0, y + 3.8, 0.0), Vector3(0.0, 0.0, 1.0), 0.35, 0.06, GentleUtil.gw("yellow"))


# The wooden pier, boarding steps, booth, rope and life rings.
static func _pier(kit: MeshKit) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 9.5)), Vector3(2.2, 0.25, 0.5), GentleUtil.gl("wood"))
	for i: int in 7:
		var x: float = -1.8 + 0.6 * float(i)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.96, 9.5)), Vector3(0.27, 0.01, 0.5), GentleUtil.gl("wood_dark"))
	# Walkway from the rim to the pier edge, over the rim.
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 9.9)), Vector3(2.0, 0.5, 0.1), GentleUtil.gl("wood"))
	for sx: float in [-2.1, 2.1]:
		for z: float in [9.1, 9.9]:
			GentleUtil.rod(kit, Vector3(sx, 0.3, z), Vector3(sx, 2.0, z), 0.09, GentleUtil.mt("gold"), 5)
			GentleUtil.bulb(kit, Vector3(sx, 2.1, z), 0.14, GentleUtil.gw("yellow"))
		GentleUtil.rod(kit, Vector3(sx, 1.7, 9.1), Vector3(sx, 1.7, 9.9), 0.04, GentleUtil.gl("red"), 4)
	GentleUtil.bunting(kit, Vector3(-2.1, 2.0, 9.9), Vector3(2.1, 2.0, 9.9), 8, 0.35, 0.3, [GentleUtil.c("coral"), GentleUtil.c("yellow"), GentleUtil.c("mint"), GentleUtil.c("white")])
	GentleUtil.booth(kit, Transform3D(Basis.IDENTITY, Vector3(-4.6, 0.9, 9.0)), GentleUtil.gl("mint"), GentleUtil.gl("coral"), GentleUtil.gl("yellow"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	# Life rings on the booth side.
	for k: int in 3:
		GentleUtil.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-5.5 + 0.7 * float(k), 1.4, 9.0)), 0.25, 0.09, 12, 5, GentleUtil.gl("red") if k % 2 == 0 else GentleUtil.gl("white"))


# Lamp posts all round the rim with bunting between them.
static func _rim_posts(kit: MeshKit) -> void:
	var tops: Array[Vector3] = []
	var n: int = 10
	for i: int in n:
		var a: float = TAU * (float(i) + 0.5) / float(n)
		var base: Vector3 = Vector3(cos(a) * 9.15, 0.9, sin(a) * 9.15)
		if sin(a) > 0.8 and absf(cos(a)) < 0.7:
			tops.append(Vector3.ZERO)
			continue
		tops.append(GentleUtil.lamp(kit, base, 2.0, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	var bun: Array[Color] = [GentleUtil.c("coral"), GentleUtil.c("yellow"), GentleUtil.c("mint"), GentleUtil.c("white")]
	for i2: int in n:
		var a0: Vector3 = tops[i2]
		var a1: Vector3 = tops[(i2 + 1) % n]
		if a0 == Vector3.ZERO or a1 == Vector3.ZERO:
			continue
		GentleUtil.bunting(kit, a0 + Vector3(0.0, -0.1, 0.0), a1 + Vector3(0.0, -0.1, 0.0), 8, 0.4, 0.3, bun)


# A round inflatable boat. Front is -Z. Two riders sit side by side.
static func _boat(kit: MeshKit, tone_key: String) -> void:
	var tube: Color = GentleUtil.gl(tone_key)
	var start: int = kit.size()
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), 0.6, 0.3, 14, 7, tube)
	kit.cylinder(Vector3(0.0, 0.1, 0.0), Vector3(0.0, 0.28, 0.0), 0.62, 0.62, 14, GentleUtil.gl("deep"), true, false)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		kit.sphere(Vector3(cos(a) * 0.6, 0.3, sin(a) * 0.6) + Vector3(0.0, 0.3, 0.0), 0.0 + 0.1, GentleUtil.gl("white"), 5, 3, true, Vector3(1.0, 0.4, 1.0))
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.3)), Vector3.ZERO))
	# Seats, a steering wheel and a flag.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.3)), Vector3(0.5, 0.1, 0.18), GentleUtil.gl("white"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.45)), Vector3(0.48, 0.18, 0.05), GentleUtil.gl("white"))
	GentleUtil.torus(kit, Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3(0.0, 0.8, -0.35)), 0.15, 0.03, 8, 4, GentleUtil.mt("gold"))
	GentleUtil.rod(kit, Vector3(0.0, 0.5, -0.4), Vector3(0.0, 0.75, -0.4), 0.04, GentleUtil.mt("gold"), 4)
	GentleUtil.flag_pole(kit, Vector3(0.0, 0.6, 0.75), 1.3, Vector3(0.0, 0.0, 1.0), GentleUtil.c("red"), GentleUtil.mt("gold"))
	# A cute face on the front: eyes and a beak.
	for s: float in [-1.0, 1.0]:
		kit.sphere(Vector3(s * 0.28, 0.72, -1.0), 0.12, GentleUtil.gl("white"), 6, 4, true)
		kit.sphere(Vector3(s * 0.28, 0.72, -1.1), 0.06, GentleUtil.gl("navy"), 5, 3, true)
	kit.cylinder(Vector3(0.0, 0.5, -1.0), Vector3(0.0, 0.46, -1.45), 0.16, 0.05, 6, GentleUtil.gl("orange"), false, true)
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(BOAT_SCALE, BOAT_SCALE, BOAT_SCALE)), Vector3.ZERO))
