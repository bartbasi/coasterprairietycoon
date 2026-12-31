# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPage
extends Control
## A full screen text page: a title bar with a back arrow, and a scrolling
## column of at most 720 dp, inside the safe area. Info, About and the license
## texts use it. Screens talk upward through `back_requested`.

signal back_requested

const MAX_WIDTH_DP: float = 720.0

## Widest the column gets. Pages of numbers with many tabs may set more.
var max_width_dp: float = MAX_WIDTH_DP
var column: VBoxContainer
var scroller: ScrollContainer
var back_button: UiButton
var title_label: Label
var _margin: MarginContainer
var _bar: HBoxContainer


func _init(title_text: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back: ColorRect = ColorRect.new()
	back.color = UiPal.PAPER_DIM
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)
	var rows: VBoxContainer = UiKit.vbox(4.0)
	_margin.add_child(rows)
	_bar = UiKit.hbox(8.0)
	_bar.custom_minimum_size.y = UiScale.dp(56.0)
	rows.add_child(_bar)
	back_button = UiKit.button("Back", UiButton.Look.NORMAL, &"back", 88.0, 48.0)
	back_button.pressed.connect(func() -> void: back_requested.emit())
	_bar.add_child(back_button)
	title_label = UiKit.title(title_text)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.add_child(title_label)
	scroller = UiKit.scroll()
	rows.add_child(scroller)
	var side: MarginContainer = MarginContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.set_meta(&"side", true)
	scroller.add_child(side)
	column = UiKit.vbox(12.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(column)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_ENTER_TREE:
		_fit()


func _fit() -> void:
	if not is_inside_tree():
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var pad: float = UiScale.dp(8.0)
	_margin.add_theme_constant_override(&"margin_left", roundi(safe.position.x + pad))
	_margin.add_theme_constant_override(&"margin_top", roundi(safe.position.y + pad))
	_margin.add_theme_constant_override(&"margin_right", roundi(size.x - safe.end.x + pad))
	_margin.add_theme_constant_override(&"margin_bottom", roundi(size.y - safe.end.y + pad))
	var avail: float = safe.size.x - pad * 2.0
	var side_pad: float = maxf(UiScale.dp(4.0), (avail - UiScale.dp(max_width_dp)) * 0.5)
	var side: MarginContainer = scroller.get_child(0) as MarginContainer
	for edge: String in ["left", "right"]:
		side.add_theme_constant_override("margin_" + edge, roundi(side_pad))
	side.add_theme_constant_override(&"margin_bottom", roundi(UiScale.dp(24.0)))


## A titled block of paragraphs on a card.
func section(heading_text: String) -> VBoxContainer:
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 12.0)
	var box: VBoxContainer = UiKit.vbox(8.0)
	card.add_child(box)
	if not heading_text.is_empty():
		box.add_child(UiKit.heading(heading_text))
	column.add_child(card)
	return box
