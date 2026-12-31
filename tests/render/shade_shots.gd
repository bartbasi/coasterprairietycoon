# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Before and after pictures of the tracks' lean shadow copies
## (TrackView.lean_shadows): a steel, a wooden and an inverted coaster from
## data/designs, each at the start zoom and close, by day and in the low
## evening sun. Each pair: the full meshes casting on the left, the lean
## copy on the right. One sheet. Needs a window:
##     bash scripts/gpu.sh 400 --path . --resolution 960x600 -s res://tests/render/shade_shots.gd -- out=<folder>

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackView = preload("res://src/render/track_view.gd")
const DESIGNS_ALL: PackedStringArray = ["looping_coaster_ribbon_loops", "wooden_coaster_splinter_ridge", "inverted_coaster_night_owl"]
var DESIGNS: PackedStringArray = DESIGNS_ALL
const ZOOMS: Array[float] = [34.0, 64.0]
const W: int = 480
const H: int = 300

var park: Park
var view: ParkView
var out: String = "user://shade_shots/"
var tiles: Array[Image] = []
## quick=1: only the close day pair, for tuning.
var quick: bool = false


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "quick=1":
			quick = true
		if a.begins_with("only="):
			DESIGNS = a.substr(5).split(",")
		if a.begins_with("out="):
			out = a.substr(4)
			if not out.ends_with("/"):
				out += "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = Fx.library()
	for id: String in DESIGNS:
		park = Fx.park(128, 4)
		var placed: CommandResult = park.execute(DesignArea.design_place((lib.designs[id] as TrackDesign).to_dict(), 40, 60, 4, 0))
		if not placed.ok:
			print("SHADOWS %s does not place: %s" % [id, placed.error])
			continue
		var r: Ride = park.rides.ride(int(placed.data["id"]))
		TrackView.lean_shadows = true
		view = ParkView.new()
		root.add_child(view)
		view.show_park(park)
		view.camera().reduce_motion = true
		view.camera().px_per_dp = 1.0
		for evening: bool in ([false] if quick else [false, true]):
			_set_time(evening)
			for zoom: float in ([ZOOMS[1]] if quick else ZOOMS):
				_aim(r, zoom)
				# The shadow's reach follows the zoom over a second or so.
				await _frames(false, 120)
				for lean: bool in [false, true]:
					_lean(lean)
					await _frames(lean, 8)
					await _grab("%s_%s_%d_%s" % [id.get_slice("_coaster", 0), "evening" if evening else "day", int(zoom), "after" if lean else "before"])
		view.queue_free()
		await process_frame
	_sheet()
	quit(0)


func _set_time(evening: bool) -> void:
	var cycle: int = DayNight.CYCLE_TICKS
	var base: int = park.clock.tick - park.clock.tick % cycle + cycle
	var want: int = base + 3000
	if evening:
		for t: int in range(0, cycle, 50):
			if DayNight.darkness(base + t) >= 0.25:
				want = base + t
				break
	park.clock.tick = want


## The camera on the ride's middle, the lift hill side, at a zoom.
func _aim(r: Ride, zoom: float) -> void:
	var rig: CameraRig = view.camera()
	rig.camera().make_current()
	rig.set_zoom(zoom)
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = -lo
	var top: Vector3 = Vector3.ZERO
	for seg: TrackSegment in r.track.segments:
		var p: Vector3 = seg.position_at(seg.length * 0.5)
		lo = lo.min(p)
		hi = hi.max(p)
		if p.y > top.y:
			top = p
	var at: Vector3 = (lo + hi) * 0.5 if zoom < 40.0 else top.lerp((lo + hi) * 0.5, 0.35)
	rig.focus_on(Vector3(at.x, 0.0, at.z), true)


## Switches the lean copies on or off for every ride, as the view would.
func _lean(on: bool) -> void:
	TrackView.lean_shadows = on
	var tv: TrackView = view.tracks as TrackView
	if on:
		for id: int in tv._rides:
			if not tv._rides[id].shade_ready and not tv._shade_queue.has(id):
				tv._shade_queue.append(id)
				tv._rides[id].shade_wait = 0
	for id: int in tv._rides:
		tv._show_level(tv._rides[id])


## Frames until no shadow copy is waiting (when lean), then n more.
func _frames(lean: bool, n: int) -> void:
	var tv: TrackView = view.tracks as TrackView
	var guard: int = 0
	while lean and not tv._shade_queue.is_empty() and guard < 2000:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		view.lighting.set_weather(0.0, 0.0)
		await process_frame
		guard += 1
	for f: int in n:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		# Clear sky: passing weather would change the shadows' strength
		# between the two pictures of a pair.
		view.lighting.set_weather(0.0, 0.0)
		await process_frame


func _grab(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out + "%02d_%s.png" % [tiles.size(), label]))
	img.resize(W, H)
	img.convert(Image.FORMAT_RGBA8)
	tiles.append(img)
	print("SHADOWS ", label)


## Pairs side by side, two pairs a row: before left, after right.
func _sheet() -> void:
	var cols: int = 4
	var rows: int = (tiles.size() + cols - 1) / cols
	var sheet: Image = Image.create(cols * W + 24, rows * (H + 4), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in tiles.size():
		var col: int = i % cols
		var gap: int = 24 if col >= 2 else 0
		sheet.blit_rect(tiles[i], Rect2i(0, 0, W, H), Vector2i(col * W + gap, (i / cols) * (H + 4)))
	sheet.save_png(ProjectSettings.globalize_path(out + "shade_sheet.png"))
	print("SHADOWS sheet ", out + "shade_sheet.png")
