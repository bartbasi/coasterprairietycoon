# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Every flat ride in a real ParkView at park zoom, running, day
## and night, one picture each (crop around the ride). Needs a window:
##   bash scripts/gpu.sh 900 --path . --resolution 1100x900 -s res://tests/content/ride_rank_sheet.gd -- out=<folder> batch=0 [per=22] [zoom=34] [ids=a,b] [up=2] [seq=5 tick_step=10 turns=1 riders=1] [crop=800x720] [lights=day,night]
## Also prints triangles and the moving parts of each ride.

const SPACING: int = 13
const COLS: int = 5

var park: Park
var view: ParkView
var args: Dictionary = {}
var ids: Array[String] = []
var spots: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var lib: DefLibrary = DefLoader.new().load_all()
	var all: Array[String] = []
	if args.has("ids"):
		for s: String in str(args["ids"]).split(","):
			all.append(s)
	else:
		for rid: String in lib.rides.keys():
			var d: RideDef = lib.rides[rid]
			if d.kind == "flat":
				all.append(rid)
		all.sort()
	var per: int = int(args.get("per", "22"))
	var b: int = int(args.get("batch", "0"))
	for i: int in range(b * per, mini(all.size(), (b + 1) * per)):
		ids.append(all[i])
	park = Park.new(lib, 5)
	park.world.setup(100, 100, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 100, 100), true)
	park.finance.add(park, "L01", 1000000000)
	for i: int in ids.size():
		var x: int = 18 + (i % COLS) * SPACING
		var y: int = 18 + (i / COLS) * SPACING
		var res: CommandResult = park.execute(RideArea.ride_place(ids[i], x, y, 0))
		if not res.ok:
			print("RANK refused ", ids[i], " ", res.error)
		var d2: RideDef = lib.rides[ids[i]]
		spots[ids[i]] = Vector2(float(x) + float(d2.footprint.x) * 0.5, float(y) + float(d2.footprint.y) * 0.5)
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	if str(args.get("riders", "1")) == "1":
		_board()
	_run.call_deferred()


## Keeps every ride in the middle of a long run. The run's own clock is
## "elapsed" ticks (20 a second) and the tool advances it, so parts move.
var elapsed: int = 700


func _force_running() -> void:
	var tick: int = park.clock.tick
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		ride.state = Ride.State.OPEN
		ride.phase = Ride.Phase.RUNNING
		ride.phase_start = tick - elapsed
		ride.phase_end = ride.phase_start + 3200


## Boards every ride with guests so riders show in the seats (riders=0 skips).
func _board() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		var n: int = ride.def.seats
		var list: PackedInt32Array = PackedInt32Array()
		for i: int in n:
			park.guests._spawn(park, park.clock.tick, rng)
			list.append(park.guests.next_id - 1)
		ride.riders = list


func _run() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.px_per_dp = 2.316
	rig.set_zoom(float(args.get("zoom", "34")))
	var out: String = str(args.get("out", "user://rank")).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out)
	var style: ModelStyle = ModelStyle.new()
	var first: bool = true
	var want: PackedStringArray = str(args.get("lights", "day,night")).split(",")
	var turns: int = int(args.get("turns", "1"))
	for night: float in [0.0, 1.0]:
		if not want.has("night" if night > 0.5 else "day"):
			continue
		view.set_night(night, 0)
		for id: String in ids:
			for tn: int in turns:
				if tn == 0:
					rig.rotate_quarter(-rig.quarter)
				else:
					rig.rotate_quarter(1)
				var t: Vector2 = spots[id]
				var f: Vector3 = Vector3(t.x * World.TILE, 0.0, t.y * World.TILE)
				f.y = park.world.ground_at(f.x, f.z) + float(args.get("up", "2"))
				rig.focus_on(f, true)
				elapsed = 700
				for i: int in (120 if first else 40):
					_force_running()
					view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
					await process_frame
				first = false
				var seq: int = int(args.get("seq", "1")) if tn == 0 else 1
				for s: int in seq:
					if s > 0:
						elapsed += int(args.get("tick_step", "10"))
						for i2: int in 3:
							_force_running()
							view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
							await process_frame
					await RenderingServer.frame_post_draw
					var img: Image = root.get_viewport().get_texture().get_image()
					var w: int = img.get_width()
					var h: int = img.get_height()
					var cw: int = int(str(args.get("crop", "800x720")).split("x")[0])
					var ch: int = int(str(args.get("crop", "800x720")).split("x")[1])
					img = img.get_region(Rect2i(w / 2 - cw / 2, h / 2 - ch / 2, cw, ch))
					var sfx: String = "_t%d" % tn
					if seq > 1:
						sfx += "_s%d" % s
					img.save_png(ProjectSettings.globalize_path("%s%s_%s%s.png" % [out, id, "night" if night > 0.5 else "day", sfx]))
	for id2: String in ids:
		var rd: RideDef = park.defs.rides[id2]
		var m: ModelResult = RideModels.build(rd.model, rd.model_params, style)
		var kinds: Dictionary = {}
		if m != null:
			for part: Dictionary in m.parts:
				kinds[str(part.get("anim", ""))] = int(kinds.get(str(part.get("anim", "")), 0)) + 1
		print("RANK ", id2, " tris=", m.triangles if m != null else -1, " parts=", m.parts.size() if m != null else -1, " ", kinds)
	quit(0)
