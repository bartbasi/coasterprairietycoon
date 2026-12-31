# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Deep Dive, 5 by 4 tiles. A yellow and brass submarine with a grinning bow
## hangs from a long arm on a lighthouse. The arm rocks, and the submarine
## plunges into a glass tank of coral and fish and climbs out again. Fish
## shoals circle the lighthouse, bubble columns rise, kelp sways and a chest
## opens and shuts. Palette: sun yellow, brass, teal water, coral red and
## orange, with white and navy.
## Seats: 6 rows of 4 on the deck. Parts: 0 the arm (swing), 1 the sub (pitch),
## 2 the propeller, 3 the periscope, 4 to 6 the shoals, 7 and 8 the bubbles,
## 9 and 10 the kelp, 11 the chest lid, 12 the lamp beam.

const U: GDScript = preload("res://src/models/rides/new_util_d.gd")
const TANK_X: float = 9.2
const TANK_Z: float = 5.5
const WALL_H: float = 8.0
const FLOOR_Y: float = 0.4
const WATER_Y: float = 7.4
const PIV: Vector3 = Vector3(-7.4, 9.2, 0.0)
const JOINT: Vector3 = Vector3(7.4, -3.0, 0.0)
const HULL_SHIFT: float = -3.4
const ARM_SWING: float = 0.46
const ROWS: int = 6


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	var lights: Array[Vector3] = []
	_quay(base, lights)
	_tank(base)
	_floor(base)
	_lighthouse(base)
	_corners(base, lights)
	# The arm on the lighthouse.
	var arm: MeshKit = MeshKit.new()
	_arm(arm)
	var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis.IDENTITY, PIV), -1, "swing", Vector3.BACK, 0.3, ARM_SWING, 0.0)
	# The submarine, hanging by its stern, pitching a little more than the arm.
	var sub: MeshKit = MeshKit.new()
	_sub(sub)
	var sub_i: int = ContentUtil.add_part(result, sub, Transform3D(Basis(Vector3.UP, -PI * 0.5), JOINT), arm_i, "swing", Vector3.RIGHT, 0.3, -ARM_SWING * 0.85, 0.0)
	var rz: float = -2.6 - 0.75
	for r: int in ROWS:
		var z: float = HULL_SHIFT + (-2.9 + 1.0 * float(r))
		for sx: float in [-1.14, -0.38, 0.38, 1.14]:
			ContentUtil.add_seat(result, sub_i, Transform3D(Basis.IDENTITY, Vector3(sx, -0.32, z)))
	rz = rz
	# The propeller and the periscope.
	var prop: MeshKit = MeshKit.new()
	_prop(prop)
	ContentUtil.add_part(result, prop, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.9, HULL_SHIFT + 4.75)), sub_i, "spin", Vector3(0.0, 0.0, 1.0), 9.0, 0.0, 0.0)
	var peri: MeshKit = MeshKit.new()
	_periscope(peri)
	ContentUtil.add_part(result, peri, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.2)), sub_i, "spin", Vector3.UP, 1.1, 0.0, 0.0)
	# Three shoals round the lighthouse.
	var shoal_cols: Array[Array] = [["orange", "white"], ["sky", "yellow"], ["pink", "mint"]]
	for i: int in 3:
		var fk: MeshKit = MeshKit.new()
		_shoal(fk, 1.3 + 0.3 * float(i), 6 - i, GentleUtil.gl(str(shoal_cols[i][0])), GentleUtil.gl(str(shoal_cols[i][1])), float(i))
		ContentUtil.add_part(result, fk, Transform3D(Basis.IDENTITY, Vector3(-4.4, 3.6 + 0.9 * float(i), 0.0)), -1, "spin", Vector3.UP, 0.55 - 0.2 * float(i) if i != 1 else -0.45, 0.0, 0.33 * float(i))
	# Two columns of bubbles.
	for b: int in 2:
		var bk: MeshKit = MeshKit.new()
		_bubbles(bk)
		ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, Vector3(-6.7 if b == 0 else 6.6, FLOOR_Y + 0.4, -3.8 if b == 0 else 3.7)), -1, "bob", Vector3.UP, 0.7 + 0.2 * float(b), 0.7, 0.5 * float(b))
	# Kelp.
	for k: int in 3:
		var kk: MeshKit = MeshKit.new()
		_kelp(kk)
		ContentUtil.add_part(result, kk, Transform3D(Basis(Vector3.UP, 1.0 + 2.0 * float(k)), Vector3([-4.2, 6.4, 0.6][k], FLOOR_Y, [0.8, 3.3, -2.7][k])), -1, "swing", Vector3.RIGHT, 0.35 + 0.1 * float(k), 0.22, 0.4 * float(k))
	# The chest with a lid that opens and shuts.
	var lid: MeshKit = MeshKit.new()
	_chest_lid(lid)
	ContentUtil.add_part(result, lid, Transform3D(Basis(Vector3.UP, 0.4), Vector3(4.8, FLOOR_Y + 0.75, -3.6)), -1, "swing", Vector3.RIGHT, 0.25, 0.5, 0.0)
	# The lamp beam on top of the lighthouse.
	var beam: MeshKit = MeshKit.new()
	_beam(beam)
	ContentUtil.add_part(result, beam, Transform3D(Basis.IDENTITY, Vector3(PIV.x, PIV.y + 2.3, 0.0)), -1, "spin", Vector3.UP, 1.3, 0.0, 0.0)
	for idle_i: int in range(4, result.parts.size()):
		ContentUtil.set_idle(result, idle_i, 1.0)
	lights.append(Vector3(PIV.x, PIV.y + 2.3, 0.0))
	lights.append(Vector3(0.0, 3.0, 0.0))
	lights.resize(mini(4, lights.size()))
	result.lights = lights
	return ContentUtil.finish(result, base)


# The wooden quay with a brass rail, life rings and steps.
static func _quay(kit: MeshKit, lights: Array[Vector3]) -> void:
	var wood: Color = GentleUtil.gl("wood")
	var wood2: Color = GentleUtil.tone(wood, 0.16)
	var gold: Color = GentleUtil.mt("gold")
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), Vector3(10.0, 0.2, 8.0), GentleUtil.gl("wood_dark"), 0.0)
	# Planks across the top.
	for i: int in 20:
		var x: float = -9.5 + float(i)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.41, 0.0)), Vector3(0.46, 0.015, 7.95), wood if i % 2 == 0 else wood2)
	# Rope rail round the outside, posts with brass caps, a gap at the front.
	var posts: Array[Vector3] = []
	for i2: int in 11:
		var x2: float = -9.7 + 1.94 * float(i2)
		posts.append(Vector3(x2, 0.4, -7.75))
		if absf(x2) > 1.9:
			posts.append(Vector3(x2, 0.4, 7.75))
	for j: int in 7:
		var z2: float = -7.75 + 15.5 * float(j) / 6.0
		posts.append(Vector3(-9.7, 0.4, z2))
		posts.append(Vector3(9.7, 0.4, z2))
	for p: Vector3 in posts:
		kit.cylinder(p, p + Vector3(0.0, 1.0, 0.0), 0.08, 0.07, 5, GentleUtil.gl("white"), true, true)
		kit.sphere(p + Vector3(0.0, 1.05, 0.0), 0.12, gold, 5, 3, true)
	for sx: float in [-1.0, 1.0]:
		GentleUtil.railing(kit, Vector3(sx * 9.7, 1.4, -7.75), Vector3(sx * 9.7, 1.4, 7.75), 0.0, gold, GentleUtil.gl("red"), 3.0, 0.03)
	GentleUtil.railing(kit, Vector3(-9.7, 1.4, -7.75), Vector3(9.7, 1.4, -7.75), 0.0, gold, GentleUtil.gl("red"), 3.0, 0.03)
	GentleUtil.railing(kit, Vector3(-9.7, 1.4, 7.75), Vector3(-1.9, 1.4, 7.75), 0.0, gold, GentleUtil.gl("red"), 3.0, 0.03)
	GentleUtil.railing(kit, Vector3(1.9, 1.4, 7.75), Vector3(9.7, 1.4, 7.75), 0.0, gold, GentleUtil.gl("red"), 3.0, 0.03)
	# Life rings on the long rails.
	for k: int in 6:
		var rx: float = -7.0 + 2.8 * float(k)
		var rz: float = -7.75 if k % 2 == 0 else 7.75
		if absf(rx) < 2.2 and rz > 0.0:
			continue
		kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(rx, 0.95, rz + (0.1 if rz > 0.0 else -0.1))), 0.34, 0.1, GentleUtil.gl("red"), 10, 4, PackedColorArray([GentleUtil.gl("red"), GentleUtil.gl("white")]))
	# Steps at the front opening.
	kit.stairs(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 7.4)), 3.4, 0.4, 0.8, 2, wood2)
	for sx2: float in [-1.7, 1.7]:
		var lamp: Vector3 = GentleUtil.lamp(kit, Vector3(sx2, 0.4, 7.5), 1.9, gold, GentleUtil.gw("yellow"))
		lights.append(lamp)


# The glass tank: brass base and rim, blue glass walls, a flat moving-water surface three quarters up, and lights inside.
static func _tank(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, 0.0)), Vector3(TANK_X + 0.25, 0.25, TANK_Z + 0.25), gold, 0.0)
	for sz0: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, WALL_H, sz0 * TANK_Z)), Vector3(TANK_X + 0.2, 0.14, 0.2), gold, 0.0)
	for sx0: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx0 * TANK_X, WALL_H, 0.0)), Vector3(0.2, 0.14, TANK_Z), gold, 0.0)
	var mid: float = (WALL_H + FLOOR_Y) * 0.5
	var half: float = (WALL_H - FLOOR_Y) * 0.5
	for sz: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, WATER_Y, sz * TANK_Z)), Vector3(TANK_X, 0.1, 0.07), GentleUtil.gw("mint"), 0.0)
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * TANK_X, WATER_Y, 0.0)), Vector3(0.07, 0.1, TANK_Z), GentleUtil.gw("mint"), 0.0)
	for sx2: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(sx2 * TANK_X, mid, sz2 * TANK_Z)), Vector3(0.16, half, 0.16), gold, 0.03)
			kit.sphere(Vector3(sx2 * TANK_X, WALL_H + 0.35, sz2 * TANK_Z), 0.26, GentleUtil.gl("yellow"), 6, 4, true)
	# Cutaway walls: each wall is one sided and faces inward, so the two near
	# walls vanish from the camera and the far walls show as deep water.
	var bands: Array[Color] = []
	for b: int in 4:
		bands.append(Color(GentleUtil.c("teal").lerp(GentleUtil.c("navy"), 0.0 + 0.24 * float(b)).lerp(Color.WHITE, 0.2 - 0.04 * float(b)), ModelStyle.FINISH_MATTE))
	var bh: float = (WATER_Y - FLOOR_Y) / 4.0
	var walls: Array[Array] = [[Vector3(-TANK_X, 0.0, -TANK_Z), Vector3(TANK_X, 0.0, -TANK_Z), Vector3(0.0, 0.0, 1.0)], [Vector3(TANK_X, 0.0, TANK_Z), Vector3(-TANK_X, 0.0, TANK_Z), Vector3(0.0, 0.0, -1.0)], [Vector3(-TANK_X, 0.0, TANK_Z), Vector3(-TANK_X, 0.0, -TANK_Z), Vector3(1.0, 0.0, 0.0)], [Vector3(TANK_X, 0.0, -TANK_Z), Vector3(TANK_X, 0.0, TANK_Z), Vector3(-1.0, 0.0, 0.0)]]
	var wi: int = 0
	for w: Array in walls:
		var p0: Vector3 = w[0]
		var p1: Vector3 = w[1]
		var inward: Vector3 = w[2]
		for b2: int in 4:
			var ya: float = WATER_Y - bh * float(b2 + 1)
			var yb: float = WATER_Y - bh * float(b2)
			kit.quad_flat(p0 + Vector3(0.0, ya, 0.0), p1 + Vector3(0.0, ya, 0.0), p1 + Vector3(0.0, yb, 0.0), p0 + Vector3(0.0, yb, 0.0), bands[b2], inward)
		# Light streaks, fish and bubbles painted on the wall, a little off it.
		var along: Vector3 = (p1 - p0).normalized()
		var len: float = p0.distance_to(p1)
		for s: int in 7:
			var t: float = fposmod(0.13 + 0.31 * float(s) + 0.07 * float(wi), 1.0)
			var y: float = WATER_Y - 0.5 - (WATER_Y - FLOOR_Y - 1.0) * fposmod(0.37 * float(s) + 0.2 * float(wi), 1.0)
			var c: Vector3 = p0 + along * len * t + Vector3(0.0, y, 0.0) + inward * 0.03
			kit.quad_flat(c - along * 0.9, c + along * 0.9, c + along * 0.9 + Vector3(0.0, 0.07, 0.0), c - along * 0.9 + Vector3(0.0, 0.07, 0.0), Color(GentleUtil.c("mint"), ModelStyle.FINISH_MATTE), inward)
		for fsh: int in 3:
			var ft: float = fposmod(0.2 + 0.27 * float(fsh) + 0.11 * float(wi), 1.0)
			var fy: float = FLOOR_Y + 1.2 + 4.8 * fposmod(0.41 * float(fsh + wi), 1.0)
			var fc: Vector3 = p0 + along * len * ft + Vector3(0.0, fy, 0.0) + inward * 0.12
			var fcol: Color = GentleUtil.gl("orange") if fsh % 2 == 0 else GentleUtil.gl("yellow")
			kit.sphere(fc, 1.0, fcol, 6, 3, true, Vector3(0.6, 0.35, 0.3) if absf(along.x) > 0.5 else Vector3(0.3, 0.35, 0.6))
			kit.sphere(fc + along * 0.7, 0.2, fcol, 4, 2, true)
		for bu: int in 3:
			var bc: Vector3 = p0 + along * len * fposmod(0.5 + 0.19 * float(bu) + 0.13 * float(wi), 1.0) + Vector3(0.0, FLOOR_Y + 1.0 + 1.8 * float(bu), 0.0) + inward * 0.1
			kit.sphere(bc, 0.16 + 0.05 * float(bu), GentleUtil.gw("white"), 5, 3, true)
		# Foam dashes along the top edge.
		for fo: int in 10:
			var fcp: Vector3 = p0 + along * len * (float(fo) + 0.5) / 10.0 + Vector3(0.0, WATER_Y - 0.1, 0.0) + inward * 0.05
			kit.box(Transform3D(Basis.looking_at(along, Vector3.UP) * Basis(Vector3.UP, PI * 0.5), fcp), Vector3(0.25 + 0.05 * float(fo % 3), 0.05, 0.05), GentleUtil.gl("white"), 0.0)
		wi += 1
	# The water: one flat surface that moves, with pale wave crests on top.
	for i: int in 9:
		var wx: float = -7.6 + 1.9 * float(i)
		var wz: float = -3.6 + 7.2 * fposmod(float(i) * 0.43, 1.0)
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, 0.25 * float(i % 3)), Vector3(wx, WATER_Y + 0.04, wz)), Vector3(0.55, 0.012, 0.06), GentleUtil.gl("white"))
	# Light inside the water: a teal glow along the foot of the glass and a ring of bulbs below the surface.
	for sz4: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + 0.12, sz4 * (TANK_Z - 0.12))), Vector3(TANK_X - 0.2, 0.07, 0.05), GentleUtil.gw("teal"), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, WATER_Y - 0.12, sz4 * (TANK_Z - 0.12))), Vector3(TANK_X - 0.2, 0.05, 0.04), GentleUtil.gw("mint"), 0.0)
	for sx4: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx4 * (TANK_X - 0.12), FLOOR_Y + 0.12, 0.0)), Vector3(0.05, 0.07, TANK_Z - 0.2), GentleUtil.gw("teal"), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx4 * (TANK_X - 0.12), WATER_Y - 0.12, 0.0)), Vector3(0.04, 0.05, TANK_Z - 0.2), GentleUtil.gw("mint"), 0.0)
	for i2: int in 18:
		var x2: float = -TANK_X + 0.6 + (TANK_X * 2.0 - 1.2) * float(i2) / 17.0
		for sz5: float in [-1.0, 1.0]:
			U.dot(kit, Vector3(x2, 0.65, sz5 * (TANK_Z + 0.27)), 0.07, GentleUtil.gw("sky") if i2 % 2 == 0 else GentleUtil.gw("yellow"))


# The sea floor: sand, dark rocks, tall branching coral in many colours, a clam, the chest and a sunken ship.
static func _floor(kit: MeshKit) -> void:
	var sand: Color = GentleUtil.tone(GentleUtil.gl("paving"), -0.12)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y - 0.06, 0.0)), Vector3(TANK_X, 0.06, TANK_Z), sand, 0.0)
	var cols: Array[String] = ["coral", "orange", "pink", "violet", "mint", "magenta"]
	var reefs: Array[Vector3] = [Vector3(-8.0, 0.0, -4.3), Vector3(-5.2, 0.0, -4.7), Vector3(-1.4, 0.0, -4.6), Vector3(7.8, 0.0, -3.4), Vector3(-8.0, 0.0, 3.9), Vector3(-5.2, 0.0, 4.6), Vector3(1.6, 0.0, 4.6), Vector3(5.2, 0.0, 4.5), Vector3(8.1, 0.0, 3.9)]
	for r: int in reefs.size():
		var c: Color = GentleUtil.gl(cols[r % cols.size()])
		var at: Vector3 = reefs[r] + Vector3(0.0, FLOOR_Y, 0.0)
		kit.sphere(at + Vector3(0.0, 0.1, 0.0), 1.0, GentleUtil.gl("stone"), 6, 3, true, Vector3(0.8, 0.4, 0.7))
		for b: int in 4:
			var a: float = TAU * float(b) / 4.0 + float(r)
			var tall: float = 3.0 if r % 2 == 0 else 0.0
			var tip: Vector3 = at + Vector3(cos(a) * 0.65, 1.0 + tall + 0.6 * float((b + r) % 3), sin(a) * 0.65)
			kit.cylinder(at + Vector3(0.0, 0.2, 0.0), tip, 0.2, 0.1, 5, c, false, true)
			kit.sphere(tip, 0.2, GentleUtil.tone(c, 0.2), 5, 3, true)
	kit.sphere(Vector3(-3.4, FLOOR_Y + 0.35, 3.4), 1.0, GentleUtil.gl("pink"), 7, 4, true, Vector3(0.9, 0.65, 0.9))
	kit.sphere(Vector3(2.2, FLOOR_Y + 0.35, 3.0), 1.0, GentleUtil.gl("blossom"), 7, 4, true, Vector3(0.6, 0.5, 0.6))
	var cl: Vector3 = Vector3(3.6, FLOOR_Y + 0.05, -1.9)
	kit.sphere(cl, 1.0, GentleUtil.gl("violet"), 8, 3, true, Vector3(0.9, 0.3, 0.7))
	kit.sphere(cl + Vector3(0.0, 0.34, 0.0), 0.22, GentleUtil.gw("white"), 5, 3, true)
	# The chest body (the lid is a part).
	var ch: Vector3 = Vector3(4.8, FLOOR_Y, -3.6)
	kit.box(Transform3D(Basis(Vector3.UP, 0.4), ch + Vector3(0.0, 0.38, 0.0)), Vector3(0.7, 0.38, 0.45), GentleUtil.gl("wood_dark"), 0.03)
	kit.box(Transform3D(Basis(Vector3.UP, 0.4), ch + Vector3(0.0, 0.5, 0.0)), Vector3(0.72, 0.05, 0.47), GentleUtil.mt("gold"), 0.0)
	for k: int in 3:
		kit.sphere(ch + Vector3(-0.15 + 0.2 * float(k), 0.8, 0.0), 1.0, GentleUtil.gw("yellow"), 4, 2, true, Vector3(0.12, 0.06, 0.12))
	_wreck(kit)


# The lighthouse that holds the arm: red and white bands, a gallery, a lamp room.
static func _lighthouse(kit: MeshKit) -> void:
	var red: Color = GentleUtil.gl("red")
	var white: Color = GentleUtil.gl("white")
	var gold: Color = GentleUtil.mt("gold")
	var x: float = PIV.x
	var bands: int = 10
	for k: int in bands:
		var y0: float = FLOOR_Y + (PIV.y - 0.6 - FLOOR_Y) * float(k) / float(bands)
		var y1: float = FLOOR_Y + (PIV.y - 0.6 - FLOOR_Y) * float(k + 1) / float(bands)
		var r0: float = 1.15 - 0.35 * (y0 / 11.0)
		var r1: float = 1.15 - 0.35 * (y1 / 11.0)
		kit.cylinder(Vector3(x, y0, 0.0), Vector3(x, y1, 0.0), r0, r1, 8, red if k % 2 == 0 else white, false, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(x, FLOOR_Y, 0.0)), PackedVector2Array([Vector2(1.9, 0.0), Vector2(1.5, 0.45), Vector2(1.1, 0.8)]), 8, GentleUtil.gl("stone"), true)
	# The gallery under the arm, the lamp room above.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(x, PIV.y - 0.6, 0.0)), PackedVector2Array([Vector2(0.8, 0.0), Vector2(1.7, 0.1), Vector2(1.7, 0.3), Vector2(0.9, 0.35)]), 10, gold, true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(x, PIV.y - 0.2, 0.0)), 1.6, 0.05, 10, 3, gold)
	kit.cylinder(Vector3(x, PIV.y - 0.25, 0.0), Vector3(x, PIV.y + 1.4, 0.0), 0.7, 0.62, 8, white, false, true)
	# Lamp room: glass drum with a gold cap.
	kit.cylinder(Vector3(x, PIV.y + 1.4, 0.0), Vector3(x, PIV.y + 2.8, 0.0), 0.85, 0.85, 8, Color(GentleUtil.c("sky").lerp(Color.WHITE, 0.4), ModelStyle.FINISH_GLASS), false, true)
	kit.cylinder(Vector3(x, PIV.y + 2.8, 0.0), Vector3(x, PIV.y + 3.4, 0.0), 1.15, 0.0, 8, red, true, true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(x, PIV.y + 1.4, 0.0)), 1.1, 0.1, 10, 4, gold)
	kit.sphere(Vector3(x, PIV.y + 3.45, 0.0), 0.14, GentleUtil.gw("yellow"), 5, 3, true)
	# The hub the arm turns on: a gold drum on each side.
	for sz: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(x, PIV.y, sz * 0.5), Vector3(x, PIV.y, sz * 0.9), 0.55, 0.55, 8, gold, true, true)
		kit.cylinder(Vector3(x, PIV.y, sz * 0.9), Vector3(x, PIV.y, sz * 1.0), 0.3, 0.3, 6, GentleUtil.gl("yellow"), true, true)


# The arm in its own frame: pivot at the origin, along +X, a counterweight at the back, a strut down.
static func _arm(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var yellow: Color = GentleUtil.gl("yellow")
	var red: Color = GentleUtil.gl("red")
	for sz: float in [-0.4, 0.4]:
		kit.cylinder(Vector3(-3.2, 0.0, sz), Vector3(JOINT.x, 0.0, sz), 0.2, 0.17, 6, yellow, false, true)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(JOINT.x, 0.0, 0.0)), Vector3(0.4, 0.28, 0.6), gold, 0.04)
	kit.cylinder(Vector3(0.0, 0.0, -0.55), Vector3(0.0, 0.0, 0.55), 0.45, 0.45, 8, red, true, true)
	# Counterweight: a ball with an anchor sign.
	kit.sphere(Vector3(-3.5, -0.1, 0.0), 1.0, gold, 8, 5, true, Vector3(0.9, 0.9, 0.9))
	kit.sphere(Vector3(-3.5, -0.1, 0.0), 0.55, GentleUtil.gl("navy"), 6, 4, true)
	# The strut: two brass tubes down to the stern joint.
	for sz2: float in [-0.35, 0.35]:
		kit.cylinder(Vector3(JOINT.x, 0.0, sz2), Vector3(JOINT.x, JOINT.y + 0.5, sz2 * 0.6), 0.13, 0.1, 5, gold, false, true)
	for k: int in 4:
		U.dot(kit, Vector3(-3.0 + 1.6 * float(k), 0.3, 0.0), 0.1, GentleUtil.gw("yellow"))
	kit.cylinder(Vector3(0.0, 0.0, -0.45), Vector3(0.0, 0.0, 0.45), 0.2, 0.2, 5, GentleUtil.gl("navy"), true, false)


# The sub in its own frame: forward -Z, up +Y, origin at the stern joint on the deck line. A yellow sub with a round brass window.
static func _sub(kit: MeshKit) -> void:
	var yellow: Color = GentleUtil.gl("yellow")
	var gold: Color = GentleUtil.mt("gold")
	var navy: Color = GentleUtil.gl("navy")
	var orange: Color = GentleUtil.gl("orange")
	var red: Color = GentleUtil.gl("red")
	var s0: int = kit.size()
	var hc: Vector3 = Vector3(0.0, -0.85, HULL_SHIFT)
	kit.sphere(hc, 1.0, yellow, 12, 8, true, Vector3(1.95, 1.0, 4.7))
	# A closed bow: a rounded foredeck over the nose.
	kit.sphere(Vector3(0.0, -0.35, HULL_SHIFT - 3.95), 1.0, yellow, 10, 6, true, Vector3(1.55, 0.8, 0.8))
	kit.paint_from(s0, 0, yellow)
	var s1: int = kit.size()
	var deck: PackedVector2Array = PackedVector2Array([Vector2(-1.65, 2.6), Vector2(-1.65, -2.4), Vector2(-1.0, -3.7), Vector2(1.0, -3.7), Vector2(1.65, -2.4), Vector2(1.65, 2.6), Vector2(1.0, 3.7), Vector2(-1.0, 3.7)])
	var shifted: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in deck:
		shifted.append(Vector2(p.x, p.y + HULL_SHIFT))
	kit.extrude(shifted, -0.2, 0.0, GentleUtil.gl("wood"), Transform3D.IDENTITY, true)
	for sx: float in [-1.0, 1.0]:
		GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(sx * 1.7, 0.18, HULL_SHIFT - 0.1)), Vector3(0.1, 0.22, 3.3), gold)
		for k: int in 5:
			var pz: float = HULL_SHIFT - 2.6 + 1.3 * float(k)
			kit.cylinder(Vector3(sx * 1.7, -0.1, pz), Vector3(sx * 1.78, -0.1, pz), 0.27, 0.27, 8, navy, true, true)
			kit.torus(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx * 1.78, -0.1, pz)), 0.27, 0.05, gold, 8, 3)
			U.dot(kit, Vector3(sx * 1.8, -0.1, pz), 0.12, GentleUtil.gw("sky"))
	for r: int in ROWS:
		var z: float = HULL_SHIFT + (-2.9 + 1.0 * float(r))
		for sx2: float in [-1.14, -0.38, 0.38, 1.14]:
			GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx2, -0.12, z + 0.04)), Vector3(0.34, 0.06, 0.3), orange)
			GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx2, 0.2, z + 0.36)), Vector3(0.34, 0.26, 0.04), orange)
		GentleUtil.rod(kit, Vector3(-1.45, 0.3, z - 0.3), Vector3(1.45, 0.3, z - 0.3), 0.035, gold, 4)
		GentleUtil.rod(kit, Vector3(-1.45, 0.0, z - 0.3), Vector3(-1.45, 0.3, z - 0.3), 0.035, gold, 4)
		GentleUtil.rod(kit, Vector3(1.45, 0.0, z - 0.3), Vector3(1.45, 0.3, z - 0.3), 0.035, gold, 4)
	# The big round window on the bow, brass ring and glowing glass, and a red stripe.
	var wz: float = HULL_SHIFT - 4.72
	kit.cylinder(Vector3(0.0, -0.35, wz), Vector3(0.0, -0.35, wz - 0.1), 0.62, 0.62, 12, GentleUtil.gw("sky"), true, true)
	kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, -0.35, wz - 0.1)), 0.66, 0.1, gold, 12, 4)
	for sx3: float in [-1.0, 1.0]:
		kit.sphere(Vector3(sx3 * 1.45, -0.2, HULL_SHIFT - 3.6), 0.2, GentleUtil.gw("yellow"), 5, 3, true)
	kit.cylinder(Vector3(0.0, -1.2, HULL_SHIFT - 4.85), Vector3(0.0, -1.2, HULL_SHIFT - 5.0), 0.32, 0.0, 6, red, true, true)
	# The stern: the tower with a round window, the fins and the joint.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.1)), Vector3(0.7, 0.45, 0.55), yellow, 0.1)
	kit.cylinder(Vector3(0.0, 0.7, 0.1), Vector3(0.0, 0.85, 0.1), 0.55, 0.45, 8, gold, true, true)
	kit.cylinder(Vector3(0.0, 0.3, -0.44), Vector3(0.0, 0.3, -0.52), 0.3, 0.3, 10, GentleUtil.gw("sky"), true, true)
	kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.3, -0.52)), 0.32, 0.06, gold, 10, 3)
	for sx4: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis(Vector3.UP, sx4 * 0.3), Vector3(sx4 * 1.3, -0.9, HULL_SHIFT + 4.1)), Vector3(0.75, 0.05, 0.4), orange, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, HULL_SHIFT + 4.3)), Vector3(0.05, 0.9, 0.45), orange, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.85, HULL_SHIFT + 4.2)), Vector3(0.1, 0.1, 0.1), gold, 0.0)
	kit.paint_from(s1, 1, orange)


static func _prop(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	kit.cylinder(Vector3(0.0, 0.0, -0.2), Vector3(0.0, 0.0, 0.35), 0.22, 0.0, 6, gold, true, true)
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0
		kit.box(Transform3D(Basis(Vector3.BACK, a), Vector3(-sin(a) * 0.5, cos(a) * 0.5, 0.05)), Vector3(0.12, 0.42, 0.03), GentleUtil.gl("orange"), 0.0)


static func _periscope(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 1.3, 0.0), 0.07, 0.07, 5, gold, false, true)
	kit.cylinder(Vector3(0.0, 1.3, 0.0), Vector3(0.0, 1.3, -0.4), 0.09, 0.09, 5, gold, true, true)
	kit.sphere(Vector3(0.0, 1.3, -0.42), 0.1, GentleUtil.gw("sky"), 5, 3, true)


# A ring of small fish, nose to tail, in the frame of the shoal's middle.
static func _shoal(kit: MeshKit, radius: float, count: int, a: Color, b: Color, phase: float) -> void:
	for i: int in count:
		var ang: float = TAU * float(i) / float(count) + phase
		var d: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var c: Vector3 = d * radius + Vector3(0.0, 0.25 * sin(ang * 2.0), 0.0)
		var yaw: Basis = GentleUtil.yaw_to(GentleUtil.tangent(ang))
		var col: Color = a if i % 2 == 0 else b
		kit.sphere(c, 1.0, col, 6, 3, true, Vector3(0.14, 0.2, 0.35), yaw)
		var tail: Vector3 = c + yaw * Vector3(0.0, 0.0, 0.34)
		kit.cylinder(tail, tail + yaw * Vector3(0.0, 0.16, 0.22), 0.09, 0.0, 4, col, false, false)
		kit.cylinder(tail, tail + yaw * Vector3(0.0, -0.16, 0.22), 0.09, 0.0, 4, col, false, false)
		kit.sphere(c + yaw * Vector3(0.08, 0.05, -0.25), 0.05, GentleUtil.gl("navy"), 4, 2, true)
		kit.sphere(c + yaw * Vector3(-0.08, 0.05, -0.25), 0.05, GentleUtil.gl("navy"), 4, 2, true)


# A column of bubbles of different sizes.
static func _bubbles(kit: MeshKit) -> void:
	var bub: Color = Color(GentleUtil.c("white").lerp(GentleUtil.c("sky"), 0.3), ModelStyle.FINISH_GLASS)
	var sizes: Array[float] = [0.28, 0.2, 0.34, 0.16, 0.26, 0.2, 0.3]
	for i: int in sizes.size():
		kit.sphere(Vector3(0.18 * sin(float(i) * 2.0), 1.0 * float(i) + 0.3, 0.18 * cos(float(i) * 1.7)), sizes[i], bub, 6, 3, true)


# A tall frond of kelp: leaning tubes with leafy tips, as high as the water.
static func _kelp(kit: MeshKit) -> void:
	var g: Color = GentleUtil.gl("emerald")
	var prev: Vector3 = Vector3.ZERO
	for i: int in 12:
		var p: Vector3 = Vector3(0.14 * sin(float(i) * 1.4), 0.5 * float(i + 1), 0.0)
		kit.cylinder(prev, p, 0.12 - 0.01 * float(i), 0.11 - 0.01 * float(i), 4, g, false, true)
		kit.sphere(p + Vector3(0.3, -0.1, 0.0), 1.0, GentleUtil.gl("leaf"), 4, 2, true, Vector3(0.34, 0.12, 0.2))
		kit.sphere(p + Vector3(-0.3, -0.15, 0.0), 1.0, GentleUtil.gl("leaf"), 4, 2, true, Vector3(0.34, 0.12, 0.2))
		prev = p


static func _chest_lid(kit: MeshKit) -> void:
	var wood: Color = GentleUtil.gl("wood_dark")
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), Vector3(0.7, 0.12, 0.45), wood, 0.03)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.26, 0.0)), Vector3(0.6, 0.05, 0.4), GentleUtil.mt("gold"), 0.0)
	U.dot(kit, Vector3(0.0, 0.08, 0.47), 0.09, GentleUtil.gw("yellow"))


# The sweep of light on the lighthouse: two glowing fans.
static func _beam(kit: MeshKit) -> void:
	for sx: float in [-1.0, 1.0]:
		var d: Vector3 = Vector3(sx, 0.0, 0.0)
		kit.tri_flat(Vector3(0.0, 0.2, 0.0) + d * 0.5, d * 2.6 + Vector3(0.0, 0.8, 0.45), d * 2.6 + Vector3(0.0, -0.4, -0.45), GentleUtil.gw("yellow"), Vector3.UP)
		kit.tri_flat(Vector3(0.0, 0.2, 0.0) + d * 0.5, d * 2.6 + Vector3(0.0, 0.8, 0.45), d * 2.6 + Vector3(0.0, -0.4, -0.45), GentleUtil.gw("yellow"), Vector3.DOWN)
	kit.sphere(Vector3(0.0, 0.2, 0.0), 0.45, GentleUtil.gw("white"), 6, 4, true)


# Corners of the quay: a diving helmet ticket booth, an anchor, barrels and a crab.
static func _corners(kit: MeshKit, lights: Array[Vector3]) -> void:
	var gold: Color = GentleUtil.mt("gold")
	# The helmet booth, front right.
	var h: Vector3 = Vector3(8.2, 0.4, 6.3)
	kit.cylinder(h, h + Vector3(0.0, 0.6, 0.0), 0.95, 0.95, 8, GentleUtil.gl("wood_dark"), true, true)
	kit.sphere(h + Vector3(0.0, 1.6, 0.0), 1.15, gold, 10, 6, true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, h + Vector3(0.0, 0.9, 0.0)), 1.0, 0.1, 10, 4, GentleUtil.gl("red"))
	for a: float in [-0.9, 0.0, 0.9]:
		var d: Vector3 = Vector3(sin(a), 0.0, cos(a))
		kit.cylinder(h + Vector3(0.0, 1.7, 0.0) + d * 1.0, h + Vector3(0.0, 1.7, 0.0) + d * 1.2, 0.3, 0.3, 8, GentleUtil.gw("sky") if a == 0.0 else GentleUtil.gs("sky"), true, true)
		kit.torus(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5), h + Vector3(0.0, 1.7, 0.0) + d * 1.14), 0.3, 0.05, gold, 10, 3)
	kit.cylinder(h + Vector3(0.0, 2.7, 0.0), h + Vector3(0.0, 3.1, 0.0), 0.08, 0.05, 4, gold, false, true)
	U.dot(kit, h + Vector3(0.0, 3.15, 0.0), 0.12, GentleUtil.gw("yellow"))
	lights.append(h + Vector3(0.0, 1.7, 1.3))
	# The anchor, back left.
	var an: Vector3 = Vector3(-8.4, 0.4, -6.4)
	kit.cylinder(an, an + Vector3(0.0, 2.2, 0.0), 0.1, 0.1, 5, GentleUtil.gl("navy"), true, true)
	kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), an + Vector3(0.0, 2.35, 0.0)), 0.22, 0.05, GentleUtil.gl("navy"), 8, 3)
	GentleUtil.rod(kit, an + Vector3(-0.6, 1.7, 0.0), an + Vector3(0.6, 1.7, 0.0), 0.08, GentleUtil.gl("navy"), 5)
	GentleUtil.arc_xy(kit, an + Vector3(0.0, 0.5, 0.0), 0.8, 190.0, 350.0, 8, 0.09, GentleUtil.gl("navy"))
	kit.box(Transform3D(Basis.IDENTITY, an + Vector3(0.0, 0.1, 0.0)), Vector3(1.0, 0.1, 0.5), GentleUtil.gl("wood"), 0.0)
	# Barrels, back right, stacked three.
	for k: int in 3:
		var b: Vector3 = Vector3(8.0 + (0.9 if k == 2 else 0.0), 0.4 + (0.95 if k == 2 else 0.0), -6.0 + (1.0 if k == 1 else 0.0))
		kit.lathe(Transform3D(Basis.IDENTITY, b), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.55, 0.45), Vector2(0.45, 0.9), Vector2(0.0, 0.9)]), 8, GentleUtil.gl("orange") if k % 2 == 0 else GentleUtil.gl("wood"), true)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, b + Vector3(0.0, 0.2, 0.0)), 0.5, 0.035, 8, 3, gold)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, b + Vector3(0.0, 0.7, 0.0)), 0.5, 0.035, 8, 3, gold)
	# A big red crab, front left.
	var c: Vector3 = Vector3(-7.9, 0.4, 6.3)
	kit.sphere(c + Vector3(0.0, 0.7, 0.0), 1.0, GentleUtil.gl("red"), 8, 4, true, Vector3(1.0, 0.55, 0.75))
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(c + Vector3(sx * 0.8, 0.8, -0.1), c + Vector3(sx * 1.3, 1.5, -0.4), 0.1, 0.08, 4, GentleUtil.gl("red"), false, true)
		kit.sphere(c + Vector3(sx * 1.35, 1.65, -0.45), 1.0, GentleUtil.gl("coral"), 6, 3, true, Vector3(0.35, 0.28, 0.3))
		kit.sphere(c + Vector3(sx * 0.35, 1.2, -0.55), 0.14, GentleUtil.gl("white"), 5, 3, true)
		kit.sphere(c + Vector3(sx * 0.35, 1.2, -0.66), 0.07, GentleUtil.gl("navy"), 4, 2, true)
		for k2: int in 3:
			kit.cylinder(c + Vector3(sx * 0.9, 0.6, 0.1 + 0.22 * float(k2)), c + Vector3(sx * 1.45, 0.0, 0.1 + 0.3 * float(k2)), 0.06, 0.04, 4, GentleUtil.gl("red"), false, true)
	lights.append(c + Vector3(0.0, 2.0, 0.0))


# A sunken ship lying on its side at the back of the tank, with ribs, a broken mast and a glowing window.
static func _wreck(kit: MeshKit) -> void:
	var dark: Color = GentleUtil.gl("wood_dark")
	var wood: Color = GentleUtil.gl("wood")
	var gold: Color = GentleUtil.mt("gold")
	var tilt: Basis = Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, 0.28)
	var at: Vector3 = Vector3(-1.4, FLOOR_Y + 0.2, -4.0)
	var hull: PackedVector2Array = PackedVector2Array([Vector2(-3.0, -0.2), Vector2(-3.0, 0.2), Vector2(-1.5, 0.95), Vector2(1.8, 0.95), Vector2(3.4, 0.1), Vector2(3.4, -0.1), Vector2(1.8, -0.95), Vector2(-1.5, -0.95)])
	kit.extrude(hull, 0.0, 0.9, dark, Transform3D(tilt, at), true)
	kit.extrude(hull, 0.9, 1.0, wood, Transform3D(tilt, at), true)
	for k: int in 5:
		var rx: float = -2.0 + 1.1 * float(k)
		for sz: float in [-1.0, 1.0]:
			GentleUtil.rod(kit, at + tilt * Vector3(rx, 1.0, sz * 0.9), at + tilt * Vector3(rx + 0.1, 2.0 - 0.15 * float(k % 2), sz * 0.8), 0.07, wood, 4)
	GentleUtil.rod(kit, at + tilt * Vector3(0.3, 1.0, 0.0), at + tilt * Vector3(0.6, 2.7, 0.2), 0.13, wood, 5)
	GentleUtil.rod(kit, at + tilt * Vector3(0.4, 2.4, 0.15), at + tilt * Vector3(0.4, 2.2, 1.5), 0.07, wood, 4)
	kit.cylinder(at + tilt * Vector3(2.6, 0.4, 0.96), at + tilt * Vector3(2.6, 0.4, 1.06), 0.3, 0.3, 8, GentleUtil.gw("teal"), true, true)
	kit.torus(Transform3D(tilt * Basis(Vector3.RIGHT, PI * 0.5), at + tilt * Vector3(2.6, 0.4, 1.06)), 0.3, 0.05, gold, 8, 3)
