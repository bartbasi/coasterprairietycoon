# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiShowOverview
extends Control
## The whole show on one thin line: every firework as a dot, a frame around the
## part the timeline shows, and the playhead. In window mode a drag moves that
## frame, so the timeline scrolls. In scrub mode (the slim preview bar) a drag
## picks a time to jump to. The dots sit on one line per launch pad, or on one
## line for all in scrub mode. Taps and drags come as the mouse, which a touch
## also sends.

## The time under the finger (the middle of the frame in window mode) while a
## drag or a tap goes on.
signal moved(ms: int)
## The finger came up at this time.
signal released(ms: int)

var show_data: Fireworks.Show = null
var pads: PackedInt32Array = PackedInt32Array()
var length_ms: int = 1
var playhead_ms: int = 0
## Window mode: the frame is drawn and a drag moves it.
var show_window: bool = true
var window_from_ms: float = 0.0
var window_to_ms: float = 0.0
## Scrub mode keeps every dot on one line.
var single_row: bool = false
## When above 0, the strip is this thin (dp) and centered, not the whole height.
var line_dp: float = 0.0
var height_dp: float = 28.0:
	set(value):
		height_dp = value
		custom_minimum_size.y = UiScale.dp(value)
		update_minimum_size()

var _down: bool = false
var _grab: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(UiScale.dp(120.0), UiScale.dp(height_dp))


## True while a finger is down on it.
func dragging() -> bool:
	return _down


func set_data(shown: Fireworks.Show, pad_ids: PackedInt32Array, length: int) -> void:
	show_data = shown
	pads = pad_ids
	length_ms = maxi(1, length)
	queue_redraw()


func set_window(from_ms: float, to_ms: float) -> void:
	window_from_ms = from_ms
	window_to_ms = to_ms
	queue_redraw()


func set_playhead(ms: int) -> void:
	playhead_ms = ms
	queue_redraw()


## The drawn strip, a little inside the control.
func strip() -> Rect2:
	var pad: float = UiScale.dp(4.0)
	var side: float = UiScale.dp(6.0)
	if line_dp > 0.0:
		var thin: float = minf(UiScale.dp(line_dp), size.y)
		return Rect2(side, (size.y - thin) * 0.5, maxf(1.0, size.x - side * 2.0), maxf(1.0, thin))
	return Rect2(side, pad, maxf(1.0, size.x - side * 2.0), maxf(1.0, size.y - pad * 2.0))


func x_of(ms: float) -> float:
	var s: Rect2 = strip()
	return s.position.x + s.size.x * clampf(ms / float(length_ms), 0.0, 1.0)


func ms_at(x: float) -> int:
	var s: Rect2 = strip()
	return clampi(roundi((x - s.position.x) / s.size.x * float(length_ms)), 0, length_ms)


## Where a cue's dot sits.
func dot_at(c: Dictionary) -> Vector2:
	var s: Rect2 = strip()
	var rows: int = 1 if single_row else maxi(1, pads.size())
	var row: int = 0 if single_row else maxi(0, pads.find(int(c["pad"])))
	return Vector2(x_of(float(int(c["ms"]))), s.position.y + s.size.y * (float(row) + 0.5) / float(rows))


func _draw() -> void:
	var s: Rect2 = strip()
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = UiPal.PAPER_DEEP
	back.border_color = Color(UiPal.INK, 0.5)
	back.set_border_width_all(maxi(1, roundi(UiScale.dp(1.0))))
	back.set_corner_radius_all(roundi(minf(s.size.y * 0.3, UiScale.dp(6.0))))
	back.anti_aliasing = true
	draw_style_box(back, s)
	if show_data != null:
		var rows: int = 1 if single_row else maxi(1, pads.size())
		var r: float = clampf(s.size.y / float(rows) * 0.36, UiScale.dp(1.5), UiScale.dp(3.5))
		for c: Dictionary in show_data.cues:
			var at: Vector2 = dot_at(c)
			draw_circle(at, r + maxf(1.0, r * 0.35), UiPal.INK)
			draw_circle(at, r, UiShowWords.SWATCH.get(str(c["color"]), Color.WHITE))
	if show_window and window_to_ms > window_from_ms:
		var x0: float = x_of(window_from_ms)
		var x1: float = maxf(x_of(window_to_ms), x0 + UiScale.dp(8.0))
		var frame: Rect2 = Rect2(x0, s.position.y, x1 - x0, s.size.y)
		draw_rect(frame, Color(UiPal.GOLD, 0.3))
		draw_rect(frame, UiPal.INK, false, maxf(2.0, UiScale.dp(2.0)))
	var px: float = x_of(float(playhead_ms))
	draw_line(Vector2(px, s.position.y - UiScale.dp(2.0)), Vector2(px, s.end.y + UiScale.dp(2.0)), UiPal.ORANGE, maxf(2.0, UiScale.dp(2.5)))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_down = true
				_grab = 0.0
				var at: float = float(ms_at(button.position.x))
				if show_window and at >= window_from_ms and at <= window_to_ms:
					# A press inside the frame keeps its place under the finger.
					_grab = at - (window_from_ms + window_to_ms) * 0.5
				moved.emit(roundi(at - _grab))
			elif _down:
				_down = false
				released.emit(roundi(float(ms_at(button.position.x)) - _grab))
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		if _down:
			moved.emit(roundi(float(ms_at(motion.position.x)) - _grab))
		accept_event()
