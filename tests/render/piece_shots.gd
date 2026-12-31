# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the selected piece of track (ParkView.show_piece()) in both
## looks (plain and trouble), at the start zoom, close up and far out, by day,
## night and in rain, a piece inside a hill with the ground in front and in
## the underground view, and a lift whose drive carries the train over the
## top (the chain and drive tyres past the chain). One sheet, and the draw
## calls with and without the mark, the camera held still. Needs a window:
##     bash scripts/gpu.sh 400 --path . --resolution 1740x1450 -s res://tests/render/piece_shots.gd -- out=<folder>

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const START: float = 24.0
const NEAR: float = 96.0
const FAR: float = 8.0
const PX_PER_DP: float = 1.86
## A lift that ends a piece short of the top, a straight and a turn on top
## (carried by the lift's drive), then the drop.
const LIFT_TOP: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0", "straight", "curve_medium_r",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight", "curve_medium_r", "straight"]

var park: Park
var view: ParkView
var out: String = "user://piece_shots/"
var tiles: Array[Image] = []
var labels: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
			if not out.ends_with("/"):
				out += "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_run.call_deferred()


func _run() -> void:
	park = Fx.park(96)
	park.world.underground = true
	_hill(Vector2i(30, 70), 4, 7, 10)
	var lift: Ride = Fx.layout(park, 14, 24, 0, LIFT_TOP, true, true, "looping_coaster")
	var tunnel_id: int = _straight(Vector2i(14, 70), 26)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = true
	view.camera().px_per_dp = PX_PER_DP
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 2600
	if lift == null:
		print("PIECE the lift coaster did not build")
		quit(1)
		return
	print("PIECE lift driven: ", lift.track.lift_driven())
	# The first piece down after the top: the test's trouble spot.
	var k: int = 8
	var at: Vector3 = _mid(lift, k)
	view.set_night(0.0, 0)
	view.show_piece(lift.id, k)
	await _shot("selected, start zoom, day", at, START, true)
	view.set_piece_trouble(lift.id, k)
	await _shot("trouble, start zoom, day", at, START, true)
	view.set_piece_trouble(0, -1)
	view.set_night(1.0, 0)
	await _shot("selected, start zoom, night", at, START)
	view.set_piece_trouble(lift.id, k)
	await _shot("trouble, start zoom, night", at, START)
	view.set_night(0.0, 0)
	view.set_piece_trouble(0, -1)
	await _shot("selected, close up", at, NEAR, true)
	view.set_piece_trouble(lift.id, k)
	await _shot("trouble, close up", at, NEAR)
	await _shot("trouble, far out", at, FAR, true)
	park.weather.kind = Weather.Kind.HEAVY_RAIN
	await _shot("trouble, heavy rain", at, START, false, 150)
	park.weather.kind = Weather.Kind.SUNNY
	if tunnel_id != 0:
		var t: Ride = park.rides.ride(tunnel_id)
		var inside: int = -1
		for i: int in t.track.segments.size():
			if view.is_below_ground(_mid(t, i)):
				inside = i
		if inside > 2:
			inside -= 2
			var tat: Vector3 = _mid(t, inside)
			view.show_piece(tunnel_id, inside)
			view.set_piece_trouble(tunnel_id, inside)
			await _shot("trouble, in a hill", tat, START)
			view.set_underground_view(true, tat)
			await _shot("trouble, underground view", tat, START)
			view.set_underground_view(false)
	view.show_piece(0, -1)
	var top: Vector3 = (_mid(lift, 4) + _mid(lift, 6)) * 0.5
	await _shot("lift top: chain then drive", top, 56.0)
	await _shot("lift top, start zoom", top, START)
	view.show_piece(lift.id, 5)
	await _shot("selected on the carried top", top, 56.0)
	_sheet()
	quit(0)


func _hill(at: Vector2i, flat: int, radius: int, top: int) -> void:
	var w: World = park.world
	for cy: int in range(at.y - radius - 1, at.y + radius + 2):
		for cx: int in range(at.x - radius - 1, at.x + radius + 2):
			if cx < 0 or cy < 0 or cx > w.width or cy > w.height:
				continue
			var d: float = Vector2(cx - at.x, cy - at.y).length()
			var h: int = int(round(clampf((float(radius) - d) / float(maxi(1, radius - flat)), 0.0, 1.0) * float(top)))
			w.set_corner(cx, cy, maxi(w.corner(cx, cy), h))


func _straight(at: Vector2i, pieces: int) -> int:
	var id: int = Fx.start(park, at.x, at.y, 0, 1, 3, "junior_coaster")
	if id == 0:
		return 0
	for i: int in pieces:
		if not park.execute(TrackArea.track_build(id, true, "straight")).ok:
			break
	return id


func _mid(r: Ride, k: int) -> Vector3:
	var seg: TrackSegment = r.track.segments[k]
	return seg.position_at(seg.length * 0.5)


func _frames(n: int) -> void:
	for f: int in n:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame


func _draws() -> Vector2i:
	var vp: RID = root.get_viewport().get_viewport_rid()
	return Vector2i(
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))


func _shot(label: String, at: Vector3, zoom: float, count: bool = false, frames: int = 40) -> void:
	var rig: CameraRig = view.camera()
	rig.set_zoom(zoom)
	rig.focus_on(at, true)
	await _frames(frames)
	await RenderingServer.frame_post_draw
	if count and view.piece_mark.visible:
		var with: Vector2i = _draws()
		var ride: int = view.piece_mark.shown_ride
		var seg: int = view.piece_mark.shown_segment
		view.piece_mark.visible = false
		await _frames(4)
		await RenderingServer.frame_post_draw
		var without: Vector2i = _draws()
		view.show_piece(ride, seg)
		await _frames(4)
		await RenderingServer.frame_post_draw
		print("PIECE draws %s: with %d+%d, without %d+%d" % [label, with.x, with.y, without.x, without.y])
	var img: Image = root.get_viewport().get_texture().get_image()
	var file: String = label.replace(", ", "_").replace(" ", "_").replace(":", "")
	img.save_png(ProjectSettings.globalize_path(out + file + ".png"))
	var small: Image = img.duplicate()
	small.resize(img.get_width() / 2, img.get_height() / 2)
	tiles.append(small)
	labels.append(label)
	print("PIECE saved %s (%s, px per m %.1f)" % [label, view.piece_mark.shown_look(), rig.px_per_meter()])


func _sheet() -> void:
	if tiles.is_empty():
		return
	var tw: int = tiles[0].get_width()
	var th: int = tiles[0].get_height()
	var rows: int = (tiles.size() + 2) / 3
	var sheet: Image = Image.create(tw * 3 + 8, th * rows + 4 * (rows - 1), false, tiles[0].get_format())
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(0, 0, tw, th), Vector2i((i % 3) * (tw + 4), (i / 3) * (th + 4)))
	sheet.save_png(ProjectSettings.globalize_path(out + "piece_sheet.png"))
	print("PIECE sheet ", out + "piece_sheet.png", " order: ", ", ".join(labels))
