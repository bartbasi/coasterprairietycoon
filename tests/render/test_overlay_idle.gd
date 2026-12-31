# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The overlay view makes its nodes in idle time after a park opens, one kind
## a frame (atlas, wash, marks, tiles), so no single frame pays for all.

const OverlayView = preload("res://src/render/overlay_view.gd")

var park: Park
var ov: Node3D


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	ov = OverlayView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ov)
	ov.call("setup", park)


func after_each() -> void:
	if ov != null:
		ov.free()
		ov = null


func test_idle_nodes_come_one_kind_a_frame() -> void:
	var children: int = ov.get_child_count()
	var first: int = -1
	var done: int = -1
	for f: int in OverlayView.IDLE_MAKE_FRAMES + 10:
		ov.call("update_view", 0.0, 0.016)
		var now: int = ov.get_child_count()
		assert_true(now - children <= 1, "at most one node a frame (frame %d)" % f)
		var steps: int = int(ov.get("_made_steps"))
		if steps > 0 and first < 0:
			first = f
		if ov.get("_tiles") != null and done < 0:
			done = f
		children = now
	assert_true(first >= OverlayView.IDLE_MAKE_FRAMES - 1, "nothing made before the wait ends")
	assert_true(done >= 0, "everything made in the end")
	assert_eq(done - first, 3, "four steps on four frames")
	assert_eq(ov.call("shown_counts"), Vector2i.ZERO, "nothing drawn")
	var wash: Node3D = ov.get_node_or_null("Wash") as Node3D
	assert_true(wash != null and not wash.visible, "the wash stays hidden")
