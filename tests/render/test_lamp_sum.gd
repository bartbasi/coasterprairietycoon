# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The light map is rebuilt only when lamps really change, and the story
## moon's outline is a shape that can be filled.

const StoryScenes = preload("res://src/models/trains/story_scenes.gd")


func test_lamp_sum_ignores_order_but_sees_a_moved_lamp() -> void:
	var a: PackedVector3Array = PackedVector3Array([Vector3(10.0, 2.0, 30.0), Vector3(54.5, 3.0, 12.25), Vector3(7.0, 2.5, 80.0)])
	var b: PackedVector3Array = PackedVector3Array([a[2], a[0], a[1]])
	assert_true(ParkView._lamp_sum(a).is_equal_approx(ParkView._lamp_sum(b)), "same lamps in another order")
	var moved: PackedVector3Array = a.duplicate()
	moved[1] = moved[1] + Vector3(2.0, 0.0, 0.0)
	assert_false(ParkView._lamp_sum(a).is_equal_approx(ParkView._lamp_sum(moved)), "a lamp moved 2 m")
	var more: PackedVector3Array = a.duplicate()
	more.append(Vector3.ZERO)
	assert_false(ParkView._lamp_sum(a).is_equal_approx(ParkView._lamp_sum(more)), "a lamp added at the origin")


func test_crescent_outlines_can_be_filled() -> void:
	for c: Array in [[0.55, 0.46, Vector2(0.28, 0.04), 16], [0.07, 0.062, Vector2(0.0, 0.025), 6]]:
		var outline: PackedVector2Array = StoryScenes._crescent(float(c[0]), float(c[1]), c[2] as Vector2, int(c[3]))
		var tris: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
		assert_eq(tris.size(), (outline.size() - 2) * 3, "a simple outline of %d points fills" % outline.size())
