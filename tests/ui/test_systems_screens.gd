# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The weather chip, loans, research, marketing and rating screens. A park
## whose scenario leaves a system off shows none of it.

var park: Park
var defs: DefLibrary


func before_each() -> void:
	defs = DefLoader.new().load_all()
	park = Park.new(defs, 91)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))


func _full() -> void:
	park.weather.start(park, "temperate")
	park.finance.max_loan = 5000000
	park.finance.loan_rate = 600
	park.rating.live = true
	var locked: PackedStringArray = PackedStringArray()
	for id: Variant in defs.rides.keys():
		if not park.scenario.def.available.has(str(id)) and locked.size() < 3:
			locked.append(str(id))
	park.scenario.def.research = locked
	park.research.start(park)


func test_a_plain_park_shows_none_of_it() -> void:
	# The scenario data may turn the rating and research on, so the plain park is made here.
	park.rating.live = false
	park.scenario.def.research = PackedStringArray()
	var manage: UiManageScreen = UiManageScreen.new(park, "finance")
	for key: String in ["research", "marketing", "rating"]:
		assert_false(manage._chips.has(key), "%s page is hidden" % key)
	assert_true(UiHud.weather_data(park).is_empty(), "no weather chip")
	manage.show_tab("research")
	assert_eq(manage.tab, "finance", "a page that is off cannot be opened")
	manage.free()


func test_a_full_park_shows_every_page() -> void:
	_full()
	var manage: UiManageScreen = UiManageScreen.new(park, "finance")
	for key: String in ["research", "marketing", "rating"]:
		assert_true(manage._chips.has(key), "%s page is there" % key)
	assert_false(UiHud.weather_data(park).is_empty())
	manage.free()


func test_weather_words_and_icons() -> void:
	_full()
	var info: Dictionary = UiHud.weather_data(park)
	assert_true(str(info["text"]).contains("°C"))
	assert_eq(UiHud.weather_icon_for("sunny", 20), &"sun")
	assert_eq(UiHud.weather_icon_for("light_rain", 10), &"rain")
	assert_eq(UiHud.weather_icon_for("light_rain", -2), &"snow")
	assert_eq(UiHud.weather_icon_for("storm", 15), &"storm")
	for kind: String in Weather.KIND_IDS:
		assert_true(UiIcons.NAMES.has(str(UiHud.weather_icon_for(kind, 10))), "%s has an icon" % kind)


func test_loan_card_borrows_and_repays() -> void:
	_full()
	var card: UiLoanCard = UiLoanCard.new(park)
	card.refresh(true)
	var cash: int = park.finance.cash
	card._take(Finance.LOAN_STEP)
	assert_eq(park.finance.loan, Finance.LOAN_STEP)
	assert_eq(park.finance.cash, cash + Finance.LOAN_STEP)
	card._pay(Finance.LOAN_STEP)
	assert_eq(park.finance.loan, 0)
	card.free()


func test_loan_card_says_why_it_cannot() -> void:
	_full()
	park.finance.loan = park.finance.max_loan
	var card: UiLoanCard = UiLoanCard.new(park)
	var said: Array[String] = []
	card.said.connect(func(text: String) -> void: said.append(text))
	card._take(Finance.LOAN_STEP)
	assert_eq(said.size(), 1)
	assert_eq(said[0], UiLiveBox.words("loan_limit"))
	card.free()


func test_research_page_sets_funding_and_switches() -> void:
	_full()
	var page: UiResearchPage = UiResearchPage.new(park)
	page.refresh(true)
	page._fund(Research.Funding.HIGH)
	assert_eq(park.research.funding, Research.Funding.HIGH)
	page._switch("water", false)
	assert_false(park.research.priorities[Research.CATEGORIES.find("water")])
	page.free()


func test_marketing_page_shows_cost_before_start() -> void:
	_full()
	var page: UiMarketingPage = UiMarketingPage.new(park)
	page.refresh(true)
	assert_not_null(page._total_label)
	assert_true(page._total_label.text.contains(UiKit.money_whole(Marketing.month_cost(park, "park_ads"))))
	var before: int = park.marketing.campaigns.size()
	page._start()
	assert_eq(park.marketing.campaigns.size(), before + 1)
	page.free()


func test_marketing_needs_a_ride_before_a_ride_campaign() -> void:
	_full()
	var page: UiMarketingPage = UiMarketingPage.new(park)
	page._pick_type("ride_ads")
	assert_eq(page._problem(), "Pick a ride first.")
	page.free()


func test_rating_page_has_a_bar_for_each_part_and_one_overall() -> void:
	_full()
	var page: UiRatingPage = UiRatingPage.new(park)
	page.refresh(true)
	var bars: Array[Node] = page.find_children("*", "UiBar", true, false)
	assert_eq(bars.size(), 8, "seven parts and the overall bar")
	page.free()


func test_locked_items_stay_on_the_menu_with_a_lock() -> void:
	_full()
	var locked_id: String = park.scenario.def.research[0]
	assert_true(UiCatalog.locked(park, locked_id))
	assert_true(UiCatalog.offered(park, locked_id))
	var found: bool = false
	for entry: Dictionary in UiCatalog.build_entries(park, defs):
		if str(entry["id"]) == locked_id:
			found = true
			assert_true(bool(entry["locked"]))
	assert_true(found, "the locked ride is listed")
	park.research.done.append(locked_id)
	assert_false(UiCatalog.locked(park, locked_id))
