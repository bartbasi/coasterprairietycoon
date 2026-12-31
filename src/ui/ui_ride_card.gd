# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRideCard
extends PanelContainer
## One ride or stall on the Rides page: a picture of the real thing, its name,
## a pill that says how it is doing and one line of numbers. The whole card is
## one button underneath.

signal chosen

var button: UiButton
var picture: UiThumbView
var title_label: Label
var detail_label: Label
var state_icon: StringName = &""
var state_text: String = ""
## The second pill, "Busiest" or "Nobody has ridden yet". Empty when there is none.
var tag_text: String = ""
var _pills: HBoxContainer


## entry: UiCatalog.ride_entry or stall_entry.
func _init(entry: Dictionary = {}, title_text: String = "") -> void:
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button = UiKit.button("", UiButton.Look.NORMAL, &"", 48.0, 48.0)
	button.tone = &"white"
	button.pressed.connect(func() -> void: chosen.emit())
	add_child(button)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(8.0)))
	add_child(margin)
	var row: HBoxContainer = UiKit.hbox(10.0)
	margin.add_child(row)
	picture = UiThumbView.new(entry, 84.0)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	picture.custom_minimum_size.x = UiScale.dp(112.0)
	row.add_child(picture)
	var column: VBoxContainer = UiKit.vbox(4.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(column)
	title_label = UiKit.label(title_text, 16.0, UiPal.INK, true)
	column.add_child(title_label)
	_pills = UiKit.hbox(6.0)
	column.add_child(_pills)
	detail_label = UiKit.label("", 13.0, UiPal.SOFT)
	column.add_child(detail_label)
	custom_minimum_size.y = UiScale.dp(100.0)


## Shows how it is doing: an icon and a word in the pill, the line under it
## and, when there is one, a second pill that tells why it stands out.
func show_state(icon_name: StringName, word: String, detail: String, tag_icon: StringName = &"", tag: String = "") -> void:
	detail_label.text = detail
	if icon_name == state_icon and word == state_text and tag == tag_text:
		return
	state_icon = icon_name
	state_text = word
	tag_text = tag
	UiKit.clear(_pills)
	_pills.add_child(UiScenarioCard.pill(icon_name, word, UiPal.PAPER_DIM))
	if not tag.is_empty():
		_pills.add_child(UiScenarioCard.pill(tag_icon, tag, UiPal.PAPER_DIM))
