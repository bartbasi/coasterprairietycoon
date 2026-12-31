# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Compares two folders of PNG screenshots pixel by pixel: for each file in
## both, the share of pixels that differ by more than a few levels in any
## channel, and the largest difference. From the repo root:
##     timeout 120 godot --headless --path . -s res://tests/render/image_diff.gd -- a=<folder> b=<folder>
## Optional: tol=<levels, default 8>, out=<folder> writes a picture per file
## with the differing pixels in red over a faded copy.


func _initialize() -> void:
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var a_dir: String = str(args.get("a", "")).trim_suffix("/") + "/"
	var b_dir: String = str(args.get("b", "")).trim_suffix("/") + "/"
	var tol: float = float(args.get("tol", "8")) / 255.0
	var out_dir: String = str(args.get("out", ""))
	if out_dir != "":
		out_dir = out_dir.trim_suffix("/") + "/"
		DirAccess.make_dir_recursive_absolute(out_dir)
	var files: PackedStringArray = DirAccess.get_files_at(a_dir)
	for f: String in files:
		if not f.ends_with(".png") or not FileAccess.file_exists(b_dir + f):
			continue
		var ia: Image = Image.load_from_file(a_dir + f)
		var ib: Image = Image.load_from_file(b_dir + f)
		if ia == null or ib == null or ia.get_size() != ib.get_size():
			print("DIFF %s size differs" % f)
			continue
		var w: int = ia.get_width()
		var h: int = ia.get_height()
		var mark: Image = null
		if out_dir != "":
			mark = Image.create(w, h, false, Image.FORMAT_RGB8)
		var differ: int = 0
		var worst: float = 0.0
		for y: int in h:
			for x: int in w:
				var ca: Color = ia.get_pixel(x, y)
				var cb: Color = ib.get_pixel(x, y)
				var d: float = maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
				worst = maxf(worst, d)
				var bad: bool = d > tol
				if bad:
					differ += 1
				if mark != null:
					mark.set_pixel(x, y, Color(1, 0, 0) if bad else ca.lerp(Color.WHITE, 0.7))
		print("DIFF %s differ=%.3f%% max=%d" % [f, 100.0 * float(differ) / float(w * h), roundi(worst * 255.0)])
		if mark != null:
			mark.save_png(out_dir + f)
	quit(0)
