# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiIconView
extends Control
## Shows one icon. Not a target: it ignores the mouse. With no tint it wears the
## icon's own two colors. With a tint it draws in that color and a matching accent.

var icon: StringName = &"":
	set(value):
		icon = value
		queue_redraw()
## Zero alpha means the icon's own colors.
var color: Color = Color(0, 0, 0, 0):
	set(value):
		color = value
		queue_redraw()


func _init(icon_name: StringName = &"", size_dp: float = 24.0, tint: Color = Color(0, 0, 0, 0)) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon = icon_name
	color = tint
	custom_minimum_size = Vector2.ONE * UiScale.dp(size_dp)


func _draw() -> void:
	if color.a <= 0.0:
		var pair: Array[Color] = UiIcons.native(icon)
		UiIcons.draw(self, icon, Rect2(Vector2.ZERO, size), pair[0], 0.0, pair[1])
	else:
		UiIcons.draw(self, icon, Rect2(Vector2.ZERO, size), color)
