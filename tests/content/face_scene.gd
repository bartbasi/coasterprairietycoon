# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Tool, not a test: a park with a brick wall carrying face pieces (posters on
## both faces, an awning, neon signs), or a signpost with three rides. Needs a
## window:
##   bash scripts/gpu.sh 110 --path . --resolution 2000x1000 -s res://tests/content/face_scene.gd -- mode=walls|sign rot=0 night=0 cut=0 zoom=18 out=<png>

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _must(park: Park, cmd: Dictionary) -> void:
	var r: CommandResult = park.execute(cmd)
	if not r.ok:
		print("SCENE refused ", cmd.get("def", cmd.get("type", "")), " ", r.error)


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 5)
	park.world.setup(60, 50, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 60, 50), true)
	park.finance.add(park, "L01", 1000000000)
	var mode: String = str(args.get("mode", "walls"))
	var focus: Vector2 = Vector2(22.0, 20.0)
	if mode == "walls":
		# Two rows of wall facing each other 3 tiles apart, so a tile row
		# between them shows the south face of one and the north of the other.
		var ids: Array[String] = ["poster_fair", "poster_west", "poster_pirate", "poster_space", "poster_jungle", "poster_castle", "poster_spooky", "poster_candy"]
		for x: int in range(14, 30):
			_must(park, WorldArea.scenery_place_edge("wall_brick", x, 20, 0))
		for x2: int in range(14, 30):
			_must(park, WorldArea.scenery_place_edge("wall_brick", x2, 24, 0))
		# Row 20 north edges: face 0 toward tile row 20 (south side), face 1
		# toward row 19. Posters on one, neon on the other, the awning too.
		for i: int in 8:
			_must(park, WorldArea.scenery_place_face(ids[i], 14 + i, 20, 0, 0, 0))
			_must(park, WorldArea.scenery_place_face(ids[7 - i], 14 + i, 20, 0, 0, 1))
		var neon: Array[String] = ["neon_star", "neon_arrow", "neon_heart", "neon_bolt", "neon_rocket", "neon_icecream", "neon_note", "wall_awning"]
		for j: int in 8:
			_must(park, WorldArea.scenery_place_face(neon[j], 14 + j, 24, 0, 0, 0))
		focus = Vector2(22.0, 22.0)
	elif mode == "house":
		var posters: Array[String] = ["poster_fair", "poster_pirate", "poster_space", "poster_candy"]
		for k: int in 4:
			var x5: int = 20 + k
			_must(park, WorldArea.scenery_place_edge("wall_brick", x5, 20, 0))
			_must(park, WorldArea.scenery_place_edge("wall_brick", x5, 23, 2))
			_must(park, WorldArea.scenery_place_edge("wall_brick", 20, 20 + k, 3))
			_must(park, WorldArea.scenery_place_edge("wall_brick", 23, 20 + k, 1))
			_must(park, WorldArea.scenery_place_face(posters[k], x5, 20, 0, 0, 0))
			_must(park, WorldArea.scenery_place_face("neon_star" if k % 2 == 0 else "wall_awning", x5, 23, 2, 0, 1))
			_must(park, WorldArea.scenery_place_face(posters[3 - k], 20, 20 + k, 3, 0, 0))
			_must(park, WorldArea.scenery_place_face("poster_west", 23, 20 + k, 1, 0, 1))
		focus = Vector2(22.0, 22.0)
	else:
		var tiles: Array = []
		for x3: int in range(16, 30):
			tiles.append(WorldArea.ground_tile(park.world, Vector2i(x3, 22)))
		_must(park, WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
		var node: int = 0
		for n: PathNode in park.world.paths.nodes_at(Vector2i(22, 22)):
			node = n.id
		_must(park, WorldArea.item_place(node, 0, "signpost"))
		var spots: Array[Vector3i] = [Vector3i(12, 8, 0), Vector3i(36, 10, 0), Vector3i(24, 34, 0)]
		for s: Vector3i in spots:
			_must(park, RideArea.ride_place("carousel", s.x, s.y, s.z))
		for rid: int in park.rides.ids:
			var r: Ride = park.rides.ride(rid)
			r.state = Ride.State.OPEN
			r.entrance = r.tile + Vector2i(1, 4) if r.tile.y < 20 else r.tile + Vector2i(1, -1)
		focus = Vector2(22.0, 22.0)
	park.events.drain()
	if str(args.get("night", "0")) == "1":
		var pos: int = DayNight.position_at(park.clock.tick)
		park.clock.tick += posmod(9000 - pos, DayNight.CYCLE_TICKS)
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	ModelStyle.set_motion(0.0)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(float(args.get("zoom", "18")))
	for q: int in int(args.get("rot", "0")):
		rig.rotate_quarter(1)
	var f: Vector3 = Vector3(focus.x * World.TILE, 0.0, focus.y * World.TILE)
	f.y = park.world.ground_at(f.x, f.z)
	rig.focus_on(f, true)
	for i: int in 60:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		view.paths.update_litter()
		await process_frame
	if str(args.get("cut", "0")) == "1":
		view.set_see_inside(true)
		for k: int in 120:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
	await RenderingServer.frame_post_draw
	var path: String = str(args.get("out", "user://face.png"))
	root.get_viewport().get_texture().get_image().save_png(path)
	print("SCENE saved ", path)
	quit(0)
