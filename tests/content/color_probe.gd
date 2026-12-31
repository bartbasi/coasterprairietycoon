# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Lists the main color groups of every model of a folder: group, share of the
## surface, share on moving parts, height range, a typical vertex color.
## godot --headless --script res://tests/content/color_probe.gd -- kind=rides out=path ids=a,b

func _init() -> void:
	var kind: String = "rides"
	var out_path: String = "user://colors.txt"
	var only: PackedStringArray = PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("kind="):
			kind = a.substr(5)
		elif a.begins_with("out="):
			out_path = a.substr(4)
		elif a.begins_with("ids="):
			only = a.substr(4).split(",")
	var style: ModelStyle = ModelStyle.new()
	var lines: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open("res://data/" + kind)
	var files: PackedStringArray = dir.get_files()
	files.sort()
	for f: String in files:
		if not f.ends_with(".json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/%s" % [kind, f]))
		if not d is Dictionary:
			continue
		var dd: Dictionary = d
		var id: String = str(dd.get("id", ""))
		if not only.is_empty() and not only.has(id):
			continue
		var slots: Variant = dd.get("paint_slots", [])
		var params: Dictionary = dd.get("model_params", {}) if dd.get("model_params", {}) is Dictionary else {}
		var r: ModelResult = ModelRegistry.build(str(dd.get("model", id)), params, style)
		if r == null or r.mesh == null:
			continue
		var groups: Dictionary = {}
		var total: float = 0.0
		var meshes: Array = [[r.mesh, false]]
		for p: Dictionary in r.parts:
			meshes.append([p["mesh"], true])
		for m: Array in meshes:
			var mesh: ArrayMesh = m[0]
			for s: int in mesh.get_surface_count():
				var arr: Array = mesh.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				var n: int = v.size() / 3
				for t: int in n:
					var a0: Vector3 = v[t * 3]
					var area: float = 0.5 * (v[t * 3 + 1] - a0).cross(v[t * 3 + 2] - a0).length()
					var col: Color = c[t * 3]
					var l: float = maxf(0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b, 0.0001)
					var key: String = "%d_%d_%d_%d" % [roundi(MeshKit.finish_of(col.a) * 5.0), roundi(col.r / l * 3.0), roundi(col.g / l * 3.0), roundi(col.b / l * 3.0)]
					if not groups.has(key):
						groups[key] = {"area": 0.0, "part": 0.0, "lo": 99.0, "hi": -99.0, "best": 0.0, "col": col}
					var g: Dictionary = groups[key]
					g["area"] = float(g["area"]) + area
					if bool(m[1]):
						g["part"] = float(g["part"]) + area
					g["lo"] = minf(float(g["lo"]), a0.y)
					g["hi"] = maxf(float(g["hi"]), a0.y)
					if area > float(g["best"]):
						g["best"] = area
						g["col"] = col
					total += area
		var keys: Array = groups.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return float(groups[a]["area"]) > float(groups[b]["area"]))
		lines.append("== %s  slots=%s" % [id, str(slots)])
		for i: int in mini(keys.size(), 9):
			var g2: Dictionary = groups[keys[i]]
			var col2: Color = g2["col"]
			var sr: Color = col2.linear_to_srgb()
			lines.append("  %s fin%.1f %4.1f%% part%3.0f%% y%.1f..%.1f lin(%.3f,%.3f,%.3f,%.2f)" % [sr.to_html(false), MeshKit.finish_of(col2.a), 100.0 * float(g2["area"]) / maxf(total, 0.001), 100.0 * float(g2["part"]) / maxf(float(g2["area"]), 0.001), float(g2["lo"]), float(g2["hi"]), col2.r, col2.g, col2.b, col2.a])
	var fa: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n")
	fa.close()
	quit()
