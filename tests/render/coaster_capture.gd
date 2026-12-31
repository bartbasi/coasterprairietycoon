# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots and a frame bench of real coasters. The autopilot bot plays the
## slice until its coaster (lift, drop, banked turn, vertical loop, turns,
## brakes, closing joint) is open with riders. Extra coasters copy its pieces
## at other spots. Needs a window (not --headless). From the repo root:
##     timeout 600 godot --path . --resolution 1600x1000 -s res://tests/render/coaster_capture.gd
## Optional after "--": coasters=N (total, default 1), guests=N (extra fake
## guests), shots=a,b, bench=1. PNGs go to docs/art/beta/.

const Autopilot = preload("res://tools/bot/autopilot.gd")
const OUT: String = "res://docs/art/beta/"

var view: ParkView
var park: Park
var bot: Autopilot
var args: Dictionary = {}
var coasters: Array[int] = []
var _fails: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	var lib: DefLibrary = DefLoader.new().load_all()
	# The bot's coaster passes its test at some lift heights and not others
	# while the track physics is tuned, so try a few.
	var lifts: Array[int] = [int(args.get("lift", "20")), 22, 18, 24, 16]
	for lift: int in lifts:
		park = Park.new(lib, 11)
		park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
		bot = Autopilot.new()
		bot.max_steps = 99
		bot.lift_height = lift
		var guard: int = 0
		while bot.coaster_state != "open" and bot.coaster_state != "failed" and guard < 60:
			bot.run(park, SimClock.TICKS_PER_DAY)
			guard += 1
		print("CAP lift %d: coaster state %s after %d days, id %d" % [lift, bot.coaster_state, guard, bot.coaster_id])
		if bot.coaster_state == "open":
			break
		for n: String in bot.notes.slice(maxi(0, bot.notes.size() - 2)):
			print("CAP note ", n)
	# A few more days so riders board.
	bot.run(park, SimClock.TICKS_PER_DAY * int(args.get("days", "6")))
	coasters.append(bot.coaster_id)
	var want: int = int(args.get("coasters", "1"))
	if want > 1:
		_extra_coasters(want - 1)
	_fake_guests(int(args.get("guests", "0")))
	var r: Ride = park.rides.ride(bot.coaster_id)
	if r != null and r.track != null:
		var names: PackedStringArray = PackedStringArray()
		for seg: TrackSegment in r.track.segments:
			names.append(seg.piece)
		print("CAP pieces %d: %s" % [names.size(), ", ".join(names)])
		var aboard: int = 0
		for rid: int in r.riders:
			if rid != 0:
				aboard += 1
		print("CAP riders now %d, total %d, queue %d, state %s, trains %d x %d cars, guests %d" % [aboard, r.riders_total, r.queue.size(), str(r.state), r.track.train_count, r.track.cars, park.guests.in_park])
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


## Small extra coasters (station, lift, drop, closed by the track builder) on
## free ground, for the bench. Each runs its test so its train moves.
func _extra_coasters(count: int) -> void:
	var w: World = park.world
	var made: int = 0
	for tiny: bool in [false, true]:
		for y: int in range(4, w.height - 4, 3):
			for x: int in range(4, w.width - 4, 3):
				for dir: int in 4:
					if made >= count:
						print("CAP extra coasters made %d" % made)
						return
					var id: int = _small_coaster(x, y, dir, tiny)
					if id != 0:
						made += 1
						coasters.append(id)
						var t: CommandResult = park.execute(RideArea.ride_test(id, false))
						print("CAP extra coaster at %d,%d dir %d tiny %s id %d, test %s %s" % [x, y, dir, str(tiny), id, str(t.ok), t.error])


func _small_coaster(x: int, y: int, dir: int, tiny: bool = false) -> int:
	var w: World = park.world
	var r: CommandResult = park.execute(TrackArea.track_start("looping_coaster", x, y, w.tile_low(Vector2i(x, y)), dir, 4))
	if not r.ok:
		return 0
	var id: int = int(r.data.get("id", 0))
	var steps: Array[Dictionary] = [
		TrackBuilder.target(0, 1, 0, "medium", "", "lift"),
		TrackBuilder.target(0, 1, 0, "medium", "", "lift"),
		TrackBuilder.target(0, 0, 0, "medium", "", "lift"),
		TrackBuilder.target(0, -1, 0),
		TrackBuilder.target(0, 0, 0),
		TrackBuilder.target(1, 0, 1),
		TrackBuilder.target(1, 0, 1),
		TrackBuilder.target(0, 0, 0),
	]
	if tiny:
		steps = [TrackBuilder.target(0, 0, 0), TrackBuilder.target(1, 0, 0), TrackBuilder.target(1, 0, 0)]
	for want: Dictionary in steps:
		var piece: Dictionary = TrackBuilder.next_piece(park, id, true, want)
		if piece.is_empty() or not park.execute(piece).ok:
			break
	var close: Dictionary = TrackBuilder.close_circuit(park, id)
	if close.is_empty() or not park.execute(close).ok:
		park.execute(RideArea.ride_demolish(id))
		return 0
	return id


func _fake_guests(count: int) -> void:
	if count <= 0:
		return
	var nodes: Array[PathNode] = []
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		if n.kind != PathNode.KIND_ROAD:
			nodes.append(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var tick: int = park.clock.tick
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


func _center(track: TrackRide) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for seg: TrackSegment in track.segments:
		sum += seg.frame_at(seg.length * 0.5).origin
	return sum / float(maxi(1, track.segments.size()))


func _find(track: TrackRide, word: String) -> Vector3:
	for seg: TrackSegment in track.segments:
		if seg.piece.contains(word) or (word == "lift" and seg.flags & TrackSegment.FLAG_LIFT) or (word == "brake" and seg.flags & TrackSegment.FLAG_BRAKE):
			return seg.frame_at(seg.length * 0.5).origin
	return _center(track)


func _run() -> void:
	var rig: CameraRig = view.camera()
	var r: Ride = park.rides.ride(bot.coaster_id)
	if r == null or r.track == null or r.track.segments.is_empty():
		print("CAP no coaster to shoot")
		quit(1)
		return
	var t: TrackRide = r.track
	var mid: Vector3 = _center(t)
	var shots: Array[Dictionary] = [
		{"name": "real_far", "focus": mid, "zoom": 10.0, "q": 0},
		{"name": "real_mid", "focus": mid, "zoom": 30.0, "q": 0},
		{"name": "real_mid_q1", "focus": mid, "zoom": 30.0, "q": 1},
		{"name": "real_mid_q2", "focus": mid, "zoom": 30.0, "q": 2},
		{"name": "real_mid_q3", "focus": mid, "zoom": 30.0, "q": 3},
		{"name": "real_station", "focus": _find(t, "station"), "zoom": 96.0, "q": 0},
		{"name": "real_lift", "focus": _find(t, "lift"), "zoom": 96.0, "q": 0},
		{"name": "real_loop", "focus": _find(t, "loop"), "zoom": 90.0, "q": 0},
		{"name": "real_loop_q1", "focus": _find(t, "loop"), "zoom": 90.0, "q": 1},
		{"name": "real_bank", "focus": _find(t, "bank"), "zoom": 96.0, "q": 0},
		{"name": "real_brake", "focus": _find(t, "brake"), "zoom": 96.0, "q": 0},
		{"name": "real_low", "focus": _low_station(), "zoom": 96.0, "q": 0},
	]
	# The train, followed round the circuit, to check it sits on the rails.
	for k: int in 8:
		shots.append({"name": "real_train_%d" % k, "follow": true, "zoom": 90.0, "q": k % 4, "wait": 8, "skip": 90})
	var wanted: PackedStringArray = str(args.get("shots", "")).split(",", false)
	var delta: float = 1.0 / 60.0
	var turned: int = 0
	for shot: Dictionary in shots:
		if not wanted.is_empty() and not wanted.has(str(shot["name"])):
			continue
		rig.reduce_motion = true
		rig.set_zoom(float(shot["zoom"]))
		var q: int = int(shot["q"])
		if q != turned:
			rig.rotate_quarter(posmod(q - turned, 4))
			turned = q
		var wait: int = int(shot.get("wait", 8))
		for s: int in int(shot.get("skip", 0)):
			park.tick()
			if args.has("seat"):
				_seat_riders(r)
		for f: int in wait:
			park.tick()
			view.update_view(0.5, park.events.drain(), delta)
			if shot.has("follow") and args.has("seat"):
				_seat_riders(r)
			if shot.has("follow"):
				var car: Transform3D = t.car_transform(0, 0, 0.5)
				rig.focus_on(car.origin, true)
			else:
				rig.focus_on(shot["focus"] as Vector3, true)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		var path: String = OUT + "beta_" + str(shot["name"]) + ".png"
		img.save_png(ProjectSettings.globalize_path(path))
		print("CAP saved ", path)
	if args.has("bench"):
		await _bench()
	quit(0)


func _bench() -> void:
	var rig: CameraRig = view.camera()
	var r: Ride = park.rides.ride(bot.coaster_id)
	var mid: Vector3 = _center(r.track)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport().get_viewport_rid(), true)
	if args.has("track_noshadow"):
		for mi: Node in view.tracks.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if args.has("notrack"):
		view.tracks.visible = false
	if args.has("nocrowd"):
		view.crowd.visible = false
	var trains_moving: int = 0
	for id: int in coasters:
		var cr: Ride = park.rides.ride(id)
		if cr != null and cr.track != null and cr.track.speed(0) > 0.1:
			trains_moving += 1
	for zoom: float in [10.0, 30.0]:
		rig.set_zoom(zoom)
		rig.focus_on(mid, true)
		var view_ms: float = 0.0
		var sim_ms: float = 0.0
		var frames: int = 240
		var t_start: int = Time.get_ticks_usec()
		for f: int in frames:
			var t0: int = Time.get_ticks_usec()
			if f % 3 == 0:
				park.tick()
			var t1: int = Time.get_ticks_usec()
			view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
			var t2: int = Time.get_ticks_usec()
			sim_ms += float(t1 - t0) / 1000.0
			view_ms += float(t2 - t1) / 1000.0
			await process_frame
		var wall: float = float(Time.get_ticks_usec() - t_start) / 1000.0 / float(frames)
		var vp: RID = root.get_viewport().get_viewport_rid()
		var draws: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var prims: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(vp)
		var cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(vp)
		print("CAP BENCH zoom=%.0f guests=%d coasters=%d moving=%d frame_ms=%.2f view_update_ms=%.3f sim_ms_per_frame=%.3f gpu_ms=%.2f render_cpu_ms=%.2f draws=%d prims=%d" % [zoom, park.guests.ids.size(), coasters.size(), trains_moving, wall, view_ms / frames, sim_ms / frames, gpu, cpu, draws, prims])


## Fills the first train's seats with walking guests, for the rider shots
## only, while the slice's paths do not lead guests to the coaster yet.
func _seat_riders(r: Ride) -> void:
	var seats: int = r.track.seats_per_train()
	if r.riders.size() < seats:
		r.riders.resize(seats)
	var k: int = 0
	for gid: int in park.guests.ids:
		if k >= seats:
			break
		r.riders[k] = gid
		k += 1


## The station of the last extra coaster, where track runs at ground level.
func _low_station() -> Vector3:
	var id: int = coasters[coasters.size() - 1]
	var r: Ride = park.rides.ride(id)
	if r == null or r.track == null or r.track.segments.is_empty():
		return Vector3.ZERO
	return r.track.segments[0].frame_at(0.0).origin
