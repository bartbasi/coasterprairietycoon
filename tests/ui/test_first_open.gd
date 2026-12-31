# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The first time a ride opens is a happy moment: a message with a star and a
## burst of stars. The second time it is only a line of news.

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


func _opened(id: int) -> Array[Dictionary]:
	return [{"kind": "ride.opened", "data": {"ride": id}}] as Array[Dictionary]


func test_the_first_opening_celebrates_once() -> void:
	var screen: UiParkScreen = shell.park_screen
	if screen.hud.toast_label == null:
		screen.hud.rebuild(UiScale.Form.COMPACT, false)
	var made: CommandResult = screen.park.execute(RideArea.ride_place("carousel", 19, 27, 0))
	assert_true(made.ok)
	var id: int = int(made.data.get("id", 0))
	var ride: Ride = screen.park.rides.ride(id)
	screen._take_events(_opened(id))
	assert_eq(screen.hud.toast_label.text, "%s is open! Guests can ride it now." % ride.name)
	assert_eq(screen.hud.toast_icon.icon, &"star")
	assert_not_null(screen.hud.find_child("Celebration", true, false), "stars at the message")
	screen.hud.toast_label.text = ""
	screen.hud.find_child("Celebration", true, false).free()
	screen._take_events(_opened(id))
	assert_eq(screen.hud.toast_label.text, "", "no second celebration")
	assert_null(screen.hud.find_child("Celebration", true, false))
	var said: bool = false
	for wording: String in UiNewsWords.OPENED:
		said = said or screen._news[0] == wording.replace("{ride}", ride.name)
	assert_true(said, str(screen._news[0]))


func test_two_happy_moments_do_not_run_over_each_other() -> void:
	# A hud outside the tree runs no timers, so it never counts a moment as
	# running by itself: this test says one is on show.
	var hud: UiHud = UiHud.new()
	hud.rebuild(UiScale.Form.COMPACT, false)
	hud.celebrate("First one.")
	assert_eq(hud.toast_label.text, "First one.")
	assert_false(hud._celebrating, "no timer outside the tree, so nothing counts as running")
	hud._celebrating = true
	hud.celebrate("Second one.")
	hud.celebrate("Second one.")
	hud.celebrate("Third one.")
	hud.celebrate("Fourth one.")
	assert_eq(hud.toast_label.text, "First one.", "the first stays on show")
	assert_eq(hud._celebrate_waiting.size(), 2, "two wait, the same line once")
	hud._celebration_over()
	assert_eq(hud.toast_label.text, "Second one.")
	hud._celebration_over()
	assert_eq(hud.toast_label.text, "Third one.")
	hud._celebration_over()
	assert_false(hud._celebrating, "nothing left to say")
	hud.free()


func test_a_coaster_celebrates_its_first_test_pass_once() -> void:
	var screen: UiParkScreen = shell.park_screen
	if screen.hud.toast_label == null:
		screen.hud.rebuild(UiScale.Form.COMPACT, false)
	var made: CommandResult = screen.park.execute(RideArea.ride_place("carousel", 19, 27, 0))
	var id: int = int(made.data.get("id", 0))
	var ride: Ride = screen.park.rides.ride(id)
	var passed: Array[Dictionary] = [{"kind": "ride.test_passed", "data": {"ride": id}}] as Array[Dictionary]
	screen._take_events(passed)
	assert_eq(screen.hud.toast_label.text, "%s passed its test. It is ready to open." % ride.name)
	screen.hud.toast_label.text = ""
	screen.hud._celebration_over()
	screen._take_events(passed)
	assert_eq(screen.hud.toast_label.text, "", "the second pass is only news")
