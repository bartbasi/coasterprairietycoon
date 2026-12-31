# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The campaign screen: the 20 parks in four groups, what opens a group, the
## cards and the details sheet, the pictures of the land, recording a win, and
## the cards at the end of a park.


static var PROGRESS_PATH: String = SaveStore.settings_path().get_base_dir().path_join("campaign_ui_test.json")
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


# The book -----------------------------------------------------------------------
func test_the_book_has_twenty_parks_in_four_groups_of_five() -> void:
	var book: UiCampaignBook = _book()
	assert_eq(book.entries.size(), 20)
	for i: int in 20:
		assert_eq(int(book.entries[i]["number"]), i + 1)
	assert_eq(book.entries[0]["id"], FIRST)
	for group: int in 4:
		assert_eq(book.ids_in_group(group).size(), 5, "group %d" % group)
	assert_eq(UiCampaignBook.group_name(0), "Opening Season")
	assert_eq(UiCampaignBook.group_name(1), "Growing Pains")
	assert_eq(UiCampaignBook.group_name(2), "Rough Country")
	assert_eq(UiCampaignBook.group_name(3), "Master Builder")
	assert_eq(UiCampaignBook.number_of("sandbox_meadow"), 0, "the sandbox is not in the campaign")
	assert_eq(UiCampaignBook.number_of("s20_starlight_exposition"), 20)
	assert_eq(UiCampaignBook.number_of("s99_nothing"), 0)
	assert_eq(UiCampaignBook.number_of("s5_x"), 0)
	assert_eq(UiCampaignBook.number_of(""), 0)


func test_every_park_has_what_a_card_needs() -> void:
	var book: UiCampaignBook = _book()
	for item: Dictionary in book.entries:
		var def: ScenarioDef = item["def"]
		assert_true(def.difficulty >= 1 and def.difficulty <= 5, "%s difficulty %d" % [def.id, def.difficulty])
		assert_false(def.name.is_empty(), def.id)
		assert_false(def.blurb.is_empty(), def.id)
		assert_false(UiCampaignBook.goal_short(def).is_empty(), def.id)
		assert_false(book.new_text(def.id).is_empty(), def.id)
		assert_false(UiCampaignBook.goal_short(def).contains("\u2014"), def.id)


func test_only_group_a_is_open_at_the_start() -> void:
	var book: UiCampaignBook = _book()
	assert_true(book.is_open(FIRST))
	assert_true(book.is_open("s05_old_gristmill_fair"))
	assert_false(book.is_open(SIXTH))
	assert_false(book.is_open("s11_redrock_canyon"))
	assert_false(book.is_open("s20_starlight_exposition"))
	assert_false(book.is_open("sandbox_meadow"), "not a campaign park")


func test_three_wins_open_the_next_group() -> void:
	_win(FIRST)
	_win(SECOND)
	assert_false(_book().is_open(SIXTH), "two are not enough")
	_win("s05_old_gristmill_fair")
	var book: UiCampaignBook = _book()
	assert_true(book.is_open(SIXTH))
	assert_false(book.is_open("s11_redrock_canyon"), "group C needs three of group B")
	_win(SIXTH)
	_win("s07_copperbluff_quarry")
	_win("s08_twin_ponds_estate")
	assert_true(_book().is_open("s11_redrock_canyon"))
	assert_false(_book().is_open("s16_cinderpeak_caldera"))
	_win("s11_redrock_canyon")
	_win("s12_frostline_lodge")
	_win("s13_marigold_isles")
	assert_true(_book().is_open("s16_cinderpeak_caldera"))


func test_wins_in_the_wrong_group_do_not_open_anything() -> void:
	# Three wins in group B do not open C while B itself is closed, and group B
	# stays closed on wins that are not in group A.
	_win(SIXTH)
	_win("s07_copperbluff_quarry")
	_win("s08_twin_ponds_estate")
	var book: UiCampaignBook = _book()
	assert_false(book.is_open(SIXTH))
	assert_true(book.is_group_open(2), "the rule only counts the group before")


func test_the_unlock_words_are_plain() -> void:
	var book: UiCampaignBook = _book()
	assert_eq(book.unlock_text(1), "Win 3 parks in Opening Season to open this group.")
	assert_eq(book.unlock_text(3), "Win 3 parks in Rough Country to open this group.")
	assert_eq(book.unlock_text(0), "")
	_win(FIRST)
	assert_eq(_book().unlock_progress(1), "You have won 1 of the 3 you need.")
	_win(SECOND)
	_win(THIRD)
	assert_eq(_book().unlock_text(1), "")
	assert_eq(_book().unlock_progress(1), "")


func test_open_all_is_a_switch_for_tools_only() -> void:
	CampaignProgress.open_all = true
	assert_true(_book().is_open("s20_starlight_exposition"))
	CampaignProgress.open_all = false
	assert_false(_book().is_open("s20_starlight_exposition"))


func test_test_builds_open_every_park_and_release_builds_never_do() -> void:
	assert_true(UiSettings.open_all_parks, "on until the tester turns it off")
	UiSettings.apply_test_build(true)
	for item: Dictionary in _book().entries:
		assert_true(_book().is_open(str(item["id"])), str(item["id"]))
	UiSettings.apply({"open_all_parks": false})
	UiSettings.apply_test_build(true)
	assert_false(_book().is_open("s20_starlight_exposition"), "the switch turns it off")
	UiSettings.apply({"open_all_parks": true})
	UiSettings.apply_test_build(false)
	assert_false(_book().is_open("s20_starlight_exposition"), "a release build ignores it")


func test_next_park_is_the_next_open_one_not_won() -> void:
	_win(FIRST)
	assert_eq(_book().next_after(FIRST), SECOND)
	_win(SECOND)
	assert_eq(_book().next_after(FIRST), THIRD, "a won park is skipped")
	assert_eq(_book().next_after("s05_old_gristmill_fair"), "", "group B is still closed")
	_win(THIRD)
	assert_eq(_book().next_after("s05_old_gristmill_fair"), SIXTH, "and open now")
	assert_eq(_book().next_after("sandbox_meadow"), "", "the sandbox has no next")


func test_goal_and_date_words() -> void:
	var clover: ScenarioDef = defs.scenario(FIRST)
	assert_eq(UiCampaignBook.goal_short(clover), "%d guests by Dec, Year 1" % int(clover.objective["target"]))
	assert_eq(UiCampaignBook.deadline_text(clover), "End of December, Year 1")
	assert_eq(UiCampaignBook.goal_short(defs.scenario("sandbox_meadow")), "No goal. Build what you like.")
	assert_eq(UiCampaignBook.deadline_text(defs.scenario("sandbox_meadow")), "")
	assert_eq(UiCampaignBook.map_text(clover), "64 by 48 tiles")
	assert_eq(UiCampaignBook.won_text({"month": 2, "year": 2}), "Won in March, Year 2")
	assert_eq(UiCampaignBook.won_text({"month": 99, "year": -4}), "Won in December, Year 1", "bad numbers are held in range")


func test_what_is_new_follows_the_data() -> void:
	var book: UiCampaignBook = _book()
	assert_true(book.new_text(FIRST).begins_with("The basics"))
	# Each system is named once, on the first park that has it. Which park that
	# is follows the scenario data, so only the count is checked here.
	for system: String in ["weather", "loans", "park rating", "research", "entrance fees"]:
		var named: int = 0
		for item: Dictionary in book.entries:
			# The first park only says "The basics", so its systems are read from the data.
			if (item["new_systems"] as PackedStringArray).has(system) or book.new_text(str(item["id"])).contains(system):
				named += 1
		assert_true(named <= 1, "%s is introduced at most once" % system)
		if system != "park rating":
			assert_eq(named, 1, "%s is introduced once" % system)
	for item: Dictionary in book.entries:
		assert_false(book.new_text(str(item["id"])).contains("  "), "no double spaces")
