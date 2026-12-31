# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The tile meshes of roofs that join (docs/art/STYLE.md, "Roofs that
## join"). src/render/roof_shapes.gd picks a shape key for each tile of a
## house; this builds the mesh of one key for one roof model. A tile is 4 by
## 4 m with its middle at the origin and the eave at y = 3.0, like the roof
## models of the themes. Keys:
##   G:<9 heights>/<4 sides>  a gable tile; T: the same for a tent tile.
##     Heights in cm over the tile's lowest, rows north to south. A side is
##     o<eave height> (outside), c (joins on) or s<3 heights> (steps down to
##     the neighbor), then + and two marks for its halves: r a ridge, g a
##     gutter, v a valley, - nothing.
##   F:<NESW outside>:<corners turning in>  a flat deck tile.
##   S:<step>,<8 neighbor steps>  a stepped slab tile (-1 outside).
##   D:<name>  one decoration of the house: main, tip, chim, vane, side, a, b, c.
## A single tile keeps the theme's own model; this only draws houses.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const PaintRides: GDScript = preload("res://src/models/rides/paint.gd")

const Y0: float = 3.0
## Steps of the jungle slab, and each step's rise.
const STEPS: int = 2
const STEP_H: float = 0.35
## Deck of the flat kinds over the eave.
const DECK: float = 0.3
## The fan of eight triangles a tile is drawn on: its ring of side points,
## from the north west corner round by east, and their place in the nine.
const RING_P: Array[Vector2] = [Vector2(-2, -2), Vector2(0, -2), Vector2(2, -2), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2), Vector2(-2, 2), Vector2(-2, 0)]
const RING_I: Array[int] = [0, 1, 2, 5, 8, 7, 6, 3]
const SIDE_P: Array = [
	[Vector2(-2, -2), Vector2(0, -2), Vector2(2, -2)],
	[Vector2(2, -2), Vector2(2, 0), Vector2(2, 2)],
	[Vector2(2, 2), Vector2(0, 2), Vector2(-2, 2)],
	[Vector2(-2, 2), Vector2(-2, 0), Vector2(-2, -2)],
]
const SIDE_I: Array = [[0, 1, 2], [2, 5, 8], [8, 7, 6], [6, 3, 0]]
const OUT: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]

## Each roof model that joins: family, surface pattern, colors (hex) and
## finish, and the trims of its sides. pat: tiles (courses with a darker
## lower edge), rows (thatch), stripes (along the slope), patches, tent
## (stripes on a cloth), leaf. Every joined slope is matte: a big flat face
## in the fixed view catches a gloss highlight all at once and washes out
## (red turned pink, tin white), so only thin trims keep their shine.
const STYLE: Dictionary = {
	"castle_roof_tile": {"fam": "G", "pat": "tiles", "cells": 8, "cols": ["#CC3A32", "#D84A3E", "#BC3030", "#DE5A48"], "fin": 1.0,
		"gable": "#FFF6E5", "verge": "#7A4A32", "ridge": "#FFF6E5", "ridge_r": 0.15, "fascia": "#C4BAD6", "eave": "plain", "window": "#FFD98A", "frame": "#7A4A32",
		"decos": ["D:chim", "D:vane"]},
	"west_roof_tin": {"fam": "G", "pat": "stripes", "cells": 8, "cols": ["#A9B8CE", "#93A5C0", "#B6C4D8", "#9DAEC6"], "fin": 1.0,
		"gable": "#8E5F3B", "verge": "#6E4530", "ridge": "#8E9AB0", "ridge_fin": 0.6, "ridge_r": 0.1, "fascia": "#9A6642", "eave": "wavy", "window": "#FFD98A", "frame": "#6E4530",
		"decos": ["D:chim"]},
	"west_roof_shingle": {"fam": "G", "pat": "tiles", "cells": 8, "cols": ["#B07A4E", "#8E5F3B", "#C99565", "#A06A43"], "fin": 1.0,
		"gable": "#8E5F3B", "verge": "#6E4530", "ridge": "#7A4B2D", "ridge_r": 0.13, "fascia": "#9A6642", "eave": "plain", "window": "#FFD98A", "frame": "#2EC4B6",
		"decos": ["D:side"]},
	"pirate_roof_thatch": {"fam": "G", "pat": "rows", "cells": 8, "cols": ["#F0CF7A", "#E0B55A", "#F7DE96", "#D9A84A"], "fin": 1.0,
		"gable": "#D9A84A", "verge": "#8A5636", "ridge": "#B88A4A", "ridge_r": 0.17, "fascia": "#6E4530", "eave": "fringe", "window": "#FFD98A", "frame": "#6A3F2A",
		"decos": ["D:vane"]},
	"spooky_roof_slate": {"fam": "G", "pat": "tiles", "cells": 8, "cols": ["#4F4390", "#6256B0", "#3E3475", "#4F4390"], "fin": 1.0,
		"gable": "#4A3B6B", "verge": "#2B2250", "ridge": "#4A3B6B", "ridge_r": 0.13, "fascia": "#6E4530", "eave": "plain", "window": "#FFE98A", "frame": "#2B2250",
		"decos": ["D:chim", "D:vane"]},
	"spooky_roof_patched": {"fam": "G", "pat": "patches", "cells": 8, "cols": ["#4A3F96", "#5B4AA8", "#3E3475", "#E58A2E", "#4A3F96", "#5B4AA8", "#3E3475", "#2FAEA6", "#4A3F96", "#3E3475", "#B04E9A", "#5B4AA8", "#D6A83A"], "fin": 1.0, "paint": ["#4A3F96", "#5B4AA8", "#3E3475"],
		"gable": "#4A3B6B", "verge": "#2B2250", "ridge": "#4A3B6B", "ridge_r": 0.12, "fascia": "#6E4530", "eave": "plain", "window": "#FFE98A", "frame": "#2B2250",
		"decos": ["D:vane", "D:side"]},
	"fair_roof_canopy": {"fam": "T", "pat": "tent", "cells": 8, "cols": ["#E8323C", "#FAF0DC"], "fin": 1.0,
		"ridge": "#FFF6E5", "ridge_r": 0.05, "fascia": "#FFF6E5", "eave": "scallop", "trim": ["#FFF6E5", "#F0353F"]},
	"fair_roof_pennant": {"fam": "T", "pat": "tent", "cells": 8, "cols": ["#38B6FF", "#FAF0DC"], "fin": 1.0,
		"ridge": "#2B5BE3", "ridge_r": 0.05, "fascia": "#2B5BE3", "eave": "rim", "trim": ["#2B5BE3"]},
	"pirate_roof_sail": {"fam": "T", "pat": "tent", "cells": 6, "cols": ["#FFF3D9", "#F0535A"], "fin": 1.0,
		"ridge": "#B88A4A", "ridge_r": 0.045, "fascia": "#6E4530", "eave": "rope", "trim": ["#B88A4A"]},
	"castle_roof_cone": {"fam": "T", "pat": "tent", "cells": 8, "cols": ["#2B5BE3", "#4D7CF0"], "fin": 1.0, "y0": 3.45,
		"ridge": "#F2B134", "ridge_fin": 0.6, "ridge_r": 0.05, "fascia": "#C4BAD6", "eave": "band", "trim": ["#CBD2E4", "#F2B134"]},
	"jungle_roof_leaf": {"fam": "T", "pat": "leaf", "cells": 8, "cols": ["#1F8A4C", "#3FB34F", "#8FDD5A", "#2E9F48"], "fin": 1.0,
		"ridge": "#C9D45A", "ridge_fin": 0.8, "ridge_r": 0.07, "fascia": "#C9D45A", "eave": "fronds", "trim": ["#1F8A4C", "#3FB34F", "#8FDD5A"]},
	"space_roof_hatch": {"fam": "F", "deck": "#F2F6FF", "deck_fin": 1.0, "layer": "#C9D6EE", "layer_fin": 1.0, "inset": 0.45, "edge": "hazard", "main": true, "spread": ["D:a", "D:b"]},
	"space_roof_dome": {"fam": "F", "deck": "#F2F6FF", "deck_fin": 1.0, "layer": "#22305C", "layer_fin": 1.0, "inset": 0.2, "edge": "lights", "main": true, "spread": ["D:a", "D:b"], "skip": 3},
	"candy_roof_icing": {"fam": "F", "deck": "#FF8FC4", "deck_fin": 1.0, "layer": "#FFFFFF", "layer_fin": 1.0, "inset": 0.12, "edge": "icing", "main": true, "spread": ["D:a", "D:b"]},
	"candy_roof_gumdrop": {"fam": "F", "deck": "#FFF1D6", "deck_fin": 1.0, "layer": "#FFF1D6", "layer_fin": 1.0, "inset": 0.0, "edge": "sprinkles", "main": true, "spread": ["D:a", "D:b", "D:c"], "skip": 1},
	"roof_flat": {"fam": "F", "deck": "#FFF6E5", "deck_fin": 1.0, "layer": "#F0353F", "layer_fin": 1.0, "inset": 0.2, "edge": "none", "main": false, "spread": []},
	"jungle_roof_slab": {"fam": "S", "spread": ["D:a", "D:b"]},
}


## "G" gable, "T" tent, "F" flat, "S" stepped, or "" for a roof that
## stands alone. Pure.
static func family(model: String) -> String:
	return str((STYLE[model] as Dictionary)["fam"]) if STYLE.has(model) else ""


## Height of a sloped roof's surface at its eave (the castle cone stands on
## a band of stone).
static func surface_y(model: String) -> float:
	return float((STYLE.get(model, {}) as Dictionary).get("y0", Y0))


## Top of a flat kind's deck, where its decorations stand.
static func deck_top(model: String) -> float:
	var st: Dictionary = STYLE.get(model, {})
	return Y0 + DECK + (0.06 if float(st.get("inset", 0.0)) > 0.0 else 0.0)


## Top of a jungle slab tile at a step.
static func step_top(level: int) -> float:
	return Y0 + STEP_H * float(level + 1)


static func gable_decos(model: String) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in (STYLE.get(model, {}) as Dictionary).get("decos", []):
		out.append(str(k))
	return out


static func spread_decos(model: String) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in (STYLE.get(model, {}) as Dictionary).get("spread", []):
		out.append(str(k))
	return out


## How many tiles in a row of spread decorations stay bare, on average.
static func skips(model: String) -> int:
	return int((STYLE.get(model, {}) as Dictionary).get("skip", 2))


static func has_main(model: String) -> bool:
	return bool((STYLE.get(model, {}) as Dictionary).get("main", false))


## The mesh of one shape key of a roof model, or null for a key it cannot
## read. Tile meshes get the roof's paint slot like the theme's own roof;
## decorations keep their own colors.
static func build(model: String, key: String) -> ModelResult:
	if not STYLE.has(model) or key.length() < 3:
		return null
	var st: Dictionary = STYLE[model]
	var kit: MeshKit = MeshKit.new()
	var ok: bool = true
	match key.substr(0, 2):
		"G:", "T:":
			ok = _sloped(kit, st, key.substr(2))
		"F:":
			ok = _flat(kit, st, key.substr(2))
		"S:":
			ok = _slab(kit, key.substr(2))
		"D:":
			ok = _deco(kit, model, key.substr(2))
		_:
			ok = false
	if not ok or kit.size() == 0:
		return null
	var res: ModelResult = ModelResult.new()
	res.mesh = kit.build()
	res.triangles = kit.tri_count()
	# Paint slot 0 is named, not guessed per tile: guessed by area, a tile
	# with a big gable end took the gable's color and its neighbor the roof's.
	var fam: String = str(st.get("fam", ""))
	if fam == "G" or fam == "T":
		pass # _surface() marked its own cells.
	elif fam == "F":
		PaintRides.apply_rows(res, [[0, _c(str(st["deck"]), 1.0), float(st.get("deck_fin", 1.0))]])
	elif not key.begins_with("D:"):
		PaintRides.apply_main(res)
	return res


static func _c(hex: String, fin: float) -> Color:
	var c: Color = K.col(hex)
	c.a = fin
	return c


# Sloped tiles -----------------------------------------------------------------

## The height of the fan at a local point inside the tile.
static func fan(hh: PackedFloat32Array, x: float, z: float) -> float:
	if x * x + z * z < 1e-10:
		return hh[4]
	var u: float = (atan2(z, x) + PI * 0.75) / (PI * 0.25)
	var k: int = posmod(floori(u), 8)
	var k2: int = (k + 1) % 8
	var b1: Vector2 = RING_P[k]
	var b2: Vector2 = RING_P[k2]
	var det: float = b1.x * b2.y - b2.x * b1.y
	var al: float = (x * b2.y - b2.x * z) / det
	var be: float = (b1.x * z - x * b1.y) / det
	return hh[4] + al * (hh[RING_I[k]] - hh[4]) + be * (hh[RING_I[k2]] - hh[4])


static func _sloped(kit: MeshKit, st: Dictionary, body: String) -> bool:
	var parts: PackedStringArray = body.split("/")
	if parts.size() != 5:
		return false
	var hv: PackedStringArray = parts[0].split(",")
	if hv.size() != 9:
		return false
	var hh: PackedFloat32Array = PackedFloat32Array()
	for v: String in hv:
		hh.append(float(v.to_int()) * 0.01)
	var kinds: Array[String] = []
	var lows: Array[PackedFloat32Array] = []
	var marks: Array[String] = []
	for s: int in 4:
		var sd: String = parts[s + 1]
		var plus: int = sd.find("+")
		if sd.is_empty() or plus < 1:
			return false
		var kind: String = sd.substr(0, 1)
		var vals: String = sd.substr(1, plus - 1)
		var low: PackedFloat32Array = PackedFloat32Array()
		if kind == "o":
			var e: float = float(vals.to_int()) * 0.01
			low = PackedFloat32Array([e, e, e])
		elif kind == "s":
			for v: String in vals.split(","):
				low.append(float(v.to_int()) * 0.01)
			if low.size() != 3:
				return false
		kinds.append(kind)
		lows.append(low)
		marks.append(sd.substr(plus + 1, 2))
	var y0: float = float(st.get("y0", Y0))
	_surface(kit, st, hh, y0)
	for s: int in 4:
		var idx: Array = SIDE_I[s]
		var pts: Array = SIDE_P[s]
		if kinds[s] == "o":
			var eave: bool = true
			for i: int in idx:
				if hh[i] > lows[s][0] + 0.01:
					eave = false
			_fascia(kit, st, s, lows[s][0], y0)
			if eave:
				_eave(kit, st, s, y0 + lows[s][0])
			else:
				_gable_end(kit, st, s, hh, lows[s], y0, true)
		elif kinds[s] == "s":
			_gable_end(kit, st, s, hh, lows[s], y0, false)
		for k: int in 2:
			var m: String = marks[s].substr(k, 1)
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var ha: float = hh[idx[k]]
			var hb: float = hh[idx[k + 1]]
			if m == "r":
				_cap(kit, st, Vector3(a.x, y0 + ha, a.y), Vector3(b.x, y0 + hb, b.y))
			elif m == "v":
				_valley(kit, st, Vector3(a.x, y0 + ha, a.y), Vector3(b.x, y0 + hb, b.y))
			elif m == "g":
				_gutter(kit, st, a, b, y0 + ha)
	# Ridges, hips and valleys inside the tile, on the fan's spokes.
	for k: int in 8:
		var b: Vector2 = RING_P[k]
		var mid: Vector2 = b * 0.5
		var n: Vector2 = Vector2(-b.y, b.x).normalized() * 0.35
		var hm: float = fan(hh, mid.x, mid.y)
		var ha: float = fan(hh, mid.x + n.x, mid.y + n.y)
		var hb: float = fan(hh, mid.x - n.x, mid.y - n.y)
		var top: Vector3 = Vector3(b.x, y0 + hh[RING_I[k]], b.y)
		var c: Vector3 = Vector3(0.0, y0 + hh[4], 0.0)
		if hm > ha + 0.02 and hm > hb + 0.02:
			_cap(kit, st, c, top)
		elif hm < ha - 0.02 and hm < hb - 0.02:
			_valley(kit, st, c, top)
	return true


## The roof's face: a grid of cells on the fan, each split along the fan's
## fold, in the theme's pattern. The cells line up with the tile, so a
## pattern runs on across tiles.
static func _surface(kit: MeshKit, st: Dictionary, hh: PackedFloat32Array, y0: float) -> void:
	var n: int = int(st.get("cells", 8))
	var fin: float = float(st.get("fin", 1.0))
	var cols: Array[Color] = []
	for h: Variant in st["cols"]:
		cols.append(_c(str(h), fin))
	var pat: String = str(st.get("pat", "tiles"))
	# Paint slot 0, marked cell by cell (matching colors afterwards misses
	# dark shades, which 8 bit vertex colors round off): a gable's tiles are
	# all the roof color in a few shades; of a tent's stripes only the first.
	var names: Array = st.get("paint", st["cols"] if str(st.get("fam", "")) == "G" else [(st["cols"] as Array)[0]])
	var painted: Array[Color] = []
	for h2: Variant in names:
		painted.append(_c(str(h2), fin))
	if kit.paint_lum[0] <= 0.0:
		kit.paint_lum[0] = maxf(MeshKit.lum(painted[0]), 0.0001)
	var step: float = 4.0 / float(n)
	for cj: int in n:
		for ci: int in n:
			var x0: float = -2.0 + step * float(ci)
			var z0: float = -2.0 + step * float(cj)
			var x1: float = x0 + step
			var z1: float = z0 + step
			var xc: float = (x0 + x1) * 0.5
			var zc: float = (z0 + z1) * 0.5
			var h00: float = fan(hh, x0, z0)
			var h10: float = fan(hh, x1, z0)
			var h11: float = fan(hh, x1, z1)
			var h01: float = fan(hh, x0, z1)
			var hc: float = fan(hh, xc, zc)
			var gx: float = fan(hh, minf(xc + 0.1, 2.0), zc) - fan(hh, maxf(xc - 0.1, -2.0), zc)
			var gz: float = fan(hh, xc, minf(zc + 0.1, 2.0)) - fan(hh, xc, maxf(zc - 0.1, -2.0))
			# Rows run along the slope's contour.
			var row: int = cj
			var col: int = ci
			if absf(gx) > absf(gz):
				row = ci
				col = cj
			var c: Color = _pattern(pat, cols, row, col)
			var lo: float = minf(minf(h00, h10), minf(h11, h01))
			var hi: float = maxf(maxf(h00, h10), maxf(h11, h01))
			var dark: float = _dark(pat)
			# Darker by scale only, same hue, so paint still finds every shade.
			var cd: Color = Color(c.r * (1.0 - dark), c.g * (1.0 - dark), c.b * (1.0 - dark), c.a)
			var p00: Vector3 = Vector3(x0, y0 + h00, z0)
			var p10: Vector3 = Vector3(x1, y0 + h10, z0)
			var p11: Vector3 = Vector3(x1, y0 + h11, z1)
			var p01: Vector3 = Vector3(x0, y0 + h01, z1)
			var q: Array[Color] = [c, c, c, c]
			if hi - lo > 0.01 and dark > 0.0:
				var hs: Array[float] = [h00, h10, h11, h01]
				for i: int in 4:
					q[i] = cd.lerp(c, clampf((hs[i] - lo) / (hi - lo) * 1.6, 0.0, 1.0))
			elif pat == "stripes":
				# Ribs: one side of each stripe a little darker.
				q = [cd, c, c, cd] if absf(gx) <= absf(gz) else [cd, cd, c, c]
			var cell_start: int = kit.cols.size()
			var split_a: bool = absf((h00 + h11) * 0.5 - hc) <= absf((h10 + h01) * 0.5 - hc)
			if split_a:
				_tri(kit, p00, p10, p11, q[0], q[1], q[2])
				_tri(kit, p00, p11, p01, q[0], q[2], q[3])
			else:
				_tri(kit, p00, p10, p01, q[0], q[1], q[3])
				_tri(kit, p10, p11, p01, q[1], q[2], q[3])
			if painted.has(c):
				for vi: int in range(cell_start, kit.cols.size()):
					kit._paint_vertex(vi, 0, false)


## One face of the roof with its normal facing up, a color per corner.
static func _tri(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.y < 0.0:
		n = -n
	kit.tri(a, b, c, n, n, n, ca, cb, cc)


static func _pattern(pat: String, cols: Array[Color], row: int, col: int) -> Color:
	var n: int = cols.size()
	match pat:
		"stripes":
			return cols[col % 2] if col % 5 != 3 else cols[2 % n]
		"rows":
			var bump: int = 1 if (col * 7 + row * 3) % 5 == 0 else 0
			return cols[(row + bump) % n]
		"patches":
			return cols[((row >> 1) * 5 + (col >> 1) * 3 + (row >> 2)) % n]
		"tent":
			return cols[col % 2]
		"leaf":
			return cols[(row * 2 + col + (col >> 1)) % n]
	return cols[(row * 3 + col * 2 + (row >> 1)) % n]


static func _dark(pat: String) -> float:
	match pat:
		"tiles":
			return 0.22
		"rows":
			return 0.3
		"patches":
			return 0.14
		"leaf":
			return 0.28
		"stripes":
			return 0.12
	return 0.0


## The low ring that covers the wall tops on an outside side.
static func _fascia(kit: MeshKit, st: Dictionary, s: int, eave: float, y0: float) -> void:
	var c: Color = _c(str(st.get("fascia", "#FFF6E5")), 1.0)
	var ya: float = Y0 + eave - 0.1
	var yb: float = (y0 if y0 > Y0 else Y0) + eave + 0.08
	var lo: Vector3
	var hi: Vector3
	match s:
		0:
			lo = Vector3(-2.0, ya, -2.0)
			hi = Vector3(2.0, yb, -1.85)
		1:
			lo = Vector3(1.85, ya, -2.0)
			hi = Vector3(2.0, yb, 2.0)
		2:
			lo = Vector3(-2.0, ya, 1.85)
			hi = Vector3(2.0, yb, 2.0)
		_:
			lo = Vector3(-2.0, ya, -2.0)
			hi = Vector3(-1.85, yb, 2.0)
	kit.block(lo, hi, c, 0.0)


## A point along a local side, t from 0 to 1 in its order, pushed out by o.
static func _along(s: int, t: float, o: float, y: float) -> Vector3:
	var pts: Array = SIDE_P[s]
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[2]
	var p: Vector2 = a.lerp(b, t)
	return Vector3(p.x, y, p.y) + OUT[s] * o


## The trim along an outside eave, in the theme's look.
static func _eave(kit: MeshKit, st: Dictionary, s: int, y: float) -> void:
	var out: Vector3 = OUT[s]
	var trim: Array = st.get("trim", [])
	match str(st.get("eave", "plain")):
		"wavy":
			var c: Color = _c("#B9C6D8", 0.6)
			for i: int in 10:
				var yl: float = y - (0.1 if i % 2 == 0 else 0.0)
				var a: Vector3 = _along(s, float(i) / 10.0, 0.01, y)
				var b: Vector3 = _along(s, float(i + 1) / 10.0, 0.01, y)
				kit.quad_flat(Vector3(a.x, yl, a.z), Vector3(b.x, yl, b.z), b, a, c, out)
		"fringe":
			var cols: Array[Color] = [_c("#F0CF7A", 1.0), _c("#E0B55A", 1.0), _c("#F7DE96", 1.0), _c("#D9A84A", 1.0)]
			for i: int in 18:
				var t0: float = float(i) / 18.0
				var t1: float = float(i + 1) / 18.0
				var ln: float = 0.28 + 0.12 * float((i * 7) % 3)
				var a: Vector3 = _along(s, t0, 0.02, y + 0.02)
				var b: Vector3 = _along(s, t1, 0.02, y + 0.02)
				var tip: Vector3 = (a + b) * 0.5 + out * 0.1 + Vector3(0.0, -ln, 0.0)
				kit.tri_flat(a, b, tip, cols[i % 4], out + Vector3(0, -0.3, 0))
				kit.tri_flat(a, b, tip, _c("#8A5636", 1.0), -out)
		"scallop":
			var ca: Color = _c(str(trim[0]), 0.8)
			var cb: Color = _c(str(trim[1]), 0.8)
			var bulb: Color = K.gw("yellow")
			for i: int in 6:
				var a: Vector3 = _along(s, float(i) / 6.0, 0.04, y)
				var b: Vector3 = _along(s, float(i + 1) / 6.0, 0.04, y)
				var tip: Vector3 = (a + b) * 0.5 + Vector3(0.0, -0.4, 0.0) + out * 0.1
				var fc: Color = ca if i % 2 == 0 else cb
				kit.tri_flat(a, b, tip, fc, out)
				kit.tri_flat(a, b, tip, fc, -out)
				kit.sphere(tip + Vector3(0.0, 0.05, 0.0) + out * 0.04, 0.06, bulb, 4, 2, true)
		"rim":
			var c: Color = _c(str(trim[0]), 0.8)
			var a: Vector3 = _along(s, 0.0, 0.0, y - 0.06)
			var b: Vector3 = _along(s, 1.0, -0.14, y + 0.14)
			kit.block(a.min(b), a.max(b), c, 0.0)
			kit.sphere(_along(s, 0.0, 0.03, y - 0.05), 0.08, K.gw("yellow"), 4, 2, true)
		"rope":
			var c: Color = _c(str(trim[0]), 1.0)
			kit.cylinder(_along(s, 0.0, 0.03, y + 0.02), _along(s, 1.0, 0.03, y + 0.02), 0.05, 0.05, 5, c, false, true)
			var sail: Color = _c("#FFF3D9", 1.0)
			for i: int in 5:
				var a: Vector3 = _along(s, (float(i) + 0.15) / 5.0, 0.04, y)
				var b: Vector3 = _along(s, (float(i) + 0.85) / 5.0, 0.04, y)
				var tip: Vector3 = (a + b) * 0.5 + Vector3(0.0, -0.25, 0.0)
				kit.tri_flat(a, b, tip, sail, out)
				kit.tri_flat(a, b, tip, sail, -out)
		"band":
			var gold: Color = _c(str(trim[1]), 0.6)
			for i: int in 5:
				kit.sphere(_along(s, (float(i) + 0.5) / 5.0, 0.05, y - 0.22), 0.09, gold, 4, 3, true)
			kit.cylinder(_along(s, 0.0, 0.04, y - 0.02), _along(s, 1.0, 0.04, y - 0.02), 0.05, 0.05, 4, gold, false, true)
		"fronds":
			var cols: Array[Color] = []
			for h: Variant in trim:
				cols.append(_c(str(h), 1.0))
			for i: int in 5:
				var base: Vector3 = _along(s, (float(i) + 0.5) / 5.0, -0.1, y + 0.08)
				K.frond(kit, base, out, 0.7, 0.24, 0.05, 0.45, cols[i % cols.size()], cols[(i + 2) % cols.size()], 3)


## A closed gable end over an outside side, or the step where this tile's
## roof stands over its neighbor's: a wall of the theme's color down to the
## lower line, a board along its top and on a big gable a small window.
static func _gable_end(kit: MeshKit, st: Dictionary, s: int, hh: PackedFloat32Array, low: PackedFloat32Array, y0: float, outside: bool) -> void:
	if not st.has("gable"):
		return
	var idx: Array = SIDE_I[s]
	var pts: Array = SIDE_P[s]
	var out: Vector3 = OUT[s]
	var wall: Color = _c(str(st["gable"]), 1.0)
	var verge: Color = _c(str(st.get("verge", "#6E4530")), 1.0)
	var floor_y: float = Y0 if outside else y0
	for k: int in 2:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var ta: float = y0 + hh[idx[k]]
		var tb: float = y0 + hh[idx[k + 1]]
		var la: float = floor_y + low[k]
		var lb: float = floor_y + low[k + 1]
		if ta <= la + 0.01 and tb <= lb + 0.01:
			continue
		ta = maxf(ta, la)
		tb = maxf(tb, lb)
		kit.quad_flat(Vector3(a.x, la, a.y), Vector3(b.x, lb, b.y), Vector3(b.x, tb, b.y), Vector3(a.x, ta, a.y), wall, out)
		# The board along the top, a little proud of the wall.
		var o: Vector3 = out * 0.05
		var ua: Vector3 = Vector3(a.x, ta + 0.03, a.y) + o
		var ub: Vector3 = Vector3(b.x, tb + 0.03, b.y) + o
		var d: Vector3 = Vector3(0.0, -0.2, 0.0)
		kit.quad_flat(ua, ub, ub + d, ua + d, verge, out)
		kit.quad_flat(ua, ub, ub - o * 2.0, ua - o * 2.0, verge, Vector3.UP)
	# A small window on a tall gable, under its peak.
	var peak: float = hh[idx[1]]
	var floor_mid: float = floor_y + low[1]
	if outside and st.has("window") and peak >= hh[idx[0]] and peak >= hh[idx[2]] and y0 + peak - floor_mid >= 2.4:
		var m: Vector2 = pts[1]
		var cy: float = floor_mid + (y0 + peak - floor_mid) * 0.4
		var c3: Vector3 = Vector3(m.x, cy, m.y) + out * 0.04
		var side: Vector3 = Vector3(out.z, 0.0, -out.x)
		var fr: Color = _c(str(st.get("frame", "#6E4530")), 1.0)
		var gl: Color = K.gw(str(st["window"]))
		var w: float = 0.32
		var h: float = 0.42
		kit.quad_flat(c3 - side * (w + 0.07) + Vector3(0, -h - 0.07, 0), c3 + side * (w + 0.07) + Vector3(0, -h - 0.07, 0), c3 + side * (w + 0.07) + Vector3(0, h + 0.07, 0), c3 - side * (w + 0.07) + Vector3(0, h + 0.07, 0), fr, out)
		var g3: Vector3 = c3 + out * 0.02
		kit.quad_flat(g3 - side * w + Vector3(0, -h, 0), g3 + side * w + Vector3(0, -h, 0), g3 + side * w + Vector3(0, h, 0), g3 - side * w + Vector3(0, h, 0), gl, out)
		var b3: Vector3 = g3 + out * 0.01
		kit.quad_flat(b3 - side * 0.03 + Vector3(0, -h, 0), b3 + side * 0.03 + Vector3(0, -h, 0), b3 + side * 0.03 + Vector3(0, h, 0), b3 - side * 0.03 + Vector3(0, h, 0), fr, out)
		kit.quad_flat(b3 - side * w + Vector3(0, -0.03, 0), b3 + side * w + Vector3(0, -0.03, 0), b3 + side * w + Vector3(0, 0.03, 0), b3 - side * w + Vector3(0, 0.03, 0), fr, out)


## A ridge roll along a fold of the roof.
static func _cap(kit: MeshKit, st: Dictionary, a: Vector3, b: Vector3) -> void:
	var r: float = float(st.get("ridge_r", 0.0))
	if r <= 0.0:
		return
	var c: Color = _c(str(st.get("ridge", "#FFF6E5")), float(st.get("ridge_fin", st.get("fin", 1.0))))
	var lift: Vector3 = Vector3(0.0, r * 0.35, 0.0)
	kit.cylinder(a + lift, b + lift, r, r, 6, c, true, true)


## A dark line down a valley.
static func _valley(kit: MeshKit, st: Dictionary, a: Vector3, b: Vector3) -> void:
	var c: Color = K.sh(_c(str((st["cols"] as Array)[0]), float(st.get("fin", 1.0))), -0.45)
	kit.cylinder(a + Vector3(0, 0.01, 0), b + Vector3(0, 0.01, 0), 0.06, 0.06, 4, c, false, true)


## A gutter where two slopes meet at the eave.
static func _gutter(kit: MeshKit, st: Dictionary, a: Vector2, b: Vector2, y: float) -> void:
	var c: Color = _c(str(st.get("fascia", "#9A6642")), 1.0)
	var lo: Vector2 = a.min(b)
	var hi: Vector2 = a.max(b)
	var wx: float = 0.16 if hi.x - lo.x < 0.01 else 0.0
	var wz: float = 0.16 if hi.y - lo.y < 0.01 else 0.0
	kit.block(Vector3(lo.x - wx, y - 0.08, lo.y - wz), Vector3(hi.x + wx, y + 0.06, hi.y + wz), c, 0.0)


# Flat tiles -------------------------------------------------------------------

static func _flat(kit: MeshKit, st: Dictionary, body: String) -> bool:
	var parts: PackedStringArray = body.split(":")
	if parts.size() != 2 or parts[0].length() != 4 or parts[1].length() != 4:
		return false
	var outside: Array[bool] = []
	for i: int in 4:
		outside.append(parts[0][i] == "1")
	var concave: Array[bool] = []
	for i: int in 4:
		concave.append(parts[1][i] == "1")
	var deck: Color = _c(str(st["deck"]), float(st.get("deck_fin", 0.8)))
	var top: float = Y0 + DECK
	kit.quad_flat(Vector3(-2, top, -2), Vector3(2, top, -2), Vector3(2, top, 2), Vector3(-2, top, 2), deck, Vector3.UP)
	var side_c: Color = K.sh(deck, -0.12)
	for s: int in 4:
		if outside[s]:
			var a: Vector3 = _along(s, 0.0, 0.0, Y0 - 0.1)
			var b: Vector3 = _along(s, 1.0, 0.0, Y0 - 0.1)
			kit.quad_flat(a, b, Vector3(b.x, top, b.z), Vector3(a.x, top, a.z), side_c, OUT[s])
	var inset: float = float(st.get("inset", 0.0))
	if inset > 0.0:
		var layer: Color = _c(str(st["layer"]), float(st.get("layer_fin", 0.8)))
		_inset_layer(kit, outside, concave, inset, top, top + 0.06, layer)
	_flat_edges(kit, st, outside, concave, top)
	return true


## A raised layer over the tile, kept back by inset from outside sides and
## from corners that turn inward, with its edges showing there.
static func _inset_layer(kit: MeshKit, outside: Array[bool], concave: Array[bool], inset: float, y0: float, y1: float, col: Color) -> void:
	var xs: Array[float] = [-2.0, -2.0 + inset, 2.0 - inset, 2.0]
	var zs: Array[float] = [-2.0, -2.0 + inset, 2.0 - inset, 2.0]
	var keep: Array[bool] = []
	for b: int in 3:
		for a: int in 3:
			var k: bool = true
			if (a == 0 and outside[3]) or (a == 2 and outside[1]) or (b == 0 and outside[0]) or (b == 2 and outside[2]):
				k = false
			# Corners in local order: north west, north east, south east, south west.
			if (a == 0 and b == 0 and concave[0]) or (a == 2 and b == 0 and concave[1]) or (a == 2 and b == 2 and concave[2]) or (a == 0 and b == 2 and concave[3]):
				k = false
			keep.append(k)
	var side_c: Color = K.sh(col, -0.15)
	for b: int in 3:
		for a: int in 3:
			if not keep[b * 3 + a]:
				continue
			var x0: float = xs[a]
			var x1: float = xs[a + 1]
			var z0: float = zs[b]
			var z1: float = zs[b + 1]
			kit.quad_flat(Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), col, Vector3.UP)
			# Edges toward cells left out.
			if a > 0 and not keep[b * 3 + a - 1]:
				kit.quad_flat(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), side_c, Vector3.LEFT)
			if a < 2 and not keep[b * 3 + a + 1]:
				kit.quad_flat(Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), side_c, Vector3.RIGHT)
			if b > 0 and not keep[(b - 1) * 3 + a]:
				kit.quad_flat(Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), side_c, Vector3.FORWARD)
			if b < 2 and not keep[(b + 1) * 3 + a]:
				kit.quad_flat(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), side_c, Vector3.BACK)


## The border of a flat roof on its outside sides.
static func _flat_edges(kit: MeshKit, st: Dictionary, outside: Array[bool], concave: Array[bool], top: float) -> void:
	var kind: String = str(st.get("edge", "none"))
	for s: int in 4:
		if not outside[s]:
			continue
		var out: Vector3 = OUT[s]
		match kind:
			"hazard":
				for k: int in 6:
					var c: Color = K.gl("yellow") if k % 2 == 0 else K.gl("#22305C")
					var a: Vector3 = _along(s, (float(k) + 0.1) / 6.0, -0.06, top)
					var b: Vector3 = _along(s, (float(k) + 0.9) / 6.0, -0.32, top + 0.03)
					K.sb(kit, a.min(b), a.max(b), c)
			"lights":
				for k: int in 3:
					K.bulb(kit, _along(s, (float(k) + 0.5) / 3.0, -0.12, top + 0.06), 0.08, K.gw("#35E3FF") if k % 2 == 0 else K.gw("#8450E6"))
			"icing":
				for k: int in 4:
					var p: Vector3 = _along(s, (float(k) + 0.5) / 4.0, -0.02, Y0 + 0.12)
					kit.sphere(p, 0.5, K.gl("white"), 6, 3, true, Vector3(1.0, 0.62, 1.0))
			"sprinkles":
				for k: int in 8:
					var p: Vector3 = _along(s, (float(k) + 0.5) / 8.0, 0.0, Y0 + 0.02)
					kit.sphere(p, 0.15, K.gl(["#FF4D5A", "#FFD02E", "#38B6FF", "#4EDBA6", "#8450E6", "#FF9326"][(k + s * 3) % 6]), 4, 2, true)
	if kind == "lights":
		# A bulb on each outer corner.
		for c: int in 4:
			if outside[c] and outside[(c + 1) % 4]:
				var p: Vector2 = SIDE_P[c][2]
				K.bulb(kit, Vector3(p.x * 1.02, Y0 + 0.2, p.y * 1.02), 0.09, K.gw("#35E3FF"))


# Stepped slab tiles -----------------------------------------------------------

const SLAB_STONE: String = "#A9BFA0"
const SLAB_LIGHT: String = "#C6D6B8"
const SLAB_DARK: String = "#84A28A"


static func _slab(kit: MeshKit, body: String) -> bool:
	var v: PackedStringArray = body.split(",")
	if v.size() != 9:
		return false
	var lv: int = clampi(v[0].to_int(), 0, STEPS)
	var ring: Array[int] = []
	for i: int in 8:
		ring.append(clampi(v[i + 1].to_int(), -1, STEPS))
	# Sides N, E, S, W are ring 0, 2, 4, 6; corners NW, NE, SE, SW are 7, 1, 3, 5.
	for k: int in range(0, lv + 1):
		var y0: float = Y0 if k == 0 else Y0 + STEP_H * float(k)
		var y1: float = Y0 + STEP_H * float(k + 1)
		var col: Color = K.mt(SLAB_STONE if k % 2 == 0 else SLAB_LIGHT)
		var lower: Array[bool] = []
		for s: int in 4:
			lower.append(ring[s * 2] < k)
		var corners: Array[bool] = []
		for c: int in [7, 1, 3, 5]:
			corners.append(ring[c] < k)
		var inset: float = 0.0 if k == 0 else 0.45
		if k == 0:
			kit.quad_flat(Vector3(-2, y1, -2), Vector3(2, y1, -2), Vector3(2, y1, 2), Vector3(-2, y1, 2), col, Vector3.UP)
			for s: int in 4:
				if lower[s]:
					var a: Vector3 = _along(s, 0.0, 0.0, Y0 - 0.1)
					var b: Vector3 = _along(s, 1.0, 0.0, Y0 - 0.1)
					kit.quad_flat(a, b, Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z), K.sh(col, -0.14), OUT[s])
		else:
			_inset_layer(kit, lower, corners, inset, y0, y1, col)
		# Gold studs along every edge that steps down.
		for s: int in 4:
			if not lower[s]:
				continue
			for i: int in 3:
				var p: Vector3 = _along(s, (float(i) + 0.5) / 3.0, -inset + 0.02, (y0 + y1) * 0.5)
				kit.sphere(p, 0.06, K.me("gold"), 4, 2, true)
	# Vines down the outside.
	for s: int in 4:
		if ring[s * 2] >= 0:
			continue
		for i: int in 2:
			var t: float = 0.3 + 0.4 * float(i)
			var a: Vector3 = _along(s, t, 0.02, Y0 + 0.3)
			var pts: PackedVector3Array = PackedVector3Array([a, a + OUT[s] * 0.06 + Vector3(0, -0.4, 0), a + OUT[s] * 0.03 + Vector3(0.03, -0.8, 0)])
			K.path_tube(kit, pts, 0.03, 0.02, K.mt("#2F8F46"), 4)
			kit.sphere(pts[2], 0.1, K.mt("#8FDD5A"), 5, 3, true, Vector3(1.0, 0.6, 1.0))
	return true


# Decorations ------------------------------------------------------------------

## One decoration with its origin on the roof's surface (the tip of a tent,
## the deck of a flat roof). Its foot reaches down into the roof, so it
## stands on a slope too.
static func _deco(kit: MeshKit, model: String, name: String) -> bool:
	match model + "|" + name:
		"castle_roof_tile|chim":
			kit.block(Vector3(-0.3, -1.0, -0.3), Vector3(0.3, 1.2, 0.3), K.mt("#C4BAD6"), 0.04)
			kit.block(Vector3(-0.35, 1.2, -0.35), Vector3(0.35, 1.35, 0.35), K.mt("#DDE2F0"), 0.03)
			kit.cylinder(Vector3(0.0, 1.35, 0.0), Vector3(0.0, 1.75, 0.0), 0.18, 0.15, 7, K.gl("#E07A4E"), true, true)
		"castle_roof_tile|vane", "spooky_roof_slate|vane":
			var gold: Color = K.me("gold")
			kit.cylinder(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.95, 0.0), 0.03, 0.025, 4, gold, false, true)
			kit.sphere(Vector3(0.0, 0.2, 0.0), 0.08, gold, 5, 3, true)
			if model.begins_with("spooky"):
				K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.15, -0.03)), 0.24, 0.06, K.gw("#FFE98A"), 5)
			else:
				# An arrow and a little rooster on top.
				kit.block(Vector3(-0.45, 0.72, -0.02), Vector3(0.45, 0.76, 0.02), gold, 0.0)
				kit.tri_flat(Vector3(0.45, 0.66, 0.0), Vector3(0.45, 0.82, 0.0), Vector3(0.6, 0.74, 0.0), gold, Vector3.BACK)
				kit.tri_flat(Vector3(0.45, 0.66, 0.0), Vector3(0.45, 0.82, 0.0), Vector3(0.6, 0.74, 0.0), gold, Vector3.FORWARD)
				kit.sphere(Vector3(0.0, 1.05, 0.0), 0.12, gold, 6, 4, true, Vector3(1.4, 1.0, 0.6))
				kit.sphere(Vector3(0.14, 1.17, 0.0), 0.06, gold, 5, 3, true)
				kit.tri_flat(Vector3(-0.12, 1.05, 0.0), Vector3(-0.3, 1.25, 0.0), Vector3(-0.26, 0.98, 0.0), gold, Vector3.BACK)
				kit.tri_flat(Vector3(-0.12, 1.05, 0.0), Vector3(-0.3, 1.25, 0.0), Vector3(-0.26, 0.98, 0.0), gold, Vector3.FORWARD)
		"west_roof_tin|chim":
			kit.cylinder(Vector3(0.0, -0.8, 0.0), Vector3(0.0, 1.4, 0.0), 0.16, 0.16, 8, K.me("#4B5A78"), true, true)
			kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.4, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.0, 0.25)]), 8, K.me("#C8603A"), false)
		"west_roof_shingle|side":
			_dormer(kit, K.mt("#C99565"), K.gl("#2EC4B6"), K.mt("#8E5F3B"))
		"pirate_roof_thatch|vane":
			kit.cylinder(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 1.2, 0.0), 0.04, 0.035, 5, K.mt("#6A3F2A"), true, true)
			kit.sphere(Vector3(0.0, 1.24, 0.0), 0.13, K.me("gold"), 6, 4, true)
			K.cloth(kit, Vector3(0.0, 1.1, 0.0), Vector3(0.0, 1.1, -0.7), 0.4, K.mt("#22305C"), 0.04, true)
			kit.sphere(Vector3(0.0, 0.92, -0.32), 0.07, K.mt("white"), 5, 3, true)
		"spooky_roof_slate|chim":
			kit.box(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0.0, 0.1, 0.0)), Vector3(0.28, 1.2, 0.28), K.mt("#9A5E8E"), 0.0)
			kit.box(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(-0.16, 1.32, 0.0)), Vector3(0.36, 0.08, 0.36), K.mt("#C8B6DE"), 0.0)
			kit.sphere(Vector3(-0.3, 1.72, 0.0), 0.28, K.gw("#8CFF8A"), 8, 6, true)
			kit.sphere(Vector3(-0.5, 2.2, 0.0), 0.2, K.gw("#8CFF8A"), 7, 5, true)
			kit.sphere(Vector3(-0.65, 2.55, 0.0), 0.13, K.gw("#8CFF8A"), 6, 4, true)
		"spooky_roof_patched|vane":
			kit.sphere(Vector3(0.0, 0.25, 0.0), 0.32, K.gl("#FF8A1F"), 8, 6, true, Vector3(1.2, 0.9, 1.2))
			kit.cylinder(Vector3(0.0, 0.5, 0.0), Vector3(0.03, 0.72, 0.0), 0.05, 0.04, 4, K.mt("#3FA34D"), true, true)
			kit.sphere(Vector3(0.0, 0.3, 0.37), 0.06, K.gw("#FFE98A"), 4, 2, true)
		"spooky_roof_patched|side":
			kit.block(Vector3(-0.45, -0.7, -0.3), Vector3(0.45, 0.5, 0.25), K.mt("#4A3B6B"), 0.0)
			kit.cylinder(Vector3(0.0, 0.05, 0.25), Vector3(0.0, 0.05, 0.32), 0.34, 0.34, 10, K.gw("#FFE98A"), true, true)
			K.torus(kit, Vector3(0.0, 0.05, 0.33), 0.34, 0.06, K.mt("#2B2250"), Vector3.BACK, 10, 4)
			K.sb(kit, Vector3(-0.03, -0.28, 0.32), Vector3(0.03, 0.38, 0.36), K.mt("#2B2250"))
			K.sb(kit, Vector3(-0.33, 0.02, 0.32), Vector3(0.33, 0.08, 0.36), K.mt("#2B2250"))
			kit.quad_flat(Vector3(-0.5, 0.5, 0.3), Vector3(0.5, 0.5, 0.3), Vector3(0.5, 0.5, -0.35), Vector3(-0.5, 0.5, -0.35), K.gl("#3E3475"), Vector3.UP)
		"fair_roof_canopy|main", "fair_roof_canopy|tip":
			kit.sphere(Vector3(0.0, 0.0, 0.0), 0.2, K.me("gold"), 8, 5, true)
			if name == "main":
				kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.9, 0.0), 0.05, 0.03, 5, K.me("gold"), false, true)
				kit.sphere(Vector3(0.0, 0.92, 0.0), 0.07, K.me("gold"), 5, 3, true)
				kit.tri_flat(Vector3(0.0, 0.88, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.75, 0.69, 0.0), K.mt("coral"), Vector3.BACK)
				kit.tri_flat(Vector3(0.0, 0.88, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.75, 0.69, 0.0), K.mt("coral"), Vector3.FORWARD)
		"fair_roof_pennant|main", "fair_roof_pennant|tip":
			var tall: int = 8 if name == "main" else 3
			for j: int in tall:
				var y: float = -0.1 + 0.25 * float(j)
				kit.cylinder(Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.25, 0.0), 0.07, 0.07, 6, K.gl("red") if j % 2 == 0 else K.gl("warm_white"), false, true)
			var top: float = -0.1 + 0.25 * float(tall)
			K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.25, -0.06)), 0.34 if name == "main" else 0.22, 0.12, K.me("gold"))
			if name == "main":
				var flags: Array[Color] = [K.mt("coral"), K.mt("yellow"), K.mt("sky"), K.mt("mint"), K.mt("hot_pink"), K.mt("orange")]
				for k: int in 4:
					var a: float = PI * 0.25 + PI * 0.5 * float(k)
					K.bunting(kit, Vector3(0.0, top - 0.05, 0.0), Vector3(cos(a) * 2.2, top - 1.6, sin(a) * 2.2), 0.2, 6, flags, 0.4)
		"pirate_roof_sail|main", "pirate_roof_sail|tip":
			var wood: Color = K.mt("#6A3F2A")
			var mh: float = 1.1 if name == "main" else 0.5
			kit.cylinder(Vector3(0.0, -0.3, 0.0), Vector3(0.0, mh, 0.0), 0.08, 0.06, 6, wood, true, true)
			kit.sphere(Vector3(0.0, mh + 0.05, 0.0), 0.1, K.me("gold"), 6, 4, true)
			if name == "main":
				kit.cylinder(Vector3(0.0, 0.8, -0.7), Vector3(0.0, 0.8, 0.7), 0.05, 0.05, 5, wood, true, true)
				K.cloth(kit, Vector3(0.0, 1.05, 0.0), Vector3(0.0, 1.05, -0.8), 0.4, K.mt("#22305C"), 0.04, true)
		"castle_roof_cone|main", "castle_roof_cone|tip":
			var gold2: Color = K.me("gold")
			kit.sphere(Vector3(0.0, 0.0, 0.0), 0.15, gold2, 7, 5, true)
			kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.9 if name == "main" else 0.5, 0.0), 0.04, 0.03, 5, gold2, false, true)
			if name == "main":
				K.cloth(kit, Vector3(0.0, 0.85, 0.0), Vector3(0.9, 0.85, 0.0), 0.45, K.gl("red"), 0.05, true)
			else:
				kit.sphere(Vector3(0.0, 0.55, 0.0), 0.08, gold2, 5, 3, true)
		"jungle_roof_leaf|main", "jungle_roof_leaf|tip":
			var top3: Vector3 = Vector3(0.0, -0.1, 0.0)
			for k: int in 6:
				var a: float = TAU * float(k) / 6.0 + 0.3
				var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
				K.frond(kit, top3 + d * 0.15, d, 1.1, 0.4, 0.3, 0.7, K.mt("#1F8A4C") if k % 2 == 0 else K.mt("#3FB34F"), K.mt("#8FDD5A"), 3)
			kit.sphere(Vector3(0.0, 0.1, 0.0), 0.32, K.mt("#3FB34F"), 8, 5, true)
			if name == "main":
				for fk: int in 3:
					var fa: float = float(fk) * 2.1
					kit.sphere(Vector3(cos(fa) * 0.28, 0.42, sin(fa) * 0.28), 0.12, K.mt("orange"), 5, 3, true)
		"space_roof_hatch|main":
			kit.cylinder(Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.25, 0.0), 1.15, 1.05, 14, K.gl("#C9D6EE"), true, true)
			K.torus(kit, Vector3(0.0, 0.25, 0.0), 1.05, 0.09, K.me("#8FA0C4"), Vector3.UP, 14, 4)
			kit.cylinder(Vector3(0.0, 0.25, 0.0), Vector3(0.0, 0.37, 0.0), 0.9, 0.85, 14, K.gl("#22305C"), true, true)
			K.torus(kit, Vector3(0.0, 0.5, 0.0), 0.42, 0.06, K.me("#B7C4E0"), Vector3.UP, 10, 4)
			for i: int in 4:
				var a2: float = float(i) * PI * 0.5
				kit.cylinder(Vector3(0.0, 0.5, 0.0), Vector3(cos(a2) * 0.42, 0.5, sin(a2) * 0.42), 0.05, 0.05, 4, K.me("#B7C4E0"), false, false)
			kit.sphere(Vector3(0.0, 0.5, 0.0), 0.12, K.gl("#FF9326"), 6, 4, true)
			for i2: int in 6:
				var a3: float = TAU * float(i2) / 6.0
				K.bulb(kit, Vector3(cos(a3) * 0.78, 0.39, sin(a3) * 0.78), 0.07, K.gw("#35E3FF") if i2 % 2 == 0 else K.gw("#8450E6"))
			kit.cylinder(Vector3(1.4, 0.0, -1.1), Vector3(1.4, 1.5, -1.1), 0.04, 0.03, 5, K.me("#B7C4E0"), true, true)
			kit.sphere(Vector3(1.4, 1.55, -1.1), 0.1, K.gw("red"), 6, 4, true)
		"space_roof_hatch|a":
			kit.block(Vector3(-0.35, -0.02, -0.25), Vector3(0.35, 0.3, 0.25), K.gl("#C9D6EE"), 0.04)
			for k: int in 3:
				K.sb(kit, Vector3(-0.3, 0.12 + 0.05 * float(k), 0.25), Vector3(0.3, 0.14 + 0.05 * float(k), 0.27), K.mt("#22305C"))
		"space_roof_hatch|b":
			kit.cylinder(Vector3(0.0, -0.02, 0.0), Vector3(0.0, 0.12, 0.0), 0.4, 0.4, 10, K.gl("#22305C"), true, true)
			kit.sphere(Vector3(0.0, 0.12, 0.0), 0.3, K.gs("#9FE8FF"), 8, 4, true, Vector3(1.0, 0.5, 1.0))
		"space_roof_dome|main", "space_roof_dome|a", "space_roof_dome|b":
			var r: float = 1.75 if name == "main" else (1.3 if name == "a" else 0.85)
			kit.cylinder(Vector3(0.0, -0.02, 0.0), Vector3(0.0, 0.08, 0.0), r + 0.08, r + 0.08, 16, K.gl("#22305C"), true, true)
			K.dome(kit, Vector3(0.0, 0.08, 0.0), r, K.gs("#9FE8FF"), 16, 6, 0.85)
			var ribs: int = 6 if name == "main" else 4
			for i: int in ribs:
				var a: float = PI * float(i) / float(ribs)
				var pts: PackedVector3Array = PackedVector3Array()
				for j: int in 7:
					var t: float = PI * float(j) / 6.0
					pts.append(Vector3(cos(a) * cos(t) * (r + 0.03), 0.08 + sin(t) * r * 0.86, sin(a) * cos(t) * (r + 0.03)))
				K.path_tube(kit, pts, 0.04, 0.04, K.me("#B7C4E0"), 4)
			K.torus(kit, Vector3(0.0, 0.12, 0.0), r, 0.06, K.me("#B7C4E0"), Vector3.UP, 16, 4)
			kit.sphere(Vector3(0.0, 0.08 + r * 0.86 + 0.08, 0.0), 0.14 if name == "main" else 0.09, K.gw("#FF9326"), 7, 5, true)
		"candy_roof_icing|main", "candy_roof_icing|a":
			var big: float = 0.75 if name == "main" else 0.5
			var cols: Array[String] = ["#FF8FC4", "white", "#4EDBA6", "yellow", "violet"]
			var lvls: int = 3 if name == "main" else 2
			for lv: int in lvls:
				var rr: float = big * (1.0 - 0.28 * float(lv))
				kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, big * 0.32 * float(lv), 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(rr, 0.0), Vector2(rr * 1.05, big * 0.15), Vector2(rr * 0.85, big * 0.34), Vector2(0.0, big * 0.36)]), 7, K.gl(cols[(lv + (0 if name == "main" else 2)) % cols.size()]), true, float(lv) * 0.3)
			if name == "main":
				kit.sphere(Vector3(0.0, big * 1.3, 0.0), 0.26, K.gl("red"), 8, 5, true)
				kit.sphere(Vector3(0.08, big * 1.42, 0.12), 0.07, K.gl("white"), 5, 3, true)
		"candy_roof_icing|b":
			for k: int in 6:
				var a4: float = float(k) * 1.1
				var p: Vector3 = Vector3(cos(a4) * (0.3 + 0.12 * float(k % 3)), 0.02, sin(a4) * (0.3 + 0.12 * float(k % 3)))
				kit.box(Transform3D(Basis(Vector3.UP, a4 * 1.7), p), Vector3(0.09, 0.025, 0.025), K.gl(["#FF4D5A", "#FFD02E", "#38B6FF", "#4EDBA6", "#8450E6", "#FF9326"][k]), 0.0)
		"candy_roof_gumdrop|main", "candy_roof_gumdrop|a", "candy_roof_gumdrop|b", "candy_roof_gumdrop|c":
			var spots: Array = []
			match name:
				"main":
					spots = [[Vector2(0.0, 0.0), 1.15, 1.25, "red"], [Vector2(0.95, 0.7), 0.5, 0.6, "yellow"], [Vector2(-0.9, -0.6), 0.5, 0.7, "#4EDBA6"]]
				"a":
					spots = [[Vector2(-0.5, -0.3), 0.6, 0.75, "violet"], [Vector2(0.55, -0.2), 0.55, 0.62, "orange"], [Vector2(0.0, 0.6), 0.6, 0.82, "#FF8FC4"]]
				"b":
					spots = [[Vector2(-0.35, 0.0), 0.62, 0.8, "sky"], [Vector2(0.5, 0.25), 0.5, 0.6, "#E83E9C"]]
				_:
					spots = [[Vector2(0.0, 0.0), 0.78, 1.0, "yellow"]]
			var n: int = 0
			for sp: Array in spots:
				var c2: Vector2 = sp[0]
				var rr2: float = sp[1]
				var hh2: float = sp[2]
				kit.lathe(Transform3D(Basis.IDENTITY, Vector3(c2.x, -0.02, c2.y)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(rr2, 0.0), Vector2(rr2 * 0.9, hh2 * 0.45), Vector2(rr2 * 0.48, hh2 * 0.88), Vector2(0.0, hh2)]), 7, K.gl(str(sp[3])), true)
				if n % 2 == 0:
					K.bulb(kit, Vector3(c2.x + rr2 * 0.3, hh2 * 0.7, c2.y + rr2 * 0.45), 0.05, K.gw("white"))
				n += 1
		"roof_flat|a":
			kit.block(Vector3(-0.3, -0.02, -0.3), Vector3(0.3, 0.35, 0.3), K.gl("warm_white"), 0.04)
		"jungle_roof_slab|main":
			kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.02, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.1, 0.0), Vector2(0.7, 0.55), Vector2(0.0, 1.0)]), 4, K.mt(SLAB_DARK), false, PI * 0.25)
			kit.sphere(Vector3(0.0, 1.0, 0.0), 0.17, K.me("gold"), 7, 5, true)
			for k: int in 4:
				var a5: float = PI * 0.5 * float(k)
				kit.sphere(Vector3(cos(a5) * 0.72, 0.25, sin(a5) * 0.72), 0.07, K.me("gold"), 4, 2, true)
		"jungle_roof_slab|a":
			K.blob(kit, Vector3(0.0, 0.05, 0.0), 0.45, K.mt("#4FB05A"), 61, Vector3(1.5, 0.5, 1.2), 6, 4, 0.1, -0.2, 0.1)
			K.blob(kit, Vector3(0.45, 0.05, 0.3), 0.3, K.mt("#4FB05A"), 62, Vector3(1.3, 0.5, 1.3), 6, 4, 0.1, -0.2, 0.1)
		"jungle_roof_slab|b":
			for k: int in 3:
				var a6: float = float(k) * 2.2
				K.frond(kit, Vector3(0.0, 0.02, 0.0), Vector3(cos(a6), 0.0, sin(a6)), 0.7, 0.22, 0.25, 0.4, K.mt("#1F8A4C"), K.mt("#8FDD5A"), 3)
			kit.sphere(Vector3(0.0, 0.12, 0.0), 0.1, K.mt("orange"), 5, 3, true)
		_:
			return false
	return true


## A small dormer facing +Z: front wall with a glowing window, a little
## gable roof running back into the slope.
static func _dormer(kit: MeshKit, wall: Color, trim: Color, roof: Color) -> void:
	kit.block(Vector3(-0.5, -0.9, -0.8), Vector3(0.5, 0.55, 0.3), wall, 0.0)
	kit.tri_flat(Vector3(-0.58, 0.55, 0.36), Vector3(0.58, 0.55, 0.36), Vector3(0.0, 1.0, 0.36), trim, Vector3.BACK)
	kit.quad_flat(Vector3(-0.62, 0.52, 0.38), Vector3(0.0, 1.02, 0.38), Vector3(0.0, 1.02, -0.9), Vector3(-0.62, 0.52, -0.9), roof, Vector3(-1, 1, 0))
	kit.quad_flat(Vector3(0.62, 0.52, 0.38), Vector3(0.0, 1.02, 0.38), Vector3(0.0, 1.02, -0.9), Vector3(0.62, 0.52, -0.9), roof, Vector3(1, 1, 0))
	K.sb(kit, Vector3(-0.3, 0.0, 0.3), Vector3(0.3, 0.42, 0.33), K.gw("#FFD98A"))
	K.sb(kit, Vector3(-0.36, -0.05, 0.3), Vector3(0.36, 0.0, 0.36), trim)
