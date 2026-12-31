# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## What the lazy ride scripts and the definitions cost. Needs a window (frames are drawn). From the
## repo root, through the gpu lock, one part at a time:
##     bash scripts/gpu.sh 115 --path . --resolution 934x778 --audio-driver Dummy -s res://tools/bench/lazy_bench.gd -- part=warm
##     bash scripts/gpu.sh 115 --path . --resolution 934x778 --audio-driver Dummy -s res://tools/bench/lazy_bench.gd -- part=defs
## Lines start with "LZ".
##   part=warm: the memory (engine counters and the working set) before and after every ride script of Lazy
##     has loaded, one asked for every 60 frames with Lazy.warm_next_pack() as the app does, the time each
##     one took, and every frame over 20 ms while that went on (the 20 ms rule). Then the time of the first
##     build of one ride of each kind, which now finds its script loaded.
##   part=defs: the definitions (DefLoader.load_all) cold and again, and the time per data folder of reading
##     the JSON and of turning it into definitions, so the dear folders show. Cold means the scripts are
##     compiled on the way, as in a source run; use an exported exe for the real thing (the "coaster: " lines).

var args: Dictionary = {}
var _last_post: int = 0
var _pid: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_pid = OS.get_process_id()
	_run.call_deferred()


func _working_set_mb() -> int:
	var output: Array = []
	var code: int = OS.execute("powershell.exe", ["-NoProfile", "-Command", "[int]((Get-Process -Id %d).WorkingSet64 / 1MB)" % _pid], output, true)
	if code != 0 or output.is_empty():
		return -1
	return int(str(output[0]).strip_edges())


func _counters(label: String) -> void:
	print("LZ MEMORY %-26s static %6.1f MB  objects %6d  resources %5d  nodes %5d  working set %4d MB" % [label, float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), _working_set_mb()])


func _frame() -> float:
	await process_frame
	await RenderingServer.frame_post_draw
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_post) / 1000.0
	_last_post = now
	return ms


func _run() -> void:
	var part: String = str(args.get("part", "warm"))
	_last_post = Time.get_ticks_usec()
	if part == "defs":
		_defs()
	else:
		await _warm()
	quit(0)


func _warm() -> void:
	# Settle: a few frames of an empty scene, so the baseline is not the first frame.
	for i: int in 30:
		await _frame()
	_counters("before")
	# The same number of frames without asking for anything: the machine's own noise.
	var quiet_over: int = 0
	var quiet_worst: float = 0.0
	for i: int in 600:
		var q: float = await _frame()
		quiet_worst = maxf(quiet_worst, q)
		if q > 20.0:
			quiet_over += 1
	print("LZ QUIET 600 frames, nothing asked: %d over 20 ms, worst %.1f ms" % [quiet_over, quiet_worst])
	var over: Array[String] = []
	var worst: float = 0.0
	var started: int = Time.get_ticks_msec()
	var asked: int = 0
	var frames: int = 0
	var idle_after: int = 0
	while frames < 6000:
		if frames % 60 == 0:
			var from: int = Time.get_ticks_usec()
			var more: bool = Lazy.warm_next_pack()
			var took: float = float(Time.get_ticks_usec() - from) / 1000.0
			if took > 2.0:
				print("LZ the call itself took %.1f ms on the main thread" % took)
			asked += 1
			if not more:
				idle_after += 1
				if idle_after >= 2:
					break
		var ms: float = await _frame()
		frames += 1
		worst = maxf(worst, ms)
		if ms > 20.0:
			over.append("frame %d: %.1f ms" % [frames, ms])
	print("LZ WARM every script of Lazy loaded after %d ms and %d frames (%d asks)" % [Time.get_ticks_msec() - started, frames, asked])
	print("LZ WARM frames over 20 ms while warming: %d of %d, worst %.1f ms (the first frame is the one after the quiet part), the first ones: %s" % [over.size(), frames, worst, str(over.slice(0, 12))])
	_counters("after")
	var style: ModelStyle = ModelStyle.new()
	for id: String in ["carousel", "spinning_cups", "swinging_ship", "rocket_tower", "big_wheel", "frog_hoppers", "snap_jaws", "cyclone_disc"]:
		var t: int = Time.get_ticks_usec()
		var made: ModelResult = RideModels.build(id, {}, style)
		print("LZ BUILD %-16s %7.1f ms  built %s" % [id, float(Time.get_ticks_usec() - t) / 1000.0, str(made != null)])
	Lazy.finish()


func _defs() -> void:
	_counters("before")
	var t: int = Time.get_ticks_usec()
	var loader: DefLoader = DefLoader.new()
	var cold: DefLibrary = loader.load_all()
	print("LZ DEFS load_all, first (scripts compile on the way): %.0f ms, %d rides, %d scenarios, %d designs" % [float(Time.get_ticks_usec() - t) / 1000.0, cold.rides.size(), cold.scenarios.size(), cold.designs.size()])
	t = Time.get_ticks_usec()
	var again: DefLibrary = DefLoader.new().load_all()
	print("LZ DEFS load_all, second (the loading itself): %.0f ms, %d rides" % [float(Time.get_ticks_usec() - t) / 1000.0, again.rides.size()])
	# Per folder, the second time through: reading and parsing, then making the definitions.
	var fresh: DefLoader = DefLoader.new()
	var library: DefLibrary = DefLibrary.new()
	var total_read: float = 0.0
	var total_add: float = 0.0
	for folder: Array in DefLoader.FOLDERS:
		var dir_path: String = "res://data".path_join(str(folder[0]))
		var files: PackedStringArray = fresh._json_files(dir_path)
		var read_us: int = 0
		var add_us: int = 0
		var bytes: int = 0
		for file_path: String in files:
			var r0: int = Time.get_ticks_usec()
			var data: Variant = fresh._read_json(file_path)
			read_us += Time.get_ticks_usec() - r0
			bytes += FileAccess.get_file_as_string(file_path).length()
			if not (data is Dictionary):
				continue
			var a0: int = Time.get_ticks_usec()
			fresh._add(library, str(folder[1]), str(folder[0]), file_path, data)
			add_us += Time.get_ticks_usec() - a0
		total_read += float(read_us) / 1000.0
		total_add += float(add_us) / 1000.0
		print("LZ FOLDER %-10s %4d files %7d bytes  read %7.1f ms  make %7.1f ms" % [str(folder[0]), files.size(), bytes, float(read_us) / 1000.0, float(add_us) / 1000.0])
	print("LZ FOLDER all: read %.0f ms, make %.0f ms" % [total_read, total_add])
	_counters("after")
