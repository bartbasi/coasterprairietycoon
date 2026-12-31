# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Below zero the player is told, and it stays told: a chip in the HUD while
## cash is below zero or a month end below zero still counts, a card with the
## rule in words and up to three ways out from the park's own numbers, a calm
## line a month before, and the wage share on the finance page.

const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")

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
	UiScale.text_scale = 1.0
	UiButton.hint_sink = Callable()


func _park() -> Park:
	# Outside the tree the HUD is built by hand, as the shell tests do.
	shell.park_screen.hud.rebuild(UiScale.Form.COMPACT, false)
	var park: Park = shell.park_screen.park
	park.finance.enabled = true
	park.finance.max_loan = 0
	park.finance.loan = 0
	return park


## The cash card on top of the park screen, or null.
func _card() -> UiModal:
	var screen: UiParkScreen = shell.park_screen
	for layer: Control in screen.layers:
		if layer is UiModal and is_instance_valid(layer) and not layer.is_queued_for_deletion():
			return layer as UiModal
	return null


func _step_buttons(card: UiModal) -> Array[UiButton]:
	var out: Array[UiButton] = []
	for child: Node in card.body.get_children():
		if child is UiButton:
			out.append(child as UiButton)
	return out


func test_the_words_count_down_to_the_last_month() -> void:
	var park: Park = _park()
	assert_eq(UiCashWatch.warning_line(park), "", "cash is fine")
	park.finance.cash = -5000
	assert_eq(UiCashWatch.warning_line(park), "Cash below zero. 3 month ends like this in a row and the park closes.")
	park.finance.negative_month_ends = 1
	assert_eq(UiCashWatch.warning_line(park), "Cash below zero. 2 more month ends like this and the park closes.")
	park.finance.negative_month_ends = 2
	var month: String = UiKit.MONTHS_LONG[park.clock.month()]
	assert_eq(UiCashWatch.warning_line(park), "Last month: get above zero by the end of %s or the park closes." % month)
	assert_eq(UiCashWatch.chip_words(park), "Last month")
	park.finance.cash = 100
	assert_eq(UiCashWatch.warning_line(park), "Cash is above zero again. Keep it there at the end of %s." % month)


func test_a_park_that_cannot_be_lost_only_warns_and_money_off_says_nothing() -> void:
	var park: Park = _park()
	park.scenario.def.no_loss = true
	park.finance.cash = -5000
	park.finance.negative_month_ends = 2
	assert_eq(UiCashWatch.month_ends_left(park), -1)
	assert_eq(UiCashWatch.warning_line(park), "Cash below zero. Building and hiring wait until it is above zero.")
	park.finance.enabled = false
	assert_false(UiCashWatch.warning_on(park))
	assert_eq(UiCashWatch.warning_line(park), "")


func test_the_chip_stays_while_it_counts_and_survives_a_new_layout() -> void:
	var screen: UiParkScreen = shell.park_screen
	var park: Park = _park()
	var now: Array[int] = [100000]
	screen.next_clock = func() -> int: return now[0]
	screen._refresh()
	assert_true(screen._cash_chip == null or not screen._cash_chip.visible, "no chip while cash is fine")
	park.finance.cash = -5000
	screen._refresh()
	assert_not_null(screen._cash_chip)
	if screen._cash_chip == null:
		return
	assert_true(screen._cash_chip.visible)
	assert_eq(screen._cash_chip.icon, &"warn", "an icon and words, not color alone")
	assert_eq(screen._cash_chip.label, "Below zero")
	assert_true(screen._cash_chip.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "a 48 dp touch target")
	assert_eq(screen._cash_chip.get_parent(), screen.hud.buttons[&"views"].get_parent(), "after Undo, Park and Views")
	# Above zero again, but the month end below zero still counts.
	park.finance.cash = 100
	park.finance.negative_month_ends = 1
	screen._refresh()
	assert_true(screen._cash_chip.visible, "still counts")
	assert_eq(screen._cash_chip.label, "Cash is back")
	park.finance.negative_month_ends = 0
	screen._refresh()
	assert_true(screen._cash_chip.visible, "kept a moment, so a balance at zero does not blink it")
	now[0] += UiParkScreen.CASH_CHIP_HOLD_MS + 100
	screen._refresh()
	assert_false(screen._cash_chip.visible, "gone when nothing counts")
	# At 200% text the HUD is built again and the chip comes back in it.
	park.finance.cash = -5000
	UiScale.text_scale = 2.0
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen._refresh()
	assert_true(is_instance_valid(screen._cash_chip) and screen._cash_chip.visible)
	assert_eq(screen._cash_chip.get_parent(), screen.hud.buttons[&"views"].get_parent())


func test_the_card_gives_up_to_three_steps_biggest_first() -> void:
	var screen: UiParkScreen = shell.park_screen
	var park: Park = _park()
	var f: Finance = park.finance
	f.max_loan = 1000000
	f.loan = 700000
	# The study's park: wages $930 of $1,450 costs.
	f.add(park, "L28", -93000)
	f.add(park, "L26", -52000)
	f.add(park, "L11", 60000)
	f.cash = -5000
	var costs: int = UiCashWatch._running(f.month_totals(0))
	var steps: Array[Dictionary] = UiCashWatch.steps(park)
	assert_true(steps.size() >= 2 and steps.size() <= 3, "steps: %d" % steps.size())
	assert_eq(str(steps[0]["text"]), "Borrow up to $3,000.")
	assert_eq(str(steps[0]["open"]), "finance")
	assert_eq(str(steps[1]["text"]), "Wages are $930 of %s costs. See your staff." % UiKit.money_whole(costs))
	assert_eq(str(steps[1]["open"]), "staff")
	for i: int in range(1, steps.size()):
		assert_true(int(steps[i - 1]["size"]) >= int(steps[i]["size"]), "biggest first")
	screen.open_cash_card()
	var card: UiModal = _card()
	assert_not_null(card)
	if card == null:
		return
	var buttons: Array[UiButton] = _step_buttons(card)
	assert_eq(buttons.size(), steps.size())
	for button: UiButton in buttons:
		assert_true(button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "touch target")
	# The staff step opens the staff page.
	buttons[1].pressed.emit()
	var manage: UiManageScreen = null
	for layer: Control in screen.layers:
		if layer is UiManageScreen and is_instance_valid(layer):
			manage = layer as UiManageScreen
	assert_not_null(manage)
	if manage != null:
		assert_eq(manage.tab, "staff")


func test_a_ride_that_loses_money_and_a_cheap_price_are_steps() -> void:
	var park: Park = _park()
	var f: Finance = park.finance
	# The autopilot builds a few rides and stalls in a day.
	Autopilot.new().run(park, SimClock.TICKS_PER_DAY)
	assert_false(park.rides.ids.is_empty(), "rides built")
	if park.rides.ids.is_empty():
		return
	var r: Ride = park.rides.ride(park.rides.ids[0])
	f.add(park, "L25", -4000000, r.id)
	f.cash = -5000
	var loss: int = -(f.source_total("L11", r.id, 0) + f.source_total("L25", r.id, 0))
	var steps: Array[Dictionary] = UiCashWatch.steps(park)
	var found: bool = false
	for step: Dictionary in steps:
		if str(step["open"]) == "ride" and int(step["id"]) == r.id and str(step["text"]) == "%s cost %s more than it earned." % [r.name, UiKit.money_whole(loss)]:
			found = true
	assert_true(found, str(steps))
	# A price far under what guests pay, with sales to show for it.
	var fair: int = park.rides.suggested_price(park, r)
	if fair > 100:
		r.price = 0
		for i: int in 50:
			f.add(park, "L11", 1, r.id)
		var with_price: Array[Dictionary] = UiCashWatch.steps(park)
		var priced: bool = false
		for step: Dictionary in with_price:
			if str(step["text"]).contains("guests would pay"):
				priced = true
		assert_true(priced, str(with_price))


func test_a_calm_line_when_cash_covers_less_than_two_more_bad_months() -> void:
	var screen: UiParkScreen = shell.park_screen
	var park: Park = _park()
	var f: Finance = park.finance
	f.add(park, "L28", -65000)
	f.end_month(park)
	park.events.drain()
	var lost: int = -f.profit_of(0)
	assert_true(lost >= 65000, "the month lost money: %d" % lost)
	var said: String = UiKit.money_whole(lost)
	f.cash = lost + lost / 2
	assert_eq(UiCashWatch.early_hint(park), "Last month lost %s. Cash covers about one more month like it." % said)
	f.cash = lost / 2
	assert_eq(UiCashWatch.early_hint(park), "Last month lost %s. Cash would not cover another month like it." % said)
	f.cash = 2 * lost
	assert_eq(UiCashWatch.early_hint(park), "", "two months covered")
	f.cash = -1
	assert_eq(UiCashWatch.early_hint(park), "", "below zero the warning says it")
	f.cash = lost / 2
	screen._take_events([{"kind": "finance.month_closed", "data": {"month": 0, "year": 1, "profit": -lost}}] as Array[Dictionary])
	assert_true(screen._news.has("Last month lost %s. Cash would not cover another month like it." % said), str(screen._news))


func test_the_finance_page_says_the_wage_share_and_the_warning() -> void:
	var screen: UiParkScreen = shell.park_screen
	var park: Park = _park()
	var f: Finance = park.finance
	f.add(park, "L28", -93000)
	f.add(park, "L10", 145000)
	assert_eq(UiCashWatch.wages_line(park), "Wages were %d%% of income so far this month ($930 of %s)." % [93000 * 100 / _income(park), UiKit.money_whole(_income(park))])
	f.end_month(park)
	park.events.drain()
	assert_true(UiCashWatch.wages_line(park).contains("last month"), UiCashWatch.wages_line(park))
	f.cash = -5000
	f.negative_month_ends = 1
	screen.open_manage("finance")
	var words: String = ""
	for layer: Control in screen.layers:
		if layer is UiManageScreen and is_instance_valid(layer):
			words = _all_text(layer)
	assert_true(words.contains("Wages were "), words)
	assert_true(words.contains("2 more month ends like this"), words)


func _income(park: Park) -> int:
	var totals: Dictionary = park.finance.month_totals(0)
	var sum: int = 0
	for i: int in Finance.CATEGORIES.size():
		if Finance.KINDS[i] == "income":
			sum += int(totals.get(Finance.CATEGORIES[i], 0))
	return sum


func _all_text(node: Node) -> String:
	var out: String = ""
	if node is Label:
		out += (node as Label).text + "\n"
	for child: Node in node.get_children():
		out += _all_text(child)
	return out
