# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Windmill Wheel, 4 by 3 tiles. An old white tower mill with a brick foot, a
## gallery and a red domed cap that creaks round a little in the wind. Four long
## striped sails turn on the cap's brass hub. Each sail ends in a pin that
## carries a gondola, and every gondola turns the other way so it stays level.
## A water wheel turns at the side, a stork sits on the cap, and tulips in
## brick beds and a boarding dock lie below.
## Colors: red, teal, sun and magenta sails on cream, with brick and green.
## Seat order: gondola 1 (at the dock) then clockwise, five seats each.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_b.gd")

const TOWER_Z: float = -1.6
const CAP_Y: float = 9.6
const HUB_Y: float = 11.0
const HUB_Z: float = 2.2
const SAIL_R: float = 7.3
const PIN_Z: float = 1.6
const SAIL_COLORS: Array[String] = [U.RED, U.TEAL, U.SUN, U.MAGENTA]
const BRICK: String = "#C25A3C"
const CREAM: String = "#FFF1D6"
const GRASS: String = "#66CC70"


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var lights: Array[Vector3] = []
	var base: MeshKit = MeshKit.new()
	_ground(base, lights)
	_tower(base, lights)
	# The cap swings a little to and fro.
	var cap: MeshKit = MeshKit.new()
	_cap(cap)
	var cap_i: int = ContentUtil.add_part(result, cap, Transform3D(Basis.IDENTITY, Vector3(0.0, CAP_Y, TOWER_Z)), -1, "swing", Vector3.UP, 0.1, 0.1, 0.0)
	var wheel: MeshKit = MeshKit.new()
	_wheel(wheel)
	var wheel_i: int = ContentUtil.add_part(result, wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y - CAP_Y, HUB_Z - TOWER_Z)), cap_i, "spin", Vector3(0.0, 0.0, 1.0), 0.3, 0.0, 0.0)
	for k: int in 4:
		var phi: float = -PI * 0.5 + PI * 0.5 * float(k)
		var gk: MeshKit = MeshKit.new()
		_gondola(gk, k)
		var piv: Transform3D = Transform3D(Basis.IDENTITY, Vector3(cos(phi) * SAIL_R, sin(phi) * SAIL_R, PIN_Z))
		var part: int = ContentUtil.add_part(result, gk, piv, wheel_i, "spin", Vector3(0.0, 0.0, 1.0), -0.3, 0.0, 0.0)
		for s: int in 5:
			ContentUtil.add_seat(result, part, _seat_xf(s))
	# The water wheel at the side of the mill.
	var ww: MeshKit = MeshKit.new()
	_water_wheel(ww)
	ContentUtil.add_part(result, ww, Transform3D(Basis.IDENTITY, Vector3(3.5, 1.9, TOWER_Z + 0.2)), -1, "spin", Vector3(1.0, 0.0, 0.0), 0.5, 0.0, 0.0)
	# A pennant on the cap tail.
	var flag: MeshKit = MeshKit.new()
	U.pennant(flag, Vector3.ZERO, Vector3(0.0, 0.0, -1.0), 1.4, U.matte(U.SUN))
	U.pennant(flag, Vector3(0.0, -0.3, 0.0), Vector3(0.0, 0.0, -1.0), 1.0, U.matte(U.RED))
	ContentUtil.add_part(result, flag, Transform3D(Basis.IDENTITY, Vector3(0.0, CAP_Y + 3.6, TOWER_Z - 0.3)), -1, "swing", Vector3.UP, 0.5, 0.35, 0.0)
	lights.append(Vector3(0.0, HUB_Y, HUB_Z))
	result.lights = N.four(lights)
	N.paint(base, _slots())
	N.idle_all(result, 0.5)
	return ContentUtil.finish(result, base)


static func _slots() -> Array[Color]:
	return [U.gloss(U.RED), U.matte(CREAM), U.metal(U.GOLD), U.matte(GRASS)]


static func _seat_xf(s: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3((float(s) - 2.0) * 0.52, -1.78, -0.3) * 1.25)


# The meadow slab with a picket edge, tulip beds, a dock, a stream and a bike.
static func _ground(kit: MeshKit, lights: Array[Vector3]) -> void:
	kit.block(Vector3(-7.8, 0.0, -5.8), Vector3(7.8, 0.3, 5.8), U.matte(GRASS), 0.06, 1)
	var checks: Array[Color] = [U.matte("#76D67E"), U.matte("#66CC70")]
	for i: int in 8:
		kit.block(Vector3(-7.4 + 1.85 * float(i), 0.3, -5.4), Vector3(-7.4 + 1.85 * float(i) + 1.85, 0.31, 5.4), checks[i % 2], 0.0)
	# Picket fence along the back and sides.
	for i2: int in 20:
		var x: float = -7.6 + 0.8 * float(i2)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.65, -5.6)), Vector3(0.07, 0.35, 0.05), U.matte(U.WHITE), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, -5.6)), Vector3(7.7, 0.04, 0.04), U.matte(U.WHITE), 0.0)
	for sx: float in [-1.0, 1.0]:
		for i3: int in 12:
			var z: float = -5.2 + 0.85 * float(i3)
			kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 7.6, 0.65, z)), Vector3(0.05, 0.35, 0.07), U.matte(U.WHITE), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 7.6, 0.8, 0.0)), Vector3(0.04, 0.04, 5.6), U.matte(U.WHITE), 0.0)
	# Tulip beds: brick rims, dark soil and three rows of flowers.
	var tulip_cols: Array[String] = [U.RED, U.SUN, U.MAGENTA, U.PINK, U.ORANGE, U.CORAL]
	for sx2: float in [-1.0, 1.0]:
		var cx: float = sx2 * 5.4
		kit.block(Vector3(cx - 2.2, 0.3, 1.5), Vector3(cx + 2.2, 0.65, 5.0), U.matte(BRICK), 0.05, 1)
		kit.block(Vector3(cx - 2.0, 0.64, 1.7), Vector3(cx + 2.0, 0.7, 4.8), U.matte("#6B4A33"), 0.0)
		for row: int in 3:
			for q: int in 6:
				var tx: float = cx - 1.7 + 0.68 * float(q)
				var tz: float = 2.1 + 1.15 * float(row)
				var hex: String = tulip_cols[(q + row * 2 + (0 if sx2 < 0.0 else 3)) % 6]
				kit.cylinder(Vector3(tx, 0.7, tz), Vector3(tx, 1.3, tz), 0.05, 0.04, 3, U.matte(U.MINT), false, false)
				kit.sphere(Vector3(tx, 1.4, tz), 0.26, U.gloss(hex), 6, 3, true, Vector3(1.0, 1.4, 1.0))
		# A bench or two for watching.
	# The boarding dock in front of the wheel: planks, rails, steps and lamps.
	kit.block(Vector3(-2.6, 0.3, 2.9), Vector3(2.6, 0.62, 5.6), U.matte("#C58B4A"), 0.04, 1)
	for p: int in 6:
		kit.block(Vector3(-2.55 + 0.85 * float(p), 0.62, 2.95), Vector3(-2.55 + 0.85 * float(p) + 0.4, 0.64, 5.55), U.matte("#A8713A"), 0.0)
	U.railing(kit, Vector3(-2.5, 0.62, 3.0), Vector3(-2.5, 0.62, 5.5), 0.9, U.matte(U.WHITE), U.matte(U.RED), 1.2)
	U.railing(kit, Vector3(2.5, 0.62, 3.0), Vector3(2.5, 0.62, 5.5), 0.9, U.matte(U.WHITE), U.matte(U.RED), 1.2)
	U.stairs(kit, Vector3(0.0, 0.0, 6.2), 0.0, 2.2, 2, 0.16, 0.55, U.matte("#C58B4A"), U.matte("#A8713A"))
	for sx3: float in [-2.5, 2.5]:
		lights.append(N.lantern(kit, Vector3(sx3, 0.62, 5.5), 1.8, U.metal(U.GOLD), U.glow(U.SUN), 0.26))
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	U.bulb_swag(kit, Vector3(-2.5, 2.5, 5.5), Vector3(2.5, 2.5, 5.5), 0.5, 8, 0.08, bulbs)
	# A stream from the water wheel, with a plank bridge.
	kit.block(Vector3(3.4, 0.3, -2.0), Vector3(7.7, 0.34, -0.9), ModelStyle.flow(U.lin("#2BB6D8")), 0.0)
	kit.block(Vector3(5.2, 0.34, -2.1), Vector3(5.9, 0.42, -0.8), U.matte("#C58B4A"), 0.03, 1)
	# A bike with a basket of tulips, leaning on the dock.
	var bp: Vector3 = Vector3(-3.0, 0.3, 3.9)
	for w: float in [-0.5, 0.5]:
		U.torus(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), bp + Vector3(0.0, 0.42, w)), 0.4, 0.035, U.matte(U.NAVY), 10, 3)
	U.tube(kit, bp + Vector3(0.0, 0.42, -0.5), bp + Vector3(0.0, 0.8, -0.1), 0.03, 0.03, U.matte(U.RED), 4, false)
	U.tube(kit, bp + Vector3(0.0, 0.8, -0.1), bp + Vector3(0.0, 0.42, 0.5), 0.03, 0.03, U.matte(U.RED), 4, false)
	U.tube(kit, bp + Vector3(0.0, 0.8, -0.1), bp + Vector3(0.0, 1.0, -0.4), 0.03, 0.03, U.matte(U.RED), 4, false)
	kit.box(Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 0.95, -0.7)), Vector3(0.22, 0.15, 0.18), U.matte("#B07A45"), 0.0)
	kit.sphere(bp + Vector3(0.05, 1.18, -0.7), 0.13, U.matte(U.RED), 5, 2, true)
	kit.sphere(bp + Vector3(-0.1, 1.15, -0.65), 0.13, U.matte(U.SUN), 5, 2, true)
	N.paint(kit, _slots())


# The tower: brick foot, cream body, gallery, door, windows.
static func _tower(kit: MeshKit, lights: Array[Vector3]) -> void:
	var cz: float = TOWER_Z
	var brick: Color = U.matte(BRICK)
	var cream: Color = U.matte(CREAM)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, cz)), PackedVector2Array([Vector2(3.0, 0.0), Vector2(2.9, 1.9)]), 12, brick, false, 0.0, PackedColorArray([brick, U.tone(brick, -0.12)]))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, cz)), PackedVector2Array([Vector2(2.92, 1.9), Vector2(2.7, 4.0), Vector2(2.3, 6.4), Vector2(2.0, 8.7)]), 12, cream, false, 0.0, PackedColorArray([cream, U.tone(cream, -0.05)]))
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, cz)), 2.93, 0.1, U.metal(U.GOLD), 12, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 8.9, cz)), 2.05, 0.1, U.metal(U.GOLD), 12, 4)
	# Gallery: a ring platform with a railing and four brackets.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.4, cz)), PackedVector2Array([Vector2(3.6, 0.0), Vector2(3.6, 0.18), Vector2(2.4, 0.18), Vector2(2.4, 0.0)]), 12, U.matte("#C58B4A"), false)
	U.railing_ring(kit, 4.58, 3.45, 0.85, 12, U.matte(U.WHITE), U.matte(U.RED), PI * 0.5, 0.0)
	# Door with an arch on the front and a lit round window above.
	kit.arch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, cz + 2.95)), 1.4, 2.4, 0.2, 0.2, U.metal(U.GOLD), 8)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, cz + 2.93)), Vector3(0.5, 0.9, 0.05), U.glow(U.ORANGE), 0.0)
	lights.append(Vector3(0.0, 1.4, cz + 3.4))
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.5
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var rad: float = 2.28
		var wx: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3(d.x * rad, 6.3, cz + d.z * rad))
		kit.box(wx, Vector3(0.3, 0.45, 0.06), U.glow(U.SUN), 0.0)
		kit.box(wx * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.02)), Vector3(0.37, 0.52, 0.04), U.matte(U.WHITE), 0.0)
		var low: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3(d.x * 2.78, 3.0, cz + d.z * 2.78))
		kit.box(low, Vector3(0.26, 0.38, 0.06), U.glow(U.SUN), 0.0)
		kit.box(low * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.02)), Vector3(0.33, 0.45, 0.04), U.matte(U.WHITE), 0.0)
	N.paint(kit, _slots())


# The cap: a red domed roof on a gold ring, a bearing, the long axle, a stork.
static func _cap(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.2, -0.1), Vector2(2.2, 0.35)]), 12, U.metal(U.GOLD), true)
	var roof: PackedVector2Array = PackedVector2Array([Vector2(2.25, 0.3), Vector2(2.4, 0.9), Vector2(2.0, 1.6), Vector2(1.2, 2.2), Vector2(0.0, 2.5)])
	kit.lathe(Transform3D.IDENTITY, roof, 12, red, true, 0.0, PackedColorArray([red, U.tone(red, -0.18)]), 70.0)
	kit.sphere(Vector3(0.0, 2.55, 0.0), 0.2, U.metal(U.GOLD), 6, 3, true)
	kit.cylinder(Vector3(0.0, 2.5, 0.0), Vector3(0.0, 3.6, 0.0), 0.04, 0.03, 4, U.metal(U.GOLD), false, false)
	# The axle through the roof to the hub, with two brass collars.
	var hub_rel: float = HUB_Z - TOWER_Z
	kit.cylinder(Vector3(0.0, HUB_Y - CAP_Y, 1.0), Vector3(0.0, HUB_Y - CAP_Y, hub_rel - 0.5), 0.34, 0.34, 8, U.metal(U.GOLD), true, true)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, HUB_Y - CAP_Y, 2.15)), 0.45, 0.08, U.metal(U.WARM), 10, 4)
	# A round lit window in the roof front and a hatch at each side.
	kit.cylinder(Vector3(0.0, 0.85, 2.0), Vector3(0.0, 0.85, 2.18), 0.38, 0.38, 8, U.glow(U.SUN), true, false)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.85, 2.17)), 0.38, 0.06, U.metal(U.GOLD), 8, 3)
	# The stork on its nest at the back of the roof.
	var nest: Vector3 = Vector3(0.0, 1.95, -1.15)
	kit.lathe(Transform3D(Basis(Vector3.RIGHT, -0.4), nest), PackedVector2Array([Vector2(0.65, 0.0), Vector2(0.75, 0.2), Vector2(0.55, 0.28), Vector2(0.0, 0.2)]), 8, U.matte("#8E5A2C"), true)
	var sp: Vector3 = nest + Vector3(0.0, 0.28, 0.0)
	kit.sphere(sp + Vector3(0.0, 0.5, 0.0), 0.28, U.gloss(U.WHITE), 7, 4, true, Vector3(0.8, 1.0, 1.3))
	kit.cylinder(sp + Vector3(0.0, 0.7, 0.2), sp + Vector3(0.0, 1.15, 0.45), 0.06, 0.05, 4, U.gloss(U.WHITE), false, false)
	kit.sphere(sp + Vector3(0.0, 1.2, 0.5), 0.1, U.gloss(U.WHITE), 5, 3, true)
	kit.cylinder(sp + Vector3(0.0, 1.2, 0.58), sp + Vector3(0.0, 1.15, 0.95), 0.03, 0.01, 4, U.matte(U.RED), false, false)
	kit.cylinder(sp + Vector3(0.0, 0.2, 0.0), sp + Vector3(0.0, -0.1, 0.0), 0.02, 0.02, 3, U.matte(U.RED), false, false)
	N.paint(kit, _slots())


# The wheel in its own frame: hub, spinner cone, four sails along +Y rotated.
static func _wheel(kit: MeshKit) -> void:
	var brass: Color = U.metal(U.GOLD)
	kit.cylinder(Vector3(0.0, 0.0, -0.5), Vector3(0.0, 0.0, 0.8), 0.9, 0.85, 10, brass, true, true)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.0)), 0.92, 0.1, U.metal(U.WARM), 10, 4)
	kit.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.8)), PackedVector2Array([Vector2(0.85, 0.0), Vector2(0.6, 0.55), Vector2(0.28, 0.95), Vector2(0.0, 1.15)]), 10, U.gloss(U.RED), true)
	kit.sphere(Vector3(0.0, 0.0, 2.0), 0.12, U.glow(U.SUN), 5, 3, true)
	for k: int in 4:
		var phi: float = -PI * 0.5 + PI * 0.5 * float(k)
		var ak: MeshKit = MeshKit.new()
		_sail(ak, k)
		kit.append_kit(ak, Transform3D(Basis(Vector3.BACK, phi - PI * 0.5), Vector3.ZERO))
	N.paint(kit, _slots())


# One sail along +Y: a spar, rungs, a side rail, a striped canvas and bulbs.
static func _sail(kit: MeshKit, k: int) -> void:
	var wood: Color = U.matte("#C58B4A")
	var wood2: Color = U.matte("#8E5A2C")
	var canvas: Array[Color] = [U.gloss(SAIL_COLORS[k]), U.gloss(U.WHITE)]
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.95, 0.0)), Vector3(0.13, 3.55, 0.11), wood2, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(1.75, 4.0, 0.52)), Vector3(0.04, 2.9, 0.05), wood, 0.0)
	for r: int in 8:
		var y: float = 1.1 + 0.78 * float(r)
		kit.box(Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.9, y, 0.26)), Vector3(0.9, 0.035, 0.04), wood, 0.0)
	# The canvas, four bands across, tilted a little like a real sail.
	var y0: float = 1.1
	var y1: float = 6.55
	for b: int in 4:
		var xa: float = 0.14 + 0.4 * float(b)
		var xb: float = xa + 0.4
		var pa: Vector3 = Vector3(xa, y0, xa * 0.3)
		var pb: Vector3 = Vector3(xb, y0, xb * 0.3)
		var pc: Vector3 = Vector3(xb, y1, xb * 0.3)
		var pd: Vector3 = Vector3(xa, y1, xa * 0.3)
		kit.quad_flat(pa, pb, pc, pd, canvas[b % 2], Vector3.BACK)
		kit.quad_flat(pa, pb, pc, pd, canvas[b % 2], Vector3.FORWARD)
	# Bulbs along the outer rail and the tip edge.
	for q2: int in 9:
		kit.sphere(Vector3(1.75, 1.2 + 0.6 * float(q2), 0.58), 0.08, U.glow(U.SUN if q2 % 2 == 0 else U.PINK), 4, 2, true)
	# Bulbs down the spar, and the pin that carries the gondola.
	for q: int in 5:
		kit.sphere(Vector3(0.0, 1.5 + 1.15 * float(q), -0.17), 0.09, U.glow(U.SUN if q % 2 == 0 else U.PINK), 5, 2, true)
	kit.cylinder(Vector3(0.0, SAIL_R, 0.0), Vector3(0.0, SAIL_R, PIN_Z), 0.1, 0.1, 6, U.metal(U.GOLD), false, true)
	kit.sphere(Vector3(0.0, SAIL_R, 0.0), 0.22, U.metal(U.GOLD), 6, 3, true)
	kit.sphere(Vector3(0.0, SAIL_R + 0.6, 0.0), 0.2, U.glow(U.SUN), 5, 3, true)


# A gondola hanging from its pin: a ridge post, a striped roof, a floor, low
# walls, a bench for five and lanterns.
static func _gondola(kit: MeshKit, k: int) -> void:
	var col: Color = U.gloss(SAIL_COLORS[k])
	var cream: Color = U.gloss(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.3, 0.0), 0.12, 0.12, 6, gold, true, true)
	U.tube(kit, Vector3(0.0, -0.3, 0.0), Vector3(0.0, -0.55, 0.0), 0.06, 0.06, gold, 5, false)
	kit.sphere(Vector3.ZERO, 0.2, gold, 6, 3, true)
	# Roof: a gable of five slats each way, alternating colors.
	for s: float in [-1.0, 1.0]:
		for i: int in 5:
			var x: float = (float(i) - 2.0) * 0.6
			kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), 0.0) * Basis(Vector3.RIGHT, s * 0.5), Vector3(x, -0.78 + 0.0, s * 0.5)), Vector3(0.3, 0.04, 0.58), col if i % 2 == 0 else cream, 0.0)
	kit.cylinder(Vector3(-1.55, -0.55, 0.0), Vector3(1.55, -0.55, 0.0), 0.07, 0.07, 5, gold, true, false)
	# Posts at the four corners, floor, walls.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(sx * 1.45, -2.0, sz * 0.8), Vector3(sx * 1.45, -1.0, sz * 0.8), 0.05, 0.05, 4, gold, false, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -2.0, 0.0)), Vector3(1.55, 0.07, 0.9), col, 0.03)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -1.5, -0.88)), Vector3(1.55, 0.5, 0.04), cream, 0.0)
	for sx2: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx2 * 1.52, -1.65, 0.0)), Vector3(0.04, 0.35, 0.9), cream, 0.0)
	kit.cylinder(Vector3(-1.5, -1.25, 0.86), Vector3(1.5, -1.25, 0.86), 0.04, 0.04, 4, gold, false, false)
	# Hangers from the pivot to the roof corners and lanterns.
	U.tube(kit, Vector3(0.0, -0.1, 0.0), Vector3(-1.1, -0.8, 0.0), 0.04, 0.04, gold, 4, false)
	U.tube(kit, Vector3(0.0, -0.1, 0.0), Vector3(1.1, -0.8, 0.0), 0.04, 0.04, gold, 4, false)
	for sx3: float in [-1.0, 1.0]:
		kit.sphere(Vector3(sx3 * 1.55, -0.95, 0.9), 0.14, U.glow(U.SUN), 5, 3, true)
	for i2: int in 5:
		var xs: float = (float(i2) - 2.0) * 0.52
		U.seat(kit, Transform3D(Basis(Vector3.UP, PI), _seat_xf(i2).origin / 1.25), col if i2 % 2 == 0 else U.gloss(U.WHITE), U.metal(U.WARM), 0.5, true)
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.25, 1.25, 1.25)), Vector3.ZERO))
	N.paint(kit, [U.gloss(U.RED), cream, gold, U.matte(GRASS)])


static func _water_wheel(kit: MeshKit) -> void:
	var wood: Color = U.matte("#C58B4A")
	var wood2: Color = U.matte("#8E5A2C")
	var axle: Basis = Basis(Vector3.BACK, -PI * 0.5)
	kit.cylinder(Vector3(-0.5, 0.0, 0.0), Vector3(0.5, 0.0, 0.0), 0.2, 0.2, 6, wood2, true, true)
	for sx: float in [-0.42, 0.42]:
		U.torus(kit, Transform3D(axle, Vector3(sx, 0.0, 0.0)), 1.5, 0.06, wood2, 14, 3)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		var d: Vector3 = Vector3(0.0, cos(a), sin(a))
		U.tube(kit, Vector3(0.0, 0.0, 0.0), d * 1.5, 0.05, 0.05, wood2, 4, false)
		kit.box(Transform3D(Basis(Vector3.RIGHT, -a), d * 1.55), Vector3(0.42, 0.06, 0.26), wood if k % 2 == 0 else U.matte(U.RED), 0.0)
