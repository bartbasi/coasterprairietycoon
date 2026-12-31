# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Places one design in the week test's park and prints a map of the ground
## around the station: "." a path piece goes down there, "#" it does not.
##   godot --headless --path . --script res://tools/capture/showpiece/map_one.gd -- id

const Week: GDScript = preload("res://tests/track/test_track_design_week.gd")


func _initialize() -> void:
	var id: String = OS.get_cmdline_user_args()[0]
	var t: Variant = Week.new()
	var p: Park = t._park()
	var d: TrackDesign = t._defs().designs.get(id)
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), Week.AT.x, Week.AT.y, Week.BASE, 0))
	print("placed %s %s" % [placed.ok, placed.error])
	for y: int in range(14, 62):
		var line: String = "%2d " % y
		for x: int in range(0, 64):
			line += "." if t._free(p, Vector2i(x, y), PathNode.KIND_PATH) else "#"
		print(line)
	quit()
