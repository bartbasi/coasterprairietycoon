# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The app waits for a park that is still being saved on a worker before it
## quits: main.gd calls Lazy.finish_saves() on the close request and when the
## scene ends (review 2026-12-24, F2).

const BUSY: String = "res://tests/save/fixtures/format_5_busy.json"
const SLOT: String = "test_quit_save"


func after_each() -> void:
	SaveStore.finish_saves()
	SaveJob.test_delay_ms = 0
	SaveStore.delete_park(SLOT)


func test_finishing_the_saves_waits_for_a_slow_background_save() -> void:
	var park: Park = SaveStore._load_file(ProjectSettings.globalize_path(BUSY), DefLoader.new().load_all())
	assert_not_null(park, SaveStore.last_error)
	if park == null:
		return
	SaveJob.test_delay_ms = 300
	var job: SaveJob = SaveStore.save_park_background(park, SLOT)
	assert_true(SaveStore.is_saving(), "the save is still writing")
	Lazy.finish_saves()
	assert_false(SaveStore.is_saving(), "the app waited for it")
	assert_true(job.is_done(), "the job is done")
	assert_true(FileAccess.file_exists(SaveStore.parks_dir().path_join(SLOT + ".json")), "the park file is there")


func test_finishing_the_saves_with_nothing_running_does_nothing() -> void:
	SaveStore.finish_saves()
	Lazy.finish_saves()
	assert_false(SaveStore.is_saving(), "nothing is writing")
