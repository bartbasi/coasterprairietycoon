# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ModelPreview
extends SubViewportContainer
## One model drawn in a panel, at the park camera's angle, with the player's
## colors: for the paint panel and any other screen that shows one ride,
## stall or scenery item. Put it in a container like any Control and call
## set_model(). set_paint() changes the colors at once: nothing is built
## again, the meshes are the ones the park draws. It draws only when
## something changes (one frame), so a still panel costs nothing.
##
##   var p := ModelPreview.new()
##   p.custom_minimum_size = Vector2(320, 240)
##   panel.add_child(p)
##   p.set_model(def.model, def.model_params, ride.paint)
##   ...
##   p.set_paint(new_paint)   # a swatch was tapped
##
## It always shows broad day (ModelStyle.picture()), so the colors can be
## judged at night, in rain and in a park with tunnels.

const ModelCacheScript = preload("res://src/render/model_cache.gd")

## Turned so the front shows, like a fresh build in the park.
const YAW_DEG: float = 45.0

var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D
var _cache: RefCounted
var _model: ModelResult
var _meshes: Array[MeshInstance3D] = []
var _code: float = 0.0
var _box: AABB = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))


func _init() -> void:
	stretch = true
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_holder = Node3D.new()
	_vp.add_child(_holder)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 1.0
	_cam.far = 400.0
	_vp.add_child(_cam)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color.html(ModelStyle.SUN)
	sun.light_energy = ModelStyle.SUN_ENERGY
	var elev: float = deg_to_rad(ModelStyle.SUN_ELEVATION)
	var az: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	var dir: Vector3 = Vector3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az))
	sun.transform = Transform3D(Basis.IDENTITY, Vector3.ZERO).looking_at(-dir, Vector3.UP)
	_vp.add_child(sun)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	_vp.add_child(world)
	resized.connect(_on_resized)


## Shows a model (ModelRegistry id and params, as in the definition) with
## these colors: four PaintPalette indices, -1 for the model's own color, or
## empty for all its own colors. False when no builder knows the model (a
## box shows).
func set_model(model_id: String, params: Dictionary, paint: PackedInt32Array = PackedInt32Array()) -> bool:
	if _cache == null:
		_cache = ModelCacheScript.new(ModelStyle.new())
	for child: Node in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	_meshes.clear()
	_model = _cache.call("get_model", model_id, params, Vector3(3.0, 3.0, 3.0)) as ModelResult
	_box = _fill(_model)
	_frame(_box)
	_code = -1.0
	set_paint(paint)
	_redraw()
	return not bool(_cache.call("is_missing", model_id))


## The player's colors, at once. Same values as set_model().
func set_paint(paint: PackedInt32Array) -> void:
	var code: float = ModelStyle.paint_code(paint)
	if _model == null or code == _code:
		return
	_code = code
	for mi: MeshInstance3D in _meshes:
		mi.set_instance_shader_parameter("paint_code", code)
		mi.set_instance_shader_parameter("paint_lum", _model.paint_lum)
	_redraw()


## True when the shown model has parts the player can paint.
func paintable() -> bool:
	return _model != null and _model.painted()


## The shown model's paint code (ModelStyle.paint_code()), for checks.
func paint_code() -> float:
	return maxf(_code, 0.0)


func _on_resized() -> void:
	_frame(_box)
	_redraw()


## Adds a node next to the model, in the model's own units (a sign's board,
## for one). It goes when set_model() is called again. The picture is drawn
## again. Returns false for a null node.
func add_prop(node: Node3D) -> bool:
	if node == null:
		return false
	_holder.add_child(node)
	_redraw()
	return true


func _redraw() -> void:
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## The model's nodes, parts at rest. Returns the box around them.
func _fill(result: ModelResult) -> AABB:
	var box: AABB = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	if result == null:
		return box
	var base: MeshInstance3D = MeshInstance3D.new()
	base.mesh = result.mesh
	base.material_override = ModelStyle.picture()
	_holder.add_child(base)
	_meshes.append(base)
	if result.mesh != null:
		box = result.mesh.get_aabb()
	var holders: Array[Node3D] = []
	var world: Array[Transform3D] = []
	for i: int in result.parts.size():
		var part: Dictionary = result.parts[i]
		var holder: Node3D = Node3D.new()
		var pivot: Transform3D = part.get("pivot", Transform3D.IDENTITY)
		holder.transform = pivot
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = part.get("mesh") as ArrayMesh
		mi.material_override = ModelStyle.picture()
		holder.add_child(mi)
		_meshes.append(mi)
		holders.append(holder)
		var parent: int = int(part.get("parent", -1))
		var xf: Transform3D = pivot
		if parent >= 0 and parent < i:
			xf = world[parent] * pivot
			holders[parent].add_child(holder)
		else:
			_holder.add_child(holder)
		world.append(xf)
		if mi.mesh != null:
			box = box.merge(xf * mi.mesh.get_aabb())
	return box


## Aims the camera at the box at the park's angle and fits it in the view.
func _frame(box: AABB) -> void:
	var pitch: float = deg_to_rad(CameraRig.PITCH_DEG)
	var yaw: float = deg_to_rad(YAW_DEG)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	var center: Vector3 = box.get_center()
	var xf: Transform3D = Transform3D(Basis.IDENTITY, center + back * 120.0).looking_at(center, Vector3.UP)
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for i: int in 8:
		var p: Vector3 = box.get_endpoint(i) - center
		var q: Vector2 = Vector2(p.dot(xf.basis.x), p.dot(xf.basis.y))
		lo = lo.min(q)
		hi = hi.max(q)
	var mid: Vector2 = (lo + hi) * 0.5
	xf.origin += xf.basis.x * mid.x + xf.basis.y * mid.y
	_cam.transform = xf
	var aspect: float = 4.0 / 3.0
	if size.y > 1.0:
		aspect = size.x / size.y
	_cam.size = maxf(hi.y - lo.y, (hi.x - lo.x) / aspect) * 1.06 + 0.1
