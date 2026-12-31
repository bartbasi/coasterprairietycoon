# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every shrunk case the fuzzer found, kept after its fix so the bug stays
## gone. Each case replays its commands on the park the fuzzer made for its
## kind and seed, with every check after each step (SimFuzzer.replay).
##
## To add one: run tests/sim/fuzz/fuzz_long.gd, take the ops list
## of the shrunk case it prints (SimFuzzer.as_test) and add a line to CASES:
## [name, park kind, seed, save every, ops].

static var _lib: DefLibrary

const CASES: Array = [
	# 2026-12-24: a queue stroke over the end of a queue, then undo, lost the
	# old links (WorldArea path_remove "relink").
	["undo_differs_lake_6", "lake", 6, 40, [
		{"cmd": {"type": "path_place", "tiles": [[21, 42, 12, -1], [21, 43, 12, -1], [22, 43, 12, -1], [22, 42, 12, -1]], "kind": 1, "style": "castle"}, "now": true},
	]],
	# 2026-12-25: leveling beside a raised path pushed the ground up to its
	# deck, and the undo was refused with "ground" (LandArea "touched").
	["undo_refused_editor_15", "editor", 15, 40, [
		{"cmd": {"type": "path_place", "tiles": [[6, 45, 14, -1], [5, 45, 14, -1], [4, 45, 14, -1]], "kind": 0, "style": "fair"}, "now": false},
		{"cmd": {"type": "land_level", "x": 2, "y": 45, "w": 1, "h": 1, "height": 18}, "now": true},
	]],
	# 2026-12-25: the checker looked for a ground element under a face piece
	# hung from the far side of its wall. Face pieces have none (F26).
	["refs_scenery_editor_14", "editor", 14, 40, [
		{"cmd": {"type": "scenery_place", "def": "candy_wall_wafer", "x": 22, "y": 43, "rot": 2, "edge": 2}, "now": false},
		{"cmd": {"type": "water_set", "x": 26, "y": 18, "w": 3, "h": 2, "level": 14}, "now": true},
		{"cmd": {"type": "scenery_place", "def": "neon_note", "x": 22, "y": 44, "rot": 0, "edge": 0, "level": 0, "face": 1}, "now": false},
	]],
]


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func test_every_shrunk_case_stays_fixed() -> void:
	assert_true(not CASES.is_empty())
	for case: Array in CASES:
		var got: Dictionary = SimFuzzer.replay(_defs(), str(case[1]), int(case[2]), case[4], int(case[3]))
		assert_true(got.is_empty(), "%s: %s" % [str(case[0]), str(got)])


func test_the_cases_are_well_formed() -> void:
	var names: Dictionary[String, bool] = {}
	for case: Array in CASES:
		assert_eq(case.size(), 5, str(case))
		assert_false(names.has(str(case[0])), "one name each: %s" % str(case[0]))
		names[str(case[0])] = true
		assert_true(SimFuzzer.PARKS.has(str(case[1])), str(case[1]))
		assert_true(case[4] is Array and not (case[4] as Array).is_empty())
