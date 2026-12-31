# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiTrendBars
extends Control
## A few bars side by side, one per month, newest on the right. A gain stands
## on the zero line in teal. A loss hangs under it in red with stripes, so the
## color is never the only signal. Every bar has its month under it and the
## newest one has its amount: over a gain, and for a loss in a lane under all
## the bars, so the figure never sits on its own red bar.

var values: PackedInt64Array = PackedInt64Array()
var names: PackedStringArray = PackedStringArray()
## Turns the amount of the newest bar into words. Cents in, text out.
var amount_text: Callable = Callable()


func _init(height_dp: float = 120.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Room for the month names and the loss lane as well as the bars.
	var row: float = UiFont.regular().get_height(UiScale.sp(12.0))
	custom_minimum_size = Vector2(UiScale.dp(120.0), UiScale.dp(height_dp) + row * 2.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func set_data(new_values: PackedInt64Array, new_names: PackedStringArray) -> void:
	values = new_values
	names = new_names
	queue_redraw()


## The words for the newest bar, for tests and for the page.
func newest_text() -> String:
	if values.is_empty():
		return ""
	var cents: int = int(values[values.size() - 1])
	return str(amount_text.call(cents)) if amount_text.is_valid() else str(cents)


## Where everything goes at the control's size: "bars" (a Rect2 each), "amount"
## (the newest figure), "zero" (y of the zero line) and "names" (the baseline
## of the month names). The drawing and the tests use the same plan.
func plan() -> Dictionary:
	var bars: Array[Rect2] = []
	var out: Dictionary = {"bars": bars, "amount": Rect2(), "zero": 0.0, "names": size.y}
	if values.is_empty():
		return out
	var font: Font = UiFont.regular()
	var bold: Font = UiFont.bold()
	var fs: int = UiScale.sp(12.0)
	var fh: float = font.get_height(fs)
	var top: float = fh + UiScale.dp(6.0)
	var bottom: float = size.y - fh - UiScale.dp(6.0)
	var high: float = 1.0
	var low: float = 0.0
	for v: int in values:
		high = maxf(high, float(v))
		low = minf(low, float(v))
	# A loss figure has its own lane under the bars, above the month names.
	if low < 0.0:
		bottom = size.y - 2.0 * fh - UiScale.dp(10.0)
	var span: float = high - low
	var zero_y: float = top + (bottom - top) * (high / span)
	var count: int = values.size()
	var slot: float = size.x / float(count)
	var width: float = minf(slot * 0.62, UiScale.dp(56.0))
	for i: int in count:
		var v: float = float(values[i])
		var cx: float = slot * (float(i) + 0.5)
		var y: float = top + (bottom - top) * ((high - v) / span)
		bars.append(Rect2(Vector2(cx - width * 0.5, minf(y, zero_y)), Vector2(width, maxf(UiScale.dp(3.0), absf(y - zero_y)))))
	var last: Rect2 = bars[count - 1]
	var w: float = bold.get_string_size(newest_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x: float = clampf(last.get_center().x - w * 0.5, 0.0, maxf(0.0, size.x - w))
	var at: Rect2
	if float(values[count - 1]) >= 0.0:
		# Over its bar. If a taller neighbor is in the way, in the lane at the top.
		at = Rect2(x, last.position.y - UiScale.dp(4.0) - fh, w, fh)
		var clear: bool = at.position.y >= 0.0
		for i: int in count - 1:
			if bars[i].intersects(at):
				clear = false
		if not clear:
			at = Rect2(x, UiScale.dp(2.0), w, fh)
	else:
		at = Rect2(x, size.y - UiScale.dp(4.0) - fh - UiScale.dp(2.0) - fh, w, fh)
	out["amount"] = at
	out["zero"] = zero_y
	out["names"] = size.y - UiScale.dp(4.0)
	return out


func _draw() -> void:
	if values.is_empty():
		return
	var font: Font = UiFont.regular()
	var bold: Font = UiFont.bold()
	var fs: int = UiScale.sp(12.0)
	var layout: Dictionary = plan()
	var bars: Array[Rect2] = layout["bars"]
	var zero_y: float = float(layout["zero"])
	var count: int = values.size()
	draw_line(Vector2(0.0, zero_y), Vector2(size.x, zero_y), UiPal.EDGE, maxf(1.0, UiScale.dp(1.5)))
	for i: int in count:
		var v: float = float(values[i])
		var rect: Rect2 = bars[i]
		var newest: bool = i == count - 1
		var color: Color = UiPal.TEAL if v >= 0.0 else UiPal.RED
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = color if newest else color.lerp(UiPal.PAPER_DEEP, 0.45)
		box.set_corner_radius_all(roundi(UiScale.dp(5.0)))
		box.anti_aliasing = true
		draw_style_box(box, rect)
		if v < 0.0:
			var stripe: float = rect.position.y + UiScale.dp(5.0)
			while stripe < rect.end.y - UiScale.dp(2.0):
				draw_line(Vector2(rect.position.x + UiScale.dp(3.0), stripe), Vector2(rect.end.x - UiScale.dp(3.0), stripe), Color(1, 1, 1, 0.6), maxf(1.0, UiScale.dp(1.5)))
				stripe += UiScale.dp(6.0)
		var name_text: String = names[i] if i < names.size() else ""
		var name_w: float = font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(newest_font(newest, font, bold), Vector2(rect.get_center().x - name_w * 0.5, float(layout["names"])), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.INK if newest else UiPal.SOFT)
	var amount: Rect2 = layout["amount"]
	draw_string(bold, Vector2(amount.position.x, amount.position.y + bold.get_ascent(fs)), newest_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.INK)


func newest_font(newest: bool, font: Font, bold: Font) -> Font:
	return bold if newest else font
