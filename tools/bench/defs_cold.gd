# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The cold start of the definitions load: what the very first call of each part costs (static
## tables built on first use). Run it in a fresh start of Godot, from the repo root:
## bash scripts/cpu.sh 200 --path . --headless -s res://tools/bench/defs_cold.gd. Lines start with "DC".


func _initialize() -> void:
	_run.call_deferred()


func _lap(label: String, from: int) -> int:
	var now: int = Time.get_ticks_usec()
	print("DC %-52s %7.0f ms" % [label, float(now - from) / 1000.0])
	return Time.get_ticks_usec()


func _run() -> void:
	var t: int = Time.get_ticks_usec()
	var sc: Script = ResourceLoader.load("res://src/sim/track/track_catalog.gd", "GDScript")
	t = _lap("track_catalog.gd compiled (with what it preloads)", t)
	TrackCatalog.piece("none")
	t = _lap("TrackCatalog first use (builds the piece tables)", t)
	var loader: DefLoader = DefLoader.new()
	var library: DefLibrary = DefLibrary.new()
	for folder: Array in DefLoader.FOLDERS:
		var files: PackedStringArray = loader._json_files("res://data".path_join(str(folder[0])))
		var first: bool = true
		var total: int = 0
		var lap_start: int = Time.get_ticks_usec()
		for file_path: String in files:
			var data: Variant = loader._read_json(file_path)
			if not (data is Dictionary):
				continue
			var a0: int = Time.get_ticks_usec()
			loader._add(library, str(folder[1]), str(folder[0]), file_path, data)
			var us: int = Time.get_ticks_usec() - a0
			total += us
			if first:
				print("DC   first %s file %s: %.0f ms" % [str(folder[0]), file_path.get_file(), float(us) / 1000.0])
				first = false
		_lap("folder %s whole (%d files, make %.0f ms)" % [str(folder[0]), files.size(), float(total) / 1000.0], lap_start)
	quit(0)
