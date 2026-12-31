# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The start of the app: a tap on Play before the shell has loaded is kept, and
## the background loads can be waited for (tests/app/test_quit_at_once.gd runs a
## real quit).

const MAIN_SCRIPT: GDScript = preload("res://src/app/main.gd")


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false


func after_each() -> void:
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


## The hand-over itself needs a running tree (a node added during a test run gets no
## _ready), so it is proved on the exported exe and in the windowed bench
## (docs/bench/2026-12-24-first-use). Here: the press is kept and the note shows.
func test_a_tap_on_play_before_the_shell_is_ready_is_kept() -> void:
	var main: Node = Node.new()
	main.set_script(MAIN_SCRIPT)
	var note: Label = Label.new()
	note.visible = false
	main.set("_note", note)
	main.call(&"_wait_for_shell", "START")
	assert_eq(str(main.get("_pending")), "START", "the press is kept")
	assert_true(note.visible, "the note says to wait")
	assert_null(main.get("_shell"), "the shell has not taken over yet")
	note.free()
	main.free()


func test_finish_after_a_request_leaves_nothing_loading() -> void:
	Lazy.request(&"shell")
	Lazy.request(&"show_icons")
	Lazy.finish()
	# Nothing is left running: both scripts are in hand at once, and none failed.
	assert_false(Lazy.has_failed(&"shell"), "the shell load did not fail")
	assert_false(Lazy.has_failed(&"show_icons"), "the icons load did not fail")
	assert_not_null(Lazy.script(&"shell"), "the shell script is there")
	assert_not_null(Lazy.script(&"show_icons"), "the icons script is there")
