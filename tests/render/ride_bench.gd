# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Measures a park full of the new flat rides (docs/design/RIDES_80.md): up
## to 40 different ones that build, all running, guests on the paths, at
## zoom 48, 24 and the farthest, by day and at night. Prints one line per
## view with draw calls, triangles, objects, frame, CPU and GPU times and the
## view's own update time, then the build time of each model (the hitch when
## a ride is placed) and the time to open the park. Needs a window; for
## times, run it alone:
##     GPU_ALONE=1 bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/render/ride_bench.gd -- out=<folder>
## After "--": out=<folder> (screenshots, none without), rides=40 (how
## many), frames=90 (frames measured per view), zooms=48,24,6.

const RideViewScript = preload("res://src/render/ride_view.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")

var args: Dictionary = {}
var out_dir: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
		DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


## The new flat rides with data, in the order of the list's files.
func _candidates(lib: DefLibrary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var files: PackedStringArray = DirAccess.get_files_at("res://src/models/rides/")
	files.sort()
	for f: String in files:
		if not f.begins_with("new_") or not f.ends_with(".gd"):
			continue
		var id: String = f.trim_prefix("new_").trim_suffix(".gd")
		var def: RideDef = lib.ride(id)
		if def != null and def.kind == "flat":
			out.append(id)
	return out


func _tris(m: ModelResult) -> int:
	var n: int = _mesh_tris(m.mesh)
	for part: Dictionary in m.parts:
		n += _mesh_tris(part.get("mesh") as ArrayMesh)
	return n


static func _mesh_tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var n: int = 0
	for s: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			n += (idx as PackedInt32Array).size() / 3
		else:
			n += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var style: ModelStyle = ModelStyle.new()
	var want: int = int(args.get("rides", "40"))
	# 1. Each model built once by itself: build, near merge, far merge.
	var built: PackedStringArray = PackedStringArray()
	var skipped: PackedStringArray = PackedStringArray()
	print("BENCH model | tris | parts | build ms | near merge ms | far merge ms | far tris")
	for id: String in _candidates(lib):
		if built.size() >= want:
			break
		var def: RideDef = lib.ride(id)
		var t0: int = Time.get_ticks_usec()
		var m: ModelResult = ModelRegistry.build(def.model, def.model_params, style)
		var t1: int = Time.get_ticks_usec()
		if m == null or m.mesh == null or m.mesh.get_surface_count() == 0:
			skipped.append(id)
			continue
		var near: Array = RideViewScript._merge(m, false)
		var t2: int = Time.get_ticks_usec()
		var far: Array = RideViewScript._merge(m, true)
		var t3: int = Time.get_ticks_usec()
		var far_tris: int = _mesh_tris(far[0] as Mesh)
		for pm: Variant in far[1] as Array:
			if pm != null:
				far_tris += _mesh_tris(pm as Mesh)
		print("BENCH %s | %d | %d | %.1f | %.1f | %.1f | %d" % [id, _tris(m), m.parts.size(), (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, far_tris])
		built.append(id)
	print("BENCH skipped (do not build): ", skipped)
	# 2. A park with them in rows, paths between the rows, guests.
	var park: Park = Park.new(lib, 7)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 128, "terrain": "flat", "seed": 3}))
	park.finance.cash = 1000000000
	park.weather.climate = ""
	var x: int = 4
	var y: int = 6
	var row_h: int = 0
	var placed: int = 0
	var refused: PackedStringArray = PackedStringArray()
	for id: String in built:
		var fp: Vector2i = lib.ride(id).footprint
		if x + fp.x > 120:
			_path_row(park, y - 1)
			x = 4
			y += row_h + 2
			row_h = 0
		var r: CommandResult = park.execute(RideArea.ride_place(id, x, y, 0))
		if r.ok:
			placed += 1
		else:
			refused.append("%s (%s)" % [id, r.error])
		x += fp.x + 1
		row_h = maxi(row_h, fp.y)
	_path_row(park, y - 1)
	_path_row(park, y + row_h)
	print("BENCH placed ", placed, " refused ", refused)
	var guests: int = park.guests.place_at_start(park, 600, 0, 11)
	print("BENCH guests ", guests)
	# Every ride open and in the middle of a long run.
	var tick: int = park.clock.tick
	for rid: int in park.rides.ids:
		var ride: Ride = park.rides.ride(rid)
		ride.state = Ride.State.OPEN
		ride.phase = Ride.Phase.RUNNING
		ride.phase_start = tick - 500000
		ride.phase_end = tick + 500000
	park.events.drain()
	# 3. Opening the park (cold: nothing built yet in this session's store
	# for this style, but the scripts are loaded).
	var view: ParkView = ParkView.new()
	root.add_child(view)
	var m0: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)
	var t_open: int = Time.get_ticks_usec()
	view.show_park(park)
	view.terrain.finish_pending()
	view.scenery.finish_pending()
	print("BENCH open park ms %.0f" % ((Time.get_ticks_usec() - t_open) / 1000.0))
	ModelStyle.set_motion(1.0)
	view.camera().reduce_motion = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await process_frame
	await process_frame
	var m1: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)
	print("BENCH buffer memory after open MB %.1f (was %.1f)" % [m1 / 1048576.0, m0 / 1048576.0])
	# The middle of the rides.
	var lo: Vector3 = Vector3(INF, 0.0, INF)
	var hi: Vector3 = Vector3(-INF, 0.0, -INF)
	for rid: int in park.rides.ids:
		var c: Vector3 = RideViewScript.ride_center(park.rides.ride(rid))
		lo = Vector3(minf(lo.x, c.x), 0.0, minf(lo.z, c.z))
		hi = Vector3(maxf(hi.x, c.x), 0.0, maxf(hi.z, c.z))
	var focus: Vector3 = (lo + hi) * 0.5
	focus.y = RideViewScript.ride_center(park.rides.ride(park.rides.ids[0])).y
	if args.has("look"):
		await _looks(park, view, focus)
		view.queue_free()
		await process_frame
		quit(0)
		return
	var frames: int = int(args.get("frames", "90"))
	print("BENCH view | draw calls | triangles | objects | frame ms | cpu render ms | gpu ms | view update ms | video MB")
	for z: String in str(args.get("zooms", "48,24,6")).split(","):
		for night: bool in [false, true]:
			await _measure(park, view, focus, float(z), night, frames)
	# Rough shadow casters off, for comparison (near zoom, by day).
	RideViewScript.shadow_proxies = false
	view.rides.call("set_level", 2)
	view.rides.call("set_level", 0)
	await _measure(park, view, focus, 24.0, false, frames, "_full_shadows")
	RideViewScript.shadow_proxies = true
	view.rides.call("set_level", 2)
	view.rides.call("set_level", 0)
	# Placing a ride no one has built yet in this session, near zoom.
	var extra: String = ""
	for id: String in _candidates(lib):
		if not built.has(id):
			extra = id
			break
	if not extra.is_empty():
		var tp: int = Time.get_ticks_usec()
		var placed_ok: bool = park.execute(RideArea.ride_place(extra, 4, y + row_h + 3, 0)).ok
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		var first: float = (Time.get_ticks_usec() - tp) / 1000.0
		var worst: float = 0.0
		for f: int in 60:
			var tf: int = Time.get_ticks_usec()
			_step(park, view, f)
			await process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - tf) / 1000.0)
		print("BENCH place %s ok %s: first frame ms %.1f, worst of the next 60 frames ms %.1f" % [extra, placed_ok, first, worst])
	view.queue_free()
	await process_frame
	quit(0)


## A path along row y from x 2 to 122, so the guests stand among the rides.
func _path_row(park: Park, y: int) -> void:
	var tiles: Array = []
	for x: int in range(2, 123):
		var t: Array = WorldArea.ground_tile(park.world, Vector2i(x, y))
		if not t.is_empty():
			tiles.append(t)
	park.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))


func _measure(park: Park, view: ParkView, focus: Vector3, zoom: float, night: bool, frames: int, tag: String = "") -> void:
	var at: int = DayNight.NIGHT_START + 1500 if night else 2000
	park.clock.tick += posmod(at - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	for rid: int in park.rides.ids:
		var ride: Ride = park.rides.ride(rid)
		ride.phase_start = park.clock.tick - 500000
		ride.phase_end = park.clock.tick + 500000
	var rig: CameraRig = view.camera()
	rig.set_zoom(zoom)
	rig.focus_on(focus, true)
	var vp: RID = root.get_viewport_rid()
	# Settle: levels, far meshes, light map. The slowest frame is the hitch
	# of getting there (a new zoom level, the night light map).
	var hitch: float = 0.0
	for f: int in 30:
		var th: int = Time.get_ticks_usec()
		_step(park, view, f)
		await process_frame
		hitch = maxf(hitch, (Time.get_ticks_usec() - th) / 1000.0)
	var draws: float = 0.0
	var tris: float = 0.0
	var objs: float = 0.0
	var cpu: float = 0.0
	var gpu: float = 0.0
	var upd: float = 0.0
	var t0: int = Time.get_ticks_usec()
	OpenProfile.clear()
	OpenProfile.on = true
	for f: int in frames:
		var u0: int = Time.get_ticks_usec()
		_step(park, view, f)
		upd += (Time.get_ticks_usec() - u0) / 1000.0
		await process_frame
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		tris += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		objs += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var frame_ms: float = (Time.get_ticks_usec() - t0) / 1000.0 / frames
	OpenProfile.on = false
	var n: float = float(frames)
	var steps: Array = []
	for k: String in OpenProfile.ms:
		steps.append([k, OpenProfile.ms[k] / n])
	steps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var line: String = ""
	for st: Array in steps:
		if float(st[1]) >= 0.05:
			line += "%s %.2f; " % [str(st[0]).trim_prefix("frame: "), st[1]]
	var vmem: float = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
	var name: String = "z%d_%s%s" % [int(zoom), "night" if night else "day", tag]
	print("BENCH %s | %.0f | %.0f | %.0f | %.2f | %.2f | %.2f | %.2f | %.0f | hitch %.0f" % [name, draws / n, tris / n, objs / n, frame_ms, cpu / n, gpu / n, upd / n, vmem, hitch])
	print("BENCH steps %s (ms a frame): %s" % [name, line])
	if not night and tag.is_empty():
		_layers(park, view, name)
		await _shares(park, view, name)
	if not out_dir.is_empty():
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(out_dir + "bench_%s.png" % name)


## The view's update split by layer: each one called again by itself, 30
## times, after the frame's own update (so the numbers are a little low
## for work that only happens when something changed).
func _layers(park: Park, view: ParkView, name: String) -> void:
	var xfs: Array[Transform3D] = []
	var looks: PackedInt32Array = PackedInt32Array()
	var zoom: float = view.camera().zoom_dp
	var parts: Dictionary[String, Callable] = {
		"rides": func() -> void: view.rides.update_view(0.5, xfs, looks),
		"crowd": func() -> void: view.crowd.update_view(0.5, zoom),
		"tracks": func() -> void: view.tracks.update_view(0.5, xfs, looks),
		"gardens": func() -> void: view.gardens.update_view(0.5),
		"litter": func() -> void: view.paths.update_litter(),
		"night_lights": func() -> void: view.night_lights.update_view(view.lighting.night(), 1.0),
		"quality": func() -> void: view.quality.update(1.0 / 60.0, false),
	}
	var line: String = "BENCH layers %s:" % name
	for k: String in parts:
		var t0: int = Time.get_ticks_usec()
		for i: int in 30:
			park.clock.tick += 1
			xfs.clear()
			looks.resize(0)
			parts[k].call()
		line += " %s %.2f" % [k, (Time.get_ticks_usec() - t0) / 30000.0]
	print(line)


## Triangles and draws each layer costs: the frame again with that layer
## hidden, and the sun's shadows off.
func _shares(park: Park, view: ParkView, name: String) -> void:
	var line: String = "BENCH shares %s (triangles, draws without it):" % name
	for layer: String in ["rides", "crowd", "terrain", "scenery", "paths", "shadows"]:
		var node: Node3D = null
		var sun: DirectionalLight3D = view.lighting.get("sun") as DirectionalLight3D
		if layer == "shadows":
			sun.shadow_enabled = false
		else:
			node = view.get(layer) as Node3D
			node.visible = false
		var tris: float = 0.0
		var draws: float = 0.0
		for f: int in 8:
			_step(park, view, f)
			await process_frame
			if f >= 4:
				tris += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		line += " %s %.0f/%.0f" % [layer, tris / 4.0, draws / 4.0]
		if node != null:
			node.visible = true
		else:
			sun.shadow_enabled = true
	print(line)


## The same frame with the rough shadow casters and without them, still,
## for comparing the pictures:
## look_z<zoom>_on.png and _off.png in out.
func _looks(park: Park, view: ParkView, focus: Vector3) -> void:
	ModelStyle.set_motion(0.0)
	# Every light copy made first.
	view.camera().set_zoom(24.0)
	for f: int in 3000:
		if int(view.rides.call("merges_pending")) == 0:
			break
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame
	print("BENCH merges left ", view.rides.call("merges_pending"))
	var tick: int = park.clock.tick + posmod(2000 - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	for z: float in [48.0, 24.0]:
		for on: bool in [true, false]:
			RideViewScript.shadow_proxies = on
			view.camera().set_zoom(z)
			view.camera().focus_on(focus, true)
			view.rides.call("set_level", 2)
			for f: int in 40:
				park.clock.tick = tick
				view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
				if f == 2:
					view.rides.call("set_level", 1 if z < 28.0 else 0)
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png(out_dir + "look_z%d_%s.png" % [int(z), "on" if on else "off"])
	RideViewScript.shadow_proxies = true


## One frame of game time: a tick every third frame, as at normal speed.
func _step(park: Park, view: ParkView, f: int) -> void:
	if f % 3 == 2:
		park.clock.tick += 1
	view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
