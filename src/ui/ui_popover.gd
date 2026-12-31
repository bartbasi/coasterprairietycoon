# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPopover
extends Control
## A small list of rows (48 dp tall, 240 dp wide, UX 7.6) that opens next to a
## button. A tap anywhere else closes it.

signal closed

var rows_box: VBoxContainer
var _card: PanelContainer
var _scroll: ScrollContainer
var _anchor: Rect2


## anchor is the button's rectangle in viewport coordinates. Each row is
## {"label", "icon", "call": Callable, "active": bool, "disabled": bool, "reason": String};
## a row with "note": true is wrapped words and no button.
func _init(anchor: Rect2 = Rect2(), rows: Array[Dictionary] = [], width_dp: float = 240.0) -> void:
	_anchor = anchor
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_card = UiKit.card(UiPal.PAPER, 6.0)
	add_child(_card)
	rows_box = UiKit.vbox(4.0)
	rows_box.custom_minimum_size.x = UiScale.dp(width_dp)
	# A long list scrolls inside the card (see _place).
	_scroll = UiKit.scroll()
	_scroll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_card.add_child(_scroll)
	_scroll.add_child(rows_box)
	for row: Dictionary in rows:
		# A note is words that wrap, not a button: it has nothing to press.
		if bool(row.get("note", false)):
			var note: Label = UiKit.label(str(row.get("label", "")), 14.0, UiPal.INK)
			note.custom_minimum_size.x = UiScale.dp(width_dp - 12.0)
			rows_box.add_child(note)
			continue
		var button: UiButton = UiKit.button(str(row.get("label", "")), UiButton.Look.CHIP, StringName(str(row.get("icon", ""))), width_dp - 12.0, 48.0)
		button.align_left = true
		button.active = bool(row.get("active", false))
		button.disabled = bool(row.get("disabled", false))
		button.reason = str(row.get("reason", ""))
		var call: Callable = row.get("call", Callable())
		button.pressed.connect(func() -> void:
			if call.is_valid():
				call.call()
			close())
		rows_box.add_child(button)
	_scroll.custom_minimum_size = rows_box.get_combined_minimum_size()
	_card.reset_size()


func _ready() -> void:
	_place.call_deferred()
	# It stands by the place its button had. When the window changes shape that
	# place is gone, so it closes (the player taps the button again).
	get_viewport().size_changed.connect(close)


## The park screen calls this when the screen is built again for a new shape.
func relayout() -> void:
	close()


## How tall the list may be inside a safe area: all of it, or what fits (the
## card's padding and a margin are left over). A taller list scrolls.
static func list_height(wanted: float, safe: Rect2) -> float:
	return minf(wanted, maxf(UiScale.dp(96.0), safe.size.y - UiScale.dp(36.0)))


func _place() -> void:
	if not is_inside_tree():
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	# The list is as tall as it needs, up to the safe area. Taller scrolls.
	var wanted: float = rows_box.get_combined_minimum_size().y
	var shown: float = list_height(wanted, safe)
	_scroll.custom_minimum_size = Vector2(rows_box.get_combined_minimum_size().x + (UiScale.dp(10.0) if wanted > shown else 0.0), shown)
	_card.reset_size()
	var pos: Vector2 = Vector2(_anchor.position.x, _anchor.position.y - _card.size.y - UiScale.dp(6.0))
	if pos.y < safe.position.y:
		pos.y = _anchor.end.y + UiScale.dp(6.0)
	pos.x = clampf(pos.x, safe.position.x, maxf(safe.position.x, safe.end.x - _card.size.x))
	pos.y = clampf(pos.y, safe.position.y, maxf(safe.position.y, safe.end.y - _card.size.y))
	_card.position = pos


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed:
		if not _card.get_global_rect().has_point(button.global_position):
			close()
		accept_event()
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()
