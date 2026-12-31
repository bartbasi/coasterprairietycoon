# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Continue runs at the speed from before the pause menu. Opening the menu is
## not the player's own pause. A pause with the pause button stays paused. The
## speed is in the save's meta entry, never in the park, so the hash stays.

var shell: UiAppShell
var screen: UiParkScreen


func before_each() -> void:
	UiParkScreen.saving_enabled = true
	UiSettings.persist = false
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = DefLoader.new().load_all()
	shell._setup(false)
	shell._begin_new("clover_meadow_slice")
	screen = shell.park_screen
	for link: Dictionary in screen.leave_requested.get_connections():
		screen.leave_requested.disconnect(link["callable"] as Callable)


func after_each() -> void:
	if screen != null and is_instance_valid(screen) and screen.park != null:
		var key: String = screen.save_key()
		SaveStore.delete_park(key)
		for i: int in SaveStore.AUTOSAVE_SLOTS:
			SaveStore.delete_park("%s_auto%d" % [key, i + 1])
	if is_instance_valid(shell):
		shell.free()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


func test_a_save_from_the_menu_remembers_the_speed_from_before_it() -> void:
	screen.set_speed(2)
	assert_eq(screen.saved_speed(), 2, "running: its own speed")
	screen.open_pause_menu()
	assert_eq(screen.runner.speed, 0, "the menu stops the park")
	assert_eq(screen.saved_speed(), 2, "but the save remembers speed 2")
	screen._pause_menu.close()
	assert_eq(screen.runner.speed, 2, "closing the menu goes on at that speed")
	assert_eq(screen.saved_speed(), 2)


func test_a_pause_with_the_pause_button_stays_paused_in_the_save() -> void:
	screen.set_speed(4)
	screen.toggle_pause()
	assert_eq(screen.saved_speed(), 0)
	screen.open_pause_menu()
	assert_eq(screen.saved_speed(), 0, "the menu on top of the player's own pause changes nothing")
	screen._pause_menu.close()
	assert_eq(screen.runner.speed, 0, "still paused")


func test_the_pause_while_the_menu_is_open_leaves_the_hash_alone() -> void:
	screen.set_speed(2)
	for i: int in 30:
		screen.park.tick()
	var before: String = SaveStore.state_hash(screen.park)
	screen.open_pause_menu()
	assert_true(screen.save_now())
	assert_eq(SaveStore.state_hash(screen.park), before, "the speed is not part of the park")
	screen._pause_menu.close()


func test_continue_applies_the_speed_of_the_entry_and_defaults_to_one() -> void:
	screen.set_speed(2)
	assert_true(screen.save_now())
	var slot: String = screen.save_key()
	for pair: Array in [[2, 2], [0, 0], [4, 4], [9, 4]]:
		shell.continue_from([{"slot": slot, "speed": pair[0], "seq": 1}] as Array[Dictionary])
		assert_eq(shell.park_screen.runner.speed, pair[1], "entry speed %d" % pair[0])
	shell.continue_from([{"slot": slot, "seq": 1}] as Array[Dictionary])
	assert_eq(shell.park_screen.runner.speed, 1, "an older save has no speed")
	screen = shell.park_screen
