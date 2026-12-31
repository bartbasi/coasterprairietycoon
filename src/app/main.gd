# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node
## The main scene. It shows the front door at once and loads the rest of the app
## (the shell in src/ui/, which holds the menus and the park screen,
## docs/ARCHITECTURE.md section 4) on worker threads behind it. When the shell is
## loaded it takes over with the same front door, so the player sees no change.
## A button pressed before that waits for the shell and is then carried out.
##
## This file and the front door must name as few classes as possible, because
## every class named here is loaded before the first frame (see src/app/lazy.gd).
## Lines that hold "coaster: " are timing marks that scripts/phone_check.sh reads.

var _door: UiFrontDoor = null
var _note: Label = null
var _shell: Control = null
var _pending: String = ""
var _retried: bool = false
## The warm up of the ride scripts (see _warm_tick): one pack at a time on quiet moments.
const WARM_EVERY_S: float = 1.0
## On the menus the packs load right after each other: no park needs the time, and on the
## Fold5 the slowest frame while a pack loaded there was 14.5 ms (2026-12-25).
const WARM_MENU_EVERY_S: float = 0.1
const WARM_QUIET_MS: int = 1500
const WARM_SETTLE_MS: int = 3000
const WARM_MIN_FPS: float = 45.0
var _warm_timer: Timer = null
var _last_input_ms: int = 0
var _warm_screen: String = ""
var _warm_since_ms: int = 0
var _app_paused: bool = false


func _ready() -> void:
	Lazy.request(&"shell")
	# The definitions load beside the shell, on a thread of their own, so the
	# tap on Play does not wait for them and the door does not stand still.
	Lazy.start_library()
	if OS.is_debug_build():
		add_child(FrameLog.new())
	var theme: Theme = UiTheme.make()
	UiScale.measure(get_viewport())
	_door = UiFrontDoor.new(UiScale.size_dp(get_viewport()).y < 560.0)
	_door.theme = theme
	_door.play_pressed.connect(_wait_for_shell.bind("START"))
	_door.info_pressed.connect(_wait_for_shell.bind("INFO"))
	_door.about_pressed.connect(_wait_for_shell.bind("ABOUT"))
	_door.settings_pressed.connect(_wait_for_shell.bind("SETTINGS"))
	add_child(_door)
	_note = Label.new()
	_note.text = "Just a moment..."
	_note.visible = false
	_note.theme = theme
	_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_note.offset_top = -UiScale.dp(128.0)
	_note.offset_bottom = -UiScale.dp(84.0)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", UiScale.sp(22.0))
	_note.add_theme_color_override("font_color", Color("1f2a5a"))
	_note.add_theme_color_override("font_outline_color", Color.WHITE)
	_note.add_theme_constant_override("outline_size", 6)
	_door.add_child(_note)
	_log_first_frame.call_deferred()


func _log_first_frame() -> void:
	await get_tree().process_frame
	print("coaster: front door at %d ms" % Time.get_ticks_msec())


func _process(_delta: float) -> void:
	if _shell != null:
		return
	if Lazy.is_loaded(&"shell"):
		# The hand-over waits for the definitions too. A tap until then shows the note.
		if Lazy.library_ready():
			_hand_over()
	elif Lazy.has_failed(&"shell"):
		if _retried:
			return
		# The background load failed. Say so, let the note draw, then load in front.
		_retried = true
		_note.text = "Loading took a wrong turn. Trying again..."
		_note.visible = true
		_hand_over_later.call_deferred()


## One frame after the note was shown: loads the shell here, in front.
func _hand_over_later() -> void:
	await get_tree().process_frame
	_hand_over()


## The engine must not shut down while a background load runs, or it prints
## script errors for files that are fine. Quit, close and the end of the scene
## all come through here.
func _exit_tree() -> void:
	Lazy.finish()
	Lazy.finish_saves()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_stop_warm_up()
		Lazy.finish()
		Lazy.finish_saves()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_app_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_app_paused = false


## A finger, a button or a key: the player is busy, so nothing is warmed for a moment.
## A mouse that only hovers does not count.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask == 0:
		return
	_last_input_ms = Time.get_ticks_msec()


## Loads the ride scripts that were not needed yet, one pack every second at the most,
## so the first ride of a kind the player picks does not wait for its scripts. The load
## itself runs on the pack thread (src/app/lazy.gd); this only asks. It asks only when
## nothing else is going on: the app is in front, nobody touched the screen for a
## moment, the frame rate is fine, the screen has been the same for a few seconds and,
## in a park, the park runs (not paused), no tool or card is open and it has built.
## On the menus none of that matters: there the packs load one straight after the other,
## so a park that is opened soon after the start waits for as few of them as possible.
func _start_warm_up() -> void:
	_warm_timer = Timer.new()
	_warm_timer.wait_time = WARM_MENU_EVERY_S
	_warm_timer.timeout.connect(_warm_tick)
	add_child(_warm_timer)
	_warm_timer.start()


func _stop_warm_up() -> void:
	if _warm_timer != null and is_instance_valid(_warm_timer):
		_warm_timer.stop()


func _warm_tick() -> void:
	if _app_paused or _shell == null or not is_instance_valid(_shell):
		return
	var now: int = Time.get_ticks_msec()
	var in_park: bool = is_instance_valid(_shell.get("park_screen") as Object)
	_warm_timer.wait_time = WARM_EVERY_S if in_park else WARM_MENU_EVERY_S
	if not in_park:
		_warm_screen = ""
		if not Lazy.warm_next_pack():
			print("coaster: ride models warm at %d ms" % now)
			_stop_warm_up()
		return
	if now - _last_input_ms < WARM_QUIET_MS or get_tree().paused:
		return
	if Performance.get_monitor(Performance.TIME_FPS) < WARM_MIN_FPS:
		return
	if not _warm_quiet(now):
		return
	var from: int = Time.get_ticks_usec()
	var more: bool = Lazy.warm_next_pack()
	if OS.is_debug_build():
		print("coaster: warm up asked at %d ms, took %.2f ms on the main thread" % [now, float(Time.get_ticks_usec() - from) / 1000.0])
	if not more:
		_stop_warm_up()


## True when the park is calm enough to warm: see _start_warm_up. Reads the shell by name.
func _warm_quiet(now: int) -> bool:
	var screen: Object = _shell.get("park_screen") as Object
	if not is_instance_valid(screen):
		return false
	var key: String = str(_shell.get("screen_id"))
	if key != _warm_screen:
		_warm_screen = key
		_warm_since_ms = now
		return false
	if now - _warm_since_ms < WARM_SETTLE_MS:
		return false
	if screen.get("view") == null:
		return false
	var runner: Object = screen.get("runner") as Object
	if runner != null and int(runner.get("speed")) == 0:
		return false
	var tools: Object = screen.get("tools") as Object
	if tools != null and str(tools.call("tool_name")) != "":
		return false
	return not bool(screen.call("has_layer"))


func _wait_for_shell(which: String) -> void:
	_pending = which
	_note.visible = true


func _hand_over() -> void:
	var script: GDScript = Lazy.script(&"shell")
	if script == null:
		push_error("The app shell could not be loaded.")
		_note.text = "The game could not start. Close it and open it again."
		_note.visible = true
		set_process(false)
		return
	var bench: Node = _timing_run()
	var shell: Control = script.new() as Control
	shell.name = "AppShell"
	_shell = shell
	var library: RefCounted = Lazy.take_library()
	if library != null:
		shell.set("defs", library)
		print("coaster: definitions loaded in %d ms, at %d ms" % [Lazy.library_ms(), Time.get_ticks_msec()])
	add_child(shell)
	if library != null:
		shell.call("_library")
	_door.queue_free()
	_door = null
	print("coaster: shell ready at %d ms" % Time.get_ticks_msec())
	if _pending == "SETTINGS":
		shell.call("open_settings")
	elif _pending != "":
		var screens: Dictionary = script.get_script_constant_map().get("Screen", {})
		shell.call("show_screen", screens.get(_pending, 0))
	set_process(false)
	if bench != null:
		add_child(bench)
		bench.call("run", shell)
		return
	_start_warm_up()


## Debug builds only: a measuring run, when someone asked for one by cable. The timing of a
## full park (src/app/phone_bench.gd) or the graphics check (src/render/render_probe.gd).
## Null on every normal start.
func _timing_run() -> Node:
	if not OS.is_debug_build():
		return null
	var key: StringName = &""
	if FileAccess.file_exists("user://dev/phone_bench/go"):
		key = &"phone_bench"
	elif FileAccess.file_exists("user://dev/render_probe/go"):
		key = &"render_probe"
	else:
		return null
	var script: GDScript = Lazy.script(key)
	if script == null or not bool(script.call("begin")):
		return null
	return script.new() as Node

