# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The finger scripts end through FingerGuard. A run that did nothing, ran too
## few steps or had no park screen must not pass.


func test_a_missing_park_screen_fails_the_run() -> void:
	var guard: FingerGuard = FingerGuard.new("test finger")
	assert_false(guard.loaded(null, "no shell"))
	var shell: UiAppShell = UiAppShell.new()
	assert_false(guard.loaded(shell, "a shell with no park"))
	shell.free()
	assert_eq(guard.problems.size(), 2)
	guard.steps = 50
	assert_eq(guard.finish(0, 10), 1, "zero failed steps still fails when the screen did not load")


func test_too_few_steps_fail_the_run() -> void:
	var guard: FingerGuard = FingerGuard.new("test finger")
	for i: int in 9:
		guard.step()
	assert_eq(guard.finish(0, 10), 1, "9 of 10 steps")
	guard.step()
	var full: FingerGuard = FingerGuard.new("test finger")
	for i: int in 10:
		full.step()
	assert_eq(full.finish(0, 10), 0, "every step ran and none failed")
	assert_eq(full.finish(1, 10), 1, "a failed step fails the run")


func test_a_script_that_reports_nothing_fails() -> void:
	var guard: FingerGuard = FingerGuard.new("test finger")
	assert_eq(guard.finish(0, 1), 1)
