# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRideView
extends Control
## The ride camera's controls (UX 12), a full screen layer over the park:
## Leave (56 x 56, top corner away from the primary side) and Next seat.
## A one finger drag, a mouse drag or the arrow keys look around. Back and Esc
## leave through close(), which the park screen calls for its top layer. The
## HUD and panels hide while riding and come back on leave.
##
## The ride view itself lives in ParkView (start_ride_view and the rest).

signal closed

## Arrow keys turn the view this many dp a second.
const KEY_LOOK_DP_S: float = 240.0

var view: ParkView
var _leave: UiButton
var _seat: UiButton
var _row: HBoxContainer
var _hidden: Array[CanvasItem] = []
var _closed_once: bool = false
var _drag_index: int = -1
var _mouse_down: bool = false
var _keys_held: bool = false


## Starts riding when added to the tree. Check view.can_ride() first.
func _init(park_view: ParkView = null) -> void:
	view = park_view
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	size = get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	_build_row(UiScale.safe_rect(get_viewport()))
	if view == null:
		return
	view.ride_view_ended.connect(_on_ended)
	_hide_park_controls()
	_seat.visible = view.seat_count() > 1


## Makes the Leave and Next seat buttons for the screen as it is now.
func _build_row(safe: Rect2) -> void:
	if _row != null and is_instance_valid(_row):
		remove_child(_row)
		_row.queue_free()
	var row: HBoxContainer = UiKit.hbox(8.0)
	_row = row
	_leave = UiKit.button("Leave", UiButton.Look.PRIMARY, &"close", 56.0, 56.0)
	_leave.icon_only = true
	_leave.pressed.connect(close)
	_seat = UiKit.button("Next seat", UiButton.Look.NORMAL, &"switch", 120.0, 56.0)
	_seat.pressed.connect(func() -> void:
		if view != null:
			view.next_seat())
	var mirror: bool = UiSettings.mirror
	if mirror:
		row.add_child(_seat)
		row.add_child(_leave)
	else:
		row.add_child(_leave)
		row.add_child(_seat)
	add_child(row)
	var margin: float = UiScale.dp(12.0)
	row.reset_size()
	var w: float = row.get_combined_minimum_size().x
	row.position = Vector2(safe.end.x - w - margin if mirror else safe.position.x + margin, safe.position.y + margin)


## The screen changed shape or size: the buttons are made again at the new
## scale and place (their sizes are pixels from the shape they were built in),
## the layer goes back on top, and any control the screen brought back under it
## is hidden again.
func relayout() -> void:
	if _closed_once or not is_inside_tree():
		return
	size = get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	_build_row(UiScale.safe_rect(get_viewport()))
	var parent: Node = get_parent()
	# A card that lies over the ride camera (the end card, a notice) stays over it
	# and stays visible.
	var over: Array[Control] = []
	if parent != null:
		# Only the screen's layers count: the HUD and the dock, made again by a
		# change of shape, come after this layer too and must stay hidden.
		var others: Array = parent.get("layers") if parent.get("layers") != null else []
		for sibling: Node in parent.get_children():
			if sibling is Control and sibling != self and others.has(sibling) and sibling.get_index() > get_index():
				over.append(sibling as Control)
		parent.move_child(self, -1)
		for card: Control in over:
			parent.move_child(card, -1)
	if view != null:
		_seat.visible = view.seat_count() > 1
	_hide_park_controls(over)


## Leaves the ride view and closes the layer. Safe to call twice.
func close() -> void:
	if _closed_once:
		return
	_closed_once = true
	if view != null and is_instance_valid(view):
		if view.ride_view_ended.is_connected(_on_ended):
			view.ride_view_ended.disconnect(_on_ended)
		view.stop_ride_view()
	for item: CanvasItem in _hidden:
		if is_instance_valid(item):
			item.visible = true
	_hidden.clear()
	closed.emit()
	queue_free()


func _on_ended(_reason: String) -> void:
	close()


## Hides the HUD, panels and anything else drawn over the park, as UX 12
## asks, by hiding the other visible controls under the same parent.
func _hide_park_controls(keep: Array[Control] = []) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	for child: Node in parent.get_children():
		if child == self or not (child is Control) or keep.has(child):
			continue
		var c: Control = child
		if c.visible:
			c.visible = false
			_hidden.append(c)


func _process(delta: float) -> void:
	if view == null or _closed_once:
		return
	if not view.is_riding():
		close()
		return
	_seat.visible = view.seat_count() > 1
	var dir: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir != Vector2.ZERO:
		# Keys turn the view the way a drag the other way would.
		view.ride_look(-dir * KEY_LOOK_DP_S * delta * UiScale.k)
		_keys_held = true
	elif _keys_held:
		_keys_held = false
		view.ride_look_release()


func _gui_input(event: InputEvent) -> void:
	if view == null:
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		# Mouse events made from touches: the touch itself is handled.
		accept_event()
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if touch.pressed and _drag_index < 0:
			_drag_index = touch.index
		elif not touch.pressed and touch.index == _drag_index:
			_drag_index = -1
			view.ride_look_release()
		accept_event()
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		if drag.index == _drag_index:
			view.ride_look(drag.relative)
		accept_event()
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_mouse_down = button.pressed
		if not button.pressed:
			view.ride_look_release()
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		if _mouse_down:
			view.ride_look(motion.relative)
		accept_event()
