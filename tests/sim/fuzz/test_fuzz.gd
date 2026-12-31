# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The short fuzzer run (SimFuzzer, tests/sim/fuzz/fuzzer.gd): random seeded
## commands, undo and ticks on a flat, a hilly and a lake sandbox with
## guests and on a scenario editor session, every check after every step.
## The long run is fuzz_long.gd, started by hand. A case it found and
## shrank goes at the end of this file.

## Steps per park and the save check interval, sized so the file stays under
## 20 seconds.
const STEPS: int = 30
const EDITOR_STEPS: int = 60
const SAVE_EVERY: int = 25
const SEED: int = 11

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _run(kind: String) -> void:
	var f: SimFuzzer = SimFuzzer.new(_defs(), kind, SEED)
	f.save_every = SAVE_EVERY
	f.run(EDITOR_STEPS if kind == "editor" else STEPS)
	if not f.failure.is_empty():
		var small: Array = SimFuzzer.shrink(_defs(), kind, SEED, f.ops, str(f.failure["check"]), 30, SAVE_EVERY)
		print(SimFuzzer.as_test(kind, SEED, small, f.failure, SAVE_EVERY))
	assert_true(f.failure.is_empty(), "%s: %s" % [kind, str(f.failure)])
	assert_true(int(f.stats["ok"]) > 5 and int(f.stats["refused"]) > 5, "%s: both kinds of answer: %s" % [kind, JSON.stringify(f.stats)])


func test_a_flat_park_survives_the_fuzzer() -> void:
	_run("flat")


func test_a_hilly_park_survives_the_fuzzer() -> void:
	_run("hills")


func test_a_lake_park_survives_the_fuzzer() -> void:
	_run("lake")


func test_an_editor_session_survives_the_fuzzer() -> void:
	_run("editor")


func test_a_replay_is_the_same_run() -> void:
	var f: SimFuzzer = SimFuzzer.new(_defs(), "flat", 3)
	f.save_every = 0
	f.run(12)
	var again: SimFuzzer = SimFuzzer.new(_defs(), "flat", 3)
	for op: Dictionary in f.ops:
		again.apply_op(op)
	assert_eq(SimFuzzer.state_text(again.park), SimFuzzer.state_text(f.park), "the same ops give the same park")


func test_the_checks_catch_a_broken_park() -> void:
	var f: SimFuzzer = SimFuzzer.new(_defs(), "flat", 5)
	assert_eq(SimFuzzer.audit(f.park), [], "a new park is sound")
	f.park.guests.in_park += 1
	assert_eq(str(SimFuzzer.audit(f.park)[0]), "counts_guests", "a wrong count is caught")
	f.park.guests.in_park -= 1
	f.park.world.path_dirt += 3
	assert_eq(str(SimFuzzer.audit(f.park)[0]), "counts_dirt")
	f.park.world.path_dirt -= 3
	assert_eq(SimFuzzer.literal({"a": [1, NAN, -INF, "x\"y"]}), "{\"a\": [1, NAN, -INF, \"x\\\"y\"]}")


## Found by the fuzzer (lake, seed 5, step 280): a save made after a path
## change but before the next tick loaded with the ride links found afresh,
## so the loaded park never met the change (the cut line did not close the
## ride) and went another way. The stale links are saved now.
func test_a_save_between_a_path_change_and_the_tick_plays_on_the_same() -> void:
	var f: SimFuzzer = SimFuzzer.new(_defs(), "flat", 1)
	for i: int in 300:
		f.park.tick()
	var queue_tile: Vector2i = Vector2i(SimFuzzer.MAP / 2 - 3, SimFuzzer.MAP - 5)
	var node: int = 0
	for e: Dictionary in f.park.world.elements_at(queue_tile):
		if int(e["kind"]) == World.EL_PATH:
			node = int(e["id"])
	assert_true(node > 0, "the scaffold's queue is there")
	assert_true(f.park.execute(WorldArea.path_remove([node])).ok, "the line is cut")
	var back: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(f.park))), _defs())
	assert_not_null(back)
	if back == null:
		return
	assert_eq(SimFuzzer.state_text(back), SimFuzzer.state_text(f.park), "the same park at load")
	for i: int in 200:
		f.park.tick()
		back.tick()
	assert_eq(SimFuzzer.first_difference(SimFuzzer.state_text(f.park), SimFuzzer.state_text(back)), "", "both go on the same")

