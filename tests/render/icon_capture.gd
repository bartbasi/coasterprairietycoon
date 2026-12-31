# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A sheet of icons at button size and large, on a light face, for checking
## new icons by eye. Needs a window. From the repo root:
##     bash scripts/gpu.sh 120 --path . --resolution 960x400 -s res://tests/render/icon_capture.gd -- names=land,land_raise
## Saves docs/art/icons_<first name>.png.


class Sheet extends Control:
	var names: PackedStringArray = PackedStringArray()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("fff6e5"))
		for i: int in names.size():
			var icon: StringName = StringName(names[i])
			var pair: Array[Color] = UiIcons.native(icon)
			var x: float = 20.0 + float(i) * 150.0
			UiIcons.draw(self, icon, Rect2(x, 20.0, 128.0, 128.0), pair[0], 0.0, pair[1])
			UiIcons.draw(self, icon, Rect2(x + 40.0, 170.0, 48.0, 48.0), pair[0], 0.0, pair[1])
			draw_rect(Rect2(x, 240.0, 128.0, 128.0), Color("1d2a5c"))
			UiIcons.draw(self, icon, Rect2(x + 16.0, 256.0, 96.0, 96.0), Color.WHITE)


func _initialize() -> void:
	var names: PackedStringArray = PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("names="):
			names = a.substr(6).split(",", false)
	var sheet: Sheet = Sheet.new()
	sheet.names = names
	sheet.size = Vector2(960.0, 400.0)
	root.add_child(sheet)
	_shoot.call_deferred(names)


func _shoot(names: PackedStringArray) -> void:
	for f: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://docs/art/icons_%s.png" % (names[0] if names.size() > 0 else "none")))
	print("CAP saved icons")
	quit(0)
