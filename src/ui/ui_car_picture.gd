# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCarPicture
extends SubViewportContainer
## A small picture of the front car of one train look, in its own world, lit
## like day whatever the park's clock (ModelStyle.picture()). It draws once.

const Looks = preload("res://src/models/trains/registry.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")

var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_cam.near = 0.5
	_cam.far = 100.0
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


## Shows the front car of a look (a train look id) of this ride definition.
## False when the car could not be built.
func show_look(def: RideDef, look_id: String) -> bool:
	for child: Node in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	var look: Dictionary = Looks.resolve_ride(def, look_id)
	var made: Dictionary = TrainCars.build(look, TrainCars.FRONT, 2)
	var mesh: ArrayMesh = made.get("mesh") as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0:
		return false
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = ModelStyle.picture()
	_holder.add_child(mi)
	var box: AABB = mesh.get_aabb()
	var middle: Vector3 = box.get_center()
	var reach: float = maxf(box.size.length() * 0.46, 0.8)
	# From the front and a little above, turned so the side shows.
	var yaw: float = deg_to_rad(-35.0)
	var pitch: float = deg_to_rad(-24.0)
	var basis: Basis = Basis.from_euler(Vector3(pitch, yaw, 0.0))
	_cam.transform = Transform3D(basis, middle + basis * Vector3(0.0, 0.0, 30.0))
	_cam.size = reach * 2.0
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true
