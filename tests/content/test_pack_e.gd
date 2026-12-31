# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride pack E (docs/design/RIDES_80.md): dock_crane, half_pipe_surf,
## storm_chasers, lantern_wheel, gravity_garden, orbit_works. Each definition
## loads and agrees with its model, each model builds twice the same, keeps its
## triangle and part budget, keeps everything below 4 m inside its footprint,
## stays under its clearance, has paint on all four slots, and keeps its
## riders clear of every mesh in a dozen poses of a run.

const E: GDScript = preload("res://src/models/rides/new_util_e.gd")
const IDS: Array[String] = ["dock_crane", "half_pipe_surf", "storm_chasers", "lantern_wheel", "gravity_garden", "orbit_works"]
const TRI_BUDGET: Dictionary = {"dock_crane": 11000, "half_pipe_surf": 18000, "storm_chasers": 18000, "lantern_wheel": 18000, "gravity_garden": 18000, "orbit_works": 18000}
const TILE_M: float = 4.0
const POSES: int = 12


func _read(path: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(path + ": bad json")
		return {}
	return json.data


func test_definitions() -> void:
	for id: String in IDS:
		var def: Dictionary = _read("res://data/rides/%s.json" % id)
		assert_eq(str(def.get("id")), id, id + ": id")
		assert_eq(str(def.get("model")), id, id + ": model")
		assert_eq(str(def.get("kind")), "flat", id + ": kind")
		assert_eq(int(def.get("phase", 0)), 4, id + ": phase")
		var blurb: String = str(def.get("blurb", ""))
		assert_true(blurb.length() >= 57 and blurb.length() <= 72, "%s: blurb has %d characters" % [id, blurb.length()])
		assert_false(blurb.contains("\u2014") or blurb.contains("--"), id + ": blurb has a dash")
		assert_eq((def.get("paint_slots", []) as Array).size(), 4, id + ": four paint slots")
		assert_true(int(def.get("reliability", 0)) >= 88 and int(def.get("reliability", 0)) <= 95, id + ": reliability")


func test_models_build_and_agree() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var def: Dictionary = _read("res://data/rides/%s.json" % id)
		var r: ModelResult = RideModels.build(id, {}, style)
		assert_not_null(r, id)
		if r == null:
			continue
		assert_eq(r.seats.size(), int(def.get("seats", -1)), id + ": seat count")
		assert_true(r.triangles <= int(TRI_BUDGET[id]), "%s: %d triangles over %d" % [id, r.triangles, int(TRI_BUDGET[id])])
		assert_true(r.parts.size() <= 14, "%s: %d moving parts" % [id, r.parts.size()])
		assert_true(r.lights.size() >= 4, id + ": lights")
		# Same result twice.
		var r2: ModelResult = RideModels.build(id, {}, style)
		assert_eq(r2.triangles, r.triangles, id + ": second build, triangles")
		assert_eq(r2.parts.size(), r.parts.size(), id + ": second build, parts")
		var a1: Array = r.mesh.surface_get_arrays(0)
		var a2: Array = r2.mesh.surface_get_arrays(0)
		assert_true((a1[Mesh.ARRAY_VERTEX] as PackedVector3Array) == (a2[Mesh.ARRAY_VERTEX] as PackedVector3Array), id + ": second build, same vertices")
		assert_true((a1[Mesh.ARRAY_COLOR] as PackedColorArray) == (a2[Mesh.ARRAY_COLOR] as PackedColorArray), id + ": second build, same colors")
		# Paint: all four slots exist, and every vertex alpha is a finish less a slot step.
		r.gather_paint()
		for k: int in 4:
			assert_true(r.paint_lum[k] > 0.0, "%s: paint slot %d has parts" % [id, k])
		var meshes: Array[ArrayMesh] = [r.mesh]
		for part: Dictionary in r.parts:
			meshes.append(part["mesh"] as ArrayMesh)
		for m: ArrayMesh in meshes:
			var cols: PackedColorArray = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			var bad: int = 0
			for c: Color in cols:
				var fin: float = MeshKit.finish_of(c.a)
				var step: float = (fin - c.a) / MeshKit.PAINT_STEP
				if absf(step - roundf(step)) > 0.2 or step < -0.2 or step > 4.2 or not (is_finite(c.r) and is_finite(c.g) and is_finite(c.b)):
					bad += 1
			assert_eq(bad, 0, id + ": vertex colors")
		for s: Dictionary in r.seats:
			assert_true((s["xf"] as Transform3D).origin.is_finite(), id + ": seat finite")
			var pi: int = int(s["part"])
			assert_true(pi >= -1 and pi < r.parts.size(), id + ": seat part")
		for pt: Dictionary in r.parts:
			assert_true((pt["pivot"] as Transform3D).origin.is_finite(), id + ": pivot finite")
			assert_true(int(pt["parent"]) < r.parts.find(pt) or int(pt["parent"]) == -1, id + ": parent first")


func test_footprint_clearance_and_riders() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var def: Dictionary = _read("res://data/rides/%s.json" % id)
		var r: ModelResult = RideModels.build(id, {}, style)
		if r == null:
			continue
		var fp: Array = def.get("footprint", [1, 1])
		var hx: float = float(fp[0]) * TILE_M * 0.5 + 0.3
		var hz: float = float(fp[1]) * TILE_M * 0.5 + 0.3
		var meshes: Array[Dictionary] = [_prep(r.mesh, -1)]
		for i: int in r.parts.size():
			meshes.append(_prep(r.parts[i]["mesh"] as ArrayMesh, i))
		# The fixed mesh: inside the footprint below 4 m.
		var fixed: PackedVector3Array = meshes[0]["verts"]
		for v: Vector3 in fixed:
			if v.y < 4.0 and (absf(v.x) > hx or absf(v.z) > hz):
				fail("%s: fixed mesh below 4 m outside the footprint at %s" % [id, str(v)])
				break
		var top: float = 0.0
		var low: float = 0.0
		var seat_hits: int = 0
		var first_hit: String = ""
		var out_hits: int = 0
		for k: int in POSES:
			var t: float = 1.7 * float(k) + 0.3
			var share: float = float(k) / float(POSES - 1)
			var pose: Array[Transform3D] = E.pose(r, t, share)
			for i2: int in r.parts.size():
				var verts: PackedVector3Array = meshes[i2 + 1]["verts"]
				var xf: Transform3D = pose[i2]
				var step: int = maxi(1, verts.size() / 4000)
				var j: int = 0
				while j < verts.size():
					var w: Vector3 = xf * verts[j]
					if not w.is_finite():
						fail(id + ": nan in a moving part")
						return
					top = maxf(top, w.y)
					low = minf(low, w.y)
					if w.y < 4.0 and (absf(w.x) > hx + 0.5 or absf(w.z) > hz + 0.5):
						out_hits += 1
					j += step
			# Riders against every mesh, at this pose.
			for s: Dictionary in r.seats:
				var sx: Transform3D = s["xf"]
				var part: int = int(s["part"])
				var world: Transform3D = (pose[part] * sx) if part >= 0 else sx
				if world.origin.y < 0.3:
					seat_hits += 1
					if first_hit == "":
						first_hit = "seat %d low at pose %d" % [r.seats.find(s), k]
					continue
				var body: Array[Vector4] = [Vector4(0.0, 0.3, 0.0, 0.13), Vector4(0.0, 0.78, 0.0, 0.18)]
				for b: Vector4 in body:
					var p: Vector3 = world * Vector3(b.x, b.y, b.z)
					for m: int in meshes.size():
						var inv: Transform3D = Transform3D.IDENTITY if m == 0 else pose[m - 1].affine_inverse()
						if _near(meshes[m], inv * p, b.w):
							seat_hits += 1
							if first_hit == "":
								first_hit = "seat %d, ball %s, mesh %d, pose %d" % [r.seats.find(s), str(b), m, k]
		assert_eq(seat_hits, 0, "%s: riders touching a mesh or the ground (%d), first: %s" % [id, seat_hits, first_hit])
		assert_eq(out_hits, 0, "%s: moving parts outside the footprint below 4 m (%d)" % [id, out_hits])
		assert_true(low > -0.3, "%s: a moving part goes below the ground (%.2f)" % [id, low])
		var clear: int = int(def.get("clearance", 0))
		var fixed_top: float = r.mesh.get_aabb().end.y
		assert_true(float(clear) >= maxf(top, fixed_top) - 0.01, "%s: clearance %d under the highest point %.2f" % [id, clear, maxf(top, fixed_top)])
		assert_true(float(clear) <= maxf(top, fixed_top) + 4.0, "%s: clearance %d far over the highest point %.2f" % [id, clear, maxf(top, fixed_top)])


# ----------------------------------------------------------------- mesh queries

const CELL: float = 2.0


## Triangles of a mesh with a coarse grid for point queries.
func _prep(mesh: ArrayMesh, _index: int) -> Dictionary:
	var arrays: Array = mesh.surface_get_arrays(0)
	var src: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	var verts: PackedVector3Array = PackedVector3Array()
	if idx != null and (idx as PackedInt32Array).size() > 0:
		for i: int in (idx as PackedInt32Array):
			verts.append(src[i])
	else:
		verts = src
	var grid: Dictionary[Vector3i, PackedInt32Array] = {}
	var n: int = verts.size() / 3
	for t: int in n:
		var a: Vector3 = verts[t * 3]
		var b: Vector3 = verts[t * 3 + 1]
		var c: Vector3 = verts[t * 3 + 2]
		var lo: Vector3 = a.min(b).min(c)
		var hi: Vector3 = a.max(b).max(c)
		var c0: Vector3i = Vector3i(floori(lo.x / CELL), floori(lo.y / CELL), floori(lo.z / CELL))
		var c1: Vector3i = Vector3i(floori(hi.x / CELL), floori(hi.y / CELL), floori(hi.z / CELL))
		for x: int in range(c0.x, c1.x + 1):
			for y: int in range(c0.y, c1.y + 1):
				for z: int in range(c0.z, c1.z + 1):
					var key: Vector3i = Vector3i(x, y, z)
					if not grid.has(key):
						grid[key] = PackedInt32Array()
					var list: PackedInt32Array = grid[key]
					list.append(t)
					grid[key] = list
	return {"verts": verts, "grid": grid, "aabb": mesh.get_aabb()}


func _near(m: Dictionary, p: Vector3, r: float) -> bool:
	var box: AABB = (m["aabb"] as AABB).grow(r)
	if not box.has_point(p):
		return false
	var verts: PackedVector3Array = m["verts"]
	var grid: Dictionary = m["grid"]
	var c0: Vector3i = Vector3i(floori((p.x - r) / CELL), floori((p.y - r) / CELL), floori((p.z - r) / CELL))
	var c1: Vector3i = Vector3i(floori((p.x + r) / CELL), floori((p.y + r) / CELL), floori((p.z + r) / CELL))
	var r2: float = r * r
	for x: int in range(c0.x, c1.x + 1):
		for y: int in range(c0.y, c1.y + 1):
			for z: int in range(c0.z, c1.z + 1):
				var key: Vector3i = Vector3i(x, y, z)
				if not grid.has(key):
					continue
				for t: int in (grid[key] as PackedInt32Array):
					if _tri_dist2(p, verts[t * 3], verts[t * 3 + 1], verts[t * 3 + 2]) <= r2:
						return true
	return false


## Squared distance from p to the triangle abc (closest point on a triangle).
func _tri_dist2(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab: Vector3 = b - a
	var ac: Vector3 = c - a
	var ap: Vector3 = p - a
	var d1: float = ab.dot(ap)
	var d2: float = ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return ap.length_squared()
	var bp: Vector3 = p - b
	var d3: float = ab.dot(bp)
	var d4: float = ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return bp.length_squared()
	var vc: float = d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		var v: float = d1 / (d1 - d3)
		return (p - (a + ab * v)).length_squared()
	var cp: Vector3 = p - c
	var d5: float = ab.dot(cp)
	var d6: float = ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return cp.length_squared()
	var vb: float = d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		var w: float = d2 / (d2 - d6)
		return (p - (a + ac * w)).length_squared()
	var va: float = d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		var w2: float = (d4 - d3) / ((d4 - d3) + (d5 - d6))
		return (p - (b + (c - b) * w2)).length_squared()
	var denom: float = 1.0 / (va + vb + vc)
	var v2: float = vb * denom
	var w3: float = vc * denom
	return (p - (a + ab * v2 + ac * w3)).length_squared()
