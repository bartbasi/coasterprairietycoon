# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Draws build menu pictures (UiThumbs) of some stall models next to each
## other in one PNG. Needs a window:
##   bash scripts/gpu.sh 200 --path . --resolution 1000x300 -s res://tests/content/thumb_sheet.gd -- ids=fries_stall,lemonade_stall
## The picture goes to docs/art/beta/content/thumbs_<tag>.png.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var ids: PackedStringArray = str(args.get("ids", "fries_stall,lemonade_stall")).split(",")
	var holder: Node = Node.new()
	root.add_child(holder)
	var out: Image = Image.create(UiThumbs.W * ids.size(), UiThumbs.H, false, Image.FORMAT_RGBA8)
	for i: int in ids.size():
		var tex: Texture2D = null
		for tries: int in 120:
			tex = UiThumbs.texture(holder, ids[i], {}, Vector3(4.0, 6.0, 4.0))
			if tex != null and UiThumbs.cache.has(UiThumbs.key_of(ids[i], {})):
				break
			await process_frame
		if UiThumbs.cache.has(UiThumbs.key_of(ids[i], {})):
			var img: Image = UiThumbs.cache[UiThumbs.key_of(ids[i], {})].get_image()
			img.convert(Image.FORMAT_RGBA8)
			out.blit_rect(img, Rect2i(0, 0, mini(img.get_width(), UiThumbs.W), mini(img.get_height(), UiThumbs.H)), Vector2i(i * UiThumbs.W, 0))
		else:
			print("THUMB missing ", ids[i])
	out.save_png(ProjectSettings.globalize_path("res://docs/art/beta/content/thumbs_%s.png" % str(args.get("tag", "a"))))
	print("THUMB saved")
	quit(0)
