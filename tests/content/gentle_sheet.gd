# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Renders gentle ride models from the game camera angle, at rest and in a mid
## animation pose, on grass. Not a test (the name does not start with test_).
## Run with a real window, through the lock script:
##     bash scripts/gpu.sh 240 --path . --resolution 700x700 -s res://tests/content/gentle_sheet.gd -- --ids=carousel,spinning_cups
## Options: --yaw=45 (degrees), --size=700, --zoom=1.0 (smaller is closer),
## --pitch=33, --seats (draw a marker at every seat), --night, --suffix=_x,
## --pose=0 (rest only), --pose=1 (posed only). Files go to docs/art/beta/models/.

const OUT_DIR: String = "res://docs/art/beta/models/"

var _ids: Array[String] = []
var _yaw: float = 45.0
var _pitch: float = 33.0
var _size: int = 700
var _zoom: float = 1.0
var _seats: bool = false
var _suffix: String = ""
var _pose_only: int = -1
var _first: bool = true


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ids="):
			for part: String in arg.trim_prefix("--ids=").split(","):
				_ids.append(part)
		elif arg.begins_with("--yaw="):
			_yaw = float(arg.trim_prefix("--yaw="))
		elif arg.begins_with("--pitch="):
			_pitch = float(arg.trim_prefix("--pitch="))
		elif arg.begins_with("--size="):
			_size = int(arg.trim_prefix("--size="))
		elif arg.begins_with("--zoom="):
			_zoom = float(arg.trim_prefix("--zoom="))
		elif arg.begins_with("--suffix="):
			_suffix = arg.trim_prefix("--suffix=")
		elif arg.begins_with("--pose="):
			_pose_only = int(arg.trim_prefix("--pose="))
		elif arg == "--seats":
			_seats = true
		elif arg == "--night":
			ModelStyle.set_night(1.0)
	if _ids.is_empty():
		_ids.append_array(["carousel", "spinning_cups", "big_wheel", "observation_tower", "bumper_cars", "haunted_house", "fun_house", "hedge_maze", "mini_golf", "spiral_slide", "cinema_3d", "circus_tent", "bumper_boats"])
	_run()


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
	env.background_color = Color.html("#4DB7F5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.html(ModelStyle.SHADE)
	env.ambient_light_energy = ModelStyle.SHADE_ENERGY
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var report: PackedStringArray = PackedStringArray()
	for id: String in _ids:
		var res: ModelResult = RideModels.build(id, {}, style)
		if res == null:
			print("no model: ", id)
			continue
		report.append("%s: %d triangles, %d parts, %d seats" % [id, res.triangles, res.parts.size(), res.seats.size()])
		for pose: int in 2:
			if _pose_only >= 0 and pose != _pose_only:
				continue
			if pose == 1 and res.parts.is_empty():
				continue
			var holder: Node3D = Node3D.new()
			scene.add_child(holder)
			var box: AABB = _fill(holder, res, style, pose == 1)
			await _shoot(vp, cam, box, OUT_DIR + id + ("_pose" if pose == 1 else "") + _suffix + ".png")
			holder.queue_free()
	for line: String in report:
		print(line)
	quit(0)


func _fill(holder: Node3D, res: ModelResult, style: ModelStyle, posed: bool) -> AABB:
	var box: AABB = AABB(Vector3(-6.0, 0.0, -6.0), Vector3(12.0, 0.1, 12.0))
	var ground: MeshKit = MeshKit.new()
	ground.block(Vector3(-40.0, -0.6, -40.0), Vector3(40.0, 0.0, 40.0), GentleUtil.c("grass"))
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
					xf = xf * Transform3D(Basis(axis.normalized(), 0.8 * signf(float(part["speed"]))), Vector3.ZERO)
				"swing":
					xf = xf * Transform3D(Basis(axis.normalized(), amt * 0.8), Vector3.ZERO)
				"bob", "slide":
					xf = xf.translated_local(axis * amt * (1.0 if float(part["phase"]) < 0.25 else -1.0))
				"lift":
					xf = xf.translated_local(axis * amt * 0.7)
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
	if _seats:
		var mk: MeshKit = MeshKit.new()
		mk.sphere(Vector3.ZERO, 0.18, Color(1.0, 0.0, 1.0), 6, 4)
		mk.block(Vector3(-0.03, -0.03, -0.6), Vector3(0.03, 0.03, 0.0), Color(0.0, 0.0, 0.0))
		for s: Dictionary in res.seats:
			var sp: int = int(s["part"])
			var sx: Transform3D = s["xf"]
			if sp >= 0:
				sx = world[sp] * sx
			var si: MeshInstance3D = MeshInstance3D.new()
			si.mesh = mk.build(false)
			si.material_override = style.material_plain()
			si.transform = sx
			holder.add_child(si)
	return box


func _shoot(vp: SubViewport, cam: Camera3D, box: AABB, path: String) -> void:
	var yaw: float = deg_to_rad(_yaw)
	var pitch: float = deg_to_rad(_pitch)
	var center: Vector3 = box.get_center()
	var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var extent: float = box.size.length()
	cam.look_at_from_position(center + dir * 120.0, center, Vector3.UP)
	cam.size = maxf(extent * 0.95 * _zoom, 6.0)
	for i: int in (30 if _first else 6):
		await RenderingServer.frame_post_draw
	_first = false
	var img: Image = vp.get_texture().get_image()
	img.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))
