# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The start screen list, a new park running at 1x, a loaded park paused, the
## tracker hidden for the sandbox, and screens that do not break on an empty park.


const TEST_SLOT: String = "zz_ui_test_c"
var defs: DefLibrary
var screens: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	defs = DefLoader.new().load_all()


func after_each() -> void:
	for node: Node in screens:
		if is_instance_valid(node):
			node.free()
	screens.clear()
	SaveStore.delete_park(TEST_SLOT)
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


func _new_screen(scenario_id: String) -> UiParkScreen:
	var screen: UiParkScreen = UiParkScreen.new()
	screens.append(screen)
	var problem: String = screen.start_new(defs, defs.scenario(scenario_id), null)
	assert_eq(problem, "", "starts")
	return screen


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var item: Node = stack.pop_back()
		if item is UiButton:
			out.append(item)
		stack.append_array(item.get_children())
	return out


class FullDisk extends UiParkScreen:
	func save_now() -> bool:
		save_problem = "The device is full."
		return false


func test_winning_a_park_starts_the_party() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	assert_true(screen.view.celebration._t < 0.0, "no party before the win")
	screen._take_events([{"kind": "scenario.won", "data": {}}] as Array[Dictionary])
	assert_true(screen.view.celebration._t >= 0.0, "the party runs")
	assert_true(screen._news[0].contains("You won"))


func test_panel_header_shows_cash_only_when_given() -> void:
	var panel: UiInfoPanel = UiInfoPanel.new("stall", 0, null, null, &"stall")
	screens.append(panel)
	assert_false(panel.cash_label.visible)
	panel.set_cash("$13,847")
	assert_true(panel.cash_label.visible)
	assert_eq(panel.cash_label.text, "Park cash $13,847")
	panel.set_cash("")
	assert_false(panel.cash_label.visible)


func test_curve_size_is_printed_on_the_active_curve_button() -> void:
	var panel: UiTrackPanel = UiTrackPanel.new()
	screens.append(panel)
	var button: UiButton = UiButton.new()
	screens.append(button)
	button.active = true
	panel._show_curve_size(button, 1, {"size": "medium"})
	assert_eq(button.label, "Medium")
	assert_true(button.tooltip_text.contains("Right"))
	var other: UiButton = UiButton.new()
	screens.append(other)
	other.label = "Left"
	panel._show_curve_size(other, -1, {"size": "medium"})
	assert_eq(other.label, "Left", "an inactive curve button keeps its word")


func test_a_broken_ride_names_the_fault_and_hires_a_mechanic() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	assert_true(screen.park.execute(RideArea.ride_place("carousel", 19, 27, 0)).ok)
	var ride_id: int = screen.park.rides.ids[0]
	var ride: Ride = screen.park.rides.ride(ride_id)
	ride.state = Ride.State.BROKEN
	ride.breakdown = "B4"
	var panel: UiRidePanel = UiRidePanel.new(ride_id, screen.park, screen.tools)
	screens.append(panel)
	var asked: Array[String] = []
	panel.request.connect(func(what: String, _id: int) -> void: asked.append(what))
	panel.refresh()
	assert_eq(panel._note.text, "The lift chain slipped.", "no code on screen")
	assert_false(panel._note.text.contains("B4"))
	assert_true(panel._hire.visible, "no mechanic: a button that hires one")
	assert_true(panel._hire.label.begins_with("Hire a mechanic, "))
	assert_false(panel._problem.visible, "a broken ride says so once, not twice")
	assert_true(panel._open.reason.contains("broken"), "the Open reason stays on its tap")
	panel._hire.pressed.emit()
	assert_eq(screen.park.staff.count_of("mechanic"), 1)
	assert_true(asked.is_empty())


func test_the_demolish_card_tells_the_truth() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	assert_true(screen.park.execute(RideArea.ride_place("carousel", 19, 27, 0)).ok)
	var ride_id: int = screen.park.rides.ids[0]
	var ride: Ride = screen.park.rides.ride(ride_id)
	var panel: UiRidePanel = UiRidePanel.new(ride_id, screen.park, screen.tools)
	screens.append(panel)
	ride.state = Ride.State.OPEN
	ride.queue = PackedInt32Array([1])
	# Never opened, so the whole cost comes back (ECONOMY 3).
	var all_back: String = ToolText.money(ride.paid)
	assert_eq(panel.demolish_card_text(), "%s closes now and goes when its riders have left. You get %s back." % [ride.name, all_back])
	ride.queue = PackedInt32Array()
	ride.state = Ride.State.CLOSED
	assert_eq(panel.demolish_card_text(), "%s will be demolished. You get %s back." % [ride.name, all_back])
	ride.opened_tick = 0
	assert_true(panel.demolish_card_text().ends_with("You get %s back." % ToolText.money(ride.paid / 2)), "opened once: half back")


func test_a_ride_waiting_to_be_demolished_can_be_kept() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	assert_true(screen.park.execute(RideArea.ride_place("carousel", 19, 27, 0)).ok)
	var ride: Ride = screen.park.rides.ride(screen.park.rides.ids[0])
	var panel: UiRidePanel = UiRidePanel.new(ride.id, screen.park, screen.tools)
	screens.append(panel)
	assert_false(panel._spare.visible)
	ride.state = Ride.State.CLOSED
	ride.demolish_pending = true
	panel.refresh()
	assert_true(panel._spare.visible, "a way back")
	assert_false(panel._demolish.visible)
	assert_false(panel._open.visible)
	assert_true(panel._note.visible)
	panel._spare.pressed.emit()
	assert_false(ride.demolish_pending)
	assert_false(panel._spare.visible)
	assert_true(panel._demolish.visible)


func test_the_end_card_shows_once_and_a_loss_says_what_happens() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	screen.park.scenario.outcome = ScenarioState.Outcome.LOST
	screen.park.scenario.lost_reason = "cash"
	screen._slow_checks()
	assert_true(screen._end_shown, "the card was shown")
	assert_eq(screen.layers.size(), 1)
	var card: UiModal = screen.layers[0] as UiModal
	var words: PackedStringArray = PackedStringArray()
	var stack: Array[Node] = [card]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Label:
			words.append((node as Label).text)
		stack.append_array(node.get_children())
	var joined: String = " ".join(words)
	assert_true(joined.contains("The goal was missed"), joined)
	assert_true(joined.contains("keep playing"), "the park stays open: " + joined)
	assert_false(joined.contains("is closed"), joined)
	screen._slow_checks()
	assert_eq(screen.layers.size(), 1, "not shown a second time")
	# A park saved after its end loads without the card.
	var saved: Park = screen.park
	var second: UiParkScreen = UiParkScreen.new()
	screens.append(second)
	second._begin(saved, null, 0)
	assert_true(second._end_shown, "a loaded finished park does not show it again")
	# Won and lost both reach the news list.
	screen._take_events([{"kind": "scenario.won", "data": {"text": "250 guests."}}, {"kind": "scenario.lost", "data": {"text": "Out of time."}}])
	assert_true(screen._news[1].begins_with("You won"))
	assert_true(screen._news[0].begins_with("The goal was missed"))


func test_the_park_view_starts_at_the_saved_graphics_level() -> void:
	UiSettings.graphics = UiSettings.GRAPHICS_LOW
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	assert_eq(screen.view.quality.level, UiSettings.GRAPHICS_LOW)
	UiSettings.graphics = UiSettings.GRAPHICS_AUTO
