# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Where the time of the definitions load goes, in three parts, the same way for any tree
## (run it in two copies of the repo, one run after the other, so the machine's load cancels):
##   (a) compiling def_loader.gd and the scripts it drags along (ResourceLoader.load),
##   (b) reading and parsing the JSON files, and (c) making the definitions, per data folder,
##   the designs one by one (pieces, ms).
## From the repo root: bash scripts/cpu.sh 200 --path . --headless -s res://tools/bench/defs_split.gd
## Lines start with "DS".

const ROOT: String = "res://data"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0: int = Time.get_ticks_usec()
	var script: GDScript = ResourceLoader.load("res://src/defs/loaders/def_loader.gd", "GDScript") as GDScript
	var t1: int = Time.get_ticks_usec()
	print("DS (a) load of def_loader.gd and what it needs: %.0f ms" % (float(t1 - t0) / 1000.0))
	var loader: Variant = script.new()
	var t2: int = Time.get_ticks_usec()
	var library: DefLibrary = loader.load_all()
	var t3: int = Time.get_ticks_usec()
	print("DS load_all first: %.0f ms (%d rides, %d designs)" % [float(t3 - t2) / 1000.0, library.rides.size(), library.designs.size()])
	var t4: int = Time.get_ticks_usec()
	var again: DefLibrary = loader.load_all()
	print("DS load_all second: %.0f ms" % (float(Time.get_ticks_usec() - t4) / 1000.0))
	var fresh: Variant = script.new()
	var lib2: DefLibrary = DefLibrary.new()
	var read_ms: float = 0.0
	var make_ms: float = 0.0
	for folder: Array in loader.FOLDERS:
		var dir_path: String = ROOT.path_join(str(folder[0]))
		var read_us: int = 0
		var make_us: int = 0
		var files: PackedStringArray = fresh._json_files(dir_path)
		var rows: Array[String] = []
		for file_path: String in files:
			var r0: int = Time.get_ticks_usec()
			var data: Variant = fresh._read_json(file_path)
			read_us += Time.get_ticks_usec() - r0
			if not (data is Dictionary):
				continue
			var a0: int = Time.get_ticks_usec()
			fresh._add(lib2, str(folder[1]), str(folder[0]), file_path, data)
			var us: int = Time.get_ticks_usec() - a0
			make_us += us
			if str(folder[0]) == "designs":
				var d: Dictionary = data
				rows.append("%s %d+%d pieces %.0f ms" % [file_path.get_file(), (d.get("front", []) as Array).size(), (d.get("back", []) as Array).size(), float(us) / 1000.0])
		read_ms += float(read_us) / 1000.0
		make_ms += float(make_us) / 1000.0
		print("DS (b)(c) %-10s %3d files  read %7.1f ms  make %7.1f ms" % [str(folder[0]), files.size(), float(read_us) / 1000.0, float(make_us) / 1000.0])
		if not rows.is_empty():
			print("DS designs: " + "; ".join(rows))
	print("DS (b) read all %.0f ms, (c) make all %.0f ms" % [read_ms, make_ms])
	again = null
	quit(0)
