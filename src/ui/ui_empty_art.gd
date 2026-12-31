# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEmptyArt
extends Control
## A small picture for an empty list, drawn in code. "coaster" is a side view of
## a track over its supports. "park" is a top view of a map with a gate, a path,
## a pond and a few trees. It only draws.

const COASTER: StringName = &"coaster"
const PARK: StringName = &"park"

var kind: StringName = COASTER


func _init(kind_in: StringName = COASTER, width_dp: float = 150.0, height_dp: float = 96.0) -> void:
	kind = kind_in
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(UiScale.dp(width_dp), UiScale.dp(height_dp))
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var back_color: Color = Color("d3f6e8") if kind == COASTER else Color("bfe3a8")
	draw_style_box(UiKit.panel_box(back_color, 0.0, UiPal.EDGE, 10.0, false), Rect2(Vector2.ZERO, size))
	if kind == COASTER:
		_draw_coaster()
	else:
		_draw_park()


func _draw_coaster() -> void:
	var w: float = size.x
	var h: float = size.y
	var ground: float = h * 0.86
	var thick: float = maxf(2.5, UiScale.dp(3.0))
	draw_line(Vector2(w * 0.04, ground), Vector2(w * 0.96, ground), UiPal.GRASS, thick * 1.6)
	# The track: a flat station, a climb, a drop, a smaller hill, a return.
	var points: PackedVector2Array = PackedVector2Array()
	var steps: int = 40
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var x: float = w * (0.08 + 0.84 * t)
		var lift: float = 0.0
		if t > 0.18 and t < 0.50:
			lift = sin((t - 0.18) / 0.32 * PI * 0.5) * 0.62
		elif t >= 0.50 and t < 0.62:
			lift = 0.62 * (1.0 - (t - 0.50) / 0.12)
		elif t >= 0.62 and t < 0.84:
			lift = sin((t - 0.62) / 0.22 * PI) * 0.34
		points.append(Vector2(x, ground - UiScale.dp(10.0) - lift * (h * 0.62)))
	# Supports first, so the track draws over them.
	for i: int in range(2, steps, 3):
		var p: Vector2 = points[i]
		draw_line(p, Vector2(p.x, ground), UiPal.SOFT, maxf(1.0, thick * 0.4))
	draw_polyline(points, UiPal.INK, thick, true)
	draw_line(points[1], points[7], UiPal.ORANGE, thick * 1.8)
	draw_circle(points[steps], thick * 1.4, UiPal.RED)


func _draw_park() -> void:
	var w: float = size.x
	var h: float = size.y
	var thick: float = maxf(2.5, UiScale.dp(3.0))
	var pond: Rect2 = Rect2(w * 0.66, h * 0.12, w * 0.26, h * 0.28)
	draw_rect(pond, Color("7cc4f0"))
	draw_rect(pond, UiPal.BLUE, false, maxf(1.5, thick * 0.5))
	for tree: Vector2 in [Vector2(0.14, 0.22), Vector2(0.26, 0.42), Vector2(0.12, 0.56), Vector2(0.88, 0.64)]:
		draw_circle(Vector2(w * tree.x, h * tree.y), UiScale.dp(7.0), UiPal.GREEN)
	# The path from the bottom edge to the gate.
	var gate: Vector2 = Vector2(w * 0.42, h * 0.48)
	draw_line(Vector2(w * 0.42, h), gate, Color("f4e6b8"), thick * 2.2)
	draw_line(gate, Vector2(w * 0.26, h * 0.34), Color("f4e6b8"), thick * 2.2)
	draw_rect(Rect2(gate + Vector2(-UiScale.dp(12.0), -UiScale.dp(4.0)), Vector2(UiScale.dp(24.0), UiScale.dp(8.0))), UiPal.ORANGE)
	draw_line(gate + Vector2(UiScale.dp(12.0), 0.0), gate + Vector2(UiScale.dp(12.0), -UiScale.dp(14.0)), UiPal.INK, thick * 0.6)
	draw_rect(Rect2(gate + Vector2(UiScale.dp(12.0), -UiScale.dp(14.0)), Vector2(UiScale.dp(9.0), UiScale.dp(6.0))), UiPal.RED)
