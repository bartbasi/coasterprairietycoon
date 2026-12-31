# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the bins' fill looks: one path row with bins on both sides,
## from left to right two tiles each of empty, nearly full, full and broken,
## at zoom 34 and 64, by day and by night. One sheet. Needs a window:
##     bash scripts/gpu.sh 300 --path . --resolution 960x600 -s res://tests/render/bin_shots.gd -- out=<folder>

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const PathView = preload("res://src/render/path_view.gd")
const ZOOMS: Array[float] = [34.0, 64.0]
## zoom=<dp> instead: one zoom only (a closer look while working).
var zooms: Array[float] = ZOOMS
const ROW: int = 24
const W: int = 480
const H: int = 300

var park: Park
var view: ParkView
var out: String = "user://bin_shots/"
var tiles: Array[Image] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
			if not out.ends_with("/"):
				out += "/"
		if a.begins_with("zoom="):
			zooms = [float(a.substr(5))]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_run.call_deferred()


func _run() -> void:
	park = Fx.park(64, 4)
	_lay_out()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = true
	view.camera().px_per_dp = 2.0
	for night: bool in [false, true]:
		_set_time(night)
		for zoom: float in zooms:
			var rig: CameraRig = view.camera()
			rig.camera().make_current()
			rig.set_zoom(zoom)
			rig.focus_on(Vector3(24 * World.TILE, 4.0, ROW * World.TILE + 2.0), true)
			await _frames(120)
			await _grab("%s_%d" % ["night" if night else "day", int(zoom)])
	_sheet()
	quit(0)


## Eight path tiles from x 20, a bin on the north and south side of each:
## empty, nearly full, full, broken, two tiles each.
func _lay_out() -> void:
	var list: Array = []
	for x: int in range(18, 30):
		list.append(WorldArea.ground_tile(park.world, Vector2i(x, ROW)))
	park.execute(WorldArea.path_place(list, PathNode.KIND_PATH, "paved"))
	var fills: Array[int] = [0, PathView.BIN_NEARLY, PathNode.BIN_SIZE, PathNode.BIN_SIZE]
	for x: int in range(20, 28):
		var n: PathNode = park.world.paths.nodes_at(Vector2i(x, ROW))[0]
		@warning_ignore("integer_division")
		var state: int = (x - 20) / 2
		for e: int in [0, 2]:
			if not park.execute(WorldArea.item_place(n.id, e, "litter_bin")).ok:
				print("BINS no bin at ", x)
				continue
			n.item_fill[e] = fills[state]
			if state == 3:
				park.world.break_item(n.id, e)


func _set_time(night: bool) -> void:
	var cycle: int = DayNight.CYCLE_TICKS
	var base: int = park.clock.tick - park.clock.tick % cycle + cycle
	var want: int = base + 3000
	if night:
		for t: int in range(0, cycle, 50):
			if DayNight.darkness(base + t) >= 0.95:
				want = base + t
				break
	park.clock.tick = want


func _frames(n: int) -> void:
	for f: int in n:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		view.lighting.set_weather(0.0, 0.0)
		await process_frame


func _grab(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(ProjectSettings.globalize_path(out + "%02d_%s.png" % [tiles.size(), label]))
	var small: Image = img.duplicate() as Image
	small.resize(W, H)
	tiles.append(small)
	print("BINS ", label)


## Two a row: zoom 34 left, 64 right; day on top, night below.
func _sheet() -> void:
	var cols: int = 2
	@warning_ignore("integer_division")
	var rows: int = (tiles.size() + cols - 1) / cols
	var sheet: Image = Image.create(cols * (W + 4), rows * (H + 4), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in tiles.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(tiles[i], Rect2i(0, 0, W, H), Vector2i((i % cols) * (W + 4), (i / cols) * (H + 4)))
	sheet.save_png(ProjectSettings.globalize_path(out + "bins_sheet.png"))
	print("BINS sheet ", out + "bins_sheet.png")
