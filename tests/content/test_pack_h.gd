# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride pack H (propeller, double_blast, whirlwind_tower, crossfire,
## ice_breaker, nova_wheel): every ride builds, matches its definition,
## stays inside its footprint below 4 m, keeps its seats clear of every mesh
## in every moment of a run (the whole movement is sampled), and builds the
## same twice.

const PACK: GDScript = preload("res://src/models/rides/pack_h.gd")
const RV: GDScript = preload("res://src/render/ride_view.gd")
const TILE_M: float = 4.0
const LOW_M: float = 4.0
const TRI_MAX: int = 20000
const PART_MAX: int = 14
const RAMP: float = 0.15
const STEPS: int = 240
const EVERY: int = 3


## A closed set of triangles with a grid over x and z, in one frame.
class Solid:
	extends RefCounted
	var tri: PackedVector3Array = PackedVector3Array()
	var nrm: PackedVector3Array = PackedVector3Array()
	var box: AABB = AABB()
	var grid: Dictionary[Vector2i, PackedInt32Array] = {}

	func setup(mesh: ArrayMesh) -> void:
		for s: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count: int = idx.size() if not idx.is_empty() else v.size()
			var k: int = 0
			while k + 2 < count:
				var i0: int = idx[k] if not idx.is_empty() else k
				var i1: int = idx[k + 1] if not idx.is_empty() else k + 1
				var i2: int = idx[k + 2] if not idx.is_empty() else k + 2
				k += 3
				var a: Vector3 = v[i0]
				var b: Vector3 = v[i1]
				var c: Vector3 = v[i2]
				var face: Vector3 = (b - a).cross(c - a)
				if face.length_squared() < 1e-12:
					continue
				face = face.normalized()
				if nn.size() > i2 and face.dot(nn[i0] + nn[i1] + nn[i2]) < 0.0:
					face = -face
				tri.append(a)
				tri.append(b)
				tri.append(c)
				nrm.append(face)
		var n: int = nrm.size()
		if n == 0:
			return
		var lo: Vector3 = tri[0]
		var hi: Vector3 = tri[0]
		for p: Vector3 in tri:
			lo = lo.min(p)
			hi = hi.max(p)
		box = AABB(lo, hi - lo)
		for i: int in n:
			var a2: Vector3 = tri[i * 3]
			var b2: Vector3 = tri[i * 3 + 1]
			var c2: Vector3 = tri[i * 3 + 2]
			var x0: int = int(floor(minf(a2.x, minf(b2.x, c2.x))))
			var x1: int = int(floor(maxf(a2.x, maxf(b2.x, c2.x))))
			var z0: int = int(floor(minf(a2.z, minf(b2.z, c2.z))))
			var z1: int = int(floor(maxf(a2.z, maxf(b2.z, c2.z))))
			for gx: int in range(x0, x1 + 1):
				for gz: int in range(z0, z1 + 1):
					var key: Vector2i = Vector2i(gx, gz)
					if not grid.has(key):
						grid[key] = PackedInt32Array()
					grid[key].append(i)

	## Nearest hit along dir from o over the given triangles: x is the
	## distance (1e9 for none), y is 1 when the face turns away from the
	## ray (the ray is leaving a solid), else -1.
	func _nearest(o: Vector3, dir: Vector3, ids: PackedInt32Array, all: bool) -> Vector2:
		var best: float = 1.0e9
		var back: float = 0.0
		var count: int = nrm.size() if all else ids.size()
		for q: int in count:
			var i: int = q if all else ids[q]
			var a: Vector3 = tri[i * 3]
			var e1: Vector3 = tri[i * 3 + 1] - a
			var e2: Vector3 = tri[i * 3 + 2] - a
			var h: Vector3 = dir.cross(e2)
			var det: float = e1.dot(h)
			if absf(det) < 1e-9:
				continue
			var f: float = 1.0 / det
			var s: Vector3 = o - a
			var u: float = f * s.dot(h)
			if u < 0.0 or u > 1.0:
				continue
			var qv: Vector3 = s.cross(e1)
			var w: float = f * dir.dot(qv)
			if w < 0.0 or u + w > 1.0:
				continue
			var t: float = f * e2.dot(qv)
			if t > 1e-5 and t < best:
				best = t
				back = 1.0 if nrm[i].dot(dir) > 0.0 else -1.0
		return Vector2(best, back)

	## True when p is inside a solid: the nearest face is turned away from
	## the ray in all four directions tried.
	func inside(p: Vector3) -> bool:
		if nrm.is_empty() or not box.grow(0.02).has_point(p):
			return false
		var o: Vector3 = p + Vector3(0.0173, 0.0, 0.0091)
		var key: Vector2i = Vector2i(int(floor(o.x)), int(floor(o.z)))
		var ids: PackedInt32Array = grid.get(key, PackedInt32Array())
		var up: Vector2 = _nearest(o, Vector3.UP, ids, false)
		if up.y <= 0.0:
			return false
		var down: Vector2 = _nearest(o, Vector3.DOWN, ids, false)
		if down.y <= 0.0:
			return false
		var ox: Vector2 = _nearest(p + Vector3(0.0, 0.0117, 0.0061), Vector3.RIGHT, ids, true)
		if ox.y <= 0.0:
			return false
		var oz: Vector2 = _nearest(p + Vector3(0.0083, 0.0117, 0.0), Vector3.BACK, ids, true)
		return oz.y > 0.0


static func ids() -> Array[String]:
	var out: Array[String] = []
	var only: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--ride="):
			only = a.trim_prefix("--ride=")
	for k: String in PACK.BUILDERS.keys():
		if only == "" or only == k:
			out.append(k)
	return out


static func read_def(id: String) -> Dictionary:
	var path: String = "res://data/rides/%s.json" % id
	if not FileAccess.file_exists(path):
		return {}
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


## The local movement of part i at s seconds of a run of run_s, with the
## run strength e and the spin angle so far, as the renderer poses it.
static func pose(part: Dictionary, s: float, run_s: float, e: float, spin: float) -> Transform3D:
	var axis: Vector3 = part.get("axis", Vector3.UP)
	axis = axis.normalized() if axis.length_squared() > 1e-6 else Vector3.UP
	var amount: float = float(part.get("amount", 1.0))
	var speed: float = float(part.get("speed", 1.0))
	var phase: float = float(part.get("phase", 0.0))
	var anim: Transform3D = Transform3D.IDENTITY
	match str(part.get("anim", "")):
		"spin":
			anim.basis = Basis(axis, spin * speed)
		"swing":
			anim.basis = Basis(axis, amount * sin(TAU * (speed * s + phase)) * e)
		"bob", "slide":
			anim.origin = axis * amount * sin(TAU * (speed * s + phase)) * e
		"lift":
			anim.origin = axis * amount * e
		"drop":
			anim.origin = axis * amount * float(RV.call("drop_height", s, run_s, amount))
		"launch":
			anim.origin = axis * amount * float(RV.call("launch_height", s, run_s, amount))
		"tilt":
			anim.basis = Basis(axis, amount * float(RV.call("tilt_share", s / run_s, float(part.get("speed", 0.25)), phase)))
		"loop":
			anim.basis = Basis(axis, float(RV.call("loop_angle", s, run_s, speed, amount)))
		"release":
			anim.basis = Basis(axis, amount * float(RV.call("release_share", s / run_s, speed)))
	return anim


## Runs the whole movement of a built ride and reports what it finds.
## Keys: seat_hits (strings), outside (strings), max_y, min_seat_y, nan.
static func analyze(res: ModelResult, run_s: float, half_x: float, half_z: float) -> Dictionary:
	var solids: Array[Solid] = []
	var base: Solid = Solid.new()
	base.setup(res.mesh)
	solids.append(base)
	for part: Dictionary in res.parts:
		var sd: Solid = Solid.new()
		sd.setup(part["mesh"] as ArrayMesh)
		solids.append(sd)
	var seat_hits: PackedStringArray = PackedStringArray()
	var outside: PackedStringArray = PackedStringArray()
	var max_y: float = 0.0
	var min_y: float = 1.0e9
	var min_seat_y: float = 1.0e9
	var nan: int = 0
	# The fixed mesh below 4 m.
	for p: Vector3 in base.tri:
		if not p.is_finite():
			nan += 1
		if p.y < LOW_M and (absf(p.x) > half_x or absf(p.z) > half_z):
			outside.append("static %s" % str(p))
			break
	var n: int = res.parts.size()
	var spins: PackedFloat32Array = PackedFloat32Array()
	spins.resize(n)
	var dt: float = run_s / float(STEPS)
	var probes: Array[Vector3] = [Vector3(0.0, 0.15, 0.0), Vector3(0.0, 0.5, 0.05), Vector3(0.0, 0.9, 0.05), Vector3(0.0, 0.1, -0.5)]
	for step: int in STEPS + 1:
		var s: float = dt * float(step)
		var pr: float = s / run_s
		var e: float = clampf(minf(pr / RAMP, (1.0 - pr) / RAMP), 0.0, 1.0)
		e = e * e * (3.0 - 2.0 * e)
		var frames: Array[Transform3D] = []
		frames.resize(n)
		for i: int in n:
			var part: Dictionary = res.parts[i]
			spins[i] += e * dt
			var local: Transform3D = (part["pivot"] as Transform3D) * pose(part, s, run_s, e, spins[i])
			var parent: int = int(part.get("parent", -1))
			frames[i] = local if parent < 0 else frames[parent] * local
		if step % EVERY != 0:
			continue
		# Moving parts below 4 m must stay in the footprint, and the highest point.
		for i2: int in n:
			var sd2: Solid = solids[i2 + 1]
			var stride: int = maxi(1, int(sd2.tri.size() / 1500))
			var k: int = 0
			while k < sd2.tri.size():
				var wp: Vector3 = frames[i2] * sd2.tri[k]
				if not wp.is_finite():
					nan += 1
				max_y = maxf(max_y, wp.y)
				if not (str(res.parts[i2].get("anim", "")) == "lift" and not _has_seats(res, i2)):
					min_y = minf(min_y, wp.y)
				if wp.y < LOW_M and (absf(wp.x) > half_x or absf(wp.z) > half_z):
					if outside.size() < 6:
						outside.append("part %d at %.1f s %s" % [i2, s, str(wp)])
				k += stride
		for si: int in res.seats.size():
			var seat: Dictionary = res.seats[si]
			var pi: int = int(seat["part"])
			var wxf: Transform3D = (frames[pi] if pi >= 0 else Transform3D.IDENTITY) * (seat["xf"] as Transform3D)
			min_seat_y = minf(min_seat_y, wxf.origin.y)
			for probe: Vector3 in probes:
				var wpp: Vector3 = wxf * probe
				for j: int in solids.size():
					var hit: bool = false
					if j == 0:
						hit = solids[0].inside(wpp)
					else:
						hit = solids[j].inside(frames[j - 1].affine_inverse() * wpp)
					if hit:
						if seat_hits.size() < 8:
							seat_hits.append("seat %d probe %s at %.1f s inside %s" % [si, str(probe), s, "static" if j == 0 else "part %d" % (j - 1)])
						break
	return {"seat_hits": seat_hits, "outside": outside, "min_y": min_y, "max_y": max_y, "min_seat_y": min_seat_y, "nan": nan}


static func mesh_hash(res: ModelResult) -> int:
	var h: int = 17
	var meshes: Array[ArrayMesh] = [res.mesh]
	for part: Dictionary in res.parts:
		meshes.append(part["mesh"] as ArrayMesh)
	for m: ArrayMesh in meshes:
		var arr: Array = m.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		h = h * 31 + v.size()
		h = h * 31 + hash(v)
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		h = h * 31 + hash(c)
	return h


func test_definitions() -> void:
	var ref: Dictionary = read_def("great_pendulum")
	for id: String in ids():
		var def: Dictionary = read_def(id)
		assert_false(def.is_empty(), id + ": no definition in data/rides")
		if def.is_empty():
			continue
		for key: String in ref.keys():
			assert_true(def.has(key), "%s: key %s missing" % [id, key])
		assert_eq(str(def.get("model", "")), id, id + ": model id")
		var blurb: String = str(def.get("blurb", ""))
		assert_true(blurb.length() >= 57 and blurb.length() <= 72, "%s: blurb is %d characters" % [id, blurb.length()])
		assert_eq(str(def.get("category", "")), "thrill", id + ": category")
		assert_eq(int(def.get("phase", 0)), 4, id + ": phase")
		assert_eq(int((def.get("paint_slots", []) as Array).size()), 4, id + ": paint slots")


func test_models() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in ids():
		var def: Dictionary = read_def(id)
		var res: ModelResult = RideModels.build(id, {}, style)
		assert_not_null(res, id)
		if res == null or def.is_empty():
			continue
		assert_eq(res.seats.size(), int(def.get("seats", -1)), id + ": seat count")
		assert_true(res.triangles <= TRI_MAX and res.triangles >= 3000, "%s: %d triangles" % [id, res.triangles])
		assert_true(res.parts.size() <= PART_MAX, "%s: %d parts" % [id, res.parts.size()])
		assert_true(PACK.build(id, {}, style).lights.size() <= 4, id + ": lights")
		for i: int in res.parts.size():
			assert_true(int(res.parts[i]["parent"]) < i, "%s: part %d parent order" % [id, i])
		res.gather_paint()
		assert_true(res.painted(), id + ": has paint slots")
		var again: ModelResult = RideModels.build(id, {}, style)
		assert_eq(mesh_hash(res), mesh_hash(again), id + ": same twice")
		assert_eq(res.triangles, again.triangles, id + ": same triangle count")


func test_run_is_clear() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in ids():
		var def: Dictionary = read_def(id)
		var res: ModelResult = RideModels.build(id, {}, style)
		if res == null or def.is_empty():
			continue
		var fp: Array = def.get("footprint", [1, 1])
		var half_x: float = float(fp[0]) * TILE_M * 0.5 + 0.3
		var half_z: float = float(fp[1]) * TILE_M * 0.5 + 0.3
		var run_s: float = float(def.get("duration_default", 60)) if str(def.get("mode", "")) == "timed" else 80.0
		var rep: Dictionary = analyze(res, run_s, half_x, half_z)
		assert_eq(int(rep["nan"]), 0, id + ": nan")
		for line: String in rep["seat_hits"]:
			fail("%s: %s" % [id, line])
		for line2: String in rep["outside"]:
			fail("%s: below 4 m outside the footprint: %s" % [id, line2])
		assert_true(float(rep["min_seat_y"]) > 0.3, "%s: a seat goes down to %.2f m" % [id, float(rep["min_seat_y"])])
		var top: float = float(rep["max_y"])
		assert_true(float(def.get("clearance", 0)) >= top - 0.01, "%s: clearance %s is under the highest moving point %.2f" % [id, str(def.get("clearance", 0)), top])


## Near Miss (crossfire): the two pendulums swing against each other and cross in the
## middle, in two planes. At no moment may a part of one come within half a
## meter of a part of the other, and they must truly cross in x.
func test_crossfire_pendulums_miss() -> void:
	var style: ModelStyle = ModelStyle.new()
	var res: ModelResult = RideModels.build("crossfire", {}, style)
	assert_not_null(res, "crossfire")
	if res == null:
		return
	assert_eq(res.parts.size(), 4, "crossfire: parts")
	var solids: Array[Solid] = []
	for part: Dictionary in res.parts:
		var sd: Solid = Solid.new()
		sd.setup(part["mesh"] as ArrayMesh)
		solids.append(sd)
	var steps: int = 400
	var cycle: float = 1.0 / float(res.parts[0]["speed"])
	var min_gap: float = 1.0e9
	var crossed: bool = false
	var prev_dx: float = 0.0
	for step: int in steps + 1:
		var s: float = 2.0 * cycle * float(step) / float(steps)
		var frames: Array[Transform3D] = []
		frames.resize(4)
		for i: int in 4:
			var part: Dictionary = res.parts[i]
			var local: Transform3D = (part["pivot"] as Transform3D) * pose(part, s, 80.0, 1.0, 0.0)
			var parent: int = int(part.get("parent", -1))
			frames[i] = local if parent < 0 else frames[parent] * local
		# Side A is parts 0 and 1 (z below 0), side B is parts 2 and 3.
		var a_max: float = -1.0e9
		var b_min: float = 1.0e9
		for i2: int in 4:
			var sd2: Solid = solids[i2]
			for k: int in sd2.tri.size():
				var wp: Vector3 = frames[i2] * sd2.tri[k]
				if i2 < 2:
					a_max = maxf(a_max, wp.z)
				else:
					b_min = minf(b_min, wp.z)
		min_gap = minf(min_gap, b_min - a_max)
		var dx: float = (frames[1].origin.x - frames[3].origin.x)
		if step > 0 and dx * prev_dx < 0.0:
			crossed = true
		prev_dx = dx
	assert_true(min_gap > 0.5, "crossfire: the rings come within %.2f m of each other" % min_gap)
	assert_true(crossed, "crossfire: the rings never cross in the middle")


static func _has_seats(res: ModelResult, part: int) -> bool:
	for s: Dictionary in res.seats:
		if int(s["part"]) == part:
			return true
	return false


## No moving part dips into the ground at any moment of a run (the piston
## masts of a lift that rise from below are left out).
func test_moving_parts_stay_above_ground() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in ids():
		var def: Dictionary = read_def(id)
		var res: ModelResult = RideModels.build(id, {}, style)
		if res == null or def.is_empty():
			continue
		var fp: Array = def.get("footprint", [1, 1])
		var rep: Dictionary = analyze(res, 80.0, float(fp[0]) * TILE_M * 0.5 + 0.3, float(fp[1]) * TILE_M * 0.5 + 0.3)
		assert_true(float(rep["min_y"]) > 0.35, "%s: a moving part goes down to %.2f m" % [id, float(rep["min_y"])])
