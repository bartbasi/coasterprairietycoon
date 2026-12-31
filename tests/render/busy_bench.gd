# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Frame cost of a big busy park, drawn by the real ParkView. Builds a 128 map
## with real commands: 8 coasters of different types with trains running,
## about 20 flat rides, 25 stalls, a path grid with lamps, benches and bins,
## lots of scenery and about 1,500 guests. Then it measures the start zoom,
## zoomed out and close, by day and by night, with vsync off: frame time, GPU
## and render CPU time, the view's own CPU time per frame split by view, draw
## calls, triangles and memory. Needs a window. The park is drawn into an
## offscreen viewport the size of the owner's phone (2176x1812 at 2.33 px per
## dp), so the window can be small. From the repo root:
##     bash scripts/gpu.sh 900 --path . --resolution 640x400 -s res://tests/render/busy_bench.gd
## Optional after "--": tag=<name> (printed with each line), guests=N,
## park=grid (the default: the dense worst case) or park=bot (Clover Meadow
## played by the autopilot for six months: a realistic park) or
## park=file:<path> (a saved park, read with the JSON parser),
## size=WxH and dp=N (the drawn picture), split=1 (triangles and draw calls of
## each layer, by hiding one at a time), layers=1 (the same for GPU time),
## frames=N (measured frames per case, default 240), broken=N (the first N flat rides stay broken down), shots=1 (a PNG of each
## case to docs/art/bench/), quality=0..2 (ViewQuality.Level, default High),
## sq=N (soft shadow filter quality, default the phone's), nosun=1 (no sun
## shadows at all), gardens=1 (gardens on, all lawn at its longest, beds dry),
## casters=1 (the rides layer's shadow casters by kind), deep=<layer> (split that layer by child name too, deep=<layer>/ by its children's children), zoom=N (the start
## case at N dp per tile edge, default 24; the park screen opens at 34).
## fold=0 (every ride part casts its own shadow at every zoom), still=1 (no shader motion, for pictures to compare), sunny=0 (keep the park's own weather; by default the day is sunny, so
## the sun casts shadows), lean=0 (the crowd's old meshes, see CrowdView.lean), beds=0 (beds and clipped trees cast from the merged copies), step=1 (after the cases: Auto's step down to Low, one part at a time,
## with the time of the call, of the frames after it and the pipelines the
## renderer compiled for it).
## Headless with build=1 builds the park and prints what it placed.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const TrackView = preload("res://src/render/track_view.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
const ViewQuality = preload("res://src/render/view_quality.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const RidesView = preload("res://src/render/ride_view.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")
const ProbeCases = preload("res://src/render/probe_cases.gd")
const SceneryView = preload("res://src/render/scenery_view.gd")
const OUT: String = "res://docs/art/bench/"
## shots=1 with out=<folder> writes the pictures there instead.
var out_dir: String = ""
const MAP: int = 128
const SPINE_Y: int = 62
const ZOOMS: Array = [["start", 24.0], ["out", 8.0], ["close", 64.0]]
const LAYERS: Array[String] = ["Terrain", "Terrain/Cover", "Terrain/Meadow", "Paths", "Scenery", "Tracks", "Rides", "Crowd", "NightLights", "Weather"]
const TREES: Array[String] = ["tree_maple", "fair_tree_ball", "fair_tree_cone", "bush_round", "flower_bed", "castle_poplar", "rose_bed", "pirate_palm", "rock_small", "planter"]

var park: Park
var view: ParkView
var args: Dictionary = {}
var tag: String = ""
var coasters: Array[Ride] = []
var stats: Dictionary = {"coasters": 0, "flats": 0, "stalls": 0, "lamps": 0, "items": 0, "scenery": 0}
## The offscreen picture the park is drawn into.
var sub: SubViewport
## True for the dense built park, whose rides the bench keeps running by hand.
var grid: bool = true
var focus: Vector3 = Vector3(64.0 * World.TILE, 0.0, float(SPINE_Y) * World.TILE)


## Where a picture goes: out=<folder>, else docs/art/bench/.
func _out_path(file: String) -> String:
	return out_dir.path_join(file) if out_dir != "" else ProjectSettings.globalize_path(OUT + file)


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	tag = str(args.get("tag", "run"))
	out_dir = str(args.get("out", ""))
	if args.get("models", "") == "old":
		# Models with the full solid shader, as before 2026-12-28.
		for kind: String in ["solid", "foliage", "evergreen"]:
			ModelStyle.shared(kind).shader = ModelStyle.SOLID_SHADER
	if args.get("body", "1") == "0":
		CrowdView.shadow_body = false
	# lean=0: the crowd as it was before 2026-12-25 (plain meshes, costumes
	# on every staff figure), to measure against.
	CrowdView.lean = str(args.get("lean", "1")) != "0"
	# beds=0: flower beds, rose beds and the clipped trees cast from the
	# merged copies as before 2026-12-28 (SceneryView.LEAN_SHADOW).
	SceneryView.lean_shadows = str(args.get("beds", "1")) != "0"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	var t0: int = Time.get_ticks_msec()
	var which: String = str(args.get("park", "grid"))
	grid = which == "grid"
	if which.begins_with("file:"):
		if not _load_file(which.substr(5)):
			quit(2)
			return
	elif grid:
		_build()
	else:
		_build_bot()
	print("BUSY built in %d ms: %s guests=%d rides=%d" % [Time.get_ticks_msec() - t0, str(stats), park.guests.ids.size(), park.rides.ids.size()])
	if args.has("gardens"):
		# Gardens on, every lawn grown to its longest (tall grass everywhere)
		# and the beds dried out: the worst case for the garden view.
		park.grounds.enabled = true
		for d: int in maxi(Grounds.MAX_GROW, 10):
			park.grounds.end_day(park)
	if args.has("build"):
		quit(0)
		return
	if str(args.get("sunny", "1")) != "0":
		# A sunny day: a saved park may be in the rain, where the sun casts
		# no shadows at all (LightingView), which hides their cost.
		park.weather.kind = Weather.Kind.SUNNY
		park.weather.next_kind = Weather.Kind.SUNNY
	sub = SubViewport.new()
	var size: PackedStringArray = str(args.get("size", "2176x1812")).split("x")
	sub.size = Vector2i(int(size[0]), int(size[1]))
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.msaa_3d = root.msaa_3d
	sub.screen_space_aa = root.screen_space_aa
	sub.use_debanding = root.use_debanding
	sub.scaling_3d_mode = root.scaling_3d_mode
	sub.scaling_3d_scale = root.scaling_3d_scale
	root.add_child(sub)
	view = ParkView.new()
	sub.add_child(view)
	view.show_park(park)
	# Measure the park as it looks once every far copy is made.
	view.scenery.finish_pending()
	if str(args.get("lod", "1")) == "0":
		view.scenery.zoom_levels = false
		view.tracks.zoom_levels = false
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	if str(args.get("fold", "1")) == "0":
		RidesView.fold_shadows = false
	if args.has("still"):
		# No shader motion (sway, chases, water), so two runs' pictures
		# can be compared pixel by pixel.
		ModelStyle.set_motion(0.0)
	rig.px_per_dp = float(args.get("dp", "2.33"))
	if view.has_method("set_quality"):
		view.call("set_quality", int(args.get("quality", "1")))
	# The phone's soft shadow filter (project setting .mobile), unless told.
	ProbeCases.filter_base = int(args.get("sq", ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality.mobile", 2)))
	RenderingServer.directional_soft_shadow_filter_set_quality(int(args.get("sq", ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality.mobile", 2))) as RenderingServer.ShadowQuality)
	if args.has("atlas"):
		RenderingServer.directional_shadow_atlas_set_size(int(args["atlas"]), true)
	if args.has("nosun"):
		view.lighting.sun.shadow_enabled = false
	if args.has("reshadow"):
		# Sun shadows off for a frame and on again.
		view.lighting.sun.shadow_enabled = false
		await process_frame
		view.lighting.sun.shadow_enabled = true
	rig.camera().make_current()
	var vp: RID = sub.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	if args.has("prof"):
		await _prof()
		quit(0)
		return
	for night: bool in ([false] if args.has("dayonly") else [false, true]):
		_set_time(night)
		for z: Array in (ZOOMS.slice(0, 1) if args.has("startonly") else (ZOOMS.slice(1, 2) if args.has("outonly") else ZOOMS)):
			rig.set_zoom(float(args.get("zoom", z[1])) if str(z[0]) == "start" else float(z[1]))
			rig.focus_on(focus, true)
			var name: String = "%s_%s" % ["night" if night else "day", str(z[0])]
			await _measure(name, vp)
			await _parts(name)
			if args.has("split"):
				await _split(name, vp)
			if args.has("tally"):
				_tally(name)
			if args.has("casters"):
				await _casters(name, vp)
				_part_stats(name)
			if args.has("layers"):
				await _layers(name, vp)
			if args.has("vary"):
				await _vary(name, vp)
			if args.has("shots"):
				DirAccess.make_dir_recursive_absolute(_out_path(""))
				await RenderingServer.frame_post_draw
				sub.get_texture().get_image().save_png(_out_path("busy_%s_%s.png" % [name, tag]))
	if args.has("step"):
		await _step_parts()
	quit(0)


# ---------------------------------------------------------------- measuring


## Pipelines compiled so far, by source: canvas, mesh, surface, draw,
## specialization.
func _compiles() -> Array[int]:
	var out: Array[int] = []
	for info: RenderingServer.RenderingInfo in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		out.append(RenderingServer.get_rendering_info(info))
	return out


## Auto's step down, part by part (step=1).
func _step_parts() -> void:
	var q: ViewQuality = view.quality
	q.low = true
	for i: int in ViewQuality.PARTS.size():
		for f: int in 40:
			_step(f)
			await process_frame
		var c0: Array[int] = _compiles()
		var t0: int = Time.get_ticks_usec()
		q.apply_part(i)
		var call_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		var frames: PackedStringArray = PackedStringArray()
		var last: int = Time.get_ticks_usec()
		for f: int in 4:
			_step(f)
			await process_frame
			var now: int = Time.get_ticks_usec()
			frames.append("%.1f" % (float(now - last) / 1000.0))
			last = now
		var c1: Array[int] = _compiles()
		var d: Array[int] = []
		for k: int in c0.size():
			d.append(c1[k] - c0[k])
		print("BUSY %s step %-16s call_ms=%.2f next_frames_ms=%s compiles(canvas,mesh,surface,draw,spec)=%s" % [tag, ViewQuality.PARTS[i], call_ms, ",".join(frames), str(d)])


func _set_time(night: bool) -> void:
	var cycle: int = DayNight.CYCLE_TICKS
	var base: int = park.clock.tick - park.clock.tick % cycle + cycle
	var want: int = base + 3000
	if night:
		# evening=1: the second picture is the low evening sun (long shadows)
		# instead of night.
		var dark: float = 0.25 if args.has("evening") else 0.99
		for t: int in range(0, cycle, 50):
			if DayNight.darkness(base + t) >= dark:
				want = base + t + (0 if args.has("evening") else 600)
				break
	park.clock.tick = want
	for f: int in 3:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)


## One frame of the app: a tick every third frame (20 ticks a second at 60
## frames), guests turning onto new segments, then the view.
func _step(f: int) -> float:
	if f % 3 == 0:
		park.tick()
		if grid:
			_churn(30)
			_keep_running()
	var t0: int = Time.get_ticks_usec()
	view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
	return float(Time.get_ticks_usec() - t0) / 1000.0


func _measure(name: String, vp: RID) -> void:
	for f: int in 60:
		_step(f)
		await process_frame
	var frames: int = int(args.get("frames", "240"))
	var view_ms: float = 0.0
	var gpu: float = 0.0
	var rcpu: float = 0.0
	var worst: float = 0.0
	var last: int = Time.get_ticks_usec()
	var start: int = last
	for f: int in frames:
		view_ms += _step(f)
		await process_frame
		var now: int = Time.get_ticks_usec()
		worst = maxf(worst, float(now - last) / 1000.0)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	var n: float = float(frames)
	var vis: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var sha: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var draws: int = RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var sdraws: int = RenderingServer.viewport_get_render_info(vp, sha, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var tris: int = RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var objs: int = RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
	var stris: int = RenderingServer.viewport_get_render_info(vp, sha, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var vram: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var ram: float = float(OS.get_static_memory_usage()) / 1048576.0
	# Every pass of every viewport (the window draws only the 2D menus): the
	# Mobile renderer does not split out its shadow pass above.
	var all_draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var all_tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("BUSY %s %-11s frame_ms=%.2f worst_ms=%.2f gpu_ms=%.2f render_cpu_ms=%.2f view_ms=%.2f draws=%d objects=%d shadow_draws=%d tris=%d shadow_tris=%d all_draws=%d all_tris=%d vram_mb=%.0f ram_mb=%.0f" % [tag, name, float(last - start) / 1000.0 / n, worst, gpu / n, rcpu / n, view_ms / n, draws, objs, sdraws, tris, stris, all_draws, all_tris, vram, ram])


## The view's CPU time split by sub view, the calls ParkView.update_view makes.
func _parts(name: String) -> void:
	var parts: Dictionary = {"tracks": 0.0, "rides": 0.0, "crowd": 0.0, "riders": 0.0, "paths": 0.0, "night": 0.0, "fireworks": 0.0, "weather": 0.0}
	var xfs: Array[Transform3D] = []
	var looks: PackedInt32Array = PackedInt32Array()
	var frames: int = 120
	var rig: CameraRig = view.camera()
	# The ride view's own steps (its OpenProfile laps named "frame: ...").
	OpenProfile.clear()
	OpenProfile.on = true
	for f: int in frames:
		if f % 3 == 0:
			park.tick()
			if grid:
				_churn(30)
				_keep_running()
		var frac: float = float(f % 3) / 3.0
		xfs.clear()
		looks.resize(0)
		var t: Array[int] = [Time.get_ticks_usec()]
		view.tracks.update_view(frac, xfs, looks)
		t.append(Time.get_ticks_usec())
		view.rides.update_view(frac, xfs, looks)
		t.append(Time.get_ticks_usec())
		view.crowd.update_view(frac, rig.zoom_dp)
		t.append(Time.get_ticks_usec())
		view.crowd.set_riders(xfs, looks)
		t.append(Time.get_ticks_usec())
		view.paths.update_litter()
		t.append(Time.get_ticks_usec())
		view.night_lights.update_view(view.lighting.night(), ModelStyle.motion())
		t.append(Time.get_ticks_usec())
		view.fireworks.update_view(park.clock.tick, frac, ModelStyle.motion())
		t.append(Time.get_ticks_usec())
		var game_s: float = (float(park.clock.tick) + frac) / float(SimClock.TICKS_PER_SECOND)
		view.weather.update_view(1.0 / 60.0, game_s, rig.focus, rig.camera().size, rig.px_per_meter())
		t.append(Time.get_ticks_usec())
		var keys: Array = parts.keys()
		for i: int in keys.size():
			parts[keys[i]] = float(parts[keys[i]]) + float(t[i + 1] - t[i]) / 1000.0 / float(frames)
		await process_frame
	OpenProfile.on = false
	var line: PackedStringArray = PackedStringArray()
	for k: String in parts:
		line.append("%s=%.3f" % [k, float(parts[k])])
	print("BUSY %s %-11s view_cpu_ms %s riders=%d" % [tag, name, " ".join(line), xfs.size()])
	for k: String in OpenProfile.ms:
		if k.begins_with("frame: "):
			print("BUSY %s %-11s view_step_ms %-36s %.3f" % [tag, name, k, OpenProfile.ms[k] / float(frames)])
	OpenProfile.clear()


## vary=all or vary=<case>,<case> (names of ProbeCases.NAMES with _ for the
## spaces): the GPU time with each case on against the picture as it is,
## measured again right before each case.
func _vary(name: String, vp: RID) -> void:
	var level: int = 0
	var chunks: int = 0
	for c: Node in view.terrain.get_children():
		var g: MeshInstance3D = c.get_node_or_null("Ground") as MeshInstance3D
		if g != null and g.mesh != null:
			chunks += 1
			level += 1 if g.mesh.get_aabb().size.y < 0.001 else 0
	print("BUSY %s %-11s vary level ground chunks %d of %d" % [tag, name, level, chunks])
	var names: Array[String] = []
	if str(args["vary"]) == "all":
		names = ProbeCases.NAMES.duplicate()
	else:
		for n: String in str(args["vary"]).split(","):
			names.append(n.replace("_", " "))
	if args.has("vshots"):
		await _gpu_ms(vp)
		_shot("%s_base" % name)
	for case: String in names:
		var base: Array[float] = await _gpu_ms(vp)
		if not ProbeCases.apply(view, case, true):
			print("BUSY %s %-11s vary %-22s unknown" % [tag, name, case])
			continue
		var with: Array[float] = await _gpu_ms(vp)
		if args.has("vshots"):
			_shot("%s_%s" % [name, case.replace(" ", "_")])
		ProbeCases.apply(view, case, false)
		print("BUSY %s %-11s vary %-22s base_gpu_ms=%.3f case_gpu_ms=%.3f saved_ms=%.3f shadow_draws=%d/%d shadow_tris=%d/%d" % [tag, name, case, base[0], with[0], base[0] - with[0], int(base[1]), int(with[1]), int(base[2]), int(with[2])])


## The picture as drawn now, to docs/art/bench/busy_<label>_<tag>.png.
func _shot(label: String) -> void:
	DirAccess.make_dir_recursive_absolute(_out_path(""))
	sub.get_texture().get_image().save_png(_out_path("busy_%s_%s.png" % [label, tag]))


## Mean GPU time over the frames after a settle (no pipeline compiled for 40
## frames), with the shadow pass counts.
func _gpu_ms(vp: RID) -> Array[float]:
	var was: int = -1
	var quiet: int = 0
	for f: int in 900:
		await process_frame
		var c: Array[int] = _compiles()
		var now: int = c[1] + c[2] + c[3] + c[4]
		quiet = quiet + 1 if now == was else 0
		was = now
		if quiet >= 40:
			break
	var frames: int = int(args.get("frames", "240"))
	var gpu: float = 0.0
	for f: int in frames:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var sha: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	return [gpu / float(frames), float(RenderingServer.viewport_get_render_info(vp, sha, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)), float(RenderingServer.viewport_get_render_info(vp, sha, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))]


## Triangles and draw calls of each layer, main pass and shadows: the drop
## when the layer is hidden. Lines up the biggest first.
func _split(name: String, vp: RID) -> void:
	var base: Array[int] = await _counts(vp)
	var rows: Array = []
	var nodes: Array[Node3D] = []
	for c: Node in view.get_children():
		if c is Node3D and (c as Node3D).visible and not c is Camera3D and not c is CameraRig:
			nodes.append(c as Node3D)
	for node: Node3D in nodes:
		node.visible = false
		var less: Array[int] = await _counts(vp)
		node.visible = true
		var d: Array[int] = []
		for i: int in 4:
			d.append(base[i] - less[i])
		if d[0] + d[1] + d[2] + d[3] > 0:
			rows.append([d[1] + d[3], str(node.name), d])
	rows.sort()
	rows.reverse()
	_crowd_seen(name)
	print("BUSY %s %-11s split total draws=%d tris=%d shadow_draws=%d shadow_tris=%d" % [tag, name, base[0], base[1], base[2], base[3]])
	for r: Array in rows:
		var d: Array = r[2]
		print("BUSY %s %-11s split %-14s draws=%d tris=%d shadow_draws=%d shadow_tris=%d" % [tag, name, r[1], d[0], d[1], d[2], d[3]])
	# deep=<layer>: the same inside one layer, by child name without its number.
	# deep=<layer>/: one level further down, by the name of each child's
	# children (Paths/ splits the path chunks into paving, rails, things).
	var deep: String = str(args.get("deep", ""))
	var layer: Node = view.get_node_or_null(deep.trim_suffix("/"))
	if layer == null:
		return
	var groups: Dictionary[String, Array] = {}
	var parts: Array[Node] = []
	for c: Node in layer.get_children():
		if not deep.ends_with("/"):
			parts.append(c)
		elif c is Node3D and (c as Node3D).visible:
			parts.append_array(c.get_children())
	for c: Node in parts:
		if c is Node3D and (c as Node3D).visible:
			var key: String = str(c.name).split("_")[0]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(c)
	for key: String in groups:
		for c: Node3D in groups[key]:
			c.visible = false
		var less: Array[int] = await _counts(vp)
		for c: Node3D in groups[key]:
			c.visible = true
		print("BUSY %s %-11s deep %-14s n=%d draws=%d tris=%d shadow_draws=%d shadow_tris=%d" % [tag, name, key, groups[key].size(), base[0] - less[0], base[1] - less[1], base[2] - less[2], base[3] - less[3]])


## casters=1: the shadow casters of the rides layer by kind (ride or stall,
## and base, part, rough proxy or extra), each kind's count and the shadow
## draws it costs.
func _casters(name: String, vp: RID) -> void:
	print("BUSY %s %-11s casters fold %d at %.1f px a meter" % [tag, name, view.rides.shadow_fold(), view.camera().px_per_meter()])
	var base: Array[int] = await _counts(vp)
	var groups: Dictionary[String, Array] = {}
	for found: Node in view.rides.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = found as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var top: Node = gi
		var extra: bool = false
		while top.get_parent() != view.rides:
			if str(top.name).begins_with("Extra_"):
				extra = true
			top = top.get_parent()
		var kind: String = str(top.name).split("_")[0]
		var role: String = "proxy" if str(gi.name) == "Shadow" else ("extra" if extra else ("base" if gi.get_parent() == top else "part"))
		var key: String = kind + "/" + role
		if not groups.has(key):
			groups[key] = []
		groups[key].append(gi)
	var keys: Array[String] = groups.keys()
	keys.sort()
	for key: String in keys:
		var was: Array[int] = []
		for gi: GeometryInstance3D in groups[key]:
			was.append(gi.cast_shadow)
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var less: Array[int] = await _counts(vp)
		for i: int in groups[key].size():
			(groups[key][i] as GeometryInstance3D).cast_shadow = was[i] as GeometryInstance3D.ShadowCastingSetting
		print("BUSY %s %-11s casters %-14s n=%d shadow_draws=%d shadow_tris=%d" % [tag, name, key, groups[key].size(), base[2] - less[2], base[3] - less[3]])


## Each ride model's moving parts that cast their own shadow: how deep they
## hang (moving parts above them) and how big their shadow caster is.
## tally=1: every shadow caster in the park (not only those in view), its
## triangles summed by layer and by the kind of node (its name without
## numbers), biggest first. A multimesh counts its shown instances.
func _tally(name: String) -> void:
	var tris_of: Dictionary[Mesh, int] = {}
	var sums: Dictionary[String, Vector2i] = {}
	for layer: Node in view.get_children():
		for n: Node in layer.find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n as GeometryInstance3D
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not g.is_visible_in_tree():
				continue
			var mesh: Mesh = null
			var count: int = 1
			if g is MeshInstance3D:
				mesh = (g as MeshInstance3D).mesh
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
				var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
				mesh = mm.mesh
				count = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			if mesh == null:
				continue
			if not tris_of.has(mesh):
				tris_of[mesh] = mesh.get_faces().size() / 3
			var kind: String = str(n.name)
			var re: RegEx = RegEx.create_from_string("[0-9_@-]+")
			kind = re.sub(kind, "", true)
			var only: String = "(shadow only)" if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else ""
			var key: String = "%s/%s/%s%s" % [layer.name, kind, (re.sub(str(n.get_parent().name), "", true) if n.get_parent() != layer else ""), only]
			var was: Vector2i = sums.get(key, Vector2i.ZERO)
			sums[key] = was + Vector2i(tris_of[mesh] * count, 1)
	var rows: Array = []
	for k: String in sums:
		rows.append([sums[k].x, k, sums[k].y])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	for r: Array in rows.slice(0, 30):
		print("BUSY %s %-11s tally %8d tris  nodes=%-5d %s" % [tag, name, r[0], r[2], r[1]])


func _part_stats(name: String) -> void:
	var done: Dictionary[String, bool] = {}
	for dict_name: String in ["_rides", "_stalls"]:
		var views: Dictionary = view.rides.get(dict_name)
		for id: int in views:
			var v: Object = views[id]
			var model: ModelResult = v.get("model")
			var label: String = str((v.get("node") as Node).name)
			var key: String = str(v.get("def").get("model")) if v.get("def") != null else label
			if done.has(key):
				continue
			done[key] = true
			var shadows: Array = v.get("shadow_mis")
			var line: PackedStringArray = PackedStringArray()
			for i: int in model.parts.size():
				var mi: MeshInstance3D = shadows[i + 1] if i + 1 < shadows.size() else null
				var own: MeshInstance3D = (v.get("part_mis") as Array)[i]
				var casts: bool = (mi != null and mi.visible) or (own.visible and own.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and own.mesh != null)
				if not casts:
					continue
				var depth: int = 0
				var c: int = int(model.parts[i].get("parent", -1))
				while c >= 0 and depth < 20:
					if str(model.parts[c].get("anim", "")) != "":
						depth += 1
					c = int(model.parts[c].get("parent", -1))
				var shown: Mesh = mi.mesh if mi != null and mi.visible else own.mesh
				var moved: float = view.rides.call("part_reach", model, i, shown)
				var leaf: bool = true
				for j: int in model.parts.size():
					var c2: int = int(model.parts[j].get("parent", -1))
					while c2 >= 0 and c2 != i and j != i:
						c2 = int(model.parts[c2].get("parent", -1))
					if j != i and c2 == i and (str(model.parts[j].get("anim", "")) != "" or model.parts[j].has("boat")):
						leaf = false
				line.append("%s/d%d/%s/%.2fm" % [str(model.parts[i].get("anim", "-")), depth, "L" if leaf else "N", moved])
			print("BUSY %s %-11s parts %-28s n=%d %s" % [tag, name, key, line.size(), " ".join(line)])


## Crowd MultiMeshes whose box meets the camera's view, and the figures in
## them, against all.
func _crowd_seen(name: String) -> void:
	var planes: Array[Plane] = view.camera().camera().get_frustum()
	var seen: Vector2i = Vector2i.ZERO
	var all: Vector2i = Vector2i.ZERO
	for c: Node in view.crowd.get_children():
		var mmi: MultiMeshInstance3D = c as MultiMeshInstance3D
		if mmi == null or not mmi.visible or mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var n: int = mmi.multimesh.visible_instance_count
		all += Vector2i(1, n)
		var box: AABB = mmi.global_transform * mmi.get_aabb()
		var inside: bool = true
		for pl: Plane in planes:
			var far_corner: Vector3 = Vector3(box.end.x if pl.normal.x < 0.0 else box.position.x, box.end.y if pl.normal.y < 0.0 else box.position.y, box.end.z if pl.normal.z < 0.0 else box.position.z)
			if pl.is_point_over(far_corner):
				inside = false
				break
		if inside:
			seen += Vector2i(1, n)
	print("BUSY %s %-11s crowd layers seen %d of %d, figures %d of %d" % [tag, name, seen.x, all.x, seen.y, all.y])


## [draws, tris, shadow draws, shadow tris] of the last frame drawn.
func _counts(vp: RID) -> Array[int]:
	for f: int in 3:
		_step(f)
		await process_frame
	await RenderingServer.frame_post_draw
	var vis: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var sha: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var dc: int = RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	var pr: int = RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
	return [RenderingServer.viewport_get_render_info(vp, vis, dc), RenderingServer.viewport_get_render_info(vp, vis, pr), RenderingServer.viewport_get_render_info(vp, sha, dc), RenderingServer.viewport_get_render_info(vp, sha, pr)]


## GPU time with one layer hidden at a time; the drop is that layer's cost.
func _layers(name: String, vp: RID) -> void:
	var line: PackedStringArray = PackedStringArray()
	for label: String in [""] + LAYERS:
		var node: Node3D = view.get_node_or_null(label) as Node3D if label != "" else null
		if node != null:
			node.visible = false
		var gpu: float = 0.0
		for f: int in 90:
			_step(f)
			await process_frame
			if f >= 30:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 60.0
		line.append("%s=%.2f" % [label if label != "" else "all", gpu])
		if node != null:
			node.visible = true
	# The same with only the layer's shadows off.
	for label: String in ["Terrain", "Paths", "Scenery", "Tracks", "Rides", "Crowd"]:
		var node: Node = view.get_node_or_null(label)
		if node == null:
			continue
		var held: Dictionary = {}
		for g: Node in node.find_children("*", "GeometryInstance3D", true, false):
			held[g] = (g as GeometryInstance3D).cast_shadow
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gpu: float = 0.0
		for f: int in 90:
			_step(f)
			await process_frame
			if f >= 30:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 60.0
		line.append("%s_noshadow=%.2f" % [label, gpu])
		for g: Variant in held:
			# A view may free a node while the frames run.
			if is_instance_valid(g):
				(g as GeometryInstance3D).cast_shadow = held[g]
	print("BUSY %s %-11s gpu_ms_without %s" % [tag, name, " ".join(line)])


## Finer timing inside the costly views, for finding what to make cheaper.
func _prof() -> void:
	var rig: CameraRig = view.camera()
	rig.set_zoom(24.0)
	rig.focus_on(Vector3(64.0 * World.TILE, 0.0, float(SPINE_Y) * World.TILE), true)
	for f: int in 5:
		_step(f)
		await process_frame
	var acc: Dictionary = {}
	var frames: int = 120
	var xfs: Array[Transform3D] = []
	var looks: PackedInt32Array = PackedInt32Array()
	for f: int in frames:
		if f % 3 == 0:
			park.tick()
			_churn(30)
			_keep_running()
		var frac: float = float(f % 3) / 3.0
		var tick: int = park.clock.tick
		var tt: float = (float(tick) + frac) / float(SimClock.TICKS_PER_SECOND)
		xfs.clear()
		looks.resize(0)
		var a: int = Time.get_ticks_usec()
		view.rides._sync_rides(tick, frac, tt, 1.0 / 60.0, xfs, looks)
		var b: int = Time.get_ticks_usec()
		view.rides._sync_stalls(tt, 1.0 / 60.0)
		var c: int = Time.get_ticks_usec()
		view.rides._sync_gates()
		var d: int = Time.get_ticks_usec()
		var cars: int = 0
		for r: Ride in coasters:
			for t: int in r.track.train_count:
				for k: int in r.track.cars:
					r.track.car_transform(t, k, frac)
					cars += 1
		var e: int = Time.get_ticks_usec()
		for r: Ride in coasters:
			var look: String = str(view.tracks._rides[r.id].look["train"])
			for t: int in r.track.train_count:
				for k: int in r.track.cars:
					TrackView.car_motion(TrackView.car_frame(Transform3D.IDENTITY, look), r.track, look, t, k, frac)
		var g: int = Time.get_ticks_usec()
		for r: Ride in coasters:
			view.tracks._splashes(view.tracks._rides[r.id], r.track, frac)
		var h: int = Time.get_ticks_usec()
		var parts: int = 0
		for id: int in view.rides._rides:
			var mv: Variant = view.rides._rides[id]
			parts += mv.parts.size()
			view.rides._pose(mv, 1.0, tt, 1.0 / 60.0)
		var i: int = Time.get_ticks_usec()
		var before_n: int = xfs.size()
		for id: int in park.rides.ids:
			var r: Ride = park.rides.ride(id)
			if r.track == null and view.rides._rides.has(id):
				view.rides._riders(view.rides._rides[id], r, xfs, looks)
		var j: int = Time.get_ticks_usec()
		if f == 0:
			print("BUSY prof flat riders drawn=%d" % (xfs.size() - before_n))
		view.tracks.update_view(frac, xfs, looks)
		var k2: int = Time.get_ticks_usec()
		for r: Ride in coasters:
			view.tracks._trains(view.tracks._rides[r.id], r, frac, xfs, looks)
		var l2: int = Time.get_ticks_usec()
		view.tracks._zoom_level()
		var m2: int = Time.get_ticks_usec()
		for kv: Array in [["tracks_all", k2 - j], ["tracks_trains", l2 - k2], ["zoom_level", m2 - l2], ["sync_rides", b - a], ["sync_stalls", c - b], ["gates", d - c], ["car_transform", e - d], ["car_frame_motion", g - e], ["splashes", h - g], ["pose_only", i - h], ["riders_only", j - i]]:
			acc[kv[0]] = float(acc.get(kv[0], 0.0)) + float(kv[1]) / 1000.0 / float(frames)
		if f == 0:
			print("BUSY prof cars=%d flat_parts=%d stalls=%d" % [cars, parts, view.rides._stalls.size()])
		await process_frame
	print("BUSY prof ms ", acc)
	for id: String in TREES:
		var d: SceneryDef = park.defs.scenery_item(id)
		var m: ModelResult = view._models.get_model(d.model, d.model_params, Vector3(3.0, maxf(float(d.clearance) * 0.8, 1.0), 3.0))
		var t0: int = Time.get_ticks_usec()
		var far: ArrayMesh = MeshFar.simplify(m.mesh)
		print("BUSY model %-16s tris=%d far=%d (%d us) shadow35=%d shadow5=%d aabb=%s" % [id, m.mesh.get_faces().size() / 3, far.get_faces().size() / 3, Time.get_ticks_usec() - t0, MeshFar.cluster(m.mesh, 0.35).get_faces().size() / 3, MeshFar.cluster(m.mesh, 0.5).get_faces().size() / 3, m.mesh.get_aabb().size])
	# Triangles by mesh, instances times triangles, for every layer.
	var by: Dictionary = {}
	for layer: String in LAYERS:
		var node: Node = view.get_node_or_null(layer)
		if node == null:
			continue
		for n: Node in node.find_children("*", "GeometryInstance3D", true, false):
			var mesh: Mesh = null
			var count: int = 1
			if n is MultiMeshInstance3D:
				var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
				if mm == null:
					continue
				mesh = mm.mesh
				count = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			elif n is MeshInstance3D:
				mesh = (n as MeshInstance3D).mesh
			if mesh == null:
				continue
			var tris: int = 0
			for s: int in mesh.get_surface_count():
				var arr: Array = mesh.surface_get_arrays(s)
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				@warning_ignore("integer_division")
				tris += ((idx as PackedInt32Array).size() if idx != null and (idx as PackedInt32Array).size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			var key: String = "%s/%s" % [layer, str(n.name).left(20) if not n is MultiMeshInstance3D else str(mesh.resource_name if mesh.resource_name != "" else mesh.get_rid().get_id())]
			var e: Array = by.get(key, [0, 0, tris])
			e[0] = int(e[0]) + count
			e[1] = int(e[1]) + count * tris
			by[key] = e
	var rows: Array = []
	for k: String in by:
		rows.append([int(by[k][1]), k, int(by[k][0]), int(by[k][2])])
	rows.sort()
	rows.reverse()
	for r: Array in rows.slice(0, 25):
		print("BUSY tris %8d  %-40s n=%d each=%d" % [r[0], r[1], r[2], r[3]])


func _keep_running() -> void:
	# broken=N: the first N flat rides stay broken down (their signs show).
	var broken: int = int(args.get("broken", "0"))
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if broken > 0 and r.track == null:
			r.state = Ride.State.BROKEN
			broken -= 1
	for r: Ride in coasters:
		if r.state != Ride.State.TESTING and r.state != Ride.State.OPEN:
			park.execute(RideArea.ride_test(r.id, false))
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.track == null and r.state != Ride.State.BROKEN and r.phase_end < park.clock.tick + 100:
			r.phase = Ride.Phase.RUNNING
			r.phase_start = park.clock.tick
			r.phase_end = park.clock.tick + 4000


## About 30 guests a tick turn onto a new segment, as at 2,000 guests.
func _churn(count: int) -> void:
	var ids: PackedInt32Array = park.guests.ids
	if ids.is_empty():
		return
	var tick: int = park.clock.tick
	for k: int in count:
		var g: Guest = park.guests.by_id.get(ids[(tick * 37 + k * 101) % ids.size()])
		if g == null or g.state != Guest.State.WALKING:
			continue
		var d: Vector3 = g.seg_b - g.seg_a
		var back: Vector3 = g.seg_a
		g.seg_a = g.seg_b
		g.seg_b = back if d.length() > 0.1 else g.seg_b + Vector3(4, 0, 0)
		g.seg_t0 = tick
		g.seg_t1 = tick + 60


# ---------------------------------------------------------------- building


## Clover Meadow as the autopilot plays it for six months: real guests,
## the map's own trees, the bot's rides, stalls and paths.
func _build_bot() -> void:
	park = ParkSetup.new_park(1, ParkSetup.SLICE)
	var bot: RefCounted = Autopilot.new()
	bot.run(park, SimClock.TICKS_PER_MONTH * 6)
	park.events.drain()
	focus = Vector3(26.0 * World.TILE, 0.0, 26.0 * World.TILE)
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.track != null:
			coasters.append(r)
		stats["flats" if r.track == null else "coasters"] = int(stats["flats" if r.track == null else "coasters"]) + 1
	stats["stalls"] = park.stalls.ids.size()
	stats["scenery"] = park.world.scenery_ids.size()


## A saved park from a file (park=file:<path>). The view looks at the middle
## of the crowd.
func _load_file(path: String) -> bool:
	var text: String = FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		print("BUSY could not read ", path)
		return false
	park = SaveStore.park_from_dict(data as Dictionary, ParkSetup.library())
	if park == null:
		print("BUSY could not load ", path, ": ", SaveStore.last_error)
		return false
	var sum: Vector3 = Vector3.ZERO
	var n: int = 0
	for id: int in park.guests.ids:
		var g: Guest = park.guests.by_id.get(id)
		if g != null:
			sum += g.seg_a
			n += 1
	focus = sum / float(n) if n > 0 else Vector3(park.world.gate_tile.x * World.TILE, 0.0, park.world.gate_tile.y * World.TILE)
	focus.y = 0.0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.track != null:
			coasters.append(r)
		stats["flats" if r.track == null else "coasters"] = int(stats["flats" if r.track == null else "coasters"]) + 1
	stats["stalls"] = park.stalls.ids.size()
	stats["scenery"] = park.world.scenery_ids.size()
	return true


func _build() -> void:
	park = Fx.park(MAP)
	_coasters()
	_paths()
	_flats()
	_stalls()
	_items()
	_scenery()
	for i: int in 2400:
		park.tick()
		_keep_running()
	park.events.drain()
	_guests(int(args.get("guests", "1500")))


func _coasters() -> void:
	var mouse: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "curve_tight_r", "straight", "curve_tight_r", "slope_0_m1", "slope_m1_0", "straight"]
	var launch: Array = Fx.times("straight:launch", 6)
	launch.append_array(Fx.hill(5, false))
	var types: Array = [
		["looping_coaster", _join(Fx.hill(6), ["straight", "loop_medium_r", "straight"])],
		["wooden_coaster", _join(Fx.hill(7), Fx.hill(3, false))],
		["junior_coaster", _join(Fx.hill(3), ["straight"])],
		["inverted_coaster", _join(Fx.hill(5), ["straight", "corkscrew_r", "straight"])],
		["mine_train", _join(Fx.hill(4), ["straight"])],
		["launched_coaster", launch],
		["wild_mouse", mouse],
		["suspended_coaster", _join(Fx.hill(4), ["straight", "straight"])],
	]
	var spots: Array[Vector2i] = []
	for x: int in [6, 68, 100]:
		for y: int in [4, 18, 32, 46]:
			spots.append(Vector2i(x, y))
	var next: int = 0
	for t: Array in types:
		while next < spots.size():
			var at: Vector2i = spots[next]
			next += 1
			var before: PackedInt32Array = park.rides.ids.duplicate()
			var r: Ride = Fx.layout(park, at.x, at.y, 0, t[1], true, true, str(t[0]))
			if r != null and r.track.is_circuit_complete():
				park.execute(RideArea.ride_test(r.id, false))
				_riders(r)
				coasters.append(r)
				stats["coasters"] = int(stats["coasters"]) + 1
				break
			print("BUSY %s did not fit at %s" % [t[0], at])
			for id: int in park.rides.ids:
				if not before.has(id):
					park.execute(RideArea.ride_demolish(id))


func _join(a: Array, b: Array) -> Array:
	var out: Array = a.duplicate()
	out.append_array(b)
	return out


## A spine across the map and a branch south every 8 tiles.
func _paths() -> void:
	var spine: Array = []
	for x: int in range(2, MAP - 2):
		spine.append([x, SPINE_Y, 0, -1])
	park.execute(WorldArea.path_place(spine, PathNode.KIND_PATH, "paved"))
	for bx: int in range(4, MAP - 4, 8):
		var branch: Array = []
		for y: int in range(SPINE_Y + 1, MAP - 3):
			branch.append([bx, y, 0, -1])
		park.execute(WorldArea.path_place(branch, PathNode.KIND_PATH, "paved"))


func _flats() -> void:
	var ids: Array = []
	for id: String in park.defs.rides:
		var d: RideDef = park.defs.rides[id]
		if d.kind == "flat" and d.track.is_empty() and d.mode != "boat_hire":
			ids.append(id)
	ids.sort()
	var placed: int = 0
	for y: int in range(SPINE_Y + 3, MAP - 8, 12):
		for bx: int in range(4, MAP - 12, 8):
			if placed >= 20 or ids.is_empty():
				return
			var def_id: String = ids[placed % ids.size()]
			for rot: int in 4:
				if park.execute(RideArea.ride_place(def_id, bx + 2, y, rot)).ok:
					placed += 1
					stats["flats"] = placed
					break


func _stalls() -> void:
	var ids: Array = park.defs.stalls.keys()
	ids.sort()
	var placed: int = 0
	for x: int in range(3, MAP - 3):
		if placed >= 25:
			return
		if x % 8 == 4:
			continue
		var def_id: String = str(ids[placed % ids.size()])
		if park.execute(RideArea.stall_place(def_id, x, SPINE_Y - 1, 2)).ok or park.execute(RideArea.stall_place(def_id, x, SPINE_Y - 1, 0)).ok:
			placed += 1
			stats["stalls"] = placed


func _items() -> void:
	var w: World = park.world
	var ids: Array = w.paths.nodes.keys()
	ids.sort()
	for k: int in ids.size():
		var n: PathNode = w.paths.nodes[ids[k]]
		if n.kind == PathNode.KIND_ROAD:
			continue
		for e: int in 4:
			if n.links[e] != 0:
				continue
			var def_id: String = "lamp" if (k + e) % 2 == 0 else ("bench" if (k + e) % 3 == 0 else "litter_bin")
			if park.execute(WorldArea.item_place(n.id, e, def_id)).ok:
				stats["items"] = int(stats["items"]) + 1
				if def_id == "lamp":
					stats["lamps"] = int(stats["lamps"]) + 1
				break


## Trees, bushes, flowers and rocks on most free tiles south of the spine and
## between the coasters.
func _scenery() -> void:
	var placed: int = 0
	for y: int in range(2, MAP - 2):
		for x: int in range(2, MAP - 2):
			var h: int = (x * 7 + y * 13) % 5
			if h > 1 or park.world.has_elements(Vector2i(x, y)):
				continue
			if park.execute(WorldArea.scenery_place(TREES[(x * 3 + y * 5) % TREES.size()], x, y, (x + y) % 4)).ok:
				placed += 1
	stats["scenery"] = placed


## Guests to sit in a coaster's seats.
func _riders(r: Ride) -> void:
	var seats: int = r.track.seats_per_train() * r.track.train_count
	if r.riders.size() < seats:
		r.riders.resize(seats)
	for i: int in seats:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.RIDING
		g.look = (i * 7 + 3) % 16
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
		r.riders[i] = g.id


## Walking guests spread over the paths, with some sitting on flat rides.
func _guests(count: int) -> void:
	var nodes: Array[PathNode] = []
	var keys: Array = park.world.paths.nodes.keys()
	keys.sort()
	for id: int in keys:
		var n: PathNode = park.world.paths.nodes[id]
		if n.kind != PathNode.KIND_ROAD:
			nodes.append(n)
	if nodes.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var tick: int = park.clock.tick
	var walkers: PackedInt32Array = PackedInt32Array()
	for i: int in count:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.WALKING
		g.look = rng.randi_range(0, 511)
		var a: PathNode = nodes[rng.randi_range(0, nodes.size() - 1)]
		var d: int = rng.randi_range(0, 3)
		var b: PathNode = park.world.paths.node(a.links[d]) if a.links[d] != 0 else a
		var off: Vector3 = Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
		g.seg_a = a.center() + off
		g.seg_b = b.center() + off
		g.seg_t0 = tick - rng.randi_range(0, 40)
		g.seg_t1 = g.seg_t0 + 60
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
		walkers.append(g.id)
	var wi: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.track != null:
			continue
		var seats: int = maxi(r.riders.size(), 16)
		r.riders.resize(seats)
		for s: int in seats:
			r.riders[s] = walkers[wi % walkers.size()] if s % 3 != 2 else 0
			wi += 1
