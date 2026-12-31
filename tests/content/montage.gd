# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Puts four pictures of play_sheet.gd (turns=4) into one 2 by 2 picture, each
## at half size. Needs no window:
##   bash scripts/cpu.sh 60 --path . -s res://tests/content/montage.gd -- what=stalls tag=day4
## Reads play_<what>_<tag>_q0.png to _q3.png in docs/art/beta/content/ and
## writes play_<what>_<tag>_4.png next to them.

func _initialize() -> void:
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var base: String = "res://docs/art/beta/content/play_%s_%s" % [str(args.get("what", "stalls")), str(args.get("tag", "day4"))]
	var out: Image = null
	for q: int in 4:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("%s_q%d.png" % [base, q]))
		if img == null:
			print("MONTAGE missing ", q)
			quit(1)
			return
		img.convert(Image.FORMAT_RGBA8)
		var w: int = img.get_width() / 2
		var h: int = img.get_height() / 2
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		if out == null:
			out = Image.create(w * 2, h * 2, false, Image.FORMAT_RGBA8)
		out.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((q % 2) * w, (q / 2) * h))
	out.save_png(ProjectSettings.globalize_path("%s_4.png" % base))
	print("MONTAGE saved ", base)
	quit(0)
