# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The 3D pictures of every built-in design (UiThumbs.design_texture()), on
## card backgrounds at the size a card shows them on the test phone (160 by
## 110 dp at 2.6 px a dp), in one sheet. Prints the longest main thread step,
## the longest time a picture took and the slowest frame, then makes 60 more
## pictures with the cache cleared and prints the memory before and after.
## Needs a window:
##     bash scripts/gpu.sh 200 --path . --resolution 960x600 -s res://tests/render/design_cards.gd -- out=<folder> [ids=a,b]

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const CARD: Vector2i = Vector2i(416, 286)
const COLS: int = 6

var out: String = "user://design_cards/"
## Rounds of 60 pictures for the memory check (rounds=).
var rounds: int = 1
var holder: Node
var slowest_frame_us: int = 0
## The slowest frame of each picture, in order.
var frames_us: PackedInt32Array = PackedInt32Array()
var phases: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	var only: PackedStringArray = PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
			if not out.ends_with("/"):
				out += "/"
		if a.begins_with("rounds="):
			rounds = int(a.substr(7))
		if a.begins_with("ids="):
			only = a.substr(4).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_run.call_deferred(only)


func _run(only: PackedStringArray) -> void:
	var lib: DefLibrary = ParkSetup.library()
	holder = Node.new()
	root.add_child(holder)
	var ids: Array = lib.designs.keys()
	ids.sort()
	var designs: Array[TrackDesign] = []
	for id: Variant in ids:
		if only.is_empty() or only.has(str(id)):
			designs.append(lib.designs[id])
	# In the game the park's own materials have compiled the model shader by
	# the time a list opens; here it is compiled first, and timed apart.
	var tm: int = Time.get_ticks_usec()
	UiThumbs.day_material()
	print("CARDS model shader made first: %.1f ms" % ((Time.get_ticks_usec() - tm) / 1000.0))
	# The stage's own shader is made the first time a card draws, once.
	tm = Time.get_ticks_usec()
	UiThumbs._stage_material()
	print("CARDS stage shader made first: %.1f ms" % ((Time.get_ticks_usec() - tm) / 1000.0))
	await _frames(5)
	var tiles: Array[Image] = []
	for d: TrackDesign in designs:
		var tex: Texture2D = await _picture(d)
		var card: Image = Image.create(CARD.x, CARD.y, false, Image.FORMAT_RGBA8)
		card.fill(Color("d3f6e8"))
		if tex != null:
			var img: Image = tex.get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(CARD.x, int(float(CARD.x) * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
			card.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(0, (CARD.y - img.get_height()) / 2))
		else:
			print("CARDS no picture: ", d.id, " ", d.problem)
		tiles.append(card)
	@warning_ignore("integer_division")
	var rows: int = (tiles.size() + COLS - 1) / COLS
	var sheet: Image = Image.create(COLS * (CARD.x + 6), maxi(1, rows) * (CARD.y + 6), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.15, 0.15, 0.18))
	for i: int in tiles.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, CARD), Vector2i((i % COLS) * (CARD.x + 6), (i / COLS) * (CARD.y + 6)))
	sheet.save_png(ProjectSettings.globalize_path(out + "design_cards.png"))
	print("CARDS %d pictures, longest main thread step %.1f ms, longest picture %.0f ms, slowest frame %.1f ms" % [UiThumbs.designs_drawn, UiThumbs.design_main_us_most / 1000.0, UiThumbs.design_total_us_most / 1000.0, slowest_frame_us / 1000.0])
	print("CARDS sheet ", out + "design_cards.png")
	print("CARDS main thread parts, longest: ", UiThumbs.design_step_us)
	var ms: Array = []
	for us: int in frames_us.slice(0, designs.size()):
		ms.append(snappedf(us / 1000.0, 0.1))
	print("CARDS slowest frame of each picture, ms: ", ms)
	print("CARDS slow frames, phase before: ", phases)
	# Sixty more with the cache cleared: memory goes back.
	UiThumbs.cache.clear()
	await _frames(10)
	print("CARDS memory before: static %.1f MB, video %.1f MB, objects %d, resources %d" % _memory())
	for r: int in rounds:
		for k: int in 60:
			await _picture(designs[k % designs.size()])
			UiThumbs.cache.clear()
		await _frames(10)
		print("CARDS memory after %d more pictures: static %.1f MB, video %.1f MB, objects %d, resources %d" % ([60 * (r + 1)] + _memory()))
	quit(0)


## Asks every frame, like a card in view, until the picture comes.
func _picture(d: TrackDesign) -> Texture2D:
	var key: String = UiThumbs.design_key(d)
	frames_us.append(0)
	for f: int in 600:
		var tex: Texture2D = UiThumbs.design_texture(holder, d, key)
		if tex != null or UiThumbs.failed.has(key):
			return tex
		var t: int = Time.get_ticks_usec()
		var sv: UiThumbs = UiThumbs._instance
		var phase: String = "none" if sv == null else ("build" if sv._task != -1 else ("due" if sv._design_due else ("busy" if sv._busy else "idle")))
		await process_frame
		if Time.get_ticks_usec() - t > 25000 and phases.size() < 12:
			phases.append("%s %d %.1f" % [phase, f, (Time.get_ticks_usec() - t) / 1000.0])
		slowest_frame_us = maxi(slowest_frame_us, Time.get_ticks_usec() - t)
		frames_us[frames_us.size() - 1] = maxi(frames_us[frames_us.size() - 1], Time.get_ticks_usec() - t)
	return null


func _frames(n: int) -> void:
	for f: int in n:
		await process_frame


func _memory() -> Array:
	return [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))]
