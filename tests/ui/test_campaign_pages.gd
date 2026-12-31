# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The campaign screen: the 20 parks in four groups, what opens a group, the
## cards and the details sheet, the pictures of the land, recording a win, and
## the cards at the end of a park.


static var PROGRESS_PATH: String = SaveStore.settings_path().get_base_dir().path_join("campaign_ui_test_pages.json")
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


# The page and the cards ----------------------------------------------------------
func test_the_page_shows_four_groups_and_twenty_cards() -> void:
	_win(FIRST)
	var page: UiCampaignPage = UiCampaignPage.new(_book(), [] as Array[Dictionary])
	_keep(page)
	assert_eq(page.cards.size(), 20)
	assert_eq(page.grids.size(), 4)
	var words: String = _labels(page)
	assert_true(words.contains("1 of 20 parks won"), words)
	for name_text: String in ["Opening Season", "Growing Pains", "Rough Country", "Master Builder"]:
		assert_true(words.contains(name_text), name_text)
	assert_true(words.contains("Win 3 parks in Opening Season to open this group."), "a locked group says what opens it")
	assert_true(words.contains("Win 3 parks in Growing Pains to open this group."))
	assert_true(words.contains("Win 3 parks in Rough Country to open this group."))
	assert_true(words.contains("1 of 5 won"), "an open group counts its wins")


func test_a_card_says_its_state_in_words() -> void:
	progress.record_win(SECOND, 2, 2, 14, 250000, 4)
	var page: UiCampaignPage = UiCampaignPage.new(_book(), [{"slot": FIRST, "scenario": FIRST}] as Array[Dictionary])
	_keep(page)
	var won: UiScenarioCard = page.cards[SECOND]
	assert_eq(won.state_text, "Won in March, Year 2")
	assert_true(_labels(won).contains("Won in March, Year 2"))
	assert_true(_labels(won).contains("4 of 5 goals"), _labels(won))
	assert_false(won.button.disabled)
	var open: UiScenarioCard = page.cards[FIRST]
	assert_eq(open.state_text, "Not won yet")
	assert_true(_labels(open).contains("Park saved"), "a saved park is marked")
	# The target is the scenario's own, so a retuned goal does not break the test.
	var target: int = int(defs.scenario(FIRST).objective["target"])
	assert_true(_labels(open).contains("Goal: %d guests by Dec, Year 1" % target), _labels(open))
	assert_true(_labels(open).contains("Difficulty 1 of 5"))
	var locked: UiScenarioCard = page.cards[SIXTH]
	assert_eq(locked.state_text, "Locked")
	assert_true(locked.button.disabled, "a locked card cannot start")
	assert_eq(locked.button.reason, "Win 3 parks in Opening Season to open this group.")
	assert_true(locked.picture.locked, "a lock is drawn on its picture")
	assert_false(_labels(locked).contains("Park saved"))


func test_card_pressed_names_the_park() -> void:
	var page: UiCampaignPage = UiCampaignPage.new(_book(), [] as Array[Dictionary])
	_keep(page)
	var chosen: Array[String] = []
	page.scenario_chosen.connect(func(id: String) -> void: chosen.append(id))
	page.cards[THIRD].button.pressed.emit()
	assert_eq(chosen, [THIRD] as Array[String])


func test_the_back_button_asks_to_go_back() -> void:
	var page: UiCampaignPage = UiCampaignPage.new(_book(), [] as Array[Dictionary])
	_keep(page)
	var asked: Array[bool] = []
	page.back_requested.connect(func() -> void: asked.append(true))
	page.back_button.pressed.emit()
	assert_eq(asked.size(), 1)


func test_columns_follow_the_width_and_the_text_size() -> void:
	assert_eq(UiCampaignPage.columns_for(250.0, 1.0), 1)
	assert_eq(UiCampaignPage.columns_for(700.0, 1.0), 2)
	assert_eq(UiCampaignPage.columns_for(890.0, 1.0), 2)
	assert_eq(UiCampaignPage.columns_for(1100.0, 1.0), 3)
	assert_eq(UiCampaignPage.columns_for(1100.0, 2.0), 2, "big text makes cards wider")
	assert_eq(UiCampaignPage.columns_for(700.0, 2.0), 1)
	assert_eq(UiCampaignPage.columns_for(5000.0, 1.0), 4, "never more than four")
	assert_eq(UiCampaignPage.columns_for(0.0, 1.0), 1)


func test_state_never_rests_on_color_alone() -> void:
	# Every state has a word and an icon, and the same text colors reach 4.5.
	for pair: Array in [[UiPal.INK, UiPal.MINT], [UiPal.INK, UiPal.PAPER], [UiPal.SOFT, UiPal.PAPER], [UiPal.INK, UiPal.PAPER_DEEP], [UiPal.SOFT, UiPal.PAPER_DEEP], [UiPal.INK, UiPal.WHITE]]:
		var ratio: float = UiPal.contrast(pair[0] as Color, pair[1] as Color)
		assert_true(ratio >= 4.5, "%s on %s is %.2f" % [(pair[0] as Color).to_html(), (pair[1] as Color).to_html(), ratio])
	progress.record_win(FIRST, 1, 5, 6, 1000, 5)
	var page: UiCampaignPage = UiCampaignPage.new(_book(), [] as Array[Dictionary])
	_keep(page)
	for id: String in [FIRST, SECOND, SIXTH]:
		assert_false(page.cards[id].state_text.is_empty(), id)


# The details sheet ---------------------------------------------------------------
func test_the_sheet_shows_what_the_player_needs_before_starting() -> void:
	var def: ScenarioDef = defs.scenario(SECOND)
	var sheet: UiScenarioSheet = UiScenarioSheet.new(_book(), def, {})
	_keep(sheet)
	var words: String = "\n".join(sheet.lines)
	assert_true(words.contains(def.blurb))
	assert_true(words.contains("Goal " + UiCampaignBook.goal_long(def)), words)
	assert_true(words.contains("Deadline " + UiCampaignBook.deadline_text(def)), words)
	assert_true(words.contains("Starting cash " + UiKit.money_whole(def.cash)), words)
	assert_true(words.contains("Starting loan"), words)
	assert_true(words.contains("Map 64 by 48 tiles"), words)
	assert_true(words.contains("What is new"), words)
	assert_true(words.contains("Milestones"), words)
	for i: int in def.milestones.size():
		assert_true(words.contains("%d. %s" % [i + 1, str(def.milestones[i]["text"])]), "milestone %d listed" % i)
	assert_true(words.contains("Not won yet"))
	assert_not_null(sheet.start_button)
	assert_false(sheet.start_button.disabled)
	assert_null(sheet.continue_button)
	var asked: Array[String] = []
	sheet.start_pressed.connect(func(id: String) -> void: asked.append(id))
	sheet.start_button.pressed.emit()
	assert_eq(asked, [SECOND] as Array[String])


func test_a_won_park_shows_its_best() -> void:
	progress.record_win(SECOND, 2, 2, 14, 250000, 5)
	var sheet: UiScenarioSheet = UiScenarioSheet.new(_book(), defs.scenario(SECOND), {})
	_keep(sheet)
	var words: String = "\n".join(sheet.lines)
	assert_true(words.contains("Won in March, Year 2"), words)
	assert_true(words.contains("Best park value $2,500"), words)
	assert_true(words.contains("best so far 5 of 5"), words)


func test_a_locked_park_cannot_start_and_says_why() -> void:
	_win(FIRST)
	var sheet: UiScenarioSheet = UiScenarioSheet.new(_book(), defs.scenario(SIXTH), {})
	_keep(sheet)
	assert_true(sheet.start_button.disabled)
	assert_eq(sheet.start_button.badge, &"lock")
	assert_eq(sheet.start_button.reason, "Win 3 parks in Opening Season to open this group.")
	var words: String = "\n".join(sheet.lines)
	assert_true(words.contains("Locked"))
	assert_true(words.contains("You have won 1 of the 3 you need."), words)


func test_a_saved_park_offers_continue_and_start_over() -> void:
	var saved: Dictionary = {"slot": "s02_brookside_commons_auto2", "scenario": SECOND, "date_text": "Day 3 of May, Year 1"}
	var sheet: UiScenarioSheet = UiScenarioSheet.new(_book(), defs.scenario(SECOND), saved)
	_keep(sheet)
	assert_null(sheet.start_button)
	assert_not_null(sheet.continue_button)
	assert_not_null(sheet.over_button)
	assert_true("\n".join(sheet.lines).contains("Park saved: Day 3 of May, Year 1"))
	var slots: Array[String] = []
	var overs: Array[String] = []
	sheet.continue_pressed.connect(func(slot: String) -> void: slots.append(slot))
	sheet.start_over_pressed.connect(func(id: String) -> void: overs.append(id))
	sheet.continue_button.pressed.emit()
	sheet.over_button.pressed.emit()
	assert_eq(slots, ["s02_brookside_commons_auto2"] as Array[String])
	assert_eq(overs, [SECOND] as Array[String])


func test_the_sandbox_sheet_has_no_campaign_words() -> void:
	var sheet: UiScenarioSheet = UiScenarioSheet.new(_book(), defs.scenario("sandbox_meadow"), {})
	_keep(sheet)
	var words: String = "\n".join(sheet.lines)
	assert_false(words.contains("Not won yet"))
	assert_false(words.contains("Locked"))
	assert_false(words.contains("Deadline"))
	assert_true(words.contains("No goal"))
	assert_not_null(sheet.start_button)
	assert_false(sheet.start_button.disabled)


const SAFE: Rect2 = Rect2(Vector2(40.0, 10.0), Vector2(900.0, 500.0))


func test_a_hint_with_a_page_open_shows_above_the_page() -> void:
	var screen: UiParkScreen = _screen("s02_brookside_commons")
	screen.hint("Arrivals is kept by month only.", 0.2)
	assert_null(screen._hint_panel, "with nothing open it is the message line")
	screen.open_manage("graphs")
	screen.hint("Arrivals is kept by month only.", 5.0)
	assert_not_null(screen._hint_panel)
	assert_true(screen._hint_panel.visible)
	assert_eq(screen._hint_panel.get_index(), screen.get_child_count() - 1, "the last child draws on top")
	assert_eq(screen._hint_label.text, "Arrivals is kept by month only.")


func test_the_hint_timer_belongs_to_the_screen_and_a_second_hint_restarts_it() -> void:
	var screen: UiParkScreen = _screen("s02_brookside_commons")
	screen.open_manage("graphs")
	screen.hint("One.", 2.0)
	var timer: Timer = screen._hint_timer
	assert_not_null(timer)
	assert_eq(timer.get_parent(), screen, "a child: it dies with the screen")
	screen.hint("Two.", 5.0)
	assert_true(screen._hint_timer == timer, "the same timer, restarted")
	assert_eq(screen._hint_label.text, "Two.")


func test_the_hint_card_hugs_its_words() -> void:
	var screen: UiParkScreen = _screen("s02_brookside_commons")
	screen.open_manage("graphs")
	screen.hint("Short.", 5.0)
	for scale: float in [1.0, 1.5]:
		UiScale.text_scale = scale
		screen.fit_hint("Arrivals is kept by month only.", SAFE)
		var one: Vector2 = screen._hint_panel.size
		assert_true(one.y >= UiScale.dp(48.0) - 1.0, "touch height at %f" % scale)
		assert_true(one.y <= UiScale.dp(56.0) * scale + 1.0, "one line is about one line high: %f at %f" % [one.y, scale])
		var long_text: String = "Arrivals is kept by month only, because the day series is not kept for this number at all. Pick By month."
		screen.fit_hint(long_text, SAFE)
		var many: Vector2 = screen._hint_panel.size
		assert_true(many.y > one.y, "a long reason is taller")
		assert_true(many.y <= UiScale.dp(150.0) * scale, "and still small: %f" % many.y)
		assert_true(many.x <= UiScale.dp(440.0) + 1.0)
	UiScale.text_scale = 1.0


func test_a_hint_lies_on_top_of_every_full_page_inside_the_safe_area() -> void:
	var screen: UiParkScreen = _screen("s02_brookside_commons")
	var openers: Array[Callable] = []
	for entry: Array in UiManageScreen.TABS:
		openers.append(screen.open_manage.bind(str(entry[0])))
	openers.append(screen.open_settings)
	openers.append(screen._open_scenery)
	openers.append(screen._open_build)
	openers.append(screen.open_pause_menu)
	var count: int = 0
	for opener: Callable in openers:
		opener.call()
		assert_false(screen.layers.is_empty(), "a page is open")
		count += 1
		screen.hint("A reason that is long enough to need a second line on a narrow screen, ok?", 5.0)
		screen.fit_hint(screen._hint_label.text, SAFE)
		var panel: PanelContainer = screen._hint_panel
		assert_true(panel.visible)
		assert_eq(panel.get_index(), screen.get_child_count() - 1, "the card is the last child: it draws over the page")
		assert_true(SAFE.encloses(Rect2(panel.position, panel.size)), "inside the safe area: %s" % str(Rect2(panel.position, panel.size)))
	assert_eq(count, openers.size())
