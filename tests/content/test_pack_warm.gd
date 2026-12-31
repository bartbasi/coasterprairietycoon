# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The warm up asks for the ride packs one at a time and ends, and every pack is
## there afterwards.

func after_each() -> void:
	Lazy.finish()


func _pack_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	for key: StringName in Lazy.PATHS:
		if String(key).begins_with("pack_"):
			keys.append(key)
	return keys


func test_warming_asks_for_the_packs_one_at_a_time_and_ends() -> void:
	RideModels.warm(["frog_hoppers"])
	var guard: int = 0
	while Lazy.warm_next_pack() and guard < 4000:
		OS.delay_msec(10)
		guard += 1
	assert_true(guard < 4000, "every pack was asked for in the end")
	for key: StringName in _pack_keys():
		assert_not_null(Lazy.pack(key), "%s is there after the warm up" % key)
