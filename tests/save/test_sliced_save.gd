# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A background save copies its guests a slice a frame (save slicing plan,
## 2026-12-24): the file is the one a save in one go makes, a tick or a
## command in between finishes the copy first, a pause save is complete at
## once, SimRunner holds the ticks meanwhile, and the park's hash never
## depends on whether a save ran.

const BUSY: String = "res://tests/save/fixtures/format_5_busy.json"
const SLOT: String = "test_slice_a"
const SLOT_B: String = "test_slice_b"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func before_each() -> void:
	_clean()


func after_each() -> void:
	SaveStore.finish_saves()
	_clean()


func _clean() -> void:
	for slot: String in [SLOT, SLOT_B]:
		SaveStore.delete_park(slot)


func _busy() -> Park:
	var park: Park = SaveStore._load_file(ProjectSettings.globalize_path(BUSY), _defs())
	assert_not_null(park, SaveStore.last_error)
	return park


func _text(slot: String) -> String:
	return FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(slot + ".json"))


func _without_seq(text: String) -> String:
	var data: Dictionary = JSON.parse_string(text)
	data.erase("seq")
	return JSON.stringify(data, "", true, true)


func test_the_file_is_the_one_a_save_in_one_go_makes() -> void:
	var park: Park = _busy()
	if park == null:
		return
	assert_eq(SaveStore.save_park(park, SLOT_B), "")
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	assert_true(SaveStore.is_taking(), "the guests are copied over frames")
	assert_false(job.is_done())
	var frames: int = 0
	while SaveStore.is_taking():
		SaveStore.step_save(200)
		frames += 1
	assert_true(frames > 1, "it took %d frames" % frames)
	assert_eq(job.wait(), "")
	assert_true(_without_seq(_text(SLOT)) == _without_seq(_text(SLOT_B)), "the same park, byte for byte")


func test_a_tick_or_a_command_in_between_finishes_the_copy_first() -> void:
	var park: Park = _busy()
	if park == null:
		return
	assert_eq(SaveStore.save_park(park, SLOT_B), "")
	var before: String = _without_seq(_text(SLOT_B))
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	SaveStore.step_save(100)
	assert_true(SaveStore.is_taking())
	park.tick()
	assert_false(SaveStore.is_taking(), "the tick finished the copy")
	assert_eq(job.wait(), "")
	assert_true(_without_seq(_text(SLOT)) == before, "the save is the moment before the tick")
	# The same with a command.
	assert_eq(SaveStore.save_park(park, SLOT_B), "")
	before = _without_seq(_text(SLOT_B))
	job = SaveStore.save_park_background(park, SLOT)
	SaveStore.step_save(100)
	var built: CommandResult = park.execute(ParkArea.park_rename("Sliced Test Park"))
	assert_false(SaveStore.is_taking(), "the command finished the copy (%s)" % built.error)
	assert_eq(job.wait(), "")
	assert_true(_without_seq(_text(SLOT)) == before, "the save is the moment before the command")


func test_a_pause_save_during_the_copy_is_complete_at_once() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	SaveStore.step_save(100)
	assert_eq(SaveStore.save_park(park, SLOT_B), "", "the pause save")
	assert_false(SaveStore.is_taking())
	assert_true(job.is_done(), "the background save is written before the pause save returns")
	assert_eq(job.problem, "")
	assert_true(_without_seq(_text(SLOT)) == _without_seq(_text(SLOT_B)))
	assert_not_null(SaveStore.load_park(SLOT, _defs()), SaveStore.last_error)


func test_sim_runner_holds_the_ticks_while_the_guests_are_copied() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var runner: SimRunner = SimRunner.new()
	runner.park = park
	runner.speed = 4
	var tick: int = park.clock.tick
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	var frames: int = 0
	while SaveStore.is_taking() and frames < 100:
		runner.advance(0.1)
		frames += 1
		if SaveStore.is_taking():
			assert_eq(park.clock.tick, tick, "no tick while copying, frame %d" % frames)
	assert_false(SaveStore.is_taking())
	assert_true(frames <= SaveStore.MAX_SLICE_FRAMES, "at most %d frames, took %d" % [SaveStore.MAX_SLICE_FRAMES, frames])
	assert_eq(job.wait(), "")
	runner.advance(0.1)
	assert_true(park.clock.tick > tick, "ticks go on after")


func test_the_hash_never_depends_on_whether_a_save_ran() -> void:
	var a: Park = _busy()
	var b: Park = _busy()
	if a == null or b == null:
		return
	for round: int in 3:
		var job: SaveJob = SaveStore.save_park_background(a, SLOT)
		SaveStore.step_save(150)
		for i: int in 30:
			a.tick()
			b.tick()
		a.events.drain()
		b.events.drain()
		assert_eq(job.wait(), "")
		assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b), "round %d" % round)


func test_a_load_or_a_quit_during_the_copy_waits_for_it() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	assert_true(SaveStore.is_taking())
	var back: Park = SaveStore.load_park(SLOT, _defs())
	assert_not_null(back, "the load waited for the save: " + SaveStore.last_error)
	assert_true(job.is_done())
	job = SaveStore.save_park_background(park, SLOT)
	SaveStore.finish_saves()
	assert_false(SaveStore.is_taking())
	assert_true(job.is_done())
	assert_eq(job.problem, "")
	assert_false(park.before_change.is_valid(), "the hook is gone once the copy is done")
