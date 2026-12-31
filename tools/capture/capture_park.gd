# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Plays a bot park for a while inside the real park screen (UiParkScreen), then
## saves screenshots at three window sizes: the Fold5 inner screen (2176 x 1812),
## a landscape phone (2316 x 904) and a desktop screen (1920 x 1080). Each size
## gets the plain park screen and the park screen with a ride panel open.
## Needs a window, so do not use --headless. From the repo root:
##
##   timeout 600 godot --path . --script res://tools/capture/capture_park.gd
##   timeout 600 godot --path . --script res://tools/capture/capture_park.gd -- --months=3 --sizes=1920x1080
##
## PNGs go to docs/reviews/beta_shots/. Each screen is drawn in a SubViewport of
## the exact size, so a size larger than the monitor still works.
## The park comes from UiParkScreen.start_new, which seeds from the clock, so
## two captures differ a little. The bot drives that same park through commands.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const OUT: String = "res://docs/reviews/beta_shots/"

var _months: int = 3
var _sizes: Array[Vector2i] = [Vector2i(2176, 1812), Vector2i(2316, 904), Vector2i(1920, 1080)]
var _frames_settle: int = 40


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--months="):
			_months = clampi(int(arg.get_slice("=", 1)), 1, 24)
		elif arg.begins_with("--sizes="):
			_sizes.clear()
			for text: String in arg.get_slice("=", 1).split(",", false):
				_sizes.append(Vector2i(int(text.get_slice("x", 0)), int(text.get_slice("x", 1))))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	var library: DefLibrary = ParkSetup.library()
	var scenario: ScenarioDef = library.scenarios.get(ParkSetup.SLICE)
	if scenario == null:
		print("capture: the slice scenario is not loaded, nothing to capture")
		quit(2)
		return
	var viewport: SubViewport = SubViewport.new()
	viewport.size = _sizes[0]
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var screen: UiParkScreen = UiParkScreen.new()
	viewport.add_child(screen)
	var problem: String = screen.start_new(library, scenario, null)
	if problem != "":
		print("capture: start_new failed: " + problem)
		quit(2)
		return
	var park: Park = screen.park
	var missing: PackedStringArray = ParkSetup.problems(park)
	if not missing.is_empty():
		print("capture: parts missing: " + "; ".join(missing))
		quit(2)
		return
	screen.set_speed(0)
	var bot: RefCounted = Autopilot.new()
	# Play in slices of a day, drawing a frame in between so the views follow.
	var days: int = _months * SimClock.DAYS_PER_MONTH
	for d: int in days:
		bot.run(park, SimClock.TICKS_PER_DAY)
		if d % 8 == 0:
			await process_frame
	print("capture: %s" % ParkSetup.line(park))
	for line: String in bot.notes:
		print("capture: note: " + line)
	screen.set_speed(1)
	var shots: int = 0
	for size: Vector2i in _sizes:
		viewport.size = size
		await _settle()
		shots += await _save(viewport, "park_%dx%d" % [size.x, size.y])
		if not park.rides.ids.is_empty():
			screen.open_panel("ride", park.rides.ids[0])
			await _settle()
			shots += await _save(viewport, "ride_panel_%dx%d" % [size.x, size.y])
			screen.handle_back()
	print("capture: saved %d screenshots to %s" % [shots, OUT])
	quit(0)


func _settle() -> void:
	for i: int in _frames_settle:
		await process_frame


func _save(viewport: SubViewport, name: String) -> int:
	await RenderingServer.frame_post_draw
	var img: Image = viewport.get_texture().get_image()
	if img == null or img.is_empty():
		print("capture: no image for " + name)
		return 0
	var path: String = "%s%s.png" % [OUT, name]
	var err: Error = img.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		print("capture: could not save %s (error %d)" % [path, err])
		return 0
	print("capture: saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	return 1
