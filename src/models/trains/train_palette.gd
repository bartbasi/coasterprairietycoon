# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Colors for tracks and trains, by name. A name ModelStyle knows comes from
## ModelStyle, so a palette change there carries over. The names below are the
## docs/art/DIRECTION.md palette plus a few track materials, for names
## ModelStyle does not have (yet). Every color is linear, ready for MeshKit.

## sRGB hex, from docs/art/DIRECTION.md, plus track materials (timber, steel).
const LOCAL: Dictionary[String, String] = {
	"red": "#F0353F",
	"coral": "#FF6B57",
	"orange": "#FF9326",
	"yellow": "#FFD02E",
	"sun": "#FFD02E",
	"gold": "#F2B134",
	"mint": "#4EDBA6",
	"teal": "#12B5B0",
	"sky": "#38B6FF",
	"blue": "#2B5BE3",
	"royal": "#2B5BE3",
	"violet": "#8450E6",
	"magenta": "#E83E9C",
	"pink": "#FF8FC4",
	"white": "#FFFFFF",
	"warm_white": "#FFF6E5",
	"navy": "#22305C",
	"lime": "#A4D65E",
	"leaf": "#3FA34D",
	"water_shallow": "#4FD6E0",
	"water_deep": "#1488C8",
	"steel": "#C9D4E0",
	"steel_dark": "#5F6E85",
	"timber": "#E0A867",
	"timber_dark": "#B77A43",
	"rust": "#C96A3A",
	"rust_dark": "#8A4A30",
	"concrete": "#ECE6DA",
	"paving": "#F4E3C3",
	"gravel": "#DCC49A",
	"tarmac": "#525866",
	"ballast": "#A9A397",
	"rock": "#9097A3",
	"rubber": "#2A2F45",
	"bulb": "#FFE9A8",
	"glass": "#9EDCFF",
}

## Names this file prefers over ModelStyle, so the new direction shows even
## before ModelStyle's palette is brought in line. Same hex as DIRECTION.md.
const PREFER_LOCAL: Array[String] = [
	"red", "coral", "orange", "yellow", "gold", "mint", "teal", "sky", "blue",
	"violet", "magenta", "pink", "white", "warm_white", "navy",
]

## Filled when this script loads, so no worker thread ever grows it.
static var _style_keys: Dictionary = _load_style_keys()


## A linear color by name. Unknown names give the fallback.
static func color(key: String, fallback: String = "white") -> Color:
	if PREFER_LOCAL.has(key) and LOCAL.has(key):
		return Color.html(LOCAL[key]).srgb_to_linear()
	if _style_has(key):
		return ModelStyle.lin(key)
	if LOCAL.has(key):
		return Color.html(LOCAL[key]).srgb_to_linear()
	if key != fallback:
		return color(fallback, "white")
	return Color.WHITE


## True when the name is a color this file or ModelStyle knows.
static func known(key: String) -> bool:
	return LOCAL.has(key) or _style_has(key)


## Read through the constant map, so a renamed table in ModelStyle never
## breaks this file.
static func _style_has(key: String) -> bool:
	return _style_keys.has(key)


static func _load_style_keys() -> Dictionary:
	var out: Dictionary = {}
	var consts: Dictionary = (ModelStyle as Script).get_script_constant_map()
	for table: String in ["BASE", "ROLES"]:
		var d: Variant = consts.get(table)
		if d is Dictionary:
			for k: Variant in (d as Dictionary).keys():
				out[str(k)] = true
	out["_loaded"] = true
	return out


## Lighter or darker version of a linear color, keeping its alpha.
static func shade(c: Color, f: float) -> Color:
	if f >= 1.0:
		var t: float = clampf(f - 1.0, 0.0, 1.0)
		return Color(lerpf(c.r, 1.0, t), lerpf(c.g, 1.0, t), lerpf(c.b, 1.0, t), c.a)
	return Color(c.r * f, c.g * f, c.b * f, c.a)
