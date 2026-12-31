# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## One Android Back press does one step (the engine sends the notification to
## the shell and every node under it, parent first; propagate_notification does
## the same walk), and the autosave after 20 build actions.

var shell: UiAppShell
var defs: DefLibrary


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	defs = DefLoader.new().load_all()
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = defs
	shell._setup(false)
	shell._begin_new("clover_meadow_slice")


func after_each() -> void:
	if is_instance_valid(shell):
		shell.free()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


## One Back press the way the engine sends it: to the shell and all its children.
func _back() -> void:
	shell.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _open_layers(screen: UiParkScreen) -> int:
	var count: int = 0
	for layer: Control in screen.layers:
		if is_instance_valid(layer) and not layer.is_queued_for_deletion():
			count += 1
	return count


func test_back_with_nothing_open_opens_the_pause_menu_once() -> void:
	var screen: UiParkScreen = shell.park_screen
	assert_eq(_open_layers(screen), 0)
	_back()
	assert_eq(_open_layers(screen), 1, "the pause menu is open")
	assert_eq(screen.runner.speed, 0, "the park is paused")
	_back()
	assert_eq(_open_layers(screen), 0, "a second Back closes it")
	assert_eq(screen.runner.speed, 1, "and the park runs again")


func test_back_with_a_tool_open_closes_only_the_tool() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen.tools.start_path(false, "tarmac")
	assert_ne(screen.tools.tool_name(), "")
	_back()
	assert_eq(screen.tools.tool_name(), "", "the tool is closed")
	assert_eq(_open_layers(screen), 0, "and no pause menu opened")


func test_back_with_a_panel_open_closes_only_the_panel() -> void:
	var screen: UiParkScreen = shell.park_screen
	assert_true(screen.park.execute(RideArea.ride_place("carousel", 19, 27, 0)).ok)
	screen.open_panel("ride", screen.park.rides.ids[0])
	assert_eq(screen.panels.size(), 1)
	_back()
	assert_eq(screen.panels.size(), 0, "the panel is closed")
	assert_eq(_open_layers(screen), 0, "and no pause menu opened")


func test_back_with_the_pause_menu_open_closes_it() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen.open_pause_menu()
	assert_eq(_open_layers(screen), 1)
	_back()
	assert_eq(_open_layers(screen), 0)
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK, "still in the park")


func test_back_in_info_opened_from_the_park_returns_to_the_park() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen.open_pause_menu()
	screen.info_requested.emit()
	assert_eq(shell.screen_id, UiAppShell.Screen.INFO)
	_back()
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK, "back in the park")
	assert_true(screen.visible)
	assert_eq(screen.runner.speed, 0, "the pause menu is still open, so the park stays paused")


func test_back_with_a_dialog_open_closes_only_the_dialog() -> void:
	var screen: UiParkScreen = shell.park_screen
	shell.open_settings()
	assert_not_null(shell.modal)
	_back()
	assert_null(shell.modal, "the dialog is closed")
	assert_eq(_open_layers(screen), 0, "and no pause menu opened")
	assert_eq(shell.screen_id, UiAppShell.Screen.PARK)


func test_a_modal_closes_once() -> void:
	var card: UiModal = UiModal.new(300.0)
	var count: Array[int] = [0]
	card.closed.connect(func() -> void: count[0] += 1)
	shell.add_child(card)
	card.close()
	card.close()
	assert_eq(count[0], 1)


func test_toggle_pause_resumes_at_the_speed_that_was_running() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen.set_speed(4)
	screen.toggle_pause()
	assert_eq(screen.runner.speed, 0)
	screen.toggle_pause()
	assert_eq(screen.runner.speed, 4)


func test_autosave_waits_for_20_build_actions_and_a_quiet_moment() -> void:
	var screen: UiParkScreen = shell.park_screen
	for i: int in 19:
		screen._count_build()
	assert_false(screen.autosave_due(screen._last_build_ms + 5000), "19 is not enough")
	screen._count_build()
	assert_false(screen.autosave_due(screen._last_build_ms + 100), "not while still building")
	assert_true(screen.autosave_due(screen._last_build_ms + 5000), "20 and quiet")
	screen._mark_saved()
	assert_false(screen.autosave_due(screen._last_build_ms + 5000), "the count starts again after a save")


func test_the_second_notification_of_one_pause_is_skipped() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen._mark_saved()
	var at: int = screen._saved_ms
	assert_true(screen.save_is_redundant(at + 50), "same pause, nothing ran")
	assert_false(screen.save_is_redundant(at + 1500), "a second later it saves again")


func test_a_hire_made_while_paused_is_saved_on_focus_loss() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen.set_speed(0)
	screen._mark_saved()
	var at: int = screen._saved_ms
	assert_true(screen.park.execute(StaffArea.staff_hire("handyman")).ok)
	assert_false(screen.save_is_redundant(at + 50), "a command ran since the save")


func test_a_price_change_made_while_paused_is_saved_on_app_pause() -> void:
	var screen: UiParkScreen = shell.park_screen
	assert_true(screen.park.execute(RideArea.ride_place("carousel", 19, 27, 0)).ok)
	screen.set_speed(0)
	screen._mark_saved()
	var at: int = screen._saved_ms
	var ride_id: int = screen.park.rides.ids[0]
	assert_true(screen.park.execute(RideArea.ride_set(ride_id, "price", 100)).ok)
	assert_false(screen.save_is_redundant(at + 50))


func test_time_passing_or_a_build_or_a_full_log_is_saved() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen._mark_saved()
	var at: int = screen._saved_ms
	screen.park.clock.tick += 1
	assert_false(screen.save_is_redundant(at + 50), "the game ran")
	screen._mark_saved()
	at = screen._saved_ms
	screen._count_build()
	assert_false(screen.save_is_redundant(at + 50), "a build")
	screen._mark_saved()
	at = screen._saved_ms
	screen.park.log_full = true
	assert_false(screen.save_is_redundant(at + 50), "cannot tell: save")
	screen.park.log_full = false


func test_a_park_never_saved_is_not_redundant() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen._saved_ms = -1000000
	assert_false(screen.save_is_redundant(Time.get_ticks_msec()))


## The cards over the builder (result, demolish question, stats) count as
## something open: the first Back closes only the card, the second the builder.
func _builder_with_card(which: String) -> Control:
	var screen: UiParkScreen = shell.park_screen
	screen.tools.start_track("looping_coaster")
	var panel: UiTrackPanel = screen.track_panel
	assert_true(panel.visible, "the builder is open")
	match which:
		"stats":
			panel._show_stats()
		"demolish":
			var card: UiConfirm = UiConfirm.new("Demolish the last piece?", "Sure?", "Demolish", "Cancel", true)
			panel.add_child(card)
		"result":
			var ride: Ride = Ride.new()
			ride.id = 99
			ride.def = defs.rides["looping_coaster"]
			ride.track = TrackRide.new()
			ride.track.test_state = TrackRide.TestState.PASSED
			ride.track.measurements = RideMeasurements.new()
			ride.excitement = 600
			ride.intensity = 500
			ride.nausea = 200
			panel.show_result(ride)
	assert_eq(panel.open_cards().size(), 1, which)
	assert_true(panel.has_tray(), "a card counts as a tray")
	return panel


func test_back_with_a_builder_card_open_closes_only_the_card() -> void:
	var screen: UiParkScreen = shell.park_screen
	for which: String in ["stats", "demolish", "result"]:
		var panel: Control = _builder_with_card(which)
		_back()
		assert_ne(screen.tools.tool_name(), "", "%s: the builder stays after the first Back" % which)
		assert_eq((panel as UiTrackPanel).open_cards().size(), 0, "%s: the card is closed" % which)
		_back()
		assert_eq(screen.tools.tool_name(), "", "%s: the second Back closes the builder" % which)


func test_a_card_never_comes_back_with_the_next_builder() -> void:
	var screen: UiParkScreen = shell.park_screen
	var panel: UiTrackPanel = _builder_with_card("stats") as UiTrackPanel
	screen.tools.close_tool()
	assert_eq(panel.open_cards().size(), 0, "freed when the builder closed")
	screen.tools.start_track("looping_coaster")
	assert_eq(screen.track_panel.open_cards().size(), 0, "none in the next builder")


func test_a_stale_demolish_question_cannot_touch_another_ride() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen.tools.start_track("looping_coaster")
	var first: TrackTool = screen.tools.track
	var panel: UiTrackPanel = screen.track_panel
	var stale: UiConfirm = panel._demolish_card("This piece cost money.")
	panel.add_child(stale)
	screen.tools.close_tool()
	assert_eq(panel.open_cards().size(), 0, "the question went with its builder")
	screen.tools.start_track("looping_coaster")
	var second: TrackTool = screen.tools.track
	assert_ne(first, second)
	var pieces: int = screen.park.rides.ids.size()
	# Even a question that is still alive does nothing to the other builder.
	stale.accepted.emit()
	assert_eq(screen.park.rides.ids.size(), pieces, "nothing changed")
	assert_false(second.demolish_confirmed)
