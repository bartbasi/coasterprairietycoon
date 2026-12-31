# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. The first minute with an empty sound cache: when each kind of sound turns up, and what the
## making costs the frames. A park with a steel coaster and a wooden one is shown, as a player's first park
## would be. Frames are paced like a 60 fps game (the loop rests 12 ms after each). Run it with:
##   bash scripts/cpu.sh 300 --path . --script res://tests/audio/report_first_minute.gd

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const WATCH: PackedStringArray = [
	"tap", "win", "gate_morning", "crowd", "wind", "birds", "cups", "ship", "chain", "rumble_steel", "wheels", "scream",
	"rain", "thunder", "rumble_wood", "chain_wood", "photo", "kids", "crowd2", "organ", "ribbon_waltz", "rumble_mouse", "paddles", "tower_drop", "swoosh",
]


func _initialize() -> void:
	_run()


func _frames(seconds: float, label: String) -> PackedFloat64Array:
	var times: PackedFloat64Array = PackedFloat64Array()
	var t_end: int = Time.get_ticks_usec() + int(seconds * 1000000.0)
	var last: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() < t_end:
		await process_frame
		OS.delay_msec(12)
		var now: int = Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
	times.sort()
	var n: int = times.size()
	print("%s: %d frames, median %.1f ms, 99th %.1f ms, worst %.1f ms, over 25 ms: %d" % [label, n, times[n / 2], times[int(float(n) * 0.99)], times[n - 1], _count_over(times, 25.0)])
	return times


func _count_over(times: PackedFloat64Array, ms: float) -> int:
	var c: int = 0
	for t: float in times:
		if t > ms:
			c += 1
	return c


func _run() -> void:
	SoundCache.dir_override = OS.get_environment("TEMP").path_join("coaster_first_minute_%d" % OS.get_process_id())
	SoundCache.clear(SoundCache.default_dir())
	await _frames(5.0, "no sound making (baseline)")
	var p: Park = Fx.park(64)
	var steel: Array = Fx.hill(6)
	steel.append_array(["straight", "curve_large_r", "curve_large_r"])
	steel.append_array(Fx.times("straight", 10))
	var wood: Ride = Fx.layout(p, 6, 40, 0, steel, true, true, "wooden_coaster")
	var st: Ride = Fx.layout(p, 6, 12, 0, steel, true, true, "looping_coaster")
	print("park: wooden %s, steel %s" % [str(wood != null), str(st != null)])
	var d: AudioDirector = AudioDirector.new()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("rest_core="):
			d.rest_core = float(arg.substr(10))
		elif arg.begins_with("rest_rare="):
			d.rest_rare = float(arg.substr(10))
	print("rest ratios: core %.1f, rare %.1f" % [d.rest_core, d.rest_rare])
	root.add_child(d)
	d.show_park(p)
	var seen: Dictionary[String, float] = {}
	var t0: int = Time.get_ticks_usec()
	var times: PackedFloat64Array = PackedFloat64Array()
	var last: int = t0
	while Time.get_ticks_usec() - t0 < 60000000:
		await process_frame
		OS.delay_msec(12)
		var now: int = Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		d.update_audio([], Vector3.ZERO, 40.0, 0.016)
		for n: String in WATCH:
			if not seen.has(n) and d.sounds.has(n):
				seen[n] = float(now - t0) / 1000000.0
	for n: String in WATCH:
		print("  %-14s %s" % [n, ("%.1f s" % seen[n]) if seen.has(n) else "not made in 60 s"])
	print("  start sounds ready (ready_to_play) %s, %d sounds in all" % [str(d.ready_to_play), d.sounds.size()])
	# Frame times by ten second slice, so the seconds of sound making can be told from the quiet ones.
	var slice_times: PackedFloat64Array = PackedFloat64Array()
	var elapsed: float = 0.0
	var slice_no: int = 0
	for ft: float in times:
		slice_times.append(ft)
		elapsed += ft
		if elapsed >= 10000.0 * float(slice_no + 1):
			slice_times.sort()
			var m: int = slice_times.size()
			print("  seconds %d to %d: median %.1f ms, 99th %.1f ms, worst %.1f ms" % [slice_no * 10, slice_no * 10 + 10, slice_times[m / 2], slice_times[int(float(m) * 0.99)], slice_times[m - 1]])
			slice_times = PackedFloat64Array()
			slice_no += 1
	times.sort()
	var cnt: int = times.size()
	print("with sound making: %d frames, median %.1f ms, 99th %.1f ms, worst %.1f ms, over 25 ms: %d" % [cnt, times[cnt / 2], times[int(float(cnt) * 0.99)], times[cnt - 1], _count_over(times, 25.0)])
	d.queue_free()
	await process_frame
	SoundCache.clear(SoundCache.default_dir())
	DirAccess.remove_absolute(SoundCache.default_dir())
	quit(0)
