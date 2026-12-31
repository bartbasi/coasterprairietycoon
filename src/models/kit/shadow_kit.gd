# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends MeshKit
## A mesh kit for the shadow only copies of small props: the lamps, benches
## and bins on the paths (a model built with params "shadow" true). The same
## calls build the same outline seen from the sun with far fewer triangles:
## - round parts get fewer sides, a little wider so they are as wide on
##   average, and their profiles lose the points that hardly bend them;
## - boxes lose their bevels and their underside, and a thin board is one
##   sheet;
## - flat faces that look straight down go: the sun never sees them;
## - small parts go: bolts, thin rings round a post, bands round a body.
## Only the outline of a shadow counts, so the copy casts the shadow of the
## full model.

## A part no bigger than this half size every way is left out, meters.
const TINY: float = 0.05
## A board thinner than this is one sheet, meters.
const SHEET: float = 0.08
## A profile point closer than this to the line past it goes, meters.
const BEND: float = 0.025
## A ring round a body thinner than this and shorter than BAND_TALL is left
## out, meters.
const BAND: float = 0.03
const BAND_TALL: float = 0.3
## A swept part thinner than this and shorter than SWEEP_SHORT is left out.
const SWEEP_THIN: float = 0.08
const SWEEP_SHORT: float = 0.6


func box(xf: Transform3D, half: Vector3, col: Color, _r: float = -1.0, _k: int = 1) -> void:
	var scaled: Vector3 = Vector3(xf.basis.x.length() * half.x, xf.basis.y.length() * half.y, xf.basis.z.length() * half.z)
	if maxf(scaled.x, maxf(scaled.y, scaled.z)) < TINY:
		return
	var nb: Basis = xf.basis.inverse().transposed()
	var thin: int = 0
	for axis: int in [1, 2]:
		if scaled[axis] < scaled[thin]:
			thin = axis
	if scaled[thin] * 2.0 < SHEET:
		# A thin board: one sheet through its middle, facing up when it lies
		# about flat (the sun sees it from above only), both ways round when
		# it stands.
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
	# The six faces, less one that looks straight down.
	for axis: int in 3:
		var u_axis: int = (axis + 1) % 3
		var v_axis: int = (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var n: Vector3 = Vector3.ZERO
			n[axis] = s
			n = (nb * n).normalized()
			if n.y < -0.99:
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
	if profile.size() < 2 or sides < 3:
		return
	var across: float = maxf(xf.basis.x.length(), xf.basis.z.length())
	var up: float = xf.basis.y.length()
	var r_lo: float = INF
	var r_hi: float = 0.0
	var y_lo: float = INF
	var y_hi: float = -INF
	for p: Vector2 in profile:
		r_lo = minf(r_lo, p.x)
		r_hi = maxf(r_hi, p.x)
		y_lo = minf(y_lo, p.y)
		y_hi = maxf(y_hi, p.y)
	var tall: float = (y_hi - y_lo) * up
	if r_hi * across < TINY and tall < SWEEP_SHORT:
		return
	if r_lo > 0.001 and (r_hi - r_lo) * across < BAND and tall < BAND_TALL:
		return
	var points: PackedVector2Array = _simplify(profile, BEND / maxf(across, 0.001))
	# Fewer sides on thin parts, each a little wider: as wide on average.
	var r_m: float = r_hi * across
	var n_sides: int = mini(sides, 3 if r_m < 0.12 else (4 if r_m < 0.3 else 6))
	var grow: float = 1.0
	match n_sides:
		3:
			grow = 1.21
		4:
			grow = 1.11
		5:
			grow = 1.07
		6:
			grow = 1.05
	for i: int in points.size():
		points[i] = Vector2(points[i].x * grow, points[i].y)
	# A flat ring that looks straight down splits the profile: the sun never
	# sees it.
	var run: PackedVector2Array = PackedVector2Array([points[0]])
	for j: int in points.size() - 1:
		var d: Vector2 = points[j + 1] - points[j]
		var down: bool = false
		if absf(d.y) < 1e-6 and absf(d.x) > 1e-6:
			var n_local: Vector3 = Vector3(0.0, -signf(d.x), 0.0)
			down = (xf.basis * n_local).normalized().y < -0.99
		if down:
			if run.size() >= 2:
				super.lathe(xf, run, n_sides, col, smooth, phase, side_colors, smooth_angle)
			run = PackedVector2Array([points[j + 1]])
		else:
			run.append(points[j + 1])
	if run.size() >= 2:
		super.lathe(xf, run, n_sides, col, smooth, phase, side_colors, smooth_angle)


func sphere(center: Vector3, radius: float, col: Color, sides: int = 14, rings: int = 9, smooth: bool = true, scale: Vector3 = Vector3.ONE, rot: Basis = Basis.IDENTITY) -> void:
	super.sphere(center, radius, col, mini(sides, 6), mini(rings, 4), smooth, scale, rot)


func sweep(pts: PackedVector3Array, rights: PackedVector3Array, ups: PackedVector3Array, shape: PackedVector2Array, center: Vector2, col: Color, smooth: bool, closed_path: bool = false) -> void:
	if pts.is_empty() or shape.is_empty():
		return
	var lo: Vector2 = shape[0]
	var hi: Vector2 = shape[0]
	for s: Vector2 in shape:
		lo = lo.min(s)
		hi = hi.max(s)
	var thick: float = maxf(hi.x - lo.x, hi.y - lo.y)
	var box_lo: Vector3 = pts[0]
	var box_hi: Vector3 = pts[0]
	for p: Vector3 in pts:
		box_lo = box_lo.min(p)
		box_hi = box_hi.max(p)
	var size: Vector3 = box_hi - box_lo
	if thick < SWEEP_THIN and maxf(size.x, maxf(size.y, size.z)) < SWEEP_SHORT:
		return
	super.sweep(pts, rights, ups, shape, center, col, smooth, closed_path)


## The profile less the points within tolerance of the line past them
## (Douglas and Peucker), first and last kept.
static func _simplify(profile: PackedVector2Array, tolerance: float) -> PackedVector2Array:
	var keep: PackedByteArray = PackedByteArray()
	keep.resize(profile.size())
	keep.fill(0)
	keep[0] = 1
	keep[profile.size() - 1] = 1
	var stack: PackedInt32Array = PackedInt32Array([0, profile.size() - 1])
	while stack.size() >= 2:
		var b: int = stack[stack.size() - 1]
		var a: int = stack[stack.size() - 2]
		stack.resize(stack.size() - 2)
		var far_i: int = -1
		var far_d: float = tolerance
		var ab: Vector2 = profile[b] - profile[a]
		var length: float = ab.length()
		for i: int in range(a + 1, b):
			var ap: Vector2 = profile[i] - profile[a]
			var d: float = absf(ab.cross(ap)) / length if length > 1e-9 else ap.length()
			if d > far_d:
				far_d = d
				far_i = i
		if far_i >= 0:
			keep[far_i] = 1
			stack.append_array(PackedInt32Array([a, far_i, far_i, b]))
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in profile.size():
		if keep[i] == 1:
			out.append(profile[i])
	return out
