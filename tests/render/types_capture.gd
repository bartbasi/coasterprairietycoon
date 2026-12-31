# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of every coaster type as the game draws it. Builds each type's
## circuit from tests/track/test_track_types.gd on its own flat 128 map,
## starts its test so the train runs, seats riders, and shoots an overview, a
## close up of the train and a close up of the type's element with the train
## on it. Needs a window. From the repo root:
##     bash scripts/gpu.sh 900 --path . --resolution 1280x800 -s res://tests/render/types_capture.gd
## Optional after "--": only=a,b (def ids), shots=station,overview,close,element,zoom.
## zoom shoots through the game's own camera at 8, 12, 16 and 24 dp per tile
## into docs/art/trains/zoom/<id>_z<zoom>_<tag>.png (tag=before, after...);
## levels=0 turns off the simpler track and stations at middle and far zoom.
## PNGs go to docs/art/trains/types/.

const OUT: String = "res://docs/art/trains/types/"
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const MAP: int = 128
const X0: int = 24
const Y0: int = 40
const HOME_SPEED: float = 6.0
const TURN_MEDIUM: Array = ["curve_medium_r", "curve_medium_r"]
const TURN_BANKED: Array = ["bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0"]
const TURN_STEEP: Array = ["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"]

var view: ParkView
var park: Park
var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


## Each type: [def id, piece ids, turn home, turn speed, station x].
func _types() -> Array:
	var mouse: Array = _gentle_lift(4)
	mouse.append_array(["straight:block", "curve_tight_r", "straight", "straight", "curve_tight_r"])
	mouse.append_array(Fx.hill(4, false).slice(6))
	mouse.append_array(Fx.times("straight", 2))
	var hyper: Array = ["slope_0_1_long:lift", "slope_1_2_long:lift", "slope_2_1_long:lift", "slope_1_0_long:lift"]
	hyper.append_array(["slope_0_m1_long", "slope_m1_m2_long", "slope_m2_m1_long", "slope_m1_0_long"])
	hyper.append("slope_0_1_long")
	hyper.append_array(Fx.times("slope_1_1", 10))
	hyper.append_array(["slope_1_0_long", "slope_0_m1_long"])
	hyper.append_array(Fx.times("slope_m1_m1", 10))
	hyper.append_array(["slope_m1_0_long", "straight"])
	var drop: Array = ["slope_0_1_long:lift", "slope_1_2_long:lift"]
	drop.append_array(Fx.times("slope_2_2:lift", 4))
	drop.append_array(["slope_2_1:lift", "slope_1_0:lift", "straight:block"])
	drop.append_array(["slope_0_m1", "slope_m1_m2", "slope_m2_m3", "slope_m3_m2", "slope_m2_m1_long", "slope_m1_0_long", "straight"])
	var launch: Array = Fx.times("straight:launch", 6)
	launch.append_array(Fx.hill(5, false))
	launch.append("straight")
	return [
		["looping_coaster", _join(Fx.hill(7), ["straight", "loop_medium_r", "straight"]), TURN_STEEP, 17.0, X0],
		["junior_coaster", _join(Fx.hill(3), Fx.times("straight", 2)), TURN_BANKED, 11.0, X0],
		["wooden_coaster", _join(_join(Fx.hill(8), Fx.hill(3, false)), Fx.times("straight", 2)), TURN_STEEP, 17.0, X0],
		["mine_train", _join(Fx.hill(5), Fx.times("straight", 2)), TURN_BANKED, 11.0, X0],
		["corkscrew_coaster", _join(Fx.hill(5), ["straight", "corkscrew_r", "straight", "corkscrew_l", "straight"]), TURN_STEEP, 17.0, X0],
		["inverted_coaster", _join(Fx.hill(5), ["straight", "corkscrew_r", "straight", "inline_roll_r", "straight"]), TURN_STEEP, 17.0, X0],
		["suspended_coaster", _join(Fx.hill(4), Fx.times("straight", 2)), TURN_MEDIUM, 9.0, X0],
		["flying_coaster", _join(Fx.hill(5), ["straight", "inline_roll_r", "straight"]), TURN_STEEP, 17.0, X0],
		["standup_coaster", _join(Fx.hill(7), ["straight", "loop_medium_r", "straight"]), TURN_STEEP, 17.0, X0],
		["hyper_coaster", hyper, TURN_STEEP, 17.0, 10],
		["launched_coaster", launch, TURN_STEEP, 17.0, X0],
		["vertical_drop_coaster", drop, TURN_STEEP, 17.0, 10],
		["wild_mouse", mouse, [], HOME_SPEED, X0],
		["spinning_coaster", mouse, [], HOME_SPEED, X0],
		["bobsled_coaster", _join(Fx.hill(5), Fx.times("straight", 2)), TURN_STEEP, 17.0, X0],
		["outrider_coaster", _join(Fx.hill(5), ["straight", "inline_roll_r", "straight"]), TURN_STEEP, 17.0, X0],
		["hybrid_coaster", _join(Fx.hill(8), ["straight", "inline_roll_r", "straight"]), TURN_STEEP, 17.0, X0],
		["water_coaster", _join(Fx.hill(5), Fx.times("straight", 2)), TURN_BANKED, 11.0, X0],
	]


func _join(a: Array, b: Array) -> Array:
	var out: Array = a.duplicate()
	out.append_array(b)
	return out


func _gentle_lift(n: int) -> Array:
	var out: Array = ["slope_0_1:lift"]
	out.append_array(Fx.times("slope_1_1:lift", n))
	out.append("slope_1_0:lift")
	return out


## The circuit the way test_track_types.gd builds it. Returns the ride or null.
func _circuit(p: Park, t: Array) -> Ride:
	var def_id: String = t[0]
	var x0: int = t[4]
	var r: Ride = Fx.layout(p, x0, Y0, 0, t[1], false, true, def_id)
	if r == null:
		return null
	if not _brake(p, r, float(t[3])) or Fx.layout_more(p, r, t[2]) == null:
		return null
	for i: int in MAP:
		var end: Vector2i = r.track.end_state(true)["tile"]
		if end.x <= x0 + 6:
			break
		if not p.execute(TrackArea.track_build(r.id, true, "straight")).ok:
			return null
	if not _brake(p, r, HOME_SPEED):
		return null
	var route: Dictionary = TrackBuilder.close_circuit(p, r.id)
	if route.is_empty() or not p.execute(route).ok:
		return null
	return r


func _brake(p: Park, r: Ride, speed: float) -> bool:
	var v: float = r.track.end_speed()
	if v <= speed:
		return true
	for i: int in ceili((v * v - speed * speed) / 40.0):
		if not p.execute(TrackArea.track_build(r.id, true, "straight", "brake", roundi(speed * 10.0))).ok:
			return false
	return true


## Guests to sit in the seats. They are riding, so the crowd hides them.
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


## The segment the element shot looks at: the first inversion or big drop.
func _element(track: TrackRide) -> int:
	for key: String in ["corkscrew", "roll", "loop", "m2_m3", "m3", "tight", "m1_m2", "0_m1"]:
		for i: int in track.segments.size():
			var seg: TrackSegment = track.segments[i]
			if seg.piece.contains(key) or (key == "launch" and seg.flags & TrackSegment.FLAG_LAUNCH != 0):
				return i
	return 0


func _center(track: TrackRide) -> Vector3:
	var lo: Vector3 = Vector3.INF
	var hi: Vector3 = -Vector3.INF
	for seg: TrackSegment in track.segments:
		for k: int in 3:
			var o: Vector3 = seg.frame_at(seg.length * float(k) * 0.5).origin
			lo = lo.min(o)
			hi = hi.max(o)
	return (lo + hi) * 0.5


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("CAP saved ", name)


func _frames(n: int, tick: bool = true) -> void:
	for f: int in n:
		if tick:
			park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame


func _run() -> void:
	var only: PackedStringArray = str(args.get("only", "")).split(",", false)
	var shots: PackedStringArray = str(args.get("shots", "station,overview,close,element")).split(",", false)
	for t: Array in _types():
		var def_id: String = t[0]
		if not only.is_empty() and not only.has(def_id):
			continue
		park = Fx.park(MAP)
		var r: Ride = _circuit(park, t)
		if r == null:
			print("CAP %s did not build" % def_id)
			continue
		var res: CommandResult = park.execute(RideArea.ride_test(r.id, false))
		print("CAP %s built %d pieces, test %s %s" % [def_id, r.track.segments.size(), str(res.ok), res.error])
		_riders(r)
		if view != null:
			view.queue_free()
			await process_frame
		view = ParkView.new()
		root.add_child(view)
		view.show_park(park)
		var rig: CameraRig = view.camera()
		rig.reduce_motion = true
		var game_cam: Camera3D = root.get_viewport().get_camera_3d()
		var b: Basis = game_cam.global_transform.basis
		var cam: Camera3D = Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.far = 600.0
		root.add_child(cam)
		if shots.has("station"):
			var st: TrackSegment = r.track.segments[0]
			cam.size = 16.0
			var sc: Vector3 = st.frame_at(st.length * 0.5).origin
			cam.global_transform = Transform3D(b, sc + b.z * 300.0)
			cam.make_current()
			await _frames(3)
			await _shoot("%s_station" % def_id)
		if shots.has("overview"):
			for f: int in 120:
				park.tick()
			cam.size = float(args.get("over", "120"))
			var c: Vector3 = _center(r.track)
			cam.global_transform = Transform3D(b, c + b.z * 300.0)
			cam.make_current()
			await _frames(4)
			await _shoot("%s_overview" % def_id)
		if shots.has("close"):
			for f: int in int(args.get("skip", "80")):
				park.tick()
			cam.size = float(args.get("size", "14"))
			await _frames(1)
			var at: Vector3 = r.track.car_transform(0, mini(1, r.track.cars - 1), 0.5).origin
			cam.global_transform = Transform3D(b, at + b.z * 300.0)
			cam.make_current()
			await _frames(1, false)
			await _shoot("%s_close" % def_id)
		if shots.has("element"):
			var e: int = _element(r.track)
			var target: float = r.track.segment_start(e) + r.track.segments[e].length * 0.5
			var half: float = r.track.train_length() * 0.5
			for f: int in 4000:
				var tr: TrackTrain = r.track.trains[0]
				var mid: float = tr.front - half
				if absf(mid - target) < 3.0 or r.state != Ride.State.TESTING and r.state != Ride.State.OPEN:
					break
				park.tick()
			var seg: TrackSegment = r.track.segments[e]
			var c: Vector3 = seg.frame_at(seg.length * 0.5).origin
			cam.size = float(args.get("esize", "22"))
			for q: int in 2:
				var bq: Basis = Basis(Vector3.UP, PI * 0.5 * float(q)) * b
				cam.global_transform = Transform3D(bq, c + bq.z * 300.0)
				cam.make_current()
				await _frames(1, false)
				await _shoot("%s_element_q%d" % [def_id, q])
		if shots.has("zoom"):
			var zdir: String = "res://docs/art/trains/zoom/"
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(zdir))
			rig.px_per_dp = float(args.get("dp", "1"))
			rig.camera().make_current()
			# Midday, so the light is the same in every shot.
			park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 3000
			view.set_night(0.0, 0)
			view.tracks.zoom_levels = args.get("levels", "1") != "0"
			for z: float in [8.0, 12.0, 16.0, 24.0]:
				rig.set_zoom(z)
				rig.focus_on(_center(r.track), true)
				await _frames(4)
				await RenderingServer.frame_post_draw
				var img: Image = root.get_viewport().get_texture().get_image()
				var zname: String = "%s_z%d_%s" % [def_id, int(z), str(args.get("tag", "now"))]
				img.save_png(ProjectSettings.globalize_path(zdir + zname + ".png"))
				print("CAP saved ", zname)
		cam.queue_free()
	quit(0)
