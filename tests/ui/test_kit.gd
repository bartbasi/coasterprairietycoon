# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The small formatters and the dp and text size rules.


func after_each() -> void:
	UiScale.density_override = 0.0
	UiScale.text_scale = 1.0
	UiScale.touch_override = -1


func test_money() -> void:
	assert_eq(UiKit.money(123400), "$1,234")
	assert_eq(UiKit.money(1250), "$12.50")
	assert_eq(UiKit.money(-4500), "-$45")
	assert_eq(UiKit.money(0), "$0")


func test_money_whole_for_the_hud() -> void:
	assert_eq(UiKit.money_whole(4338876), "$43,388")
	assert_eq(UiKit.money_whole(999999900), "$9,999,999")
	assert_eq(UiKit.money_whole(-999999900), "-$9,999,999")
	assert_eq(UiKit.money_whole(-50), "$0", "less than a dollar below zero shows no sign")


func test_price_always_has_cents() -> void:
	assert_eq(UiKit.price(300), "$3.00")
	assert_eq(UiKit.price(1), "$0.01")


func test_number_groups_thousands() -> void:
	assert_eq(UiKit.number(1234567), "1,234,567")
	assert_eq(UiKit.number(7), "7")


func test_rating_words() -> void:
	assert_eq(UiKit.rating_word(150), "Low")
	assert_eq(UiKit.rating_word(350), "Mild")
	assert_eq(UiKit.rating_word(550), "Medium")
	assert_eq(UiKit.rating_word(750), "High")
	assert_eq(UiKit.rating_word(950), "Very high")
	assert_eq(UiKit.rating_word(1200), "Extreme")


func test_dp_follows_density_and_text_scale_only_changes_fonts() -> void:
	UiScale.density_override = 2.0
	UiScale.k = 2.0
	assert_near(UiScale.dp(48.0), 96.0, 0.001)
	UiScale.text_scale = 1.5
	assert_near(UiScale.dp(48.0), 96.0, 0.001, "buttons keep their dp size")
	assert_eq(UiScale.sp(10.0), 30, "fonts follow the text size")


func test_form_by_short_side_and_touch() -> void:
	UiScale.touch_override = 1
	assert_eq(UiScale.form_of(Vector2(780, 360)), UiScale.Form.COMPACT)
	assert_eq(UiScale.form_of(Vector2(906, 755)), UiScale.Form.TALL)
	UiScale.touch_override = 0
	assert_eq(UiScale.form_of(Vector2(1280, 720)), UiScale.Form.WIDE)


func test_hinge_band_only_on_a_near_square_tall_screen() -> void:
	UiScale.touch_override = 1
	assert_true(UiScale.has_hinge_band(Vector2(906, 755)))
	assert_false(UiScale.has_hinge_band(Vector2(780, 360)))
