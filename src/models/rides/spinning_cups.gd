# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Spinning cups, 3 by 3 tiles. Six loud, polka dot china cups with glowing
## rims turn round a tiered cake stand with a giant teapot on top, steaming.
## 24 seats, 4 to a cup, where they always were. The floor turns and each cup
## turns on its own.

const FLOOR_Y: float = 0.36
const CUPS: int = 6
const RING_R: float = 3.1
const FLOOR_R: float = 5.2


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	var lights: Array[Vector3] = []
	_base(base)
	var fl: MeshKit = MeshKit.new()
	_floor(fl)
	_hub(fl)
	var floor_i: int = ContentUtil.add_part(result, fl, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y, 0.0)), -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	# Three puffs of steam rise from the lid and bob, so the teapot reads as hot.
	for k: int in 3:
		var puff: MeshKit = MeshKit.new()
		puff.sphere(Vector3.ZERO, 0.32 + 0.12 * float(k), GentleUtil.c("white"), 7, 4, true)
		ContentUtil.add_part(result, puff, Transform3D(Basis.IDENTITY, Vector3(0.15 * float(k % 2), 6.3 + 0.55 * float(k), 0.0)), floor_i, "bob", Vector3.UP, 0.7 + 0.15 * float(k), 0.3, 0.8 * float(k))
	var hues: Array[String] = ["teal", "magenta", "yellow", "teal", "orange", "violet"]
	for i: int in CUPS:
		var a: float = TAU * float(i) / float(CUPS)
		var cup: MeshKit = MeshKit.new()
		_cup(cup, hues[i])
		var part: int = ContentUtil.add_part(result, cup, Transform3D(Basis.IDENTITY, Vector3(cos(a) * RING_R, 0.1, sin(a) * RING_R)), floor_i, "spin", Vector3.UP, -1.1 if i % 2 == 0 else 1.1, 0.0, 0.0)
		for k: int in 4:
			var b: float = TAU * (float(k) + 0.5) / 4.0
			ContentUtil.add_seat(result, part, Transform3D(Basis(Vector3.UP, -b - PI * 0.5), Vector3(cos(b) * 0.62, 0.55, sin(b) * 0.62)))
		lights.append(Vector3(cos(a) * RING_R, FLOOR_Y + 1.4, sin(a) * RING_R))
	lights.append(Vector3(0.0, FLOOR_Y + 4.9, 0.0))
	result.lights = lights
	return ContentUtil.finish(result, base)


# Static base: a stepped platter, steps, railing, lamps, booth, bunting.
static func _base(kit: MeshKit) -> void:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("violet"), GentleUtil.gl("yellow")])
	GentleUtil.round_base(kit, 5.55, 24, stripes, GentleUtil.gl("violet"), GentleUtil.mt("gold"))
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 5.95, 1.3, 2, 0.18, 0.3, GentleUtil.gl("coral"), GentleUtil.mt("gold"))
	GentleUtil.ring_railing(kit, Vector3(0.0, FLOOR_Y, 0.0), 5.5, 0.55, 32, PI * 0.5 - 0.32, PI * 0.5 + 0.32, GentleUtil.mt("gold"), GentleUtil.gl("violet"))
	var tops: Array[Vector3] = []
	for sx: float in [-1.7, 1.7]:
		tops.append(GentleUtil.lamp(kit, Vector3(sx, 0.0, 5.75), 1.5, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	GentleUtil.bunting(kit, tops[0] + Vector3(0.0, -0.1, 0.0), tops[1] + Vector3(0.0, -0.1, 0.0), 8, 0.35, 0.28, [GentleUtil.c("teal"), GentleUtil.c("coral"), GentleUtil.c("violet"), GentleUtil.c("white")])
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, -0.25), Vector3(4.7, 0.0, 4.5)), GentleUtil.gl("violet"), GentleUtil.gl("teal"), GentleUtil.gl("coral"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(-4.9, 0.0, 4.4), 2.6, Vector3(0.7, 0.0, -0.7).normalized(), GentleUtil.c("coral"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(5.3, 0.0, -3.0), 2.6, Vector3(-0.7, 0.0, 0.7).normalized(), GentleUtil.c("violet"), GentleUtil.mt("gold"))
	# Sugar cubes by the steps.
	for p: Vector3 in [Vector3(-3.0, 0.0, 6.0), Vector3(-3.5, 0.0, 5.6), Vector3(-3.3, 0.5, 5.8)]:
		GentleUtil.bv(kit, Transform3D(Basis(Vector3.UP, p.x * 0.3), p + Vector3(0.0, 0.25, 0.0)), Vector3(0.25, 0.25, 0.25), GentleUtil.gl("white"))


# The turning floor: a tea table cloth with a lace edge hanging all round.
static func _floor(kit: MeshKit) -> void:
	var cloth: PackedColorArray = PackedColorArray([GentleUtil.gl("magenta"), GentleUtil.gl("coral")])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(FLOOR_R, 0.0), Vector2(FLOOR_R, 0.1)]), 32, GentleUtil.mt("gold"), false)
	GentleUtil.flat_ring(kit, 0.1, 0.0, FLOOR_R, 32, GentleUtil.gl("magenta"), cloth)
	GentleUtil.flat_ring(kit, 0.12, 4.75, 4.9, 32, GentleUtil.gl("yellow"))
	GentleUtil.flat_ring(kit, 0.12, 4.9, 5.0, 32, GentleUtil.mt("gold"))
	GentleUtil.flat_ring(kit, 0.12, 1.75, 1.9, 32, GentleUtil.gl("white"))
	var lace: Array[Color] = [GentleUtil.gl("white"), GentleUtil.gl("pink")]
	GentleUtil.scallops(kit, 0.1, FLOOR_R, 24, 0.4, lace, 0.12)
	GentleUtil.bulbs_ring(kit, Vector3(0.0, 0.2, 0.0), 5.12, 32, 0.09, [GentleUtil.gw("yellow"), GentleUtil.gw("white"), GentleUtil.gw("pink")])


# The hub: a three tier cake on a stand, and a giant teapot on top with its lid
# lifting steam (the puffs are parts, see build). Everything is inside radius 1.6.
static func _hub(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var white: Color = GentleUtil.gl("white")
	var tiers: Array = [[1.6, 0.14, 0.95, "pink", "magenta"], [1.25, 0.95, 1.75, "yellow", "orange"], [0.9, 1.75, 2.5, "mint", "teal"]]
	for tier: Array in tiers:
		var r: float = float(tier[0])
		var y0: float = float(tier[1])
		var y1: float = float(tier[2])
		var sponge: PackedColorArray = PackedColorArray([GentleUtil.gl(str(tier[3])), GentleUtil.gl("warm")])
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r, y0), Vector2(r, y1)]), 16, GentleUtil.gl(str(tier[3])), false, 0.0, sponge)
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r + 0.04, y1 - 0.12), Vector2(r + 0.08, y1), Vector2(r - 0.02, y1 + 0.08), Vector2(0.0, y1 + 0.08)]), 16, white, true)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y0 + 0.03, 0.0)), r + 0.03, 0.06, 16, 4, gold)
		for i: int in 8:
			var a: float = TAU * (float(i) + 0.5) / 8.0
			kit.sphere(Vector3(cos(a) * (r - 0.2), y1 + 0.18, sin(a) * (r - 0.2)), 0.13, GentleUtil.gl("red"), 6, 4, true)
		for i2: int in 10:
			var a2: float = TAU * float(i2) / 10.0
			kit.sphere(Vector3(cos(a2) * (r + 0.01), (y0 + y1) * 0.5 + 0.05, sin(a2) * (r + 0.01)), 0.09, GentleUtil.gl(str(tier[4])), 5, 3, true)
	# Teapot on the top tier.
	var rx: float = 1.3
	var ry: float = 1.2
	var cy: float = 3.9
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.9, 2.6), Vector2(1.0, 2.72)]), 12, gold, false)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.85, 2.6), Vector2(0.95, 2.72)])
	for j: int in 9:
		var t: float = deg_to_rad(-66.0 + 126.0 * float(j) / 8.0)
		prof.append(Vector2(rx * cos(t), cy + ry * sin(t)))
	prof.append(Vector2(0.6, cy + ry * sin(deg_to_rad(60.0)) + 0.1))
	var body_stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("teal"), GentleUtil.gl("teal"), GentleUtil.gl("sky")])
	kit.lathe(Transform3D.IDENTITY, prof, 16, GentleUtil.gl("teal"), true, 0.0, body_stripes)
	for yy: float in [3.0, 4.8]:
		var rr: float = rx * sqrt(maxf(0.0, 1.0 - pow((yy - cy) / ry, 2.0)))
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, yy, 0.0)), rr + 0.03, 0.06, 16, 5, gold)
	for i3: int in 10:
		var a3: float = TAU * float(i3) / 10.0
		var dot: Color = GentleUtil.gl("coral") if i3 % 2 == 0 else GentleUtil.gl("violet")
		kit.sphere(Vector3(cos(a3) * (rx + 0.02), cy, sin(a3) * (rx + 0.02)), 0.14, dot, 5, 3, true)
	var lid: PackedColorArray = PackedColorArray([GentleUtil.gl("violet"), GentleUtil.gl("magenta")])
	GentleUtil.dome(kit, Vector3(0.0, 5.0, 0.0), 0.9, 0.6, 14, 4, GentleUtil.gl("violet"), lid)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.0, 0.0)), 0.9, 0.07, 14, 5, gold)
	kit.sphere(Vector3(0.0, 5.7, 0.0), 0.24, gold, 8, 5, true)
	# A gold spire with a lit star, so the hub stands above the cups from far.
	GentleUtil.rod(kit, Vector3(0.0, 5.8, 0.0), Vector3(0.0, 8.6, 0.0), 0.09, gold, 6)
	GentleUtil.star(kit, Vector3(0.0, 8.8, -0.05), Vector3(0.0, 0.0, 1.0), 0.9, 0.1, GentleUtil.gw("yellow"))
	GentleUtil.star(kit, Vector3(-0.05, 8.8, 0.0), Vector3(1.0, 0.0, 0.0), 0.9, 0.1, GentleUtil.gw("yellow"))
	GentleUtil.pennant(kit, Vector3(0.0, 8.1, 0.0), Vector3(1.0, 0.0, 0.0), 1.4, 0.55, GentleUtil.c("coral"))
	# Handle on the far side and a spout.
	GentleUtil.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.65, 4.0, 0.0)), 0.6, 0.14, 12, 6, GentleUtil.gl("teal"))
	kit.cylinder(Vector3(0.9, 3.3, 0.0), Vector3(2.2, 5.1, 0.0), 0.44, 0.19, 10, GentleUtil.gl("warm"), false, true)
	kit.cylinder(Vector3(2.1, 4.95, 0.0), Vector3(2.35, 5.3, 0.0), 0.19, 0.28, 10, GentleUtil.gl("teal"), true, true)


# One loud cup of china on a saucer. The rider ring is at radius 0.62.
static func _cup(kit: MeshKit, tone_key: String) -> void:
	var tone: Color = GentleUtil.gl(tone_key)
	var stripes: PackedColorArray = PackedColorArray([tone, GentleUtil.tone(tone, -0.28)])
	var white: Color = GentleUtil.gl("white")
	# Saucer with a scalloped, glowing edge.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.3, 0.0), Vector2(1.45, 0.12), Vector2(1.4, 0.15), Vector2(0.0, 0.15)]), 16, GentleUtil.gl("pink"), true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.13, 0.0)), 1.42, 0.05, 16, 4, GentleUtil.mt("gold"))
	# Bowl: wider at the top than before, striped in the cup's color and white.
	var outer: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.12), Vector2(0.6, 0.12), Vector2(0.88, 0.25), Vector2(1.08, 0.5), Vector2(1.2, 0.8), Vector2(1.26, 1.05)])
	kit.lathe(Transform3D.IDENTITY, outer, 16, tone, true, 0.0, stripes)
	var inner: PackedVector2Array = PackedVector2Array([Vector2(1.26, 1.05), Vector2(1.14, 1.05), Vector2(1.04, 0.8), Vector2(0.9, 0.55), Vector2(0.0, 0.45)])
	kit.lathe(Transform3D.IDENTITY, inner, 16, GentleUtil.tone(tone, -0.12), true)
	# The lit rim: a thick glowing ring and bulbs on it.
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.07, 0.0)), 1.2, 0.1, 16, 5, GentleUtil.gw("yellow"))
	for i: int in 8:
		var a: float = TAU * (float(i) + 0.5) / 8.0
		kit.sphere(Vector3(cos(a) * 1.2, 1.18, sin(a) * 1.2), 0.09, GentleUtil.gw("white"), 5, 3, true)
	# Big white polka dots on the bowl, two rows.
	for i2: int in 8:
		var a2: float = TAU * (float(i2) + 0.25) / 8.0
		kit.sphere(Vector3(cos(a2) * 1.13, 0.62, sin(a2) * 1.13), 0.15, white, 6, 4, true)
	# A big handle outside, and a gold post with a lit knob in the middle.
	GentleUtil.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.42, 0.66, 0.0)), 0.34, 0.09, 12, 5, GentleUtil.mt("gold"))
	kit.cylinder(Vector3(0.0, 0.45, 0.0), Vector3(0.0, 0.85, 0.0), 0.07, 0.07, 6, GentleUtil.mt("gold"), false, true)
	kit.sphere(Vector3(0.0, 0.9, 0.0), 0.2, GentleUtil.gw("yellow"), 7, 4, true)
