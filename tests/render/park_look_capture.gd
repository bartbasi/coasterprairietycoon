# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of a busy, real park at the zoom people play at, to judge the look:
## Clover Meadow as the autopilot plays it for some months, drawn by the real
## ParkView on the Fold's cover screen, the open Fold and a phone, by day, at
## sunset, at night and in the rain. The same seed and camera every run, so a
## "before" and an "after" set line up. Each shot also prints the GPU time and
## draw calls. Needs a window. From the repo root:
##     bash scripts/gpu.sh 900 --path . --resolution 640x400 -s res://tests/render/park_look_capture.gd -- tag=before
## Optional after "--": tag=<name> (default "now"), months=N (default 6),
## forms=cover,fold,phone, whens=day,sunset,night,rain, zoom=N (default 24),
## crop=1 (also a crop of the middle at full size), low=1 (the Low graphics
## setting), busy=1 (the busy test park, tests/sim/busy_park.gd, with guests
## in groups, played for the months instead of the autopilot's slice),
## scenario=<id> (that campaign park with its own start park, played by the
## autopilot for the months), parts=1 (after each shot, print what the
## frame costs without some costly settings; parts=all also hides each part
## of the view in turn), sandbox=N (a new flat sandbox N tiles a side, all
## land owned, gardens on and the grass grown to full length wherever it
## grows; the camera on its middle; parts then also measures it without the
## gardens' grass), at=x,y (the camera on this tile instead), edges=N (a
## flat sandbox with N walls, fences and hedges on tile edges round little
## rooms, some two levels high and some on a slope; parts then also
## measures it with seeing inside on).
## PNGs go to docs/art/park_look/ (not committed).

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const BusyPark: GDScript = preload("res://tests/sim/busy_park.gd")
const ViewQuality: GDScript = preload("res://src/render/view_quality.gd")
const OUT: String = "res://docs/art/park_look/"
const FORMS: Dictionary = {
	"cover": [Vector2i(2316, 904), 2.625],
	"fold": [Vector2i(2176, 1812), 2.4],
	"phone": [Vector2i(2340, 1080), 3.0],
}

var args: Dictionary = {}
var park: Park
var view: ParkView
var sub: SubViewport
var focus: Vector3 = Vector3.ZERO


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	var t0: int = Time.get_ticks_msec()
	var ticks: int = SimClock.TICKS_PER_MONTH * int(args.get("months", "6"))
	if args.has("edges"):
		park = _edge_sandbox(int(args["edges"]))
	elif args.has("sandbox"):
		park = _grown_sandbox(int(args["sandbox"]))
	elif args.has("busy"):
		park = (BusyPark.call("make", 5, ticks, true) as Dictionary)["park"]
	elif args.has("scenario"):
		var lib: DefLibrary = DefLoader.new().load_all()
		park = Park.new(lib, 5)
		park.scenario.start(park, lib.scenarios.get(str(args["scenario"])))
		var pilot: RefCounted = Autopilot.new()
		pilot.run(park, ticks)
	else:
		park = ParkSetup.new_park(1, ParkSetup.SLICE)
		var bot: RefCounted = Autopilot.new()
		bot.run(park, ticks)
	park.events.drain()
	print("LOOK park built in %d ms: guests=%d rides=%d stalls=%d" % [Time.get_ticks_msec() - t0, park.guests.ids.size(), park.rides.ids.size(), park.stalls.ids.size()])
	focus = _busiest()
	if args.has("sandbox") or args.has("edges"):
		focus = Vector3(park.world.width * 2.0, 0.0, park.world.height * 2.0)
		focus.y = park.world.ground_at(focus.x, focus.z)
	if args.has("at"):
		var xy: PackedStringArray = str(args["at"]).split(",")
		focus = Vector3((float(xy[0]) + 0.5) * World.TILE, 0.0, (float(xy[1]) + 0.5) * World.TILE)
		focus.y = park.world.ground_at(focus.x, focus.z)
	var tag: String = str(args.get("tag", "now"))
	var forms: PackedStringArray = str(args.get("forms", "cover,fold,phone")).split(",", false)
	var whens: PackedStringArray = str(args.get("whens", "day,sunset,night,rain")).split(",", false)
	var base_tick: int = park.clock.tick - park.clock.tick % DayNight.CYCLE_TICKS + DayNight.CYCLE_TICKS
	for form: String in forms:
		var f: Array = FORMS[form]
		_make_view(f[0])
		var rig: CameraRig = view.camera()
		rig.reduce_motion = true
		rig.px_per_dp = float(f[1])
		rig.set_zoom(float(args.get("zoom", "24")))
		rig.focus_on(focus, true)
		rig.camera().make_current()
		for when: String in whens:
			var tick: int = base_tick + 3000
			match when:
				"sunset":
					tick = base_tick + DayNight.DUSK_START - 300
				"night":
					tick = base_tick + DayNight.NIGHT_START + 1500
			park.clock.tick = tick
			_weather("rain" if when == "rain" else "off")
			# Let the light and weather settle, with the park running.
			for i: int in 150:
				park.tick()
				view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
				await process_frame
			park.clock.tick = tick
			for i: int in 3:
				view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
				await process_frame
			var vp: RID = sub.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(vp, true)
			var gpu: float = 0.0
			var n: int = 60
			for i: int in n:
				view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			var draws: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			var tris: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			await RenderingServer.frame_post_draw
			var img: Image = sub.get_texture().get_image()
			var label: String = "%s_%s_%s" % [tag, form, when]
			img.save_png(ProjectSettings.globalize_path(OUT + label + ".png"))
			if args.has("crop"):
				var c: Vector2i = img.get_size() / 2
				img.get_region(Rect2i(c - Vector2i(500, 300), Vector2i(1000, 600))).save_png(ProjectSettings.globalize_path(OUT + label + "_crop.png"))
			print("LOOK %s: gpu %.2f ms, draws %d, tris %d" % [label, gpu / n, draws, tris])
			if args.has("parts"):
				await _parts(vp, label, gpu / n)
		sub.queue_free()
		await process_frame
	quit(0)


## The frame's cost with each part of the view hidden in turn, against full.
func _parts(vp: RID, label: String, full: float) -> void:
	var parts: Array[Node3D] = []
	for c: Node in view.get_children() if str(args.get("parts")) == "all" else []:
		if c is Node3D and (c as Node3D).visible:
			parts.append(c as Node3D)
			for g: Node in c.get_children():
				if g is Node3D and (g as Node3D).visible and c.get_child_count() <= 12:
					parts.append(g as Node3D)
	for part: Node3D in parts:
		part.visible = false
		var gpu: float = 0.0
		for i: int in 8:
			await process_frame
		for i: int in 40:
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		part.visible = true
		print("PART %s %s: %.2f ms without it (saves %.2f)" % [label, str(view.get_path_to(part)), gpu / 40.0, full - gpu / 40.0])
	# Settings that a part's own update would set back each frame.
	var ground: ShaderMaterial = ModelStyle.shared("ground")
	var sun: DirectionalLight3D = view.get_node_or_null("Lighting/Sun") as DirectionalLight3D
	var whats: Array[String] = ["ground masks", "ground warm light", "sun shadows"]
	var tall: Node3D = view.find_child("TallGrass", true, false) as Node3D
	if args.has("sandbox"):
		whats.append("gardens grass")
	if args.has("edges") and view.has_method("set_see_inside"):
		whats.append("see inside on")
	for what: String in whats:
		var gpu: float = 0.0
		for i: int in 48:
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			match what:
				"ground masks":
					ground.set_shader_parameter("mask_on", 0.0)
				"ground warm light":
					ground.set_shader_parameter("warm_tint", Vector3.ZERO)
				"sun shadows":
					if sun != null:
						sun.shadow_enabled = false
				"see inside on":
					if i == 0:
						view.call("set_see_inside", true)
				"gardens grass":
					ground.set_shader_parameter("grass_on", 0.0)
					if tall != null:
						tall.visible = false
			await process_frame
			if i >= 8:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		print("PART %s no %s: %.2f ms (saves %.2f)" % [label, what, gpu / 40.0, full - gpu / 40.0])
		ground.set_shader_parameter("mask_on", 1.0)
		if sun != null:
			sun.shadow_enabled = true
		if what == "see inside on":
			view.call("set_see_inside", false)
		if what == "gardens grass":
			ground.set_shader_parameter("grass_on", 1.0)
			if tall != null:
				tall.visible = true


func _make_view(px: Vector2i) -> void:
	sub = SubViewport.new()
	sub.size = px
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.msaa_3d = root.msaa_3d
	sub.screen_space_aa = root.screen_space_aa
	sub.use_debanding = root.use_debanding
	root.add_child(sub)
	view = ParkView.new()
	sub.add_child(view)
	view.show_park(park)
	view.scenery.finish_pending()
	if args.has("low"):
		view.quality.set_level(ViewQuality.Level.LOW)


## A new flat sandbox, size tiles a side, all owned, gardens on, its grass
## grown to full length everywhere it grows (the capture tool may change the
## park; the view never does).
func _grown_sandbox(size: int) -> Park:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 5)
	p.scenario.start(p, ScenarioDef.make_sandbox({"size": size, "terrain": "flat", "seed": 3}))
	for y: int in p.world.height:
		for d: int in Grounds.MAX_GROW:
			p.grounds.grow_row(p, y)
	return p


## A flat 64 tile sandbox with count edge pieces round 3 by 3 tile rooms:
## stone and plank walls, hedges and fences, every other room two levels
## high, the east rooms on a slope rising 1 m a tile.
func _edge_sandbox(count: int) -> Park:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 5)
	p.scenario.start(p, ScenarioDef.make_sandbox({"size": 64, "terrain": "flat", "seed": 3}))
	var w: World = p.world
	var base: int = w.corner(0, 0)
	for y: int in range(0, 65):
		for x: int in range(44, 65):
			w.set_corner(x, y, base + mini(x - 44, 12))
	var defs: Array[String] = ["castle_wall_battlement", "fair_wall_plank", "hedge", "fence_picket"]
	var placed_n: int = 0
	var room: int = 0
	while placed_n < count and room < 400:
		var o: Vector2i = Vector2i(4 + (room % 14) * 4, 4 + (room / 14) * 4)
		if o.y > 56:
			break
		var def: String = defs[room % defs.size()]
		var levels: int = 2 if room % 2 == 0 and def != "fence_picket" else 1
		for level: int in levels:
			for i: int in 3:
				for e: Array in [[Vector2i(o.x + i, o.y), 0], [Vector2i(o.x + i, o.y + 2), 2], [Vector2i(o.x, o.y + i), 3], [Vector2i(o.x + 2, o.y + i), 1]]:
					if placed_n >= count:
						break
					w.add_edge_scenery(def, e[0], e[1], level, 0, 0, 0, true)
					placed_n += 1
		room += 1
	print("LOOK edge pieces placed: ", placed_n)
	return p


## The middle of the park's rides and stalls, where people would look.
func _busiest() -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	var n: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		sum += Vector3((float(r.tile.x) + 0.5) * World.TILE, 0.0, (float(r.tile.y) + 0.5) * World.TILE)
		n += 1
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		sum += Vector3((float(s.tile.x) + 0.5) * World.TILE, 0.0, (float(s.tile.y) + 0.5) * World.TILE)
		n += 1
	if n == 0:
		return Vector3(26.0 * World.TILE, 0.0, 26.0 * World.TILE)
	var at: Vector3 = sum / float(n)
	at.y = park.world.ground_at(at.x, at.z)
	return at


## Sets the park's weather for a shot. The capture tool may change the park;
## the view never does.
func _weather(kind: String) -> void:
	var w: Weather = park.weather
	w.climate = "" if kind == "off" else "temperate"
	w.temperature = 18
	w.kind = Weather.Kind.LIGHT_RAIN if kind == "rain" else Weather.Kind.SUNNY
