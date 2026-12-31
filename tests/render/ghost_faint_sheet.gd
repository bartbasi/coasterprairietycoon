# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A sheet of track ghosts normal, faint (GhostView.set_faint()), refused and
## refused and faint, for a white and a dark track, on grass, on sand and on
## snow, at zoom 20. One row a ground and track, one column a look. Needs a
## window:
##     bash scripts/gpu.sh 240 --path . --resolution 960x600 -s res://tests/render/ghost_faint_sheet.gd -- out=<folder>

const Looks = preload("res://src/models/trains/registry.gd")
const TILE_SIZE: Vector2i = Vector2i(400, 260)
## Station tiles: one on grass, one on the sand half.
const ON_GRASS: Vector2i = Vector2i(24, 40)
const ON_SAND: Vector2i = Vector2i(88, 40)
const SAND_FROM_X: int = 64

var out_dir: String = "user://ghost/"
var park: Park
var view: ParkView


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 7)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 128, "terrain": "flat", "seed": 3}))
	var w: World = park.world
	for y: int in w.height:
		for x: int in range(SAND_FROM_X, w.width):
			w.paint[y * w.width + x] = 2
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.ghosts.wait_for_tracks = true
	_run.call_deferred(lib)


func _run(lib: DefLibrary) -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(20.0)
	var tiles: Array[Image] = []
	for ground: String in ["grass", "sand", "snow"]:
		park.weather.climate = "temperate"
		park.weather.kind = Weather.Kind.LIGHT_RAIN if ground == "snow" else Weather.Kind.SUNNY
		park.weather.temperature = -3 if ground == "snow" else 18
		for pick: Array in _picks(lib):
			var design: TrackDesign = pick[1]
			var at: Vector2i = ON_SAND if ground == "sand" else ON_GRASS
			var all: Array[TrackSegment] = DesignTool.plan(design, at, park.world.tile_low(at), 0)
			var segs: Array[TrackSegment] = []
			@warning_ignore("integer_division")
			for i: int in range(all.size() / 2, all.size()):
				if all[i].flags & TrackSegment.FLAG_STATION == 0:
					segs.append(all[i])
			var mid: Vector3 = Vector3.ZERO
			for s: TrackSegment in segs:
				mid += s.frame_at(s.length * 0.5).origin
			rig.focus_on(mid / float(maxi(1, segs.size())), true)
			for look: Array in [[true, false], [true, true], [false, false], [false, true]]:
				view.clear_ghost()
				for f: int in 200 if ground == "snow" else 8:
					# The weather fades in over game time: the park runs.
					park.weather.kind = Weather.Kind.LIGHT_RAIN if ground == "snow" else Weather.Kind.SUNNY
					park.weather.temperature = -3 if ground == "snow" else 18
					if ground == "snow":
						park.tick()
					view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
					view.show_ghost_track(segs, bool(look[0]), design.ride_def)
					view.set_ghost_faint(bool(look[1]))
					await process_frame
				await RenderingServer.frame_post_draw
				var img: Image = root.get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				var c: Vector2i = img.get_size() / 2 - TILE_SIZE / 2
				tiles.append(img.get_region(Rect2i(c, TILE_SIZE)))
			print("FAINT ", ground, " ", pick[0], ": ", design.id)
	var cols: int = 4
	@warning_ignore("integer_division")
	var rows: int = (tiles.size() + cols - 1) / cols
	var sheet: Image = Image.create(cols * (TILE_SIZE.x + 4), maxi(1, rows) * (TILE_SIZE.y + 4), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.12))
	for i: int in tiles.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, TILE_SIZE), Vector2i((i % cols) * (TILE_SIZE.x + 4), (i / cols) * (TILE_SIZE.y + 4)))
	var path: String = out_dir + "ghost_faint.png"
	sheet.save_png(ProjectSettings.globalize_path(path))
	print("FAINT sheet ", path)
	quit(0)


## The whitest and the darkest track among the full circuit designs, in
## their look's own colors: [name, design].
func _picks(lib: DefLibrary) -> Array:
	var ids: Array = lib.designs.keys()
	ids.sort()
	var best: Dictionary = {}
	for id: Variant in ids:
		var d: TrackDesign = lib.designs[id]
		if d.ride_def == null or not PaintPalette.is_default(d.paint) or d.front.size() + d.back.size() < 20:
			continue
		var rail: Color = Looks.resolve(d.ride_def).get("rail", Color.WHITE) as Color
		var scores: Dictionary = {"white": rail.get_luminance(), "dark": -rail.get_luminance()}
		for k: String in scores:
			if not best.has(k) or float(scores[k]) > float((best[k] as Array)[0]):
				best[k] = [float(scores[k]), d]
	var out: Array = []
	for k: String in ["white", "dark"]:
		if best.has(k):
			out.append([k, (best[k] as Array)[1]])
	return out
