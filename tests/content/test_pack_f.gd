# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride pack F (snap_jaws, gyro_rings, twin_hammers, scorpion_sting,
## tumble_bench, cyclone_disc): every ride builds, matches its definition,
## stays inside its footprint below 4 m, keeps its seats clear of every mesh
## in every moment of a run (the whole movement is sampled), and builds the
## same twice.

const PACK: GDScript = preload("res://src/models/rides/pack_f.gd")
const RV: GDScript = preload("res://src/render/ride_view.gd")
const TILE_M: float = 4.0
const LOW_M: float = 4.0
const TRI_MAX: int = 16000
const PART_MAX: int = 14
const RAMP: float = 0.15
const STEPS: int = 240
const EVERY: int = 4
## Contacts that are meant: "part:other" where other is -1 for the fixed mesh.
## Each one is a part that sits in a bearing, a bowl or a socket of something
## it is not joined to in the part tree.
const KNOWN: Dictionary[String, PackedStringArray] = {
	# Flames sit in their braziers (parts 6 to 9). Smoke puffs (parts 3 to 5) drift through one another.
	"snap_jaws": ["6:-1", "7:-1", "8:-1", "9:-1", "3:4", "4:3", "4:5", "5:4", "3:5", "5:3"],
	# The outer ring turns on axles in the pylon bearings.
	"gyro_rings": ["1:-1"],
	# Hammer axles turn in the pylon hubs. Smoke puffs (parts 5 to 8) drift
	# through one another.
	"twin_hammers": ["0:-1", "1:-1", "5:6", "6:5", "7:8", "8:7", "5:7", "7:5", "6:8", "8:6", "5:8", "8:5", "6:7", "7:6"],
	# The tail turns on its hinge in the abdomen. The claw arms turn on their
	# shoulders in the shell.
	"scorpion_sting": ["0:-1", "3:-1", "5:-1"],
	# Fountain jets rise out of their pools (parts 1 to 5). The bench axle turns in the tower housings (part 0). The two wings meet at the bird shoulder (parts 6 and 7).
	"tumble_bench": ["1:-1", "2:-1", "3:-1", "4:-1", "5:-1", "0:-1", "6:7", "7:6"],
	# The bogie wheels roll on the pipe. Cloud puffs (parts 1 and 2, 4 and 5) drift through one another.
	"cyclone_disc": ["6:-1", "1:2", "2:1", "4:5", "5:4"],
}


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
	var only: String = OS.get_environment("PACK_F_ONLY")
	for k: String in PACK.BUILDERS.keys():
		if only == "" or only.split(",").has(k):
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
	return anim


## Runs the whole movement of a built ride and reports what it finds.
## Keys: seat_hits (strings), outside (strings), max_y, min_seat_y, nan.
static func analyze(res: ModelResult, run_s: float, half_x: float, half_z: float, known: PackedStringArray = PackedStringArray()) -> Dictionary:
	var solids: Array[Solid] = []
	var base: Solid = Solid.new()
	base.setup(res.mesh)
	solids.append(base)
	for part: Dictionary in res.parts:
		var sd: Solid = Solid.new()
		sd.setup(part["mesh"] as ArrayMesh)
		solids.append(sd)
	var seat_hits: PackedStringArray = PackedStringArray()
	var part_hits: PackedStringArray = PackedStringArray()
	var rest_hits: Dictionary[String, bool] = {}
	var related: Array[PackedByteArray] = []
	for pi0: int in res.parts.size():
		var row: PackedByteArray = PackedByteArray()
		row.resize(res.parts.size())
		related.append(row)
	for pa: int in res.parts.size():
		var anc: int = int(res.parts[pa].get("parent", -1))
		while anc >= 0:
			related[pa][anc] = 1
			related[anc][pa] = 1
			anc = int(res.parts[anc].get("parent", -1))
		related[pa][pa] = 1
	var outside: PackedStringArray = PackedStringArray()
	var max_y: float = 0.0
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
		# A vertex of a moving part inside another solid it is not joined to.
		# What already overlaps at rest (an axle in its bearing) is allowed.
		for i3: int in n:
			var sd3: Solid = solids[i3 + 1]
			var stride3: int = maxi(1, int(sd3.tri.size() / 70))
			var k3: int = 0
			while k3 < sd3.tri.size():
				var wp3: Vector3 = frames[i3] * sd3.tri[k3]
				for j3: int in solids.size():
					if j3 > 0 and related[i3][j3 - 1] == 1:
						continue
					var hit3: bool = false
					if j3 == 0:
						hit3 = solids[0].inside(wp3)
					else:
						hit3 = solids[j3].inside(frames[j3 - 1].affine_inverse() * wp3)
					if not hit3:
						continue
					var key3: String = "%d:%d:%d" % [i3, k3, j3]
					if step == 0:
						rest_hits[key3] = true
					elif not rest_hits.has(key3) and part_hits.size() < 8 and not known.has("%d:%d" % [i3, j3 - 1]):
						part_hits.append("part %d goes into %s at %.1f s near %s" % [i3, "the fixed mesh" if j3 == 0 else "part %d" % (j3 - 1), s, str(wp3)])
				k3 += stride3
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
	return {"seat_hits": seat_hits, "part_hits": part_hits, "outside": outside, "max_y": max_y, "min_seat_y": min_seat_y, "nan": nan}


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
		var rep: Dictionary = analyze(res, run_s, half_x, half_z, KNOWN.get(id, PackedStringArray()))
		assert_eq(int(rep["nan"]), 0, id + ": nan")
		for line: String in rep["seat_hits"]:
			fail("%s: %s" % [id, line])
		for line3: String in rep["part_hits"]:
			fail("%s: %s" % [id, line3])
		for line2: String in rep["outside"]:
			fail("%s: below 4 m outside the footprint: %s" % [id, line2])
		assert_true(float(rep["min_seat_y"]) > 0.3, "%s: a seat goes down to %.2f m" % [id, float(rep["min_seat_y"])])
		var top: float = float(rep["max_y"])
		assert_true(float(def.get("clearance", 0)) >= top - 0.01, "%s: clearance %s is under the highest moving point %.2f" % [id, str(def.get("clearance", 0)), top])
