# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name MeshKit
extends RefCounted
## The shared mesh building kit. It collects triangles with normals and linear
## vertex colors, then builds one ArrayMesh. Shape helpers take local points
## or a Transform3D. Winding is fixed from the normals given, so callers never
## have to think about it.
##
## How a builder uses it:
##   var kit: MeshKit = MeshKit.new()
##   kit.block(Vector3(-1, 0, -1), Vector3(1, 2, 1), style.color("cream"))
##   kit.cylinder(Vector3(0, 2, 0), Vector3(0, 3, 0), 0.4, 0.0, style.tube_sides, style.color("red"))
##   var result: ModelResult = ModelResult.new()
##   result.mesh = kit.build()
##   result.triangles = kit.tri_count()
## Colors come from ModelStyle.color(), which already returns linear colors.
##
## Player colors (DESIGN, paint): a part the player may recolor is marked as
## one of four paint slots with its own color, after its triangles are added:
##   var s: int = kit.size()
##   kit.block(...)                              # the roof, in red
##   kit.paint_from(s, 0, style.color("red"))    # slot 0, own color red
## or, for every vertex of one color at once, at the end of the builder:
##   kit.paint_color(0, style.color("red"))
## Paint last: after grade_from(), tint_from() and the like. Unpainted, the
## model looks exactly as before. A slot's own color is the first one given
## for it: later calls for the same slot only mark more parts, and those keep
## how light or dark they are against the first (paint the main color first). The shader swaps the color only on things
## the player painted, keeping each vertex's light and dark against the own
## color, so a darker side stays darker in the new color. Glow parts (lamps)
## keep their light unless the slot is marked as a light.

var verts: PackedVector3Array = PackedVector3Array()
var norms: PackedVector3Array = PackedVector3Array()
var cols: PackedColorArray = PackedColorArray()
## The own color's luminance per paint slot, 0 for a slot not used. build()
## leaves it on the mesh (meta "paint_lum") for ModelCache.
var paint_lum: Vector4 = Vector4.ZERO

## Paint slots in the vertex alpha: a painted vertex's alpha is its finish
## (ModelStyle.FINISH_*) less PAINT_STEP times (slot + 1). The finish still
## reads the same everywhere (it rounds to steps of 0.2).
const PAINT_STEP: float = 0.02
const PAINT_SLOTS: int = 4

## Threads on which build() keeps each mesh's triangle lists on the mesh
## (meta "tris": [verts, norms, cols]), so the view can merge and copy a
## model built there without reading its meshes back from the graphics card.
## The model building workers turn it on (keep_lists()).
static var _keep_threads: Dictionary[int, bool] = {}
static var _keep_guard: Mutex = Mutex.new()
## See headless_serial(): -1 not known yet, 0 no, 1 yes.
static var _serial_known: int = -1
static var _mesh_guard: Mutex = Mutex.new()


## Turns keeping triangle lists on or off for the calling thread.
static func keep_lists(on: bool) -> void:
	var id: int = OS.get_thread_caller_id()
	_keep_guard.lock()
	if on:
		_keep_threads[id] = true
	else:
		_keep_threads.erase(id)
	_keep_guard.unlock()


## A mesh's triangle lists kept by build(): [verts, norms, cols], or [] when
## none were kept.
static func kept_lists(mesh: Mesh) -> Array:
	if mesh == null or not mesh.has_meta("tris"):
		return []
	return mesh.get_meta("tris") as Array


## True when build() keeps triangle lists on the calling thread.
static func keeping() -> bool:
	_keep_guard.lock()
	var keep: bool = not _keep_threads.is_empty() and _keep_threads.has(OS.get_thread_caller_id())
	_keep_guard.unlock()
	return keep


## A one surface triangle mesh's triangle lists, [verts, norms, cols], with
## one entry per corner: the kept ones when build() kept them, else read back
## from the server and checked. [] when the mesh has no such surface, or the
## server gives nothing usable back. On a worker, keep the lists
## (keep_lists()): a read back there holds the main thread up until the
## graphics chip is done, and the headless server can lose a mesh made on a
## worker while the main thread makes meshes too, which gives empty arrays.
static func lists_of(mesh: Mesh) -> Array:
	if mesh == null or mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return []
	var kept: Array = kept_lists(mesh)
	if kept.size() == 3:
		return kept
	var arr: Array = mesh.surface_get_arrays(0)
	if arr.size() != Mesh.ARRAY_MAX or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array) or not (arr[Mesh.ARRAY_NORMAL] is PackedVector3Array) or not (arr[Mesh.ARRAY_COLOR] is PackedColorArray):
		return []
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	if v.is_empty() or n.size() != v.size() or c.size() != v.size():
		return []
	if not (arr[Mesh.ARRAY_INDEX] is PackedInt32Array) or (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		return [v, n, c]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var ov: PackedVector3Array = PackedVector3Array()
	var on: PackedVector3Array = PackedVector3Array()
	var oc: PackedColorArray = PackedColorArray()
	for i: int in idx:
		if i < 0 or i >= v.size():
			return []
		ov.append(v[i])
		on.append(n[i])
		oc.append(c[i])
	return [ov, on, oc]


## Colors as a mesh stores them: 8 bits a channel, cut down (as the engine
## does). The kept lists hold the colors as they were given; code that picks
## vertices by color sees the same colors from them as from a read back. A
## color read back already comes back as it was.
static func as_stored(cols: PackedColorArray) -> PackedColorArray:
	var out: PackedColorArray = cols.duplicate()
	for i: int in out.size():
		var c: Color = out[i]
		out[i] = Color(floorf(c.r * 255.0 + 0.001) / 255.0, floorf(c.g * 255.0 + 0.001) / 255.0, floorf(c.b * 255.0 + 0.001) / 255.0, floorf(c.a * 255.0 + 0.001) / 255.0)
	return out


## Every vertex position of a mesh, all surfaces: the kept lists when build()
## kept them, else read back from the server (see lists_of()). Empty when the
## server gives nothing usable back.
static func verts_of(mesh: Mesh) -> PackedVector3Array:
	if mesh == null:
		return PackedVector3Array()
	var kept: Array = kept_lists(mesh)
	if kept.size() == 3 and mesh.get_surface_count() == 1:
		return kept[0]
	var out: PackedVector3Array = PackedVector3Array()
	for s: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		if arr.size() == Mesh.ARRAY_MAX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			out.append_array(arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


## True when meshes must be made one at a time: under the headless
## server (tests and tools), whose mesh table is not safe for two threads
## making meshes at once (it loses meshes, then the engine can crash). The
## real renderers are safe, so on a phone or a PC nothing waits. Made under
## _mesh_guard: build() here, and anything else that makes meshes on a
## worker (MeshKit.serial_mesh()).
static func headless_serial() -> bool:
	if _serial_known < 0:
		_serial_known = 1 if DisplayServer.get_name() == "headless" else 0
	return _serial_known == 1


## A new mesh with the given surfaces added, made under the headless guard
## (headless_serial()). surfaces: [[primitive, arrays], ...].
static func serial_mesh(surfaces: Array) -> ArrayMesh:
	var serial: bool = headless_serial()
	if serial:
		_mesh_guard.lock()
	var mesh: ArrayMesh = ArrayMesh.new()
	for sf: Array in surfaces:
		mesh.add_surface_from_arrays(int(sf[0]) as Mesh.PrimitiveType, sf[1] as Array)
	if serial:
		_mesh_guard.unlock()
	return mesh


## Lets go of the triangle lists kept on a mesh.
static func drop_lists(mesh: Mesh) -> void:
	if mesh != null and mesh.has_meta("tris"):
		mesh.remove_meta("tris")


func tri_count() -> int:
	return int(verts.size() / 3.0)


## Number of vertices so far. Use it as the start index for the *_from helpers.
func size() -> int:
	return verts.size()


func clear() -> void:
	verts = PackedVector3Array()
	norms = PackedVector3Array()
	cols = PackedColorArray()
	paint_lum = Vector4.ZERO


## Marks every vertex from index start on as paint slot (0 to 3), whose own
## color is own. light: the slot is a light, so its glow parts take the
## player's color too (else glow parts stay as they are).
func paint_from(start: int, slot: int, own: Color, light: bool = false) -> void:
	if slot < 0 or slot >= PAINT_SLOTS:
		push_warning("MeshKit.paint_from: slot %d is not 0 to 3" % slot)
		return
	for i: int in range(maxi(start, 0), cols.size()):
		_paint_vertex(i, slot, light)
	if paint_lum[slot] <= 0.0:
		paint_lum[slot] = maxf(lum(own), 0.0001)


## Marks as paint slot (0 to 3) every vertex, from index start on, whose
## color is own with the same finish, or own made lighter or darker (by
## shade_base_from(), a darker side and the like, 0.6 to 1.25 times). The
## quickest way to make one color of a finished model paintable. A grey next
## to a white of the same finish counts as a darker white: use paint_from()
## where that matters.
func paint_color(slot: int, own: Color, light: bool = false, start: int = 0) -> void:
	if slot < 0 or slot >= PAINT_SLOTS:
		push_warning("MeshKit.paint_color: slot %d is not 0 to 3" % slot)
		return
	var own_l: float = maxf(lum(own), 0.0001)
	var own_f: float = finish_of(own.a)
	var r: float = own.r / own_l
	var g: float = own.g / own_l
	var b: float = own.b / own_l
	for i: int in range(maxi(start, 0), cols.size()):
		var c: Color = cols[i]
		if absf(finish_of(c.a) - own_f) > 0.01:
			continue
		var l: float = lum(c)
		var k: float = l / own_l
		if k < 0.6 or k > 1.25:
			continue
		if absf(c.r / l - r) < 0.05 and absf(c.g / l - g) < 0.05 and absf(c.b / l - b) < 0.05:
			_paint_vertex(i, slot, light)
	if paint_lum[slot] <= 0.0:
		paint_lum[slot] = own_l


func _paint_vertex(i: int, slot: int, light: bool) -> void:
	var c: Color = cols[i]
	var fin: float = finish_of(c.a)
	if fin < 0.1:
		return
	if absf(fin - ModelStyle.FINISH_GLOW) < 0.01 and not light:
		return
	c.a = fin - PAINT_STEP * float(slot + 1)
	cols[i] = c


## The finish of a vertex alpha, painted or not.
static func finish_of(a: float) -> float:
	# Flow (0) and neon (0.06) sit under the paint steps of glow and are
	# never painted.
	if a < 0.1:
		return ModelStyle.FINISH_FLOW if a < 0.03 else ModelStyle.FINISH_NEON
	return ceilf(a * 5.0 - 0.05) * 0.2


## The paint slot of a vertex alpha, -1 for none.
static func slot_of(a: float) -> int:
	return roundi((finish_of(a) - a) / PAINT_STEP) - 1


## Linear luminance, as the shader takes it.
static func lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## Bakes a paint into the vertices from index start on, on the CPU, the same
## way the shader does (for meshes merged out of many things, such as the far
## static mesh): paint is four color indices (-1 the own color), lum the own
## luminance per slot (ModelResult.paint_lum).
func bake_paint_from(start: int, paint: PackedInt32Array, lum_by_slot: Vector4) -> void:
	if paint.size() < PAINT_SLOTS:
		return
	for i: int in range(maxi(start, 0), cols.size()):
		var c: Color = cols[i]
		var slot: int = slot_of(c.a)
		# A lamp (ModelStyle.FINISH_LAMP) reads as a fifth slot: never painted.
		if slot < 0 or slot >= PAINT_SLOTS or paint[slot] < 0:
			continue
		var pc: Color = PaintPalette.color_of(paint[slot]).srgb_to_linear()
		var k: float = clampf(lum(c) / maxf(lum_by_slot[slot], 0.02), 0.0, 2.0)
		cols[i] = Color(pc.r * k, pc.g * k, pc.b * k, finish_of(c.a))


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


## Quad with its own normal and color per corner.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	tri(a, b, c, na, nb, nc, ca, cb, cc)
	tri(a, c, d, na, nc, nd, ca, cc, cd)


## Box with bevelled edges. half is the half size in local space. r is the
## edge radius: leave it at -1 for the style bevel (ModelStyle.BEVEL, made
## smaller on thin parts and left off on tiny ones), or pass 0 for sharp
## edges. k is the number of steps in each rounded band; k = 1 is a soft
## chamfer that shades like a round edge (44 triangles).
func box(xf: Transform3D, half: Vector3, col: Color, r: float = -1.0, k: int = 1) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	var least: float = minf(half.x, minf(half.y, half.z))
	if r < 0.0:
		r = auto_bevel(half)
	if r <= 0.0001 or k <= 0 or least <= 0.0001:
		_box_flat(xf, nb, half, col)
		return
	var rr: float = minf(r, least)
	if k == 1:
		_box_chamfer(xf, nb, half, rr, col)
		return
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


## The style bevel for a box of this half size: ModelStyle.BEVEL, at most a
## third of the thinnest side, and none when the box is tiny (under 5 cm
## thick), so small dense parts stay cheap.
static func auto_bevel(half: Vector3) -> float:
	var least: float = minf(half.x, minf(half.y, half.z))
	if least < 0.025:
		return 0.0
	return minf(ModelStyle.BEVEL, least * 0.34)


## A box with one soft chamfer on every edge: 6 faces, 12 edge bands and 8
## corner triangles. Each band takes the normals of the two faces it joins, so
## light rolls over the edge like a rounded corner.
func _box_chamfer(xf: Transform3D, nb: Basis, half: Vector3, r: float, col: Color) -> void:
	var inn: Vector3 = half - Vector3(r, r, r)
	var axn: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var pts: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = Vector3.ZERO
				p[axis] = s * half[axis]
				p[u] = corner.x * inn[u]
				p[v] = corner.y * inn[v]
				pts.append(xf * p)
			var n: Vector3 = (nb * (axn[axis] * s)).normalized()
			quad(pts[0], pts[1], pts[2], pts[3], n, n, n, n, col, col, col, col)
	# Edge bands: between face a (sign sa) and face b (sign sb), along axis c.
	for a: int in 3:
		var b: int = (a + 1) % 3
		var c: int = (a + 2) % 3
		for sa: float in [-1.0, 1.0]:
			for sb: float in [-1.0, 1.0]:
				var na: Vector3 = (nb * (axn[a] * sa)).normalized()
				var nbn: Vector3 = (nb * (axn[b] * sb)).normalized()
				var pts: Array[Vector3] = []
				for end: float in [-1.0, 1.0]:
					var pa: Vector3 = Vector3.ZERO
					pa[a] = sa * half[a]
					pa[b] = sb * inn[b]
					pa[c] = end * inn[c]
					var pb: Vector3 = Vector3.ZERO
					pb[a] = sa * inn[a]
					pb[b] = sb * half[b]
					pb[c] = end * inn[c]
					pts.append(xf * pa)
					pts.append(xf * pb)
				quad(pts[0], pts[2], pts[3], pts[1], na, na, nbn, nbn, col, col, col, col)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var px: Vector3 = xf * Vector3(sx * half.x, sy * inn.y, sz * inn.z)
				var py: Vector3 = xf * Vector3(sx * inn.x, sy * half.y, sz * inn.z)
				var pz: Vector3 = xf * Vector3(sx * inn.x, sy * inn.y, sz * half.z)
				var nx: Vector3 = (nb * Vector3(sx, 0, 0)).normalized()
				var ny: Vector3 = (nb * Vector3(0, sy, 0)).normalized()
				var nz: Vector3 = (nb * Vector3(0, 0, sz)).normalized()
				tri(px, py, pz, nx, ny, nz, col, col, col)


## Axis aligned box from two corners. r works as in box(): -1 is the style
## bevel, 0 is sharp.
func block(lo: Vector3, hi: Vector3, col: Color, r: float = -1.0, k: int = 1) -> void:
	var xf: Transform3D = Transform3D(Basis.IDENTITY, (lo + hi) * 0.5)
	box(xf, (hi - lo).abs() * 0.5, col, r, k)


## Spins a profile of (radius, height) points around the local Y axis. The
## profile runs bottom to top. smooth makes the sides round; otherwise faceted.
## side_colors, when given, colors each side in turn (stripes).
func lathe(xf: Transform3D, profile: PackedVector2Array, sides: int, col: Color, smooth: bool = true, phase: float = 0.0, side_colors: PackedColorArray = PackedColorArray(), smooth_angle: float = 50.0) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	var count: int = profile.size()
	if count < 2 or sides < 3:
		return
	var seg_n: PackedVector2Array = PackedVector2Array()
	for j: int in count - 1:
		var d: Vector2 = profile[j + 1] - profile[j]
		seg_n.append(Vector2(d.y, -d.x).normalized())
	var limit: float = cos(deg_to_rad(smooth_angle))
	# Each corner is worked out once and shared by the quads that meet there
	# (same math as working it out per quad, so the mesh is the same).
	var cs: PackedFloat64Array = PackedFloat64Array()
	var sn: PackedFloat64Array = PackedFloat64Array()
	var w: int = sides + 1
	for i: int in w:
		var a: float = phase + TAU * float(i) / float(sides)
		cs.append(cos(a))
		sn.append(sin(a))
	var ring: PackedVector3Array = PackedVector3Array()
	ring.resize(count * w)
	for j: int in count:
		var pj: Vector2 = profile[j]
		for i: int in w:
			ring[j * w + i] = xf * Vector3(pj.x * cs[i], pj.y, pj.x * sn[i])
	# Smooth normals at the low and high end of each segment, per corner.
	var n_lo_ring: PackedVector3Array = PackedVector3Array()
	var n_hi_ring: PackedVector3Array = PackedVector3Array()
	if smooth:
		n_lo_ring.resize((count - 1) * w)
		n_hi_ring.resize((count - 1) * w)
		for j: int in count - 1:
			var n_lo: Vector2 = seg_n[j]
			var n_hi: Vector2 = seg_n[j]
			if j > 0 and seg_n[j - 1].dot(seg_n[j]) > limit:
				n_lo = (seg_n[j - 1] + seg_n[j]).normalized()
			if j < count - 2 and seg_n[j + 1].dot(seg_n[j]) > limit:
				n_hi = (seg_n[j + 1] + seg_n[j]).normalized()
			for i: int in w:
				n_lo_ring[j * w + i] = (nb * Vector3(n_lo.x * cs[i], n_lo.y, n_lo.x * sn[i])).normalized()
				n_hi_ring[j * w + i] = (nb * Vector3(n_hi.x * cs[i], n_hi.y, n_hi.x * sn[i])).normalized()
	for i: int in sides:
		var c: Color = col
		if side_colors.size() > 0:
			c = side_colors[i % side_colors.size()]
		var cm: float = 0.0
		var sm: float = 0.0
		if not smooth:
			var am: float = ((phase + TAU * float(i) / float(sides)) + (phase + TAU * float(i + 1) / float(sides))) * 0.5
			cm = cos(am)
			sm = sin(am)
		for j: int in count - 1:
			if profile[j].distance_to(profile[j + 1]) < 1e-6:
				continue
			var k0: int = j * w + i
			var k1: int = (j + 1) * w + i
			if smooth:
				quad(ring[k0], ring[k0 + 1], ring[k1 + 1], ring[k1], n_lo_ring[k0], n_lo_ring[k0 + 1], n_hi_ring[k0 + 1], n_hi_ring[k0], c, c, c, c)
			else:
				var s2: Vector2 = seg_n[j]
				var nf: Vector3 = (nb * Vector3(s2.x * cm, s2.y, s2.x * sm)).normalized()
				quad(ring[k0], ring[k0 + 1], ring[k1 + 1], ring[k1], nf, nf, nf, nf, c, c, c, c)


## Cylinder or cone from a to b. Caps close the ends.
func cylinder(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, caps: bool = true, smooth: bool = true) -> void:
	if a.distance_squared_to(b) < 1e-10:
		return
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


## Sphere or ellipsoid, smooth unless told otherwise. scale stretches it in
## local space, rot turns it. The default sides and rings match the style knobs.
func sphere(center: Vector3, radius: float, col: Color, sides: int = 14, rings: int = 9, smooth: bool = true, scale: Vector3 = Vector3.ONE, rot: Basis = Basis.IDENTITY) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in rings + 1:
		var phi: float = PI * float(j) / float(rings)
		prof.append(Vector2(radius * sin(phi), -radius * cos(phi)))
	var xf: Transform3D = Transform3D(rot * Basis.from_scale(scale), center)
	lathe(xf, prof, sides, col, smooth, 0.0, PackedColorArray(), 89.0)


## Extrudes a flat outline (x, z points, any winding, no holes) straight up
## from y0 to y1, with a top and bottom cap.
func extrude(outline: PackedVector2Array, y0: float, y1: float, col: Color, xf: Transform3D = Transform3D.IDENTITY, caps: bool = true) -> void:
	var n: int = outline.size()
	if n < 3:
		return
	var nb: Basis = xf.basis.inverse().transposed()
	# The winding of the outline says which side of each edge is outside, so
	# concave outlines (stars, hearts) get their side walls right too.
	var area: float = 0.0
	for i: int in n:
		area += outline[i].cross(outline[(i + 1) % n])
	var turn: float = 1.0 if area > 0.0 else -1.0
	for i: int in n:
		var p0: Vector2 = outline[i]
		var p1: Vector2 = outline[(i + 1) % n]
		var a: Vector3 = xf * Vector3(p0.x, y0, p0.y)
		var b: Vector3 = xf * Vector3(p1.x, y0, p1.y)
		var c: Vector3 = xf * Vector3(p1.x, y1, p1.y)
		var d: Vector3 = xf * Vector3(p0.x, y1, p0.y)
		var edge: Vector2 = p1 - p0
		var side: Vector3 = Vector3(edge.y, 0.0, -edge.x) * turn
		quad_flat(a, b, c, d, col, nb * side)
	if not caps:
		return
	var ids: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	var i: int = 0
	while i + 2 < ids.size():
		for y: float in [y0, y1]:
			var hint: Vector3 = nb * (Vector3.UP if y == y1 else Vector3.DOWN)
			var p0: Vector2 = outline[ids[i]]
			var p1: Vector2 = outline[ids[i + 1]]
			var p2: Vector2 = outline[ids[i + 2]]
			tri_flat(xf * Vector3(p0.x, y, p0.y), xf * Vector3(p1.x, y, p1.y), xf * Vector3(p2.x, y, p2.y), col, hint)
		i += 3


## Sweeps a closed 2D shape along a path. pts, rights and ups give the frame
## at each sample. The shape is in (right, up) units around center. smooth
## takes normals from the center outward, so round shapes look round.
func sweep(pts: PackedVector3Array, rights: PackedVector3Array, ups: PackedVector3Array, shape: PackedVector2Array, center: Vector2, col: Color, smooth: bool, closed_path: bool = false) -> void:
	var n_pts: int = pts.size()
	var n_shape: int = shape.size()
	if n_pts < 2 or n_shape < 2:
		return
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


## A regular polygon shape for sweep(), radius r with the given number of sides.
static func ring_shape(r: float, sides: int, phase: float = 0.0) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in sides:
		var a: float = phase + TAU * float(i) / float(sides)
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


## Flat disc made of a fan. Alpha is 1 at the middle and 0 at the rim, which
## the light pool shader turns into a falloff.
func pool(center: Vector3, radius: float, col: Color, sides: int = 16) -> void:
	var mid: Color = Color(col.r, col.g, col.b, 1.0)
	var rim: Color = Color(col.r, col.g, col.b, 0.0)
	for i: int in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var p0: Vector3 = center + Vector3(cos(a0), 0.0, sin(a0)) * radius
		var p1: Vector3 = center + Vector3(cos(a1), 0.0, sin(a1)) * radius
		tri(center, p0, p1, Vector3.UP, Vector3.UP, Vector3.UP, mid, rim, rim)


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
		# The finish (alpha) is never blended: it takes the nearer end's.
		var c: Color = c0.lerp(c1, t)
		c.a = c0.a if t < 0.5 else c1.a
		cols[i] = c


## Darkens vertices near y0, fading out by y1. Cheap contact shading.
func shade_base_from(start: int, y0: float, y1: float, dark: float) -> void:
	for i: int in range(start, verts.size()):
		var t: float = clampf((verts[i].y - y0) / maxf(y1 - y0, 0.0001), 0.0, 1.0)
		var f: float = lerpf(dark, 1.0, t)
		var c: Color = cols[i]
		cols[i] = Color(c.r * f, c.g * f, c.b * f, c.a)


## Multiplies the color of every vertex from index start on.
func tint_from(start: int, mul: Color) -> void:
	for i: int in range(start, verts.size()):
		var c: Color = cols[i]
		cols[i] = Color(c.r * mul.r, c.g * mul.g, c.b * mul.b, c.a)


## Moves every vertex from index start on by a transform (normals follow).
func transform_from(start: int, xf: Transform3D) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	for i: int in range(start, verts.size()):
		verts[i] = xf * verts[i]
		norms[i] = (nb * norms[i]).normalized()


## Copies another kit's triangles into this one, moved by xf.
func append_kit(other: MeshKit, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var start: int = verts.size()
	verts.append_array(other.verts)
	norms.append_array(other.norms)
	cols.append_array(other.cols)
	for k: int in PAINT_SLOTS:
		if other.paint_lum[k] > 0.0 and paint_lum[k] <= 0.0:
			paint_lum[k] = other.paint_lum[k]
	if xf != Transform3D.IDENTITY:
		transform_from(start, xf)


# --- Shape helpers for the "Bright day at the fair" direction. ---------------
# Every helper takes linear colors from ModelStyle and keeps their alpha, so
# wrap a color in ModelStyle.gloss(), metal(), glass() or glow() to set its
# finish. Helpers that face a direction use local +Z as the front and +Y as up.


## Half sphere sitting on its rim at center, round side up. height_scale
## squashes or stretches it (0.5 makes a low dome). base closes the bottom.
func dome(center: Vector3, radius: float, col: Color, sides: int = 14, rings: int = 5, height_scale: float = 1.0, base: bool = false) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	if base:
		prof.append(Vector2(0.0, 0.0))
	for j: int in rings + 1:
		var phi: float = PI * 0.5 * float(j) / float(rings)
		prof.append(Vector2(radius * cos(phi), radius * sin(phi) * height_scale))
	lathe(Transform3D(Basis.IDENTITY, center), prof, sides, col, true, 0.0, PackedColorArray(), 89.0)


## A ring (donut) around local Y of xf. major is the ring radius, minor the
## tube radius. side_colors, when given, colors the ring in turn (sprinkles,
## stripes).
func torus(xf: Transform3D, major: float, minor: float, col: Color, sides: int = 16, tube_sides: int = 8, side_colors: PackedColorArray = PackedColorArray()) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	for i: int in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var c: Color = col if side_colors.is_empty() else side_colors[i % side_colors.size()]
		for j: int in tube_sides:
			var b0: float = TAU * float(j) / float(tube_sides)
			var b1: float = TAU * float(j + 1) / float(tube_sides)
			var pts: Array[Vector3] = []
			var nrm: Array[Vector3] = []
			for ab: Vector2 in [Vector2(a0, b0), Vector2(a1, b0), Vector2(a1, b1), Vector2(a0, b1)]:
				var radial: Vector3 = Vector3(cos(ab.x), 0.0, sin(ab.x))
				var n: Vector3 = radial * cos(ab.y) + Vector3.UP * sin(ab.y)
				pts.append(xf * (radial * major + n * minor))
				nrm.append((nb * n).normalized())
			quad(pts[0], pts[1], pts[2], pts[3], nrm[0], nrm[1], nrm[2], nrm[3], c, c, c, c)


## A pill from a to b: a tube with round ends.
func capsule(a: Vector3, b: Vector3, radius: float, col: Color, sides: int = 10, cap_rings: int = 3) -> void:
	var length: float = a.distance_to(b)
	if length < 1e-5:
		sphere(a, radius, col, sides, cap_rings * 2)
		return
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in cap_rings + 1:
		var phi: float = PI * 0.5 * float(j) / float(cap_rings)
		prof.append(Vector2(radius * sin(phi), radius - radius * cos(phi)))
	for j: int in cap_rings + 1:
		var phi2: float = PI * 0.5 + PI * 0.5 * float(j) / float(cap_rings)
		prof.append(Vector2(radius * sin(phi2), length + radius - radius * cos(phi2)))
	var xf: Transform3D = frame_between(a, b)
	xf.origin = a - (b - a).normalized() * radius
	lathe(xf, prof, sides, col, true, 0.0, PackedColorArray(), 89.0)


## Outline of a star in the XY plane, first point straight up.
static func star_outline(r_out: float, r_in: float, points: int = 5) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in points * 2:
		var a: float = PI * 0.5 + PI * float(i) / float(points)
		var r: float = r_out if i % 2 == 0 else r_in
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


## Outline of a heart in the XY plane, size across about 2 * r, point down.
static func heart_outline(r: float, steps: int = 20) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in steps:
		var t: float = TAU * float(i) / float(steps)
		var x: float = 16.0 * pow(sin(t), 3.0)
		var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		out.append(Vector2(x, y + 2.0) * r / 16.0)
	return out


## A flat shape (outline in local X and Y) with thickness along local Z,
## front facing +Z, centered on z = 0. For badges, stars, hearts and signs.
func plate(xf: Transform3D, outline: PackedVector2Array, depth: float, col: Color) -> void:
	var flipped: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in outline:
		flipped.append(Vector2(p.x, -p.y))
	# Extrude works in (x, z) and goes up Y; turn its Y into our Z.
	var turn: Transform3D = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	extrude(flipped, -depth * 0.5, depth * 0.5, col, xf * turn)


## A standing star badge facing +Z of xf.
func star(xf: Transform3D, r_out: float, depth: float, col: Color, points: int = 5, inner: float = 0.45) -> void:
	plate(xf, star_outline(r_out, r_out * inner, points), depth, col)


## A standing heart badge facing +Z of xf.
func heart(xf: Transform3D, r: float, depth: float, col: Color) -> void:
	plate(xf, heart_outline(r), depth, col)


## A striped awning on a shop front. It hangs from the back edge (local z = 0,
## y = 0) and slopes down and out to z = depth, y = -drop, across local X
## (width). Stripes alternate col_a and col_b. Each stripe is a soft pleat
## (raised in the middle) and ends in a round scallop below the front edge.
func awning(xf: Transform3D, width: float, depth: float, drop: float, stripes: int, col_a: Color, col_b: Color) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	var count: int = maxi(stripes, 1)
	var w: float = width / float(count)
	var up: Vector3 = Vector3(0.0, depth, drop).normalized()
	var front: Vector3 = (nb * Vector3.BACK).normalized()
	var rise: Vector3 = up * minf(w, 0.6) * 0.12
	for i: int in count:
		var c: Color = col_a if i % 2 == 0 else col_b
		var x0: float = -width * 0.5 + w * float(i)
		var x1: float = x0 + w
		var xc: float = (x0 + x1) * 0.5
		var b0: Vector3 = Vector3(x0, 0.0, 0.0)
		var b1: Vector3 = Vector3(x1, 0.0, 0.0)
		var bc: Vector3 = Vector3(xc, 0.0, 0.0) + rise
		var f0: Vector3 = Vector3(x0, -drop, depth)
		var f1: Vector3 = Vector3(x1, -drop, depth)
		var fc: Vector3 = Vector3(xc, -drop, depth) + rise
		var n0: Vector3 = (nb * (up - Vector3.RIGHT * 0.45)).normalized()
		var n1: Vector3 = (nb * (up + Vector3.RIGHT * 0.45)).normalized()
		var nc: Vector3 = (nb * up).normalized()
		quad(xf * b0, xf * bc, xf * fc, xf * f0, n0, nc, nc, n0, c, c, c, c)
		quad(xf * bc, xf * b1, xf * f1, xf * fc, nc, n1, n1, nc, c, c, c, c)
		var under: Vector3 = (nb * -up).normalized()
		quad(xf * b0, xf * b1, xf * f1, xf * f0, under, under, under, under, c, c, c, c)
		# Scallop: a half disc under the front edge, both sides.
		var r: float = w * 0.5
		var seg: int = 6
		var qc: Vector3 = Vector3(xc, -drop, depth)
		for s: int in seg:
			var a0: float = PI * float(s) / float(seg)
			var a1: float = PI * float(s + 1) / float(seg)
			var q0: Vector3 = Vector3(xc + cos(a0) * r, -drop - sin(a0) * r * 0.8, depth)
			var q1: Vector3 = Vector3(xc + cos(a1) * r, -drop - sin(a1) * r * 0.8, depth)
			tri(xf * qc, xf * q0, xf * q1, front, front, front, c, c, c)
			tri(xf * qc, xf * q1, xf * q0, -front, -front, -front, c, c, c)


## Points along a hanging string from a to b that sags by sag at the middle.
static func sag_points(a: Vector3, b: Vector3, sag: float, count: int) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var n: int = maxi(count, 1)
	for i: int in n + 1:
		var t: float = float(i) / float(n)
		out.append(a.lerp(b, t) + Vector3(0.0, -sag * 4.0 * t * (1.0 - t), 0.0))
	return out


## A string of little triangle flags hanging between a and b. colors are used
## in turn. size is the flag height. Flags are two sided.
func bunting(a: Vector3, b: Vector3, sag: float, flags: int, colors: PackedColorArray, size: float = 0.35, line_col: Color = Color(1, 1, 1)) -> void:
	var pts: PackedVector3Array = sag_points(a, b, sag, maxi(flags, 1) * 2)
	_wire(pts, 0.012, line_col)
	var along: Vector3 = (b - a)
	along.y = 0.0
	var side: Vector3 = along.normalized().cross(Vector3.UP) if along.length() > 1e-4 else Vector3.BACK
	for i: int in flags:
		var p0: Vector3 = pts[i * 2]
		var p1: Vector3 = pts[i * 2 + 1]
		var tip: Vector3 = (p0 + p1) * 0.5 + Vector3(0.0, -size, 0.0)
		var c: Color = colors[i % colors.size()] if colors.size() > 0 else Color(1, 1, 1)
		tri(p0, p1, tip, side, side, side, c, c, c)
		tri(p0, tip, p1, -side, -side, -side, c, c, c)


## A string of bulbs along a polyline: a thin wire and a glowing bulb every
## spacing meters. colors are used in turn, each with the glow finish.
func bulb_string(points: PackedVector3Array, spacing: float, colors: PackedColorArray, radius: float = 0.07, wire_col: Color = Color(0.016, 0.03, 0.1)) -> void:
	if points.size() < 2:
		return
	_wire(points, 0.01, wire_col)
	var step: float = maxf(spacing, 0.05)
	var carry: float = step * 0.5
	var k: int = 0
	for i: int in points.size() - 1:
		var p0: Vector3 = points[i]
		var p1: Vector3 = points[i + 1]
		var seg: float = p0.distance_to(p1)
		var d: float = carry
		while d <= seg:
			var p: Vector3 = p0.lerp(p1, d / maxf(seg, 1e-5))
			var c: Color = colors[k % colors.size()] if colors.size() > 0 else Color(1.0, 0.9, 0.6)
			sphere(p + Vector3(0.0, -radius, 0.0), radius, Color(c, ModelStyle.FINISH_GLOW), 6, 3)
			k += 1
			d += step
		carry = d - seg


## A thin round wire through points (6 sided, no caps).
func _wire(points: PackedVector3Array, radius: float, col: Color) -> void:
	for i: int in points.size() - 1:
		cylinder(points[i], points[i + 1], radius, radius, 4, col, false, true)


## A railing from a to b (both on the ground): posts every spacing meters,
## a top rail and a middle rail. Round rails, square posts.
func railing(a: Vector3, b: Vector3, height: float, post_col: Color, rail_col: Color, spacing: float = 1.0, post: float = 0.06, rail: float = 0.035) -> void:
	var length: float = a.distance_to(b)
	var count: int = maxi(1, ceili(length / maxf(spacing, 0.1)))
	for i: int in count + 1:
		var p: Vector3 = a.lerp(b, float(i) / float(count))
		block(p + Vector3(-post, 0.0, -post), p + Vector3(post, height, post), post_col, 0.0)
		sphere(p + Vector3(0.0, height + post * 0.4, 0.0), post * 1.3, post_col, 6, 3)
	var up: Vector3 = Vector3(0.0, height - rail, 0.0)
	cylinder(a + up, b + up, rail, rail, 6, rail_col, false)
	cylinder(a + up * 0.5, b + up * 0.5, rail * 0.8, rail * 0.8, 6, rail_col, false)


## Steps going up along local +Z of xf: width across X, total rise and run.
func stairs(xf: Transform3D, width: float, rise: float, run: float, steps: int, col: Color, nose_col: Color = Color(-1, -1, -1)) -> void:
	var n: int = maxi(steps, 1)
	var h: float = rise / float(n)
	var d: float = run / float(n)
	for i: int in n:
		var lo: Vector3 = Vector3(-width * 0.5, 0.0, d * float(i))
		var hi: Vector3 = Vector3(width * 0.5, h * float(i + 1), d * float(i + 1))
		box(xf * Transform3D(Basis.IDENTITY, (lo + hi) * 0.5), (hi - lo) * 0.5, col, 0.0)
		if nose_col.r >= 0.0:
			var nl: Vector3 = Vector3(-width * 0.5, h * float(i + 1) - 0.03, d * float(i))
			var nh: Vector3 = Vector3(width * 0.5, h * float(i + 1) + 0.01, d * float(i) + 0.06)
			box(xf * Transform3D(Basis.IDENTITY, (nl + nh) * 0.5), (nh - nl) * 0.5, nose_col, 0.0)


## A sign board facing +Z of xf, centered on its origin, with a raised frame.
## size is the board's width and height.
func sign_board(xf: Transform3D, size: Vector2, depth: float, board_col: Color, frame_col: Color, frame: float = 0.08) -> void:
	box(xf, Vector3(size.x * 0.5, size.y * 0.5, depth * 0.5), board_col)
	var fz: float = depth * 0.5 + frame * 0.25
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	for bar: Array in [[Vector3(0, hy, fz), Vector3(hx + frame * 0.5, frame * 0.5, frame * 0.5)], [Vector3(0, -hy, fz), Vector3(hx + frame * 0.5, frame * 0.5, frame * 0.5)], [Vector3(hx, 0, fz), Vector3(frame * 0.5, hy, frame * 0.5)], [Vector3(-hx, 0, fz), Vector3(frame * 0.5, hy, frame * 0.5)]]:
		box(xf * Transform3D(Basis.IDENTITY, bar[0] as Vector3), bar[1] as Vector3, frame_col)


## A window facing +Z of xf: a frame with a cross bar and a glass pane set
## slightly back. Glass gets the glass finish.
func window(xf: Transform3D, size: Vector2, frame_col: Color, glass_col: Color, frame: float = 0.07, bars: bool = true) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.01)), Vector3(hx, hy, 0.02), Color(glass_col, ModelStyle.FINISH_GLASS), 0.0)
	var bz: float = frame * 0.5
	var parts: Array[Array] = [[Vector3(0, hy, 0), Vector3(hx + frame * 0.5, frame * 0.5, bz)], [Vector3(0, -hy, 0), Vector3(hx + frame * 0.5, frame * 0.5, bz)], [Vector3(hx, 0, 0), Vector3(frame * 0.5, hy, bz)], [Vector3(-hx, 0, 0), Vector3(frame * 0.5, hy, bz)]]
	if bars:
		parts.append([Vector3(0, 0, 0), Vector3(frame * 0.3, hy, bz * 0.6)])
		parts.append([Vector3(0, 0, 0), Vector3(hx, frame * 0.3, bz * 0.6)])
	for part: Array in parts:
		box(xf * Transform3D(Basis.IDENTITY, part[0] as Vector3), part[1] as Vector3, frame_col)


## An arch in the XY plane of xf, standing on y = 0: two legs and a round top.
## width is the outer width, height the outer height at the top, thickness
## the width of the band, depth its size along Z.
func arch(xf: Transform3D, width: float, height: float, thickness: float, depth: float, col: Color, segments: int = 10) -> void:
	var r_out: float = width * 0.5
	var r_in: float = maxf(r_out - thickness, 0.01)
	var spring: float = maxf(height - r_out, 0.0)
	for sx: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(sx * (r_out - thickness * 0.5), spring * 0.5, 0.0)
		box(xf * Transform3D(Basis.IDENTITY, c), Vector3(thickness * 0.5, spring * 0.5, depth * 0.5), col, 0.0)
	var nb: Basis = xf.basis.inverse().transposed()
	var fz: Vector3 = (nb * Vector3.BACK).normalized()
	var hz: float = depth * 0.5
	for i: int in segments:
		var a0: float = PI * float(i) / float(segments)
		var a1: float = PI * float(i + 1) / float(segments)
		var d0: Vector3 = Vector3(cos(a0), sin(a0), 0.0)
		var d1: Vector3 = Vector3(cos(a1), sin(a1), 0.0)
		var top: Vector3 = Vector3(0.0, spring, 0.0)
		var o0: Vector3 = top + d0 * r_out
		var o1: Vector3 = top + d1 * r_out
		var i0: Vector3 = top + d0 * r_in
		var i1: Vector3 = top + d1 * r_in
		for z: float in [-hz, hz]:
			var off: Vector3 = Vector3(0, 0, z)
			var n: Vector3 = fz if z > 0.0 else -fz
			quad(xf * (o0 + off), xf * (o1 + off), xf * (i1 + off), xf * (i0 + off), n, n, n, n, col, col, col, col)
		var no0: Vector3 = (nb * d0).normalized()
		var no1: Vector3 = (nb * d1).normalized()
		quad(xf * (o0 + Vector3(0, 0, -hz)), xf * (o1 + Vector3(0, 0, -hz)), xf * (o1 + Vector3(0, 0, hz)), xf * (o0 + Vector3(0, 0, hz)), no0, no1, no1, no0, col, col, col, col)
		quad(xf * (i0 + Vector3(0, 0, -hz)), xf * (i1 + Vector3(0, 0, -hz)), xf * (i1 + Vector3(0, 0, hz)), xf * (i0 + Vector3(0, 0, hz)), -no0, -no1, -no1, -no0, col, col, col, col)


## Names pictogram() knows.
const PICTOGRAMS: PackedStringArray = ["star", "heart", "arrow", "cup", "drop", "cross", "bolt", "dot"]


## A round plate facing +Z of xf with a simple raised picture on it (no text):
## star, heart, arrow, cup, drop, cross, bolt or dot. radius is the plate's.
func pictogram(xf: Transform3D, radius: float, plate_col: Color, icon_col: Color, icon: String, rim_col: Color = Color(-1, -1, -1)) -> void:
	var disc: Transform3D = xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	cylinder(disc * Vector3(0, -0.03, 0), disc * Vector3(0, 0.03, 0), radius, radius, 16, plate_col)
	if rim_col.r >= 0.0:
		torus(disc * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), radius, radius * 0.07, rim_col, 16, 4)
	var front: Transform3D = xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.05))
	var s: float = radius * 0.62
	var shape: PackedVector2Array = PackedVector2Array()
	match icon:
		"star":
			shape = star_outline(s, s * 0.45)
		"heart":
			shape = heart_outline(s * 0.95)
		"arrow":
			shape = PackedVector2Array([Vector2(-0.8, 0.25), Vector2(0.1, 0.25), Vector2(0.1, 0.65), Vector2(0.85, 0.0), Vector2(0.1, -0.65), Vector2(0.1, -0.25), Vector2(-0.8, -0.25)])
		"cup":
			shape = PackedVector2Array([Vector2(-0.6, 0.75), Vector2(0.6, 0.75), Vector2(0.42, -0.75), Vector2(-0.42, -0.75)])
		"drop":
			for i: int in 14:
				var t: float = TAU * float(i) / 14.0
				var r: float = 0.55 * (1.0 + 0.55 * maxf(sin(t), 0.0))
				shape.append(Vector2(cos(t) * 0.55, -0.2 + sin(t) * r * (1.6 if sin(t) > 0.0 else 1.0)))
		"cross":
			shape = PackedVector2Array([Vector2(-0.25, 0.8), Vector2(0.25, 0.8), Vector2(0.25, 0.25), Vector2(0.8, 0.25), Vector2(0.8, -0.25), Vector2(0.25, -0.25), Vector2(0.25, -0.8), Vector2(-0.25, -0.8), Vector2(-0.25, -0.25), Vector2(-0.8, -0.25), Vector2(-0.8, 0.25), Vector2(-0.25, 0.25)])
		"bolt":
			shape = PackedVector2Array([Vector2(0.15, 0.9), Vector2(-0.5, -0.05), Vector2(-0.05, -0.05), Vector2(-0.2, -0.9), Vector2(0.5, 0.1), Vector2(0.05, 0.1)])
		_:
			shape = ring_shape(0.5, 12)
	if icon != "star" and icon != "heart":
		var scaled: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in shape:
			scaled.append(p * s)
		shape = scaled
	plate(front, shape, 0.06, icon_col)


## Builds the mesh. Vertex color alpha carries the finish to the shader.
## outline is kept so older callers still work; there are no ink outlines any
## more, so it changes nothing.
func build(_outline: bool = true) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var serial: bool = headless_serial()
	if serial:
		_mesh_guard.lock()
	var mesh: ArrayMesh = ArrayMesh.new()
	if not verts.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if serial:
		_mesh_guard.unlock()
	if verts.is_empty():
		return mesh
	if paint_lum != Vector4.ZERO:
		mesh.set_meta("paint_lum", paint_lum)
	_keep_guard.lock()
	var keep: bool = not _keep_threads.is_empty() and _keep_threads.has(OS.get_thread_caller_id())
	_keep_guard.unlock()
	if keep:
		mesh.set_meta("tris", [verts, norms, cols])
	return mesh


## The same mesh with shared corners: every vertex that repeats exactly
## (place, normal and color) is kept once, and the triangles index it. The
## picture is the same; the graphics chip runs its vertex program about half
## as often on smooth parts. Only for meshes that go straight to drawing:
## code that reads a mesh's vertex array as a list of triangles needs the
## plain build(). Keeps the paint_lum meta.
static func weld(mesh: ArrayMesh) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	for s: int in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return mesh
		var st: SurfaceTool = SurfaceTool.new()
		st.create_from(mesh, s)
		st.index()
		st.commit(out)
		out.surface_set_material(s, mesh.surface_get_material(s))
	if mesh.has_meta("paint_lum"):
		out.set_meta("paint_lum", mesh.get_meta("paint_lum"))
	out.resource_name = mesh.resource_name
	return out


static func _noise3(p: Vector3, seed_value: int) -> Vector3:
	var q: Vector3i = Vector3i((p * 100.0).round())
	var h: int = hash([q.x, q.y, q.z, seed_value])
	var x: float = float(h & 1023) / 1023.0 - 0.5
	var y: float = float((h >> 10) & 1023) / 1023.0 - 0.5
	var z: float = float((h >> 20) & 1023) / 1023.0 - 0.5
	return Vector3(x, y, z) * 2.0
