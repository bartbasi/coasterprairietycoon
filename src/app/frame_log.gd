# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name FrameLog
extends Node
## Debug builds only (main.gd adds it only when OS.is_debug_build() is true, so a
## release build never has it). Every 10 seconds it prints one line with the mean,
## the 95th percentile and the worst frame time of those seconds, the draw calls of
## the last frame, the guests in the park and the name of the screen:
##     coaster: frames mean 16.80 ms p95 20.10 ms worst 45.0 ms 59.5 fps draws 812 guests 1203 screen PARK mem 640 MB
## A frame of 250 ms or more is printed at once, whatever its length:
##     coaster: long frame 5712 ms at 41800 ms
## Two more marks, once each time they happen, in ms since the engine started:
##     coaster: play list at 6120 ms        the park list (Play) is on screen
##     coaster: park opened at 9300 ms      a park screen has its view built
## scripts/phone_check.sh reads these lines from the phone's log, and so can a
## person with `adb logcat`. It reads the park and the shell by name and never
## changes them. It makes no network call and writes no file.

const EVERY_S: float = 10.0
## A gap longer than this is a pause (the app was in the background), not a frame.
const PAUSE_S: float = 3.0
## A frame this long or longer is printed by itself.
const LONG_FRAME_MS: float = 250.0

var _frames: PackedFloat32Array = PackedFloat32Array()
var _last_us: int = 0
var _window_us: int = 0
var _screens: Dictionary = {}
var _last_screen: String = ""
var _park_wait: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_us = Time.get_ticks_usec()
	_window_us = _last_us


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_us) / 1000.0
	_last_us = now
	if ms < PAUSE_S * 1000.0:
		_frames.append(ms)
	if ms >= LONG_FRAME_MS:
		# Also a gap over PAUSE_S, which the 10 second line leaves out. A frame this
		# long is a stand still the player feels (or the app was in the background).
		print("coaster: long frame %d ms at %d ms" % [roundi(ms), Time.get_ticks_msec()])
	if float(now - _window_us) / 1000000.0 >= EVERY_S:
		_report()
		_frames = PackedFloat32Array()
		_window_us = now
	_watch_screens()


## Prints the play list mark and the park opened mark. The shell sets the screen
## first and builds it in the same call, so a frame that sees the new screen
## is the first one after the build.
func _watch_screens() -> void:
	var screen_now: String = _screen_name()
	if screen_now != _last_screen:
		_last_screen = screen_now
		if screen_now == "START":
			print("coaster: play list at %d ms" % Time.get_ticks_msec())
		_park_wait = screen_now == "PARK"
	if _park_wait and _park_view_built():
		_park_wait = false
		print("coaster: park opened at %d ms" % Time.get_ticks_msec())


## True when the park screen has made its view. Read by name.
func _park_view_built() -> bool:
	var shell: Node = get_parent().get_node_or_null("AppShell") if get_parent() != null else null
	if shell == null:
		return false
	var screen: Object = shell.get("park_screen") as Object
	if screen == null or not is_instance_valid(screen):
		return false
	return screen.get("view") != null


func _report() -> void:
	if _frames.size() < 2:
		return
	var sorted: PackedFloat32Array = _frames.duplicate()
	sorted.sort()
	var total: float = 0.0
	for ms: float in _frames:
		total += ms
	var mean: float = total / float(_frames.size())
	var p95: float = sorted[mini(int(float(sorted.size()) * 0.95), sorted.size() - 1)]
	var worst: float = sorted[sorted.size() - 1]
	var draws: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("coaster: frames mean %.2f ms p95 %.2f ms worst %.1f ms %.1f fps draws %d guests %d screen %s mem %d MB" % [
		mean, p95, worst, 1000.0 / maxf(mean, 0.001), draws, _guests(), _screen_name(), OS.get_static_memory_usage() / 1048576])


## The name of the screen the shell shows (FRONT, START, PARK ...), "BOOT" before the
## shell has taken over.
func _screen_name() -> String:
	var shell: Node = get_parent().get_node_or_null("AppShell") if get_parent() != null else null
	if shell == null:
		return "BOOT"
	if _screens.is_empty():
		var shell_script: Script = shell.get_script() as Script
		var screens: Dictionary = shell_script.get_script_constant_map().get("Screen", {}) if shell_script != null else {}
		for key: Variant in screens:
			_screens[screens[key]] = str(key)
		if _screens.is_empty():
			_screens[-1] = "?"
	return str(_screens.get(shell.get("screen_id"), "?"))


## Guests inside the park, 0 when no park is open. Read by name, so this file
## names no park class.
func _guests() -> int:
	var shell: Node = get_parent().get_node_or_null("AppShell") if get_parent() != null else null
	if shell == null:
		return 0
	var screen: Object = shell.get("park_screen") as Object
	if screen == null or not is_instance_valid(screen):
		return 0
	var park: Object = screen.get("park") as Object
	if park == null:
		return 0
	var guests: Object = park.get("guests") as Object
	if guests == null:
		return 0
	return int(guests.get("in_park"))
