# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The themed station front (FEATURES F27): a real front, three tiles wide,
## standing flush against the hall. Its wings reach the eave and cover the
## roof edge, its middle rises over the ridge, so hall and front read as one
## building from either side. One big idea per theme, lit at night.
##
## The frame xf has its origin on the ground at the middle of the hall wall,
## +z facing the guests (out), x along the hall, y up. dims: {"hw": half
## width (6 for three tiles), "eave": height of the hall's eave above the
## ground, "ridge": height of its ridge}. The caller places and turns it.
## Every theme stays under LIMIT triangles, as one mesh with one material.

const S = preload("res://src/models/trains/station_styles.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

const LIMIT: int = 3500
const THEMES: PackedStringArray = ["candy", "castle", "fairground", "jungle", "pirate", "space", "spooky", "western"]


static func _m(key: String, k: float = 1.0) -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color(key), k))


static func _g(key: String, k: float = 1.0) -> Color:
	return ModelStyle.gloss(Palette.shade(Palette.color(key), k))


static func _glow(key: String, k: float = 1.0) -> Color:
	return ModelStyle.glow(Palette.shade(Palette.color(key), k))


static func _b(kit: MeshKit, xf: Transform3D, at: Vector3, half: Vector3, col: Color) -> void:
	S.box(kit, xf, at, half, col)


## A cylinder from a to b in the frame.
static func _c(kit: MeshKit, xf: Transform3D, a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, caps: bool = true) -> void:
	kit.cylinder(xf * a, xf * b, r0, r1, sides, col, caps, false)


static func _tri2(kit: MeshKit, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n: Vector3 = (xf.basis * (b - a).cross(c - a)).normalized()
	kit.tri_flat(xf * a, xf * b, xf * c, col, n)
	kit.tri_flat(xf * c, xf * b, xf * a, col, -n)


## A lit window box on the front face z = zf.
static func _win(small: MeshKit, xf: Transform3D, x: float, y: float, zf: float, hx: float, hy: float, key: String = "sun", k: float = 0.6) -> void:
	S.box(small, xf, Vector3(x, y, zf), Vector3(hx, hy, 0.03), _glow(key, k))


## The star board every front carries in its middle, a board in the ride's
## train color, seen from the front.
static func _star(kit: MeshKit, small: MeshKit, xf: Transform3D, x: float, y: float, zf: float, hx: float, hy: float, look: Dictionary) -> void:
	_b(kit, xf, Vector3(x, y, zf), Vector3(hx, hy, 0.07), _m("timber_dark", 0.8))
	_b(kit, xf, Vector3(x, y, zf + 0.08), Vector3(hx - 0.1, hy - 0.1, 0.02), ModelStyle.gloss(look["train_color"] as Color))
	var r: float = minf(hx, hy) * 0.7
	for i: int in 5:
		var a0: float = TAU * float(i) / 5.0 + PI * 0.5
		var a1: float = a0 + TAU / 10.0
		var a2: float = a0 - TAU / 10.0
		var tip: Vector3 = Vector3(x + cos(a0) * r, y + sin(a0) * r, zf + 0.11)
		var l: Vector3 = Vector3(x + cos(a1) * r * 0.42, y + sin(a1) * r * 0.42, zf + 0.11)
		var rr: Vector3 = Vector3(x + cos(a2) * r * 0.42, y + sin(a2) * r * 0.42, zf + 0.11)
		var c: Vector3 = Vector3(x, y, zf + 0.11)
		small.tri_flat(xf * tip, xf * l, xf * c, _g("white"), xf.basis.z)
		small.tri_flat(xf * tip, xf * rr, xf * c, _g("white"), xf.basis.z)


static func build(kit: MeshKit, small: MeshKit, theme: String, xf: Transform3D, look: Dictionary, dims: Dictionary = {}) -> void:
	var d: Dictionary = {"hw": 6.0, "eave": 4.0, "ridge": 5.2}
	d.merge(dims, true)
	match theme:
		"candy":
			_candy(kit, small, xf, look, d)
		"castle":
			_castle(kit, small, xf, look, d)
		"fairground":
			_fair(kit, small, xf, look, d)
		"jungle":
			_jungle(kit, small, xf, look, d)
		"pirate":
			_pirate(kit, small, xf, look, d)
		"space":
			_space(kit, small, xf, look, d)
		"spooky":
			_spooky(kit, small, xf, look, d)
		"western":
			_western(kit, small, xf, look, d)


# CASTLE: a stone wall, a gatehouse with two round towers and a portcullis.
static func _castle(kit: MeshKit, small: MeshKit, xf: Transform3D, look: Dictionary, d: Dictionary) -> void:
	var hw: float = d["hw"]
	var e: float = float(d["eave"]) + 0.5
	var top: float = float(d["ridge"]) + 3.0
	var stone: Color = _m("concrete", 0.88)
	var dark: Color = _m("concrete", 0.7)
	_b(kit, xf, Vector3(0.0, e * 0.5, 0.25), Vector3(hw, e * 0.5, 0.25), stone)
	var n: int = int(hw * 2.0 / 0.9)
	for k: int in n:
		var x: float = lerpf(-hw + 0.3, hw - 0.3, float(k) / float(n - 1))
		if absf(x) > 3.2:
			_b(kit, xf, Vector3(x, e + 0.22, 0.25), Vector3(0.28, 0.22, 0.3), stone)
	for sx: float in [-1.0, 1.0]:
		for k: int in 2:
			var x: float = sx * (3.8 + float(k) * 1.2)
			_b(small, xf, Vector3(x, e * 0.55, 0.5), Vector3(0.07, 0.4, 0.03), _glow("sun", 0.55))
		# The two round towers.
		var tx: float = sx * 2.6
		_c(kit, xf, Vector3(tx, 0.0, 1.0), Vector3(tx, top, 1.0), 1.4, 1.25, 10, stone, false)
		_c(kit, xf, Vector3(tx, top, 1.0), Vector3(tx, top + 0.18, 1.0), 1.65, 1.65, 10, dark)
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0 + 0.2
			_b(kit, xf, Vector3(tx + cos(a) * 1.55, top + 0.45, 1.0 + sin(a) * 1.55), Vector3(0.22, 0.28, 0.22), stone)
		_c(kit, xf, Vector3(tx, top + 0.18, 1.0), Vector3(tx, top + 2.4, 1.0), 1.4, 0.0, 10, _m("red" if sx > 0.0 else "royal"))
		_c(kit, xf, Vector3(tx, top + 2.4, 1.0), Vector3(tx, top + 3.4, 1.0), 0.03, 0.03, 4, _m("steel"), false)
		_tri2(small, xf, Vector3(tx, top + 3.4, 1.0), Vector3(tx, top + 3.0, 1.0), Vector3(tx + sx * 0.6, top + 3.2, 1.0), _g("sun"))
		for k: int in 3:
			_win(small, xf, tx, e * 0.5 + float(k) * 1.7, 1.0 + 1.4 + 0.0, 0.1, 0.35)
	# The gate between the towers: a pointed arch, a lit opening, a portcullis.
	_b(kit, xf, Vector3(0.0, e * 0.5, 0.7), Vector3(1.2, e * 0.5, 0.6), stone)
	_b(small, xf, Vector3(0.0, 1.5, 1.32), Vector3(0.95, 1.5, 0.03), _glow("sun", 0.5))
	_tri2(small, xf, Vector3(-0.95, 3.0, 1.34), Vector3(0.95, 3.0, 1.34), Vector3(0.0, 3.9, 1.34), _glow("sun", 0.5))
	for k: int in 7:
		_b(small, xf, Vector3(lerpf(-0.8, 0.8, float(k) / 6.0), 1.6, 1.37), Vector3(0.04, 1.6, 0.03), _m("steel_dark", 0.7))
	for k: int in 4:
		_b(small, xf, Vector3(0.0, 0.5 + float(k) * 0.8, 1.37), Vector3(0.85, 0.04, 0.03), _m("steel_dark", 0.7))
	_b(kit, xf, Vector3(0.0, e + 0.9, 0.7), Vector3(1.7, 1.0, 0.5), stone)
	_star(kit, small, xf, 0.0, e + 1.1, 1.22, 1.15, 0.7, look)
	for k: int in 5:
		_b(kit, xf, Vector3(lerpf(-1.5, 1.5, float(k) / 4.0), e + 2.05, 0.7), Vector3(0.22, 0.2, 0.3), stone)
	for sx: float in [-1.0, 1.0]:
		_tri2(small, xf, Vector3(sx * 1.45, e - 0.1, 1.34), Vector3(sx * 1.05, e - 0.1, 1.34), Vector3(sx * 1.25, e - 1.6, 1.34), _g("red" if sx > 0.0 else "royal"))


# PIRATE: planked hull wall with portholes and cannons, and a ship's bow
# breaking through it, with a mast, sail and flag.
static func _pirate(kit: MeshKit, small: MeshKit, xf: Transform3D, look: Dictionary, d: Dictionary) -> void:
	var hw: float = d["hw"]
	var e: float = float(d["eave"]) + 0.5
	var top: float = float(d["ridge"]) + 3.2
	for k: int in 6:
		var y: float = 0.3 + float(k) * (e / 6.0)
		_b(kit, xf, Vector3(0.0, y + e / 12.0, 0.25), Vector3(hw, e / 12.0 - 0.01, 0.25), _m("timber_dark", 0.85 if k % 2 == 0 else 1.15))
	for sx: float in [-1.0, 1.0]:
		for k: int in 2:
			var x: float = sx * (3.6 + float(k) * 1.5)
			_c(small, xf, Vector3(x, 1.0, 0.4), Vector3(x, 1.0, 0.4), 0.0, 0.0, 3, Color.WHITE, false)
			kit.cylinder(xf * Vector3(x, 1.4, 0.45), xf * Vector3(x, 1.4, 0.55), 0.28, 0.28, 8, _g("white"), true, false)
			kit.cylinder(xf * Vector3(x, 1.4, 0.54), xf * Vector3(x, 1.4, 0.6), 0.19, 0.19, 8, _glow("sun", 0.6), true, false)
			_c(kit, xf, Vector3(x, 2.5, 0.35), Vector3(x, 2.55, 1.2), 0.2, 0.26, 8, _m("steel_dark", 0.8))
	# The bow: five plank courses from the keel up. Each is a pointed U seen
	# from above, short and narrow at the bottom, longer and wider at the top,
	# so the hull flares out and up to a curved stem.
	var courses: int = 5
	var dh: float = (e + 0.2) / float(courses)
	var tip: Vector3 = Vector3.ZERO
	var prev_tip: Vector3 = Vector3.ZERO
	var gold: Color = ModelStyle.metal(Palette.color("gold"))
	for i: int in courses:
		var f: float = float(i)
		var w: float = 1.6 + 0.2 * f
		var blen: float = 2.8 + 0.65 * f
		var y0: float = 0.3 + f * dh
		var y1: float = y0 + dh
		var col: Color = _m("timber_dark", 0.55 + 0.06 * f) if i < 2 else _m("timber", 0.8 + 0.07 * f)
		if i == 1:
			col = _m("red", 0.85)
		for sx: float in [-1.0, 1.0]:
			var seg: int = 6
			for j: int in seg:
				var t0: float = float(j) / float(seg)
				var t1: float = float(j + 1) / float(seg)
				var p0: Vector2 = Vector2(sx * w * (1.0 - pow(t0, 1.7)), blen * pow(t0, 0.7))
				var p1: Vector2 = Vector2(sx * w * (1.0 - pow(t1, 1.7)), blen * pow(t1, 0.7))
				p0.y += 0.4
				p1.y += 0.4
				var dd: Vector2 = p1 - p0
				var nrm: Vector3 = Vector3(dd.y, 0.0, -dd.x).normalized()
				if nrm.x * sx < 0.0:
					nrm = -nrm
				var shade: float = 1.0 if (j + i) % 2 == 0 else 0.9
				var cc: Color = Color(col.r * shade, col.g * shade, col.b * shade, col.a)
				var q0: Vector3 = Vector3(p0.x, y0, p0.y)
				var q1: Vector3 = Vector3(p1.x, y0, p1.y)
				var q2: Vector3 = Vector3(p1.x, y1, p1.y)
				var q3: Vector3 = Vector3(p0.x, y1, p0.y)
				var wn: Vector3 = (xf.basis * nrm).normalized()
				kit.quad_flat(xf * q0, xf * q1, xf * q2, xf * q3, cc, wn)
				kit.quad_flat(xf * q3, xf * q2, xf * q1, xf * q0, cc, -wn)
				if i == courses - 1:
					# The deck and the gold rail along the top edge.
					var c0: Vector3 = Vector3(0.0, y1, 0.4)
					kit.quad_flat(xf * c0, xf * q3, xf * q2, xf * c0, _m("timber", 1.3), xf.basis.y)
					kit.quad_flat(xf * c0, xf * q2, xf * q3, xf * c0, _m("timber", 1.3), -xf.basis.y)
					_c(kit, xf, q3 + Vector3(0.0, 0.3, 0.0), q2 + Vector3(0.0, 0.3, 0.0), 0.07, 0.07, 5, gold, false)
					if j % 2 == 0:
						_c(kit, xf, q3, q3 + Vector3(0.0, 0.3, 0.0), 0.05, 0.05, 4, gold, false)
				if i == 3 and j == 1:
					var mid: Vector3 = (q0 + q2) * 0.5 + nrm * 0.02
					kit.cylinder(xf * mid, xf * (mid + nrm * 0.12), 0.3, 0.3, 10, _m("steel_dark", 0.7), true, false)
					kit.cylinder(xf * (mid + nrm * 0.1), xf * (mid + nrm * 0.17), 0.22, 0.22, 10, _glow("sun", 0.9), true, false)
		var this_tip: Vector3 = Vector3(0.0, y1, blen + 0.4)
		if i > 0:
			_c(kit, xf, prev_tip, this_tip, 0.11, 0.11, 6, _m("timber_dark", 0.5))
		else:
			_c(kit, xf, Vector3(0.0, 0.3, 0.4), this_tip, 0.11, 0.11, 6, _m("timber_dark", 0.5))
		prev_tip = this_tip
		tip = this_tip
	# The bowsprit points forward and up from the stem.
	_c(kit, xf, tip, tip + Vector3(0.0, 1.1, 2.6), 0.14, 0.06, 6, _m("timber_dark"))
	kit.sphere(xf * (tip + Vector3(0.0, -0.45, 0.25)), 0.32, ModelStyle.metal(Palette.color("gold")), 8, 5, true)
	# The mast through the middle, a square sail and the flag with a skull.
	_c(kit, xf, Vector3(0.0, 0.5, 0.6), Vector3(0.0, top + 1.8, 0.6), 0.2, 0.14, 7, _m("timber_dark", 0.9))
	_b(kit, xf, Vector3(0.0, top - 0.2, 0.7), Vector3(1.9, 0.07, 0.07), _m("timber_dark"))
	_tri2(kit, xf, Vector3(-1.9, top - 0.25, 0.7), Vector3(1.9, top - 0.25, 0.7), Vector3(1.3, e + 1.7, 1.1), _m("white", 0.95))
	_tri2(kit, xf, Vector3(-1.9, top - 0.25, 0.7), Vector3(-1.3, e + 1.7, 1.1), Vector3(1.3, e + 1.7, 1.1), _m("white", 0.9))
	_b(kit, xf, Vector3(0.6, top + 1.35, 0.62), Vector3(0.7, 0.4, 0.03), _g("rubber"))
	_b(small, xf, Vector3(0.0, top - 1.2, 0.9), Vector3(1.3, 0.22, 0.03), _m("red"))
	_tri2(small, xf, Vector3(-1.0, top - 0.9, 0.95), Vector3(1.0, top - 0.9, 0.95), Vector3(0.0, top - 2.1, 0.95), _m("red"))
	_b(small, xf, Vector3(0.6, top + 1.45, 0.66), Vector3(0.15, 0.12, 0.01), _g("white"))
	_b(small, xf, Vector3(0.6, top + 1.2, 0.66), Vector3(0.28, 0.025, 0.01), _g("white"))
	_star(kit, small, xf, 0.0, e + 0.2, 0.52, 1.0, 0.45, look)
	for sx: float in [-1.0, 1.0]:
		_b(small, xf, Vector3(sx * 2.2, e + 0.3, 0.6), Vector3(0.05, 0.3, 0.05), _glow("orange", 0.8))
		kit.sphere(xf * Vector3(sx * 2.2, e + 0.7, 0.6), 0.16, _glow("orange", 0.9), 6, 4, true)


# SPACE: panelled hull wall, a rocket on its pad with a gantry, a radar dish.
static func _space(kit: MeshKit, small: MeshKit, xf: Transform3D, look: Dictionary, d: Dictionary) -> void:
	var hw: float = d["hw"]
	var e: float = float(d["eave"]) + 0.5
	var top: float = float(d["ridge"]) + 3.6
	var metal: Color = ModelStyle.metal(Palette.color("steel"))
	_b(kit, xf, Vector3(0.0, e * 0.5, 0.25), Vector3(hw, e * 0.5, 0.25), ModelStyle.metal(Palette.shade(Palette.color("steel_dark"), 1.2)))
	for k: int in 9:
		var x: float = lerpf(-hw + 0.7, hw - 0.7, float(k) / 8.0)
		_b(kit, xf, Vector3(x, e * 0.5, 0.52), Vector3(0.5, e * 0.45, 0.03), ModelStyle.metal(Palette.shade(Palette.color("steel"), 0.9 + 0.1 * float(k % 2))))
		_b(small, xf, Vector3(x, e * 0.3, 0.56), Vector3(0.38, 0.05, 0.02), _glow("sky" if k % 2 == 0 else "violet", 0.9))
		_b(small, xf, Vector3(x, e * 0.75, 0.56), Vector3(0.38, 0.05, 0.02), _glow("sky" if k % 2 == 1 else "violet", 0.9))
	_b(kit, xf, Vector3(0.0, 0.2, 1.4), Vector3(2.2, 0.2, 1.4), _m("steel_dark"))
	_c(small, xf, Vector3(0.0, 0.42, 1.4), Vector3(0.0, 0.44, 1.4), 1.9, 1.9, 14, _glow("sky", 0.6), true)
	# The rocket: body, nose, three fins, windows, a glowing nozzle.
	_c(kit, xf, Vector3(0.0, 0.7, 1.4), Vector3(0.0, top, 1.4), 0.95, 0.95, 12, _g("white"), false)
	_c(kit, xf, Vector3(0.0, top, 1.4), Vector3(0.0, top + 2.4, 1.4), 0.95, 0.0, 12, _g("red"))
	_c(kit, xf, Vector3(0.0, top * 0.6, 1.4), Vector3(0.0, top * 0.62, 1.4), 0.98, 0.98, 12, _g("royal"), false)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + 0.5
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		_tri2(kit, xf, Vector3(0.0, 0.9, 1.4) + out * 0.9, Vector3(0.0, 3.2, 1.4) + out * 0.9, Vector3(0.0, 0.9, 1.4) + out * 2.0, _g("red"))
	for k: int in 2:
		var y: float = top * (0.4 + 0.18 * float(k))
		kit.sphere(xf * Vector3(0.0, y, 2.2), 0.3, _glow("sky", 0.8), 8, 5, true, Vector3(1.0, 1.0, 0.4))
	_c(small, xf, Vector3(0.0, 0.3, 1.4), Vector3(0.0, 0.7, 1.4), 0.5, 0.35, 8, _glow("orange"), true)
	# The gantry beside the rocket.
	for sz: float in [-1.0, 1.0]:
		_b(kit, xf, Vector3(2.7, top * 0.45, 1.4 + sz * 0.4), Vector3(0.07, top * 0.45, 0.07), _m("steel_dark"))
	for k: int in 6:
		_b(small, xf, Vector3(2.7, 0.5 + float(k) * top / 7.0, 1.4), Vector3(0.05, 0.04, 0.45), _m("steel_dark"))
	_b(small, xf, Vector3(2.0, top * 0.55, 1.4), Vector3(0.7, 0.05, 0.05), _m("steel_dark"))
	# The radar dish and the star board on the left wing.
	_c(kit, xf, Vector3(-4.3, e, 0.6), Vector3(-4.3, e + 1.5, 0.6), 0.1, 0.1, 5, metal, false)
	_c(kit, xf, Vector3(-4.3, e + 1.5, 0.6), Vector3(-4.3, e + 2.3, 1.5), 0.0, 1.7, 12, ModelStyle.metal(Palette.color("white")))
	_c(small, xf, Vector3(-4.3, e + 2.28, 1.48), Vector3(-4.3, e + 2.3, 1.5), 1.2, 1.2, 12, _glow("sky", 0.5), true)
	kit.sphere(xf * Vector3(-4.3, e + 1.95, 1.0), 0.14, _glow("red"), 6, 4, true)
	_star(kit, small, xf, 4.2, e - 0.7, 0.56, 1.0, 0.45, look)


# CANDY: a gingerbread front with icing, giant lollipops, gumdrops, candy canes.
static func _candy(kit: MeshKit, small: MeshKit, xf: Transform3D, look: Dictionary, d: Dictionary) -> void:
	var hw: float = d["hw"]
	var e: float = float(d["eave"]) + 0.5
	var top: float = float(d["ridge"]) + 2.6
	var ginger: Color = _m("timber", 1.0)
	_b(kit, xf, Vector3(0.0, e * 0.5, 0.3), Vector3(hw, e * 0.5, 0.3), ginger)
	# Icing along the top edge, drips below it.
	var n: int = int(hw * 2.0 / 0.55)
	for k: int in n:
		var x: float = lerpf(-hw + 0.25, hw - 0.25, float(k) / float(n - 1))
		kit.sphere(xf * Vector3(x, e + 0.05, 0.4), 0.3, _m("white", 0.98), 6, 3, true, Vector3(1.0, 0.7, 1.0))
		if k % 2 == 0:
			_tri2(small, xf, Vector3(x - 0.2, e - 0.05, 0.62), Vector3(x + 0.2, e - 0.05, 0.62), Vector3(x, e - 0.5 - 0.15 * float(k % 3), 0.62), _m("white", 0.98))
	# Gumdrop windows and cookie doors on the wings.
	var keys: Array[String] = ["red", "sun", "mint", "sky", "magenta", "orange"]
	for sx: float in [-1.0, 1.0]:
		for k: int in 2:
			var x: float = sx * (3.7 + float(k) * 1.5)
			_b(kit, xf, Vector3(x, 2.0, 0.62), Vector3(0.5, 0.62, 0.05), _m("white", 0.96))
			_b(small, xf, Vector3(x, 2.0, 0.68), Vector3(0.38, 0.5, 0.02), _glow(keys[(k + (1 if sx > 0.0 else 0)) % 6], 0.8))
		for k: int in 3:
			kit.sphere(xf * Vector3(sx * (1.4 + float(k) * 0.9), 0.3, 0.9 + float(k % 2) * 0.3), 0.28, _g(keys[(k * 2 + 1) % 6]), 7, 4, true)
	# The frosted gable in the middle, three tiers, with a heart door.
	for t: int in 3:
		var wdt: float = 3.0 - float(t) * 0.8
		var y0: float = e + float(t) * 1.2
		_b(kit, xf, Vector3(0.0, y0 + 0.6, 0.5), Vector3(wdt, 0.6, 0.45), _m("pink", 1.1 - 0.08 * float(t)))
		for k: int in 7:
			kit.sphere(xf * Vector3(lerpf(-wdt, wdt, float(k) / 6.0), y0 + 1.25, 0.75), 0.22, _m("white", 0.98), 6, 3, true)
	_b(kit, xf, Vector3(0.0, 1.4, 0.55), Vector3(1.2, 1.4, 0.35), _m("timber", 0.8))
	_b(small, xf, Vector3(0.0, 1.4, 0.92), Vector3(0.85, 1.1, 0.02), _glow("pink", 0.9))
	_star(kit, small, xf, 0.0, e + 0.6, 0.98, 1.4, 0.45, look)
	# Candy cane pillars at the edges of the middle and giant lollipops above.
	for sx: float in [-1.0, 1.0]:
		for k: int in 8:
			_b(kit, xf, Vector3(sx * 3.3, 0.3 + float(k) * 0.55, 1.0), Vector3(0.17, 0.28, 0.17), _g("red") if k % 2 == 0 else _g("white"))
		_c(kit, xf, Vector3(sx * 4.4, e, 0.8), Vector3(sx * 4.4, top - 0.4, 0.8), 0.08, 0.08, 5, _m("white"), false)
		_c(small, xf, Vector3(sx * 4.4, top - 0.4, 0.8), Vector3(sx * 4.4, top - 0.3, 0.8), 0.0, 0.0, 3, Color.WHITE, false)
	var lol: Array[String] = ["magenta", "sky", "sun", "mint", "orange"]
	for k: int in 5:
		var x: float = lerpf(-4.6, 4.6, float(k) / 4.0)
		var y: float = top + 0.4 + (0.9 if k % 2 == 0 else 0.0) - (0.0 if absf(x) < 2.0 else 0.4)
		_c(kit, xf, Vector3(x, e + 1.5, 0.5), Vector3(x, y, 0.5), 0.06, 0.06, 5, _m("white"), false)
		kit.cylinder(xf * Vector3(x, y, 0.35), xf * Vector3(x, y, 0.6), 0.75, 0.75, 12, _g(lol[k]), true, false)
		kit.cylinder(xf * Vector3(x, y, 0.55), xf * Vector3(x, y, 0.66), 0.45, 0.45, 12, _g(lol[(k + 2) % 5]), true, false)
		kit.cylinder(xf * Vector3(x, y, 0.62), xf * Vector3(x, y, 0.72), 0.18, 0.18, 8, _g("white"), true, false)


# JUNGLE: a stepped stone temple front with a big mask, leaves and torches.
static func _jungle(kit: MeshKit, small: MeshKit, xf: Transform3D, look: Dictionary, d: Dictionary) -> void:
	var hw: float = d["hw"]
	var e: float = float(d["eave"]) + 0.5
	var top: float = float(d["ridge"]) + 3.2
	var stone: Color = _m("rock", 0.9)
	var moss: Color = _m("leaf", 0.7)
	for t: int in 4:
		var wdt: float = hw - float(t) * 0.9
		var h: float = 1.0 + float(t) * 0.0
		_b(kit, xf, Vector3(0.0, (float(t) + 0.5) * (e / 3.5), 0.25 + float(t) * 0.0), Vector3(wdt, e / 7.0, 0.25 + float(3 - t) * 0.22), _m("rock", 0.8 + 0.07 * float(t)))
	# The mask block in the middle, a face with glowing eyes and teeth.
	_b(kit, xf, Vector3(0.0, e + 1.1, 0.8), Vector3(2.0, 2.0, 0.6), _m("rock", 0.95))
	_b(kit, xf, Vector3(0.0, e + 3.1, 0.7), Vector3(1.5, 0.12, 0.5), _m("rock", 0.8))
	_b(kit, xf, Vector3(0.0, e + 1.15, 1.45), Vector3(1.7, 1.7, 0.12), _m("rock", 1.05))
	for sx: float in [-1.0, 1.0]:
		_b(small, xf, Vector3(sx * 0.7, e + 1.75, 1.6), Vector3(0.38, 0.22, 0.03), _glow("orange", 0.95))
		_b(small, xf, Vector3(sx * 0.7, e + 1.95, 1.62), Vector3(0.4, 0.05, 0.03), _m("rock", 0.6))
		_b(kit, xf, Vector3(sx * 0.18, e + 1.1, 1.6), Vector3(0.1, 0.3, 0.1), _m("rock", 0.8))
	_b(small, xf, Vector3(0.0, e + 0.45, 1.58), Vector3(1.0, 0.3, 0.03), _m("rubber"))
	for k: int in 5:
		_b(small, xf, Vector3(lerpf(-0.8, 0.8, float(k) / 4.0), e + 0.62, 1.62), Vector3(0.1, 0.12, 0.03), _m("white", 0.95))
	_star(kit, small, xf, 0.0, e + 2.6, 1.5, 1.0, 0.4, look)
	# A headdress of big leaves rising over the roof, and leaves on the wings.
	for k: int in 9:
		var a: float = lerpf(-1.25, 1.25, float(k) / 8.0)
		var base: Vector3 = Vector3(a * 1.3, e + 3.2, 0.7)
		var tip: Vector3 = Vector3(a * 3.0, top + 2.0 + 0.5 * cos(a * 2.0), 0.9 + (0.4 if k % 2 == 0 else 0.0))
		_tri2(kit, xf, base + Vector3(-0.3, 0.0, 0.0), base + Vector3(0.3, 0.0, 0.0), tip, _m("leaf", 0.75 + 0.07 * float(k % 3)))
	for sx: float in [-1.0, 1.0]:
		for k: int in 4:
			var x: float = sx * (3.3 + float(k) * 0.7)
			_tri2(kit, xf, Vector3(x - 0.25, e * 0.95, 0.7), Vector3(x + 0.25, e * 0.95, 0.7), Vector3(x + sx * 0.3, e * 0.95 - 1.2 - 0.3 * float(k % 2), 0.9), moss)
		# A torch each side of the mask.
		_c(kit, xf, Vector3(sx * 2.6, 0.0, 1.0), Vector3(sx * 2.6, 2.6, 1.0), 0.12, 0.1, 6, _m("timber_dark"), false)
		kit.sphere(xf * Vector3(sx * 2.6, 2.8, 1.0), 0.28, _glow("orange"), 7, 4, true, Vector3(1.0, 1.4, 1.0))
		kit.sphere(xf * Vector3(sx * 4.6, e + 0.7, 0.55), 0.7, _m("leaf", 0.8), 7, 4, true, Vector3(1.0, 0.8, 1.0))


# SPOOKY: a crooked house gable with lit eyes, a mouth door, bats and a moon.
static func _spooky(kit: MeshKit, small: MeshKit, xf: Transform3D, look: Dictionary, d: Dictionary) -> void:
	var hw: float = d["hw"]
	var e: float = float(d["eave"]) + 0.5
	var top: float = float(d["ridge"]) + 3.4
	var board: Color = _m("rubber", 1.7)
	for k: int in 12:
		var x: float = lerpf(-hw + 0.25, hw - 0.25, float(k) / 11.0)
		var h: float = e + 0.2 * sin(float(k) * 1.7) + (0.5 if k % 3 == 0 else 0.0)
		_b(kit, xf, Vector3(x, h * 0.5, 0.25), Vector3(0.28, h * 0.5, 0.2), _m("rubber", 1.4 + 0.2 * float(k % 3)))
	for sx: float in [-1.0, 1.0]:
		_b(small, xf, Vector3(sx * 4.2, 2.0, 0.5), Vector3(0.45, 0.6, 0.03), _glow("orange", 0.8))
		_b(small, xf, Vector3(sx * 4.2, 2.0, 0.52), Vector3(0.03, 0.6, 0.03), _m("rubber"))
		kit.sphere(xf * Vector3(sx * 5.2, 0.3, 0.9), 0.4, _glow("orange", 0.9), 7, 4, true)
	# The crooked house in the middle: leaning body, a bent roof, a chimney.
	var lean: float = 0.5
	var pts: Array[Vector3] = [Vector3(-2.2, 0.0, 0.5), Vector3(2.2, 0.0, 0.5), Vector3(2.2 + lean, e + 2.4, 0.5), Vector3(-2.2 + lean, e + 2.4, 0.5)]
	kit.quad_flat(xf * pts[0], xf * pts[1], xf * pts[2], xf * pts[3], _m("violet", 0.32), xf.basis.z)
	kit.quad_flat(xf * pts[3], xf * pts[2], xf * pts[1], xf * pts[0], _m("violet", 0.32), -xf.basis.z)
	_tri2(kit, xf, Vector3(-2.6 + lean, e + 2.4, 0.5), Vector3(2.6 + lean, e + 2.4, 0.5), Vector3(0.6 + lean, top + 2.0, 0.5), _m("violet", 0.2))
	_tri2(kit, xf, Vector3(-2.6 + lean, e + 2.4, 0.5), Vector3(0.6 + lean, top + 2.0, 0.5), Vector3(-0.3 + lean, top + 2.6, 0.5), _m("violet", 0.16))
	_b(kit, xf, Vector3(2.0 + lean, top + 0.6, 0.5), Vector3(0.35, 0.9, 0.35), _m("rubber", 1.5))
	_b(kit, xf, Vector3(0.0, e + 2.45, 0.9), Vector3(2.8, 0.15, 0.7), _m("rubber", 1.3))
	# Eyes: two lit windows with angry brows, a door mouth with teeth.
	for sx: float in [-1.0, 1.0]:
		var ex: float = sx * 1.0 + lean * 0.6
		_b(kit, xf, Vector3(ex, e + 1.0, 0.62), Vector3(0.62, 0.62, 0.06), _m("rubber"))
		_b(small, xf, Vector3(ex, e + 1.0, 0.7), Vector3(0.5, 0.5, 0.02), _glow("sun", 0.9))
		_tri2(small, xf, Vector3(ex - sx * 0.55, e + 1.65, 0.74), Vector3(ex + sx * 0.55, e + 1.4, 0.74), Vector3(ex + sx * 0.55, e + 1.7, 0.74), _m("rubber"))
		_b(small, xf, Vector3(ex, e + 0.95, 0.74), Vector3(0.1, 0.18, 0.01), _m("rubber"))
	_b(kit, xf, Vector3(lean * 0.3, 1.4, 0.62), Vector3(1.0, 1.4, 0.06), _m("rubber"))
	_b(small, xf, Vector3(lean * 0.3, 1.4, 0.7), Vector3(0.8, 1.2, 0.02), _glow("orange", 0.85))
	for k: int in 5:
		_tri2(small, xf, Vector3(lerpf(-0.75, 0.75, float(k) / 4.0) - 0.12, 2.5, 0.74), Vector3(lerpf(-0.75, 0.75, float(k) / 4.0) + 0.12, 2.5, 0.74), Vector3(lerpf(-0.75, 0.75, float(k) / 4.0), 2.0, 0.74), _m("white", 0.95))
	_star(kit, small, xf, lean * 0.5, e + 3.0, 0.62, 1.2, 0.4, look)
	# A moon, bats, pumpkins.
	kit.cylinder(xf * Vector3(-3.6, top + 1.4, 0.4), xf * Vector3(-3.6, top + 1.4, 0.5), 0.9, 0.9, 14, _glow("sun", 0.9), true, false)
	for k: int in 3:
		var bx: float = -2.0 - float(k) * 0.9
		var by: float = top + 0.8 + float(k % 2) * 0.7
		_tri2(small, xf, Vector3(bx - 0.4, by + 0.15, 0.5), Vector3(bx, by - 0.12, 0.5), Vector3(bx + 0.4, by + 0.15, 0.5), _m("rubber"))
	for k: int in 3:
		kit.sphere(xf * Vector3(lerpf(-2.4, 2.4, float(k) / 2.0), 0.35, 1.2), 0.38, _glow("orange", 0.85), 7, 4, true, Vector3(1.0, 0.85, 1.0))


# WESTERN: a saloon with a stepped false front, balcony, swing doors, a sign.
static func _western(kit: MeshKit, small: MeshKit, xf: Transform3D, look: Dictionary, d: Dictionary) -> void:
	var hw: float = d["hw"]
	var e: float = float(d["eave"]) + 0.5
	var top: float = float(d["ridge"]) + 3.0
	var plank: Color = _m("timber", 1.0)
	_b(kit, xf, Vector3(0.0, e * 0.5, 0.25), Vector3(hw, e * 0.5, 0.25), plank)
	for k: int in 11:
		_b(small, xf, Vector3(lerpf(-hw + 0.3, hw - 0.3, float(k) / 10.0), e * 0.5, 0.52), Vector3(0.015, e * 0.48, 0.015), _m("timber_dark"))
	# The stepped false front in the middle.
	_b(kit, xf, Vector3(0.0, e + 0.9, 0.35), Vector3(3.4, 0.9, 0.3), plank)
	_b(kit, xf, Vector3(0.0, e + 2.2, 0.35), Vector3(2.4, 0.45, 0.3), _m("timber", 1.1))
	_b(kit, xf, Vector3(0.0, e + 3.0, 0.35), Vector3(1.4, 0.45, 0.3), plank)
	_b(kit, xf, Vector3(0.0, e + 3.55, 0.35), Vector3(0.8, 0.2, 0.3), _m("timber", 1.1))
	_star(kit, small, xf, 0.0, e + 1.9, 0.68, 2.0, 0.55, look)
	_b(kit, xf, Vector3(0.0, e + 0.1, 0.8), Vector3(3.6, 0.1, 0.8), _m("timber_dark"))
	# The porch roof and posts, a balcony rail, lit windows.
	_b(kit, xf, Vector3(0.0, 2.6, 1.3), Vector3(hw - 0.4, 0.07, 1.2), _m("timber", 0.9))
	for sx: float in [-1.0, 1.0]:
		for k: int in 3:
			_b(kit, xf, Vector3(sx * (1.4 + float(k) * 1.6), 1.3, 2.4), Vector3(0.09, 1.3, 0.09), _m("timber_dark"))
	_b(kit, xf, Vector3(0.0, 0.8, 2.4), Vector3(hw - 0.5, 0.05, 0.05), _m("timber_dark"))
	for k: int in 17:
		_b(small, xf, Vector3(lerpf(-hw + 0.7, hw - 0.7, float(k) / 16.0), 0.4, 2.4), Vector3(0.03, 0.4, 0.03), _m("timber_dark"))
	for k: int in 10:
		_b(small, xf, Vector3(lerpf(-1.6, 1.6, float(k) / 9.0), e + 0.45, 0.95), Vector3(0.03, 0.4, 0.03), _m("timber_dark"))
	_b(small, xf, Vector3(0.0, e + 0.4, 0.95), Vector3(1.7, 0.03, 0.03), _m("timber_dark"))
	for sx: float in [-1.0, 1.0]:
		_b(kit, xf, Vector3(sx * 0.45, 1.0, 0.55), Vector3(0.45, 0.55, 0.04), _m("timber_dark", 0.8))
		_win(small, xf, sx * 3.5, e * 0.62, 0.55, 0.6, 0.6)
		_win(small, xf, sx * 4.8, e * 0.62, 0.55, 0.6, 0.6)
		_b(small, xf, Vector3(sx * 3.5, e * 0.62, 0.56), Vector3(0.02, 0.62, 0.02), _m("timber_dark"))
		_win(small, xf, sx * 1.5, e + 0.9, 0.67, 0.35, 0.45, "orange", 0.8)
		kit.cylinder(xf * Vector3(sx * 5.1, 0.0, 1.5), xf * Vector3(sx * 5.1, 0.65, 1.5), 0.4, 0.4, 8, _m("timber", 0.8), true, false)
	kit.cylinder(xf * Vector3(-2.8, 1.1, 0.55), xf * Vector3(-2.8, 1.1, 0.62), 0.5, 0.5, 12, _m("timber_dark"), true, false)
	_b(small, xf, Vector3(0.0, 1.55, 0.55), Vector3(1.0, 0.05, 0.02), _glow("sun", 0.7))


# FAIRGROUND: a big show front with striped canvas wings, a wheel arch of
# bulbs, gold finials, a star board and a ticket booth.
static func _fair(kit: MeshKit, small: MeshKit, xf: Transform3D, look: Dictionary, d: Dictionary) -> void:
	var hw: float = d["hw"]
	var e: float = float(d["eave"]) + 0.5
	var top: float = float(d["ridge"]) + 3.4
	var n: int = int(hw * 2.0 / 0.6)
	for k: int in n:
		var x: float = lerpf(-hw + 0.3, hw - 0.3, float(k) / float(n - 1))
		_b(kit, xf, Vector3(x, e * 0.5, 0.25), Vector3(0.31, e * 0.5, 0.2), _g("red") if k % 2 == 0 else _g("white"))
		if absf(x) > 3.0:
			# A scalloped valance in the same colors along the top.
			_tri2(kit, xf, Vector3(x - 0.3, e, 0.5), Vector3(x + 0.3, e, 0.5), Vector3(x, e - 0.55, 0.5), _g("red") if k % 2 == 0 else _g("white"))
	for sx: float in [-1.0, 1.0]:
		for k: int in 6:
			var x: float = sx * (3.3 + float(k) * 0.5)
			small.box(Transform3D(xf.basis, xf * Vector3(x, e + 0.12, 0.45)), Vector3(0.07, 0.07, 0.07), _glow("bulb" if k % 2 == 0 else "orange"), 0.0)
	# The middle: a tall front with a round window made of bulbs.
	_b(kit, xf, Vector3(0.0, (e + 3.0) * 0.5, 0.5), Vector3(3.0, (e + 3.0) * 0.5, 0.4), _m("navy", 1.1))
	_b(kit, xf, Vector3(0.0, e + 3.05, 0.5), Vector3(3.2, 0.15, 0.5), _m("gold", 0.9))
	var cy: float = e + 0.6
	kit.cylinder(xf * Vector3(0.0, cy, 0.9), xf * Vector3(0.0, cy, 1.0), 1.7, 1.7, 16, _g("red"), true, false)
	kit.cylinder(xf * Vector3(0.0, cy, 0.98), xf * Vector3(0.0, cy, 1.08), 1.35, 1.35, 16, _g("white"), true, false)
	kit.cylinder(xf * Vector3(0.0, cy, 1.06), xf * Vector3(0.0, cy, 1.16), 1.0, 1.0, 16, _g("navy"), true, false)
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0
		small.box(Transform3D(xf.basis, xf * Vector3(cos(a) * 1.55, cy + sin(a) * 1.55, 1.12)), Vector3(0.08, 0.08, 0.08), _glow("bulb" if k % 2 == 0 else "red"), 0.0)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		_b(small, xf, Vector3(cos(a) * 0.5, cy + sin(a) * 0.5, 1.2), Vector3(0.03, 0.03, 0.01), _g("gold"))
	_star(kit, small, xf, 0.0, cy, 1.24, 0.75, 0.75, look)
	# Pillars with finials and a ticket booth with a striped roof.
	for sx: float in [-1.0, 1.0]:
		_c(kit, xf, Vector3(sx * 3.2, 0.0, 0.9), Vector3(sx * 3.2, e + 3.3, 0.9), 0.28, 0.24, 8, _g("gold", 0.9), false)
		kit.sphere(xf * Vector3(sx * 3.2, e + 3.7, 0.9), 0.38, _glow("bulb"), 8, 5, true)
		for k: int in 7:
			small.box(Transform3D(xf.basis, xf * Vector3(sx * 3.5, 0.6 + float(k) * (e + 2.4) / 7.0, 1.0)), Vector3(0.06, 0.06, 0.06), _glow("bulb" if k % 2 == 0 else "orange"), 0.0)
		_b(kit, xf, Vector3(sx * 4.9, 0.9, 1.0), Vector3(0.65, 0.9, 0.6), _g("white"))
		_b(small, xf, Vector3(sx * 4.9, 1.1, 1.62), Vector3(0.4, 0.3, 0.02), _glow("sun", 0.7))
		for k: int in 4:
			_b(kit, xf, Vector3(sx * 4.9 + (float(k) - 1.5) * 0.33, 2.05, 1.0), Vector3(0.17, 0.12, 0.7), _g("red") if k % 2 == 0 else _g("white"))
	for k: int in 2:
		_b(small, xf, Vector3(0.0, 0.35 + float(k) * 0.4, 0.95), Vector3(1.5 - 0.3 * float(k), 0.05, 0.4), _glow("bulb" if k == 0 else "orange", 0.8))


## Where the three-tile front stands along a station of `length` tiles, given
## the tile indexes (0 at the station's first tile) of the gates on the
## guests' side. Returns {"c": middle tile index, "free": true when no gate
## stands under it}. First choice: three free tiles, nearest the middle.
## Second: a gate only under an outer wing tile. If neither exists, c is the
## middle and free is false (the caller draws the flat, tight front).
static func slide(length: int, gates: Array[int]) -> Dictionary:
	var mid: int = length / 2
	var order: Array[int] = []
	for d: int in length:
		for sgn: int in [1, -1]:
			var c: int = mid + sgn * d
			if c >= 1 and c <= length - 2 and not order.has(c):
				order.append(c)
	for c: int in order:
		if not gates.has(c - 1) and not gates.has(c) and not gates.has(c + 1):
			return {"c": c, "free": true}
	for c: int in order:
		if not gates.has(c):
			return {"c": c, "free": true}
	return {"c": mid, "free": false}
