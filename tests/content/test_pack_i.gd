# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Pack I (docs/design/RIDES_80.md part 1b, T19 to T23): wishing_well,
## canyon_swing, firebird, clockwork_titan, meteor_strike. Every definition
## loads and matches the table, every model builds twice the same, stays
## inside its footprint below 4 m in every sampled pose of its movement, keeps
## its clearance, its seats above the ground and out of solid parts, and its
## triangles and parts inside the budget.

const RV: GDScript = preload("res://src/render/ride_view.gd")
const IDS: Array[String] = ["wishing_well", "canyon_swing", "firebird", "clockwork_titan", "meteor_strike"]
const TILE_M: float = 4.0
const MARGIN_M: float = 1.2
const MIN_TRIS: int = 7000
const MAX_TRIS: int = 18000
const MAX_PARTS: int = 16
const MAX_LIGHTS: int = 4
## Rows of the table: footprint, seats, height, excitement, intensity, build cost, run cost, tier.
const TABLE: Dictionary = {
	"wishing_well": [6, 6, 20, 42, 760, 693, 4150000, 31000, 3],
	"canyon_swing": [9, 5, 24, 46, 773, 699, 3450000, 26000, 4],
	"firebird": [7, 7, 32, 30, 787, 704, 3600000, 27000, 4],
	"clockwork_titan": [7, 7, 32, 34, 800, 709, 3750000, 28000, 4],
	"meteor_strike": [8, 8, 36, 36, 813, 714, 3900000, 29500, 4],
}


func _read(id: String) -> Dictionary:
	var path: String = "res://data/rides/%s.json" % id
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(path + ": bad json")
		return {}
	return json.data


func _build(id: String) -> ModelResult:
	return RideModels.build(id, {}, ModelStyle.new())


func test_definitions() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	for id: String in IDS:
		assert_true(lib.rides.has(id), id + ": DefLoader does not know it")
		var d: Dictionary = _read(id)
		var row: Array = TABLE[id]
		assert_eq((d.get("footprint", []) as Array).size(), 2, id + ": footprint")
		assert_eq(int((d["footprint"] as Array)[0]), int(row[0]), id + ": width")
		assert_eq(int((d["footprint"] as Array)[1]), int(row[1]), id + ": depth")
		assert_eq(int(d.get("seats", -1)), int(row[2]), id + ": seats")
		assert_eq(int(d.get("excitement", -1)), int(row[4]), id + ": excitement")
		assert_eq(int(d.get("intensity", -1)), int(row[5]), id + ": intensity")
		assert_eq(int(d.get("build_cost", -1)), int(row[6]), id + ": build cost")
		assert_eq(int(d.get("run_cost", -1)), int(row[7]), id + ": run cost")
		assert_eq(int(d.get("research_tier", -1)), int(row[8]), id + ": tier")
		assert_eq(str(d.get("category")), "thrill", id + ": category")
		assert_eq(str(d.get("kind")), "flat", id + ": kind")
		assert_eq(str(d.get("model")), id, id + ": model")
		assert_eq(int(d.get("phase", -1)), 4, id + ": phase")
		var blurb: String = str(d.get("blurb", ""))
		assert_true(blurb.length() >= 57 and blurb.length() <= 72, "%s: blurb has %d characters" % [id, blurb.length()])
		assert_eq((d.get("paint_slots", []) as Array).size(), 4, id + ": paint slots")
		assert_false(blurb.contains("\u2014") or blurb.contains("--"), id + ": blurb punctuation")


func test_models_build_inside_budget() -> void:
	for id: String in IDS:
		var r: ModelResult = _build(id)
		assert_not_null(r, id + ": builds")
		if r == null:
			continue
		var d: Dictionary = _read(id)
		assert_eq(r.seats.size(), int(d.get("seats", -1)), id + ": seats in the model")
		assert_true(r.triangles >= MIN_TRIS and r.triangles <= MAX_TRIS, "%s: %d triangles" % [id, r.triangles])
		assert_true(r.parts.size() <= MAX_PARTS, "%s: %d parts" % [id, r.parts.size()])
		var raw: ModelResult = (load("res://src/models/rides/pack_i.gd") as GDScript).get("BUILDERS")[id].build({}, ModelStyle.new())
		assert_true(raw.lights.size() <= MAX_LIGHTS, id + ": lights")
		assert_true(r.parts.size() >= 3, id + ": too few moving parts")
		var base: Array = r.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = base[Mesh.ARRAY_COLOR]
		var glow: bool = false
		var metal: bool = false
		for c: Color in cols:
			if is_equal_approx(c.a, ModelStyle.FINISH_GLOW) or is_equal_approx(c.a, ModelStyle.FINISH_GLOW - 0.02) or is_equal_approx(c.a, ModelStyle.FINISH_GLOW - 0.04):
				glow = true
			elif absf(c.a - ModelStyle.FINISH_METAL) < 0.1:
				metal = true
		assert_true(glow, id + ": no glow faces")
		for p: Vector3 in verts:
			if not p.is_finite():
				fail(id + ": a vertex is not finite")
				break
		var half_x: float = float(int(TABLE[id][0])) * TILE_M * 0.5 + MARGIN_M
		var half_z: float = float(int(TABLE[id][1])) * TILE_M * 0.5 + MARGIN_M
		var worst: float = 0.0
		for p2: Vector3 in verts:
			if p2.y >= 4.0:
				continue
			worst = maxf(worst, maxf(absf(p2.x) - half_x, absf(p2.z) - half_z))
		assert_true(worst <= 0.0, "%s: the fixed mesh is %.2f m outside its footprint below 4 m" % [id, worst])
		assert_true(metal or glow, id + ": finishes")
		for s: Dictionary in r.seats:
			var part: int = int(s["part"])
			assert_true(part >= -1 and part < r.parts.size(), id + ": seat part")
			assert_true((s["xf"] as Transform3D).origin.is_finite(), id + ": seat position")
		# A second build gives the same model.
		var r2: ModelResult = _build(id)
		assert_eq(r2.triangles, r.triangles, id + ": second build triangles")
		assert_eq(r2.parts.size(), r.parts.size(), id + ": second build parts")
		var v2: PackedVector3Array = r2.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		assert_eq(v2.size(), verts.size(), id + ": second build vertices")
		if v2.size() == verts.size() and verts.size() > 0:
			assert_true(v2[verts.size() / 2].is_equal_approx(verts[verts.size() / 2]), id + ": second build differs")
		# Parts have their parents first.
		for i: int in r.parts.size():
			assert_true(int(r.parts[i]["parent"]) < i, id + ": parent order")


func test_paint_slots() -> void:
	for id: String in IDS:
		var r: ModelResult = _build(id)
		if r == null:
			continue
		r.gather_paint()
		assert_true(r.painted(), id + ": nothing can be painted")
		var n: int = 0
		for k: int in 4:
			if r.paint_lum[k] > 0.0:
				n += 1
		assert_true(n >= 2, "%s: only %d paint slots are used" % [id, n])


func test_movement_stays_clear() -> void:
	for id: String in IDS:
		var r: ModelResult = _build(id)
		if r == null:
			continue
		var d: Dictionary = _read(id)
		var half_x: float = float(int(TABLE[id][0])) * TILE_M * 0.5 + MARGIN_M
		var half_z: float = float(int(TABLE[id][1])) * TILE_M * 0.5 + MARGIN_M
		var clearance: float = float(d.get("clearance", 0))
		var part_verts: Array[PackedVector3Array] = []
		for p: Dictionary in r.parts:
			var arrays: Array = (p["mesh"] as ArrayMesh).surface_get_arrays(0)
			part_verts.append(arrays[Mesh.ARRAY_VERTEX])
		var base_verts: PackedVector3Array = r.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var highest: float = 0.0
		for v: Vector3 in base_verts:
			highest = maxf(highest, v.y)
		var out_worst: float = 0.0
		var low_seat: float = 100.0
		var moving_high: float = 0.0
		for k: int in 240:
			var frames: Array[Transform3D] = _pose(r, float(k) * 0.173, float(k % 40) / 39.0)
			for i: int in r.parts.size():
				var xf: Transform3D = frames[i]
				for v2: Vector3 in part_verts[i]:
					var w: Vector3 = xf * v2
					moving_high = maxf(moving_high, w.y)
					if w.y < 4.0:
						out_worst = maxf(out_worst, maxf(absf(w.x) - half_x, absf(w.z) - half_z))
			for s: Dictionary in r.seats:
				var part: int = int(s["part"])
				var sx: Transform3D = (frames[part] if part >= 0 else Transform3D.IDENTITY) * (s["xf"] as Transform3D)
				low_seat = minf(low_seat, sx.origin.y)
		assert_true(out_worst <= 0.0, "%s: a moving part is %.2f m outside the footprint below 4 m" % [id, out_worst])
		assert_true(low_seat > 0.45, "%s: a seat gets down to %.2f m" % [id, low_seat])
		assert_true(moving_high <= clearance + 0.01, "%s: moving parts reach %.1f m, clearance is %d" % [id, moving_high, int(clearance)])
		assert_true(maxf(moving_high, highest) <= float(TABLE[id][3]) + 1.0, "%s: the ride is %.1f m high, the table says %d" % [id, maxf(moving_high, highest), int(TABLE[id][3])])


## Riders sit clear of every solid in several poses: a point on the rider that
## has an odd number of faces above it is inside a closed solid.
func test_seats_are_clear_of_solids() -> void:
	for id: String in IDS:
		var r: ModelResult = _build(id)
		if r == null:
			continue
		var bad: int = 0
		var first: String = ""
		for k: int in 8:
			var frames: Array[Transform3D] = _pose(r, 1.7 + float(k) * 3.13, float(k) / 7.0)
			var tris: PackedVector3Array = _world_tris(r, frames)
			for si: int in r.seats.size():
				var s: Dictionary = r.seats[si]
				var part: int = int(s["part"])
				var sx: Transform3D = (frames[part] if part >= 0 else Transform3D.IDENTITY) * (s["xf"] as Transform3D)
				for q: Vector3 in [Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.7, 0.05), Vector3(0.0, 1.0, 0.05)]:
					var w: Vector3 = sx * q
					if _inside(w, tris):
						bad += 1
						if first.is_empty():
							first = "seat %d pose %d at %s" % [si, k, str(w)]
		assert_eq(bad, 0, "%s: a rider is inside a solid (%s)" % [id, first])


# ---------------------------------------------------------------- helpers

## The frame of every part for a time t (seconds) and a share 0 to 1 of the
## one-off movements (tilt, lift, drop, launch). The moves follow
## src/render/ride_view.gd.
func _pose(r: ModelResult, t: float, share: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in r.parts.size():
		var p: Dictionary = r.parts[i]
		var axis: Vector3 = (p["axis"] as Vector3).normalized()
		var amount: float = float(p["amount"])
		var speed: float = float(p["speed"])
		var phase: float = float(p["phase"])
		var anim: Transform3D = Transform3D.IDENTITY
		match str(p["anim"]):
			"spin":
				anim.basis = Basis(axis, speed * t)
			"swing":
				anim.basis = Basis(axis, amount * sin(TAU * (speed * t + phase)))
			"bob", "slide":
				anim.origin = axis * amount * sin(TAU * (speed * t + phase))
			"lift", "drop", "launch":
				anim.origin = axis * amount * share
			"tilt":
				anim.basis = Basis(axis, amount * share)
			"loop":
				anim.basis = Basis(axis, TAU * share)
			"release":
				anim.basis = Basis(axis, amount * RV.release_share(share, speed))
			"burst":
				anim.basis = Basis.from_scale(Vector3.ONE * maxf(0.001, amount * RV.burst_size(RV.release_share(share, speed))))
		var local: Transform3D = (p["pivot"] as Transform3D) * anim
		var parent: int = int(p["parent"])
		out.append(local if parent < 0 else out[parent] * local)
	return out


func _world_tris(r: ModelResult, frames: Array[Transform3D]) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	out.append_array(r.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	for i: int in r.parts.size():
		var verts: PackedVector3Array = (r.parts[i]["mesh"] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			out.append(frames[i] * v)
	return out


func _inside(pt: Vector3, tris: PackedVector3Array) -> bool:
	var p: Vector3 = pt + Vector3(0.00137, 0.0, 0.00219)
	var hits: int = 0
	var i: int = 0
	var n: int = tris.size()
	while i + 2 < n:
		var a: Vector3 = tris[i]
		var b: Vector3 = tris[i + 1]
		var c: Vector3 = tris[i + 2]
		i += 3
		if (p.x < a.x and p.x < b.x and p.x < c.x) or (p.x > a.x and p.x > b.x and p.x > c.x):
			continue
		if (p.z < a.z and p.z < b.z and p.z < c.z) or (p.z > a.z and p.z > b.z and p.z > c.z):
			continue
		if a.y < p.y and b.y < p.y and c.y < p.y:
			continue
		var den: float = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(den) < 1e-9:
			continue
		var l1: float = ((b.z - c.z) * (p.x - c.x) + (c.x - b.x) * (p.z - c.z)) / den
		var l2: float = ((c.z - a.z) * (p.x - c.x) + (a.x - c.x) * (p.z - c.z)) / den
		var l3: float = 1.0 - l1 - l2
		if l1 < 0.0 or l2 < 0.0 or l3 < 0.0:
			continue
		if l1 * a.y + l2 * b.y + l3 * c.y > p.y:
			hits += 1
	return hits % 2 == 1


## The canyon raft never touches the rope bridge: the closest approach over a whole
## run, sampled many times, stays above half a metre.
func test_canyon_raft_clears_the_bridge() -> void:
	var r: ModelResult = _build("canyon_swing")
	if r == null:
		return
	var raft: PackedVector3Array = (r.parts[1]["mesh"] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bridge: PackedVector3Array = (r.parts[2]["mesh"] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var best: float = 100.0
	for k: int in 240:
		var frames: Array[Transform3D] = _pose(r, float(k) * 0.173, float(k % 40) / 39.0)
		var bx: Transform3D = frames[2]
		var bpts: PackedVector3Array = PackedVector3Array()
		for i: int in range(0, bridge.size(), 5):
			bpts.append(bx * bridge[i])
		for j: int in range(0, raft.size(), 7):
			var w: Vector3 = frames[1] * raft[j]
			if w.y > 14.0 or w.y < 2.0:
				continue
			for q: Vector3 in bpts:
				best = minf(best, w.distance_to(q))
	assert_true(best > 0.5, "the raft comes within %.2f m of the bridge" % best)
