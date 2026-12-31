# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Stalls and rides in a real ParkView, placed with real commands beside a
## paved path, at play zoom, by day and at night, seen from the front and from
## behind. Needs a window. From the repo root:
##   bash scripts/gpu.sh 300 --path . --resolution 1600x1000 -s res://tests/content/look_sheet.gd -- out=C:/some/folder
## Optional: shots=a,b (names from SHOTS), zoom=N to override every zoom.
## draws=1 instead prints the draw calls of a park with 20 rides at three
## zooms, and how many of them are the far gate MultiMeshes, then quits.
## gates=1 builds one ride of each gate look with its gates and a ghost gate
## of each look, and shoots gates_a/b (day and night) at zoom 40.

const STALLS: Array[String] = [
	"burger_stall", "pizza_stall", "hotdog_stall", "fries_stall", "chicken_stall", "noodle_stall", "taco_stall",
	"popcorn_stall", "cotton_candy_stall", "ice_cream_stall", "donut_stall", "pretzel_stall", "candy_apple_stall",
	"soft_drink_stall", "lemonade_stall", "coffee_stall", "hot_chocolate_stall", "balloon_shop", "hat_shop",
	"tshirt_shop", "plush_shop", "sunglasses_shop", "info_kiosk", "photo_booth", "cash_machine", "restroom", "first_aid",
]
const RIDES: Array[String] = [
	"hedge_maze", "mini_golf", "fun_house", "spiral_slide", "observation_tower", "motion_simulator",
	"spinning_cups", "carousel", "twisting_arm", "swing_tower", "rowing_boats", "swan_boats", "bumper_boats", "circus_tent",
]
const GATE_RIDES: Array[String] = ["carousel", "swinging_ship", "rocket_tower", "hedge_maze", "freefall_tower", "bumper_boats"]
const GATE_LOOKS: Array[String] = ["circus", "pirate", "space", "garden", "thrill", "water"]
const MORE_RIDES: Array[String] = ["big_wheel", "rocket_tower", "freefall_tower", "spin_drum", "great_pendulum", "rising_ring", "flip_gondola", "looping_ship", "swinging_ship", "cinema_3d", "haunted_house", "spiral_slide"]
## name, focus tile, zoom, night, quarter turns of the view.
const SHOTS: Array = [
	["stalls_a_day", Vector2(15, 31), 52.0, 0.0, 0],
	["stalls_a_day_back", Vector2(15, 31), 52.0, 0.0, 2],
	["stalls_a_night", Vector2(15, 31), 52.0, 1.0, 0],
	["stalls_a_night_back", Vector2(15, 31), 52.0, 1.0, 2],
	["stalls_b_day", Vector2(32, 31), 52.0, 0.0, 0],
	["stalls_b_day_back", Vector2(32, 31), 52.0, 0.0, 2],
	["stalls_b_night", Vector2(32, 31), 52.0, 1.0, 0],
	["stalls_b_night_back", Vector2(32, 31), 52.0, 1.0, 2],
	["stalls_c_day", Vector2(54, 31), 52.0, 0.0, 0],
	["stalls_c_night", Vector2(54, 31), 52.0, 1.0, 0],
	["rides_a_day", Vector2(17, 46), 40.0, 0.0, 0],
	["rides_a_night", Vector2(17, 46), 40.0, 1.0, 0],
	["rides_b_day", Vector2(40, 46), 40.0, 0.0, 0],
	["rides_b_night", Vector2(40, 46), 40.0, 1.0, 0],
	["gates_a_day", Vector2(12, 41), 44.0, 0.0, 0],
	["gates_a_night", Vector2(12, 41), 44.0, 1.0, 0],
	["gates_b_day", Vector2(34, 41), 44.0, 0.0, 0],
	["gates_b_night", Vector2(34, 41), 44.0, 1.0, 0],
	["gate_circus_day", Vector2(7.0, 38.5), 110.0, 0.0, 0],
	["gate_circus_night", Vector2(7.0, 38.5), 110.0, 1.0, 0],
	["gate_pirate_day", Vector2(17.0, 38.5), 110.0, 0.0, 0],
	["gate_pirate_night", Vector2(17.0, 38.5), 110.0, 1.0, 0],
	["gate_space_day", Vector2(27.0, 38.5), 110.0, 0.0, 0],
	["gate_space_night", Vector2(27.0, 38.5), 110.0, 1.0, 0],
	["gate_garden_day", Vector2(37.0, 38.5), 110.0, 0.0, 0],
	["gate_garden_night", Vector2(37.0, 38.5), 110.0, 1.0, 0],
	["gate_thrill_day", Vector2(47.0, 38.5), 110.0, 0.0, 0],
	["gate_thrill_night", Vector2(47.0, 38.5), 110.0, 1.0, 0],
	["gate_water_day", Vector2(57.0, 38.5), 110.0, 0.0, 0],
	["gate_water_night", Vector2(57.0, 38.5), 110.0, 1.0, 0],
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
	park.world.setup(80, 64 if not args.has("draws") else 110, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 80, 110), true)
	park.finance.add(park, "L01", 1000000000)
	var w: World = park.world
	var stroke: Array = []
	for px: int in range(4, 70):
		stroke.append(WorldArea.ground_tile(w, Vector2i(px, 31)))
	_do(WorldArea.path_place(stroke, PathNode.KIND_PATH, "paved"))
	# Stalls on both sides of the path, every other tile, fronts toward it.
	for i: int in STALLS.size():
		var x: int = 6 + (i / 2) * 4
		if i % 2 == 0:
			_do(RideArea.stall_place(STALLS[i], x, 29, 0))
		else:
			_do(RideArea.stall_place(STALLS[i], x, 33, 2))
	var rx: int = 6
	var ry: int = 40
	var ids: Array[String] = RIDES.duplicate()
	if args.has("gates"):
		ids = GATE_RIDES.duplicate()
	if args.has("draws"):
		ids.append_array(MORE_RIDES)
	for id: String in ids:
		_do(RideArea.ride_place(id, rx, ry, 0))
		rx += 10
		if rx > 66:
			rx = 6
			ry += 12


func _draws() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	view.set_night(0.0, 0)
	# Give every ride a gate pair on the row above it, as a path would.
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		ride.entrance = ride.tile + Vector2i(0, -1)
		ride.exit = ride.tile + Vector2i(1, -1)
	for zoom: float in [8.0, 24.0, 40.0]:
		rig.set_zoom(zoom)
		rig.focus_on(Vector3(40.0 * World.TILE, 0.0, 46.0 * World.TILE), true)
		for i: int in 40:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var all: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		var gate_draws: int = 0
		for n: Node in view.find_children("FarGates*", "MultiMeshInstance3D", true, false) + view.find_children("FarExits*", "MultiMeshInstance3D", true, false):
			var m: MultiMeshInstance3D = n as MultiMeshInstance3D
			if m.is_visible_in_tree() and m.multimesh.instance_count > 0:
				gate_draws += 1
		for n2: Node in view.find_children("Far*", "MultiMeshInstance3D", true, false):
			print("DRAWS   ", n2.name, " ", (n2 as MultiMeshInstance3D).multimesh.instance_count, " vis ", (n2 as MultiMeshInstance3D).is_visible_in_tree())
		print("DRAWS zoom ", zoom, " rides ", park.rides.ids.size(), " total ", all, " far gate multimeshes drawn ", gate_draws)
	quit(0)


## One gate pair on the row above every ride, and a ghost gate of each look.
func _gates() -> void:
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		ride.entrance = ride.tile + Vector2i(0, -1)
		ride.exit = ride.tile + Vector2i(1, -1)
		ride.entrance_dir = 0
		ride.exit_dir = 0
	for i: int in GATE_LOOKS.size():
		var gx: float = (6.0 + 10.0 * float(i) + 2.5) * World.TILE
		var gz: float = 36.0 * World.TILE
		view.show_ghost_gate(Vector3(gx, park.world.ground_at(gx, gz), gz), 2, i % 2 == 1, true, GATE_LOOKS[i])


func _run() -> void:
	if args.has("gates"):
		_gates()
	if args.has("draws"):
		await _draws()
		return
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	var wanted: PackedStringArray = PackedStringArray()
	if args.has("shots"):
		wanted = str(args["shots"]).split(",")
	var turns: int = 0
	var first: bool = true
	for shot: Array in SHOTS:
		var name: String = str(shot[0])
		if not wanted.is_empty() and not wanted.has(name):
			continue
		var want_turns: int = int(shot[4])
		if want_turns != turns:
			rig.rotate_quarter(want_turns - turns)
			turns = want_turns
		var t: Vector2 = shot[1]
		var zoom: float = float(args["zoom"]) if args.has("zoom") else float(shot[2])
		rig.set_zoom(zoom)
		var f: Vector3 = Vector3((t.x + 0.5) * World.TILE, 0.0, (t.y + 0.5) * World.TILE)
		f.y = park.world.ground_at(f.x, f.z)
		rig.focus_on(f, true)
		view.set_night(float(shot[3]), 0)
		var frames: int = 90 if first else 45
		first = false
		for i: int in frames:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(out_dir + name + ".png"))
		print("PARK saved ", name)
	quit(0)
