# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The marks of a build ghost side by side: a good tile, a refused tile, and
## trees that will go. Needs a window. From the repo root:
##   bash scripts/gpu.sh 300 --path . --resolution 1200x750 -s res://tests/content/clear_sheet.gd
## The picture goes to docs/art/beta/content/clear_marks.png.

var park: Park
var view: ParkView


func _initialize() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.world.setup(40, 40, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 40, 40), true)
	park.finance.add(park, "L01", 1000000)
	for x: int in [14, 15, 16]:
		park.execute(WorldArea.scenery_place("tree_birch" if x == 15 else "tree_maple", x, 20, 0))
	park.execute(WorldArea.scenery_place("tree_blossom", 15, 22, 0))
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


func _run() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(100.0)
	rig.focus_on(Vector3(15.5 * World.TILE, 0.0, 21.0 * World.TILE), true)
	view.set_night(0.0, 0)
	var doomed: Array[Vector2i] = [Vector2i(14, 20), Vector2i(15, 20), Vector2i(16, 20), Vector2i(15, 22)]
	view.show_clears(doomed)
	view.show_tiles([Vector2i(12, 21)] as Array[Vector2i], true)
	view.show_tiles([Vector2i(18, 21)] as Array[Vector2i], false)
	for i: int in 60:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/art/beta/content/"))
	img.save_png(ProjectSettings.globalize_path("res://docs/art/beta/content/clear_marks.png"))
	print("PARK saved clear_marks")
	quit(0)
