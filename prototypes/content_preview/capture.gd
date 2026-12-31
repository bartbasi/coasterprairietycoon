# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Renders one screenshot per content model. Run from the repo root with a real
## window (not headless):
##     godot --path . -s res://prototypes/content_preview/capture.gd -- --ids=carousel,burger_stall
## With no --ids it renders every model the three registries know. Each model
## gets two PNGs in docs/art/beta/models/: at rest and in a mid animation pose.
## Options: --yaw=45 (degrees), --size=700 (pixels).

const OUT_DIR: String = "res://docs/art/beta/models/"
const RIDE_IDS: Array[String] = ["carousel", "spinning_cups", "swinging_ship", "rocket_tower", "freefall_tower", "looping_ship", "great_pendulum", "flip_gondola", "rising_ring", "twisting_arm", "swing_tower", "spin_drum", "motion_simulator", "big_wheel", "observation_tower", "bumper_cars", "haunted_house", "fun_house", "hedge_maze", "mini_golf", "spiral_slide", "cinema_3d", "circus_tent", "bumper_boats"]
const STALL_IDS: Array[String] = ["burger_stall", "pizza_stall", "hotdog_stall", "fries_stall", "chicken_stall", "noodle_stall", "taco_stall", "popcorn_stall", "cotton_candy_stall", "ice_cream_stall", "donut_stall", "pretzel_stall", "candy_apple_stall", "soft_drink_stall", "lemonade_stall", "coffee_stall", "hot_chocolate_stall", "balloon_shop", "hat_shop", "tshirt_shop", "plush_shop", "sunglasses_shop", "info_kiosk", "photo_booth", "restroom", "first_aid", "cash_machine"]
const SCENERY_IDS: Array[String] = ["tree_oak", "tree_pine", "tree_birch", "tree_maple", "bush_round", "hedge", "flower_bed", "rose_bed", "rock_small", "rock_large", "fence_plain", "fence_picket", "bench", "litter_bin", "lamp", "statue_plain", "wall_brick", "roof_flat", "fountain_small", "fountain_large", "fountain_jets", "planter", "lily_pads", "pier_post", "queue_screen", "launch_pad"]

var _ids: Array[String] = []
var _yaw: float = 45.0
var _size: int = 700
var _first: bool = true


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ids="):
			for part: String in arg.trim_prefix("--ids=").split(","):
				_ids.append(part)
		elif arg.begins_with("--yaw="):
			_yaw = float(arg.trim_prefix("--yaw="))
		elif arg.begins_with("--size="):
			_size = int(arg.trim_prefix("--size="))
	if _ids.is_empty():
		_ids.append_array(RIDE_IDS)
		_ids.append_array(STALL_IDS)
		_ids.append_array(SCENERY_IDS)
	_run()


func _build(id: String, style: ModelStyle) -> ModelResult:
	var r: ModelResult = RideModels.build(id, {}, style)
	if r == null:
		r = StallModels.build(id, {}, style)
	if r == null:
		r = SceneryModels.build(id, {}, style)
	return r


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var style: ModelStyle = ModelStyle.new()
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(_size, _size)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var scene: Node3D = Node3D.new()
	vp.add_child(scene)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 1.0
	cam.far = 400.0
	scene.add_child(cam)
	cam.current = true
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var el: float = deg_to_rad(ModelStyle.SUN_ELEVATION)
	var az: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	var to_sun: Vector3 = Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))
	sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	sun.light_color = Color.html(ModelStyle.SUN)
	sun.light_energy = ModelStyle.SUN_ENERGY
	sun.shadow_enabled = true
	scene.add_child(sun)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.html(ModelStyle.SKY_TOP)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.html(ModelStyle.SHADE)
	env.ambient_light_energy = ModelStyle.SHADE_ENERGY
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var report: PackedStringArray = PackedStringArray()
	for id: String in _ids:
		var res: ModelResult = _build(id, style)
		if res == null:
			print("no model: ", id)
			continue
		report.append("%s: %d triangles, %d parts, %d seats" % [id, res.triangles, res.parts.size(), res.seats.size()])
		for pose: int in 2:
			if pose == 1 and res.parts.is_empty():
				continue
			var holder: Node3D = Node3D.new()
			scene.add_child(holder)
			var box: AABB = _fill(holder, res, style, pose == 1)
			await _shoot(vp, cam, box, OUT_DIR + id + ("_pose" if pose == 1 else "") + ".png")
			holder.queue_free()
	for line: String in report:
		print(line)
	quit(0)


## Puts the model under holder. With posed set, every animator is moved to a
## sample pose. Returns the box that holds the model.
func _fill(holder: Node3D, res: ModelResult, style: ModelStyle, posed: bool) -> AABB:
	var box: AABB = AABB(Vector3(-2.0, 0.0, -2.0), Vector3(4.0, 0.1, 4.0))
	var ground: MeshKit = MeshKit.new()
	ground.block(Vector3(-30.0, -0.6, -30.0), Vector3(30.0, 0.0, 30.0), style.color("grass"))
	var gi: MeshInstance3D = MeshInstance3D.new()
	gi.mesh = ground.build(false)
	gi.material_override = style.material_plain()
	holder.add_child(gi)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = res.mesh
	mi.material_override = style.material()
	holder.add_child(mi)
	box = box.merge(res.mesh.get_aabb())
	var world: Array[Transform3D] = []
	for i: int in res.parts.size():
		var part: Dictionary = res.parts[i]
		var xf: Transform3D = part["pivot"]
		if posed:
			var amt: float = float(part["amount"])
			var axis: Vector3 = part["axis"]
			match str(part["anim"]):
				"spin":
					xf = xf * Transform3D(Basis(axis, 0.8), Vector3.ZERO)
				"swing":
					xf = xf * Transform3D(Basis(axis, amt * 0.8), Vector3.ZERO)
				"bob":
					xf = xf.translated_local(axis * amt * (1.0 if float(part["phase"]) < 0.25 else -1.0))
		var parent: int = int(part["parent"])
		if parent >= 0:
			xf = world[parent] * xf
		world.append(xf)
		var pi: MeshInstance3D = MeshInstance3D.new()
		pi.mesh = part["mesh"]
		pi.transform = xf
		pi.material_override = style.material()
		holder.add_child(pi)
		box = box.merge(xf * (part["mesh"] as ArrayMesh).get_aabb())
	return box


func _shoot(vp: SubViewport, cam: Camera3D, box: AABB, path: String) -> void:
	var yaw: float = deg_to_rad(_yaw)
	var pitch: float = deg_to_rad(33.0)
	var center: Vector3 = box.get_center()
	var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var extent: float = box.size.length()
	cam.look_at_from_position(center + dir * 120.0, center, Vector3.UP)
	cam.size = maxf(extent * 1.0, 6.0)
	for i: int in (30 if _first else 6):
		await RenderingServer.frame_post_draw
	_first = false
	var img: Image = vp.get_texture().get_image()
	img.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))
