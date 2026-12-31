# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Measures what the player feels when a ride is picked and placed for the
## first time in a session, and when a park with many new rides opens.
## 1. Picking: for each of a few new flat rides nobody built yet, the ghost
##    follows a finger for 90 frames; prints the slowest frame and the frame
##    the real model shows. Then the ride is placed; prints the slowest of
##    the next 60 frames.
## 2. Opening: a park of 20 new rides, opened cold (nothing built in this
##    session's store), with the most expensive steps (OpenProfile).
## Needs a window; for times, run it alone:
##     GPU_ALONE=1 bash scripts/gpu.sh 400 --path . --resolution 1280x800 -s res://tests/render/pick_bench.gd
## After "--": picks=6 (rides picked), open=20 (rides in the park opened),
## warm=1 (load every ride pack before picking).

const RideViewScript = preload("res://src/render/ride_view.gd")
const ModelCacheScript = preload("res://src/render/model_cache.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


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


func _park(lib: DefLibrary) -> Park:
	var park: Park = Park.new(lib, 7)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 128, "terrain": "flat", "seed": 3}))
	park.finance.cash = 1000000000
	park.weather.climate = ""
	park.events.drain()
	return park


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var ids: PackedStringArray = _candidates(lib)
	# The first picks come from the end of the list, so their packs are not
	# loaded yet when picking starts (a pack loads on first use).
	ids.reverse()
	var picks: int = int(args.get("picks", "6"))
	# warm=1 loads every ride pack first, to tell the pack load from the build.
	if args.has("warm"):
		for key: StringName in Lazy.PATHS:
			if str(key).begins_with("pack_"):
				Lazy.pack(key)
	var park: Park = _park(lib)
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.terrain.finish_pending()
	view.scenery.finish_pending()
	view.camera().set_zoom(24.0)
	view.camera().focus_on(Vector3(40, 0, 40), true)
	for f: int in 30:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame
	print("PICK ride | slowest frame while picking ms | frames until the model shows | slowest frame after placing ms")
	var x: int = 6
	for i: int in mini(picks, ids.size()):
		var id: String = ids[i]
		var def: RideDef = lib.ride(id)
		var worst: float = 0.0
		var split: String = ""
		var slow: String = ""
		var shown_at: int = -1
		for f: int in 240:
			var t0: int = Time.get_ticks_usec()
			var at: Vector3 = Vector3((x + def.footprint.x * 0.5) * World.TILE + f * 0.02, 0.0, 50.0)
			view.show_ghost_model(def.model, def.model_params, Transform3D(Basis.IDENTITY, at), true)
			var t1: int = Time.get_ticks_usec()
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			var t2: int = Time.get_ticks_usec()
			await process_frame
			var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
			if ms > 40.0:
				var building: bool = view.ghosts.models.is_building(def.model, def.model_params)
				var flat: int = (view.ghosts.get("_flat_jobs") as Dictionary).size()
				slow += "%d:%.0f%s%s " % [f, ms, "b" if building else "", "f" if flat > 0 else ""]
			if ms > worst:
				worst = ms
				split = "frame %d: ghost %.1f, view %.1f, engine %.1f" % [f, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (Time.get_ticks_usec() - t2) / 1000.0]
			if shown_at < 0 and view.ghosts.call("model_ready", def.model, def.model_params):
				shown_at = f
			if shown_at >= 0 and f > shown_at + 20:
				break
		view.ghosts.clear()
		var place_worst: float = 0.0
		var place_split: String = ""
		var placed: bool = park.execute(RideArea.ride_place(id, x, 20, 0)).ok
		OpenProfile.on = true
		for f: int in 60:
			OpenProfile.clear()
			var t0: int = Time.get_ticks_usec()
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			var t1: int = Time.get_ticks_usec()
			var steps: Dictionary = OpenProfile.ms.duplicate()
			await process_frame
			var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
			if ms > place_worst:
				place_worst = ms
				place_split = "frame %d: view %.1f (" % [f, (t1 - t0) / 1000.0]
				for k: String in steps:
					if float(steps[k]) >= 1.0:
						place_split += "%s %.1f; " % [k.trim_prefix("frame: "), steps[k]]
				place_split += "), engine %.1f" % ((Time.get_ticks_usec() - t1) / 1000.0)
		OpenProfile.on = false
		print("PICK %s | %.1f | %d | %.1f%s | slowest %s" % [id, worst, shown_at, place_worst, "" if placed else " (not placed)", split])
		print("PICK   frames over 40 ms (frame:ms, b model building, f ghost mesh building): ", slow)
		print("PICK   slowest frame after placing: ", place_split)
		x += def.footprint.x + 2
	view.queue_free()
	await process_frame
	# Opening a park of new rides, cold.
	var count: int = int(args.get("open", "20"))
	var park2: Park = _park(lib)
	var px: int = 4
	var py: int = 6
	var row_h: int = 0
	for i: int in mini(count, ids.size()):
		var fp: Vector2i = lib.ride(ids[ids.size() - 1 - i]).footprint
		if px + fp.x > 120:
			px = 4
			py += row_h + 2
			row_h = 0
		park2.execute(RideArea.ride_place(ids[ids.size() - 1 - i], px, py, 0))
		px += fp.x + 1
		row_h = maxi(row_h, fp.y)
	park2.events.drain()
	ModelCacheScript.clear_shared()
	RideViewScript.clear_merged()
	var view2: ParkView = ParkView.new()
	root.add_child(view2)
	OpenProfile.on = true
	OpenProfile.clear()
	var t_open: int = Time.get_ticks_usec()
	view2.show_park(park2)
	var t_shown: int = Time.get_ticks_usec()
	view2.terrain.finish_pending()
	var t_terrain: int = Time.get_ticks_usec()
	view2.scenery.finish_pending()
	var t_scenery: int = Time.get_ticks_usec()
	var open_ms: float = (t_scenery - t_open) / 1000.0
	OpenProfile.on = false
	print("PICK open: show_park ms %.0f, terrain finish ms %.0f, scenery finish ms %.0f" % [(t_shown - t_open) / 1000.0, (t_terrain - t_shown) / 1000.0, (t_scenery - t_terrain) / 1000.0])
	var worst2: float = 0.0
	var settle: int = 0
	for f: int in 600:
		var t0: int = Time.get_ticks_usec()
		view2.update_view(0.0, park2.events.drain(), 1.0 / 60.0)
		await process_frame
		worst2 = maxf(worst2, (Time.get_ticks_usec() - t0) / 1000.0)
		settle = f
		if int(view2.rides.call("merges_pending")) == 0 and f > 30:
			break
	print("PICK open park of %d rides ms %.0f, then slowest frame ms %.1f over %d frames until merges are done" % [park2.rides.ids.size(), open_ms, worst2, settle])
	var steps: Array = []
	for k: String in OpenProfile.ms:
		steps.append([k, OpenProfile.ms[k]])
	steps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	for s: Array in steps.slice(0, 14):
		print("PICK   step %s ms %.0f" % [s[0], s[1]])
	view2.queue_free()
	await process_frame
	# The pack loader thread started by the open park ends before the engine does.
	Lazy.finish()
	quit(0)
