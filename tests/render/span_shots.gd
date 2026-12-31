# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the Cut out span overlay (ParkView.show_track_span()): a
## coaster with a vertical loop (the span is the loop), one with a long lift
## hill (the span is the lift), and a straight track through a hill (the
## span is the pieces in the tunnel). Each close up and far out by day, and
## close up at night, in one sheet. Needs a window:
##     bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/span_shots.gd -- out=<folder>

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const NEAR: float = 58.0
const FAR: float = 13.0

var park: Park
var view: ParkView
var out: String = "user://span_shots/"
var tiles: Array[Image] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
			if not out.ends_with("/"):
				out += "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_run.call_deferred()


func _run() -> void:
	park = Fx.park()
	park.world.underground = true
	_hill(Vector2i(26, 54), 4, 7, 10)
	var loop_id: int = _loop(Vector2i(8, 8))
	var lift_id: int = _lift(Vector2i(8, 30))
	var tunnel_id: int = _straight(Vector2i(10, 54), 26)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = true
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 2600
	var spans: Array = []
	if loop_id != 0:
		var r: Ride = park.rides.ride(loop_id)
		var k: int = _first_element(r, "vertical_loop")
		spans.append(["loop", loop_id, k, k])
	if lift_id != 0:
		var r2: Ride = park.rides.ride(lift_id)
		var lifts: Array[int] = []
		for k2: int in r2.track.segments.size():
			if r2.track.segments[k2].flags & TrackSegment.FLAG_LIFT:
				lifts.append(k2)
		if not lifts.is_empty():
			spans.append(["lift", lift_id, lifts[0], lifts[lifts.size() - 1]])
	if tunnel_id != 0:
		var r3: Ride = park.rides.ride(tunnel_id)
		var inside: Array[int] = []
		for k3: int in r3.track.segments.size():
			if view.is_below_ground(r3.track.segments[k3].position_at(r3.track.segments[k3].length * 0.5)):
				inside.append(k3)
		print("SPAN tunnel pieces under the ground: ", inside)
		if not inside.is_empty():
			var mid_k: int = inside[inside.size() / 2]
			spans.append(["tunnel", tunnel_id, mid_k - 1, mid_k + 1])
	for s: Array in spans:
		print("SPAN %s ride %d pieces %d to %d" % [s[0], s[1], s[2], s[3]])
		view.show_track_span(int(s[1]), int(s[2]), int(s[3]))
		var mid: Vector3 = _middle(park.rides.ride(int(s[1])), int(s[2]), int(s[3]))
		view.set_night(0.0, 0)
		await _shot("%s_near_day" % s[0], mid, NEAR)
		await _shot("%s_far_day" % s[0], mid, FAR)
		view.set_night(1.0, 0)
		await _shot("%s_near_night" % s[0], mid, NEAR)
		view.clear_ghost()
	_sheet()
	quit(0)


## A round hill: center tile, radius in tiles, and height in steps at the
## top, a flat top of flat tiles across.
func _hill(at: Vector2i, flat: int, radius: int, top: int) -> void:
	var w: World = park.world
	for cy: int in range(at.y - radius - 1, at.y + radius + 2):
		for cx: int in range(at.x - radius - 1, at.x + radius + 2):
			if cx < 0 or cy < 0 or cx > w.width or cy > w.height:
				continue
			var d: float = Vector2(cx - at.x, cy - at.y).length()
			var h: int = int(round(clampf((float(radius) - d) / float(maxi(1, radius - flat)), 0.0, 1.0) * float(top)))
			w.set_corner(cx, cy, maxi(w.corner(cx, cy), h))


func _loop(at: Vector2i) -> int:
	var id: int = Fx.start(park, at.x, at.y, 0, 1, 3, "looping_coaster")
	if id == 0:
		return 0
	for piece: Variant in Fx.hill(4) + ["straight"]:
		var parts: PackedStringArray = str(piece).split(":")
		if not park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "")).ok:
			print("SPAN loop coaster stopped at ", piece)
			return id
	var loop: String = Fx.build(park, id, 1, 0, 0, "medium", "vertical_loop")
	print("SPAN loop: ", loop)
	var route: Dictionary = TrackBuilder.close_circuit(park, id)
	if not route.is_empty():
		park.execute(route)
	return id


func _lift(at: Vector2i) -> int:
	var id: int = Fx.start(park, at.x, at.y, 0, 1, 3, "looping_coaster")
	if id == 0:
		return 0
	for piece: Variant in Fx.hill(9):
		var parts: PackedStringArray = str(piece).split(":")
		if not park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "")).ok:
			print("SPAN lift coaster stopped at ", piece)
			break
	var route: Dictionary = TrackBuilder.close_circuit(park, id)
	if not route.is_empty():
		park.execute(route)
	return id


func _straight(at: Vector2i, pieces: int) -> int:
	var id: int = Fx.start(park, at.x, at.y, 0, 1, 3, "junior_coaster")
	if id == 0:
		print("SPAN no tunnel coaster")
		return 0
	for i: int in pieces:
		var b: CommandResult = park.execute(TrackArea.track_build(id, true, "straight"))
		if not b.ok:
			print("SPAN tunnel track stopped: ", b.error)
			break
	return id


func _first_element(r: Ride, element: String) -> int:
	for k: int in r.track.segments.size():
		var p: TrackPiece = TrackCatalog.piece(r.track.segments[k].piece)
		if p != null and p.element == element:
			return k
	return r.track.segments.size() / 2


func _middle(r: Ride, a: int, b: int) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	var n: int = 0
	for k: int in range(a, b + 1):
		var seg: TrackSegment = r.track.segments[k]
		sum += seg.position_at(seg.length * 0.5)
		n += 1
	return sum / float(maxi(1, n))


func _shot(label: String, at: Vector3, zoom: float) -> void:
	var rig: CameraRig = view.camera()
	rig.set_zoom(zoom)
	rig.focus_on(at, true)
	for f: int in 30:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	print("SPAN %s px per m %.2f line %s marks %.2f" % [label, rig.px_per_meter(), view.track_span.get("_line").visible, (view.track_span.get("_marks")[0] as Node3D).scale.x])
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out + label + ".png"))
	var small: Image = img.duplicate()
	small.resize(img.get_width() / 2, img.get_height() / 2)
	tiles.append(small)
	print("SPAN saved ", label)


## Three across (near by day, far by day, near at night), one row a span.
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
	sheet.save_png(ProjectSettings.globalize_path(out + "span_sheet.png"))
	print("SPAN sheet ", out + "span_sheet.png")
