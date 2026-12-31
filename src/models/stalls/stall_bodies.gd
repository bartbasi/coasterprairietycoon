# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StallBodies
extends RefCounted
## The body shapes a stall can have besides the plain house of StallBooth:
## a round kiosk, a cart with an umbrella, a tall narrow booth, an open
## counter under a canopy, and a big striped box. All fit the same 4 by 4 m
## tile, keep the serving counter at the front (+Z, z 0.7 to 1.6, top at
## y 1.14) and leave the roof top for the hero at x 0, z -0.5. Each returns
## the height the hero stands on.

const WIN_LO: float = StallBooth.WIN_LO
const WIN_HI: float = StallBooth.WIN_HI


static func build(kit: MeshKit, o: Dictionary, kind: String) -> float:
	var floor_col: Color = o.get("floor", StallKit.c("#F4E3C3"))
	kit.block(Vector3(-2.0, 0.0, -2.0), Vector3(2.0, 0.07, 2.0), StallKit.c("#DCC49A"), 0.02, 1)
	kit.block(Vector3(-1.9, 0.07, -1.9), Vector3(1.9, 0.09, 1.9), floor_col)
	var top_y: float = 3.0
	match kind:
		"kiosk":
			top_y = _kiosk(kit, o)
		"cart":
			top_y = _cart(kit, o)
		"tower":
			top_y = _tower(kit, o)
		"open":
			top_y = _open(kit, o)
		"lemon":
			top_y = _lemon(kit, o)
		"cup":
			top_y = _cup(kit, o)
		_:
			top_y = _box(kit, o)
	kit.set_meta("booth_verts", kit.verts.size())
	return top_y


static func _counter(kit: MeshKit, o: Dictionary) -> void:
	var body: Color = o.get("body", StallKit.g(StallKit.P_RED))
	var trim: Color = o.get("trim", StallKit.c(StallKit.P_WARM))
	var top: Color = o.get("top", StallKit.g(StallKit.P_WARM))
	kit.block(Vector3(-1.5, 0.09, 0.7), Vector3(1.5, WIN_LO, 1.45), trim, 0.03, 1)
	kit.block(Vector3(-1.5, 0.35, 1.45), Vector3(1.5, 0.95, 1.5), body)
	kit.block(Vector3(-1.62, WIN_LO, 0.62), Vector3(1.62, WIN_LO + 0.09, 1.6), top, 0.03, 1)


static func _shelf(kit: MeshKit, half: float) -> void:
	kit.block(Vector3(-half, 1.7, -1.5), Vector3(half, 1.76, -1.1), StallKit.c(StallKit.P_BROWN))
	var jar_cols: Array[String] = [StallKit.P_PINK, StallKit.P_MINT, StallKit.P_SKY, StallKit.P_YELLOW, StallKit.P_CORAL, StallKit.P_VIOLET]
	var n: int = 6 if half > 1.2 else 4
	for i: int in n:
		var jx: float = -half + 0.28 + (2.0 * half - 0.56) * float(i) / float(n - 1)
		kit.cylinder(Vector3(jx, 1.76, -1.3), Vector3(jx, 2.06, -1.3), 0.12, 0.12, 6, StallKit.gl(jar_cols[i]), true, false)
		kit.cylinder(Vector3(jx, 2.06, -1.3), Vector3(jx, 2.12, -1.3), 0.13, 0.13, 6, StallKit.m(StallKit.P_WHITE), true, false)


static func _bulb_ring(kit: MeshKit, c: Vector3, r: float, n: int, col: Color) -> void:
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		StallKit.bulb(kit, c + Vector3(cos(a) * r, 0.0, sin(a) * r), 0.07, col)


# A round drum with a striped cone roof and a lit window on the front.
static func _kiosk(kit: MeshKit, o: Dictionary) -> float:
	var body: Color = o.get("body", StallKit.g(StallKit.P_PINK))
	var trim: Color = o.get("trim", StallKit.c(StallKit.P_WARM))
	var awn_a: Color = o.get("awn_a", StallKit.c(StallKit.P_MINT))
	var awn_b: Color = o.get("awn_b", StallKit.c(StallKit.P_WHITE))
	var roof: Color = o.get("roof", awn_a)
	var bulb_col: Color = o.get("bulb", StallKit.w(StallKit.P_YELLOW))
	var c: Vector3 = Vector3(0.0, 0.0, -0.5)
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.0, 0.09), Vector2(1.45, 0.09), Vector2(1.45, 2.5), Vector2(0.0, 2.5)]), 14, body, false)
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(1.5, 0.09), Vector2(1.5, 0.6), Vector2(1.45, 0.65)]), 14, awn_a, false)
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(1.5, 2.2), Vector2(1.5, 2.5)]), 14, awn_b, false)
	# The lit window with a pale frame.
	kit.block(Vector3(-1.1, 0.98, 0.5), Vector3(1.1, 2.12, 0.98), trim, 0.02, 1)
	kit.block(Vector3(-0.95, 1.1, 0.5), Vector3(0.95, 2.0, 1.03), StallKit.w(StallKit.P_WARM))
	_counter(kit, o)
	var cols: PackedColorArray = PackedColorArray()
	for k: int in 14:
		cols.append(roof if k % 2 == 0 else awn_b)
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(2.0, 2.45), Vector2(2.02, 2.58), Vector2(0.9, 3.6), Vector2(0.0, 3.6)]), 14, roof, false, 0.0, cols)
	_bulb_ring(kit, Vector3(0.0, 2.42, -0.5), 2.0, 16, bulb_col)
	StallKit.awning(kit, -1.2, 1.2, 2.2, 0.9, 1.85, 1.7, awn_a, awn_b, 6, true, bulb_col)
	# A short pedestal for the hero.
	kit.cylinder(Vector3(0.0, 3.55, -0.5), Vector3(0.0, 3.72, -0.5), 0.75, 0.7, 14, StallKit.m(StallKit.P_GOLD), true, false)
	return 3.72


# A cart on two big wheels under a striped umbrella.
static func _cart(kit: MeshKit, o: Dictionary) -> float:
	var body: Color = o.get("body", StallKit.g(StallKit.P_YELLOW))
	var trim: Color = o.get("trim", StallKit.c(StallKit.P_WARM))
	var awn_a: Color = o.get("awn_a", StallKit.c(StallKit.P_RED))
	var awn_b: Color = o.get("awn_b", StallKit.c(StallKit.P_WHITE))
	var roof: Color = o.get("roof", awn_a)
	var top: Color = o.get("top", StallKit.g(StallKit.P_WARM))
	var bulb_col: Color = o.get("bulb", StallKit.w(StallKit.P_YELLOW))
	kit.block(Vector3(-1.3, 0.6, -0.1), Vector3(1.3, 1.1, 1.3), body, 0.05, 1)
	kit.block(Vector3(-1.34, 0.95, -0.14), Vector3(1.34, 1.1, 1.34), trim, 0.03, 1)
	kit.block(Vector3(-1.45, 1.1, -0.2), Vector3(1.45, 1.18, 1.6), top, 0.03, 1)
	# A glass case on the counter and a lamp inside.
	kit.block(Vector3(-1.1, 1.18, 0.2), Vector3(1.1, 1.62, 1.1), StallKit.gl(StallKit.P_SKY), 0.02, 1)
	kit.block(Vector3(-1.14, 1.58, 0.16), Vector3(1.14, 1.66, 1.14), trim, 0.02, 1)
	StallKit.bulb(kit, Vector3(0.0, 1.35, 0.65), 0.1, StallKit.w(StallKit.P_WARM))
	# Wheels, a handle at the back and a prop leg.
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 1.35, 0.62, 0.5), Vector3(sx * 1.55, 0.62, 0.5), 0.62, 0.62, 12, StallKit.c(StallKit.P_NAVY))
		kit.cylinder(Vector3(sx * 1.55, 0.62, 0.5), Vector3(sx * 1.6, 0.62, 0.5), 0.3, 0.3, 8, StallKit.m(StallKit.P_GOLD))
		kit.cylinder(Vector3(sx * 1.0, 0.95, -0.1), Vector3(sx * 1.0, 1.0, -1.5), 0.05, 0.05, 5, StallKit.m(StallKit.P_WHITE), true, false)
	kit.cylinder(Vector3(-1.0, 1.0, -1.5), Vector3(1.0, 1.0, -1.5), 0.05, 0.05, 5, StallKit.m(StallKit.P_WHITE), true, false)
	kit.cylinder(Vector3(0.0, 0.62, -1.3), Vector3(0.0, 0.0, -1.3), 0.06, 0.06, 5, StallKit.m(StallKit.P_WHITE), true, false)
	kit.cylinder(Vector3(0.0, 0.09, -1.3), Vector3(0.0, 0.2, -1.3), 0.4, 0.3, 8, StallKit.c(StallKit.P_NAVY))
	# The umbrella.
	kit.cylinder(Vector3(0.0, 0.14, -0.5), Vector3(0.0, 3.4, -0.5), 0.07, 0.07, 6, StallKit.m(StallKit.P_WHITE), false, false)
	var cols: PackedColorArray = PackedColorArray()
	for k: int in 12:
		cols.append(roof if k % 2 == 0 else awn_b)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.5)), PackedVector2Array([Vector2(1.95, 2.95), Vector2(1.9, 3.05), Vector2(0.6, 3.55), Vector2(0.0, 3.62)]), 12, roof, false, 0.0, cols)
	_bulb_ring(kit, Vector3(0.0, 2.92, -0.5), 1.95, 14, bulb_col)
	kit.cylinder(Vector3(0.0, 3.55, -0.5), Vector3(0.0, 3.7, -0.5), 0.7, 0.65, 12, StallKit.m(StallKit.P_GOLD), true, false)
	StallBooth.vendor(kit, {"apron": awn_b, "hat": awn_a, "vendor_x": 0.75})
	return 3.7


# A tall narrow booth with a pointed roof and a round sign over the window.
static func _tower(kit: MeshKit, o: Dictionary) -> float:
	var body: Color = o.get("body", StallKit.g(StallKit.P_ORANGE))
	var trim: Color = o.get("trim", StallKit.c(StallKit.P_WARM))
	var awn_a: Color = o.get("awn_a", StallKit.c(StallKit.P_RED))
	var awn_b: Color = o.get("awn_b", StallKit.c(StallKit.P_WHITE))
	var roof: Color = o.get("roof", awn_a)
	var inner: Color = o.get("inner", StallKit.c("#FFE9B8"))
	var bulb_col: Color = o.get("bulb", StallKit.w(StallKit.P_YELLOW))
	var h: float = 3.6
	kit.block(Vector3(-1.35, 0.09, -1.75), Vector3(1.35, h, -1.55), body)
	kit.block(Vector3(-1.35, 0.09, -1.75), Vector3(-1.15, h, 0.7), body)
	kit.block(Vector3(1.15, 0.09, -1.75), Vector3(1.35, h, 0.7), body)
	kit.block(Vector3(-1.35, 0.09, 0.5), Vector3(-0.95, h, 0.7), body)
	kit.block(Vector3(0.95, 0.09, 0.5), Vector3(1.35, h, 0.7), body)
	kit.block(Vector3(-1.35, WIN_HI, 0.5), Vector3(1.35, h, 0.7), body)
	kit.block(Vector3(-1.35, 0.09, 0.5), Vector3(1.35, WIN_LO, 0.7), body)
	kit.block(Vector3(-1.15, 0.09, -1.55), Vector3(1.15, 0.14, 0.5), inner)
	kit.block(Vector3(-1.15, 0.14, -1.55), Vector3(1.15, 2.5, -1.5), inner)
	_shelf(kit, 1.1)
	StallKit.bulb(kit, Vector3(0.0, 2.3, -0.3), 0.09, StallKit.w(StallKit.P_WARM))
	# Window frame and counter.
	kit.block(Vector3(-1.05, WIN_LO, 0.66), Vector3(-0.95, WIN_HI, 0.78), trim)
	kit.block(Vector3(0.95, WIN_LO, 0.66), Vector3(1.05, WIN_HI, 0.78), trim)
	kit.block(Vector3(-1.05, WIN_HI, 0.66), Vector3(1.05, WIN_HI + 0.1, 0.78), trim)
	_counter(kit, o)
	# Stripes up the front corners and a round sign over the window.
	for k: int in 5:
		var y0: float = 0.09 + 0.7 * float(k)
		var col: Color = awn_a if k % 2 == 0 else awn_b
		kit.block(Vector3(-1.4, y0, 0.52), Vector3(-1.3, y0 + 0.7, 0.72), col, 0.0)
		kit.block(Vector3(1.3, y0, 0.52), Vector3(1.4, y0 + 0.7, 0.72), col, 0.0)
	# Bands round the back and the two sides, with the picture of what is sold
	# between them (see stall.gd).
	for yb: float in [0.09, 2.95]:
		kit.block(Vector3(-1.39, yb, -1.79), Vector3(1.39, yb + 0.4, -1.75), awn_a, 0.0)
		for sx2: float in [-1.0, 1.0]:
			kit.block(Vector3(minf(sx2 * 1.35, sx2 * 1.39), yb, -1.75), Vector3(maxf(sx2 * 1.35, sx2 * 1.39), yb + 0.4, 0.7), awn_a, 0.0)
	StallKit.coin(kit, Vector3(0.0, 3.05, 0.72), 0.5, 0.1, awn_b, 16)
	StallKit.coin(kit, Vector3(0.0, 3.05, 0.78), 0.34, 0.1, awn_a, 16)
	# A pointed hip roof and a gold cap for the hero.
	var cols: PackedColorArray = PackedColorArray([roof, awn_b, roof, awn_b])
	kit.lathe(Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 0.85)), Vector3(0.0, 0.0, -0.5)), PackedVector2Array([Vector2(2.3, h), Vector2(0.9, 4.45), Vector2(0.0, 4.45)]), 4, roof, false, PI * 0.25, cols)
	StallKit.awning(kit, -1.0, 1.0, 2.5, 0.75, 2.0, 1.5, awn_a, awn_b, 4, true, bulb_col)
	kit.cylinder(Vector3(0.0, 4.4, -0.5), Vector3(0.0, 4.55, -0.5), 0.7, 0.65, 12, StallKit.m(StallKit.P_GOLD), true, false)
	StallBooth.vendor(kit, {"apron": awn_b, "hat": awn_a, "vendor_x": 0.0})
	return 4.55


# No walls at the sides: a back shelf, a long counter and a flat canopy on
# four posts with a striped front edge.
static func _open(kit: MeshKit, o: Dictionary) -> float:
	var body: Color = o.get("body", StallKit.g(StallKit.P_WARM))
	var awn_a: Color = o.get("awn_a", StallKit.c(StallKit.P_YELLOW))
	var awn_b: Color = o.get("awn_b", StallKit.c(StallKit.P_WHITE))
	var roof: Color = o.get("roof", awn_a)
	var inner: Color = o.get("inner", StallKit.c("#FFE9B8"))
	var bulb_col: Color = o.get("bulb", StallKit.w(StallKit.P_YELLOW))
	kit.block(Vector3(-1.7, 0.09, -1.8), Vector3(1.7, 2.5, -1.55), body)
	kit.block(Vector3(-1.65, 0.14, -1.55), Vector3(1.65, 2.5, -1.5), inner)
	_shelf(kit, 1.6)
	StallKit.bulb(kit, Vector3(0.0, 2.3, -0.3), 0.09, StallKit.w(StallKit.P_WARM))
	_counter(kit, o)
	# Stripes along the foot and the top of the back wall. The picture of what
	# is sold goes between them (see stall.gd).
	for k: int in 8:
		var bx: float = -1.7 + 0.425 * float(k)
		var bc: Color = awn_a if k % 2 == 0 else awn_b
		kit.block(Vector3(bx, 0.09, -1.84), Vector3(bx + 0.425, 0.5, -1.8), bc, 0.0)
		kit.block(Vector3(bx, 2.05, -1.84), Vector3(bx + 0.425, 2.5, -1.8), bc, 0.0)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.7, 1.7]:
			kit.cylinder(Vector3(sx * 1.85, 0.09, z), Vector3(sx * 1.85, 2.6, z), 0.09, 0.09, 6, StallKit.m(StallKit.P_WHITE), false, false)
	kit.block(Vector3(-2.0, 2.5, -1.95), Vector3(2.0, 2.7, 1.9), roof, 0.04, 1)
	for k: int in 10:
		var x0: float = -2.0 + 0.4 * float(k)
		kit.block(Vector3(x0, 2.2, 1.9), Vector3(x0 + 0.4, 2.7, 2.0), awn_a if k % 2 == 0 else awn_b, 0.0)
	StallKit.bulb_row(kit, Vector3(-1.9, 2.15, 2.04), Vector3(1.9, 2.15, 2.04), 9, 0.07, [bulb_col] as Array[Color])
	StallBooth.vendor(kit, {"apron": awn_a, "hat": awn_b, "vendor_x": 0.65})
	return 2.7


# A big tapered box with red and white stripes, like a popcorn box.
static func _box(kit: MeshKit, o: Dictionary) -> float:
	var body: Color = o.get("body", StallKit.g(StallKit.P_RED))
	var trim: Color = o.get("trim", StallKit.c(StallKit.P_WARM))
	var awn_a: Color = o.get("awn_a", StallKit.c(StallKit.P_RED))
	var awn_b: Color = o.get("awn_b", StallKit.c(StallKit.P_WHITE))
	var bulb_col: Color = o.get("bulb", StallKit.w(StallKit.P_YELLOW))
	var cols: PackedColorArray = PackedColorArray()
	for k: int in 10:
		cols.append(body if k % 2 == 0 else StallKit.g(StallKit.P_WHITE))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.5)), PackedVector2Array([Vector2(0.0, 0.09), Vector2(1.2, 0.09), Vector2(1.75, 2.7), Vector2(0.0, 2.7)]), 10, body, false, 0.0, cols)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.5)), PackedVector2Array([Vector2(1.9, 2.55), Vector2(1.9, 2.8), Vector2(1.55, 2.8)]), 10, StallKit.g(StallKit.P_WHITE), false)
	kit.block(Vector3(-1.0, 0.9, 0.6), Vector3(1.0, 1.95, 1.03), trim, 0.02, 1)
	kit.block(Vector3(-0.85, 1.0, 0.6), Vector3(0.85, 1.85, 1.07), StallKit.w(StallKit.P_WARM))
	_counter(kit, o)
	_bulb_ring(kit, Vector3(0.0, 2.84, -0.5), 1.8, 14, bulb_col)
	StallKit.awning(kit, -1.1, 1.1, 2.25, 0.95, 1.9, 1.75, awn_a, awn_b, 6, true, bulb_col)
	return 2.8


# The stall is a lemon lying on its side, with a leaf on top.
static func _lemon(kit: MeshKit, o: Dictionary) -> float:
	var body: Color = o.get("body", StallKit.g(StallKit.P_YELLOW))
	var trim: Color = o.get("trim", StallKit.c(StallKit.P_WARM))
	var leaf: Color = o.get("awn_a", StallKit.c(StallKit.P_LEAF))
	var awn_b: Color = o.get("awn_b", StallKit.c(StallKit.P_WHITE))
	var bulb_col: Color = o.get("bulb", StallKit.w(StallKit.P_YELLOW))
	var c: Vector3 = Vector3(0.0, 1.5, -0.5)
	kit.sphere(c, 1.0, body, 18, 12, true, Vector3(1.85, 1.4, 1.4))
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(c + Vector3(sx * 1.7, 0.0, 0.0), c + Vector3(sx * 2.0, 0.1, 0.0), 0.32, 0.12, 8, body, true, true)
	# A pale peel ring and little dimples round the middle.
	StallKit.torus(kit, Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI * 0.5), c), 1.2, 0.05, StallKit.c("#FFE680"), 18, 4)
	# The window and the counter.
	kit.block(Vector3(-0.9, 0.9, 0.55), Vector3(0.9, 1.95, 0.97), trim, 0.02, 1)
	kit.block(Vector3(-0.78, 1.0, 0.55), Vector3(0.78, 1.85, 1.01), StallKit.w(StallKit.P_WARM))
	_counter(kit, o)
	# Leaves and a stalk on top.
	for sg: float in [-1.0, 1.0]:
		kit.sphere(c + Vector3(sg * 0.55, 1.42, 0.0), 0.5, leaf, 8, 5, true, Vector3(1.0, 0.12, 0.55), Basis(Vector3.BACK, sg * 0.35))
	kit.cylinder(c + Vector3(0.0, 1.3, 0.0), c + Vector3(0.0, 1.65, 0.0), 0.1, 0.07, 6, StallKit.c(StallKit.P_BROWN), true, false)
	StallKit.awning(kit, -1.0, 1.0, 2.15, 0.85, 1.85, 1.7, leaf, awn_b, 6, true, bulb_col)
	return 2.95


# The stall is a big coffee cup on its saucer, with a handle at the side.
static func _cup(kit: MeshKit, o: Dictionary) -> float:
	var body: Color = o.get("body", StallKit.g("#6B3A22"))
	var trim: Color = o.get("trim", StallKit.c(StallKit.P_WARM))
	var awn_a: Color = o.get("awn_a", StallKit.c(StallKit.P_TAN))
	var awn_b: Color = o.get("awn_b", StallKit.c(StallKit.P_WARM))
	var bulb_col: Color = o.get("bulb", StallKit.w(StallKit.P_YELLOW))
	var cream: Color = StallKit.g(StallKit.P_WARM)
	var c: Vector3 = Vector3(0.0, 0.0, -0.5)
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.0, 0.09), Vector2(1.9, 0.09), Vector2(1.9, 0.2), Vector2(1.3, 0.36), Vector2(0.0, 0.36)]), 18, cream, false)
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.0, 0.3), Vector2(0.95, 0.3), Vector2(1.2, 1.3), Vector2(1.42, 3.0), Vector2(0.0, 3.0)]), 16, body, true)
	# A cream band and a rim.
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(1.25, 1.55), Vector2(1.32, 2.1)]), 16, awn_a, false)
	StallKit.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 3.0, 0.0)), 1.42, 0.08, cream, 16, 5)
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.0, 2.95), Vector2(1.4, 2.95)]), 16, StallKit.c("#2B140A"), false)
	StallKit.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 2.97, 0.0)), 0.75, 0.09, awn_b, 14, 4)
	StallKit.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 2.97, 0.0)), 0.3, 0.08, awn_b, 12, 4)
	# The handle.
	StallKit.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(1.6, 1.6, 0.0)), 0.5, 0.14, cream, 14, 5)
	# The window and the counter.
	kit.block(Vector3(-0.85, 0.85, 0.5), Vector3(0.85, 1.9, 0.93), trim, 0.02, 1)
	kit.block(Vector3(-0.72, 0.95, 0.5), Vector3(0.72, 1.8, 0.97), StallKit.w(StallKit.P_WARM))
	_counter(kit, o)
	StallKit.awning(kit, -1.0, 1.0, 2.1, 0.85, 1.8, 1.7, awn_a, awn_b, 6, true, bulb_col)
	return 3.1
