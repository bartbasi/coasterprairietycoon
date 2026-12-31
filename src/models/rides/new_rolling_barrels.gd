# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Rolling Barrels, 3 by 3 tiles. A giant half barrel lies on its side along
## the back, with gold hoops and a tap that drips a glowing drop. In front,
## eight big open barrels with a bold stripe each, two riders apiece, lean out
## and spin on a checkered tavern table with a foaming mug in the middle. The
## table turns on a tilting stand. 16 seats. Timber, tavern red, cream and ale
## gold.

const U: GDScript = preload("res://src/models/rides/new_util_a.gd")
const FLOOR_Y: float = 0.3
const TABLE_R: float = 4.3
const RING_R: float = 2.6
const LEAN: float = 0.24
const GIANT_R: float = 1.65
const GIANT_Y: float = 2.9
const GIANT_Z: float = -5.88
const BARREL_K: float = 1.3
const BARRELS: int = 8


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_floor(base)
	_posts(base)
	_cart(base)
	_giant(base)
	_extras(base)
	U.paint_all(base, params, _paint())
	# Three stacked turns: a slow swing of the stand, the tilt, the table.
	var stand: MeshKit = MeshKit.new()
	_stand(stand)
	U.paint_all(stand, params, _paint())
	var s0: int = ContentUtil.add_part(result, stand, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y, 0.0)), -1, "spin", Vector3.UP, 0.25, 0.0, 0.0)
	var yoke: MeshKit = MeshKit.new()
	_yoke(yoke)
	U.paint_all(yoke, params, _paint())
	var s1: int = ContentUtil.add_part(result, yoke, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.0)), s0, "tilt", Vector3.RIGHT, 0.22, 0.2, 0.0)
	var table: MeshKit = MeshKit.new()
	_table(table)
	U.paint_all(table, params, _paint())
	var s2: int = ContentUtil.add_part(result, table, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, 0.0)), s1, "spin", Vector3.UP, 0.7, 0.0, 0.0)
	var hoops: Array[String] = ["red", "teal", "yellow", "violet", "coral", "mint", "sky", "magenta"]
	for i: int in BARRELS:
		var a: float = TAU * float(i) / float(BARRELS)
		var bk: MeshKit = MeshKit.new()
		_barrel(bk, GentleUtil.gw(hoops[i]), GentleUtil.gl(hoops[i]), GentleUtil.gl("white") if i % 2 == 0 else GentleUtil.gl("yellow"))
		U.paint_all(bk, params, _paint())
		var tang: Vector3 = Vector3(-sin(a), 0.0, cos(a))
		var bi: int = ContentUtil.add_part(result, bk, Transform3D(Basis(tang, -LEAN), Vector3(cos(a) * RING_R, 0.5, sin(a) * RING_R)), s2, "spin", Vector3.UP, -1.5 if i % 2 == 0 else -1.2, 0.0, 0.0)
		ContentUtil.add_seat(result, bi, Transform3D(Basis.IDENTITY, Vector3(-0.35, 0.72, 0.0)))
		ContentUtil.add_seat(result, bi, Transform3D(Basis.IDENTITY, Vector3(0.35, 0.72, 0.0)))
	# The tap drips a glowing drop.
	var drop: MeshKit = MeshKit.new()
	drop.sphere(Vector3.ZERO, 0.17, GentleUtil.gw("yellow"), 8, 5, true, Vector3(0.85, 1.3, 0.85))
	U.idle(result, ContentUtil.add_part(result, drop, Transform3D(Basis.IDENTITY, Vector3(0.0, GIANT_Y - GIANT_R * 0.62 - 0.9, GIANT_Z + GIANT_R * 0.8 + 0.5)), -1, "bob", Vector3.UP, 0.5, 0.45, 0.0), 0.8)
	# Two lanterns swing from arms on the front posts.
	for k: int in 2:
		var lk: MeshKit = MeshKit.new()
		_lantern(lk)
		var sx: float = -1.0 if k == 0 else 1.0
		U.idle(result, ContentUtil.add_part(result, lk, Transform3D(Basis.IDENTITY, Vector3(sx * 4.3, 4.3, 5.0)), -1, "swing", Vector3.RIGHT, 0.45, 0.28, 0.4 * float(k)), 0.6)
	result.lights = [Vector3(-5.0, 4.9, -5.0), Vector3(5.0, 4.9, -5.0), Vector3(-4.3, 3.0, 5.0), Vector3(4.3, 3.0, 5.0)]
	return ContentUtil.finish(result, base)


## The four colors the player can change: barrels, tavern red, wood, cobbles.
static func _paint() -> Array[Color]:
	return [GentleUtil.gl("wood"), GentleUtil.gl("red"), GentleUtil.gl("wood_dark"), GentleUtil.gl("stone")]


## A cooper's yard: a stone curb, packed cobbles in rings, a drain, steps in front.
static func _floor(kit: MeshKit) -> void:
	kit.block(Vector3(-5.9, 0.0, -5.9), Vector3(5.9, 0.18, 5.9), GentleUtil.tone(GentleUtil.gl("stone"), -0.18), 0.05, 1)
	kit.block(Vector3(-5.5, 0.18, -5.5), Vector3(5.5, FLOOR_Y - 0.06, 5.5), GentleUtil.tone(GentleUtil.gl("stone"), -0.35), 0.0)
	var cols: Array[Color] = [GentleUtil.gl("stone"), GentleUtil.tone(GentleUtil.gl("stone"), 0.2), GentleUtil.tone(GentleUtil.gl("paving"), -0.1), GentleUtil.tone(GentleUtil.gl("stone"), -0.12)]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4417
	var n: int = 0
	for rx: int in 12:
		for rz: int in 12:
			var x: float = -5.25 + 0.96 * float(rx) + (0.44 if rz % 2 == 1 else 0.0)
			var z: float = -5.25 + 0.96 * float(rz)
			if absf(x) > 5.4 or absf(z) > 5.4:
				continue
			if x * x + z * z < 4.6 * 4.6 and x * x + z * z > 3.6 * 3.6:
				continue
			var h: float = 0.05 + 0.03 * rng.randf()
			kit.cylinder(Vector3(x, FLOOR_Y - 0.08, z), Vector3(x, FLOOR_Y - 0.08 + h + 0.04, z), 0.44, 0.4, 5, cols[n % 4], true, false)
			n += 1
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 6.0, 1.3, 2, 0.15, 0.3, GentleUtil.gl("stone"), GentleUtil.gl("gold"))
	# A cobbled disc under the table in a warmer stone, with a ring of bulbs round it.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y - 0.06, 0.0)), PackedVector2Array([Vector2(4.6, 0.0), Vector2(4.6, 0.08), Vector2(0.0, 0.08)]), 22, GentleUtil.tone(GentleUtil.gl("paving"), -0.15), false)
	var bulbs: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("orange")]
	GentleUtil.bulbs_ring(kit, Vector3(0.0, FLOOR_Y + 0.1, 0.0), 4.7, 26, 0.07, bulbs)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + 0.04, 0.0)), 4.6, 0.07, 22, 4, GentleUtil.mt("gold"))


## Four lantern posts, a little crooked, each with a glowing lantern on top.
static func _posts(kit: MeshKit) -> void:
	var wood: Color = GentleUtil.gl("wood_dark")
	var tops: Array[Vector3] = [Vector3(-5.1, 4.7, -5.05), Vector3(5.05, 4.6, -4.95), Vector3(4.95, 4.75, 5.1), Vector3(-5.05, 4.65, 4.95)]
	var feet: Array[Vector3] = [Vector3(-5.0, FLOOR_Y, -5.0), Vector3(5.0, FLOOR_Y, -5.0), Vector3(5.0, FLOOR_Y, 5.0), Vector3(-5.0, FLOOR_Y, 5.0)]
	for i: int in 4:
		kit.cylinder(feet[i], tops[i], 0.24, 0.18, 7, wood, true, true)
		kit.cylinder(feet[i], feet[i] + Vector3(0.0, 0.4, 0.0), 0.42, 0.32, 7, GentleUtil.gl("stone"), true, true)
		kit.torus(Transform3D(Basis.IDENTITY, feet[i].lerp(tops[i], 0.45)), 0.25, 0.04, GentleUtil.mt("navy"), 8, 3)
		var t: Vector3 = tops[i]
		kit.cylinder(t, t + Vector3(0.0, 0.14, 0.0), 0.3, 0.26, 6, GentleUtil.mt("gold"), true, false)
		kit.cylinder(t + Vector3(0.0, 0.14, 0.0), t + Vector3(0.0, 0.7, 0.0), 0.28, 0.26, 6, GentleUtil.gw("yellow"), false, false)
		kit.cylinder(t + Vector3(0.0, 0.7, 0.0), t + Vector3(0.0, 0.8, 0.0), 0.34, 0.12, 6, GentleUtil.mt("gold"), true, true)
	# Arms on the two front posts carry the swinging lanterns.
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(s * 4.9, 4.3, 5.0), Vector3(s * 4.3, 4.3, 5.0), 0.07, 0.07, 5, GentleUtil.mt("navy"), true, false)
	# Bunting between the front posts, low, so nobody hides the ride.
	GentleUtil.bunting(kit, Vector3(-5.0, 4.0, 5.1), Vector3(5.0, 4.0, 5.1), 14, 0.45, 0.3, [GentleUtil.c("red"), GentleUtil.c("yellow"), GentleUtil.c("white"), GentleUtil.c("teal")])


## A hand cart with two wheels, a load of small barrels and a cat asleep on top.
static func _cart(kit: MeshKit) -> void:
	var o: Vector3 = Vector3(3.9, 0.0, 4.35)
	var wood: Color = GentleUtil.gl("wood")
	var dark: Color = GentleUtil.gl("wood_dark")
	kit.box(Transform3D(Basis.IDENTITY, o + Vector3(0.0, 0.78, 0.0)), Vector3(0.95, 0.09, 0.55), wood, 0.02, 1)
	for z: float in [-0.5, 0.5]:
		kit.box(Transform3D(Basis.IDENTITY, o + Vector3(0.0, 1.05, z)), Vector3(0.95, 0.2, 0.04), dark, 0.0)
		kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), o + Vector3(0.0, 0.56, z * 1.25)), 0.46, 0.07, dark, 12, 4)
		kit.cylinder(o + Vector3(0.0, 0.56, z * 1.25), o + Vector3(0.0, 0.5, z * 1.25 + z * 0.0), 0.1, 0.1, 6, GentleUtil.mt("gold"), true, true)
		for k: int in 3:
			var a: float = PI * float(k) / 3.0
			kit.box(Transform3D(Basis(Vector3(0, 0, 1), a), o + Vector3(0.0, 0.56, z * 1.25)), Vector3(0.44, 0.04, 0.03), dark, 0.0)
	kit.cylinder(o + Vector3(0.0, 0.56, -0.7), o + Vector3(0.0, 0.56, 0.7), 0.05, 0.05, 5, GentleUtil.mt("navy"), true, true)
	# Shafts to the front, resting on the ground.
	for z2: float in [-0.35, 0.35]:
		kit.cylinder(o + Vector3(0.9, 0.8, z2), o + Vector3(2.0, 0.12, z2), 0.06, 0.06, 5, wood, true, true)
	# The load: three small barrels in a row, a fourth on top, with bright hoops.
	var stave: PackedColorArray = PackedColorArray([wood, GentleUtil.tone(wood, 0.22)])
	var spots: Array[Vector3] = [Vector3(-0.55, 1.4, 0.0), Vector3(0.0, 1.4, 0.0), Vector3(0.55, 1.4, 0.0), Vector3(0.0, 2.05, 0.0)]
	var hoop: Array[String] = ["red", "yellow", "teal", "coral"]
	for i: int in 4:
		var c: Vector3 = o + spots[i]
		kit.lathe(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), c + Vector3(0.0, 0.0, 0.0)), PackedVector2Array([Vector2(0.0, -0.52), Vector2(0.28, -0.5), Vector2(0.36, -0.2), Vector2(0.38, 0.0)]), 8, wood, false, 0.0, stave)
		kit.lathe(Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), c), PackedVector2Array([Vector2(0.0, -0.52), Vector2(0.28, -0.5), Vector2(0.36, -0.2), Vector2(0.38, 0.0)]), 8, wood, false, 0.0, stave)
		for hx: float in [-0.34, 0.34]:
			kit.torus(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), c + Vector3(hx, 0.0, 0.0)), 0.3, 0.045, GentleUtil.gw(hoop[i]), 8, 3)
	# A cat asleep on the top barrel.
	var cp: Vector3 = o + Vector3(0.0, 2.45, 0.0)
	var ink: Color = GentleUtil.gl("navy")
	kit.sphere(cp + Vector3(0.0, 0.12, 0.0), 0.3, ink, 7, 3, true, Vector3(1.5, 0.8, 0.9))
	kit.sphere(cp + Vector3(0.45, 0.18, 0.0), 0.22, ink, 7, 3, true)
	kit.tri_flat(cp + Vector3(0.4, 0.33, 0.1), cp + Vector3(0.58, 0.33, 0.08), cp + Vector3(0.49, 0.6, 0.1), ink, Vector3.BACK)
	kit.tri_flat(cp + Vector3(0.4, 0.33, -0.1), cp + Vector3(0.58, 0.33, -0.08), cp + Vector3(0.49, 0.6, -0.1), ink, Vector3.FORWARD)
	for i2: int in 4:
		var t: float = float(i2) / 3.0
		GentleUtil.rod(kit, cp + Vector3(-0.4 - 0.25 * t, 0.1, 0.1 * t), cp + Vector3(-0.4 - 0.25 * (t + 0.33), 0.1, 0.1 * (t + 0.33)), 0.06, ink, 3)


## A grape vine on a trellis along the back left, with leaves and purple bunches.
static func _vine(kit: MeshKit) -> void:
	var wood: Color = GentleUtil.gl("wood_dark")
	var z: float = -5.3
	for x: float in [-4.6, -2.6, -0.6]:
		kit.cylinder(Vector3(x, FLOOR_Y, z), Vector3(x, 2.9, z), 0.1, 0.08, 5, wood, true, true)
	for y: float in [1.1, 1.9, 2.7]:
		kit.cylinder(Vector3(-4.7, y, z), Vector3(-0.5, y, z), 0.04, 0.04, 4, wood, false, false)
	var green: Array[Color] = [GentleUtil.gl("leaf"), GentleUtil.gl("leaf2"), GentleUtil.gl("emerald")]
	for i: int in 11:
		var x2: float = -4.4 + 0.4 * float(i)
		var y2: float = 0.8 + 0.18 * float((i * 7) % 11)
		U.leaf(kit, Vector3(x2, y2, z + 0.12), PI * 0.5 + 0.3 * float(i % 3 - 1), 0.75, 0.55, 0.4, green[i % 3], GentleUtil.gl("leaf2"))
	for g: int in 5:
		var gx: float = -4.0 + 0.85 * float(g)
		var top: Vector3 = Vector3(gx, 2.15 - 0.2 * float(g % 2), z + 0.18)
		var rows: Array[int] = [3, 2, 1]
		for r: int in 3:
			for c: int in rows[r]:
				kit.sphere(top + Vector3((float(c) - float(rows[r] - 1) * 0.5) * 0.17, -0.17 * float(r), 0.0), 0.1, GentleUtil.gl("violet"), 5, 3, true)
	# Grapes in a crate at the foot.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(-2.0, 0.55, z + 0.9)), Vector3(0.5, 0.25, 0.35), GentleUtil.gl("wood"), 0.02, 1)
	for k: int in 7:
		kit.sphere(Vector3(-2.35 + 0.12 * float(k), 0.85 + 0.03 * float(k % 2), z + 0.9 + 0.1 * float(k % 3 - 1)), 0.12, GentleUtil.gl("violet"), 5, 3, true)


static func _extras(kit: MeshKit) -> void:
	# A mouse nibbling cheese beside the steps.
	var mp: Vector3 = Vector3(-2.1, FLOOR_Y, 5.35)
	kit.cylinder(mp + Vector3(0.45, 0.04, 0.0), mp + Vector3(0.45, 0.28, 0.0), 0.28, 0.28, 8, GentleUtil.gl("yellow"), true, false)
	kit.sphere(mp + Vector3(0.0, 0.14, 0.0), 0.14, GentleUtil.gl("silver"), 6, 3, true, Vector3(1.2, 0.9, 0.9))
	kit.sphere(mp + Vector3(0.18, 0.18, 0.0), 0.085, GentleUtil.gl("silver"), 5, 3, true)
	kit.sphere(mp + Vector3(0.14, 0.3, 0.06), 0.06, GentleUtil.gl("pink"), 5, 2, true)
	kit.sphere(mp + Vector3(0.14, 0.3, -0.06), 0.06, GentleUtil.gl("pink"), 5, 2, true)
	GentleUtil.rod(kit, mp + Vector3(-0.14, 0.1, 0.0), mp + Vector3(-0.5, 0.05, 0.1), 0.015, GentleUtil.gl("blush"), 3)
	# A stack of spare staves leaning on the left side, and a hoop on the ground.
	for i: int in 5:
		kit.box(Transform3D(Basis(Vector3(0, 0, 1), 0.25) * Basis(Vector3.UP, 0.0), Vector3(-5.2 + 0.2 * float(i), 1.0, 1.5)), Vector3(0.07, 0.8, 0.12), GentleUtil.gl("wood") if i % 2 == 0 else GentleUtil.tone(GentleUtil.gl("wood"), 0.2), 0.0)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(-4.6, FLOOR_Y + 0.05, 3.0)), 0.5, 0.05, 12, 3, GentleUtil.mt("navy"))


static func _stand(kit: MeshKit) -> void:
	# A drum on the floor with two brackets that hold the tilt pin.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.5, 0.0), Vector2(1.5, 0.25), Vector2(1.2, 0.42), Vector2(0.0, 0.42)]), 12, GentleUtil.gl("wood_dark"), false)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), 1.5, 0.07, 12, 4, GentleUtil.mt("gold"))
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.85, 0.72, 0.0)), Vector3(0.14, 0.34, 0.45), GentleUtil.gl("wood"), 0.03, 1)
		kit.cylinder(Vector3(s * 0.7, 0.75, 0.0), Vector3(s * 1.05, 0.75, 0.0), 0.14, 0.14, 6, GentleUtil.mt("gold"), true, false)


static func _yoke(kit: MeshKit) -> void:
	# The pin through the brackets, and the post up to the table.
	kit.cylinder(Vector3(-0.8, 0.0, 0.0), Vector3(0.8, 0.0, 0.0), 0.12, 0.12, 6, GentleUtil.mt("navy"), true, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.38, 0.3), Vector2(0.36, 0.5), Vector2(0.62, 0.62)]), 10, GentleUtil.gl("wood"), true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), 0.4, 0.06, 10, 4, GentleUtil.mt("gold"))


## The tavern table: a thick round top, a checkered cloth with a fringe, a mug.
static func _table(kit: MeshKit) -> void:
	var planks: PackedColorArray = PackedColorArray([GentleUtil.gl("wood"), GentleUtil.tone(GentleUtil.gl("wood"), 0.2)])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.0, -0.1), Vector2(TABLE_R, 0.0), Vector2(TABLE_R, 0.3)]), 16, GentleUtil.gl("wood"), false, 0.0, planks)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, 0.0)), TABLE_R, 0.12, 20, 4, GentleUtil.gl("wood_dark"))
	var cloth: PackedColorArray = PackedColorArray([GentleUtil.gl("red"), GentleUtil.gl("white")])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(TABLE_R - 0.12, 0.31), Vector2(0.0, 0.31)]), 16, GentleUtil.gl("red"), false, 0.0, cloth)
	GentleUtil.flat_ring(kit, 0.32, 3.35, 3.5, 16, GentleUtil.gl("gold"))
	var fringe: Array[Color] = [GentleUtil.gl("red"), GentleUtil.gl("white")]
	GentleUtil.scallops(kit, 0.3, TABLE_R - 0.1, 16, 0.3, fringe, 0.15)
	for pk: int in BARRELS:
		var pa: float = TAU * float(pk) / float(BARRELS)
		kit.cylinder(Vector3(cos(pa) * RING_R, 0.31, sin(pa) * RING_R), Vector3(cos(pa) * RING_R, 0.5, sin(pa) * RING_R), 0.6, 0.45, 10, GentleUtil.mt("gold"), true, true)
	# The giant mug of ale in the middle: a gold banded body, a handle, foam.
	var mug: PackedColorArray = PackedColorArray([GentleUtil.gl("wood"), GentleUtil.tone(GentleUtil.gl("wood"), 0.25)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.0)), PackedVector2Array([Vector2(0.95, 0.0), Vector2(1.05, 0.2), Vector2(1.0, 2.1)]), 10, GentleUtil.gl("wood"), false, 0.0, mug)
	for y: float in [0.4, 1.9]:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31 + y, 0.0)), 1.0 + (0.0 if y > 1.0 else 0.03), 0.07, 10, 4, GentleUtil.mt("gold"))
	GentleUtil.torus(kit, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(-1.15, 1.3, 0.0)), 0.42, 0.12, 10, 4, GentleUtil.gl("wood_dark"))
	# Foam in puffs, running over the rim.
	kit.dome(Vector3(0.0, 2.4, 0.0), 1.05, GentleUtil.gl("white"), 10, 3, 0.6, true)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0 + 0.3
		kit.sphere(Vector3(cos(a) * 0.8, 2.55 + 0.1 * float(i % 2), sin(a) * 0.8), 0.32, GentleUtil.gl("white"), 6, 3, true)
	for i: int in 3:
		var a2: float = 1.0 + 2.1 * float(i)
		GentleUtil.rod(kit, Vector3(cos(a2) * 1.0, 2.3, sin(a2) * 1.0), Vector3(cos(a2) * 1.04, 1.7 - 0.2 * float(i), sin(a2) * 1.04), 0.1, GentleUtil.gl("white"), 4)
	# Candles in four little holders on the cloth, and cheese wedges.
	for i: int in 4:
		var a3: float = TAU * (float(i) + 0.5) / 4.0
		var cp: Vector3 = Vector3(cos(a3) * 1.65, 0.31, sin(a3) * 1.65)
		kit.cylinder(cp, cp + Vector3(0.0, 0.35, 0.0), 0.09, 0.09, 5, GentleUtil.gl("warm"), true, false)
		kit.sphere(cp + Vector3(0.0, 0.45, 0.0), 0.08, GentleUtil.gw("yellow"), 5, 3, true, Vector3(0.8, 1.4, 0.8))


## An open barrel with riders inside. Staves alternate, hoops take the color.
static func _barrel(kit: MeshKit, hoop: Color, band: Color, stripe: Color) -> void:
	var start: int = kit.size()
	var wd: Color = GentleUtil.gl("wood")
	var wl: Color = GentleUtil.tone(wd, 0.22)
	var stave: PackedColorArray = PackedColorArray([wd, wl, wd, wl, wd, wl, wd, wl, stripe, stripe, stripe, wl])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.72, 0.18), Vector2(0.84, 0.6), Vector2(0.8, 1.15)]), 12, GentleUtil.gl("wood"), false, 0.0, stave)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.8, 1.15), Vector2(0.7, 1.15)]), 12, GentleUtil.gl("wood_dark"), false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.7, 1.15), Vector2(0.72, 0.5), Vector2(0.55, 0.3), Vector2(0.0, 0.3)]), 12, GentleUtil.gl("wood_dark"), false)
	for hy: Array in [[0.22, 0.745], [0.9, 0.83]]:
		kit.torus(Transform3D(Basis.IDENTITY, Vector3(0.0, float(hy[0]), 0.0)), float(hy[1]) + 0.02, 0.085, hoop, 12, 3)
	# A bench across the inside and a round badge on the side, a tap low down.
	kit.block(Vector3(-0.55, 0.38, -0.2), Vector3(0.55, 0.45, 0.5), band, 0.0)
	kit.pictogram(Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, 0.58, 0.87)), 0.2, GentleUtil.gl("warm"), band, "star")
	kit.cylinder(Vector3(0.0, 0.3, -0.7), Vector3(0.0, 0.3, -0.98), 0.05, 0.05, 5, GentleUtil.mt("gold"), true, false)
	kit.sphere(Vector3(0.0, 0.3, -1.0), 0.07, GentleUtil.mt("gold"), 5, 3, true)
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(BARREL_K, BARREL_K, BARREL_K)), Vector3.ZERO))


static func _lantern(kit: MeshKit) -> void:
	# Hangs from the origin on a short chain; swings about X.
	GentleUtil.rod(kit, Vector3.ZERO, Vector3(0.0, -0.7, 0.0), 0.02, GentleUtil.mt("navy"), 3)
	kit.cylinder(Vector3(0.0, -0.7, 0.0), Vector3(0.0, -0.8, 0.0), 0.2, 0.2, 6, GentleUtil.mt("gold"), true, false)
	kit.cylinder(Vector3(0.0, -0.8, 0.0), Vector3(0.0, -1.3, 0.0), 0.22, 0.22, 6, GentleUtil.gw("yellow"), false, false)
	kit.cylinder(Vector3(0.0, -1.3, 0.0), Vector3(0.0, -1.38, 0.0), 0.24, 0.2, 6, GentleUtil.mt("gold"), true, false)
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + 0.78
		GentleUtil.rod(kit, Vector3(cos(a) * 0.23, -0.8, sin(a) * 0.23), Vector3(cos(a) * 0.23, -1.3, sin(a) * 0.23), 0.025, GentleUtil.mt("navy"), 3)


## The giant half barrel along the back, lying on its side on two trestles:
## staves, three gold hoops, round ends, a tap and a puddle. Its flat back
## stays on the back edge of the yard.
static func _giant(kit: MeshKit) -> void:
	var wd: Color = GentleUtil.gl("wood")
	var wl: Color = GentleUtil.tone(wd, 0.22)
	var dark: Color = GentleUtil.gl("wood_dark")
	var xs: int = 16
	var fs: int = 14
	var half: float = 4.3
	for i: int in xs:
		var x0: float = -half + 2.0 * half * float(i) / float(xs)
		var x1: float = -half + 2.0 * half * float(i + 1) / float(xs)
		var r0: float = _giant_r(x0)
		var r1: float = _giant_r(x1)
		for j: int in fs:
			var p0: float = -PI * 0.5 + PI * float(j) / float(fs)
			var p1: float = -PI * 0.5 + PI * float(j + 1) / float(fs)
			var col: Color = wd if j % 2 == 0 else wl
			var a: Vector3 = Vector3(x0, GIANT_Y + sin(p0) * r0, GIANT_Z + cos(p0) * r0)
			var b: Vector3 = Vector3(x0, GIANT_Y + sin(p1) * r0, GIANT_Z + cos(p1) * r0)
			var c: Vector3 = Vector3(x1, GIANT_Y + sin(p1) * r1, GIANT_Z + cos(p1) * r1)
			var d: Vector3 = Vector3(x1, GIANT_Y + sin(p0) * r1, GIANT_Z + cos(p0) * r1)
			var na: Vector3 = Vector3(0.0, sin(p0), cos(p0))
			var nb: Vector3 = Vector3(0.0, sin(p1), cos(p1))
			kit.quad(a, b, c, d, na, nb, nb, na, col, col, col, col)
	# The round ends and the flat back.
	for e: float in [-1.0, 1.0]:
		var xe: float = e * half
		var re: float = _giant_r(xe)
		for j2: int in fs:
			var q0: float = -PI * 0.5 + PI * float(j2) / float(fs)
			var q1: float = -PI * 0.5 + PI * float(j2 + 1) / float(fs)
			kit.tri_flat(Vector3(xe, GIANT_Y, GIANT_Z), Vector3(xe, GIANT_Y + sin(q0) * re, GIANT_Z + cos(q0) * re), Vector3(xe, GIANT_Y + sin(q1) * re, GIANT_Z + cos(q1) * re), dark if j2 % 2 == 0 else GentleUtil.tone(dark, 0.15), Vector3(e, 0.0, 0.0))
	kit.block(Vector3(-half, GIANT_Y - GIANT_R, GIANT_Z - 0.02), Vector3(half, GIANT_Y + GIANT_R, GIANT_Z + 0.0), dark, 0.0)
	# Gold hoops, half rings with a glow row.
	for hx: float in [-3.4, -1.7, 1.7, 3.4]:
		var rr: float = _giant_r(hx) + 0.06
		for k: int in 12:
			var h0: float = -PI * 0.5 + PI * float(k) / 12.0
			var h1: float = -PI * 0.5 + PI * float(k + 1) / 12.0
			GentleUtil.rod(kit, Vector3(hx, GIANT_Y + sin(h0) * rr, GIANT_Z + cos(h0) * rr), Vector3(hx, GIANT_Y + sin(h1) * rr, GIANT_Z + cos(h1) * rr), 0.11, GentleUtil.mt("gold"), 5)
		kit.sphere(Vector3(hx, GIANT_Y + 0.0, GIANT_Z + rr), 0.1, GentleUtil.gw("yellow"), 6, 3, true)
	# The tap: a bung, a pipe pointing forward and down, a handle.
	var tp: Vector3 = Vector3(0.0, GIANT_Y - GIANT_R * 0.62, GIANT_Z + GIANT_R * 0.78)
	kit.cylinder(tp, tp + Vector3(0.0, -0.15, 0.55), 0.22, 0.17, 8, GentleUtil.mt("gold"), true, true)
	kit.cylinder(tp + Vector3(0.0, -0.15, 0.5), tp + Vector3(0.0, -0.5, 0.58), 0.12, 0.1, 8, GentleUtil.mt("gold"), true, true)
	kit.box(Transform3D(Basis.IDENTITY, tp + Vector3(0.0, 0.2, 0.2)), Vector3(0.4, 0.07, 0.07), GentleUtil.mt("gold"), 0.0)
	kit.sphere(tp + Vector3(0.4, 0.2, 0.2), 0.12, GentleUtil.gl("red"), 6, 3, true)
	kit.sphere(tp + Vector3(-0.4, 0.2, 0.2), 0.12, GentleUtil.gl("red"), 6, 3, true)
	# A puddle of ale below the tap, glowing.
	kit.sphere(Vector3(0.0, FLOOR_Y + 0.02, GIANT_Z + GIANT_R * 0.8 + 0.55), 0.5, GentleUtil.gw("yellow"), 8, 3, true, Vector3(1.2, 0.08, 1.0))
	# Trestles under the ends.
	for tx: float in [-3.4, 3.4]:
		kit.block(Vector3(tx - 0.35, FLOOR_Y, GIANT_Z + 0.05), Vector3(tx + 0.35, GIANT_Y - 0.6, GIANT_Z + 0.9), dark, 0.03, 1)
		kit.block(Vector3(tx - 0.6, FLOOR_Y, GIANT_Z + 0.05), Vector3(tx + 0.6, FLOOR_Y + 0.25, GIANT_Z + 1.1), dark, 0.03, 1)
	# A painted banner on the staves: a gold star on a navy plate.
	kit.pictogram(Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(-2.6, GIANT_Y + 0.35, GIANT_Z + GIANT_R * 0.99 + 0.06)), 0.45, GentleUtil.gl("navy"), GentleUtil.gl("gold"), "star")


static func _giant_r(x: float) -> float:
	return GIANT_R * (1.0 - 0.14 * pow(x / 4.3, 2.0))
