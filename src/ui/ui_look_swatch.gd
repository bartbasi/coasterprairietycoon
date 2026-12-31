# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiLookSwatch
extends BaseButton
## A small tile that shows how one path look is paved: the real colors and
## the real pattern of the path renderer. The chosen one has a thick frame and
## a tick, so it never depends on color. It is a 48 dp touch target.

const LOOKS: GDScript = preload("res://src/render/path_view.gd")

var style_id: String = ""
var chosen: bool = false:
	set(v):
		chosen = v
		queue_redraw()
var _pattern: String = "grid4"
var _main: Color = Color.WHITE
var _second: Color = Color.WHITE
var _joint: Color = Color.GRAY


func _init(id: String = "paved", words: String = "") -> void:
	style_id = id
	tooltip_text = words
	custom_minimum_size = Vector2(UiScale.dp(48.0), UiScale.dp(48.0))
	focus_mode = Control.FOCUS_ALL
	var looks: Dictionary = LOOKS.PATH_LOOKS
	var row: Array = looks.get(id, looks["paved"])
	_pattern = str(row[0])
	_main = ModelStyle.lin(str(row[1])).linear_to_srgb()
	_second = ModelStyle.lin(str(row[2])).linear_to_srgb()
	_joint = ModelStyle.lin(str(row[3])).linear_to_srgb()


func _draw() -> void:
	var side: float = minf(size.x, size.y) - UiScale.dp(8.0)
	var box: Rect2 = Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))
	draw_rect(box, _main)
	var line: float = maxf(1.0, UiScale.dp(1.5))
	match _pattern:
		"grid4", "grid3":
			var n: int = 4 if _pattern == "grid4" else 3
			for i: int in range(1, n):
				var t: float = side * float(i) / float(n)
				draw_line(box.position + Vector2(t, 0), box.position + Vector2(t, side), _joint, line)
				draw_line(box.position + Vector2(0, t), box.position + Vector2(side, t), _joint, line)
		"brick":
			for r: int in 3:
				var y: float = box.position.y + side * float(r) / 3.0
				draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), _joint, line)
				var shift: float = 0.0 if r % 2 == 0 else side * 0.25
				for c: int in 2:
					var x: float = box.position.x + shift + side * 0.5 * float(c) + side * 0.25
					draw_line(Vector2(x, y), Vector2(x, y + side / 3.0), _joint, line)
		"planks":
			for r: int in 4:
				var y2: float = box.position.y + side * float(r) / 4.0
				if r % 2 == 1:
					draw_rect(Rect2(box.position.x, y2, side, side / 4.0), _second)
				draw_line(Vector2(box.position.x, y2), Vector2(box.end.x, y2), _joint, line)
		"checker":
			for r2: int in 4:
				for c2: int in 4:
					if (r2 + c2) % 2 == 1:
						draw_rect(Rect2(box.position + Vector2(side * 0.25 * float(c2), side * 0.25 * float(r2)), Vector2(side * 0.25, side * 0.25)), _second)
		"speckle":
			for k: int in 9:
				var p: Vector2 = box.position + Vector2(side * (0.12 + 0.76 * fposmod(float(k) * 0.37, 1.0)), side * (0.12 + 0.76 * fposmod(float(k) * 0.61 + 0.2, 1.0)))
				draw_circle(p, maxf(1.5, side * 0.06), _second)
	draw_rect(box, UiPal.INK if not chosen else UiPal.INK, false, line * (3.0 if chosen else 1.0))
	if chosen:
		# A tick in the corner: the choice is shown by a shape, not by color.
		var c: Vector2 = box.end - Vector2(side * 0.22, side * 0.22)
		draw_circle(c, side * 0.2, UiPal.INK)
		var a: Vector2 = c + Vector2(-side * 0.1, 0.0)
		var b: Vector2 = c + Vector2(-side * 0.02, side * 0.08)
		var d: Vector2 = c + Vector2(side * 0.11, -side * 0.08)
		draw_polyline(PackedVector2Array([a, b, d]), Color.WHITE, maxf(1.5, line * 1.3))
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), UiPal.INK, false, line)
