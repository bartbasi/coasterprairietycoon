# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The gardens rule (beds dry, grass grows, handymen water and mow, DESIGN
## 11.8, 12.2) stays off in the first ten campaign parks, groups A and B,
## so they stay simple (SCENARIOS 26.2).

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## 1 for Clover Meadow, n for "sNN_...", 0 for the rest.
static func _number(id: String) -> int:
	if id == "clover_meadow_slice":
		return 1
	if id.length() > 4 and id[0] == "s" and id[3] == "_" and id.substr(1, 2).is_valid_int():
		return int(id.substr(1, 2))
	return 0


func test_groups_a_and_b_play_without_gardens() -> void:
	var ids: Array = _defs().scenarios.keys()
	ids.sort()
	var seen: int = 0
	for id: Variant in ids:
		var n: int = _number(str(id))
		if n < 1 or n > 10:
			continue
		seen += 1
		assert_false((_defs().scenarios[id] as ScenarioDef).gardens, "%s keeps gardens off" % id)
	assert_true(seen >= 9, "the first parks are there: %d" % seen)
