# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Puts the zoom shots of types_capture.gd side by side: one sheet per type,
## a row per zoom, before on the left and after on the right, each cut to the
## middle of the picture. Headless:
##     godot --headless --path . -s res://tests/render/zoom_sheet.gd
## Writes docs/art/trains/zoom/sheet_<type>.png.

const DIR: String = "res://docs/art/trains/zoom/"
const CUT: Vector2i = Vector2i(720, 360)


func _initialize() -> void:
	var types: Dictionary[String, bool] = {}
	for f: String in DirAccess.get_files_at(DIR):
		if f.ends_with("_before.png"):
			types[f.substr(0, f.find("_z"))] = true
	for t: String in types.keys():
		var sheet: Image = Image.create(CUT.x * 2 + 10, CUT.y * 4 + 30, false, Image.FORMAT_RGB8)
		sheet.fill(Color.WHITE)
		var row: int = 0
		for z: int in [24, 16, 12, 8]:
			for col: int in 2:
				var path: String = DIR + "%s_z%d_%s.png" % [t, z, "before" if col == 0 else "after"]
				if not FileAccess.file_exists(path):
					continue
				var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
				img.convert(Image.FORMAT_RGB8)
				var from: Vector2i = (img.get_size() - CUT) / 2
				sheet.blit_rect(img, Rect2i(from, CUT), Vector2i(col * (CUT.x + 10), row * (CUT.y + 10)))
			row += 1
		sheet.save_png(ProjectSettings.globalize_path(DIR + "sheet_%s.png" % t))
		print("sheet ", t)
	quit(0)
