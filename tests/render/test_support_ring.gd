# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A path built beside a coaster after it, and taken away again, rebuilds the
## segments whose splayed feet could reach it (TrackView._below()), and their
## supports move off it and back.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const Looks = preload("res://src/models/trains/registry.gd")

var view: ParkView


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()


func test_a_path_beside_after_the_coaster_rebuilds_its_supports() -> void:
	var p: Park = Fx.park(64, 2)
	var pieces: Array = ["slope_0_1:lift"]
	pieces.append_array(Fx.times("slope_1_1:lift", 9))
	pieces.append_array(["slope_1_0:lift", "straight", "straight", "straight"])
	var r: Ride = Fx.layout(p, 20, 20, 2, pieces, false, true, "wooden_coaster")
	assert_not_null(r, "the coaster builds")
	if r == null:
		return
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(p)
	# The last straight, high over the ground.
	var seg: TrackSegment = r.track.segments[r.track.segments.size() - 1]
	var box: Array = seg.boxes[0]
	var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
	assert_true(int(box[4]) - p.world.tile_low(tile) >= 16, "high enough for splayed feet (%d m)" % (int(box[4]) - p.world.tile_low(tile)))
	var look: Dictionary = Looks.resolve_ride(r.def, r.train_look)
	var key0: String = view.tracks._below(seg)
	var mesh0: PackedVector3Array = _verts(TrackLooks.build_segment(seg, look, p.world))
	# A path along both sides of it, drawn after the coaster.
	var ids: Array[int] = []
	for side: int in [-1, 1]:
		for dx: int in range(-1, 2):
			var t: Vector2i = tile + Vector2i(dx, side)
			if not seg.boxes.any(func(b: Variant) -> bool: return Vector2i(int(b[0]), int(b[1])) == t):
				ids.append(p.world.add_path(t, p.world.tile_low(t), -1, PathNode.KIND_PATH, "paved").id)
	var key1: String = view.tracks._below(seg)
	assert_ne(key1, key0, "the path beside is in the segment's key")
	assert_ne(_verts(TrackLooks.build_segment(seg, look, p.world)), mesh0, "its supports change")
	for id: int in ids:
		p.world.remove_path(id)
	assert_eq(view.tracks._below(seg), key0, "taken away: the key is as it was")
	assert_eq(_verts(TrackLooks.build_segment(seg, look, p.world)), mesh0, "and so are the supports")


func _verts(parts: Array) -> PackedVector3Array:
	return (parts[0] as MeshKit).verts + (parts[1] as MeshKit).verts
