# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the expansion scenery in a real ParkView, placed with real
## commands on a flat park, at the game's normal zoom, close up, by day and at
## night. Needs a window. From the repo root:
##   bash scripts/gpu.sh 300 --path . --resolution 1600x1000 -s res://tests/content/park_sheet.gd -- out=C:/some/folder
## Optional: frames=N to run N frames before every shot (the light eases in).
## Optional: shots=a,b (names from SHOTS), zoom=N to override every zoom.

const ROW1: Array[String] = ["windmill_farm", "balloon_tethered", "bridge_ruin", "lighthouse", "clock_tower", "canyon_rock_arch", "ice_swan"]
const ROW2: Array[String] = ["reeds", "driftwood", "rowing_boat", "hay_cart", "popcorn_cart_prop", "balloon_arch", "bunting_line", "photo_wall", "giant_chair", "stage_small"]
const ROW4: Array[String] = ["hedge_rabbit", "hedge_swan", "hedge_elephant", "fountain_dancing"]
const ROOFS: Array[String] = ["roof_path_shelter", "roof_path_pergola", "roof_path_glass"]
## name, focus tile, zoom (dp per tile), night 0 to 1.
const SHOTS: Array = [
	["landmarks_a", Vector2(14, 19), 110.0, 0.0],
	["landmarks_b", Vector2(26, 19), 110.0, 0.0],
	["fun_a", Vector2(14, 25), 110.0, 0.0],
	["fun_b", Vector2(30, 25), 110.0, 0.0],
	["roofs_hedges", Vector2(18, 31), 110.0, 0.0],
	["normal_zoom", Vector2(22, 24), 66.0, 0.0],
	["close_windmill", Vector2(9, 19), 220.0, 0.0],
	["close_balloon", Vector2(14, 19), 220.0, 0.0],
	["close_clock", Vector2(28, 19), 200.0, 0.0],
	["close_fun", Vector2(32, 25), 200.0, 0.0],
	["close_hedges", Vector2(14, 35), 220.0, 0.0],
	["night_landmarks", Vector2(22, 19), 110.0, 1.0],
	["night_fun", Vector2(30, 26), 110.0, 1.0],
	["night_roofs", Vector2(18, 31), 110.0, 1.0],
	["lighthouse_night", Vector2(23, 18), 150.0, 1.0],
	["clock_night", Vector2(28, 18), 150.0, 1.0],
	["clock_day", Vector2(28, 18), 150.0, 0.0],
	["swan_hedge", Vector2(12, 34), 260.0, 0.0],
	["swan_ice", Vector2(38, 18), 260.0, 0.0],
	["bridge_close", Vector2(18, 18), 170.0, 0.0],
	["fountain_close", Vector2(20, 34), 260.0, 0.0],
	["windmill_balloon", Vector2(11, 18), 120.0, 0.0],
	["roofs_walkers", Vector2(15, 31), 150.0, 0.0],
	["roofs_walkers_night", Vector2(15, 31), 150.0, 1.0],
	["blossom_day", Vector2(44, 37), 120.0, 0.0],
	["blossom_night", Vector2(44, 37), 120.0, 1.0],
	["beam_night", Vector2(23, 18), 150.0, 1.0],
]

var park: Park
var view: ParkView
var args: Dictionary = {}
var out_dir: String = "res://docs/art/beta/content/"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_build()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


func _do(cmd: Dictionary) -> void:
	var res: CommandResult = park.execute(cmd)
	if not res.ok:
		print("PARK refused ", cmd.get("def", cmd.get("type", "")), " ", res.error)


func _build() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.world.setup(64, 64, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	park.finance.add(park, "L01", 1000000000)
	var w: World = park.world
	# A pond for the serpent.
	var level: int = w.corner(50, 16)
	for y: int in range(17, 22):
		for x: int in range(51, 57):
			w.set_corner(x, y, level - 2)
	for y: int in range(16, 22):
		for x: int in range(50, 57):
			w.water[y * w.width + x] = level
	var x: int = 8
	for id: String in ROW1:
		_do(WorldArea.scenery_place(id, x, 18, 0))
		x += 5
	_do(WorldArea.scenery_place("sea_serpent", 52, 18, 0))
	x = 8
	for id2: String in ROW2:
		_do(WorldArea.scenery_place(id2, x, 24, 0))
		x += 4
	var stroke: Array = []
	for px: int in range(6, 58):
		stroke.append(WorldArea.ground_tile(w, Vector2i(px, 31)))
	_do(WorldArea.path_place(stroke, PathNode.KIND_PATH, "paved"))
	var rx: int = 10
	for id3: String in ROOFS:
		_do(WorldArea.scenery_place(id3, rx, 31, 0))
		_walkers(rx)
		rx += 5
	x = 8
	for id4: String in ROW4:
		_do(WorldArea.scenery_place(id4, x, 34, 0))
		x += 4
	for tx: int in [28, 31, 34]:
		_do(WorldArea.scenery_place("tree_oak", tx, 35, 0))
	_do(WorldArea.scenery_place("flower_bed", 40, 34, 0))
	for bx: int in [42, 45, 48]:
		_do(WorldArea.scenery_place("tree_blossom", bx, 37, 0))
	_do(WorldArea.scenery_place("tree_oak", 51, 37, 0))
	_do(WorldArea.scenery_place("reeds", 49, 22, 0))
	_do(WorldArea.scenery_place("reeds", 57, 20, 0))


## Guests and staff strolling under a roof on the path at tile column tx.
func _walkers(tx: int) -> void:
	var w: World = park.world
	var cx: float = (float(tx) + 0.5) * World.TILE
	var z: float = (31.5) * World.TILE
	var y: float = w.ground_at(cx, z)
	for i: int in 3:
		var g: Guest = Guest.new()
		g.id = 100 + tx * 4 + i
		g.state = Guest.State.WALKING
		g.look = 3 * i + tx
		var dx: float = -1.2 + 1.2 * float(i)
		var dz: float = -0.7 + 0.7 * float(i % 2)
		g.seg_a = Vector3(cx + dx - 1.0, y, z + dz)
		g.seg_b = Vector3(cx + dx + 1.0, y, z + dz)
		g.seg_t0 = -20
		g.seg_t1 = 20
		park.guests._add(g)
	var m: StaffMember = StaffMember.new()
	m.id = 900 + tx
	m.kind = "entertainer"
	m.seg_a = Vector3(cx + 0.6, y, z + 0.6)
	m.seg_b = Vector3(cx - 1.4, y, z + 0.6)
	m.seg_t0 = -20
	m.seg_t1 = 20
	park.staff.by_id[m.id] = m
	park.staff.ids.append(m.id)


func _run() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	var wanted: PackedStringArray = PackedStringArray()
	if args.has("shots"):
		wanted = str(args["shots"]).split(",")
	for shot: Array in SHOTS:
		var name: String = str(shot[0])
		if not wanted.is_empty() and not wanted.has(name):
			continue
		var t: Vector2 = shot[1]
		var zoom: float = float(args["zoom"]) if args.has("zoom") else float(shot[2])
		rig.set_zoom(zoom)
		var f: Vector3 = Vector3((t.x + 0.5) * World.TILE, 0.0, (t.y + 0.5) * World.TILE)
		f.y = park.world.ground_at(f.x, f.z)
		rig.focus_on(f, true)
		view.set_night(float(shot[3]), 0)
		var frames: int = int(args["frames"]) if args.has("frames") else (70 if name == str(SHOTS[0][0]) else (110 if float(shot[3]) > 0.5 else 36))
		for i: int in frames:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(out_dir + name + ".png"))
		print("PARK saved ", name)
	quit(0)
