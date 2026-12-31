# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of real scenario maps through the real ParkView: the whole map,
## and a closer look at its steepest place, to check land and cliff colors.
## Needs a window (not --headless). From the repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 1600x1000 -s res://tests/render/map_capture.gd -- maps=s11_redrock_canyon,s07_copperbluff_quarry
## Optional after "--": maps=a,b (scenario ids), out=<folder> (default
## docs/art/beta/maps/), snow (show snow), time (print how long the view
## takes to show each park), at=x,y (tile to look at closely instead of the
## steepest place; at=path looks at a path), zoom=<n> (for that shot), months=0,3,6,9 (also shoot the map at these months, 0 is
## January, to see the seasons), mid (add a shot at the starting zoom),
## edge (only the land past the map edge: whole map, starting zoom at the
## wettest edge, both by day and by night, and a level view at ride camera
## height looking out to the horizon), settled (finish all work left over
## from loading before the shots and stop the wind, so two runs can be
## compared pixel by pixel with tests/render/image_diff.gd), nothreads (load
## everything on the main thread, as before the worker threads), dig=flat or
## dig=slope (dig a pond the way a player does, 5 by 4 tiles lowered 2 m and
## filled to the old ground's lowest corner, on owned flat land or on a gentle
## slope, and look at it closely), turn=N (turn the view N quarter turns
## first), night (take the shots at night instead of the middle of the day).

const OUT: String = "res://docs/art/beta/maps/"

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
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var ids: PackedStringArray = str(args.get("maps", "s11_redrock_canyon")).split(",")
	# nothreads: load on the main thread only, to compare with the threads.
	ParkView.load_on_threads = not args.has("nothreads")
	for id: String in ids:
		var park: Park = Park.new(lib, 5)
		park.scenario.start(park, lib.scenarios.get(id))
		var dug: Vector2i = Vector2i(-1, -1)
		if args.has("dig"):
			dug = _dig(park.world, str(args["dig"]) == "slope")
			print("MAP dug a pond at ", dug)
		var view: ParkView = ParkView.new()
		root.add_child(view)
		var t0: int = Time.get_ticks_usec()
		view.show_park(park)
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		if args.has("settled"):
			ModelStyle.set_motion(0.0)
			view.terrain.finish_pending()
			view.scenery.finish_pending()
		if args.has("time"):
			print("MAP %s show_park_ms=%.0f rocks=%s ground=%s" % [id, ms, view.terrain.rock_set_name(), view.terrain.ground_set_name()])
		if args.has("snow"):
			park.weather.climate = "temperate"
			park.weather.kind = Weather.Kind.HEAVY_RAIN
			park.weather.temperature = -4
		else:
			park.weather.climate = ""
		var w: World = park.world
		var rig: CameraRig = view.camera()
		rig.reduce_motion = true
		if args.has("turn"):
			rig.rotate_quarter(int(args["turn"]))
		if args.has("edge"):
			await _edge_shots(view, park, id)
			view.queue_free()
			await process_frame
			continue
		var mid: Vector3 = Vector3(w.width * 2.0, 0.0, w.height * 2.0)
		var steep: Vector3 = _steepest(w)
		if str(args.get("at", "")) == "path" and not w.paths.ids.is_empty():
			var t: Vector2i = w.paths.node(w.paths.ids[w.paths.ids.size() / 2]).tile
			steep = Vector3((t.x + 0.5) * World.TILE, 0.0, (t.y + 0.5) * World.TILE)
		elif dug.x >= 0:
			steep = Vector3((dug.x + 2.5) * World.TILE, 0.0, (dug.y + 2.0) * World.TILE)
		elif args.has("at"):
			var xy: PackedStringArray = str(args["at"]).split(",")
			steep = Vector3(float(xy[0]) * World.TILE, 0.0, float(xy[1]) * World.TILE)
		var shots: Array[Array] = [["all", mid, 8.0, -1], ["steep", steep, float(args.get("zoom", "34")), -1]]
		if args.has("mid"):
			shots.append(["mid", mid, 24.0, -1])
		if args.has("months"):
			for m: String in str(args["months"]).split(","):
				shots.append(["m%02d" % int(m), mid, 24.0, int(m)])
		for shot: Array in shots:
			if int(shot[3]) >= 0:
				var ahead: int = posmod(int(shot[3]) - park.clock.start_month, 12)
				park.clock.tick = ahead * SimClock.TICKS_PER_MONTH + SimClock.TICKS_PER_MONTH / 2
			# Map shots are taken in the middle of the day, or deep in the night.
			var when: int = DayNight.NIGHT_START + 1500 if args.has("night") else 2000
			park.clock.tick += posmod(when - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
			var focus: Vector3 = shot[1]
			focus.y = w.ground_at(focus.x, focus.z)
			rig.set_zoom(float(shot[2]))
			rig.focus_on(focus, true)
			for f: int in 70:
				park.tick()
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			var path: String = out_dir + "map_%s_%s%s%s.png" % [id, str(shot[0]), "_snow" if args.has("snow") else "", "_night" if args.has("night") else ""]
			img.save_png(ProjectSettings.globalize_path(path))
			print("MAP saved ", path)
		view.queue_free()
		await process_frame
	quit(0)


## Digs a pond as a player would: lowers the corners of a 5 by 4 tile patch
## by 2 m and fills it to the old lowest corner. On flat owned land, or on a
## gentle slope (2 to 4 m across the patch). Returns the patch's corner.
func _dig(w: World, slope: bool) -> Vector2i:
	for y: int in range(4, w.height - 9, 3):
		for x: int in range(4, w.width - 10, 3):
			var lo: int = 1000
			var hi: int = -1000
			var dry: bool = true
			for cy: int in range(y - 1, y + 6):
				for cx: int in range(x - 1, x + 7):
					lo = mini(lo, w.corner(cx, cy))
					hi = maxi(hi, w.corner(cx, cy))
					if w.in_map(Vector2i(cx, cy)) and (w.water[cy * w.width + cx] > 0 or w.paint[cy * w.width + cx] != 0):
						dry = false
			var fits: bool = (hi - lo >= 2 and hi - lo <= 4) if slope else (hi == lo and w.owned[y * w.width + x] == 1)
			if not dry or not fits:
				continue
			for cy: int in range(y, y + 5):
				for cx: int in range(x, x + 6):
					w.set_corner(cx, cy, w.corner(cx, cy) - 2)
			for ty: int in range(y, y + 4):
				for tx: int in range(x, x + 5):
					var t: Vector2i = Vector2i(tx, ty)
					if w.tile_low(t) < lo:
						w.set_water(t, lo)
			return Vector2i(x, y)
	return Vector2i(-1, -1)


## The middle of the 5 by 5 tile patch with the most height change.
func _steepest(w: World) -> Vector3:
	var best: int = -1
	var at: Vector2i = Vector2i(w.width / 2, w.height / 2)
	for y: int in range(2, w.height - 2, 2):
		for x: int in range(2, w.width - 2, 2):
			var lo: int = 1000
			var hi: int = -1000
			for dy: int in range(-2, 3):
				for dx: int in range(-2, 3):
					var h: int = w.corner(x + dx, y + dy)
					lo = mini(lo, h)
					hi = maxi(hi, h)
			if hi - lo > best:
				best = hi - lo
				at = Vector2i(x, y)
	return Vector3(at.x * World.TILE, 0.0, at.y * World.TILE)


## The land past the map edge, by day and night, and out to the horizon.
func _edge_shots(view: ParkView, park: Park, id: String) -> void:
	var w: World = park.world
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	var size: Vector2 = Vector2(w.width, w.height) * World.TILE
	# The side with the most water at the edge (north, east, south, west).
	var best: int = 0
	var most: int = -1
	for side: int in 4:
		var n: int = w.width if side % 2 == 0 else w.height
		var count: int = 0
		for i: int in n:
			var t: Vector2i = [Vector2i(i, 0), Vector2i(w.width - 1, i), Vector2i(i, w.height - 1), Vector2i(0, i)][side]
			if w.is_water(t):
				count += 1
		if count > most:
			most = count
			best = side
	var out_dir: Vector3 = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)][best]
	var edge_mid: Vector3 = [Vector3(size.x * 0.5, 0, 0), Vector3(size.x, 0, size.y * 0.5), Vector3(size.x * 0.5, 0, size.y), Vector3(0, 0, size.y * 0.5)][best]
	var mid: Vector3 = Vector3(size.x * 0.5, 0.0, size.y * 0.5)
	mid.y = w.ground_at(mid.x, mid.z)
	var near: Vector3 = edge_mid - out_dir * 12.0
	near.y = w.ground_at(near.x, near.z)
	print("MAP %s wettest side %d (%d water tiles)" % [id, best, most])
	park.clock.tick += posmod(2000 - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	for night: bool in [false, true]:
		view.set_night(1.0 if night else 0.0, 0)
		var tag: String = "_night" if night else ""
		for shot: Array in [["edge_all", mid, 8.0], ["edge_start", near, 24.0]]:
			rig.set_zoom(float(shot[2]))
			rig.focus_on(shot[1], true)
			await _settle(view, park)
			_save("map_%s_%s%s.png" % [id, str(shot[0]), tag])
	# Level view out to the horizon from ride camera height.
	view.set_night(0.0, 0)
	var eye: Vector3 = edge_mid - out_dir * 40.0
	eye.y = w.ground_at(eye.x, eye.z) + 14.0
	var cam: Camera3D = Camera3D.new()
	cam.fov = 60.0
	cam.far = 1100.0
	root.add_child(cam)
	cam.look_at_from_position(eye, eye + out_dir * 100.0 + Vector3(0, -12.0, 0) + out_dir.cross(Vector3.UP) * 40.0, Vector3.UP)
	cam.make_current()
	ModelStyle.set_view_haze(160.0, 950.0)
	await _settle(view, park)
	_save("map_%s_edge_horizon.png" % id)
	ModelStyle.set_view_haze(0.0, 0.0)
	cam.queue_free()


func _settle(view: ParkView, park: Park) -> void:
	for f: int in 70:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw


func _save(file_name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir + file_name))
	print("MAP saved ", out_dir + file_name)
