# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Queues are drawn in the player's queue style: "paved" keeps the queue
## deck, other styles lay their own paving with queue colored joints.

const PathViewScript = preload("res://src/render/path_view.gd")


func test_a_queue_is_paved_in_its_style() -> void:
	var pv: Node3D = PathViewScript.new()
	pv.set("style", ModelStyle.new())
	var ms: ModelStyle = pv.get("style")
	var n: PathNode = PathNode.new()
	n.kind = PathNode.KIND_QUEUE
	n.style = "paved"
	var plain: Array = pv.call("_look", n)
	assert_eq(plain[0], ms.color("queue"), "paved: the queue deck")
	assert_eq(plain[4], "grid4")
	n.style = "brick"
	var brick: Array = pv.call("_look", n)
	assert_eq(brick[4], "brick", "brick paving")
	assert_eq(brick[0], ms.color("coral"))
	assert_eq(brick[2], ms.color("queue"), "queue colored joints")
	n.kind = PathNode.KIND_PATH
	assert_eq((pv.call("_look", n) as Array)[2], ms.color("warm_white"), "a brick path keeps its own joints")
	pv.free()
