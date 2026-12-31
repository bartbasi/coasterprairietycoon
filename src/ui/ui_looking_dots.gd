# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiLookingDots
extends Control
## Three dots that light up in turn beside "The engineer is looking at it", so
## the wait shows movement. With reduced motion all three stay lit. The words
## carry the meaning, the dots only show that work goes on.

const DOT_DP: float = 4.0
const GAP_DP: float = 6.0
const BEAT_S: float = 0.35

var _time: float = 0.0
var _lit: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(UiScale.dp(DOT_DP * 6.0 + GAP_DP * 2.0), UiScale.dp(DOT_DP * 2.0 + 2.0))
	set_process(not UiSettings.reduce_motion)


## Which dot is lit now: 0 to 2, or -1 when all are (reduced motion).
func lit() -> int:
	return -1 if UiSettings.reduce_motion else _lit


func _process(delta: float) -> void:
	_time += delta
	var now: int = int(_time / BEAT_S) % 3
	if now != _lit:
		_lit = now
		queue_redraw()


func _draw() -> void:
	var r: float = UiScale.dp(DOT_DP)
	var gap: float = UiScale.dp(GAP_DP)
	var y: float = size.y * 0.5
	for i: int in 3:
		var on: bool = UiSettings.reduce_motion or i == _lit
		draw_circle(Vector2(r + i * (r * 2.0 + gap), y), r, UiPal.INK if on else UiPal.SOFT)
