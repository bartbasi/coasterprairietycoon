# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Makes the box, low, high and cost lines of every file in data/designs right again, in one go,
## after a layout changed. The loader reads these four numbers as they are (TrackDesign.from_dict
## with measured set) and tests/content/test_design_measures.gd fails when one is wrong.
## From the repo root:
##   bash scripts/cpu.sh 200 --path . --headless -s res://tools/bench/design_measures.gd            (lists the wrong ones)
##   bash scripts/cpu.sh 200 --path . --headless -s res://tools/bench/design_measures.gd -- --write (fixes them in place)
## Only those four lines change. A design that does not build is reported and left alone.

const FOLDER: String = "res://data/designs"


func _initialize() -> void:
	var write: bool = OS.get_cmdline_user_args().has("--write")
	var library: DefLibrary = DefLoader.new().load_all()
	var wrong: int = 0
	var files: PackedStringArray = DirAccess.get_files_at(FOLDER)
	files.sort()
	for f: String in files:
		if not f.ends_with(".json"):
			continue
		var path: String = FOLDER.path_join(f)
		var text: String = FileAccess.get_file_as_string(path)
		var data: Variant = JSON.parse_string(text)
		if not (data is Dictionary):
			print("DM %s: not readable" % f)
			continue
		(data as Dictionary).erase("id")
		var d: TrackDesign = TrackDesign.from_dict(data, library, false)
		if d.problem != "":
			print("DM %s: does not build: %s" % [f, d.problem])
			continue
		var box: String = "[%d, %d, %d, %d]" % [d.box.position.x, d.box.position.y, d.box.end.x - 1, d.box.end.y - 1]
		var fresh: Dictionary = {"box": box, "low": str(d.low), "high": str(d.high), "cost": str(d.flat_cost)}
		var out: String = text
		var changed: bool = false
		for key: String in ["box", "low", "high", "cost"]:
			var rx: RegEx = RegEx.create_from_string("(?m)^(\\t\"%s\": )(\\[[^\\]]*\\]|[^,\\r\\n]*)(,?)\\r?$" % key)
			var m: RegExMatch = rx.search(out)
			if m != null:
				if m.get_string(2) == fresh[key]:
					continue
				print("DM %s: %s %s -> %s" % [f, key, m.get_string(2), fresh[key]])
				out = out.substr(0, m.get_start(2)) + str(fresh[key]) + out.substr(m.get_end(2))
				changed = true
			else:
				print("DM %s: %s missing, will be %s" % [f, key, fresh[key]])
				var close: int = out.rfind("\n}")
				if close > 0:
					out = out.substr(0, close) + ",\n\t\"%s\": %s" % [key, fresh[key]] + out.substr(close)
					changed = true
		if changed:
			wrong += 1
			if write:
				var w: FileAccess = FileAccess.open(path, FileAccess.WRITE)
				w.store_string(out)
				w.close()
	print("DM %d files %s" % [wrong, "rewritten" if write else "are wrong"])
	quit(0)
