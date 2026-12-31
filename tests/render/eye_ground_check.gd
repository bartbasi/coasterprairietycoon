# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the ground from the ride camera's eye: perspective, a couple
## of meters up, with the ride camera's own haze, sky and shadow settings.
## Checks that the stone mask, the lava and the gardens' long grass hold up
## close to the ground, by day and at night. Needs a window. From the repo
## root:
##     bash scripts/gpu.sh 600 --path . --resolution 1600x1000 -s res://tests/render/eye_ground_check.gd -- out=<folder>
## Shots: the lava flows of s16, the quarry floor of s07, the foot of a mesa
## in s11, and a grown 128 sandbox (gardens on, long grass everywhere).

const RideCamera = preload("res://src/render/ride_camera.gd")

var args: Dictionary = {}
var out_dir: String = "res://docs/art/park_look/eye/"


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
	for name: String in ["lava", "quarry", "mesa", "gardens"]:
		var park: Park = Park.new(lib, 5)
		match name:
			"lava":
				park.scenario.start(park, lib.scenarios.get("s16_cinderpeak_caldera"))
			"quarry":
				park.scenario.start(park, lib.scenarios.get("s07_copperbluff_quarry"))
			"mesa":
				park.scenario.start(park, lib.scenarios.get("s11_redrock_canyon"))
			_:
				park.scenario.start(park, ScenarioDef.make_sandbox({"size": 128, "terrain": "flat", "seed": 3}))
				for y: int in park.world.height:
					for d: int in Grounds.MAX_GROW:
						park.grounds.grow_row(park, y)
		park.weather.climate = ""
		var view: ParkView = ParkView.new()
		root.add_child(view)
		view.show_park(park)
		ModelStyle.set_motion(0.0)
		view.terrain.finish_pending()
		view.scenery.finish_pending()
		var aim: Array[Vector3] = _aim(name, park.world, view)
		var rc: RideCamera = RideCamera.new()
		view.add_child(rc)
		rc.set_ground(park.world, view.terrain)
		rc.call("_enter_world", view.lighting)
		rc.camera.fov = RideCamera.vertical_fov(RideCamera.HFOV_DEG, 1.6)
		rc.camera.look_at_from_position(aim[0], aim[1], Vector3.UP)
		rc.camera.make_current()
		for when: String in ["day", "night"]:
			var at: int = DayNight.NIGHT_START + 1500 if when == "night" else 2000
			park.clock.tick += posmod(at - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
			for f: int in 70:
				park.tick()
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
				await process_frame
			await RenderingServer.frame_post_draw
			var path: String = out_dir + "eye_%s_%s.png" % [name, when]
			root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
			print("EYE saved ", path)
		rc.call("_leave_world")
		view.queue_free()
		await process_frame
	quit(0)


## [eye, target] for a shot.
func _aim(name: String, w: World, view: ParkView) -> Array[Vector3]:
	match name:
		"lava":
			# The southmost lava tile, seen from above and a few tiles
			# further south, as from a lift hill, so the flow's top shows.
			var img: Image = view.terrain._water_img
			var sum: Vector2 = Vector2.ZERO
			var n: int = 0
			var south: Vector2i = Vector2i(-1, -1)
			for y: int in w.height:
				for x: int in w.width:
					if img.get_pixel(x, y).b > 0.5 and x > w.width / 2:
						sum += Vector2(x, y)
						n += 1
						if y > south.y:
							south = Vector2i(x, y)
			var mid: Vector2 = sum / maxf(float(n), 1.0)
			return [_pt(w, Vector2(south) + Vector2(0.5, 4.0), 10.0), _pt(w, mid, 0.0)]
		"quarry":
			var low: Vector2i = _extreme(w, false)
			return [_pt(w, Vector2(low) + Vector2(-3.0, 0.5), 1.8), _pt(w, Vector2(low) + Vector2(10.0, 0.5), 5.0)]
		"mesa":
			var top: Vector2i = _extreme(w, true)
			var foot: Vector2i = top
			while foot.y < w.height - 2 and w.tile_top(foot) > w.tile_low(Vector2i(0, w.height - 2)) + 1:
				foot.y += 1
			return [_pt(w, Vector2(foot) + Vector2(0.5, 7.0), 2.0), _pt(w, Vector2(foot) + Vector2(0.5, 0.0), 4.0)]
		_:
			var c: Vector2 = Vector2(w.width, w.height) * 0.5
			return [_pt(w, c, 1.7), _pt(w, c + Vector2(8.0, 2.0), 0.0)]


func _pt(w: World, t: Vector2, up: float) -> Vector3:
	var x: float = t.x * World.TILE
	var z: float = t.y * World.TILE
	return Vector3(x, w.ground_at(x, z) + up, z)


## The highest or lowest tile (its top or low corner), first found.
func _extreme(w: World, high: bool) -> Vector2i:
	var best: Vector2i = Vector2i(w.width / 2, w.height / 2)
	var v: int = w.tile_top(best) if high else w.tile_low(best)
	for y: int in range(2, w.height - 2):
		for x: int in range(2, w.width - 2):
			var t: Vector2i = Vector2i(x, y)
			var h: int = w.tile_top(t) if high else w.tile_low(t)
			if (high and h > v) or (not high and h < v):
				v = h
				best = t
	return best
