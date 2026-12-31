# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPaintChip
extends UiButton
## A chip with color dots and words, for the look picker. As a slot chip it
## shows one dot, the slot's name and the name of the color it has now. As a
## set chip it shows up to four dots and the set's name. The chosen slot has a
## thick frame and a check mark. A dot with a slash is "own color". It takes
## taps and list scrolling from UiButton.

## One color per dot. Transparent means the thing's own color.
var dots: Array[Color] = []
var title: String = ""
var subtitle: String = ""
## Dots on top and the words under them (a set), not dots at the left.
## A slim chip is one line: a small dot and the title, 48 dp high. The slot row
## of the picker uses it so more colors fit in a short panel.
var slim: bool = false
var vertical: bool = false
var selected: bool = false:
	set(value):
		if selected != value:
			selected = value
			active = value
			queue_redraw()

const TITLE_SP: float = 14.0
const SUB_SP: float = 12.0
## The most room the words ever ask for.
const MAX_WORDS_DP: float = 190.0


func _init(title_text: String = "", sub_text: String = "", dot_colors: Array[Color] = [], stacked_dots: bool = false) -> void:
	super(title_text, &"", 64.0, 48.0)
	title = title_text
	subtitle = sub_text
	dots = dot_colors
	vertical = stacked_dots
	look = UiButton.Look.CHIP
	fit_text = false
	font_sp = TITLE_SP


## The color name that goes in the tip and the screen reader name, not on the chip.
var detail: String = "":
	set(value):
		detail = value
		_changed()


func display_name() -> String:
	var words: String = title if subtitle.is_empty() else "%s: %s" % [title, subtitle]
	if not detail.is_empty():
		words = "%s: %s" % [title, detail]
	return "%s%s" % [words, " (chosen)" if selected else ""]


func set_words(title_text: String, sub_text: String) -> void:
	title = title_text
	subtitle = sub_text
	label = title_text
	update_minimum_size()
	queue_redraw()


func _dot_size() -> float:
	return UiScale.dp(14.0 if vertical else (20.0 if slim else 26.0))


func _words_width() -> float:
	var t: float = UiFont.bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(TITLE_SP)).x
	var s: float = UiFont.regular().get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(SUB_SP)).x
	return minf(maxf(t, s), UiScale.dp(MAX_WORDS_DP)) + UiScale.dp(4.0)


func _get_minimum_size() -> Vector2:
	var pad: float = UiScale.dp(10.0)
	var title_h: float = UiFont.bold().get_height(UiScale.sp(TITLE_SP))
	var sub_h: float = UiFont.regular().get_height(UiScale.sp(SUB_SP)) if not subtitle.is_empty() else 0.0
	if vertical:
		var dots_w: float = (_dot_size() + UiScale.dp(3.0)) * dots.size()
		return Vector2(maxf(dots_w, _words_width()) + pad * 2.0, maxf(UiScale.dp(56.0), _dot_size() + title_h + sub_h + pad * 1.6))
	var w: float = pad * 2.0 + _dot_size() * float(maxi(1, dots.size())) + UiScale.dp(8.0) + _words_width()
	return Vector2(w, maxf(UiScale.dp(48.0 if slim else 56.0), title_h + sub_h + pad * 1.4))


func _draw() -> void:
	cut_text = ""
	var colors: Array[Color] = _look_colors()
	var face: Color = colors[0]
	var lip: Color = colors[1]
	var ink: Color = colors[2]
	var radius: int = roundi(UiScale.dp(16.0))
	var base: StyleBoxFlat = StyleBoxFlat.new()
	base.bg_color = face
	base.set_corner_radius_all(radius)
	base.set_border_width_all(maxi(1, roundi(UiScale.dp(3.0 if selected else 1.5))))
	base.border_color = UiPal.INK if selected else lip
	base.anti_aliasing = true
	draw_style_box(base, Rect2(Vector2.ZERO, size))
	var pad: float = UiScale.dp(10.0)
	var dot: float = _dot_size()
	var title_font: Font = UiFont.bold()
	var sub_font: Font = UiFont.regular()
	var title_size: int = UiScale.sp(TITLE_SP)
	var sub_size: int = UiScale.sp(SUB_SP)
	var title_h: float = title_font.get_height(title_size)
	var sub_h: float = sub_font.get_height(sub_size) if not subtitle.is_empty() else 0.0
	var text_x: float = pad
	var text_y: float = 0.0
	var room: float = size.x - pad * 2.0
	if vertical:
		var span: float = (dot + UiScale.dp(3.0)) * dots.size() - UiScale.dp(3.0)
		var x: float = (size.x - span) * 0.5
		var block: float = dot + UiScale.dp(4.0) + title_h + sub_h
		var top: float = (size.y - block) * 0.5
		for c: Color in dots:
			paint_dot(self, Vector2(x + dot * 0.5, top + dot * 0.5), dot, c)
			x += dot + UiScale.dp(3.0)
		text_y = top + dot + UiScale.dp(4.0)
		text_x = pad
	else:
		var x2: float = pad
		var top2: float = (size.y - dot) * 0.5
		for c2: Color in dots:
			paint_dot(self, Vector2(x2 + dot * 0.5, top2 + dot * 0.5), dot, c2)
			x2 += dot
		text_x = x2 + UiScale.dp(8.0)
		room = size.x - text_x - pad
		text_y = (size.y - title_h - sub_h) * 0.5
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if vertical else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(title_font, Vector2(text_x, text_y + title_font.get_ascent(title_size)), _fit(title_font, title_size, title, room), align, room, title_size, ink)
	if not subtitle.is_empty():
		draw_string(sub_font, Vector2(text_x, text_y + title_h + sub_font.get_ascent(sub_size)), _fit(sub_font, sub_size, subtitle, room), align, room, sub_size, ink)
	if selected:
		var side: float = UiScale.dp(16.0)
		UiIcons.draw(self, &"check", Rect2(size.x - side - UiScale.dp(5.0), UiScale.dp(5.0), side, side), ink, 0.0, ink)


## A round dot of a color. A transparent color is "own color": an empty ring
## with a slash through it, so it never looks like a missing color.
static func paint_dot(item: CanvasItem, center: Vector2, diameter: float, c: Color) -> void:
	var r: float = diameter * 0.5
	var line: float = maxf(1.0, UiScale.dp(1.5))
	if c.a <= 0.0:
		item.draw_circle(center, r, Color.WHITE)
		item.draw_arc(center, r, 0.0, TAU, 24, UiPal.INK, line, true)
		var d: float = r * 0.7
		item.draw_line(center + Vector2(-d, d), center + Vector2(d, -d), UiPal.INK, line)
		return
	item.draw_circle(center, r, c)
	item.draw_arc(center, r, 0.0, TAU, 24, UiPal.INK, line, true)


func _fit(font: Font, fsize: int, text: String, width: float) -> String:
	return _trim(font, fsize, text, width)
