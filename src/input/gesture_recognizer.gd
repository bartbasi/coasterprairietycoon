# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GestureRecognizer
extends RefCounted
## Turns touch, mouse and key events into gestures (UX 2.2 to 2.4,
## ARCHITECTURE 12). It keeps only the state of the fingers and buttons that are
## down. Time comes in as an argument so tests can drive it.
##
## feed() takes every input event and returns the gestures it finished.
## poll() must be called every frame: the long press fires from there.

const TAP_SLOP_DP: float = 8.0
const LONG_PRESS_MS: int = 450
const PINCH_LOCK_DP: float = 24.0
const TWIST_LOCK_DEG: float = 20.0
const TWIST_FIRST_STEP_DEG: float = 30.0
const TWIST_NEXT_STEP_DEG: float = 90.0
const TWO_FINGER_PAN_DP: float = 8.0
const WHEEL_FACTOR: float = 1.2
## The mouse's left button acts as this finger.
const MOUSE_POINTER: int = 1000
## Velocity is measured over the moves of this last stretch of time.
const VELOCITY_WINDOW_MS: int = 100

enum Mode { NONE, ONE, TWO, WAIT_ALL_UP }
enum Lock { NONE, PINCH, TWIST }

## Viewport units per dp. ToolHost sets it from the screen.
var px_per_dp: float = 1.0

var _mode: Mode = Mode.NONE
## Pointers down, in the order they landed.
var _ids: PackedInt32Array = PackedInt32Array()
var _pos: PackedVector2Array = PackedVector2Array()

# One pointer.
var _start_pos: Vector2 = Vector2.ZERO
var _start_ms: int = 0
var _dragging: bool = false
var _long_fired: bool = false
var _from_mouse: bool = false
var _samples_pos: PackedVector2Array = PackedVector2Array()
var _samples_ms: PackedInt32Array = PackedInt32Array()

# Two fingers.
var _lock: Lock = Lock.NONE
var _two_start_dist: float = 1.0
var _two_last_dist: float = 1.0
var _two_start_mid: Vector2 = Vector2.ZERO
var _two_last_mid: Vector2 = Vector2.ZERO
var _two_last_angle: float = 0.0
var _two_turned_deg: float = 0.0
var _two_steps_done: int = 0
var _two_panning: bool = false

# Right or middle mouse pan.
var _pan_button: int = 0
var _pan_start: Vector2 = Vector2.ZERO
var _pan_last: Vector2 = Vector2.ZERO
var _pan_moving: bool = false


## True while a one finger or left mouse drag is running.
func is_dragging() -> bool:
	return _mode == Mode.ONE and _dragging


## Where the dragging pointer is now.
func drag_position() -> Vector2:
	if _ids.is_empty():
		return Vector2.ZERO
	return _pos[0]


## True while any finger or mouse button is down.
func is_busy() -> bool:
	return _mode != Mode.NONE or _pan_button != 0


## Drops everything in progress, for example when the window changes size.
## A running drag reports DRAG_CANCEL. Fingers still down are ignored until
## they all lift.
func cancel() -> Array[Gesture]:
	var out: Array[Gesture] = []
	if _mode == Mode.ONE and _dragging:
		var g: Gesture = Gesture.make(Gesture.Kind.DRAG_CANCEL, _pos[0] if not _pos.is_empty() else Vector2.ZERO)
		g.mouse = _from_mouse
		out.append(g)
	if _mode != Mode.NONE:
		_mode = Mode.WAIT_ALL_UP
	_dragging = false
	_pan_button = 0
	_pan_moving = false
	return out


## Forgets every finger and button, as when the window loses focus and their
## release events may never come. Returns the DRAG_CANCEL for a running drag.
func reset() -> Array[Gesture]:
	var out: Array[Gesture] = cancel()
	_mode = Mode.NONE
	_ids.clear()
	_pos.clear()
	_long_fired = false
	_lock = Lock.NONE
	_two_panning = false
	_samples_pos.clear()
	_samples_ms.clear()
	return out


func feed(event: InputEvent, now_ms: int) -> Array[Gesture]:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		# Mouse events made from touches. The touch itself is handled.
		return []
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			return _pointer_down(touch.index, touch.position, now_ms, false)
		return _pointer_up(touch.index, touch.position, now_ms, touch.canceled)
	if event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		return _pointer_move(drag.index, drag.position, now_ms)
	if event is InputEventMouseButton:
		return _mouse_button(event as InputEventMouseButton, now_ms)
	if event is InputEventMouseMotion:
		return _mouse_motion(event as InputEventMouseMotion, now_ms)
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if key_event.echo:
			return []
		var g: Gesture = Gesture.make(Gesture.Kind.KEY, Vector2.ZERO)
		g.key = key_event
		return [g]
	return []


## Fires the long press once the finger has been still long enough.
func poll(now_ms: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	if _mode == Mode.ONE and not _dragging and not _long_fired and now_ms - _start_ms >= LONG_PRESS_MS:
		_long_fired = true
		var g: Gesture = Gesture.make(Gesture.Kind.LONG_PRESS, _start_pos)
		g.mouse = _from_mouse
		out.append(g)
	return out


func _slop() -> float:
	return TAP_SLOP_DP * px_per_dp


func _index_of(id: int) -> int:
	for i: int in _ids.size():
		if _ids[i] == id:
			return i
	return -1


func _pointer_down(id: int, at: Vector2, now_ms: int, mouse: bool) -> Array[Gesture]:
	var out: Array[Gesture] = []
	if _index_of(id) >= 0:
		return out
	_ids.append(id)
	_pos.append(at)
	match _mode:
		Mode.NONE:
			_mode = Mode.ONE
			_start_pos = at
			_start_ms = now_ms
			_dragging = false
			_long_fired = false
			_from_mouse = mouse
			_samples_pos = PackedVector2Array([at])
			_samples_ms = PackedInt32Array([now_ms])
		Mode.ONE:
			# A second finger: the stroke in progress is dropped, the gesture
			# becomes a camera gesture (UX 2.3).
			if _dragging:
				var g: Gesture = Gesture.make(Gesture.Kind.DRAG_CANCEL, _pos[0])
				g.mouse = _from_mouse
				out.append(g)
			_dragging = false
			_start_two()
		_:
			pass
	return out


func _start_two() -> void:
	_mode = Mode.TWO
	_lock = Lock.NONE
	var a: Vector2 = _pos[0]
	var b: Vector2 = _pos[1]
	_two_start_dist = maxf(a.distance_to(b), 1.0)
	_two_last_dist = _two_start_dist
	_two_start_mid = (a + b) * 0.5
	_two_last_mid = _two_start_mid
	_two_last_angle = (b - a).angle()
	_two_turned_deg = 0.0
	_two_steps_done = 0
	_two_panning = false


func _pointer_move(id: int, at: Vector2, now_ms: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	var i: int = _index_of(id)
	if i < 0:
		return out
	_pos[i] = at
	match _mode:
		Mode.ONE:
			if i != 0:
				return out
			_samples_pos.append(at)
			_samples_ms.append(now_ms)
			_trim_samples(now_ms)
			if not _dragging:
				if at.distance_to(_start_pos) < _slop():
					return out
				_dragging = true
				var start: Gesture = Gesture.make(Gesture.Kind.DRAG_START, _start_pos)
				start.mouse = _from_mouse
				out.append(start)
				var first: Gesture = Gesture.make(Gesture.Kind.DRAG_MOVE, at)
				first.start_pos = _start_pos
				first.delta = at - _start_pos
				first.mouse = _from_mouse
				out.append(first)
				return out
			var move: Gesture = Gesture.make(Gesture.Kind.DRAG_MOVE, at)
			move.start_pos = _start_pos
			move.delta = at - _samples_pos[_samples_pos.size() - 2]
			move.mouse = _from_mouse
			out.append(move)
		Mode.TWO:
			if i > 1:
				return out
			out.append_array(_two_moved())
		_:
			pass
	return out


func _two_moved() -> Array[Gesture]:
	var out: Array[Gesture] = []
	var a: Vector2 = _pos[0]
	var b: Vector2 = _pos[1]
	var dist: float = maxf(a.distance_to(b), 1.0)
	var mid: Vector2 = (a + b) * 0.5
	var angle: float = (b - a).angle()
	_two_turned_deg += rad_to_deg(angle_difference(_two_last_angle, angle))
	_two_last_angle = angle

	# Pan by the midpoint, once it has moved past the slop.
	if not _two_panning and mid.distance_to(_two_start_mid) >= TWO_FINGER_PAN_DP * px_per_dp:
		_two_panning = true
		_two_last_mid = _two_start_mid
	if _two_panning and mid != _two_last_mid:
		var pan: Gesture = Gesture.make(Gesture.Kind.PAN, mid)
		pan.delta = mid - _two_last_mid
		out.append(pan)
		_two_last_mid = mid

	if _lock == Lock.NONE:
		if absf(dist - _two_start_dist) >= PINCH_LOCK_DP * px_per_dp:
			_lock = Lock.PINCH
			_two_last_dist = _two_start_dist
		elif absf(_two_turned_deg) >= TWIST_LOCK_DEG:
			_lock = Lock.TWIST
	if _lock == Lock.PINCH and not is_equal_approx(dist, _two_last_dist):
		var zoom: Gesture = Gesture.make(Gesture.Kind.ZOOM, mid)
		zoom.factor = dist / _two_last_dist
		out.append(zoom)
		_two_last_dist = dist
	elif _lock == Lock.TWIST:
		var turned: float = absf(_two_turned_deg)
		var total: int = 0
		if turned >= TWIST_FIRST_STEP_DEG:
			total = 1 + int((turned - TWIST_FIRST_STEP_DEG) / TWIST_NEXT_STEP_DEG)
		var signed_total: int = total if _two_turned_deg >= 0.0 else -total
		if signed_total != _two_steps_done:
			var twist: Gesture = Gesture.make(Gesture.Kind.TWIST, mid)
			twist.steps = signed_total - _two_steps_done
			out.append(twist)
			_two_steps_done = signed_total
	return out


func _pointer_up(id: int, at: Vector2, now_ms: int, canceled: bool) -> Array[Gesture]:
	var out: Array[Gesture] = []
	var i: int = _index_of(id)
	if i < 0:
		return out
	_pos[i] = at
	match _mode:
		Mode.ONE:
			if canceled:
				if _dragging:
					var c: Gesture = Gesture.make(Gesture.Kind.DRAG_CANCEL, at)
					c.mouse = _from_mouse
					out.append(c)
			elif _dragging:
				_samples_pos.append(at)
				_samples_ms.append(now_ms)
				_trim_samples(now_ms)
				var end: Gesture = Gesture.make(Gesture.Kind.DRAG_END, at)
				end.start_pos = _start_pos
				end.velocity = _velocity()
				end.mouse = _from_mouse
				out.append(end)
			elif not _long_fired:
				var kind: Gesture.Kind = Gesture.Kind.TAP if now_ms - _start_ms < LONG_PRESS_MS else Gesture.Kind.LONG_PRESS
				var tap: Gesture = Gesture.make(kind, _start_pos)
				tap.mouse = _from_mouse
				out.append(tap)
			_dragging = false
			_mode = Mode.NONE
		Mode.TWO:
			_mode = Mode.WAIT_ALL_UP
		_:
			pass
	_ids.remove_at(i)
	_pos.remove_at(i)
	if _ids.is_empty():
		_mode = Mode.NONE
	return out


func _trim_samples(now_ms: int) -> void:
	while _samples_ms.size() > 2 and now_ms - _samples_ms[0] > VELOCITY_WINDOW_MS:
		_samples_ms.remove_at(0)
		_samples_pos.remove_at(0)


func _velocity() -> Vector2:
	var n: int = _samples_ms.size()
	if n < 2:
		return Vector2.ZERO
	var ms: int = _samples_ms[n - 1] - _samples_ms[0]
	if ms <= 0:
		return Vector2.ZERO
	return (_samples_pos[n - 1] - _samples_pos[0]) * (1000.0 / ms)


func _mouse_button(event: InputEventMouseButton, now_ms: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				return _pointer_down(MOUSE_POINTER, event.position, now_ms, true)
			return _pointer_up(MOUSE_POINTER, event.position, now_ms, false)
		MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				if _pan_button == 0:
					_pan_button = event.button_index
					_pan_start = event.position
					_pan_last = event.position
					_pan_moving = false
			elif event.button_index == _pan_button:
				if not _pan_moving and event.button_index == MOUSE_BUTTON_RIGHT:
					var g: Gesture = Gesture.make(Gesture.Kind.SECONDARY_CLICK, event.position)
					g.mouse = true
					out.append(g)
				_pan_button = 0
				_pan_moving = false
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				var notches: float = event.factor if event.factor > 0.0 else 1.0
				var zoom: Gesture = Gesture.make(Gesture.Kind.ZOOM, event.position)
				zoom.factor = pow(WHEEL_FACTOR, notches)
				if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					zoom.factor = 1.0 / zoom.factor
				zoom.mouse = true
				out.append(zoom)
		_:
			pass
	return out


func _mouse_motion(event: InputEventMouseMotion, now_ms: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	if _pan_button != 0:
		if not _pan_moving and event.position.distance_to(_pan_start) >= _slop():
			_pan_moving = true
		if _pan_moving:
			var pan: Gesture = Gesture.make(Gesture.Kind.PAN, event.position)
			pan.delta = event.position - _pan_last
			pan.mouse = true
			out.append(pan)
			_pan_last = event.position
	if _index_of(MOUSE_POINTER) >= 0:
		out.append_array(_pointer_move(MOUSE_POINTER, event.position, now_ms))
	return out
