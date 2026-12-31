# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The simulation says once that the park rating starts to count
## ("park.rating_live"). The park screen puts its text in the news, without a
## toast.

var shell: UiAppShell


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = DefLoader.new().load_all()
	shell._setup(false)
	shell._begin_new("clover_meadow_slice")


func after_each() -> void:
	if is_instance_valid(shell):
		shell.free()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func test_the_rating_line_goes_to_the_news() -> void:
	var screen: UiParkScreen = shell.park_screen
	var before: int = screen._news.size()
	var events: Array[Dictionary] = [{"kind": "park.rating_live", "data": {"text": "Guests now rate your park."}}]
	screen._take_events(events)
	assert_eq(screen._news.size(), before + 1)
	assert_eq(screen._news[0], "Guests now rate your park.")
