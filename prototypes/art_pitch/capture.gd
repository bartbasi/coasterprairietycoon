# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Renders the art pitch screenshots. Run from the repo root with a real
## window (not headless):
##     godot --path . -s res://prototypes/art_pitch/capture.gd
## Options after `--`: --styles=a,b,c  --shots=day_wide,day_close,dusk_wide,phone
## --no-measure  --no-sheet
## Each shot renders in a SubViewport at the target size, so the result does not
## depend on the window. PNGs go to docs/art/pitches/.

const Diorama = preload("res://prototypes/art_pitch/diorama.gd")
const Shaders = preload("res://prototypes/art_pitch/shaders.gd")
const FONT: FontFile = preload("res://src/theme/fonts/Outfit[wght].ttf")

const OUT_DIR: String = "res://docs/art/pitches/"
const FOLD: Vector2i = Vector2i(2176, 1812)
const PHONE: Vector2i = Vector2i(2340, 1080)
const YAW: float = 45.0
const PITCH: float = 33.0
const CAM_DIST: float = 160.0

var _styles: PackedStringArray = PackedStringArray(["a", "b", "c"])
var _shots: PackedStringArray = PackedStringArray(["day_wide", "day_close", "dusk_wide", "phone"])
var _measure: bool = true
var _sheet: bool = true


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--styles="):
			_styles = arg.trim_prefix("--styles=").split(",")
		elif arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=").split(",")
		elif arg == "--no-measure":
			_measure = false
		elif arg == "--no-sheet":
			_sheet = false
	_run()


func _frames(n: int) -> void:
	for i: int in n:
		await RenderingServer.frame_post_draw


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for id: String in _styles:
		await _render_style(id)
	if _sheet:
		await _contact_sheet()
	quit(0)


func _render_style(id: String) -> void:
	var t0: int = Time.get_ticks_msec()
	var dio: Diorama = Diorama.new(id)
	var scene: Node3D = dio.build()
	var build_ms: int = Time.get_ticks_msec() - t0
	var style: Dictionary = dio.style
	var vp: SubViewport = SubViewport.new()
	vp.size = FOLD
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(scene)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 20.0
	cam.far = 320.0
	scene.add_child(cam)
	cam.current = true
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	var env_node: WorldEnvironment = WorldEnvironment.new()
	scene.add_child(sun)
	scene.add_child(fill)
	scene.add_child(env_node)
	var prefix: String = OUT_DIR + str(style["file"]) + "_"
	for shot: String in _shots:
		var night: bool = shot == "dusk_wide"
		_light(style, dio.mats, sun, fill, env_node, night)
		var size: Vector2i = PHONE if shot == "phone" else FOLD
		vp.size = size
		_frame(cam, dio, shot, float(size.x) / float(size.y))
		await _frames(8)
		var img: Image = vp.get_texture().get_image()
		var path: String = prefix + shot + ".png"
		if shot.begins_with("dbg_"):
			DirAccess.make_dir_recursive_absolute("user://art_pitch_dbg")
			path = "user://art_pitch_dbg/" + str(style["file"]) + "_" + shot + ".png"
		img.save_png(path)
		print("saved ", ProjectSettings.globalize_path(path))
	if _measure:
		_light(style, dio.mats, sun, fill, env_node, false)
		vp.size = FOLD
		_frame(cam, dio, "day_wide", float(FOLD.x) / float(FOLD.y))
		await _measure_view(vp, dio, build_ms)
	vp.queue_free()
	await _frames(2)


func _light(style: Dictionary, mats: Dictionary, sun: DirectionalLight3D, fill: DirectionalLight3D, env_node: WorldEnvironment, night: bool) -> void:
	Shaders.set_night(mats, style, 1.0 if night else 0.0)
	var el: float = deg_to_rad(float(style["sun_elev"]) if not night else 38.0)
	var az: float = deg_to_rad(float(style["sun_az"]))
	var to_sun: Vector3 = Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))
	sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	sun.light_color = Color.html(str(style["night_sun" if night else "sun"]))
	sun.light_energy = float(style["night_sun_energy" if night else "sun_energy"])
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 300.0
	sun.shadow_blur = float(style["shadow_blur"])
	sun.light_angular_distance = float(style["shadow_soft"])
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	var is_b: bool = str(style["id"]) == "b"
	var fill_az: float = az + PI
	var to_fill: Vector3 = Vector3(cos(0.5) * cos(fill_az), sin(0.5), cos(0.5) * sin(fill_az))
	fill.basis = Basis.looking_at(-to_fill, Vector3.UP)
	fill.light_color = Color.html(str(style["fill"]))
	fill.light_energy = 0.0 if night or is_b else float(style["fill_energy"])
	fill.visible = fill.light_energy > 0.0
	fill.shadow_enabled = false
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	sky.sky_material = mats["sky"]
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.html(str(style["night_ambient" if night else "ambient"]))
	env.ambient_light_energy = 0.0 if is_b else float(style["night_ambient_energy" if night else "ambient_energy"])
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if str(style["id"]) == "c" else Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env_node.environment = env


## Points the camera and sets its size so the chosen part of the diorama fills
## the frame.
func _frame(cam: Camera3D, dio: Diorama, shot: String, aspect: float) -> void:
	var pts: Array[Vector3] = []
	var margin: float = 0.05
	if shot.begins_with("dbg_"):
		# Debug close ups for checking geometry. Not part of the pitch.
		var boxes: Dictionary = {
			"dbg_lift": [Vector3(54, 0, 6), Vector3(72, 22, 44)],
			"dbg_loop": [Vector3(24, 0, 0), Vector3(44, 19, 14)],
			"dbg_train": [Vector3(38, 0, 46), Vector3(56, 5, 57)],
			"dbg_stall": [Vector3(30, 0, 60), Vector3(46, 5, 74)],
		}
		var box: Array = boxes[shot]
		var lo: Vector3 = box[0]
		var hi: Vector3 = box[1]
		for x: float in [lo.x, hi.x]:
			for z: float in [lo.z, hi.z]:
				for y: float in [lo.y, hi.y]:
					pts.append(Vector3(x, y, z))
		margin = 0.02
	elif shot == "day_close":
		for x: float in [31.0, 73.0]:
			for z: float in [46.0, 85.0]:
				for y: float in [0.0, 6.5]:
					pts.append(Vector3(x, y, z))
		margin = 0.02
	else:
		var low: float = -6.5 if dio.is_a() else -5.0
		for x: float in [-1.0, 97.0]:
			for z: float in [-1.0, 97.0]:
				pts.append(Vector3(x, low, z))
				pts.append(Vector3(x, 0.0, z))
		pts.append(Vector3(32.0, 18.6, 6.0))
		pts.append(Vector3(66.0, 21.0, 12.0))
		pts.append(Vector3(66.0, 7.6, 78.0))
		pts.append(Vector3(10.0, 10.0, 90.0))
	var yaw: float = deg_to_rad(YAW)
	var pitch: float = deg_to_rad(PITCH)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	var center: Vector3 = Vector3.ZERO
	for p: Vector3 in pts:
		center += p
	center /= float(pts.size())
	var basis: Basis = Basis.looking_at(-back, Vector3.UP)
	var r: Vector3 = basis.x
	var u: Vector3 = basis.y
	var min_r: float = INF
	var max_r: float = -INF
	var min_u: float = INF
	var max_u: float = -INF
	for p: Vector3 in pts:
		var d: Vector3 = p - center
		min_r = minf(min_r, d.dot(r))
		max_r = maxf(max_r, d.dot(r))
		min_u = minf(min_u, d.dot(u))
		max_u = maxf(max_u, d.dot(u))
	var target: Vector3 = center + r * (min_r + max_r) * 0.5 + u * (min_u + max_u) * 0.5
	var height: float = maxf(max_u - min_u, (max_r - min_r) / aspect)
	cam.size = height * (1.0 + margin * 2.0)
	cam.global_transform = Transform3D(basis, target + back * CAM_DIST)


func _measure_view(vp: SubViewport, dio: Diorama, build_ms: int) -> void:
	var rid: RID = vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await _frames(30)
	var gpu: float = 0.0
	var cpu: float = 0.0
	var n: int = 120
	var worst: float = 0.0
	for i: int in n:
		await RenderingServer.frame_post_draw
		var g: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		gpu += g
		worst = maxf(worst, g)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var vis: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var shd: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var calls: int = RenderingServer.viewport_get_render_info(rid, vis, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var prims: int = RenderingServer.viewport_get_render_info(rid, vis, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var objs: int = RenderingServer.viewport_get_render_info(rid, vis, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
	var s_calls: int = RenderingServer.viewport_get_render_info(rid, shd, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var s_prims: int = RenderingServer.viewport_get_render_info(rid, shd, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	RenderingServer.viewport_set_measure_render_time(rid, false)
	var s: Dictionary = dio.stats
	print("STATS style=%s gpu_ms=%.2f gpu_worst_ms=%.2f cpu_ms=%.2f draw_calls=%d shadow_draw_calls=%d primitives=%d shadow_primitives=%d objects=%d static_tris=%d outlined_tris=%d guest_tris=%d guests=%d guest_total_tris=%d mesh_instances=%d trees=%d bushes=%d halos=%d track_m=%s build_ms=%d" % [
		str(dio.style["id"]), gpu / n, worst, cpu / n, calls, s_calls, prims, s_prims, objs,
		int(s["static_tris"]), int(s["outlined_tris"]), int(s["guest_tris"]), int(s["guests"]), int(s["guest_total_tris"]),
		int(s["mesh_instances"]), int(s["trees"]), int(s["bushes"]), int(s["halos"]), str(s["track_m"]), build_ms])


func _contact_sheet() -> void:
	var cell: Vector2i = Vector2i(1088, 906)
	var gutter: int = 28
	var label_h: int = 96
	var size: Vector2i = Vector2i(cell.x * 3 + gutter * 4, cell.y + label_h + gutter * 2)
	var vp: SubViewport = SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color.html("#1C1E24")
	bg.size = Vector2(size)
	vp.add_child(bg)
	var names: PackedStringArray = PackedStringArray(["a_toybox", "b_inked", "c_miniature"])
	var labels: PackedStringArray = PackedStringArray(["A  Toybox", "B  Inked poster", "C  Crisp miniature"])
	var font: FontVariation = FontVariation.new()
	font.base_font = FONT
	font.variation_opentype = {"wght": 600}
	for i: int in 3:
		var x: int = gutter + i * (cell.x + gutter)
		var path: String = ProjectSettings.globalize_path(OUT_DIR + names[i] + "_day_wide.png")
		var img: Image = Image.load_from_file(path)
		if img == null:
			continue
		img.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		var tex: TextureRect = TextureRect.new()
		tex.texture = ImageTexture.create_from_image(img)
		tex.position = Vector2(x, gutter + label_h)
		tex.size = Vector2(cell)
		vp.add_child(tex)
		var label: Label = Label.new()
		label.text = labels[i]
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", 56)
		label.add_theme_color_override("font_color", Color.html("#F2F2F2"))
		label.position = Vector2(x + 6, gutter + 4)
		vp.add_child(label)
	await _frames(6)
	vp.get_texture().get_image().save_png(OUT_DIR + "compare_day_wide.png")
	print("saved ", OUT_DIR + "compare_day_wide.png")
	vp.queue_free()
