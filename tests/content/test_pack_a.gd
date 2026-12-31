# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride pack A (docs/design/RIDES_80.md part 1a, medium rides M1 to M7). For
## every ride: the definition reads, the model builds with the seats it
## promises, stays in budget and inside its footprint below 4 m through a whole
## run, clearance covers the highest moving point, no seat or rider sits inside
## a mesh or under the ground, nothing is not a number, a second build is the
## same, and a model with default paint equals the one without paint.

const IDS: Array[String] = ["frog_hoppers", "busy_bees", "tugboat_rock", "rolling_barrels", "umbrella_whirl", "caterpillar_dash", "music_box"]
const RideView: GDScript = preload("res://src/render/ride_view.gd")
const TILE_M: float = 4.0
const RUN_S: float = 60.0
const SAMPLES: int = 14
const MAX_TRIS: int = 20000
const MIN_TRIS: int = 5000
const MAX_PARTS: int = 14


func _def(id: String) -> Dictionary:
	var path: String = "res://data/rides/%s.json" % id
	if not FileAccess.file_exists(path):
		return {}
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(path + ": bad json")
		return {}
	return json.data


## The ids this test covers whose JSON exists (a ride goes in when it builds).
func _ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in IDS:
		if FileAccess.file_exists("res://data/rides/%s.json" % id):
			out.append(id)
	return out


## Every part's transform in model space at s seconds into a full run.
static func pose(res: ModelResult, s: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var p: float = s / RUN_S
	for i: int in res.parts.size():
		var part: Dictionary = res.parts[i]
		var axis: Vector3 = (part.get("axis", Vector3.UP) as Vector3).normalized()
		var speed: float = float(part.get("speed", 1.0))
		var amount: float = float(part.get("amount", 1.0))
		var phase: float = float(part.get("phase", 0.0))
		var anim: Transform3D = Transform3D.IDENTITY
		match str(part.get("anim", "")):
			"spin":
				anim.basis = Basis(axis, speed * s)
			"swing":
				anim.basis = Basis(axis, amount * sin(TAU * (speed * s + phase)))
			"bob", "slide":
				anim.origin = axis * amount * sin(TAU * (speed * s + phase))
			"lift":
				anim.origin = axis * amount * sin(PI * p)
			"drop":
				anim.origin = axis * amount * RideView.drop_height(s, RUN_S, amount)
			"launch":
				anim.origin = axis * amount * RideView.launch_height(s, RUN_S, amount)
			"tilt":
				anim.basis = Basis(axis, amount * RideView.tilt_share(p, speed, phase))
			"loop":
				anim.basis = Basis(axis, RideView.loop_angle(s, RUN_S, speed, amount))
			"open":
				anim.basis = RideView.open_basis(amount, 0.5 - 0.5 * cos(TAU * (speed * s + phase)))
		var local: Transform3D = (part["pivot"] as Transform3D) * anim
		var parent: int = int(part.get("parent", -1))
		out.append(local if parent < 0 else out[parent] * local)
	return out


static func _verts(mesh: ArrayMesh, xf: Transform3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if mesh == null:
		return out
	for sidx: int in mesh.get_surface_count():
		var v: PackedVector3Array = mesh.surface_get_arrays(sidx)[Mesh.ARRAY_VERTEX]
		for p: Vector3 in v:
			out.append(xf * p)
	return out


## All triangles of the model at one moment, as a flat list of corners.
static func world_verts(res: ModelResult, xfs: Array[Transform3D]) -> PackedVector3Array:
	var all: PackedVector3Array = _verts(res.mesh, Transform3D.IDENTITY)
	for i: int in res.parts.size():
		all.append_array(_verts(res.parts[i].get("mesh") as ArrayMesh, xfs[i]))
	return all


## True when p sits inside some closed shape: an odd number of crossings along
## all four horizontal rays (open roofs and floors do not count).
static func inside(w: PackedVector3Array, p: Vector3) -> bool:
	var dirs: Array[Vector3] = [Vector3(1.0, 0.0137, 0.0071), Vector3(-1.0, 0.0091, -0.0113), Vector3(0.0083, 0.0127, 1.0), Vector3(-0.0107, 0.0069, -1.0)]
	var n: int = int(w.size() / 3.0)
	var hits: Array[int] = [0, 0, 0, 0]
	for t: int in n:
		var a: Vector3 = w[t * 3]
		var b: Vector3 = w[t * 3 + 1]
		var c: Vector3 = w[t * 3 + 2]
		if maxf(a.y, maxf(b.y, c.y)) < p.y - 0.05 or minf(a.y, minf(b.y, c.y)) > p.y + 0.05:
			continue
		for d: int in 4:
			if Geometry3D.ray_intersects_triangle(p, dirs[d], a, b, c) != null:
				hits[d] += 1
	for d2: int in 4:
		if hits[d2] % 2 == 0:
			return false
	return true


func test_definitions() -> void:
	for id: String in _ids():
		var def: Dictionary = _def(id)
		assert_eq(str(def.get("id", "")), id, id + ": id")
		assert_eq(str(def.get("kind", "")), "flat", id + ": kind")
		assert_eq(int(def.get("phase", 0)), 4, id + ": phase")
		assert_eq(str(def.get("model", "")), id, id + ": model")
		var blurb: String = str(def.get("blurb", ""))
		assert_true(blurb.length() >= 57 and blurb.length() <= 72, "%s: blurb has %d characters" % [id, blurb.length()])
		assert_eq((def.get("paint_slots", []) as Array).size(), 4, id + ": paint slots")
		assert_false(blurb.contains("\u2014"), id + ": no em dash")


func test_models() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in _ids():
		var def: Dictionary = _def(id)
		var r: ModelResult = RideModels.build(id, {}, style)
		assert_not_null(r, id)
		if r == null:
			continue
		assert_eq(r.seats.size(), int(def.get("seats", -1)), id + ": seat count")
		assert_true(r.triangles <= MAX_TRIS and r.triangles >= MIN_TRIS, "%s: %d triangles" % [id, r.triangles])
		assert_true(r.parts.size() <= MAX_PARTS, "%s: %d moving parts" % [id, r.parts.size()])
		assert_true(r.lights.size() <= 10, id + ": lights")
		for l: Vector3 in r.lights:
			assert_true(l.is_finite(), id + ": light is a number")
		var fp: Array = def.get("footprint", [1, 1])
		var hx: float = float(fp[0]) * TILE_M * 0.5
		var hz: float = float(fp[1]) * TILE_M * 0.5
		var top: float = 0.0
		var lowest: float = 0.0
		var stop: bool = false
		for k: int in SAMPLES:
			var s: float = RUN_S * float(k) / float(SAMPLES - 1)
			var xfs: Array[Transform3D] = pose(r, s)
			var w: PackedVector3Array = world_verts(r, xfs)
			if stop:
				break
			for v: Vector3 in w:
				if not v.is_finite():
					fail(id + ": vertex is not a number")
					stop = true
				top = maxf(top, v.y)
				lowest = minf(lowest, v.y)
				if v.y < 4.0:
					if absf(v.x) > hx + 0.05 or absf(v.z) > hz + 0.05:
						fail("%s: below 4 m, a vertex is outside the footprint at %s (t=%.1f)" % [id, str(v), s])
						stop = true
		assert_true(float(def.get("clearance", 0)) >= top - 0.01, "%s: clearance %s but the model reaches %.2f" % [id, str(def.get("clearance", 0)), top])
		assert_true(lowest > -0.02, "%s: a vertex is under the ground (%.2f)" % [id, lowest])
		print("PACK_A %s tris=%d parts=%d seats=%d top=%.2f clearance=%s" % [id, r.triangles, r.parts.size(), r.seats.size(), top, str(def.get("clearance", 0))])


func test_seats_stay_clear() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in _ids():
		var r: ModelResult = RideModels.build(id, {}, style)
		if r == null:
			continue
		for k: int in 8:
			var s: float = RUN_S * float(k) / 7.0
			var xfs: Array[Transform3D] = pose(r, s)
			var w: PackedVector3Array = world_verts(r, xfs)
			var si: int = 0
			for seat: Dictionary in r.seats:
				var part: int = int(seat.get("part", -1))
				var base: Transform3D = Transform3D.IDENTITY if part < 0 else xfs[part]
				var xf: Transform3D = base * (seat["xf"] as Transform3D)
				if not xf.origin.is_finite():
					fail("%s: seat %d is not a number" % [id, si])
					continue
				if xf.origin.y < 0.3:
					fail("%s: seat %d is at the ground (%.2f) at t=%.1f" % [id, si, xf.origin.y, s])
				for off: Vector3 in [Vector3(0.0, 0.12, 0.0), Vector3(0.0, 0.45, 0.0), Vector3(0.0, 0.85, 0.0), Vector3(0.0, 0.1, -0.35)]:
					if inside(w, xf * off):
						fail("%s: seat %d has a rider point %s inside a mesh at t=%.1f (near parts %s)" % [id, si, str(off), s, near_parts(r, xfs, xf * off)])
						break
				si += 1


func test_builds_are_repeatable() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in _ids():
		var a: ModelResult = RideModels.build(id, {}, style)
		var b: ModelResult = RideModels.build(id, {}, style)
		if a == null or b == null:
			continue
		assert_eq(a.triangles, b.triangles, id + ": triangles on a second build")
		assert_eq(a.parts.size(), b.parts.size(), id + ": parts on a second build")
		var va: PackedVector3Array = _verts(a.mesh, Transform3D.IDENTITY)
		var vb: PackedVector3Array = _verts(b.mesh, Transform3D.IDENTITY)
		assert_true(va == vb, id + ": same mesh on a second build")


func test_default_paint_changes_nothing() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in _ids():
		var a: ModelResult = RideModels.build(id, {}, style)
		var b: ModelResult = RideModels.build(id, {"no_paint": true}, style)
		if a == null or b == null:
			continue
		assert_eq(a.triangles, b.triangles, id + ": triangles with and without paint")
		var ca: PackedColorArray = a.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var cb: PackedColorArray = b.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		assert_eq(ca.size(), cb.size(), id + ": colors")
		var diff: int = 0
		for i: int in mini(ca.size(), cb.size()):
			if absf(ca[i].r - cb[i].r) > 0.0001 or absf(ca[i].g - cb[i].g) > 0.0001 or absf(ca[i].b - cb[i].b) > 0.0001 or MeshKit.finish_of(ca[i].a) != MeshKit.finish_of(cb[i].a):
				diff += 1
		assert_eq(diff, 0, id + ": painted vertices differ in color or finish")
		a.gather_paint()
		assert_true(a.painted(), id + ": has something the player can paint")


## Names the meshes (-1 is the fixed one) that have a triangle within 0.5 m of p. For failure messages.
static func near_parts(res: ModelResult, xfs: Array[Transform3D], p: Vector3) -> String:
	var out: PackedStringArray = PackedStringArray()
	for i: int in range(-1, res.parts.size()):
		var m: ArrayMesh = res.mesh if i < 0 else res.parts[i].get("mesh") as ArrayMesh
		var w: PackedVector3Array = _verts(m, Transform3D.IDENTITY if i < 0 else xfs[i])
		for k: int in int(w.size() / 3.0):
			if ((w[k * 3] + w[k * 3 + 1] + w[k * 3 + 2]) / 3.0).distance_to(p) < 0.5:
				out.append(str(i))
				break
	return ",".join(out)
