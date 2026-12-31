# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of every built-in design in data/designs/, to look them over.
## Each is placed on a flat field the way a player places it, with its
## station, gates, a queue line and an exit path, then tested so its trains
## run with riders, and shot from the game's camera angle. The six tallest
## also get a low view from the ground. Needs a window. From the repo root:
##     bash scripts/gpu.sh 900 --path . --resolution 1280x800 -s res://tests/track/designs_capture.gd
## Optional after "--": only=a,b (design ids), low=0 (no low views), close=1
## (a near view where track passes over track, <id>_close.png), back=1 (the
## game's angle from the other side, <id>_back.png), lean=1 (near the
## highest curve that leans furthest, with a train in it, <id>_lean.png),
## sheets=0 (no contact sheets), out=<folder> (another folder for the PNGs,
## a full path).
## PNGs go to docs/art/designs/ (not committed): <id>.png, <id>_low.png,
## and the contact sheets sheet_typical.png, sheet_ambitious.png,
## sheet_low.png and sheet_all.png (every design, the two of each type side
## by side).

const OUT: String = "res://docs/art/designs/"
## Where the PNGs go: OUT, or the folder out= names.
var out_dir: String = OUT
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## The designs test, for its list of typical and ambitious designs.
const Designs: GDScript = preload("res://tests/track/test_track_designs.gd")
const MAP: int = 96
const BASE: int = 2
## The station's first tile. The designs keep east of it, inside 48 rows.
const AT: Vector2i = Vector2i(40, 60)
## Contact sheet cells, in pixels.
const CELL: Vector2i = Vector2i(480, 300)
const LOW_CELL: Vector2i = Vector2i(640, 400)

var view: ParkView
var park: Park
var args: Dictionary = {}
var label: Label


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
	var lib: DefLibrary = Fx.library()
	var only: PackedStringArray = str(args.get("only", "")).split(",", false)
	var layer: CanvasLayer = CanvasLayer.new()
	root.add_child(layer)
	label = Label.new()
	label.position = Vector2(16, 12)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.05, 0.05, 0.08))
	label.add_theme_color_override("font_outline_color", Color(1, 1, 1))
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
	var ids: PackedStringArray = lib.design_ids()
	var heights: Array = []
	for id: String in ids:
		if not only.is_empty() and not only.has(id):
			continue
		var d: TrackDesign = lib.designs[id]
		var r: Ride = _place(d)
		if r == null:
			continue
		label.text = "%s  (%s)\nE %.2f  I %.2f  N %.2f   %d x %d tiles, %d m" % [d.name, d.ride, r.excitement / 100.0, r.intensity / 100.0,
			r.nausea / 100.0, d.box.size.x, d.box.size.y, d.high]
		await _show(r)
		await _overview(r)
		await _shoot(id)
		heights.append([d.high, id])
		if args.get("close", "0") != "0" and _close(r):
			await _frames(3, false)
			await _shoot(id + "_close")
		if args.get("back", "0") != "0":
			await _overview(r, PI)
			await _shoot(id + "_back")
		if args.get("lean", "0") != "0":
			var leaning: bool = await _lean(r)
			if leaning:
				await _shoot(id + "_lean")
	if args.get("low", "1") != "0":
		heights.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and str(a[1]) < str(b[1])))
		for k: int in mini(6, heights.size()):
			var id: String = heights[k][1]
			var d: TrackDesign = lib.designs[id]
			var r: Ride = _place(d)
			if r == null:
				continue
			label.text = "%s  (%s), %d m" % [d.name, d.ride, d.high]
			await _show(r)
			await _low(r)
			await _shoot(id + "_low")
	label.text = ""
	if args.get("sheets", "1") != "0":
		_sheets(lib)
	quit(0)


## Places a design on a fresh flat field, lays its queue and exit path,
## tests it and seats riders. Returns the ride, or null. A design that
## reaches past MAP gets a field that holds it.
func _place(d: TrackDesign) -> Ride:
	park = Fx.park(maxi(MAP, maxi(AT.y + d.box.end.y, AT.x + d.box.end.x) + 4), BASE)
	var placed: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, BASE, 0))
	if not placed.ok:
		print("CAP %s does not place: %s %s" % [d.id, placed.error, placed.data])
		return null
	var r: Ride = park.rides.ride(int(placed.data["id"]))
	if not (placed.data["skipped"] as Array).is_empty():
		print("CAP %s gates left out: %s" % [d.id, placed.data["skipped"]])
	# The queue runs west from the entrance (one tile west of the station's
	# second tile), the exit path from the exit, both to a path along x - 10.
	var queue: Array = []
	for x: int in range(AT.x - 9, AT.x - 1):
		queue.append([x, AT.y - 1, BASE, -1])
	var exit_path: Array = []
	for x: int in range(AT.x - 2, AT.x - 10, -1):
		exit_path.append([x, AT.y - 4, BASE, -1])
	var walk: Array = []
	for y: int in range(AT.y - 8, AT.y + 4):
		walk.append([AT.x - 10, y, BASE, -1])
	for stroke: Array in [[walk, PathNode.KIND_PATH], [exit_path, PathNode.KIND_PATH], [queue, PathNode.KIND_QUEUE]]:
		var res: CommandResult = park.execute(WorldArea.path_place(stroke[0], stroke[1], "paved"))
		if not res.ok:
			print("CAP %s path refused: %s %s" % [d.id, res.error, res.data])
	var test: CommandResult = park.execute(RideArea.ride_test(r.id, false))
	if not test.ok:
		print("CAP %s test refused: %s" % [d.id, test.error])
	var n: int = 0
	while n < 20000 and r.state == Ride.State.TESTING:
		park.tick()
		n += 1
	print("CAP %s: E %.2f I %.2f N %.2f fail '%s' %s" % [d.id, r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.test_fail, r.why])
	# Run it again with riders, so the trains are out on the track.
	park.execute(RideArea.ride_test(r.id, false))
	_riders(r)
	for f: int in 500:
		park.tick()
	# What building cost would float over the shot as money text.
	park.events.drain()
	return r


func _show(r: Ride) -> void:
	if view != null:
		view.queue_free()
		await process_frame
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = true
	# Midday, so the light is the same in every shot.
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 3000
	view.set_night(0.0, 0)
	await _frames(2)


## From the game's camera angle, framed on the whole ride and its queue,
## turned by turn radians about the vertical (PI: from the other side).
func _overview(r: Ride, turn: float = 0.0) -> void:
	var b: Basis = Basis(Vector3.UP, turn) * view.camera().camera().global_transform.basis
	var pts: PackedVector3Array = _points(r.track)
	pts.append(Vector3((AT.x - 10) * World.TILE, BASE, AT.y * World.TILE))
	var lo: Vector2 = Vector2.INF
	var hi: Vector2 = -Vector2.INF
	var depth: float = -INF
	for p: Vector3 in pts:
		var s: Vector2 = Vector2(p.dot(b.x), p.dot(b.y))
		lo = lo.min(s)
		hi = hi.max(s)
		depth = maxf(depth, p.dot(b.z))
	var size: Vector2 = root.get_viewport().get_visible_rect().size
	var aspect: float = size.x / maxf(1.0, size.y)
	var mid: Vector2 = (lo + hi) * 0.5
	var cam: Camera3D = _camera()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(hi.y - lo.y, (hi.x - lo.x) / aspect) * 1.12 + 4.0
	cam.global_transform = Transform3D(b, b.x * mid.x + b.y * mid.y + b.z * (depth + 300.0))
	cam.make_current()
	await _frames(3, false)


## From the ground south west of the ride's highest point, as far off as
## the ride is tall, looking at the ride's middle a little up.
func _low(r: Ride) -> void:
	var pts: PackedVector3Array = _points(r.track)
	var top: Vector3 = pts[0]
	var lo: Vector3 = pts[0]
	var hi: Vector3 = pts[0]
	for p: Vector3 in pts:
		if p.y > top.y:
			top = p
		lo = lo.min(p)
		hi = hi.max(p)
	var mid: Vector3 = (lo + hi) * 0.5
	var cam: Camera3D = _camera()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 62.0
	var tall: float = maxf(12.0, top.y - float(BASE))
	var eye: Vector3 = Vector3(lo.x, float(BASE) + 1.7, hi.z) + Vector3(-0.6, 0.0, 0.8).normalized() * tall * 0.6
	cam.global_transform = Transform3D(Basis(), eye)
	cam.look_at(Vector3(mid.x, float(BASE) + tall * 0.4, mid.z), Vector3.UP)
	cam.make_current()
	await _frames(3, false)


## Close to the spot where track passes highest over other track, to show
## the supports beside the lower track. False when nothing crosses.
func _close(r: Ride) -> bool:
	var best: float = 2.5
	var at: Vector3 = Vector3.ZERO
	var low: Vector3 = Vector3.ZERO
	var segs: Array[TrackSegment] = r.track.segments
	for i: int in segs.size():
		for k: int in 4:
			var p: Vector3 = segs[i].frame_at(segs[i].length * (float(k) + 0.5) * 0.25).origin
			for j: int in segs.size():
				if absi(j - i) < 2:
					continue
				for m: int in 4:
					var q: Vector3 = segs[j].frame_at(segs[j].length * (float(m) + 0.5) * 0.25).origin
					if Vector2(p.x - q.x, p.z - q.z).length() < 2.5 and p.y - q.y > best:
						best = p.y - q.y
						at = p
						low = q
	if best <= 2.5:
		return false
	var mid: Vector3 = (at + low) * 0.5
	var cam: Camera3D = _camera()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 55.0
	var away: float = maxf(14.0, best * 1.6)
	cam.global_transform = Transform3D(Basis(), mid + Vector3(-0.7, 0.35, 0.62).normalized() * away)
	cam.look_at(mid, Vector3.UP)
	cam.make_current()
	return true


## Near the highest of the curves that lean furthest (leaning curves to bank
## 2), from ahead of its middle and outside the turn, a little above the
## rail, so the lean shows as a tilt, once a train has just run through it
## on a new lap with riders. False when the ride has no such curve.
func _lean(r: Ride) -> bool:
	var segs: Array[TrackSegment] = r.track.segments
	var pick: int = -1
	for i: int in segs.size():
		if segs[i].piece.begins_with("lean_curve_") and segs[i].piece.ends_with("_b2") and (pick < 0 or segs[i].top > segs[pick].top + 0.01):
			pick = i
	if pick < 0:
		return false
	var n: int = 0
	while n < 20000 and r.state == Ride.State.TESTING:
		park.tick()
		n += 1
	park.execute(RideArea.ride_test(r.id, false))
	_riders(r)
	# The front just out of the curve, so the cars behind it are in it.
	var after: int = (pick + 1) % segs.size()
	for k: int in 6000:
		var there: bool = false
		for tr: TrackTrain in r.track.trains:
			there = there or (tr.dispatched and tr.front_seg == after)
		if there:
			break
		park.tick()
	var seg: TrackSegment = segs[pick]
	var a: Vector3 = seg.frame_at(0.0).origin
	var m: Vector3 = seg.frame_at(seg.length * 0.5).origin
	var e: Vector3 = seg.frame_at(seg.length).origin
	# The middle of the curve lies outside the line between its ends.
	var out: Vector3 = m - (a + e) * 0.5
	out.y = 0.0
	out = out.normalized() if out.length() > 0.01 else Vector3(-0.7, 0.0, 0.6).normalized()
	var ahead: Vector3 = seg.frame_at(seg.length * 0.5 + 1.0).origin - seg.frame_at(seg.length * 0.5 - 1.0).origin
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.01 else Vector3.FORWARD
	var cam: Camera3D = _camera()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 50.0
	cam.global_transform = Transform3D(Basis(), m + (ahead * 0.85 + out * 0.5).normalized() * 14.0 + Vector3.UP * 2.5)
	cam.look_at(m + Vector3.UP * 0.8, Vector3.UP)
	cam.make_current()
	await _frames(3, false)
	return true


var _cam: Camera3D


func _camera() -> Camera3D:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 900.0
		root.add_child(_cam)
	return _cam


## Points along the center line, three a piece.
func _points(track: TrackRide) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for seg: TrackSegment in track.segments:
		for k: int in 3:
			out.append(seg.frame_at(seg.length * float(k) * 0.5).origin)
	return out


## Guests in every seat. They are riding, so the crowd does not draw them.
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


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir + name + ".png"))
	# What the frame cost, to compare support changes.
	print("CAP saved %s: %d triangles, %d draw calls, %d objects" % [name,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])


func _frames(n: int, tick: bool = true) -> void:
	for f: int in n:
		if tick:
			park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame


## The shots tiled into sheets in the order of the designs test's list:
## the typical designs and the examples, the ambitious ones, and the low
## views.
func _sheets(lib: DefLibrary) -> void:
	var typical: PackedStringArray = PackedStringArray()
	var ambitious: PackedStringArray = PackedStringArray()
	var low: PackedStringArray = PackedStringArray()
	# Every design on one sheet, the two of each type side by side.
	var all: PackedStringArray = PackedStringArray()
	for row: Array in Designs.TYPES:
		typical.append(str(row[1]))
		ambitious.append(str(row[2]))
		all.append(str(row[1]))
		all.append(str(row[2]))
	typical.append_array(Designs.EXAMPLES)
	all.append_array(Designs.EXAMPLES)
	for id: String in lib.design_ids():
		if FileAccess.file_exists(ProjectSettings.globalize_path(out_dir + id + "_low.png")):
			low.append(id + "_low")
	_sheet("sheet_typical", typical, CELL, 4)
	_sheet("sheet_ambitious", ambitious, CELL, 4)
	_sheet("sheet_low", low, LOW_CELL, 3)
	_sheet("sheet_all", all, CELL, 6)


func _sheet(name: String, shots: PackedStringArray, cell: Vector2i, across: int) -> void:
	if shots.is_empty():
		return
	var rows: int = ceili(float(shots.size()) / float(across))
	var sheet: Image = Image.create_empty(cell.x * across, cell.y * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in shots.size():
		var path: String = ProjectSettings.globalize_path(out_dir + shots[i] + ".png")
		if not FileAccess.file_exists(path):
			continue
		var img: Image = Image.load_from_file(path)
		img.convert(Image.FORMAT_RGB8)
		img.resize(cell.x - 4, cell.y - 4, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % across) * cell.x + 2, (i / across) * cell.y + 2))
	sheet.save_png(ProjectSettings.globalize_path(out_dir + name + ".png"))
	print("CAP saved ", name)
