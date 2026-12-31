# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Busy Bees, 3 by 3 tiles. Six fat striped bees, two riders each, hang from
## six arms and circle a golden straw hive that wears a cap of dripping honey.
## Every bee bobs on its own beat, tiny bees circle the top, a honey drop falls.
## Honey yellow, ink navy and sunflower gold on a comb pattern floor. 12 seats.

const U: GDScript = preload("res://src/models/rides/new_util_a.gd")
const ORBIT_R: float = 3.85
const BEES: int = 6
## Hub ring radius, where each arm hinges, and how far an arm swings (radians).
const HUB_R: float = 2.3
const ARM_SWING: float = 0.55
## The hive is drawn this much taller than its outline table says.
const HIVE_UP: float = 1.15
## How far a bee flies up and down, and the pole it slides on.
const FLY: float = 0.8
const HUB_Y: float = 4.3
const BEE_Y: float = 2.0
## Hive outline: radius by height, for the drips and the coils.
const HIVE_Y: Array[float] = [0.45, 0.75, 1.3, 1.85, 2.4, 2.95, 3.5, 4.0, 4.5]
const HIVE_R: Array[float] = [1.9, 1.95, 2.0, 1.95, 1.8, 1.55, 1.2, 0.75, 0.2]


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_base(base)
	var hive_start: int = base.size()
	_hive(base)
	base.transform_from(hive_start, Transform3D(Basis.from_scale(Vector3(1.0, HIVE_UP, 1.0)), Vector3.ZERO))
	U.paint_all(base, params, _paint())
	# The rotor: a hub ring on the hive, six arms and six struts.
	var rotor: MeshKit = MeshKit.new()
	_rotor(rotor)
	U.paint_all(rotor, params, _paint())
	var rotor_i: int = ContentUtil.add_part(result, rotor, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3.UP, 0.8, 0.0, 0.0)
	var accents: Array[String] = ["teal", "coral", "violet", "mint", "pink", "sky"]
	for i: int in BEES:
		var a: float = TAU * float(i) / float(BEES)
		var bk: MeshKit = MeshKit.new()
		_bee(bk, GentleUtil.gl(accents[i]))
		U.paint_all(bk, params, _paint())
		var pivot: Transform3D = Transform3D(GentleUtil.yaw_to(GentleUtil.tangent(a)), Vector3(cos(a) * ORBIT_R, BEE_Y - HUB_Y, sin(a) * ORBIT_R))
		# The arm hinges at the hub and swings up and down; the bee, kept level,
		# rises and falls with its tip.
		var arm: MeshKit = MeshKit.new()
		var arm_len: float = ORBIT_R - HUB_R
		GentleUtil.rod(arm, Vector3.ZERO, Vector3(arm_len * 0.55, 0.0, 0.0), 0.15, GentleUtil.gl("yellow"), 5)
		GentleUtil.rod(arm, Vector3(arm_len * 0.55, 0.0, 0.0), Vector3(arm_len, 0.0, 0.0), 0.15, GentleUtil.gl("navy"), 5)
		arm.sphere(Vector3.ZERO, 0.2, GentleUtil.mt("gold"), 6, 3, true)
		arm.sphere(Vector3(arm_len, 0.0, 0.0), 0.17, GentleUtil.gw("yellow"), 6, 3, true)
		U.paint_all(arm, params, _paint())
		ContentUtil.add_part(result, arm, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * HUB_R, 0.0, sin(a) * HUB_R)), rotor_i, "swing", Vector3(0.0, 0.0, 1.0), 0.5, ARM_SWING, float(i) / float(BEES))
		var bi: int = ContentUtil.add_part(result, bk, pivot, rotor_i, "bob", Vector3.UP, 0.5, FLY, float(i) / float(BEES))
		ContentUtil.add_seat(result, bi, Transform3D(Basis.IDENTITY, Vector3(-0.43, 0.9, -0.06)))
		ContentUtil.add_seat(result, bi, Transform3D(Basis.IDENTITY, Vector3(0.43, 0.9, -0.06)))
	# Two tiny bees circle the top of the hive the other way.
	var mini: MeshKit = MeshKit.new()
	for k: int in 2:
		var ma: float = PI * float(k)
		_mini_bee(mini, Vector3(cos(ma) * 0.95, 0.0, sin(ma) * 0.95), GentleUtil.tangent(ma))
	U.idle(result, ContentUtil.add_part(result, mini, Transform3D(Basis.IDENTITY, Vector3(0.0, 6.0, 0.0)), -1, "spin", Vector3.UP, -1.5, 0.0, 0.0), 0.6)
	result.lights = [Vector3(0.0, 1.0, 2.1), Vector3(0.0, 4.4, 0.0), Vector3(0.0, 6.3, 0.0), Vector3(-1.4, 1.9, 5.7)]
	return ContentUtil.finish(result, base)


## Honey outline radius at height y.
static func _hive_r(y: float) -> float:
	for i: int in HIVE_Y.size() - 1:
		if y <= HIVE_Y[i + 1]:
			return lerpf(HIVE_R[i], HIVE_R[i + 1], clampf((y - HIVE_Y[i]) / (HIVE_Y[i + 1] - HIVE_Y[i]), 0.0, 1.0))
	return HIVE_R[HIVE_R.size() - 1]


static func _base(kit: MeshKit) -> void:
	_terraces(kit)
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 5.9, 1.3, 2, 0.18, 0.3, GentleUtil.gl("yellow"), GentleUtil.gl("navy"))
	GentleUtil.ring_railing(kit, Vector3(0.0, 0.36, 0.0), 5.0, 0.55, 28, PI * 0.5 - 0.3, PI * 0.5 + 0.3, GentleUtil.gl("navy"), GentleUtil.gl("yellow"))
	# Honeycomb tiles under the bees' path and in the middle.
	var hex_a: Array[String] = ["yellow", "orange", "gold"]
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0 + 0.5236
		_hex(kit, Vector3(cos(a) * ORBIT_R, 0.36, sin(a) * ORBIT_R), 0.95, GentleUtil.gl(hex_a[i % 3]))
		var a2: float = a + 0.5236
		_hex(kit, Vector3(cos(a2) * 4.75, 0.36, sin(a2) * 4.75), 0.5, GentleUtil.gl(hex_a[(i + 1) % 3]))
	# Lamps with bunting, a booth, flags.
	var tops: Array[Vector3] = []
	for sx: float in [-1.7, 1.7]:
		tops.append(GentleUtil.lamp(kit, Vector3(sx, 0.0, 5.75), 1.5, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	GentleUtil.bunting(kit, tops[0] + Vector3(0.0, -0.1, 0.0), tops[1] + Vector3(0.0, -0.1, 0.0), 8, 0.35, 0.28, [GentleUtil.c("yellow"), GentleUtil.c("navy"), GentleUtil.c("orange"), GentleUtil.c("white")])
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, -0.25), Vector3(4.5, 0.0, 4.3)), GentleUtil.gl("yellow"), GentleUtil.gl("navy"), GentleUtil.gl("orange"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	# Sunflowers round the rim, and a ladybug on one of them.
	for i: int in 9:
		var a3: float = TAU * (float(i) + 0.5) / 9.0
		if absf(wrapf(a3 - PI * 0.5, -PI, PI)) < 0.45:
			continue
		var h: float = 1.0 + 0.25 * float(i % 3)
		U.sunflower(kit, Vector3(cos(a3) * 5.3, 0.36, sin(a3) * 5.3), h, 0.38, GentleUtil.gl("yellow"), GentleUtil.gl("wood_dark"), GentleUtil.gl("leaf"), 0.5)
		if i == 4:
			var lp: Vector3 = Vector3(cos(a3) * 5.3, 0.36 + h + 0.2, sin(a3) * 5.3 + 0.28)
			kit.sphere(lp, 0.1, GentleUtil.gl("red"), 6, 3, true)
	# A snail by the steps.
	var sp: Vector3 = Vector3(-2.7, 0.0, 5.4)
	kit.sphere(sp + Vector3(0.0, 0.14, 0.0), 0.16, GentleUtil.gl("orange"), 6, 3, true, Vector3(1.0, 1.0, 0.8))
	kit.capsule(sp + Vector3(-0.1, 0.06, 0.0), sp + Vector3(0.28, 0.06, 0.0), 0.06, GentleUtil.gl("blush"), 5, 2)
	U.eye(kit, sp + Vector3(0.36, 0.2, 0.04), 0.035, Vector3(1.0, 0.0, 0.0), GentleUtil.gl("white"), GentleUtil.gl("navy"))


static func _hex(kit: MeshKit, p: Vector3, r: float, col: Color) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		out.append(Vector2(cos(a), sin(a)) * r)
	kit.extrude(out, 0.0, 0.03, col, Transform3D(Basis.IDENTITY, p))


static func _hive(kit: MeshKit) -> void:
	# A straw skep: seven fat rings, each a little narrower than the one below,
	# honey yellow and darker gold in turns, with a rounded top.
	var ys: Array[float] = [0.75, 1.3, 1.85, 2.4, 2.95, 3.5, 4.0]
	var rs: Array[float] = [1.95, 2.0, 1.95, 1.8, 1.55, 1.2, 0.75]
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.4), Vector2(1.9, 0.4), Vector2(1.9, 0.6)]), 14, GentleUtil.gl("gold"), false)
	for k: int in 7:
		var col: Color = GentleUtil.gl("yellow") if k % 2 == 0 else GentleUtil.gl("gold")
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, ys[k], 0.0)), rs[k] - 0.05, 0.38, 16, 6, col)
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(rs[k] * 0.92, ys[k] - 0.3), Vector2(rs[k] * 0.92, ys[k] + 0.3)]), 14, col, false)
	kit.sphere(Vector3(0.0, 4.4, 0.0), 0.7, GentleUtil.gl("gold"), 12, 6, true, Vector3(1.0, 0.8, 1.0))
	# Honey dripping over two rings, each drip ending in a fat drop.
	for ang: float in [1.9, 1.1]:
		var dd: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var q0: Vector3 = dd * 1.78 + Vector3(0.0, 3.1, 0.0)
		var q1: Vector3 = dd * 2.12 + Vector3(0.0, 2.35, 0.0)
		var q2: Vector3 = dd * 2.2 + Vector3(0.0, 1.6, 0.0)
		kit.capsule(q0, q1, 0.16, GentleUtil.gl("orange"), 6, 2)
		kit.capsule(q1, q2, 0.16, GentleUtil.gl("orange"), 6, 2)
		kit.sphere(q2, 0.23, GentleUtil.gl("orange"), 6, 3, true, Vector3(1.0, 1.3, 1.0))
	# A round door low in the front, lit, with a dark rim and a step.
	kit.cylinder(Vector3(0.0, 1.0, 1.85), Vector3(0.0, 1.0, 2.4), 0.62, 0.62, 12, GentleUtil.gl("navy"), true, false)
	kit.cylinder(Vector3(0.0, 1.0, 2.38), Vector3(0.0, 1.0, 2.44), 0.48, 0.48, 12, GentleUtil.gw("yellow"), true, false)
	kit.cylinder(Vector3(0.0, 1.0, 2.43), Vector3(0.0, 1.0, 2.47), 0.26, 0.26, 10, GentleUtil.gw("white"), true, false)
	kit.block(Vector3(-0.65, 0.4, 2.0), Vector3(0.65, 0.58, 2.7), GentleUtil.gl("wood"), 0.0)
	# Pole and star on top.
	GentleUtil.rod(kit, Vector3(0.0, 4.9, 0.0), Vector3(0.0, 5.4, 0.0), 0.07, GentleUtil.mt("gold"), 5)
	GentleUtil.star(kit, Vector3(0.0, 5.7, -0.05), Vector3(0.0, 0.0, 1.0), 0.6, 0.1, GentleUtil.gw("yellow"))
	GentleUtil.star(kit, Vector3(-0.05, 5.7, 0.0), Vector3(1.0, 0.0, 0.0), 0.6, 0.1, GentleUtil.gw("yellow"))
	# Tiny flowers by the door.
	for s: float in [-1.0, 1.0]:
		U.sunflower(kit, Vector3(s * 1.1, 0.4, 2.55), 0.6, 0.2, GentleUtil.gl("yellow"), GentleUtil.gl("wood_dark"), GentleUtil.gl("leaf"), 0.5)


static func _rotor(kit: MeshKit) -> void:
	GentleUtil.torus(kit, Transform3D.IDENTITY, HUB_R, 0.2, 14, 4, GentleUtil.mt("gold"))
	for i: int in BEES:
		var a: float = TAU * float(i) / float(BEES)
		kit.sphere(Vector3(cos(a), 0.0, sin(a)) * HUB_R, 0.24, GentleUtil.mt("gold"), 6, 3, true)


## A fat bee facing local -Z, centered on its body. Riders sit on its back.
static func _bee(kit: MeshKit, accent: Color) -> void:
	var start: int = kit.size()
	var yel: Color = GentleUtil.gl("yellow")
	var ink: Color = GentleUtil.gl("navy")
	var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	for b: int in 5:
		var prof: PackedVector2Array = PackedVector2Array()
		for j: int in 3:
			var t: float = -1.0 + 2.0 * (float(b) + float(j) * 0.5) / 5.0
			prof.append(Vector2(0.7 * sqrt(maxf(1.0 - t * t, 0.0)), 0.95 * t))
		kit.lathe(xf, prof, 8, yel if b % 2 == 0 else ink, true, 0.0, PackedColorArray(), 89.0)
	# The head with a face.
	kit.sphere(Vector3(0.0, 0.08, -1.15), 0.4, ink, 8, 4, true, Vector3(1.05, 0.95, 0.9))
	for s: float in [-1.0, 1.0]:
		U.eye(kit, Vector3(s * 0.2, 0.2, -1.42), 0.14, Vector3(0.0, 0.0, -1.0), GentleUtil.gl("white"), ink)
		kit.sphere(Vector3(s * 0.31, -0.02, -1.45), 0.06, GentleUtil.gl("blush"), 4, 2, true)
		GentleUtil.rod(kit, Vector3(s * 0.15, 0.4, -1.3), Vector3(s * 0.34, 0.85, -1.5), 0.035, ink, 3)
		kit.sphere(Vector3(s * 0.34, 0.88, -1.5), 0.075, GentleUtil.mt("gold"), 5, 2, true)
	var prev: Vector3 = Vector3.ZERO
	for i: int in 5:
		var x: float = -0.16 + 0.32 * float(i) / 4.0
		var p: Vector3 = Vector3(x, -0.06 - 0.07 * (1.0 - pow(x / 0.16, 2.0)), -1.5 + x * x * 1.5)
		if i > 0:
			GentleUtil.rod(kit, prev, p, 0.022, GentleUtil.gl("white"), 3)
		prev = p
	# A scarf in the rider color, and a stinger.
	kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -0.9)), 0.56, 0.07, accent, 8, 4)
	kit.cylinder(Vector3(0.0, -0.03, 0.88), Vector3(0.0, -0.1, 1.25), 0.1, 0.0, 5, ink, false, false)
	# Wings, light and glossy, swept back.
	for s2: float in [-1.0, 1.0]:
		var yaw: float = -0.55 if s2 > 0.0 else PI + 0.55
		U.leaf(kit, Vector3(s2 * 0.55, 0.45, 0.15), yaw, 1.2, 0.65, 0.3, GentleUtil.gl("white"), GentleUtil.gl("white"))
	# A short stem from the bee's back up to the arm tip.
	GentleUtil.rod(kit, Vector3(0.0, 0.5, 0.1), Vector3(0.0, (HUB_Y - BEE_Y) / 1.3, 0.1), 0.07, GentleUtil.mt("gold"), 4)
	# Two cushions for the riders.
	kit.block(Vector3(-0.6, 0.5, -0.32), Vector3(-0.08, 0.57, 0.3), accent, 0.0)
	kit.block(Vector3(0.08, 0.5, -0.32), Vector3(0.6, 0.57, 0.3), accent, 0.0)
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(1.3, 1.3, 1.3)), Vector3.ZERO))


static func _mini_bee(kit: MeshKit, p: Vector3, dir: Vector3) -> void:
	var b: Basis = GentleUtil.yaw_to(dir)
	var xf: Transform3D = Transform3D(b, p)
	kit.sphere(xf * Vector3(0.0, 0.0, 0.0), 0.2, GentleUtil.gl("yellow"), 6, 3, true, Vector3(0.9, 0.9, 1.3))
	kit.sphere(xf * Vector3(0.0, 0.0, 0.12), 0.18, GentleUtil.gl("navy"), 5, 2, true, Vector3(0.95, 0.95, 0.5))
	kit.sphere(xf * Vector3(0.0, 0.02, -0.3), 0.12, GentleUtil.gl("navy"), 5, 2, true)
	for s: float in [-1.0, 1.0]:
		kit.tri_flat(xf * Vector3(s * 0.08, 0.17, 0.0), xf * Vector3(s * 0.5, 0.33, 0.05), xf * Vector3(s * 0.3, 0.2, 0.25), GentleUtil.gl("silver"), Vector3.UP)
		kit.tri_flat(xf * Vector3(s * 0.08, 0.17, 0.0), xf * Vector3(s * 0.5, 0.33, 0.05), xf * Vector3(s * 0.3, 0.2, 0.25), GentleUtil.gl("silver"), Vector3.DOWN)


## The four colors the player can change: bees, stripes, honey, trim.
static func _paint() -> Array[Color]:
	return [GentleUtil.gl("yellow"), GentleUtil.gl("navy"), GentleUtil.gl("orange"), GentleUtil.mt("gold")]


## A meadow knoll shaped like a honeycomb: three hexagon steps, green below, gold above.
static func _terraces(kit: MeshKit) -> void:
	var specs: Array = [[5.95, 0.0, 0.16, "grass"], [5.6, 0.16, 0.3, "navy"], [5.45, 0.3, 0.36, "leaf2"]]
	for s: Array in specs:
		var out: PackedVector2Array = PackedVector2Array()
		for i: int in 6:
			var a: float = TAU * float(i) / 6.0 + 0.5236
			out.append(Vector2(cos(a), sin(a)) * float(s[0]))
		kit.extrude(out, float(s[1]), float(s[2]), GentleUtil.gl(str(s[3])), Transform3D.IDENTITY)
	var cols: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("orange")]
	for i2: int in 6:
		var a2: float = TAU * (float(i2) + 0.5) / 6.0 + 0.5236
		var a3: float = a2 + 0.5236 * 2.0
		GentleUtil.bulbs_line(kit, Vector3(cos(a2) * 5.6, 0.31, sin(a2) * 5.6), Vector3(cos(a3) * 5.6, 0.31, sin(a3) * 5.6), 7, 0.07, cols)
	for i3: int in 6:
		U.tuft(kit, Vector3(cos(float(i3) + 0.3) * 5.8, 0.15, sin(float(i3) + 0.3) * 5.8), 0.7, GentleUtil.gl("leaf2"), GentleUtil.gl("leaf"))
