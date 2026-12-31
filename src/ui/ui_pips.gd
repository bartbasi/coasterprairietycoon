# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPips
extends Control
## Five pips for a difficulty of 1 to 5: filled discs, then empty rings. The
## number goes in words beside it, so the pips are never the only signal.

var value: int = 0:
	set(v):
		value = clampi(v, 0, count)
		queue_redraw()
var count: int = 5
var color: Color = UiPal.INK:
	set(v):
		color = v
		queue_redraw()


func _init(filled: int = 0, ink: Color = UiPal.INK) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	value = filled
	color = ink
	custom_minimum_size = Vector2(UiScale.dp(14.0) * count, UiScale.dp(14.0))


func _draw() -> void:
	var radius: float = size.y * 0.36
	var step: float = size.x / count
	for i: int in count:
		var center: Vector2 = Vector2(step * (i + 0.5), size.y * 0.5)
		if i < value:
			draw_circle(center, radius, color)
		else:
			draw_arc(center, radius - 0.75, 0.0, TAU, 20, color, maxf(1.0, UiScale.dp(1.5)), true)
