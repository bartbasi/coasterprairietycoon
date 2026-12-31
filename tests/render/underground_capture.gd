# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of underground building: a hill on the sandbox map with a path
## and a coaster track through it, seen from the park camera, close up at
## each mouth, with the underground view on, from inside the track tunnel
## at ride height, at night, on Low, and a ghost under the ground. The
## capture sets the park up itself (a scenario with the switch on, the hill
## shaped straight into the corners); the view only reads it. Needs a
## window. From the repo root:
##     bash scripts/gpu.sh 400 --path . --resolution 1280x800 -s res://tests/render/underground_capture.gd
## Pictures go to the scratch folder given by UG_OUT (a res:// or absolute
## path), else to user://underground/. With "-- sheet" it also writes the
## one sheet to docs/art/beta/underground_sheet.png. With "-- bench" it
## measures the cost instead.

const SHEET: String = "res://docs/art/beta/underground_sheet.png"

var park: Park
var view: ParkView
var out_dir: String = "user://underground/"
var shots: Array[Image] = []
var labels: PackedStringArray = PackedStringArray()
var hill: Vector2i
var path_row: int
var track_row: int
var base: int


func _initialize() -> void:
	var env: String = OS.get_environment("UG_OUT")
	if not env.is_empty():
		out_dir = env if env.ends_with("/") else env + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var def: ScenarioDef = lib.scenario("sandbox_meadow")
	def.underground = true
	park = Park.new(lib, 5)
	park.scenario.start(park, def)
	park.finance.add(park, "L01", 100000000)
	_shape()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 2600
	view.set_night(0.0, 0)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("parts"):
		var spot: Vector3 = _at(_mouth_x(path_row, -1), path_row)
		await _shot("ug_part_all", spot, 60.0, _facing(-1))
		view.underground.get_node("Mouths").visible = false
		await _shot("ug_part_nomouth", spot, 60.0, _facing(-1))
		view.underground.get_node("Mouths").visible = true
		view.terrain.visible = false
		await _shot("ug_part_noterrain", spot, 60.0, _facing(-1))
		quit(0)
		return
	if args.has("stall"):
		var at: Vector3 = _at(hill.x, path_row)
		await _shot("ug_stall_hidden", at, 70.0, _facing(-1))
		view.set_underground_view(true, at)
		await _shot("ug_stall_cut", at, 70.0, _facing(-1))
		quit(0)
		return
	if args.has("close"):
		await _shot("ug_path_mouth_close", _at(_mouth_x(path_row, -1), path_row), 170.0, _facing(-1))
		await _shot("ug_track_mouth_close", _at(_mouth_x(track_row, -1), track_row), 150.0, _facing(-1))
		await _ride_shot("ug_ride_in", track_row, -1)
		quit(0)
		return
	if args.has("bench"):
		await _bench()
		quit(0)
		return
	var ug: Node = view.underground
	print("CAP mouths ", ug.call("mouth_tiles").size(), " arches ", ug.call("arch_count"), " lamps ", (ug.get("lamp_points") as PackedVector3Array).size(), " tris ", ug.call("triangles"))
	var mid: Vector3 = _at(hill.x, hill.y)
	await _shot("ug_start", mid, 28.0, 0)
	await _shot("ug_start_turned", mid, 28.0, 2)
	await _shot("ug_path_mouth", _at(_mouth_x(path_row, -1), path_row), 70.0, _facing(-1))
	await _shot("ug_track_mouth", _at(_mouth_x(track_row, -1), track_row), 70.0, _facing(-1))
	await _shot("ug_path_mouth_close", _at(_mouth_x(path_row, -1), path_row), 170.0, _facing(-1))
	await _shot("ug_track_far_mouth", _at(_mouth_x(track_row, 1), track_row), 70.0, _facing(1))
	view.set_underground_view(true, _at(hill.x, (path_row + track_row) / 2))
	await _shot("ug_view", mid, 28.0, _facing(-1))
	await _shot("ug_view_close", _at(hill.x, track_row), 55.0, _facing(-1))
	view.set_underground_view(false)
	await _ride_shot("ug_ride_in", track_row, -1)
	await _ride_shot("ug_ride_out", track_row, 1)
	# A ghost path deep under the hill.
	var g: Array = [[hill.x - 1, hill.y + 1, base, -1], [hill.x, hill.y + 1, base, -1]]
	view.show_ghost_path(g, false, true)
	await _shot("ug_ghost", _at(hill.x, hill.y + 1), 45.0, _facing(-1))
	view.clear_ghost()
	# Night.
	view.set_night(1.0, 0)
	await _shot("ug_night", _at(_mouth_x(track_row, -1), track_row), 55.0, _facing(-1))
	await _ride_shot("ug_ride_night", track_row, -1)
	view.set_night(0.0, 0)
	# Low quality.
	view.set_quality(2)
	await _shot("ug_low", _at(_mouth_x(track_row, -1), track_row), 70.0, _facing(-1))
	if args.has("sheet"):
		_sheet()
	quit(0)


## A rounded hill east of the gate, a path along one row through it and a
## coaster track along another.
func _shape() -> void:
	var w: World = park.world
	# The middle of the owned land, a little away from the gate.
	var lo: Vector2i = Vector2i(w.width, w.height)
	var hi: Vector2i = Vector2i(-1, -1)
	for y: int in w.height:
		for x: int in w.width:
			if w.is_owned(Vector2i(x, y)):
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	hill = (lo + hi) / 2
	print("CAP owned ", lo, " ", hi, " gate ", w.gate_tile, " hill ", hill)
	base = w.tile_low(hill)
	for cy: int in range(hill.y - 10, hill.y + 11):
		for cx: int in range(hill.x - 12, hill.x + 13):
			var d: float = Vector2(cx - hill.x - 0.5, (cy - hill.y - 0.5) * 1.3).length()
			var h: int = base + int(round(clampf((9.0 - d) / 5.0, 0.0, 1.0) * 12.0))
			w.set_corner(cx, cy, maxi(w.corner(cx, cy), h))
	path_row = hill.y - 2
	track_row = hill.y + 3
	var tiles: Array = []
	for x: int in range(hill.x - 11, hill.x + 12):
		tiles.append([x, path_row, base, -1])
	var r: CommandResult = park.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	print("CAP path ", r.ok, " ", r.error, " ", r.data.get("ok_count", ""))
	# A stall dug in beside the tunnel, its counter facing the path.
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var st: CommandResult = park.execute(RideArea.stall_place("burger_stall", hill.x, path_row - 1, south, base))
	print("CAP stall ", st.ok, " ", st.error)
	var start: CommandResult = null
	for back: int in range(14, 20):
		start = park.execute(TrackArea.track_start("junior_coaster", hill.x - back, track_row, base, 1, 4))
		if start.ok:
			break
	print("CAP track start ", start.ok, " ", start.error, " ", start.data)
	if start.ok:
		var id: int = int(start.data["id"])
		var ride: Ride = park.rides.ride(id)
		for i: int in 40:
			var end: Vector3 = ride.track.end_position(true)
			if floori(end.x / World.TILE) >= hill.x + 12:
				break
			var b: CommandResult = park.execute(TrackArea.track_build(id, true, "straight"))
			if not b.ok:
				print("CAP track stop ", b.error)
				break


## The camera quarter that looks most squarely at a mouth facing east (1)
## or west (-1).
func _facing(side: int) -> int:
	var rig: CameraRig = view.camera()
	var keep: int = rig.quarter
	var best: int = 0
	var best_dot: float = 2.0
	for q: int in 4:
		rig.rotate_quarter(q - rig.quarter)
		var f: Vector3 = -rig.camera().global_basis.z
		var d: float = f.x * float(side)
		if d < best_dot:
			best_dot = d
			best = q
	rig.rotate_quarter(keep - rig.quarter)
	return best


func _mouth_x(row: int, side: int) -> int:
	var w: World = park.world
	var x: int = hill.x
	while x > 0 and x < w.width - 1:
		var t: Vector2i = Vector2i(x, row)
		if view.underground.call("mouth_tiles").has(t):
			var nxt: Vector2i = t + Vector2i(side, 0)
			if not view.underground.call("mouth_tiles").has(nxt):
				return x
		x += side
	return hill.x + side * 6


func _at(x: int, y: int) -> Vector3:
	var p: Vector3 = Vector3(x * World.TILE + 2.0, 0.0, y * World.TILE + 2.0)
	p.y = park.world.ground_at(p.x, p.z)
	return p


func _settle(frames: int) -> void:
	for f: int in frames:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame


func _shot(label: String, at: Vector3, zoom: float, turns: int) -> void:
	var rig: CameraRig = view.camera()
	if rig.quarter != turns:
		rig.rotate_quarter(turns - rig.quarter)
	rig.set_zoom(zoom)
	rig.focus_on(at, true)
	await _settle(40)
	await RenderingServer.frame_post_draw
	_keep(label, root.get_viewport().get_texture().get_image())


func _keep(label: String, img: Image) -> void:
	img.save_png(ProjectSettings.globalize_path(out_dir + label + ".png"))
	shots.append(img)
	labels.append(label)
	print("CAP saved ", label)


## A perspective eye in the track tunnel at ride height, looking at the
## mouth on one side, as the ride camera would see it.
func _ride_shot(label: String, row: int, side: int) -> void:
	var cam: Camera3D = Camera3D.new()
	root.add_child(cam)
	var mx: int = _mouth_x(row, side)
	var eye: Vector3 = Vector3((mx - side * 4) * World.TILE + 2.0, 0.0, row * World.TILE + 2.0)
	var ride: Ride = null
	for id: int in park.rides.ids:
		ride = park.rides.ride(id)
	var rail: float = float(park.world.tile_low(hill))
	if ride != null and ride.track != null:
		rail = ride.track.segments[0].frame_at(0.0).origin.y
	eye.y = rail + 1.3
	cam.fov = 62.0
	cam.near = 0.05
	cam.far = 900.0
	cam.position = eye
	cam.look_at(eye + Vector3(side, -0.04, 0.0), Vector3.UP)
	cam.current = true
	ModelStyle.set_view_haze(60.0, 420.0)
	await _settle(30)
	await RenderingServer.frame_post_draw
	_keep(label, root.get_viewport().get_texture().get_image())
	ModelStyle.set_view_haze(0.0, 0.0)
	cam.current = false
	view.camera().camera().current = true
	cam.queue_free()


func _sheet() -> void:
	var pick: PackedStringArray = ["ug_start", "ug_track_mouth", "ug_path_mouth", "ug_view", "ug_ride_in", "ug_ride_out", "ug_ghost", "ug_night", "ug_ride_night"]
	var tw: int = 640
	var th: int = 400
	var cols: int = 3
	var out: Image = Image.create_empty(tw * cols, th * 3, false, Image.FORMAT_RGBA8)
	var k: int = 0
	for name: String in pick:
		var i: int = labels.find(name)
		if i < 0:
			continue
		var img: Image = shots[i].duplicate() as Image
		img.convert(Image.FORMAT_RGBA8)
		img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(img, Rect2i(0, 0, tw, th), Vector2i((k % cols) * tw, (k / cols) * th))
		k += 1
	out.save_png(ProjectSettings.globalize_path(SHEET))
	print("CAP sheet ", SHEET)


## Frame cost: the GPU time, draws and triangles for the tunnel park with
## the view off and on, and for the same park drawn with underground
## building off.
func _bench() -> void:
	var vp: RID = root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var rig: CameraRig = view.camera()
	rig.set_zoom(28.0)
	rig.focus_on(_at(hill.x, hill.y), true)
	for mode: String in ["tunnels, view off", "tunnels, view on", "no underground"]:
		if mode == "tunnels, view on":
			view.set_underground_view(true, _at(hill.x, track_row))
		if mode == "no underground":
			view.set_underground_view(false)
			park.world.underground = false
			view.show_park(park)
			rig.set_zoom(28.0)
			rig.focus_on(_at(hill.x, hill.y), true)
		await _settle(60)
		var gpu: float = 0.0
		var cpu: float = 0.0
		var n: int = 120
		for f: int in n:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		var draws: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var ug_tris: int = int(view.underground.call("triangles")) if view.underground.get("active") else 0
		print("BENCH %s: gpu %.2f ms, render cpu %.2f ms, draws %d, primitives %d, underground triangles %d" % [mode, gpu / n, cpu / n, draws, prims, ug_tris])
