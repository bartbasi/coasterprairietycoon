# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiTheme
extends RefCounted
## The interface theme in the bright fair look (docs/art/DIRECTION.md): white
## and pale sky panels with a soft shadow, round corners, bright buttons with a
## lighter top edge, navy text. Text sizes follow UX 1.4. Every text and
## background pair in PAIRS meets 4.5 to 1, and tests/render/test_ui_theme.gd
## checks it. The old color names stay (CREAM is now white, INK is navy) so
## code that reads them keeps working.
##
## Type variations for the ui-dev (set Control.theme_type_variation):
##   Label: TitleLabel (18), HudLabel (16), SmallLabel (12), MutedLabel (14,
##     softer navy), OnDarkLabel (white text for dark backdrops)
##   Button: PrimaryButton (orange, 56 tall), DangerButton (red),
##     BuildButton (gold, 16 bold), FlatButton (no box), ChipButton (toggle chip)
##   PanelContainer: CardPanel (white card), HudPanel (white bar), DarkPanel (navy)

## sRGB colors. UI colors are not linear.
const INK: Color = Color("#22305C")
const INK_SOFT: Color = Color("#4A5D8A")
const CREAM: Color = Color("#FFFFFF")
const PAPER: Color = Color("#F3F9FF")
const CREAM_DARK: Color = Color("#DCECFB")
const RED: Color = Color("#F0353F")
const RED_DARK: Color = Color("#D42B3A")
const RED_DEEP: Color = Color("#A91E2E")
const MUSTARD: Color = Color("#FFD02E")
const MUSTARD_LIGHT: Color = Color("#FFE17A")
const TEAL: Color = Color("#12B5B0")
const TEAL_DARK: Color = Color("#0B7F7B")
const BLUE: Color = Color("#2B5BE3")
const BLUE_LIGHT: Color = Color("#4C78F0")
const BLUE_DARK: Color = Color("#1C44B8")
const ORANGE: Color = Color("#FF9326")
const ORANGE_LIGHT: Color = Color("#FFAB52")
const SKY: Color = Color("#38B6FF")
const GRASS: Color = Color("#63BF4B")
const DISABLED_BG: Color = Color("#CFE0F2")
const DISABLED_TEXT: Color = Color("#4A5D8A")
## Good and bad signals. Always paired with an icon or a word (color is never
## the only signal).
const GOOD: Color = Color("#0B7F7B")
const BAD: Color = Color("#C4222F")

## Text sizes in sp at 100 percent (UX 1.4).
const SIZE_SMALL: int = 12
const SIZE_BODY: int = 14
const SIZE_HUD: int = 16
const SIZE_TITLE: int = 18
## Minimum touch target in dp (UX 1.3).
const TARGET: int = 48
const TARGET_PRIMARY: int = 56

const RADIUS: int = 12

## Text over background pairs the theme uses: [name, text, background].
const PAIRS: Array[Array] = [
	["body on white", INK, CREAM],
	["body on page", INK, PAPER],
	["muted on white", INK_SOFT, CREAM],
	["muted on pale sky", INK_SOFT, CREAM_DARK],
	["button", INK, CREAM_DARK],
	["button hover", INK, PAPER],
	["button pressed", CREAM, INK],
	["button disabled", DISABLED_TEXT, DISABLED_BG],
	["primary", INK, ORANGE],
	["primary hover", INK, ORANGE_LIGHT],
	["primary pressed", INK, MUSTARD],
	["danger", CREAM, RED_DARK],
	["danger hover", CREAM, RED_DEEP],
	["build", INK, MUSTARD],
	["build hover", INK, MUSTARD_LIGHT],
	["path on sky", INK, SKY],
	["scenery on green", INK, GRASS],
	["chip on", CREAM, TEAL_DARK],
	["on dark", CREAM, INK],
	["good on white", GOOD, CREAM],
	["bad on white", BAD, CREAM],
	["field", INK, PAPER],
	["selection", CREAM, BLUE],
]

const FONT: FontFile = preload("res://src/theme/fonts/Outfit[wght].ttf")

static var _cached: Theme


## The theme for the whole interface. Made once and shared.
static func make() -> Theme:
	if _cached != null:
		return _cached
	var t: Theme = Theme.new()
	var regular: FontVariation = font(420)
	var bold: FontVariation = font(680)
	t.default_font = regular
	t.default_font_size = SIZE_BODY

	# Labels.
	t.set_color("font_color", "Label", INK)
	t.set_font_size("font_size", "Label", SIZE_BODY)
	_label_variation(t, "TitleLabel", SIZE_TITLE, INK, bold)
	_label_variation(t, "HudLabel", SIZE_HUD, INK, bold)
	_label_variation(t, "SmallLabel", SIZE_SMALL, INK, regular)
	_label_variation(t, "MutedLabel", SIZE_BODY, INK_SOFT, regular)
	_label_variation(t, "OnDarkLabel", SIZE_BODY, CREAM, regular)
	t.set_color("font_color", "RichTextLabel", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font_size("normal_font_size", "RichTextLabel", SIZE_BODY)
	t.set_font("bold_font", "RichTextLabel", bold)

	# Buttons.
	_button(t, "Button", CREAM, PAPER, CREAM_DARK, INK, INK, regular, SIZE_BODY, TARGET)
	_button(t, "PrimaryButton", ORANGE, ORANGE_LIGHT, MUSTARD, INK, INK, bold, SIZE_HUD, TARGET_PRIMARY)
	_button(t, "DangerButton", RED_DARK, RED_DEEP, RED_DEEP, CREAM, CREAM, bold, SIZE_BODY, TARGET)
	_button(t, "BuildButton", MUSTARD, MUSTARD_LIGHT, ORANGE_LIGHT, INK, INK, bold, SIZE_HUD, TARGET_PRIMARY)
	_button(t, "ChipButton", CREAM_DARK, PAPER, TEAL_DARK, INK, CREAM, regular, SIZE_BODY, TARGET)
	t.set_type_variation("PrimaryButton", "Button")
	t.set_type_variation("DangerButton", "Button")
	t.set_type_variation("BuildButton", "Button")
	t.set_type_variation("ChipButton", "Button")
	t.set_type_variation("FlatButton", "Button")
	var flat: StyleBoxFlat = _box(Color(0, 0, 0, 0), 0)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(state, "FlatButton", flat)
	t.set_stylebox("hover", "FlatButton", _box(Color(INK, 0.08), 0))
	for kind: String in ["CheckBox", "CheckButton", "OptionButton", "MenuButton"]:
		_button(t, kind, CREAM, PAPER, CREAM_DARK, INK, INK, regular, SIZE_BODY, TARGET)
	t.set_stylebox("normal", "CheckBox", flat)
	t.set_stylebox("normal", "CheckButton", flat)

	# Panels.
	var card: StyleBoxFlat = panel_box(CREAM, RADIUS + 4)
	card.set_content_margin_all(12.0)
	t.set_stylebox("panel", "PanelContainer", card)
	t.set_stylebox("panel", "Panel", card)
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", card)
	var hud: StyleBoxFlat = panel_box(Color(CREAM, 0.95), RADIUS + 8)
	hud.set_content_margin_all(6.0)
	t.set_type_variation("HudPanel", "PanelContainer")
	t.set_stylebox("panel", "HudPanel", hud)
	var dark: StyleBoxFlat = panel_box(Color(INK, 0.94), RADIUS + 4)
	dark.set_content_margin_all(12.0)
	t.set_type_variation("DarkPanel", "PanelContainer")
	t.set_stylebox("panel", "DarkPanel", dark)
	t.set_stylebox("panel", "PopupPanel", card)
	t.set_stylebox("panel", "PopupMenu", card)
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", CREAM)
	t.set_stylebox("hover", "PopupMenu", _box(BLUE, 8))
	var tip: StyleBoxFlat = _box(INK, 10)
	tip.set_content_margin_all(8.0)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", CREAM)
	t.set_font_size("font_size", "TooltipLabel", SIZE_BODY)

	# Text fields.
	var field: StyleBoxFlat = _box(PAPER, 10)
	field.border_color = Color("#B9D2EC")
	field.set_border_width_all(2)
	field.set_content_margin_all(10.0)
	t.set_stylebox("normal", "LineEdit", field)
	var field_focus: StyleBoxFlat = _box(Color(0, 0, 0, 0), 10)
	field_focus.border_color = SKY
	field_focus.set_border_width_all(3)
	t.set_stylebox("focus", "LineEdit", field_focus)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(BLUE, 0.35))
	# Selected words stay dark: white on this light blue was under 4.5 to 1.
	t.set_color("font_selected_color", "LineEdit", INK)
	t.set_font_size("font_size", "LineEdit", SIZE_BODY)

	# Sliders and bars.
	var track_box: StyleBoxFlat = _box(CREAM_DARK, 6)
	track_box.content_margin_top = 4.0
	track_box.content_margin_bottom = 4.0
	t.set_stylebox("slider", "HSlider", track_box)
	t.set_stylebox("grabber_area", "HSlider", _box(SKY, 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(BLUE_LIGHT, 6))
	t.set_stylebox("background", "ProgressBar", _box(CREAM_DARK, 6))
	t.set_stylebox("fill", "ProgressBar", _box(TEAL, 6))
	t.set_color("font_color", "ProgressBar", INK)

	# Tabs and lists.
	for kind: String in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", kind, _box(CREAM, 10))
		t.set_stylebox("tab_unselected", kind, _box(CREAM_DARK, 10))
		t.set_stylebox("tab_hovered", kind, _box(PAPER, 10))
		t.set_color("font_selected_color", kind, INK)
		t.set_color("font_unselected_color", kind, INK)
	t.set_color("font_hovered_color", "TabBar", INK)
	t.set_stylebox("panel", "TabContainer", card)
	t.set_stylebox("panel", "ItemList", _box(PAPER, 10))
	t.set_color("font_color", "ItemList", INK)
	t.set_color("font_selected_color", "ItemList", CREAM)
	t.set_stylebox("selected", "ItemList", _box(BLUE, 8))
	t.set_stylebox("selected_focus", "ItemList", _box(BLUE, 8))
	t.set_stylebox("separator", "HSeparator", _line(Color("#B9D2EC")))
	t.set_constant("separation", "HSeparator", 8)
	_cached = t
	return t


## Outfit at a weight (100 to 900).
static func font(weight: int) -> FontVariation:
	var f: FontVariation = FontVariation.new()
	f.base_font = FONT
	var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	f.variation_opentype = {tag: weight}
	return f


## WCAG contrast ratio between two sRGB colors (1 to 21).
static func contrast(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	var l: Color = c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


## A panel box in the fair look: round corners and a soft navy shadow, no
## outline. radius is in pixels.
static func panel_box(fill: Color, radius: int) -> StyleBoxFlat:
	var b: StyleBoxFlat = _box(fill, radius)
	b.shadow_color = Color(INK, 0.20)
	b.shadow_size = 8
	b.shadow_offset = Vector2(0.0, 3.0)
	return b


static func _box(bg: Color, radius: int) -> StyleBoxFlat:
	var b: StyleBoxFlat = StyleBoxFlat.new()
	b.bg_color = bg
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(8.0)
	b.anti_aliasing = true
	return b


static func _line(c: Color) -> StyleBoxLine:
	var l: StyleBoxLine = StyleBoxLine.new()
	l.color = c
	l.thickness = 2
	return l


static func _label_variation(t: Theme, name: String, size: int, col: Color, f: Font) -> void:
	t.set_type_variation(name, "Label")
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, col)
	t.set_font("font", name, f)


static func _button(t: Theme, kind: String, bg: Color, hover: Color, pressed: Color, text: Color, pressed_text: Color, f: Font, size: int, min_height: int) -> void:
	var normal: StyleBoxFlat = _box(bg, RADIUS)
	normal.border_color = bg.darkened(0.22)
	normal.border_width_bottom = 3
	normal.content_margin_left = 14.0
	normal.content_margin_right = 14.0
	var hov: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hov.bg_color = hover
	var press: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	press.bg_color = pressed
	press.border_width_bottom = 0
	var dis: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	dis.bg_color = DISABLED_BG
	dis.border_color = DISABLED_BG.darkened(0.15)
	var focus: StyleBoxFlat = _box(Color(0, 0, 0, 0), RADIUS)
	focus.border_color = INK
	focus.set_border_width_all(3)
	t.set_stylebox("normal", kind, normal)
	t.set_stylebox("hover", kind, hov)
	t.set_stylebox("pressed", kind, press)
	t.set_stylebox("hover_pressed", kind, press)
	t.set_stylebox("disabled", kind, dis)
	t.set_stylebox("focus", kind, focus)
	t.set_color("font_color", kind, text)
	t.set_color("font_hover_color", kind, text)
	t.set_color("font_focus_color", kind, text)
	t.set_color("font_pressed_color", kind, pressed_text)
	t.set_color("font_hover_pressed_color", kind, pressed_text)
	t.set_color("font_disabled_color", kind, DISABLED_TEXT)
	t.set_color("icon_normal_color", kind, text)
	t.set_color("icon_pressed_color", kind, pressed_text)
	t.set_font("font", kind, f)
	t.set_font_size("font_size", kind, size)
	t.set_constant("h_separation", kind, 8)
	# A minimum height through the content margins, so every button is a 48 dp
	# target or more even with short text.
	var pad: float = maxf(8.0, (float(min_height) - float(size) * 1.3) * 0.5)
	for box: StyleBoxFlat in [normal, hov, press, dis]:
		box.content_margin_top = pad
		box.content_margin_bottom = pad
