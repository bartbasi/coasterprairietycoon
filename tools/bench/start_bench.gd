# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## How long the first minutes of the app take, step by step: the shell and front
## door, the audio director, the first frames, the mode screen, the campaign
## list, the data definitions, and opening a park. Each step prints its
## milliseconds. Run it from the repo root, headless, through the shared places:
##     bash scripts/cpu.sh 300 --path . -s res://tools/bench/start_bench.gd -- park=clover_meadow_slice
## Headless draws nothing, so the numbers are the CPU side only (scripts, data,
## building nodes), not shader and mesh upload. In a source run each script is
## also compiled on first use, which an export does not pay, so the first steps
## read high. The report in docs/bench/ says which run each number came from.
## park=<scenario id> picks the park to open (default clover_meadow_slice).
## Saves go to a folder of the bench's own.

var _park_id: String = "clover_meadow_slice"
var _t: int = 0
var _rows: Array[String] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		if kv[0] == "park" and kv.size() > 1:
			_park_id = kv[1]
	SaveStore.use_dev_folder("start_bench")
	SaveStore.make_dirs()
	_run.call_deferred()


func _lap(step: String) -> void:
	var now: int = Time.get_ticks_usec()
	_rows.append("%-48s %9.1f ms" % [step, float(now - _t) / 1000.0])
	_t = now


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	_rows.append("Engine start to this script: %d ms (OS.get_ticks_msec)" % Time.get_ticks_msec())
	_t = Time.get_ticks_usec()
	var whole: int = _t
	var shell: UiAppShell = UiAppShell.new()
	shell.make_audio = false
	root.add_child(shell)
	_lap("shell and front door, no audio")
	await _frames(3)
	_lap("3 frames on the front door")
	var audio: AudioDirector = AudioDirector.new()
	root.add_child(audio)
	_lap("audio director created")
	await _frames(3)
	_lap("3 frames after the audio director")
	shell.show_screen(UiAppShell.Screen.START)
	_lap("mode screen built")
	await _frames(2)
	_lap("2 frames on the mode screen")
	shell.show_screen(UiAppShell.Screen.CAMPAIGN)
	_lap("campaign list built (20 parks)")
	await _frames(2)
	_lap("2 frames on the campaign list")
	var lib: DefLibrary = DefLoader.new().load_all()
	_lap("data definitions loaded (DefLoader.load_all)")
	var defs_count: int = lib.rides.size()
	shell.new_park(_park_id)
	_lap("new_park(%s) returned" % _park_id)
	await _frames(1)
	_lap("first frame of the park")
	await _frames(30)
	_lap("30 more frames of the park")
	_rows.append("Whole run: %.1f s. Ride defs counted: %d" % [float(Time.get_ticks_usec() - whole) / 1000000.0, defs_count])
	print("")
	print("Start bench, park %s" % _park_id)
	for row: String in _rows:
		print(row)
	quit(0)
