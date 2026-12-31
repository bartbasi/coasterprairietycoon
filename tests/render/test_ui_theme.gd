# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The interface theme: text contrast and the basic shape of the theme.


func test_every_text_pair_meets_four_and_a_half_to_one() -> void:
	for pair: Array in UiTheme.PAIRS:
		var ratio: float = UiTheme.contrast(pair[1] as Color, pair[2] as Color)
		assert_true(ratio >= 4.5, "%s has contrast %.2f" % [str(pair[0]), ratio])


func test_contrast_math_matches_known_values() -> void:
	assert_near(UiTheme.contrast(Color.BLACK, Color.WHITE), 21.0, 0.01)
	assert_near(UiTheme.contrast(Color.WHITE, Color.WHITE), 1.0, 0.001)


func test_theme_has_font_sizes_and_variations() -> void:
	var t: Theme = UiTheme.make()
	assert_not_null(t.default_font)
	assert_eq(t.default_font_size, UiTheme.SIZE_BODY)
	assert_eq(t.get_font_size("font_size", "TitleLabel"), 18)
	assert_eq(t.get_font_size("font_size", "SmallLabel"), 12)
	assert_eq(t.get_type_variation_base("PrimaryButton"), &"Button")
	assert_true(t.has_stylebox("normal", "Button"))


func test_theme_is_made_once() -> void:
	assert_true(UiTheme.make() == UiTheme.make())
