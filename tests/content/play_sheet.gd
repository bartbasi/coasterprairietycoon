# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Every flat ride and every stall in a real park view at one play zoom, by
## day, laid out in a grid, each as the player sees it on a phone. Needs a
## window. From the repo root:
##   bash scripts/gpu.sh 600 --path . --resolution 2200x1300 -s res://tests/content/play_sheet.gd -- zoom=30 what=rides
## what=rides or stalls (both by default); tag=<name> puts a tag in the file
## name. PNGs go to docs/art/beta/content/play_<what>_<tag>.png.

const RIDES: Array[String] = [
	"big_wheel", "bumper_boats", "bumper_cars", "carousel", "cinema_3d", "circus_tent", "flip_gondola", "freefall_tower",
	"fun_house", "great_pendulum", "haunted_house", "hedge_maze", "looping_ship", "mini_golf", "motion_simulator",
	"observation_tower", "rising_ring", "rocket_tower", "spin_drum", "spinning_cups", "spiral_slide", "swing_tower",
	"swinging_ship", "twisting_arm",
]
const STALLS: Array[String] = [
	"burger_stall", "pizza_stall", "hotdog_stall", "fries_stall", "chicken_stall", "noodle_stall", "taco_stall",
	"popcorn_stall", "cotton_candy_stall", "ice_cream_stall", "donut_stall", "pretzel_stall", "candy_apple_stall",
	"soft_drink_stall", "lemonade_stall", "coffee_stall", "hot_chocolate_stall", "balloon_shop", "hat_shop",
	"tshirt_shop", "plush_shop", "sunglasses_shop", "info_kiosk", "photo_booth", "cash_machine", "restroom", "first_aid",
]

var park: Park
var view: ParkView
var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _make(what: String) -> Vector2:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.world.setup(100, 70, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 100, 70), true)
	park.finance.add(park, "L01", 1000000000)
	var center: Vector2 = Vector2.ZERO
	if what == "pick":
		# ids=a,b,c in a row; a name that is a stall is placed as a stall.
		var ids: PackedStringArray = str(args.get("ids", "")).split(",")
		for i: int in ids.size():
			var x: int = 8 + i * int(args.get("space", "7"))
			var cmd: Dictionary = RideArea.stall_place(ids[i], x, 20, 0) if STALLS.has(ids[i]) else RideArea.ride_place(ids[i], x, 20, 0)
			var res: CommandResult = park.execute(cmd)
			if not res.ok:
				print("PARK refused ", ids[i], " ", res.error)
		center = Vector2(8.0 + float(ids.size() - 1) * float(args.get("space", "7")) * 0.5 + 2.0 + float(args.get("shift", "0")), 21.0)
	elif what == "scen":
		# ids=a,b,c: four of each in a row, one row per id.
		var sids: PackedStringArray = str(args.get("ids", "")).split(",")
		for i: int in sids.size():
			if sids[i] in ["bench", "lamp", "litter_bin"]:
				var tiles: Array = []
				for k2: int in 5:
					tiles.append([10 + k2 * 3, 14 + i * 3, park.world.tile_low(Vector2i(10 + k2 * 3, 14 + i * 3)), -1])
				park.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
				for k2: int in 5:
					for n: PathNode in park.world.paths.nodes_at(Vector2i(10 + k2 * 3, 14 + i * 3)):
						for e: int in 4:
							if park.execute(WorldArea.item_place(n.id, e, sids[i])).ok:
								break
				continue
			for k: int in 4:
				var res: CommandResult = park.execute(WorldArea.scenery_place(sids[i], 10 + k * 3, 14 + i * 3, 0))
				if not res.ok:
					res = park.execute(WorldArea.scenery_place_edge(sids[i], 10 + k * 4, 14 + i * 3, 0))
				if not res.ok:
					print("PARK refused ", sids[i], " ", res.error)
		center = Vector2(11.5, 14.0 + float(sids.size() - 1) * 1.5)
	elif what == "rides":
		for i: int in RIDES.size():
			var x: int = 8 + (i % 6) * 10
			var y: int = 10 + (i / 6) * 11
			var res: CommandResult = park.execute(RideArea.ride_place(RIDES[i], x, y, 0))
			if not res.ok:
				print("PARK refused ", RIDES[i], " ", res.error)
		center = Vector2(35.0, 28.0)
	else:
		for i: int in STALLS.size():
			var x: int = 8 + (i % 9) * 6
			var y: int = 10 + (i / 9) * 8
			var res: CommandResult = park.execute(RideArea.stall_place(STALLS[i], x, y, 0))
			if not res.ok:
				print("PARK refused ", STALLS[i], " ", res.error)
		center = Vector2(32.0, 22.0)
	return center


## run=1 keeps every ride running at full strength, so its parts move.
func _run_rides() -> void:
	if str(args.get("run", "0")) != "1":
		return
	var tick: int = park.clock.tick
	for id: int in park.rides.ids:
		var r: Ride = park.rides.by_id[id]
		r.phase = Ride.Phase.RUNNING
		r.phase_start = tick - 1000
		r.phase_end = tick + 1000


func _run() -> void:
	var tag: String = str(args.get("tag", "now"))
	var whats: PackedStringArray = str(args.get("what", "rides,stalls")).split(",")
	for what: String in whats:
		var center: Vector2 = _make(what)
		if view != null:
			view.queue_free()
			await process_frame
		view = ParkView.new()
		root.add_child(view)
		view.show_park(park)
		var rig: CameraRig = view.camera()
		rig.reduce_motion = true
		rig.set_zoom(float(args.get("zoom", "30")))
		var f: Vector3 = Vector3(center.x * World.TILE, 0.0, center.y * World.TILE)
		f.y = park.world.ground_at(f.x, f.z)
		rig.focus_on(f, true)
		rig.rotate_quarter(int(args.get("rot", "0")))
		view.set_night(float(args.get("night", "0")), 0)
		for i: int in 160:
			_run_rides()
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			if i == 3:
				view.set_night(float(args.get("night", "0")), 0)
			await process_frame
		await RenderingServer.frame_post_draw
		var strips: int = int(args.get("strip", "0"))
		if strips > 0:
			# strip=4 gap=45 crop=500,420: that many moments side by side, each
			# cropped round the middle of the view.
			var cs: PackedStringArray = str(args.get("crop", "500,420")).split(",")
			var cw: int = int(cs[0])
			var ch: int = int(cs[1])
			var sheet: Image = Image.create(cw * strips, ch, false, Image.FORMAT_RGBA8)
			for k: int in strips:
				for i: int in int(args.get("gap", "45")):
					park.tick()
					_run_rides()
					view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
					await process_frame
				await RenderingServer.frame_post_draw
				var full: Image = root.get_viewport().get_texture().get_image()
				full.convert(Image.FORMAT_RGBA8)
				var x0: int = maxi(0, full.get_width() / 2 - cw / 2)
				var y0: int = maxi(0, full.get_height() / 2 - ch / 2)
				sheet.blit_rect(full, Rect2i(x0, y0, cw, ch), Vector2i(k * cw, 0))
			sheet.save_png(ProjectSettings.globalize_path("res://docs/art/beta/content/play_strip_%s.png" % tag))
			print("PARK saved strip ", tag)
			continue
		var turns: int = int(args.get("turns", "1"))
		for q: int in turns:
			if q > 0:
				# turns=4: the next quarter turn of the camera, then a new picture.
				rig.rotate_quarter(1)
				for i: int in 90:
					_run_rides()
					view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
					await process_frame
				await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			var suffix: String = "" if turns == 1 else "_q%d" % q
			var path: String = "res://docs/art/beta/content/play_%s_%s%s.png" % [what, tag, suffix]
			img.save_png(ProjectSettings.globalize_path(path))
			print("PARK saved ", path)
	quit(0)
