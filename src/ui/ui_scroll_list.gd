# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiScrollList
extends ScrollContainer
## The one way every list in the app scrolls by touch or by a dragged mouse.
## The list watches the pointer itself, before any control under it sees the
## event, so it does not matter what the finger lands on: a button, a card, a
## label or a gap. Once the finger leaves the dead zone along a way this list
## can scroll, the list follows it, and the press of a button under it is dropped.
## What is wanted of a list, and how this file does it:
## - A nested list takes the way it can still scroll (a sideways row takes
##   sideways, the page takes up and down). A list at its end in the finger's way
##   lets the outer list have the drag.
## - The finger's way is read from where the finger is, not from what was added
##   up. At either end the list stays put and the finger's way starts again from
##   there, so the list never keeps a drag it could not use.
## - Rows may be cleared and made again, the page may grow, the panel may refresh:
##   none of this is held by a row.
## - Lifting a moving finger lets the list glide on. A touch stops the glide and
##   is not a tap.
## - If the hit test (top_at) finds nothing at all where the finger is, the
##   engine's own touch scrolling is given back to the list for that touch. A
##   failed hit test must never leave a player with no scrolling.
## Controls that keep a drag for themselves join the group KEEPS. A control that
## takes sideways drags and gives the page the up and down ones (a slider, a chart)
## joins KEEPS_SIDEWAYS. The wheel is left to the engine.

const DEADZONE_DP: float = 8.0
## A drag counts as mostly up and down when it is this much longer that way.
const VERTICAL_BIAS: float = 1.2
## The glide slows by this much a second (the speed falls to 1/e in 1/DECAY s).
const GLIDE_DECAY: float = 3.0
const GLIDE_STOP_PX_S: float = 24.0
const FLICK_MIN_PX_S: float = 180.0
## No glide is faster than this, in dp a second.
const GLIDE_MAX_DP_S: float = 4000.0
## Events can come in a bunch: no two count as nearer in time than this.
const MIN_STEP_S: float = 0.008
## A finger that rests this long before it lifts leaves no glide.
const REST_MS: int = 90
const MOUSE_ID: int = 1000
const KEEPS: StringName = &"keeps_drag"
const KEEPS_SIDEWAYS: StringName = &"keeps_drag_sideways"
## The engine's own dead zone, for the touches it scrolls (see the file header).
const NATIVE_DEADZONE: int = 0
const OFF_DEADZONE: int = 1_000_000

static var _all: Array[UiScrollList] = []
## The frame in which a touch stopped a glide; a button pressed in that frame is no tap.
static var glide_stopped_frame: int = -1
## How many drags lists have taken so far. A control that kept the number from its
## press knows at the lift that a list had the drag in between.
static var drags_taken: int = 0

var _id: int = -1
var _pending: bool = false
var _owning: bool = false
## The finger the engine scrolls with (the hit test found nothing), or -1.
var _native_id: int = -1
var _sideways_only: bool = false
var _vertical: bool = true
var _press_at: Vector2 = Vector2.ZERO
var _anchor_at: Vector2 = Vector2.ZERO
var _anchor_val: Vector2 = Vector2.ZERO
var _last_at: Vector2 = Vector2.ZERO
var _last_ms: int = 0
var _speed: Vector2 = Vector2.ZERO
var _glide: Vector2 = Vector2.ZERO
var _glide_val: Vector2 = Vector2.ZERO
## Where the glide put the list last. A list somewhere else was moved by something
## else (a page that scrolled itself to a row): the glide gives way.
var _put_at: Vector2 = Vector2.ZERO


func _init() -> void:
	# The engine's own touch scrolling would move the list a second time.
	scroll_deadzone = OFF_DEADZONE
	set_process(false)


func _enter_tree() -> void:
	_all.append(self)
	gui_input.connect(_hold_touch)


func _exit_tree() -> void:
	_all.erase(self)
	gui_input.disconnect(_hold_touch)
	_cancel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_cancel()
	elif what == NOTIFICATION_DISABLED or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel()


## True while the list is gliding after a flick.
func is_gliding() -> bool:
	return _glide != Vector2.ZERO


## True while a list in this panel, or one the panel is in, has a finger on it or
## glides on. A panel that rebuilds its rows when something changed waits for this to
## end, as it waits for a held button: a list freed under a finger would lose the drag.
## Lists elsewhere on the screen do not count.
static func touched(panel: Node) -> bool:
	for list: UiScrollList in _all:
		if not (list._pending or list._owning or list.is_native() or list.is_gliding()):
			continue
		if list == panel or list.is_ancestor_of(panel) or panel.is_ancestor_of(list):
			return true
	return false


## True while this list follows a finger.
func is_dragged() -> bool:
	return _owning


## True while the engine's own scrolling has a finger on this list.
func is_native() -> bool:
	return _native_id >= 0


func _cancel() -> void:
	_pending = false
	_owning = false
	_end_native()
	_glide = Vector2.ZERO
	set_process(false)


func _end_native() -> void:
	_native_id = -1
	scroll_deadzone = OFF_DEADZONE


func _hold_touch(event: InputEvent) -> void:
	if _native_id < 0 and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		accept_event()


# The pointer ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# A list under a hidden page is cut off by top_at, which looks at every parent.
	if not visible:
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if touch.canceled:
			# The system took the touch back (a palm, a gesture): no glide.
			if touch.index == _id:
				_pending = false
				_owning = false
			if touch.index == _native_id:
				_end_native()
		elif touch.pressed:
			_down(touch.index, touch.position)
		else:
			_up(touch.index)
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		_move(drag.index, drag.position)
		return
	# A mouse that is a touch in disguise is the touch above.
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		var finger: bool = click.device == InputEvent.DEVICE_ID_EMULATION
		if click.pressed:
			# The scroll bars are the mouse's. A finger that lands on one drags the
			# list like anywhere else, and the bar must not take the touch's mouse twin
			# (that one comes first) and turn it into a page jump.
			_bars_take(not finger)
		if not finger:
			if click.pressed:
				_down(MOUSE_ID, click.position)
			else:
				_up(MOUSE_ID)
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and motion.device != InputEvent.DEVICE_ID_EMULATION and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_move(MOUSE_ID, motion.position)


func _down(id: int, at: Vector2) -> void:
	# A finger that is following stays the one. A finger that has only touched down
	# gives way to a newer one (a palm that came first).
	if _owning and id != _id:
		return
	if not get_global_rect().has_point(at):
		# A finger that lands elsewhere leaves this list's finger alone.
		if id == _id:
			_pending = false
			_owning = false
		return
	_pending = false
	_owning = false
	var top: Control = top_at(_top_node(), at)
	if top == null:
		# Nothing was found where the finger is, although it is on this list.
		# The engine scrolls this touch.
		_native_id = id
		scroll_deadzone = NATIVE_DEADZONE
		return
	if not (top == self or is_ancestor_of(top)):
		return
	# The mouse on the list's own scroll bar keeps its press: the bar is the mouse's.
	if id == MOUSE_ID and (_on_bar(get_v_scroll_bar(), at) or _on_bar(get_h_scroll_bar(), at)):
		return
	var keeps: int = _keeps(top)
	if is_gliding():
		_glide = Vector2.ZERO
		set_process(false)
		glide_stopped_frame = Engine.get_process_frames()
		UiButton.drop_held()
	if keeps == 1:
		return
	_sideways_only = keeps == 2
	_pending = true
	_id = id
	_press_at = at
	_last_at = at
	_last_ms = Time.get_ticks_msec()
	_speed = Vector2.ZERO


func _bars_take(mouse: bool) -> void:
	var filter: Control.MouseFilter = Control.MOUSE_FILTER_STOP if mouse else Control.MOUSE_FILTER_IGNORE
	get_v_scroll_bar().mouse_filter = filter
	get_h_scroll_bar().mouse_filter = filter


func _on_bar(bar: ScrollBar, at: Vector2) -> bool:
	return bar.visible and bar.get_global_rect().has_point(at)


func _move(id: int, at: Vector2) -> void:
	if not _pending or id != _id:
		return
	if not _owning:
		var pulled: Vector2 = at - _press_at
		if maxf(absf(pulled.x), absf(pulled.y)) < UiScale.dp(DEADZONE_DP):
			return
		var up_down: bool = absf(pulled.y) >= absf(pulled.x)
		if _sideways_only and absf(pulled.y) <= absf(pulled.x) * VERTICAL_BIAS:
			_pending = false
			return
		# Forward is the way the list moves on: the finger goes up or to the left.
		var way: int = 1 if (pulled.y if up_down else pulled.x) < 0.0 else -1
		if not can_scroll(up_down, way) or _inner_takes(up_down, way):
			_pending = false
			return
		_owning = true
		drags_taken += 1
		_vertical = up_down
		_anchor_at = _press_at
		_anchor_val = Vector2(scroll_horizontal, scroll_vertical)
		UiButton.drop_held()
	_follow(at)
	var now: int = Time.get_ticks_msec()
	var dt: float = maxf(MIN_STEP_S, float(now - _last_ms) / 1000.0)
	_speed = _speed.lerp((at - _last_at) / dt, 0.4)
	_last_at = at
	_last_ms = now
	var port: Viewport = get_viewport()
	if port != null:
		port.set_input_as_handled()


func _up(id: int) -> void:
	if id == _native_id:
		_end_native()
	if id != _id:
		return
	var was_owning: bool = _owning
	_pending = false
	_owning = false
	if not was_owning:
		return
	if Time.get_ticks_msec() - _last_ms > REST_MS:
		return
	var along: float = -(_speed.y if _vertical else _speed.x)
	var cap: float = UiScale.dp(GLIDE_MAX_DP_S)
	along = clampf(along, -cap, cap)
	if absf(along) < FLICK_MIN_PX_S:
		return
	_glide = Vector2(0.0, along) if _vertical else Vector2(along, 0.0)
	_glide_val = Vector2(scroll_horizontal, scroll_vertical)
	_put_at = _glide_val
	set_process(true)


## The list goes where the finger is. Where the list ends, the way it was moved
## starts again from there.
func _follow(at: Vector2) -> void:
	var axis: int = 1 if _vertical else 0
	var want: float = _anchor_val[axis] - (at[axis] - _anchor_at[axis])
	var got: float = clampf(want, 0.0, maxf(0.0, span(_vertical)))
	if absf(got - want) > 0.01:
		_anchor_val[axis] = got
		_anchor_at[axis] = at[axis]
	_put(_vertical, got)


func _process(delta: float) -> void:
	if _glide == Vector2.ZERO:
		set_process(false)
		return
	if Vector2(scroll_horizontal, scroll_vertical) != _put_at:
		_glide = Vector2.ZERO
		set_process(false)
		return
	var axis: int = 1 if _vertical else 0
	_glide *= exp(-GLIDE_DECAY * delta)
	var before: float = _glide_val[axis]
	var want: float = before + _glide[axis] * delta
	var got: float = clampf(want, 0.0, maxf(0.0, span(_vertical)))
	_glide_val[axis] = got
	_put(_vertical, got)
	_put_at = Vector2(scroll_horizontal, scroll_vertical)
	if got != want or absf(_glide[axis]) < GLIDE_STOP_PX_S:
		_glide = Vector2.ZERO
		set_process(false)


func _put(vertical: bool, value: float) -> void:
	if vertical:
		scroll_vertical = roundi(value)
	else:
		scroll_horizontal = roundi(value)


# Which list ----------------------------------------------------------------------

## True when the list is allowed to scroll that way and has room to. With a way
## (1 on, -1 back) the list must also have room left in that way: a list at its
## end lets an outer list have a drag that goes on.
func can_scroll(vertical: bool, way: int = 0) -> bool:
	var mode: ScrollContainer.ScrollMode = vertical_scroll_mode if vertical else horizontal_scroll_mode
	var room: float = span(vertical)
	if mode == ScrollContainer.SCROLL_MODE_DISABLED or room <= 0.0:
		return false
	var at: float = float(scroll_vertical if vertical else scroll_horizontal)
	if way > 0:
		return at < room - 0.5
	if way < 0:
		return at > 0.5
	return true


## How far the list can be scrolled that way, in pixels.
func span(vertical: bool) -> float:
	var bar: ScrollBar = get_v_scroll_bar() if vertical else get_h_scroll_bar()
	return bar.max_value - bar.page


## A list inside this one that has the same finger, and can use this way.
func _inner_takes(vertical: bool, way: int) -> bool:
	for other: UiScrollList in _all:
		if other != self and other._pending and other._id == _id and other.can_scroll(vertical, way) and is_ancestor_of(other):
			return true
	return false


## 0 when the control under the finger lets the list have the drag, 1 when it
## keeps every drag, 2 when it keeps the sideways ones.
func _keeps(top: Control) -> int:
	var node: Node = top
	var kind: int = 0
	while node != null and node != self:
		if node.is_in_group(KEEPS) or node is LineEdit or node is TextEdit:
			return 1
		if node.is_in_group(KEEPS_SIDEWAYS):
			kind = 2
		node = node.get_parent()
	return kind


## The top of the tree this list is in (the window, in the app).
func _top_node() -> Node:
	var node: Node = self
	while node.get_parent() != null:
		node = node.get_parent()
	return node


## The control that gets a touch at a point, as the engine would find it: the
## last drawn control that takes the mouse, in the highest canvas layer, with every
## clipping list around it respected. Hidden controls and hidden canvas layers
## are skipped. Plain nodes are walked through (the app is window, Main, shell);
## 3D nodes and sub viewports are not.
static func top_at(node: Node, at: Vector2) -> Control:
	var best: Array = [null, -2147483648]
	_scan(node, at, Rect2(-1e7, -1e7, 2e7, 2e7), 0, best)
	return best[0] as Control


static func _scan(node: Node, at: Vector2, cut: Rect2, layer: int, best: Array) -> void:
	if node is Node3D or node is SubViewport:
		return
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return
	var here: int = layer
	var canvas: CanvasLayer = node as CanvasLayer
	if canvas != null:
		if not canvas.visible:
			return
		here = canvas.layer
	var control: Control = node as Control
	var inside: Rect2 = cut
	if control != null:
		if control.clip_contents:
			inside = cut.intersection(control.get_global_rect())
		if not inside.has_point(at):
			return
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(at) and here >= int(best[1]):
			best[0] = control
			best[1] = here
	for child: Node in node.get_children():
		_scan(child, at, inside, here, best)
