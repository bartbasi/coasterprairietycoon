# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Before and after pictures of the path furniture's shadow copies
## (PathView.lean_things): rows of lamps, benches and bins, some broken, and
## a raised path on supports, at zoom 24, 34 and 64, by day and by night.
## Each pair: the things casting their own shadow on the left, the copy on
## the right. Prints how far each pair differs. One sheet. Needs a window:
##     bash scripts/gpu.sh 400 --path . --resolution 960x600 -s res://tests/render/furniture_shots.gd -- out=<folder>

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const PathView = preload("res://src/render/path_view.gd")
const ZOOMS: Array[float] = [24.0, 34.0, 64.0]
const ITEMS: PackedStringArray = ["lamp", "bench", "litter_bin"]
const W: int = 480
const H: int = 300

var park: Park
var view: ParkView
var out: String = "user://furniture_shots/"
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
	park = Fx.park(64, 4)
	_lay_out()
	PathView.lean_things = true
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = true
	view.camera().px_per_dp = 2.0
	for night: bool in [false, true]:
		_set_time(night)
		for zoom: float in ZOOMS:
			var rig: CameraRig = view.camera()
			rig.camera().make_current()
			rig.set_zoom(zoom)
			rig.focus_on(Vector3(24 * World.TILE + 2.0, 4.0, 23 * World.TILE + 2.0), true)
			# The shadow's reach follows the zoom over a second or so.
			await _frames(120)
			var pair: Array[Image] = []
			for lean: bool in [false, true]:
				PathView.lean_things = lean
				view.paths.redraw_all()
				await _frames(8)
				pair.append(await _grab("%s_%d_%s" % ["night" if night else "day", int(zoom), "after" if lean else "before"]))
			print("FURNITURE %s zoom %d: mean difference %.5f, most %.3f" % ["night" if night else "day", int(zoom), _diff(pair[0], pair[1]), _most(pair[0], pair[1])])
	_sheet()
	quit(0)


## Three rows of path with things on both sides, every fifth one broken, and
## a raised row on supports.
func _lay_out() -> void:
	var k: int = 0
	for y: int in [20, 22, 24]:
		var list: Array = []
		for x: int in range(16, 33):
			list.append(WorldArea.ground_tile(park.world, Vector2i(x, y)))
		park.execute(WorldArea.path_place(list, PathNode.KIND_PATH, "paved"))
		for x: int in range(16, 33):
			var n: PathNode = park.world.paths.nodes_at(Vector2i(x, y))[0]
			for e: int in [0, 2]:
				if park.execute(WorldArea.item_place(n.id, e, ITEMS[k % ITEMS.size()])).ok and k % 5 == 4:
					n.item_broken[e] = 1
				k += 1
	var raised: Array = []
	for x: int in range(18, 30):
		raised.append([x, 26, 9, -1])
	var res: CommandResult = park.execute(WorldArea.path_place(raised, PathNode.KIND_PATH, "paved"))
	if not res.ok:
		print("FURNITURE no raised row: ", res.error)
	else:
		for x: int in range(18, 30, 2):
			var n: PathNode = park.world.paths.nodes_at(Vector2i(x, 26))[0]
			park.execute(WorldArea.item_place(n.id, 2, "lamp"))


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
		# Clear sky: passing weather would change the shadows' strength
		# between the two pictures of a pair.
		view.lighting.set_weather(0.0, 0.0)
		await process_frame


func _grab(label: String) -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(ProjectSettings.globalize_path(out + "%02d_%s.png" % [tiles.size(), label]))
	var small: Image = img.duplicate() as Image
	small.resize(W, H)
	tiles.append(small)
	print("FURNITURE ", label)
	return img


## Mean difference of the two pictures over all channels, 0 to 1.
func _diff(a: Image, b: Image) -> float:
	var sum: float = 0.0
	var count: int = 0
	for y: int in range(0, a.get_height(), 2):
		for x: int in range(0, a.get_width(), 2):
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			sum += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			count += 3
	return sum / float(maxi(count, 1))


## The biggest difference of one pixel, over its channels.
func _most(a: Image, b: Image) -> float:
	var most: float = 0.0
	for y: int in range(0, a.get_height(), 2):
		for x: int in range(0, a.get_width(), 2):
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			most = maxf(most, maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))))
	return most


## Pairs side by side, two pairs a row: before left, after right.
func _sheet() -> void:
	var cols: int = 4
	@warning_ignore("integer_division")
	var rows: int = (tiles.size() + cols - 1) / cols
	var sheet: Image = Image.create(cols * W + 24, rows * (H + 4), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in tiles.size():
		var col: int = i % cols
		var gap: int = 24 if col >= 2 else 0
		@warning_ignore("integer_division")
		sheet.blit_rect(tiles[i], Rect2i(0, 0, W, H), Vector2i(col * W + gap, (i / cols) * (H + 4)))
	sheet.save_png(ProjectSettings.globalize_path(out + "furniture_sheet.png"))
	print("FURNITURE sheet ", out + "furniture_sheet.png")
