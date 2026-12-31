# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends MeshKit
## A mesh kit for shadow only copies of track and supports
## (TrackLooks.build_segment(lean)). The same calls build the same shapes
## with far fewer triangles: round things get three sides a little wider,
## swept shapes with more than four corners become their bounding box,
## sweeps keep only the samples a bend needs, boxes lose their bevels and
## their underside (a thin board is one sheet), and small parts thinner
## than THIN (bolts, lamps) are left out. Only the outline of a shadow
## counts, so a lean copy casts about the shadow of the full one.

## Parts thinner than this are left out, meters.
const THIN: float = 0.035
## A three sided round part this much wider than the round one: as wide on
## average, seen from any side.
const ROUND: float = 1.21
## Thinner than this, a board is one sheet.
const SHEET: float = 0.07
## Sweeps: the cosine of the bend that keeps a sample, and the longest run
## between samples, meters.
const BEND: float = 0.985
const RUN: float = 3.2


func box(xf: Transform3D, half: Vector3, col: Color, r: float = -1.0, k: int = 1) -> void:
	var scaled: Vector3 = Vector3(xf.basis.x.length() * half.x, xf.basis.y.length() * half.y, xf.basis.z.length() * half.z)
	if maxf(scaled.x, maxf(scaled.y, scaled.z)) < THIN * 1.8:
		return
	var nb: Basis = xf.basis.inverse().transposed()
	var thin: int = 0
	for axis: int in [1, 2]:
		if scaled[axis] < scaled[thin]:
			thin = axis
	if scaled[thin] < SHEET:
		# A thin board: one sheet, facing up when it lies about flat (the
		# sun sees it from above only), both ways round when it stands.
		var u_axis: int = (thin + 1) % 3
		var v_axis: int = (thin + 2) % 3
		var pts: Array[Vector3] = []
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p: Vector3 = Vector3.ZERO
			p[u_axis] = corner.x * half[u_axis]
			p[v_axis] = corner.y * half[v_axis]
			pts.append(xf * p)
		var n: Vector3 = Vector3.ZERO
		n[thin] = 1.0
		n = (nb * n).normalized()
		if n.y < 0.0:
			n = -n
		quad(pts[0], pts[1], pts[2], pts[3], n, n, n, n, col, col, col, col)
		if n.y < 0.6:
			quad(pts[0], pts[1], pts[2], pts[3], -n, -n, -n, -n, col, col, col, col)
		return
	# The six faces less the underside.
	for axis: int in 3:
		var u_axis: int = (axis + 1) % 3
		var v_axis: int = (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var n: Vector3 = Vector3.ZERO
			n[axis] = s
			n = (nb * n).normalized()
			if n.y < -0.7:
				continue
			var pts: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = Vector3.ZERO
				p[axis] = s * half[axis]
				p[u_axis] = corner.x * half[u_axis]
				p[v_axis] = corner.y * half[v_axis]
				pts.append(xf * p)
			quad(pts[0], pts[1], pts[2], pts[3], n, n, n, n, col, col, col, col)


func lathe(xf: Transform3D, profile: PackedVector2Array, sides: int, col: Color, smooth: bool = true, phase: float = 0.0, side_colors: PackedColorArray = PackedColorArray(), smooth_angle: float = 50.0) -> void:
	super.lathe(xf, profile, mini(sides, 6 if profile.size() > 4 else 4), col, smooth, phase, side_colors, smooth_angle)


func cylinder(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, caps: bool = true, smooth: bool = true) -> void:
	var length: float = a.distance_to(b)
	if maxf(r0, r1) < THIN and length < 0.4:
		return
	# Three sides, a little wider, cover the round outline. A long tube
	# needs no ends; a disc (a tyre) keeps them.
	var keep_caps: bool = caps and length < maxf(r0, r1) * ROUND * 2.0
	super.cylinder(a, b, r0 * ROUND, r1 * ROUND, 3, col, keep_caps, smooth)


func sphere(center: Vector3, radius: float, col: Color, sides: int = 14, rings: int = 9, smooth: bool = true, scale: Vector3 = Vector3.ONE, rot: Basis = Basis.IDENTITY) -> void:
	if radius * maxf(scale.x, maxf(scale.y, scale.z)) < THIN * 1.8:
		return
	super.sphere(center, radius, col, sides, mini(rings, 3), smooth, scale, rot)


func sweep(pts: PackedVector3Array, rights: PackedVector3Array, ups: PackedVector3Array, shape: PackedVector2Array, center: Vector2, col: Color, smooth: bool, closed_path: bool = false) -> void:
	if shape.is_empty() or pts.size() < 2:
		return
	var box2: Rect2 = Rect2(shape[0], Vector2.ZERO)
	for q: Vector2 in shape:
		box2 = box2.expand(q)
	# Thin sweeps stay, a little wider: handrails and rails run the whole
	# piece and draw the edge of its shadow.
	if maxf(box2.size.x, box2.size.y) < THIN:
		box2 = box2.grow(THIN * 0.25)
	if shape.size() > 4:
		# A round shape becomes a square of about its width seen from any
		# side; any other shape its bounding box.
		var mid: Vector2 = box2.get_center()
		var r_lo: float = INF
		var r_hi: float = 0.0
		for q: Vector2 in shape:
			r_lo = minf(r_lo, q.distance_to(mid))
			r_hi = maxf(r_hi, q.distance_to(mid))
		if r_hi > 0.0 and r_lo > r_hi * 0.85:
			var h2: Vector2 = box2.size * 0.5 * 0.82
			box2 = Rect2(mid - h2, h2 * 2.0)
		shape = PackedVector2Array([box2.position, Vector2(box2.end.x, box2.position.y), box2.end, Vector2(box2.position.x, box2.end.y)])
		smooth = false
	if not closed_path and pts.size() > 2:
		# A sample is kept where the path has bent or rolled about 10
		# degrees since the last one kept, or every RUN meters.
		var keep: PackedInt32Array = PackedInt32Array([0])
		var last: int = 0
		for i: int in range(1, pts.size() - 1):
			var nx: int = i + 1
			var d0: Vector3 = (pts[last + 1] - pts[last]).normalized()
			var d1: Vector3 = (pts[nx] - pts[i]).normalized()
			if d0.dot(d1) < BEND or rights[last].dot(rights[nx]) < BEND or ups[last].dot(ups[nx]) < BEND or pts[last].distance_to(pts[nx]) > RUN:
				keep.append(i)
				last = i
		keep.append(pts.size() - 1)
		var p2: PackedVector3Array = PackedVector3Array()
		var r2: PackedVector3Array = PackedVector3Array()
		var u2: PackedVector3Array = PackedVector3Array()
		for i: int in keep:
			p2.append(pts[i])
			r2.append(rights[i])
			u2.append(ups[i])
		pts = p2
		rights = r2
		ups = u2
	super.sweep(pts, rights, ups, shape, center, col, smooth, closed_path)
