# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The session stores of built models can be emptied (for tools that draw many
## rides in one process).

const ModelCacheScript = preload("res://src/render/model_cache.gd")
const RideViewScript = preload("res://src/render/ride_view.gd")


func test_clear_shared_forgets_the_models_of_the_session() -> void:
	var cache: RefCounted = ModelCacheScript.new(ModelStyle.new())
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-1, 0, -1), Vector3(1, 1, 1), Color(0.5, 0.5, 0.5), 0.0)
	var m: ModelResult = ModelResult.new()
	m.mesh = kit.build(false)
	cache.call("put", "zz_clear_probe|{}|(1.0, 1.0, 1.0)", m)
	var other: RefCounted = ModelCacheScript.new(ModelStyle.new())
	assert_true(other.call("has_model", "zz_clear_probe|{}|(1.0, 1.0, 1.0)"), "a second cache sees it")
	ModelCacheScript.clear_shared()
	assert_false(other.call("has_model", "zz_clear_probe|{}|(1.0, 1.0, 1.0)"), "gone after clear_shared")


func test_clear_merged_empties_the_store() -> void:
	var rides: Node3D = RideViewScript.new()
	rides.call("_keep_merged", ModelResult.new(), [null, null])
	rides.free()
	RideViewScript.clear_merged()
	assert_eq(RideViewScript._merged.size(), 0)


## Full, the store keeps only the models the park shows (review Z5).
func test_a_full_merge_store_keeps_what_is_shown() -> void:
	RideViewScript.clear_merged()
	var rides: Node3D = RideViewScript.new()
	for i: int in RideViewScript.MERGED_MAX:
		rides.call("_keep_merged", ModelResult.new(), [null, null])
	assert_eq(RideViewScript._merged.size(), RideViewScript.MERGED_MAX)
	var last: ModelResult = ModelResult.new()
	rides.call("_keep_merged", last, [null, null])
	assert_eq(RideViewScript._merged.size(), 1, "nothing shown: only the new one stays")
	assert_true(RideViewScript._merged.has(last))
	rides.free()
	RideViewScript.clear_merged()


## Models that were only a ghost let go of their lists after a few more
## (review Z4).
func test_old_ghost_models_let_go_of_their_lists() -> void:
	var made: Array[ModelResult] = []
	for i: int in ModelCacheScript.LISTS_KEPT + 2:
		var kit: MeshKit = MeshKit.new()
		kit.block(Vector3.ZERO, Vector3.ONE, Color.WHITE, 0.0)
		MeshKit.keep_lists(true)
		var m: ModelResult = ModelResult.new()
		m.mesh = kit.build(false)
		MeshKit.keep_lists(false)
		ModelCacheScript._listed_add(m)
		made.append(m)
	assert_true(MeshKit.kept_lists(made[0].mesh).is_empty(), "the oldest let go")
	assert_true(MeshKit.kept_lists(made[1].mesh).is_empty())
	assert_false(MeshKit.kept_lists(made[made.size() - 1].mesh).is_empty(), "the newest keeps them")
