# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The campaign screen: the 20 parks in four groups, what opens a group, the
## cards and the details sheet, the pictures of the land, recording a win, and
## the cards at the end of a park.


static var PROGRESS_PATH: String = SaveStore.settings_path().get_base_dir().path_join("campaign_ui_test_flow.json")
const FIRST: String = "clover_meadow_slice"
const SECOND: String = "s02_brookside_commons"
const THIRD: String = "s03_pinecone_hollow"
const FOURTH: String = "s04_harbor_lights_pier"
const SIXTH: String = "s06_saltmarsh_flats"
var defs: DefLibrary
var progress: CampaignProgress
var nodes: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	CampaignProgress.path_override = PROGRESS_PATH
	CampaignProgress.open_all = false
	_clean()
	defs = DefLoader.new().load_all()
	progress = CampaignProgress.new()
	UiMapArt.cache.clear()
	UiMapPicture._line.clear()
	UiMapPicture._job = null


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	_clean()
	CampaignProgress.path_override = ""
	CampaignProgress.open_all = false
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()
	UiScale.text_scale = 1.0
	UiMapArt.cache.clear()
	UiMapPicture._line.clear()
	UiMapPicture._job = null


func _clean() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PROGRESS_PATH + suffix):
			DirAccess.remove_absolute(PROGRESS_PATH + suffix)


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _book() -> UiCampaignBook:
	return UiCampaignBook.new(defs, progress)


func _win(id: String, value: int = 100000) -> void:
	progress.record_win(id, 1, 5, 6, value, 3)


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var item: Node = stack.pop_back()
		if item is UiButton:
			out.append(item)
		stack.append_array(item.get_children())
	return out


func _button(node: Node, label: String) -> UiButton:
	for button: UiButton in _buttons(node):
		if button.label == label:
			return button
	return null


func _labels(node: Node) -> String:
	var words: PackedStringArray = PackedStringArray()
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var item: Node = stack.pop_back()
		if item is Label:
			words.append((item as Label).text)
		stack.append_array(item.get_children())
	return " | ".join(words)


func _screen(id: String) -> UiParkScreen:
	var screen: UiParkScreen = UiParkScreen.new()
	_keep(screen)
	assert_eq(screen.start_new(defs, defs.scenario(id), null), "")
	return screen


# The shell -----------------------------------------------------------------------
func _shell() -> UiAppShell:
	var shell: UiAppShell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = defs
	shell._setup(false)
	_keep(shell)
	return shell


# The park screen -----------------------------------------------------------------
func _won(screen: UiParkScreen, milestones: int = 3) -> void:
	var state: ScenarioState = screen.park.scenario
	state.outcome = ScenarioState.Outcome.WON
	state.end_tick = 3 * SimClock.TICKS_PER_MONTH + 7
	state.won_value = 123400
	for i: int in mini(milestones, state.milestones_done.size()):
		state.milestones_done[i] = true


func _record_now(screen: UiParkScreen) -> void:
	UiParkScreen.saving_enabled = true
	screen._slow_checks()
	UiParkScreen.saving_enabled = false


func test_play_leads_to_the_mode_screen_and_back_goes_up_one_step() -> void:
	var shell: UiAppShell = _shell()
	shell.show_screen(UiAppShell.Screen.START)
	assert_true(shell.current is UiStartScreen)
	shell.show_screen(UiAppShell.Screen.CAMPAIGN)
	assert_true(shell.current is UiCampaignPage)
	shell.handle_back()
	assert_eq(shell.screen_id, UiAppShell.Screen.START, "Back from the campaign lands on the mode screen")


func test_a_card_opens_its_sheet_and_the_sandbox_card_opens_its_setup_page() -> void:
	var shell: UiAppShell = _shell()
	shell.show_screen(UiAppShell.Screen.CAMPAIGN)
	(shell.current as UiCampaignPage).cards[THIRD].button.pressed.emit()
	assert_true(shell.modal is UiScenarioSheet)
	assert_eq(shell.sheet_id, THIRD)
	shell.handle_back()
	assert_null(shell.modal, "Back closes the sheet first")
	assert_eq(shell.sheet_id, "")
	shell.show_screen(UiAppShell.Screen.START)
	(shell.current as UiStartScreen).sandbox_button.pressed.emit()
	assert_eq(shell.screen_id, UiAppShell.Screen.SANDBOX)
	assert_true(shell.current is UiSandboxPage, "the sandbox card opens the setup page")
	shell.handle_back()
	assert_eq(shell.screen_id, UiAppShell.Screen.START, "Back leaves the setup page for the mode screen")
	# The fixed meadow park can still be started from the page.
	(shell.current as UiStartScreen).sandbox_button.pressed.emit()
	(shell.current as UiSandboxPage).meadow_button.pressed.emit()
	assert_not_null(shell.park_screen, "the ready-made meadow starts from the setup page")
	assert_eq(shell.park_screen.park.scenario.def.id, "sandbox_meadow")


func test_a_locked_park_will_not_start_and_an_open_one_will() -> void:
	var shell: UiAppShell = _shell()
	shell.new_park(SIXTH)
	assert_null(shell.park_screen, "a locked park does not open")
	assert_ne(shell.screen_id, UiAppShell.Screen.PARK)
	shell.new_park("sandbox_meadow")
	assert_not_null(shell.park_screen, "the sandbox is never locked")


func test_starting_a_park_over_a_saved_one_asks_first() -> void:
	var shell: UiAppShell = _shell()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenario(FIRST))
	assert_eq(SaveStore.save_park(park, FIRST), "")
	shell.new_park(FIRST)
	assert_true(shell.modal is UiConfirm, "the player is asked, nothing is deleted yet")
	assert_true(SaveStore.has_park(FIRST))
	assert_null(shell.park_screen)
	(shell.modal as UiConfirm).cancel_button.pressed.emit()
	assert_true(SaveStore.has_park(FIRST), "Cancel keeps the park")
	shell.new_park(FIRST)
	(shell.modal as UiConfirm).accept_button.pressed.emit()
	assert_not_null(shell.park_screen, "Start over began a new park")
	SaveStore.delete_park(FIRST)


func test_each_scenario_keeps_its_own_saved_park() -> void:
	# One saved park per scenario (and its rotating autosaves): starting one
	# park never touches another's.
	var shell: UiAppShell = _shell()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenario(FIRST))
	assert_eq(SaveStore.save_park(park, FIRST), "")
	shell.new_park("sandbox_meadow")
	assert_not_null(shell.park_screen)
	assert_true(SaveStore.has_park(FIRST), "Clover Meadow is still saved")
	SaveStore.delete_park(FIRST)
	SaveStore.delete_park("sandbox_meadow")


func test_the_end_card_buttons_lead_on() -> void:
	var shell: UiAppShell = _shell()
	shell.new_park("sandbox_meadow")
	shell._to_campaign(SECOND)
	assert_eq(shell.screen_id, UiAppShell.Screen.CAMPAIGN)
	assert_true(shell.modal is UiScenarioSheet)
	assert_eq(shell.sheet_id, SECOND)
	assert_null(shell.park_screen, "the park screen is gone")
	shell._to_campaign("")
	assert_eq(shell.screen_id, UiAppShell.Screen.CAMPAIGN)
	assert_null(shell.modal)


func test_a_win_is_recorded_with_its_date_and_value() -> void:
	var screen: UiParkScreen = _screen(FIRST)
	_won(screen)
	_record_now(screen)
	var saved: CampaignProgress = CampaignProgress.load_file()
	assert_true(saved.is_won(FIRST))
	var item: Dictionary = saved.entry(FIRST)
	assert_eq(int(item["month"]), 5, "March plus 3 months is June")
	assert_eq(int(item["year"]), 1)
	assert_eq(int(item["months"]), 3)
	assert_eq(int(item["value"]), 123400)
	assert_eq(int(item["milestones"]), 3)


func test_a_park_loaded_after_its_win_is_recorded_too() -> void:
	var first: UiParkScreen = _screen(FIRST)
	_won(first)
	assert_false(CampaignProgress.load_file().is_won(FIRST), "nothing recorded yet")
	var loaded: UiParkScreen = UiParkScreen.new()
	_keep(loaded)
	UiParkScreen.saving_enabled = true
	loaded._begin(first.park, null, 0)
	UiParkScreen.saving_enabled = false
	assert_true(CampaignProgress.load_file().is_won(FIRST), "the load recorded it")
	assert_true(loaded._end_shown, "and no end card is shown again")


func test_losing_or_starting_again_never_removes_a_win() -> void:
	_win(FIRST, 500000)
	progress.save_file()
	var screen: UiParkScreen = _screen(FIRST)
	screen.park.scenario.outcome = ScenarioState.Outcome.LOST
	screen.park.scenario.lost_reason = "deadline"
	_record_now(screen)
	var kept: CampaignProgress = CampaignProgress.load_file()
	assert_true(kept.is_won(FIRST), "the loss did not remove the win")
	assert_eq(int(kept.entry(FIRST)["value"]), 500000)
	# A worse win later does not replace the better one.
	var worse: UiParkScreen = _screen(FIRST)
	_won(worse)
	_record_now(worse)
	assert_eq(int(CampaignProgress.load_file().entry(FIRST)["value"]), 500000)


func test_milestones_are_recorded_as_they_are_done() -> void:
	var screen: UiParkScreen = _screen(FIRST)
	screen.park.scenario.milestones_done[0] = true
	screen.park.scenario.milestones_done[1] = true
	_record_now(screen)
	var saved: CampaignProgress = CampaignProgress.load_file()
	assert_false(saved.is_won(FIRST))
	assert_eq(int(saved.entry(FIRST)["milestones"]), 2)


func test_the_sandbox_records_nothing() -> void:
	var screen: UiParkScreen = _screen("sandbox_meadow")
	screen.park.scenario.outcome = ScenarioState.Outcome.WON
	_record_now(screen)
	assert_eq(CampaignProgress.load_file().entries.size(), 0)


func test_nothing_is_written_while_saving_is_off() -> void:
	var screen: UiParkScreen = _screen(FIRST)
	_won(screen)
	screen._slow_checks()
	assert_false(FileAccess.file_exists(PROGRESS_PATH), "a tool run never writes the record")


func test_the_win_card_leads_to_the_next_park() -> void:
	var screen: UiParkScreen = _screen(FIRST)
	_won(screen)
	_record_now(screen)
	var card: UiModal = screen.layers[0] as UiModal
	var words: String = _labels(card)
	assert_true(words.contains("Goal reached"), words)
	assert_true(words.contains("Next: Brookside Commons."), words)
	assert_not_null(_button(card, "Next park: Brookside Commons"))
	assert_not_null(_button(card, "Keep playing"))
	assert_not_null(_button(card, "Try again"))
	assert_not_null(_button(card, "Back to the campaign"))
	var asked: Array[String] = []
	screen.campaign_requested.connect(func(next_id: String) -> void: asked.append(next_id))
	_button(card, "Next park: Brookside Commons").pressed.emit()
	assert_eq(asked, [SECOND] as Array[String], "the next park's sheet is asked for")


func test_the_win_card_names_a_group_that_just_opened() -> void:
	_win(SECOND)
	_win(THIRD)
	progress.save_file()
	var screen: UiParkScreen = _screen(FIRST)
	_won(screen)
	_record_now(screen)
	assert_eq(screen._opened_group, "Growing Pains")
	assert_true(_labels(screen.layers[0]).contains("Growing Pains is open now."))


func test_try_again_and_back_ask_the_shell() -> void:
	var screen: UiParkScreen = _screen(FIRST)
	screen.park.scenario.outcome = ScenarioState.Outcome.LOST
	screen.park.scenario.lost_reason = "deadline"
	screen._slow_checks()
	var card: UiModal = screen.layers[0] as UiModal
	assert_null(_button(card, "Next park: Brookside Commons"), "no next park after a loss")
	assert_not_null(_button(card, "Keep playing"))
	var retried: Array[String] = []
	var left: Array[String] = []
	screen.retry_requested.connect(func(id: String) -> void: retried.append(id))
	screen.campaign_requested.connect(func(next_id: String) -> void: left.append(next_id))
	_button(card, "Try again").pressed.emit()
	assert_eq(retried, [FIRST] as Array[String])
	var again: UiParkScreen = _screen(FIRST)
	again.park.scenario.outcome = ScenarioState.Outcome.LOST
	again.park.scenario.lost_reason = "cash"
	again._slow_checks()
	again.campaign_requested.connect(func(next_id: String) -> void: left.append(next_id))
	_button(again.layers[0] as UiModal, "Back to the campaign").pressed.emit()
	assert_eq(left, [""] as Array[String], "back to the plain list")


func test_a_park_outside_the_campaign_keeps_the_old_menu_button() -> void:
	var screen: UiParkScreen = _screen("sandbox_meadow")
	screen.park.scenario.def.objective = {"kind": "guests", "target": 5}
	screen.park.scenario.outcome = ScenarioState.Outcome.WON
	screen._slow_checks()
	var card: UiModal = screen.layers[0] as UiModal
	assert_not_null(_button(card, "Go to the menu"))
	assert_null(_button(card, "Back to the campaign"))
	assert_null(_button(card, "Next park: Brookside Commons"))


func test_leaving_to_the_campaign_saves_first() -> void:
	var screen: UiParkScreen = _screen(FIRST)
	var asked: Array[String] = []
	screen.campaign_requested.connect(func(next_id: String) -> void: asked.append(next_id))
	screen.leave_to_campaign(SECOND)
	assert_eq(asked, [SECOND] as Array[String])
	screen.leave_to_campaign(THIRD)
	assert_eq(asked.size(), 1, "a park that is leaving does not leave twice")


func test_winning_the_tutorial_leads_to_the_first_campaign_park() -> void:
	var screen: UiParkScreen = _screen("s00_first_gates")
	_won(screen, 0)
	# The tutorial holds its card for its own last card: show it as that card would.
	screen._show_end_card()
	var card: UiModal = screen.layers[0] as UiModal
	var next: UiButton = _button(card, "Next park: Clover Meadow")
	assert_not_null(next, _labels(card))
	assert_true(next.look == UiButton.Look.PRIMARY, "the main button")
	assert_not_null(_button(card, "Keep playing"))
	assert_not_null(_button(card, "Go to the menu"))
	var again: UiButton = _button(card, "Try again")
	assert_not_null(again)
	assert_true(again.custom_minimum_size.y <= UiScale.dp(48.0) + 0.5, "small")
	var asked: Array[String] = []
	screen.campaign_requested.connect(func(next_id: String) -> void: asked.append(next_id))
	next.pressed.emit()
	assert_eq(asked, [FIRST] as Array[String])
