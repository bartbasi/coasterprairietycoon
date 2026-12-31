# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The pictures and small charts added to the mode screen and the management
## pages: the mode cards, the profit bars, the mood face, ride cards with a
## picture, the goal steps, and the burst of stars for something good.

var park: Park
var manage: UiManageScreen


func before_each() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 78)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))
	assert_true(park.execute(RideArea.ride_place("carousel", 19, 27, 0)).ok)
	assert_true(park.execute(StaffArea.staff_hire("handyman")).ok)
	assert_true(park.execute(StaffArea.staff_hire("mechanic")).ok)
	manage = UiManageScreen.new(park, "finance")


func after_each() -> void:
	manage.free()
	UiScale.reduce_motion = false


func _find(node: Node, type_name: String, out: Array[Node]) -> void:
	for child: Node in node.get_children():
		if child.get_class() == type_name or (child.get_script() != null and str(child.get_script().get_global_name()) == type_name):
			out.append(child)
		_find(child, type_name, out)


func _count(type_name: String) -> int:
	var found: Array[Node] = []
	_find(manage._content, type_name, found)
	return found.size()


# Mode screen ------------------------------------------------------------------

func test_mode_screen_has_four_picture_cards_with_big_targets() -> void:
	var start: UiStartScreen = UiStartScreen.new()
	var cards: Array[UiModeCard] = [start.campaign_card, start.sandbox_card, start.designer_card, start.editor_card]
	for card: UiModeCard in cards:
		assert_not_null(card)
		assert_true(card.custom_minimum_size.y >= UiScale.dp(48.0), "the card is a big target")
		assert_true(card.button.custom_minimum_size.y >= UiScale.dp(48.0))
		assert_true(card.title_label.text.length() > 0 and card.line_label.text.length() > 0, "words as well as a picture")
	assert_eq(start.campaign_card.title_label.text, "Campaign")
	assert_true(start.campaign_button == start.campaign_card.button)
	start.free()


func test_mode_cards_pass_the_tap_on() -> void:
	var start: UiStartScreen = UiStartScreen.new()
	var seen: Array[String] = []
	start.campaign_pressed.connect(func() -> void: seen.append("campaign"))
	start.sandbox_pressed.connect(func() -> void: seen.append("sandbox"))
	start.designer_pressed.connect(func() -> void: seen.append("designer"))
	start.editor_pressed.connect(func() -> void: seen.append("editor"))
	start.campaign_button.pressed.emit()
	start.sandbox_button.pressed.emit()
	start.designer_button.pressed.emit()
	start.editor_button.pressed.emit()
	assert_eq(",".join(seen), "campaign,sandbox,designer,editor")
	start.free()


func test_mode_art_knows_every_kind() -> void:
	for kind: String in UiModeArt.KINDS:
		var art: UiModeArt = UiModeArt.new(kind)
		assert_eq(art.kind, kind)
		assert_eq(art.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		art.free()


# Finance ----------------------------------------------------------------------

func test_trend_words_say_better_lower_or_same() -> void:
	assert_eq(UiManageScreen.trend_words(500, 500), "The same as last month.")
	assert_eq(UiManageScreen.trend_words(1500, 500), "$10 better than last month.")
	assert_eq(UiManageScreen.trend_words(-250, 500), "$7.50 lower than last month.")


func test_profit_months_are_oldest_first_and_at_most_six() -> void:
	park.finance.current_month = 9
	var data: Dictionary = manage.profit_months()
	var values: PackedInt64Array = data["values"]
	var names: PackedStringArray = data["names"]
	assert_eq(values.size(), 6)
	assert_eq(names.size(), 6)
	park.finance.current_month = 0
	assert_eq((manage.profit_months()["values"] as PackedInt64Array).size(), 1)


func test_finance_page_has_a_profit_chart_that_follows_the_money() -> void:
	manage.show_tab("finance")
	assert_eq(_count("UiTrendBars"), 1)
	var found: Array[Node] = []
	_find(manage._content, "UiTrendBars", found)
	var bars: UiTrendBars = found[0] as UiTrendBars
	assert_true(bars.values.size() >= 1)
	assert_true(bars.names.size() == bars.values.size())


func test_trend_bars_report_the_newest_amount_in_words() -> void:
	var bars: UiTrendBars = UiTrendBars.new()
	bars.amount_text = func(cents: int) -> String: return UiKit.money(cents)
	assert_eq(bars.newest_text(), "")
	bars.set_data(PackedInt64Array([100, -250, 1234]), PackedStringArray(["May", "Jun", "Jul"]))
	assert_eq(bars.newest_text(), "$12.34")
	bars.free()


# Guests -----------------------------------------------------------------------

func test_guest_page_has_a_mood_face_and_a_mood_bar() -> void:
	manage.show_tab("guests")
	assert_true(_count("UiBar") >= 1, "a bar for the mood")
	assert_true(manage._bound.has("mood"))
	assert_true(manage._bound.has("in_park"))
	manage.refresh(false)
	assert_true(manage._bound["mood"].text.length() > 0)


# Rides ------------------------------------------------------------------------

func test_ride_page_shows_a_card_with_a_picture_for_each_ride() -> void:
	manage.show_tab("rides")
	assert_eq(_count("UiRideCard"), park.rides.ids.size(), "the Rides view shows rides only")
	var found: Array[Node] = []
	_find(manage._content, "UiRideCard", found)
	assert_true(found.size() > 0)
	var card: UiRideCard = found[0] as UiRideCard
	assert_not_null(card.picture)
	assert_true(card.state_text.length() > 0, "the state is in words")
	assert_true(card.custom_minimum_size.y >= UiScale.dp(48.0))


func test_ride_card_tap_asks_for_that_ride() -> void:
	manage.show_tab("rides")
	var asked: Array[int] = []
	manage.ride_requested.connect(func(id: int) -> void: asked.append(id))
	var found: Array[Node] = []
	_find(manage._content, "UiRideCard", found)
	(found[0] as UiRideCard).button.pressed.emit()
	assert_eq(asked.size(), 1)
	assert_eq(asked[0], park.rides.ids[0])


func test_ride_card_state_changes_in_place() -> void:
	manage.show_tab("rides")
	var found: Array[Node] = []
	_find(manage._content, "UiRideCard", found)
	var card: UiRideCard = found[0] as UiRideCard
	var before: String = card.state_text
	var ride: Ride = park.rides.ride(park.rides.ids[0])
	ride.state = Ride.State.BROKEN
	manage.refresh(false)
	assert_ne(card.state_text, before)
	assert_eq(card.state_text, "Broken")


# Staff ------------------------------------------------------------------------

func test_each_kind_of_worker_has_its_own_picture() -> void:
	var seen: Dictionary[StringName, bool] = {}
	for kind: String in ["handyman", "mechanic", "entertainer", "security"]:
		seen[UiManageScreen.staff_icon(kind)] = true
	assert_eq(seen.size(), 4)


# Goal -------------------------------------------------------------------------

func test_goal_page_has_a_percent_and_bars_for_the_steps() -> void:
	manage.show_tab("goal")
	assert_true(manage._bound.has("pct"))
	assert_true(manage._bound["pct"].text.ends_with("%"))
	assert_true(_count("UiBar") >= 1)


# Stars ------------------------------------------------------------------------

func test_sparkle_plays_once_then_stands_still() -> void:
	var s: UiSparkle = UiSparkle.new()
	assert_false(s.settled())
	assert_eq(s.progress_of(0), 0.0)
	s.time_s = 0.3
	assert_true(s.progress_of(0) > 0.0 and s.progress_of(0) < 1.0)
	assert_eq(s.progress_of(UiSparkle.COUNT - 1), 0.0, "the last star has not started")
	s.time_s = UiSparkle.DURATION_S
	assert_true(s.settled())
	for i: int in UiSparkle.COUNT:
		assert_eq(s.progress_of(i), 1.0)
	s.free()


func test_sparkle_does_not_move_with_reduce_motion() -> void:
	UiScale.reduce_motion = true
	var s: UiSparkle = UiSparkle.new()
	assert_true(s.settled(), "it starts settled")
	s._ready()
	assert_false(s.is_processing(), "nothing runs each frame")
	s.free()


func test_end_banner_has_words_and_stars() -> void:
	var banner: UiEndBanner = UiEndBanner.new()
	assert_eq(banner.title_label.text, "Goal reached")
	assert_not_null(banner.sparkle)
	banner.free()
