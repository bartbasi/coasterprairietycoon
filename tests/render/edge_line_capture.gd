# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## One tiled picture of the line past the map edge at close, start and whole
## map zoom, next to the white fence of owned land. Needs a window. From the
## repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/edge_line_capture.gd

const OUT: String = "res://docs/art/beta/maps/edge_line_zooms.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, lib.scenarios.get("s14_sunken_garden_works"))
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 2000
	view.set_night(0.0, 0)
	var w: World = park.world
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	# The north west corner of the map, where the owned land's fence is near.
	var at: Vector3 = Vector3(10.0 * World.TILE, 0.0, 10.0 * World.TILE)
	at.y = w.ground_at(at.x, at.z)
	var tiles: Array[Image] = []
	for zoom: float in [110.0, 28.0, 8.0]:
		rig.set_zoom(zoom)
		rig.focus_on(at if zoom > 10.0 else Vector3(w.width * 2.0, at.y, w.height * 2.0), true)
		for f: int in 30:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		tiles.append(root.get_viewport().get_texture().get_image())
	var tw: int = tiles[0].get_width()
	var th: int = tiles[0].get_height()
	var out: Image = Image.create_empty(tw * 3, th, false, tiles[0].get_format())
	for i: int in 3:
		out.blit_rect(tiles[i], Rect2i(0, 0, tw, th), Vector2i(tw * i, 0))
	out.save_png(ProjectSettings.globalize_path(OUT))
	print("CAP saved ", OUT)
	quit(0)
