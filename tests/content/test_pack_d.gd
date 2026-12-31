# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Pack D (docs/design/RIDES_80.md): grand_carousel, comet_swings,
## flower_power, rodeo_bulls, deep_dive, beetle_bowl. Each one has its data,
## builds twice to the same result, stays in its triangle and part budget,
## stays in its footprint below 4 m, has clearance for its highest moving
## point, keeps its seats above the ground and clear of anything that moves,
## and has no nan anywhere.

const PACK: GDScript = preload("res://src/models/rides/pack_d.gd")
const IDS: Array[String] = ["grand_carousel", "comet_swings", "flower_power", "rodeo_bulls", "deep_dive", "beetle_bowl"]
const TILE_M: float = 4.0
const MIN_TRIS: int = 5000
const MAX_TRIS: int = 13000
const MAX_PARTS: int = 14
const MAX_LIGHTS: int = 4
## Meters past the footprint that small things (an edge, a flag) may reach.
const SLACK: float = 1.0
const SAMPLES: int = 40
const KEYS: Array[String] = ["id", "name", "blurb", "category", "kind", "phase", "footprint", "clearance", "build_cost", "run_cost", "excitement", "intensity", "nausea", "seats", "cycle_s", "mode", "reliability", "wear", "research_tier", "model", "model_params", "paint_slots", "extras", "breakdowns"]


func _def(id: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string("res://data/rides/%s.json" % id)) != OK:
		return {}
	return json.data if typeof(json.data) == TYPE_DICTIONARY else {}


func _build(id: String) -> ModelResult:
	return PACK.call("build", id, {}, ModelStyle.new()) as ModelResult


func _verts(m: ArrayMesh) -> PackedVector3Array:
	if m == null or m.get_surface_count() == 0:
		return PackedVector3Array()
	var arrays: Array = m.surface_get_arrays(0)
	return arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array


## A part's transform at time t seconds with the ride at full strength.
func _part_xf(r: ModelResult, i: int, t: float, cache: Dictionary) -> Transform3D:
	if cache.has(i):
		return cache[i]
	var p: Dictionary = r.parts[i]
	var local: Transform3D = p["pivot"]
	var axis: Vector3 = (p["axis"] as Vector3).normalized() if (p["axis"] as Vector3).length() > 0.001 else Vector3.UP
	var amount: float = float(p["amount"])
	var speed: float = float(p["speed"])
	var phase: float = float(p["phase"])
	var anim: Transform3D = Transform3D.IDENTITY
	match str(p["anim"]):
		"spin":
			anim = Transform3D(Basis(axis, speed * t), Vector3.ZERO)
		"swing":
			anim = Transform3D(Basis(axis, amount * sin(TAU * (speed * t + phase))), Vector3.ZERO)
		"bob", "slide":
			anim = Transform3D(Basis.IDENTITY, axis * amount * sin(TAU * (speed * t + phase)))
		"lift":
			anim = Transform3D(Basis.IDENTITY, axis * amount * (0.5 - 0.5 * cos(TAU * 0.08 * t)))
		"tilt":
			anim = Transform3D(Basis(axis, amount * (0.5 - 0.5 * cos(TAU * 0.1 * t))), Vector3.ZERO)
	var xf: Transform3D = local * anim
	var parent: int = int(p["parent"])
	if parent >= 0:
		xf = _part_xf(r, parent, t, cache) * xf
	cache[i] = xf
	return xf


func _check(id: String) -> void:
	var def: Dictionary = _def(id)
	assert_false(def.is_empty(), id + ": data file missing or broken")
	if def.is_empty():
		return
	for k: String in KEYS:
		assert_true(def.has(k), "%s: key %s" % [id, k])
	assert_eq(str(def["id"]), id, id + ": id")
	assert_eq(str(def["model"]), id, id + ": model")
	assert_eq(str(def["category"]), "thrill", id + ": category")
	assert_eq(str(def["kind"]), "flat", id + ": kind")
	assert_eq(int(def["phase"]), 4, id + ": phase")
	var blurb: String = str(def["blurb"])
	assert_true(blurb.length() >= 57 and blurb.length() <= 72, "%s: blurb is %d characters" % [id, blurb.length()])
	assert_false(blurb.contains("\u2014") or blurb.contains("--"), id + ": blurb punctuation")
	assert_eq((def["paint_slots"] as Array).size(), 4, id + ": four paint slots")
	var r: ModelResult = _build(id)
	assert_not_null(r, id + ": builds")
	if r == null:
		return
	# Budget and shape.
	assert_true(r.triangles >= MIN_TRIS and r.triangles <= MAX_TRIS, "%s: %d triangles" % [id, r.triangles])
	assert_true(r.parts.size() <= MAX_PARTS, "%s: %d parts" % [id, r.parts.size()])
	assert_true(r.lights.size() <= MAX_LIGHTS, "%s: %d lights" % [id, r.lights.size()])
	assert_eq(r.seats.size(), int(def["seats"]), id + ": seat count")
	r.gather_paint()
	assert_true(r.painted(), id + ": has paint")
	# The same twice.
	var r2: ModelResult = _build(id)
	assert_eq(r2.triangles, r.triangles, id + ": same triangles twice")
	assert_eq(r2.parts.size(), r.parts.size(), id + ": same parts twice")
	assert_true(r2.mesh.get_aabb().is_equal_approx(r.mesh.get_aabb()), id + ": same box twice")
	# No nan, glow and metal present.
	var glow: bool = false
	var metal: bool = false
	var meshes: Array[ArrayMesh] = [r.mesh]
	for p: Dictionary in r.parts:
		meshes.append(p["mesh"] as ArrayMesh)
	for m: ArrayMesh in meshes:
		for v: Vector3 in _verts(m):
			if not v.is_finite():
				fail(id + ": a vertex is not a number")
				return
		if m.get_surface_count() > 0:
			var colors: PackedColorArray = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray
			for c: Color in colors:
				var fin: float = MeshKit.finish_of(c.a)
				if is_equal_approx(fin, ModelStyle.FINISH_GLOW):
					glow = true
				elif is_equal_approx(fin, ModelStyle.FINISH_METAL):
					metal = true
	assert_true(glow and metal, id + ": needs glow and metal")
	# Footprint, below 4 m and for the fixed mesh as a whole.
	var fp: Array = def["footprint"]
	var hx: float = float(fp[0]) * TILE_M * 0.5
	var hz: float = float(fp[1]) * TILE_M * 0.5
	var low_out: int = 0
	var worst: Vector3 = Vector3.ZERO
	for v2: Vector3 in _verts(r.mesh):
		if v2.y < 4.0 and (absf(v2.x) > hx + SLACK or absf(v2.z) > hz + SLACK):
			low_out += 1
			worst = v2
	assert_eq(low_out, 0, "%s: %d vertices of the fixed mesh below 4 m outside the footprint (for example %s)" % [id, low_out, str(worst)])
	# Run: parts at SAMPLES moments. Highest point, footprint, seats.
	var top: float = 0.0
	var part_out: int = 0
	var worst_p: Vector3 = Vector3.ZERO
	var min_seat_y: float = 1000.0
	var seat_hits: int = 0
	var hit_where: String = ""
	var part_verts: Array[PackedVector3Array] = []
	var fixed_pts: PackedVector3Array = PackedVector3Array()
	var fixed_all: PackedVector3Array = _verts(r.mesh)
	var fk: int = 0
	while fk < fixed_all.size():
		fixed_pts.append(fixed_all[fk])
		fk += 7
	for p2: Dictionary in r.parts:
		part_verts.append(_verts(p2["mesh"] as ArrayMesh))
	for s: int in SAMPLES:
		var t: float = 0.53 * float(s)
		var cache: Dictionary = {}
		var world: Array[Transform3D] = []
		for i: int in r.parts.size():
			world.append(_part_xf(r, i, t, cache))
		var pts: PackedVector3Array = PackedVector3Array()
		for i2: int in r.parts.size():
			var verts: PackedVector3Array = part_verts[i2]
			var k: int = 0
			while k < verts.size():
				var w: Vector3 = world[i2] * verts[k]
				top = maxf(top, w.y)
				if w.y < 4.0 and (absf(w.x) > hx + SLACK or absf(w.z) > hz + SLACK):
					part_out += 1
					worst_p = w
				if k % 7 == 0:
					pts.append(w)
				k += 5
		pts.append_array(fixed_pts)
		for si: int in r.seats.size():
			var seat: Dictionary = r.seats[si]
			var pi: int = int(seat["part"])
			var sxf: Transform3D = (world[pi] if pi >= 0 else Transform3D.IDENTITY) * (seat["xf"] as Transform3D)
			min_seat_y = minf(min_seat_y, sxf.origin.y)
			if s % 4 != 0 or si % 3 != 0:
				continue
			# A rider's column: a little above the seat, 0.2 around, 0.8 tall.
			for q: Vector3 in pts:
				var d: Vector3 = q - sxf.origin
				if d.y > 0.2 and d.y < 0.9 and Vector2(d.x, d.z).length() < 0.2:
					seat_hits += 1
					hit_where = "seat %d at t=%.1f near %s" % [si, t, str(q)]
					break
	assert_eq(part_out, 0, "%s: %d moving vertices below 4 m outside the footprint (for example %s)" % [id, part_out, str(worst_p)])
	top = maxf(top, r.mesh.get_aabb().end.y)
	assert_true(float(def["clearance"]) >= top - 0.01, "%s: clearance %s is below the highest point %.2f" % [id, str(def["clearance"]), top])
	assert_true(min_seat_y > 0.3, "%s: a seat dips to %.2f m" % [id, min_seat_y])
	assert_eq(seat_hits, 0, "%s: riders meet the ride (%s)" % [id, hit_where])


func test_grand_carousel() -> void:
	_check("grand_carousel")


func test_comet_swings() -> void:
	_check("comet_swings")


func test_flower_power() -> void:
	_check("flower_power")


func test_rodeo_bulls() -> void:
	_check("rodeo_bulls")


func test_deep_dive() -> void:
	_check("deep_dive")


func test_beetle_bowl() -> void:
	_check("beetle_bowl")


## The beetles stay out of the bowl's wall and clear of the garland at both
## ends of their climb.
func test_beetle_wall() -> void:
	var r: ModelResult = _build("beetle_bowl")
	assert_not_null(r, "beetle_bowl builds")
	if r == null:
		return
	var wall: GDScript = load("res://src/models/rides/new_beetle_bowl.gd")
	var rim_r: float = float(wall.get("RIM_R"))
	var rim_y: float = float(wall.get("RIM_Y"))
	var deepest: float = 1000.0
	var in_garland: int = 0
	for s: int in 24:
		var t: float = 0.42 * float(s)
		var cache: Dictionary = {}
		for i: int in range(1, 6):
			var xf: Transform3D = _part_xf(r, i, t, cache)
			for v: Vector3 in _verts(r.parts[i]["mesh"] as ArrayMesh):
				var w: Vector3 = xf * v
				var rr: float = Vector2(w.x, w.z).length()
				if rr < rim_r:
					deepest = minf(deepest, w.y - float(wall.call("wall_y", rr)))
				elif rr < rim_r + 0.9 and w.y > rim_y - 0.5 and w.y < rim_y + 0.9:
					in_garland += 1
	assert_true(deepest > -0.7, "a beetle reaches %.2f m into the bowl wall" % deepest)
	assert_true(in_garland < 600, "a beetle sits in the garland (%d vertices)" % in_garland)


## The submarine never touches the sand of the tank.
func test_deep_dive_floor() -> void:
	var r: ModelResult = _build("deep_dive")
	assert_not_null(r, "deep_dive builds")
	if r == null:
		return
	var script: GDScript = load("res://src/models/rides/new_deep_dive.gd")
	var floor_y: float = float(script.get("FLOOR_Y"))
	var low: float = 1000.0
	for s: int in 40:
		var t: float = 0.31 * float(s)
		var cache: Dictionary = {}
		for i: int in range(0, 4):
			var xf: Transform3D = _part_xf(r, i, t, cache)
			for v: Vector3 in _verts(r.parts[i]["mesh"] as ArrayMesh):
				var w: Vector3 = xf * v
				if i >= 1 and absf(w.z) < 5.5 and w.x < 9.0:
					low = minf(low, w.y)
	assert_true(low > floor_y + 0.1, "the submarine dips to %.2f m, the sand is at %.2f" % [low, floor_y])
