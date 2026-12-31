# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Space port set: white and silver hull, navy trim, cyan and violet glow,
## orange for safety. Walls are 3.0 tall, roofs sit on y = 3.0.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const HULL: String = "#F2F6FF"
const HULL_D: String = "#C9D6EE"
const NAVY: String = "#22305C"
const CYAN: String = "#35E3FF"
const VIOLET: String = "#8450E6"
const ORANGE: String = "#FF9326"


static func build(id: String, _style: ModelStyle, params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var posts: bool = bool(params.get("posts", true))
	match id:
		"space_wall_panel":
			_wall_panel(kit)
		"space_wall_glass":
			_wall_glass(kit)
		"space_roof_dome":
			_roof_dome(kit, posts)
		"space_roof_hatch":
			_roof_hatch(kit, posts)
		"space_dish":
			_dish(kit)
		"space_rocket":
			_rocket(kit)
		"space_robot":
			_robot(kit)
		"space_beacon":
			_beacon(kit)
		"space_crystal_tree":
			_crystal_tree(kit)
		"space_glow_fern":
			_glow_fern(kit)
		"space_wall_door":
			_wall_door(kit)
		"space_edge_trim":
			_edge_trim(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _wall_panel(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.2), Vector3(2.0, 0.3, 0.2), K.gl(NAVY), 0.04)
	for i: int in 4:
		var x0: float = -2.0 + 1.0 * float(i)
		var c: Color = K.gl(HULL) if i % 2 == 0 else K.gl("#E1EAFB")
		kit.block(Vector3(x0 + 0.03, 0.3, -0.18), Vector3(x0 + 0.97, 2.75, 0.18), c, 0.06)
		# Rivets in the corners.
		for ry: float in [0.5, 2.55]:
			for rx: float in [0.12, 0.88]:
				kit.sphere(Vector3(x0 + rx, ry, 0.19), 0.045, K.me("#8FA0C4"), 4, 2, true)
				kit.sphere(Vector3(x0 + rx, ry, -0.19), 0.045, K.me("#8FA0C4"), 4, 2, true)
	kit.block(Vector3(-2.0, 2.75, -0.24), Vector3(2.0, 3.0, 0.24), K.gl(NAVY), 0.05)
	# Glow strips, a hazard band and a round hatch.
	K.sb(kit, Vector3(-1.9, 2.4, 0.18), Vector3(-0.1, 2.48, 0.21), K.gw(CYAN))
	K.sb(kit, Vector3(-1.9, 2.4, -0.21), Vector3(-0.1, 2.48, -0.18), K.gw(CYAN))
	for k: int in 8:
		var c2: Color = K.gl("yellow") if k % 2 == 0 else K.gl(NAVY)
		K.sb(kit, Vector3(0.2 + 0.22 * float(k), 0.32, 0.18), Vector3(0.4 + 0.22 * float(k), 0.52, 0.21), c2)
	kit.cylinder(Vector3(1.0, 1.6, 0.18), Vector3(1.0, 1.6, 0.26), 0.5, 0.5, 12, K.gl(HULL_D), true, true)
	K.torus(kit, Vector3(1.0, 1.6, 0.26), 0.5, 0.06, K.me("#8FA0C4"), Vector3.BACK, 12, 4)
	kit.cylinder(Vector3(1.0, 1.6, 0.26), Vector3(1.0, 1.6, 0.34), 0.16, 0.16, 8, K.gl(ORANGE), true, true)
	kit.cylinder(Vector3(1.0, 1.6, -0.18), Vector3(1.0, 1.6, -0.26), 0.5, 0.5, 12, K.gl(HULL_D), true, true)
	K.torus(kit, Vector3(1.0, 1.6, -0.26), 0.5, 0.06, K.me("#8FA0C4"), Vector3.BACK, 12, 4)
	K.wall_posts(kit, 0.28, K.gl(NAVY))


static func _wall_glass(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.2), Vector3(2.0, 0.35, 0.2), K.gl(NAVY), 0.04)
	kit.block(Vector3(-2.0, 2.75, -0.2), Vector3(2.0, 3.0, 0.2), K.gl(NAVY), 0.04)
	for i: int in 4:
		var x0: float = -2.0 + 1.0 * float(i)
		var tint: Color = K.gs("#9FE8FF") if i % 2 == 0 else K.gs("#B9F0FF")
		K.sb(kit, Vector3(x0 + 0.06, 0.35, -0.04), Vector3(x0 + 0.94, 2.75, 0.04), tint)
	for j: int in 5:
		var x: float = -2.0 + 1.0 * float(j)
		kit.block(Vector3(x - 0.07, 0.3, -0.12), Vector3(x + 0.07, 2.8, 0.12), K.me("#B7C4E0"), 0.02)
	K.sb(kit, Vector3(-1.95, 0.4, 0.14), Vector3(1.95, 0.46, 0.17), K.gw(CYAN))
	K.sb(kit, Vector3(-1.95, 0.4, -0.17), Vector3(1.95, 0.46, -0.14), K.gw(CYAN))
	for k: int in 4:
		K.bulb(kit, Vector3(-1.5 + 1.0 * float(k), 2.62, 0.16), 0.06, K.gw(VIOLET))
	K.wall_posts(kit, 0.24, K.gl(NAVY))


static func _roof_dome(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.me("#C9D4E0"), K.me("navy"))
	kit.block(Vector3(-2.15, 3.0, -2.15), Vector3(2.15, 3.3, 2.15), K.mt(HULL), 0.06)
	kit.block(Vector3(-2.1, 3.3, -2.1), Vector3(2.1, 3.36, 2.1), K.mt(NAVY), 0.0)
	K.dome(kit, Vector3(0.0, 3.36, 0.0), 1.95, K.gs("#9FE8FF"), 16, 7, 0.85)
	# Metal ribs over the glass.
	for i: int in 6:
		var a: float = PI * float(i) / 6.0
		var pts: PackedVector3Array = PackedVector3Array()
		for j: int in 8:
			var t: float = PI * float(j) / 7.0
			pts.append(Vector3(cos(a) * cos(t) * 1.99, 3.36 + sin(t) * 1.7, sin(a) * cos(t) * 1.99))
		K.path_tube(kit, pts, 0.045, 0.045, K.me("#B7C4E0"), 4)
	K.torus(kit, Vector3(0.0, 3.4, 0.0), 1.95, 0.07, K.me("#B7C4E0"), Vector3.UP, 16, 4)
	kit.sphere(Vector3(0.0, 5.12, 0.0), 0.16, K.gw(ORANGE), 7, 5, true)
	kit.cylinder(Vector3(0.0, 5.0, 0.0), Vector3(0.0, 5.12, 0.0), 0.08, 0.08, 6, K.me("#B7C4E0"), true, true)
	for k: int in 4:
		var a2: float = float(k) * PI * 0.5 + PI * 0.25
		K.bulb(kit, Vector3(cos(a2) * 2.05, 3.2, sin(a2) * 2.05), 0.09, K.gw(CYAN))
	if not posts:
		K.roof_fit(kit, K.me("#C9D4E0"))


static func _roof_hatch(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.me("#C9D4E0"), K.me("navy"))
	kit.block(Vector3(-2.15, 3.0, -2.15), Vector3(2.15, 3.3, 2.15), K.mt(HULL), 0.06)
	for k: int in 6:
		var c: Color = K.gl("yellow") if k % 2 == 0 else K.gl(NAVY)
		K.sb(kit, Vector3(-2.1 + 0.7 * float(k), 3.3, 1.7), Vector3(-1.75 + 0.7 * float(k), 3.33, 2.1), c)
		K.sb(kit, Vector3(-2.1 + 0.7 * float(k), 3.3, -2.1), Vector3(-1.75 + 0.7 * float(k), 3.33, -1.7), c)
	kit.cylinder(Vector3(0.0, 3.3, 0.0), Vector3(0.0, 3.6, 0.0), 1.25, 1.15, 14, K.gl(HULL_D), true, true)
	K.torus(kit, Vector3(0.0, 3.6, 0.0), 1.15, 0.09, K.me("#8FA0C4"), Vector3.UP, 14, 4)
	kit.cylinder(Vector3(0.0, 3.6, 0.0), Vector3(0.0, 3.72, 0.0), 1.0, 0.95, 14, K.gl(NAVY), true, true)
	# Wheel handle and status lights.
	K.torus(kit, Vector3(0.0, 3.85, 0.0), 0.45, 0.06, K.me("#B7C4E0"), Vector3.UP, 10, 4)
	for i: int in 4:
		var a: float = float(i) * PI * 0.5
		kit.cylinder(Vector3(0.0, 3.85, 0.0), Vector3(cos(a) * 0.45, 3.85, sin(a) * 0.45), 0.05, 0.05, 4, K.me("#B7C4E0"), false, false)
	kit.sphere(Vector3(0.0, 3.85, 0.0), 0.12, K.gl(ORANGE), 6, 4, true)
	for i2: int in 6:
		var a2: float = TAU * float(i2) / 6.0
		K.bulb(kit, Vector3(cos(a2) * 0.85, 3.74, sin(a2) * 0.85), 0.07, K.gw(CYAN) if i2 % 2 == 0 else K.gw(VIOLET))
	kit.cylinder(Vector3(1.6, 3.3, -1.2), Vector3(1.6, 4.6, -1.2), 0.04, 0.03, 5, K.me("#B7C4E0"), true, true)
	kit.sphere(Vector3(1.6, 4.65, -1.2), 0.1, K.gw("red"), 6, 4, true)
	if not posts:
		K.roof_fit(kit, K.me("#C9D4E0"))


static func _dish(kit: MeshKit) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.5, 0.0), Vector2(1.4, 0.2), Vector2(0.6, 0.35), Vector2(0.4, 0.5), Vector2(0.0, 0.5)]), 12, K.gl(NAVY), true)
	kit.cylinder(Vector3(0.0, 0.5, 0.0), Vector3(0.0, 1.8, 0.0), 0.3, 0.22, 8, K.gl(HULL), true, true)
	kit.block(Vector3(-0.45, 1.7, -0.3), Vector3(0.45, 2.1, 0.3), K.gl(HULL_D), 0.05)
	# The dish, tilted up toward the sky.
	var st: int = kit.size()
	var prof: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		var r: float = 1.9 * float(i) / 8.0
		prof.append(Vector2(r, r * r * 0.32))
	var back: PackedVector2Array = PackedVector2Array()
	for i2: int in 9:
		var r2: float = 1.9 * float(8 - i2) / 8.0
		back.append(Vector2(r2, r2 * r2 * 0.32 - 0.1))
	kit.lathe(Transform3D.IDENTITY, prof, 14, K.me("#C9D6EE"), true)
	var rim: PackedVector2Array = PackedVector2Array([Vector2(1.9, 1.156), Vector2(1.9, 1.056)])
	kit.lathe(Transform3D.IDENTITY, rim, 14, K.gl(HULL), true)
	kit.lathe(Transform3D.IDENTITY, back, 14, K.gl(HULL), true)
	for i3: int in 3:
		var a: float = TAU * float(i3) / 3.0
		kit.cylinder(Vector3(cos(a) * 1.7, 0.92, sin(a) * 1.7), Vector3(0.0, 1.5, 0.0), 0.03, 0.03, 4, K.me("#8FA0C4"), false, false)
	kit.cylinder(Vector3(0.0, 1.45, 0.0), Vector3(0.0, 1.75, 0.0), 0.1, 0.12, 6, K.gl(ORANGE), true, true)
	kit.sphere(Vector3(0.0, 1.8, 0.0), 0.1, K.gw(CYAN), 6, 4, true)
	kit.transform_from(st, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-55.0)), Vector3(0.0, 2.2, 0.15)))
	kit.sphere(Vector3(-1.2, 0.55, 1.0), 0.1, K.gw("red"), 6, 4, true)
	kit.sphere(Vector3(1.2, 0.55, -1.0), 0.1, K.gw(CYAN), 6, 4, true)


static func _rocket(kit: MeshKit) -> void:
	# Launch pad with a hazard ring.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(3.6, 0.0), Vector2(3.6, 0.3), Vector2(0.0, 0.3)]), 16, K.gl(NAVY), false)
	for k: int in 16:
		var a0: float = TAU * float(k) / 16.0
		var a1: float = TAU * float(k + 1) / 16.0
		var c: Color = K.gl("yellow") if k % 2 == 0 else K.gl(NAVY)
		kit.quad_flat(Vector3(cos(a0) * 3.0, 0.32, sin(a0) * 3.0), Vector3(cos(a1) * 3.0, 0.32, sin(a1) * 3.0), Vector3(cos(a1) * 3.5, 0.32, sin(a1) * 3.5), Vector3(cos(a0) * 3.5, 0.32, sin(a0) * 3.5), c, Vector3.UP)
	# Fins first, then the body.
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-out.z, 0.0, out.x)
		var p0: Vector3 = out * 0.9 + Vector3(0.0, 1.4, 0.0)
		var p1: Vector3 = out * 1.9 + Vector3(0.0, 0.6, 0.0)
		var p2: Vector3 = out * 0.9 + Vector3(0.0, 3.2, 0.0)
		kit.tri_flat(p0 + side * 0.06, p1 + side * 0.06, p2 + side * 0.06, K.gl(ORANGE), side)
		kit.tri_flat(p0 - side * 0.06, p1 - side * 0.06, p2 - side * 0.06, K.gl(ORANGE), -side)
		kit.quad_flat(p0 + side * 0.06, p1 + side * 0.06, p1 - side * 0.06, p0 - side * 0.06, K.gl(ORANGE), Vector3.DOWN)
		kit.quad_flat(p1 + side * 0.06, p2 + side * 0.06, p2 - side * 0.06, p1 - side * 0.06, K.gl("#E07A12"), out)
		kit.cylinder(Vector3(out.x * 1.2, 0.3, out.z * 1.2), Vector3(out.x * 0.8, 0.7, out.z * 0.8), 0.14, 0.12, 6, K.gl(HULL_D), true, true)
	var body: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.5), Vector2(0.7, 0.5), Vector2(1.0, 0.9), Vector2(1.12, 1.8), Vector2(1.1, 3.6), Vector2(0.95, 5.0), Vector2(0.6, 6.2), Vector2(0.0, 7.2)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), body, 14, K.gl(HULL), true)
	var nose: PackedVector2Array = PackedVector2Array([Vector2(0.62, 5.8), Vector2(0.45, 6.4), Vector2(0.0, 7.2)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), nose, 14, K.gl("red"), true)
	K.torus(kit, Vector3(0.0, 1.5, 0.0), 1.12, 0.07, K.gl(NAVY), Vector3.UP, 14, 4)
	K.torus(kit, Vector3(0.0, 4.6, 0.0), 1.04, 0.09, K.gl("red"), Vector3.UP, 14, 4)
	kit.cylinder(Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.8, 0.0), 0.5, 0.65, 10, K.me("#8FA0C4"), true, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.0, 0.45)]), 10, K.gw(ORANGE), true)
	# Portholes.
	for py: float in [3.4, 4.3]:
		kit.sphere(Vector3(0.0, py, 1.05), 0.32, K.gs("#9FE8FF"), 10, 7, true, Vector3(1.0, 1.0, 0.35))
		K.torus(kit, Vector3(0.0, py, 1.04), 0.33, 0.06, K.me("#B7C4E0"), Vector3.BACK, 10, 4)
	# A gantry tower on one side with a walkway to the rocket.
	var tx: float = -2.6
	for corner: Vector2 in [Vector2(-0.35, -0.35), Vector2(0.35, -0.35), Vector2(0.35, 0.35), Vector2(-0.35, 0.35)]:
		K.sb(kit, Vector3(tx + corner.x - 0.06, 0.3, corner.y - 0.06), Vector3(tx + corner.x + 0.06, 5.8, corner.y + 0.06), K.gl("red"))
	for y: float in [1.2, 2.6, 4.0, 5.4]:
		K.sb(kit, Vector3(tx - 0.4, y, -0.4), Vector3(tx + 0.4, y + 0.06, 0.4), K.gl("red"))
		K.beam(kit, Vector3(tx - 0.35, y, 0.35), Vector3(tx + 0.35, y + 1.4, 0.35), 0.03, K.gl("red"))
	K.sb(kit, Vector3(tx + 0.4, 3.9, -0.2), Vector3(-0.9, 4.0, 0.2), K.gl(HULL_D))
	K.bulb(kit, Vector3(tx, 5.95, 0.0), 0.14, K.gw("red"))


static func _robot(kit: MeshKit) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 0.0), Vector2(0.85, 0.25), Vector2(0.0, 0.3)]), 12, K.gl(NAVY), true)
	# Legs and feet.
	for sx: float in [-0.28, 0.28]:
		kit.cylinder(Vector3(sx, 0.3, 0.0), Vector3(sx, 1.0, 0.0), 0.12, 0.11, 8, K.me("#B7C4E0"), true, true)
		kit.block(Vector3(sx - 0.2, 0.3, -0.25), Vector3(sx + 0.2, 0.5, 0.35), K.gl("sky"), 0.04)
	# Body, chest panel, head, visor, antenna.
	kit.block(Vector3(-0.5, 1.0, -0.4), Vector3(0.5, 2.0, 0.4), K.gl(HULL), 0.12, 2)
	K.sb(kit, Vector3(-0.3, 1.4, 0.4), Vector3(0.3, 1.8, 0.43), K.gl(NAVY))
	for k: int in 3:
		K.bulb(kit, Vector3(-0.18 + 0.18 * float(k), 1.6, 0.46), 0.06, [K.gw(CYAN), K.gw(ORANGE), K.gw(VIOLET)][k])
	kit.block(Vector3(-0.42, 1.05, 0.4), Vector3(0.42, 1.3, 0.42), K.gl("sky"), 0.0)
	kit.sphere(Vector3(0.0, 2.45, 0.0), 0.48, K.gl(HULL), 12, 8, true)
	kit.sphere(Vector3(0.0, 2.45, 0.2), 0.38, K.gs("#22305C"), 10, 7, true, Vector3(1.1, 0.75, 0.9))
	kit.sphere(Vector3(-0.15, 2.5, 0.52), 0.07, K.gw(CYAN), 5, 3, true)
	kit.sphere(Vector3(0.15, 2.5, 0.52), 0.07, K.gw(CYAN), 5, 3, true)
	kit.cylinder(Vector3(0.0, 2.9, 0.0), Vector3(0.0, 3.4, 0.0), 0.03, 0.03, 5, K.me("#B7C4E0"), false, true)
	kit.sphere(Vector3(0.0, 3.45, 0.0), 0.1, K.gw(ORANGE), 6, 4, true)
	# One arm down, one raised in a wave.
	kit.cylinder(Vector3(-0.5, 1.8, 0.0), Vector3(-0.8, 1.1, 0.1), 0.1, 0.09, 6, K.me("#B7C4E0"), true, true)
	kit.sphere(Vector3(-0.82, 1.05, 0.1), 0.14, K.gl(ORANGE), 7, 5, true)
	kit.cylinder(Vector3(0.5, 1.8, 0.0), Vector3(0.85, 2.3, 0.1), 0.1, 0.09, 6, K.me("#B7C4E0"), true, true)
	kit.cylinder(Vector3(0.85, 2.3, 0.1), Vector3(0.9, 2.9, 0.2), 0.09, 0.08, 6, K.me("#B7C4E0"), true, true)
	kit.sphere(Vector3(0.9, 2.95, 0.2), 0.14, K.gl(ORANGE), 7, 5, true)


static func _beacon(kit: MeshKit) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.8, 0.0), Vector2(0.7, 0.3), Vector2(0.3, 0.5), Vector2(0.0, 0.5)]), 8, K.gl(NAVY), true)
	for j: int in 6:
		var y: float = 0.5 + 0.6 * float(j)
		var r0: float = 0.3 - 0.03 * float(j)
		var r1: float = 0.3 - 0.03 * float(j + 1)
		kit.cylinder(Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.6, 0.0), r0, r1, 8, K.gl(HULL) if j % 2 == 0 else K.gl("red"), false, true)
	K.torus(kit, Vector3(0.0, 3.0, 0.0), 0.35, 0.05, K.me("#B7C4E0"), Vector3.UP, 10, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.3, 0.12), Vector2(0.0, 0.12)]), 8, K.gl(NAVY), false)
	kit.sphere(Vector3(0.0, 4.4, 0.0), 0.3, K.gw(CYAN), 10, 7, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.65, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.05, 0.25), Vector2(0.0, 0.3)]), 8, K.gl(NAVY), true)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		kit.cylinder(Vector3(cos(a) * 0.3, 3.4, sin(a) * 0.3), Vector3(cos(a) * 0.7, 3.8, sin(a) * 0.7), 0.03, 0.03, 4, K.me("#B7C4E0"), false, false)
		K.bulb(kit, Vector3(cos(a) * 0.72, 3.83, sin(a) * 0.72), 0.08, K.gw(VIOLET))


static func _crystal_tree(kit: MeshKit) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.7, 0.0), Vector2(1.4, 0.3), Vector2(0.8, 0.55), Vector2(0.0, 0.6)]), 8, K.mt("#3C4A7C"), true)
	var cols: Array[String] = [VIOLET, CYAN, "#FF6BD6", "#4EDBA6", CYAN, VIOLET, "#FF6BD6"]
	for i: int in 7:
		var a: float = TAU * float(i) / 7.0 + 0.3
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var lean: float = 0.35 + 0.1 * float(i % 3)
		var base: Vector3 = out * 0.7 + Vector3(0.0, 0.3, 0.0)
		var tip: Vector3 = out * (0.7 + 1.5 * lean) + Vector3(0.0, 2.2 + 0.4 * float(i % 3), 0.0)
		_crystal(kit, base, tip, 0.3 - 0.03 * float(i % 3), cols[i])
	_crystal(kit, Vector3(0.0, 0.3, 0.0), Vector3(0.1, 4.8, 0.0), 0.5, VIOLET)
	_crystal(kit, Vector3(0.2, 0.3, 0.3), Vector3(0.4, 3.2, 0.5), 0.3, CYAN)
	for k: int in 4:
		var a2: float = float(k) * 1.6 + 0.5
		K.bulb(kit, Vector3(cos(a2) * 1.2, 0.5, sin(a2) * 1.2), 0.1, K.gw(CYAN))


## A six sided crystal spire from base to tip, glass body with a glowing tip.
static func _crystal(kit: MeshKit, base: Vector3, tip: Vector3, r: float, hex: String) -> void:
	var dir: Vector3 = (tip - base)
	var shaft_end: Vector3 = base + dir * 0.8
	kit.cylinder(base, shaft_end, r, r * 0.85, 6, K.gs(hex), true, false)
	kit.cylinder(shaft_end, tip, r * 0.85, 0.0, 6, K.gw(hex), true, false)


static func _glow_fern(kit: MeshKit) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.8, 0.0), Vector2(0.6, 0.2), Vector2(0.0, 0.3)]), 8, K.mt("#3C4A7C"), true)
	kit.sphere(Vector3(0.0, 0.45, 0.0), 0.28, K.mt("#4EDBA6"), 8, 5, true)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0 + 0.2
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var c0: Color = K.mt("#12B5B0")
		var c1: Color = K.mt("#4EDBA6")
		K.frond(kit, Vector3(0.0, 0.6, 0.0), d, 1.6 + 0.3 * float(k % 2), 0.28, 1.1, 1.0, c0, c1, 4)
		K.bulb(kit, Vector3(d.x * (1.5 + 0.3 * float(k % 2)), 0.6 + 1.1 - 1.0 + 0.1, d.z * (1.5 + 0.3 * float(k % 2))), 0.09, K.gw(CYAN) if k % 2 == 0 else K.gw("#FF6BD6"))


const WP = preload("res://src/models/scenery/wall_parts.gd")
const COOL: String = "#BFF3FF"


## An airlock wall, 2.4 m wide opening: hull panels either side, glowing cyan
## edges, a hazard striped header with a round status light, one door plate
## slid half open and a lit corridor behind.
static func _wall_door(kit: MeshKit) -> void:
	for sx: float in [-1.0, 1.0]:
		var x0: float = 1.2 if sx > 0.0 else -2.0
		var x1: float = 2.0 if sx > 0.0 else -1.2
		kit.block(Vector3(x0, 0.0, -0.2), Vector3(x1, 0.3, 0.2), K.gl(NAVY), 0.0)
		kit.block(Vector3(x0 + 0.03, 0.3, -0.18), Vector3(x1 - 0.03, 2.4, 0.18), K.gl(HULL), 0.0)
		K.sb(kit, Vector3(x0 + 0.2, 0.6, 0.18), Vector3(x1 - 0.2, 0.66, 0.21), K.gl(HULL_D))
		K.sb(kit, Vector3(x0 + 0.2, 0.6, -0.21), Vector3(x1 - 0.2, 0.66, -0.18), K.gl(HULL_D))
		K.sb(kit, Vector3(x0 + 0.2, 1.4, 0.18), Vector3(x1 - 0.2, 1.46, 0.21), K.gl(HULL_D))
		K.sb(kit, Vector3(x0 + 0.2, 1.4, -0.21), Vector3(x1 - 0.2, 1.46, -0.18), K.gl(HULL_D))
	kit.block(Vector3(-1.2, 2.4, -0.2), Vector3(1.2, 2.75, 0.2), K.gl(HULL), 0.0)
	kit.block(Vector3(-2.0, 2.4, -0.18), Vector3(-1.2, 2.75, 0.18), K.gl(HULL), 0.0)
	kit.block(Vector3(1.2, 2.4, -0.18), Vector3(2.0, 2.75, 0.18), K.gl(HULL), 0.0)
	kit.block(Vector3(-2.0, 2.75, -0.24), Vector3(2.0, 3.0, 0.24), K.gl(NAVY), 0.0)
	# Glowing edges of the opening.
	for sx2: float in [-1.2, 1.2]:
		K.sb(kit, Vector3(sx2 - 0.05, 0.3, -0.21), Vector3(sx2 + 0.05, 2.4, 0.21), K.gw(CYAN))
	K.sb(kit, Vector3(-1.2, 2.34, -0.21), Vector3(1.2, 2.4, 0.21), K.gw(CYAN))
	# Hazard stripes and the round status light on the header, both faces.
	for k: int in 8:
		var c: Color = K.gl("yellow") if k % 2 == 0 else K.gl(NAVY)
		K.sb(kit, Vector3(-1.0 + 0.25 * float(k), 2.45, 0.18), Vector3(-0.75 + 0.25 * float(k), 2.7, 0.21), c)
		K.sb(kit, Vector3(-1.0 + 0.25 * float(k), 2.45, -0.21), Vector3(-0.75 + 0.25 * float(k), 2.7, -0.18), c)
	# One plate slid half across the opening.
	K.sb(kit, Vector3(-1.15, 0.3, 0.06), Vector3(-0.55, 2.34, 0.12), K.gl(HULL_D))
	kit.sphere(Vector3(0.9, 2.6, 0.27), 0.12, K.gw(ORANGE), 5, 2, true)
	kit.sphere(Vector3(0.9, 2.6, -0.27), 0.12, K.gw(ORANGE), 5, 2, true)
	for sd: float in [1.0, -1.0]:
		WP.lantern(kit, -1.6, 1.9, 0.2, sd, K.me("#8FA0C4"), K.gw(CYAN))
		WP.lantern(kit, 1.6, 1.9, 0.2, sd, K.me("#8FA0C4"), K.gw(CYAN))
	K.wall_posts(kit, 0.26, K.gl(NAVY))


## A top trim: a low hull band with a cyan glow strip and four antenna fins
## with orange tip lights.
static func _edge_trim(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.22), Vector3(2.0, 0.12, 0.22), K.gl(NAVY), 0.0)
	kit.block(Vector3(-2.0, 0.12, -0.18), Vector3(2.0, 0.5, 0.18), K.gl(HULL), 0.0)
	K.sb(kit, Vector3(-1.95, 0.28, 0.18), Vector3(1.95, 0.34, 0.21), K.gw(CYAN))
	K.sb(kit, Vector3(-1.95, 0.28, -0.21), Vector3(1.95, 0.34, -0.18), K.gw(CYAN))
	for i: int in 4:
		var x: float = -1.5 + 1.0 * float(i)
		var h: float = 0.95 if i % 2 == 0 else 0.7
		K.sb(kit, Vector3(x - 0.04, 0.5, -0.04), Vector3(x + 0.04, h, 0.04), K.me("#8FA0C4"))
		kit.sphere(Vector3(x, h + 0.05, 0.0), 0.07, K.gw(ORANGE), 5, 2, true)
