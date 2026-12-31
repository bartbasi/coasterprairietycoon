# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Rides in their own colors and in two ready color sets, one ride per row, by
## day. Needs a window:
##   bash scripts/gpu.sh 110 --path . --resolution 2200x1300 -s res://tests/content/paint_sheet.gd -- ids=a,b,c zoom=30 out=<png path> kind=rides|stalls
## kind=stalls places stalls instead of rides.

const SET_IDS: Array[Array] = [
	["", "", "", ""],
	["cherry", "white", "sunshine", "royal"],
	["forest", "lime", "timber", "orange"],
]

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _set_of(j: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for id: Variant in SET_IDS[j]:
		var found: int = -1
		for i: int in PaintPalette.count():
			if PaintPalette.id_of(i) == str(id):
				found = i
		out.append(found)
	return out


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 5)
	park.world.setup(100, 70, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 100, 70), true)
	park.finance.add(park, "L01", 1000000000)
	var ids: PackedStringArray = str(args.get("ids", "")).split(",")
	var stalls: bool = str(args.get("kind", "rides")) == "stalls"
	var gap: int = int(args.get("gap", "13"))
	var lake: Rect2i = Rect2i(4, 4, gap * 3 + 4, 12)
	if str(args.get("lake", "0")) == "1":
		# A lake, for the boats: each ride sits on the south shore.
		for ly: int in range(lake.position.y + 1, lake.end.y):
			for lx: int in range(lake.position.x + 1, lake.end.x):
				park.world.set_corner(lx, ly, 8)
		for ly2: int in range(lake.position.y, lake.end.y):
			for lx2: int in range(lake.position.x, lake.end.x):
				park.world.set_water(Vector2i(lx2, ly2), 10)
	for i: int in ids.size():
		for j: int in 3:
			var x: int = 8 + j * gap
			var y: int = 8 + i * gap
			if str(args.get("lake", "0")) == "1":
				y = lake.end.y
			var cmd: Dictionary = RideArea.stall_place(ids[i], x, y, 0) if stalls else RideArea.ride_place(ids[i], x, y, 0)
			var res: CommandResult = park.execute(cmd)
			if not res.ok:
				print("PAINT refused ", ids[i], " ", res.error)
	for rid: int in park.rides.ids:
		var r: Ride = park.rides.ride(rid)
		r.paint = _set_of(clampi((r.tile.x - 8) / gap, 0, 2))
	for sid: int in park.stalls.by_id:
		var s: Stall = park.stalls.by_id[sid]
		s.paint = _set_of(clampi((s.tile.x - 8) / gap, 0, 2))
	if str(args.get("extras", "0")) == "1":
		for rid2: int in park.rides.ids:
			park.rides.ride(rid2).extras = 15
		for sid2: int in park.stalls.by_id:
			(park.stalls.by_id[sid2] as Stall).counters = 2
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
	rig.set_zoom(float(args.get("zoom", "30")))
	for q: int in int(args.get("rot", "0")):
		rig.rotate_quarter(1)
	var cx: float = 8.0 + float(gap) + 2.0
	var cy: float = 8.0 + float(ids.size() - 1) * float(gap) * 0.5 + 2.0
	var f: Vector3 = Vector3(cx * World.TILE, 0.0, cy * World.TILE)
	f.y = park.world.ground_at(f.x, f.z)
	rig.focus_on(f, true)
	for i: int in 100:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = str(args.get("out", "user://paint.png"))
	root.get_viewport().get_texture().get_image().save_png(path)
	print("PAINT saved ", path)
	quit(0)
