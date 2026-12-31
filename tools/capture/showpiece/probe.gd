# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Prints what a piece pushes riders with at some speeds (TrackPiece.forces):
## sideways, down, and the least down (below 0 floats them).
##   godot --headless --path . --script res://tools/capture/showpiece/probe.gd -- id,id,id v,v,v

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var ids: PackedStringArray = args[0].split(",")
	var speeds: PackedStringArray = args[1].split(",")
	for id: String in ids:
		var p: TrackPiece = TrackCatalog.piece(id)
		if p == null:
			print("PROBE %s: no such piece" % id)
			continue
		var line: PackedStringArray = PackedStringArray()
		for s: String in speeds:
			var f: Vector3 = p.forces(float(s))
			line.append("%s m/s: side %.2f down %.2f least %.2f" % [s, f.x, f.y, f.z])
		print("PROBE %s (next %s, rise %d): %s" % [id, p.next_tile, p.rise, " | ".join(line)])
	quit()
