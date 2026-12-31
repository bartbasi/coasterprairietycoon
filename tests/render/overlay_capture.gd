# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of every views overlay and the ride heights, day and night, normal
## and high contrast, at play zoom; or, with bench=1, frame times with an
## overlay on and off in a park with many guests. Needs a window.
##     bash scripts/gpu.sh 600 --path . --resolution 2316x904 -s res://tests/render/overlay_capture.gd -- out=<folder> tag=cover px=2.5
##     bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/render/overlay_capture.gd -- bench=1 guests=1000
## out= is a folder outside the repo (default user://overlay_capture/).

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const KINDS: Array[StringName] = [&"happiness", &"litter", &"queues", &"zones", &"scenery", &"land", &"lit", &"heights"]

var view: ParkView
var park: Park
var args: Dictionary = {}
var out: String = "user://overlay_capture/"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out = str(args.get("out", out))
	if not out.ends_with("/"):
		out += "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out) if out.begins_with("user://") or out.begins_with("res://") else out)
	park = ParkSetup.new_park(1, ParkSetup.SLICE)
	var bot: RefCounted = Autopilot.new()
	bot.run(park, SimClock.TICKS_PER_MONTH * int(str(args.get("months", "6"))))
	_guests(int(str(args.get("guests", "0"))))
	_zones()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().px_per_dp = float(str(args.get("px", "1.0")))
	view.camera().reduce_motion = true
	_run.call_deferred()


## Lets guests in until n are in the park (as tests/render/open_bench.gd).
func _guests(want: int) -> void:
	var warm: int = 0
	while want > 0 and park.guests.in_park < want and warm < 12000:
		for k: int in 2:
			if park.guests.in_park < want:
				park.guests._spawn(park, park.clock.tick)
		park.tick()
		warm += 1
	park.events.drain()


## Patrol zones for the first three staff: blocks of cells near the gate.
func _zones() -> void:
	var gate: Vector2i = park.world.gate_tile
	var cell: Vector2i = Vector2i(gate.x / StaffStore.ZONE_CELL, gate.y / StaffStore.ZONE_CELL)
	var n: int = 0
	for id: int in park.staff.ids:
		var cells: Array = []
		for dy: int in 3:
			for dx: int in 3:
				var c: Vector2i = cell + Vector2i(dx - 3 + n * 2, dy - 2 - n)
				if c.x >= 0 and c.y >= 0:
					cells.append([c.x, c.y])
		var r: CommandResult = park.execute(StaffArea.staff_zone(id, cells))
		print("CAP zone for %d: %s" % [id, "ok" if r.ok else r.error])
		n += 1
		if n >= 3:
			break


## The middle of the guests in the park, where most is going on.
func _busy_point() -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	for id: int in park.guests.ids:
		var g: Guest = park.guests.by_id[id]
		if g.is_on_path() and g.inside:
			sum += g.position_at(park.clock.tick)
			count += 1
	if count == 0:
		var w: World = park.world
		return Vector3(w.gate_tile.x * World.TILE, 0.0, w.gate_tile.y * World.TILE)
	return sum / count


func _frames(n: int, tick: bool) -> void:
	for f: int in n:
		if tick:
			park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = out + name + ".png"
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("user://") or path.begins_with("res://") else path)
	print("CAP saved ", path)


func _run() -> void:
	var rig: CameraRig = view.camera()
	var at: Vector3 = _busy_point()
	at.y = park.world.ground_at(at.x, at.z)
	rig.set_zoom(float(str(args.get("zoom", "24"))))
	rig.focus_on(at, true)
	await _frames(30, true)
	if args.has("bench"):
		await _bench()
		quit(0)
		return
	var tag: String = str(args.get("tag", "shot"))
	var only: String = str(args.get("only", ""))
	for night: int in 2:
		view.set_night(float(night))
		for hc: int in 2:
			view.set_high_contrast(hc == 1)
			for kind: StringName in KINDS:
				if only != "" and not only.split(",").has(String(kind)):
					continue
				if kind == &"heights":
					view.set_overlay(&"")
					view.set_heights_view(true)
				else:
					view.set_heights_view(false)
					view.set_overlay(kind)
				await _frames(2, false)
				view.overlays.finish_now()
				await _frames(3, false)
				await _shoot("%s_%s_%s_%s" % [tag, kind, "night" if night == 1 else "day", "hc" if hc == 1 else "normal"])
	view.set_overlay(&"")
	view.set_heights_view(false)
	await _frames(3, false)
	await _shoot("%s_none_day_normal" % tag)
	quit(0)


## Frame times, ticking at 1x, with each overlay off and on at two zooms.
func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("CAP bench guests in park: ", park.guests.in_park)
	var rig: CameraRig = view.camera()
	for zoom: float in [24.0, 12.0]:
		rig.set_zoom(zoom)
		for kind: StringName in [&"", &"happiness", &"litter", &"queues", &"scenery", &"land", &"lit", &"heights"]:
			view.set_overlay(&"" if kind == &"heights" else kind)
			view.set_heights_view(kind == &"heights")
			await _frames(20, true)
			var worst: float = 0.0
			var sum: float = 0.0
			var over: int = 0
			var sim_worst: float = 0.0
			var overlay_worst: float = 0.0
			var frames: int = 240
			var passes: int = view.overlays.passes_done
			for f: int in frames:
				var t0: int = Time.get_ticks_usec()
				park.tick()
				sim_worst = maxf(sim_worst, (Time.get_ticks_usec() - t0) / 1000.0)
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
				overlay_worst = maxf(overlay_worst, view.overlays.last_update_us / 1000.0)
				await process_frame
				var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
				sum += ms
				worst = maxf(worst, ms)
				if ms > 33.0:
					over += 1
			print("CAP bench zoom=%d overlay=%s mean_ms=%.1f worst_ms=%.1f over33=%d sim_worst_ms=%.1f overlay_worst_ms=%.1f passes=%d shown=%s" % [int(zoom), String(kind) if kind != &"" else "none", sum / frames, worst, over, sim_worst, overlay_worst, view.overlays.passes_done - passes, str(view.overlays.shown_counts())])
