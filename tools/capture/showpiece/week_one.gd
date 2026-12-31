# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Opens one design the way tests/track/test_track_design_week.gd does (line,
## exit path, test, open) and prints what fails. No week of play.
##   godot --headless --path . --script res://tools/capture/showpiece/week_one.gd -- id,id

const Week: GDScript = preload("res://tests/track/test_track_design_week.gd")


func _initialize() -> void:
	var ids: PackedStringArray = PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		ids = a.split(",")
	for id: String in ids:
		var t: Variant = Week.new()
		var p: Park = t._park()
		var r: Ride = t._open(p, id)
		print("%s: %s" % [id, "opened" if r != null else "not opened"])
		for f: String in t.failures:
			print("    " + f)
	quit()
