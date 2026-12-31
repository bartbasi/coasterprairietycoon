# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the chalkboard of today's special (FEATURES F22): one stall of
## each body shape, each made the special in turn, by day and at night, at the
## start zoom and close up, on one sheet. Also prints the frame's draw calls
## with and without a special. Needs a window. From the repo root:
##     bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/render/special_board_capture.gd -- out=<folder>
## The script sets the special on the park's record directly, which a player
## cannot do more than once a day.

## [stall id, rot]. One of each body shape: house, kiosk, cart, tower, cup,
## open, box, lemon.
const STALLS: Array[Array] = [
	["burger_stall", 0], ["donut_stall", 1], ["hotdog_stall", 2], ["fries_stall", 3],
	["coffee_stall", 0], ["taco_stall", 1], ["popcorn_stall", 2], ["lemonade_stall", 3],
]
const START_ZOOM: float = 24.0
const NEAR_ZOOM: float = 96.0
const PX_PER_DP: float = 2.33
## Each picture on the sheet: the middle of the frame, this big.
const CROP: Vector2i = Vector2i(560, 400)

var args: Dictionary = {}
var out_dir: String = "res://docs/art/beta/special/"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 48, "terrain": "flat", "seed": 3}))
	park.finance.cash = 100000000
	park.weather.climate = ""
	var ids: Array[int] = []
	for i: int in STALLS.size():
		var x: int = 6 + i * 4
		var rot: int = int(STALLS[i][1])
		var d: Vector2i = World.DIRS[rot]
		var tile: Vector2i = Vector2i(x, 20)
		# A short path in front, on the side the stall faces.
		var front: Vector2i = tile + d
		var side: Vector2i = Vector2i(-d.y, d.x)
		var pieces: Array = []
		for t: Vector2i in [front - side, front, front + side]:
			pieces.append([t.x, t.y, park.world.corner(t.x, t.y), 0])
		var pr: CommandResult = park.execute(WorldArea.path_place(pieces, PathNode.KIND_PATH, ""))
		if not pr.ok:
			print("SPECIAL path refused ", pr.error)
		var r: CommandResult = park.execute(RideArea.stall_place(str(STALLS[i][0]), tile.x, tile.y, rot))
		if not r.ok:
			print("SPECIAL refused ", STALLS[i][0], " ", r.error)
			ids.append(0)
			continue
		ids.append(int(r.data["id"]))
	park.events.drain()
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	ModelStyle.set_motion(0.0)
	view.terrain.finish_pending()
	view.scenery.finish_pending()
	view.camera().reduce_motion = true
	# Pixels as on the test phone's inner screen (374 dpi / 160).
	view.camera().px_per_dp = PX_PER_DP
	await process_frame
	# Draw calls of the same frame with and without a special: the camera
	# stays put, only the special changes, several times over.
	park.stalls.special_stall = ids[0]
	await _focus(park, view, park.stalls.stall(ids[0]), START_ZOOM)
	park.clock.tick += posmod(2000 - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	var line: String = ""
	for round: int in 6:
		park.stalls.special_stall = ids[0] if round % 2 == 1 else 0
		for f: int in 20:
			view.update_view(0.0, park.events.drain(), 0.0)
			await process_frame
		await RenderingServer.frame_post_draw
		line += " %s:%s" % ["with" if round % 2 == 1 else "without", _counts()]
	print("SPECIAL draws", line)
	if args.has("draws_only"):
		quit(0)
		return
	var sheet: Image = Image.create(CROP.x * 4, CROP.y * ids.size(), false, Image.FORMAT_RGBA8)
	for i: int in ids.size():
		if ids[i] == 0:
			continue
		park.stalls.special_stall = ids[i]
		var s: Stall = park.stalls.stall(ids[i])
		# Turn the camera so the stall's front faces it.
		var col: int = 0
		for night: bool in [false, true]:
			for zoom: float in [START_ZOOM, NEAR_ZOOM]:
				var img: Image = await _shot(park, view, s, zoom, night)
				img.convert(Image.FORMAT_RGBA8)
				var name: String = "%s_%s_%s" % [s.def.id, "night" if night else "day", "near" if zoom == NEAR_ZOOM else "start"]
				img.save_png(ProjectSettings.globalize_path(out_dir + name + ".png"))
				var from: Vector2i = (img.get_size() - CROP) / 2
				sheet.blit_rect(img, Rect2i(from, CROP), Vector2i(col * CROP.x, i * CROP.y))
				col += 1
		print("SPECIAL shot ", s.def.id)
	var path: String = out_dir + "special_sheet.png"
	sheet.save_png(ProjectSettings.globalize_path(path))
	print("SPECIAL saved ", path)
	view.queue_free()
	await process_frame
	quit(0)


func _focus(park: Park, view: ParkView, s: Stall, zoom: float) -> void:
	var rig: CameraRig = view.camera()
	var focus: Vector3 = Vector3(s.tile.x * World.TILE + 2.0, 0.0, s.tile.y * World.TILE + 2.0)
	var d: Vector2i = World.DIRS[s.rot]
	# Close up, the middle of the picture is the board's corner of the stall.
	if zoom > START_ZOOM:
		focus += Vector3(d.x, 0.0, d.y) * 1.2
	focus.y = park.world.ground_at(focus.x, focus.z) + 0.8
	rig.set_zoom(zoom)
	# The camera turn that looks at the stall's front.
	var best: int = 0
	var best_dot: float = -INF
	for k: int in 4:
		rig.rotate_quarter(1)
		await process_frame
		var cam: Camera3D = rig.camera()
		var back: Vector3 = cam.global_transform.basis.z
		var dot: float = back.x * float(d.x) + back.z * float(d.y)
		if dot > best_dot:
			best_dot = dot
			best = k
	for k2: int in best + 1:
		rig.rotate_quarter(1)
	rig.focus_on(focus, true)


func _shot(park: Park, view: ParkView, s: Stall, zoom: float, night: bool) -> Image:
	await _focus(park, view, s, zoom)
	var when: int = DayNight.NIGHT_START + 1500 if night else 2000
	park.clock.tick += posmod(when - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	for f: int in 40:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()


func _counts() -> String:
	var vp: RID = root.get_viewport().get_viewport_rid()
	var vis: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var sh: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	return "%d+%d" % [vis, sh]


func _draws(park: Park, view: ParkView, id: int, zoom: float) -> int:
	await _focus(park, view, park.stalls.stall(id), zoom)
	park.clock.tick += posmod(2000 - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	for f: int in 30:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var vp: RID = root.get_viewport().get_viewport_rid()
	var info: Array[int] = []
	for kind: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		info.append(RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	print("SPECIAL viewport draws visible %d shadow %d" % [info[0], info[1]])
	return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
