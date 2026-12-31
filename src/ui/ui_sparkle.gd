# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSparkle
extends Control
## A little burst of stars for something good: a goal reached, an award won.
## The stars pop in one after the other, rise a little and settle, and it is
## over in about two seconds. Then the stars stay still. With reduce motion on
## it shows the settled stars at once and never moves. It ignores the mouse and
## says nothing by itself, so the words next to it carry the meaning.

const COUNT: int = 7
const DURATION_S: float = 2.2
const COLORS: Array[Color] = [Color("ffd84d"), Color("ff8fc4"), Color("4edba6"), Color("ffffff"), Color("5ec8ff"), Color("ffb020"), Color("ff8fc4")]

## Seconds played so far. Tests and pictures may set it.
var time_s: float = 0.0:
	set(v):
		time_s = v
		queue_redraw()


func _init(width_dp: float = 120.0, height_dp: float = 56.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(UiScale.dp(width_dp), UiScale.dp(height_dp))
	if UiScale.reduce_motion:
		time_s = DURATION_S


func _ready() -> void:
	set_process(not UiScale.reduce_motion and time_s < DURATION_S)


func _process(delta: float) -> void:
	time_s += delta
	if time_s >= DURATION_S:
		set_process(false)


## True once the stars have settled.
func settled() -> bool:
	return time_s >= DURATION_S


## How far star i has come, 0 to 1. Each starts a little after the one before.
func progress_of(i: int) -> float:
	return clampf((time_s - float(i) * 0.18) / 0.7, 0.0, 1.0)


func _draw() -> void:
	var rise: float = size.y * 0.25
	for i: int in COUNT:
		var p: float = progress_of(i)
		if p <= 0.0:
			continue
		var u: float = (float(i) + 0.5) / float(COUNT)
		var wiggle: float = 0.18 if i % 2 == 0 else -0.12
		var radius: float = size.y * (0.16 + 0.1 * float((i * 5) % 3)) * (0.55 + 0.45 * sin(p * PI * 0.5))
		var center: Vector2 = Vector2(size.x * u, size.y * (0.5 + wiggle) - rise * (1.0 - p))
		_star(center, radius, COLORS[i % COLORS.size()])


func _star(center: Vector2, radius: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 8:
		var angle: float = float(k) * PI / 4.0 - PI / 2.0
		var r: float = radius if k % 2 == 0 else radius * 0.38
		pts.append(center + Vector2(cos(angle), sin(angle)) * r)
	draw_colored_polygon(pts, color)
	var outline: PackedVector2Array = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, UiPal.INK, maxf(1.0, UiScale.dp(1.0)), true)
