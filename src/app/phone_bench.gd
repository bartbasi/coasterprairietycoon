# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node
## Times a full park on a real phone. Debug builds only: main.gd reads this file
## only when OS.is_debug_build() is true and the mark file is there. Someone with a
## cable puts two files in the app's own storage, the mark and a saved park:
##     user://dev/phone_bench/go
##     user://dev/phone_bench/parks/bench.json
## The mark is deleted first thing, so the next start is a normal one. Every save and
## setting of this run goes to user://dev/phone_bench/ and never to the player's
## parks. The game plays the park at 1x, then at 4x, prints a line every 10 seconds
## and closes itself:
##     coaster: bench 4x ticks 800 of 800 mean 6.10 ms worst 21.3 ms guests 1995 top guests 4.02 stalls 0.80 rides 0.71
## src/app/frame_log.gd prints the frame times beside it.

const MARK: String = "user://dev/phone_bench/go"
const SLOT: String = "bench"
const EVERY_S: float = 10.0
## Each part of the run: the speed, and for how many seconds.
const PLAN: Array[Vector2i] = [Vector2i(1, 60), Vector2i(4, 120), Vector2i(1, 60)]

var _screen: UiParkScreen = null
var _step: int = 0
var _step_left: float = 0.0
var _window_s: float = 0.0
var _parts: PackedInt64Array = PackedInt64Array()
var _ticks: int = 0
var _tick_us: int = 0
var _worst_us: int = 0
var _last_us: int = 0


## Before the shell is made: takes the mark away and turns the saves to the
## timing folder. False when the mark could not be taken away, and then the
## game starts as always.
static func begin() -> bool:
	if DirAccess.remove_absolute(MARK) != OK:
		return false
	return SaveStore.use_bench_folder("phone_bench")


## Opens the park in the shell that stands ready.
func run(shell: UiAppShell) -> void:
	var park: Park = SaveStore.load_park(SLOT, shell.defs)
	if park == null:
		print("coaster: bench has no park: %s" % SaveStore.last_error)
		get_tree().quit(2)
		return
	shell._open_named(park, false)
	_screen = shell.park_screen
	if _screen == null:
		print("coaster: bench could not open the park")
		get_tree().quit(2)
		return
	_parts.resize(Park.PROBE_PARTS.size())
	park.probe = _part_done
	_start_step(0)


func _start_step(step: int) -> void:
	_step = step
	_step_left = float(PLAN[step].y)
	_clear()


func _clear() -> void:
	_window_s = 0.0
	_parts.fill(0)
	_ticks = 0
	_worst_us = 0


## Park.probe: part i of a tick has just run. The clock starts after part 0, the
## player's commands, because nothing marks the start of a tick.
func _part_done(i: int) -> void:
	var now: int = Time.get_ticks_usec()
	if i == 0:
		_tick_us = 0
	else:
		_parts[i] += now - _last_us
		_tick_us += now - _last_us
	if i == Park.PROBE_PARTS.size() - 1:
		_ticks += 1
		_worst_us = maxi(_worst_us, _tick_us)
	_last_us = now


func _process(delta: float) -> void:
	if _screen == null or not is_instance_valid(_screen) or _screen.runner == null:
		return
	# Also when a message in the park has set its own speed.
	_screen.runner.speed = PLAN[_step].x
	_window_s += delta
	_step_left -= delta
	if _window_s >= EVERY_S:
		_report()
		_clear()
	if _step_left > 0.0:
		return
	if _step + 1 < PLAN.size():
		_start_step(_step + 1)
		return
	print("coaster: bench done")
	_screen = null
	get_tree().quit()


func _report() -> void:
	var order: Array[int] = []
	var total: int = 0
	for i: int in _parts.size():
		order.append(i)
		total += _parts[i]
	order.sort_custom(func(a: int, b: int) -> bool: return _parts[a] > _parts[b])
	var each: float = 1000.0 * maxf(float(_ticks), 1.0)
	var top: PackedStringArray = PackedStringArray()
	for i: int in 3:
		top.append("%s %.2f" % [Park.PROBE_PARTS[order[i]], float(_parts[order[i]]) / each])
	var speed: int = PLAN[_step].x
	print("coaster: bench %dx ticks %d of %d mean %.2f ms worst %.1f ms guests %d top %s" % [speed, _ticks,
		roundi(_window_s * float(speed * SimClock.TICKS_PER_SECOND)), float(total) / each, float(_worst_us) / 1000.0,
		_screen.park.guests.in_park, " ".join(top)])
