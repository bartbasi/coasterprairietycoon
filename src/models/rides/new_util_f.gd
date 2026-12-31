# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Shared helpers of ride pack F (snap_jaws, gyro_rings, twin_hammers,
## scorpion_sting, tumble_bench, cyclone_disc).

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


## Marks the colors of a finished kit as the four paint slots (Main, Second,
## Trim, Base). A slot with alpha 0 is left out. Call it last.
static func paint(kit: MeshKit, own: Array[Color]) -> void:
	for slot: int in mini(own.size(), 4):
		if own[slot].a > 0.0:
			kit.paint_color(slot, own[slot])


## A cone from a base point along dir, r wide at the base.
static func fang(kit: MeshKit, base: Vector3, dir: Vector3, r: float, h: float, col: Color, sides: int = 5) -> void:
	kit.cylinder(base, base + dir.normalized() * h, r, 0.0, sides, col, false, true)


## A tube that follows points, with the radius going from r0 to r1, and balls
## at the joints so the bends are round.
static func chain(kit: MeshKit, pts: Array[Vector3], r0: float, r1: float, col: Color, sides: int = 8) -> void:
	var n: int = pts.size()
	for i: int in n - 1:
		var ta: float = float(i) / float(n - 1)
		var tb: float = float(i + 1) / float(n - 1)
		var ra: float = lerpf(r0, r1, ta)
		var rb: float = lerpf(r0, r1, tb)
		kit.cylinder(pts[i], pts[i + 1], ra, rb, sides, col, false, true)
		if i > 0:
			kit.sphere(pts[i], ra, col, sides, maxi(4, sides / 2), true)
	kit.sphere(pts[0], r0, col, sides, maxi(4, sides / 2), true)
	kit.sphere(pts[n - 1], r1, col, sides, maxi(4, sides / 2), true)


## An ellipse of points in a plane: center, two half axes (already as vectors).
static func ring(center: Vector3, ax: Vector3, ay: Vector3, n: int) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		out.append(center + ax * cos(a) + ay * sin(a))
	return out


## A flame: a few glowing cones that lean a little.
static func flame(kit: MeshKit, base: Vector3, h: float, r: float, outer: Color, inner: Color) -> void:
	kit.cylinder(base, base + Vector3(0.0, h, 0.0), r, 0.0, 6, outer, false, true)
	kit.cylinder(base + Vector3(r * 0.5, 0.0, 0.0), base + Vector3(r * 0.9, h * 0.7, 0.0), r * 0.6, 0.0, 5, outer, false, true)
	kit.cylinder(base + Vector3(-r * 0.5, 0.0, r * 0.2), base + Vector3(-r * 0.8, h * 0.65, 0.0), r * 0.55, 0.0, 5, outer, false, true)
	kit.cylinder(base, base + Vector3(0.0, h * 0.62, 0.0), r * 0.55, 0.0, 5, inner, false, true)


## A rider seat anchor looking along out (flat), at p.
static func seat_at(p: Vector3, out: Vector3) -> Transform3D:
	return Transform3D(ContentUtil.yaw_forward(out), p)


## A coin heap: a squashed mound with flat coins on it.
static func coins(kit: MeshKit, at: Vector3, r: float, gold: Color, bright: Color) -> void:
	kit.sphere(at, r, gold, 10, 5, true, Vector3(1.0, 0.45, 1.0))
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0 + 0.4
		var p: Vector3 = at + Vector3(cos(a) * r * 0.62, r * 0.28 + 0.03 * float(i % 3), sin(a) * r * 0.62)
		kit.cylinder(p, p + Vector3(0.0, 0.07, 0.0), r * 0.2, r * 0.2, 6, bright, true, false)


## A flat band ring around the local Y axis of xf: radius r, hw half wide
## along Y, th thick. A closed profile, so it is a solid ring.
static func band(kit: MeshKit, xf: Transform3D, r: float, hw: float, th: float, col: Color, sides: int = 36) -> void:
	var h: float = th * 0.5
	kit.lathe(xf, PackedVector2Array([Vector2(r - h, -hw), Vector2(r + h, -hw), Vector2(r + h, hw), Vector2(r - h, hw), Vector2(r - h, -hw)]), sides, col, false)


## Small lamps spaced round a ring on its outer face (local XZ circle of xf).
static func studs(kit: MeshKit, xf: Transform3D, r: float, count: int, size: float, cols: Array[Color], phase: float = 0.0) -> void:
	for i: int in count:
		var a: float = phase + TAU * float(i) / float(count)
		U.bulb(kit, xf * Vector3(cos(a) * r, 0.0, sin(a) * r), size, cols[i % cols.size()])


## A rider seat on a short post down to the floor (floor_drop meters below the
## anchor), so it never floats. The post runs along local Y of xf.
static func stool(kit: MeshKit, xf: Transform3D, col: Color, bar: Color, post: Color, floor_drop: float, width: float = 0.5) -> void:
	U.seat(kit, xf, col, bar, width)
	kit.cylinder(xf * Vector3(0.0, -0.14, 0.04), xf * Vector3(0.0, -floor_drop, 0.04), 0.06, 0.09, 6, post, false, true)


## The outline of a gear wheel in a plane: teeth trapezoids, outer radius
## r_out, root radius r_in.
static func gear_outline(teeth: int, r_out: float, r_in: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var pitch: float = TAU / float(teeth)
	for i: int in teeth:
		var a: float = pitch * float(i)
		for step: Vector2 in [Vector2(0.0, r_in), Vector2(0.18, r_out), Vector2(0.42, r_out), Vector2(0.6, r_in)]:
			var ang: float = a + step.x * pitch
			out.append(Vector2(cos(ang), sin(ang)) * step.y)
	return out


## Points along a smooth curve through the given points (n samples).
static func spline(pts: Array[Vector3], n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var segs: int = pts.size() - 1
	for i: int in n:
		var t: float = float(i) / float(n - 1) * float(segs)
		var k: int = mini(int(floor(t)), segs - 1)
		var w: float = t - float(k)
		var p0: Vector3 = pts[maxi(k - 1, 0)]
		var p1: Vector3 = pts[k]
		var p2: Vector3 = pts[k + 1]
		var p3: Vector3 = pts[mini(k + 2, segs)]
		out.append(p1.cubic_interpolate(p2, p0, p3, w))
	return out
