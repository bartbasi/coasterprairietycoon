# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Tool for scenery builders, not a test. Builds a row of brick wall pieces and
## hangs the wall face pieces and a signpost on them (the way the park will),
## by day or, with night=1, dark with the neon glow layer on. Needs a window:
##   bash scripts/gpu.sh 110 --path . --resolution 2200x1000 -s res://tests/content/wall_sheet.gd -- night=1 out=<png>

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	var night: bool = str(args.get("night", "0")) == "1"
	var style: ModelStyle = ModelStyle.new()
	var mat: Material = ModelStyle.shared("solid")
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	var rows: Array[Array] = [
		[["poster_fair", {}], ["poster_west", {}], ["poster_pirate", {}], ["poster_space", {}], ["poster_jungle", {}], ["poster_castle", {}]],
		[["poster_spooky", {}], ["poster_candy", {}], ["poster_fair", {"picture": "clown"}], ["poster_fair", {"picture": "balloon"}], ["poster_fair", {"picture": "popcorn"}], ["wall_awning", {}]],
		[["neon_star", {}], ["neon_arrow", {}], ["neon_heart", {}], ["neon_bolt", {}], ["neon_rocket", {}], ["neon_icecream", {}], ["neon_note", {}]],
	]
	for r: int in rows.size():
		for c: int in rows[r].size():
			var origin: Vector3 = Vector3(float(c) * 4.2 - 10.5, 0.0, float(r) * 5.0)
			var wall: ModelResult = SceneryModels.build("wall_brick", {}, style)
			_add(holder, wall.mesh, mat, Transform3D(Basis.IDENTITY, origin))
			var item: Array = rows[r][c]
			var ids: Array = [item]
			if r == 2:
				ids = [item]
			for it: Array in ids:
				var model: ModelResult = WallExtras.build(str(it[0]), style, it[1] as Dictionary)
				var xf: Transform3D = Transform3D(Basis.IDENTITY, origin)
				if str(it[0]).begins_with("poster"):
					# Two posters on a wall piece is too tight at 4 m, one each.
					pass
				_add(holder, model.mesh, mat, xf)
				if false:
					_add(holder, model.extras["neon_glow"]["mesh"] as ArrayMesh, mat, xf)
	var post: ModelResult = WallExtras.build("signpost", style, {"angles": [0.5, 2.4, 4.0]})
	_add(holder, post.mesh, mat, Transform3D(Basis.IDENTITY, Vector3(13.5, 0.0, 6.0)))
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(args.get("size", "17"))
	cam.near = 1.0
	cam.far = 400.0
	root.add_child(cam)
	var pitch: float = deg_to_rad(CameraRig.PITCH_DEG)
	var yaw: float = deg_to_rad(45.0)
	var center: Vector3 = Vector3(float(args.get("cx", "2")), 2.0, 5.0)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	cam.transform = Transform3D(Basis.IDENTITY, center + back * 120.0).looking_at(center, Vector3.UP)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color.html(ModelStyle.SUN)
	sun.light_energy = ModelStyle.SUN_ENERGY * (0.18 if night else 1.0)
	var elev: float = deg_to_rad(ModelStyle.SUN_ELEVATION)
	var az: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	var dir: Vector3 = Vector3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az))
	sun.transform = Transform3D(Basis.IDENTITY, Vector3.ZERO).looking_at(-dir, Vector3.UP)
	root.add_child(sun)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1B2A57") if night else Color("#9FD27A")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	for i: int in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = str(args.get("out", "user://wall.png"))
	root.get_viewport().get_texture().get_image().save_png(path)
	print("WALL saved ", path)
	quit(0)


func _add(holder: Node3D, mesh: ArrayMesh, mat: Material, xf: Transform3D) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	holder.add_child(mi)
