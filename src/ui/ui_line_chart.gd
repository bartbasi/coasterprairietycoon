# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiLineChart
extends Control
## One line chart, drawn in code (DESIGN 13.8). Numbers on both axes, round
## steps, a zero line that is labelled when the data goes below it, and a
## marker shape and dash on the line, so color is never the only signal. A
## touch, a click or a drag along the chart reads the nearest point.
## A vertical drag scrolls the page behind it instead.

signal point_read(index: int)

enum Marker { CIRCLE, SQUARE, TRIANGLE, DIAMOND, CROSS, HEXAGON }

const DEADZONE_DP: float = 8.0
const MIN_HEIGHT_DP: float = 200.0

## The points, oldest first, in the series' own units (cents for money).
var raw: PackedInt64Array = PackedInt64Array()
## What one axis unit is worth in raw units: 100 for money (whole dollars).
var divisor: int = 1
## The words for each point, such as "Apr 3 Y2". Same length as raw.
var point_labels: PackedStringArray = PackedStringArray()
var series_name: String = ""
var color: Color = UiPal.BLUE
var marker: int = Marker.CIRCLE
var dashed: bool = false
var money: bool = false
## The point being read, or -1 for none.
var selected: int = -1

var _down: bool = false
var _pulled: Vector2 = Vector2.ZERO
var _mode: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(UiScrollList.KEEPS_SIDEWAYS)
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(UiScale.dp(240.0), UiScale.dp(MIN_HEIGHT_DP))


## Sets the points. Keeps the selection when it still fits.
func set_data(points: PackedInt64Array, labels: PackedStringArray) -> void:
	raw = points
	point_labels = labels
	if selected >= raw.size():
		selected = -1
	queue_redraw()


# Axis ---------------------------------------------------------------------------

## A round axis for a range: every tick is a multiple of the step, the step is
## 1, 2 or 5 times a power of ten (never below min_step), the axis covers
## lo to hi, and it has at most max_ticks ticks. Returns {"lo", "hi", "step"}.
static func nice_axis(lo: float, hi: float, max_ticks: int, min_step: float = 1.0) -> Dictionary:
	var wanted: int = maxi(1, max_ticks - 1)
	if hi - lo < min_step:
		hi = lo + min_step
	var step: float = _nice_step((hi - lo) / float(wanted), min_step)
	var low: float = floorf(lo / step) * step
	var high: float = ceilf(hi / step) * step
	var guard: int = 0
	while roundi((high - low) / step) > wanted and guard < 40:
		step = _next_step(step)
		low = floorf(lo / step) * step
		high = ceilf(hi / step) * step
		guard += 1
	return {"lo": low, "hi": high, "step": step}


static func _nice_step(rough: float, min_step: float) -> float:
	var power: float = pow(10.0, floorf(log(maxf(rough, 1e-9)) / log(10.0)))
	var norm: float = rough / power
	var pick: float = 10.0
	for candidate: float in [1.0, 2.0, 5.0]:
		if norm <= candidate + 1e-9:
			pick = candidate
			break
	return maxf(pick * power, min_step)


static func _next_step(step: float) -> float:
	var power: float = pow(10.0, floorf(log(step) / log(10.0) + 1e-9))
	var norm: float = step / power
	if norm < 1.5:
		return 2.0 * power
	if norm < 3.5:
		return 5.0 * power
	return 10.0 * power


## The axis for this chart's data. Zero is always on it.
func axis() -> Dictionary:
	var lo: float = 0.0
	var hi: float = 0.0
	for v: int in raw:
		var units: float = float(v) / float(divisor)
		lo = minf(lo, units)
		hi = maxf(hi, units)
	var ticks: int = clampi(floori(_plot_height() / (_font_height() * 2.4)), 3, 7)
	return nice_axis(lo, hi, ticks)


## A tick or a value on the axis in few characters.
func axis_text(units: float, ax: Dictionary) -> String:
	var v: int = roundi(units)
	if not money:
		return UiKit.number(v)
	var big: float = maxf(absf(float(ax["lo"])), absf(float(ax["hi"])))
	var a: int = absi(v)
	var sign_text: String = "-" if v < 0 else ""
	if big >= 1000000.0:
		return "%s$%sM" % [sign_text, _trim(float(a) / 1000000.0, 2)]
	if big >= 100000.0:
		return "%s$%sk" % [sign_text, _trim(float(a) / 1000.0, 1)]
	return "%s$%s" % [sign_text, UiKit.number(a)]


static func _trim(value: float, places: int) -> String:
	var text: String = String.num(value, places)
	if text.contains("."):
		text = text.rstrip("0").rstrip(".")
	return text


## The words for one point's value.
func value_text(index: int) -> String:
	if index < 0 or index >= raw.size():
		return ""
	return UiKit.money(int(raw[index])) if money else UiKit.number(int(raw[index]))


## "Apr 3 Y2: $1,200" for one point.
func reading(index: int) -> String:
	if index < 0 or index >= raw.size():
		return ""
	var when: String = point_labels[index] if index < point_labels.size() else ""
	return "%s: %s" % [when, value_text(index)]


# Layout -------------------------------------------------------------------------

func _font_size() -> int:
	return UiScale.sp(12.0)


func _font_height() -> float:
	return UiFont.regular().get_height(_font_size())


func _plot_top() -> float:
	var pad: float = UiScale.dp(6.0)
	return pad + _font_height() + pad + _font_height() * 0.5


func _plot_bottom() -> float:
	return size.y - UiScale.dp(6.0) * 2.0 - _font_height()


func _plot_height() -> float:
	return maxf(10.0, _plot_bottom() - _plot_top())


## The drawing area inside the labels. The widest tick label sets the left edge.
func _plot() -> Rect2:
	var pad: float = UiScale.dp(6.0)
	var ax: Dictionary = axis()
	var step: float = float(ax["step"])
	var font: Font = UiFont.regular()
	var fs: int = _font_size()
	var widest: float = 0.0
	for units: float in [float(ax["lo"]), float(ax["hi"]), float(ax["lo"]) + step]:
		widest = maxf(widest, font.get_string_size(axis_text(units, ax), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var left: float = pad + widest + pad
	var right: float = size.x - pad - UiScale.dp(8.0)
	return Rect2(left, _plot_top(), maxf(10.0, right - left), _plot_height())


func _x_of(index: int, plot: Rect2) -> float:
	if raw.size() < 2:
		return plot.position.x
	return plot.position.x + plot.size.x * float(index) / float(raw.size() - 1)


func _y_of(units: float, plot: Rect2, ax: Dictionary) -> float:
	var span: float = float(ax["hi"]) - float(ax["lo"])
	return plot.end.y - plot.size.y * (units - float(ax["lo"])) / span


## The point nearest an x position on this control.
func index_at(x: float) -> int:
	if raw.size() < 2:
		return -1
	var plot: Rect2 = _plot()
	var f: float = clampf((x - plot.position.x) / plot.size.x, 0.0, 1.0)
	return clampi(roundi(f * float(raw.size() - 1)), 0, raw.size() - 1)


## Reads the point nearest x. Tests and the touch code call it.
func read_at(x: float) -> int:
	var index: int = index_at(x)
	if index != selected:
		selected = index
		queue_redraw()
		point_read.emit(index)
	return index


# Drawing ------------------------------------------------------------------------

func _draw() -> void:
	if raw.size() < 2:
		return
	var font: Font = UiFont.regular()
	var bold: Font = UiFont.bold()
	var fs: int = _font_size()
	var fh: float = _font_height()
	var pad: float = UiScale.dp(6.0)
	var plot: Rect2 = _plot()
	var ax: Dictionary = axis()
	var step: float = float(ax["step"])
	var line_w: float = maxf(2.0, UiScale.dp(2.5))
	var thin: float = maxf(1.0, UiScale.dp(1.0))
	var half_asc: float = (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	# Below zero: hatching, so a negative value is not told by position alone.
	var zero_y: float = _y_of(0.0, plot, ax)
	var has_negative: bool = float(ax["lo"]) < 0.0
	if has_negative:
		_hatch(plot, zero_y)
	# Grid, tick numbers.
	var count: int = roundi((float(ax["hi"]) - float(ax["lo"])) / step)
	for i: int in count + 1:
		var units: float = float(ax["lo"]) + step * float(i)
		var y: float = _y_of(units, plot, ax)
		var is_zero: bool = absf(units) < step * 0.001
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), UiPal.INK if is_zero else UiPal.EDGE, maxf(2.0, UiScale.dp(1.8)) if is_zero else thin)
		draw_string(font, Vector2(pad, y + half_asc), axis_text(units, ax), HORIZONTAL_ALIGNMENT_RIGHT, plot.position.x - pad * 2.0, fs, UiPal.INK if is_zero else UiPal.SOFT)
	draw_line(plot.position, Vector2(plot.position.x, plot.end.y), UiPal.SOFT, thin)
	if has_negative:
		var tag: String = "Below zero"
		var tag_w: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tag_rect: Rect2 = Rect2(plot.end.x - tag_w - pad * 1.5, zero_y + 2.0, tag_w + pad, fh + 2.0)
		if tag_rect.end.y < plot.end.y + 2.0:
			draw_rect(tag_rect, UiPal.PAPER)
			draw_string(font, Vector2(tag_rect.position.x + pad * 0.5, tag_rect.position.y + fh * 0.85), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.INK)
	# X labels: a few, spread out, none overlapping.
	var widest_label: float = 1.0
	for text: String in point_labels:
		widest_label = maxf(widest_label, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var fit: int = clampi(floori(plot.size.x / (widest_label * 1.35)), 2, 6)
	var last: int = raw.size() - 1
	var shown: Array[int] = []
	for k: int in fit:
		var idx: int = roundi(float(last) * float(k) / float(maxi(1, fit - 1)))
		if not shown.has(idx):
			shown.append(idx)
	for idx: int in shown:
		if idx >= point_labels.size():
			continue
		var text2: String = point_labels[idx]
		var w: float = font.get_string_size(text2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cx: float = clampf(_x_of(idx, plot), plot.position.x + w * 0.5 - pad, size.x - w * 0.5 - 2.0)
		draw_string(font, Vector2(cx - w * 0.5, plot.end.y + pad + fh * 0.85), text2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.SOFT)
		draw_line(Vector2(_x_of(idx, plot), plot.end.y), Vector2(_x_of(idx, plot), plot.end.y + pad * 0.6), UiPal.SOFT, thin)
	# The line.
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in raw.size():
		points.append(Vector2(_x_of(i, plot), _y_of(float(raw[i]) / float(divisor), plot, ax)))
	if dashed:
		for i: int in points.size() - 1:
			_dash(points[i], points[i + 1], color, line_w)
	else:
		draw_polyline(points, color, line_w, true)
	# Markers on every point when there is room, else on the last one.
	var gap_px: float = plot.size.x / float(raw.size() - 1)
	var every: bool = gap_px >= UiScale.dp(16.0)
	var size_px: float = UiScale.dp(5.0)
	for i: int in points.size():
		if every or i == points.size() - 1:
			_draw_marker(points[i], size_px, color)
	# The legend: the line's sample and its name.
	var ly: float = pad + fh * 0.5
	var sx: float = plot.position.x
	if dashed:
		_dash(Vector2(sx, ly), Vector2(sx + UiScale.dp(28.0), ly), color, line_w)
	else:
		draw_line(Vector2(sx, ly), Vector2(sx + UiScale.dp(28.0), ly), color, line_w, true)
	_draw_marker(Vector2(sx + UiScale.dp(14.0), ly), size_px, color)
	draw_string(bold, Vector2(sx + UiScale.dp(36.0), ly + half_asc), series_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.INK)
	# The point being read.
	if selected >= 0 and selected < points.size():
		var at: Vector2 = points[selected]
		draw_line(Vector2(at.x, plot.position.y), Vector2(at.x, plot.end.y), UiPal.INK, maxf(1.5, UiScale.dp(1.5)))
		_draw_marker(at, size_px * 1.6, color)
		var text3: String = reading(selected)
		var tw: float = bold.get_string_size(text3, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box: Rect2 = Rect2(0.0, 0.0, tw + pad * 2.0, fh + pad)
		box.position.x = clampf(at.x - box.size.x * 0.5, plot.position.x, maxf(plot.position.x, size.x - box.size.x - 2.0))
		var above: float = at.y - box.size.y - size_px * 2.4
		box.position.y = above if above >= 0.0 else at.y + size_px * 2.4
		var bubble: StyleBoxFlat = StyleBoxFlat.new()
		bubble.bg_color = UiPal.INK
		bubble.set_corner_radius_all(roundi(UiScale.dp(8.0)))
		draw_style_box(bubble, box)
		draw_string(bold, Vector2(box.position.x + pad, box.position.y + pad * 0.5 + fh * 0.85), text3, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.PAPER)


func _dash(a: Vector2, b: Vector2, col: Color, width: float) -> void:
	var length: float = a.distance_to(b)
	var on: float = UiScale.dp(9.0)
	var off: float = UiScale.dp(5.0)
	var at: float = 0.0
	while at < length:
		var to: float = minf(length, at + on)
		draw_line(a.lerp(b, at / length), a.lerp(b, to / length), col, width, true)
		at += on + off


## Diagonal lines under the zero line.
func _hatch(plot: Rect2, zero_y: float) -> void:
	var depth: float = plot.end.y - zero_y
	if depth <= 1.0:
		return
	var gap: float = UiScale.dp(9.0)
	var x: float = plot.position.x - depth
	var col: Color = Color(UiPal.SOFT, 0.35)
	while x < plot.end.x:
		var t0: float = clampf((plot.position.x - x) / depth, 0.0, 1.0)
		var t1: float = clampf((plot.end.x - x) / depth, 0.0, 1.0)
		if t1 > t0:
			draw_line(Vector2(x + depth * t0, zero_y + depth * t0), Vector2(x + depth * t1, zero_y + depth * t1), col, maxf(1.0, UiScale.dp(1.0)))
		x += gap


## A marker with a pale ring, so it shows on the line and on the grid.
func _draw_marker(at: Vector2, r: float, col: Color) -> void:
	for pass_index: int in 2:
		var s: float = r * (1.35 if pass_index == 0 else 1.0)
		var c: Color = UiPal.PAPER if pass_index == 0 else col
		match marker:
			Marker.SQUARE:
				draw_rect(Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0), c)
			Marker.TRIANGLE:
				draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -s * 1.2), at + Vector2(s * 1.2, s * 0.9), at + Vector2(-s * 1.2, s * 0.9)]), c)
			Marker.DIAMOND:
				draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -s * 1.3), at + Vector2(s * 1.3, 0.0), at + Vector2(0.0, s * 1.3), at + Vector2(-s * 1.3, 0.0)]), c)
			Marker.CROSS:
				var w: float = s * 0.7
				draw_rect(Rect2(at - Vector2(s * 1.2, w), Vector2(s * 2.4, w * 2.0)), c)
				draw_rect(Rect2(at - Vector2(w, s * 1.2), Vector2(w * 2.0, s * 2.4)), c)
			Marker.HEXAGON:
				var ring: PackedVector2Array = PackedVector2Array()
				for corner: int in 6:
					var angle: float = TAU * float(corner) / 6.0
					ring.append(at + Vector2(cos(angle), sin(angle)) * s * 1.25)
				draw_colored_polygon(ring, c)
			_:
				draw_circle(at, s, c)


# Touch --------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		# The mouse twin of the touch does the work.
		accept_event()
		return
	var button_event: InputEventMouseButton = event as InputEventMouseButton
	if button_event != null:
		if button_event.button_index != MOUSE_BUTTON_LEFT:
			return
		_down = button_event.pressed
		_pulled = Vector2.ZERO
		_mode = 0
		if _down:
			read_at(button_event.position.x)
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null:
		return
	if not _down:
		# A mouse on Windows reads as it moves.
		if not UiScale.is_touch():
			read_at(motion.position.x)
		return
	if _mode == 0:
		_pulled += motion.relative
		if maxf(absf(_pulled.x), absf(_pulled.y)) < UiScale.dp(DEADZONE_DP):
			return
		# Up and down belongs to the page: its list has the drag now.
		_mode = 2 if absf(_pulled.y) > absf(_pulled.x) * UiScrollList.VERTICAL_BIAS else 1
	if _mode == 1:
		read_at(motion.position.x)
