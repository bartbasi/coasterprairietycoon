# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A coaster with track lights (FEATURES F27) by day and by night, the train
## running, in one sheet. Needs a window:
##   bash scripts/gpu.sh 115 --path . --resolution 1400x1000 -s res://tests/content/extras_sheet.gd -- ride=wooden_coaster out=<png path> zoom=120
## ride is a coaster type with a built-in design. Arguments cx and cy say
## where in the picture the train is cropped to (0 to 1).

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var type_id: String = str(args.get("ride", "wooden_coaster"))
	var base: TrackDesign = null
	for id: String in lib.designs:
		if (lib.designs[id] as TrackDesign).ride == type_id:
			base = lib.designs[id]
			break
	if base == null:
		print("SHEET no design for ", type_id)
		quit(1)
		return
	var park: Park = Park.new(lib, 3)
	park.scenario.start(park, lib.designer())
	var placed: CommandResult = park.execute(DesignArea.design_place(base.to_dict(), 22, 24, 12, 0))
	if not placed.ok:
		print("SHEET design refused ", placed.error)
		quit(1)
		return
	var r: Ride = park.rides.ride(int(placed.data["id"]))
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	ModelStyle.set_motion(float(args.get("motion", "1")))
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(float(args.get("zoom", "120")))
	var t: TrackRide = r.track
	var train: TrackTrain = t.trains[0]
	var total: float = t.length()
	train.front = total * float(args.get("at", "0.45"))
	train.phase = TrackTrain.Phase.RUN
	var shots: Array[Image] = []
	var labels: PackedStringArray = ["without, day", "lights, day", "without, night", "lights, night"]
	for k: int in 4:
		var lit: bool = k % 2 == 1
		var night: bool = k >= 2
		r.extras = RideStore.extra_bit("track_lights") if lit else 0
		var pos: int = DayNight.position_at(park.clock.tick)
		park.clock.tick += posmod((9000 if night else 3000) - pos, DayNight.CYCLE_TICKS)
		rig.focus_on(t.car_transform(0, maxi(0, t.cars / 2), 0.0).origin, true)
		for i: int in 40:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		shots.append(root.get_viewport().get_texture().get_image())
		print("SHEET shot ", labels[k])
	var w: int = shots[0].get_width() / 2
	var h: int = shots[0].get_height() / 2
	var sheet: Image = Image.create(w * 2, h * 2, false, Image.FORMAT_RGB8)
	var cx: float = float(args.get("cx", "0.45"))
	var cy: float = float(args.get("cy", "0.34"))
	for i: int in 4:
		var x0: int = clampi(int(float(shots[i].get_width()) * cx) - w / 2, 0, shots[i].get_width() - w)
		var y0: int = clampi(int(float(shots[i].get_height()) * cy) - h / 2, 0, shots[i].get_height() - h)
		sheet.blit_rect(shots[i], Rect2i(x0, y0, w, h), Vector2i((i % 2) * w, (i / 2) * h))
	var path: String = str(args.get("out", "user://extras.png"))
	sheet.save_png(path)
	print("SHEET saved ", path)
	quit(0)
