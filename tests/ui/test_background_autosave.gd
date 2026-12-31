# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The autosave while the player plays runs on a worker (SaveStore.autosave_background).
## The park screen starts at most one, looks at it once a frame, shows a failure
## the way a failed save is shown, and waits for it before a pause save, before
## leaving the park and before the front door.

var shell: UiAppShell
var screen: UiParkScreen


func before_each() -> void:
	UiParkScreen.saving_enabled = true
	UiSettings.persist = false
	var defs: DefLibrary = DefLoader.new().load_all()
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = defs
	shell._setup(false)
	shell._begin_new("clover_meadow_slice")
	screen = shell.park_screen
	screen.set_speed(0)
	for i: int in 5:
		screen.park.tick()


func after_each() -> void:
	SaveStore.finish_saves()
	SaveJob.test_delay_ms = 0
	if screen != null and is_instance_valid(screen) and screen.park != null:
		var key: String = screen.save_key()
		SaveStore.delete_park(key)
		for i: int in SaveStore.AUTOSAVE_SLOTS:
			SaveStore.delete_park("%s_auto%d" % [key, i + 1])
			DirAccess.remove_absolute(SaveStore.parks_dir().path_join("%s_auto%d.json.tmp" % [key, i + 1]))
	if is_instance_valid(shell):
		shell.free()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


func _wait_for(job_done: Callable) -> void:
	for i: int in 400:
		if job_done.call():
			return
		OS.delay_msec(10)
	fail("the save never finished")


func test_an_autosave_runs_on_a_worker_and_only_one_at_a_time() -> void:
	SaveJob.test_delay_ms = 300
	assert_true(screen.autosave_now(), "it started")
	assert_true(screen.is_saving_in_background(), "it is still writing")
	assert_false(screen.autosave_now(), "the next moment comes early: skipped")
	_wait_for(func() -> bool:
		screen._poll_background_save()
		return not screen.is_saving_in_background())
	assert_eq(screen.save_problem, "")
	var found: bool = false
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		found = found or SaveStore.has_park("%s_auto%d" % [screen.save_key(), i + 1])
	assert_true(found, "an autosave file is there")
	assert_true(screen.autosave_now(), "once it is over the next one may start")
	screen.finish_background_save()


func test_a_failed_autosave_is_shown_like_a_failed_save() -> void:
	SaveJob.test_delay_ms = 50
	var slot: String = SaveStore._autosave_slot(screen.save_key())
	# A folder where the temp file goes: the write cannot happen.
	var blocked: String = SaveStore.parks_dir().path_join(slot + ".json.tmp")
	DirAccess.make_dir_recursive_absolute(blocked)
	assert_true(screen.autosave_now(), "it started")
	_wait_for(func() -> bool:
		screen._poll_background_save()
		return not screen.is_saving_in_background())
	DirAccess.remove_absolute(blocked)
	# The engine has no tree in tests, so the HUD is not built and the toast
	# itself cannot be read. _report_save keeps the problem and shows the toast.
	assert_false(screen.save_problem.is_empty(), "the problem is kept for the leave card")


func test_a_pause_while_an_autosave_runs_waits_and_saves_the_park() -> void:
	SaveJob.test_delay_ms = 200
	assert_true(screen.autosave_now())
	assert_true(screen.is_saving_in_background())
	screen.park.tick()
	assert_true(screen.save_if_changed(), "the pause save went through")
	assert_false(screen.is_saving_in_background(), "the worker was waited for")
	assert_false(SaveStore.is_saving())
	assert_eq(screen.save_problem, "")
	assert_true(SaveStore.has_park(screen.save_key()), "the main save is there")


func test_a_pause_while_an_autosave_fails_still_tells_the_player() -> void:
	SaveJob.test_delay_ms = 100
	var slot: String = SaveStore._autosave_slot(screen.save_key())
	var blocked: String = SaveStore.parks_dir().path_join(slot + ".json.tmp")
	DirAccess.make_dir_recursive_absolute(blocked)
	assert_true(screen.autosave_now())
	screen.finish_background_save()
	DirAccess.remove_absolute(blocked)
	assert_false(screen.is_saving_in_background())
	assert_false(screen.save_problem.is_empty(), "the failure was reported when the job was waited for")


func test_leaving_while_an_autosave_runs_waits_for_it() -> void:
	SaveJob.test_delay_ms = 200
	var left: Array = [0]
	# The shell needs a window to show the front door: only count the signal.
	for link: Dictionary in screen.leave_requested.get_connections():
		screen.leave_requested.disconnect(link["callable"] as Callable)
	screen.leave_requested.connect(func() -> void: left[0] += 1)
	assert_true(screen.autosave_now())
	assert_true(SaveStore.is_saving())
	screen.leave()
	assert_eq(left[0], 1, "the park was left")
	assert_false(SaveStore.is_saving(), "nothing is writing any more")
	assert_false(screen.is_saving_in_background())
	assert_true(SaveStore.has_park(screen.save_key()))

