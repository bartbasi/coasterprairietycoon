# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The start screen list, a new park running at 1x, a loaded park paused, the
## tracker hidden for the sandbox, and screens that do not break on an empty park.


const TEST_SLOT: String = "zz_ui_test"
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


func test_scenario_names_cover_the_campaign_and_the_sandbox() -> void:
	var shell: UiAppShell = UiAppShell.new()
	shell.defs = defs
	var names: Dictionary = shell.scenario_names()
	assert_eq(names["clover_meadow_slice"], "Clover Meadow")
	assert_eq(names["sandbox_meadow"], "Wide Meadow")
	shell.free()


func test_new_park_runs_at_1x_with_the_gate_open() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	assert_eq(screen.runner.speed, 1)
	assert_true(screen.park.scenario.park_open)
	assert_false(screen.tools.is_paused)


func test_loaded_park_starts_paused() -> void:
	var first: UiParkScreen = _new_screen("clover_meadow_slice")
	var problem: String = SaveStore.save_park(first.park, TEST_SLOT)
	assert_eq(problem, "")
	var second: UiParkScreen = UiParkScreen.new()
	screens.append(second)
	assert_eq(second.start_loaded(defs, TEST_SLOT, null), "")
	assert_eq(second.runner.speed, 0)
	assert_true(second.tools.is_paused)


func test_missing_save_gives_a_reason_and_no_crash() -> void:
	var screen: UiParkScreen = UiParkScreen.new()
	screens.append(screen)
	var problem: String = screen.start_loaded(defs, "zz_no_such_save", null)
	assert_ne(problem, "")


func test_sandbox_hides_the_tracker_and_the_end_card() -> void:
	var sandbox: UiParkScreen = _new_screen("sandbox_meadow")
	sandbox.hud.rebuild(UiScale.Form.COMPACT, false)
	sandbox._refresh()
	assert_false(sandbox.hud.goal_button.visible, "no tracker without an objective")
	sandbox._slow_checks()
	assert_false(sandbox._end_shown)
	var clover: UiParkScreen = _new_screen("clover_meadow_slice")
	clover.hud.rebuild(UiScale.Form.COMPACT, false)
	clover._refresh()
	assert_true(clover.hud.goal_button.visible, "tracker with an objective")
	# The target comes from the scenario, so a changed goal does not break the test.
	assert_true(clover.hud.goal_button.label.contains(str(int(clover.park.scenario.def.objective["target"]))), clover.hud.goal_button.label)


func test_pause_and_speed_keep_the_tool_host_in_step() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	screen.set_speed(0)
	assert_true(screen.tools.is_paused)
	screen.set_speed(4)
	assert_false(screen.tools.is_paused)
	assert_eq(screen.runner.speed, 4)


func test_the_park_runs_a_frame_and_panels_open_on_an_empty_park() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	screen._process(0.1)
	var before: int = screen.park.clock.tick
	for i: int in 30:
		screen._process(0.1)
	assert_true(screen.park.clock.tick > before, "time moves at 1x")
	# Opening a panel for something that does not exist must not break.
	screen.open_panel("ride", 999)
	screen.open_panel("guest", 999)
	screen.open_panel("stall", 999)
	screen.open_panel("staff", 999)
	screen._refresh()


func test_a_ride_panel_and_a_manage_screen_build_and_refresh() -> void:
	var screen: UiParkScreen = _new_screen("clover_meadow_slice")
	var outcome: CommandResult = screen.park.execute(RideArea.ride_place("carousel", 19, 27, 0))
	assert_true(outcome.ok, "carousel placed")
	var ride_id: int = screen.park.rides.ids[0]
	var panel: UiRidePanel = UiRidePanel.new(ride_id, screen.park, screen.tools)
	screens.append(panel)
	panel.refresh()
	for tab: int in panel.pages.size():
		panel.select_tab(tab)
	var manage: UiManageScreen = UiManageScreen.new(screen.park, "finance")
	screens.append(manage)
	for key: String in ["finance", "guests", "staff", "rides", "goal"]:
		manage.show_tab(key)
	var stall_panel: UiStallPanel = UiStallPanel.new(1, screen.park, screen.tools)
	screens.append(stall_panel)


func test_needs_words_follow_the_design_thresholds() -> void:
	assert_eq(UiText.need_word("hunger", 400000), "Fine")
	assert_eq(UiText.need_word("hunger", 500000), "Wants")
	assert_eq(UiText.need_word("hunger", 700000), "Urgent")
	assert_eq(UiText.need_word("restroom", 599999), "Fine")
	assert_eq(UiText.need_word("restroom", 750000), "Urgent")
	assert_eq(UiText.need_word("energy", 800000), "Fine")
	assert_eq(UiText.need_word("energy", 300000), "Wants")
	assert_eq(UiText.need_word("energy", 150000), "Urgent")
