# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Times the win moment's snapshot (UiParkScreen._win_moment()): a park opens
## in the real app shell, the win moment starts and is skipped after a few
## frames, then every frame is timed until the end card is up. Prints the
## slowest frame from the skip to the card, the frames it took and the
## picture's size. Needs a window and a user data folder of its own:
##     APPDATA=<scratch folder> bash scripts/gpu.sh 240 --path . --resolution 934x778 --audio-driver Dummy -s res://tests/render/win_shot_timing.gd

var shell: UiAppShell


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	shell = UiAppShell.new()
	root.add_child(shell)
	_run.call_deferred()


func _frame() -> float:
	var t: int = Time.get_ticks_usec()
	await process_frame
	return (Time.get_ticks_usec() - t) / 1000.0


func _run() -> void:
	for f: int in 30:
		await _frame()
	for round: int in 3:
		shell._begin_new("clover_meadow_slice")
		var screen: UiParkScreen = shell.park_screen
		for f: int in 90:
			await _frame()
		screen.park.scenario.outcome = ScenarioState.Outcome.WON
		screen.call(&"_win_moment")
		for f: int in 20:
			await _frame()
		screen._win_skipped = true
		var worst: float = 0.0
		var frames: int = 0
		var log: PackedStringArray = PackedStringArray()
		while frames < 120 and not _card_up(screen):
			var ms: float = await _frame()
			log.append("%.0f" % ms)
			worst = maxf(worst, ms)
			frames += 1
		for f: int in 5:
			var ms: float = await _frame()
			log.append("%.0f" % ms)
			worst = maxf(worst, ms)
		var pic: Texture2D = screen.get("_win_picture")
		print("WINSHOT round %d: slowest frame from the skip to the card %.1f ms, card after %d frames, picture %s; frames %s" % [round, worst, frames, str(pic.get_size()) if pic != null else "none", " ".join(log)])
		shell.show_screen(UiAppShell.Screen.FRONT)
		for f: int in 20:
			await _frame()
	# The parts on their own, with vsync on as in play: a picture read back
	# with get_image() (it waits for the frames in flight) and its resize.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var reads: PackedStringArray = PackedStringArray()
	var sizes: PackedStringArray = PackedStringArray()
	for k: int in 5:
		for f: int in 5:
			await process_frame
		var t: int = Time.get_ticks_usec()
		var img: Image = root.get_viewport().get_texture().get_image()
		var t1: int = Time.get_ticks_usec()
		img.resize(720, maxi(1, img.get_height() * 720 / img.get_width()), Image.INTERPOLATE_BILINEAR)
		var t2: int = Time.get_ticks_usec()
		reads.append("%.1f" % ((t1 - t) / 1000.0))
		sizes.append("%.1f" % ((t2 - t1) / 1000.0))
	print("WINSHOT parts with vsync: get_image ms %s; resize to 720 ms %s" % [" ".join(reads), " ".join(sizes)])
	quit(0)


func _card_up(screen: UiParkScreen) -> bool:
	for layer: Control in screen.layers:
		if is_instance_valid(layer) and layer is UiModal:
			return true
	return false
