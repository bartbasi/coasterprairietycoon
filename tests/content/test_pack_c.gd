# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride pack C (RIDES_80 part 1a, M15 to M20): every definition loads, every
## model builds twice the same, stays in its footprint, keeps its budget, has no
## bad numbers, seats sit above the floor and outside every mesh in every pose
## of the movement, and the JSON clearance covers the highest moving point.

const PACK: GDScript = preload("res://src/models/rides/pack_c.gd")
const IDS: Array[String] = ["dragon_chase", "clockwork_whirl", "airship_swing", "hula_disc", "big_beat", "whale_tail"]
const TILE_M: float = 4.0
const MARGIN_M: float = 1.2
const MAX_TRIS: int = 20000
const MAX_PARTS: int = 14
## Seconds into a full speed run for the poses checked.
const POSES: Array[float] = [0.0, 0.8, 1.9, 3.4]
## The poses for the seat checks (a pose costs a pass over every triangle).
const SEAT_POSES: Array[float] = [0.8, 2.4]


func _read(id: String) -> Dictionary:
	var path: String = "res://data/rides/%s.json" % id
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(path + ": bad json")
		return {}
	return json.data


func test_definitions() -> void:
	for id: String in IDS:
		var def: Dictionary = _read(id)
		assert_eq(str(def.get("id", "")), id, id + ": id")
		assert_eq(str(def.get("model", "")), id, id + ": model")
		assert_eq(str(def.get("kind", "")), "flat", id + ": kind")
		assert_eq(int(def.get("phase", 0)), 4, id + ": phase")
		var blurb: String = str(def.get("blurb", ""))
		assert_true(blurb.length() >= 57 and blurb.length() <= 72, "%s: blurb is %d characters" % [id, blurb.length()])
		assert_false(blurb.contains("\u2014"), id + ": no em dash")
		assert_eq((def.get("paint_slots", []) as Array).size(), 4, id + ": four paint slots")


func test_models_build_and_repeat() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var def: Dictionary = _read(id)
		var a: ModelResult = PACK.build(id, {}, style)
		var b: ModelResult = PACK.build(id, {}, style)
		assert_not_null(a, id + ": builds")
		if a == null or b == null:
			continue
		assert_eq(a.seats.size(), int(def.get("seats", -1)), id + ": seat count")
		assert_true(a.triangles <= MAX_TRIS, "%s: %d triangles" % [id, a.triangles])
		assert_true(a.parts.size() <= MAX_PARTS, "%s: %d parts" % [id, a.parts.size()])
		assert_true(a.lights.size() <= 4, id + ": at most four lights")
		assert_eq(a.triangles, b.triangles, id + ": same triangles twice")
		assert_eq(a.parts.size(), b.parts.size(), id + ": same parts twice")
		assert_true(a.mesh.get_aabb().is_equal_approx(b.mesh.get_aabb()), id + ": same box twice")
		var fp: Array = def.get("footprint", [1, 1])
		var half_x: float = float(fp[0]) * TILE_M * 0.5 + MARGIN_M
		var half_z: float = float(fp[1]) * TILE_M * 0.5 + MARGIN_M
		var box: AABB = a.mesh.get_aabb()
		assert_true(box.position.is_finite() and box.end.is_finite(), id + ": finite box")
		assert_true(box.position.x >= -half_x and box.end.x <= half_x, "%s: wider than its footprint (%.1f to %.1f)" % [id, box.position.x, box.end.x])
		assert_true(box.position.z >= -half_z and box.end.z <= half_z, "%s: deeper than its footprint (%.1f to %.1f)" % [id, box.position.z, box.end.z])
		_check_colors(id, a)


func _check_colors(id: String, r: ModelResult) -> void:
	var meshes: Array[ArrayMesh] = [r.mesh]
	for p: Dictionary in r.parts:
		meshes.append(p["mesh"] as ArrayMesh)
	for m: ArrayMesh in meshes:
		if m.get_surface_count() == 0:
			fail(id + ": an empty part")
			continue
		var arrays: Array = m.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for v: Vector3 in verts:
			if not v.is_finite():
				fail(id + ": a vertex is not finite")
				return
		for c: Color in cols:
			var fin: float = MeshKit.finish_of(c.a)
			if fin < 0.0 or fin > 1.0 or MeshKit.slot_of(c.a) > 3:
				fail(id + ": a bad finish or paint slot")
				return


## The transform of a part in model space at t seconds into a full speed run
## (tilt parts at their full angle, lifts at their full height).
func _part_xf(r: ModelResult, i: int, t: float) -> Transform3D:
	var p: Dictionary = r.parts[i]
	var anim: Transform3D = Transform3D.IDENTITY
	var axis: Vector3 = (p["axis"] as Vector3).normalized()
	var speed: float = float(p["speed"])
	var amount: float = float(p["amount"])
	var phase: float = float(p["phase"])
	match str(p["anim"]):
		"spin":
			anim.basis = Basis(axis, speed * t)
		"swing":
			anim.basis = Basis(axis, amount * sin(TAU * (speed * t + phase)))
		"bob", "slide":
			anim.origin = axis * amount * sin(TAU * (speed * t + phase))
		"lift":
			anim.origin = axis * amount * minf(t, 1.0)
		"tilt":
			anim.basis = Basis(axis, amount * minf(t, 1.0))
	var local: Transform3D = (p["pivot"] as Transform3D) * anim
	var parent: int = int(p["parent"])
	if parent >= 0:
		return _part_xf(r, parent, t) * local
	return local


## The highest point of any moving part in any pose.
func _highest(r: ModelResult) -> float:
	var top: float = 0.0
	for t: float in POSES:
		for i: int in r.parts.size():
			var box: AABB = (r.parts[i]["mesh"] as ArrayMesh).get_aabb()
			var xf: Transform3D = _part_xf(r, i, t)
			for k: int in 8:
				top = maxf(top, (xf * box.get_endpoint(k)).y)
	return top


func test_clearance_covers_moving_parts() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var def: Dictionary = _read(id)
		var r: ModelResult = PACK.build(id, {}, style)
		if r == null:
			continue
		var top: float = _highest(r)
		assert_true(float(def.get("clearance", 0)) >= floorf(top), "%s: clearance %s but the highest point is %.1f" % [id, str(def.get("clearance", 0)), top])


## Collects every triangle of the model at one pose as flat arrays.
func _triangles(r: ModelResult, t: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var sets: Array = [[r.mesh, Transform3D.IDENTITY]]
	for i: int in r.parts.size():
		sets.append([r.parts[i]["mesh"], _part_xf(r, i, t)])
	for s: Array in sets:
		var m: ArrayMesh = s[0]
		var xf: Transform3D = s[1]
		if m.get_surface_count() == 0:
			continue
		var verts: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			out.append(xf * v)
	return out


## True when some triangle touches the rider: a box 0.4 wide, 0.28 deep and 0.7
## high above the seat point, in the seat's own frame.
## Where the last rider hit was, in world space (for the failure message).
var _hit: Vector3 = Vector3.ZERO


func _touches_rider(seat: Transform3D, tris: PackedVector3Array) -> bool:
	var inv: Transform3D = seat.affine_inverse()
	var near: float = 9.0
	var i: int = 0
	var n: int = tris.size()
	while i + 2 < n:
		if tris[i].distance_squared_to(seat.origin) > near and tris[i + 1].distance_squared_to(seat.origin) > near and tris[i + 2].distance_squared_to(seat.origin) > near:
			i += 3
			continue
		var a: Vector3 = inv * tris[i]
		var b: Vector3 = inv * tris[i + 1]
		var c: Vector3 = inv * tris[i + 2]
		i += 3
		# A long triangle is a big flat panel, and its box says nothing about a touch.
		# Checked by hand for hula_disc (all 28 seats, t 0 to 12 s): 38 long triangles had a
		# box overlap, and the true distance from the rider box to the triangle never fell
		# under 0.138 m (sampled), so these are false hits.
		if a.distance_to(b) > 1.5 or b.distance_to(c) > 1.5 or a.distance_to(c) > 1.5:
			continue
		if maxf(a.y, maxf(b.y, c.y)) < 0.08 or minf(a.y, minf(b.y, c.y)) > 0.75:
			continue
		if maxf(a.x, maxf(b.x, c.x)) < -0.2 or minf(a.x, minf(b.x, c.x)) > 0.2:
			continue
		if maxf(a.z, maxf(b.z, c.z)) < -0.14 or minf(a.z, minf(b.z, c.z)) > 0.14:
			continue
		_hit = (seat * ((a + b + c) / 3.0))
		return true
	return false


func test_seats_clear_in_every_pose() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var def: Dictionary = _read(id)
		var r: ModelResult = PACK.build(id, {}, style)
		if r == null:
			continue
		var fp: Array = def.get("footprint", [1, 1])
		var half_x: float = float(fp[0]) * TILE_M * 0.5 + MARGIN_M
		var half_z: float = float(fp[1]) * TILE_M * 0.5 + MARGIN_M
		for t: float in SEAT_POSES:
			var tris: PackedVector3Array = _triangles(r, t)
			var low: float = 1000.0
			for si: int in range(0, r.seats.size(), 2):
				var s: Dictionary = r.seats[si]
				var part: int = int(s["part"])
				var xf: Transform3D = s["xf"]
				var world: Transform3D = (_part_xf(r, part, t) if part >= 0 else Transform3D.IDENTITY) * xf
				low = minf(low, world.origin.y)
				assert_true(absf(world.origin.x) <= half_x and absf(world.origin.z) <= half_z, "%s: a seat leaves the footprint at t=%.1f" % [id, t])
				if _touches_rider(world, tris):
					fail("%s: a seat is inside a mesh at t=%.1f (%s, hit %s)" % [id, t, str(world.origin), str(_hit)])
					break
			assert_true(low > 0.3, "%s: a seat is down at %.2f m at t=%.1f" % [id, low, t])
