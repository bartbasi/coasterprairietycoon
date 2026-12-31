# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiModeArt
extends Control
## A small picture for one card on the mode screen, drawn in code: a flag on a
## hill for the campaign, blocks and a tree for the sandbox, a loop of track
## for the designer, a tile and a pencil for the scenario editor. It ignores
## the mouse and stands still. The words are on the card, so the picture is
## never the only signal.

const KINDS: PackedStringArray = ["campaign", "sandbox", "designer", "editor"]

var kind: String = "campaign":
	set(v):
		kind = v
		queue_redraw()


func _init(art_kind: String = "campaign", width_dp: float = 104.0, height_dp: float = 96.0) -> void:
	kind = art_kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(UiScale.dp(width_dp), UiScale.dp(height_dp))
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color("bfe6ff")
	box.set_corner_radius_all(roundi(UiScale.dp(8.0)))
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var s: float = minf(size.x, size.y)
	var origin: Vector2 = Vector2((size.x - s) * 0.5, (size.y - s) * 0.5)
	match kind:
		"sandbox":
			_sandbox(origin, s)
		"designer":
			_designer(origin, s)
		"editor":
			_editor(origin, s)
		_:
			_campaign(origin, s)


func _p(origin: Vector2, s: float, x: float, y: float) -> Vector2:
	return origin + Vector2(x, y) * s


func _hill(origin: Vector2, s: float, color: Color, base_y: float, peak_x: float, peak_y: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(_p(origin, s, 0.0, 1.0))
	for i: int in 13:
		var u: float = float(i) / 12.0
		var bump: float = (1.0 - pow(absf(u - peak_x) * 2.0, 1.6)) if absf(u - peak_x) < 0.5 else 0.0
		pts.append(_p(origin, s, u, base_y - maxf(0.0, bump) * (base_y - peak_y)))
	pts.append(_p(origin, s, 1.0, 1.0))
	draw_colored_polygon(pts, color)


func _campaign(origin: Vector2, s: float) -> void:
	draw_circle(_p(origin, s, 0.8, 0.2), s * 0.1, Color("ffd84d"))
	_hill(origin, s, Color("8fd36a"), 0.78, 0.35, 0.3)
	_hill(origin, s, Color("5fbf4a"), 0.92, 0.75, 0.62)
	var path: PackedVector2Array = PackedVector2Array([
		_p(origin, s, 0.2, 0.98), _p(origin, s, 0.5, 0.86), _p(origin, s, 0.3, 0.7),
		_p(origin, s, 0.45, 0.55), _p(origin, s, 0.36, 0.42)])
	draw_polyline(path, Color("fff3cf"), maxf(2.0, s * 0.045), true)
	var top: Vector2 = _p(origin, s, 0.36, 0.42)
	draw_line(top, top + Vector2(0.0, -s * 0.28), UiPal.INK, maxf(2.0, s * 0.03), true)
	var tip: Vector2 = top + Vector2(0.0, -s * 0.28)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(s * 0.2, s * 0.06), tip + Vector2(0.0, s * 0.12)]), Color("ef3340"))


func _block(origin: Vector2, s: float, x: float, y: float, w: float, h: float, top: Color, left: Color, right: Color) -> void:
	var a: Vector2 = _p(origin, s, x, y)
	var half: float = w * s * 0.5
	var depth: float = w * s * 0.28
	var tall: float = h * s
	draw_colored_polygon(PackedVector2Array([a, a + Vector2(half, depth), a + Vector2(0.0, depth * 2.0), a + Vector2(-half, depth)]), top)
	draw_colored_polygon(PackedVector2Array([a + Vector2(-half, depth), a + Vector2(0.0, depth * 2.0), a + Vector2(0.0, depth * 2.0 + tall), a + Vector2(-half, depth + tall)]), left)
	draw_colored_polygon(PackedVector2Array([a + Vector2(half, depth), a + Vector2(0.0, depth * 2.0), a + Vector2(0.0, depth * 2.0 + tall), a + Vector2(half, depth + tall)]), right)


func _sandbox(origin: Vector2, s: float) -> void:
	draw_rect(Rect2(_p(origin, s, 0.0, 0.7), Vector2(s, s * 0.3)), Color("6cc653"))
	_block(origin, s, 0.3, 0.42, 0.32, 0.16, Color("ffd24d"), Color("e0a928"), Color("c98f1a"))
	_block(origin, s, 0.58, 0.5, 0.3, 0.2, Color("ff7aa8"), Color("e0558a"), Color("c0406f"))
	_block(origin, s, 0.4, 0.62, 0.26, 0.12, Color("5ec8ff"), Color("3aa5e0"), Color("2b8cc4"))
	var trunk: Vector2 = _p(origin, s, 0.14, 0.78)
	draw_line(trunk, trunk + Vector2(0.0, -s * 0.18), Color("8a5a2b"), maxf(3.0, s * 0.05), true)
	draw_circle(trunk + Vector2(0.0, -s * 0.26), s * 0.13, Color("2f9e57"))
	draw_circle(trunk + Vector2(s * 0.03, -s * 0.3), s * 0.08, Color("57c474"))


func _designer(origin: Vector2, s: float) -> void:
	draw_rect(Rect2(_p(origin, s, 0.0, 0.84), Vector2(s, s * 0.16)), Color("6cc653"))
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 25:
		var u: float = float(i) / 24.0
		pts.append(_p(origin, s, 0.06 + u * 0.88, 0.62 - sin(u * PI * 2.0) * 0.12 - u * 0.0))
	var line: float = maxf(3.0, s * 0.05)
	for i: int in 7:
		var u2: float = 0.12 + float(i) * 0.126
		var top: Vector2 = _p(origin, s, u2, 0.62 - sin((u2 - 0.06) / 0.88 * PI * 2.0) * 0.12)
		draw_line(top, _p(origin, s, u2, 0.84), Color("ffffff"), maxf(1.0, s * 0.02), true)
	draw_polyline(pts, Color("ef3340"), line, true)
	var loop_c: Vector2 = _p(origin, s, 0.5, 0.34)
	draw_arc(loop_c, s * 0.15, 0.0, TAU, 28, Color("ef3340"), line, true)
	draw_circle(_p(origin, s, 0.22, 0.5), s * 0.045, Color("ffd24d"))


func _editor(origin: Vector2, s: float) -> void:
	var c: Vector2 = _p(origin, s, 0.5, 0.62)
	var rx: float = s * 0.4
	var ry: float = s * 0.2
	draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -ry), c + Vector2(rx, 0.0), c + Vector2(0.0, ry), c + Vector2(-rx, 0.0)]), Color("7fd45a"))
	for t: int in 2:
		var f: float = float(t + 1) / 3.0
		draw_line(c + Vector2(-rx, 0.0).lerp(Vector2(0.0, -ry), f), c + Vector2(0.0, ry).lerp(Vector2(rx, 0.0), f), Color(1, 1, 1, 0.7), maxf(1.0, s * 0.015), true)
		draw_line(c + Vector2(-rx, 0.0).lerp(Vector2(0.0, ry), f), c + Vector2(0.0, -ry).lerp(Vector2(rx, 0.0), f), Color(1, 1, 1, 0.7), maxf(1.0, s * 0.015), true)
	var tip: Vector2 = _p(origin, s, 0.42, 0.62)
	var back: Vector2 = tip + Vector2(s * 0.34, -s * 0.34)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(s * 0.1, -s * 0.04), tip + Vector2(s * 0.04, -s * 0.1)]), Color("ffd7a8"))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(s * 0.1, -s * 0.04), back + Vector2(s * 0.05, 0.0), back + Vector2(0.0, -s * 0.05), tip + Vector2(s * 0.04, -s * 0.1)]), Color("ffb020"))
	draw_circle(tip, s * 0.012, UiPal.INK)
