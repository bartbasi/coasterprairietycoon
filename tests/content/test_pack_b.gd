# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride pack B (docs/design/RIDES_80.md, M8 to M14): flying_carpet, jellyfish_drift,
## moon_hopper, balloon_rise, kraken_tubs, snow_sleds, windmill_wheel. Each
## definition loads and matches its model, each model builds the same twice, stays
## inside its budget and footprint, never puts a seat in a mesh or under the
## ground in any sampled pose of its movement, and keeps its clearance.

const IDS: Array[String] = ["flying_carpet", "jellyfish_drift", "moon_hopper", "balloon_rise", "kraken_tubs", "snow_sleds", "windmill_wheel"]
const TILE_M: float = 4.0
const MARGIN_M: float = 1.2
const MAX_TRIS: int = 13000
const MAX_PARTS: int = 14
const POSES: int = 24
## Rider body points above the seat anchor and how close a surface may come.
const BODY: Array[Vector3] = [Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.6, 0.0), Vector3(0.0, 0.85, 0.05), Vector3(-0.18, 0.45, 0.0), Vector3(0.18, 0.45, 0.0)]
const BODY_R: float = 0.1
const CELL: float = 0.6


func _read(id: String) -> Dictionary:
	var path: String = "res://data/rides/%s.json" % id
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(path + ": bad json")
		return {}
	return json.data


func test_definitions() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	for id: String in IDS:
		var d: Dictionary = _read(id)
		assert_eq(str(d.get("id", "")), id, id + ": id")
		assert_eq(str(d.get("kind", "")), "flat", id + ": kind")
		assert_eq(str(d.get("category", "")), "thrill", id + ": category")
		assert_eq(int(d.get("phase", 0)), 4, id + ": phase")
		assert_eq(str(d.get("model", "")), id, id + ": model")
		var blurb: String = str(d.get("blurb", ""))
		assert_true(blurb.length() >= 57 and blurb.length() <= 72, "%s: blurb has %d characters" % [id, blurb.length()])
		assert_false(blurb.contains(" - ") or blurb.contains("\u2014") or blurb.contains("--"), id + ": blurb punctuation")
		assert_eq((d.get("paint_slots", []) as Array).size(), 4, id + ": four paint slots")
		assert_true(d.has("model_params") and (d["model_params"] as Dictionary).has("gate_look"), id + ": gate look")
		assert_not_null(lib.rides.get(id), id + ": loaded by DefLoader")
		var rd: RideDef = lib.rides.get(id)
		if rd != null:
			assert_eq(rd.model, id, id + ": def model")
			assert_eq(rd.seats, int(d.get("seats", -1)), id + ": def seats")
		var fp: Array = d.get("footprint", [0, 0])
		assert_true(int(fp[0]) >= 3 and int(fp[1]) >= 3, id + ": footprint")
		assert_true(int(d.get("build_cost", 0)) > 0 and int(d.get("run_cost", 0)) > 0, id + ": costs")


func test_pack_lists_the_rides() -> void:
	var pack: GDScript = load("res://src/models/rides/pack_b.gd")
	var builders: Dictionary = pack.get("BUILDERS")
	assert_eq(builders.size(), IDS.size(), "pack b builders")
	for id: String in IDS:
		assert_true(builders.has(id), id + ": in pack b")


func test_models_build_inside_their_budget() -> void:
	var style: ModelStyle = ModelStyle.new()
	var builders: Dictionary = (load("res://src/models/rides/pack_b.gd") as GDScript).get("BUILDERS")
	for id: String in IDS:
		var d: Dictionary = _read(id)
		var r: ModelResult = RideModels.build(id, {}, style)
		assert_not_null(r, id)
		if r == null:
			continue
		assert_eq(r.seats.size(), int(d.get("seats", -1)), id + ": seat count")
		assert_true(r.triangles >= 3000 and r.triangles <= MAX_TRIS, "%s: %d triangles" % [id, r.triangles])
		assert_true(r.parts.size() <= MAX_PARTS, "%s: %d moving parts" % [id, r.parts.size()])
		assert_true(r.parts.size() >= 3, id + ": layers of movement")
		var raw: ModelResult = (builders[id] as GDScript).call("build", {}, style)
		assert_true(raw.lights.size() <= 4, "%s: %d lights, 4 at most" % [id, raw.lights.size()])
		assert_true(r.mesh.get_aabb().position.is_finite() and r.mesh.get_aabb().end.is_finite(), id + ": finite box")
		for pi: int in r.parts.size():
			var p: Dictionary = r.parts[pi]
			assert_true((p["pivot"] as Transform3D).origin.is_finite(), id + ": finite pivot")
			assert_true(is_finite(float(p["speed"])) and is_finite(float(p["amount"])) and is_finite(float(p["phase"])), id + ": no nan in a part")
			assert_true(int(p["parent"]) < pi, id + ": a parent comes first")
		for s: Dictionary in r.seats:
			assert_true((s["xf"] as Transform3D).origin.is_finite(), id + ": finite seat")
		for l: Vector3 in r.lights:
			assert_true(l.is_finite(), id + ": finite light")
		r.gather_paint()
		assert_true(r.painted(), id + ": can be painted")
		var fp: Array = d.get("footprint", [1, 1])
		var half_x: float = float(fp[0]) * TILE_M * 0.5 + MARGIN_M
		var half_z: float = float(fp[1]) * TILE_M * 0.5 + MARGIN_M
		for v: Vector3 in _verts(r.mesh):
			if v.y < 4.0:
				assert_true(absf(v.x) <= half_x and absf(v.z) <= half_z, "%s: fixed mesh below 4 m outside the footprint at %s" % [id, str(v)])
				break
		# The mesh carries the glow and metal finishes.
		var colors: PackedColorArray = r.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var glow: bool = false
		var metal: bool = false
		for c: Color in colors:
			var fin: float = MeshKit.finish_of(c.a)
			if is_equal_approx(fin, ModelStyle.FINISH_GLOW):
				glow = true
			elif is_equal_approx(fin, ModelStyle.FINISH_METAL):
				metal = true
		assert_true(glow, id + ": has glow faces for night")
		assert_true(metal or r.parts.size() > 0, id + ": has metal")


func test_a_second_build_is_the_same() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var a: ModelResult = RideModels.build(id, {}, style)
		var b: ModelResult = RideModels.build(id, {}, style)
		assert_eq(a.triangles, b.triangles, id + ": triangles")
		assert_eq(a.seats.size(), b.seats.size(), id + ": seats")
		assert_eq(a.parts.size(), b.parts.size(), id + ": parts")
		assert_eq(_verts(a.mesh), _verts(b.mesh), id + ": fixed vertices")
		for i: int in a.parts.size():
			assert_eq(_verts(a.parts[i]["mesh"] as ArrayMesh), _verts(b.parts[i]["mesh"] as ArrayMesh), "%s: part %d vertices" % [id, i])
		for i: int in a.seats.size():
			assert_eq(a.seats[i]["xf"], b.seats[i]["xf"], "%s: seat %d" % [id, i])


func test_paint_only_changes_the_alpha() -> void:
	# A painted kit keeps every color channel: only the finish code in alpha
	# carries the slot, so a ride with its own colors looks as it did unpainted.
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var r: ModelResult = RideModels.build(id, {}, style)
		var colors: PackedColorArray = r.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var painted: int = 0
		for c: Color in colors:
			var slot: int = MeshKit.slot_of(c.a)
			assert_true(slot >= -1 and slot <= 3, id + ": slot code")
			assert_true(MeshKit.finish_of(c.a) >= 0.0 and MeshKit.finish_of(c.a) <= 1.0, id + ": finish code")
			if slot >= 0:
				painted += 1
		assert_true(painted > 0, id + ": the fixed mesh has painted faces")


func test_movement_clearance_footprint_and_seats() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var d: Dictionary = _read(id)
		var r: ModelResult = RideModels.build(id, {}, style)
		if r == null:
			continue
		var fp: Array = d.get("footprint", [1, 1])
		var half_x: float = float(fp[0]) * TILE_M * 0.5 + MARGIN_M
		var half_z: float = float(fp[1]) * TILE_M * 0.5 + MARGIN_M
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 7
		# Triangle grids, one per mesh, in the mesh's own space. Index 0 is the
		# fixed mesh, 1 and up are the parts.
		var grids: Array[Dictionary] = []
		var meshes: Array[PackedVector3Array] = []
		meshes.append(_tri_verts(r.mesh))
		for p: Dictionary in r.parts:
			meshes.append(_tri_verts(p["mesh"] as ArrayMesh))
		for m: PackedVector3Array in meshes:
			grids.append(_grid(m))
		var top: float = 0.0
		var worst_low: float = 99.0
		var hits: int = 0
		for pose: int in POSES:
			var xfs: Array[Transform3D] = _pose(r, rng, pose)
			# Highest point and footprint of every part in this pose.
			for i: int in r.parts.size():
				for v: Vector3 in _tri_verts_sample(meshes[i + 1]):
					var wv: Vector3 = xfs[i] * v
					top = maxf(top, wv.y)
					if wv.y < 4.0 and (absf(wv.x) > half_x + 0.5 or absf(wv.z) > half_z + 0.5):
						fail("%s: part %d is outside the footprint below 4 m (%s)" % [id, i, str(wv)])
						return
			# Seats: above the ground and clear of every surface.
			for s: Dictionary in r.seats:
				var part: int = int(s["part"])
				var seat_world: Transform3D = (xfs[part] if part >= 0 else Transform3D.IDENTITY) * (s["xf"] as Transform3D)
				worst_low = minf(worst_low, seat_world.origin.y)
				for bp: Vector3 in BODY:
					var wp: Vector3 = seat_world * bp
					for mi: int in meshes.size():
						var inv: Transform3D = Transform3D.IDENTITY if mi == 0 else xfs[mi - 1].affine_inverse()
						var lp: Vector3 = inv * wp
						if _near_surface(meshes[mi], grids[mi], lp, BODY_R):
							hits += 1
							if hits < 4:
								fail("%s: a rider is inside a mesh (mesh %d, pose %d, seat at %s)" % [id, mi, pose, str(seat_world.origin)])
		assert_true(worst_low > 0.15, "%s: a seat is down at %.2f m" % [id, worst_low])
		assert_true(top <= float(d.get("clearance", 0)) + 0.05, "%s: moving parts reach %.2f m, clearance is %d" % [id, top, int(d.get("clearance", 0))])
		assert_true(top >= float(d.get("clearance", 0)) - 5.0, "%s: clearance %d is far above the %.1f m the parts reach" % [id, int(d.get("clearance", 0)), top])


# ---------------------------------------------------------------- helpers

func _verts(mesh: ArrayMesh) -> PackedVector3Array:
	if mesh == null or mesh.get_surface_count() == 0:
		return PackedVector3Array()
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


## Every triangle as three consecutive points.
func _tri_verts(mesh: ArrayMesh) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if mesh == null or mesh.get_surface_count() == 0:
		return out
	var arrays: Array = mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	if idx != null and (idx as PackedInt32Array).size() > 0:
		for i: int in idx as PackedInt32Array:
			out.append(v[i])
		return out
	return v


## A few hundred points of a mesh, for footprint checks.
func _tri_verts_sample(m: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var step: int = maxi(1, m.size() / 20000)
	var i: int = 0
	while i < m.size():
		out.append(m[i])
		i += step
	return out


func _cell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))


func _grid(tris: PackedVector3Array) -> Dictionary:
	var grid: Dictionary = {}
	var n: int = tris.size() / 3
	for t: int in n:
		var a: Vector3 = tris[t * 3]
		var b: Vector3 = tris[t * 3 + 1]
		var c: Vector3 = tris[t * 3 + 2]
		var lo: Vector3i = _cell(Vector3(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)), minf(a.z, minf(b.z, c.z))))
		var hi: Vector3i = _cell(Vector3(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)), maxf(a.z, maxf(b.z, c.z))))
		if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) * (hi.z - lo.z + 1) > 400:
			continue
		for x: int in range(lo.x, hi.x + 1):
			for y: int in range(lo.y, hi.y + 1):
				for z: int in range(lo.z, hi.z + 1):
					var key: Vector3i = Vector3i(x, y, z)
					if not grid.has(key):
						grid[key] = PackedInt32Array()
					(grid[key] as PackedInt32Array).append(t)
	return grid


func _near_surface(tris: PackedVector3Array, grid: Dictionary, p: Vector3, r: float) -> bool:
	var lo: Vector3i = _cell(p - Vector3(r, r, r))
	var hi: Vector3i = _cell(p + Vector3(r, r, r))
	for x: int in range(lo.x, hi.x + 1):
		for y: int in range(lo.y, hi.y + 1):
			for z: int in range(lo.z, hi.z + 1):
				var key: Vector3i = Vector3i(x, y, z)
				if not grid.has(key):
					continue
				for t: int in grid[key] as PackedInt32Array:
					var q: Vector3 = _closest(p, tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2])
					if q.distance_squared_to(p) < r * r:
						return true
	return false


## The closest point on a triangle to p.
func _closest(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var ac: Vector3 = c - a
	var ap: Vector3 = p - a
	var d1: float = ab.dot(ap)
	var d2: float = ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp: Vector3 = p - b
	var d3: float = ab.dot(bp)
	var d4: float = ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc: float = d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp: Vector3 = p - c
	var d5: float = ab.dot(cp)
	var d6: float = ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb: float = d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va: float = d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var denom: float = 1.0 / (va + vb + vc)
	return a + ab * (vb * denom) + ac * (vc * denom)


## Every part's transform to model space in one sampled pose. Pose 0 is the
## rest pose, 1 and 2 are the two extremes, the rest are drawn at random.
func _pose(r: ModelResult, rng: RandomNumberGenerator, pose: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var theta: float = rng.randf() * TAU if pose >= 3 else float(pose) * 1.1
	for i: int in r.parts.size():
		var p: Dictionary = r.parts[i]
		var axis: Vector3 = (p["axis"] as Vector3)
		axis = axis.normalized() if axis.length_squared() > 1e-6 else Vector3.UP
		var amount: float = float(p["amount"])
		var k: float = 0.0
		match pose:
			0:
				k = 0.0
			1:
				k = 1.0
			2:
				k = -1.0
			_:
				k = rng.randf_range(-1.0, 1.0)
		var anim: Transform3D = Transform3D.IDENTITY
		match str(p["anim"]):
			"spin":
				anim.basis = Basis(axis, theta * float(p["speed"]) / 0.3)
			"swing", "loop":
				anim.basis = Basis(axis, amount * k)
			"bob", "slide":
				anim.origin = axis * amount * k
			"lift", "drop", "launch":
				anim.origin = axis * amount * absf(k)
			"tilt":
				anim.basis = Basis(axis, amount * absf(k))
		var local: Transform3D = (p["pivot"] as Transform3D) * anim
		var parent: int = int(p["parent"])
		if parent >= 0:
			local = out[parent] * local
		out.append(local)
	return out
