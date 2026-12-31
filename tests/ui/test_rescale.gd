# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## UiRescale: a layer that stays up while the window changes shape (cover, inner,
## and back) comes back to the sizes it had, and a box it does not own is not
## changed.

var _k: float = 1.0
var _text: float = 1.0


func before_each() -> void:
	_k = UiScale.k
	_text = UiScale.text_scale
	UiScale.k = 2.0
	UiScale.text_scale = 1.0


func after_each() -> void:
	UiScale.k = _k
	UiScale.text_scale = _text


## A small layer: a panel with its own box, a second panel holding the same box,
## a button with a minimum size, a column with a gap and a sized label, and a
## panel whose look comes from a theme only.
func _layer(theme_box: StyleBoxFlat) -> Control:
	var layer: Control = Control.new()
	var theme: Theme = Theme.new()
	theme.set_stylebox(&"panel", &"PanelContainer", theme_box)
	layer.theme = theme
	UiRescale.stamp(layer)
	var own: StyleBoxFlat = UiKit.panel_box(UiPal.PAPER, 10.0, Color(0, 0, 0, 0), 8.0)
	var first: PanelContainer = PanelContainer.new()
	first.name = &"First"
	first.add_theme_stylebox_override(&"panel", own)
	layer.add_child(first)
	var second: PanelContainer = PanelContainer.new()
	second.name = &"Second"
	second.add_theme_stylebox_override(&"panel", own)
	layer.add_child(second)
	var column: VBoxContainer = UiKit.vbox(8.0)
	column.name = &"Column"
	layer.add_child(column)
	column.add_child(UiKit.label("Words", 16.0))
	var button: UiButton = UiKit.button("Go", UiButton.Look.NORMAL, &"", 96.0, 48.0)
	button.name = &"Go"
	column.add_child(button)
	var themed: PanelContainer = PanelContainer.new()
	themed.name = &"Themed"
	layer.add_child(themed)
	return layer


func _numbers(layer: Control) -> Array[float]:
	var first: PanelContainer = layer.get_node("First")
	var box: StyleBoxFlat = first.get_theme_stylebox(&"panel") as StyleBoxFlat
	var button: UiButton = layer.get_node("Column/Go")
	var column: VBoxContainer = layer.get_node("Column")
	var label: Label = column.get_child(0) as Label
	return [
		box.get_content_margin(SIDE_LEFT), float(box.corner_radius_top_left), float(box.shadow_size),
		button.custom_minimum_size.x, button.custom_minimum_size.y,
		float(column.get_theme_constant(&"separation")), float(label.get_theme_font_size(&"font_size")),
	]


func test_cover_inner_and_back_five_times() -> void:
	var theme_box: StyleBoxFlat = StyleBoxFlat.new()
	theme_box.set_content_margin_all(12.0)
	theme_box.set_corner_radius_all(6)
	var layer: Control = _layer(theme_box)
	var start: Array[float] = _numbers(layer)
	for round_index: int in 5:
		UiScale.k = 3.0
		assert_true(UiRescale.again(layer), "the layer is scaled up (round %d)" % round_index)
		var up: Array[float] = _numbers(layer)
		for i: int in start.size():
			assert_near(up[i], start[i] * 1.5, 1.0, "value %d after the turn up (round %d)" % [i, round_index])
		UiScale.k = 2.0
		assert_true(UiRescale.again(layer), "the layer is scaled back (round %d)" % round_index)
		var back: Array[float] = _numbers(layer)
		for j: int in start.size():
			assert_near(back[j], start[j], 1.0, "value %d is back to its size (round %d)" % [j, round_index])
	layer.free()


func test_a_box_held_by_two_controls_is_scaled_once() -> void:
	var layer: Control = _layer(StyleBoxFlat.new())
	var first: PanelContainer = layer.get_node("First")
	var second: PanelContainer = layer.get_node("Second")
	var box: StyleBoxFlat = first.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_true(second.get_theme_stylebox(&"panel") == box, "the two panels hold one box")
	var before: float = box.get_content_margin(SIDE_LEFT)
	UiScale.k = 3.0
	UiRescale.again(layer)
	assert_near(box.get_content_margin(SIDE_LEFT), before * 1.5, 0.01, "scaled once, not twice")
	layer.free()


func test_a_theme_box_is_not_changed() -> void:
	var theme_box: StyleBoxFlat = StyleBoxFlat.new()
	theme_box.set_content_margin_all(12.0)
	theme_box.set_corner_radius_all(6)
	theme_box.shadow_size = 4
	var layer: Control = _layer(theme_box)
	UiScale.k = 3.0
	UiRescale.again(layer)
	UiScale.k = 1.5
	UiRescale.again(layer)
	assert_near(theme_box.get_content_margin(SIDE_LEFT), 12.0, 0.001, "the theme box margin")
	assert_eq(theme_box.corner_radius_top_left, 6, "the theme box radius")
	assert_eq(theme_box.shadow_size, 4, "the theme box shadow")
	layer.free()


func test_one_control_is_scaled_alone() -> void:
	var layer: Control = _layer(StyleBoxFlat.new())
	var first: PanelContainer = layer.get_node("First")
	var button: UiButton = layer.get_node("Column/Go")
	var box: StyleBoxFlat = first.get_theme_stylebox(&"panel") as StyleBoxFlat
	var button_before: Vector2 = button.custom_minimum_size
	var margin_before: float = box.get_content_margin(SIDE_LEFT)
	UiScale.k = 3.0
	assert_true(UiRescale.again_one(layer, first), "the one control is scaled")
	assert_near(box.get_content_margin(SIDE_LEFT), margin_before * 1.5, 0.01, "the outer panel is scaled")
	assert_eq(button.custom_minimum_size, button_before, "the rest is left to the layer's own rebuild")
	assert_false(UiRescale.again_one(layer, first), "a second call at the same scale changes nothing")
	layer.free()


func test_a_question_card_keeps_the_new_padding_and_radius_after_a_fold() -> void:
	var kept: UiConfirm = UiConfirm.new("Leave?", "Words.", "Yes", "No", false)
	UiScale.k = 3.0
	kept.relayout()
	var fresh: UiConfirm = UiConfirm.new("Leave?", "Words.", "Yes", "No", false)
	var a: StyleBoxFlat = kept.card.get_theme_stylebox(&"panel") as StyleBoxFlat
	var b: StyleBoxFlat = fresh.card.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_near(a.get_content_margin(SIDE_LEFT), b.get_content_margin(SIDE_LEFT), 1.0, "padding is that of a card built at the new scale")
	assert_eq(a.corner_radius_top_left, b.corner_radius_top_left, "corner radius is that of a card built at the new scale")
	kept.free()
	fresh.free()
