# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A run that quits at once prints no script errors (the engine must not shut
## down while the background load of the shell still runs). Starts a second Godot,
## so it takes a while on a busy PC.

func test_the_project_quits_at_once_without_script_errors() -> void:
	var output: Array = []
	var args: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--quit"]
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var text: String = "\n".join(PackedStringArray(output))
	assert_eq(code, 0, "exit code of a quit at once")
	assert_false(text.contains("SCRIPT ERROR"), "no script errors on an early quit: " + text.left(400))
	assert_false(text.contains("Parse Error"), "no parse errors on an early quit")
	assert_true(text.contains("coaster: front door"), "the front door came up")
