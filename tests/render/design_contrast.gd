# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The contrast of the ten palest tracks (and the five darkest) of the built-in designs, against the
## bare design card and against the grass stage under each coaster
## (UiThumbs.STAGE_GRASS). The rail color is the design's paint, or the look's
## own rail color when the rails are not painted. Contrast is the ratio of
## relative luminance (1 to 21), as for text. Headless:
##     bash scripts/cpu.sh 60 --path . --script res://tests/render/design_contrast.gd

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Looks = preload("res://src/models/trains/registry.gd")


func _initialize() -> void:
	var lib: DefLibrary = ParkSetup.library()
	var rows: Array = []
	var ids: Array = lib.designs.keys()
	ids.sort()
	for id: Variant in ids:
		var design: TrackDesign = lib.designs[id]
		var look: Dictionary = Looks.resolve_ride(design.ride_def, design.train_look)
		var rail: Color = look.get("rail", Color.WHITE) as Color
		if design.paint.size() > 0 and design.paint[0] >= 0 and design.paint[0] < PaintPalette.count():
			rail = PaintPalette.color_of(design.paint[0])
		rows.append([_lum(rail), str(id), rail])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var card: float = _lum(UiThumbs.DESIGN_CARD)
	var grass: float = _lum(Color(UiThumbs.STAGE_GRASS))
	var worst: float = INF
	print("CONTRAST design, rail, on the card, on the grass")
	for i: int in mini(10, rows.size()):
		var row: Array = rows[i]
		var l: float = float(row[0])
		var on_grass: float = _ratio(l, grass)
		worst = minf(worst, on_grass)
		print("CONTRAST %s #%s %.2f %.2f" % [row[1], (row[2] as Color).to_html(false), _ratio(l, card), on_grass])
	print("CONTRAST lowest on the grass: %.2f" % worst)
	# And the darkest five, which the grass must not swallow either.
	for i: int in range(maxi(0, rows.size() - 5), rows.size()):
		var row2: Array = rows[i]
		print("CONTRAST dark %s #%s %.2f %.2f" % [row2[1], (row2[2] as Color).to_html(false), _ratio(float(row2[0]), card), _ratio(float(row2[0]), grass)])
	quit(0)


## Relative luminance of an sRGB color.
static func _lum(c: Color) -> float:
	var l: Color = c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


static func _ratio(a: float, b: float) -> float:
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
