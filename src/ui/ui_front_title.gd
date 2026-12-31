# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiFrontTitle
extends Control
## The game's name in big playful letters: each letter its own candy color with
## a white edge and a soft navy shadow, on a gentle arch, bouncing one after the
## other. The letters stand still when reduce motion is on.
## A name that is wider than max_width_dp breaks into two lines at the space that
## makes them most even, and the letters shrink when even that is too wide.

const COLORS: Array[Color] = [
	Color("ff9326"), Color("f0353f"), Color("8450e6"), Color("2b5be3"), Color("12b5b0"), Color("ff7a1a"), Color("e83e9c"),
]
## Room kept at the sides of the widest line, in dp.
const SIDE_ROOM_DP: float = 24.0

var text: String = "":
	set(value):
		text = value
		update_minimum_size()
		queue_redraw()
var font_sp: float = 72.0
## The widest the name may be, in dp. 0 means no limit. The front door sets it from the screen.
var max_width_dp: float = 0.0:
	set(value):
		max_width_dp = value
		update_minimum_size()
		queue_redraw()
var _t: float = 0.0


func _init(title_text: String = "", size_sp: float = 72.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font_sp = size_sp
	text = title_text
	set_process(true)


func _process(delta: float) -> void:
	if UiScale.reduce_motion or not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


func _font() -> Font:
	return UiTheme.font(820)


## The lines the name is drawn in: one when it fits, else two, split at the space
## that makes the wider line narrowest.
func lines() -> PackedStringArray:
	var font: Font = _font()
	var fsize: int = _px()
	if max_width_dp <= 0.0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= _room():
		return PackedStringArray([text])
	var best: PackedStringArray = PackedStringArray([text])
	var best_w: float = INF
	for i: int in text.length():
		if text[i] != " ":
			continue
		var first: String = text.substr(0, i)
		var second: String = text.substr(i + 1)
		var w: float = maxf(font.get_string_size(first, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x, font.get_string_size(second, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		if w < best_w:
			best_w = w
			best = PackedStringArray([first, second])
	return best


## The size the letters are drawn at: the text size, smaller when the widest line is still too wide.
func letter_px() -> int:
	var fsize: int = _px()
	if max_width_dp <= 0.0:
		return fsize
	var widest: float = _widest(lines(), fsize)
	if widest <= _room():
		return fsize
	return maxi(8, floori(float(fsize) * _room() / widest))


func _get_minimum_size() -> Vector2:
	var font: Font = _font()
	var fsize: int = letter_px()
	var rows: PackedStringArray = lines()
	return Vector2(_widest(rows, fsize) + UiScale.dp(SIDE_ROOM_DP), font.get_height(fsize) * rows.size() + UiScale.dp(28.0))


func _draw() -> void:
	var font: Font = _font()
	var fsize: int = letter_px()
	var rows: PackedStringArray = lines()
	var line_h: float = font.get_height(fsize)
	var edge: float = maxf(3.0, UiScale.dp(5.0))
	var done: int = 0
	for r: int in rows.size():
		var row: String = rows[r]
		var total: float = font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var x: float = (size.x - total) * 0.5
		var base_y: float = UiScale.dp(14.0) + font.get_ascent(fsize) + (size.y - UiScale.dp(28.0) - line_h * rows.size()) * 0.5 + line_h * r
		var count: int = row.length()
		for i: int in count:
			var ch: String = row[i]
			var w: float = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			var u: float = (float(i) + 0.5) / float(count)
			var arch: float = -sin(u * PI) * UiScale.dp(9.0)
			var hop: float = 0.0
			if not UiScale.reduce_motion:
				hop = -maxf(0.0, sin(_t * 2.4 - (done + i) * 0.55)) * UiScale.dp(5.0)
			var at: Vector2 = Vector2(x + w * 0.5, base_y + arch + hop)
			draw_set_transform(at, deg_to_rad((u - 0.5) * 9.0), Vector2.ONE)
			var origin: Vector2 = Vector2(-w * 0.5, 0.0)
			draw_string_outline(font, origin + Vector2(0.0, UiScale.dp(7.0)), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, int(edge * 2.0), Color(UiPal.INK, 0.30))
			draw_string_outline(font, origin, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, int(edge * 2.0), Color.WHITE)
			draw_string(font, origin, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, COLORS[(done + i) % COLORS.size()])
			x += w
		done += count + 1
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The title is already huge, so big text settings grow it only a little.
func _px() -> int:
	return maxi(8, roundi(font_sp * UiScale.k * minf(UiScale.text_scale, 1.25)))


## The width a line may fill, in pixels.
func _room() -> float:
	return maxf(UiScale.dp(max_width_dp) - UiScale.dp(SIDE_ROOM_DP), 8.0)


func _widest(rows: PackedStringArray, fsize: int) -> float:
	var font: Font = _font()
	var w: float = 0.0
	for row: String in rows:
		w = maxf(w, font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
	return w
