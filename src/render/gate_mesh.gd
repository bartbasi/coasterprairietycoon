# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride entrances and exits. Origin at the middle of the gate tile on the
## deck. Local +Z points away from the ride, toward the path: that is the
## front, where the queue joins.
##
## The entrance is a cheerful arch: candy striped pillars, a red arch with
## bulbs and a lit yellow sign with an arrow pointing in. Its floor is a mat in
## the queue paving color with white chevrons pointing in, and two short rails
## flare open at the front edge like a funnel: the queue starts there. The
## back (toward the ride) is plain.
##
## The exit is simpler and different in shape and color: two mint posts, a
## flat lintel, and a big white arrow on a mint floor plate pointing out.

const TILE_HALF: float = 2.0


## Looks a ride's data can ask for ("gate_look"). "" or an unknown name is the
## circus look, which is the one every ride had before. Each entry: post a,
## post b, arch, bulb color, exit post, exit lintel, ornament.
const LOOKS: Dictionary = {
	"circus": ["#F0353F", "#FFFFFF", "#F0353F", "#FFE9A8", "#4EDBA6", "#12B5B0", ""],
	"pirate": ["#6E4530", "#C9A16A", "#4A2F22", "#FFD27A", "#8A5A3A", "#3A2A44", "flag"],
	"space": ["#C9D4E0", "#38B6FF", "#5B6B8A", "#7DF3FF", "#9FB2C8", "#38B6FF", "ring"],
	"garden": ["#3FA34D", "#FFFFFF", "#2E8B57", "#FF8FC4", "#8FD36A", "#3FA34D", "bloom"],
	"thrill": ["#FFD02E", "#22305C", "#FFD02E", "#FF5A3C", "#FFD02E", "#22305C", "bolt"],
	"water": ["#2B5BE3", "#FFFFFF", "#12B5B0", "#BFF4FF", "#38B6FF", "#2B5BE3", "buoy"],
}


## The place of a look in LOOKS (the circus look is 0, also for "" and an
## unknown name), for views that keep one mesh per look.
static func look_index(look: String) -> int:
	var i: int = LOOKS.keys().find(look)
	return maxi(i, 0)


## look: a key of LOOKS. The size, place and shape of entrance and exit are the
## same in every look, so a saved park lines up; only colors and the small
## ornament change. The exit stays a flat lintel and the entrance an arch.
static func build(style: ModelStyle, is_exit: bool, look: String = "") -> MeshKit:
	var kit: MeshKit = MeshKit.new()
	var row: Array = LOOKS.get(look, LOOKS["circus"])
	if is_exit:
		_exit(kit, row)
	else:
		_entrance(kit, row)
	return kit


static func _c(hex: String, finish: float) -> Color:
	return Color(Color.html(hex).srgb_to_linear(), finish)


static func _entrance(kit: MeshKit, row: Array) -> void:
	var red: Color = _c(str(row[2]), ModelStyle.FINISH_GLOSS)
	var post_a: Color = _c(str(row[0]), ModelStyle.FINISH_GLOSS)
	var white: Color = _c(str(row[1]), ModelStyle.FINISH_GLOSS)
	var yellow: Color = _c("#FFD02E", ModelStyle.FINISH_GLOSS)
	var gold: Color = _c("#F2B134", ModelStyle.FINISH_METAL)
	var navy: Color = _c("#22305C", ModelStyle.FINISH_GLOSS)
	var bulb: Color = _c(str(row[3]), ModelStyle.FINISH_GLOW)
	var queue: Color = _c("#8FD3E8", ModelStyle.FINISH_MATTE)
	var edge: Color = _c("#FFFFFF", ModelStyle.FINISH_MATTE)
	var z0: float = 0.2
	var px: float = 1.45
	var top: float = 2.9
	# Candy striped pillars on gold feet, with gold balls on top.
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * px
		kit.cylinder(Vector3(x, 0.0, z0), Vector3(x, 0.22, z0), 0.26, 0.24, 8, gold, true, false)
		var bands: int = 6
		for k: int in bands:
			var y0: float = lerpf(0.22, top, float(k) / float(bands))
			var y1: float = lerpf(0.22, top, float(k + 1) / float(bands))
			kit.cylinder(Vector3(x, y0, z0), Vector3(x, y1, z0), 0.17, 0.17, 8, post_a if k % 2 == 0 else white, false, true)
		kit.cylinder(Vector3(x, top, z0), Vector3(x, top + 0.12, z0), 0.22, 0.22, 8, gold, true, false)
		kit.sphere(Vector3(x, top + 0.3, z0), 0.17, gold, 8, 5, true)
	# The arch, with bulbs along it.
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	var n: int = 14
	for i: int in n + 1:
		var a: float = PI * float(i) / float(n)
		var p: Vector3 = Vector3(cos(a) * px, top + 0.06 + sin(a) * 0.95, z0)
		pts.append(p)
		rights.append(Vector3(cos(a) * 0.95, sin(a) * px, 0.0).normalized())
		ups.append(Vector3.BACK)
	kit.sweep(pts, rights, ups, PackedVector2Array([Vector2(-0.12, -0.14), Vector2(0.12, -0.14), Vector2(0.12, 0.14), Vector2(-0.12, 0.14)]), Vector2.ZERO, red, false)
	for i: int in range(1, n):
		var a: float = PI * float(i) / float(n)
		var p: Vector3 = Vector3(cos(a) * (px + 0.15), top + 0.06 + sin(a) * 1.1, z0 + 0.1)
		kit.box(Transform3D(Basis.IDENTITY, p), Vector3(0.06, 0.06, 0.06), bulb, 0.0)
	_ornament(kit, str(row[6]), top, z0, red, white, bulb)
	# The sign: yellow on the front with an arrow pointing in, navy behind.
	var sy: float = top + 0.25
	var sz: float = z0 + 0.16
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, sy, sz)), Vector3(0.82, 0.4, 0.07), yellow)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, sy, sz - 0.1)), Vector3(0.86, 0.44, 0.03), navy, 0.0)
	var f: float = sz + 0.075
	kit.tri_flat(Vector3(0.0, sy - 0.3, f), Vector3(-0.3, sy - 0.02, f), Vector3(0.3, sy - 0.02, f), navy, Vector3.BACK)
	kit.quad_flat(Vector3(-0.11, sy - 0.02, f), Vector3(0.11, sy - 0.02, f), Vector3(0.11, sy + 0.28, f), Vector3(-0.11, sy + 0.28, f), navy, Vector3.BACK)
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0
		var p: Vector3 = Vector3(cos(a) * 0.95, sy + sin(a) * 0.52, sz + 0.06)
		kit.box(Transform3D(Basis.IDENTITY, p), Vector3(0.05, 0.05, 0.05), bulb, 0.0)
	# The floor: a queue colored mat out to the front edge, white side edges
	# and chevrons pointing in.
	var mat_z0: float = -0.6
	var mat_z1: float = TILE_HALF
	kit.block(Vector3(-1.3, 0.0, mat_z0), Vector3(1.3, 0.05, mat_z1), queue, 0.0)
	for sx: float in [-1.0, 1.0]:
		kit.block(Vector3(sx * 1.3 - 0.08, 0.0, mat_z0), Vector3(sx * 1.3 + 0.08, 0.07, mat_z1), edge, 0.0)
	for cz: float in [1.55, 0.85, 0.15]:
		_chevron(kit, cz, -1.0, 0.075, edge)
	# Funnel rails flaring open at the front edge: join the queue here.
	for sx: float in [-1.0, 1.0]:
		var a: Vector3 = Vector3(sx * 1.35, 0.0, 0.75)
		var b: Vector3 = Vector3(sx * 1.85, 0.0, TILE_HALF - 0.05)
		for p: Vector3 in [a, b]:
			kit.cylinder(p, p + Vector3(0.0, 0.95, 0.0), 0.06, 0.06, 6, white, false, false)
			kit.sphere(p + Vector3(0.0, 1.0, 0.0), 0.09, gold, 6, 4, true)
		_rail(kit, a + Vector3(0.0, 0.9, 0.0), b + Vector3(0.0, 0.9, 0.0), 0.045, gold)
		_rail(kit, a + Vector3(0.0, 0.5, 0.0), b + Vector3(0.0, 0.5, 0.0), 0.03, white)
	# A turnstile on the ride side.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.75, 0.45, -1.0)), Vector3(0.12, 0.45, 0.25), navy)
	kit.cylinder(Vector3(0.75, 0.75, -1.0), Vector3(0.3, 0.75, -1.0), 0.03, 0.03, 4, gold, false, false)


static func _exit(kit: MeshKit, row: Array) -> void:
	var mint: Color = _c(str(row[4]), ModelStyle.FINISH_GLOSS)
	var teal: Color = _c(str(row[5]), ModelStyle.FINISH_GLOSS)
	var white: Color = _c("#FFFFFF", ModelStyle.FINISH_MATTE)
	var white_g: Color = _c("#FFFFFF", ModelStyle.FINISH_GLOSS)
	# Two square posts and a flat lintel: no arch, no bulbs.
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 1.3, 1.1, -0.2)), Vector3(0.13, 1.1, 0.13), mint)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.32, -0.2)), Vector3(1.5, 0.14, 0.18), teal)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.32, -0.01)), Vector3(0.6, 0.09, 0.015), white_g, 0.0)
	# A mint plate with a big white arrow pointing out.
	kit.block(Vector3(-1.1, 0.0, -1.2), Vector3(1.1, 0.05, 1.5), mint, 0.0)
	var y: float = 0.06
	kit.tri_flat(Vector3(0.0, y, 1.35), Vector3(-0.75, y, 0.45), Vector3(0.75, y, 0.45), white, Vector3.UP)
	kit.quad_flat(Vector3(-0.28, y, 0.46), Vector3(0.28, y, 0.46), Vector3(0.28, y, -0.95), Vector3(-0.28, y, -0.95), white, Vector3.UP)


## A flat chevron on the floor pointing along dir (-1 in, +1 out).
static func _chevron(kit: MeshKit, cz: float, dir: float, y: float, col: Color) -> void:
	var w: float = 0.85
	var d: float = 0.42 * dir
	var t: float = 0.2
	var tip: Vector3 = Vector3(0.0, y, cz + d)
	var tip_in: Vector3 = Vector3(0.0, y, cz + d - t * dir * 1.4)
	for sx: float in [-1.0, 1.0]:
		var outer: Vector3 = Vector3(sx * w, y, cz)
		var inner: Vector3 = Vector3(sx * w, y, cz - t * dir * 1.4)
		kit.quad_flat(tip, outer, inner, tip_in, col, Vector3.UP)


static func _rail(kit: MeshKit, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	kit.cylinder(a, b, r, r, 5, col, false, false)


## A small shape on the top of the entrance arch that says what the ride is
## about. Inside the gate tile and under the arch's own height.
static func _ornament(kit: MeshKit, kind: String, top: float, z0: float, a: Color, b: Color, glow: Color) -> void:
	var y: float = top + 1.2
	match kind:
		"flag":
			kit.cylinder(Vector3(0.0, y, z0), Vector3(0.0, y + 0.9, z0), 0.04, 0.04, 5, a, false, false)
			kit.tri_flat(Vector3(0.0, y + 0.9, z0), Vector3(0.0, y + 0.45, z0), Vector3(0.7, y + 0.68, z0), b, Vector3.BACK)
			kit.tri_flat(Vector3(0.0, y + 0.9, z0), Vector3(0.0, y + 0.45, z0), Vector3(0.7, y + 0.68, z0), b, Vector3.FORWARD)
		"ring":
			kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, y + 0.5, z0)), 0.55, 0.06, glow, 16, 5)
			kit.sphere(Vector3(0.0, y + 0.5, z0), 0.2, glow, 8, 5, true)
		"bloom":
			for k: int in 5:
				var t: float = TAU * float(k) / 5.0
				kit.sphere(Vector3(cos(t) * 0.3, y + 0.35 + sin(t) * 0.3, z0), 0.16, glow, 6, 4, true)
			kit.sphere(Vector3(0.0, y + 0.35, z0), 0.14, b, 6, 4, true)
		"bolt":
			var pts: PackedVector3Array = PackedVector3Array([Vector3(0.15, y + 1.0, z0), Vector3(-0.3, y + 0.35, z0), Vector3(0.0, y + 0.35, z0), Vector3(-0.15, y - 0.1, z0), Vector3(0.35, y + 0.55, z0), Vector3(0.05, y + 0.55, z0)])
			kit.tri_flat(pts[0], pts[1], pts[2], glow, Vector3.BACK)
			kit.tri_flat(pts[0], pts[2], pts[5], glow, Vector3.BACK)
			kit.tri_flat(pts[5], pts[3], pts[4], glow, Vector3.BACK)
			kit.tri_flat(pts[0], pts[2], pts[1], glow, Vector3.FORWARD)
			kit.tri_flat(pts[0], pts[5], pts[2], glow, Vector3.FORWARD)
			kit.tri_flat(pts[5], pts[4], pts[3], glow, Vector3.FORWARD)
		"buoy":
			kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, y + 0.45, z0)), 0.42, 0.14, a, 14, 6)
			for k: int in 4:
				var t2: float = TAU * (float(k) + 0.5) / 4.0
				kit.box(Transform3D(Basis(Vector3.BACK, t2), Vector3(cos(t2) * 0.42, y + 0.45 + sin(t2) * 0.42, z0)), Vector3(0.1, 0.16, 0.16), b)
