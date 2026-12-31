# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every text and background pair the interface uses reaches 4.5 to 1.


func test_every_pair_reaches_the_ratio() -> void:
	assert_true(UiPal.PAIRS.size() > 10, "pairs are listed")
	for pair: Array in UiPal.PAIRS:
		var ratio: float = UiPal.contrast(pair[0] as Color, pair[1] as Color)
		assert_true(ratio >= 4.5, "%s on %s is %.2f" % [(pair[0] as Color).to_html(), (pair[1] as Color).to_html(), ratio])


func test_contrast_math() -> void:
	assert_near(UiPal.contrast(Color.BLACK, Color.WHITE), 21.0, 0.01)
	assert_near(UiPal.contrast(Color.WHITE, Color.WHITE), 1.0, 0.001)


func test_selected_text_in_a_text_box_is_readable() -> void:
	var theme: Theme = UiTheme.make()
	var text: Color = theme.get_color("font_selected_color", "LineEdit")
	var mark: Color = theme.get_color("selection_color", "LineEdit")
	var field: StyleBoxFlat = theme.get_stylebox("normal", "LineEdit") as StyleBoxFlat
	var shown: Color = field.bg_color.blend(mark)
	var ratio: float = UiPal.contrast(text, shown)
	assert_true(ratio >= 4.5, "selected text on the selection is %.2f" % ratio)
