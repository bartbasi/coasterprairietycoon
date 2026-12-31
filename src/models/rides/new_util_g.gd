# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers of ride pack G: lattice towers, faceted rock, glowing lava ribbons,
## gulls and a few colors the shared palette does not carry. Pure mesh code.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")

const LIME: String = "#8ED13F"
const LEAF: String = "#3FA34D"
const DEEP: String = "#1F7A4A"
const RUST: String = "#D9553A"
const CLAY: String = "#B8604A"
const BASALT: String = "#6B4B57"
const BASALT_DARK: String = "#3E2C3A"
const BASALT_LIGHT: String = "#A07A74"
const LAVA: String = "#FF5A1F"
const LAVA_HOT: String = "#FFC12E"
const SAND: String = "#F2D9A4"
const SAND_DARK: String = "#C99A62"
const SMOKE: String = "#E7E1EE"
const SMOKE_DARK: String = "#B9AFC9"


## A square tapering lattice tower from base (its floor center) up by h. The
## legs change color panel by panel (leg_a, leg_b), with a diagonal brace in
## each face of each panel and a thin ring at every level.
static func lattice(kit: MeshKit, base: Vector3, h: float, half0: float, half1: float, panels: int, leg_a: Color, leg_b: Color, brace: Color, ring: Color, leg_r: float = 0.2) -> void:
	for i: int in panels:
		var t0: float = float(i) / float(panels)
		var t1: float = float(i + 1) / float(panels)
		var h0: float = lerpf(half0, half1, t0)
		var h1: float = lerpf(half0, half1, t1)
		var y0: float = base.y + h * t0
		var y1: float = base.y + h * t1
		var col: Color = leg_a if i % 2 == 0 else leg_b
		var r0: float = leg_r * (1.0 - 0.35 * t0)
		var r1: float = leg_r * (1.0 - 0.35 * t1)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				U.tube(kit, Vector3(base.x + sx * h0, y0, base.z + sz * h0), Vector3(base.x + sx * h1, y1, base.z + sz * h1), r0, r1, col, 5, false)
		# Diagonals: each face has one, turning the other way every panel.
		var flip: bool = i % 2 == 1
		for f: int in 4:
			var ax: Vector3 = Vector3.RIGHT if f % 2 == 0 else Vector3.BACK
			var nrm: Vector3 = Vector3.BACK if f % 2 == 0 else Vector3.RIGHT
			var sgn: float = 1.0 if f < 2 else -1.0
			var lo: Vector3 = base + nrm * sgn * h0 + ax * (h0 if not flip else -h0)
			var hi: Vector3 = base + nrm * sgn * h1 + ax * (-h1 if not flip else h1)
			lo.y = y0
			hi.y = y1
			U.tube(kit, lo, hi, r1 * 0.5, r1 * 0.5, brace, 4, false)
	for i2: int in panels + 1:
		var t: float = float(i2) / float(panels)
		var hh: float = lerpf(half0, half1, t)
		var y: float = base.y + h * t
		var c0: Vector3 = Vector3(base.x - hh, y, base.z - hh)
		var c1: Vector3 = Vector3(base.x + hh, y, base.z - hh)
		var c2: Vector3 = Vector3(base.x + hh, y, base.z + hh)
		var c3: Vector3 = Vector3(base.x - hh, y, base.z + hh)
		U.tube(kit, c0, c1, 0.07, 0.07, ring, 4, false)
		U.tube(kit, c1, c2, 0.07, 0.07, ring, 4, false)
		U.tube(kit, c2, c3, 0.07, 0.07, ring, 4, false)
		U.tube(kit, c3, c0, 0.07, 0.07, ring, 4, false)


## A faceted rock cone or spire: radius r0 at y0 narrowing to r1 at y1, the
## sides shaken so no two look alike, colored from c0 (low) to c1 (high).
static func rock(kit: MeshKit, center: Vector3, r0: float, r1: float, y0: float, y1: float, sides: int, rings: int, c0: Color, c1: Color, seed_value: int, shake: float = 0.3, bulge: float = 0.0) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	prof.append(Vector2(0.0, y0))
	for j: int in rings + 1:
		var t: float = float(j) / float(rings)
		var r: float = lerpf(r0, r1, t) + bulge * sin(PI * t)
		prof.append(Vector2(r, lerpf(y0, y1, t)))
	prof.append(Vector2(0.0, y1))
	var start: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, center), prof, sides, c0, false)
	kit.jitter_from(start, shake, seed_value)
	kit.grade_from(start, center.y + y0, center.y + y1, c0, c1)


## A flat glowing stream over a surface: points down the stream with widths,
## quads facing toward hint (the direction the surface faces).
static func ribbon(kit: MeshKit, pts: Array[Vector3], widths: Array[float], side: Vector3, col: Color, hint: Vector3) -> void:
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var wa: float = widths[i] * 0.5
		var wb: float = widths[i + 1] * 0.5
		kit.quad_flat(a - side * wa, a + side * wa, b + side * wb, b - side * wb, col, hint)


## A gull seen from any side: a body and two bent wings.
static func gull(kit: MeshKit, at: Vector3, yaw: float, size: float, col: Color, tip: Color) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	var xf: Transform3D = Transform3D(b, at)
	kit.sphere(at, 0.22 * size, col, 6, 3, true, Vector3(1.0, 0.8, 2.0), b)
	for s: float in [-1.0, 1.0]:
		var root: Vector3 = xf * Vector3(s * 0.1 * size, 0.05 * size, -0.05 * size)
		var elbow: Vector3 = xf * Vector3(s * 0.7 * size, 0.28 * size, 0.05 * size)
		var end: Vector3 = xf * Vector3(s * 1.25 * size, 0.1 * size, 0.35 * size)
		var back: Vector3 = xf * Vector3(s * 0.15 * size, 0.0, 0.3 * size)
		kit.tri_flat(root, elbow, back, col, Vector3.UP)
		kit.tri_flat(root, elbow, back, col, Vector3.DOWN)
		kit.tri_flat(elbow, end, back, tip, Vector3.UP)
		kit.tri_flat(elbow, end, back, tip, Vector3.DOWN)
	kit.sphere(xf * Vector3(0.0, 0.05 * size, -0.42 * size), 0.1 * size, col, 5, 3)
	kit.tri_flat(xf * Vector3(0.0, 0.05 * size, -0.5 * size), xf * Vector3(0.0, 0.0, -0.65 * size), xf * Vector3(0.0, 0.1 * size, -0.52 * size), U.matte(U.ORANGE), b * Vector3.RIGHT)
	kit.tri_flat(xf * Vector3(0.0, 0.05 * size, -0.5 * size), xf * Vector3(0.0, 0.0, -0.65 * size), xf * Vector3(0.0, 0.1 * size, -0.52 * size), U.matte(U.ORANGE), -(b * Vector3.RIGHT))


## A soft cloud of a few white balls.
static func cloud(kit: MeshKit, at: Vector3, size: float, col: Color) -> void:
	var offs: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.9, -0.1, 0.2), Vector3(-0.9, -0.15, -0.1), Vector3(0.35, 0.35, -0.2), Vector3(-0.3, 0.25, 0.3)]
	var rads: Array[float] = [0.9, 0.7, 0.65, 0.6, 0.55]
	for i: int in offs.size():
		U.ball(kit, at + offs[i] * size, rads[i] * size, col, 9, 5, Vector3(1.0, 0.8, 1.0))


## A pointed fang or spike from a base point along dir.
static func spike(kit: MeshKit, base: Vector3, dir: Vector3, length: float, r: float, col: Color, sides: int = 5) -> void:
	kit.cylinder(base, base + dir * length, r, 0.01, sides, col, false, true)
