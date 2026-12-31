# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Guests and staff, plus one MultiMesh for riders in seats. Guests are kept
## in bins of BIN tiles, one MultiMesh each, so bins off screen cost nothing
## in the main pass or the shadow pass. A guest moves to another bin when a
## new segment starts there.
## The movement segment of each figure is packed into its instance data and
## the shader places it between ticks (shaders/guest_common.gdshaderinc), so
## the processor only rewrites an instance when its segment or look changes.
##
## Figures are little characters with a round body and a big head. One mesh
## holds every hair style, outfit and prop; the look bits of each instance say
## which parts show and which palette colors they take (look_bits()). At far
## zoom the layers swap to a cheap mesh with the same codes.

const GUEST_SHADER: Shader = preload("res://shaders/guest.gdshader")
const RIDER_SHADER: Shader = preload("res://shaders/rider.gdshader")
const COSTUMES = preload("res://src/models/staff/costume_rig.gd")
const COSTUME_IDS: Array[String] = ["costume_bear", "costume_robot", "costume_pirate", "costume_wizard", "costume_duck", "costume_jester", "costume_prospector", "costume_cupcake", "costume_explorer"]

const POSE_WALK: float = 0.0
const POSE_SIT: float = 1.0
const POSE_HIDDEN: float = 2.0
## How far a figure may be drawn beside its simulated spot, each way (spread()).
const SPREAD_M: float = 0.22
const STAFF_KINDS: PackedStringArray = ["handyman", "mechanic", "security", "entertainer"]
## Rebase the shader's tick clock this often, so float precision stays fine.
const REBASE_TICKS: int = 60000
## The slow sweep checks every guest over this many frames.
const SWEEP_SPLIT: int = 20
## Zoom levels (dp per tile edge): the full figure from MID_ZOOM up, a
## lighter one from FAR_ZOOM up, and a tiny one below.
const MID_ZOOM: float = 36.0
const FAR_ZOOM: float = 16.0
## Tiles per side of a guest bin.
const BIN: int = 24

## Look bits, see guest_common.gdshaderinc.
const BIT_KID: int = 1 << 13
const BIT_BALLOON: int = 1 << 14
const BIT_BACKPACK: int = 1 << 15
const BIT_HOLDING: int = 1 << 16
## Guests only (staff use bits 20 and 21 for the job).
const BIT_VIP: int = 1 << 20
const BIT_SICK: int = 1 << 21
const BIT_HAT: int = 1 << 22
## Walking figures only: riders keep their umbrellas shut.
const BIT_UMBRELLA: int = 1 << 23
## Staff only: a handyman busy mowing or watering puts the broom away.
const BIT_GARDEN: int = 1 << 22
## Nausea at which a guest looks a little green (the seek level, 7.10).
const SICK_NAUSEA: int = 600 * 1000
## Rider codes (track view to set_riders): look bits, this flag, arms 0..3.
const RIDER_CODED: int = 1 << 23
const RIDER_ARMS_SHIFT: int = 24
const LOOK_MASK: int = (1 << 23) - 1
## Rider code flag: a teen, drawn at TEEN_SIZE.
const RIDER_TEEN: int = 1 << 26
## Rider code flag: no arms given, they follow how far the seat tips.
const RIDER_FREE_ARMS: int = 1 << 27
## Rider code flag: sits right in front of the ride camera's eye (the car
## ahead in its own train), drawn from the finer near_rider_mesh.
const RIDER_NEAR: int = 1 << 28
## Teens stand this tall next to an adult.
const TEEN_SIZE: float = 0.93
## True in a park whose guests do not come in groups (ScenarioDef.groups off):
## the sim has no children there, so one guest in five looks like a child, as
## before. In a park with groups only the sim's children are small, and teens
## are a little shorter than adults. Set by setup().
static var random_kids: bool = true
## Welded meshes and the costumes in a layer of their own (see setup()).
## Benchmarks turn it off to measure the old way against the new.
static var lean: bool = true

## Mesh codes: color slots, body parts and show conditions.
const S_SHIRT: int = 0
const S_PANTS: int = 1
const S_SKIN: int = 2
const S_HAIR: int = 3
const S_SHOE: int = 4
const S_WHITE: int = 5
const S_EYE: int = 6
const S_ACCENT: int = 7
const S_SHIN: int = 8
const S_TOOL: int = 9
const S_PINK: int = 10
const S_BELLY: int = 11
const S_WOOD: int = 12
const S_METAL: int = 13
const S_HAT: int = 14
const S_COAT: int = 15
const P_BODY: int = 0
const P_LEG_L: int = 1
const P_LEG_R: int = 2
const P_ARM_L: int = 3
const P_ARM_R: int = 4
const P_HEAD: int = 5
const P_BALLOON: int = 6
const C_ALWAYS: int = 0
const C_LONG: int = 2
const C_BUN: int = 3
const C_CAP: int = 4
const C_DRESS: int = 6
const C_BALLOON: int = 7
const C_BACKPACK: int = 8
const C_HOLDING: int = 9
const C_HANDYMAN: int = 10
const C_MECHANIC: int = 11
const C_SECURITY: int = 12
const C_ENTERTAINER: int = 13
const C_NOT_COSTUME: int = 14
const C_UMBRELLA: int = 15
const C_VIP: int = 16
const C_BOUGHT_HAT: int = 17
## The handyman's broom: hidden while he mows or waters (BIT_GARDEN), since
## the garden view draws the mower or the can.
const C_BROOM: int = 18
## The mouth: always shown but on a costume, bent by mood in the shader.
const C_MOUTH: int = 28
## The mood travels in the pose number's fraction, 0 (sad) to MOOD_SPAN
## (happy), below the 0.5 that tells poses apart.
const MOOD_SPAN: float = 0.4

var park: Park
var style: ModelStyle
var guest_mesh: ArrayMesh
var staff_mesh: ArrayMesh
var rider_mesh: ArrayMesh
var guest_far_mesh: ArrayMesh
## The guests' shadow body at middle zoom (make_shadow_mesh()).
var guest_shadow_mesh: ArrayMesh
## False draws the guests' shadows with the far figure, as before 2026-12-28
## (for the bench's before and after).
static var shadow_body: bool = true
var staff_far_mesh: ArrayMesh
var guest_mid_mesh: ArrayMesh
var staff_mid_mesh: ArrayMesh
## The staff meshes with the nine entertainer costumes in them, for the
## entertainers' own layer. The other staff draw meshes without them: a
## costume is most of the near staff figure's vertices.
var costume_meshes: Array[ArrayMesh] = []
var rider_mid_mesh: ArrayMesh
var rider_far_mesh: ArrayMesh
var guest_triangles: int = 0
## Instance writes since the last reset, for benchmarks.
var writes: int = 0

## Guest bins by index (row * columns + column), null until used.
var _bins: Array[_Layer] = []
var _bin_cols: int = 1
var _bin_rows: int = 1
## Guest id -> the bin it is drawn in.
var _bin_of: Dictionary[int, int] = {}
## The path version the bin boxes were last fitted to, in parks with
## underground building (tunnels reach below the land box).
var _box_paths: int = -1
## The highest guest id given a slot.
var _guest_seen: int = 0
var _guest_mat: ShaderMaterial
## The mesh level drawn now: 0 near, 1 middle, 2 far.
var _lod: int = 0
var _cast: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
var _staff: _Layer
## Entertainers: the same material as _staff, meshes with the costumes.
var _costumed: _Layer
var _riders: MultiMeshInstance3D
## The riders right in front of the ride camera's eye: the same material
## and codes as _riders, a rounder figure (make_guest_mesh(fine)).
var _near_riders: MultiMeshInstance3D
## Made the first time someone rides, shared by every park after.
static var near_rider_mesh: ArrayMesh
var _rider_mat: ShaderMaterial
var _base_tick: int = 0
var _world_aabb: AABB = AABB()
## Slots to check when a tick ends: tick -> slots whose segment ends then.
var _due: Dictionary[int, PackedInt32Array] = {}
var _due_from: int = 0
## Rain or snow now: guests with an umbrella put it up.
var _rain: bool = false


## One MultiMesh of walking figures and what was last written per slot.
class _Layer:
	var mmi: MultiMeshInstance3D
	## The same figures again, drawn only into the sun's shadow map with a
	## lighter body (shadows are a soft blob a few pixels across).
	var shade: MultiMeshInstance3D
	var mat: ShaderMaterial
	## Meshes by level: near, middle, far.
	var meshes: Array[ArrayMesh] = []
	## The guest bin this layer draws, or -1.
	var bin: int = -1
	var ids: PackedInt32Array = PackedInt32Array()
	var t0: PackedInt32Array = PackedInt32Array()
	var t1: PackedInt32Array = PackedInt32Array()
	var pose: PackedByteArray = PackedByteArray()
	var look: PackedInt32Array = PackedInt32Array()
	var yaw: PackedFloat32Array = PackedFloat32Array()
	var cursor: int = 0
	var used: int = 0
	var max_seen: int = 0
	var free: PackedInt32Array = PackedInt32Array()
	var slot_of: Dictionary[int, int] = {}


func setup(shown: Park, used_style: ModelStyle) -> void:
	park = shown
	style = used_style
	random_kids = not (park.scenario != null and park.scenario.def != null and park.scenario.def.groups)
	for child: Node in get_children():
		child.queue_free()
	var w: World = park.world
	_world_aabb = AABB(Vector3(-40, -20, -40), Vector3(w.width * World.TILE + 80, 160, w.height * World.TILE + 80))
	# Welded (MeshKit.weld()): the crowd is the biggest vertex load of the park.
	var made: Dictionary = mesh_set_of(lean)
	guest_mesh = made["guest"]
	staff_mesh = made["staff"]
	guest_mid_mesh = made["guest_mid"]
	staff_mid_mesh = made["staff_mid"]
	guest_far_mesh = made["guest_far"]
	guest_shadow_mesh = made.get("guest_shadow", guest_far_mesh)
	staff_far_mesh = made["staff_far"]
	costume_meshes = [made["costume"], made["costume_mid"], made["costume_far"]]
	rider_mesh = guest_mesh
	rider_mid_mesh = guest_mid_mesh
	rider_far_mesh = guest_far_mesh
	guest_triangles = int(guest_mesh.get_faces().size() / 3.0)
	_base_tick = park.clock.tick
	_due.clear()
	_due_from = park.clock.tick
	_bin_cols = maxi(1, ceili(float(w.width) / float(BIN)))
	_bin_rows = maxi(1, ceili(float(w.height) / float(BIN)))
	_bins.clear()
	_bins.resize(_bin_cols * _bin_rows)
	_bin_of.clear()
	_bin_land.clear()
	_box_paths = w.paths.version
	_box_ground = w.ground_version
	_guest_seen = 0
	_guest_mat = _make_material(false)
	_staff = _make_layer("Staff", [staff_mesh, staff_mid_mesh, staff_far_mesh], _make_material(true), _world_aabb)
	_costumed = _make_layer("Entertainers", costume_meshes, _staff.mat, _world_aabb)
	_riders = MultiMeshInstance3D.new()
	_riders.name = "Riders"
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = rider_mesh
	_riders.multimesh = mm
	_rider_mat = ShaderMaterial.new()
	_rider_mat.shader = RIDER_SHADER
	_set_palette(_rider_mat, false)
	ModelStyle.apply_night(_rider_mat)
	_riders.material_override = _rider_mat
	add_child(_riders)
	_near_riders = MultiMeshInstance3D.new()
	_near_riders.name = "NearRiders"
	var near_mm: MultiMesh = MultiMesh.new()
	near_mm.transform_format = MultiMesh.TRANSFORM_3D
	near_mm.use_custom_data = true
	near_mm.instance_count = 8
	near_mm.visible_instance_count = 0
	_near_riders.multimesh = near_mm
	_near_riders.material_override = _rider_mat
	add_child(_near_riders)


## The figure meshes, made once a session for each lean setting (they never
## change): a park opened again makes none, and the first opening has them
## made on a worker while the save is read (ModelWarm).
static var _mesh_sets: Dictionary[bool, Dictionary] = {}


## Every figure mesh of the crowd, by name. Pure: safe on a worker.
static func make_mesh_set(lean_on: bool) -> Dictionary:
	var out: Dictionary = {}
	var parts: Dictionary = {
		"guest": make_guest_mesh(false),
		"staff": make_guest_mesh(true, false, not lean_on),
		"guest_mid": make_guest_mesh(false, true),
		"staff_mid": make_guest_mesh(true, true, not lean_on),
		"guest_far": make_tiny_mesh(false),
		"staff_far": make_tiny_mesh(true, not lean_on),
		"costume": make_guest_mesh(true),
		"costume_mid": make_guest_mesh(true, true),
		"costume_far": make_tiny_mesh(true),
		"guest_shadow": make_shadow_mesh(),
	}
	for key: String in parts:
		out[key] = MeshKit.weld(parts[key]) if lean_on else parts[key]
	return out


## Keeps a set made on a worker. Main thread.
static func keep_mesh_set(lean_on: bool, made: Dictionary) -> void:
	if not _mesh_sets.has(lean_on) and not made.is_empty():
		_mesh_sets[lean_on] = made


static func has_mesh_set(lean_on: bool) -> bool:
	return _mesh_sets.has(lean_on)


static func mesh_set_of(lean_on: bool) -> Dictionary:
	if not _mesh_sets.has(lean_on):
		_mesh_sets[lean_on] = make_mesh_set(lean_on)
	return _mesh_sets[lean_on]


static func _lean(mesh: ArrayMesh) -> ArrayMesh:
	return MeshKit.weld(mesh) if lean else mesh


func _make_material(staff: bool) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = GUEST_SHADER
	_set_palette(mat, staff)
	ModelStyle.apply_night(mat)
	return mat


func _make_layer(label: String, meshes: Array[ArrayMesh], mat: ShaderMaterial, box: AABB) -> _Layer:
	var layer: _Layer = _Layer.new()
	layer.meshes = meshes
	layer.mmi = MultiMeshInstance3D.new()
	layer.mmi.name = label
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = meshes[_lod]
	mm.custom_aabb = box
	layer.mmi.multimesh = mm
	layer.mmi.custom_aabb = box
	layer.mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.mat = mat
	layer.mmi.material_override = mat
	add_child(layer.mmi)
	layer.shade = MultiMeshInstance3D.new()
	layer.shade.name = label + "Shade"
	var sm: MultiMesh = MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.mesh = _shade_mesh(meshes)
	sm.custom_aabb = box
	layer.shade.multimesh = sm
	layer.shade.custom_aabb = box
	layer.shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	layer.shade.visible = _cast == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	layer.shade.material_override = mat
	add_child(layer.shade)
	return layer


## The shadow body for the zoom level: the far figure near (its arms and
## props still read in the shadow), from the middle zoom out the shadow body
## when the layer has one (guests), else the far one. With shadow_body off,
## as before: the middle body near, the far one out.
func _shade_mesh(meshes: Array[ArrayMesh]) -> ArrayMesh:
	if _lod == 0:
		return meshes[2] if shadow_body else meshes[1]
	return meshes[3] if shadow_body and meshes.size() > 3 and meshes[3] != null else meshes[2]


## Writes one figure into the layer and its shadow twin.
static func _put(layer: _Layer, i: int, xf: Transform3D) -> void:
	layer.mmi.multimesh.set_instance_transform(i, xf)
	layer.shade.multimesh.set_instance_transform(i, xf)


static func _show_count(layer: _Layer, n: int) -> void:
	layer.mmi.multimesh.visible_instance_count = n
	layer.shade.multimesh.visible_instance_count = n


## The bin for a point in the world.
func _bin_index(p: Vector3) -> int:
	var bx: int = clampi(floori(p.x / (World.TILE * BIN)), 0, _bin_cols - 1)
	var by: int = clampi(floori(p.z / (World.TILE * BIN)), 0, _bin_rows - 1)
	return by * _bin_cols + bx


## A guest bin, made when first used. Its box spans the land in it.
func _bin(index: int) -> _Layer:
	var layer: _Layer = _bins[index]
	if layer != null:
		return layer
	@warning_ignore("integer_division")
	var bx: int = index % _bin_cols
	@warning_ignore("integer_division")
	var by: int = index / _bin_cols
	layer = _make_layer("Guests_%d" % index, [guest_mesh, guest_mid_mesh, guest_far_mesh, guest_shadow_mesh], _guest_mat, _bin_box(bx, by))
	layer.bin = index
	_bins[index] = layer
	return layer


## The box of a guest bin: the land in it, and down to its lowest path
## under the ground where there are tunnels.
func _bin_box(bx: int, by: int) -> AABB:
	var land: Array = [0, 0, {}]
	_bin_land[by * _bin_cols + bx] = land
	_bin_corners(bx, by, land)
	_bin_deep(bx, by, land, Rect2i(bx * BIN, by * BIN, BIN, BIN))
	return _box_of(bx, by, land)


## What a made bin's box is built from: [lowest corner, highest corner,
## tile -> 2 m under its lowest path piece below the ground].
var _bin_land: Dictionary[int, Array] = {}
## The ground version the bin boxes were last fitted to.
var _box_ground: int = -1


func _bin_corners(bx: int, by: int, land: Array) -> void:
	var w: World = park.world
	var lo: int = World.MAX_HEIGHT
	var hi: int = 0
	for y: int in range(by * BIN, mini((by + 1) * BIN, w.height) + 1):
		for x: int in range(bx * BIN, mini((bx + 1) * BIN, w.width) + 1):
			var c: int = w.corners[y * (w.width + 1) + x]
			lo = mini(lo, c)
			hi = maxi(hi, c)
	land[0] = lo
	land[1] = hi


## Looks again at the path pieces under the ground on the tiles of rect that
## lie in the bin.
func _bin_deep(bx: int, by: int, land: Array, rect: Rect2i) -> void:
	var w: World = park.world
	var deep: Dictionary = land[2]
	var r: Rect2i = rect.intersection(Rect2i(bx * BIN, by * BIN, BIN, BIN)).intersection(Rect2i(0, 0, w.width, w.height))
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			deep.erase(Vector2i(x, y))
	if not w.underground:
		return
	for id: int in Underground.paths_below(w, r):
		var n: PathNode = w.paths.node(id)
		var under: float = float(n.z) - 2.0
		deep[n.tile] = minf(float(deep.get(n.tile, under)), under)


func _box_of(bx: int, by: int, land: Array) -> AABB:
	var bottom: float = float(land[0]) - 4.0
	for t: Vector2i in land[2]:
		bottom = minf(bottom, float(land[2][t]))
	# Raised paths, balloons and the edges of segments reach past the land.
	var side: float = World.TILE * BIN
	return AABB(Vector3(bx * side - 8.0, bottom, by * side - 8.0), Vector3(side + 16.0, float(land[1]) + 36.0 - bottom, side + 16.0))


## Fits the bin boxes again after the paths changed in a park with tunnels.
func _refit_bins() -> void:
	_box_paths = park.world.paths.version
	_box_ground = park.world.ground_version
	for layer: _Layer in _bins:
		if layer != null:
			@warning_ignore("integer_division")
			_fit(layer, _bin_box(layer.bin % _bin_cols, layer.bin / _bin_cols))


func _fit(layer: _Layer, box: AABB) -> void:
	layer.mmi.multimesh.custom_aabb = box
	layer.mmi.custom_aabb = box
	layer.shade.multimesh.custom_aabb = box
	layer.shade.custom_aabb = box


## The paths or the land changed in these world chunks (the park view passes
## them every frame they change): fits again only the bins that hold a tile
## of them or one beside them (a bin's box reads the corners on its edge).
## Paths changed elsewhere without this call still refit every bin.
func world_changed(chunks: Array[Vector2i]) -> void:
	if park == null or chunks.is_empty():
		return
	var w: World = park.world
	var ground_moved: bool = w.ground_version != _box_ground
	if w.paths.version == _box_paths and not ground_moved:
		# Path items and litter: no piece moved.
		return
	var done: Dictionary[int, bool] = {}
	for c: Vector2i in chunks:
		var r: Rect2i = Rect2i(c * World.CHUNK - Vector2i.ONE, Vector2i(World.CHUNK + 2, World.CHUNK + 2)).intersection(Rect2i(0, 0, w.width, w.height))
		@warning_ignore("integer_division")
		var bx0: int = r.position.x / BIN
		@warning_ignore("integer_division")
		var by0: int = r.position.y / BIN
		@warning_ignore("integer_division")
		var bx1: int = mini((r.end.x - 1) / BIN, _bin_cols - 1)
		@warning_ignore("integer_division")
		var by1: int = mini((r.end.y - 1) / BIN, _bin_rows - 1)
		for by: int in range(by0, by1 + 1):
			for bx: int in range(bx0, bx1 + 1):
				var i: int = by * _bin_cols + bx
				if done.has(i):
					continue
				done[i] = true
				if _bins[i] == null:
					continue
				var land: Array = _bin_land[i]
				if ground_moved:
					_bin_corners(bx, by, land)
				_bin_deep(bx, by, land, r)
	for i: int in done:
		if _bins[i] != null:
			@warning_ignore("integer_division")
			_fit(_bins[i], _box_of(i % _bin_cols, i / _bin_cols, _bin_land[i]))
	_box_paths = w.paths.version
	_box_ground = w.ground_version


## Every made bin's box (tests compare a partial refit with a whole one).
func bin_boxes() -> Dictionary[int, AABB]:
	var out: Dictionary[int, AABB] = {}
	for layer: _Layer in _bins:
		if layer != null:
			out[layer.bin] = layer.mmi.custom_aabb
	return out


## Per frame. fraction is how far into the next tick the clock is.
func update_view(fraction: float, zoom_dp: float) -> void:
	if park == null:
		return
	if park.world.underground and park.world.paths.version != _box_paths:
		_refit_bins()
	var tick: int = park.clock.tick
	if tick - _base_tick > REBASE_TICKS or tick < _base_tick:
		_base_tick = tick
		for layer: _Layer in _bins:
			if layer != null:
				_reset(layer)
		_bin_of.clear()
		_guest_seen = 0
		_reset(_staff)
		_reset(_costumed)
		_due.clear()
		_due_from = tick
	var now: float = float(tick - _base_tick) + fraction
	# Figures are drawn a little larger than life, and grow more at far zoom,
	# so a crowd reads as bright people and not as specks.
	_rain = park.weather.raining()
	# At the zoom a park opens with (34 dp) a guest is still a little larger
	# than at close zoom, so faces and shirts read on a phone.
	var far: float = clampf((zoom_dp - 10.0) / 20.0, 0.0, 1.0)
	var scale: float = lerpf(1.6, 1.2, far) + 0.16 * (1.0 - clampf((zoom_dp - 30.0) / 30.0, 0.0, 1.0)) * far
	for mat: ShaderMaterial in [_guest_mat, _staff.mat]:
		mat.set_shader_parameter("now", now)
		mat.set_shader_parameter("scale", scale)
	var lod: int = 0 if zoom_dp >= MID_ZOOM else (1 if zoom_dp >= FAR_ZOOM else 2)
	# No shadows at far zoom: they cost the most there and add little.
	var cast: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if zoom_dp >= 14.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lod != _lod or cast != _cast:
		_lod = lod
		_cast = cast
		for layer: _Layer in _bins + [_staff, _costumed]:
			if layer != null:
				layer.mmi.multimesh.mesh = layer.meshes[_lod]
				layer.shade.multimesh.mesh = _shade_mesh(layer.meshes)
				layer.shade.visible = _cast == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if _riders != null:
			_riders.multimesh.mesh = [rider_mesh, rider_mid_mesh, rider_far_mesh][_lod]
	_sync_guests()
	_sync_staff()


## While someone rides: walking figures near the rider's eye look up, turn to
## the train and wave (shaders/guest_common.gdshaderinc). on 0 stops it.
func set_wave(eye: Vector3, on: float) -> void:
	for mat: ShaderMaterial in [_guest_mat, _staff.mat if _staff != null else null]:
		if mat != null:
			mat.set_shader_parameter("wave_at", eye)
			mat.set_shader_parameter("wave_on", on)


func refresh_night() -> void:
	if _guest_mat == null:
		return
	ModelStyle.apply_night(_guest_mat)
	ModelStyle.apply_night(_staff.mat)
	ModelStyle.apply_night(_rider_mat)


## Riders in seats: transforms and looks, rewritten each frame by the ride
## views. A look is either a guest's plain look number or a rider code from
## rider_code(), which also says how far the arms are up.
func set_riders(xfs: Array[Transform3D], looks: PackedInt32Array) -> void:
	if _riders == null:
		return
	var mm: MultiMesh = _riders.multimesh
	if mm.instance_count < xfs.size():
		mm.instance_count = maxi(xfs.size(), mm.instance_count * 2)
	var near_mm: MultiMesh = _near_riders.multimesh
	var far_n: int = 0
	var near_n: int = 0
	for i: int in xfs.size():
		var code: int = looks[i]
		var into: MultiMesh = mm
		var k: int = far_n
		if code & RIDER_CODED and code & RIDER_NEAR and near_n < near_mm.instance_count:
			into = near_mm
			k = near_n
			near_n += 1
		else:
			far_n += 1
		into.set_instance_transform(k, xfs[i])
		var bits: int
		var arms: float = -1.0
		if code & RIDER_CODED:
			bits = code & LOOK_MASK
			arms = -1.0 if code & RIDER_FREE_ARMS else float((code >> RIDER_ARMS_SHIFT) & 3) / 3.0
		else:
			bits = look_bits(code, code, false, false, false)
		var size: float = TEEN_SIZE if code & RIDER_TEEN else 1.0
		into.set_instance_custom_data(k, Color(float(bits), arms, size, 0))
	mm.visible_instance_count = far_n
	if near_n > 0 and near_mm.mesh == null:
		if near_rider_mesh == null:
			near_rider_mesh = make_guest_mesh(false, false, true, true)
		near_mm.mesh = near_rider_mesh
	near_mm.visible_instance_count = near_n


## A rider code for set_riders(): the guest's look bits, and arms from 0
## (hands on the bar) to 1 (both arms up). Negative arms: they follow how far
## the seat tips.
static func rider_code(g: Guest, arms: float) -> int:
	var bits: int = guest_bits(g) & ~(BIT_BALLOON | BIT_HOLDING | BIT_BACKPACK)
	if is_teen(g):
		bits |= RIDER_TEEN
	if arms < 0.0:
		bits |= RIDER_FREE_ARMS
	return bits | RIDER_CODED | (clampi(int(round(arms * 3.0)), 0, 3) << RIDER_ARMS_SHIFT)


## A teen is drawn a little shorter, in a park with groups only.
static func is_teen(g: Guest) -> bool:
	return not random_kids and g.age_band == 1


## Look bits of a guest (see guest_common.gdshaderinc). rain puts up the
## umbrella of a guest who has one; pass it only for a figure outdoors.
static func guest_bits(g: Guest, rain: bool = false) -> int:
	var kid: bool = g.age_band == 0 and not random_kids
	var balloon: bool = g.items.has("balloon_shop")
	# With groups the simulation says who is a child (Guest.age_band);
	# without, one in five looks like one (random_kids).
	var bits: int = look_bits(g.id, g.look, kid, balloon, g.holding != "", random_kids)
	if g.vip != 0:
		bits |= BIT_VIP
	if g.nausea >= SICK_NAUSEA:
		bits |= BIT_SICK
	if g.items.has("hat_shop"):
		bits |= BIT_HAT
	if rain and g.items.has("umbrella"):
		bits |= BIT_UMBRELLA
	return bits


## Look bits from a guest's id and look number. The simulation's look picks
## the shirt and pants; the id spreads the rest (skin, hair, outfit, kids,
## backpacks, the odd balloon a child came in with) so crowds vary. With
## random_kids false only kid makes a child.
static func look_bits(id: int, look: int, kid: bool, balloon: bool, holding: bool, random_kids: bool = true) -> int:
	var h: int = hash(id * 7919 + look * 131 + 17) & 0x7FFFFFFF
	var shirt: int = posmod(look, 8)
	@warning_ignore("integer_division")
	var pants: int = posmod(look / 8 + (h & 1) * 2, 4)
	var skin: int = (h >> 1) & 3
	var hair: int = (h >> 3) & 3
	var hair_style: int = (h >> 5) & 3
	var outfit: int = (h >> 7) & 3
	var is_kid: bool = kid or (random_kids and (h >> 9) % 5 == 0)
	var backpack: bool = (h >> 12) % 5 == 0
	var accent: int = (h >> 15) & 7
	var has_balloon: bool = balloon or (is_kid and (h >> 18) % 4 == 0)
	var bits: int = shirt | (pants << 3) | (skin << 5) | (hair << 7) | (hair_style << 9) | (outfit << 11) | (accent << 17)
	if is_kid:
		bits |= BIT_KID
	if has_balloon:
		bits |= BIT_BALLOON
	if backpack:
		bits |= BIT_BACKPACK
	if holding:
		bits |= BIT_HOLDING
	return bits


## Look bits of a staff member: the job picks the uniform and props.
static func staff_bits(s: StaffMember) -> int:
	var job: int = maxi(0, STAFF_KINDS.find(s.kind))
	var h: int = hash(s.id * 4513 + 7) & 0x7FFFFFFF
	var bits: int = ((h & 3) << 5) | (((h >> 2) & 3) << 7) | (job << 20)
	if s.job == "water" or s.job == "mow":
		bits |= BIT_GARDEN
	if job == 3:
		# The costume the sim gave this entertainer (an unknown one falls back to a look from the id).
		var worn: int = COSTUME_IDS.find(s.costume)
		bits |= (worn if worn >= 0 else (h >> 9) % COSTUMES.COUNT) << 9
	return bits


## The mouth's mood as the pose fraction: a frown at 30 percent happiness
## and below, a straight mouth at 50, a smile from 70 (overlay faces use 40
## and 60 for their steps).
static func mood_of(happiness: int) -> float:
	var m: float = clampf((float(happiness) / 1000000.0 - 0.3) / 0.4, 0.0, 1.0)
	return snappedf(m, 0.25) * MOOD_SPAN


## Where a guest is drawn right now, or null when hidden.
func guest_position(id: int, fraction: float) -> Variant:
	var g: Guest = park.guests.guest(id)
	if g == null or not g.is_on_path():
		return null
	var pose: int = int(POSE_SIT) if g.state == Guest.State.SITTING else int(POSE_WALK)
	return g.position_at(park.clock.tick, fraction) + aside_of(id, true, pose)


## How far a figure is drawn beside its simulated spot: spread() for anyone
## walking or standing, nothing for a guest on a bench.
static func aside_of(id: int, guest: bool, pose: int) -> Vector3:
	if pose == int(POSE_SIT):
		return Vector3.ZERO
	return spread(id if guest else -id)


## A small fixed step aside for each figure, the same on every segment so it
## never jumps. Two guests on the same segment at the same ticks would
## otherwise be drawn in one place: their faces fight for the same depth and
## show as torn stripes. The simulation does not care; only the drawing moves.
static func spread(id: int) -> Vector3:
	var h: int = hash(id * 48271 + 11) & 0xFFFF
	return Vector3(float(h & 255) / 255.0 - 0.5, 0.0, float(h >> 8) / 255.0 - 0.5) * (SPREAD_M * 2.0)


func _reset(layer: _Layer) -> void:
	layer.slot_of.clear()
	layer.free = PackedInt32Array()
	layer.used = 0
	layer.max_seen = 0
	layer.cursor = 0
	for i: int in layer.ids.size():
		layer.ids[i] = 0
	_show_count(layer, 0)


func _grow(layer: _Layer, need: int) -> void:
	if layer.ids.size() >= need:
		return
	var cap: int = maxi(need, maxi(64, layer.ids.size() * 2))
	layer.ids.resize(cap)
	layer.t0.resize(cap)
	layer.t1.resize(cap)
	layer.pose.resize(cap)
	layer.look.resize(cap)
	layer.yaw.resize(cap)
	# Changing instance_count clears the buffer, so every slot is rewritten.
	layer.mmi.multimesh.instance_count = cap
	layer.shade.multimesh.instance_count = cap
	for i: int in cap:
		layer.t0[i] = -1
		layer.t1[i] = -1
		layer.pose[i] = 255
		layer.look[i] = -1


## Gives new figures a slot. Ids only grow and are never reused, so the new
## ones are at the end of the store's ascending id list.
func _add_new(layer: _Layer, ids: PackedInt32Array) -> void:
	var k: int = ids.size() - 1
	var newest: int = layer.max_seen
	while k >= 0 and ids[k] > layer.max_seen:
		newest = maxi(newest, ids[k])
		_alloc(layer, ids[k])
		k -= 1
	layer.max_seen = newest


## New guests get a slot in the bin where they stand.
func _add_guests() -> void:
	var ids: PackedInt32Array = park.guests.ids
	var k: int = ids.size() - 1
	var newest: int = _guest_seen
	while k >= 0 and ids[k] > _guest_seen:
		var id: int = ids[k]
		newest = maxi(newest, id)
		var g: Guest = park.guests.by_id.get(id)
		var bin: int = _bin_index((g.seg_a + g.seg_b) * 0.5 if g != null else Vector3.ZERO)
		_alloc(_bin(bin), id)
		_bin_of[id] = bin
		k -= 1
	_guest_seen = newest


## A free slot in a layer for a figure, its arrays reset. Returns the slot.
func _alloc(layer: _Layer, id: int) -> int:
	var slot: int
	if layer.free.size() > 0:
		slot = layer.free[layer.free.size() - 1]
		layer.free.resize(layer.free.size() - 1)
	else:
		slot = layer.used
		layer.used += 1
		_grow(layer, layer.used)
		_show_count(layer, layer.used)
	layer.ids[slot] = id
	layer.t0[slot] = -1
	layer.t1[slot] = -1
	layer.pose[slot] = 255
	layer.look[slot] = -1
	layer.yaw[slot] = float(hash(id) % 628) * 0.01
	layer.slot_of[id] = slot
	return slot


## Guests are checked when their segment ends (a wheel of due ticks, like the
## simulation's), plus a slow sweep that catches changes in the middle of a
## segment, such as boarding a ride or buying a balloon. Most frames touch a
## few dozen guests.
func _sync_guests() -> void:
	_add_guests()
	var now_tick: int = park.clock.tick
	if now_tick - _due_from > 600 or now_tick < _due_from:
		# A jump in time (a load, a long pause): check everyone once.
		_due.clear()
		_due_from = now_tick
		for layer: _Layer in _bins:
			if layer != null:
				for i: int in layer.used:
					_check_slot(layer, i, true)
		return
	while _due_from < now_tick:
		var list: PackedInt32Array = _due.get(_due_from, PackedInt32Array())
		_due.erase(_due_from)
		for code: int in list:
			var layer: _Layer = _bins[code >> 16]
			var i: int = code & 0xFFFF
			if layer != null and i < layer.used and layer.t1[i] == _due_from:
				_check_slot(layer, i, true)
		_due_from += 1
	for layer: _Layer in _bins:
		if layer == null or layer.used == 0:
			continue
		@warning_ignore("integer_division")
		var step: int = maxi(1, (layer.used + SWEEP_SPLIT - 1) / SWEEP_SPLIT)
		var start: int = mini(layer.cursor, layer.used)
		var end: int = mini(start + step, layer.used)
		for i: int in range(start, end):
			_check_slot(layer, i, true)
		layer.cursor = 0 if end >= layer.used else end


## New staff get a slot: entertainers in the costumed layer, the rest in the
## plain one. A staff member keeps the job hired for.
func _sync_staff() -> void:
	var ids: PackedInt32Array = park.staff.ids
	var k: int = ids.size() - 1
	var newest: int = _staff.max_seen
	while k >= 0 and ids[k] > _staff.max_seen:
		var s: StaffMember = park.staff.by_id.get(ids[k])
		_alloc(_costumed if lean and s != null and s.kind == "entertainer" else _staff, ids[k])
		newest = maxi(newest, ids[k])
		k -= 1
	_staff.max_seen = newest
	_costumed.max_seen = newest
	for layer: _Layer in [_staff, _costumed]:
		for i: int in layer.used:
			_check_slot(layer, i, false)


func _check_slot(layer: _Layer, i: int, guests: bool) -> void:
	var id: int = layer.ids[i]
	if id == 0:
		return
	var a: Vector3
	var b: Vector3
	var t0: int
	var t1: int
	var pose: int = int(POSE_WALK)
	var look: int
	var size: float = 1.04
	# Staff always smile.
	var mood: float = MOOD_SPAN
	if guests:
		var g: Guest = park.guests.by_id.get(id)
		if g == null:
			_free_slot(layer, i)
			_bin_of.erase(id)
			return
		t0 = g.seg_t0
		t1 = g.seg_t1
		if not g.is_on_path():
			pose = int(POSE_HIDDEN)
		elif g.state == Guest.State.SITTING:
			pose = int(POSE_SIT)
		look = guest_bits(g, _rain and pose == int(POSE_WALK))
		mood = mood_of(g.happiness)
		size = TEEN_SIZE if is_teen(g) else 1.0
		if layer.t0[i] == t0 and layer.t1[i] == t1 and layer.pose[i] == pose and layer.look[i] == look:
			return
		a = g.seg_a
		b = g.seg_b
		# A segment in another bin: the guest moves there.
		var bin: int = _bin_index((a + b) * 0.5)
		if bin != layer.bin:
			_free_slot(layer, i)
			layer = _bin(bin)
			i = _alloc(layer, id)
			_bin_of[id] = bin
	else:
		var s: StaffMember = park.staff.by_id.get(id)
		if s == null:
			_free_slot(layer, i)
			return
		t0 = s.seg_t0
		t1 = s.seg_t1
		if StaffStore.is_away(s):
			pose = int(POSE_HIDDEN)
		look = staff_bits(s)
		if layer.t0[i] == t0 and layer.t1[i] == t1 and layer.pose[i] == pose and layer.look[i] == look:
			return
		a = s.seg_a
		b = s.seg_b
	var aside: Vector3 = aside_of(id, guests, pose)
	a += aside
	b += aside
	var yaw: float = layer.yaw[i]
	var d: Vector3 = b - a
	if d.x * d.x + d.z * d.z > 0.0001:
		yaw = atan2(d.x, d.z)
	layer.t0[i] = t0
	layer.t1[i] = t1
	layer.pose[i] = pose
	layer.look[i] = look
	layer.yaw[i] = yaw
	if guests and t1 >= _due_from:
		var due: PackedInt32Array = _due.get(t1, PackedInt32Array())
		due.append((layer.bin << 16) | i)
		_due[t1] = due
	var basis: Basis = Basis(a, b, Vector3(float(t0 - _base_tick), float(t1 - _base_tick), yaw))
	writes += 1
	_put(layer, i, Transform3D(basis, Vector3(float(look), float(pose) + mood, size)))


func _free_slot(layer: _Layer, i: int) -> void:
	layer.slot_of.erase(layer.ids[i])
	layer.ids[i] = 0
	layer.t0[i] = -1
	layer.pose[i] = 255
	layer.look[i] = -1
	layer.free.append(i)
	_put(layer, i, Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, POSE_HIDDEN, 0)))


## Uniform jobs, in STAFF_KINDS order: handyman, mechanic, security,
## entertainer. Shape tells them apart too (broom and sun hat, tool box and
## hard hat, peaked cap and badge, a big eared costume).
const STAFF_MAIN: PackedStringArray = ["#4EDBA6", "#FF9326", "#2B5BE3", "#8450E6"]
const STAFF_SECOND: PackedStringArray = ["#22305C", "#E0701A", "#22305C", "#8450E6"]
const STAFF_TOOL: PackedStringArray = ["#FF9326", "#F0353F", "#F2B134", "#FFD02E"]
const STAFF_HAT: PackedStringArray = ["#FFE7A8", "#FFD02E", "#22305C", "#FF8FC4"]
## shoe, white, eye, pink, wood, metal, belly, VIP coat
const FIXED: PackedStringArray = ["#2A2F45", "#FFFFFF", "#22305C", "#FF8FB8", "#C98A4B", "#C9D4E0", "#FFD02E", "#C21E56"]


func _set_palette(mat: ShaderMaterial, staff: bool) -> void:
	mat.set_shader_parameter("staff_layer", 1.0 if staff else 0.0)
	mat.set_shader_parameter("shirts", _v3_list(style.color_list("shirts"), 8))
	mat.set_shader_parameter("pants", _v3_list(style.color_list("pants"), 4))
	mat.set_shader_parameter("skins", _v3_list(style.color_list("skins"), 4))
	mat.set_shader_parameter("hairs", _v3_list(style.color_list("hair"), 4))
	mat.set_shader_parameter("accents", _v3_list(_hex_list(["#F0353F", "#FFD02E", "#38B6FF", "#4EDBA6", "#E83E9C", "#FF9326", "#8450E6", "#FF8FC4"]), 8))
	mat.set_shader_parameter("staff_main", _v3_list(_hex_list(STAFF_MAIN.slice(0, 3) + COSTUMES.MAIN), 12))
	mat.set_shader_parameter("staff_second", _v3_list(_hex_list(STAFF_SECOND.slice(0, 3) + COSTUMES.SECOND), 12))
	mat.set_shader_parameter("staff_tool", _v3_list(_hex_list(STAFF_TOOL.slice(0, 3) + COSTUMES.TOOL), 12))
	mat.set_shader_parameter("staff_hat", _v3_list(_hex_list(STAFF_HAT.slice(0, 3) + COSTUMES.HAT), 12))
	mat.set_shader_parameter("staff_skin", _v3_list(_hex_list(PackedStringArray(["#FFFFFF", "#FFFFFF", "#FFFFFF"]) + COSTUMES.SKIN), 12))
	mat.set_shader_parameter("fixed_cols", _v3_list(_hex_list(FIXED), 8))


static func _hex_list(hexes: PackedStringArray) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	for h: String in hexes:
		out.append(Color.html(h).srgb_to_linear())
	return out


static func _v3_list(cols: PackedColorArray, count: int) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in count:
		var c: Color = cols[i % cols.size()]
		out.append(Vector3(c.r, c.g, c.b))
	return out


static func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


# Figure meshes -----------------------------------------------------------------

## A vertex code: color slot, body part and show condition.
static func _cc(slot: int, part: int, cond: int = C_ALWAYS) -> Color:
	return Color(float(slot) / 15.0, float(part) / 15.0, float(cond) / 31.0, 1.0)


## A little character about 1.7 m tall, front +Z, feet at the origin: a round
## body, a big head with eyes, swinging arms and legs, and every hair style,
## outfit and prop, shown or hidden per instance. far gives the lighter
## middle zoom version with the same codes (make_tiny_mesh() is the far one).
## costumes false leaves the entertainer costumes out of a staff mesh. fine
## gives the rounder figure for the few riders right in front of the ride
## camera's eye: the same parts and codes, so every look, hair style and hat
## shows the same, with more sides, shoulders, hands and softer hair.
static func make_guest_mesh(staff: bool, far: bool = false, costumes: bool = true, fine: bool = false) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var head_cond: int = C_NOT_COSTUME if staff else C_ALWAYS
	if far:
		_far_body(kit, staff, head_cond, costumes)
		return kit.build(false)
	# Sides round the body, head, hair and hats; the fine figure has about
	# twice as many.
	var ring: int = 12 if fine else 6
	var limb: int = 8 if fine else 4
	# Legs: thighs in pants, shins in pants or skin (shorts, dress), shoes.
	for side: int in [P_LEG_L, P_LEG_R]:
		var x: float = -0.095 if side == P_LEG_L else 0.095
		kit.cylinder(Vector3(x, 0.66, 0.0), Vector3(x, 0.36, 0.0), 0.085, 0.07, limb, _cc(S_PANTS, side), false, false)
		kit.cylinder(Vector3(x, 0.37, 0.0), Vector3(x, 0.07, 0.0), 0.066, 0.055, limb, _cc(S_SHIN, side), false, false)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.045, 0.035)), Vector3(0.06, 0.045, 0.095), _cc(S_SHOE, side), 0.0)
	# A round body, a little flatter front to back.
	var torso: PackedVector2Array = PackedVector2Array([Vector2(0.17, 0.6), Vector2(0.215, 0.82), Vector2(0.18, 1.07), Vector2(0.0, 1.11)])
	if fine:
		# Rounder shoulders and a neck.
		torso = PackedVector2Array([Vector2(0.17, 0.6), Vector2(0.215, 0.82), Vector2(0.205, 0.98), Vector2(0.16, 1.07), Vector2(0.07, 1.11), Vector2(0.06, 1.17), Vector2(0.0, 1.17)])
	kit.lathe(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.8)), Vector3.ZERO), torso, ring, _cc(S_SHIRT, P_BODY), true)
	# Arms: a sleeve and a bare forearm.
	for side: int in [P_ARM_L, P_ARM_R]:
		var sx: float = -1.0 if side == P_ARM_L else 1.0
		kit.cylinder(Vector3(sx * 0.235, 1.06, 0.0), Vector3(sx * 0.26, 0.86, 0.0), 0.062, 0.055, limb, _cc(S_SHIRT, side), false, false)
		kit.cylinder(Vector3(sx * 0.26, 0.87, 0.0), Vector3(sx * 0.27, 0.64, 0.0), 0.05, 0.045, limb, _cc(S_SKIN, side), false, false)
		if fine:
			# A round shoulder and a hand.
			kit.sphere(Vector3(sx * 0.225, 1.05, 0.0), 0.075, _cc(S_SHIRT, side), 8, 5, true)
			kit.sphere(Vector3(sx * 0.272, 0.615, 0.0), 0.052, _cc(S_SKIN, side), 6, 4, true, Vector3(0.8, 1.15, 1.0))
	# The head: big and round, with two dark eyes.
	kit.sphere(Vector3(0.0, 1.36, 0.0), 0.22, _cc(S_SKIN, P_HEAD, head_cond), 14 if fine else 6, 9 if fine else 4, true)
	for sx: float in [-1.0, 1.0]:
		var e: Vector3 = Vector3(sx * 0.075, 1.38, 0.2)
		kit.quad_flat(e + Vector3(-0.026, -0.04, 0.0), e + Vector3(0.026, -0.04, 0.0), e + Vector3(0.026, 0.04, 0.0), e + Vector3(-0.026, 0.04, 0.0), _cc(S_EYE, P_HEAD, head_cond), Vector3.BACK)
	# A small mouth, two pieces meeting in the middle: the shader bends it
	# into a smile or a frown (guest_common.gdshaderinc g_mouth()).
	var mc: Color = _cc(S_EYE, P_HEAD, C_MOUTH)
	for sx2: float in [-1.0, 1.0]:
		var corner: Vector3 = Vector3(sx2 * 0.055, 1.285, 0.176)
		var mid: Vector3 = Vector3(0.0, 1.285, 0.18)
		var lo: Vector3 = Vector3(0.0, -0.009, 0.0)
		if sx2 < 0.0:
			kit.quad_flat(corner + lo, mid + lo, mid - lo, corner - lo, mc, Vector3.BACK)
		else:
			kit.quad_flat(mid + lo, corner + lo, corner - lo, mid - lo, mc, Vector3.BACK)
	# Hair: a cap of hair for everyone, plus long hair or a bun.
	_hair_cap(kit, _cc(S_HAIR, P_HEAD, head_cond), 14 if fine else 6, 0.24 if fine else 0.262, 7 if fine else 4, true)
	if fine:
		_hair_locks(kit, _cc(S_HAIR, P_HEAD, head_cond), 0.24)
	if staff:
		_staff_props(kit, costumes)
		return kit.build(false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.22, -0.17 if fine else -0.16)), Vector3(0.2, 0.19, 0.07), _cc(S_HAIR, P_HEAD, C_LONG), 0.06 if fine else 0.0)
	kit.sphere(Vector3(0.0, 1.62, -0.1), 0.1, _cc(S_HAIR, P_HEAD, C_BUN), 10 if fine else 4, 6 if fine else 3, true)
	# A cap with a brim (with a rounded crown on the fine figure).
	var cap: PackedVector2Array = PackedVector2Array([Vector2(0.245, 0.0), Vector2(0.2, 0.12), Vector2(0.0, 0.12)])
	if fine:
		cap = PackedVector2Array([Vector2(0.245, 0.0), Vector2(0.21, 0.09), Vector2(0.13, 0.135), Vector2(0.0, 0.145)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.49, -0.03)), cap, ring, _cc(S_ACCENT, P_HEAD, C_CAP), true)
	kit.quad_flat(Vector3(-0.15, 1.52, 0.14), Vector3(0.15, 1.52, 0.14), Vector3(0.15, 1.5, 0.38), Vector3(-0.15, 1.5, 0.38), _cc(S_ACCENT, P_HEAD, C_CAP), Vector3.UP)
	# A dress over the thighs.
	kit.cylinder(Vector3(0.0, 0.72, 0.0), Vector3(0.0, 0.3, 0.0), 0.19, 0.33, ring, _cc(S_SHIRT, P_BODY, C_DRESS), false, true)
	# A balloon on a string, held up in the left hand.
	kit.sphere(Vector3(-0.32, 2.32, 0.22), 0.2, _cc(S_ACCENT, P_BALLOON, C_BALLOON), 5, 4, true, Vector3(1.0, 1.15, 1.0))
	kit.cylinder(Vector3(-0.29, 0.78, 0.25), Vector3(-0.32, 2.1, 0.22), 0.01, 0.01, 3, _cc(S_WHITE, P_BALLOON, C_BALLOON), false, false)
	# A backpack, and food or a drink in the right hand.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.92, -0.19)), Vector3(0.14, 0.16, 0.07), _cc(S_ACCENT, P_BODY, C_BACKPACK), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.27, 0.6, 0.06)), Vector3(0.045, 0.07, 0.045), _cc(S_WHITE, P_ARM_R, C_HOLDING), 0.0)
	_extras(kit, ring)
	return kit.build(false)


## Things a guest may have: an umbrella up in the rain, a hat from the hat
## shop, and the VIP's top hat, grand coat and gold star. sides: 6, or 12 for
## the fine rider.
static func _extras(kit: MeshKit, sides: int = 6) -> void:
	# The umbrella: a wide canopy over the head on a pole in the right hand.
	# Only the faces the camera sees from above are built: these are on
	# every guest, so each triangle counts.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.1, 1.86, 0.08)), PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.0, 0.26)]), 6, _cc(S_ACCENT, P_BODY, C_UMBRELLA), false)
	kit.cylinder(Vector3(0.24, 0.95, 0.2), Vector3(0.1, 2.14, 0.08), 0.015, 0.015, 3, _cc(S_SHOE, P_BODY, C_UMBRELLA), false, false)
	# A bought hat: a round sun hat in the accent color.
	var head: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, -0.02))
	var hat: PackedVector2Array = PackedVector2Array([Vector2(0.36, 0.0), Vector2(0.2, 0.02), Vector2(0.18, 0.16), Vector2(0.0, 0.16)])
	if sides > 6:
		hat = PackedVector2Array([Vector2(0.36, 0.0), Vector2(0.2, 0.02), Vector2(0.185, 0.11), Vector2(0.13, 0.165), Vector2(0.0, 0.18)])
	kit.lathe(head, hat, 5 if sides <= 6 else sides, _cc(S_ACCENT, P_HEAD, C_BOUGHT_HAT), false)
	# The VIP: a tall top hat with a gold band, a long coat and a gold star.
	kit.lathe(head, PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.19, 0.03), Vector2(0.19, 0.36), Vector2(0.0, 0.36)]), sides, _cc(S_EYE, P_HEAD, C_VIP), false)
	kit.lathe(head, PackedVector2Array([Vector2(0.2, 0.05), Vector2(0.2, 0.11)]), sides, _cc(S_BELLY, P_HEAD, C_VIP), false)
	kit.cylinder(Vector3(0.0, 1.09, 0.0), Vector3(0.0, 0.32, 0.0), 0.235, 0.31, sides, _cc(S_COAT, P_BODY, C_VIP), false, false)
	_vip_star(kit, Vector3(0.0, 2.45, 0.0), 0.22)


## The VIP's gold star: two crossed flat stars, so it reads from every side.
static func _vip_star(kit: MeshKit, at: Vector3, r: float) -> void:
	var col: Color = _cc(S_BELLY, P_BALLOON, C_VIP)
	for yaw: float in [0.0, PI * 0.5]:
		var b: Basis = Basis(Vector3.UP, yaw)
		var ring: PackedVector2Array = MeshKit.star_outline(r, r * 0.45, 5)
		for i: int in ring.size():
			var p: Vector2 = ring[i]
			var q: Vector2 = ring[(i + 1) % ring.size()]
			var a3: Vector3 = at + b * Vector3(p.x, p.y, 0.0)
			var b3: Vector3 = at + b * Vector3(q.x, q.y, 0.0)
			var n: Vector3 = b * Vector3(0, 0, 1)
			kit.tri_flat(at, a3, b3, col, n)
			kit.tri_flat(at, a3, b3, col, -n)


## Job props. Handyman: a sun hat and a broom that sweeps as he walks.
## Mechanic: a hard hat, a tool belt and a tool box. Security: a peaked cap,
## dark glasses and a badge. Entertainer: a costume head with tall floppy
## ears, a big belly patch and a round tail.
static func _staff_props(kit: MeshKit, costumes: bool = true) -> void:
	# Handyman.
	kit.cylinder(Vector3(0.0, 1.5, -0.02), Vector3(0.0, 1.53, -0.02), 0.4, 0.38, 8, _cc(S_HAT, P_HEAD, C_HANDYMAN), true, false)
	kit.cylinder(Vector3(0.0, 1.53, -0.02), Vector3(0.0, 1.66, -0.02), 0.22, 0.18, 6, _cc(S_HAT, P_HEAD, C_HANDYMAN), true, false)
	kit.cylinder(Vector3(0.3, 1.0, 0.08), Vector3(0.4, 0.08, 0.55), 0.02, 0.02, 4, _cc(S_WOOD, P_ARM_R, C_BROOM), false, false)
	kit.box(Transform3D(Basis(Vector3.UP, 0.15), Vector3(0.4, 0.06, 0.56)), Vector3(0.17, 0.05, 0.06), _cc(S_TOOL, P_ARM_R, C_BROOM), 0.0)
	# Mechanic.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.43, -0.01)), PackedVector2Array([Vector2(0.27, 0.0), Vector2(0.25, 0.1), Vector2(0.17, 0.22), Vector2(0.0, 0.26)]), 6, _cc(S_HAT, P_HEAD, C_MECHANIC), true)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 0.0)), Vector3(0.22, 0.045, 0.18), _cc(S_SHOE, P_BODY, C_MECHANIC), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.3, 0.5, 0.05)), Vector3(0.075, 0.09, 0.17), _cc(S_TOOL, P_ARM_R, C_MECHANIC), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.3, 0.62, 0.05)), Vector3(0.015, 0.03, 0.08), _cc(S_METAL, P_ARM_R, C_MECHANIC), 0.0)
	# Security.
	kit.cylinder(Vector3(0.0, 1.5, -0.02), Vector3(0.0, 1.64, -0.02), 0.22, 0.26, 6, _cc(S_HAT, P_HEAD, C_SECURITY), true, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.52, 0.24)), Vector3(0.14, 0.015, 0.08), _cc(S_SHOE, P_HEAD, C_SECURITY), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.59, 0.21)), Vector3(0.05, 0.04, 0.03), _cc(S_TOOL, P_HEAD, C_SECURITY), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.39, 0.205)), Vector3(0.13, 0.035, 0.015), _cc(S_EYE, P_HEAD, C_SECURITY), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.09, 0.98, 0.17)), Vector3(0.045, 0.05, 0.02), _cc(S_TOOL, P_BODY, C_SECURITY), 0.0)
	# Entertainer: nine costumes, picked by look bits 9 to 12 (costume_rig.gd).
	if costumes:
		COSTUMES.add_near(kit)


## How far the hair cap tips back: its edge runs from the forehead in front
## over the ears to the nape behind.
const HAIR_TILT: float = deg_to_rad(40.0)
## The head's middle, which the hair cap and the locks are built round.
const HEAD_AT: Vector3 = Vector3(0.0, 1.36, -0.01)


## The hair over the head: a shell of radius r round the head, from its top
## down to a little past the middle, tipped back by HAIR_TILT. So the back of
## the head is hair down to the nape, the sides down to the ears, and the
## face stays clear. Built from the bottom edge up, so it faces out.
static func _hair_cap(kit: MeshKit, col: Color, sides: int, r: float, rings: int, smooth: bool) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in rings + 1:
		var phi: float = deg_to_rad(100.0) * (1.0 - float(j) / float(rings))
		prof.append(Vector2(r * sin(phi), r * cos(phi)))
	kit.lathe(Transform3D(Basis(Vector3.RIGHT, -HAIR_TILT), HEAD_AT), prof, sides, col, smooth)


## Shape for the fine hair cap seen from behind, so the big round head is
## not one smooth ball: five low strands lying over the back of the head
## from the crown down, and short locks along the back edge that hang
## toward the neck.
static func _hair_locks(kit: MeshKit, col: Color, r: float) -> void:
	var tilt: Basis = Basis(Vector3.RIGHT, -HAIR_TILT)
	for k: int in 5:
		var a: float = deg_to_rad(180.0 + 30.0 * float(k - 2))
		var phi: float = deg_to_rad(58.0)
		var d: Vector3 = tilt * Vector3(sin(phi) * sin(a), cos(phi), sin(phi) * cos(a))
		var t: Vector3 = tilt * Vector3(cos(phi) * sin(a), -sin(phi), cos(phi) * cos(a))
		var side: Vector3 = d.cross(t).normalized()
		kit.sphere(HEAD_AT + d * r * 0.985, 1.0, col, 6, 4, true, Vector3(0.034, 0.13, 0.028), Basis(side, t, d))
	var edge: float = deg_to_rad(100.0)
	for k: int in 7:
		var a: float = deg_to_rad(120.0 + 20.0 * float(k))
		var dir: Vector3 = tilt * Vector3(sin(edge) * sin(a), cos(edge), sin(edge) * cos(a))
		var top: Vector3 = HEAD_AT + dir * r * 0.96 + Vector3(0.0, 0.05, 0.0)
		var tip: Vector3 = HEAD_AT + dir * r * 0.93 - Vector3(0.0, 0.06 + 0.02 * float(k % 2), 0.0)
		kit.cylinder(top, tip, 0.045, 0.008, 5, col, false, true)


## The far figure: block legs, a body, a ball head with hair and the big
## props, with the same codes as the near mesh.
static func _far_body(kit: MeshKit, staff: bool, head_cond: int, costumes: bool = true) -> void:
	for side: int in [P_LEG_L, P_LEG_R]:
		var x: float = -0.095 if side == P_LEG_L else 0.095
		kit.cylinder(Vector3(x, 0.64, 0.0), Vector3(x, 0.04, 0.0), 0.08, 0.065, 4, _cc(S_SHIN, side), false, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.2, 0.58), Vector2(0.17, 1.1), Vector2(0.0, 1.12)]), 5, _cc(S_SHIRT, P_BODY), false)
	for side: int in [P_ARM_L, P_ARM_R]:
		var sx: float = -1.0 if side == P_ARM_L else 1.0
		kit.cylinder(Vector3(sx * 0.24, 1.05, 0.0), Vector3(sx * 0.27, 0.66, 0.0), 0.06, 0.05, 3, _cc(S_SHIRT, side), false, false)
	kit.sphere(Vector3(0.0, 1.36, 0.0), 0.22, _cc(S_SKIN, P_HEAD, head_cond), 5, 3, false)
	_hair_cap(kit, _cc(S_HAIR, P_HEAD, head_cond), 5, 0.27, 3, false)
	for sx: float in [-1.0, 1.0]:
		var e: Vector3 = Vector3(sx * 0.075, 1.37, 0.205)
		kit.quad_flat(e + Vector3(-0.03, -0.045, 0.0), e + Vector3(0.03, -0.045, 0.0), e + Vector3(0.03, 0.045, 0.0), e + Vector3(-0.03, 0.045, 0.0), _cc(S_EYE, P_HEAD, head_cond), Vector3.BACK)
	if staff:
		kit.cylinder(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 1.6, 0.0), 0.3, 0.2, 5, _cc(S_HAT, P_HEAD, C_HANDYMAN), true, false)
		kit.cylinder(Vector3(0.0, 1.45, 0.0), Vector3(0.0, 1.66, 0.0), 0.26, 0.15, 5, _cc(S_HAT, P_HEAD, C_MECHANIC), true, false)
		kit.cylinder(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 1.64, 0.0), 0.22, 0.26, 5, _cc(S_HAT, P_HEAD, C_SECURITY), true, false)
		if costumes:
			COSTUMES.add_mid(kit)
		return
	kit.cylinder(Vector3(0.0, 0.72, 0.0), Vector3(0.0, 0.3, 0.0), 0.19, 0.33, 5, _cc(S_SHIRT, P_BODY, C_DRESS), false, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.49, -0.03)), PackedVector2Array([Vector2(0.245, 0.0), Vector2(0.2, 0.11), Vector2(0.0, 0.11)]), 5, _cc(S_ACCENT, P_HEAD, C_CAP), false)
	kit.sphere(Vector3(-0.32, 2.32, 0.22), 0.2, _cc(S_ACCENT, P_BALLOON, C_BALLOON), 5, 3, false, Vector3(1.0, 1.15, 1.0))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.1, 1.86, 0.08)), PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.0, 0.26)]), 5, _cc(S_ACCENT, P_BODY, C_UMBRELLA), false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, -0.02)), PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.18, 0.03), Vector2(0.18, 0.36), Vector2(0.0, 0.36)]), 5, _cc(S_EYE, P_HEAD, C_VIP), false)
	kit.cylinder(Vector3(0.0, 1.09, 0.0), Vector3(0.0, 0.32, 0.0), 0.235, 0.31, 5, _cc(S_COAT, P_BODY, C_VIP), false, false)
	kit.cylinder(Vector3(0.0, 1.5, -0.02), Vector3(0.0, 1.58, -0.02), 0.34, 0.2, 4, _cc(S_ACCENT, P_HEAD, C_BOUGHT_HAT), false, false)
	# Far away the VIP's star is a bright gold gem.
	kit.sphere(Vector3(0.0, 2.45, 0.0), 0.26, _cc(S_BELLY, P_BALLOON, C_VIP), 4, 2, false)


## The figure far out, where it is a dozen pixels tall: block legs, a body,
## a head with hair, and the props that read from afar (balloon, umbrella,
## dress, the VIP's hat and star, staff hats). Same codes as the others.
static func make_tiny_mesh(staff: bool, costumes: bool = true) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var head_cond: int = C_NOT_COSTUME if staff else C_ALWAYS
	for side: int in [P_LEG_L, P_LEG_R]:
		var x: float = -0.095 if side == P_LEG_L else 0.095
		kit.cylinder(Vector3(x, 0.64, 0.0), Vector3(x, 0.04, 0.0), 0.085, 0.07, 3, _cc(S_SHIN, side), false, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.2, 0.58), Vector2(0.18, 1.1), Vector2(0.0, 1.13)]), 4, _cc(S_SHIRT, P_BODY), false, PI * 0.25)
	kit.sphere(Vector3(0.0, 1.36, 0.0), 0.22, _cc(S_SKIN, P_HEAD, head_cond), 4, 3, false)
	_hair_cap(kit, _cc(S_HAIR, P_HEAD, head_cond), 4, 0.28, 2, false)
	if staff:
		kit.cylinder(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 1.6, 0.0), 0.3, 0.2, 4, _cc(S_HAT, P_HEAD, C_HANDYMAN), false, false)
		kit.cylinder(Vector3(0.0, 1.45, 0.0), Vector3(0.0, 1.66, 0.0), 0.26, 0.15, 4, _cc(S_HAT, P_HEAD, C_MECHANIC), false, false)
		kit.cylinder(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 1.64, 0.0), 0.22, 0.26, 4, _cc(S_HAT, P_HEAD, C_SECURITY), false, false)
		if costumes:
			COSTUMES.add_far(kit)
		return kit.build(false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.33, 0.3), Vector2(0.19, 0.72)]), 4, _cc(S_SHIRT, P_BODY, C_DRESS), false, PI * 0.25)
	kit.sphere(Vector3(-0.32, 2.32, 0.22), 0.22, _cc(S_ACCENT, P_BALLOON, C_BALLOON), 4, 2, false, Vector3(1.0, 1.15, 1.0))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.1, 1.86, 0.08)), PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.0, 0.26)]), 4, _cc(S_ACCENT, P_BODY, C_UMBRELLA), false, PI * 0.25)
	kit.cylinder(Vector3(0.0, 1.5, -0.02), Vector3(0.0, 1.86, -0.02), 0.22, 0.18, 4, _cc(S_EYE, P_HEAD, C_VIP), false, false)
	kit.sphere(Vector3(0.0, 2.45, 0.0), 0.28, _cc(S_BELLY, P_BALLOON, C_VIP), 4, 2, false)
	return kit.build(false)


## The guest's shadow at middle zoom, where a guest is a few dozen pixels
## tall and its shadow a soft blot: legs that walk, a body, a head, and the
## props whose shadow reads (umbrella, balloon, dress). About half the far
## figure's triangles; same codes, so the guest shader moves and hides it
## the same way.
static func make_shadow_mesh() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	for side: int in [P_LEG_L, P_LEG_R]:
		var x: float = -0.095 if side == P_LEG_L else 0.095
		kit.cylinder(Vector3(x, 0.64, 0.0), Vector3(x, 0.04, 0.0), 0.085, 0.07, 3, _cc(S_SHIN, side), false, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.2, 0.58), Vector2(0.18, 1.1), Vector2(0.0, 1.13)]), 4, _cc(S_SHIRT, P_BODY), false, PI * 0.25)
	kit.sphere(Vector3(0.0, 1.38, 0.0), 0.24, _cc(S_SKIN, P_HEAD, C_ALWAYS), 4, 2, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.33, 0.3), Vector2(0.19, 0.72)]), 4, _cc(S_SHIRT, P_BODY, C_DRESS), false, PI * 0.25)
	kit.sphere(Vector3(-0.32, 2.32, 0.22), 0.22, _cc(S_ACCENT, P_BALLOON, C_BALLOON), 4, 2, false, Vector3(1.0, 1.15, 1.0))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.1, 1.86, 0.08)), PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.0, 0.26)]), 4, _cc(S_ACCENT, P_BODY, C_UMBRELLA), false, PI * 0.25)
	return kit.build(false)


## The rider: the guest figure itself. The rider shader folds it into a
## seated pose with its hips at the seat, facing -Z.
static func make_rider_mesh() -> ArrayMesh:
	return make_guest_mesh(false)


## The pose last written for a guest (0 walk, 1 sit, 2 hidden), or -1 when it
## has no slot. For tests and debugging.
func pose_of(guest_id: int) -> int:
	var bin: int = _bin_of.get(guest_id, -1)
	if bin < 0 or _bins[bin] == null or not _bins[bin].slot_of.has(guest_id):
		return -1
	var layer: _Layer = _bins[bin]
	return layer.pose[layer.slot_of[guest_id]]


## How many guest slots each bin draws now, and how many bins are on screen,
## for checks: [bins in use, slots in all bins].
func bin_counts() -> Vector2i:
	var used: int = 0
	var bins: int = 0
	for layer: _Layer in _bins:
		if layer != null:
			bins += 1
			used += layer.used
	return Vector2i(bins, used)
