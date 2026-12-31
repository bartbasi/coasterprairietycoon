# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A park loaded on a worker thread (SaveStore.load_park_background, LoadJob)
## is the same park load_park() gives: same hash, same refusals, the same
## fall back to the backup, the same messages in SaveStore.last_error.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const SLOT: String = "test_load_job"
const FIXTURES: PackedStringArray = ["format_1_slice.json", "format_2_slice.json", "format_3_slice.json", "format_4_busy.json", "format_5_busy.json", "format_5_edges.json"]

var _lib: DefLibrary = null


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func after_each() -> void:
	LoadJob.test_delay_ms = 0
	SaveStore.delete_park(SLOT)
	SaveStore.last_error = ""


func _path() -> String:
	return SaveStore.parks_dir().path_join(SLOT + ".json")


func _write(path: String, text: String) -> void:
	SaveStore.make_dirs()
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Waits for a job the way a loading card does: asks once a "frame".
func _finish(job: LoadJob) -> Park:
	for i: int in 20000:
		if job.is_done():
			return job.park()
		OS.delay_msec(1)
	fail("the job never finished")
	return job.wait()


func test_every_fixture_loads_the_same_on_the_worker() -> void:
	for file_name: String in FIXTURES:
		_write(_path(), FileAccess.get_file_as_string("res://tests/save/fixtures/" + file_name))
		var here: Park = SaveStore.load_park(SLOT, _defs())
		assert_not_null(here, "%s: %s" % [file_name, SaveStore.last_error])
		var job: LoadJob = SaveStore.load_park_background(SLOT, _defs())
		var there: Park = _finish(job)
		assert_not_null(there, "%s: %s" % [file_name, job.problem])
		if here == null or there == null:
			continue
		assert_eq(job.problem, "")
		assert_eq(SaveStore.last_error, "")
		assert_eq(SaveStore.state_hash(there), SaveStore.state_hash(here), file_name)
		# And it plays on the same.
		for t: int in 60:
			here.tick()
			there.tick()
		assert_eq(SaveStore.state_hash(there), SaveStore.state_hash(here), file_name + " after 60 ticks")


func test_a_saved_park_loads_the_same_and_wait_gives_it_too() -> void:
	var p: Park = F.park(21)
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 12)), PathNode.KIND_PATH, "paved"))
	for i: int in 5:
		p.tick()
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var job: LoadJob = SaveStore.load_park_background(SLOT, F.library())
	var q: Park = job.wait()
	assert_not_null(q, job.problem)
	assert_true(job.is_done())
	assert_eq(job.park(), q)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))


func test_a_damaged_file_falls_back_to_the_backup_as_load_park_does() -> void:
	var p: Park = F.park(21)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var first: String = SaveStore.state_hash(p)
	p.tick()
	assert_eq(SaveStore.save_park(p, SLOT), "")
	_write(_path(), "{\"format\": 1, \"seed\": ")
	var q: Park = _finish(SaveStore.load_park_background(SLOT, F.library()))
	assert_not_null(q, "the backup loads")
	if q != null:
		assert_eq(SaveStore.state_hash(q), first, "the backup is the save before")
	assert_eq(SaveStore.last_error, "")


func test_a_bad_file_with_no_backup_fails_with_the_same_message() -> void:
	SaveStore.last_error = "left over"
	assert_null(_finish(SaveStore.load_park_background(SLOT, F.library())))
	assert_eq(SaveStore.last_error, "There is no saved park here.")
	_write(_path(), "{\"format\": 1, \"seed\": ")
	var job: LoadJob = SaveStore.load_park_background(SLOT, F.library())
	assert_null(_finish(job))
	assert_eq(job.problem, "This save is damaged and can't be read.")
	assert_eq(SaveStore.last_error, job.problem)
	assert_null(SaveStore.load_park(SLOT, F.library()))
	assert_eq(SaveStore.last_error, job.problem, "load_park says the same")
	# A park that breaks a check while it is built.
	_write(_path(), "{\"format\": %d, \"seed\": \"x\"}" % SaveStore.FORMAT)
	job = SaveStore.load_park_background(SLOT, F.library())
	assert_null(_finish(job))
	assert_eq(job.problem, "This save is damaged (seed).")
	# A bad slot name never starts a thread.
	job = SaveStore.load_park_background("../x", F.library())
	assert_true(job.is_done())
	assert_null(job.park())
	assert_eq(SaveStore.last_error, "That save name can't be used.")


func test_a_newer_file_is_refused_with_no_fall_back() -> void:
	var p: Park = F.park(21)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	p.tick()
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path()))
	data["format"] = SaveStore.FORMAT + 1
	_write(_path(), JSON.stringify(data))
	var job: LoadJob = SaveStore.load_park_background(SLOT, F.library())
	assert_null(_finish(job), "no fall back to the backup")
	assert_true(job.newer)
	assert_true(SaveStore.last_error.contains("newer version"), SaveStore.last_error)
	assert_true(SaveStore._was_newer)


func test_open_save_background_gives_the_same_key_as_open_save() -> void:
	var a: Park = F.park(21)
	assert_eq(SaveStore.save_park(a, SLOT), "")
	var here: Park = SaveStore.open_save(SLOT, F.library())
	var there: Park = _finish(SaveStore.open_save_background(SLOT, F.library()))
	assert_not_null(there, SaveStore.last_error)
	if there != null:
		assert_eq(SaveStore.key_of(there), SaveStore.key_of(here))


func test_the_slot_is_never_saved_while_its_job_reads_it() -> void:
	var p: Park = F.park(21)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var text: String = FileAccess.get_file_as_string(_path())
	LoadJob.test_delay_ms = 300
	var job: LoadJob = SaveStore.load_park_background(SLOT, F.library())
	assert_true(SaveStore.is_opening(SLOT))
	p.tick()
	assert_ne(SaveStore.save_park(p, SLOT), "", "refused while the job runs")
	assert_eq(FileAccess.get_file_as_string(_path()), text, "the file is as it was")
	assert_eq(SaveStore.save_park(p, "test_load_job_other"), "", "another slot saves")
	SaveStore.delete_park("test_load_job_other")
	assert_not_null(job.wait())
	assert_false(SaveStore.is_opening(SLOT))
	assert_eq(SaveStore.save_park(p, SLOT), "", "saved again once it is over")


func test_a_dropped_job_waits_for_its_worker_and_frees_the_slot() -> void:
	var p: Park = F.park(21)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	LoadJob.test_delay_ms = 200
	var job: LoadJob = SaveStore.load_park_background(SLOT, F.library())
	assert_true(SaveStore.is_opening(SLOT))
	job = null
	assert_false(SaveStore.is_opening(SLOT), "the slot is free")
	assert_eq(SaveStore.save_park(p, SLOT), "")


func test_the_job_reports_the_models_of_the_park_once_parsed() -> void:
	_write(_path(), FileAccess.get_file_as_string("res://tests/save/fixtures/format_5_busy.json"))
	var job: LoadJob = SaveStore.load_park_background(SLOT, _defs())
	var park: Park = _finish(job)
	assert_not_null(park, job.problem)
	var early: Array = job.take_early()
	assert_true(early.has(["ride", "carousel", 1]), "a ride with its id")
	assert_true(early.has(["ride", "looping_coaster", 5]), "a coaster too: the warm skips it")
	assert_true(early.has(["stall", "burger_stall", 1]), "a stall")
	assert_true(early.has(["scenery", "tree_oak", 0]), "scenery")
	var oaks: int = 0
	for e: Array in early:
		if e == ["scenery", "tree_oak", 0]:
			oaks += 1
	assert_eq(oaks, 1, "scenery once per def")
	assert_eq(job.take_early(), [], "each entry comes once")


func test_a_straight_load_reports_nothing_and_loads_the_same() -> void:
	_write(_path(), FileAccess.get_file_as_string("res://tests/save/fixtures/format_5_busy.json"))
	var here: Park = SaveStore.load_park(SLOT, _defs())
	var job: LoadJob = SaveStore.load_park_background(SLOT, _defs())
	var there: Park = _finish(job)
	assert_not_null(here)
	assert_not_null(there)
	if here != null and there != null:
		assert_eq(SaveStore.state_hash(there), SaveStore.state_hash(here))


func test_early_ids_skips_what_is_not_an_entry_and_has_a_ceiling() -> void:
	var data: Dictionary = {
		"rides": {"rides": [{"def": 5}, "x", {"def": "carousel", "id": 1.0e12}, {"def": "carousel", "id": 2.0}, {"id": 3}]},
		"stalls": "bad",
		"world": {"scenery": [{"def": "a"}, {"def": "a", "id": 9}, null]},
	}
	assert_eq(SaveStore.early_ids(data), [["ride", "carousel", 0], ["ride", "carousel", 2], ["scenery", "a", 0]])
	assert_eq(SaveStore.early_ids({}), [])
	assert_eq(SaveStore.early_ids({"rides": [1, 2], "world": {"scenery": {"def": "a"}}}), [])
	var many: Array = []
	for i: int in SaveStore.EARLY_MAX + 50:
		many.append({"def": "carousel", "id": i})
	assert_eq(SaveStore.early_ids({"rides": {"rides": many}}).size(), SaveStore.EARLY_MAX)


func test_a_failed_read_reports_nothing() -> void:
	_write(_path(), "{ not json")
	var job: LoadJob = SaveStore.load_park_background(SLOT, _defs())
	assert_null(_finish(job))
	assert_eq(job.take_early(), [])
