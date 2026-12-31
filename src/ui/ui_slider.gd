# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSlider
extends Control
## A horizontal slider, 0 to 1. The touch area is 48 dp tall over the whole
## track and at least 200 dp wide (UX 1.3).

signal changed(value: float)

var value: float = 0.5:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
var _dragging: bool = false
## The finger has gone far enough sideways to move the knob.
var _committed: bool = false
var _pulled: Vector2 = Vector2.ZERO
var _down_at: Vector2 = Vector2.ZERO
## UiScrollList.drags_taken at the press.
var _drags_before: int = 0


func _init(start: float = 0.5) -> void:
	value = start
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	# A sideways drag moves the knob, an up and down one scrolls the page.
	add_to_group(UiScrollList.KEEPS_SIDEWAYS)
	custom_minimum_size = Vector2(UiScale.dp(200.0), UiScale.dp(48.0))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		# A tap sets the knob when the finger lifts, a drag from the first sideways move.
		if button.pressed:
			_dragging = true
			_committed = false
			_pulled = Vector2.ZERO
			_down_at = button.position
			_drags_before = UiScrollList.drags_taken
		else:
			# A lift only sets the knob for a tap. A page that took the drag
			# (the list sees a mouse first and the slider never gets its moves)
			# leaves the knob where it was. The slider moves with the page, so the
			# place of the lift alone does not tell.
			var page_took: bool = UiScrollList.drags_taken != _drags_before
			if _dragging and not _committed and not page_took and button.position.distance_to(_down_at) < UiScale.dp(UiScrollList.DEADZONE_DP):
				_set_from(button.position.x)
			_dragging = false
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if not _committed:
			_pulled += motion.relative
			if maxf(absf(_pulled.x), absf(_pulled.y)) < UiScale.dp(UiScrollList.DEADZONE_DP):
				return
			if absf(_pulled.y) > absf(_pulled.x) * UiScrollList.VERTICAL_BIAS:
				# The page has this drag.
				_dragging = false
				return
			_committed = true
		_set_from(motion.position.x)
		accept_event()


func _set_from(x: float) -> void:
	var pad: float = UiScale.dp(16.0)
	var v: float = clampf((x - pad) / maxf(1.0, size.x - pad * 2.0), 0.0, 1.0)
	if not is_equal_approx(v, value):
		value = v
		changed.emit(value)


func _draw() -> void:
	var pad: float = UiScale.dp(16.0)
	var mid: float = size.y * 0.5
	var track: Rect2 = Rect2(pad, mid - UiScale.dp(6.0), size.x - pad * 2.0, UiScale.dp(12.0))
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiPal.PAPER_DEEP
	box.set_corner_radius_all(roundi(UiScale.dp(6.0)))
	box.anti_aliasing = true
	draw_style_box(box, track)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = UiPal.SKY
	fill.set_corner_radius_all(roundi(UiScale.dp(6.0)))
	fill.anti_aliasing = true
	draw_style_box(fill, Rect2(track.position, Vector2(maxf(UiScale.dp(12.0), track.size.x * value), track.size.y)))
	var thumb: Vector2 = Vector2(track.position.x + track.size.x * value, mid)
	draw_circle(thumb + Vector2(0.0, UiScale.dp(2.0)), UiScale.dp(15.0), Color(UiPal.INK, 0.25))
	draw_circle(thumb, UiScale.dp(15.0), UiPal.SKY.darkened(0.25))
	draw_circle(thumb, UiScale.dp(12.0), Color.WHITE)
	draw_circle(thumb, UiScale.dp(5.0), UiPal.SKY)
