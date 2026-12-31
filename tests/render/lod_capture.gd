# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The scenery zoom levels side by side at phone pixels: for each item a row
## of near, middle and far copies (as the scenery view makes them), seen at
## the out zoom and the start zoom, then blown up 3 times so the pixels show.
## Needs a window. From the repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 640x400 -s res://tests/render/lod_capture.gd -- tag=x
## Writes docs/art/bench/lod_<zoom>_<tag>.png.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const OUT: String = "res://docs/art/bench/"
const ITEMS: Array[String] = ["flower_bed", "rose_bed", "planter", "fair_tree_ball", "fair_tree_cone", "bush_round", "tree_maple", "castle_poplar", "pirate_palm", "rock_small"]
const ZOOMS: Array = [["out", 8.0], ["start", 24.0]]

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	var park: Park = Fx.park(48)
	var lib: DefLibrary = park.defs
	var sub: SubViewport = SubViewport.new()
	sub.size = Vector2i(900, 520)
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.msaa_3d = root.msaa_3d
	root.add_child(sub)
	var view: ParkView = ParkView.new()
	sub.add_child(view)
	view.show_park(park)
	view.set_night(0.0, 0)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.px_per_dp = 2.33
	rig.camera().make_current()
	var center: Vector3 = Vector3(24.0 * World.TILE, 0.0, 24.0 * World.TILE)
	var root3: Node3D = Node3D.new()
	view.add_child(root3)
	for i: int in ITEMS.size():
		var def: SceneryDef = lib.scenery_item(ITEMS[i])
		if def == null:
			continue
		var sways: bool = ["tree", "plant", "garden"].has(str(def.model_params.get("piece", "")))
		var key: String = def.model + "|" + JSON.stringify(def.model_params, "", true)
		var g: Object = view.scenery._make_group(key, def.model, def.model_params, Vector3(3.0, maxf(float(def.clearance) * 0.8, 1.0), 3.0), sways)
		view.scenery.finish_pending()
		var meshes: Array = [g.near, g.mid, g.tiny]
		for level: int in 3:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = meshes[level]
			mi.material_override = g.mmi.material_override
			# Items along the screen's x, levels down the screen.
			var across: Vector3 = Vector3(1, 0, -1).normalized() * (float(i) - 4.5) * 5.0
			var down: Vector3 = Vector3(1, 0, 1).normalized() * (float(level) - 1.0) * 7.0
			mi.position = center + across + down
			root3.add_child(mi)
	view.scenery.visible = false
	for z: Array in ZOOMS:
		rig.set_zoom(float(z[1]))
		rig.focus_on(center, true)
		for f: int in 8:
			view.update_view(0.0, [], 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = sub.get_texture().get_image()
		if str(z[0]) == "out":
			img = img.get_region(Rect2i(450 - 200, 260 - 90, 400, 180))
			img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
		img.save_png(ProjectSettings.globalize_path(OUT + "lod_%s_%s.png" % [z[0], str(args.get("tag", "x"))]))
	quit(0)
