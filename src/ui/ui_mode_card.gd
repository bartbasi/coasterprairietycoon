# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiModeCard
extends PanelContainer
## One choice on the mode screen: a picture, the name in bold and a line under
## it. The whole card is one button underneath, so the touch target is the card.

signal chosen

var button: UiButton
var title_label: Label
var line_label: Label
var picture: UiModeArt
## The picture and the words side by side, or the picture over the words when
## the card is tall (the open Fold).
var _holder: BoxContainer
var _column: VBoxContainer


func _init(art_kind: String = "campaign", title_text: String = "", line_text: String = "") -> void:
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button = UiKit.button("", UiButton.Look.NORMAL, &"", 48.0, 48.0)
	button.tone = &"white"
	button.pressed.connect(func() -> void: chosen.emit())
	add_child(button)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(10.0)))
	add_child(margin)
	_holder = BoxContainer.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_theme_constant_override(&"separation", roundi(UiScale.dp(12.0)))
	margin.add_child(_holder)
	picture = UiModeArt.new(art_kind, 104.0, 96.0)
	_holder.add_child(picture)
	_column = UiKit.vbox(4.0)
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_holder.add_child(_column)
	title_label = UiKit.label(title_text, 18.0, UiPal.INK, true)
	_column.add_child(title_label)
	line_label = UiKit.label(line_text, 13.0, UiPal.SOFT)
	_column.add_child(line_label)
	custom_minimum_size.y = UiScale.dp(116.0)


## Makes the card taller. Past 170 dp the picture goes on top, as wide as the
## card, and the words go under it. Below that the card stays a row.
func set_height(h_dp: float) -> void:
	custom_minimum_size.y = UiScale.dp(maxf(116.0, h_dp))
	var tall: bool = h_dp >= 170.0
	_holder.vertical = tall
	if tall:
		picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		picture.custom_minimum_size = Vector2(UiScale.dp(104.0), UiScale.dp(maxf(96.0, h_dp - 84.0)))
		_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	else:
		picture.size_flags_horizontal = Control.SIZE_FILL
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		picture.custom_minimum_size = Vector2(UiScale.dp(104.0), UiScale.dp(maxf(96.0, h_dp - 20.0)))
		_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_label.add_theme_font_size_override(&"font_size", UiScale.sp(20.0 if tall else 18.0))
	line_label.add_theme_font_size_override(&"font_size", UiScale.sp(14.0 if tall else 13.0))
