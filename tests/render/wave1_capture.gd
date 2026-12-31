# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the wave 1 looks (docs/design/FEATURES.md): a coaster's name
## sign over its entrance (F6), a sign with the player's words (F12), a
## mister spraying over a queue on a hot day (F10), and a fountain and a
## tree reacting to a tap (F11), by day and at night. Needs a window:
##     bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/render/wave1_capture.gd -- out=<folder>
## The text sign and the mister have no data yet: the sign borrows a prop
## with a "board" added, and the mister is set on a queue tile's edge
## directly, so the pictures show the drawing only.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var args: Dictionary = {}
var out_dir: String = "res://docs/art/beta/wave1/"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _put(park: Park, command: Dictionary) -> int:
	var r: CommandResult = park.execute(command)
	if r.ok:
		return 0
	print("WAVE refused ", command, " ", r.error)
	return 1


func _run() -> void:
	var park: Park = Fx.park(48)
	park.weather.climate = ""
	var ride: Ride = Fx.layout(park, 10, 20, 0, Fx.times("straight", 14))
	ride.name = "Night Owl Express"
	ride.entrance = Vector2i(12, 21)
	ride.entrance_dir = 2
	ride.paint = PackedInt32Array([-1, -1, -1, 13])
	var bad: int = 0
	# A queue south of the entrance with a mister on its east edge.
	var q: Array = []
	for y: int in range(22, 27):
		q.append(WorldArea.ground_tile(park.world, Vector2i(12, y)))
	bad += _put(park, WorldArea.path_place(q, PathNode.KIND_QUEUE, "paved"))
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		if n.tile == Vector2i(12, 24):
			while n.items.size() < 4:
				n.items.append("")
			n.items[1] = "queue_mister"
	park.weather.temperature = 29
	# A sign with words: a prop with a board on top.
	var prop: SceneryDef = park.defs.scenery_item("bridge_ruin")
	bad += _put(park, WorldArea.scenery_place("fountain_small", 16, 24, 0))
	bad += _put(park, WorldArea.scenery_place("candy_lollipop_tree", 16, 27, 0))
	var sign_def: String = "balloon_arch"
	var sd: SceneryDef = park.defs.scenery_item(sign_def)
	if sd != null:
		sd.model_params = sd.model_params.duplicate()
		sd.model_params["board"] = [3.4, 1.0, 3.4]
		bad += _put(park, WorldArea.scenery_place(sign_def, 8, 25, 0))
	print("WAVE refused ", bad, " prop ", prop != null)
	for id: int in park.world.scenery:
		var rec: Dictionary = park.world.scenery_item(id)
		if str(rec.get("def", "")) == sign_def:
			rec["text"] = "Coasters this way"
			rec["paint"] = [0, -1, -1, -1]
	park.events.drain()
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	ModelStyle.set_motion(0.0)
	view.terrain.finish_pending()
	view.scenery.finish_pending()
	view.camera().reduce_motion = true
	await process_frame
	var fountain: int = -1
	var tree: int = -1
	for id: int in park.world.scenery:
		var d: String = str(park.world.scenery_item(id).get("def", ""))
		if d == "fountain_small":
			fountain = id
		elif d == "candy_lollipop_tree":
			tree = id
	for when: String in ["day", "night"]:
		await _shot(park, view, "wave1_" + when, Vector2i(12, 24), float(args.get("zoom", "72")), when == "night", fountain, tree)
	view.queue_free()
	await process_frame
	quit(0)


func _shot(park: Park, view: ParkView, name: String, tile: Vector2i, zoom: float, night: bool, fountain: int, tree: int) -> void:
	var rig: CameraRig = view.camera()
	var focus: Vector3 = Vector3((tile.x + 0.5) * World.TILE, 0.0, (tile.y + 0.5) * World.TILE)
	focus.y = park.world.ground_at(focus.x, focus.z)
	var when: int = DayNight.NIGHT_START + 1500 if night else 2000
	park.clock.tick += posmod(when - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	rig.set_zoom(zoom)
	rig.focus_on(focus, true)
	for f: int in 30:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	print("WAVE taps ", view.poke_scenery(fountain), " ", view.poke_scenery(tree))
	for f: int in 24:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = out_dir + "%s.png" % name
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("WAVE saved ", path, " misters ", view.mist.mister_count(), " spraying ", view.mist.spraying())
	for f: int in 150:
		await process_frame
