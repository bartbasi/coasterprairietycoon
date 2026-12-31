# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The safe area is kept between frames. Coming back from the background, or
## the window getting focus again, makes the shell forget it, so a fold or a
## turn that happened while the game was away is caught.


func _shell() -> UiAppShell:
	UiSettings.persist = false
	return UiAppShell.new()


func test_resume_makes_the_shell_forget_the_kept_safe_area() -> void:
	var shell: UiAppShell = _shell()
	UiScale._safe_key = [Vector2i(10, 10), Vector2i(0, 0)]
	shell.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_true(UiScale._safe_key.is_empty(), "asked again next time")
	shell.free()
	UiSettings.persist = true


func test_focus_in_makes_the_shell_forget_it_too() -> void:
	var shell: UiAppShell = _shell()
	UiScale._safe_key = [Vector2i(10, 10), Vector2i(0, 0)]
	shell.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_true(UiScale._safe_key.is_empty())
	shell.free()
	UiSettings.persist = true


func test_other_notifications_leave_it_alone() -> void:
	var shell: UiAppShell = _shell()
	UiScale._safe_key = [Vector2i(10, 10), Vector2i(0, 0)]
	shell.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(UiScale._safe_key.is_empty(), "going away keeps what it had")
	UiScale._safe_key = []
	shell.free()
	UiSettings.persist = true
