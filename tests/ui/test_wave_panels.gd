# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The wave 1 panels against the real commands and the real definitions:
## ride extras (F4), overhaul (F5), recipes (F9), the second counter (F8) and
## music (F3). Each one waits for its gate, and says in words when it is refused.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fx.park(64)
	park.scenario.def = ScenarioDef.new()
	park.scenario.def.id = "test_park"
	park.scenario.def.climate = "temperate"


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()
	UiScale.k = 1.0


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _at_month(month: int) -> void:
	park.clock.tick = (month - 1) * SimClock.TICKS_PER_MONTH


func _carousel() -> Ride:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 20, 20, 0))
	var ride: Ride = park.rides.ride(int(made.data.get("id", 0)))
	ride.opened_tick = 0
	return ride


func _stall() -> Stall:
	var made: CommandResult = park.execute(RideArea.stall_place("burger_stall", 30, 30, 0))
	return park.stalls.stall(int(made.data.get("id", 0)))


func _ride_panel(ride: Ride) -> UiRidePanel:
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	return _keep(UiRidePanel.new(ride.id, park, host)) as UiRidePanel


# Extras ---------------------------------------------------------------------------------

func test_the_real_carousel_takes_extras_and_shows_them_after_a_full_month() -> void:
	var ride: Ride = _carousel()
	assert_true(RideStore.extras_allowed(ride.def) != 0, "the shipped carousel lists extras")
	var panel: UiRidePanel = _ride_panel(ride)
	park.clock.tick = 7 * SimClock.TICKS_PER_DAY
	assert_null(UiRideExtras.add_to(VBoxContainer.new(), panel, ride), "open 7 days: no extras")
	park.clock.tick = 8 * SimClock.TICKS_PER_DAY
	var page: VBoxContainer = _keep(VBoxContainer.new()) as VBoxContainer
	var block: UiRideExtras = UiRideExtras.add_to(page, panel, ride)
	assert_not_null(block, "open 8 days: extras show")
	assert_eq(block.rows.size(), ride.def.extras.size(), "one card for each extra the definition lists")


func test_fitting_an_extra_pays_for_it_and_says_fitted() -> void:
	var ride: Ride = _carousel()
	park.clock.tick = SimClock.TICKS_PER_MONTH
	var panel: UiRidePanel = _ride_panel(ride)
	var page: VBoxContainer = _keep(VBoxContainer.new()) as VBoxContainer
	var block: UiRideExtras = UiRideExtras.add_to(page, panel, ride)
	var id: String = str(block.rows[0]["id"])
	var button: UiButton = block.rows[0]["button"]
	var price: int = RideStore.extra_price(ride.def, id)
	assert_true(button.label.begins_with("Fit it for "), button.label)
	assert_true(button.label.contains(UiKit.money_whole(price)), "the price is on the button")
	var cash: int = park.finance.cash
	button.pressed.emit()
	assert_true(RideStore.has_extra(ride, id), "the ride has it")
	assert_eq(park.finance.cash, cash - price, "and it was paid for")
	assert_eq(button.label, "Fitted")


func test_a_refused_extra_says_why() -> void:
	var ride: Ride = _carousel()
	park.clock.tick = SimClock.TICKS_PER_MONTH
	var panel: UiRidePanel = _ride_panel(ride)
	var block: UiRideExtras = UiRideExtras.new(panel, ride)
	nodes.append(block)
	var button: UiButton = block.rows[0]["button"]
	park.finance.cash = 0
	block.refresh()
	assert_true(button.disabled, "no cash: the button is off")
	assert_false(button.reason.is_empty(), "and says why")
	assert_false(button.reason.contains("—") or button.reason.contains("--"))


# Overhaul -------------------------------------------------------------------------------

func test_the_overhaul_shows_at_24_months_asks_and_closes_the_ride() -> void:
	var ride: Ride = _carousel()
	ride.state = Ride.State.CLOSED
	var panel: UiRidePanel = _ride_panel(ride)
	park.clock.tick = 23 * SimClock.TICKS_PER_MONTH
	assert_null(UiRideOverhaul.add_to(VBoxContainer.new(), panel, ride), "23 months: not yet")
	park.clock.tick = 25 * SimClock.TICKS_PER_MONTH
	var page: VBoxContainer = _keep(VBoxContainer.new()) as VBoxContainer
	var block: UiRideOverhaul = UiRideOverhaul.add_to(page, panel, ride)
	assert_not_null(block)
	assert_true(block.button.label.begins_with("Overhaul for $"), block.button.label)
	assert_false(block.button.disabled)
	var asked: Array[Control] = []
	panel.layer_requested.connect(func(layer: Control) -> void: asked.append(layer))
	block.button.pressed.emit()
	assert_eq(asked.size(), 1, "it asks first")
	assert_true(asked[0] is UiConfirm)
	asked[0].free()
	var cash: int = park.finance.cash
	block.send()
	assert_true(ride.overhaul_until > 0, "the overhaul is under way")
	assert_eq(park.finance.cash, cash - RideStore.overhaul_price(ride))
	assert_true(block.note.text.begins_with("Under overhaul. Back in 3 days"), block.note.text)
	assert_true(block.button.disabled)


func test_a_broken_ride_cannot_be_overhauled_and_the_button_says_why() -> void:
	var ride: Ride = _carousel()
	ride.state = Ride.State.BROKEN
	park.clock.tick = 25 * SimClock.TICKS_PER_MONTH
	var panel: UiRidePanel = _ride_panel(ride)
	var block: UiRideOverhaul = UiRideOverhaul.new(panel, ride)
	nodes.append(block)
	assert_true(block.button.disabled)
	assert_true(block.button.reason.contains("broken"), block.button.reason)


# Stall: recipes, second counter, music -----------------------------------------------------

func _stall_panel(stall: Stall) -> UiStallPanel:
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	return _keep(UiStallPanel.new(stall.id, park, host)) as UiStallPanel


func _tab_names(panel: UiInfoPanel) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for tab: UiButton in panel.tab_buttons:
		out.append(tab.label)
	return out


func test_the_stall_extras_tab_comes_with_its_months() -> void:
	var stall: Stall = _stall()
	assert_true(stall.def.recipes.size() > 1, "the shipped burger stall lists recipes")
	_at_month(1)
	assert_false(_tab_names(_stall_panel(stall)).has("Extras"), "month 1: nothing to show")
	_at_month(2)
	var second: UiStallPanel = _stall_panel(stall)
	assert_true(_tab_names(second).has("Extras"), "month 2: recipes")
	assert_eq(_tab_names(second)[_tab_names(second).size() - 1], "Look", "Look stays last")
	_at_month(4)
	var fourth: UiStallPanel = _stall_panel(stall)
	assert_true(_tab_names(fourth).has("Extras"))


func test_a_recipe_card_sends_the_recipe() -> void:
	_at_month(4)
	var stall: Stall = _stall()
	var panel: UiStallPanel = _stall_panel(stall)
	var menu: UiStallMenu = null
	for page: VBoxContainer in panel.pages:
		for child: Node in page.get_children():
			if child is UiStallMenu:
				menu = child
	assert_not_null(menu)
	var recipe: Dictionary = menu.style.sections[0]
	assert_eq(recipe["key"], "recipe")
	var options: Array = recipe["options"]
	assert_eq(options.size(), UiRideStyle.recipe_options(stall.def).size())
	assert_true((options[0]["button"] as UiButton).active, "the house recipe is chosen")
	(options[1]["button"] as UiButton).pressed.emit()
	assert_eq(stall.recipe, str(options[1]["value"]), "the stall has the recipe")
	assert_true((options[1]["button"] as UiButton).active)
	assert_false((options[0]["button"] as UiButton).active)
	var tunes: Array = menu.style.sections[1]["options"]
	(tunes[2]["button"] as UiButton).pressed.emit()
	assert_eq(stall.music, 1, "a tune is chosen")


func test_the_second_counter_is_bought_once() -> void:
	_at_month(4)
	var stall: Stall = _stall()
	var panel: UiStallPanel = _stall_panel(stall)
	var menu: UiStallMenu = UiStallMenu.new(panel, stall)
	nodes.append(menu)
	assert_not_null(menu.counter_button)
	var price: int = StallStore.counter_price(stall.def)
	assert_true(menu.counter_button.label.contains(UiKit.money_whole(price)), menu.counter_button.label)
	var cash: int = park.finance.cash
	menu.counter_button.pressed.emit()
	assert_eq(stall.counters, 2)
	assert_eq(park.finance.cash, cash - price)
	assert_eq(menu.counter_button.label, "Two counters")
	menu.open_counter()
	assert_eq(park.finance.cash, cash - price, "a second try costs nothing")


func test_a_stall_that_cannot_take_a_counter_shows_none() -> void:
	_at_month(4)
	var made: CommandResult = park.execute(RideArea.stall_place("restroom", 34, 34, 0))
	if not made.ok:
		return
	var stall: Stall = park.stalls.stall(int(made.data.get("id", 0)))
	var menu: UiStallMenu = UiStallMenu.new(_stall_panel(stall), stall)
	nodes.append(menu)
	assert_null(menu.counter_button, "a restroom has no second counter")


func test_a_sandbox_shows_every_stall_part_at_once() -> void:
	_at_month(1)
	park.scenario.def.sandbox = true
	var stall: Stall = _stall()
	var menu: UiStallMenu = UiStallMenu.new(_stall_panel(stall), stall)
	nodes.append(menu)
	assert_not_null(menu.style)
	assert_not_null(menu.counter_button)


# Music on a ride ------------------------------------------------------------------------------

func test_a_ride_tune_is_sent_as_the_sim_wants_it() -> void:
	_at_month(3)
	var ride: Ride = _carousel()
	var panel: UiRidePanel = _ride_panel(ride)
	var page: VBoxContainer = _keep(VBoxContainer.new()) as VBoxContainer
	var style: UiRideStyle = UiRideStyle.add_to(page, panel, ride)
	assert_not_null(style)
	var tunes: Array = style.sections[style.sections.size() - 1]["options"]
	assert_eq(tunes.size(), RideStore.MUSIC_TUNES + 1, "None and the six tunes")
	assert_true((tunes[0]["button"] as UiButton).active, "None is chosen at first")
	(tunes[3]["button"] as UiButton).pressed.emit()
	assert_eq(ride.music, 2)
	(tunes[0]["button"] as UiButton).pressed.emit()
	assert_eq(ride.music, -1, "None is -1")


# News ----------------------------------------------------------------------------------------

func test_the_news_at_a_month_end_names_what_shows_next_and_nothing_old() -> void:
	var ride: Ride = _carousel()
	park.clock.tick = SimClock.TICKS_PER_MONTH - 1
	var lines: PackedStringArray = UiFeatureGate.news_at_month_end(park)
	var joined: String = "\n".join(lines)
	assert_true(joined.contains("recipes"), "month 2 brings recipes")
	assert_true(joined.contains(ride.name), "the ride that has been open a month gets its extras line")
	park.clock.tick = 2 * SimClock.TICKS_PER_MONTH - 1
	assert_false("\n".join(UiFeatureGate.news_at_month_end(park)).contains(ride.name), "said once")
	park.clock.tick = 30 * SimClock.TICKS_PER_MONTH - 1
	var late: String = "\n".join(UiFeatureGate.news_at_month_end(park))
	assert_false(late.contains("recipes"), "an old park gets no flood")
	park.clock.tick = 24 * SimClock.TICKS_PER_MONTH - 1
	assert_true("\n".join(UiFeatureGate.news_at_month_end(park)).contains("overhaul"), "the ride turns 24 months old")
	park.scenario.def.sandbox = true
	park.clock.tick = SimClock.TICKS_PER_MONTH - 1
	assert_eq(UiFeatureGate.news_at_month_end(park).size(), 0, "a sandbox shows all, with no news")


# Today's special -----------------------------------------------------------------------------

func test_the_special_button_makes_and_ends_the_special_and_says_why_not() -> void:
	_at_month(3)
	var stall: Stall = _stall()
	var other_made: CommandResult = park.execute(RideArea.stall_place("burger_stall", 36, 30, 0))
	var other: Stall = park.stalls.stall(int(other_made.data.get("id", 0)))
	var menu: UiStallMenu = UiStallMenu.new(_stall_panel(stall), stall)
	nodes.append(menu)
	assert_not_null(menu.special_button, "month 3 shows the special")
	assert_eq(menu.special_button.label, "Make it today's special")
	var own_price: int = stall.price
	menu.special_button.pressed.emit()
	assert_true(park.stalls.is_special(stall), "it is the special now")
	assert_eq(menu.special_button.label, "End the special")
	assert_true(menu.special_note.visible)
	assert_true(menu.special_button.disabled, "once a day: the button is off")
	assert_true(menu.special_button.reason.contains("once a day"), menu.special_button.reason)
	var other_menu: UiStallMenu = UiStallMenu.new(_stall_panel(other), other)
	nodes.append(other_menu)
	assert_true(other_menu.special_button.disabled, "no second change today")
	park.clock.tick += SimClock.TICKS_PER_DAY
	menu.refresh()
	assert_false(menu.special_button.disabled, "tomorrow it can end")
	menu.special_button.pressed.emit()
	assert_false(park.stalls.is_special(stall))
	assert_eq(stall.price, own_price, "the player's price is back")


func test_the_special_waits_for_month_three_and_skips_other_stalls() -> void:
	_at_month(2)
	var stall: Stall = _stall()
	var menu: UiStallMenu = UiStallMenu.new(_stall_panel(stall), stall)
	nodes.append(menu)
	assert_null(menu.special_button, "month 2: not yet")
	_at_month(3)
	var made: CommandResult = park.execute(RideArea.stall_place("restroom", 34, 34, 0))
	if made.ok:
		var room: Stall = park.stalls.stall(int(made.data.get("id", 0)))
		var room_menu: UiStallMenu = UiStallMenu.new(_stall_panel(room), room)
		nodes.append(room_menu)
		assert_null(room_menu.special_button, "a restroom cannot be the special")


# Records -------------------------------------------------------------------------------------

func test_the_records_page_lists_every_kind_and_marks_a_gone_ride() -> void:
	var page: UiRecordsPage = _keep(UiRecordsPage.new(park)) as UiRecordsPage
	page.refresh(true)
	assert_eq(_labels(page).count("No record yet."), ParkRecords.KINDS.size(), "no record anywhere")
	for name: String in ParkRecords.NAMES:
		assert_true(_labels(page).has(name), name)
	park.records.entries.append({"kind": "fastest", "value": 2500, "ride": 999, "name": "Comet Run", "month": 2, "news": 2})
	page.refresh(false)
	var texts: PackedStringArray = _labels(page)
	assert_true(texts.has(ParkRecords.value_text("fastest", 2500)), "the value in words")
	assert_true(texts.has("Held by Comet Run (gone). Set in month 3."), "a demolished ride says gone")
	assert_eq(texts.count("No record yet."), ParkRecords.KINDS.size() - 1)


func _labels(node: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		out.append_array(_labels(child))
	return out


func test_the_ride_badge_names_the_records_it_holds() -> void:
	var ride: Ride = _carousel()
	var badge: UiRecordBadge = _keep(UiRecordBadge.new(park, ride.id)) as UiRecordBadge
	assert_false(badge.visible, "no record, no badge")
	park.records.entries.append({"kind": "fastest", "value": 2500, "ride": ride.id, "name": ride.name, "month": 0, "news": 0})
	park.records.entries.append({"kind": "tallest", "value": 3000, "ride": ride.id, "name": ride.name, "month": 0, "news": 0})
	badge.refresh()
	assert_true(badge.visible)
	assert_eq(badge.label.text, "Park record: fastest ride, tallest ride.")


func test_the_records_tab_waits_for_the_first_test_and_a_sandbox_shows_it() -> void:
	assert_false(UiFeatureGate.shows(park, "records"), "no ride has passed a test")
	park.scenario.def.sandbox = true
	assert_true(UiFeatureGate.shows(park, "records"))
	park.scenario.def.sandbox = false
	assert_false(UiFeatureGate.records_are_new(park))
	park.records.entries.append({"kind": "fastest", "value": 2500, "ride": 1, "name": "A", "month": 0, "news": 0})
	assert_true(UiFeatureGate.records_are_new(park), "the first record, this month")
	park.clock.tick = 3 * SimClock.TICKS_PER_MONTH
	assert_false(UiFeatureGate.records_are_new(park), "an old record is not news")
