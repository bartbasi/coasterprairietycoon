# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Big wheel, 5 by 2 tiles. Royal blue frame with white and gold, a glowing
## star hub, a rim of chasing bulbs and twelve cabins in rainbow order. 48
## seats, 4 to a cabin. Seat order: cabin by cabin round the wheel.

const HUB_Y: float = 10.6
const R: float = 8.2
const RIM_Z: float = 1.15
const RAINBOW: Array[String] = ["red", "coral", "orange", "yellow", "lime", "mint", "teal", "sky", "royal", "violet", "magenta", "pink"]


static func build(style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_ground(kit)
	_gate(kit)
	_frame(kit)
	var wheel: MeshKit = MeshKit.new()
	_wheel(wheel)
	var wheel_i: int = ContentUtil.add_part(result, wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3(0.0, 0.0, 1.0), 0.2, 0.0, 0.0)
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var g: MeshKit = MeshKit.new()
		_cabin(g, RAINBOW[i])
		var gi: int = ContentUtil.add_part(result, g, Transform3D(Basis.IDENTITY, Vector3(cos(a) * R, sin(a) * R, 0.0)), wheel_i, "spin", Vector3(0.0, 0.0, 1.0), -0.2, 0.0, 0.0)
		for k: int in 4:
			var sx: float = -0.45 if k < 2 else 0.45
			var sz: float = -0.4 if k % 2 == 0 else 0.4
			ContentUtil.add_seat(result, gi, Transform3D(Basis(Vector3.UP, -signf(sx) * PI * 0.5), Vector3(sx, -1.7, sz)))
	# Two long pennants on the frame tops that stir while the wheel waits.
	for fx: float in [-1.0, 1.0]:
		var fl: MeshKit = MeshKit.new()
		GentleUtil.pennant(fl, Vector3.ZERO, Vector3(fx, 0.0, 0.0), 2.0, 0.7, GentleUtil.c("red"))
		GentleUtil.pennant(fl, Vector3(0.0, -0.8, 0.0), Vector3(fx, 0.0, 0.0), 1.5, 0.5, GentleUtil.c("yellow"))
		GentleUtil.rod(fl, Vector3(0.0, -1.4, 0.0), Vector3(0.0, 0.3, 0.0), 0.04, GentleUtil.mt("gold"), 4)
		var fi: int = ContentUtil.add_part(result, fl, Transform3D(Basis.IDENTITY, Vector3(fx * 0.2, 6.5, 0.0)), -1, "swing", Vector3.UP, 0.4, 0.4, 0.2 if fx > 0.0 else 0.0)
		result.parts[fi]["idle"] = 0.8
	result.lights = [Vector3(0.0, HUB_Y, -3.4), Vector3(0.0, HUB_Y, 3.4), Vector3(-8.2, 2.2, 2.6)]
	var _unused: ModelStyle = style
	return ContentUtil.finish(result, kit)


# The boarding deck with its steps, booth, lamps, flags and bunting.
static func _ground(kit: MeshKit) -> void:
	var blue: Color = GentleUtil.gl("royal")
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)), Vector3(9.8, 0.15, 3.8), blue)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.0)), Vector3(9.5, 0.02, 3.5), GentleUtil.gl("warm"))
	# A paved strip down the middle and a gold edge.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.325, 0.0)), Vector3(9.4, 0.01, 1.2), GentleUtil.gl("queue"))
	for i: int in 19:
		var x: float = -9.0 + 1.0 * float(i)
		var col: Color = GentleUtil.gl("yellow") if i % 2 == 0 else GentleUtil.gl("mint")
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.325, 3.2)), Vector3(0.4, 0.01, 0.12), col)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.325, -3.2)), Vector3(0.4, 0.01, 0.12), col)
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 4.0, 1.6, 2, 0.15, 0.2, GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	GentleUtil.railing(kit, Vector3(-9.4, 0.3, 3.6), Vector3(-1.9, 0.3, 3.6), 0.8, GentleUtil.mt("gold"), GentleUtil.gl("white"), 1.0)
	GentleUtil.railing(kit, Vector3(1.9, 0.3, 3.6), Vector3(9.4, 0.3, 3.6), 0.8, GentleUtil.mt("gold"), GentleUtil.gl("white"), 1.0)
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, 0.0), Vector3(-7.6, 0.3, 2.2)), GentleUtil.gl("yellow"), GentleUtil.gl("royal"), GentleUtil.gl("royal"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	var tops: Array[Vector3] = []
	for x2: float in [-3.4, 3.4]:
		tops.append(GentleUtil.lamp(kit, Vector3(x2, 0.3, 3.5), 1.7, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	tops.append(GentleUtil.lamp(kit, Vector3(9.2, 0.3, 3.5), 1.7, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	tops.append(GentleUtil.lamp(kit, Vector3(-9.2, 0.3, 3.5), 1.7, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	var bun: Array[Color] = [GentleUtil.c("red"), GentleUtil.c("yellow"), GentleUtil.c("mint"), GentleUtil.c("sky"), GentleUtil.c("magenta")]
	GentleUtil.bunting(kit, tops[3], tops[0], 14, 0.5, 0.3, bun)
	GentleUtil.bunting(kit, tops[0], tops[1], 8, 0.35, 0.28, bun)
	GentleUtil.bunting(kit, tops[1], tops[2], 14, 0.5, 0.3, bun)
	GentleUtil.flag_pole(kit, Vector3(9.0, 0.3, -3.2), 3.0, Vector3(-1.0, 0.0, 0.0), GentleUtil.c("yellow"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(-9.0, 0.3, -3.2), 3.0, Vector3(1.0, 0.0, 0.0), GentleUtil.c("magenta"), GentleUtil.mt("gold"))
	# Flower boxes along the back.
	for i2: int in 6:
		var fx: float = -7.5 + 3.0 * float(i2)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(fx, 0.55, -3.4)), Vector3(1.0, 0.25, 0.3), GentleUtil.gl("coral"))
		for k: int in 5:
			var bc: String = ["pink", "yellow", "white", "magenta", "yellow"][k]
			kit.sphere(Vector3(fx - 0.8 + 0.4 * float(k), 0.95, -3.4), 0.17, GentleUtil.c(bc), 5, 3, true)
			kit.sphere(Vector3(fx - 0.8 + 0.4 * float(k), 0.8, -3.4), 0.2, GentleUtil.c("leaf2"), 5, 3, true)


# A grand gate in front of the stairs: two gold pillars, an arch of bulbs, a sign.
static func _gate(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	for sx: float in [-2.2, 2.2]:
		kit.cylinder(Vector3(sx, 0.3, 3.6), Vector3(sx, 3.4, 3.6), 0.3, 0.26, 8, GentleUtil.gl("royal"), true, true)
		kit.sphere(Vector3(sx, 3.6, 3.6), 0.4, gold, 8, 4, true)
		kit.cylinder(Vector3(sx, 0.3, 3.6), Vector3(sx, 0.7, 3.6), 0.45, 0.45, 8, GentleUtil.gl("warm"), true, true)
		GentleUtil.bulb(kit, Vector3(sx, 4.1, 3.6), 0.18, GentleUtil.gw("yellow"))
	GentleUtil.arc_xy(kit, Vector3(0.0, 3.1, 3.6), 2.2, 0.0, 180.0, 14, 0.14, gold)
	for k: int in 11:
		var a: float = PI * (float(k) + 0.5) / 11.0
		GentleUtil.bulb(kit, Vector3(cos(a) * 2.2, 3.1 + sin(a) * 2.2, 3.75), 0.1, GentleUtil.gw(RAINBOW[k % 12]))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.2, 3.6)), Vector3(1.3, 0.35, 0.08), GentleUtil.gl("royal"))
	GentleUtil.star(kit, Vector3(0.0, 4.2, 3.7), Vector3(0.0, 0.0, 1.0), 0.32, 0.06, GentleUtil.gw("yellow"))
	for q: int in 3:
		GentleUtil.star(kit, Vector3(-0.8 + 0.8 * float(q), 4.2, 3.7), Vector3(0.0, 0.0, 1.0), 0.18, 0.05, GentleUtil.gw("white"))


# The A frames and the axle.
static func _frame(kit: MeshKit) -> void:
	for z: float in [-3.0, 3.0]:
		for x: float in [-4.9, 4.9]:
			kit.cylinder(Vector3(x, 0.3, z), Vector3(0.0, HUB_Y, z), 0.4, 0.28, 8, GentleUtil.gl("royal"), true, true)
			GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.65, z)), Vector3(0.7, 0.35, 0.7), GentleUtil.gl("warm"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.4, z)), Vector3(3.0, 0.14, 0.14), GentleUtil.gl("white"))
		GentleUtil.rod(kit, Vector3(-3.0, 3.4, z), Vector3(0.0, 6.2, z), 0.1, GentleUtil.gl("white"), 5)
		GentleUtil.rod(kit, Vector3(3.0, 3.4, z), Vector3(0.0, 6.2, z), 0.1, GentleUtil.gl("white"), 5)
		kit.sphere(Vector3(0.0, HUB_Y, z), 0.55, GentleUtil.mt("gold"), 10, 6, true)
	GentleUtil.rod(kit, Vector3(0.0, HUB_Y, -3.3), Vector3(0.0, HUB_Y, 3.3), 0.4, GentleUtil.mt("gold"), 8)
	# Cross struts between the two frames.
	for x3: float in [-4.9, 4.9]:
		GentleUtil.rod(kit, Vector3(x3, 0.8, -3.0), Vector3(x3, 0.8, 3.0), 0.12, GentleUtil.mt("gold"), 4)
	GentleUtil.rod(kit, Vector3(0.0, 6.2, -3.0), Vector3(0.0, 6.2, 3.0), 0.12, GentleUtil.mt("gold"), 4)


# The turning wheel: two rims, spokes, bulbs and the star hub.
static func _wheel(kit: MeshKit) -> void:
	var rim_basis: Basis = ContentUtil.face_south()
	for z: float in [-RIM_Z, RIM_Z]:
		GentleUtil.torus(kit, Transform3D(rim_basis, Vector3(0.0, 0.0, z)), R, 0.17, 48, 6, GentleUtil.gl("white"))
		GentleUtil.torus(kit, Transform3D(rim_basis, Vector3(0.0, 0.0, z)), R - 0.45, 0.1, 48, 5, GentleUtil.gl("royal"))
		GentleUtil.torus(kit, Transform3D(rim_basis, Vector3(0.0, 0.0, z)), R * 0.5, 0.1, 32, 5, GentleUtil.gl("royal"))
		for i: int in 12:
			var a: float = TAU * float(i) / 12.0
			var d: Vector3 = Vector3(cos(a), sin(a), 0.0)
			GentleUtil.rod(kit, d * 0.8 + Vector3(0.0, 0.0, z), d * (R - 0.1) + Vector3(0.0, 0.0, z), 0.09, GentleUtil.gl("white"), 4)
			for sb: int in 4:
				var rr: float = 2.0 + 1.35 * float(sb)
				GentleUtil.bulb(kit, d * rr + Vector3(0.0, 0.0, z * 1.1), 0.1, GentleUtil.gw(RAINBOW[(i + sb) % 12]))
			# A second spoke, offset, so the wheel looks woven.
			var b: float = a + TAU / 24.0
			var e: Vector3 = Vector3(cos(b), sin(b), 0.0)
			GentleUtil.rod(kit, e * (R * 0.5) + Vector3(0.0, 0.0, z), e * (R - 0.1) + Vector3(0.0, 0.0, z), 0.05, GentleUtil.mt("gold"), 4)
		for j: int in 48:
			var c: float = TAU * (float(j) + 0.5) / 48.0
			var col: Color = GentleUtil.gw(RAINBOW[(j / 4) % 12])
			GentleUtil.bulb(kit, Vector3(cos(c) * (R + 0.3), sin(c) * (R + 0.3), z * 1.12), 0.1, col)
	for i2: int in 12:
		var a2: float = TAU * float(i2) / 12.0
		var d2: Vector3 = Vector3(cos(a2), sin(a2), 0.0)
		GentleUtil.rod(kit, d2 * R + Vector3(0.0, 0.0, -RIM_Z), d2 * R + Vector3(0.0, 0.0, RIM_Z), 0.1, GentleUtil.mt("gold"), 5)
	# The star hub on both sides.
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(0.0, 0.0, s * 3.1), Vector3(0.0, 0.0, s * 3.3), 1.5, 1.5, 16, GentleUtil.gl("royal"), true, false)
		kit.cylinder(Vector3(0.0, 0.0, s * 3.3), Vector3(0.0, 0.0, s * 3.4), 1.25, 1.25, 16, GentleUtil.mt("gold"), true, false)
		GentleUtil.star(kit, Vector3(0.0, 0.0, s * 3.4), Vector3(0.0, 0.0, s), 3.6, 0.22, GentleUtil.gw("yellow"))
		GentleUtil.star(kit, Vector3(0.0, 0.0, s * 3.5), Vector3(0.0, 0.0, s), 3.1, 0.2, GentleUtil.gw("orange"), Vector3(0.8, 0.6, 0.0))
		kit.cylinder(Vector3(0.0, 0.0, s * 3.5), Vector3(0.0, 0.0, s * 3.62), 1.0, 1.0, 14, GentleUtil.gw("red"), true, false)
	kit.cylinder(Vector3(0.0, 0.0, -3.1), Vector3(0.0, 0.0, 3.1), 1.0, 1.0, 14, GentleUtil.gl("royal"), false, true)
	for k: int in 12:
		var ak: float = TAU * float(k) / 12.0
		GentleUtil.bulb(kit, Vector3(cos(ak) * 1.4, sin(ak) * 1.4, 3.42), 0.08, GentleUtil.gw("white"))
		GentleUtil.bulb(kit, Vector3(cos(ak) * 1.4, sin(ak) * 1.4, -3.42), 0.08, GentleUtil.gw("white"))


# One cabin. The pivot is at the top of the hanger. Riders sit about 1.7 below.
static func _cabin(kit: MeshKit, tone_key: String) -> void:
	var body: Color = GentleUtil.gl(tone_key)
	var white: Color = GentleUtil.gl("white")
	GentleUtil.rod(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.45, 0.0), 0.07, GentleUtil.mt("gold"), 4)
	GentleUtil.dome(kit, Vector3(0.0, -0.6, 0.0), 1.25, 0.6, 10, 4, GentleUtil.gw(tone_key))
	GentleUtil.star(kit, Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.0, 1.0), 0.3, 0.06, GentleUtil.gw("yellow"))
	for lb: int in 4:
		var la: float = TAU * float(lb) / 4.0 + 0.8
		GentleUtil.bulb(kit, Vector3(cos(la) * 1.2, -0.7, sin(la) * 1.2), 0.1, GentleUtil.gw("white"))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.6, 0.0)), 1.25, 0.07, 10, 4, GentleUtil.mt("gold"))
	GentleUtil.bulb(kit, Vector3(0.0, -0.08, 0.0), 0.12, GentleUtil.gw("yellow"))
	for sx: float in [-0.95, 0.95]:
		for sz: float in [-0.95, 0.95]:
			GentleUtil.rod(kit, Vector3(sx, -1.35, sz), Vector3(sx, -0.62, sz), 0.05, white, 4)
	# A rail of glass on the two long sides, open ends so riders show.
	for sz2: float in [-0.95, 0.95]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.1, sz2)), Vector3(0.95, 0.2, 0.02), GentleUtil.gs("sky"))
		GentleUtil.rod(kit, Vector3(-0.95, -0.9, sz2), Vector3(0.95, -0.9, sz2), 0.04, white, 4)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.62, 0.0)), Vector3(0.98, 0.3, 0.98), body)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.95, 0.0)), Vector3(1.0, 0.08, 1.0), GentleUtil.mt("gold"))
