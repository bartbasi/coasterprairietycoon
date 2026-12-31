# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiIcons
extends RefCounted
## Friendly filled icons drawn in code, in two colors: a main color and an
## accent. Corners are round and nothing has an outline. Names are plain words
## so a screen can ask for one by name. An icon never carries meaning alone:
## every button also has a word.
##
## draw() takes the main color. The accent is derived from it unless one is
## given. native() gives the pair an icon wears on a light face.

const NAMES: PackedStringArray = [
	"close", "play", "pause", "menu", "bell", "undo", "rot_l", "rot_r", "follow", "follow_off",
	"build", "path", "queue", "scenery", "demolish", "park", "views", "lock", "no", "check",
	"warn", "smile", "flat_face", "frown", "cash", "guests", "star", "cup", "gear", "back",
	"locate", "up", "up2", "flat", "down", "down2", "curve_l", "curve_r", "straight", "lean_l",
	"level", "lean_r", "switch", "elements", "lift", "extras", "test", "flag", "coin", "book",
	"ride", "stall", "staff", "plus", "minus", "trash", "info", "loop", "bench", "bin",
	"hammer", "money", "coaster", "carousel", "cups", "ship", "burger", "fries", "drink", "restroom",
	"gentle", "thrill", "sun", "cloud_sun", "cloud", "rain", "storm", "snow", "flask", "megaphone",
	"corkscrew", "inline_roll", "half_loop", "helix", "sbend", "launch", "up3", "down3", "brakes", "photo",
	"splash_pool", "platform", "dice", "camelback", "overbank", "outward_bank", "tilt", "lean_curve", "help", "walls", "colors", "garden",
	"land", "land_raise", "land_level", "land_smooth", "land_water", "land_buy", "land_paint",
	# The three ways to finish a coaster (Finish it for me).
	"fin_simple", "fin_gentle", "fin_wild",
	# Drawn by UiShowIcons: the fireworks effects, the show and VIP icons.
	"fx_peony", "fx_ring", "fx_willow", "fx_crackle", "fx_comet", "fx_palm", "fx_strobe", "fx_fountain",
	"fireworks", "vip", "wish_open", "stop", "copy", "paste", "select_box", "zoom_in", "zoom_out", "to_start",
	"sw_red", "sw_gold", "sw_green", "sw_blue", "sw_violet", "sw_white",
	# Move a whole ride (UX 5.11).
	"move",
]

const NAVY: Color = UiTheme.INK
const STEEL: Color = Color("5b6fa8")
const ROYAL: Color = Color("2b5be3")
const GREEN: Color = Color("2fa04a")
const BROWN: Color = Color("b8692e")
const COIN_DARK: Color = Color("c98a06")

## The colors an icon wears on a light face: [main, accent].
const NATIVE: Dictionary[StringName, Array] = {
	&"close": [NAVY, NAVY], &"plus": [GREEN, GREEN], &"minus": [UiTheme.RED_DARK, UiTheme.RED_DARK],
	&"play": [GREEN, GREEN], &"pause": [NAVY, NAVY], &"menu": [NAVY, UiTheme.SKY],
	&"bell": [UiTheme.MUSTARD, UiTheme.ORANGE], &"undo": [ROYAL, UiTheme.SKY],
	&"rot_l": [ROYAL, UiTheme.SKY], &"rot_r": [ROYAL, UiTheme.SKY],
	&"follow": [ROYAL, UiTheme.ORANGE], &"follow_off": [STEEL, STEEL], &"locate": [ROYAL, UiTheme.ORANGE], &"move": [ROYAL, UiTheme.ORANGE],
	&"build": [STEEL, UiTheme.ORANGE], &"hammer": [STEEL, UiTheme.ORANGE],
	&"path": [STEEL, UiTheme.MUSTARD], &"queue": [UiTheme.SKY, NAVY],
	&"scenery": [GREEN, BROWN], &"demolish": [UiTheme.RED_DARK, Color("ffb3b8")], &"trash": [UiTheme.RED_DARK, Color("ffb3b8")],
	&"park": [UiTheme.SKY, UiTheme.ORANGE], &"views": [ROYAL, Color("4edba6")],
	&"lock": [STEEL, UiTheme.MUSTARD], &"no": [UiTheme.RED_DARK, UiTheme.RED_DARK],
	&"check": [GREEN, GREEN], &"warn": [Color("e06b00"), NAVY],
	&"smile": [UiTheme.MUSTARD, NAVY], &"flat_face": [UiTheme.MUSTARD, NAVY], &"frown": [UiTheme.MUSTARD, NAVY],
	&"cash": [UiTheme.MUSTARD, COIN_DARK], &"money": [UiTheme.MUSTARD, COIN_DARK], &"coin": [UiTheme.MUSTARD, COIN_DARK],
	&"guests": [UiTheme.SKY, ROYAL], &"staff": [ROYAL, UiTheme.SKY], &"star": [UiTheme.MUSTARD, UiTheme.ORANGE],
	&"cup": [UiTheme.ORANGE, NAVY], &"gear": [STEEL, UiTheme.ORANGE], &"back": [NAVY, NAVY],
	&"up": [ROYAL, UiTheme.ORANGE], &"up2": [ROYAL, UiTheme.ORANGE], &"flat": [ROYAL, UiTheme.ORANGE],
	&"down": [ROYAL, UiTheme.ORANGE], &"down2": [ROYAL, UiTheme.ORANGE],
	&"curve_l": [ROYAL, UiTheme.ORANGE], &"curve_r": [ROYAL, UiTheme.ORANGE], &"straight": [ROYAL, UiTheme.ORANGE],
	&"lean_l": [ROYAL, UiTheme.ORANGE], &"level": [ROYAL, UiTheme.ORANGE], &"lean_r": [ROYAL, UiTheme.ORANGE],
	&"switch": [ROYAL, UiTheme.ORANGE], &"elements": [ROYAL, UiTheme.ORANGE], &"loop": [ROYAL, UiTheme.ORANGE],
	&"lift": [ROYAL, UiTheme.ORANGE], &"extras": [NAVY, UiTheme.SKY],
	&"test": [Color("8450e6"), Color("4edba6")], &"flag": [UiTheme.RED, STEEL],
	&"book": [UiTheme.SKY, UiTheme.CREAM], &"info": [UiTheme.SKY, UiTheme.CREAM],
	&"ride": [UiTheme.RED, UiTheme.SKY], &"coaster": [UiTheme.RED, UiTheme.SKY],
	&"carousel": [Color("e83e9c"), UiTheme.MUSTARD], &"gentle": [Color("12b5b0"), UiTheme.MUSTARD],
	&"thrill": [Color("8450e6"), UiTheme.ORANGE], &"cups": [Color("e83e9c"), UiTheme.SKY],
	&"ship": [ROYAL, UiTheme.CREAM], &"stall": [UiTheme.RED, UiTheme.MUSTARD],
	&"burger": [Color("ffa23a"), Color("8a4a1f")], &"fries": [UiTheme.RED, UiTheme.MUSTARD],
	&"drink": [UiTheme.SKY, UiTheme.RED], &"restroom": [ROYAL, Color("ff8fc4")],
	&"bench": [UiTheme.ORANGE, STEEL], &"bin": [GREEN, STEEL],
	&"sun": [UiTheme.MUSTARD, UiTheme.ORANGE], &"moon": [Color("e9d98c"), ROYAL], &"dusk": [UiTheme.ORANGE, ROYAL], &"dawn": [UiTheme.MUSTARD, GREEN],
	&"cloud_sun": [STEEL, UiTheme.MUSTARD], &"cloud": [STEEL, STEEL],
	&"rain": [STEEL, UiTheme.SKY], &"storm": [STEEL, UiTheme.MUSTARD], &"snow": [STEEL, UiTheme.SKY],
	&"flask": [ROYAL, Color("12b5b0")], &"megaphone": [Color("e83e9c"), UiTheme.MUSTARD],
	&"corkscrew": [ROYAL, UiTheme.ORANGE], &"inline_roll": [ROYAL, UiTheme.ORANGE], &"half_loop": [ROYAL, UiTheme.ORANGE],
	&"helix": [ROYAL, UiTheme.ORANGE], &"sbend": [ROYAL, UiTheme.ORANGE], &"launch": [ROYAL, UiTheme.ORANGE],
	&"up3": [ROYAL, UiTheme.ORANGE], &"down3": [ROYAL, UiTheme.ORANGE], &"brakes": [UiTheme.RED_DARK, UiTheme.MUSTARD], &"photo": [ROYAL, UiTheme.MUSTARD],
	&"splash_pool": [ROYAL, UiTheme.SKY], &"platform": [ROYAL, UiTheme.ORANGE],
	&"dice": [UiTheme.SKY, ROYAL], &"camelback": [ROYAL, UiTheme.ORANGE],
	&"overbank": [ROYAL, UiTheme.ORANGE], &"outward_bank": [ROYAL, UiTheme.ORANGE],
	&"tilt": [ROYAL, UiTheme.ORANGE], &"lean_curve": [ROYAL, UiTheme.ORANGE],
	&"help": [UiTheme.SKY, UiTheme.CREAM], &"walls": [Color("d9663a"), UiTheme.CREAM],
	&"colors": [Color("e8c58a"), NAVY], &"garden": [Color("e83e9c"), GREEN],
	&"fin_simple": [ROYAL, UiTheme.ORANGE], &"fin_gentle": [Color("12b5b0"), UiTheme.MUSTARD], &"fin_wild": [Color("8450e6"), UiTheme.ORANGE],
	&"land": [GREEN, BROWN], &"land_raise": [GREEN, BROWN], &"land_level": [GREEN, BROWN],
	&"land_paint": [GREEN, BROWN], &"land_smooth": [GREEN, BROWN], &"land_water": [ROYAL, BROWN], &"land_buy": [GREEN, COIN_DARK],
	&"fx_peony": [UiTheme.RED, UiTheme.MUSTARD], &"fx_ring": [Color("8450e6"), UiTheme.SKY], &"fx_willow": [COIN_DARK, UiTheme.ORANGE],
	&"fx_crackle": [UiTheme.ORANGE, NAVY], &"fx_comet": [ROYAL, UiTheme.SKY], &"fx_palm": [GREEN, BROWN],
	&"fx_strobe": [Color("e83e9c"), NAVY], &"fx_fountain": [Color("12b5b0"), UiTheme.MUSTARD],
	&"fireworks": [UiTheme.RED, UiTheme.MUSTARD], &"vip": [UiTheme.MUSTARD, UiTheme.ORANGE], &"wish_open": [STEEL, UiTheme.MUSTARD],
}


## The main and accent colors of an icon on a light face.
static func native(icon: StringName) -> Array[Color]:
	var pair: Array = NATIVE.get(icon, [NAVY, UiTheme.SKY])
	return [pair[0] as Color, pair[1] as Color]


## The accent for a main color: lighter on a dark color, darker on a light one.
static func accent_of(c: Color) -> Color:
	return c.lightened(0.5) if c.get_luminance() < 0.45 else c.darkened(0.28)


## Draws one icon. line is the stroke width in pixels, 0 picks one from size.
## accent with zero alpha means derive it from the main color.
static func draw(item: CanvasItem, icon: StringName, rect: Rect2, color: Color, line: float = 0.0, accent: Color = Color(0, 0, 0, 0)) -> void:
	var s: float = minf(rect.size.x, rect.size.y)
	var box: Rect2 = Rect2(rect.position + (rect.size - Vector2(s, s)) * 0.5, Vector2(s, s))
	var m: Color = color
	var a: Color = accent if accent.a > 0.0 else accent_of(color)
	var w: float = line if line > 0.0 else maxf(2.0, s * 0.12)
	match icon:
		&"close":
			_line(item, box, 0.26, 0.26, 0.74, 0.74, w * 1.25, m)
			_line(item, box, 0.74, 0.26, 0.26, 0.74, w * 1.25, m)
		&"plus":
			_line(item, box, 0.5, 0.22, 0.5, 0.78, w * 1.3, m)
			_line(item, box, 0.22, 0.5, 0.78, 0.5, w * 1.3, m)
		&"minus":
			_line(item, box, 0.22, 0.5, 0.78, 0.5, w * 1.3, m)
		&"play":
			_poly(item, box, [0.3, 0.16, 0.84, 0.5, 0.3, 0.84], m)
			_poly(item, box, [0.3, 0.16, 0.5, 0.3, 0.3, 0.5], a)
		&"pause":
			_rr(item, box, 0.24, 0.18, 0.2, 0.64, 0.08, m)
			_rr(item, box, 0.56, 0.18, 0.2, 0.64, 0.08, m)
		&"menu":
			_line(item, box, 0.2, 0.3, 0.8, 0.3, w * 1.2, m)
			_line(item, box, 0.2, 0.5, 0.8, 0.5, w * 1.2, a)
			_line(item, box, 0.2, 0.7, 0.8, 0.7, w * 1.2, m)
		&"bell":
			_disc(item, box, 0.5, 0.18, 0.06, a)
			_disc(item, box, 0.5, 0.42, 0.26, m)
			_poly(item, box, [0.24, 0.42, 0.76, 0.42, 0.86, 0.72, 0.14, 0.72], m)
			_rr(item, box, 0.1, 0.66, 0.8, 0.12, 0.06, a)
			_disc(item, box, 0.5, 0.84, 0.08, a)
		&"undo":
			_arc(item, box, 0.5, 0.58, 0.26, PI * 1.15, PI * 2.3, w * 1.3, m)
			_poly(item, box, [0.1, 0.5, 0.36, 0.18, 0.44, 0.58], m)
			_disc(item, box, 0.5, 0.58, 0.07, a)
		&"rot_l":
			_arc(item, box, 0.5, 0.5, 0.28, PI * 0.1, PI * 1.5, w * 1.3, m)
			_poly(item, box, [0.1, 0.4, 0.38, 0.28, 0.28, 0.58], m)
			_disc(item, box, 0.5, 0.5, 0.08, a)
		&"rot_r":
			_arc(item, box, 0.5, 0.5, 0.28, PI * 1.5, PI * 2.9, w * 1.3, m)
			_poly(item, box, [0.9, 0.4, 0.62, 0.28, 0.72, 0.58], m)
			_disc(item, box, 0.5, 0.5, 0.08, a)
		&"follow", &"locate", &"follow_off":
			_ring(item, box, 0.5, 0.5, 0.3, w, m)
			if icon != &"follow_off":
				_disc(item, box, 0.5, 0.5, 0.14, a)
			_line(item, box, 0.5, 0.08, 0.5, 0.24, w, m)
			_line(item, box, 0.5, 0.76, 0.5, 0.92, w, m)
			_line(item, box, 0.08, 0.5, 0.24, 0.5, w, m)
			_line(item, box, 0.76, 0.5, 0.92, 0.5, w, m)
		&"move":
			# Four arrows crossing: a cross of thick bars with a head at
			# each end, and the accent at the middle.
			_line(item, box, 0.5, 0.2, 0.5, 0.8, w * 1.3, m)
			_line(item, box, 0.2, 0.5, 0.8, 0.5, w * 1.3, m)
			_poly(item, box, [0.5, 0.04, 0.68, 0.24, 0.32, 0.24], m)
			_poly(item, box, [0.5, 0.96, 0.32, 0.76, 0.68, 0.76], m)
			_poly(item, box, [0.04, 0.5, 0.24, 0.32, 0.24, 0.68], m)
			_poly(item, box, [0.96, 0.5, 0.76, 0.68, 0.76, 0.32], m)
			_disc(item, box, 0.5, 0.5, 0.1, a)
		&"build", &"hammer":
			_line(item, box, 0.24, 0.8, 0.6, 0.44, w * 1.5, a)
			_bar(item, box, 0.64, 0.38, 0.0, 0.28, 0.12, m, PI * 0.25)
			_bar(item, box, 0.64, 0.38, 0.0, 0.2, 0.04, a.lightened(0.5), PI * 0.25)
		&"path":
			_poly(item, box, [0.34, 0.12, 0.66, 0.12, 0.92, 0.88, 0.08, 0.88], m)
			_rr(item, box, 0.46, 0.2, 0.08, 0.14, 0.03, a)
			_rr(item, box, 0.45, 0.46, 0.1, 0.16, 0.03, a)
			_rr(item, box, 0.44, 0.74, 0.12, 0.14, 0.03, a)
		&"queue":
			_rr(item, box, 0.14, 0.34, 0.08, 0.5, 0.04, m)
			_rr(item, box, 0.78, 0.34, 0.08, 0.5, 0.04, m)
			_disc(item, box, 0.18, 0.3, 0.09, a)
			_disc(item, box, 0.82, 0.3, 0.09, a)
			_path(item, box, [0.2, 0.36, 0.35, 0.5, 0.5, 0.54, 0.65, 0.5, 0.8, 0.36], w, a)
		&"scenery":
			_rr(item, box, 0.44, 0.52, 0.12, 0.36, 0.05, a)
			_disc(item, box, 0.5, 0.3, 0.22, m)
			_disc(item, box, 0.32, 0.46, 0.16, m)
			_disc(item, box, 0.68, 0.46, 0.16, m)
		&"demolish", &"trash":
			_rr(item, box, 0.2, 0.2, 0.6, 0.11, 0.05, m)
			_rr(item, box, 0.38, 0.1, 0.24, 0.12, 0.05, a)
			_rr(item, box, 0.26, 0.34, 0.48, 0.54, 0.1, m)
			_line(item, box, 0.42, 0.46, 0.42, 0.76, w * 0.8, a)
			_line(item, box, 0.58, 0.46, 0.58, 0.76, w * 0.8, a)
		&"park":
			_rr(item, box, 0.16, 0.52, 0.18, 0.36, 0.06, m)
			_rr(item, box, 0.41, 0.3, 0.18, 0.58, 0.06, a)
			_rr(item, box, 0.66, 0.14, 0.18, 0.74, 0.06, m)
		&"views":
			_poly(item, box, _lens(0.5, 0.5, 0.42, 0.26), m)
			_disc(item, box, 0.5, 0.5, 0.17, a)
			_disc(item, box, 0.5, 0.5, 0.08, NAVY if m.get_luminance() > 0.3 else Color.WHITE)
		&"lock":
			_arc(item, box, 0.5, 0.42, 0.18, PI, TAU, w * 1.2, a)
			_line(item, box, 0.32, 0.42, 0.32, 0.5, w * 1.2, a)
			_line(item, box, 0.68, 0.42, 0.68, 0.5, w * 1.2, a)
			_rr(item, box, 0.2, 0.46, 0.6, 0.42, 0.1, m)
			_disc(item, box, 0.5, 0.64, 0.07, NAVY if m.get_luminance() > 0.3 else Color.WHITE)
		&"no":
			_ring(item, box, 0.5, 0.5, 0.34, w * 1.2, m)
			_line(item, box, 0.28, 0.28, 0.72, 0.72, w * 1.2, m)
		&"check":
			_path(item, box, [0.2, 0.54, 0.42, 0.74, 0.8, 0.28], w * 1.6, m)
		&"warn":
			_poly(item, box, [0.5, 0.08, 0.94, 0.84, 0.06, 0.84], m)
			_disc(item, box, 0.5, 0.1, 0.06, m)
			_disc(item, box, 0.93, 0.83, 0.06, m)
			_disc(item, box, 0.07, 0.83, 0.06, m)
			var mark: Color = NAVY if m.get_luminance() > 0.3 else Color.WHITE
			_line(item, box, 0.5, 0.36, 0.5, 0.56, w * 1.1, mark)
			_disc(item, box, 0.5, 0.71, 0.055, mark)
		&"smile", &"flat_face", &"frown":
			_disc(item, box, 0.5, 0.5, 0.42, m)
			_disc(item, box, 0.36, 0.42, 0.06, a)
			_disc(item, box, 0.64, 0.42, 0.06, a)
			if icon == &"smile":
				_arc(item, box, 0.5, 0.5, 0.22, PI * 0.15, PI * 0.85, w, a)
			elif icon == &"frown":
				_arc(item, box, 0.5, 0.8, 0.2, PI * 1.15, PI * 1.85, w, a)
			else:
				_line(item, box, 0.36, 0.68, 0.64, 0.68, w, a)
		&"cash", &"money", &"coin":
			_disc(item, box, 0.5, 0.5, 0.44, a)
			_disc(item, box, 0.5, 0.5, 0.37, m)
			_arc(item, box, 0.5, 0.4, 0.12, PI * 0.5, PI * 2.0, w * 0.8, a)
			_arc(item, box, 0.5, 0.6, 0.12, PI * 1.5, PI * 3.0, w * 0.8, a)
			_line(item, box, 0.5, 0.2, 0.5, 0.8, w * 0.7, a)
		&"guests":
			_disc(item, box, 0.7, 0.32, 0.14, a)
			_rr(item, box, 0.5, 0.5, 0.42, 0.38, 0.18, a)
			_disc(item, box, 0.36, 0.3, 0.17, m)
			_rr(item, box, 0.1, 0.52, 0.52, 0.38, 0.22, m)
		&"staff":
			_disc(item, box, 0.5, 0.28, 0.18, m)
			_rr(item, box, 0.2, 0.52, 0.6, 0.38, 0.24, m)
			_poly(item, box, [0.42, 0.52, 0.58, 0.52, 0.5, 0.7], a)
		&"star":
			_poly(item, box, [0.5, 0.06, 0.63, 0.36, 0.95, 0.38, 0.7, 0.59, 0.78, 0.9, 0.5, 0.73, 0.22, 0.9, 0.3, 0.59, 0.05, 0.38, 0.37, 0.36], m)
			_poly(item, box, [0.5, 0.06, 0.63, 0.36, 0.5, 0.42, 0.37, 0.36], a.lightened(0.4))
		&"cup":
			_arc(item, box, 0.76, 0.5, 0.13, PI * 1.5, PI * 2.5, w * 1.1, m)
			_rr(item, box, 0.14, 0.3, 0.6, 0.54, 0.14, m)
			_rr(item, box, 0.14, 0.3, 0.6, 0.12, 0.06, a)
			_line(item, box, 0.32, 0.1, 0.32, 0.2, w * 0.8, a)
			_line(item, box, 0.5, 0.1, 0.5, 0.2, w * 0.8, a)
		&"gear":
			for i: int in 8:
				var ang: float = TAU * i / 8.0
				_bar(item, box, 0.5 + cos(ang) * 0.32, 0.5 + sin(ang) * 0.32, 0.0, 0.1, 0.075, m, ang)
			_disc(item, box, 0.5, 0.5, 0.3, m)
			_disc(item, box, 0.5, 0.5, 0.13, a)
		&"back":
			_path(item, box, [0.82, 0.5, 0.22, 0.5], w * 1.3, m)
			_path(item, box, [0.46, 0.24, 0.2, 0.5, 0.46, 0.76], w * 1.3, m)
		&"up", &"up2", &"flat", &"down", &"down2":
			var y0: float = 0.5
			var y1: float = 0.5
			match icon:
				&"up":
					y0 = 0.68
					y1 = 0.34
				&"up2":
					y0 = 0.84
					y1 = 0.16
				&"down":
					y0 = 0.34
					y1 = 0.68
				&"down2":
					y0 = 0.16
					y1 = 0.84
			_rr(item, box, 0.06, 0.88, 0.88, 0.07, 0.035, a)
			var xm: float = 0.5
			var ym: float = (y0 + y1) * 0.5
			_line(item, box, xm, ym, xm, 0.88, w * 0.9, a)
			_line(item, box, 0.16, y0, 0.84, y1, w * 1.6, m)
		&"curve_l":
			_arc(item, box, 0.78, 0.8, 0.5, PI, PI * 1.5, w * 1.6, m)
			_poly(item, box, [0.28, 0.1, 0.46, 0.36, 0.1, 0.34], m)
			_disc(item, box, 0.78, 0.8, 0.07, a)
		&"curve_r":
			_arc(item, box, 0.22, 0.8, 0.5, PI * 1.5, TAU, w * 1.6, m)
			_poly(item, box, [0.72, 0.1, 0.54, 0.36, 0.9, 0.34], m)
			_disc(item, box, 0.22, 0.8, 0.07, a)
		&"straight":
			_line(item, box, 0.5, 0.9, 0.5, 0.34, w * 1.6, m)
			_poly(item, box, [0.5, 0.08, 0.26, 0.4, 0.74, 0.4], m)
			_line(item, box, 0.5, 0.82, 0.5, 0.7, w * 0.8, a)
			_line(item, box, 0.5, 0.6, 0.5, 0.5, w * 0.8, a)
		&"lean_l", &"level", &"lean_r":
			var ya: float = 0.5
			var yb: float = 0.5
			if icon == &"lean_l":
				ya = 0.72
				yb = 0.3
			elif icon == &"lean_r":
				ya = 0.3
				yb = 0.72
			_rr(item, box, 0.06, 0.88, 0.88, 0.07, 0.035, a)
			_line(item, box, 0.5, 0.5, 0.5, 0.88, w, a)
			_line(item, box, 0.16, ya, 0.84, yb, w * 1.8, m)
			_disc(item, box, 0.16, ya, 0.07, a)
			_disc(item, box, 0.84, yb, 0.07, a)
		&"switch":
			_line(item, box, 0.16, 0.34, 0.74, 0.34, w * 1.2, m)
			_poly(item, box, [0.92, 0.34, 0.64, 0.12, 0.64, 0.56], m)
			_line(item, box, 0.84, 0.68, 0.26, 0.68, w * 1.2, a)
			_poly(item, box, [0.08, 0.68, 0.36, 0.46, 0.36, 0.9], a)
		&"elements", &"loop":
			_ring(item, box, 0.5, 0.4, 0.28, w * 1.4, m)
			_disc(item, box, 0.5, 0.68, 0.06, m)
			_line(item, box, 0.08, 0.84, 0.44, 0.72, w * 1.3, m)
			_line(item, box, 0.56, 0.72, 0.92, 0.84, w * 1.3, m)
			_line(item, box, 0.3, 0.64, 0.3, 0.9, w * 0.8, a)
			_line(item, box, 0.7, 0.64, 0.7, 0.9, w * 0.8, a)
		&"lift":
			_line(item, box, 0.1, 0.82, 0.9, 0.26, w * 1.6, m)
			for i: int in 3:
				var t: float = 0.28 + 0.24 * i
				var cy: float = 0.82 - (t - 0.1) / 0.8 * 0.56
				_path(item, box, [t - 0.05, cy + 0.14, t + 0.03, cy + 0.04, t - 0.05, cy - 0.06], w * 0.8, a)
		&"extras":
			_disc(item, box, 0.2, 0.5, 0.11, m)
			_disc(item, box, 0.5, 0.5, 0.11, a)
			_disc(item, box, 0.8, 0.5, 0.11, m)
		&"corkscrew":
			_line(item, box, 0.06, 0.86, 0.94, 0.86, w * 0.7, a)
			var coil: Array = []
			for i: int in 33:
				var u: float = i / 32.0
				var th: float = u * TAU * 2.0
				coil.append(0.14 + 0.72 * u + 0.1 * cos(th))
				coil.append(0.46 + 0.3 * sin(th))
			_path(item, box, coil, w * 1.1, m)
		&"inline_roll":
			_line(item, box, 0.06, 0.5, 0.94, 0.5, w * 0.8, a)
			_arc(item, box, 0.5, 0.5, 0.3, -PI * 0.15, PI * 1.45, w * 1.3, m)
			_poly(item, box, [0.22, 0.42, 0.2, 0.72, 0.46, 0.62], m)
		&"half_loop":
			_line(item, box, 0.06, 0.86, 0.3, 0.86, w * 1.4, m)
			_arc(item, box, 0.5, 0.56, 0.2, PI, TAU, w * 1.4, m)
			_line(item, box, 0.7, 0.56, 0.7, 0.62, w * 1.4, m)
			_poly(item, box, [0.7, 0.9, 0.52, 0.6, 0.88, 0.6], m)
			_line(item, box, 0.1, 0.94, 0.9, 0.94, w * 0.6, a)
		&"helix":
			for k: int in 3:
				var ring: Array = []
				for i: int in 25:
					var th2: float = i / 24.0 * TAU
					ring.append(0.5 + 0.34 * cos(th2))
					ring.append(0.26 + 0.24 * k + 0.1 * sin(th2))
				_path(item, box, ring, w * 1.0, m if k != 1 else a)
		&"camelback":
			# One long crest: level track, a rounded hill, level track.
			var crest: Array = []
			for i: int in 25:
				var u3: float = i / 24.0
				crest.append(0.06 + 0.88 * u3)
				crest.append(0.78 - 0.5 * pow(sin(u3 * PI), 1.6))
			_path(item, box, crest, w * 1.5, m)
			_line(item, box, 0.1, 0.9, 0.9, 0.9, w * 0.6, a)
		&"overbank":
			# A turn whose track is tilted past upright, the rail leaning over the curve.
			_line(item, box, 0.06, 0.9, 0.94, 0.9, w * 0.6, a)
			_arc(item, box, 0.56, 0.62, 0.3, PI * 0.95, PI * 1.9, w * 1.4, m)
			_line(item, box, 0.2, 0.22, 0.04, 0.4, w * 1.5, a)
			_poly(item, box, [0.04, 0.4, 0.12, 0.2, 0.26, 0.38], a)
		&"tilt":
			# The trapdoor: track comes in level, ends at a hinge and swings down.
			_line(item, box, 0.06, 0.24, 0.46, 0.24, w * 1.5, m)
			_line(item, box, 0.46, 0.24, 0.46, 0.9, w * 1.5, m)
			_arc(item, box, 0.46, 0.24, 0.36, PI * 0.08, PI * 0.36, w * 1.0, a)
			_poly(item, box, [0.52, 0.62, 0.7, 0.66, 0.6, 0.48], a)
			_disc(item, box, 0.46, 0.24, 0.07, a)
		&"fin_simple":
			# A plain straight run home to a flag.
			_line(item, box, 0.06, 0.66, 0.76, 0.66, w * 1.6, m)
			_line(item, box, 0.84, 0.88, 0.84, 0.18, w * 0.8, a)
			_poly(item, box, [0.84, 0.18, 0.84, 0.5, 0.56, 0.34], a)
		&"fin_gentle":
			# A low smooth wave.
			var wave: Array = []
			for i: int in 25:
				var uw: float = i / 24.0
				wave.append(0.06 + 0.88 * uw)
				wave.append(0.56 - 0.14 * sin(uw * TAU))
			_path(item, box, wave, w * 1.6, m)
			_line(item, box, 0.06, 0.88, 0.94, 0.88, w * 0.6, a)
			_disc(item, box, 0.94, 0.56, 0.07, a)
		&"fin_wild":
			# A tall hill and a loop.
			var big: Array = []
			for i: int in 17:
				var ub: float = i / 16.0
				big.append(0.06 + 0.4 * ub)
				big.append(0.86 - 0.72 * sin(ub * PI))
			_path(item, box, big, w * 1.5, m)
			_ring(item, box, 0.72, 0.6, 0.2, w * 1.4, m)
			_line(item, box, 0.46, 0.86, 0.94, 0.86, w * 0.6, a)
			_disc(item, box, 0.3, 0.14, 0.06, a)
		&"lean_curve":
			# A flat turn seen from above, with the rail leaning in at its middle.
			_line(item, box, 0.06, 0.9, 0.94, 0.9, w * 0.6, a)
			_arc(item, box, 0.1, 0.9, 0.7, -PI * 0.5, 0.0, w * 1.5, m)
			_line(item, box, 0.5, 0.3, 0.7, 0.12, w * 1.6, a)
			_poly(item, box, [0.7, 0.12, 0.54, 0.14, 0.68, 0.3], a)
		&"outward_bank":
			# A hill whose track leans away from the middle of the turn.
			var hill: Array = []
			for i: int in 25:
				var u4: float = i / 24.0
				hill.append(0.08 + 0.84 * u4)
				hill.append(0.82 - 0.5 * sin(u4 * PI))
			_path(item, box, hill, w * 1.4, m)
			_line(item, box, 0.5, 0.32, 0.72, 0.12, w * 1.6, a)
			_poly(item, box, [0.72, 0.12, 0.58, 0.14, 0.7, 0.28], a)
		&"sbend":
			var snake: Array = []
			for i: int in 25:
				var u2: float = i / 24.0
				snake.append(0.2 + 0.6 * (0.5 - 0.5 * cos(u2 * PI)))
				snake.append(0.9 - 0.8 * u2)
			_path(item, box, snake, w * 1.7, m)
			_disc(item, box, 0.2, 0.9, 0.07, a)
			_poly(item, box, [0.8, 0.06, 0.64, 0.28, 0.96, 0.28], m)
		&"launch":
			for k: int in 3:
				var x0: float = 0.12 + 0.26 * k
				_path(item, box, [x0, 0.22, x0 + 0.2, 0.5, x0, 0.78], w * 1.5, m if k != 0 else a)
		&"up3", &"down3":
			var up: bool = icon == &"up3"
			_rr(item, box, 0.06, 0.88, 0.88, 0.07, 0.035, a)
			_line(item, box, 0.5, 0.82, 0.5, 0.3 if up else 0.18, w * 1.8, m)
			if up:
				_poly(item, box, [0.5, 0.06, 0.28, 0.36, 0.72, 0.36], m)
			else:
				_poly(item, box, [0.5, 0.78, 0.28, 0.48, 0.72, 0.48], m)
				_line(item, box, 0.5, 0.18, 0.5, 0.5, w * 1.8, m)
		&"brakes":
			_line(item, box, 0.08, 0.5, 0.92, 0.5, w * 0.8, a)
			_rr(item, box, 0.34, 0.24, 0.1, 0.52, 0.03, m)
			_rr(item, box, 0.56, 0.24, 0.1, 0.52, 0.03, m)
		&"photo":
			_rr(item, box, 0.1, 0.3, 0.8, 0.52, 0.1, m)
			_rr(item, box, 0.34, 0.2, 0.3, 0.14, 0.04, m)
			_ring(item, box, 0.5, 0.56, 0.16, w * 1.1, a)
		&"splash_pool":
			# A drop above two waves.
			_poly(item, box, [0.5, 0.06, 0.34, 0.34, 0.5, 0.42, 0.66, 0.34], m)
			for k: int in 2:
				var wave: Array = []
				for i: int in 17:
					var u3: float = i / 16.0
					wave.append(0.1 + 0.8 * u3)
					wave.append(0.62 + 0.2 * k + 0.07 * sin(u3 * TAU * 2.0))
				_path(item, box, wave, w * 1.3, m if k == 0 else a)
		&"platform":
			# A platform with a train standing at it.
			_rr(item, box, 0.06, 0.74, 0.88, 0.12, 0.04, a)
			_rr(item, box, 0.14, 0.34, 0.72, 0.34, 0.08, m)
			_rr(item, box, 0.24, 0.42, 0.16, 0.14, 0.03, a)
			_rr(item, box, 0.6, 0.42, 0.16, 0.14, 0.03, a)
		&"test":
			_poly(item, box, [0.38, 0.1, 0.62, 0.1, 0.62, 0.38, 0.88, 0.84, 0.12, 0.84, 0.38, 0.38], m)
			_poly(item, box, [0.3, 0.6, 0.7, 0.6, 0.88, 0.84, 0.12, 0.84], a)
			_rr(item, box, 0.3, 0.06, 0.4, 0.1, 0.05, m)
		&"flag":
			_rr(item, box, 0.2, 0.08, 0.09, 0.84, 0.045, a)
			_poly(item, box, [0.29, 0.14, 0.52, 0.2, 0.74, 0.14, 0.86, 0.2, 0.86, 0.56, 0.74, 0.5, 0.52, 0.56, 0.29, 0.5], m)
		&"book", &"info":
			_disc(item, box, 0.5, 0.5, 0.44, m)
			_disc(item, box, 0.5, 0.28, 0.065, a)
			_rr(item, box, 0.44, 0.4, 0.12, 0.34, 0.05, a)
		&"ride", &"coaster":
			_rr(item, box, 0.06, 0.9, 0.88, 0.06, 0.03, a)
			var pts: Array = []
			for i: int in 17:
				var u: float = i / 16.0
				pts.append(0.08 + 0.84 * u)
				pts.append(0.62 - 0.4 * sin(u * PI * 1.5 - 0.3) * (0.5 + 0.5 * sin(u * PI)))
			for i: int in [3, 7, 11, 15]:
				_line(item, box, pts[i * 2], pts[i * 2 + 1], pts[i * 2], 0.9, w * 0.7, a)
			_path(item, box, pts, w * 1.7, m)
		&"carousel":
			_rr(item, box, 0.12, 0.8, 0.76, 0.12, 0.06, m)
			_line(item, box, 0.28, 0.4, 0.28, 0.8, w * 0.8, a)
			_line(item, box, 0.5, 0.4, 0.5, 0.8, w * 0.8, a)
			_line(item, box, 0.72, 0.4, 0.72, 0.8, w * 0.8, a)
			_poly(item, box, [0.5, 0.1, 0.92, 0.42, 0.08, 0.42], m)
			_poly(item, box, [0.5, 0.1, 0.62, 0.42, 0.38, 0.42], a)
			_disc(item, box, 0.5, 0.1, 0.05, a)
		&"gentle":
			_line(item, box, 0.5, 0.44, 0.26, 0.92, w, a)
			_line(item, box, 0.5, 0.44, 0.74, 0.92, w, a)
			_ring(item, box, 0.5, 0.44, 0.32, w * 1.3, m)
			_line(item, box, 0.5, 0.12, 0.5, 0.76, w * 0.6, a)
			_line(item, box, 0.18, 0.44, 0.82, 0.44, w * 0.6, a)
			_disc(item, box, 0.5, 0.44, 0.08, a)
			_disc(item, box, 0.5, 0.12, 0.06, m)
			_disc(item, box, 0.82, 0.44, 0.06, m)
			_disc(item, box, 0.18, 0.44, 0.06, m)
			_disc(item, box, 0.5, 0.76, 0.06, m)
		&"thrill":
			_rr(item, box, 0.2, 0.1, 0.12, 0.8, 0.05, m)
			_rr(item, box, 0.68, 0.1, 0.12, 0.8, 0.05, m)
			_rr(item, box, 0.2, 0.08, 0.6, 0.1, 0.05, m)
			_rr(item, box, 0.36, 0.42, 0.28, 0.16, 0.06, a)
			_poly(item, box, [0.38, 0.64, 0.62, 0.64, 0.5, 0.84], a)
		&"cups":
			_ring(item, box, 0.5, 0.5, 0.4, w * 0.9, m)
			_disc(item, box, 0.5, 0.26, 0.15, a)
			_disc(item, box, 0.27, 0.62, 0.15, a)
			_disc(item, box, 0.73, 0.62, 0.15, a)
			_disc(item, box, 0.5, 0.5, 0.09, m)
		&"ship":
			_line(item, box, 0.5, 0.74, 0.5, 0.1, w * 0.9, m)
			_poly(item, box, [0.56, 0.12, 0.56, 0.58, 0.88, 0.58], a)
			_poly(item, box, [0.44, 0.22, 0.44, 0.58, 0.16, 0.58], a)
			_poly(item, box, [0.06, 0.62, 0.94, 0.62, 0.78, 0.9, 0.22, 0.9], m)
		&"stall":
			_rr(item, box, 0.16, 0.44, 0.68, 0.46, 0.06, a)
			_poly(item, box, [0.1, 0.14, 0.9, 0.14, 0.96, 0.46, 0.04, 0.46], m)
			_poly(item, box, [0.3, 0.14, 0.5, 0.14, 0.48, 0.46, 0.26, 0.46], Color.WHITE)
			_poly(item, box, [0.7, 0.14, 0.9, 0.14, 0.96, 0.46, 0.72, 0.46], Color.WHITE)
			_rr(item, box, 0.3, 0.58, 0.4, 0.14, 0.04, m)
		&"burger":
			_poly(item, box, _dome(0.5, 0.46, 0.38, 0.32), m)
			_rr(item, box, 0.1, 0.48, 0.8, 0.12, 0.06, Color("4fb34a"))
			_rr(item, box, 0.1, 0.58, 0.8, 0.14, 0.07, a)
			_rr(item, box, 0.14, 0.72, 0.72, 0.16, 0.08, m)
		&"fries":
			for i: int in 5:
				_rr(item, box, 0.2 + 0.12 * i, 0.12 + (i % 2) * 0.06, 0.1, 0.5, 0.04, a)
			_poly(item, box, [0.16, 0.44, 0.84, 0.44, 0.74, 0.9, 0.26, 0.9], m)
			_poly(item, box, [0.42, 0.44, 0.58, 0.44, 0.56, 0.9, 0.44, 0.9], Color.WHITE)
		&"drink":
			_line(item, box, 0.58, 0.28, 0.7, 0.06, w * 0.9, a)
			_poly(item, box, [0.22, 0.26, 0.78, 0.26, 0.68, 0.9, 0.32, 0.9], m)
			_rr(item, box, 0.18, 0.2, 0.64, 0.12, 0.05, Color.WHITE)
			_poly(item, box, [0.28, 0.5, 0.72, 0.5, 0.68, 0.9, 0.32, 0.9], a.lerp(m, 0.5))
		&"restroom":
			_disc(item, box, 0.28, 0.2, 0.1, m)
			_rr(item, box, 0.17, 0.34, 0.22, 0.34, 0.08, m)
			_rr(item, box, 0.2, 0.66, 0.06, 0.24, 0.03, m)
			_rr(item, box, 0.3, 0.66, 0.06, 0.24, 0.03, m)
			_disc(item, box, 0.72, 0.2, 0.1, a)
			_poly(item, box, [0.72, 0.34, 0.9, 0.7, 0.54, 0.7], a)
			_rr(item, box, 0.66, 0.66, 0.06, 0.24, 0.03, a)
			_line(item, box, 0.5, 0.1, 0.5, 0.9, w * 0.35, Color(m, 0.4))
		&"bench":
			_rr(item, box, 0.1, 0.28, 0.8, 0.14, 0.06, m)
			_rr(item, box, 0.1, 0.5, 0.8, 0.14, 0.06, m)
			_rr(item, box, 0.16, 0.62, 0.1, 0.28, 0.04, a)
			_rr(item, box, 0.74, 0.62, 0.1, 0.28, 0.04, a)
		&"bin":
			_poly(item, box, [0.24, 0.3, 0.76, 0.3, 0.68, 0.9, 0.32, 0.9], m)
			_rr(item, box, 0.16, 0.2, 0.68, 0.12, 0.05, a)
			_line(item, box, 0.42, 0.44, 0.44, 0.78, w * 0.6, a)
			_line(item, box, 0.58, 0.44, 0.56, 0.78, w * 0.6, a)
		&"sun":
			_sun(item, box, 0.5, 0.5, 0.2, w, m, a)
		&"moon":
			# A crescent: a disc with a smaller one cut out of its upper right.
			_disc(item, box, 0.46, 0.52, 0.3, m)
			_disc(item, box, 0.62, 0.4, 0.25, UiPal.PAPER)
			_disc(item, box, 0.78, 0.2, 0.05, a)
		&"dusk":
			# A half sun sinking into a line, with rays: the day is ending.
			_half_sun(item, box, 0.5, 0.64, 0.26, m)
			for i: int in 5:
				var angle: float = PI + float(i) * PI * 0.25
				_line(item, box, 0.5 + cos(angle) * 0.36, 0.64 + sin(angle) * 0.36, 0.5 + cos(angle) * 0.46, 0.64 + sin(angle) * 0.46, w * 0.7, m)
			_line(item, box, 0.08, 0.66, 0.92, 0.66, w, a)
		&"dawn":
			# A half sun on a line with an arrow up: the day is starting.
			_half_sun(item, box, 0.5, 0.74, 0.26, m)
			_line(item, box, 0.08, 0.76, 0.92, 0.76, w, a)
			_line(item, box, 0.5, 0.5, 0.5, 0.16, w, a)
			_poly(item, box, [0.5, 0.08, 0.38, 0.26, 0.62, 0.26], a)
		&"cloud_sun":
			_sun(item, box, 0.34, 0.34, 0.15, w * 0.8, UiTheme.MUSTARD, UiTheme.ORANGE)
			_cloud(item, box, 0.08, 0.2, 0.84, m)
		&"cloud":
			_cloud(item, box, 0.06, 0.2, 0.88, m)
			_rr(item, box, 0.3, 0.38, 0.2, 0.06, 0.03, a.lightened(0.5))
		&"rain":
			_cloud(item, box, 0.08, 0.04, 0.84, m)
			_line(item, box, 0.3, 0.68, 0.24, 0.9, w, a)
			_line(item, box, 0.5, 0.68, 0.44, 0.9, w, a)
			_line(item, box, 0.7, 0.68, 0.64, 0.9, w, a)
		&"storm":
			_cloud(item, box, 0.08, 0.02, 0.84, m)
			_poly(item, box, [0.54, 0.56, 0.34, 0.8, 0.5, 0.8, 0.42, 0.98, 0.7, 0.7, 0.54, 0.7, 0.62, 0.56], a)
		&"snow":
			_cloud(item, box, 0.08, 0.04, 0.84, m)
			_disc(item, box, 0.3, 0.76, 0.06, a)
			_disc(item, box, 0.5, 0.88, 0.06, a)
			_disc(item, box, 0.7, 0.76, 0.06, a)
		&"flask":
			_rr(item, box, 0.36, 0.1, 0.28, 0.14, 0.05, m)
			_poly(item, box, [0.4, 0.2, 0.6, 0.2, 0.62, 0.46, 0.86, 0.82, 0.14, 0.82, 0.38, 0.46], m)
			_poly(item, box, [0.28, 0.66, 0.72, 0.66, 0.86, 0.82, 0.14, 0.82], a)
			_rr(item, box, 0.12, 0.76, 0.76, 0.14, 0.07, m)
			_disc(item, box, 0.5, 0.52, 0.05, a)
		&"megaphone":
			_poly(item, box, [0.14, 0.4, 0.62, 0.16, 0.62, 0.84, 0.14, 0.6], m)
			_rr(item, box, 0.06, 0.38, 0.14, 0.24, 0.05, a)
			_rr(item, box, 0.2, 0.58, 0.12, 0.28, 0.05, a)
			_arc(item, box, 0.66, 0.5, 0.14, -0.9, 0.9, w * 0.7, a)
			_arc(item, box, 0.66, 0.5, 0.26, -0.8, 0.8, w * 0.7, a)
		&"land":
			# A grassy hill on a slab of earth.
			_rr(item, box, 0.08, 0.66, 0.84, 0.24, 0.06, a)
			_poly(item, box, _dome(0.5, 0.7, 0.42, 0.5), m)
			_disc(item, box, 0.34, 0.42, 0.05, a.lightened(0.6))
		&"land_raise":
			_rr(item, box, 0.08, 0.7, 0.84, 0.2, 0.06, a)
			_poly(item, box, _dome(0.36, 0.74, 0.3, 0.34), m)
			_line(item, box, 0.76, 0.62, 0.76, 0.2, w * 1.1, m)
			_poly(item, box, [0.6, 0.3, 0.76, 0.08, 0.92, 0.3], m)
		&"land_paint":
			# A brush laying a stripe on a slab of earth.
			_rr(item, box, 0.08, 0.7, 0.84, 0.2, 0.06, a)
			_line(item, box, 0.18, 0.62, 0.62, 0.62, w * 1.6, m)
			_line(item, box, 0.76, 0.1, 0.5, 0.46, w * 1.5, a)
			_poly(item, box, [0.38, 0.4, 0.58, 0.5, 0.52, 0.62, 0.34, 0.54], m)
		&"land_level":
			_rr(item, box, 0.08, 0.6, 0.84, 0.3, 0.06, a)
			_rr(item, box, 0.08, 0.52, 0.84, 0.12, 0.05, m)
			_line(item, box, 0.24, 0.28, 0.76, 0.28, w * 1.1, m)
			_poly(item, box, [0.08, 0.28, 0.26, 0.14, 0.26, 0.42], m)
			_poly(item, box, [0.92, 0.28, 0.74, 0.14, 0.74, 0.42], m)
		&"land_smooth":
			# A gently rolling ground with a sweeping arrow over it.
			_rr(item, box, 0.08, 0.66, 0.84, 0.24, 0.06, a)
			var roll: Array = [0.08, 0.7]
			for i: int in 13:
				var t: float = float(i) / 12.0
				roll.append_array([0.08 + 0.84 * t, 0.54 - 0.08 * sin(t * TAU)])
			roll.append_array([0.92, 0.7])
			_poly(item, box, roll, m)
			_arc(item, box, 0.5, 0.44, 0.3, PI * 1.2, PI * 1.8, w * 0.8, m)
			_poly(item, box, [0.64, 0.3, 0.82, 0.16, 0.88, 0.4], m)
		&"land_water":
			# A pond in a dip, with a wave on top.
			_rr(item, box, 0.06, 0.5, 0.88, 0.4, 0.08, a)
			_poly(item, box, _lens(0.5, 0.62, 0.36, 0.16), m)
			_arc(item, box, 0.38, 0.66, 0.08, PI * 1.1, PI * 1.9, w * 0.5, Color.WHITE)
			_arc(item, box, 0.56, 0.66, 0.08, PI * 1.1, PI * 1.9, w * 0.5, Color.WHITE)
			_disc(item, box, 0.5, 0.22, 0.1, m)
			_poly(item, box, [0.42, 0.24, 0.5, 0.06, 0.58, 0.24], m)
		&"land_buy":
			# A plot with a sign post and a coin.
			_rr(item, box, 0.06, 0.7, 0.88, 0.2, 0.06, m)
			_rr(item, box, 0.26, 0.3, 0.07, 0.44, 0.03, a.darkened(0.2))
			_rr(item, box, 0.1, 0.16, 0.42, 0.22, 0.05, m)
			_disc(item, box, 0.7, 0.42, 0.18, UiTheme.MUSTARD)
			_disc(item, box, 0.7, 0.42, 0.1, a)
		&"help":
			# A question mark on a round badge.
			_disc(item, box, 0.5, 0.5, 0.44, m)
			_arc(item, box, 0.5, 0.38, 0.13, PI, TAU + PI * 0.5, w * 0.9, a)
			_line(item, box, 0.5, 0.51, 0.5, 0.6, w * 0.9, a)
			_disc(item, box, 0.5, 0.74, 0.06, a)
		&"walls":
			# A brick wall: rows of bricks with light mortar between.
			_rr(item, box, 0.08, 0.18, 0.84, 0.64, 0.06, m)
			_line(item, box, 0.08, 0.4, 0.92, 0.4, w * 0.5, a)
			_line(item, box, 0.08, 0.6, 0.92, 0.6, w * 0.5, a)
			_line(item, box, 0.5, 0.18, 0.5, 0.4, w * 0.5, a)
			_line(item, box, 0.3, 0.4, 0.3, 0.6, w * 0.5, a)
			_line(item, box, 0.7, 0.4, 0.7, 0.6, w * 0.5, a)
			_line(item, box, 0.5, 0.6, 0.5, 0.82, w * 0.5, a)
		&"colors":
			# A painter's palette with four paint dots and a thumb hole.
			_disc(item, box, 0.5, 0.52, 0.42, m)
			_disc(item, box, 0.68, 0.7, 0.09, UiTheme.CREAM)
			_disc(item, box, 0.3, 0.42, 0.075, UiTheme.RED)
			_disc(item, box, 0.46, 0.27, 0.075, UiTheme.MUSTARD)
			_disc(item, box, 0.66, 0.3, 0.075, GREEN)
			_disc(item, box, 0.28, 0.64, 0.075, ROYAL)
		&"garden":
			# A flower: five petals round a gold middle, a stem and a leaf.
			_line(item, box, 0.5, 0.52, 0.5, 0.92, w * 0.8, a)
			_poly(item, box, [0.5, 0.82, 0.78, 0.62, 0.74, 0.84], a)
			for k: int in 5:
				var ang: float = TAU * k / 5.0 - PI * 0.5
				_disc(item, box, 0.5 + cos(ang) * 0.19, 0.36 + sin(ang) * 0.19, 0.12, m)
			_disc(item, box, 0.5, 0.36, 0.09, UiTheme.MUSTARD)
		&"dice":
			# A die with five pips, tipped a little, over a darker back face.
			_rr(item, box, 0.14, 0.2, 0.7, 0.7, 0.14, a)
			_rr(item, box, 0.16, 0.1, 0.7, 0.7, 0.14, m)
			var pip: Color = NAVY if m.get_luminance() > 0.3 else Color.WHITE
			for spot: Array in [[0.3, 0.24], [0.62, 0.24], [0.46, 0.45], [0.3, 0.66], [0.62, 0.66]]:
				_disc(item, box, spot[0], spot[1], 0.07, pip)
		_:
			# Named by key, not by type, so the icons the front door draws do not
			# load the fireworks editor and, through it, the whole park (src/app/lazy.gd).
			var show: GDScript = Lazy.script(&"show_icons")
			if show.call("has", icon):
				show.call("draw", item, icon, box, m, a, w)
			else:
				_ring(item, box, 0.5, 0.5, 0.3, w, m)


# Shape helpers. Every coordinate is a fraction of the icon box. ---------------

## A sun: a disc with eight short rays.
static func _sun(item: CanvasItem, box: Rect2, cx: float, cy: float, r: float, w: float, m: Color, a: Color) -> void:
	for i: int in 8:
		var angle: float = float(i) * PI * 0.25
		var d: Vector2 = Vector2(cos(angle), sin(angle))
		_line(item, box, cx + d.x * r * 1.5, cy + d.y * r * 1.5, cx + d.x * r * 2.1, cy + d.y * r * 2.1, w * 0.8, a)
	_disc(item, box, cx, cy, r, m)


## The upper half of a disc, flat at the bottom, centered on cx, cy.
static func _half_sun(item: CanvasItem, box: Rect2, cx: float, cy: float, r: float, color: Color) -> void:
	var pts: Array = []
	for i: int in 13:
		var angle: float = PI + float(i) * PI / 12.0
		pts.append(cx + cos(angle) * r)
		pts.append(cy + sin(angle) * r)
	_poly(item, box, pts, color)


## A fluffy cloud inside a box of width s whose top left is at x, y.
static func _cloud(item: CanvasItem, box: Rect2, x: float, y: float, s: float, m: Color) -> void:
	_disc(item, box, x + s * 0.3, y + s * 0.5, s * 0.2, m)
	_disc(item, box, x + s * 0.52, y + s * 0.36, s * 0.26, m)
	_disc(item, box, x + s * 0.76, y + s * 0.55, s * 0.17, m)
	_rr(item, box, x + s * 0.1, y + s * 0.5, s * 0.82, s * 0.24, s * 0.12, m)

static func _p(box: Rect2, x: float, y: float) -> Vector2:
	return box.position + Vector2(x, y) * box.size.x


## A line with round ends.
static func _line(item: CanvasItem, box: Rect2, x1: float, y1: float, x2: float, y2: float, w: float, color: Color) -> void:
	var a: Vector2 = _p(box, x1, y1)
	var b: Vector2 = _p(box, x2, y2)
	item.draw_line(a, b, color, w, true)
	if w > 2.5:
		item.draw_circle(a, w * 0.5, color)
		item.draw_circle(b, w * 0.5, color)


## A connected line, flat list of x y pairs, round joins.
static func _path(item: CanvasItem, box: Rect2, pts: Array, w: float, color: Color) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, pts.size(), 2):
		out.append(_p(box, pts[i], pts[i + 1]))
	item.draw_polyline(out, color, w, true)
	if w > 2.5:
		for v: Vector2 in out:
			item.draw_circle(v, w * 0.5, color)


static func _poly(item: CanvasItem, box: Rect2, pts: Array, color: Color) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, pts.size(), 2):
		out.append(_p(box, pts[i], pts[i + 1]))
	if Geometry2D.triangulate_polygon(out).is_empty():
		return
	item.draw_colored_polygon(out, color)


## A rounded rectangle. r is the corner radius as a fraction of the box.
static func _rr(item: CanvasItem, box: Rect2, x: float, y: float, w: float, h: float, r: float, color: Color) -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(maxi(1, roundi(r * box.size.x)))
	sb.anti_aliasing = true
	item.draw_style_box(sb, Rect2(_p(box, x, y), Vector2(w, h) * box.size.x))


static func _disc(item: CanvasItem, box: Rect2, x: float, y: float, r: float, color: Color) -> void:
	item.draw_circle(_p(box, x, y), r * box.size.x, color)


static func _ring(item: CanvasItem, box: Rect2, x: float, y: float, r: float, w: float, color: Color) -> void:
	item.draw_arc(_p(box, x, y), r * box.size.x, 0.0, TAU, 32, color, w, true)


static func _arc(item: CanvasItem, box: Rect2, x: float, y: float, r: float, from: float, to: float, w: float, color: Color) -> void:
	var c: Vector2 = _p(box, x, y)
	var rad: float = r * box.size.x
	item.draw_arc(c, rad, from, to, 24, color, w, true)
	if w > 2.5:
		item.draw_circle(c + Vector2(cos(from), sin(from)) * rad, w * 0.5, color)
		item.draw_circle(c + Vector2(cos(to), sin(to)) * rad, w * 0.5, color)


## A rectangle turned by angle: half_len and half_w around (cx, cy).
static func _bar(item: CanvasItem, box: Rect2, cx: float, cy: float, _unused: float, half_len: float, half_w: float, color: Color, angle: float) -> void:
	var dir: Vector2 = Vector2(cos(angle), sin(angle))
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var c: Vector2 = Vector2(cx, cy)
	var pts: Array = []
	for corner: Vector2 in [dir * half_len + perp * half_w, dir * half_len - perp * half_w, -dir * half_len - perp * half_w, -dir * half_len + perp * half_w]:
		var q: Vector2 = c + corner
		pts.append(q.x)
		pts.append(q.y)
	_poly(item, box, pts, color)


## A lens (eye) shape.
static func _lens(cx: float, cy: float, half_w: float, half_h: float) -> Array:
	var pts: Array = []
	for i: int in 13:
		var u: float = i / 12.0
		var x: float = cx - half_w + half_w * 2.0 * u
		pts.append(x)
		pts.append(cy - half_h * sin(u * PI))
	for i: int in range(12, -1, -1):
		var u2: float = i / 12.0
		pts.append(cx - half_w + half_w * 2.0 * u2)
		pts.append(cy + half_h * sin(u2 * PI))
	return pts


## A dome (top half of an ellipse), flat at the bottom.
static func _dome(cx: float, base_y: float, half_w: float, height: float) -> Array:
	var pts: Array = []
	for i: int in 13:
		var ang: float = PI + PI * i / 12.0
		pts.append(cx + cos(ang) * half_w)
		pts.append(base_y + sin(ang) * height)
	return pts
