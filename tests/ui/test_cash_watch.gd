# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Low cash with a loan on offer is said once a month, in a friendly line that
## opens the loan controls, and never borrows by itself.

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
	UiButton.hint_sink = Callable()


func _park() -> Park:
	var park: Park = shell.park_screen.park
	park.finance.enabled = true
	park.finance.max_loan = 1000000
	park.finance.loan = 0
	return park


func test_below_zero_the_line_is_quiet_because_the_card_says_it() -> void:
	var park: Park = _park()
	park.finance.cash = -5000
	assert_eq(UiCashWatch.words(park), "")
	park.finance.loan = 1000000
	assert_eq(UiCashWatch.words(park), "", "at the limit too")


func test_low_cash_with_the_loan_at_its_limit_says_where_to_look() -> void:
	var park: Park = _park()
	park.finance.add(park, "L28", -800000)
	park.finance.loan = 1000000
	park.finance.cash = 100000
	assert_eq(UiCashWatch.words(park), "Cash is low and the bank lends no more. See where the money goes.")
	park.finance.cash = 900000
	assert_eq(UiCashWatch.words(park), "", "above the safe line")
	park.finance.cash = 100000
	park.finance.max_loan = 0
	assert_eq(UiCashWatch.words(park), "", "a park with no loans has no bank to ask")


func test_the_low_line_and_the_lost_month_line_never_come_in_the_same_month() -> void:
	var screen: UiParkScreen = shell.park_screen
	var park: Park = _park()
	park.finance.add(park, "L28", -800000)
	park.finance.end_month(park)
	park.events.drain()
	park.finance.loan = 1000000
	park.finance.cash = 100000
	assert_false(UiCashWatch.early_hint(park).is_empty(), "the month lost money")
	assert_false(UiCashWatch.words(park).is_empty(), "and cash is low at the limit")
	var before: int = screen._news.size()
	screen._take_events([{"kind": "finance.month_closed", "data": {"month": 0, "year": 1, "profit": -800000}}] as Array[Dictionary])
	var after_hint: int = screen._news.size()
	assert_true(after_hint > before)
	screen._watch_cash(true)
	assert_eq(screen._news.size(), after_hint, "the low line waits for next month")


func test_nothing_to_say_when_the_bank_would_not_lend_or_cash_is_fine() -> void:
	var park: Park = _park()
	park.finance.cash = -5000
	park.finance.max_loan = 0
	assert_eq(UiCashWatch.words(park), "", "no loans in this park")
	park.finance.max_loan = 1000000
	park.finance.loan = 1000000
	assert_eq(UiCashWatch.words(park), "", "the limit is reached")
	park.finance.loan = 0
	park.finance.enabled = false
	assert_eq(UiCashWatch.words(park), "", "money is off")
	park.finance.enabled = true
	park.finance.cash = 90000000
	assert_eq(UiCashWatch.words(park), "", "plenty of cash")


func test_the_safe_line_is_about_two_weeks_of_running_costs() -> void:
	var park: Park = _park()
	park.finance.add(park, "L28", -800000)
	park.finance.add(park, "L25", -400000)
	assert_eq(UiCashWatch.safe_line(park), 600000, "half a month of wages and rides")
	park.finance.add(park, "L20", -9000000)
	assert_eq(UiCashWatch.safe_line(park), 600000, "building does not count as running costs")
	park.finance.cash = 599999
	assert_true(UiCashWatch.is_low(park), "just under the line")
	park.finance.cash = 600000
	assert_false(UiCashWatch.is_low(park), "on the line is fine")


func test_it_is_said_once_a_month_and_never_borrows() -> void:
	var screen: UiParkScreen = shell.park_screen
	var park: Park = _park()
	park.finance.add(park, "L28", -800000)
	park.finance.cash = 100000
	var before: int = screen._news.size()
	screen._watch_cash(true)
	assert_eq(screen._news.size(), before + 1, "one line")
	assert_true(screen._news[0].begins_with("Cash is low. You can borrow"), screen._news[0])
	assert_true(screen._news_taps[0].is_valid(), "a tap opens the finance page")
	screen._watch_cash(true)
	screen._watch_cash(true)
	assert_eq(screen._news.size(), before + 1, "not again the same month")
	assert_eq(park.finance.loan, 0, "nothing borrowed by itself")
	# The next month it may speak again.
	for tick: int in SimClock.TICKS_PER_MONTH:
		park.tick()
	park.finance.add(park, "L28", -800000)
	park.finance.cash = 100000
	screen._watch_cash(true)
	assert_eq(screen._news.size(), before + 2, "a new month, a new line")


func test_a_month_end_below_zero_says_how_many_are_left_with_or_without_loans() -> void:
	var screen: UiParkScreen = shell.park_screen
	var park: Park = _park()
	park.finance.max_loan = 0
	park.finance.cash = -5000
	park.finance.negative_month_ends = 1
	var before: int = screen._news.size()
	screen._take_events(_negative(1, 2))
	assert_eq(screen._news.size(), before + 1)
	assert_eq(screen._news[0], "Cash below zero. 2 more month ends like this and the park closes.")
	assert_true(screen._news_taps[0].is_valid(), "a tap opens the way out")
	park.finance.max_loan = 1000000
	park.finance.negative_month_ends = 2
	screen._take_events(_negative(2, 1))
	assert_true(screen._news[0].begins_with("Last month: get above zero by the end of "), screen._news[0])
	# The month end that loses the park leaves it to the loss.
	var at_loss: int = screen._news.size()
	screen._take_events(_negative(3, 0))
	assert_eq(screen._news.size(), at_loss)


func _negative(count: int = 1, left: int = 2) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"kind": "finance.cash_negative", "data": {"cash": -5000, "count": count, "left": left}}]
	return out


func test_muting_cash_news_keeps_the_chip() -> void:
	var screen: UiParkScreen = shell.park_screen
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	var park: Park = _park()
	park.finance.cash = -5000
	park.finance.negative_month_ends = 1
	var saved_mutes: PackedStringArray = UiSettings.muted_news
	UiSettings.muted_news = PackedStringArray(["cash"])
	var before: int = screen._news.size()
	screen._take_events(_negative())
	UiSettings.muted_news = saved_mutes
	assert_eq(screen._news.size(), before, "the muted line stays quiet")
	screen._refresh()
	assert_not_null(screen._cash_chip, "the chip shows all the same")
	if screen._cash_chip != null:
		assert_true(screen._cash_chip.visible)


func test_low_but_not_negative_cash_keeps_the_softer_line() -> void:
	var park: Park = _park()
	park.finance.add(park, "L28", -800000)
	park.finance.cash = 100000
	assert_eq(UiCashWatch.words(park), "Cash is low. You can borrow up to $10,000.")
