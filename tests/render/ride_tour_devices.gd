# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/render/ride_tour.gd"
## The ride tour (station, lift, drop, tunnel, return) as a phone shows it:
## the park view in a SubViewport the size of the device screen with the ride
## camera's own buttons on top at the device's density. Needs a window:
##     bash scripts/gpu.sh 1500 --path . --resolution 800x500 -s res://tests/render/ride_tour_devices.gd -- device=cover5 only=looping_coaster tunnel=1 lights=day,night strip=0 out=<folder>
## device: a name from tests/ui/shots.gd DEVICES. keep=station,tunnel,...
## saves only the spots whose names hold one of the words (all by default).
## rain=1 makes it a day of heavy rain. seats=2,last also shoots the return
## from those seats (1 is the front); seat_at=lift_top,low shoots them at
## those spots instead. above=1 also shoots the return from the park
## camera close over the seated rider.

const Shots: GDScript = preload("res://tests/ui/shots.gd")

var _sub: SubViewport
var _ui: Control
var _layer: UiRideView
var _device: String = "cover5"


func _run() -> void:
	_device = str(args.get("device", "cover5"))
	var spec: Dictionary = Shots.DEVICES[_device]
	UiSettings.persist = false
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = int(spec["touch"])
	_sub = SubViewport.new()
	_sub.size = spec["size"]
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	UiScale.measure(_sub)
	UiSettings.apply_scale()
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.size = Vector2(_sub.size)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	await super._run()


func _open_view() -> void:
	if view != null:
		view.queue_free()
		await process_frame
	# rain=1: a heavy rain all day, warm enough never to snow.
	if args.has("rain"):
		park.weather.climate = "temperate"
		park.weather.kind = Weather.Kind.HEAVY_RAIN
		park.weather.next_kind = Weather.Kind.HEAVY_RAIN
		park.weather.temperature = 18
		park.weather.next_temperature = 18
	view = ParkView.new()
	_sub.add_child(view)
	if _ui.get_parent() == null:
		_sub.add_child(_ui)
	view.show_park(park)
	view.camera().reduce_motion = false
	# As a player does: the park camera on the ride when they tap Ride.
	if ride != null and ride.track != null and not ride.track.segments.is_empty():
		view.camera().set_zoom(34.0)
		view.camera().focus_on(ride.track.frame_at_distance(0.0).origin, true)
	view.set_quality(ViewQuality.Level.LOW if str(args.get("quality", "")) == "low" else ViewQuality.Level.HIGH)
	view.ride_camera().reduce_motion = false
	for f: int in 4:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame


## Two more spots by day and night: 12 m before the tunnel's mouth, and 5 m
## before its far end (looking out). Named scene_ so the tour shoots them.
func _spots() -> Dictionary:
	var out: Dictionary = super._spots()
	if not out.has("tunnel"):
		return out
	var total: float = ride.track.length()
	var first: float = -1.0
	var last: float = -1.0
	for s: Vector4 in _lap:
		if s.z < -1.5:
			if first < 0.0:
				first = s.x
			last = s.x
		elif first >= 0.0 and last >= 0.0 and s.x > last + 2.0:
			break
	if first >= 0.0:
		out["scene_a_mouth"] = fposmod(first - 12.0, total)
		out["scene_b_exit"] = fposmod(last - 5.0, total)
	return out


func _shot(name: String) -> void:
	var keep: PackedStringArray = str(args.get("keep", "")).split(",", false)
	if not keep.is_empty():
		var wanted: bool = false
		for k: String in keep:
			if name.contains(k):
				wanted = true
		if not wanted:
			return
	if _layer == null or not is_instance_valid(_layer) or _layer.is_queued_for_deletion():
		_layer = UiRideView.new(view)
		_ui.add_child(_layer)
		for f: int in 2:
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			await process_frame
	await _save("%s_%s_%s.png" % [_device, tag, name])
	# seats=N: the return shot from the next seats back too, the train still
	# standing in its station.
	# above=1: the same moment from the park camera close over the rider,
	# the ride camera still seated (its station still thinned near the eye),
	# to see that the station's shadow stays whole.
	if name.ends_with("return") and args.has("above"):
		var eye: Vector3 = view.ride_camera().eye().origin
		var rig_cam: Camera3D = view.camera().camera()
		view.camera().set_zoom(80.0)
		view.camera().focus_on(eye, true)
		rig_cam.make_current()
		for f: int in 6:
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			# Without the ride camera's close haze, which is for its own eye.
			ModelStyle.set_view_haze(0.0, 0.0)
			# About 14 m from top to bottom: close enough to see the dots.
			rig_cam.size = 14.0
			ModelStyle.near_fade().set_shader_parameter("view_haze_start", 0.0)
			ModelStyle.near_fade().set_shader_parameter("view_haze_end", 0.0)
			await process_frame
		await _save("%s_%s_%s_above.png" % [_device, tag, name])
		view.ride_camera().camera.make_current()
		for f: int in 2:
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			await process_frame
	if args.has("seats"):
		for at: String in str(args.get("seat_at", "return")).split(",", false):
			if name.ends_with(at):
				await _seat_shots(name)
				break


## seats=2,last: the shot again from those seats (1 is the front seat, last
## the last car of the first train), the train still standing where it is.
func _seat_shots(name: String) -> void:
	var count: int = view.seat_count()
	var wanted: Array[int] = []
	for word: String in str(args.get("seats", "")).split(",", false):
		var n: int = maxi(1, ride.track.cars) if word == "last" else int(word)
		if n >= 2 and n <= count and not wanted.has(n):
			wanted.append(n)
	wanted.sort()
	var at: int = 1
	for n: int in wanted:
		while at < n:
			view.next_seat()
			at += 1
		print("TOUR seat %d of %d: train %d car %d" % [n, count, view.ride_camera().eye_train(), view.ride_camera().eye_car()])
		for f: int in 40:
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await _save("%s_%s_%s_seat%d.png" % [_device, tag, name, n])
	# Back to the front seat for the next spot.
	while (at - 1) % maxi(count, 1) != 0:
		view.next_seat()
		at += 1


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _sub.get_texture().get_image()
	img.save_png(_abs(out_dir + file))
	shots.append(file)
	print("TOUR saved %s" % file)


func _sheet() -> void:
	if shots.is_empty():
		return
	var cell: Vector2i = Vector2i(_sub.size / 4)
	var rows: int = ceili(float(shots.size()) / 3.0)
	var sheet: Image = Image.create_empty(cell.x * 3, cell.y * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in shots.size():
		var img: Image = Image.load_from_file(_abs(out_dir + shots[i]))
		if img == null:
			continue
		img.convert(Image.FORMAT_RGB8)
		img.resize(cell.x - 2, cell.y - 2, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % 3) * cell.x + 1, (i / 3) * cell.y + 1))
	sheet.save_png(_abs(out_dir + "sheet_%s_%s.png" % [_device, tag]))
	print("TOUR sheet %s %s (%d shots)" % [_device, tag, shots.size()])
