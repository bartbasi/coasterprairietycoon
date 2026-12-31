# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiBar
extends Control
## A filled bar, 0 to 1. The number and the word go beside it in labels, so the
## bar is never the only signal (UX 15.1). Ticks mark the fourths.

var value: float = 0.0:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
var fill: Color = UiTheme.TEAL:
	set(v):
		fill = v
		queue_redraw()
var dim: bool = false:
	set(v):
		dim = v
		queue_redraw()


func _init(height_dp: float = 14.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(UiScale.dp(60.0), UiScale.dp(height_dp))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	var radius: int = roundi(size.y * 0.5)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiPal.PAPER_DEEP
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	if value <= 0.0:
		return
	var color: Color = fill if not dim else fill.lerp(UiPal.PAPER_DEEP, 0.55)
	var bar: StyleBoxFlat = StyleBoxFlat.new()
	bar.bg_color = color
	bar.set_corner_radius_all(radius)
	bar.anti_aliasing = true
	bar.border_width_top = maxi(1, roundi(size.y * 0.14))
	bar.border_color = color.lightened(0.35)
	draw_style_box(bar, Rect2(Vector2.ZERO, Vector2(maxf(size.y, size.x * value), size.y)))
