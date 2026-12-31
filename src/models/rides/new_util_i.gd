# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers shared by the five rides of pack I (wishing_well, canyon_swing,
## firebird, clockwork_titan, meteor_strike): bent feathers, rough rocks, eyes,
## rivet rings and rider seats on a ring.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


## A bent, ridged strip along a spine (a feather, a flame, a pennant). side is
## the way across the strip, widths the half width at each spine point, up_hint
## the way the top faces. From index tip_from on the strip takes tip_col.
static func leaf(kit: MeshKit, spine: PackedVector3Array, widths: PackedFloat32Array, side: Vector3, up_hint: Vector3, thick: float, col: Color, tip_col: Color, tip_from: int) -> void:
	var n: int = spine.size()
	if n < 2 or widths.size() < n:
		return
	var s: Vector3 = side.normalized()
	var ridge: PackedVector3Array = PackedVector3Array()
	var keel: PackedVector3Array = PackedVector3Array()
	var left: PackedVector3Array = PackedVector3Array()
	var right: PackedVector3Array = PackedVector3Array()
	var nrm_last: Vector3 = up_hint.normalized()
	for i: int in n:
		var t: Vector3 = (spine[mini(i + 1, n - 1)] - spine[maxi(i - 1, 0)]).normalized()
		var nrm: Vector3 = t.cross(s)
		if nrm.length_squared() < 1e-6:
			nrm = nrm_last
		nrm = nrm.normalized()
		if nrm.dot(up_hint) < 0.0:
			nrm = -nrm
		nrm_last = nrm
		ridge.append(spine[i] + nrm * thick * 0.5)
		keel.append(spine[i] - nrm * thick * 0.35)
		left.append(spine[i] + s * widths[i])
		right.append(spine[i] - s * widths[i])
	for i: int in n - 1:
		var c: Color = col if i < tip_from else tip_col
		var nrm2: Vector3 = (ridge[i] - spine[i]).normalized()
		kit.quad_flat(left[i], ridge[i], ridge[i + 1], left[i + 1], c, nrm2 + s * 0.6)
		kit.quad_flat(ridge[i], right[i], right[i + 1], ridge[i + 1], c, nrm2 - s * 0.6)
		kit.quad_flat(left[i], keel[i], keel[i + 1], left[i + 1], c, -nrm2 + s * 0.6)
		kit.quad_flat(keel[i], right[i], right[i + 1], keel[i + 1], c, -nrm2 - s * 0.6)


## Points along an arc in a plane: from a, first heading dir, bending toward
## bend (unit, across dir) by total angle.
static func arc_points(a: Vector3, dir: Vector3, bend: Vector3, length: float, angle: float, steps: int) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var p: Vector3 = a
	var d: Vector3 = dir.normalized()
	var b: Vector3 = (bend - d * bend.dot(d)).normalized()
	out.append(p)
	var step: float = length / float(steps)
	for i: int in steps:
		var ang: float = angle / float(steps)
		d = (d * cos(ang) + b * sin(ang)).normalized()
		b = (b * cos(ang) - d * sin(ang)).normalized()
		p = p + d * step
		out.append(p)
	return out


## Half widths for a leaf: a rounded base, the full width near a third of the
## way, and a pointed tip.
static func leaf_widths(steps: int, width: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var w: float = width * pow(sin(minf(t * 3.4, PI * 0.5)), 0.6) * (1.0 - pow(t, 2.2) * 0.96)
		out.append(maxf(w, 0.0))
	return out


## A rough rock: a faceted lump with noise on its corners.
static func rock(kit: MeshKit, center: Vector3, radius: float, squash: Vector3, col: Color, seed_value: int, jit: float = 0.22) -> void:
	var s: int = kit.size()
	kit.sphere(center, radius, col, 7, 4, false, squash)
	kit.jitter_from(s, radius * jit, seed_value)


## An eye: a white ball, a colored iris and a dark pupil looking along dir.
static func eye(kit: MeshKit, c: Vector3, r: float, dir: Vector3, white: Color, iris: Color, pupil: Color) -> void:
	var d: Vector3 = dir.normalized()
	U.ball(kit, c, r, white, 8, 5)
	U.ball(kit, c + d * r * 0.55, r * 0.62, iris, 7, 4)
	U.ball(kit, c + d * r * 0.86, r * 0.32, pupil, 5, 3)
	var side: Vector3 = d.cross(Vector3.UP).normalized()
	U.ball(kit, c + d * r * 0.9 + side * r * 0.2 + Vector3.UP * r * 0.22, r * 0.14, U.matte(U.WHITE), 5, 3)


## Rivets (little balls) round a ring in the plane of xf (local XZ).
static func rivets(kit: MeshKit, xf: Transform3D, radius: float, count: int, r: float, col: Color) -> void:
	for i: int in count:
		var a: float = TAU * float(i) / float(count)
		kit.sphere(xf * Vector3(cos(a) * radius, 0.0, sin(a) * radius), r, col, 4, 2, true)


## A flat shape in the plane of a point, built from an outline of (x, y) with
## the front toward +Z of xf, thickness along Z. Short for MeshKit.plate().
static func slab(kit: MeshKit, xf: Transform3D, outline: PackedVector2Array, depth: float, col: Color) -> void:
	kit.plate(xf, outline, depth, col)


## Seat transforms round a ring (riders look outward when outward is true,
## else toward the middle), at radius and height y, starting at angle start.
static func ring_seats(count: int, radius: float, y: float, outward: bool, start: float = 0.0) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in count:
		var a: float = start + TAU * float(i) / float(count)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var face: Vector3 = dir if outward else -dir
		out.append(Transform3D(ContentUtil.yaw_forward(face), dir * radius + Vector3(0.0, y, 0.0)))
	return out


## Draws a bucket seat at each transform.
static func draw_seats(kit: MeshKit, xfs: Array[Transform3D], col_a: Color, col_b: Color, bar: Color, width: float = 0.5) -> void:
	for i: int in xfs.size():
		U.seat(kit, xfs[i], col_a if i % 2 == 0 else col_b, bar, width)


## Registers the transforms as seats of a part.
static func add_seats(result: ModelResult, part: int, xfs: Array[Transform3D]) -> void:
	for x: Transform3D in xfs:
		ContentUtil.add_seat(result, part, x)


## Turns every vertex of the kit from index start on about a point.
static func turn_from(kit: MeshKit, start: int, pivot: Vector3, basis: Basis) -> void:
	kit.transform_from(start, Transform3D(basis, pivot - basis * pivot))


## A small pennant flag on a pole top.
static func pennant_at(kit: MeshKit, top: Vector3, dir: Vector3, size: float, col: Color) -> void:
	U.pennant(kit, top, dir, size, col)


## A rounded cone (a spike, a beak, a horn): a base ball is not added.
static func spike(kit: MeshKit, a: Vector3, b: Vector3, r: float, col: Color, sides: int = 7) -> void:
	kit.cylinder(a, b, r, 0.0, sides, col, true, true)


## A feather or flame from base, heading dir and curling toward bend by angle
## over its length. side is across the strip, up_hint the way its top faces.
static func plume(kit: MeshKit, base: Vector3, dir: Vector3, bend: Vector3, length: float, angle: float, width: float, side: Vector3, up_hint: Vector3, col: Color, tip_col: Color, tip_from: int, steps: int = 5, thick: float = 0.12) -> void:
	var spine: PackedVector3Array = arc_points(base, dir, bend, length, angle, steps)
	leaf(kit, spine, leaf_widths(steps, width), side, up_hint, thick, col, tip_col, tip_from)


## A gear outline in the XZ plane: teeth with flat tops, root radius r_root, tip
## radius r_tip.
static func cog_outline(r_root: float, r_tip: float, teeth: int, phase: float = 0.0) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var step: float = TAU / float(teeth)
	for i: int in teeth:
		var a: float = phase + step * float(i)
		for k: Array in [[-0.3, r_root], [-0.17, r_tip], [0.17, r_tip], [0.3, r_root]]:
			var ang: float = a + step * float(k[0])
			out.append(Vector2(cos(ang), sin(ang)) * float(k[1]))
	return out


## A gear standing in the plane of xf (its axis along local Y), thickness thick.
static func cog(kit: MeshKit, xf: Transform3D, r_root: float, r_tip: float, teeth: int, thick: float, col: Color, hub: Color, phase: float = 0.0) -> void:
	kit.extrude(cog_outline(r_root, r_tip, teeth, phase), -thick * 0.5, thick * 0.5, col, xf, true)
	kit.cylinder(xf * Vector3(0.0, -thick * 0.5 - 0.02, 0.0), xf * Vector3(0.0, thick * 0.5 + 0.1, 0.0), r_root * 0.28, r_root * 0.22, 5, hub, true, true)


## Basalt style columns on an arc of a circle (angles a0 to a1), heights h0 to h1.
## A lit cap goes on each one when cap has a color.
static func columns(kit: MeshKit, a0: float, a1: float, radius: float, count: int, h0: float, h1: float, r: float, col_a: Color, col_b: Color, seed_value: int, y0: float = 0.0, cap: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for i: int in count:
		var a: float = lerpf(a0, a1, (float(i) + rng.randf() * 0.7) / float(count))
		var rr: float = radius + rng.randf_range(-0.9, 0.9)
		var h: float = lerpf(h0, h1, rng.randf())
		var rad: float = r * (0.7 + 0.6 * rng.randf())
		var base: Vector3 = Vector3(cos(a) * rr, y0, sin(a) * rr)
		kit.cylinder(base, base + Vector3(0.0, h, 0.0), rad, rad * 0.86, 6, col_a if i % 2 == 0 else col_b, true, false)
		if cap.a > 0.0:
			kit.cylinder(base + Vector3(0.0, h - 0.02, 0.0), base + Vector3(0.0, h + 0.1, 0.0), rad * 0.7, rad * 0.7, 6, cap, true, false)


## Stacked round levels: tier i has outer radius radii[i] and top height heights[i].
static func tiers(kit: MeshKit, radii: Array[float], heights: Array[float], sides: int, cols: Array[Color]) -> void:
	var yb: float = 0.0
	for i: int in radii.size():
		var yt: float = heights[i]
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(radii[i], yb), Vector2(radii[i] - 0.25, yt), Vector2(0.0, yt)]), sides, cols[i % cols.size()], false)
		yb = yt - 0.4 if i + 1 < radii.size() else yt


## Plank bridge along +Z from z0 to z1 at x, with two rails.
static func planks(kit: MeshKit, x: float, z0: float, z1: float, y: float, width: float, col: Color, rail: Color, rail_h: float = 0.9) -> void:
	var n: int = maxi(2, int(absf(z1 - z0) / 0.7))
	for i: int in n:
		var z: float = lerpf(z0, z1, (float(i) + 0.5) / float(n))
		kit.box(Transform3D(Basis(Vector3.UP, 0.05 * sin(float(i) * 2.3)), Vector3(x, y, z)), Vector3(width * 0.5, 0.07, 0.3), col if i % 2 == 0 else U.tone(col, -0.12), 0.0)
	for s: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(x + s * width * 0.5, y + rail_h, z0), Vector3(x + s * width * 0.5, y + rail_h, z1), 0.06, 0.06, rail, 4, false)
		for k: int in 3:
			var zz: float = lerpf(z0, z1, float(k) / 2.0)
			U.tube(kit, Vector3(x + s * width * 0.5, y, zz), Vector3(x + s * width * 0.5, y + rail_h + 0.05, zz), 0.07, 0.07, rail, 4, false)


## A row of bulbs along a polyline, count per segment.
static func bulb_line(kit: MeshKit, pts: Array[Vector3], per_segment: int, r: float, col_a: Color, col_b: Color) -> void:
	var k: int = 0
	for i: int in pts.size() - 1:
		for j: int in per_segment:
			var t: float = (float(j) + 0.5) / float(per_segment)
			U.bulb(kit, pts[i].lerp(pts[i + 1], t), r, col_a if k % 2 == 0 else col_b)
			k += 1
