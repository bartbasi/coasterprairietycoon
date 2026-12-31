# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots from the ride camera on a real coaster round a full circuit:
## station, lift, drop, loop, banked turn, brakes and back. The autopilot bot
## plays the slice until its coaster is open with riders. Also a flat ride
## seat, a reduce motion bank, a night drop, the park view before and after,
## and a GPU bench of the ride view against the park view at mid zoom.
## Needs a window (not --headless). From the repo root:
##     bash scripts/gpu.sh 600 --path . --resolution 1600x1000 -s res://tests/render/ride_capture.gd
## Optional after "--": shots=a,b (names without "ride_"), bench=1, out=<folder>.

const Autopilot = preload("res://tools/bot/autopilot.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")
const OUT: String = "res://docs/art/beta/"

var view: ParkView
var park: Park
var bot: Autopilot
var args: Dictionary = {}
var out_dir: String = OUT
var coaster: Ride


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	if args.get("models", "") == "old":
		# Models with the full solid shader, as before 2026-12-28.
		for kind: String in ["solid", "foliage", "evergreen"]:
			ModelStyle.shared(kind).shader = ModelStyle.SOLID_SHADER
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	var lib: DefLibrary = DefLoader.new().load_all()
	for lift: int in [20, 22, 18, 24, 16]:
		park = Park.new(lib, 11)
		park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
		bot = Autopilot.new()
		bot.max_steps = 99
		bot.lift_height = lift
		var guard: int = 0
		while bot.coaster_state != "open" and bot.coaster_state != "failed" and guard < 60:
			bot.run(park, SimClock.TICKS_PER_DAY)
			guard += 1
		print("RIDE lift %d: coaster %s after %d days" % [lift, bot.coaster_state, guard])
		if bot.coaster_state == "open":
			break
	bot.run(park, SimClock.TICKS_PER_DAY * 3)
	coaster = park.rides.ride(bot.coaster_id)
	if coaster != null and coaster.track != null:
		var names: PackedStringArray = PackedStringArray()
		for seg: TrackSegment in coaster.track.segments:
			names.append(seg.piece)
		print("RIDE pieces: ", ", ".join(names))
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


## Ticks until the front car's middle passes a distance along the track,
## drawing the last stretch so the smoothing has run. Gives up after limit.
func _ride_to(distance: float, limit: int = 4000) -> void:
	var t: TrackRide = coaster.track
	var total: float = t.length()
	for i: int in limit:
		var at: float = fposmod(t.trains[0].front - TrackRide.CAR_LENGTH * 0.5, total)
		var ahead: float = fposmod(distance - at, total)
		if ahead < 0.6 and t.trains[0].phase != TrackTrain.Phase.STATION:
			break
		park.tick()
		_seat_riders()
		var speed: float = maxf(absf(t.speed(0)), 1.0)
		# Draw only the last two seconds before the spot.
		if ahead < speed * 2.0 + 3.0:
			view.update_view(0.0, park.events.drain(), 1.0 / 20.0)
			await process_frame
		else:
			park.events.drain()
		if not view.is_riding():
			print("RIDE the ride view ended")
			return
	for f: int in 3:
		view.update_view(float(f) / 3.0, park.events.drain(), 1.0 / 60.0)
		await process_frame


## Fills the first train's seats, so the shots show riders in front.
func _seat_riders() -> void:
	var seats: int = coaster.track.seats_per_train()
	if coaster.riders.size() < seats:
		coaster.riders.resize(seats)
	var k: int = 0
	for gid: int in park.guests.ids:
		if k >= seats:
			break
		if coaster.riders[k] == 0:
			coaster.riders[k] = gid
		k += 1


func _shot(name: String) -> void:
	var wanted: PackedStringArray = str(args.get("shots", "")).split(",", false)
	if not wanted.is_empty() and not wanted.has(name):
		return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = out_dir + "ride_" + name + ".png"
	img.save_png(ProjectSettings.globalize_path(path))
	var eye: Transform3D = view.ride_camera().eye()
	print("RIDE saved %s eye %s speed %.1f fov %.1f roll %.1f" % [path, str(eye.origin), view.ride_camera().speed_mps, view.ride_camera().camera.fov, rad_to_deg(RideCamera.roll_of(eye.basis))])


## Where on the track each shot is taken, in meters from the station's back.
func _spots() -> Dictionary:
	var t: TrackRide = coaster.track
	var out: Dictionary = {}
	var last_lift: int = -1
	for i: int in t.segments.size():
		var seg: TrackSegment = t.segments[i]
		var at: float = t.segment_start(i)
		if seg.flags & TrackSegment.FLAG_LIFT and not out.has("lift"):
			out["lift"] = at + seg.length * 0.5
		if seg.flags & TrackSegment.FLAG_LIFT:
			last_lift = i
		if last_lift >= 0 and i > last_lift and seg.slope_in < 0 and not out.has("drop"):
			out["drop"] = at + seg.length * 0.3
		if seg.piece.contains("loop") and not out.has("loop_in"):
			out["loop_in"] = at + seg.length * 0.22
			out["loop_top"] = at + seg.length * 0.5
		if seg.piece.contains("_b") and seg.piece.begins_with("curve") and not out.has("bank"):
			out["bank"] = at + seg.length * 0.5
		if seg.flags & TrackSegment.FLAG_BRAKE and not out.has("brake"):
			out["brake"] = at + seg.length * 0.5
	if last_lift >= 0:
		out["lift_top"] = t.segment_start(last_lift) + t.segments[last_lift].length * 0.92
	return out


func _run() -> void:
	if coaster == null or coaster.track == null or coaster.track.segments.is_empty():
		print("RIDE no coaster")
		quit(1)
		return
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(24.0)
	var c: Vector3 = coaster.track.segments[coaster.track.segments.size() / 2].frame_at(0.0).origin
	rig.focus_on(c, true)
	for f: int in 6:
		park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	var before: Transform3D = rig.camera().global_transform
	await _shot("iso_before")
	var spots: Dictionary = _spots()
	print("RIDE spots ", spots)
	view.ride_camera().reduce_motion = false
	if not view.start_ride_view(coaster.id):
		print("RIDE cannot ride, state ", coaster.state)
		quit(1)
		return
	# Station: wait for the train to stand in it.
	for i: int in 3000:
		if coaster.track.trains[0].phase == TrackTrain.Phase.STATION:
			break
		park.tick()
	for f: int in 6:
		_seat_riders()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await _shot("station")
	var order: Array[String] = []
	for name: String in ["lift", "lift_top", "drop", "loop_in", "loop_top", "bank", "brake"]:
		if spots.has(name):
			order.append(name)
		else:
			print("RIDE no spot for ", name)
	order.sort_custom(func(a: String, b: String) -> bool: return float(spots[a]) < float(spots[b]))
	for name: String in order:
		await _ride_to(float(spots[name]))
		await _shot(name)
	# Back in the station.
	for i: int in 3000:
		if coaster.track.trains[0].phase == TrackTrain.Phase.STATION or coaster.track.trains[0].phase == TrackTrain.Phase.ARRIVE:
			break
		park.tick()
	for f: int in 6:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await _shot("return")
	# Reduce motion through the bank, and a night drop.
	if spots.has("bank"):
		view.stop_ride_view()
		view.ride_camera().reduce_motion = true
		view.start_ride_view(coaster.id)
		await _ride_to(float(spots["bank"]))
		await _shot("bank_reduced")
	if spots.has("drop"):
		view.stop_ride_view()
		view.ride_camera().reduce_motion = false
		view.set_night(1.0)
		view.start_ride_view(coaster.id)
		await _ride_to(float(spots["drop"]))
		await _shot("night_drop")
		view.set_night(0.0)
	await _overlay()
	await _flat_ride()
	view.stop_ride_view()
	for f: int in 4:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	print("RIDE park camera back exactly: %s" % str(rig.camera().global_transform.is_equal_approx(before)))
	await _shot("iso_after")
	if args.has("bench"):
		await _bench()
	quit(0)


## The ride controls over the view: Leave and Next seat, the HUD hidden, a
## drag looks around, and close() puts everything back.
func _overlay() -> void:
	view.stop_ride_view()
	var ui: Control = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ui)
	var hud: Label = Label.new()
	hud.text = "HUD stand in"
	ui.add_child(hud)
	view.ride_camera().reduce_motion = false
	view.start_ride_view(coaster.id)
	var layer: UiRideView = UiRideView.new(view)
	ui.add_child(layer)
	for f: int in 4:
		park.tick()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame
	print("RIDE overlay hud hidden %s, seat button %s" % [str(not hud.visible), str(view.seat_count())])
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	layer._gui_input(press)
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.relative = Vector2(-160.0, 30.0)
	layer._gui_input(move)
	view.update_view(0.0, [], 1.0 / 60.0)
	await process_frame
	print("RIDE overlay look after drag ", view.ride_camera().look_offset())
	await _shot("overlay")
	press.pressed = false
	layer._gui_input(press)
	layer.close()
	await process_frame
	print("RIDE overlay closed: riding %s, hud back %s" % [str(view.is_riding()), str(hud.visible)])
	ui.queue_free()


func _flat_ride() -> void:
	var done: int = 0
	for id: int in park.rides.ids:
		if done >= 3:
			return
		var r: Ride = park.rides.ride(id)
		if r == null or r.track != null:
			continue
		r.state = Ride.State.OPEN
		r.phase = Ride.Phase.RUNNING
		r.phase_start = park.clock.tick - 100
		r.phase_end = park.clock.tick + 4000
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		if not view.can_ride(id):
			continue
		view.stop_ride_view()
		view.ride_camera().reduce_motion = false
		view.start_ride_view(id)
		for i: int in 80:
			park.tick()
			r.phase = Ride.Phase.RUNNING
			r.state = Ride.State.OPEN
			view.update_view(0.0, park.events.drain(), 1.0 / 20.0)
			await process_frame
		print("RIDE flat ride ", r.def.id)
		await _shot("flat_" + r.def.id)
		done += 1


## GPU time of the ride view round part of the lap against the park view at
## mid zoom (24 dp a tile), on the same park.
func _bench() -> void:
	var rig: CameraRig = view.camera()
	var vp: RID = root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	view.set_night(0.0)
	var c: Vector3 = coaster.track.segments[coaster.track.segments.size() / 2].frame_at(0.0).origin
	for mode: String in ["park_mid", "ride", "ride_reduced", "park_mid"]:
		if mode.begins_with("ride"):
			view.ride_camera().reduce_motion = mode == "ride_reduced"
			if not view.is_riding():
				view.start_ride_view(coaster.id)
		else:
			view.stop_ride_view()
			rig.set_zoom(24.0)
			rig.focus_on(c, true)
		var gpu: float = 0.0
		var worst: float = 0.0
		var n: int = 0
		var prims: int = 0
		var draws: int = 0
		for f: int in 360:
			if f % 3 == 0:
				park.tick()
				_seat_riders()
			view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
			await process_frame
			if f >= 30:
				var g: float = RenderingServer.viewport_get_measured_render_time_gpu(vp)
				gpu += g
				worst = maxf(worst, g)
				n += 1
				prims = maxi(prims, RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
				draws = maxi(draws, RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		print("RIDE BENCH %s gpu_ms_avg=%.2f gpu_ms_worst=%.2f max_primitives=%d max_draws=%d" % [mode, gpu / maxf(1.0, float(n)), worst, prims, draws])
	# Where the ride view's frame goes: one layer hidden at a time.
	view.start_ride_view(coaster.id)
	for label: String in ["", "Terrain/Cover", "Terrain/Meadow", "Terrain", "Scenery", "Tracks", "Crowd", "Paths"]:
		var node: Node3D = view.get_node_or_null(label) as Node3D if label != "" else null
		if node != null:
			node.visible = false
		var gpu: float = 0.0
		var n: int = 0
		for f: int in 150:
			if f % 3 == 0:
				park.tick()
			view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
			await process_frame
			if f >= 30:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
				n += 1
		print("RIDE LAYERS hidden=%s gpu_ms=%.2f" % [label if label != "" else "none", gpu / maxf(1.0, float(n))])
		if node != null:
			node.visible = true
	view.stop_ride_view()
