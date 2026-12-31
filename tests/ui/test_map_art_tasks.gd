# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A map picture that is half painted holds a worker task (it reads the trees).
## The engine crashed on exit (code 139) when the app closed with that task
## still running, so the app waits for it when the last picture leaves.

var _library: DefLibrary


func before_each() -> void:
	_library = DefLoader.new().load_all()
	UiMapArt.defs = _library
	UiMapPicture._line.clear()
	UiMapPicture._job = null


func after_each() -> void:
	UiMapArt.finish_all()
	UiMapArt.defs = null
	UiMapPicture._line.clear()
	UiMapPicture._job = null


## Paints until the scenery task has started. Null when it ended too fast to see.
func _job_at_scenery() -> UiMapArt:
	var job: UiMapArt = UiMapArt.new(_library.scenario("clover_meadow_slice"))
	job.dots = true
	var rounds: int = 0
	while job.phase != UiMapArt.Phase.SCENERY and not job.is_done() and rounds < 10000:
		job.advance(1000000)
		rounds += 1
	return job if job.phase == UiMapArt.Phase.SCENERY and job._task >= 0 else null


func test_waiting_for_tasks_leaves_none_running() -> void:
	var job: UiMapArt = _job_at_scenery()
	if job == null:
		return
	job.wait_for_tasks()
	assert_eq(job._task, -1, "the task is waited for and let go")
	assert_eq(job._prep_task, -1, "no prepare task either")


func test_forgetting_all_pictures_waits_for_the_job() -> void:
	var job: UiMapArt = _job_at_scenery()
	if job == null:
		return
	UiMapPicture._job = job
	UiMapPicture.forget_all()
	assert_null(UiMapPicture._job, "the job is dropped")
	assert_eq(job._task, -1, "its task was waited for")


func test_a_dropped_threaded_job_is_waited_for() -> void:
	var job: UiMapArt = UiMapArt.new(_library.scenario("clover_meadow_slice"))
	job.threaded = true
	while job.phase == UiMapArt.Phase.HILLS:
		job.advance(1000000)
	job.release()
	UiMapArt.finish_all()
	assert_eq(job._prep_task, -1, "the prepare task is let go")
	assert_eq(UiMapArt._busy.size(), 0, "nothing is kept")
