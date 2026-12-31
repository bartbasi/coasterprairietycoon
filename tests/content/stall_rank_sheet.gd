# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Renders stalls the way a park shows them, day and night.
##   bash scripts/gpu.sh 240 --path . --resolution 480x480 -s res://tests/content/stall_rank_sheet.gd -- --out=<png> [--ids=a,b] [--close]
## Default: one sheet, a column per stall, park zoom, day over night.
## --close: a row per id, four sides by day and the front by night, close up.

var _ids: Array[String] = []
var _out: String = ""
var _close: bool = false
var _cell: int = 360
var _variants: Array[int] = []
var _first: bool = true
var _vp: SubViewport
var _cam: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _holder: Node3D
var _lights: Array[OmniLight3D] = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ids="):
			for part: String in arg.trim_prefix("--ids=").split(","):
				_ids.append(part)
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--variants="):
			for part2: String in arg.trim_prefix("--variants=").split(","):
				_variants.append(int(part2))
		elif arg.begins_with("--cell="):
			_cell = int(arg.trim_prefix("--cell="))
		elif arg == "--close":
			_close = true
	if _ids.is_empty():
		for k: Variant in StallModels.SIGNS.keys():
			_ids.append(str(k))
	_run()


func _setup() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_vp = SubViewport.new()
	_vp.size = Vector2i(480, 480)
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var scene: Node3D = Node3D.new()
	_vp.add_child(scene)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 1.0
	_cam.far = 400.0
	scene.add_child(_cam)
	_cam.current = true
	_sun = DirectionalLight3D.new()
	var el: float = deg_to_rad(ModelStyle.SUN_ELEVATION)
	var az: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	_sun.basis = Basis.looking_at(-Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)), Vector3.UP)
	_sun.shadow_enabled = true
	scene.add_child(_sun)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = _env
	scene.add_child(we)
	_holder = Node3D.new()
	scene.add_child(_holder)


func _night(on: bool) -> void:
	if on:
		_sun.light_color = Color("#6C7FD8")
		_sun.light_energy = 0.35
		_env.background_color = Color("#16224A")
		_env.ambient_light_color = Color("#3A4C9A")
		_env.ambient_light_energy = 0.55
	else:
		_sun.light_color = Color.html(ModelStyle.SUN)
		_sun.light_energy = ModelStyle.SUN_ENERGY
		_env.background_color = Color.html(ModelStyle.SKY_TOP)
		_env.ambient_light_color = Color.html(ModelStyle.SHADE)
		_env.ambient_light_energy = ModelStyle.SHADE_ENERGY
	for l: OmniLight3D in _lights:
		l.visible = on


func _load(id: String, style: ModelStyle, variant: int = 0) -> void:
	for ch: Node in _holder.get_children():
		ch.queue_free()
	_lights.clear()
	var res: ModelResult = StallModels.build(id, {"variant": variant}, style)
	var ground: MeshKit = MeshKit.new()
	ground.block(Vector3(-30.0, -0.6, -30.0), Vector3(30.0, 0.0, 30.0), StallKit.c("#7FCB4F"))
	ground.block(Vector3(-2.0, -0.01, 2.0), Vector3(2.0, 0.02, 30.0), StallKit.c("#E9D3A6"))
	var gi: MeshInstance3D = MeshInstance3D.new()
	gi.mesh = ground.build(false)
	gi.material_override = style.material_plain()
	_holder.add_child(gi)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = res.mesh
	mi.material_override = style.material()
	_holder.add_child(mi)
	var world: Array[Transform3D] = []
	for i: int in res.parts.size():
		var part: Dictionary = res.parts[i]
		var xf: Transform3D = part["pivot"]
		if int(part["parent"]) >= 0:
			xf = world[int(part["parent"])] * xf
		world.append(xf)
		var pi: MeshInstance3D = MeshInstance3D.new()
		pi.mesh = part["mesh"]
		pi.transform = xf
		pi.material_override = style.material()
		_holder.add_child(pi)
	for p: Vector3 in res.lights:
		var l: OmniLight3D = OmniLight3D.new()
		l.position = p
		l.light_color = Color("#FFD79A")
		l.light_energy = 2.0
		l.omni_range = 7.0
		_holder.add_child(l)
		_lights.append(l)
	print("%s: %d triangles, %d parts" % [id, res.triangles, res.parts.size()])


func _shoot(yaw_deg: float, size: float, ycenter: float) -> Image:
	var yaw: float = deg_to_rad(yaw_deg)
	var pitch: float = deg_to_rad(33.0)
	var center: Vector3 = Vector3(0.0, ycenter, 0.0)
	var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_cam.look_at_from_position(center + dir * 120.0, center, Vector3.UP)
	_cam.size = size
	for i: int in (30 if _first else 5):
		await RenderingServer.frame_post_draw
	_first = false
	var img: Image = _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _run() -> void:
	_setup()
	var style: ModelStyle = ModelStyle.new()
	var sheet: Image
	if _close:
		var cell: int = _cell
		sheet = Image.create(cell * 5, cell * _ids.size(), false, Image.FORMAT_RGBA8)
		for r: int in _ids.size():
			_load(_ids[r], style, _variants[r] if r < _variants.size() else 0)
			for k: int in 5:
				_night(k == 4)
				var im: Image = await _shoot(45.0 + 90.0 * float(k % 4) if k < 4 else 45.0, 11.0, 2.9)
				im.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(im, Rect2i(0, 0, cell, cell), Vector2i(k * cell, r * cell))
	else:
		var cw: int = 200
		var cols: int = 7
		var rows: int = int(ceil(float(_ids.size()) / float(cols)))
		sheet = Image.create(cw * cols, cw * 2 * rows, false, Image.FORMAT_RGBA8)
		for i: int in _ids.size():
			_load(_ids[i], style, _variants[i] if i < _variants.size() else 0)
			for n: int in 2:
				_night(n == 1)
				var im: Image = await _shoot(45.0, 21.0, 3.0)
				im = im.get_region(Rect2i(140, 140, 200, 200))
				sheet.blit_rect(im, Rect2i(0, 0, cw, cw), Vector2i((i % cols) * cw, ((i / cols) * 2 + n) * cw))
	sheet.save_png(_out)
	quit(0)
