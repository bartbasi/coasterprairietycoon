# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Prints one line per model: kind, id, triangles, surfaces, parts, part
## triangles, scatter weight. Run: godot --headless --script res://tests/content/cost_probe.gd -- out=path

func _init() -> void:
	var out_path: String = "user://cost.tsv"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_path = a.substr(4)
	var counts: Dictionary[String, float] = {}
	var scen: DirAccess = DirAccess.open("res://data/scenarios")
	var rx: RegEx = RegEx.new()
	rx.compile("\"def\":\\s*\"([a-z0-9_]+)\",\\s*\"count\":\\s*(\\d+)")
	var nfiles: int = 0
	for f: String in scen.get_files():
		if not f.ends_with(".json"):
			continue
		nfiles += 1
		var text: String = FileAccess.get_file_as_string("res://data/scenarios/" + f)
		for m: RegExMatch in rx.search_all(text):
			counts[m.get_string(1)] = counts.get(m.get_string(1), 0.0) + float(m.get_string(2))
	var style: ModelStyle = ModelStyle.new()
	var lines: PackedStringArray = PackedStringArray()
	for kind: String in ["rides", "stalls", "scenery"]:
		var dir: DirAccess = DirAccess.open("res://data/" + kind)
		var files: PackedStringArray = dir.get_files()
		files.sort()
		for f2: String in files:
			if not f2.ends_with(".json"):
				continue
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/%s" % [kind, f2]))
			if not d is Dictionary:
				continue
			var dd: Dictionary = d
			var id: String = str(dd.get("id", ""))
			var params: Dictionary = dd.get("model_params", {}) if dd.get("model_params", {}) is Dictionary else {}
			var r: ModelResult = ModelRegistry.build(str(dd.get("model", id)), params, style)
			if r == null or r.mesh == null:
				continue
			var ptris: int = 0
			for p: Dictionary in r.parts:
				var pm: ArrayMesh = p["mesh"]
				if pm != null:
					ptris += _tris(pm)
			var w: float = counts.get(id, 0.0) / float(maxi(nfiles, 1))
			lines.append("%s\t%s\t%d\t%d\t%d\t%d\t%.1f" % [kind, id, _tris(r.mesh), r.mesh.get_surface_count(), r.parts.size(), ptris, w])
	var fa: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n")
	fa.close()
	quit()


func _tris(m: ArrayMesh) -> int:
	var n: int = 0
	for s: int in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(s)
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			n += (idx as PackedInt32Array).size() / 3
		else:
			n += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n
