# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## What each script costs to load. Reads a list of res:// script paths, one per
## line, ordered so a script comes after the scripts it names (a leaf first
## order), loads them one by one and times each. Because its dependencies are
## already loaded, each time is that script's own cost: parse, analysis,
## compile, and its constants and static init. Prints the sum, the sum per
## folder and the most expensive scripts. Run from the repo root, headless:
##     bash scripts/cpu.sh 600 --path . -s res://tools/bench/script_cost.gd -- list=<file of paths>
## list= is an absolute path to the order file. top=N sets how many to print.
## A source run: an export reads binary tokens, so parse time is smaller there.

func _initialize() -> void:
	var list_path: String = ""
	var top: int = 40
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		if kv[0] == "list" and kv.size() > 1:
			list_path = kv[1]
		elif kv[0] == "top" and kv.size() > 1:
			top = int(kv[1])
	var f: FileAccess = FileAccess.open(list_path, FileAccess.READ)
	if f == null:
		printerr("script_cost: cannot read the list")
		quit(1)
		return
	var paths: PackedStringArray = f.get_as_text().split("\n", false)
	var rows: Array[Array] = []
	var by_dir: Dictionary[String, float] = {}
	var total: float = 0.0
	var started: int = Time.get_ticks_msec()
	for p: String in paths:
		var t: int = Time.get_ticks_usec()
		var s: Resource = ResourceLoader.load(p.strip_edges(), "GDScript")
		var ms: float = float(Time.get_ticks_usec() - t) / 1000.0
		if s == null:
			printerr("script_cost: could not load %s" % p)
			continue
		total += ms
		rows.append([ms, p])
		var dir: String = p.get_base_dir().trim_prefix("res://")
		by_dir[dir] = by_dir.get(dir, 0.0) + ms
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("")
	print("Script cost: %d scripts, %.0f ms summed, %d ms wall, engine start to here %d ms" % [rows.size(), total, Time.get_ticks_msec() - started, started])
	print("By folder (ms):")
	var dirs: Array = by_dir.keys()
	dirs.sort_custom(func(a: String, b: String) -> bool: return by_dir[a] > by_dir[b])
	for d: String in dirs:
		print("  %8.0f  %s" % [by_dir[d], d])
	print("Most expensive scripts (ms, own cost):")
	for i: int in mini(top, rows.size()):
		print("  %8.1f  %s" % [rows[i][0], rows[i][1]])
	quit(0)
