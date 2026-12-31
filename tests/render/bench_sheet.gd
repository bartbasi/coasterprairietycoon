# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Before and after crops of the busy bench shots, side by side at full size.
##     timeout 120 godot --headless --path . -s res://tests/render/bench_sheet.gd -- a=before b=after
## Writes docs/art/bench/cmp_<out><case>.png for every case both tags have. w and h
## set the crop size, ox and oy move it from the middle.

const DIR: String = "res://docs/art/bench/"


func _init() -> void:
	var args: Dictionary = {"a": "before", "b": "after", "w": "640", "h": "520", "ox": "0", "oy": "0"}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var w: int = int(args["w"])
	var h: int = int(args["h"])
	for night: String in ["day", "night"]:
		for zoom: String in ["start", "out", "close"]:
			var name: String = "busy_%s_%s_" % [night, zoom]
			var pa: String = ProjectSettings.globalize_path(DIR + name + str(args["a"]) + ".png")
			var pb: String = ProjectSettings.globalize_path(DIR + name + str(args["b"]) + ".png")
			if not FileAccess.file_exists(pa) or not FileAccess.file_exists(pb):
				continue
			var ia: Image = Image.load_from_file(pa)
			var ib: Image = Image.load_from_file(pb)
			var out: Image = Image.create(w * 2 + 8, h, false, Image.FORMAT_RGB8)
			out.fill(Color.WHITE)
			var at: Vector2i = Vector2i((ia.get_width() - w) / 2 + int(args["ox"]), (ia.get_height() - h) / 2 + int(args["oy"]))
			out.blit_rect(ia, Rect2i(at, Vector2i(w, h)), Vector2i.ZERO)
			out.blit_rect(ib, Rect2i(at, Vector2i(w, h)), Vector2i(w + 8, 0))
			out.save_png(ProjectSettings.globalize_path(DIR + "cmp_%s%s_%s.png" % [str(args.get("out", "")), night, zoom]))
			print("sheet ", night, " ", zoom)
	quit()
