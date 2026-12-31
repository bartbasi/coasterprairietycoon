# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of the two boat hire rides on a lake in a real park, through
## the real ParkView. Needs a window. From the repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 1400x900 -s res://tests/sim/rides/boat_capture.gd -- out=<folder>

var view: ParkView
var park: Park
var out_dir: String = "user://boat_capture/"
var lake: Rect2i = Rect2i(36, 26, 10, 8)
var ticks: int = 2400
var prefix: String = "boats_"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.trim_prefix("out=").trim_suffix("/") + "/"
		if a.begins_with("ticks="):
			ticks = int(a.trim_prefix("ticks="))
			prefix = "boats_t%d_" % ticks
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	_build()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


func _build() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 7)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	# The slice list does not have boats yet; let this picture build them.
	park.scenario.def.available.append_array(PackedStringArray(["rowing_boats", "swan_boats"]))
	var w: World = park.world
	var level: int = w.corner(lake.position.x, lake.position.y)
	for y: int in range(lake.position.y + 1, lake.end.y):
		for x: int in range(lake.position.x + 1, lake.end.x):
			w.set_corner(x, y, level - 2)
	for y: int in range(lake.position.y, lake.end.y):
		for x: int in range(lake.position.x, lake.end.x):
			w.set_water(Vector2i(x, y), level)
	park.finance.add(park, "L01", 5000000)
	var ids: Array[int] = []
	for spec: Array in [["rowing_boats", lake.position.x + 1], ["swan_boats", lake.position.x + 6]]:
		var res: CommandResult = park.execute(RideArea.ride_place(str(spec[0]), int(spec[1]), lake.end.y, 0))
		print("BOATS place %s: %s %s" % [spec[0], res.ok, res.error])
		if res.ok:
			ids.append(int(res.data["id"]))
	for t: Vector2i in [Vector2i(lake.position.x - 2, lake.position.y + 2), Vector2i(lake.end.x + 1, lake.position.y + 3), Vector2i(lake.position.x + 4, lake.end.y + 2)]:
		park.execute(WorldArea.scenery_place("tree_maple", t.x, t.y, 0))
	# Riders: plain guests waiting in each line.
	var next: int = 0
	for id: int in ids:
		var r: Ride = park.rides.ride(id)
		r.state = Ride.State.OPEN
		r.opened_tick = park.clock.tick
		r.boats.load_since = park.clock.tick
		for i: int in 16:
			var g: Guest = Guest.new()
			g.id = park.guests.next_id
			park.guests.next_id += 1
			g.cash = 100000
			g.look = (next * 37) % 512
			next += 1
			g.state = Guest.State.QUEUING
			g.goal_id = id
			g.inside = true
			park.guests.by_id[g.id] = g
			park.guests.ids.append(g.id)
			r.queue.append(g.id)
	for i: int in ticks:
		for id: int in ids:
			var r: Ride = park.rides.ride(id)
			for gid: int in r.queue:
				var g: Guest = park.guests.guest(gid)
				g.state = Guest.State.QUEUING
				g.goal_id = id
		park.tick()
	for id: int in ids:
		var r: Ride = park.rides.ride(id)
		print("BOATS %s out %d riders %d" % [r.def.id, r.boats.boats_out(), r.rider_count()])


func _run() -> void:
	var rig: CameraRig = view.camera()
	var w: World = park.world
	var mid: Vector3 = Vector3((lake.position.x + 5) * 4.0, float(w.water_level(lake.position + Vector2i(2, 2))), (lake.position.y + 5) * 4.0)
	var shots: Array[Dictionary] = [
		{"name": "lake", "focus": mid, "zoom": 48.0, "q": 0},
		{"name": "lake_turned", "focus": mid, "zoom": 48.0, "q": 1},
		{"name": "dock_close", "focus": mid + Vector3(-8, 0, 14), "zoom": 120.0, "q": 0},
		{"name": "swans_close", "focus": mid + Vector3(10, 0, 10), "zoom": 120.0, "q": 2},
	]
	for shot: Dictionary in shots:
		rig.reduce_motion = true
		while rig.quarter != int(shot["q"]):
			rig.rotate_quarter(1)
		rig.set_zoom(float(shot["zoom"]))
		rig.focus_on(shot["focus"], true)
		for f: int in 10:
			park.tick()
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		var path: String = out_dir + prefix + str(shot["name"]) + ".png"
		img.save_png(ProjectSettings.globalize_path(path))
		print("BOATS saved ", path)
	quit(0)
