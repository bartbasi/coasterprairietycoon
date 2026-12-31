# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Night only: bulbs along every coaster's rails, with a pulse of light that
## runs along the track, and strings of bulbs that sag between path lamps
## standing near each other. Hidden by day, so the day frame pays nothing.
## Reads the park and never changes it.

const BULB_SHADER: Shader = preload("res://shaders/night_bulb.gdshader")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
## Meters between track bulbs, and the most bulbs one ride gets.
const TRACK_STEP: float = 1.8
const TRACK_MAX: int = 800
## Path lamps closer than this (meters) and farther than STRING_MIN get a
## string of lights between them; bulbs every STRING_STEP meters.
const STRING_MAX: float = 13.0
const STRING_MIN: float = 3.0
const STRING_STEP: float = 0.75
const STRING_SAG: float = 0.7
## Shows from this night amount on.
const SHOW_FROM: float = 0.15

var park: Park
var _mat: ShaderMaterial
var _bulb: ArrayMesh
## The near bulb and a plain diamond (8 triangles) for middle and far zoom,
## where a bulb is a few pixels.
var _bulbs: Array[ArrayMesh] = []
var _level: int = 0
## ride id -> [MultiMeshInstance3D, track version].
var _tracks: Dictionary[int, Array] = {}
var _strings: MultiMeshInstance3D
var _lamps: PackedVector3Array = PackedVector3Array()
var _night: float = 0.0
## True while a ride camera (perspective) looks: the round bulb.
var _riding: bool = false


func setup(shown: Park) -> void:
	park = shown
	for child: Node in get_children():
		child.queue_free()
	_tracks.clear()
	_lamps = PackedVector3Array()
	_strings = null
	_mat = ShaderMaterial.new()
	_mat.shader = BULB_SHADER
	ModelStyle.add_lamp_material(_mat)
	var kit: MeshKit = MeshKit.new()
	kit.sphere(Vector3.ZERO, 0.14, Color.WHITE, 6, 4)
	# Bigger at middle and far zoom, so a lit track reads as a line of
	# lights on a phone, not a few dust specks.
	var small: MeshKit = MeshKit.new()
	small.sphere(Vector3.ZERO, 0.3, Color.WHITE, 4, 2)
	# From a ride seat the near bulbs are an arm's length away: a smaller,
	# rounder bulb (see _pick_bulb()).
	var round: MeshKit = MeshKit.new()
	round.sphere(Vector3.ZERO, 0.075, Color.WHITE, 10, 6)
	_bulbs = [kit.build(false), small.build(false), round.build(false)]
	_bulb = _bulbs[mini(_level, 1)]
	_riding = false
	visible = false


## 0 near, 1 middle, 2 far out (ViewQuality): the bulb mesh for the zoom.
func set_level(level: int) -> void:
	if level == _level:
		return
	_level = level
	_pick_bulb()


## The bulb mesh for the zoom, or the round one while riding.
func _pick_bulb() -> void:
	if _bulbs.is_empty():
		return
	_bulb = _bulbs[2] if _riding else _bulbs[mini(_level, 1)]
	for c: Node in get_children():
		var mmi: MultiMeshInstance3D = c as MultiMeshInstance3D
		if mmi != null and mmi.multimesh != null and _bulbs.has(mmi.multimesh.mesh):
			mmi.multimesh.mesh = _bulb


## Per frame. Hidden by day; by night rebuilds a ride's bulbs only when its
## track changes.
func update_view(night: float, motion: float) -> void:
	_night = night
	visible = park != null and night >= SHOW_FROM
	if not visible:
		return
	_mat.set_shader_parameter("night", night)
	_mat.set_shader_parameter("motion", motion)
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var riding: bool = cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE
	if riding != _riding:
		_riding = riding
		_pick_bulb()
	var seen: Dictionary[int, bool] = {}
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		if ride == null or ride.track == null or ride.track.segments.is_empty():
			continue
		# A ride inside a show building (the story ride) has no bulbs on its
		# track: they would float in its scenes.
		if indoor(ride):
			continue
		seen[id] = true
		var entry: Array = _tracks.get(id, [])
		if entry.is_empty() or int(entry[1]) != ride.track.version:
			if not entry.is_empty():
				(entry[0] as Node).queue_free()
			_tracks[id] = [_track_bulbs(id, ride.track), ride.track.version]
	for id: int in _tracks.keys():
		if not seen.has(id):
			(_tracks[id][0] as Node).queue_free()
			_tracks.erase(id)


## True for a ride whose track runs inside a show building (the story
## ride). Its track gets no bulbs, track lights or light trails: they would
## float in its scenes and wash them out at night.
static func indoor(ride: Ride) -> bool:
	if ride == null or ride.track == null:
		return false
	var def: RideDef = ride.track.def if ride.track.def != null else ride.def
	return def != null and str(def.model_params.get("track_look", "")) == "show_tunnel"


## Where the bulbs of one track go: both rails, every TRACK_STEP meters.
## Pure. Returns [positions, distances along the track].
static func track_bulb_points(track: TrackRide) -> Array:
	var lap: float = track.length()
	@warning_ignore("integer_division")
	var count: int = mini(int(lap / TRACK_STEP), TRACK_MAX / 2)
	var side: float = TrackLooks.GAUGE * 0.5 + 0.14
	var pts: PackedVector3Array = PackedVector3Array()
	var ds: PackedFloat32Array = PackedFloat32Array()
	for i: int in count:
		var d: float = (float(i) + 0.5) * lap / float(count)
		var xf: Transform3D = track.frame_at_distance(d)
		for s: int in 2:
			pts.append(xf * Vector3(side if s == 0 else -side, TrackLooks.LIFT + 0.08, 0.0))
			ds.append(d)
	return [pts, ds]


## Bulbs on both rails of one track, in two colors that alternate.
func _track_bulbs(id: int, track: TrackRide) -> MultiMeshInstance3D:
	var bp: Array = track_bulb_points(track)
	var pts: PackedVector3Array = bp[0]
	var ds: PackedFloat32Array = bp[1]
	var candy: PackedColorArray = ModelStyle.new().color_list("candy")
	var a: Color = candy[(id * 3) % candy.size()]
	var b: Color = ModelStyle.lin("bulb_warm")
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _bulb
	mm.instance_count = pts.size()
	for k: int in pts.size():
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, pts[k]))
		mm.set_instance_color(k, a if (k / 2) % 2 == 0 else b)
		mm.set_instance_custom_data(k, Color(ds[k], 0.0, 0.0, 0.0))
	return _layer("Track_%d" % id, mm)


## Strings of lights between nearby path lamps. Each lamp joins its nearest
## neighbor and, if it has one in about the opposite direction, that one too.
func set_path_lamps(points: PackedVector3Array) -> void:
	if points == _lamps:
		return
	_lamps = points
	if _strings != null:
		_strings.queue_free()
		_strings = null
	var pairs: Dictionary[Vector2i, bool] = {}
	for i: int in points.size():
		var best: int = -1
		var best_d: float = STRING_MAX
		for j: int in points.size():
			if j == i:
				continue
			var d: float = points[i].distance_to(points[j])
			if d >= STRING_MIN and d < best_d:
				best_d = d
				best = j
		if best < 0:
			continue
		pairs[Vector2i(mini(i, best), maxi(i, best))] = true
		var dir: Vector3 = (points[best] - points[i]).normalized()
		var other: int = -1
		var other_d: float = STRING_MAX
		for j: int in points.size():
			if j == i or j == best:
				continue
			var to: Vector3 = points[j] - points[i]
			var d2: float = to.length()
			if d2 >= STRING_MIN and d2 < other_d and to.normalized().dot(dir) < -0.8:
				other_d = d2
				other = j
		if other >= 0:
			pairs[Vector2i(mini(i, other), maxi(i, other))] = true
	var xfs: Array[Transform3D] = []
	var cols: PackedColorArray = PackedColorArray()
	var along: PackedFloat32Array = PackedFloat32Array()
	var candy: PackedColorArray = ModelStyle.new().color_list("candy")
	var keys: Array[Vector2i] = pairs.keys()
	keys.sort()
	for key: Vector2i in keys:
		var p0: Vector3 = points[key.x] + Vector3(0.0, -0.35, 0.0)
		var p1: Vector3 = points[key.y] + Vector3(0.0, -0.35, 0.0)
		var n: int = maxi(int(p0.distance_to(p1) / STRING_STEP), 2)
		for k: int in range(1, n):
			var t: float = float(k) / float(n)
			var p: Vector3 = p0.lerp(p1, t) - Vector3(0.0, STRING_SAG * 4.0 * t * (1.0 - t), 0.0)
			xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.8, 0.8, 0.8)), p))
			cols.append(candy[(k + key.x) % candy.size()])
			along.append(float(k) * STRING_STEP + float(key.x))
	if xfs.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _bulb
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
		mm.set_instance_custom_data(i, Color(along[i], 1.0, 0.0, 0.0))
	_strings = _layer("Strings", mm)


func bulb_count() -> int:
	var n: int = 0
	for c: Node in get_children():
		if c is MultiMeshInstance3D and not c.is_queued_for_deletion():
			n += (c as MultiMeshInstance3D).multimesh.instance_count
	return n


func _layer(label: String, mm: MultiMesh) -> MultiMeshInstance3D:
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = label
	mmi.multimesh = mm
	mmi.material_override = _mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi
