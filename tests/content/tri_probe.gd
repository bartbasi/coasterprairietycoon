# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Tool for ride builders, not a test. Prints triangles, parts, size and seats of
## the rides named by ids=a,b. Run: godot --headless --path . --script
## res://tests/content/tri_probe.gd -- ids=swinging_ship,flip_gondola

func _init() -> void:
	var ids: PackedStringArray = PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("ids="):
			ids = a.substr(4).split(",")
	for id: String in ids:
		var res: ModelResult = RideModels.build(id, {}, ModelStyle.new())
		if res == null:
			print("NONE ", id)
			continue
		var tris: int = res.mesh.get_faces().size() / 3
		var box: AABB = res.mesh.get_aabb()
		var line: String = "%s base %d tris, %d parts, size %s at %s, seats %d" % [id, tris, res.parts.size(), str(box.size), str(box.position), res.seats.size()]
		print(line)
		for p: Dictionary in res.parts:
			var m: ArrayMesh = p["mesh"]
			print("   part ", m.get_faces().size() / 3, " idle ", p.get("idle", 0.0))
	quit()
