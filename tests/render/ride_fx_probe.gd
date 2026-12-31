# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A quick look at the ride extras alone: a camera moving past a row of
## lamps at night speed. Needs a window. Optional after "--": out=<png>.

const RideFx = preload("res://src/render/ride_fx.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var cam: Camera3D = Camera3D.new()
	cam.fov = 70.0
	root.add_child(cam)
	cam.make_current()
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.06, 0.15)
	root.add_child(env)
	var fx: RideFx = RideFx.new()
	root.add_child(fx)
	var lamps: PackedVector3Array = PackedVector3Array()
	for i: int in 40:
		lamps.append(Vector3(-1.5, 0.3, -float(i) * 2.0))
		lamps.append(Vector3(1.5, 0.3, -float(i) * 2.0))
	fx.start(lamps, PackedColorArray(), 9, true)
	var z: float = 0.0
	for f: int in 20:
		z -= 1.2
		var eye: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.5 if f > 10 else 0.0), Vector3(0, 1.0, z))
		cam.global_transform = eye
		fx.update(eye, 24.0, 1.0, 0.05, 1.0 / 60.0, false)
		await process_frame
	await RenderingServer.frame_post_draw
	var out: String = "user://ride_fx_probe.png"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	root.get_viewport().get_texture().get_image().save_png(out)
	print("PROBE saved ", out)
	quit(0)
