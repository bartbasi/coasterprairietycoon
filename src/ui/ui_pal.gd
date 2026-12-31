# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPal
extends RefCounted
## The interface colors: the bright fair palette (docs/art/DIRECTION.md).
## White and pale sky panels, navy text, candy colored buttons. Buttons are
## colored by purpose (build orange, paths sky, scenery green, money gold,
## demolish red). Color is never the only signal: every use here also has a
## word, a number or a shape.

const INK: Color = UiTheme.INK
const PAPER: Color = UiTheme.CREAM
const PAPER_DIM: Color = UiTheme.CREAM_DARK
const PAPER_DEEP: Color = UiTheme.DISABLED_BG
const MUSTARD: Color = UiTheme.MUSTARD
const RED: Color = UiTheme.RED_DARK
const TEAL: Color = UiTheme.TEAL_DARK
const BLUE: Color = UiTheme.BLUE
const GREEN: Color = Color("1f7a47")
## Text on PAPER, PAPER_DIM and PAPER_DEEP that is quieter than INK.
const SOFT: Color = UiTheme.INK_SOFT

## Bright fills. Text on each is INK (navy), checked in PAIRS.
const ORANGE: Color = UiTheme.ORANGE
const ORANGE_LIGHT: Color = UiTheme.ORANGE_LIGHT
const SKY: Color = UiTheme.SKY
const GRASS: Color = UiTheme.GRASS
const GOLD: Color = UiTheme.MUSTARD
const MINT: Color = Color("4edba6")
const PINK: Color = Color("ff8fc4")
const VIOLET: Color = Color("8450e6")
const CORAL: Color = UiTheme.RED
const WHITE: Color = Color("ffffff")
## The face of a plain button: pale sky, so it shows on white cards and on the park.
const BUTTON: Color = Color("e6f2ff")
## A very light panel edge and the soft lip under a pale button.
const EDGE: Color = Color("b9d2ec")
const LIP_PALE: Color = Color("bcd3ea")

## The sky behind the front door and the dark pill (toasts, pause).
const NIGHT: Color = Color("22305c")
const NIGHT_UP: Color = Color("2f4180")
const SHADE: Color = Color(0.13, 0.19, 0.36, 0.45)

## Pairs of (text, fill) that the screens use. tests/ui checks each at 4.5.
const PAIRS: Array[Array] = [
	[INK, PAPER], [INK, PAPER_DIM], [INK, PAPER_DEEP], [SOFT, PAPER], [SOFT, PAPER_DIM],
	[SOFT, PAPER_DEEP], [PAPER, RED], [PAPER, TEAL], [PAPER, BLUE], [PAPER, GREEN],
	[INK, MUSTARD], [PAPER, NIGHT], [PAPER, NIGHT_UP], [MUSTARD, NIGHT], [MUSTARD, NIGHT_UP],
	[PAPER_DIM, NIGHT], [PAPER, INK], [INK, ORANGE], [INK, ORANGE_LIGHT], [INK, SKY],
	[INK, GRASS], [INK, GOLD], [INK, MINT], [INK, PINK], [PAPER, VIOLET], [INK, BUTTON],
]


## Relative luminance of a color (WCAG).
static func luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


static func _lin(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


## Contrast ratio of two colors, 1 to 21.
static func contrast(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## The face, lip (shadow edge) and text color of a purpose tone. Navy text on
## the bright fills, white on the dark ones.
static func tone(name: StringName) -> Array[Color]:
	match name:
		&"build":
			return [ORANGE, Color("d4690b"), INK]
		&"path":
			return [SKY, Color("1d8fd1"), INK]
		&"scenery":
			return [GRASS, Color("3d9c3a"), INK]
		&"money":
			return [GOLD, Color("d9a512"), INK]
		&"danger":
			return [RED, Color("a31f2d"), PAPER]
		&"violet":
			return [VIOLET, Color("5f33b8"), PAPER]
		&"mint":
			return [MINT, Color("26a97c"), INK]
		&"white":
			return [PAPER, LIP_PALE, INK]
	return [BUTTON, LIP_PALE, INK]
