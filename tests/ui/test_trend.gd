# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The small arrows by money and guests: up when they grew over the last few
## seconds, down when they fell, none when they hold. The shape says it.


func _hud() -> UiHud:
	var hud: UiHud = UiHud.new()
	hud.rebuild(UiScale.Form.COMPACT, false)
	return hud


func test_arrows_follow_money_and_guests() -> void:
	var hud: UiHud = _hud()
	hud.sample_trend(100000, 50, 0)
	assert_eq(hud.cash_button.trend, 0, "nothing to compare with yet")
	hud.sample_trend(130000, 49, 1000)
	assert_eq(hud.cash_button.trend, 0, "not before the interval has passed")
	hud.sample_trend(130000, 60, UiHud.TREND_EVERY_MS)
	assert_eq(hud.cash_button.trend, 1, "money grew")
	assert_eq(hud.guests_button.trend, 1, "guests grew")
	hud.sample_trend(90000, 60, UiHud.TREND_EVERY_MS * 2)
	assert_eq(hud.cash_button.trend, -1, "money fell")
	assert_eq(hud.guests_button.trend, 0, "guests held")
	hud.sample_trend(90100, 60, UiHud.TREND_EVERY_MS * 3)
	assert_eq(hud.cash_button.trend, 0, "a change of a dollar is not a trend")
	hud.free()


func test_the_buttons_keep_room_for_the_arrow() -> void:
	var hud: UiHud = _hud()
	var label_w: float = UiFont.regular().get_string_size("$9,999,999", HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(16.0)).x
	assert_true(hud.cash_button.custom_minimum_size.x >= label_w + UiScale.dp(58.0 + 20.0) - 1.0)
	hud.free()
