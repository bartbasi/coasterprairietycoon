# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Where do the stalls of a quiet park come from? It opens Clover Meadow, runs it at speed 1 and then
## paused, and writes one line per frame that took longer than 33 ms, with the parts of that frame:
## the simulation (ticks run and their time), the rest of the scripts' _process, the render thread's
## CPU time, the GPU time, and what is left (waiting on the swap chain, the OS). It also runs the
## front door alone first, so the machine's own noise is on record. Needs a window; from the repo
## root, through the gpu lock, under 120 seconds:
##     APPDATA=$TEMP/stall_a bash scripts/gpu.sh 115 --path . --resolution 934x778 --audio-driver Dummy -s res://tools/bench/stall_bench.gd
## Options after "--": frames=<n> (per phase, default 500), speed=<1|2|4> (default 1).
## Lines start with "ST". STALL rows: frame number, ms since the start of the phase, the frame time and its
## parts, the tick and the clock. The summary says how many stalls, the gaps between them in frames and
## in ms, and the mean ticks run in a stall frame against a normal one.

const STALL_MS: float = 33.0

class TimedRunner extends SimRunner:
	var last_us: int = 0
	var last_ticks: int = 0

	func advance(delta: float) -> Array[Dictionary]:
		var t: int = Time.get_ticks_usec()
		var before: int = park.clock.tick if park != null else 0
		var out: Array[Dictionary] = super.advance(delta)
		last_us = Time.get_ticks_usec() - t
		last_ticks = (park.clock.tick - before) if park != null else 0
		return out


var args: Dictionary = {}
var shell: UiAppShell
var screen: UiParkScreen
var timed: TimedRunner
var _last_post: int = 0
var _t0: int = 0
var rows: Array[Dictionary] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_t0 = Time.get_ticks_msec()
	_run.call_deferred()


func _run() -> void:
	SaveStore.use_dev_folder("stall_bench")
	SaveStore.make_dirs()
	var frames: int = int(args.get("frames", "300"))
	var speed: int = int(args.get("speed", "1"))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("ST machine: %d godot processes listed" % _godot_processes())
	# Nothing of the game at all: if this stalls too, the stall is the PC or the driver.
	_last_post = Time.get_ticks_usec()
	await _phase("empty", frames, null)
	shell = UiAppShell.new()
	root.add_child(shell)
	await process_frame
	var lib: DefLibrary = shell._library()
	_last_post = Time.get_ticks_usec()
	print("ST machine: %d godot processes listed" % _godot_processes())
	await _phase("door", frames, null)
	shell._begin_new("clover_meadow_slice")
	screen = shell.park_screen
	if screen == null:
		print("ST the park did not open")
		quit(1)
		return
	timed = TimedRunner.new()
	timed.park = screen.park
	timed.speed = speed
	screen.runner = timed
	screen.set_speed(speed)
	timed.park = screen.park
	_last_post = Time.get_ticks_usec()
	for i: int in 60:
		await _tick_frame()
	await _phase("park x%d" % speed, frames, timed)
	screen.set_speed(0)
	await _phase("park paused", frames, timed)
	quit(0)


## Godot processes now running (read only, to tell how busy the PC is).
func _godot_processes() -> int:
	var out: Array = []
	OS.execute("tasklist", ["/FI", "IMAGENAME eq godot.exe", "/NH"], out)
	var n: int = 0
	for line: String in "\n".join(PackedStringArray(out)).split("\n"):
		if line.begins_with("godot"):
			n += 1
	return n


func _tick_frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	_last_post = Time.get_ticks_usec()


func _phase(label: String, frames: int, runner: TimedRunner) -> void:
	var rid: RID = root.get_viewport_rid()
	var start: int = Time.get_ticks_usec()
	var times: PackedFloat32Array = PackedFloat32Array()
	var stalls: Array[Dictionary] = []
	var stall_ticks: int = 0
	var all_ticks: int = 0
	for f: int in frames:
		await process_frame
		var process_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var phys_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		var ms: float = float(now - _last_post) / 1000.0
		_last_post = now
		times.append(ms)
		var ticks: int = runner.last_ticks if runner != null else 0
		all_ticks += ticks
		var cpu_ms: float = RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
		var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		if ms > STALL_MS:
			var sim_ms: float = float(runner.last_us) / 1000.0 if runner != null else 0.0
			var row: Dictionary = {"f": f, "at": float(now - start) / 1000.0, "ms": ms, "process": process_ms, "sim": sim_ms, "phys": phys_ms, "cpu": cpu_ms, "gpu": gpu_ms, "ticks": ticks}
			stalls.append(row)
			stall_ticks += ticks
			var clock: String = ""
			if runner != null and runner.park != null:
				clock = "tick %d month %d" % [runner.park.clock.tick, runner.park.clock.month_count()]
			print("ST STALL %-12s frame %4d at %7.0f ms: %6.1f ms | process %5.1f (sim %5.1f, %d ticks) physics %4.1f | render cpu %5.1f gpu %5.1f | left %5.1f | %s" % [label, f, row["at"], ms, process_ms, sim_ms, ticks, phys_ms, cpu_ms, gpu_ms, ms - process_ms - cpu_ms, clock])
	var sorted: PackedFloat32Array = times.duplicate()
	sorted.sort()
	var gaps_f: PackedInt32Array = PackedInt32Array()
	var gaps_ms: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(1, stalls.size()):
		gaps_f.append(int(stalls[i]["f"]) - int(stalls[i - 1]["f"]))
		gaps_ms.append(float(stalls[i]["at"]) - float(stalls[i - 1]["at"]))
	var normal_ticks: float = float(all_ticks - stall_ticks) / float(maxi(1, frames - stalls.size()))
	var stall_mean: float = float(stall_ticks) / float(maxi(1, stalls.size()))
	print("ST SUMMARY %-12s frames %d median %.1f ms p99 %.1f worst %.1f | stalls over %.0f ms: %d | gaps in frames %s | gaps in ms %s | ticks per frame: normal %.2f, in a stall %.2f" % [label, frames, sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.99)], sorted[sorted.size() - 1], STALL_MS, stalls.size(), str(gaps_f), _rounded(gaps_ms), normal_ticks, stall_mean])


func _rounded(a: PackedFloat32Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for v: float in a:
		parts.append("%.0f" % v)
	return "[" + ", ".join(parts) + "]"
