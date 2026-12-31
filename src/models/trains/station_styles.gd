# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Station buildings that fit the ride. station_house.gd draws the platform,
## base, railings, air gates, booth and stairs for every ride; for a track
## look with a style here, the building over them comes from the style:
##   piece()  the middle piece, once per station tile,
##   once()   what a whole run has once: the two ends, the special piece near
##            the middle, the sign and one small idle mesh,
##   far()    a station tile seen from far away.
## A look with no entry in STYLES keeps the striped hall. A style draws in the
## look's own colors (rail for the roof, support for the trim), so a painted
## ride repaints its station too.
##
## The frame dictionary p: "xf" (the tile's center on the deck, -z forward),
## "half_len", "inner", "outer", "eave", "ridge", "roof_w", "over", "bottom"
## (the ground in the frame) and "var" (0 to 3, from the tile's place).
##
## An idle is {"kit": MeshKit around its pivot, "pivot": Transform3D, "kind":
## "swing" | "turn" | "clock"}. The view moves it with motion().

const Palette = preload("res://src/models/trains/train_palette.gd")
const Cabin = preload("res://src/models/trains/station_cabin.gd")
const Garage = preload("res://src/models/trains/station_garage.gd")
const Terminal = preload("res://src/models/trains/station_terminal.gd")
const Country = preload("res://src/models/trains/station_country.gd")
const Hangar = preload("res://src/models/trains/station_hangar.gd")
const Treehouse = preload("res://src/models/trains/station_treehouse.gd")
const SkiLodge = preload("res://src/models/trains/station_skilodge.gd")
const Ironworks = preload("res://src/models/trains/station_ironworks.gd")
const Boathouse = preload("res://src/models/trains/station_boathouse.gd")

## Track look -> style.
const STYLES: Dictionary[String, String] = {
	"toboggan_trough": "cabin", "mine": "cabin", "wood": "cabin", "hybrid": "cabin",
	"sidecar_track": "garage", "soapbox_road": "garage", "kart_track": "garage", "superbike_track": "garage",
	"flume": "boathouse", "log_channel": "boathouse", "rapids_channel": "boathouse", "splash_channel": "boathouse", "longboat_rail": "boathouse", "bamboo_channel": "boathouse",
	"railway": "country", "monorail_beam": "country", "launch": "hangar", "moonwalk_rail": "hangar", "treetop_rail": "treehouse", "bobsled": "skilodge", "iron_timber": "ironworks", "storm_rail": "terminal", "skyline_girder": "terminal", "cable": "skilodge",
	"floorless_spine": "terminal", "blade_rail": "terminal", "pipeline_rings": "terminal", "cloud_spine": "terminal", "trapdoor_rail": "terminal", "somersault_rail": "terminal",
}

## Coaster type -> style. A type is looked at before its track look, so
## types that share a generic look can still have their own station. Types not
## named here and with a look not in STYLES keep the striped hall.
const TYPES: Dictionary[String, String] = {
	"hyper_coaster": "terminal", "standup_coaster": "terminal", "vertical_drop_coaster": "terminal",
	"flying_coaster": "hangar", "outrider_coaster": "hangar", "launched_coaster": "hangar", "backwards_coaster": "hangar",
	"inverted_coaster": "treehouse", "suspended_coaster": "treehouse",
}

## The style of a look, or "" for the striped hall. look["type"] is the coaster
## type id when the look was made from a ride definition.
## Tests set this to draw every station as the striped hall, to compare.
static var hall_only: bool = false


static func of(look: Dictionary) -> String:
	if hall_only:
		return ""
	var type_id: String = str(look.get("type", ""))
	var kind: String = str(look.get("track", ""))
	if TYPES.has(type_id):
		return TYPES[type_id]
	if STYLES.has(kind):
		return STYLES[kind]
	return ""


static func piece(style: String, kit: MeshKit, small: MeshKit, p: Dictionary, look: Dictionary) -> void:
	match style:
		"cabin":
			Cabin.piece(kit, small, p, look)
		"garage":
			Garage.piece(kit, small, p, look)
		"boathouse":
			Boathouse.piece(kit, small, p, look)
		"terminal":
			Terminal.piece(kit, small, p, look)
		"country":
			Country.piece(kit, small, p, look)
		"hangar":
			Hangar.piece(kit, small, p, look)
		"treehouse":
			Treehouse.piece(kit, small, p, look)
		"skilodge":
			SkiLodge.piece(kit, small, p, look)
		"ironworks":
			Ironworks.piece(kit, small, p, look)


## entry is the first piece of the run (its +z end is where guests arrive),
## last the final piece (its -z end is where the trains leave), mid the piece
## in the middle. at is the middle of the run on the ground plan.
static func once(style: String, kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	match style:
		"cabin":
			Cabin.once(kit, small, entry, last, mid, at, run_over, look, idles)
		"garage":
			Garage.once(kit, small, entry, last, mid, at, run_over, look, idles)
		"boathouse":
			Boathouse.once(kit, small, entry, last, mid, at, run_over, look, idles)
		"terminal":
			Terminal.once(kit, small, entry, last, mid, at, run_over, look, idles)
		"country":
			Country.once(kit, small, entry, last, mid, at, run_over, look, idles)
		"hangar":
			Hangar.once(kit, small, entry, last, mid, at, run_over, look, idles)
		"treehouse":
			Treehouse.once(kit, small, entry, last, mid, at, run_over, look, idles)
		"skilodge":
			SkiLodge.once(kit, small, entry, last, mid, at, run_over, look, idles)
		"ironworks":
			Ironworks.once(kit, small, entry, last, mid, at, run_over, look, idles)


static func far(style: String, kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	match style:
		"cabin":
			Cabin.far(kit, p, look)
		"garage":
			Garage.far(kit, p, look)
		"boathouse":
			Boathouse.far(kit, p, look)
		"terminal":
			Terminal.far(kit, p, look)
		"country":
			Country.far(kit, p, look)
		"hangar":
			Hangar.far(kit, p, look)
		"treehouse":
			Treehouse.far(kit, p, look)
		"skilodge":
			SkiLodge.far(kit, p, look)
		"ironworks":
			Ironworks.far(kit, p, look)


## The sign of a whole run seen from far away.
static func far_sign(style: String, kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	match style:
		"cabin":
			Cabin.far_sign(kit, mid, c, look)
		"garage":
			Garage.far_sign(kit, mid, c, look)
		"boathouse":
			Boathouse.far_sign(kit, mid, c, look)
		"terminal":
			Terminal.far_sign(kit, mid, c, look)
		"country":
			Country.far_sign(kit, mid, c, look)
		"hangar":
			Hangar.far_sign(kit, mid, c, look)
		"treehouse":
			Treehouse.far_sign(kit, mid, c, look)
		"skilodge":
			SkiLodge.far_sign(kit, mid, c, look)
		"ironworks":
			Ironworks.far_sign(kit, mid, c, look)


## How an idle moves at game time t seconds, around its pivot. amount is 1,
## or 0 with reduced motion (it stands still).
static func motion(kind: String, t: float, amount: float) -> Transform3D:
	match kind:
		"swing":
			return Transform3D(Basis(Vector3.BACK, sin(t * TAU / 3.2) * 0.3 * amount), Vector3.ZERO)
		"turn":
			return Transform3D(Basis(Vector3.UP, fmod(t * 2.4, TAU) * amount), Vector3.ZERO)
		"clock":
			return Transform3D(Basis(Vector3.RIGHT, fmod(t * TAU / 60.0, TAU) * amount), Vector3.ZERO)
		"smoke":
			# Puffs that breathe and drift a little, around the chimney top.
			var k: float = 1.0 + 0.14 * sin(t * 1.7) * amount
			return Transform3D(Basis.from_scale(Vector3(k, 1.0 + 0.2 * sin(t * 1.1 + 1.0) * amount, k)), Vector3(0.12 * sin(t * 0.9) * amount, 0.0, 0.08 * sin(t * 0.7 + 2.0) * amount))
	return Transform3D.IDENTITY


# Helpers shared by the styles ---------------------------------------------------

static func box(kit: MeshKit, xf: Transform3D, at: Vector3, half: Vector3, col: Color, r: float = 0.0) -> void:
	kit.box(xf * Transform3D(Basis.IDENTITY, at), half, col, r)


## A round log or beam between two points in the frame, no caps.
static func log_beam(kit: MeshKit, xf: Transform3D, a: Vector3, b: Vector3, r: float, col: Color, sides: int = 6) -> void:
	kit.cylinder(xf * a, xf * b, r, r, sides, col, false, false)


## The y of a roof slope at distance x from the ridge line.
static func slope_y(p: Dictionary, x: float) -> float:
	var w: float = float(p["roof_w"])
	return lerpf(float(p["ridge"]), float(p["eave"]), clampf(absf(x) / w, 0.0, 1.0))


## A flat quad in the frame, lit from either side.
static func quad2(kit: MeshKit, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n: Vector3 = (xf.basis * (b - a).cross(d - a)).normalized()
	kit.quad_flat(xf * a, xf * b, xf * c, xf * d, col, n)
	kit.quad_flat(xf * d, xf * c, xf * b, xf * a, col, -n)


## A gabled roof: rows of bands from the ridge down to the eave, on both
## sides, colors repeating from cols. Two sided at the cost of the underside
## in under.
static func gable_roof(kit: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, cols: Array[Color], under: Color) -> void:
	var eave: float = float(p["eave"])
	var ridge: float = float(p["ridge"])
	var w: float = float(p["roof_w"])
	var rows: int = cols.size()
	for s: float in [-1.0, 1.0]:
		var n: Vector3 = xf.basis * Vector3(s * (ridge - eave), w, 0.0).normalized()
		for k: int in rows:
			var t0: float = float(k) / float(rows)
			var t1: float = float(k + 1) / float(rows)
			var a: Vector3 = xf * Vector3(s * w * t0, lerpf(ridge, eave, t0), z0)
			var b: Vector3 = xf * Vector3(s * w * t0, lerpf(ridge, eave, t0), z1)
			var c: Vector3 = xf * Vector3(s * w * t1, lerpf(ridge, eave, t1), z1)
			var d: Vector3 = xf * Vector3(s * w * t1, lerpf(ridge, eave, t1), z0)
			kit.quad_flat(a, b, c, d, cols[k], n)
		var ua: Vector3 = xf * Vector3(0.0, ridge - 0.08, z0)
		var ub: Vector3 = xf * Vector3(0.0, ridge - 0.08, z1)
		var uc: Vector3 = xf * Vector3(s * w, eave - 0.08, z1)
		var ud: Vector3 = xf * Vector3(s * w, eave - 0.08, z0)
		kit.quad_flat(ua, ub, uc, ud, under, -n)


## The plinth under a coaster's entrance or exit that stands over lower
## ground, in the masonry of each station front: [face, course line, cap,
## corner stones], as sRGB hex. "" is the striped hall.
const PLINTHS: Dictionary[String, Array] = {
	"": ["#E0CBA8", "#C9AF88", "#F4E3C3", "#F0E0C4"],
	"cabin": ["#9A8C7A", "#7E705F", "#B98A5A", "#B4A694"],
	"garage": ["#B5523A", "#8E3E2C", "#D9D2C6", "#E2DCD0"],
	"boathouse": ["#8E9AA6", "#727E8A", "#F0EDE6", "#B4BEC8"],
	"country": ["#A8553E", "#86402E", "#E8DCC4", "#E8DCC4"],
	"hangar": ["#A9ADB3", "#8E9298", "#FFD02E", "#C4C8CE"],
	"treehouse": ["#7E8A6A", "#636E52", "#8A5A3A", "#9AA684"],
	"skilodge": ["#8C8F99", "#71747E", "#F4F6F8", "#B0B3BC"],
	"ironworks": ["#6E3A2E", "#542A22", "#3A3A40", "#8A5242"],
	"terminal": ["#C9CED6", "#AEB4BE", "#22305C", "#E2E6EC"],
}


## The plinth colors of a station style, linear and matte.
static func plinth_colors(style: String) -> Array[Color]:
	var row: Array = PLINTHS.get(style, PLINTHS[""])
	var out: Array[Color] = []
	for hex: Variant in row:
		out.append(ModelStyle.matte(ModelStyle.hex_lin(str(hex))))
	return out


## The roof color of the hall: the first of rail, train, support and red
## that is dark enough to show against white.
static func roof_color(look: Dictionary) -> Color:
	var rail_col: Color = look["rail"] as Color
	for c: Color in [rail_col, look["train_color"] as Color, look["support"] as Color, Palette.color("red")]:
		if c.get_luminance() < 0.62:
			return c
	return rail_col


## The first of support, rail, train and red that is dark enough for a
## timber roof (a log cabin wants brown before it wants red).
static func timber_roof(look: Dictionary) -> Color:
	for c: Color in [look["support"] as Color, look["rail"] as Color, look["train_color"] as Color, Palette.color("red")]:
		if c.get_luminance() < 0.5:
			return c
	return look["rail"] as Color


## Rows of shingles on both slopes between z0 and z1: cells about 0.55 m wide,
## the rows shifted by half a cell, a few cells a shade darker or lighter, and
## the lower edge of the last row stepped. base is the roof color. (Brown
## cells on a red roof and many odd cells read as a noisy pixel pattern at
## play zoom, so the odd cells are few and stay in the roof's own hue.)
static func shingles(kit: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, base: Color, h: int, stepped: bool = true, cap: int = 0) -> void:
	var eave: float = float(p["eave"])
	var ridge: float = float(p["ridge"])
	var w: float = float(p["roof_w"])
	var rows: int = 7
	# cap limits the cells in a row, so a long piece gets wider cells.
	var cw: float = 0.55 if cap <= 0 else maxf(0.55, (z1 - z0) / float(cap))
	for s: float in [-1.0, 1.0]:
		var n: Vector3 = xf.basis * Vector3(s * (ridge - eave), w, 0.0).normalized()
		for k: int in rows:
			var t0: float = float(k) / float(rows)
			var t1: float = float(k + 1) / float(rows)
			var start: float = z0 - float(k % 2) * cw * 0.5
			var cells: int = int(ceil((z1 - start) / cw))
			for c: int in cells:
				var za: float = clampf(start + float(c) * cw, z0, z1)
				var zb: float = clampf(start + float(c + 1) * cw, z0, z1)
				if zb - za < 0.02:
					continue
				var roll: int = absi(hash(Vector3i(k * 2 + (1 if s > 0.0 else 0), c + int(z0 * 2.0), h))) % 100
				var col: Color = base
				if roll < 7:
					col = Palette.shade(base, 0.82)
				elif roll < 17:
					col = Palette.shade(base, 0.92)
				elif roll < 27:
					col = Palette.shade(base, 1.07)
				col = Palette.shade(col, 0.93 + 0.07 * float(k % 2))
				var low: float = t1
				if stepped and k == rows - 1 and c % 2 == 1:
					low = t1 + 0.05
				var a: Vector3 = xf * Vector3(s * w * t0, lerpf(ridge, eave, t0), za)
				var b: Vector3 = xf * Vector3(s * w * t0, lerpf(ridge, eave, t0), zb)
				var cc: Vector3 = xf * Vector3(s * w * low, lerpf(ridge, eave, low), zb)
				var d: Vector3 = xf * Vector3(s * w * low, lerpf(ridge, eave, low), za)
				kit.quad_flat(a, b, cc, d, ModelStyle.matte(col), n)


## The underside of both slopes between z0 and z1, so the roof has no hole
## from low angles.
static func roof_under(kit: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, col: Color) -> void:
	var eave: float = float(p["eave"])
	var ridge: float = float(p["ridge"])
	var w: float = float(p["roof_w"])
	for s: float in [-1.0, 1.0]:
		var n: Vector3 = xf.basis * Vector3(s * (ridge - eave), w, 0.0).normalized()
		kit.quad_flat(xf * Vector3(0.0, ridge - 0.08, z0), xf * Vector3(0.0, ridge - 0.08, z1), xf * Vector3(s * w, eave - 0.08, z1), xf * Vector3(s * w, eave - 0.08, z0), col, -n)


## A seven segment digit on the plane x = 0 of a frame facing outward (s is
## +1 or -1), centered at (y, z), height h, width h * 0.55.
static func digit(kit: MeshKit, xf: Transform3D, s: float, y: float, z: float, h: float, d: int, col: Color) -> void:
	var masks: Array[int] = [0x7E, 0x30, 0x6D, 0x79, 0x33, 0x5B, 0x5F, 0x70, 0x7F, 0x7B]
	var m: int = masks[clampi(d, 0, 9)]
	var w: float = h * 0.55
	var t: float = h * 0.11
	# a, b, c, d, e, f, g as (y0, y1, z0, z1) boxes.
	var segs: Array[Vector4] = [
		Vector4(h * 0.5 - t, h * 0.5, -w * 0.5, w * 0.5),
		Vector4(0.0, h * 0.5, w * 0.5 - t, w * 0.5),
		Vector4(-h * 0.5, 0.0, w * 0.5 - t, w * 0.5),
		Vector4(-h * 0.5, -h * 0.5 + t, -w * 0.5, w * 0.5),
		Vector4(-h * 0.5, 0.0, -w * 0.5, -w * 0.5 + t),
		Vector4(0.0, h * 0.5, -w * 0.5, -w * 0.5 + t),
		Vector4(-t * 0.5, t * 0.5, -w * 0.5, w * 0.5)]
	for i: int in 7:
		if m & (1 << (6 - i)) == 0:
			continue
		var g: Vector4 = segs[i]
		var a: Vector3 = Vector3(0.0, y + g.x, z + g.z)
		var b: Vector3 = Vector3(0.0, y + g.x, z + g.w)
		var c: Vector3 = Vector3(0.0, y + g.y, z + g.w)
		var e: Vector3 = Vector3(0.0, y + g.y, z + g.z)
		kit.quad_flat(xf * a, xf * b, xf * c, xf * e, col, xf.basis.x * s)


## A flat five point star facing along the frame's x (both faces).
static func star_x(kit: MeshKit, xf: Transform3D, c: Vector3, r: float, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		for i: int in 5:
			var a0: float = TAU * float(i) / 5.0
			var a1: float = a0 + TAU / 10.0
			var a2: float = a0 - TAU / 10.0
			var tip: Vector3 = c + Vector3(0.0, cos(a0) * r, sin(a0) * r)
			var l: Vector3 = c + Vector3(0.0, cos(a1) * r * 0.42, sin(a1) * r * 0.42)
			var rr: Vector3 = c + Vector3(0.0, cos(a2) * r * 0.42, sin(a2) * r * 0.42)
			var off: Vector3 = Vector3(s * 0.012, 0.0, 0.0)
			kit.tri_flat(xf * (tip + off), xf * (l + off), xf * (c + off), col, xf.basis.x * s)
			kit.tri_flat(xf * (tip + off), xf * (rr + off), xf * (c + off), col, xf.basis.x * s)
