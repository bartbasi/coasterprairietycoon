# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Runs the real director with its real build threads for a few minutes and reports the memory the
## tunes hold, when each next tune was ready, and whether a tune was ever due and missing.
##   bash scripts/cpu.sh 900 --path . --script res://tests/audio/report_tunes.gd -- seconds=300 [cache=<folder>]
## Run it twice with the same cache folder: the second run shows tunes coming back from the cache.

var _lines: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_run()


func _say(line: String) -> void:
	_lines.append(line)
	print(line)


func _tune_bytes(d: AudioDirector) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var total: int = 0
	for id: String in Tunes.MUSIC_IDS:
		if d.sounds.has(id):
			out.append(id)
			total += (d.sounds[id] as AudioStreamWAV).data.size()
	out.append("%.1f MB" % [float(total) / 1048576.0])
	return out


func _run() -> void:
	var seconds: float = 300.0
	var cache: String = OS.get_environment("TEMP").path_join("coaster_tunes_cache")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("seconds="):
			seconds = float(arg.substr(8))
		if arg.begins_with("cache="):
			cache = arg.substr(6)
	SoundCache.dir_override = cache
	var mem0: int = OS.get_static_memory_usage()
	var d: AudioDirector = AudioDirector.new()
	root.add_child(d)
	var t0: int = Time.get_ticks_usec()
	var last_tune: String = ""
	var last_next: String = ""
	var next_asked_at: float = 0.0
	var peak_mb: float = 0.0
	var max_tunes: int = 0
	var t: float = 0.0
	while t < seconds:
		await process_frame
		t = float(Time.get_ticks_usec() - t0) / 1000000.0
		if d.last_tune != last_tune:
			last_tune = d.last_tune
			_say("%6.1f s  plays %s, in memory %s" % [t, last_tune, str(_tune_bytes(d))])
			next_asked_at = t
		if d._next_tune != last_next:
			last_next = d._next_tune
			next_asked_at = t
		if last_next != "" and d.sounds.has(last_next) and next_asked_at > 0.0:
			_say("%6.1f s  next tune %s ready %.1f s after it was picked" % [t, last_next, t - next_asked_at])
			next_asked_at = -1.0
		var in_memory: PackedStringArray = _tune_bytes(d)
		max_tunes = maxi(max_tunes, in_memory.size() - 1)
		var bytes: int = 0
		for key: String in d.sounds:
			bytes += (d.sounds[key] as AudioStreamWAV).data.size()
		peak_mb = maxf(peak_mb, float(bytes) / 1048576.0)
	_say("done after %.0f s. Most tunes in memory at once: %d. Most sound data in memory: %.1f MB. Tunes due but missing: %d." % [t, max_tunes, peak_mb, d.late_tunes])
	_say("Process memory grew %.1f MB. Sounds made %d, taken from the cache %d." % [float(OS.get_static_memory_usage() - mem0) / 1048576.0, d.bank.made_count + d._rare.made_count, d.bank.cache_hits + d._rare.cache_hits])
	d.queue_free()
	await process_frame
	quit(0)
