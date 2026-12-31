# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiShowIcons
extends RefCounted
## The icons of the fireworks show editor: one drawn shape for each of the eight
## effects (DESIGN 19.2), a fireworks icon, a crown for the VIP and an open
## ring for a wish that has not come true yet. UiIcons.draw() hands the names
## in NAMES to draw() here. Every effect has its own silhouette, so an effect
## is never told apart by color alone.

const NAMES: PackedStringArray = [
	"fx_peony", "fx_ring", "fx_willow", "fx_crackle", "fx_comet", "fx_palm", "fx_strobe", "fx_fountain",
	"fireworks", "vip", "wish_open", "stop", "copy", "paste", "select_box", "zoom_in", "zoom_out", "to_start",
	"sw_red", "sw_gold", "sw_green", "sw_blue", "sw_violet", "sw_white",
]
## The mark of each color, so a color is never told by its fill alone.
const MARKS: Dictionary[String, String] = {
	"red": "dot", "gold": "ring", "green": "triangle", "blue": "diamond", "violet": "plus", "white": "bar",
}


## The icon name of an effect id: "peony" gives &"fx_peony".
static func of_effect(effect: String) -> StringName:
	return StringName("fx_" + effect)


static func has(icon: StringName) -> bool:
	return NAMES.has(String(icon))


## The color of a swatch icon name: &"sw_red" gives "red", else "".
static func color_of(icon: StringName) -> String:
	var text: String = String(icon)
	return text.substr(3) if text.begins_with("sw_") else ""


## The mark of a color (dot, ring, triangle, diamond, plus or bar) in the
## square box, in the ink color. A swatch and every cue marker wear it.
static func draw_mark(item: CanvasItem, box: Rect2, color: String, ink: Color, w: float) -> void:
	match str(MARKS.get(color, "dot")):
		"dot":
			UiIcons._disc(item, box, 0.5, 0.5, 0.26, ink)
		"ring":
			UiIcons._ring(item, box, 0.5, 0.5, 0.24, w * 1.3, ink)
		"triangle":
			UiIcons._poly(item, box, [0.5, 0.16, 0.86, 0.8, 0.14, 0.8], ink)
		"diamond":
			UiIcons._poly(item, box, [0.5, 0.1, 0.88, 0.5, 0.5, 0.9, 0.12, 0.5], ink)
		"plus":
			UiIcons._line(item, box, 0.5, 0.14, 0.5, 0.86, w * 1.6, ink)
			UiIcons._line(item, box, 0.14, 0.5, 0.86, 0.5, w * 1.6, ink)
		_:
			UiIcons._rr(item, box, 0.1, 0.38, 0.8, 0.24, 0.05, ink)


## Draws one of NAMES in the square box. m is the main color, a the accent, w
## the stroke width in pixels.
static func draw(item: CanvasItem, icon: StringName, box: Rect2, m: Color, a: Color, w: float) -> void:
	if icon in [&"sw_red", &"sw_gold", &"sw_green", &"sw_blue", &"sw_violet", &"sw_white"]:
		# A color chip's face: the color, a navy edge, and the color's mark.
		var color: String = color_of(icon)
		var ink: Color = UiShowWords.SWATCH_TEXT.get(color, UiPal.INK)
		UiIcons._rr(item, box, 0.04, 0.04, 0.92, 0.92, 0.2, UiPal.INK)
		UiIcons._rr(item, box, 0.1, 0.1, 0.8, 0.8, 0.15, UiShowWords.SWATCH.get(color, Color.WHITE))
		draw_mark(item, Rect2(box.position + box.size * 0.22, box.size * 0.56), color, ink, w * 0.8)
		return
	match icon:
		&"fx_peony":
			# A round burst: spokes with a bead on every tip.
			for i: int in 8:
				var ang: float = TAU * float(i) / 8.0
				var d: Vector2 = Vector2(cos(ang), sin(ang))
				UiIcons._line(item, box, 0.5 + d.x * 0.1, 0.5 + d.y * 0.1, 0.5 + d.x * 0.3, 0.5 + d.y * 0.3, w * 0.8, m)
				UiIcons._disc(item, box, 0.5 + d.x * 0.4, 0.5 + d.y * 0.4, 0.07, a)
			UiIcons._disc(item, box, 0.5, 0.5, 0.1, m)
		&"fx_ring":
			# A flat ring seen from the side: a wide ellipse with beads.
			var pts: Array = []
			for i: int in 33:
				var t: float = TAU * float(i) / 32.0
				pts.append(0.5 + cos(t) * 0.4)
				pts.append(0.5 + sin(t) * 0.17)
			UiIcons._path(item, box, pts, w * 1.2, m)
			for i: int in 6:
				var t2: float = TAU * (float(i) + 0.5) / 6.0
				UiIcons._disc(item, box, 0.5 + cos(t2) * 0.4, 0.5 + sin(t2) * 0.17, 0.065, a)
		&"fx_willow":
			# Long arms that droop and hang, with a bead at the end of each.
			UiIcons._disc(item, box, 0.5, 0.2, 0.08, m)
			for i: int in 5:
				var spread: float = -0.36 + 0.18 * float(i)
				var arm: Array = []
				for k: int in 9:
					var u: float = float(k) / 8.0
					arm.append(0.5 + spread * u * 1.1)
					arm.append(0.2 + u * 0.3 + u * u * 0.4)
				UiIcons._path(item, box, arm, w * 0.7, m)
				UiIcons._disc(item, box, 0.5 + spread * 1.1, 0.9, 0.05, a)
		&"fx_crackle":
			# Many small flashes scattered about.
			var spots: Array = [[0.5, 0.5], [0.22, 0.3], [0.78, 0.28], [0.3, 0.74], [0.74, 0.7], [0.5, 0.16], [0.5, 0.86], [0.12, 0.54], [0.88, 0.5]]
			for p: Array in spots:
				var x: float = float(p[0])
				var y: float = float(p[1])
				var r: float = 0.11 if x == 0.5 and y == 0.5 else 0.07
				UiIcons._line(item, box, x - r, y, x + r, y, w * 0.7, m)
				UiIcons._line(item, box, x, y - r, x, y + r, w * 0.7, m)
			UiIcons._disc(item, box, 0.5, 0.5, 0.05, a)
		&"fx_comet":
			# A bright head and a tapering tail.
			UiIcons._poly(item, box, [0.78, 0.22, 0.2, 0.62, 0.16, 0.9, 0.6, 0.38], a)
			UiIcons._poly(item, box, [0.78, 0.22, 0.34, 0.6, 0.62, 0.34], m)
			UiIcons._disc(item, box, 0.78, 0.22, 0.14, m)
			UiIcons._disc(item, box, 0.78, 0.22, 0.07, Color.WHITE if m.get_luminance() < 0.8 else a)
		&"fx_palm":
			# A trunk with thick arms bending out and down.
			UiIcons._line(item, box, 0.5, 0.92, 0.5, 0.42, w * 1.5, a)
			for sign_x: int in [-1, 1]:
				for lift: float in [0.0, 0.14]:
					var arm2: Array = []
					for k: int in 7:
						var u2: float = float(k) / 6.0
						arm2.append(0.5 + float(sign_x) * (0.05 + 0.4 * u2) * (1.0 - lift))
						arm2.append(0.4 - 0.18 * sin(u2 * PI * 0.8) * (1.0 - lift * 2.0) + u2 * u2 * 0.3 - lift * 0.3 * u2)
					UiIcons._path(item, box, arm2, w * 1.6, m)
			UiIcons._disc(item, box, 0.5, 0.4, 0.07, m)
		&"fx_strobe":
			# Sparkle points of different sizes, as if blinking.
			var stars: Array = [[0.3, 0.32, 0.22], [0.72, 0.28, 0.14], [0.62, 0.7, 0.2], [0.2, 0.74, 0.1]]
			for s: Array in stars:
				var cx: float = float(s[0])
				var cy: float = float(s[1])
				var rr: float = float(s[2])
				UiIcons._poly(item, box, [cx, cy - rr, cx + rr * 0.28, cy - rr * 0.28, cx + rr, cy, cx + rr * 0.28, cy + rr * 0.28, cx, cy + rr, cx - rr * 0.28, cy + rr * 0.28, cx - rr, cy, cx - rr * 0.28, cy - rr * 0.28], m)
			UiIcons._ring(item, box, 0.3, 0.32, 0.29, w * 0.5, a)
		&"fx_fountain":
			# A base on the ground and sparks arching up and out.
			UiIcons._rr(item, box, 0.3, 0.8, 0.4, 0.12, 0.04, a)
			for i: int in 5:
				var lean: float = -0.36 + 0.18 * float(i)
				var spray: Array = []
				for k: int in 8:
					var u3: float = float(k) / 7.0
					spray.append(0.5 + lean * u3)
					spray.append(0.8 - 0.62 * sin(u3 * PI * 0.62) * (1.0 - absf(lean) * 0.9))
				UiIcons._path(item, box, spray, w * 0.7, m)
				UiIcons._disc(item, box, 0.5 + lean, 0.42 + absf(lean) * 0.5, 0.045, a)
		&"fireworks":
			# A stick with a burst on top.
			UiIcons._line(item, box, 0.22, 0.9, 0.46, 0.58, w * 1.2, a)
			for i: int in 8:
				var ang2: float = TAU * float(i) / 8.0
				var d2: Vector2 = Vector2(cos(ang2), sin(ang2))
				UiIcons._line(item, box, 0.62 + d2.x * 0.1, 0.34 + d2.y * 0.1, 0.62 + d2.x * 0.27, 0.34 + d2.y * 0.27, w * 0.8, m)
			UiIcons._disc(item, box, 0.62, 0.34, 0.08, a)
		&"vip":
			# A crown.
			UiIcons._poly(item, box, [0.1, 0.78, 0.06, 0.28, 0.3, 0.5, 0.5, 0.16, 0.7, 0.5, 0.94, 0.28, 0.9, 0.78], m)
			UiIcons._rr(item, box, 0.1, 0.78, 0.8, 0.12, 0.04, a)
			UiIcons._disc(item, box, 0.5, 0.2, 0.07, a)
			UiIcons._disc(item, box, 0.07, 0.27, 0.06, a)
			UiIcons._disc(item, box, 0.93, 0.27, 0.06, a)
		&"wish_open":
			# An empty ring: not done yet.
			UiIcons._ring(item, box, 0.5, 0.5, 0.33, w * 1.2, m)
			UiIcons._disc(item, box, 0.5, 0.5, 0.07, a)
		&"stop":
			UiIcons._rr(item, box, 0.22, 0.22, 0.56, 0.56, 0.1, m)
			UiIcons._rr(item, box, 0.3, 0.3, 0.2, 0.2, 0.05, a)
		&"copy":
			UiIcons._rr(item, box, 0.38, 0.36, 0.5, 0.56, 0.08, a)
			UiIcons._rr(item, box, 0.12, 0.1, 0.5, 0.56, 0.08, m)
			UiIcons._line(item, box, 0.22, 0.26, 0.52, 0.26, w * 0.7, a)
			UiIcons._line(item, box, 0.22, 0.4, 0.52, 0.4, w * 0.7, a)
		&"paste":
			UiIcons._rr(item, box, 0.14, 0.18, 0.72, 0.74, 0.1, a)
			UiIcons._rr(item, box, 0.3, 0.08, 0.4, 0.2, 0.06, m)
			UiIcons._rr(item, box, 0.26, 0.36, 0.48, 0.5, 0.06, UiPal.WHITE)
			UiIcons._line(item, box, 0.34, 0.5, 0.66, 0.5, w * 0.7, m)
			UiIcons._line(item, box, 0.34, 0.66, 0.6, 0.66, w * 0.7, m)
		&"select_box":
			# A dashed box with a tick: pick several.
			for i: int in 4:
				var s: float = 0.14 + 0.2 * float(i)
				UiIcons._line(item, box, s, 0.14, s + 0.1, 0.14, w, m)
				UiIcons._line(item, box, s, 0.86, s + 0.1, 0.86, w, m)
				UiIcons._line(item, box, 0.14, s, 0.14, s + 0.1, w, m)
				UiIcons._line(item, box, 0.86, s, 0.86, s + 0.1, w, m)
			UiIcons._path(item, box, [0.32, 0.52, 0.46, 0.66, 0.7, 0.36], w * 1.4, a)
		&"zoom_in", &"zoom_out":
			UiIcons._ring(item, box, 0.42, 0.42, 0.28, w * 1.2, m)
			UiIcons._line(item, box, 0.62, 0.62, 0.88, 0.88, w * 1.5, m)
			UiIcons._line(item, box, 0.3, 0.42, 0.54, 0.42, w * 0.9, a)
			if icon == &"zoom_in":
				UiIcons._line(item, box, 0.42, 0.3, 0.42, 0.54, w * 0.9, a)
		&"to_start":
			UiIcons._line(item, box, 0.2, 0.2, 0.2, 0.8, w * 1.3, m)
			UiIcons._poly(item, box, [0.82, 0.2, 0.34, 0.5, 0.82, 0.8], m)
			UiIcons._poly(item, box, [0.82, 0.2, 0.58, 0.35, 0.82, 0.5], a)
