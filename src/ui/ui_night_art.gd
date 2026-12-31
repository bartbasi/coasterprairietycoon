# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiNightArt
extends Control
## A small night sky with fireworks bursts, drawn in code, for the fireworks page.
## The seed picks where the bursts go and their colors, so each show has its
## own picture and it never changes. It stands still, ignores the mouse and
## carries no meaning by itself: the show's name and numbers are beside it.

const SKY: Color = Color("1b2a4e")
const SKY_LOW: Color = Color("33406f")
const GROUND: Color = Color("14203d")
const COLORS: Array[Color] = [Color("ffd84d"), Color("ff8fc4"), Color("4edba6"), Color("5ec8ff"), Color("ff9326"), Color("ffffff")]

var seed_value: int = 1:
	set(v):
		seed_value = v
		queue_redraw()
var bursts: int = 4:
	set(v):
		bursts = clampi(v, 1, 8)
		queue_redraw()


func _init(seed_in: int = 1, width_dp: float = 0.0, height_dp: float = 72.0, burst_count: int = 4) -> void:
	seed_value = seed_in
	bursts = burst_count
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = Vector2(UiScale.dp(width_dp), UiScale.dp(height_dp))
	if width_dp <= 0.0:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var radius: int = roundi(UiScale.dp(10.0))
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = SKY
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	# A lighter band near the ground, the glow of the park.
	var glow: StyleBoxFlat = StyleBoxFlat.new()
	glow.bg_color = SKY_LOW
	glow.corner_radius_bottom_left = radius
	glow.corner_radius_bottom_right = radius
	draw_style_box(glow, Rect2(0.0, size.y * 0.62, size.x, size.y * 0.38))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	for i: int in 14:
		var star: Vector2 = Vector2(rng.randf_range(0.04, 0.96) * size.x, rng.randf_range(0.04, 0.55) * size.y)
		draw_circle(star, maxf(1.0, UiScale.dp(0.9)), Color(1, 1, 1, 0.7))
	for i: int in bursts:
		var at: Vector2 = Vector2(size.x * (0.14 + 0.72 * (float(i) + rng.randf_range(0.15, 0.85)) / float(bursts)), size.y * rng.randf_range(0.34, 0.5))
		_burst(at, minf(size.x * 0.12, size.y * rng.randf_range(0.22, 0.3)), COLORS[rng.randi_range(0, COLORS.size() - 1)])
	# The skyline.
	var x: float = 0.0
	var skyline: Color = GROUND
	while x < size.x:
		var w: float = rng.randf_range(0.05, 0.1) * size.x
		var h: float = rng.randf_range(0.06, 0.16) * size.y
		draw_rect(Rect2(x, size.y * 0.9 - h, minf(w, size.x - x), h + size.y * 0.1), skyline)
		x += w
	var cap: StyleBoxFlat = StyleBoxFlat.new()
	cap.bg_color = GROUND
	cap.corner_radius_bottom_left = radius
	cap.corner_radius_bottom_right = radius
	draw_style_box(cap, Rect2(0.0, size.y * 0.9, size.x, size.y * 0.1))


func _burst(at: Vector2, reach: float, color: Color) -> void:
	var rays: int = 12
	var width: float = maxf(1.5, UiScale.dp(1.6))
	for r: int in rays:
		var angle: float = TAU * float(r) / float(rays)
		var dir: Vector2 = Vector2(cos(angle), sin(angle))
		draw_line(at + dir * reach * 0.35, at + dir * reach, color, width, true)
		draw_circle(at + dir * reach * 1.08, width * 0.9, color)
	draw_circle(at, width * 1.6, Color(1, 1, 1, 0.9))
