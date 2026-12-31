# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## What the bought extras of a coaster look like (FEATURES F27), drawn for
## each tracked ride by TrackExtras, which hooks this class in:
## - Track lights: small bulbs along both rails, one MultiMesh per ride, one
##   draw call. By day they are small pale lamps. By night a chase of light
##   runs behind each train, brightest at its tail and fading over LIGHT_TAIL_M.
##   With Reduce motion the bulbs burn steady instead.
## - The better ride camera: a short white flash by the photo piece as a
##   train passes it.
## It redraws when the ride's extras or its track change, which is what the
## "ride.extra" event stands for. Reads the simulation, never changes it. The
## bulbs and the flash depend on the trains' places alone, so the same park
## shows the same lights.

const RING_SHADER: Shader = preload("res://shaders/track_ring.gdshader")
const Palette = preload("res://src/models/trains/train_palette.gd")

## Distance between bulbs along a rail, in meters.
const BULB_STEP: float = 1.8
## How far outside each rail, and how far over the line, a bulb sits.
const BULB_SIDE: float = 0.84
const BULB_UP: float = 0.14
const BULB_SIZE: float = 0.16
## The chase: the light runs this far behind a train's tail and a little
## ahead of its nose, and fades over this length.
const LIGHT_TAIL_M: float = 26.0
const LIGHT_AHEAD_M: float = 4.0
## Bulb brightness by day, at night with no train near, and steady.
const DAY_LIT: float = 0.55
const NIGHT_BASE: float = 0.15
const STEADY_LIT: float = 0.8
## The flash: how long it lasts in game seconds, its size in meters.
const FLASH_S: float = 0.28
const FLASH_SIZE: float = 2.6
## How many trains the chase follows at most.
const TRAINS_MAX: int = 8

var style: ModelStyle
var _rides: Dictionary[int, _Ride] = {}
var _bulb_mesh: ArrayMesh
var _bulb_mat: ShaderMaterial
var _flash_mesh: QuadMesh
var _flash_mat: StandardMaterial3D
var _night: float = 0.0
var _motion: float = 1.0


class _Ride:
	var version: int = -1
	var extras: int = -1
	var bulbs: MultiMeshInstance3D
	## Distance along the ride's track of each bulb, for the chase.
	var at: PackedFloat32Array = PackedFloat32Array()
	var colors: PackedColorArray = PackedColorArray()
	var photo: Vector3 = Vector3.ZERO
	var photo_at: float = -1.0
	var flash: MeshInstance3D
	var flash_since: float = -1000.0
	var fronts: PackedFloat32Array = PackedFloat32Array()
	var node: Node3D
	var last_key: int = -1


func setup(s: ModelStyle) -> void:
	style = s


## Per ride and frame, from TrackExtras.update_ride.
func update_ride(id: int, ride: Ride, look: Dictionary, far: bool, now: float, fraction: float, node: Node3D) -> void:
	var track: TrackRide = ride.track
	if track == null:
		return
	var wants_lights: bool = ride.extras & RideStore.extra_bit("track_lights") != 0
	var wants_flash: bool = RideStore.photo_extra(ride) > 0
	var r: _Ride = _rides.get(id)
	if r == null:
		if not wants_lights and not wants_flash:
			return
		r = _Ride.new()
		_rides[id] = r
	r.node = node
	if r.version != track.version or r.extras != ride.extras:
		_rebuild(r, ride, look, node, wants_lights, wants_flash)
		r.version = track.version
		r.extras = ride.extras
	var total: float = track.length()
	var tail: float = track.train_length()
	var fronts: PackedFloat32Array = PackedFloat32Array()
	for t: int in mini(track.trains.size(), TRAINS_MAX):
		var train: TrackTrain = track.trains[t]
		var front: float = train.front
		if not train.frozen and train.phase != TrackTrain.Phase.STATION:
			front += train.speed * TrackRide.TICK * clampf(fraction, 0.0, 1.0)
		fronts.append(front)
	if r.bulbs != null:
		r.bulbs.visible = not far
		if not far:
			_light(r, fronts, tail, total)
	if r.flash != null:
		_flash(r, fronts, total, now, far)
	r.fronts = fronts


## Once per frame after every ride.
func end_frame(_now: float) -> void:
	_night = ModelStyle.night()
	_motion = ModelStyle.motion()
	if _bulb_mat != null:
		_bulb_mat.set_shader_parameter("night", _night)


## A ride is gone.
func drop(id: int) -> void:
	var r: _Ride = _rides.get(id)
	if r == null:
		return
	_free(r)
	_rides.erase(id)


## How brightly each bulb of a ride burns now, 0 to 1 (what the shader gets as
## the color's alpha). Empty without track lights. For tests: a headless
## MultiMesh does not give its colors back.
func lit(id: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var r: _Ride = _rides.get(id)
	if r != null:
		for c: Color in r.colors:
			out.append(c.a)
	return out


func _free(r: _Ride) -> void:
	if r.bulbs != null:
		r.bulbs.queue_free()
		r.bulbs = null
	if r.flash != null:
		r.flash.queue_free()
		r.flash = null
	r.at = PackedFloat32Array()
	r.colors = PackedColorArray()
	r.last_key = -1


func _rebuild(r: _Ride, ride: Ride, look: Dictionary, node: Node3D, lights: bool, flash: bool) -> void:
	_free(r)
	var track: TrackRide = ride.track
	var lift: float = float(look.get("lift", 0.42))
	var hang: bool = bool(look.get("hang", false))
	var xfs: Array[Transform3D] = []
	if lights:
		for i: int in track.segments.size():
			var seg: TrackSegment = track.segments[i]
			if seg.length <= 0.0 or seg.flags & TrackSegment.FLAG_STATION != 0:
				continue
			var start: float = track.segment_start(i)
			var n: int = maxi(1, roundi(seg.length / BULB_STEP))
			for k: int in n:
				var d: float = seg.length * (float(k) + 0.5) / float(n)
				var f: Transform3D = seg.frame_at(d).orthonormalized()
				f.origin += f.basis.y * lift
				for side: float in [-1.0, 1.0]:
					var p: Vector3 = f.origin + f.basis.x * side * BULB_SIDE + f.basis.y * (BULB_UP if not hang else 0.5)
					xfs.append(Transform3D(Basis.IDENTITY, p))
					# Left and right bulbs of a pair share one distance.
					r.at.append(start + d)
	if not xfs.is_empty():
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _bulb()
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		r.colors.resize(xfs.size())
		r.colors.fill(Color(1.0, 0.93, 0.66, DAY_LIT))
		for i: int in xfs.size():
			mm.set_instance_color(i, r.colors[i])
		r.bulbs = MultiMeshInstance3D.new()
		r.bulbs.name = "TrackBulbs"
		r.bulbs.multimesh = mm
		r.bulbs.material_override = _material()
		r.bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(r.bulbs)
	r.photo_at = -1.0
	if flash:
		for i: int in track.segments.size():
			var seg2: TrackSegment = track.segments[i]
			if seg2.flags & TrackSegment.FLAG_PHOTO != 0 and seg2.length > 0.0:
				var f2: Transform3D = seg2.frame_at(seg2.length * 0.5).orthonormalized()
				f2.origin += f2.basis.y * lift
				r.photo = f2.origin + f2.basis.x * 1.7 + f2.basis.y * 2.1
				r.photo_at = track.segment_start(i) + seg2.length * 0.5
				break
		if r.photo_at >= 0.0:
			r.flash = MeshInstance3D.new()
			r.flash.name = "PhotoFlash"
			r.flash.mesh = _flash_quad()
			r.flash.material_override = _flash_material()
			r.flash.position = r.photo
			r.flash.visible = false
			r.flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(r.flash)
	r.flash_since = -1000.0


## Sets each bulb's brightness. By day all burn low and the colors are only
## written when something changed; by night the light runs behind the trains.
func _light(r: _Ride, fronts: PackedFloat32Array, tail: float, total: float) -> void:
	if r.bulbs == null or total <= 0.0:
		return
	var mm: MultiMesh = r.bulbs.multimesh
	var steady: bool = _motion <= 0.01
	# One key says what the bulbs would show; nothing is written when it holds.
	var key: int = 0
	if _night < 0.05:
		key = 1
	elif steady:
		key = 2
	if key != 0:
		if r.last_key == key:
			return
		r.last_key = key
		var lit: float = DAY_LIT if key == 1 else STEADY_LIT
		for i: int in r.at.size():
			r.colors[i] = Color(1.0, 0.93, 0.66, lit)
			mm.set_instance_color(i, r.colors[i])
		return
	r.last_key = 0
	for i: int in r.at.size():
		var s: float = r.at[i]
		var lit: float = NIGHT_BASE
		for front: float in fronts:
			# Distance of the bulb behind the train's nose, wrapped round the
			# track. Under the train and just ahead of it counts as lit.
			var behind: float = fposmod(front - s, total)
			if behind > total - LIGHT_AHEAD_M:
				lit = maxf(lit, 1.0)
			elif behind <= tail:
				lit = maxf(lit, 1.0)
			elif behind <= tail + LIGHT_TAIL_M:
				lit = maxf(lit, 1.0 - (behind - tail) / LIGHT_TAIL_M)
		r.colors[i] = Color(1.0, 0.93, 0.66, lit)
		mm.set_instance_color(i, r.colors[i])


## The flash when a train's nose passes the photo piece.
func _flash(r: _Ride, fronts: PackedFloat32Array, total: float, now: float, far: bool) -> void:
	if total > 0.0 and r.fronts.size() == fronts.size():
		for t: int in fronts.size():
			var was: float = r.fronts[t]
			var is_at: float = fronts[t]
			# Crossed the piece's middle since the last frame (a small step
			# forward only, so a train that wraps round does not fire twice).
			var moved: float = fposmod(is_at - was, total)
			if moved > 0.0 and moved < 8.0 and fposmod(r.photo_at - was, total) <= moved:
				r.flash_since = now
	var age: float = now - r.flash_since
	if age < 0.0 or age > FLASH_S or far:
		r.flash.visible = false
		return
	var k: float = 1.0 - age / FLASH_S
	r.flash.visible = true
	# Reduce motion: a soft, dimmer glow instead of a hard flash.
	var power: float = 1.0 if _motion > 0.01 else 0.45
	var m: StandardMaterial3D = r.flash.material_override as StandardMaterial3D
	m.albedo_color = Color(1.0, 0.98, 0.9, k * k * power)
	r.flash.scale = Vector3.ONE * (0.6 + 0.4 * k)


func _bulb() -> ArrayMesh:
	if _bulb_mesh == null:
		# A small diamond: eight triangles, so hundreds of bulbs stay cheap.
		var s: float = BULB_SIZE
		var verts: PackedVector3Array = PackedVector3Array([
			Vector3(0, s, 0), Vector3(0, -s, 0),
			Vector3(s, 0, 0), Vector3(-s, 0, 0), Vector3(0, 0, s), Vector3(0, 0, -s)])
		var idx: PackedInt32Array = PackedInt32Array([
			0, 4, 2, 0, 3, 4, 0, 5, 3, 0, 2, 5,
			1, 2, 4, 1, 4, 3, 1, 3, 5, 1, 5, 2])
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_INDEX] = idx
		_bulb_mesh = ArrayMesh.new()
		_bulb_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _bulb_mesh


## The bulb material: the light tunnel's instance color shader (rgb the
## color, alpha how brightly it is lit now).
func _material() -> ShaderMaterial:
	if _bulb_mat == null:
		_bulb_mat = ShaderMaterial.new()
		_bulb_mat.shader = RING_SHADER
		_bulb_mat.set_shader_parameter("night", 0.0)
	return _bulb_mat


func _flash_quad() -> QuadMesh:
	if _flash_mesh == null:
		_flash_mesh = QuadMesh.new()
		_flash_mesh.size = Vector2(FLASH_SIZE, FLASH_SIZE)
	return _flash_mesh


func _flash_material() -> StandardMaterial3D:
	# One material for each ride: its alpha is the flash's brightness now.
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.no_depth_test = false
	m.albedo_color = Color(1.0, 0.98, 0.9, 0.0)
	# The ride camera passes right by the flash: it fades out between 8 and
	# 3 m from the eye, so it never fills the view. The park camera is
	# hundreds of meters away and always sees it whole.
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 3.0
	m.distance_fade_max_distance = 8.0
	return m
