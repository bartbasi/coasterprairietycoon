# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Renders every stall from the game camera angle (yaw 45, pitch 33, front
## visible) with a real window. Not a test. Run with
##   bash scripts/gpu.sh 240 --path . --resolution 700x700 -s res://tests/content/stall_sheet.gd -- --ids=burger_stall,pizza_stall
## Options: --ids=a,b (default all), --size=640, --small (also write one sheet
## of every stall at the size it has in the game), --yaw=45.
## Writes docs/art/beta/models/<id>.png and stalls_small.png.

const OUT_DIR: String = "res://docs/art/beta/models/"

var _ids: Array[String] = []
var _size: int = 640
var _yaw: float = 45.0
var _small: bool = false
var _first: bool = true


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ids="):
			for part: String in arg.trim_prefix("--ids=").split(","):
				_ids.append(part)
		elif arg.begins_with("--size="):
			_size = int(arg.trim_prefix("--size="))
		elif arg.begins_with("--yaw="):
			_yaw = float(arg.trim_prefix("--yaw="))
		elif arg == "--small":
			_small = true
	if _ids.is_empty():
		for k: Variant in StallModels.SIGNS.keys():
			_ids.append(str(k))
	_run()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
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
	var shots: Array[Image] = []
	for id: String in _ids:
		var res: ModelResult = StallModels.build(id, {}, style)
		if res == null:
			print("no model: ", id)
			continue
		report.append("%s: %d triangles, %d parts" % [id, res.triangles, res.parts.size()])
		var holder: Node3D = Node3D.new()
		scene.add_child(holder)
		_fill(holder, res, style)
		var img: Image = await _shoot(vp, cam)
		img.save_png(ProjectSettings.globalize_path(OUT_DIR + id + ".png"))
		shots.append(img)
		holder.queue_free()
	if _small and not shots.is_empty():
		var cell: int = 150
		var cols: int = 7
		var rows: int = int(ceil(float(shots.size()) / float(cols)))
		var sheet: Image = Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
		for i: int in shots.size():
			var s: Image = shots[i].duplicate()
			s.convert(Image.FORMAT_RGBA8)
			s.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(s, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, (i / cols) * cell))
		sheet.save_png(ProjectSettings.globalize_path(OUT_DIR + "stalls_small.png"))
	for line: String in report:
		print(line)
	quit(0)


func _fill(holder: Node3D, res: ModelResult, style: ModelStyle) -> void:
	var ground: MeshKit = MeshKit.new()
	ground.block(Vector3(-30.0, -0.6, -30.0), Vector3(30.0, 0.0, 30.0), StallKit.c("#7FCB4F"))
	var gi: MeshInstance3D = MeshInstance3D.new()
	gi.mesh = ground.build(false)
	gi.material_override = style.material_plain()
	holder.add_child(gi)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = res.mesh
	mi.material_override = style.material()
	holder.add_child(mi)
	var world: Array[Transform3D] = []
	for i: int in res.parts.size():
		var part: Dictionary = res.parts[i]
		var xf: Transform3D = part["pivot"]
		var parent: int = int(part["parent"])
		if parent >= 0:
			xf = world[parent] * xf
		world.append(xf)
		var pi: MeshInstance3D = MeshInstance3D.new()
		pi.mesh = part["mesh"]
		pi.transform = xf
		pi.material_override = style.material()
		holder.add_child(pi)


func _shoot(vp: SubViewport, cam: Camera3D) -> Image:
	var yaw: float = deg_to_rad(_yaw)
	var pitch: float = deg_to_rad(33.0)
	var center: Vector3 = Vector3(0.0, 2.7, 0.0)
	var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.look_at_from_position(center + dir * 120.0, center, Vector3.UP)
	cam.size = 10.5
	for i: int in (30 if _first else 6):
		await RenderingServer.frame_post_draw
	_first = false
	return vp.get_texture().get_image()
