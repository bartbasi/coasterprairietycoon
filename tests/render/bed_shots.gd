# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Before and after pictures of the shadow copies of flower beds, rose beds
## and the fair's clipped trees (SceneryView.LEAN_SHADOW), at zoom 24, 34 and
## 64, by day and in the low evening sun. Three pictures a case: before (the
## merged copies), lean (each model's own shadow copy) and beds casting
## nothing (the trees lean). Prints how far each differs from before. One
## sheet. Needs a window:
##     bash scripts/gpu.sh 400 --path . --resolution 960x600 -s res://tests/render/bed_shots.gd -- out=<folder>

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const SceneryView = preload("res://src/render/scenery_view.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
const ZOOMS: Array[float] = [24.0, 34.0, 64.0]
const BEDS: Array[String] = ["flower_bed", "rose_bed"]
const W: int = 400
const H: int = 250

var park: Park
var view: ParkView
var out: String = "user://bed_shots/"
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
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = true
	view.camera().px_per_dp = 2.0
	for evening: bool in [false, true]:
		_set_time(evening)
		for zoom: float in ZOOMS:
			var rig: CameraRig = view.camera()
			rig.camera().make_current()
			rig.set_zoom(zoom)
			rig.focus_on(Vector3(24 * World.TILE + 2.0, 0.0, 24 * World.TILE + 2.0), true)
			await _frames(120)
			view.scenery.finish_pending()
			var shots: Array[Image] = []
			for look: String in ["before", "lean", "none"]:
				_use(look)
				await _frames(8)
				shots.append(await _grab("%s_%d_%s" % ["evening" if evening else "day", int(zoom), look]))
			for k: int in [1, 2]:
				print("BEDS %s zoom %d %s: mean difference %.5f, most %.3f" % ["evening" if evening else "day", int(zoom), ["", "lean", "none"][k], _diff(shots[0], shots[k]), _most(shots[0], shots[k])])
	_sheet()
	quit(0)


## Rows of flower beds, rose beds and both clipped trees, with a path
## between them.
func _lay_out() -> void:
	var rows: Array[String] = ["flower_bed", "fair_tree_ball", "rose_bed", "fair_tree_cone", "flower_bed", "rose_bed"]
	for i: int in rows.size():
		var y: int = 20 + i
		for x: int in range(16, 32):
			if x == 23:
				continue
			park.execute(WorldArea.scenery_place(rows[i], x, y, 0))
	var list: Array = []
	for y: int in range(18, 28):
		list.append(WorldArea.ground_tile(park.world, Vector2i(23, y)))
	park.execute(WorldArea.path_place(list, PathNode.KIND_PATH, "paved"))


## Sets every group's shadow meshes for one look and applies them.
func _use(look: String) -> void:
	var sv: Node = view.scenery
	for key: String in sv._groups:
		var g: Variant = sv._groups[key]
		if not ["flower_bed", "rose_bed", "fair_tree_ball", "fair_tree_cone"].has(g.model_id):
			continue
		var rough: ArrayMesh = SceneryView.copy_of(g.near, "rough", g.params)
		if look == "before":
			g.fine = MeshFar.cluster(g.near, SceneryView.NEAR_SHADOW_CELL)
			g.rough = rough
			continue
		var params: Dictionary = (g.params as Dictionary).duplicate()
		params["shadow"] = true
		var lean: ArrayMesh = (sv.models.get_model(g.model_id, params, g.size) as ModelResult).mesh
		g.fine = lean
		g.rough = lean if MeshFar.triangles(lean) < MeshFar.triangles(rough) else rough
		if look == "none" and BEDS.has(g.model_id):
			g.fine = ArrayMesh.new()
			g.rough = g.fine
			g.blob = g.fine
	sv._apply_level()
	sv._dirty = true


func _set_time(evening: bool) -> void:
	var cycle: int = DayNight.CYCLE_TICKS
	var base: int = park.clock.tick - park.clock.tick % cycle + cycle
	var want: int = base + 3000
	if evening:
		# The low sun before dusk: about a quarter of the way to dark.
		for t: int in range(0, cycle, 20):
			if DayNight.darkness(base + t) >= 0.25:
				want = base + t
				break
	park.clock.tick = want
	print("BEDS ", "evening" if evening else "day", " darkness %.2f sun %.1f degrees" % [DayNight.darkness(want), ModelStyle.sun_elevation_at(DayNight.darkness(want))])


func _frames(n: int) -> void:
	for f: int in n:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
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


## Three a row: before, lean, beds casting nothing.
func _sheet() -> void:
	var cols: int = 3
	@warning_ignore("integer_division")
	var rows: int = (tiles.size() + cols - 1) / cols
	var sheet: Image = Image.create(cols * (W + 4), rows * (H + 4), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in tiles.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(tiles[i], Rect2i(0, 0, W, H), Vector2i((i % cols) * (W + 4), (i / cols) * (H + 4)))
	sheet.save_png(ProjectSettings.globalize_path(out + "bed_sheet.png"))
	print("BEDS sheet ", out + "bed_sheet.png")
