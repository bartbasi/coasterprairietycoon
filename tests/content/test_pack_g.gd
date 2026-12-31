# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride pack G (thunder_claw, sky_hook, red_planet, mantis_strike,
## lava_launcher, viper_pit): the definitions load, the models build the same
## twice, stay in budget and in their footprint below 4 m, stay under their
## clearance through a whole run, and keep every rider clear of the meshes.

const PACK: GDScript = preload("res://src/models/rides/pack_g.gd")
const RV: GDScript = preload("res://src/render/ride_view.gd")
const IDS: Array[String] = ["thunder_claw", "sky_hook", "red_planet", "mantis_strike", "lava_launcher", "viper_pit"]
const TILE_M: float = 4.0
const RUN_S: float = 90.0
const SAMPLES: int = 24
const MIN_TRIS: int = 5000
const MAX_TRIS: int = 16000
const MAX_PARTS: int = 14

var _style: ModelStyle


func before_each() -> void:
	_style = ModelStyle.new()


func _read(id: String) -> Dictionary:
	var json: JSON = JSON.new()
	var path: String = "res://data/rides/%s.json" % id
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(path + ": bad json")
		return {}
	return json.data


func test_definitions_load() -> void:
	for id: String in IDS:
		var d: Dictionary = _read(id)
		assert_eq(str(d.get("id", "")), id, id + ": id")
		assert_eq(str(d.get("model", "")), id, id + ": model")
		assert_eq(str(d.get("kind", "")), "flat", id + ": kind")
		assert_eq(int(d.get("phase", 0)), 4, id + ": phase")
		var blurb: String = str(d.get("blurb", ""))
		assert_true(blurb.length() >= 57 and blurb.length() <= 72, "%s: blurb is %d characters" % [id, blurb.length()])
		assert_eq((d.get("paint_slots", []) as Array).size(), 4, id + ": paint slots")
		assert_true(float(d.get("intensity", 0)) >= 600.0, id + ": intensity")
		assert_false(blurb.contains("\u2014"), id + ": no em dash")
	var lib: DefLibrary = DefLoader.new().load_all()
	for id2: String in IDS:
		assert_true(lib.rides.has(id2), id2 + ": loaded by DefLoader")


func test_models_build_in_budget() -> void:
	for id: String in IDS:
		var d: Dictionary = _read(id)
		var r: ModelResult = PACK.build(id, {}, _style)
		assert_not_null(r, id)
		if r == null:
			continue
		r.gather_paint()
		assert_true(r.triangles >= MIN_TRIS and r.triangles <= MAX_TRIS, "%s: %d triangles" % [id, r.triangles])
		assert_true(r.parts.size() <= MAX_PARTS, "%s: %d parts" % [id, r.parts.size()])
		assert_eq(r.seats.size(), int(d.get("seats", -1)), id + ": seat count")
		assert_true(r.lights.size() <= 4, id + ": lights")
		assert_true(r.painted(), id + ": has paint slots")
		assert_true(r.mesh.get_aabb().size.is_finite(), id + ": finite mesh")
		for s: Dictionary in r.seats:
			assert_true((s["xf"] as Transform3D).origin.is_finite(), id + ": seat finite")
			assert_true(int(s["part"]) < r.parts.size(), id + ": seat part")
		for part: Dictionary in r.parts:
			assert_true((part["mesh"] as ArrayMesh).get_aabb().size.is_finite(), id + ": part finite")
			assert_true(int(part["parent"]) < r.parts.find(part) or int(part["parent"]) == -1, id + ": parent first")


func test_same_result_twice() -> void:
	for id: String in IDS:
		var a: ModelResult = PACK.build(id, {}, _style)
		var b: ModelResult = PACK.build(id, {}, _style)
		assert_eq(a.triangles, b.triangles, id + ": triangles")
		assert_eq(a.mesh.get_aabb(), b.mesh.get_aabb(), id + ": aabb")
		assert_eq(_hash(a), _hash(b), id + ": vertices")


func _hash(r: ModelResult) -> float:
	var sum: float = 0.0
	var meshes: Array[ArrayMesh] = [r.mesh]
	for part: Dictionary in r.parts:
		meshes.append(part["mesh"] as ArrayMesh)
	for m: ArrayMesh in meshes:
		var verts: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i: int in range(0, verts.size(), 7):
			sum += verts[i].x * 0.37 + verts[i].y * 0.71 + verts[i].z * 0.13
	return sum


## The local transform a part's animator gives at s seconds into a run of
## RUN_S, as src/render/ride_view.gd does it (spin angle by integration is
## replaced by speed times time).
func _anim(part: Dictionary, s: float) -> Transform3D:
	var axis: Vector3 = (part["axis"] as Vector3).normalized()
	var speed: float = float(part["speed"])
	var amount: float = float(part["amount"])
	var phase: float = float(part["phase"])
	var p: float = clampf(s / RUN_S, 0.0, 1.0)
	var e: float = clampf(minf(p / 0.15, (1.0 - p) / 0.15), 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	var t: float = s
	match str(part["anim"]):
		"spin":
			return Transform3D(Basis(axis, fposmod(speed * s * e, TAU)), Vector3.ZERO)
		"swing":
			return Transform3D(Basis(axis, amount * sin(TAU * (speed * t + phase)) * e), Vector3.ZERO)
		"bob", "slide":
			return Transform3D(Basis.IDENTITY, axis * amount * sin(TAU * (speed * t + phase)) * e)
		"lift":
			return Transform3D(Basis.IDENTITY, axis * amount * e)
		"drop":
			return Transform3D(Basis.IDENTITY, axis * amount * RV.drop_height(s, RUN_S, amount))
		"launch":
			return Transform3D(Basis.IDENTITY, axis * amount * RV.launch_height(s, RUN_S, amount))
		"tilt":
			return Transform3D(Basis(axis, amount * RV.tilt_share(p, speed, phase)), Vector3.ZERO)
		"loop":
			return Transform3D(Basis(axis, RV.loop_angle(s, RUN_S, speed, amount)), Vector3.ZERO)
		"release":
			return Transform3D(Basis(axis, amount * RV.release_share(p, speed)), Vector3.ZERO)
	return Transform3D.IDENTITY


func _frames(r: ModelResult, s: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for part: Dictionary in r.parts:
		var local: Transform3D = (part["pivot"] as Transform3D) * _anim(part, s)
		var parent: int = int(part["parent"])
		out.append(local if parent < 0 else out[parent] * local)
	return out


func _verts(m: ArrayMesh) -> PackedVector3Array:
	return m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func test_footprint_and_clearance_through_a_run() -> void:
	for id: String in IDS:
		var d: Dictionary = _read(id)
		var r: ModelResult = PACK.build(id, {}, _style)
		var fp: Array = d["footprint"]
		var hx: float = float(fp[0]) * TILE_M * 0.5 + 0.3
		var hz: float = float(fp[1]) * TILE_M * 0.5 + 0.3
		var clearance: float = float(d["clearance"])
		var top: float = r.mesh.get_aabb().end.y
		var worst_out: float = 0.0
		var lowest: float = 0.0
		for v: Vector3 in _verts(r.mesh):
			if v.y < 4.0 and (absf(v.x) > hx or absf(v.z) > hz):
				worst_out = maxf(worst_out, maxf(absf(v.x) - hx, absf(v.z) - hz))
		for i: int in SAMPLES + 1:
			var s: float = RUN_S * float(i) / float(SAMPLES)
			var frames: Array[Transform3D] = _frames(r, s)
			for k: int in r.parts.size():
				var verts: PackedVector3Array = _verts(r.parts[k]["mesh"] as ArrayMesh)
				for j: int in range(0, verts.size(), 3):
					var w: Vector3 = frames[k] * verts[j]
					top = maxf(top, w.y)
					lowest = minf(lowest, w.y)
					if w.y < 4.0 and (absf(w.x) > hx or absf(w.z) > hz):
						worst_out = maxf(worst_out, maxf(absf(w.x) - hx, absf(w.z) - hz))
		assert_true(worst_out <= 0.0, "%s: %.2f m outside the footprint below 4 m" % [id, worst_out])
		assert_true(top <= clearance + 0.05, "%s: highest point %.2f over clearance %.0f" % [id, top, clearance])
		assert_true(lowest >= -0.1, "%s: part below the ground (%.2f)" % [id, lowest])


## Counts how many times a ray from p along d crosses the triangles of a mesh.
func _crossings(tris: PackedVector3Array, p: Vector3, d: Vector3) -> int:
	var n: int = 0
	for i: int in range(0, tris.size() - 2, 3):
		var a: Vector3 = tris[i]
		var e1: Vector3 = tris[i + 1] - a
		var e2: Vector3 = tris[i + 2] - a
		var h: Vector3 = d.cross(e2)
		var det: float = e1.dot(h)
		if absf(det) < 1e-9:
			continue
		var f: float = 1.0 / det
		var sv: Vector3 = p - a
		var u: float = f * sv.dot(h)
		if u < 0.0 or u > 1.0:
			continue
		var q: Vector3 = sv.cross(e1)
		var v: float = f * d.dot(q)
		if v < 0.0 or u + v > 1.0:
			continue
		if f * e2.dot(q) > 1e-6:
			n += 1
	return n


func _tris(m: ArrayMesh) -> PackedVector3Array:
	var arrays: Array = m.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	if idx == null or (idx as PackedInt32Array).is_empty():
		return verts
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in idx as PackedInt32Array:
		out.append(verts[i])
	return out


## A rider's chest (a little above the seat origin) must not lie inside any
## closed mesh of the ride, at any of a few moments of the run.
func test_riders_clear_of_meshes() -> void:
	var dirs: Array[Vector3] = [Vector3(0.31, 0.87, 0.38).normalized(), Vector3(-0.6, 0.2, 0.77).normalized(), Vector3(0.2, -0.9, -0.4).normalized()]
	for id: String in IDS:
		var r: ModelResult = PACK.build(id, {}, _style)
		var static_tris: PackedVector3Array = _tris(r.mesh)
		var part_tris: Array[PackedVector3Array] = []
		for part: Dictionary in r.parts:
			part_tris.append(_tris(part["mesh"] as ArrayMesh))
		var bad: int = 0
		for s: float in [0.0, 22.0, 45.0, 67.0]:
			var frames: Array[Transform3D] = _frames(r, s)
			var step: int = maxi(1, r.seats.size() / 8)
			for si: int in range(0, r.seats.size(), step):
				var seat: Dictionary = r.seats[si]
				var pk: int = int(seat["part"])
				var world: Transform3D = frames[pk] * (seat["xf"] as Transform3D) if pk >= 0 else (seat["xf"] as Transform3D)
				var p: Vector3 = world * Vector3(0.0, 0.5, 0.0)
				if p.y < 0.2:
					bad += 1
					continue
				var odd: int = 0
				for dir: Vector3 in dirs:
					var count: int = _crossings(static_tris, p, dir)
					for k: int in r.parts.size():
						var inv: Transform3D = frames[k].affine_inverse()
						count += _crossings(part_tris[k], inv * p, (inv.basis * dir).normalized())
					if count % 2 == 1:
						odd += 1
				if odd == dirs.size():
					bad += 1
		assert_eq(bad, 0, "%s: %d rider samples inside a mesh or under the ground" % [id, bad])
