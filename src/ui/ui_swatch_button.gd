# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSwatchButton
extends UiButton
## A firework color to pick: a chip like the effect chips, with a swatch of the
## color on top and its full name under it. The swatch wears the color's mark
## (a dot, a ring and so on), so the color is told by name and by shape, not
## by its fill alone. The one that is picked gets the chip's picked look. It
## takes taps, long press and list scrolling from UiButton.

var color_id: String = "gold"


func _init(color_name: String = "gold") -> void:
	var word: String = UiShowWords.color_name(color_name)
	super(word, StringName("sw_" + color_name), UiShowWords.fit_width(word), 48.0)
	color_id = color_name
	look = UiButton.Look.CHIP
	font_sp = 12.0


func display_name() -> String:
	return "%s%s" % [UiShowWords.color_name(color_id), " (picked)" if active else ""]


## Paints one swatch in a rectangle of any item: the timeline markers use it.
## The color fills a rounded square with a navy edge, thicker when picked.
static func paint(item: CanvasItem, rect: Rect2, color: String, picked: bool, dim: bool = false) -> void:
	var fill: Color = UiShowWords.SWATCH.get(color, Color.WHITE)
	if dim:
		fill = fill.lerp(UiPal.PAPER_DEEP, 0.6)
	var radius: int = roundi(minf(rect.size.x, rect.size.y) * 0.24)
	var edge: StyleBoxFlat = StyleBoxFlat.new()
	edge.bg_color = UiPal.INK if picked else Color(UiPal.INK, 0.55)
	edge.set_corner_radius_all(radius)
	edge.anti_aliasing = true
	item.draw_style_box(edge, rect)
	var border: float = maxf(2.0, rect.size.x * (0.09 if picked else 0.04))
	var face: StyleBoxFlat = StyleBoxFlat.new()
	face.bg_color = fill
	face.set_corner_radius_all(maxi(1, radius - roundi(border * 0.6)))
	face.anti_aliasing = true
	item.draw_style_box(face, rect.grow(-border))
	if picked:
		var c: float = rect.size.x * 0.3
		var ink: Color = UiShowWords.SWATCH_TEXT.get(color, UiPal.INK)
		UiIcons.draw(item, &"check", Rect2(rect.end.x - c * 1.15, rect.position.y + c * 0.1, c, c), ink, 0.0, ink)
