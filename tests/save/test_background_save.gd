# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Saves that finish on a worker thread (ARCHITECTURE 11): the same file as a
## save in one go, one tick in it however the park goes on, never two at
## once, readers wait for the writer, and a failed save keeps the old file.

const BUSY: String = "res://tests/save/fixtures/format_5_busy.json"
const SLOT: String = "test_bg_a"
const KEY: String = "test_bg_key"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func before_each() -> void:
	_clean()


func after_each() -> void:
	SaveStore.finish_saves()
	SaveJob.test_delay_ms = 0
	_clean()


func _clean() -> void:
	SaveStore.delete_park(SLOT)
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		SaveStore.delete_park("%s_auto%d" % [KEY, i + 1])
	var blocker: String = SaveStore.parks_dir().path_join(SLOT + ".json.tmp")
	if DirAccess.dir_exists_absolute(blocker):
		DirAccess.remove_absolute(blocker)


func _busy() -> Park:
	var park: Park = SaveStore._load_file(ProjectSettings.globalize_path(BUSY), _defs())
	assert_not_null(park, SaveStore.last_error)
	return park


func _text(suffix: String) -> String:
	return FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(SLOT + suffix))


## The text with its save sequence number set to 0. Each save takes the next
## number, so two saves of one park differ there and nowhere else.
func _no_seq(text: String) -> String:
	var seq: RegEx = RegEx.create_from_string("\"seq\":\\s*\\d+")
	assert_eq(seq.search_all(text).size(), 1, "one sequence number")
	return seq.sub(text, "\"seq\":0")


func test_the_file_is_byte_for_byte_the_save_made_in_one_go() -> void:
	var park: Park = _busy()
	if park == null:
		return
	assert_eq(SaveStore.save_park(park, SLOT), "")
	var main: String = _text(".json")
	var meta: String = _text(".meta.json")
	assert_true(main.length() > 1000)
	SaveStore.delete_park(SLOT)
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	assert_eq(job.slot, SLOT)
	assert_eq(job.wait(), "")
	assert_true(job.is_done())
	assert_false(SaveStore.is_saving())
	assert_true(_no_seq(_text(".json")) == _no_seq(main), "the main file is the same")
	assert_true(_no_seq(_text(".meta.json")) == _no_seq(meta), "the meta file is the same")
	assert_ne(_text(".json"), main, "but with the next sequence number")


func test_the_save_holds_the_tick_it_started_on_while_the_park_goes_on() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var at_start: String = SaveStore.state_hash(park)
	var tick: int = park.clock.tick
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	for i: int in 60:
		park.tick()
	park.events.drain()
	assert_ne(SaveStore.state_hash(park), at_start, "the park went on")
	assert_eq(job.wait(), "")
	var back: Park = SaveStore.load_park(SLOT, _defs())
	assert_not_null(back, SaveStore.last_error)
	if back != null:
		assert_eq(back.clock.tick, tick)
		assert_eq(SaveStore.state_hash(back), at_start, "exactly the park at the start")


func test_readers_wait_for_the_worker_and_see_the_new_save() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var want: String = SaveStore.state_hash(park)
	# The worker waits before it writes, so without the wait every reader
	# below would find no save at all.
	SaveJob.test_delay_ms = 300
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	assert_false(job.is_done(), "still writing")
	assert_true(SaveStore.is_saving())
	var back: Park = SaveStore.load_park(SLOT, _defs())
	assert_true(job.is_done(), "the load waited")
	assert_not_null(back, SaveStore.last_error)
	if back != null:
		assert_eq(SaveStore.state_hash(back), want)
	SaveStore.delete_park(SLOT)
	job = SaveStore.save_park_background(park, SLOT)
	assert_true(SaveStore.has_park(SLOT), "has_park waited")
	SaveStore.delete_park(SLOT)
	job = SaveStore.save_park_background(park, SLOT)
	var listed: bool = false
	for entry: Dictionary in SaveStore.list_parks():
		if str(entry["slot"]) == SLOT:
			listed = true
	assert_true(listed, "the list waited")
	job = SaveStore.save_park_background(park, SLOT)
	SaveStore.delete_park(SLOT)
	assert_true(job.is_done())
	SaveJob.test_delay_ms = 0
	assert_false(SaveStore.has_park(SLOT), "deleted after the write, not before it")


func test_a_save_now_after_a_background_save_writes_the_newest_park() -> void:
	var park: Park = _busy()
	if park == null:
		return
	SaveJob.test_delay_ms = 300
	var first: SaveJob = SaveStore.save_park_background(park, SLOT)
	for i: int in 30:
		park.tick()
	park.events.drain()
	var newest: String = SaveStore.state_hash(park)
	assert_eq(SaveStore.save_park(park, SLOT), "")
	assert_true(first.is_done(), "the pause save waited for the worker")
	var back: Park = SaveStore.load_park(SLOT, _defs())
	assert_not_null(back, SaveStore.last_error)
	if back != null:
		assert_eq(SaveStore.state_hash(back), newest, "the newest state, not the one before")
	# Two background saves in a row: the second waits for the first.
	var a: SaveJob = SaveStore.save_park_background(park, SLOT)
	park.tick()
	park.events.drain()
	var later: String = SaveStore.state_hash(park)
	var b: SaveJob = SaveStore.save_park_background(park, SLOT)
	assert_true(a.is_done(), "never two at once")
	assert_eq(b.wait(), "")
	back = SaveStore.load_park(SLOT, _defs())
	if back != null:
		assert_eq(SaveStore.state_hash(back), later)


func test_a_bad_value_never_reaches_a_file() -> void:
	var main: String = SaveStore.parks_dir().path_join(SLOT + ".json")
	var meta: String = SaveStore.parks_dir().path_join(SLOT + ".meta.json")
	SaveStore.make_dirs()
	var cases: Array = [
		{"a": [1, NAN]}, {"x": INF}, {"x": -INF}, {"g": {"pos": Vector3(1, 2, 3)}}, {"rides": {3: 1}},
		{"o": RefCounted.new()}, {"f": PackedFloat32Array([1.0, NAN])}, {"deep": [[{"z": [INF]}]]},
	]
	for bad: Dictionary in cases:
		var why: String = SaveStore.write_prepared(bad, {"seq": 1}, main, meta)
		assert_true(why.contains("because of a bug"), str(bad.keys()) + ": " + why)
		assert_false(FileAccess.file_exists(main), "nothing written")
		assert_false(FileAccess.file_exists(meta))
		assert_false(SaveStore._all_good(bad), "the quick check agrees")
	var good: Dictionary = {"a": [1, 2.5, "x", {"b": PackedInt32Array([1])}], "n": null, "f": PackedFloat64Array([1.5])}
	assert_true(SaveStore._all_good(good))
	assert_eq(SaveStore.write_prepared(good, {"seq": 1}, main, meta), "")
	assert_true(FileAccess.file_exists(main))
	# In the background too: the job reports it and the old file stays.
	var park: Park = _busy()
	if park == null:
		return
	assert_eq(SaveStore.save_park(park, SLOT), "")
	var old: String = _text(".json")
	park.park_name = "Changed"
	var queued: Array[Dictionary] = [{"type": "park_rename", "value": NAN}]
	park.set_pending(queued)
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	var why: String = job.wait()
	assert_true(why.contains("because of a bug"), why)
	assert_true(_text(".json") == old, "the old file stays")


func test_a_failed_background_save_says_why_and_keeps_the_old_file() -> void:
	var park: Park = _busy()
	if park == null:
		return
	assert_eq(SaveStore.save_park(park, SLOT), "")
	var old: String = _text(".json")
	park.tick()
	park.events.drain()
	# A folder where the temp file goes: the device refuses the write.
	DirAccess.make_dir_absolute(SaveStore.parks_dir().path_join(SLOT + ".json.tmp"))
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	var why: String = job.wait()
	assert_ne(why, "", "the player is told")
	assert_eq(job.problem, why)
	assert_true(_text(".json") == old, "the old file stays")
	assert_eq(SaveStore.save_park_background(park, "bad slot!").wait(), "That save name can't be used.")


func test_autosave_in_the_background_rotates_like_the_one_in_one_go() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var slots: PackedStringArray = PackedStringArray()
	for i: int in SaveStore.AUTOSAVE_SLOTS + 1:
		var job: SaveJob = SaveStore.autosave_background(park, KEY)
		assert_eq(job.wait(), "")
		slots.append(job.slot)
		park.tick()
	assert_eq(slots, PackedStringArray([KEY + "_auto1", KEY + "_auto2", KEY + "_auto3", KEY + "_auto1"]), "the oldest goes first")
	assert_eq(SaveStore.autosave_background(park, "bad key!").wait(), "That save name can't be used.")


func test_finish_saves_waits_and_is_safe_with_nothing_running() -> void:
	SaveStore.finish_saves()
	assert_false(SaveStore.is_saving())
	var park: Park = _busy()
	if park == null:
		return
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	SaveStore.finish_saves()
	assert_true(job.is_done())
	assert_eq(job.problem, "")
	assert_false(SaveStore.is_saving())
