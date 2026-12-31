# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A short fireworks demo over the slice park at night, through the real
## ParkView, from the park camera and from a perspective camera on the
## ground (as the ride camera sees it). Needs a window. From the repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 1600x1000 -s res://tests/render/fireworks_capture.gd
## Optional after "--": out=<folder> (default docs/art/beta/fireworks/),
## bench (GPU time with an empty sky and with the spark pool full).

const OUT: String = "res://docs/art/beta/fireworks/"
const FireworksView = preload("res://src/render/fireworks_view.gd")

var args: Dictionary = {}
var out_dir: String = OUT
var park: Park
var view: ParkView


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	park.weather.climate = ""
	# Shows run in the night phase (DESIGN 19.4).
	park.clock.tick = DayNight.NIGHT_START + 300
	view.set_night(1.0)
	var w: World = park.world
	var mid: Vector3 = Vector3(w.width * 2.0, 0.0, w.height * 2.0)
	mid.y = w.ground_at(mid.x, mid.z)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	if args.has("bench"):
		await _bench(mid)
		quit(0)
		return
	var fw: FireworksView = view.fireworks
	# Every kind at once, each caught just after it bursts.
	var kinds: Array[String] = ["peony", "ring", "willow", "crackle", "comet", "palm", "strobe", "fountain"]
	# One show color per kind, so each is easy to name in the picture.
	var cols: Array[String] = ["red", "blue", "gold", "violet", "white", "green", "white", "gold"]
	var heights: Array[int] = [2, 2, 3, 1, 2, 3, 1, 0]
	var t_shot: float = 40.0
	for i: int in kinds.size():
		var a: float = TAU * float(i) / float(kinds.size())
		var at: Vector3 = mid + Vector3(cos(a) * 64.0, 0.0, sin(a) * 44.0)
		var h: int = heights[i]
		var hm: float = float(Fireworks.HEIGHT_M[h])
		at.y = w.ground_at(at.x, at.z) + hm
		var rise: float = hm / 10.0 * FireworksView.RISE_PER_10M + 0.4
		var after: float = 0.9 if kinds[i] != "willow" else 1.8
		if kinds[i] == "palm":
			after = 1.1
		if kinds[i] == "fountain":
			rise = 0.0
			after = 1.5
		if kinds[i] == "comet":
			after = -0.3
		var t0: float = t_shot - rise - after
		var c: Color = ParkView.FIREWORK_COLORS[cols[i]]
		fw.launch(kinds[i], c, c, at, Fireworks.BURST_SIZE[h], 100 + i, roundi(t0 * 20.0))
	await _shot("show_all", mid + Vector3(0, 30, 0), 12.0, t_shot, 1.0)
	await _shot("show_close", mid + Vector3(0, 30, 0), 24.0, t_shot, 1.0)
	await _shot("show_later", mid + Vector3(0, 30, 0), 12.0, t_shot + 1.6, 1.0)
	await _shot("show_smoke", mid + Vector3(0, 30, 0), 12.0, t_shot + 4.5, 1.0)
	await _shot("show_reduced", mid + Vector3(0, 30, 0), 12.0, t_shot + 0.3, 0.0)
	# From the ground, in perspective, like the ride camera.
	var cam: Camera3D = Camera3D.new()
	root.add_child(cam)
	cam.fov = 70.0
	cam.near = 0.1
	cam.far = 3000.0
	cam.global_position = mid + Vector3(-10.0, 3.0, 110.0)
	cam.look_at(mid + Vector3(0.0, 40.0, 0.0), Vector3.UP)
	cam.make_current()
	ModelStyle.set_view_haze(60.0, 600.0)
	await _shot("show_ground_view", Vector3.ZERO, -1.0, t_shot + 0.2, 1.0)
	quit(0)


## Draws a few frames at game time t, then saves the screen.
func _shot(label: String, focus: Vector3, zoom: float, t: float, motion: float) -> void:
	var rig: CameraRig = view.camera()
	if zoom > 0.0:
		rig.set_zoom(zoom)
		rig.focus_on(focus, true)
	for f: int in 12:
		view.update_view(0.0, [], 1.0 / 60.0)
		view.fireworks.set_time(t, motion)
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = out_dir + "fw_%s.png" % label
	img.save_png(ProjectSettings.globalize_path(path))
	print("FW saved ", path)


## GPU time with an empty sky, then with every spark in the pool alive.
func _bench(mid: Vector3) -> void:
	var rig: CameraRig = view.camera()
	rig.set_zoom(24.0)
	rig.focus_on(mid + Vector3(0, 14, 0), true)
	var vp: RID = root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var fw: FireworksView = view.fireworks
	for case: String in ["day", "empty", "full"]:
		view.set_night(0.0 if case == "day" else 1.0)
		if case == "full":
			var n: int = 0
			var i: int = 0
			while fw.live_sparks() < FireworksView.SPARK_CAP - 200 and n < 80:
				var a: float = float(i) * 0.77
				var at: Vector3 = mid + Vector3(cos(a) * 30.0, 40.0, sin(a) * 20.0)
				fw.launch(["peony", "willow", "palm", "crackle"][i % 4], Color("#FF4D5E"), Color("#FFD24A"), at, 12.0, i, 0)
				i += 1
				n += 1
				fw.set_time(3.0, 1.0)
		var gpu: float = 0.0
		for f: int in 120:
			view.update_view(0.0, [], 1.0 / 60.0)
			fw.set_time(3.0 + float(f) * 0.001, 1.0)
			await process_frame
			if f >= 30:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 90.0
		print("FWBENCH sky=%s live_sparks=%d gpu_ms=%.2f" % [case, fw.live_sparks(), gpu])
