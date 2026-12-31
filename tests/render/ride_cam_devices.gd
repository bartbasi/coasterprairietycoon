# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/render/ride_cam_sheet.gd"
## The ride camera as a phone shows it: the park view in a SubViewport the
## size of the device screen, with the ride camera's own buttons on top at
## the device's density. One design of each coaster family by default
## (steel, wooden, hanging, boat, cart), six spots by day and by night.
## Needs a window. From the repo root:
##     bash scripts/gpu.sh 1500 --path . --resolution 800x500 -s res://tests/render/ride_cam_devices.gd -- device=cover5 out=<folder>
## device: a name from tests/ui/shots.gd DEVICES (fold5, cover5, phone and
## the others). Takes the options of ride_cam_sheet.gd too. Prints a CAM car
## line per picture: how far up from the bottom the cockpit's top reaches.

const Shots: GDScript = preload("res://tests/ui/shots.gd")
const FAMILIES: String = "looping_coaster,wooden_coaster,inverted_coaster,water_coaster,mine_train"

var _sub: SubViewport
var _ui: Control
var _layer: UiRideView
var _device: String = "cover5"


func _run() -> void:
	_device = str(args.get("device", "cover5"))
	var spec: Dictionary = Shots.DEVICES[_device]
	if not args.has("only"):
		args["only"] = FAMILIES
	if not args.has("group"):
		args["group"] = "coaster"
	if not args.has("check"):
		args["check"] = "0"
	args["keep"] = "1"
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
	view = ParkView.new()
	_sub.add_child(view)
	if _ui.get_parent() == null:
		_sub.add_child(_ui)
	view.show_park(park)
	view.camera().reduce_motion = false
	view.set_quality(ViewQuality.Level.HIGH)
	view.ride_camera().reduce_motion = false
	for f: int in 4:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame


func _shot(name: String) -> void:
	if _layer == null or not is_instance_valid(_layer) or _layer.is_queued_for_deletion():
		_layer = UiRideView.new(view)
		_ui.add_child(_layer)
		for f: int in 2:
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _sub.get_texture().get_image()
	var file: String = "%s_%s_%s.png" % [_device, tag, name]
	img.save_png(_abs(out_dir + file))
	shots.append(file)
	var rc: RideCamera = view.ride_camera()
	print("CAM car %s fov %.1f squash %.2f top at %.0f%% of the height, sink %.2f" % [file, rc.camera.fov, rc.cockpit_squash(), _top_share(rc) * 100.0, rc.cockpit_sink])


## How far up from the bottom of the picture the cockpit's top edge shows,
## as a share of the height (0 when it is under the bottom edge).
func _top_share(rc: RideCamera) -> float:
	var tops: PackedVector2Array = rc.cockpit.get("tops", PackedVector2Array())
	if tops.is_empty():
		return 0.0
	var s: float = rc.cockpit_squash()
	var best: float = INF
	for top: Vector2 in tops:
		if top.x > 0.0:
			best = minf(best, -(top.y - rc.cockpit_sink) * s / top.x)
	var pitch: float = deg_to_rad(-RideCamera.EYE_PITCH_DEG)
	var half: float = tan(deg_to_rad(rc.camera.fov) * 0.5)
	var below: float = tan(atan(best) - pitch)
	return maxf(0.0, (half - below) / (2.0 * half))


func _sheet6() -> void:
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
	print("CAM sheet %s %s (%d shots)" % [_device, tag, shots.size()])
