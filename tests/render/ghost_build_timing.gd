# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Times the track ghost of the three biggest ready made coasters in the real
## ParkView, the way the design tool shows it (clear, then show, every
## change): the first show, a drag of 12 tiles and four turns. Prints the
## slowest frame of each and how many frames the ghost took to show. Needs a
## window:
##     bash scripts/gpu.sh 200 --path . --resolution 960x600 -s res://tests/render/ghost_build_timing.gd
## GHOST_LOG=1 prints every frame until each ghost shows: ms, T where the
## track build ended, M where the tile marks ended, /g the GPU ms.

const SETTLE: int = 120

var park: Park
var view: ParkView


## The slowest clear and show call alone, ms, over the run of one design.
var show_worst: float = 0.0


func _initialize() -> void:
	# Frame times are the work, not the wait for the screen.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var lib: DefLoader = DefLoader.new()
	var defs: DefLibrary = lib.load_all()
	park = Park.new(defs, 7)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 128, "terrain": "flat", "seed": 3}))
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred(defs)


func _run(defs: DefLibrary) -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(20.0)
	# The biggest three designs by pieces.
	var ids: Array = defs.designs.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool:
		var da: TrackDesign = defs.designs[a]
		var db: TrackDesign = defs.designs[b]
		return da.front.size() + da.back.size() > db.front.size() + db.back.size())
	# A slope from x = 70 east, a meter every three tiles, for the drag over
	# uneven ground.
	var base: int = park.world.corner(70, 40)
	for y: int in park.world.height + 1:
		for x: int in range(70, park.world.width + 1):
			@warning_ignore("integer_division")
			park.world.set_corner(x, y, base + (x - 70) / 3)
	for f: int in 20:
		await _frame()
	for n: int in 3:
		var d: TrackDesign = defs.designs[ids[n]]
		var at: Vector2i = Vector2i(40, 40)
		var z: int = park.world.tile_low(at)
		rig.focus_on(Vector3(at.x * World.TILE, float(z), at.y * World.TILE), true)
		var segs: Array[TrackSegment] = DesignTool.plan(d, at, z, 0)
		# First show.
		var first: Array = await _show_and_wait(segs, d, true)
		# A drag of 12 tiles, one a frame.
		var drag_worst: float = 0.0
		for k: int in 12:
			var moved: Array[TrackSegment] = DesignTool.plan(d, at + Vector2i(k + 1, 0), z, 0)
			drag_worst = maxf(drag_worst, await _show_frame(moved, d, true))
		for f: int in 10:
			drag_worst = maxf(drag_worst, await _frame())
		# Four turns.
		var turn_worst: float = 0.0
		var turn_frames: int = 0
		for r: int in range(1, 5):
			var turned: Array[TrackSegment] = DesignTool.plan(d, at + Vector2i(12, 0), z, r % 4)
			var got: Array = await _show_and_wait(turned, d, true)
			turn_worst = maxf(turn_worst, float(got[0]))
			turn_frames = maxi(turn_frames, int(got[1]))
		# A drag over the slope, one tile a frame, high enough to clear it:
		# each step is other ground, so the old ghost moves along and the
		# new one is built.
		var high: int = base + 30
		var builds: int = int(view.ghosts.get("track_builds"))
		var slope_worst: float = 0.0
		var sig_worst: float = 0.0
		for k: int in 12:
			var over: Array[TrackSegment] = DesignTool.plan(d, Vector2i(74 + k, 40), high, 0)
			var ts: int = Time.get_ticks_usec()
			view.ghosts.call("_ground_sig", over, over[0].frame_at(0.0).origin)
			sig_worst = maxf(sig_worst, (Time.get_ticks_usec() - ts) / 1000.0)
			slope_worst = maxf(slope_worst, await _show_frame(over, d, true))
		var last: Array[TrackSegment] = DesignTool.plan(d, Vector2i(85, 40), high, 0)
		var settle: Array = await _show_and_wait(last, d, true)
		slope_worst = maxf(slope_worst, float(settle[0]))
		print("SLOPE %s: drag slowest frame %.1f ms, %d builds, last shown after %d frames, slowest ground signature %.2f ms" % [d.id, slope_worst, int(view.ghosts.get("track_builds")) - builds, int(settle[1]), sig_worst])
		rig.focus_on(Vector3((at.x + 12) * World.TILE, float(z), at.y * World.TILE), true)
		# Refused: shows at once on the ghost that is up.
		var bad_ms: float = await _show_frame(DesignTool.plan(d, at + Vector2i(12, 0), z, 0), d, false)
		print("GHOSTS %s (%d pieces): first show slowest frame %.1f ms, shown after %d frames; drag slowest %.1f ms; turn slowest %.1f ms, shown after %d frames; refused %.1f ms; slowest show call %.1f ms" % [d.id, d.front.size() + d.back.size(), float(first[0]), int(first[1]), drag_worst, turn_worst, turn_frames, bad_ms, show_worst])
		show_worst = 0.0
		view.clear_ghost()
		for f: int in 10:
			await _frame()
	quit(0)


## One frame of the tool: clear, show. Returns the frame's time in ms.
func _show_frame(segs: Array[TrackSegment], d: TrackDesign, ok: bool) -> float:
	var t: int = Time.get_ticks_usec()
	view.clear_ghost()
	view.show_ghost_track(segs, ok, d.ride_def)
	show_worst = maxf(show_worst, (Time.get_ticks_usec() - t) / 1000.0)
	view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	await process_frame
	return (Time.get_ticks_usec() - t) / 1000.0


## Shows the ghost once, then waits up to SETTLE frames for the ghost of
## exactly these pieces to be up. Returns [slowest frame ms, frames until
## shown].
func _show_and_wait(segs: Array[TrackSegment], d: TrackDesign, ok: bool) -> Array:
	var worst: float = await _show_frame(segs, d, ok)
	var frames: int = 1
	var log: PackedStringArray = PackedStringArray(["%.0f" % worst])
	while frames < SETTLE and not _shows(segs, d):
		var tj: bool = view.ghosts.get("_track_job") != null
		var mj: bool = view.ghosts.get("_marks_job") != null
		var ms: float = await _frame()
		var tag: String = ("T" if tj and view.ghosts.get("_track_job") == null else "") + ("M" if mj and view.ghosts.get("_marks_job") == null else "")
		log.append("%.0f%s/g%.0f" % [ms, tag, RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())])
		worst = maxf(worst, ms)
		frames += 1
	log.append("|")
	for f: int in 5:
		var ms2: float = await _frame()
		log.append("%.0f/g%.0f" % [ms2, RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())])
		worst = maxf(worst, ms2)
	if OS.get_environment("GHOST_LOG") != "":
		print("FRAMES ", " ".join(log))
	return [worst, frames]


## True when a visible track ghost layer ends where these pieces end.
func _shows(segs: Array[TrackSegment], d: TrackDesign) -> bool:
	if not view.ghosts.has_method("track_shown_for"):
		return true
	return bool(view.ghosts.call("track_shown_for", segs, d.ride_def))


func _frame() -> float:
	var t: int = Time.get_ticks_usec()
	view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	await process_frame
	return (Time.get_ticks_usec() - t) / 1000.0
