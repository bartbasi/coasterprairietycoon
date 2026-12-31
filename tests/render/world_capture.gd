# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of test land and weather through the real ParkView. Needs a
## window (not --headless). From the repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 1600x1000 -s res://tests/render/world_capture.gd
## Optional after "--": shots=a,b (names below), out=<folder> (default
## docs/art/beta/world/), bench (GPU time with each weather), motion=0 (reduce
## motion).
##
## The land: a gentle hill, a steep hill, a mesa with sheer sides, a canyon, a
## sunken pond, terraces in 2 m steps and terraces in 4 m steps, all pushed
## through the scenario's 4 m smoothing rule like real maps. A plaza with the
## three fountains and the waterfall rock sits by the pond.

const OUT: String = "res://docs/art/beta/world/"

var view: ParkView
var park: Park
var args: Dictionary = {}
var out_dir: String = OUT


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_build_park()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	if args.get("motion", "1") == "0":
		ModelStyle.set_motion(0.0)
	_run.call_deferred()


func _build_park() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 11)
	park.scenario.start(park, lib.scenarios.get("sandbox_meadow"))
	var w: World = park.world
	var base: int = 12
	for y: int in w.height + 1:
		for x: int in w.width + 1:
			w.set_corner(x, y, base)
	# Gentle hill and steep hill.
	_hill(w, Vector2i(10, 10), 8, 5)
	_hill(w, Vector2i(27, 10), 7, 16)
	# Mesa: a raised block; smoothing makes 4 m per tile walls around it.
	_rect(w, Rect2i(41, 4, 12, 9), base + 12)
	# Canyon across the map.
	_rect(w, Rect2i(4, 24, 56, 5), base - 12)
	# Terraces: 2 m steps, then 4 m steps, three tiles deep each.
	for y: int in range(37, 52):
		for x: int in range(26, 44):
			w.set_corner(x, y, base + 2 * ((x - 26) / 3))
		for x: int in range(47, 63):
			w.set_corner(x, y, base + 4 * ((x - 47) / 3))
	ScenarioState._smooth(w)
	# Sunken pond, after smoothing so its banks stay as dug.
	_pond(w, Rect2i(6, 40, 8, 6))
	# A little plaza by the pond with the moving water pieces.
	var stroke: Array = []
	for x: int in range(5, 22):
		stroke.append(WorldArea.ground_tile(w, Vector2i(x, 48)))
	_do(WorldArea.path_place(stroke, PathNode.KIND_PATH, "paved"), "plaza path")
	_do(WorldArea.scenery_place("fountain_small", 7, 50, 0), "fountain_small")
	_do(WorldArea.scenery_place("fountain_large", 10, 50, 0), "fountain_large")
	_do(WorldArea.scenery_place("fountain_jets", 14, 50, 0), "fountain_jets")
	_do(WorldArea.scenery_place("jungle_waterfall_rock", 18, 50, 0), "waterfall")
	for p: Vector2i in [Vector2i(5, 46), Vector2i(16, 46), Vector2i(20, 46), Vector2i(22, 50)]:
		_do(WorldArea.scenery_place("tree_maple", p.x, p.y, 0), "tree")
	for i: int in 40:
		park.tick()
	print("WORLD park: %dx%d scenery=%d" % [w.width, w.height, w.scenery_ids.size()])


func _hill(w: World, c: Vector2i, r: int, h: int) -> void:
	for y: int in range(c.y - r, c.y + r + 1):
		for x: int in range(c.x - r, c.x + r + 1):
			var add: int = ScenarioState.hill_height(h, r, (x - c.x) * (x - c.x) + (y - c.y) * (y - c.y))
			w.set_corner(x, y, w.corner(x, y) + add)


func _rect(w: World, r: Rect2i, h: int) -> void:
	for y: int in range(r.position.y, r.end.y + 1):
		for x: int in range(r.position.x, r.end.x + 1):
			w.set_corner(x, y, h)


func _pond(w: World, r: Rect2i) -> void:
	var level: int = w.corner(r.position.x, r.position.y)
	for y: int in range(r.position.y + 1, r.end.y):
		for x: int in range(r.position.x + 1, r.end.x):
			w.set_corner(x, y, level - 3)
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			w.water[y * w.width + x] = level


func _do(cmd: Dictionary, label: String) -> void:
	var r: CommandResult = park.execute(cmd)
	if not r.ok:
		print("WORLD command %s refused: %s %s" % [label, r.error, str(r.data).left(200)])


## Sets the park's weather for a shot. The capture tool may change the park;
## the view never does.
func _weather(kind: String) -> void:
	var w: Weather = park.weather
	w.climate = "" if kind == "off" else "temperate"
	w.temperature = 18
	match kind:
		"sunny":
			w.kind = Weather.Kind.SUNNY
		"cloudy":
			w.kind = Weather.Kind.PARTLY_CLOUDY
		"overcast":
			w.kind = Weather.Kind.OVERCAST
		"rain":
			w.kind = Weather.Kind.LIGHT_RAIN
		"heavy":
			w.kind = Weather.Kind.HEAVY_RAIN
		"storm":
			w.kind = Weather.Kind.STORM
		"snow":
			w.kind = Weather.Kind.HEAVY_RAIN
			w.temperature = -4
		_:
			w.kind = Weather.Kind.PARTLY_CLOUDY


func _run() -> void:
	var rig: CameraRig = view.camera()
	var w: World = park.world
	var mid: Vector3 = Vector3(32 * 4.0, 12.0, 30 * 4.0)
	var plaza: Vector3 = Vector3(12 * 4.0, 12.0, 49 * 4.0)
	var shots: Array[Dictionary] = [
		{"name": "land_q0", "focus": mid, "zoom": 11.0, "q": 0},
		{"name": "land_q1", "focus": mid, "zoom": 11.0, "q": 1},
		{"name": "land_q2", "focus": mid, "zoom": 11.0, "q": 2},
		{"name": "land_q3", "focus": mid, "zoom": 11.0, "q": 3},
		{"name": "hills", "focus": Vector3(19 * 4.0, 14.0, 10 * 4.0), "zoom": 30.0, "q": 0},
		{"name": "mesa", "focus": Vector3(47 * 4.0, 20.0, 9 * 4.0), "zoom": 34.0, "q": 0},
		{"name": "mesa_q2", "focus": Vector3(47 * 4.0, 20.0, 9 * 4.0), "zoom": 34.0, "q": 2},
		{"name": "canyon", "focus": Vector3(30 * 4.0, 4.0, 26 * 4.0), "zoom": 30.0, "q": 1},
		{"name": "canyon_close", "focus": Vector3(30 * 4.0, 4.0, 26 * 4.0), "zoom": 64.0, "q": 3},
		{"name": "terraces", "focus": Vector3(44 * 4.0, 20.0, 44 * 4.0), "zoom": 30.0, "q": 0},
		{"name": "terraces_q3", "focus": Vector3(44 * 4.0, 20.0, 44 * 4.0), "zoom": 30.0, "q": 3},
		{"name": "pond", "focus": Vector3(10 * 4.0, 12.0, 43 * 4.0), "zoom": 40.0, "q": 0},
		{"name": "terrace_back", "focus": Vector3(36 * 4.0, 16.0, 37 * 4.0), "zoom": 80.0, "q": 0},
		{"name": "terrace_end", "focus": Vector3(48 * 4.0, 16.0, 50 * 4.0), "zoom": 64.0, "q": 0},
		{"name": "fountains", "focus": plaza, "zoom": 80.0, "q": 0},
		{"name": "fountains_b", "focus": plaza, "zoom": 80.0, "q": 0, "wait": 20},
		{"name": "fountain_a", "item": "fountain_large", "zoom": 96.0, "q": 0, "crop": true},
		{"name": "fountain_b", "item": "fountain_large", "zoom": 96.0, "q": 0, "crop": true, "wait": 10},
		{"name": "waterfall_a", "item": "jungle_waterfall_rock", "zoom": 96.0, "q": 0, "crop": true},
		{"name": "waterfall_b", "item": "jungle_waterfall_rock", "zoom": 96.0, "q": 0, "crop": true, "wait": 10},
		{"name": "jets_a", "item": "fountain_jets", "zoom": 96.0, "q": 0, "crop": true},
		{"name": "jets_b", "item": "fountain_jets", "zoom": 96.0, "q": 0, "crop": true, "wait": 10},
		{"name": "cloudy", "focus": plaza + Vector3(0, 0, -16), "zoom": 20.0, "q": 0, "weather": "cloudy"},
		{"name": "rain", "focus": plaza, "zoom": 48.0, "q": 0, "weather": "rain"},
		{"name": "rain_far", "focus": mid, "zoom": 14.0, "q": 0, "weather": "heavy"},
		{"name": "storm", "focus": plaza, "zoom": 64.0, "q": 0, "weather": "storm"},
		{"name": "snow", "focus": plaza, "zoom": 48.0, "q": 0, "weather": "snow"},
		{"name": "snow_far", "focus": mid, "zoom": 14.0, "q": 1, "weather": "snow"},
		{"name": "snow_close", "focus": plaza, "zoom": 96.0, "q": 0, "weather": "snow"},
		{"name": "snow_hills", "focus": Vector3(30 * 4.0, 12.0, 14 * 4.0), "zoom": 24.0, "q": 0, "weather": "snow"},
		{"name": "snow_fade", "focus": plaza, "zoom": 48.0, "q": 0, "weather": "snow", "frames": 14},
		{"name": "rain_night", "focus": plaza, "zoom": 48.0, "q": 0, "weather": "rain", "night": 1.0},
	]
	var only: String = str(args.get("shots", ""))
	for shot: Dictionary in shots:
		if only != "" and not only.split(",").has(str(shot["name"])):
			continue
		rig.reduce_motion = true
		while rig.quarter != int(shot["q"]):
			rig.rotate_quarter(1)
		rig.set_zoom(float(shot["zoom"]))
		var focus: Vector3 = shot.get("focus", Vector3.ZERO)
		if shot.has("item"):
			focus = _item_pos(str(shot["item"]))
		focus.y = w.ground_at(focus.x, focus.z)
		rig.focus_on(focus, true)
		view.set_night(float(shot.get("night", 0.0)))
		_weather(str(shot.get("weather", "off")))
		# Let the weather fade in: about three game seconds.
		if shot.has("frames"):
			# Start from clear weather, to catch a fade part way.
			_weather("off")
			for f: int in 70:
				park.tick()
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			_weather(str(shot.get("weather", "off")))
		for f: int in int(shot.get("frames", 70)) + int(shot.get("wait", 0)):
			park.tick()
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		if bool(shot.get("crop", false)):
			# The middle of the screen, twice as big, to see small parts.
			var size: Vector2i = img.get_size()
			img = img.get_region(Rect2i(size.x / 2 - 220, size.y / 2 - 190, 440, 300))
			img.resize(880, 600, Image.INTERPOLATE_NEAREST)
		var path: String = out_dir + "world_" + str(shot["name"]) + ".png"
		img.save_png(ProjectSettings.globalize_path(path))
		print("WORLD saved ", path)
	if args.has("bench"):
		await _bench()
	quit(0)


## Where the first placed item of a kind stands.
func _item_pos(def_id: String) -> Vector3:
	for id: int in park.world.scenery_ids:
		var item: Dictionary = park.world.scenery[id]
		if str(item.get("def", "")) == def_id:
			var tile: Vector2i = item["tile"]
			var half: float = World.TILE * int(item["size"]) * 0.5
			return Vector3(tile.x * World.TILE + half, 0.0, tile.y * World.TILE + half)
	return Vector3.ZERO


## GPU time and triangles with weather off and on, at three zooms.
func _bench() -> void:
	var rig: CameraRig = view.camera()
	var vp: RID = root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var mid: Vector3 = Vector3(32 * 4.0, 12.0, 30 * 4.0)
	view.set_night(0.0)
	while rig.quarter != 0:
		rig.rotate_quarter(1)
	for zoom: float in [9.0, 24.0, 64.0]:
		rig.set_zoom(zoom)
		rig.focus_on(mid, true)
		for kind: String in ["off", "cloudy", "rain", "storm", "snow", "off"]:
			_weather(kind)
			var gpu: float = 0.0
			var view_ms: float = 0.0
			for f: int in 150:
				if f % 3 == 0:
					park.tick()
				var t0: int = Time.get_ticks_usec()
				view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
				view_ms += float(Time.get_ticks_usec() - t0) / 1000.0
				await process_frame
				if f >= 30:
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 120.0
			var prims: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			var draws: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			print("WBENCH zoom=%.0f weather=%s gpu_ms=%.2f view_update_ms=%.3f draw_calls=%d primitives=%d" % [zoom, kind, gpu, view_ms / 150.0, draws, prims])
