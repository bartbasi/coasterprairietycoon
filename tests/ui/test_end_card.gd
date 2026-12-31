# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The card at the end of a park. A win has the gold banner, a tick for what
## was done, and a clear main button that is near the top at large text. A miss
## stays kind and says what to try next time.

static var PATH: String = SaveStore.settings_path().get_base_dir().path_join("end_card_ui_test.json")
const FIRST: String = "clover_meadow_slice"

var nodes: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	CampaignProgress.path_override = PATH
	CampaignProgress.open_all = false


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)
	CampaignProgress.path_override = ""
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiScale.text_scale = 1.0


func _card(won: bool, reason: String = "deadline") -> UiModal:
	var defs: DefLibrary = DefLoader.new().load_all()
	var screen: UiParkScreen = UiParkScreen.new()
	nodes.append(screen)
	screen.start_new(defs, defs.scenario(FIRST), null)
	screen._end_shown = true
	screen.park.scenario.outcome = ScenarioState.Outcome.WON if won else ScenarioState.Outcome.LOST
	screen.park.scenario.lost_reason = reason
	screen.park.scenario.won_value = 123400
	screen._show_end_card()
	return screen.layers[0] as UiModal


func _words(node: Node) -> String:
	var out: String = ""
	for label: Node in node.find_children("*", "Label", true, false):
		out += (label as Label).text + "|"
	return out


func _first_primary(card: UiModal) -> int:
	var at: int = 0
	for child: Node in card.body.get_children():
		if child is UiButton and (child as UiButton).look == UiButton.Look.PRIMARY:
			return at
		at += 1
	return -1


func test_a_win_has_the_banner_and_a_tick_for_the_goal() -> void:
	var card: UiModal = _card(true)
	var banner: Node = null
	for child: Node in card.body.get_children():
		if child is UiEndBanner:
			banner = child
	assert_not_null(banner, "the gold banner")
	assert_true(_words(card).contains("Goal reached"))
	assert_true(_words(card).contains("Next: "), _words(card))


func test_at_large_text_the_main_button_comes_right_after_the_banner() -> void:
	UiScale.text_scale = 2.0
	var card: UiModal = _card(true)
	assert_eq(_first_primary(card), 1, "the banner, then the main button")


func test_a_miss_says_what_to_try_next_time_and_has_no_banner() -> void:
	var card: UiModal = _card(false, "rating")
	for child: Node in card.body.get_children():
		assert_false(child is UiEndBanner)
	assert_true(_words(card).contains("Next time, keep rides repaired"), _words(card))
	assert_true(_words(card).contains("not scored"))


func test_a_win_names_the_park_and_how_long_it_took() -> void:
	var card: UiModal = _card(true)
	assert_not_null(card.find_child("ParkPicture", true, false), "a picture of the park")
	var name_label: Label = card.find_child("ParkName", true, false) as Label
	assert_not_null(name_label)
	assert_eq(name_label.text, DefLoader.new().load_all().scenario(FIRST).name)
	assert_true(_words(card).contains("Won in "), _words(card))
	for child: Node in card.body.get_children():
		if child is Label:
			assert_ne((child as Label).text, "You won", "one line to open with: the banner")


func test_the_time_is_said_in_months_and_days() -> void:
	assert_eq(UiParkScreen.took_words(3 * SimClock.TICKS_PER_MONTH + 2 * SimClock.TICKS_PER_DAY), "Won in 3 months and 2 days.")
	assert_eq(UiParkScreen.took_words(SimClock.TICKS_PER_MONTH), "Won in 1 month.")
	assert_eq(UiParkScreen.took_words(SimClock.TICKS_PER_DAY), "Won in 1 day.")
	assert_eq(UiParkScreen.took_words(0), "Won in 0 days.")


func test_the_painting_strip_names_the_item_and_the_total() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var item: SceneryDef = defs.scenery_item("bush_round")
	var one: String = UiParkScreen.paint_words(defs, "bush_round", item.build_cost)
	assert_eq(one, "%s, %s each." % [item.name, UiKit.money(item.build_cost)])
	var many: String = UiParkScreen.paint_words(defs, "bush_round", item.build_cost * 9)
	assert_true(many.ends_with("Total %s." % UiKit.money(item.build_cost * 9)), many)
	assert_eq(UiParkScreen.paint_words(defs, "bush_round", 0, false), "%s." % item.name)
