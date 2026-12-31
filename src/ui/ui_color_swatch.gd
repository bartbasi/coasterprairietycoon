# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiColorSwatch
extends UiButton
## One color of the palette to pick: a rounded square of the color, 48 dp
## wide and tall for the finger. The chosen one has a thick frame and a check
## mark, and the picker writes its name out, so the choice never rests on
## color alone. A long press or a mouse hover says the color's name. It takes
## taps and list scrolling from UiButton.

## The palette index this swatch stands for.
var color_index: int = 0
var chosen: bool = false:
	set(value):
		if chosen != value:
			chosen = value
			active = value
			queue_redraw()


func _init(index: int = 0) -> void:
	super._init(PaintPalette.name_of(index), &"", 48.0, 48.0)
	color_index = index
	look = UiButton.Look.TILE
	fit_text = false
	custom_minimum_size = Vector2(UiScale.dp(48.0), UiScale.dp(48.0))


func display_name() -> String:
	return "%s, brightness %d of 5%s" % [PaintPalette.name_of(color_index), PaintPalette.brightness_of(color_index), " (chosen)" if chosen else ""]


## Black or white, whichever reads better on the color.
static func mark_color(fill: Color) -> Color:
	var light: float = (UiPal.luminance(Color.WHITE) + 0.05) / (UiPal.luminance(fill) + 0.05)
	var dark: float = (UiPal.luminance(fill) + 0.05) / (UiPal.luminance(UiPal.INK) + 0.05)
	return Color.WHITE if light >= dark else UiPal.INK


func _draw() -> void:
	cut_text = ""
	var fill: Color = PaintPalette.color_of(color_index)
	var pad: float = UiScale.dp(3.0)
	var box: Rect2 = Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
	var radius: int = roundi(UiScale.dp(10.0))
	var down: bool = is_held()
	if chosen:
		# A ring around the tile: navy, then a white gap, so it stands out on any color.
		var ring: StyleBoxFlat = StyleBoxFlat.new()
		ring.bg_color = UiPal.INK
		ring.set_corner_radius_all(radius + roundi(UiScale.dp(2.0)))
		ring.anti_aliasing = true
		draw_style_box(ring, Rect2(Vector2.ZERO, size))
		var gap: StyleBoxFlat = StyleBoxFlat.new()
		gap.bg_color = Color.WHITE
		gap.set_corner_radius_all(radius + roundi(UiScale.dp(1.0)))
		gap.anti_aliasing = true
		draw_style_box(gap, Rect2(Vector2.ZERO, size).grow(-UiScale.dp(2.5)))
		box = box.grow(-UiScale.dp(2.5))
	var tile: StyleBoxFlat = StyleBoxFlat.new()
	tile.bg_color = fill.darkened(0.12) if down else fill
	tile.set_corner_radius_all(radius)
	tile.set_border_width_all(maxi(1, roundi(UiScale.dp(1.5))))
	tile.border_color = UiPal.INK if not chosen else Color(UiPal.INK, 0.0)
	tile.anti_aliasing = true
	draw_style_box(tile, box)
	if chosen:
		var side: float = minf(box.size.x, box.size.y) * 0.62
		var mark: Color = mark_color(fill)
		UiIcons.draw(self, &"check", Rect2(box.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), mark, 0.0, mark)
