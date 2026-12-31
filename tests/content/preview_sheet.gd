# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Models in a grid, one row per id, in their own colors and in two ready color
## sets, drawn with ModelPreview. Needs a window:
##   bash scripts/gpu.sh 110 --path . --resolution 1500x1500 -s res://tests/content/preview_sheet.gd -- kind=scenery ids=a,b,c "out=<png>"
## kind is rides, stalls or scenery (the data folder). cols=3 sets per row.

const SET_IDS: Array[Array] = [
	["", "", "", ""],
	["cherry", "white", "sunshine", "royal"],
	["forest", "lime", "timber", "orange"],
]

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _set_of(j: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for id: Variant in SET_IDS[j]:
		var found: int = -1
		for i: int in PaintPalette.count():
			if PaintPalette.id_of(i) == str(id):
				found = i
		out.append(found)
	return out


func _run() -> void:
	var kind: String = str(args.get("kind", "scenery"))
	var ids: PackedStringArray = str(args.get("ids", "")).split(",")
	var cell: Vector2 = Vector2(float(args.get("w", "440")), float(args.get("h", "300")))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	root.add_child(grid)
	var previews: Array[ModelPreview] = []
	for id: String in ids:
		var json: JSON = JSON.new()
		json.parse(FileAccess.get_file_as_string("res://data/%s/%s.json" % [kind, id]))
		var d: Dictionary = json.data if json.data is Dictionary else {}
		var params: Dictionary = d.get("model_params", {}) if d.get("model_params", {}) is Dictionary else {}
		for j: int in 3:
			var p: ModelPreview = ModelPreview.new()
			p.custom_minimum_size = cell
			grid.add_child(p)
			p.set_model(str(d.get("model", id)), params, _set_of(j))
			previews.append(p)
	for i: int in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = str(args.get("out", "user://preview.png"))
	root.get_viewport().get_texture().get_image().save_png(path)
	print("PREVIEW saved ", path)
	quit(0)
