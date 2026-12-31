# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Tiles screenshots into one sheet. Run (headless is fine):
##     godot --headless --path . -s res://prototypes/content_preview/sheet.gd -- --ids=a,b,c --out=sheet_name
## Reads docs/art/beta/models/<id>.png and writes docs/art/beta/models/<out>.png.

func _initialize() -> void:
	var ids: PackedStringArray = PackedStringArray()
	var out: String = "sheet"
	var cell: int = 400
	var crop: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ids="):
			ids = arg.trim_prefix("--ids=").split(",")
		elif arg.begins_with("--crop="):
			var v: PackedStringArray = arg.trim_prefix("--crop=").split(",")
			crop = Rect2(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var cols: int = mini(ids.size(), 3)
	var rows: int = int(ceil(float(ids.size()) / float(cols)))
	var sheet: Image = Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
	for i: int in ids.size():
		var img: Image = Image.load_from_file("res://docs/art/beta/models/" + ids[i] + ".png")
		if img == null:
			continue
		img.convert(Image.FORMAT_RGBA8)
		var w: int = img.get_width()
		img = img.get_region(Rect2i(int(crop.position.x * w), int(crop.position.y * w), int(crop.size.x * w), int(crop.size.y * w)))
		img.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, (i / cols) * cell))
	sheet.save_png("res://docs/art/beta/models/" + out + ".png")
	quit(0)
