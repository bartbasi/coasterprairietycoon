# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Throwaway mesh kit for the art pitch. It collects triangles with normals and
## linear vertex colors, then builds one ArrayMesh. Shape helpers take world
## space points or a Transform3D. Winding is fixed from the normals given, so
## callers never have to think about it.

var verts: PackedVector3Array = PackedVector3Array()
var norms: PackedVector3Array = PackedVector3Array()
var cols: PackedColorArray = PackedColorArray()


func tri_count() -> int:
	return int(verts.size() / 3.0)


func size() -> int:
	return verts.size()


## One triangle with a normal and color per corner. Godot treats clockwise as
## the front face, so the corners are stored in whichever order puts the front
## on the side the normals point to.
func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var face: Vector3 = (b - a).cross(c - a)
	if face.length_squared() < 1e-14:
		return
	if face.dot(na + nb + nc) > 0.0:
		verts.append(a)
		verts.append(c)
		verts.append(b)
		norms.append(na)
		norms.append(nc)
		norms.append(nb)
		cols.append(ca)
		cols.append(cc)
		cols.append(cb)
	else:
		verts.append(a)
		verts.append(b)
		verts.append(c)
		norms.append(na)
		norms.append(nb)
		norms.append(nc)
		cols.append(ca)
		cols.append(cb)
		cols.append(cc)


## Flat triangle. The front faces the side given by hint.
func tri_flat(a: Vector3, b: Vector3, c: Vector3, col: Color, hint: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	if n.dot(hint) < 0.0:
		n = -n
	tri(a, b, c, n, n, n, col, col, col)


## Flat quad, corners in order around the edge.
func quad_flat(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, hint: Vector3) -> void:
	tri_flat(a, b, c, col, hint)
	tri_flat(a, c, d, col, hint)


## Quad with its own normal per corner.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	tri(a, b, c, na, nb, nc, ca, cb, cc)
	tri(a, c, d, na, nc, nd, ca, cc, cd)


## Box with optional rounded edges. half is the half size in local space.
## r is the edge radius and k the number of steps in each rounded band.
func box(xf: Transform3D, half: Vector3, col: Color, r: float = 0.0, k: int = 1) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	if r <= 0.0001 or k <= 0:
		_box_flat(xf, nb, half, col)
		return
	var rr: float = minf(r, minf(half.x, minf(half.y, half.z)))
	var coords: Array[PackedFloat32Array] = [_round_coords(half.x, rr, k), _round_coords(half.y, rr, k), _round_coords(half.z, rr, k)]
	var inner: Vector3 = half - Vector3(rr, rr, rr)
	for axis: int in 3:
		var u_axis: int = (axis + 1) % 3
		var v_axis: int = (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var cu: PackedFloat32Array = coords[u_axis]
			var cv: PackedFloat32Array = coords[v_axis]
			for i: int in cu.size() - 1:
				for j: int in cv.size() - 1:
					var pts: Array[Vector3] = []
					var nrm: Array[Vector3] = []
					for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var raw: Vector3 = Vector3.ZERO
						raw[axis] = s * half[axis]
						raw[u_axis] = cu[i + corner.x]
						raw[v_axis] = cv[j + corner.y]
						var inn: Vector3 = raw.clamp(-inner, inner)
						var d: Vector3 = raw - inn
						var n: Vector3 = d.normalized() if d.length_squared() > 1e-10 else Vector3.ZERO
						if n == Vector3.ZERO:
							n[axis] = s
						var p: Vector3 = inn + n * rr
						pts.append(xf * p)
						nrm.append((nb * n).normalized())
					quad(pts[0], pts[1], pts[2], pts[3], nrm[0], nrm[1], nrm[2], nrm[3], col, col, col, col)


func _round_coords(h: float, r: float, k: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for j: int in range(k, -1, -1):
		out.append(-h + r - r * tan(PI * 0.25 * float(j) / float(k)))
	var start: int = 0
	if h - r <= -h + r + 0.0001:
		start = 1
	for j: int in range(start, k + 1):
		out.append(h - r + r * tan(PI * 0.25 * float(j) / float(k)))
	return out


func _box_flat(xf: Transform3D, nb: Basis, half: Vector3, col: Color) -> void:
	for axis: int in 3:
		var u_axis: int = (axis + 1) % 3
		var v_axis: int = (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var pts: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = Vector3.ZERO
				p[axis] = s * half[axis]
				p[u_axis] = corner.x * half[u_axis]
				p[v_axis] = corner.y * half[v_axis]
				pts.append(xf * p)
			var n: Vector3 = Vector3.ZERO
			n[axis] = s
			n = (nb * n).normalized()
			quad(pts[0], pts[1], pts[2], pts[3], n, n, n, n, col, col, col, col)


## Axis aligned box from two corners, flat or rounded.
func block(lo: Vector3, hi: Vector3, col: Color, r: float = 0.0, k: int = 1) -> void:
	var xf: Transform3D = Transform3D(Basis.IDENTITY, (lo + hi) * 0.5)
	box(xf, (hi - lo).abs() * 0.5, col, r, k)


## Spins a profile of (radius, height) points around the local Y axis. The
## profile runs bottom to top. smooth makes the sides round; otherwise faceted.
## side_colors, when given, colors each side in turn (stripes).
func lathe(xf: Transform3D, profile: PackedVector2Array, sides: int, col: Color, smooth: bool = true, phase: float = 0.0, side_colors: PackedColorArray = PackedColorArray(), smooth_angle: float = 50.0) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	var count: int = profile.size()
	var seg_n: PackedVector2Array = PackedVector2Array()
	for j: int in count - 1:
		var d: Vector2 = profile[j + 1] - profile[j]
		seg_n.append(Vector2(d.y, -d.x).normalized())
	var limit: float = cos(deg_to_rad(smooth_angle))
	for i: int in sides:
		var a0: float = phase + TAU * float(i) / float(sides)
		var a1: float = phase + TAU * float(i + 1) / float(sides)
		var am: float = (a0 + a1) * 0.5
		var c: Color = col
		if side_colors.size() > 0:
			c = side_colors[i % side_colors.size()]
		for j: int in count - 1:
			var p0: Vector2 = profile[j]
			var p1: Vector2 = profile[j + 1]
			if p0.distance_to(p1) < 1e-6:
				continue
			var n_lo: Vector2 = seg_n[j]
			var n_hi: Vector2 = seg_n[j]
			if j > 0 and seg_n[j - 1].dot(seg_n[j]) > limit:
				n_lo = (seg_n[j - 1] + seg_n[j]).normalized()
			if j < count - 2 and seg_n[j + 1].dot(seg_n[j]) > limit:
				n_hi = (seg_n[j + 1] + seg_n[j]).normalized()
			var q00: Vector3 = xf * Vector3(p0.x * cos(a0), p0.y, p0.x * sin(a0))
			var q10: Vector3 = xf * Vector3(p0.x * cos(a1), p0.y, p0.x * sin(a1))
			var q11: Vector3 = xf * Vector3(p1.x * cos(a1), p1.y, p1.x * sin(a1))
			var q01: Vector3 = xf * Vector3(p1.x * cos(a0), p1.y, p1.x * sin(a0))
			var n00: Vector3
			var n10: Vector3
			var n11: Vector3
			var n01: Vector3
			if smooth:
				n00 = Vector3(n_lo.x * cos(a0), n_lo.y, n_lo.x * sin(a0))
				n10 = Vector3(n_lo.x * cos(a1), n_lo.y, n_lo.x * sin(a1))
				n11 = Vector3(n_hi.x * cos(a1), n_hi.y, n_hi.x * sin(a1))
				n01 = Vector3(n_hi.x * cos(a0), n_hi.y, n_hi.x * sin(a0))
			else:
				var sn: Vector2 = seg_n[j]
				var nf: Vector3 = Vector3(sn.x * cos(am), sn.y, sn.x * sin(am))
				n00 = nf
				n10 = nf
				n11 = nf
				n01 = nf
			n00 = (nb * n00).normalized()
			n10 = (nb * n10).normalized()
			n11 = (nb * n11).normalized()
			n01 = (nb * n01).normalized()
			quad(q00, q10, q11, q01, n00, n10, n11, n01, c, c, c, c)


## Cylinder or cone from a to b. Caps close the ends.
func cyl(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, caps: bool = true, smooth: bool = true) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	var length: float = a.distance_to(b)
	if caps:
		prof.append(Vector2(0.0, 0.0))
	prof.append(Vector2(r0, 0.0))
	prof.append(Vector2(r1, length))
	if caps:
		prof.append(Vector2(0.0, length))
	lathe(frame_between(a, b), prof, sides, col, smooth)


## A transform whose local Y runs from a toward b, unit scale.
static func frame_between(a: Vector3, b: Vector3) -> Transform3D:
	var y: Vector3 = (b - a).normalized()
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = ref.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Transform3D(Basis(x, y, z), a)


## Sphere or ellipsoid. scale stretches it in local space.
func sphere(center: Vector3, radius: float, col: Color, sides: int = 10, rings: int = 6, smooth: bool = true, scale: Vector3 = Vector3.ONE, rot: Basis = Basis.IDENTITY) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in rings + 1:
		var phi: float = PI * float(j) / float(rings)
		prof.append(Vector2(radius * sin(phi), -radius * cos(phi)))
	var xf: Transform3D = Transform3D(rot * Basis.from_scale(scale), center)
	lathe(xf, prof, sides, col, smooth, 0.0, PackedColorArray(), 89.0)


## Moves every vertex from index start on by a noise offset tied to its
## position, so shared corners move together, then makes the faces flat.
func jitter_from(start: int, amount: float, seed_value: int) -> void:
	for i: int in range(start, verts.size()):
		var p: Vector3 = verts[i]
		verts[i] = p + _noise3(p, seed_value) * amount
	refacet_from(start)


## Recomputes flat normals from index start on.
func refacet_from(start: int) -> void:
	var i: int = start
	while i + 2 < verts.size():
		var n: Vector3 = (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i])
		if n.length_squared() > 1e-14:
			n = n.normalized()
			norms[i] = n
			norms[i + 1] = n
			norms[i + 2] = n
		i += 3


## Colors every vertex from index start on by its height: c0 at y0, c1 at y1.
func grade_from(start: int, y0: float, y1: float, c0: Color, c1: Color) -> void:
	for i: int in range(start, verts.size()):
		var t: float = clampf((verts[i].y - y0) / maxf(y1 - y0, 0.0001), 0.0, 1.0)
		cols[i] = c0.lerp(c1, t)


## Darkens vertices near y0, fading out by y1. Cheap contact shading.
func shade_base_from(start: int, y0: float, y1: float, dark: float) -> void:
	for i: int in range(start, verts.size()):
		var t: float = clampf((verts[i].y - y0) / maxf(y1 - y0, 0.0001), 0.0, 1.0)
		var f: float = lerpf(dark, 1.0, t)
		var c: Color = cols[i]
		cols[i] = Color(c.r * f, c.g * f, c.b * f, c.a)


## Scales the color of every vertex from index start on.
func tint_from(start: int, mul: Color) -> void:
	for i: int in range(start, verts.size()):
		var c: Color = cols[i]
		cols[i] = Color(c.r * mul.r, c.g * mul.g, c.b * mul.b, c.a)


## Sweeps a closed 2D shape along a path. pts, rights and ups give the frame
## at each sample. The shape is in (right, up) units around center. smooth
## takes normals from the center outward, so round shapes look round.
func sweep(pts: PackedVector3Array, rights: PackedVector3Array, ups: PackedVector3Array, shape: PackedVector2Array, center: Vector2, col: Color, smooth: bool, closed_path: bool = false) -> void:
	var n_pts: int = pts.size()
	var n_shape: int = shape.size()
	var last: int = n_pts if closed_path else n_pts - 1
	for i: int in last:
		var i1: int = (i + 1) % n_pts
		for k: int in n_shape:
			var k1: int = (k + 1) % n_shape
			var s0: Vector2 = shape[k]
			var s1: Vector2 = shape[k1]
			var a: Vector3 = pts[i] + rights[i] * s0.x + ups[i] * s0.y
			var b: Vector3 = pts[i] + rights[i] * s1.x + ups[i] * s1.y
			var c: Vector3 = pts[i1] + rights[i1] * s1.x + ups[i1] * s1.y
			var d: Vector3 = pts[i1] + rights[i1] * s0.x + ups[i1] * s0.y
			var m0: Vector2 = s0 - center
			var m1: Vector2 = s1 - center
			if smooth:
				var na: Vector3 = (rights[i] * m0.x + ups[i] * m0.y).normalized()
				var nb: Vector3 = (rights[i] * m1.x + ups[i] * m1.y).normalized()
				var nc: Vector3 = (rights[i1] * m1.x + ups[i1] * m1.y).normalized()
				var nd: Vector3 = (rights[i1] * m0.x + ups[i1] * m0.y).normalized()
				quad(a, b, c, d, na, nb, nc, nd, col, col, col, col)
			else:
				var mid: Vector2 = (m0 + m1) * 0.5
				var hint: Vector3 = rights[i] * mid.x + ups[i] * mid.y
				quad_flat(a, b, c, d, col, hint)


## Flat disc made of a fan. Alpha is 1 at the middle and 0 at the rim, which
## the light pool shader turns into a falloff.
func pool(center: Vector3, radius: float, col: Color, sides: int = 24) -> void:
	var mid: Color = Color(col.r, col.g, col.b, 1.0)
	var rim: Color = Color(col.r, col.g, col.b, 0.0)
	for i: int in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var p0: Vector3 = center + Vector3(cos(a0), 0.0, sin(a0)) * radius
		var p1: Vector3 = center + Vector3(cos(a1), 0.0, sin(a1)) * radius
		tri(center, p0, p1, Vector3.UP, Vector3.UP, Vector3.UP, mid, rim, rim)


## Builds the mesh. With outline set, it also stores a smoothed normal per
## corner in CUSTOM0 for the inverted hull pass.
func build(outline: bool) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var flags: int = 0
	if outline:
		arrays[Mesh.ARRAY_CUSTOM0] = _smooth_normals()
		flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


func _smooth_normals() -> PackedFloat32Array:
	var sums: Dictionary[Vector3i, Vector3] = {}
	var keys: Array[Vector3i] = []
	keys.resize(verts.size())
	var i: int = 0
	while i + 2 < verts.size():
		var face: Vector3 = (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i])
		for c: int in 3:
			var key: Vector3i = Vector3i((verts[i + c] * 200.0).round())
			keys[i + c] = key
			sums[key] = sums.get(key, Vector3.ZERO) + face
		i += 3
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(verts.size() * 3)
	for v: int in verts.size():
		var n: Vector3 = sums[keys[v]]
		n = n.normalized() if n.length_squared() > 1e-14 else norms[v]
		out[v * 3] = n.x
		out[v * 3 + 1] = n.y
		out[v * 3 + 2] = n.z
	return out


static func _noise3(p: Vector3, seed_value: int) -> Vector3:
	var q: Vector3i = Vector3i((p * 100.0).round())
	var h: int = hash([q.x, q.y, q.z, seed_value])
	var x: float = float(h & 1023) / 1023.0 - 0.5
	var y: float = float((h >> 10) & 1023) / 1023.0 - 0.5
	var z: float = float((h >> 20) & 1023) / 1023.0 - 0.5
	return Vector3(x, y, z) * 2.0
