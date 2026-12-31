# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiZoneBar
extends Control
## The chips of the patrol zone tool (UX 5.9): Add, Erase, Clear and Whole
## park. They sit just above the tool bar's bottom row. Done and Cancel are
## the tool bar's own buttons, so the frame stays the same for every tool.

var add_button: UiButton
var erase_button: UiButton
var clear_button: UiButton
var whole_button: UiButton
var tool: ZoneTool = null
var _row: HFlowContainer
## The tool bar the chips sit above: its strip grows with long words and big text.
var _bar: UiToolBar = null
var _on_left: bool = false


## Sits the chips on top of this tool bar from now on.
func follow(bar: UiToolBar) -> void:
	_bar = bar


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func rebuild(form: int, mirror: bool) -> void:
	UiKit.clear(self)
	var margin: int = roundi(UiScale.dp(6.0))
	_row = HFlowContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	_row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	add_button = UiKit.button("Add", UiButton.Look.CHIP, &"plus", 88.0, 48.0)
	add_button.pressed.connect(func() -> void: _set_adding(true))
	erase_button = UiKit.button("Erase", UiButton.Look.CHIP, &"minus", 88.0, 48.0)
	erase_button.pressed.connect(func() -> void: _set_adding(false))
	clear_button = UiKit.button("Clear", UiButton.Look.CHIP, &"trash", 88.0, 48.0)
	clear_button.pressed.connect(func() -> void:
		if tool != null:
			tool.clear_cells())
	whole_button = UiKit.button("Whole park", UiButton.Look.CHIP, &"park", 120.0, 48.0)
	whole_button.pressed.connect(func() -> void:
		if tool != null:
			tool.whole_park())
	for chip: UiButton in [add_button, erase_button, clear_button, whole_button]:
		chip.inline = true
		_row.add_child(chip)
	add_child(_row)
	# Above the tool bar buttons, in the corner on their side. The middle of the
	# screen stays clear for the map.
	# The tool bar buttons grow with the text size, so lift by more at large text.
	var lift: float = UiScale.dp(8.0 + 64.0 * lerpf(1.0, 1.35, clampf(UiScale.text_scale - 1.0, 0.0, 1.0)))
	_row.anchor_top = 1.0
	_row.anchor_bottom = 1.0
	# On the Fold the speed buttons sit above the right group, so the chips go
	# to the left there, whichever hand the player uses.
	var on_left: bool = mirror or form == UiScale.Form.TALL
	if on_left:
		_row.anchor_left = 0.0
		_row.anchor_right = 0.5
		_row.offset_left = margin
		_row.offset_right = 0.0
		_row.alignment = FlowContainer.ALIGNMENT_BEGIN
	else:
		_row.anchor_left = 0.5
		_row.anchor_right = 1.0
		_row.offset_left = 0.0
		_row.offset_right = -margin
		_row.alignment = FlowContainer.ALIGNMENT_END
	_row.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_INHERIT
	_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_on_left = on_left
	_lift = lift
	if _bar != null:
		for c: Control in _bar.watched():
			if c != null and is_instance_valid(c) and not c.item_rect_changed.is_connected(_lay_out):
				c.item_rect_changed.connect(_lay_out)
	_lay_out()
	_show_mode()


var _lift: float = 0.0


## The chips stand on the top of the bar, which may be taller than one row
## (a strip of two lines at large text).
func _lay_out() -> void:
	if _row == null or not is_instance_valid(_row):
		return
	var margin: float = UiScale.dp(6.0)
	var lift: float = _lift
	if _bar != null:
		var top: float = _bar.low_top(get_global_rect())
		if top >= 0.0:
			lift = maxf(lift, get_global_rect().end.y - top - margin + UiScale.dp(4.0))
	_row.offset_bottom = -margin - lift
	_row.offset_top = -margin - lift - UiScale.dp(48.0)


## The chip row, for what must not lie over it.
func row() -> Control:
	return _row


## Starts showing a zone tool, or stops with null.
func bind(zone_tool: ZoneTool) -> void:
	if tool != null and tool.changed.is_connected(_show_mode):
		tool.changed.disconnect(_show_mode)
	tool = zone_tool
	visible = tool != null
	if tool != null:
		tool.changed.connect(_show_mode)
	_show_mode()


func _set_adding(on: bool) -> void:
	if tool != null:
		tool.set_adding(on)


func _show_mode() -> void:
	if add_button == null:
		return
	var adding: bool = tool == null or tool.adding
	add_button.active = adding
	erase_button.active = not adding
	clear_button.disabled = tool == null or tool.cells.is_empty()
	clear_button.reason = "Nothing is picked yet."
	clear_button.badge = &"no" if clear_button.disabled else &""
