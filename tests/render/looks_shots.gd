# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of a saved park as a player sees it on the folding phone's inner
## screen (2176 x 1812 at 2.316 px per dp), framed as the park screen opens a
## park (the tile five in from the gate, zoom 34 dp) and one step nearer
## (48 dp), by day, in the golden hour, at late dusk ("evening") and in
## light rain, or at full night (lights=night). dig=x0,y0,x1,y1,h/... sets
## every corner height in those corner rectangles before the view opens, to
## try a look on lower ground (nothing checks the park). turn=2 turns the
## camera that many quarters. underground=1 opens underground building
## (tunnel mouths) in a park whose rules do not.
## train=<ride id> frames that ride's first train out on its track.
## fade=1 adds the rain coming and going, five pictures each way.
## lights=day,rain picks some of them; zooms=34 picks the zooms;
## month=7 shows the park in that month (the look only). The park runs between
## pictures so trains and guests move. With measure=1 it also prints the
## draw calls, the triangles and the frame time of the start view by day.
## Needs a window:
##     bash scripts/gpu.sh 400 --path . --resolution 960x800 -s res://tests/render/looks_shots.gd -- in=<save.json> out=<folder> name=<prefix> [measure=1] [settle=frames] [at=x,y]

const SIZE: Vector2i = Vector2i(2176, 1812)
const DENSITY: float = 2.316
const ZOOMS: Array[float] = [34.0, 48.0]
const INLAND: int = 5

var args: Dictionary = {}
var park: Park
var view: ParkView
var vp: SubViewport


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var lib: DefLibrary = DefLoader.new().load_all()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(args.get("in", ""))))
	park = SaveStore.park_from_dict(data as Dictionary, lib) if data is Dictionary else null
	if park == null:
		print("LOOKS could not load ", args.get("in", ""), ": ", SaveStore.last_error)
		quit(1)
		return
	if args.has("month"):
		# month=7 shows the park in that month of the year (the look only).
		var into: float = float(park.clock.tick % SimClock.TICKS_PER_MONTH) / float(SimClock.TICKS_PER_MONTH)
		park.clock.start_month = posmod(int(args["month"]) - int(park.clock.tick / SimClock.TICKS_PER_MONTH) - (1 if into > 0.5 else 0), 12)
	if args.has("underground"):
		park.world.underground = true
	if args.has("dig"):
		for spec: String in str(args["dig"]).split("/"):
			var n: PackedStringArray = spec.split(",")
			for cy: int in range(int(n[1]), int(n[3]) + 1):
				for cx: int in range(int(n[0]), int(n[2]) + 1):
					park.world.set_corner(cx, cy, int(n[4]))
	vp = SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = root.msaa_3d
	vp.screen_space_aa = root.screen_space_aa
	root.add_child(vp)
	view = ParkView.new()
	vp.add_child(view)
	view.show_park(park)
	_run.call_deferred()


func _run() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.px_per_dp = DENSITY
	for i: int in int(args.get("turn", "0")):
		rig.rotate_quarter(1)
	var w: World = park.world
	var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * INLAND
	if args.has("at"):
		var p: PackedStringArray = str(args["at"]).split(",")
		tile = Vector2i(int(p[0]), int(p[1]))
	tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
	var x: float = tile.x * World.TILE + World.TILE * 0.5
	var z: float = tile.y * World.TILE + World.TILE * 0.5
	var point: Vector3 = Vector3(x, w.ground_at(x, z), z)
	var out: String = str(args.get("out", "user://looks")).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out)
	var prefix: String = str(args.get("name", "park"))
	if args.has("measure"):
		# measure_light=rain times the rain instead of the day.
		var ml: String = str(args.get("measure_light", "day"))
		rig.set_zoom(ZOOMS[0])
		rig.focus_on(point, true)
		await _settle(ml, (200 if ml == "rain" else 120) + int(args.get("settle", "0")))
		# Scenery far and shadow copies are made over the first frames.
		print("LOOKS measure: scenery work pending: %s" % view.scenery.has_pending())
		var calls: float = 0.0
		var tris: float = 0.0
		var t0: int = Time.get_ticks_usec()
		var n: int = 240
		var worst: float = 0.0
		for f: int in n:
			var tf: int = Time.get_ticks_usec()
			_step(ml)
			await process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - tf) / 1000.0)
			calls += RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			calls += RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			tris += RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			tris += RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0 / float(n)
		print("LOOKS measure %s %s: %.0f draw calls, %.0f triangles a frame (shadows included), frame %.2f ms average, %.1f ms slowest, at %dx%d" % [prefix, ml, calls / n, tris / n, ms, worst, SIZE.x, SIZE.y])
	var lights: PackedStringArray = str(args.get("lights", "day,golden,evening,rain")).split(",")
	var zooms: Array[float] = ZOOMS.duplicate()
	if args.has("zooms"):
		zooms.clear()
		for zs: String in str(args["zooms"]).split(","):
			zooms.append(float(zs))
	var follow: Ride = park.rides.ride(int(args["train"])) if args.has("train") else null
	if follow != null and follow.track != null:
		# train=<ride id>: run the park until the first train is out on the
		# track, then frame its front car.
		var from: Vector3 = follow.track.car_transform(0, 0).origin
		for f: int in 4000:
			_step("day")
			if follow.track.car_transform(0, 0).origin.distance_to(from) > 30.0:
				break
	for light: String in lights:
		for zoom: float in zooms:
			rig.set_zoom(zoom)
			if follow != null and follow.track != null:
				point = follow.track.car_transform(0, 0).origin
			rig.focus_on(point, true)
			await _settle(light, 200 if light == "rain" else 30)
			await RenderingServer.frame_post_draw
			var img: Image = vp.get_texture().get_image()
			var path: String = "%s%s_%s_%d.png" % [out, prefix, light, int(zoom)]
			img.save_png(path)
			print("LOOKS saved ", path)
	if args.has("fade"):
		# fade=1: the rain coming and going at the first zoom, five pictures
		# each way (a frame is one tick, so 30 frames is the 1.5 s fade).
		rig.set_zoom(zooms[0])
		rig.focus_on(point, true)
		for way: String in ["rain", "day"]:
			var done: int = 0
			await _settle("day" if way == "rain" else "rain", 80)
			for at: int in [0, 8, 15, 22, 40]:
				await _settle(way, at - done)
				done = at
				await RenderingServer.frame_post_draw
				var shot: String = "%s%s_to_%s_%02d.png" % [out, prefix, way, at]
				vp.get_texture().get_image().save_png(shot)
				print("LOOKS saved ", shot)
	quit(0)


## Runs the park and the view for some frames in this light.
func _settle(light: String, frames: int) -> void:
	for f: int in frames:
		_step(light)
		await process_frame


func _step(light: String) -> void:
	park.weather.climate = "temperate"
	park.weather.kind = Weather.Kind.LIGHT_RAIN if light == "rain" else Weather.Kind.SUNNY
	park.weather.temperature = 14 if light == "rain" else 22
	park.tick()
	# The tick may draw the day's weather again: set it back before drawing.
	park.weather.kind = Weather.Kind.LIGHT_RAIN if light == "rain" else Weather.Kind.SUNNY
	view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	if light == "golden":
		# Most of a player's evening: the golden hour before the dusk.
		ModelStyle.set_golden(1.0)
		view.set_night(0.12, 0)
	else:
		view.set_night(1.0 if light == "night" else 0.55 if light == "evening" else 0.0, 0)
