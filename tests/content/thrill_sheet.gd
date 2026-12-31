# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Renders ride models from the game's camera angle, at rest and in a pose.
## Needs a real window. From the repo root:
##   bash scripts/gpu.sh 200 --path . --resolution 800x800 -s res://tests/content/thrill_sheet.gd -- --ids=rocket_tower --out=<folder>
## Options: --ids=a,b  --yaw=45  --size=800  --pose=0.8 (animation sample,
## 0 skips the posed picture)  --zoom=1.0 (above 1 crops in)  --out=<folder>
## (defaults to docs/art/beta/models)  --focus=x,y,z (center on a point)  --tag=name (adds _name to file names).

var _ids: Array[String] = []
var _yaw: float = 45.0
var _size: int = 800
var _pose: float = 0.8
var _zoom: float = 1.0
var _out: String = ""
var _tag: String = ""
var _focus: Vector3 = Vector3.INF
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
		elif arg.begins_with("--pose="):
			_pose = float(arg.trim_prefix("--pose="))
		elif arg.begins_with("--zoom="):
			_zoom = float(arg.trim_prefix("--zoom="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--focus="):
			var f: PackedStringArray = arg.trim_prefix("--focus=").split(",")
			_focus = Vector3(float(f[0]), float(f[1]), float(f[2]))
		elif arg.begins_with("--tag="):
			_tag = "_" + arg.trim_prefix("--tag=")
	if _ids.is_empty():
		_ids.append_array(RideModels.THRILL_IDS)
		_ids.append("swinging_ship")
	if _out == "":
		_out = ProjectSettings.globalize_path("res://docs/art/beta/models")
	_run()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute(_out)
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
	for id: String in _ids:
		var res: ModelResult = RideModels.build(id, {}, style)
		if res == null:
			print("no model: ", id)
			continue
		print("%s: %d triangles, %d parts, %d seats" % [id, res.triangles, res.parts.size(), res.seats.size()])
		for posed: bool in [false, true]:
			if posed and (res.parts.is_empty() or _pose == 0.0):
				continue
			var holder: Node3D = Node3D.new()
			scene.add_child(holder)
			var box: AABB = _fill(holder, res, style, posed)
			await _shoot(vp, cam, box, "%s/%s%s%s.png" % [_out, id, "_pose" if posed else "", _tag])
			holder.queue_free()
	quit(0)


func _fill(holder: Node3D, res: ModelResult, style: ModelStyle, posed: bool) -> AABB:
	var box: AABB = AABB(Vector3(-4.0, 0.0, -4.0), Vector3(8.0, 0.1, 8.0))
	var ground: MeshKit = MeshKit.new()
	ground.block(Vector3(-40.0, -0.6, -40.0), Vector3(40.0, 0.0, 40.0), style.color("grass"))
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
					xf = xf * Transform3D(Basis(axis, _pose * 2.0), Vector3.ZERO)
				"swing":
					xf = xf * Transform3D(Basis(axis, amt * _pose), Vector3.ZERO)
				"bob", "slide":
					xf = xf.translated_local(axis * amt * _pose)
				"lift":
					xf = xf.translated_local(axis * amt * absf(_pose))
		var parent: int = int(part["parent"])
		if parent >= 0:
			xf = world[parent] * xf
		world.append(xf)
		var pi: MeshInstance3D = MeshInstance3D.new()
		pi.mesh = part["mesh"]
		pi.transform = xf
		pi.material_override = style.material()
		holder.add_child(pi)
		var pb: AABB = (part["mesh"] as ArrayMesh).get_aabb()
		box = box.merge(xf * pb)
	return box


func _shoot(vp: SubViewport, cam: Camera3D, box: AABB, path: String) -> void:
	var yaw: float = deg_to_rad(_yaw)
	var pitch: float = deg_to_rad(33.0)
	var center: Vector3 = box.get_center()
	var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.look_at_from_position(center + dir * 120.0, center, Vector3.UP)
	var b: Basis = cam.transform.basis
	var lo: Vector2 = Vector2(1e9, 1e9)
	var hi: Vector2 = Vector2(-1e9, -1e9)
	for i: int in 8:
		var p: Vector3 = box.get_endpoint(i) - center
		var q: Vector2 = Vector2(p.dot(b.x), p.dot(b.y))
		lo = lo.min(q)
		hi = hi.max(q)
	var mid: Vector2 = (lo + hi) * 0.5
	if _focus != Vector3.INF:
		var fp: Vector3 = _focus - center
		mid = Vector2(fp.dot(b.x), fp.dot(b.y))
	cam.look_at_from_position(center + dir * 120.0 + b.x * mid.x + b.y * mid.y, center + b.x * mid.x + b.y * mid.y, Vector3.UP)
	cam.size = maxf(maxf(hi.x - lo.x, hi.y - lo.y) * 1.08, 6.0) / _zoom
	for i: int in (30 if _first else 6):
		await RenderingServer.frame_post_draw
	_first = false
	var img: Image = vp.get_texture().get_image()
	img.save_png(path)
	print("saved ", path)
