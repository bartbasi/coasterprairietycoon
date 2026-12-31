# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree

const BusyPark: GDScript = preload("res://tests/sim/busy_park.gd")
## Pictures of walls, fences and hedges on tile edges (DESIGN 18.1), from all
## four turns by day: the starting parks that place them, and a test lot on a
## flat sandbox with two walls back to back (a stripe of grass between) along
## a path, along a pond's edge and along painted ground, a closed hedge
## square for its corners, and fences up a slope. Needs a window. From the
## repo root:
##     bash scripts/gpu.sh 900 --path . --resolution 1280x800 -s res://tests/render/edge_capture.gd -- out=<folder>
## Optional after "--": parks=0 (no starting parks), lot=0 (no test lot),
## zoom=N (default 64; 96 is the closest), see=1 (only seeing inside: two
## walled rooms with roofs on their walls, one of them on a slope, by day and
## at night, with seeing inside off, on for the whole screen, and on round a
## tool's build point), houses=1 (only houses: one two level house with
## trim and a roof on its walls per finished theme, built with real
## commands, each theme's roof also on posts beside it, from four turns by
## day, at night and with seeing inside on), ghost=1 (only the tools' ghost
## of a dragged fence row from flat ground up a slope, two pieces refused,
## and a dragged rectangle of roofs), guests=1 (only a covered walk: a
## house of walls and roofs over the busy test park's boat path, with guests
## walking through, seeing inside off and on, by day and at night),
## slopehouse=1 (only two 3 by 2 houses on sloping land, one on a slope of
## 1 m a tile and one across a single 1 m step, by day and seeing inside),
## queues=1 (only queues: a 4 tile queue in each path style, beside a path of
## the same style, by day and at night).

const SPOTS: Array[Array] = [
	["s08_twin_ponds_estate", Vector2i(32, 43)],
	["s09_windmill_ridge", Vector2i(9, 48)],
	["s14_sunken_garden_works", Vector2i(28, 10)],
	["s14_sunken_garden_works", Vector2i(55, 10)],
	["s15_thistledown_downs", Vector2i(85, 41)],
	["s15_thistledown_downs", Vector2i(60, 56)],
	["s15_thistledown_downs", Vector2i(8, 82)],
]
const LOT: Array[Array] = [
	["path", Vector2i(16, 19)],
	["water", Vector2i(16, 25)],
	["paint", Vector2i(16, 30)],
	["corners", Vector2i(36, 12)],
	["slope", Vector2i(20, 40)],
]

var args: Dictionary = {}
var out_dir: String = "res://docs/art/park_look/edges/"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var zoom: float = float(args.get("zoom", "64"))
	if args.has("queues"):
		await _queues(lib, float(args.get("zoom", "56")))
		quit(0)
		return
	if args.has("guests"):
		await _guests(float(args.get("zoom", "96")))
		quit(0)
		return
	if args.has("slopehouse"):
		await _slope_houses(lib, float(args.get("zoom", "64")))
		quit(0)
		return
	if args.has("ghost"):
		await _ghost_row(lib, float(args.get("zoom", "64")))
		quit(0)
		return
	if args.has("houses"):
		await _houses(lib, float(args.get("zoom", "48")))
		quit(0)
		return
	if args.has("see"):
		await _see_inside(lib, zoom)
		quit(0)
		return
	if str(args.get("parks", "1")) != "0":
		var last: String = ""
		var park: Park = null
		var view: ParkView = null
		for spot: Array in SPOTS:
			var id: String = spot[0]
			if id != last:
				if view != null:
					view.queue_free()
					await process_frame
				park = Park.new(lib, 5)
				park.scenario.start(park, lib.scenarios.get(id))
				view = await _show(park)
				last = id
			var t: Vector2i = spot[1]
			await _turns(park, view, "%s_%d_%d" % [id.substr(0, 3), t.x, t.y], t, zoom)
		if view != null:
			view.queue_free()
			await process_frame
	if str(args.get("lot", "1")) != "0":
		var park: Park = Park.new(lib, 5)
		park.scenario.start(park, ScenarioDef.make_sandbox({"size": 48, "terrain": "flat", "seed": 3}))
		_build_lot(park)
		var view: ParkView = await _show(park)
		for spot: Array in LOT:
			await _turns(park, view, "lot_" + str(spot[0]), spot[1], zoom)
		await _turns(park, view, "lot_path_close", Vector2i(16, 19), 96.0)
		await _turns(park, view, "lot_water_close", Vector2i(16, 25), 96.0)
		await _turns(park, view, "lot_slope_close", Vector2i(18, 40), 96.0)
		view.queue_free()
		await process_frame
	quit(0)


## Seeing inside on two rooms: 3 by 3 tiles, stone walls two levels high
## with tile roofs on them (x 10 to 12, y 10 to 12), and plank walls one
## level high with canopy roofs on a slope rising 1 m a tile (x 18 to 20).
func _see_inside(lib: DefLibrary, zoom: float) -> void:
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	var w: World = park.world
	var base: int = w.corner(0, 0)
	for y: int in range(0, 33):
		for x: int in range(17, 33):
			w.set_corner(x, y, base + mini(x - 17, 5))
	for room: Array in [[Vector2i(10, 10), "castle_wall_battlement", 2, "castle_roof_tile"], [Vector2i(18, 10), "fair_wall_plank", 1, "fair_roof_canopy"]]:
		var o: Vector2i = room[0]
		var levels: int = room[2]
		for level: int in levels:
			for i: int in 3:
				w.add_edge_scenery(room[1], Vector2i(o.x + i, o.y), 0, level, 0, 0, 0, true)
				w.add_edge_scenery(room[1], Vector2i(o.x + i, o.y + 2), 2, level, 0, 0, 0, true)
				w.add_edge_scenery(room[1], Vector2i(o.x, o.y + i), 3, level, 0, 0, 0, true)
				w.add_edge_scenery(room[1], Vector2i(o.x + 2, o.y + i), 1, level, 0, 0, 0, true)
		for dy: int in 3:
			for dx: int in 3:
				var t: Vector2i = o + Vector2i(dx, dy)
				var top: int = maxi(maxi(w.corner(t.x, t.y), w.corner(t.x + 1, t.y)), maxi(w.corner(t.x, t.y + 1), w.corner(t.x + 1, t.y + 1)))
				var z: int = top + 3 * levels - 3 + PathNode.CLEARANCE
				var id: int = w.add_scenery(room[3], t, 1, 0, z, z + 3, 0, 0, 0, true)
				w.set_roof_walls(id, levels)
	var view: ParkView = await _show(park)
	for when: String in ["day", "night"]:
		for mode: String in ["off", "on", "tool"]:
			view.set_see_inside(mode == "on")
			view.clear_ghost()
			if mode == "tool":
				view.show_build_ring(Vector3(11.5 * World.TILE, float(base), 11.5 * World.TILE), false)
			await _turns(park, view, "see_%s_%s" % [mode, when], Vector2i(15, 11), zoom, when == "night")
	view.queue_free()
	await process_frame


func _guests(zoom: float) -> void:
	var made: Dictionary = BusyPark.make(7, SimClock.TICKS_PER_DAY * 4)
	var park: Park = made["park"]
	park.finance.cash = 10000000
	var bad: int = 0
	var s: Array = HOUSES["castle"]
	# Over the gate road (x 24), where most guests walk.
	for y: int in range(33, 37):
		for level: int in 2:
			var piece: String = s[1] if level == 1 else s[2]
			bad += _put(park, WorldArea.scenery_place_edge(piece, 23, y, 1, level))
			bad += _put(park, WorldArea.scenery_place_edge(piece, 25, y, 3, level))
	for y: int in range(33, 37):
		bad += _put(park, WorldArea.scenery_place(s[4], 24, y, 0))
	print("EDGE covered walk refused ", bad)
	var view: ParkView = await _show(park)
	for mode: String in ["off_day", "on_day", "on_night"]:
		view.set_see_inside(mode.begins_with("on"))
		await _turns(park, view, "guests_" + mode, Vector2i(24, 35), zoom, mode.ends_with("night"))
	var under: int = 0
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		var at: Vector3 = g.seg_b if g != null else Vector3.ZERO
		var t: Vector2i = Vector2i(floori(at.x / World.TILE), floori(at.z / World.TILE))
		if g != null and t.x == 24 and t.y >= 33 and t.y < 37:
			under += 1
	print("EDGE guests under the roof at the end: ", under)
	view.queue_free()
	await process_frame


func _queues(lib: DefLibrary, zoom: float) -> void:
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 48, "terrain": "flat", "seed": 3}))
	park.finance.cash = 10000000
	var styles: PackedStringArray = PackedStringArray(["paved", "gravel", "brick", "boardwalk"])
	styles.append_array(WorldArea.THEMED_STYLES)
	var bad: int = 0
	for i: int in styles.size():
		var x: int = 8 + (i % 6) * 5
		var y: int = 12 + (i / 6) * 6
		var q: Array = []
		var pth: Array = []
		for k: int in 4:
			q.append(WorldArea.ground_tile(park.world, Vector2i(x, y + k)))
			pth.append(WorldArea.ground_tile(park.world, Vector2i(x + 2, y + k)))
		bad += _put(park, WorldArea.path_place(q, PathNode.KIND_QUEUE, styles[i]))
		bad += _put(park, WorldArea.path_place(pth, PathNode.KIND_PATH, styles[i]))
	print("EDGE queues refused ", bad)
	var view: ParkView = await _show(park)
	for when: String in ["day", "night"]:
		await _turns(park, view, "queues_" + when, Vector2i(21, 17), zoom, when == "night")
	view.queue_free()
	await process_frame


## A 3 by 2 house of walls two levels high, fronts out, roofed with no level
## given, at (x0, y0).
func _small_house(park: Park, x0: int, y0: int, s: Array) -> int:
	var bad: int = 0
	for level: int in 2:
		for i: int in 3:
			bad += _put(park, WorldArea.scenery_place_edge(s[1] if level == 1 else (s[0] if i == 1 else s[2]), x0 + i, y0 + 2, 0, level))
			bad += _put(park, WorldArea.scenery_place_edge(s[2], x0 + i, y0 - 1, 2, level))
		for j: int in 2:
			bad += _put(park, WorldArea.scenery_place_edge(s[2], x0 - 1, y0 + j, 1, level))
			bad += _put(park, WorldArea.scenery_place_edge(s[2], x0 + 3, y0 + j, 3, level))
	for j: int in 2:
		for i: int in 3:
			bad += _put(park, WorldArea.scenery_place(s[4], x0 + i, y0 + j, 0))
	return bad


func _slope_houses(lib: DefLibrary, zoom: float) -> void:
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	park.finance.cash = 10000000
	var w: World = park.world
	var base: int = w.corner(0, 0)
	# x 8 to 14: rising 1 m a tile; from x 19 on: one step of 1 m at x 21.
	for y: int in range(0, 33):
		for x: int in range(0, 33):
			var h: int = base
			if x >= 8 and x <= 14:
				h = base + (x - 8)
			elif x > 14 and x < 19:
				h = base + 6
			elif x >= 19:
				h = base + 6 + (1 if x >= 21 else 0)
			w.set_corner(x, y, h)
	print("EDGE slope house refused ", _small_house(park, 9, 12, HOUSES["west"]))
	print("EDGE step house refused ", _small_house(park, 20, 12, HOUSES["fair"]))
	for d: Dictionary in park.world.scenery_in_chunk(Vector2i(0, 0)) + park.world.scenery_in_chunk(Vector2i(1, 0)):
		if d.has("roof"):
			print("EDGE roof ", d["tile"], " y ", (d["pos"] as Vector3).y, " level ", d["roof"])
	var view: ParkView = await _show(park)
	for mode: String in ["day", "see"]:
		view.set_see_inside(mode == "see")
		await _turns(park, view, "slope_" + mode, Vector2i(16, 13), zoom)
	view.queue_free()
	await process_frame


func _ghost_row(lib: DefLibrary, zoom: float) -> void:
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	var w: World = park.world
	var base: int = w.corner(0, 0)
	for y: int in range(0, 33):
		for x: int in range(17, 33):
			w.set_corner(x, y, base + mini(x - 17, 5))
	var view: ParkView = await _show(park)
	var pieces: Array = []
	for x: int in range(10, 24):
		pieces.append({"def": "fence_picket", "tile": Vector2i(x, 12), "edge": 0, "level": 0, "ok": x != 14 and x != 15})
	var roofs: Array = []
	for y: int in range(15, 17):
		for x: int in range(10, 13):
			roofs.append({"def": "fair_roof_canopy", "tile": Vector2i(x, y), "y": float(base)})
	view.show_ghost_roofs(roofs, true)
	view.show_ghost_edges(pieces, true)
	await _turns(park, view, "ghost", Vector2i(16, 13), zoom)
	view.queue_free()
	await process_frame


## theme: [door, window, plain, trim, roof]
const HOUSES: Dictionary = {
	"fair": ["fair_wall_door", "fair_wall_window", "fair_wall_canvas", "fair_edge_valance", "fair_roof_canopy"],
	"castle": ["castle_wall_gate", "castle_wall_slit", "castle_wall_timber", "castle_edge_eave", "castle_roof_tile"],
	"west": ["west_wall_door", "west_wall_window_plank", "west_wall_plank", "west_edge_false_front", "west_roof_shingle"],
}


## Houses 3 tiles long and 1 deep (so walls stand on two opposite sides of
## every tile and carry its roof), two levels of walls facing out, a trim on
## top, roofs placed with no level given; one more of the roof on posts 2
## tiles south. All through park.execute, as the tools do.
func _houses(lib: DefLibrary, zoom: float) -> void:
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	park.finance.cash = 10000000
	var x0: int = 6
	for theme: String in ["fair", "castle", "west"]:
		var s: Array = HOUSES[theme]
		var y0: int = 12
		var bad: int = 0
		for level: int in 3:
			for i: int in 3:
				var x: int = x0 + i
				var front: String = s[3] if level == 2 else (s[0] if i == 1 and level == 0 else s[1])
				var back: String = s[3] if level == 2 else s[2]
				# Faces out: the south wall stands on the north side of the
				# tile south of the house, and so on.
				bad += _put(park, WorldArea.scenery_place_edge(front, x, y0 + 1, 0, level))
				bad += _put(park, WorldArea.scenery_place_edge(back, x, y0 - 1, 2, level))
			var end: String = s[3] if level == 2 else (s[1] if level == 1 else s[2])
			bad += _put(park, WorldArea.scenery_place_edge(end, x0 - 1, y0, 1, level))
			bad += _put(park, WorldArea.scenery_place_edge(end, x0 + 3, y0, 3, level))
		for i: int in 3:
			bad += _put(park, WorldArea.scenery_place(s[4], x0 + i, y0, 0))
		bad += _put(park, WorldArea.scenery_place(s[4], x0 + 1, y0 + 3, 0))
		print("EDGE house ", theme, " refused ", bad)
		x0 += 7
	for d: Dictionary in park.world.scenery_in_chunk(Vector2i(0, 0)):
		if d.has("roof"):
			print("EDGE roof on walls ", d["def"], " level ", d["roof"], " posts ", d["posts"])
	var view: ParkView = await _show(park)
	for mode: String in ["day", "night", "see"]:
		view.set_see_inside(mode == "see")
		await _turns(park, view, "house_" + mode, Vector2i(14, 13), zoom, mode == "night")
	view.queue_free()
	await process_frame


## Runs a command; 1 when refused (and says why), 0 when done.
func _put(park: Park, command: Dictionary) -> int:
	var r: CommandResult = park.execute(command)
	if r.ok:
		return 0
	print("EDGE refused ", command, " ", r.error)
	return 1


func _show(park: Park) -> ParkView:
	park.weather.climate = ""
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	ModelStyle.set_motion(0.0)
	view.terrain.finish_pending()
	view.scenery.finish_pending()
	view.camera().reduce_motion = true
	await process_frame
	return view


## Four shots of a tile, one per turn of the view.
func _turns(park: Park, view: ParkView, name: String, tile: Vector2i, zoom: float, night: bool = false) -> void:
	var w: World = park.world
	var rig: CameraRig = view.camera()
	var focus: Vector3 = Vector3((tile.x + 0.5) * World.TILE, 0.0, (tile.y + 0.5) * World.TILE)
	focus.y = w.ground_at(focus.x, focus.z)
	for turn: int in 4:
		var when: int = DayNight.NIGHT_START + 1500 if night else 2000
		park.clock.tick += posmod(when - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
		rig.set_zoom(zoom)
		rig.focus_on(focus, true)
		for f: int in 40:
			park.tick()
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var path: String = out_dir + "edge_%s_t%d.png" % [name, turn]
		root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
		print("EDGE saved ", path)
		rig.rotate_quarter(1)


## The test lot. Rows of tiles from x 8 to 24:
## y 19: grass between two stone walls, the south one on the edge of a path
## along y 20; y 25: the same with a pond south of it (y 26 to 28); y 30: the
## same with sand paint south of it (y 31 and 32). A hedge square round
## x 34 to 38, y 10 to 14. Picket fences on a slope that rises 1 m a tile
## along x (y 36 to 45), one run up the slope and one across it.
func _build_lot(park: Park) -> void:
	var w: World = park.world
	var base: int = w.corner(0, 0)
	var row: Array = []
	for x: int in range(6, 27):
		row.append(WorldArea.ground_tile(w, Vector2i(x, 20)))
	park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved"))
	for y: int in range(27, 29):
		for x: int in range(7, 27):
			w.set_corner(x, y, base - 2)
	for y: int in range(26, 29):
		for x: int in range(6, 27):
			w.set_water(Vector2i(x, y), base)
	for y: int in range(31, 33):
		for x: int in range(6, 27):
			w.paint[y * w.width + x] = 2
			w.mark_dirty(World.LAYER_TERRAIN, Vector2i(x, y))
	for x: int in range(8, 25):
		for y: int in [19, 25, 30]:
			w.add_edge_scenery("castle_wall_battlement", Vector2i(x, y), 0, 0, 0, 0, 0, true)
			w.add_edge_scenery("castle_wall_battlement", Vector2i(x, y), 2, 0, 0, 0, 0, true)
	for i: int in range(34, 39):
		w.add_edge_scenery("hedge", Vector2i(i, 10), 0, 0, 0, 0, 0, true)
		w.add_edge_scenery("hedge", Vector2i(i, 14), 2, 0, 0, 0, 0, true)
		w.add_edge_scenery("hedge", Vector2i(34, i - 24), 3, 0, 0, 0, 0, true)
		w.add_edge_scenery("hedge", Vector2i(38, i - 24), 1, 0, 0, 0, 0, true)
	for y: int in range(36, 46):
		for x: int in range(6, 31):
			w.set_corner(x, y, base + clampi(x - 12, 0, 12))
	for x: int in range(8, 30):
		w.add_edge_scenery("fence_picket", Vector2i(x, 40), 0, 0, 0, 0, 0, true)
	for y: int in range(37, 44):
		w.add_edge_scenery("fence_picket", Vector2i(20, y), 1, 0, 0, 0, 0, true)
	for y: int in w.height:
		for x: int in w.width:
			w.mark_dirty(World.LAYER_TERRAIN, Vector2i(x, y))
			w.mark_dirty(World.LAYER_SCENERY, Vector2i(x, y))
