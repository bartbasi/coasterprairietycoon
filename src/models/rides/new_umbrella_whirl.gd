# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Umbrella Whirl, 3 by 3 tiles. One giant striped umbrella turns as the roof;
## six small umbrellas with a cabin under each hang from its rim and swing
## out as it whirls. A ring of glowing raindrops hangs from the rim. They
## circle a fountain of glass rain. Each umbrella leans out as it whirls and
## twirls on its pole. Four umbrellas carry three riders, two small ones carry
## two. 16 seats. Coral, teal, sun, violet, mint and sky on cream and gold.

const U: GDScript = preload("res://src/models/rides/new_util_a.gd")
const R: float = 3.5
const TOP_Y: float = 5.05
const CABIN_Y: float = -3.2
const UMBRELLAS: int = 6
const HUES: Array[String] = ["coral", "teal", "yellow", "violet", "mint", "sky"]


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_base(base)
	_fountain(base)
	U.paint_all(base, params, _paint())
	var rotor: MeshKit = MeshKit.new()
	_rotor(rotor)
	U.paint_all(rotor, params, _paint())
	var rotor_i: int = ContentUtil.add_part(result, rotor, Transform3D(Basis.IDENTITY, Vector3(0.0, TOP_Y, 0.0)), -1, "spin", Vector3.UP, 0.6, 0.0, 0.0)
	for i: int in UMBRELLAS:
		var a: float = TAU * float(i) / float(UMBRELLAS)
		var big: bool = i < 4
		var uk: MeshKit = MeshKit.new()
		_unit(uk, big, GentleUtil.gl(HUES[i]))
		U.paint_all(uk, params, _paint_with(GentleUtil.gl(HUES[i])))
		var pivot: Transform3D = Transform3D(GentleUtil.yaw_to(GentleUtil.tangent(a)), Vector3(cos(a) * R, 0.0, sin(a) * R))
		var ui: int = ContentUtil.add_part(result, uk, pivot, rotor_i, "tilt", Vector3(0.0, 0.0, 1.0), 0.28, 0.42, float(i) / float(UMBRELLAS))
		var count: int = 3 if big else 2
		for k: int in count:
			var x: float = (float(k) - float(count - 1) * 0.5) * (0.55 if big else 0.5)
			ContentUtil.add_seat(result, ui, Transform3D(Basis.IDENTITY, Vector3(x, CABIN_Y + 0.48, 0.58 if big else 0.48)))
		var ck: MeshKit = MeshKit.new()
		_canopy(ck, big, GentleUtil.gl(HUES[i]))
		U.paint_all(ck, params, _paint_with(GentleUtil.gl(HUES[i])))
		ContentUtil.add_part(result, ck, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.4, 0.0)), ui, "open", Vector3.UP, 0.22, 0.72, float(i) / float(UMBRELLAS))
	# The glass crown over the fountain turns the other way.
	var crown: MeshKit = MeshKit.new()
	_crown(crown)
	U.idle(result, ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.45, 0.0)), -1, "spin", Vector3.UP, -0.9, 0.0, 0.0), 0.4)
	result.lights = [Vector3(0.0, 7.3, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(-1.6, 1.4, 5.8), Vector3(1.6, 1.4, 5.8)]
	return ContentUtil.finish(result, base)


## The four colors the player can change: umbrellas (coral), cream, gold, base.
static func _paint() -> Array[Color]:
	return [GentleUtil.gl("coral"), GentleUtil.gl("warm"), GentleUtil.mt("gold"), GentleUtil.gl("navy")]


static func _base(kit: MeshKit) -> void:
	_street(kit)
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 5.95, 1.3, 2, 0.18, 0.3, GentleUtil.gl("sky"), GentleUtil.mt("gold"))
	# Puddles on the deck, with little ripples, and a pair of rubber boots by the steps.
	for p: Array in [[-2.9, 3.4, 0.8], [3.6, 2.2, 0.65], [-3.9, -1.2, 0.7], [2.8, -3.9, 0.95], [-1.2, -4.4, 0.55], [4.4, -0.6, 0.5], [0.4, 4.3, 0.6]]:
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(float(p[0]), 0.37, float(p[1]))), PackedVector2Array([Vector2(float(p[2]), 0.0), Vector2(0.0, 0.0)]), 10, Color(GentleUtil.c("water").r, GentleUtil.c("water").g, GentleUtil.c("water").b, 0.0), false)
	for s: float in [-1.0, 1.0]:
		var bp: Vector3 = Vector3(-2.2 + s * 0.17, 0.0, 5.7)
		kit.capsule(bp + Vector3(0.0, 0.4, 0.0), bp + Vector3(0.0, 0.12, 0.0), 0.1, GentleUtil.gl("yellow"), 6, 2)
		kit.box(Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 0.07, 0.1)), Vector3(0.1, 0.07, 0.17), GentleUtil.gl("yellow"), 0.0)
	var tops: Array[Vector3] = []
	for sx: float in [-1.7, 1.7]:
		tops.append(GentleUtil.lamp(kit, Vector3(sx, 0.0, 5.75), 1.5, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	GentleUtil.bunting(kit, tops[0] + Vector3(0.0, -0.1, 0.0), tops[1] + Vector3(0.0, -0.1, 0.0), 8, 0.35, 0.28, [GentleUtil.c("coral"), GentleUtil.c("teal"), GentleUtil.c("yellow"), GentleUtil.c("violet")])
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, -0.25), Vector3(4.6, 0.0, 4.4)), GentleUtil.gl("sky"), GentleUtil.gl("navy"), GentleUtil.gl("coral"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(-5.1, 0.0, 4.5), 2.6, Vector3(0.7, 0.0, -0.7).normalized(), GentleUtil.c("teal"), GentleUtil.mt("gold"))


## The fountain: three basins, sheets of falling water, a spire.
static func _fountain(kit: MeshKit) -> void:
	var water: Color = Color(GentleUtil.c("water").r, GentleUtil.c("water").g, GentleUtil.c("water").b, 0.0)
	var stone: Color = GentleUtil.gl("warm")
	# The pool at the foot.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 0.0)), PackedVector2Array([Vector2(2.35, 0.0), Vector2(2.35, 0.5), Vector2(2.1, 0.5)]), 16, stone, false)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.86, 0.0)), 2.3, 0.1, 16, 4, GentleUtil.mt("gold"))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)), PackedVector2Array([Vector2(2.1, 0.0), Vector2(0.0, 0.0)]), 16, water, false)
	# Tiers: each a shallow bowl on a stem.
	var tiers: Array = [[1.6, 2.3, 0.45], [1.1, 3.9, 0.35], [0.7, 5.1, 0.28]]
	var prev_r: float = 2.1
	var prev_y: float = 0.9
	for t: Array in tiers:
		var r: float = float(t[0])
		var y: float = float(t[1])
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.4, y - 0.7), Vector2(0.42, y - 0.2), Vector2(r * 0.75, y - 0.12), Vector2(r, y), Vector2(r - 0.1, y), Vector2(r - 0.1, y - 0.04), Vector2(0.0, y - 0.04)]), 14, stone, true, 0.0, PackedColorArray(), 40.0)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), r, 0.07, 14, 4, GentleUtil.mt("gold"))
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r - 0.1, y + 0.02), Vector2(0.0, y + 0.02)]), 14, water, false)
		# A sheet of water from this bowl's rim down to the one below.
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(prev_r - 0.15, prev_y + 0.05), Vector2(r + 0.02, y - 0.05)]), 14, water, false)
		prev_r = r
		prev_y = y
	# The column and the spire on top, with a glowing drop.
	kit.cylinder(Vector3(0.0, 5.1, 0.0), Vector3(0.0, 6.4, 0.0), 0.18, 0.1, 7, GentleUtil.mt("gold"), true, true)
	kit.sphere(Vector3(0.0, 6.55, 0.0), 0.25, GentleUtil.gw("sky"), 8, 4, true, Vector3(0.8, 1.3, 0.8))
	# Streams that leave the top bowl and fall in eight threads.
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0 + 0.2
		kit.cylinder(Vector3(cos(a) * 0.62, 5.08, sin(a) * 0.62), Vector3(cos(a) * 1.0, 3.95, sin(a) * 1.0), 0.05, 0.05, 4, water, false, false)
		kit.cylinder(Vector3(cos(a) * 1.05, 3.88, sin(a) * 1.05), Vector3(cos(a) * 1.45, 2.4, sin(a) * 1.45), 0.05, 0.05, 4, water, false, false)
	# Mossy stones and tufts round the pool, a duck on the rim.
	for i: int in 6:
		var a2: float = TAU * float(i) / 6.0 + 0.5
		U.rock(kit, Vector3(cos(a2) * 2.5, 0.36, sin(a2) * 2.5), 0.28, GentleUtil.gl("stone"), GentleUtil.gl("leaf2"))
	var dp: Vector3 = Vector3(-1.4, 0.74, 1.6)
	kit.sphere(dp + Vector3(0.0, 0.12, 0.0), 0.2, GentleUtil.gl("yellow"), 7, 3, true, Vector3(1.0, 0.8, 1.4))
	kit.sphere(dp + Vector3(0.0, 0.36, -0.2), 0.12, GentleUtil.gl("yellow"), 6, 3, true)
	kit.cylinder(dp + Vector3(0.0, 0.34, -0.3), dp + Vector3(0.0, 0.32, -0.44), 0.05, 0.03, 4, GentleUtil.gl("orange"), false, false)
	U.eye(kit, dp + Vector3(0.07, 0.42, -0.27), 0.03, Vector3(1.0, 0.0, -1.0), GentleUtil.gl("white"), GentleUtil.gl("navy"))


## The turning frame at the top: a collar round the fountain and six arms with stays.
static func _rotor(kit: MeshKit) -> void:
	_roof(kit)
	GentleUtil.torus(kit, Transform3D.IDENTITY, 0.95, 0.22, 14, 5, GentleUtil.mt("gold"))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.3, 0.0)), PackedVector2Array([Vector2(0.9, 0.0), Vector2(0.9, 0.6)]), 12, GentleUtil.gl("navy"), false)
	for i: int in UMBRELLAS:
		var a: float = TAU * float(i) / float(UMBRELLAS)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var tip: Vector3 = d * R
		GentleUtil.rod(kit, d * 1.0, tip, 0.14, GentleUtil.gl(HUES[i]), 6)
		kit.sphere(tip, 0.2, GentleUtil.mt("gold"), 7, 4, true)
		# A stay from the hub up and out to the arm, so it reads as strong.
		GentleUtil.rod(kit, Vector3(0.0, 0.85, 0.0) + d * 0.3, tip * 0.7 + Vector3(0.0, 0.05, 0.0), 0.04, GentleUtil.mt("gold"), 4)
		var bulbs: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw(HUES[i])]
		for k: int in 3:
			GentleUtil.bulb(kit, d * (1.7 + 0.7 * float(k)) + Vector3(0.0, 0.17, 0.0), 0.06, bulbs[k % 2])


## One umbrella unit without its canopy: the long pole, finial and cabin.
static func _unit(kit: MeshKit, big: bool, hue: Color) -> void:
	var rr: float = 1.05 if big else 0.85
	GentleUtil.rod(kit, Vector3(0.0, 0.0, -0.0), Vector3(0.0, CABIN_Y + 0.4, 0.0), 0.08, GentleUtil.mt("gold"), 6)
	kit.sphere(Vector3(0.0, 0.0, 0.0), 0.14, GentleUtil.mt("gold"), 6, 3, true)
	# A crook handle at the bottom, like an umbrella's, hooked forward.
	kit.cylinder(Vector3(0.0, CABIN_Y + 0.4, 0.0), Vector3(0.0, CABIN_Y + 0.4, -0.4), 0.07, 0.07, 5, GentleUtil.gl("wood"), false, false)
	# The cabin: a round tub with a gold rim, a floor and a bench at the back.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, CABIN_Y, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(rr - 0.2, 0.0), Vector2(rr, 0.2), Vector2(rr + 0.05, 0.85), Vector2(rr - 0.06, 0.85), Vector2(rr - 0.1, 0.22), Vector2(0.0, 0.18)]), 12, hue, true, 0.0, PackedColorArray(), 30.0)
	kit.torus(Transform3D(Basis.IDENTITY, Vector3(0.0, CABIN_Y + 0.86, 0.0)), rr, 0.06, GentleUtil.mt("gold"), 12, 4)
	kit.block(Vector3(-rr * 0.7, CABIN_Y + 0.18, 0.3), Vector3(rr * 0.7, CABIN_Y + 0.3, rr * 0.78), GentleUtil.gl("warm"), 0.0)
	kit.block(Vector3(-rr * 0.6, CABIN_Y + 0.3, rr * 0.74), Vector3(rr * 0.6, CABIN_Y + 0.85, rr * 0.82), GentleUtil.gl("warm"), 0.0)
	# Rain drops painted on the cabin, three beads under the rim.
	for i: int in 5:
		var ang: float = PI * (0.15 + 0.7 * float(i) / 4.0) + PI
		GentleUtil.bulb(kit, Vector3(cos(ang) * (rr + 0.06), CABIN_Y + 0.55, sin(ang) * (rr + 0.06)), 0.07, GentleUtil.gw("sky"))


## The canopy: eight stripes, ribs, a scalloped edge. Origin at the rim's middle.
static func _canopy(kit: MeshKit, big: bool, hue: Color) -> void:
	var k: float = 1.0 if big else 0.86
	var stripes: PackedColorArray = PackedColorArray([hue, GentleUtil.gl("warm")])
	var top: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in [Vector2(1.78, 0.0), Vector2(1.62, 0.3), Vector2(1.22, 0.7), Vector2(0.62, 1.0), Vector2(0.0, 1.1)]:
		top.append(p * k)
	kit.lathe(Transform3D.IDENTITY, top, 16, hue, true, 0.0, stripes, 50.0)
	var under: PackedVector2Array = PackedVector2Array()
	for p2: Vector2 in [Vector2(0.0, 1.03), Vector2(0.6, 0.93), Vector2(1.18, 0.64), Vector2(1.55, 0.27), Vector2(1.7, -0.02)]:
		under.append(p2 * k)
	kit.lathe(Transform3D.IDENTITY, under, 16, GentleUtil.tone(hue, 0.35), true, 0.0, PackedColorArray(), 50.0)
	var fringe: Array[Color] = [hue, GentleUtil.gl("warm")]
	GentleUtil.scallops(kit, 0.0, 1.76 * k, 16, 0.26 * k, fringe, 0.08)
	# Ribs show as gold on the underside, with a ball at every tip.
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		GentleUtil.rod(kit, Vector3(0.0, 1.0 * k, 0.0), d * 1.7 * k + Vector3(0.0, -0.03, 0.0), 0.025, GentleUtil.mt("gold"), 3)
		kit.sphere(d * 1.78 * k, 0.07, GentleUtil.mt("gold"), 4, 2, true)
	# The top knob and a dark ring where the pole comes through.
	kit.sphere(Vector3(0.0, 1.16 * k, 0.0), 0.12, GentleUtil.mt("gold"), 6, 3, true)
	# A small polka dot on every other panel.
	for i2: int in 4:
		var a2: float = TAU * (float(i2) * 2.0 + 0.5) / 8.0
		kit.sphere(Vector3(cos(a2) * 1.1 * k, 0.74 * k, sin(a2) * 1.1 * k), 0.09, GentleUtil.gl("white"), 5, 2, true)


## A ring of glass drops on thin rods that turns over the fountain.
static func _crown(kit: MeshKit) -> void:
	GentleUtil.torus(kit, Transform3D.IDENTITY, 1.0, 0.07, 14, 4, GentleUtil.mt("gold"))
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var drop: float = 0.9 + 0.35 * float(i % 3)
		var p: Vector3 = Vector3(cos(a) * 1.0, 0.0, sin(a) * 1.0)
		GentleUtil.rod(kit, p, p - Vector3(0.0, drop, 0.0), 0.015, GentleUtil.mt("silver"), 3)
		kit.sphere(p - Vector3(0.0, drop + 0.1, 0.0), 0.11, GentleUtil.gs("sky"), 5, 3, true, Vector3(0.8, 1.3, 0.8))
	for i2: int in 4:
		var b: float = TAU * float(i2) / 4.0
		GentleUtil.rod(kit, Vector3(cos(b) * 1.0, 0.0, sin(b) * 1.0), Vector3(0.0, 0.5, 0.0), 0.03, GentleUtil.mt("gold"), 3)
	kit.sphere(Vector3(0.0, 0.55, 0.0), 0.2, GentleUtil.gw("white"), 6, 3, true)


## The same four, with this umbrella's own hue as the first.
static func _paint_with(hue: Color) -> Array[Color]:
	return [hue, GentleUtil.gl("warm"), GentleUtil.mt("gold"), GentleUtil.gl("navy")]


## A rainy street: dark wet asphalt with a pale curb, dashed lane marks, a drain,
## a street lamp in the back corner and a little bench.
static func _street(kit: MeshKit) -> void:
	var asphalt: Color = GentleUtil.tone(GentleUtil.gl("navy"), 0.14)
	var curb: Color = GentleUtil.gl("warm")
	kit.block(Vector3(-5.9, 0.0, -5.9), Vector3(5.9, 0.36, 5.9), asphalt, 0.03, 1)
	# Curb stones round the edge and a gold line just inside.
	kit.block(Vector3(-5.9, 0.0, -5.9), Vector3(5.9, 0.4, -5.55), curb, 0.04, 1)
	kit.block(Vector3(-5.9, 0.0, -5.9), Vector3(-5.55, 0.4, 5.9), curb, 0.04, 1)
	kit.block(Vector3(5.55, 0.0, -5.9), Vector3(5.9, 0.4, 5.9), curb, 0.04, 1)
	kit.block(Vector3(-5.9, 0.0, 5.55), Vector3(-1.4, 0.4, 5.9), curb, 0.04, 1)
	kit.block(Vector3(1.4, 0.0, 5.55), Vector3(5.9, 0.4, 5.9), curb, 0.04, 1)
	# Dashed lane marks in yellow along the sides, and zebra stripes at the front.
	for i: int in 6:
		var z: float = -4.8 + 1.9 * float(i)
		kit.block(Vector3(-4.9, 0.36, z), Vector3(-4.7, 0.38, z + 1.0), GentleUtil.gl("yellow"), 0.0)
		kit.block(Vector3(4.7, 0.36, z), Vector3(4.9, 0.38, z + 1.0), GentleUtil.gl("yellow"), 0.0)
	for i2: int in 5:
		var x: float = -3.6 + 1.8 * float(i2)
		kit.block(Vector3(x, 0.36, 4.55), Vector3(x + 0.9, 0.38, 5.4), GentleUtil.gl("white"), 0.0)
	# A drain grate near the back, bars and all.
	kit.block(Vector3(-0.6, 0.36, -5.3), Vector3(0.6, 0.4, -4.95), GentleUtil.tone(GentleUtil.gl("navy"), -0.3), 0.0)
	for k: int in 5:
		kit.block(Vector3(-0.5 + 0.25 * float(k), 0.4, -5.28), Vector3(-0.44 + 0.25 * float(k), 0.43, -4.97), GentleUtil.mt("silver"), 0.0)
	# The street lamp: a dark iron pole with a curled arm and a glowing lantern.
	var iron: Color = GentleUtil.mt("navy")
	var lp: Vector3 = Vector3(5.0, 0.36, -5.0)
	kit.cylinder(lp, lp + Vector3(0.0, 0.5, 0.0), 0.3, 0.2, 8, iron, true, true)
	kit.cylinder(lp + Vector3(0.0, 0.5, 0.0), lp + Vector3(0.0, 4.0, 0.0), 0.13, 0.1, 7, iron, false, true)
	kit.torus(Transform3D(Basis.IDENTITY, lp + Vector3(0.0, 1.2, 0.0)), 0.16, 0.05, GentleUtil.mt("gold"), 8, 3)
	GentleUtil.rod(kit, lp + Vector3(0.0, 3.9, 0.0), lp + Vector3(-0.6, 4.2, 0.0), 0.07, iron, 5)
	kit.cylinder(lp + Vector3(-0.6, 3.75, 0.0), lp + Vector3(-0.6, 3.82, 0.0), 0.3, 0.3, 6, GentleUtil.mt("gold"), true, false)
	kit.cylinder(lp + Vector3(-0.6, 3.82, 0.0), lp + Vector3(-0.6, 4.35, 0.0), 0.3, 0.28, 6, GentleUtil.gw("yellow"), false, false)
	kit.cylinder(lp + Vector3(-0.6, 4.35, 0.0), lp + Vector3(-0.6, 4.55, 0.0), 0.38, 0.06, 6, GentleUtil.mt("gold"), true, true)
	# A small bench on the left, facing the fountain, with a bag of crumbs under it.
	var wood: Color = GentleUtil.gl("wood")
	var bp: Vector3 = Vector3(-5.0, 0.36, -1.9)
	kit.box(Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 0.62, 0.0)), Vector3(0.28, 0.05, 0.85), wood, 0.01, 1)
	kit.box(Transform3D(Basis.IDENTITY, bp + Vector3(-0.27, 1.0, 0.0)), Vector3(0.04, 0.3, 0.85), wood, 0.01, 1)
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 0.3, s * 0.7)), Vector3(0.22, 0.3, 0.05), iron, 0.0)
	# A rubber duck on the bench, because it is raining.
	kit.sphere(bp + Vector3(0.0, 0.85, -0.3), 0.17, GentleUtil.gl("yellow"), 6, 3, true)
	kit.sphere(bp + Vector3(0.07, 1.04, -0.3), 0.11, GentleUtil.gl("yellow"), 6, 3, true)
	kit.cylinder(bp + Vector3(0.17, 1.04, -0.3), bp + Vector3(0.29, 1.02, -0.3), 0.04, 0.035, 5, GentleUtil.gl("orange"), true, true)


## The giant umbrella that turns as the roof: bold coral and white gores, a
## scalloped edge, a lit star on top and a rim of glowing raindrops.
static func _roof(kit: MeshKit) -> void:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("coral"), GentleUtil.gl("white")])
	var top: PackedVector2Array = PackedVector2Array([Vector2(3.8, 0.5), Vector2(3.65, 0.7), Vector2(3.0, 1.1), Vector2(1.8, 1.4), Vector2(0.8, 1.55), Vector2(0.0, 1.6)])
	kit.lathe(Transform3D.IDENTITY, top, 16, GentleUtil.gl("coral"), true, 0.0, stripes, 50.0)
	var under: PackedVector2Array = PackedVector2Array([Vector2(0.0, 1.5), Vector2(0.8, 1.45), Vector2(1.8, 1.3), Vector2(3.0, 1.0), Vector2(3.6, 0.62), Vector2(3.75, 0.46)])
	kit.lathe(Transform3D.IDENTITY, under, 16, GentleUtil.tone(GentleUtil.gl("coral"), 0.35), true, 0.0, PackedColorArray(), 50.0)
	GentleUtil.scallops(kit, 0.46, 3.78, 16, 0.3, [GentleUtil.gl("coral"), GentleUtil.gl("white")], 0.08)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		GentleUtil.rod(kit, Vector3(0.0, 1.45, 0.0), d * 3.6 + Vector3(0.0, 0.5, 0.0), 0.04, GentleUtil.mt("gold"), 3)
	kit.cylinder(Vector3(0.0, 1.55, 0.0), Vector3(0.0, 2.0, 0.0), 0.1, 0.05, 6, GentleUtil.mt("gold"), true, true)
	GentleUtil.star(kit, Vector3(0.0, 2.3, 0.0), Vector3(0.0, 0.0, 1.0), 0.5, 0.08, GentleUtil.gw("yellow"))
	GentleUtil.star(kit, Vector3(0.0, 2.3, 0.0), Vector3(1.0, 0.0, 0.0), 0.5, 0.08, GentleUtil.gw("yellow"))
	# Raindrops: threads of different lengths with glowing drops.
	for k: int in 24:
		var ka: float = TAU * (float(k) + 0.5) / 24.0
		var len: float = 0.45 + 0.35 * float(k % 3)
		var p: Vector3 = Vector3(cos(ka) * 3.7, 0.5, sin(ka) * 3.7)
		GentleUtil.rod(kit, p, p - Vector3(0.0, len, 0.0), 0.012, GentleUtil.mt("silver"), 3)
		kit.sphere(p - Vector3(0.0, len + 0.12, 0.0), 0.12, GentleUtil.gw("sky" if k % 2 == 0 else "white"), 6, 4, true, Vector3(0.8, 1.35, 0.8))
