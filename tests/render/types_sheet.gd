# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Tiles the types_capture shots of each type into one sheet, three across at
## half size, for reviewing. Headless is fine:
##     timeout 120 godot --headless --path . -s res://tests/render/types_sheet.gd
## Sheets go to docs/art/trains/types/sheet_<type>.png.

const DIR: String = "res://docs/art/trains/types/"
const PARTS: Array[String] = ["station", "overview", "close", "element_q0", "element_q1"]


func _initialize() -> void:
	var names: Dictionary[String, bool] = {}
	for f: String in DirAccess.get_files_at(DIR):
		if f.ends_with("_overview.png"):
			names[f.trim_suffix("_overview.png")] = true
	for n: String in names.keys():
		var sheet: Image = Image.create_empty(1920, 800, false, Image.FORMAT_RGB8)
		sheet.fill(Color(0.1, 0.1, 0.1))
		var i: int = 0
		for p: String in PARTS:
			var path: String = ProjectSettings.globalize_path(DIR + n + "_" + p + ".png")
			if not FileAccess.file_exists(path):
				continue
			var img: Image = Image.load_from_file(path)
			img.convert(Image.FORMAT_RGB8)
			img.resize(640, 400, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img, Rect2i(0, 0, 640, 400), Vector2i((i % 3) * 640, (i / 3) * 400))
			i += 1
		sheet.save_png(ProjectSettings.globalize_path(DIR + "sheet_" + n + ".png"))
	quit(0)
