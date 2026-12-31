# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## A cheaper copy of a model's mesh for middle and far zoom. The big parts
## stay as they are. Small loose bits (a flower, a pebble, a leaf) are only a
## few pixels there, so each small cluster of them becomes one little
## pyramid in its main color, facing up. Pure: the same mesh gives the same
## result.

## Loose bits smaller than this many meters across count as small.
const SMALL: float = 0.5
## Small bits within one cell of this size share a pyramid.
const CELL: float = 0.45


## The cheaper mesh, or the same mesh when nothing in it is small.
static func simplify(mesh: ArrayMesh) -> ArrayMesh:
	if mesh == null or mesh.get_surface_count() == 0:
		return mesh
	var input: Array = far_input(mesh)
	if input.is_empty():
		return mesh
	var verts: PackedVector3Array = input[0]
	var norms: PackedVector3Array = input[1]
	var cols: PackedColorArray = input[2]
	@warning_ignore("integer_division")
	var tris: int = verts.size() / 3
	if tris == 0:
		return mesh
	# Triangles that share a corner belong to one piece (union find).
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(tris)
	for t: int in tris:
		parent[t] = t
	var owner: Dictionary[Vector3i, int] = {}
	for t: int in tris:
		for k: int in 3:
			var key: Vector3i = Vector3i((verts[t * 3 + k] * 1000.0).round())
			if owner.has(key):
				_join(parent, t, owner[key])
			else:
				owner[key] = t
	var lo: Dictionary[int, Vector3] = {}
	var hi: Dictionary[int, Vector3] = {}
	for t: int in tris:
		var r: int = _root(parent, t)
		for k: int in 3:
			var p: Vector3 = verts[t * 3 + k]
			lo[r] = lo[r].min(p) if lo.has(r) else p
			hi[r] = hi[r].max(p) if hi.has(r) else p
	var small: Dictionary[int, bool] = {}
	for r: int in lo:
		var size: Vector3 = hi[r] - lo[r]
		if maxf(size.x, maxf(size.y, size.z)) < SMALL:
			small[r] = true
	if small.is_empty():
		return mesh
	# Small pieces gather by cell: bounds, a weighted color and the top.
	var cell_lo: Dictionary[Vector3i, Vector3] = {}
	var cell_hi: Dictionary[Vector3i, Vector3] = {}
	var cell_col: Dictionary[Vector3i, Color] = {}
	var cell_w: Dictionary[Vector3i, float] = {}
	var out_v: PackedVector3Array = PackedVector3Array()
	var out_n: PackedVector3Array = PackedVector3Array()
	var out_c: PackedColorArray = PackedColorArray()
	for t: int in tris:
		var r: int = _root(parent, t)
		if not small.has(r):
			for k: int in 3:
				out_v.append(verts[t * 3 + k])
				out_n.append(norms[t * 3 + k])
				out_c.append(cols[t * 3 + k])
			continue
		var mid: Vector3 = (lo[r] + hi[r]) * 0.5
		var cell: Vector3i = Vector3i((mid / CELL).floor())
		var a: Vector3 = verts[t * 3]
		var b: Vector3 = verts[t * 3 + 1]
		var c3: Vector3 = verts[t * 3 + 2]
		var face: Vector3 = (b - a).cross(c3 - a)
		var area: float = face.length() * 0.5
		var up: float = face.normalized().y if area > 0.0 else 0.0
		# Faces seen from above count most: that is what the camera sees.
		var w: float = area * (0.2 + maxf(up, 0.0))
		var col: Color = (cols[t * 3] + cols[t * 3 + 1] + cols[t * 3 + 2]) / 3.0
		if cell_w.has(cell):
			cell_lo[cell] = cell_lo[cell].min(lo[r])
			cell_hi[cell] = cell_hi[cell].max(hi[r])
			cell_col[cell] += col * w
			cell_w[cell] += w
		else:
			cell_lo[cell] = lo[r]
			cell_hi[cell] = hi[r]
			cell_col[cell] = col * w
			cell_w[cell] = w
	for cell: Vector3i in cell_w:
		var col: Color = cell_col[cell] / maxf(cell_w[cell], 0.000001)
		col.a = 1.0
		_pyramid(out_v, out_n, out_c, cell_lo[cell], cell_hi[cell], col)
	if out_v.size() >= verts.size():
		return mesh
	if out_v.is_empty():
		# Everything merged away: too small to draw at all.
		return MeshKit.serial_mesh([])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_v
	arrays[Mesh.ARRAY_NORMAL] = out_n
	arrays[Mesh.ARRAY_COLOR] = out_c
	var far: ArrayMesh = MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])
	return far


## A four sided pyramid over the box from lo to hi, apex at the top.
static func _pyramid(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, lo: Vector3, hi: Vector3, col: Color) -> void:
	var mid: Vector3 = (lo + hi) * 0.5
	var half: Vector2 = Vector2(maxf(hi.x - lo.x, 0.12), maxf(hi.z - lo.z, 0.12)) * 0.5
	var base_y: float = lo.y + (hi.y - lo.y) * 0.35
	var apex: Vector3 = Vector3(mid.x, hi.y, mid.z)
	var ring: Array[Vector3] = [
		Vector3(mid.x - half.x, base_y, mid.z), Vector3(mid.x, base_y, mid.z + half.y),
		Vector3(mid.x + half.x, base_y, mid.z), Vector3(mid.x, base_y, mid.z - half.y),
	]
	for i: int in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		var geo: Vector3 = (b - a).cross(apex - a)
		var face: Vector3 = geo.normalized()
		if face.y < 0.0:
			face = -face
		# Front faces wind the other way round the normal (as MeshKit.tri).
		if geo.dot(face) > 0.0:
			v.append_array([a, apex, b])
		else:
			v.append_array([a, b, apex])
		for k: int in 3:
			n.append(face)
			c.append(col)


static func _root(parent: PackedInt32Array, t: int) -> int:
	var r: int = t
	while parent[r] != r:
		r = parent[r]
	while parent[t] != r:
		var next: int = parent[t]
		parent[t] = r
		t = next
	return r


static func _join(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra: int = _root(parent, a)
	var rb: int = _root(parent, b)
	if ra != rb:
		parent[maxi(ra, rb)] = mini(ra, rb)


## A rough copy for drawing shadows only: corners closer than cell merge
## (vertex clustering), and faces that shrink to nothing go. The shadow map
## is coarser than this, so the shadow looks the same.
static func cluster(mesh: ArrayMesh, cell: float) -> ArrayMesh:
	if mesh == null or mesh.get_surface_count() == 0:
		return mesh
	var input: Array = far_input(mesh)
	if input.is_empty():
		return mesh
	var rough: ArrayMesh = cluster_arrays(input[0], input[1], cell)
	return rough if rough != null else mesh


## cluster() on a triangle list (one entry per corner) that is in memory
## already, as a mesh kit holds it: no mesh is read back, so a worker thread
## can call it freely. null when merging saves nothing.
static func cluster_arrays(verts: PackedVector3Array, norms: PackedVector3Array, cell: float) -> ArrayMesh:
	var lists: Array = cluster_lists(verts, norms, cell)
	if lists.is_empty():
		return null
	return lists_mesh(lists[0], lists[1])


## A triangle list mesh of corners and normals (empty when there are none).
static func lists_mesh(verts: PackedVector3Array, norms: PackedVector3Array) -> ArrayMesh:
	if verts.is_empty():
		return MeshKit.serial_mesh([])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	return MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])


## cluster_arrays() as [corners, normals], empty lists when everything merged
## away, or [] when merging saves nothing.
static func cluster_lists(verts: PackedVector3Array, norms: PackedVector3Array, cell: float) -> Array:
	var ids: Dictionary[Vector3i, int] = {}
	var sums: PackedVector3Array = PackedVector3Array()
	var counts: PackedInt32Array = PackedInt32Array()
	var of: PackedInt32Array = PackedInt32Array()
	of.resize(verts.size())
	for i: int in verts.size():
		var key: Vector3i = Vector3i((verts[i] / cell).floor())
		if not ids.has(key):
			ids[key] = sums.size()
			sums.append(Vector3.ZERO)
			counts.append(0)
		var c: int = ids[key]
		sums[c] += verts[i]
		counts[c] += 1
		of[i] = c
	for c: int in sums.size():
		sums[c] /= float(counts[c])
	var seen: Dictionary[Vector3i, bool] = {}
	var out_v: PackedVector3Array = PackedVector3Array()
	var out_n: PackedVector3Array = PackedVector3Array()
	@warning_ignore("integer_division")
	for t: int in verts.size() / 3:
		var a: int = of[t * 3]
		var b: int = of[t * 3 + 1]
		var c: int = of[t * 3 + 2]
		if a == b or b == c or a == c:
			continue
		# The same face twice (in any turn of its corners) is drawn once.
		var key: Vector3i = Vector3i(a, b, c)
		if b < a and b < c:
			key = Vector3i(b, c, a)
		elif c < a and c < b:
			key = Vector3i(c, a, b)
		if seen.has(key):
			continue
		seen[key] = true
		var p0: Vector3 = sums[a]
		var p1: Vector3 = sums[b]
		var p2: Vector3 = sums[c]
		var hint: Vector3 = norms[t * 3] + norms[t * 3 + 1] + norms[t * 3 + 2]
		var geo: Vector3 = (p1 - p0).cross(p2 - p0)
		if geo.length_squared() < 1e-10:
			continue
		var face: Vector3 = geo.normalized()
		if face.dot(hint) < 0.0:
			face = -face
		if geo.dot(face) > 0.0:
			out_v.append_array([p0, p2, p1])
		else:
			out_v.append_array([p0, p1, p2])
		out_n.append_array([face, face, face])
	if out_v.size() >= verts.size():
		return []
	# Everything merged away (too small to draw at all) gives empty lists.
	return [out_v, out_n]


## A lighter colored copy for middle and far zoom: corners closer than cell
## merge (vertex clustering), each face keeps the color of the biggest face
## it stands for, and faces turned so far down that the park camera never
## sees them (from any of its four turns) go. With blend, each corner takes
## the mean color of everything that merged into it instead, so many small
## bits (a bed of flowers) keep their color far out. Returns the same mesh
## when that saves nothing.
static func tiny(mesh: ArrayMesh, cell: float, blend: bool = false) -> ArrayMesh:
	if mesh == null or mesh.get_surface_count() == 0:
		return mesh
	var kept: Array = MeshKit.kept_lists(mesh)
	if kept.size() == 3 and mesh.get_surface_count() == 1:
		# Its triangle lists are kept: no reading back from the graphics card.
		var from_lists: ArrayMesh = tiny_arrays(kept[0], kept[1], kept[2], cell, blend)
		return from_lists if from_lists != null else mesh
	var input: Array = far_input(mesh)
	if input.is_empty():
		return mesh
	var verts: PackedVector3Array = input[0]
	var norms: PackedVector3Array = input[1]
	var cols: PackedColorArray = input[2]
	var small: ArrayMesh = tiny_arrays(verts, norms, cols, cell, blend)
	return small if small != null else mesh


## tiny() on a triangle list in memory (one entry per corner, as a mesh kit
## holds it): no mesh is read back, so a worker thread can call it freely.
## null when it saves nothing.
static func tiny_arrays(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, cell: float, blend: bool = false) -> ArrayMesh:
	var ids: Dictionary[Vector3i, int] = {}
	var sums: PackedVector3Array = PackedVector3Array()
	var counts: PackedInt32Array = PackedInt32Array()
	var of: PackedInt32Array = PackedInt32Array()
	of.resize(verts.size())
	for i: int in verts.size():
		var key: Vector3i = Vector3i((verts[i] / cell).floor())
		if not ids.has(key):
			ids[key] = sums.size()
			sums.append(Vector3.ZERO)
			counts.append(0)
		var c: int = ids[key]
		sums[c] += verts[i]
		counts[c] += 1
		of[i] = c
	for c: int in sums.size():
		sums[c] /= float(counts[c])
	var mix: PackedColorArray = PackedColorArray()
	var mix_w: PackedFloat32Array = PackedFloat32Array()
	if blend:
		mix.resize(sums.size())
		mix.fill(Color(0, 0, 0, 0))
		mix_w.resize(sums.size())
		@warning_ignore("integer_division")
		for t: int in verts.size() / 3:
			var face: Vector3 = (verts[t * 3 + 1] - verts[t * 3]).cross(verts[t * 3 + 2] - verts[t * 3])
			var area: float = face.length()
			if area <= 0.0:
				continue
			# Faces seen from above count most: that is what the camera sees.
			var w: float = area * (0.3 + maxf(face.y / area, 0.0))
			for k: int in 3:
				var c: int = of[t * 3 + k]
				mix[c] += cols[t * 3 + k] * w
				mix_w[c] += w
	# One face per corner triple: the biggest original face picks the color.
	var best: Dictionary[Vector3i, int] = {}
	var best_area: Dictionary[Vector3i, float] = {}
	@warning_ignore("integer_division")
	for t: int in verts.size() / 3:
		var a: int = of[t * 3]
		var b: int = of[t * 3 + 1]
		var c: int = of[t * 3 + 2]
		if a == b or b == c or a == c:
			continue
		var key: Vector3i = Vector3i(a, b, c)
		if b < a and b < c:
			key = Vector3i(b, c, a)
		elif c < a and c < b:
			key = Vector3i(c, a, b)
		var area: float = (verts[t * 3 + 1] - verts[t * 3]).cross(verts[t * 3 + 2] - verts[t * 3]).length()
		if not best.has(key) or area > best_area[key]:
			best[key] = t
			best_area[key] = area
	var out_v: PackedVector3Array = PackedVector3Array()
	var out_n: PackedVector3Array = PackedVector3Array()
	var out_c: PackedColorArray = PackedColorArray()
	for key: Vector3i in best:
		var t: int = best[key]
		var p0: Vector3 = sums[of[t * 3]]
		var p1: Vector3 = sums[of[t * 3 + 1]]
		var p2: Vector3 = sums[of[t * 3 + 2]]
		var hint: Vector3 = norms[t * 3] + norms[t * 3 + 1] + norms[t * 3 + 2]
		var geo: Vector3 = (p1 - p0).cross(p2 - p0)
		if geo.length_squared() < 1e-10:
			continue
		var face: Vector3 = geo.normalized()
		if face.dot(hint) < 0.0:
			face = -face
		# The camera looks 33 degrees down: a face is out of its sight from
		# every turn only when it leans down more than that.
		if face.y < -0.84:
			continue
		# Each corner keeps its own normal, so smooth shapes stay smooth and
		# sharp ones sharp.
		var n0: Vector3 = norms[t * 3]
		var n1: Vector3 = norms[t * 3 + 1]
		var n2: Vector3 = norms[t * 3 + 2]
		if geo.dot(face) > 0.0:
			out_v.append_array([p0, p2, p1])
			out_n.append_array([n0, n2, n1])
		else:
			out_v.append_array([p0, p1, p2])
			out_n.append_array([n0, n1, n2])
		var col: Color = (cols[t * 3] + cols[t * 3 + 1] + cols[t * 3 + 2]) / 3.0
		# The alpha is the finish (ModelStyle): keep the face's own.
		col.a = cols[t * 3].a
		if blend:
			var corner: Array[Color] = []
			for k: int in 3:
				var c: int = of[t * 3 + k]
				var m: Color = mix[c] / maxf(mix_w[c], 0.000001) if mix_w[c] > 0.0 else col
				m.a = col.a
				corner.append(m)
			if geo.dot(face) > 0.0:
				out_c.append_array([corner[0], corner[2], corner[1]])
			else:
				out_c.append_array([corner[0], corner[1], corner[2]])
		else:
			out_c.append_array([col, col, col])
	if out_v.is_empty() or out_v.size() >= verts.size():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_v
	arrays[Mesh.ARRAY_NORMAL] = out_n
	arrays[Mesh.ARRAY_COLOR] = out_c
	var small: ArrayMesh = MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])
	if MeshKit.keeping():
		small.set_meta("tris", [out_v, out_n, out_c])
	return small


## Camera views for far(): the park camera's four turns, 33 degrees down.
const VIEW_PITCH: float = 0.576
## far() merges corners on a grid of the item's largest side over this.
const DIVIDE: float = 8.0
## Texels per view side at most, for the visibility count in far().
const VIEW_TEXELS: int = 96


## The far out copy of a scenery item: corners merged on a grid of cell,
## sized to the item (a tenth of its largest side, from min_cell to cell),
## with the outline kept and the colors the camera really sees.
## - Each merged corner moves out along its normal to the outermost corner it
##   stands for, so round shapes keep their size instead of shrinking.
## - Each corner takes the color with the most visible area around it, seen
##   from the park camera's four turns (a small depth buffer per view), so a
##   bed of red and white flowers stays red and white instead of turning to
##   the soil under them, and a red pot stays red.
## Returns the same mesh when that saves nothing.
static func far(mesh: ArrayMesh, cell: float, min_cell: float = 0.25, divide: float = DIVIDE) -> ArrayMesh:
	var input: Array = far_input(mesh)
	if input.is_empty():
		return mesh
	return far_mesh(mesh, far_arrays(input[0], input[1], input[2], cell, min_cell, divide))


## The corners, normals and colors of a mesh for far_arrays(), one entry per
## triangle corner; empty when far() cannot use the mesh. The mesh's kept
## triangle lists when it has them (MeshKit.keep_lists()), else it reads the
## mesh back, so then it runs on the main thread. A surface the server gives
## nothing usable back for counts as empty.
static func far_input(mesh: ArrayMesh) -> Array:
	if mesh == null or mesh.get_surface_count() == 0:
		return []
	var kept: Array = MeshKit.kept_lists(mesh)
	if kept.size() == 3 and mesh.get_surface_count() == 1:
		return kept if (kept[0] as PackedVector3Array).size() >= 3 else []
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	for s: int in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return []
		var arr: Array = mesh.surface_get_arrays(s)
		if arr.size() != Mesh.ARRAY_MAX or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		var count: int = idx.size() if not idx.is_empty() else v.size()
		for k: int in count:
			var i: int = idx[k] if not idx.is_empty() else k
			verts.append(v[i])
			norms.append(n[i] if i < n.size() else Vector3.UP)
			cols.append(c[i] if i < c.size() else Color.WHITE)
	if verts.size() < 3:
		return []
	return [verts, norms, cols]


## The far mesh from far_arrays()' result, or the mesh itself when that
## saved nothing.
static func far_mesh(mesh: ArrayMesh, out: Array) -> ArrayMesh:
	if out.is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out[0]
	arrays[Mesh.ARRAY_NORMAL] = out[1]
	arrays[Mesh.ARRAY_COLOR] = out[2]
	var small: ArrayMesh = MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])
	return small


## The work of far() on plain arrays: [corners, normals, colors] of the far
## copy, or empty when it saves nothing. Touches no engine object, so it may
## run on a worker thread.
static func far_arrays(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, cell: float, min_cell: float = 0.25, divide: float = DIVIDE) -> Array:
	@warning_ignore("integer_division")
	var tris: int = verts.size() / 3
	if tris == 0:
		return []
	var box: AABB = AABB(verts[0], Vector3.ZERO)
	for p: Vector3 in verts:
		box = box.expand(p)
	var size: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	var step: float = clampf(size / divide, minf(min_cell, cell), cell)
	var seen: PackedFloat32Array = _seen_area(verts)
	# Merge corners on the grid.
	var ids: Dictionary[Vector3i, int] = {}
	var sums: PackedVector3Array = PackedVector3Array()
	var nsum: PackedVector3Array = PackedVector3Array()
	var counts: PackedInt32Array = PackedInt32Array()
	var of: PackedInt32Array = PackedInt32Array()
	of.resize(verts.size())
	for i: int in verts.size():
		var key: Vector3i = Vector3i((verts[i] / step).floor())
		if not ids.has(key):
			ids[key] = sums.size()
			sums.append(Vector3.ZERO)
			nsum.append(Vector3.ZERO)
			counts.append(0)
		var c: int = ids[key]
		sums[c] += verts[i]
		nsum[c] += norms[i]
		counts[c] += 1
		of[i] = c
	var at: PackedVector3Array = PackedVector3Array()
	at.resize(sums.size())
	var push: PackedFloat32Array = PackedFloat32Array()
	push.resize(sums.size())
	for c: int in sums.size():
		at[c] = sums[c] / float(counts[c])
	# Where the normals agree, out along them to the outermost corner. Where
	# they do not (a tip, a thin edge), the corner farthest from the middle
	# of the item, so tips keep their reach.
	var mid: Vector3 = box.get_center()
	var tip: PackedVector3Array = at.duplicate()
	var tip_d: PackedFloat32Array = PackedFloat32Array()
	tip_d.resize(sums.size())
	tip_d.fill(-1.0)
	for i: int in verts.size():
		var c: int = of[i]
		var n: Vector3 = nsum[c]
		if n.length() > 0.5 * float(counts[c]):
			push[c] = maxf(push[c], (verts[i] - at[c]).dot(n.normalized()))
		else:
			var dd: float = (verts[i] - mid).length_squared()
			if dd > tip_d[c]:
				tip_d[c] = dd
				tip[c] = verts[i]
	for c: int in sums.size():
		var n: Vector3 = nsum[c]
		if n.length() > 0.5 * float(counts[c]):
			at[c] += n.normalized() * push[c]
		else:
			at[c] = tip[c]
	# The color each merged corner shows most, by visible area.
	var votes: Array[Dictionary] = []
	votes.resize(sums.size())
	for c: int in sums.size():
		votes[c] = {}
	for t: int in tris:
		var w: float = seen[t]
		if w <= 0.0:
			continue
		for k: int in 3:
			var col: Color = cols[t * 3 + k]
			var bucket: int = _bucket(col)
			var d: Dictionary = votes[of[t * 3 + k]]
			var vote: Array = d.get(bucket, [0.0, Color(0, 0, 0, 0)])
			vote[0] = float(vote[0]) + w
			vote[1] = (vote[1] as Color) + col * w
			d[bucket] = vote
	var shown: PackedColorArray = PackedColorArray()
	shown.resize(sums.size())
	var has: PackedByteArray = PackedByteArray()
	has.resize(sums.size())
	for c: int in sums.size():
		var top: float = 0.0
		for bucket: int in votes[c]:
			var vote: Array = votes[c][bucket]
			var col: Color = (vote[1] as Color) / float(vote[0])
			var score: float = float(vote[0]) * _pop(col)
			if score > top:
				top = score
				shown[c] = col
				has[c] = 1
	# One face per corner triple: the most visible original face stands for it.
	var best: Dictionary[Vector3i, int] = {}
	var best_w: Dictionary[Vector3i, float] = {}
	for t: int in tris:
		var a: int = of[t * 3]
		var b: int = of[t * 3 + 1]
		var c: int = of[t * 3 + 2]
		if a == b or b == c or a == c:
			continue
		var key: Vector3i = Vector3i(a, b, c)
		if b < a and b < c:
			key = Vector3i(b, c, a)
		elif c < a and c < b:
			key = Vector3i(c, a, b)
		var w: float = seen[t] + (verts[t * 3 + 1] - verts[t * 3]).cross(verts[t * 3 + 2] - verts[t * 3]).length() * 0.001
		if not best.has(key) or w > best_w[key]:
			best[key] = t
			best_w[key] = w
	var out_v: PackedVector3Array = PackedVector3Array()
	var out_n: PackedVector3Array = PackedVector3Array()
	var out_c: PackedColorArray = PackedColorArray()
	for key: Vector3i in best:
		var t: int = best[key]
		# Not one face behind it is seen from any turn: hidden, so left out.
		if seen[t] <= 0.0:
			continue
		var p: Array[Vector3] = [at[of[t * 3]], at[of[t * 3 + 1]], at[of[t * 3 + 2]]]
		var hint: Vector3 = norms[t * 3] + norms[t * 3 + 1] + norms[t * 3 + 2]
		var geo: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
		if geo.length_squared() < 1e-10:
			continue
		var face: Vector3 = geo.normalized()
		if face.dot(hint) < 0.0:
			face = -face
		if face.y < -0.84:
			continue
		var order: PackedInt32Array = PackedInt32Array([0, 2, 1]) if geo.dot(face) > 0.0 else PackedInt32Array([0, 1, 2])
		# The alpha is the face's finish (ModelStyle): one per face.
		var finish: float = cols[t * 3].a
		for k: int in order:
			var c: int = of[t * 3 + k]
			out_v.append(p[k])
			out_n.append(norms[t * 3 + k])
			var col: Color = shown[c] if has[c] == 1 else cols[t * 3 + k]
			col.a = finish
			out_c.append(col)
	if out_v.is_empty() or out_v.size() >= verts.size():
		return []
	return [out_v, out_n, out_c]


## How much a color stands out, for the vote: bright and vivid colors
## (flowers, a red pot, white blossom) win over a little more area of leaf
## green or soil, as they catch the eye on screen. Leaf greens all count the
## same, so a crown keeps its own mix of tones by area far out, and the
## lightest green no longer takes over (which made far crowns look pale and
## dusty next to the near ones).
static func _pop(linear: Color) -> float:
	var c: Color = linear.linear_to_srgb()
	if c.h > 0.17 and c.h < 0.47 and c.s > 0.3:
		return 0.9
	return 0.4 + maxf(c.s * c.v, 0.6 * c.v * c.v)


## A color's bucket for the vote: about twelve steps a channel, finer in the
## darks.
static func _bucket(c: Color) -> int:
	var r: int = int(sqrt(clampf(c.r, 0.0, 1.0)) * 11.0 + 0.5)
	var g: int = int(sqrt(clampf(c.g, 0.0, 1.0)) * 11.0 + 0.5)
	var b: int = int(sqrt(clampf(c.b, 0.0, 1.0)) * 11.0 + 0.5)
	return (r << 8) | (g << 4) | b


## How much of each triangle the park camera sees, summed over its four
## turns: a small depth buffer per view, each texel counted for the nearest
## triangle that covers it.
static func _seen_area(verts: PackedVector3Array) -> PackedFloat32Array:
	@warning_ignore("integer_division")
	var tris: int = verts.size() / 3
	var seen: PackedFloat32Array = PackedFloat32Array()
	seen.resize(tris)
	for turn: int in 4:
		var yaw: float = PI * 0.25 + PI * 0.5 * float(turn)
		var d: Vector3 = Vector3(cos(VIEW_PITCH) * sin(yaw), -sin(VIEW_PITCH), cos(VIEW_PITCH) * cos(yaw))
		var right: Vector3 = Vector3.UP.cross(d).normalized()
		var up: Vector3 = d.cross(right).normalized()
		var px: PackedVector2Array = PackedVector2Array()
		px.resize(verts.size())
		var depth: PackedFloat32Array = PackedFloat32Array()
		depth.resize(verts.size())
		var lo: Vector2 = Vector2(INF, INF)
		var hi: Vector2 = Vector2(-INF, -INF)
		for i: int in verts.size():
			var q: Vector2 = Vector2(verts[i].dot(right), verts[i].dot(up))
			px[i] = q
			depth[i] = verts[i].dot(d)
			lo = lo.min(q)
			hi = hi.max(q)
		var texel: float = maxf(maxf(hi.x - lo.x, hi.y - lo.y) / float(VIEW_TEXELS), 0.01)
		var w: int = int(ceil((hi.x - lo.x) / texel)) + 1
		var h: int = int(ceil((hi.y - lo.y) / texel)) + 1
		var zbuf: PackedFloat32Array = PackedFloat32Array()
		zbuf.resize(w * h)
		zbuf.fill(INF)
		var owner: PackedInt32Array = PackedInt32Array()
		owner.resize(w * h)
		owner.fill(-1)
		for t: int in tris:
			var a: Vector2 = (px[t * 3] - lo) / texel
			var b: Vector2 = (px[t * 3 + 1] - lo) / texel
			var c: Vector2 = (px[t * 3 + 2] - lo) / texel
			var area: float = (b - a).cross(c - a)
			if absf(area) < 1e-9:
				continue
			var x0: int = maxi(0, int(floor(minf(a.x, minf(b.x, c.x)))))
			var x1: int = mini(w - 1, int(ceil(maxf(a.x, maxf(b.x, c.x)))))
			var y0: int = maxi(0, int(floor(minf(a.y, minf(b.y, c.y)))))
			var y1: int = mini(h - 1, int(ceil(maxf(a.y, maxf(b.y, c.y)))))
			var za: float = depth[t * 3]
			var zb: float = depth[t * 3 + 1]
			var zc: float = depth[t * 3 + 2]
			for y: int in range(y0, y1 + 1):
				for x: int in range(x0, x1 + 1):
					var p: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
					var u: float = (c - b).cross(p - b) / area
					var v: float = (a - c).cross(p - c) / area
					var s: float = 1.0 - u - v
					if u < 0.0 or v < 0.0 or s < 0.0:
						continue
					var z: float = za * u + zb * v + zc * s
					var k: int = y * w + x
					if z < zbuf[k]:
						zbuf[k] = z
						owner[k] = t
		for k: int in owner.size():
			if owner[k] >= 0:
				seen[owner[k]] += 1.0
	return seen


## Triangles in a mesh, every surface.
static func triangles(mesh: ArrayMesh) -> int:
	var n: int = 0
	if mesh == null:
		return 0
	for s: int in mesh.get_surface_count():
		var count: int = mesh.surface_get_array_index_len(s)
		if count <= 0:
			count = mesh.surface_get_array_len(s)
		@warning_ignore("integer_division")
		n += count / 3
	return n
