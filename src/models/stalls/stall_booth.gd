# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StallBooth
extends RefCounted
## The shared kiosk every food stall and shop starts from: paving, three walls,
## a serving window with a counter, a vendor area, a striped awning with bulbs
## and a roof deck. The hero shape (the big idea) is added by the caller on the
## roof, which sits at y = ROOF_Y. Front faces +Z.

const ROOF_Y: float = 2.7
const WIN_X: float = 1.15
const WIN_LO: float = 1.05
const WIN_HI: float = 2.05


## o keys (all optional): body, trim, awn_a, awn_b, top (countertop), roof,
## floor, inner, bulb (Colors, finishes included), awn_count (int), shape
## (String: flat, tent, pyramid, barrel, gable, stepped, parasol). Returns the
## height the hero shape stands on.
static func build(kit: MeshKit, options: Dictionary) -> float:
	# The look of the stall (set by stall.gd) overrides the colors and the body.
	var o: Dictionary = options.duplicate()
	var kind: String = "house"
	if kit.has_meta("look"):
		var look: Dictionary = kit.get_meta("look")
		for key: String in ["body", "awn_a", "awn_b", "roof"]:
			if look.has(key):
				o[key] = look[key]
		kind = str(look.get("body_kind", "house"))
	if kind != "house":
		var top_val: float = StallBodies.build(kit, o, kind)
		kit.set_meta("booth_top", top_val)
		return top_val
	var body: Color = o.get("body", StallKit.g(StallKit.P_RED))
	var trim: Color = o.get("trim", StallKit.c(StallKit.P_WARM))
	var awn_a: Color = o.get("awn_a", StallKit.c(StallKit.P_YELLOW))
	var awn_b: Color = o.get("awn_b", StallKit.c(StallKit.P_WHITE))
	var top: Color = o.get("top", StallKit.g(StallKit.P_WARM))
	var roof: Color = o.get("roof", awn_a)
	var floor_col: Color = o.get("floor", StallKit.c("#F4E3C3"))
	var inner: Color = o.get("inner", StallKit.c("#FFE9B8"))
	var bulb_col: Color = o.get("bulb", StallKit.w(StallKit.P_YELLOW))
	var count: int = int(o.get("awn_count", 8))
	# Paving with a lighter border.
	kit.block(Vector3(-2.0, 0.0, -2.0), Vector3(2.0, 0.07, 2.0), StallKit.c("#DCC49A"), 0.02, 1)
	kit.block(Vector3(-1.9, 0.07, -1.9), Vector3(1.9, 0.09, 1.9), floor_col)
	# Walls: back and two sides, then the front wall around the window.
	kit.block(Vector3(-1.6, 0.09, -1.75), Vector3(1.6, 2.5, -1.55), body)
	kit.block(Vector3(-1.6, 0.09, -1.75), Vector3(-1.4, 2.5, 0.7), body)
	kit.block(Vector3(1.4, 0.09, -1.75), Vector3(1.6, 2.5, 0.7), body)
	kit.block(Vector3(-1.6, 0.09, 0.5), Vector3(-WIN_X, 2.5, 0.7), body)
	kit.block(Vector3(WIN_X, 0.09, 0.5), Vector3(1.6, 2.5, 0.7), body)
	kit.block(Vector3(-1.6, WIN_HI, 0.5), Vector3(1.6, 2.5, 0.7), body)
	kit.block(Vector3(-1.6, 0.09, 0.5), Vector3(1.6, WIN_LO, 0.7), body)
	# White window frame.
	kit.block(Vector3(-WIN_X - 0.1, WIN_LO, 0.66), Vector3(-WIN_X, WIN_HI, 0.78), trim)
	kit.block(Vector3(WIN_X, WIN_LO, 0.66), Vector3(WIN_X + 0.1, WIN_HI, 0.78), trim)
	kit.block(Vector3(-WIN_X - 0.1, WIN_HI, 0.66), Vector3(WIN_X + 0.1, WIN_HI + 0.1, 0.78), trim)
	# Vendor area: warm inner floor, back wall glow and a shelf with jars.
	kit.block(Vector3(-1.4, 0.09, -1.55), Vector3(1.4, 0.14, 0.5), inner)
	kit.block(Vector3(-1.4, 0.14, -1.55), Vector3(1.4, 2.5, -1.5), inner)
	kit.block(Vector3(-1.38, 1.7, -1.5), Vector3(1.38, 1.76, -1.1), StallKit.c(StallKit.P_BROWN))
	var jar_cols: Array[String] = [StallKit.P_PINK, StallKit.P_MINT, StallKit.P_SKY, StallKit.P_YELLOW, StallKit.P_CORAL, StallKit.P_VIOLET]
	for i: int in jar_cols.size():
		var jx: float = -1.1 + 0.44 * float(i)
		kit.cylinder(Vector3(jx, 1.76, -1.3), Vector3(jx, 2.06, -1.3), 0.12, 0.12, 6, StallKit.gl(jar_cols[i]), true, false)
		kit.cylinder(Vector3(jx, 2.06, -1.3), Vector3(jx, 2.12, -1.3), 0.13, 0.13, 6, StallKit.m(StallKit.P_WHITE), true, false)
	# Warm lamp inside, glowing.
	StallKit.bulb(kit, Vector3(0.0, 2.3, -0.3), 0.09, StallKit.w(StallKit.P_WARM))
	# Counter in front of the window.
	kit.block(Vector3(-1.5, 0.09, 0.7), Vector3(1.5, WIN_LO, 1.45), trim, 0.03, 1)
	kit.block(Vector3(-1.5, 0.35, 1.45), Vector3(1.5, 0.95, 1.5), body)
	kit.block(Vector3(-1.62, WIN_LO, 0.62), Vector3(1.62, WIN_LO + 0.09, 1.6), top, 0.03, 1)
	# Roof, by shape. Every roof is seen from all four sides.
	var top_y: float = roof_shape(kit, str(o.get("shape", "flat")), roof, trim, body, awn_a, awn_b)
	# A wide striped awning that reaches out over the path.
	StallKit.awning(kit, -1.95, 1.95, 2.45, 0.7, 1.95, 1.95, awn_a, awn_b, count, true, bulb_col)
	if bool(o.get("vendor", true)):
		vendor(kit, o)
	# Bulbs along the roof front edge.
	var cols: Array[Color] = [bulb_col]
	StallKit.bulb_row(kit, Vector3(-1.75, 2.62, 0.95), Vector3(1.75, 2.62, 0.95), 6, 0.06, cols)
	_sides(kit, body, trim, awn_a, awn_b, bulb_col)
	# Everything after this point is the hero on the roof. The "low" model
	# (see stall.gd) stops here.
	kit.set_meta("booth_verts", kit.verts.size())
	kit.set_meta("booth_top", top_y)
	return top_y


## The roof deck and the shape on it. Returns the height of its flat top.
static func roof_shape(kit: MeshKit, shape: String, roof: Color, trim: Color, body: Color, awn_a: Color, awn_b: Color) -> float:
	# The deck every shape sits on.
	kit.block(Vector3(-1.9, 2.5, -1.95), Vector3(1.9, 2.6, 0.9), body, 0.0)
	var z0: float = -1.95
	var z1: float = 0.85
	match shape:
		"tent":
			# A round striped tent roof, flat at the top for the hero.
			var cols: PackedColorArray = PackedColorArray()
			for k: int in 12:
				cols.append(awn_a if k % 2 == 0 else awn_b)
			var xf: Transform3D = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.74)), Vector3(0.0, 0.0, -0.55))
			kit.lathe(xf, PackedVector2Array([Vector2(1.9, 2.55), Vector2(1.95, 2.5), Vector2(1.95, 2.6), Vector2(0.75, 3.6), Vector2(0.0, 3.6)]), 12, roof, false, 0.0, cols)
			return 3.6
		"pyramid":
			# A four sided hip roof with an eave band.
			var xp: Transform3D = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.8)), Vector3(0.0, 0.0, -0.55))
			kit.lathe(xp, PackedVector2Array([Vector2(2.62, 2.6), Vector2(0.95, 3.5), Vector2(0.0, 3.5)]), 4, roof, false, PI * 0.25)
			kit.block(Vector3(-1.9, 2.6, 0.82), Vector3(1.9, 2.7, 0.9), awn_b, 0.0)
			return 3.5
		"barrel":
			# A rounded trailer roof with a wheel on each side.
			var pts: PackedVector2Array = PackedVector2Array()
			for k: int in 9:
				var a: float = PI * float(k) / 8.0
				pts.append(Vector2(cos(a) * 1.9, 2.6 + sin(a) * 0.85))
			StallKit.plate(kit, pts, z0, z1, roof)
			kit.block(Vector3(-0.7, 3.4, -1.0), Vector3(0.7, 3.45, 0.0), trim, 0.0)
			for sx: float in [-1.0, 1.0]:
				kit.cylinder(Vector3(sx * 1.62, 0.55, -0.7), Vector3(sx * 1.84, 0.55, -0.7), 0.55, 0.55, 10, StallKit.c(StallKit.P_NAVY))
				kit.cylinder(Vector3(sx * 1.84, 0.55, -0.7), Vector3(sx * 1.88, 0.55, -0.7), 0.25, 0.25, 8, StallKit.m(StallKit.P_GOLD))
			return 3.45
		"gable":
			# A steep gable roof, flat along the ridge.
			var gp: PackedVector2Array = PackedVector2Array([Vector2(-2.0, 2.55), Vector2(2.0, 2.55), Vector2(0.8, 3.45), Vector2(-0.8, 3.45)])
			StallKit.plate(kit, gp, z0 - 0.0, z1, roof)
			kit.block(Vector3(-0.85, 3.45, z0), Vector3(0.85, 3.52, z1), awn_b, 0.0)
			kit.block(Vector3(-2.0, 2.5, z1 - 0.06), Vector3(2.0, 2.6, z1 + 0.06), awn_b, 0.0)
			return 3.52
		"stepped":
			# Three tiers, each a little smaller, in two colors.
			kit.block(Vector3(-1.7, 2.6, -1.8), Vector3(1.7, 3.0, 0.7), roof, 0.0)
			kit.block(Vector3(-1.4, 3.0, -1.6), Vector3(1.4, 3.35, 0.5), awn_b, 0.0)
			kit.block(Vector3(-1.1, 3.35, -1.4), Vector3(1.1, 3.7, 0.3), roof, 0.0)
			kit.block(Vector3(-1.75, 2.95, -1.85), Vector3(1.75, 3.0, 0.75), trim, 0.0)
			return 3.7
		"parasol":
			# A big striped parasol held on four posts over the deck.
			for cx: float in [-1.5, 1.5]:
				for cz: float in [-1.7, 0.6]:
					kit.cylinder(Vector3(cx, 2.6, cz), Vector3(cx, 3.1, cz), 0.06, 0.06, 5, StallKit.m(StallKit.P_WHITE), false, false)
			var pc: PackedColorArray = PackedColorArray()
			for k2: int in 12:
				pc.append(awn_a if k2 % 2 == 0 else awn_b)
			var xq: Transform3D = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.74)), Vector3(0.0, 0.0, -0.55))
			kit.lathe(xq, PackedVector2Array([Vector2(1.95, 3.0), Vector2(1.9, 3.05), Vector2(0.6, 3.85), Vector2(0.0, 3.85)]), 12, roof, false, 0.0, pc)
			return 3.85
	# Flat: a deck with a rolled edge.
	kit.block(Vector3(-1.85, 2.5, -1.95), Vector3(1.85, ROOF_Y, 0.85), roof, 0.05, 1)
	return ROOF_Y


## The back and the two sides, which a player often sees instead of the front:
## a striped valance under the roof, a lit window each side and one at the back.
## Sharp boxes keep the triangle count low.
static func _sides(kit: MeshKit, _body: Color, trim: Color, awn_a: Color, awn_b: Color, _bulb_col: Color) -> void:
	for i: int in 4:
		var x0: float = -1.6 + 0.8 * float(i)
		kit.block(Vector3(x0, 2.12, -1.9), Vector3(x0 + 0.8, 2.5, -1.75), awn_a if i % 2 == 0 else awn_b, 0.0)
	for i: int in 3:
		var z0: float = -1.75 + 0.8167 * float(i)
		var col: Color = awn_a if i % 2 == 0 else awn_b
		kit.block(Vector3(-1.75, 2.12, z0), Vector3(-1.6, 2.5, z0 + 0.8167), col, 0.0)
		kit.block(Vector3(1.6, 2.12, z0), Vector3(1.75, 2.5, z0 + 0.8167), col, 0.0)
	kit.block(Vector3(-1.62, 0.55, -1.77), Vector3(1.62, 0.8, -1.74), awn_a, 0.0)
	var glow: Color = StallKit.w(StallKit.P_WARM)
	for sx: float in [-1.0, 1.0]:
		kit.block(Vector3(minf(sx * 1.6, sx * 1.74), 1.0, -0.95), Vector3(maxf(sx * 1.6, sx * 1.74), 1.95, 0.15), trim, 0.0)
		kit.block(Vector3(minf(sx * 1.74, sx * 1.78), 1.1, -0.85), Vector3(maxf(sx * 1.74, sx * 1.78), 1.85, 0.05), glow, 0.0)
	kit.block(Vector3(-0.8, 1.0, -1.82), Vector3(0.8, 1.9, -1.75), glow, 0.0)


## Props that most stalls share: a menu board left of the counter, a crate and
## a bin on the right. dots are the picture colors on the menu board.
static func props(kit: MeshKit, dots: Array[Color], crate_goods: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	StallKit.menu_board(kit, Vector3(-1.75, 0.09, 1.5), Vector2(0.9, 1.5), StallKit.c(StallKit.P_BROWN), dots)
	StallKit.crate(kit, Vector3(1.7, 0.09, 1.25), Vector3(0.24, 0.2, 0.24), StallKit.c(StallKit.P_TAN), crate_goods)
	StallKit.crate(kit, Vector3(1.72, 0.49, 1.25), Vector3(0.2, 0.17, 0.2), StallKit.c("#F5C277"))
	# Napkin holder and a tip jar on the countertop.
	kit.block(Vector3(1.05, 1.14, 1.1), Vector3(1.3, 1.3, 1.3), StallKit.m(StallKit.P_WHITE), 0.02, 1)
	kit.cylinder(Vector3(0.7, 1.14, 1.15), Vector3(0.7, 1.4, 1.15), 0.1, 0.1, 6, StallKit.gl(StallKit.P_SKY), true, false)
	kit.cylinder(Vector3(0.7, 1.4, 1.15), Vector3(0.7, 1.44, 1.15), 0.11, 0.11, 6, StallKit.m(StallKit.P_GOLD), true, false)


## A small friendly vendor behind the counter: round head, apron, tall hat.
## o keys: apron, hat (Colors), vendor_x (float).
static func vendor(kit: MeshKit, o: Dictionary) -> void:
	var apron: Color = o.get("apron", StallKit.c(StallKit.P_WHITE))
	var hat: Color = o.get("hat", StallKit.c(StallKit.P_WHITE))
	var vx: float = float(o.get("vendor_x", 0.65))
	var p: Vector3 = Vector3(vx, 0.14, -0.35)
	kit.cylinder(p, p + Vector3(0.0, 1.45, 0.0), 0.3, 0.26, 8, apron, true, true)
	StallKit.ball(kit, p + Vector3(0.0, 1.7, 0.0), 0.22, StallKit.c("#F0C9A0"), 8, 5)
	StallKit.ball(kit, p + Vector3(-0.08, 1.74, 0.19), 0.03, StallKit.c(StallKit.P_NAVY), 4, 3)
	StallKit.ball(kit, p + Vector3(0.08, 1.74, 0.19), 0.03, StallKit.c(StallKit.P_NAVY), 4, 3)
	kit.cylinder(p + Vector3(0.0, 1.88, 0.0), p + Vector3(0.0, 2.22, 0.0), 0.18, 0.22, 8, hat, true, true)
	StallKit.dome(kit, p + Vector3(0.0, 2.2, 0.0), 0.26, hat, 8, 3, 0.8)
	# Arms resting on the counter.
	for s: float in [-1.0, 1.0]:
		kit.cylinder(p + Vector3(s * 0.28, 1.3, 0.0), p + Vector3(s * 0.3, 1.1, 0.5), 0.07, 0.07, 5, apron, true, true)
