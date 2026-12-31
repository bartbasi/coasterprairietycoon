# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of the special moments the view draws: guests with umbrellas
## in the rain, a VIP, sick guests, bought hats and balloons; a crashed
## coaster with smoke and cones; and the win celebration. Needs a window:
##     bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/render/moments_capture.gd
## Optional after "--": dp=2.33 (phone pixels per dp), only=guests,crash,win.
## PNGs go to docs/art/moments/.

const OUT: String = "res://docs/art/moments/"
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var view: ParkView
var args: Dictionary = {}
var coaster: Ride


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	park = Fx.park(64)
	var ids: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
	ids.append_array(Fx.times("straight", 4))
	ids.append_array(["slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"])
	coaster = Fx.layout(park, 10, 20, 0, ids, true, true, "looping_coaster")
	var path: Array = []
	for x: int in range(8, 40):
		path.append([x, 34, 0, -1])
	park.execute(WorldArea.path_place(path, PathNode.KIND_PATH, "paved"))
	park.execute(RideArea.stall_place("balloon_shop", 20, 33, 2))
	if coaster != null:
		park.execute(RideArea.ride_test(coaster.id, false))
	for i: int in 200:
		park.tick()
	park.events.drain()
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 3000
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.set_night(0.0, 0)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.px_per_dp = float(args.get("dp", "1"))
	rig.camera().make_current()
	var only: PackedStringArray = str(args.get("only", "guests,crash,win")).split(",", false)
	if only.has("guests"):
		await _guests_shots(rig)
	if only.has("crash") and coaster != null:
		await _crash_shots(rig)
	if only.has("win"):
		await _win_shots(rig)
	quit(0)


func _guests_shots(rig: CameraRig) -> void:
	park.weather.kind = Weather.Kind.LIGHT_RAIN
	var row: Array[Dictionary] = [
		{"vip": 1}, {"umbrella": true}, {"sick": true}, {"hat": true}, {"balloon": true},
		{"umbrella": true, "hat": true}, {}, {"sick": true, "umbrella": true}, {"vip": 1, "umbrella": true}, {"balloon": true, "hat": true},
	]
	var tick: int = park.clock.tick
	for i: int in row.size():
		var spec: Dictionary = row[i]
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.WALKING
		g.look = i * 3 + 1
		g.vip = int(spec.get("vip", 0))
		if spec.has("sick"):
			g.nausea = 800000
		if spec.has("hat"):
			g.items.append("hat_shop")
		if spec.has("balloon"):
			g.items.append("balloon_shop")
		if spec.has("umbrella"):
			g.items.append("umbrella")
		var x: float = 16.0 * World.TILE + float(i) * 1.1
		g.seg_a = Vector3(x, 0.0, 34.0 * World.TILE + 1.0 + float(i % 2) * 1.6)
		g.seg_b = g.seg_a + Vector3(0.0, 0.0, 0.01)
		g.seg_t0 = tick
		g.seg_t1 = tick + 2000
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
	var mid: Vector3 = Vector3(16.0 * World.TILE + 5.5, 0.8, 34.0 * World.TILE + 1.8)
	for z: float in [24.0]:
		rig.set_zoom(z)
		rig.focus_on(mid, true)
		await _frames(30)
		await _shoot("guests_z%d" % int(z))
	# A close camera at the park camera's angle.
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 600.0
	cam.size = 9.0
	root.add_child(cam)
	var b: Basis = rig.camera().global_transform.basis
	cam.global_transform = Transform3D(b, mid + b.z * 200.0)
	cam.make_current()
	await _frames(4)
	await _shoot("guests_close_rain")
	park.weather.kind = Weather.Kind.SUNNY
	await _frames(30)
	await _shoot("guests_close_sun")
	rig.camera().make_current()
	cam.queue_free()


func _crash_shots(rig: CameraRig) -> void:
	var track: TrackRide = coaster.track
	var k: int = 0
	track.trains[k].frozen = true
	coaster.state = Ride.State.CRASHED
	var at: Vector3 = track.car_transform(k, 0, 0.0).origin
	coaster.crash_tile = Vector2i(int(at.x / World.TILE), int(at.z / World.TILE))
	rig.set_zoom(64.0)
	rig.focus_on(at, true)
	await _frames(40, false)
	await _shoot("crash_z64")
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 600.0
	cam.size = 16.0
	root.add_child(cam)
	var b: Basis = rig.camera().global_transform.basis
	cam.global_transform = Transform3D(b, at + b.z * 200.0)
	cam.make_current()
	await _frames(4, false)
	await _shoot("crash_close")
	rig.camera().make_current()
	cam.queue_free()
	rig.set_zoom(24.0)
	await _frames(4, false)
	await _shoot("crash_z24")
	coaster.state = Ride.State.CLOSED
	track.trains[k].frozen = false
	await _frames(4, false)
	await _shoot("crash_cleared_z64")


func _win_shots(rig: CameraRig) -> void:
	rig.set_zoom(24.0)
	rig.focus_on(Vector3(20.0 * World.TILE, 0.0, 30.0 * World.TILE), true)
	park.world.gate_tile = Vector2i(16, 34)
	await _frames(4, false)
	view.celebrate()
	var marks: Array[float] = [0.5, 1.6, 3.2, 6.0, 7.5]
	var t: float = 0.0
	for m: float in marks:
		while t < m:
			t += 1.0 / 30.0
			park.clock.tick += 1 if int(t * 30.0) % 2 == 0 else 0
			view.update_view(0.5, park.events.drain(), 1.0 / 30.0)
			await process_frame
		await _shoot("win_%03d" % int(m * 10.0))


func _frames(n: int, tick: bool = true) -> void:
	for f: int in n:
		if tick:
			park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("CAP saved ", name)
