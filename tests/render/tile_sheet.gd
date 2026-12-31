# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Tiles any PNGs into one smaller sheet for reviewing. Headless is fine:
##     timeout 120 godot --headless --path . -s res://tests/render/tile_sheet.gd -- files=res://a.png,res://b.png out=res://docs/art/x.png
## Optional: cols=2 (tiles across), w=640 (tile width; height keeps the
## first picture's shape), crop=x,y,w,h (the same part of every picture,
## taken before it is shrunk).


func _initialize() -> void:
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var files: PackedStringArray = str(args.get("files", "")).split(",", false)
	var out: String = str(args.get("out", ""))
	if files.is_empty() or out.is_empty():
		print("SHEET needs files= and out=")
		quit(1)
		return
	var cols: int = maxi(1, int(args.get("cols", "2")))
	var w: int = maxi(32, int(args.get("w", "640")))
	var crop: PackedStringArray = str(args.get("crop", "")).split(",", false)
	var images: Array[Image] = []
	for f: String in files:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(f))
		if img == null or img.is_empty():
			print("SHEET could not read ", f)
			continue
		img.convert(Image.FORMAT_RGB8)
		if crop.size() == 4:
			img = img.get_region(Rect2i(int(crop[0]), int(crop[1]), int(crop[2]), int(crop[3])))
		images.append(img)
	if images.is_empty():
		quit(1)
		return
	var h: int = maxi(1, roundi(float(w) * float(images[0].get_height()) / float(images[0].get_width())))
	var rows: int = ceili(float(images.size()) / float(cols))
	var sheet: Image = Image.create_empty(w * cols, h * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in images.size():
		var img: Image = images[i]
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png(ProjectSettings.globalize_path(out))
	print("SHEET saved ", out)
	quit(0)
