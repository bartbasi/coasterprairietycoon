# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Halves the size of the pictures named on the command line (paths relative to
## the project, written back in place as JPG, quality 0.7). A tool for the QA
## reports, not game code.

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var path: String = ProjectSettings.globalize_path("res://" + arg)
		var image: Image = Image.load_from_file(path)
		if image == null:
			print("no picture: ", path)
			continue
		image.resize(image.get_width() / 2, image.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		image.save_jpg(path, 0.7)
		print("shrunk ", arg, " to ", image.get_size())
	quit(0)
