# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The busy test park (tests/sim/busy_park.gd) by day and at night, from the
## same place at zoom 24, 48 and far out, for checking the night light:
## a check script compares each night shot with its
## day shot. Needs a window. From the repo root:
##     bash scripts/gpu.sh 900 --path . --resolution 1280x800 -s res://tests/render/night_capture.gd -- out=<folder>
## Optional after "--": zooms=24,48,10 (the zooms), dusk=1 (also a shot at
## dusk, while the lamps come on from the gate).

const BusyPark: GDScript = preload("res://tests/sim/busy_park.gd")
const RideViewScript = preload("res://src/render/ride_view.gd")

var args: Dictionary = {}
var out_dir: String = "res://docs/art/beta/night/"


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
	var made: Dictionary = BusyPark.make(7, SimClock.TICKS_PER_DAY * 3)
	var park: Park = made["park"]
	park.weather.climate = ""
	park.events.drain()
	# The middle of the rides and stalls.
	var sum: Vector3 = Vector3.ZERO
	var n: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.track == null and r.def != null:
			sum += RideViewScript.ride_center(r)
			n += 1
	var focus: Vector3 = sum / float(maxi(n, 1))
	print("NIGHT rides ", n, " focus ", focus)
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	ModelStyle.set_motion(0.0)
	view.terrain.finish_pending()
	view.scenery.finish_pending()
	view.camera().reduce_motion = true
	await process_frame
	var zooms: PackedStringArray = str(args.get("zooms", "24,48,10")).split(",")
	var whens: Array[String] = ["day", "night"]
	if args.has("dusk"):
		whens.append("dusk")
	for z: String in zooms:
		for when: String in whens:
			await _shot(park, view, "night_z%s_%s" % [z, when], focus, float(z), when)
	view.queue_free()
	await process_frame
	quit(0)


func _shot(park: Park, view: ParkView, name: String, focus: Vector3, zoom: float, when: String) -> void:
	var rig: CameraRig = view.camera()
	var at: int = 2000
	if when == "night":
		at = DayNight.NIGHT_START + 1500
	elif when == "dusk":
		# The lamp front half way across the park (ParkView._update_lamp_front()).
		at = DayNight.DUSK_START + int(ParkView.LAMP_FRONT_DELAY + ParkView.LAMP_FRONT_TICKS * 0.12)
	park.clock.tick += posmod(at - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	rig.set_zoom(zoom)
	rig.focus_on(focus, true)
	for f: int in 40:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = out_dir + "%s.png" % name
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("NIGHT saved ", path)
