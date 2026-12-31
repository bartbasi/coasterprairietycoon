# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiModal
extends Control
## A card in the middle of the screen over a dimmed backdrop. Anything under it
## is blocked. A tap on the backdrop closes it when `tap_outside_closes` is on.

signal closed

var tap_outside_closes: bool = true
var card: PanelContainer
var body: VBoxContainer
var _backdrop: Control
var _max_dp: float
## When above 0 the card is this tall (cut to the screen) and a scroll list in
## it can expand. Zero lets the card be as tall as its content.
var fill_height_dp: float = 0.0
## A card with buttons on a tall screen sits wholly below the hinge band (UX 2.6)
## when it has the room, else wholly above it. Off by default: a card in the
## middle of the screen is allowed over the band.
var avoid_hinge: bool = false
var _wrapped: bool = false


var _settling: bool = false
## True once a frame of layout has run, so card heights can be trusted.
var _laid_out: bool = false


func _init(max_width_dp: float = 520.0) -> void:
	UiRescale.stamp(self)
	_max_dp = max_width_dp
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop = ColorRect.new()
	(_backdrop as ColorRect).color = UiPal.SHADE
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	card = UiKit.card(UiPal.PAPER, 16.0)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(card)
	body = UiKit.vbox(10.0)
	card.add_child(body)


func _ready() -> void:
	_fit()
	_settle()


## The window changed shape while the card was up: every length in it is from the
## old scale. They are scaled to the new one, and the card is fitted again, with
## its scroll place, open tab and typed text as they were.
func relayout() -> void:
	if not UiRescale.again(self):
		return
	if is_inside_tree():
		_fit()
		_settle()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()
		_settle()


## Text wraps by the width it is given, so the card's real height is only known
## after a frame of layout. Sizing it at once leaves a tall card with a blank
## bottom. One frame later the card shrinks to its content.
func _settle() -> void:
	if _settling or not is_inside_tree():
		return
	_settling = true
	await get_tree().process_frame
	_settling = false
	_laid_out = true
	if is_inside_tree():
		_fit()


func _fit() -> void:
	if not is_inside_tree():
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var width: float = minf(UiScale.dp(_max_dp), safe.size.x - UiScale.dp(16.0))
	card.custom_minimum_size.x = width
	card.size.x = width
	var room: float = safe.size.y - UiScale.dp(16.0)
	if fill_height_dp > 0.0:
		card.custom_minimum_size.y = minf(room, UiScale.dp(fill_height_dp))
	if _laid_out:
		_scroll_if_tall(room)
	card.size = Vector2(width, 0.0)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	card.position = safe.position + (safe.size - card.size) * 0.5
	if avoid_hinge:
		_clear_of_hinge(safe, UiScale.size_dp(get_viewport()))


## Moves the card out of the hinge band, below it when it fits, else above.
## A card too tall for either side keeps its buttons out of the band: an empty
## stretch goes between two of its rows, and the band falls in that.
func _clear_of_hinge(safe: Rect2, screen_dp: Vector2) -> void:
	_drop_hinge_gap()
	if not UiScale.has_hinge_band(screen_dp):
		return
	var band: Vector2 = UiScale.hinge_band(screen_dp.y)
	var gap: float = UiScale.dp(2.0)
	var below: float = UiScale.dp(band.y) + gap
	var above: float = UiScale.dp(band.x) - gap
	if card.position.y + card.size.y <= above or card.position.y >= below:
		return
	# The edge keeps the margin every other card keeps (8 dp). Only when no side
	# has that much room does the card come closer to the edge.
	var margin: float = UiScale.dp(8.0)
	if safe.end.y - margin - below >= card.size.y:
		card.position.y = below
	elif above - (safe.position.y + margin) >= card.size.y:
		card.position.y = above - card.size.y
	elif safe.end.y - below >= card.size.y:
		card.position.y = below
	elif above - safe.position.y >= card.size.y:
		card.position.y = above - card.size.y
	elif _laid_out and not _wrapped:
		_gap_over_band(safe, band)


## The empty stretch of a card that stands across the hinge band, or null.
var _hinge_gap: Control = null


func _drop_hinge_gap() -> void:
	if _hinge_gap != null and is_instance_valid(_hinge_gap):
		body.remove_child(_hinge_gap)
		_hinge_gap.free()
		card.size = Vector2(card.size.x, 0.0)
	_hinge_gap = null


## Puts an empty stretch the height of the band between two rows of the card,
## where the card's own height lets the band fall in it, and the card stands
## closest to the middle of the screen. Rows stay whole. Heights come from the
## rows' minimum sizes, so the layout of the moment before does not matter.
func _gap_over_band(safe: Rect2, band: Vector2) -> void:
	var rows: Array[Control] = []
	for child: Node in body.get_children():
		var row: Control = child as Control
		if row != null and row.visible:
			rows.append(row)
	if rows.size() < 2:
		return
	var sep: float = float(body.get_theme_constant(&"separation"))
	var panel: StyleBox = card.get_theme_stylebox(&"panel")
	var edge_top: float = panel.get_margin(SIDE_TOP) if panel != null else 0.0
	var height: float = body.get_combined_minimum_size().y + edge_top + (panel.get_margin(SIDE_BOTTOM) if panel != null else 0.0)
	var pad: float = UiScale.dp(4.0)
	var gap_h: float = UiScale.dp(band.y - band.x) + pad * 2.0
	var margin: float = UiScale.dp(8.0)
	var middle: float = safe.position.y + (safe.size.y - height - gap_h) * 0.5
	var band_top: float = UiScale.dp(band.x)
	var best: int = -1
	var best_top: float = 0.0
	var seen: float = edge_top
	for i: int in rows.size() - 1:
		seen += rows[i].get_combined_minimum_size().y
		# The empty stretch starts where row i ends and lasts the gap and two
		# separations: the band sits pad under its start.
		var top: float = band_top - pad - seen
		var fits: bool = top >= safe.position.y + margin - 1.0 and top + height + gap_h <= safe.end.y - margin + 1.0
		if fits and (best < 0 or absf(top - middle) < absf(best_top - middle)):
			best = i
			best_top = top
		seen += sep
	if best < 0:
		return
	_hinge_gap = Control.new()
	_hinge_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hinge_gap.custom_minimum_size.y = gap_h - sep
	body.add_child(_hinge_gap)
	body.move_child(_hinge_gap, rows[best].get_index() + 1)
	card.size = Vector2(card.size.x, 0.0)
	card.position.y = best_top


var _closed_once: bool = false


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		if tap_outside_closes and not card.get_global_rect().has_point(button.global_position):
			close()
		accept_event()
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()


func close() -> void:
	if _closed_once:
		return
	_closed_once = true
	closed.emit()
	queue_free()


## A title row with a close button (48 by 48, top right).
func add_title(text: String, with_close: bool = true) -> void:
	var row: HBoxContainer = UiKit.hbox(8.0)
	var title_label: Label = UiKit.title(text)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_label)
	if with_close:
		var close_button: UiButton = UiKit.button("", UiButton.Look.NORMAL, &"close", 48.0, 48.0)
		close_button.pressed.connect(close)
		row.add_child(close_button)
	body.add_child(row)


## A card taller than the screen puts its content in a scroll list, so every
## button can still be reached.
func _scroll_if_tall(room: float) -> void:
	if _wrapped:
		# The screen changed shape: the list is as tall as its content, up to the room.
		for child: Node in card.get_children():
			var scroller_now: ScrollContainer = child as ScrollContainer
			if scroller_now != null:
				scroller_now.custom_minimum_size.y = minf(room - UiScale.dp(40.0), body.get_combined_minimum_size().y)
		return
	var need: float = card.get_combined_minimum_size().y
	if need <= room:
		return
	_wrapped = true
	var scroller: ScrollContainer = UiKit.scroll()
	scroller.custom_minimum_size.y = room - UiScale.dp(40.0)
	card.remove_child(body)
	card.add_child(scroller)
	scroller.add_child(body)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
