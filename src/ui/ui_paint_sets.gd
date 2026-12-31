# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPaintSets
extends RefCounted
## Ready made color sets for the look picker (FEATURES F1, four for each theme), and "Surprise me": a set that
## goes well together. A set lists palette ids, so it keeps its meaning if the
## palette grows. The first colors go to the first slots. This is a look
## only: nothing here touches the simulation, so a clock seeded random number
## generator is fine.

const THEMES: Array[Dictionary] = [
	{"id": "fairground", "name": "Classic fairground", "sets": [
		{"name": "Big Top", "colors": ["cherry", "white", "sunshine", "royal"]},
		{"name": "Carnival", "colors": ["royal", "sunshine", "cherry", "white"]},
		{"name": "Candy Stripe", "colors": ["magenta", "white", "sky", "navy"]},
		{"name": "Brass Band", "colors": ["gold", "navy", "cream", "cherry"]},
	]},
	{"id": "western", "name": "Western mining town", "sets": [
		{"name": "Dust Trail", "colors": ["tan", "timber", "cream", "cherry"]},
		{"name": "Ore Cart", "colors": ["charcoal", "timber", "tan", "gold"]},
		{"name": "Sunset Mesa", "colors": ["orange", "timber", "cream", "navy"]},
		{"name": "Saloon", "colors": ["cherry", "cream", "timber", "gold"]},
	]},
	{"id": "pirate", "name": "Pirate cove", "sets": [
		{"name": "Jolly Crew", "colors": ["charcoal", "white", "timber", "cherry"]},
		{"name": "Lagoon", "colors": ["teal", "cream", "timber", "gold"]},
		{"name": "Treasure", "colors": ["gold", "navy", "timber", "cherry"]},
		{"name": "Sea Spray", "colors": ["sky", "white", "navy", "coral"]},
	]},
	{"id": "space", "name": "Space port", "sets": [
		{"name": "Launch Pad", "colors": ["white", "silver", "slate", "orange"]},
		{"name": "Deep Space", "colors": ["navy", "violet", "silver", "lime"]},
		{"name": "Moon Base", "colors": ["silver", "charcoal", "white", "sky"]},
		{"name": "Comet", "colors": ["violet", "mint", "navy", "white"]},
	]},
	{"id": "jungle", "name": "Jungle ruins", "sets": [
		{"name": "Temple", "colors": ["stone", "forest", "tan", "gold"]},
		{"name": "Canopy", "colors": ["forest", "lime", "timber", "orange"]},
		{"name": "Lost City", "colors": ["tan", "teal", "stone", "cherry"]},
		{"name": "Parrot", "colors": ["lime", "coral", "forest", "sky"]},
	]},
	{"id": "castle", "name": "Medieval castle", "sets": [
		{"name": "Royal Court", "colors": ["royal", "gold", "stone", "cherry"]},
		{"name": "Knight", "colors": ["silver", "cherry", "stone", "navy"]},
		{"name": "Dragon", "colors": ["forest", "gold", "charcoal", "orange"]},
		{"name": "Banner Day", "colors": ["cherry", "cream", "stone", "royal"]},
	]},
	{"id": "spooky", "name": "Spooky hollow", "sets": [
		{"name": "Moonlit", "colors": ["violet", "lime", "charcoal", "orange"]},
		{"name": "Pumpkin Patch", "colors": ["orange", "charcoal", "timber", "lime"]},
		{"name": "Old Manor", "colors": ["slate", "lavender", "charcoal", "cream"]},
		{"name": "Glow", "colors": ["charcoal", "mint", "violet", "sunshine"]},
	]},
	{"id": "candy", "name": "Candy land", "sets": [
		{"name": "Bubble Gum", "colors": ["pink", "white", "sky", "lavender"]},
		{"name": "Lollipop", "colors": ["cherry", "white", "sunshine", "mint"]},
		{"name": "Sherbet", "colors": ["orange", "pink", "lime", "cream"]},
		{"name": "Marshmallow", "colors": ["cream", "lavender", "pink", "sky"]},
	]},
]
## The theme the picker opens on.
const DEFAULT_THEME: String = "fairground"

## A color with at least this much saturation and brightness is a bright one.
const BRIGHT_SAT: float = 0.45
const BRIGHT_VAL: float = 0.5
## Below this saturation a color is a neutral (cream, white, silver, slate).
const NEUTRAL_SAT: float = 0.25


## The palette index of a color id, or -1.
static func index_of(id: String) -> int:
	for i: int in PaintPalette.count():
		if PaintPalette.id_of(i) == id:
			return i
	return PaintPalette.NONE


## The theme ids in order, the first one being the default.
static func theme_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for row: Dictionary in THEMES:
		out.append(str(row["id"]))
	return out


## The theme's words, or the first theme's for an id nobody knows.
static func theme_name(theme: String) -> String:
	return str(_theme(theme)["name"])


static func _theme(theme: String) -> Dictionary:
	for row: Dictionary in THEMES:
		if str(row["id"]) == theme:
			return row
	return THEMES[0]


## The four ready sets of a theme as four ints each, cut to the slots the thing
## has. An unknown theme gives the first one's.
static func ready(slot_count: int, theme: String = DEFAULT_THEME) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _theme(theme)["sets"]:
		var paint: PackedInt32Array = PaintPalette.default_paint()
		var colors: Array = row["colors"]
		for i: int in mini(mini(slot_count, PaintPalette.SLOTS), colors.size()):
			paint[i] = index_of(str(colors[i]))
		out.append({"name": str(row["name"]), "paint": paint})
	return out


## A set that goes well together: a bright main color, a second one that sits
## across the color wheel, next to it or a third of the way round, a neutral,
## and a fourth to finish. It differs from avoid when it can.
static func surprise(slot_count: int, avoid: PackedInt32Array, rng: RandomNumberGenerator) -> PackedInt32Array:
	var bright: Array[int] = []
	var deep: Array[int] = []
	var light_neutral: Array[int] = []
	var dark_neutral: Array[int] = []
	for i: int in PaintPalette.count():
		var c: Color = PaintPalette.color_of(i)
		if c.s < NEUTRAL_SAT:
			(light_neutral if c.v >= 0.6 else dark_neutral).append(i)
		elif c.s >= BRIGHT_SAT and c.v >= BRIGHT_VAL:
			bright.append(i)
		else:
			deep.append(i)
	var wheel: Array[int] = bright.duplicate()
	wheel.append_array(deep)
	var made: PackedInt32Array = PaintPalette.default_paint()
	if wheel.is_empty():
		return made
	for attempt: int in 8:
		var base: int = bright[rng.randi_range(0, bright.size() - 1)] if not bright.is_empty() else wheel[rng.randi_range(0, wheel.size() - 1)]
		var hue: float = PaintPalette.color_of(base).h
		var turns: Array[float] = []
		var scheme: int = rng.randi_range(0, 2)
		if scheme == 0:
			turns.append(0.5)
		elif scheme == 1:
			turns.append_array([0.083, -0.083])
		else:
			turns.append_array([0.333, 0.667])
		var used: Array[int] = [base]
		var picks: Array[int] = [base]
		for turn: float in turns:
			var near: int = _nearest_hue(wheel, fposmod(hue + turn, 1.0), used)
			used.append(near)
			picks.append(near)
		var calm: Array[int] = light_neutral if rng.randi_range(0, 3) != 0 and not light_neutral.is_empty() else dark_neutral
		if calm.is_empty():
			calm = light_neutral
		# Slot order: main, second, neutral, then the third color of the scheme.
		var order: Array[int] = [picks[0], picks[1] if picks.size() > 1 else picks[0]]
		order.append(calm[rng.randi_range(0, calm.size() - 1)] if not calm.is_empty() else picks[0])
		order.append(picks[2] if picks.size() > 2 else picks[1] if picks.size() > 1 else picks[0])
		made = PaintPalette.default_paint()
		for s: int in mini(slot_count, PaintPalette.SLOTS):
			made[s] = order[s]
		if made != avoid:
			return made
	return made


## The listed color whose hue is closest to the wanted one, not yet used.
static func _nearest_hue(list: Array[int], hue: float, used: Array[int]) -> int:
	var best: int = list[0]
	var best_gap: float = 2.0
	for i: int in list:
		if used.has(i):
			continue
		var gap: float = absf(PaintPalette.color_of(i).h - hue)
		gap = minf(gap, 1.0 - gap)
		if gap < best_gap:
			best_gap = gap
			best = i
	return best
