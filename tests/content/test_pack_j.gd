# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Pack J (docs/design/RIDES_80.md, part 1b, T24 to T28): sea_serpent_spin,
## black_hole, tesla_coils, sky_needle, storm_king. Each loads, builds, keeps
## its budget, its seats, its footprint below 4 m, its clearance and a clear
## place for every rider through a whole run, and builds the same twice.

const PACK: GDScript = preload("res://src/models/rides/pack_j.gd")
const RV: GDScript = preload("res://src/render/ride_view.gd")
const IDS: Array[String] = ["sea_serpent_spin", "black_hole", "tesla_coils", "sky_needle", "storm_king"]
const TRI_MAX: int = 20000
const PART_MAX: int = 14
const LIGHT_MAX: int = 4
const RUN_S: float = 120.0
const MOMENTS: Array[float] = [0.0, 0.12, 0.3, 0.5, 0.62, 0.8, 0.95]
const SEAT_GAP: float = 0.08


func _def(id: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string("res://data/rides/%s.json" % id)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(id + ": bad json")
		return {}
	return json.data


func _built(id: String) -> ModelResult:
	var r: ModelResult = PACK.call("build", id, {}, ModelStyle.new()) as ModelResult
	assert_not_null(r, id + ": builds")
	if r != null:
		r.gather_paint()
	return r


func test_registry_finds_them() -> void:
	for id: String in IDS:
		var r: ModelResult = RideModels.build(id, {}, ModelStyle.new())
		assert_not_null(r, id + ": the registry builds it")


func test_definitions_load() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	for id: String in IDS:
		var def: RideDef = lib.rides.get(id) as RideDef
		assert_not_null(def, id + ": definition loads")
		if def == null:
			continue
		assert_eq(def.model, id, id + ": model id")
		assert_true(def.clearance > 0 and def.clearance <= 128, id + ": clearance in the loader's range")
		assert_true(def.footprint.x <= 16 and def.footprint.y <= 16, id + ": footprint in the loader's range")
		var blurb: int = def.blurb.length()
		assert_true(blurb >= 57 and blurb <= 72, "%s: blurb is %d characters" % [id, blurb])
		assert_eq(def.paint_slots.size(), 4, id + ": four paint slots")


func test_budget_and_shape() -> void:
	for id: String in IDS:
		var r: ModelResult = _built(id)
		if r == null:
			continue
		var def: Dictionary = _def(id)
		assert_true(r.triangles > 0 and r.triangles <= TRI_MAX, "%s: %d triangles" % [id, r.triangles])
		assert_true(r.parts.size() <= PART_MAX, "%s: %d parts" % [id, r.parts.size()])
		assert_true(r.lights.size() <= LIGHT_MAX, "%s: %d lights" % [id, r.lights.size()])
		assert_eq(r.seats.size(), int(def.get("seats", -1)), id + ": seat count")
		assert_true(r.painted(), id + ": has paint slots")
		for s: Dictionary in r.seats:
			var part: int = int(s["part"])
			assert_true(part >= -1 and part < r.parts.size(), id + ": seat part exists")
			assert_true((s["xf"] as Transform3D).origin.is_finite(), id + ": seat position is finite")
		for i: int in r.parts.size():
			assert_true(int(r.parts[i]["parent"]) < i, id + ": a parent comes before its children")
		_all_finite(id, r)


func _all_finite(id: String, r: ModelResult) -> void:
	for mesh: ArrayMesh in _meshes(r):
		for s: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			for v: Vector3 in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if not v.is_finite():
					fail(id + ": a vertex is not finite")
					return


func _meshes(r: ModelResult) -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = [r.mesh]
	for part: Dictionary in r.parts:
		out.append(part["mesh"] as ArrayMesh)
	return out


func test_same_twice() -> void:
	for id: String in IDS:
		var a: ModelResult = _built(id)
		var b: ModelResult = _built(id)
		if a == null or b == null:
			continue
		assert_eq(a.triangles, b.triangles, id + ": same triangle count twice")
		var va: PackedVector3Array = _verts(a.mesh)
		var vb: PackedVector3Array = _verts(b.mesh)
		assert_eq(va.size(), vb.size(), id + ": same vertex count twice")
		if va.size() == vb.size() and va.size() > 0:
			assert_true(va[0] == vb[0] and va[va.size() - 1] == vb[vb.size() - 1] and va[va.size() / 2] == vb[vb.size() / 2], id + ": same vertices twice")
		assert_eq(a.paint_lum, b.paint_lum, id + ": same paint twice")


func _verts(mesh: ArrayMesh) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for s: int in mesh.get_surface_count():
		out.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


# ---------------------------------------------------------------- poses

## The part frames in model space at p of the run (0 to 1). Spin angles are
## made up from speed and time, which is enough to reach every side.
func _frames(r: ModelResult, p: float) -> Array[Transform3D]:
	var run_s: float = RUN_S
	var s: float = p * run_s
	var e: float = clampf(minf(p / 0.15, (1.0 - p) / 0.15), 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	var out: Array[Transform3D] = []
	for part: Dictionary in r.parts:
		var axis: Vector3 = (part["axis"] as Vector3).normalized()
		var speed: float = float(part.get("speed", 1.0))
		var amount: float = float(part.get("amount", 0.0))
		var phase: float = float(part.get("phase", 0.0))
		var anim: Transform3D = Transform3D.IDENTITY
		match str(part["anim"]):
			"spin":
				anim.basis = Basis(axis, speed * s * 0.5 * (e if p > 0.0 else 0.0))
			"swing":
				anim.basis = Basis(axis, amount * sin(TAU * (speed * s + phase)) * e)
			"bob", "slide":
				anim.origin = axis * amount * sin(TAU * (speed * s + phase)) * e
			"lift":
				anim.origin = axis * amount * e
			"drop":
				anim.origin = axis * amount * RV.drop_height(s, run_s, amount)
			"launch":
				anim.origin = axis * amount * RV.launch_height(s, run_s, amount)
			"tilt":
				anim.basis = Basis(axis, amount * RV.tilt_share(p, speed, phase))
			"loop":
				anim.basis = Basis(axis, RV.loop_angle(s, run_s, speed, amount))
		var parent: int = int(part["parent"])
		var above: Transform3D = out[parent] if parent >= 0 else Transform3D.IDENTITY
		out.append(above * (part["pivot"] as Transform3D) * anim)
	return out


## Every triangle of a posed model, as flat triples of points.
func _tris(r: ModelResult, frames: Array[Transform3D]) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for k: int in r.parts.size() + 1:
		var mesh: ArrayMesh = r.mesh if k == 0 else r.parts[k - 1]["mesh"] as ArrayMesh
		var xf: Transform3D = Transform3D.IDENTITY if k == 0 else frames[k - 1]
		for s: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			if idx != null and (idx as PackedInt32Array).size() > 0:
				for i: int in idx as PackedInt32Array:
					out.append(xf * v[i])
			else:
				for q: int in v.size():
					out.append(xf * v[q])
	return out


func test_footprint_and_clearance() -> void:
	for id: String in IDS:
		var r: ModelResult = _built(id)
		if r == null:
			continue
		var def: Dictionary = _def(id)
		var fp: Array = def.get("footprint", [1, 1])
		var hx: float = float(fp[0]) * 2.0 + 0.3
		var hz: float = float(fp[1]) * 2.0 + 0.3
		var box: AABB = r.mesh.get_aabb()
		assert_true(box.position.x >= -hx and box.end.x <= hx and box.position.z >= -hz and box.end.z <= hz, "%s: the fixed mesh is wider than the footprint %s" % [id, str(box)])
		var top: float = 0.0
		var worst: float = 0.0
		for m: float in MOMENTS:
			var tris: PackedVector3Array = _tris(r, _frames(r, m))
			for v: Vector3 in tris:
				top = maxf(top, v.y)
				if v.y < 4.0:
					worst = maxf(worst, maxf(absf(v.x) - hx, absf(v.z) - hz))
				if v.y < -0.05:
					fail("%s: something goes below the ground (%.2f)" % [id, v.y])
					return
		assert_true(worst <= 0.05, "%s: %.2f m outside the footprint below 4 m" % [id, worst])
		assert_true(top <= float(def.get("clearance", 0)) + 0.01, "%s: highest point %.1f m, clearance %s" % [id, top, str(def.get("clearance"))])
		assert_true(top >= float(def.get("clearance", 0)) - 6.0, "%s: clearance %s is far above the highest point %.1f" % [id, str(def.get("clearance")), top])


## Closest distance from p to the triangle abc.
static func _dist_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab: Vector3 = b - a
	var ac: Vector3 = c - a
	var ap: Vector3 = p - a
	var d1: float = ab.dot(ap)
	var d2: float = ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return p.distance_to(a)
	var bp: Vector3 = p - b
	var d3: float = ab.dot(bp)
	var d4: float = ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return p.distance_to(b)
	var vc: float = d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return p.distance_to(a + ab * (d1 / (d1 - d3)))
	var cp: Vector3 = p - c
	var d5: float = ab.dot(cp)
	var d6: float = ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return p.distance_to(c)
	var vb: float = d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return p.distance_to(a + ac * (d2 / (d2 - d6)))
	var va: float = d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return p.distance_to(b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6))))
	var denom: float = 1.0 / (va + vb + vc)
	var q: Vector3 = a + ab * (vb * denom) + ac * (vc * denom)
	return p.distance_to(q)


## Riders in every seat stay clear of all geometry and above the ground, at
## several moments of the run.
func test_riders_have_room() -> void:
	for id: String in IDS:
		var r: ModelResult = _built(id)
		if r == null:
			continue
		var worst: float = 99.0
		var low: float = 99.0
		var at: String = ""
		for m: float in [0.0, 0.2, 0.5, 0.62, 0.9]:
			var frames: Array[Transform3D] = _frames(r, m)
			var tris: PackedVector3Array = _tris(r, frames)
			for si: int in r.seats.size():
				var seat: Dictionary = r.seats[si]
				var part: int = int(seat["part"])
				var xf: Transform3D = (frames[part] if part >= 0 else Transform3D.IDENTITY) * (seat["xf"] as Transform3D)
				low = minf(low, xf.origin.y)
				for off: Vector3 in [Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.8, 0.05)]:
					var pt: Vector3 = xf * off
					var best: float = 99.0
					var i: int = 0
					while i < tris.size():
						var a: Vector3 = tris[i]
						var b: Vector3 = tris[i + 1]
						var c: Vector3 = tris[i + 2]
						i += 3
						if absf(a.x - pt.x) > 9.0 or absf(a.y - pt.y) > 9.0 or absf(a.z - pt.z) > 9.0:
							if absf(b.x - pt.x) > 9.0 or absf(b.y - pt.y) > 9.0 or absf(b.z - pt.z) > 9.0:
								continue
						best = minf(best, _dist_tri(pt, a, b, c))
						if best < SEAT_GAP:
							break
					if best < worst:
						worst = best
						at = "seat %d at %.2f of the run" % [si, m]
		assert_true(low >= 0.15, "%s: a seat is %.2f m above the ground" % [id, low])
		assert_true(worst >= SEAT_GAP, "%s: a rider is %.2f m from a surface (%s)" % [id, worst, at])


func test_moves_are_known() -> void:
	var known: Array[String] = ["spin", "swing", "bob", "slide", "lift", "drop", "launch", "tilt", "loop"]
	for id: String in IDS:
		var r: ModelResult = _built(id)
		if r == null:
			continue
		var moving: int = 0
		for part: Dictionary in r.parts:
			assert_true(known.has(str(part["anim"])), id + ": known movement " + str(part["anim"]))
			moving += 1
		assert_true(moving >= 2, id + ": at least two layers of movement")
