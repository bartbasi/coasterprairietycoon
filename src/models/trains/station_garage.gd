# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The pit garage station: white steel columns with a red band, a sawtooth
## roof in the ride's rail color with lit skylights, a pit lane kerb along both
## roof edges, a big colored pit number on every bay, pennants across, two
## roof ventilators (one turns), tire stacks and a parked spare car on top, a
## big scoreboard at the front edge, a finish banner over the exit and a pit
## stop light at the entrance. See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

## How far the roof slab stands over the eave line.
const SLAB_UP: float = 0.5
## The colors of the pit numbers, one per bay in turn.
const BAYS: Array[String] = ["red", "yellow", "mint", "sky", "orange", "magenta"]


static func _white() -> Color:
	return ModelStyle.gloss(Palette.color("white"))


static func _black() -> Color:
	return ModelStyle.gloss(Palette.color("rubber"))


static func _lamp(key: String) -> Color:
	return ModelStyle.glow(Palette.color(key))


static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


## A chequered face: cols by rows of black quads on the plane x = x0, from z0
## to z1 and y0 to y1, seen from both sides.
static func _checks(kit: MeshKit, xf: Transform3D, x0: float, z0: float, z1: float, y0: float, y1: float, cols: int, rows: int) -> void:
	var black: Color = _black()
	for r: int in rows:
		for c: int in cols:
			if (r + c) % 2 == 0:
				continue
			var za: float = lerpf(z0, z1, float(c) / float(cols))
			var zb: float = lerpf(z0, z1, float(c + 1) / float(cols))
			var ya: float = lerpf(y0, y1, float(r) / float(rows))
			var yb: float = lerpf(y0, y1, float(r + 1) / float(rows))
			S.quad2(kit, xf, Vector3(x0, ya, za), Vector3(x0, ya, zb), Vector3(x0, yb, zb), Vector3(x0, yb, za), black)


## One sawtooth tooth between z0 and z1 across x from -w to w: a roof slope
## rising from y to y + rise, then a vertical skylight (lit at night) and a
## short gutter. Roof color on the slope, sides closed with triangles.
static func _tooth(kit: MeshKit, small: MeshKit, xf: Transform3D, w: float, z0: float, z1: float, y: float, rise: float, roof: Color, stripe: Color) -> void:
	var peak: float = z0 + (z1 - z0) * 0.72
	var n: Vector3 = (xf.basis * Vector3(0.0, (peak - z0), -rise)).normalized()
	kit.quad_flat(xf * Vector3(-w, y, z0), xf * Vector3(w, y, z0), xf * Vector3(w, y + rise, peak), xf * Vector3(-w, y + rise, peak), roof, n)
	# A colored stripe across the slope, so the back of the tooth is not plain.
	var f0: float = 0.3
	var f1: float = 0.5
	var zs0: float = z0 + (peak - z0) * f0
	var zs1: float = z0 + (peak - z0) * f1
	kit.quad_flat(xf * Vector3(-w, y + rise * f0 + 0.01, zs0), xf * Vector3(w, y + rise * f0 + 0.01, zs0), xf * Vector3(w, y + rise * f1 + 0.01, zs1), xf * Vector3(-w, y + rise * f1 + 0.01, zs1), stripe, n)
	# The skylight faces back along the run.
	var glass: Color = ModelStyle.glow(Palette.shade(Palette.color("warm_white"), 0.55))
	S.quad2(kit, xf, Vector3(-w, y, peak), Vector3(w, y, peak), Vector3(w, y + rise, peak), Vector3(-w, y + rise, peak), glass)
	for s: float in [-1.0, 1.0]:
		var tn: Vector3 = xf.basis.x * s
		kit.tri_flat(xf * Vector3(s * w, y, z0), xf * Vector3(s * w, y + rise, peak), xf * Vector3(s * w, y, peak), roof, tn)
	# Bars over the glass, three to a tooth.
	for k: int in 3:
		var x: float = lerpf(-w * 0.66, w * 0.66, float(k) / 2.0)
		S.box(small, xf, Vector3(x, y + rise * 0.5, peak + 0.012), Vector3(0.025, rise * 0.5, 0.012), _white())
	# A row of glow under the roof edge at night.
	S.box(small, xf, Vector3(0.0, y + rise + 0.01, peak - 0.02), Vector3(w, 0.02, 0.025), _white())


static func piece(kit: MeshKit, small: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var half_len: float = p["half_len"]
	var outer: float = p["outer"]
	var eave: float = p["eave"]
	var roof_w: float = p["roof_w"]
	var variant: int = p["var"]
	var hsh: int = int(p.get("hash", 0))
	var support: Color = ModelStyle.gloss(look["support"] as Color)
	var red: Color = ModelStyle.gloss(Palette.color("red"))
	var posts: int = maxi(2, int(half_len * 2.0 / 4.0) + 1)
	for k: int in posts:
		var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
		for s: float in [-1.0, 1.0]:
			var x: float = s * (outer - 0.3)
			S.box(kit, xf, Vector3(x, (eave + 0.06) * 0.5, z), Vector3(0.13, (eave - 0.06) * 0.5, 0.13), _white())
			S.box(kit, xf, Vector3(x, 0.5, z), Vector3(0.145, 0.22, 0.145), red)
			S.box(kit, xf, Vector3(x, 0.12, z), Vector3(0.22, 0.06, 0.22), support)
		var side: float = -1.0 if (k + variant) % 2 == 0 else 1.0
		S.box(small, xf, Vector3(side * (outer - 0.55), eave - 0.12, z), Vector3(0.14, 0.08, 0.1), _lamp("bulb"))
	# The roof slab, matte, over this piece only (the end overhang comes
	# with the run, so neighbors never draw the same place).
	var roof: Color = S.roof_color(look)
	var matte: Color = ModelStyle.matte(roof)
	var top: float = eave + SLAB_UP
	S.box(kit, xf, Vector3(0.0, eave + 0.2, 0.0), Vector3(roof_w, 0.2, half_len), matte)
	# Chequered fascia on both long sides, a red kerb under it.
	var cells: int = maxi(4, int(half_len * 2.0 / 0.45))
	for s: float in [-1.0, 1.0]:
		_checks(kit, xf, s * (roof_w + 0.012), -half_len, half_len, eave + 0.01, eave + 0.39, cells, 2)
		S.box(small, xf, Vector3(s * roof_w, eave - 0.05, 0.0), Vector3(0.06, 0.05, half_len), red)
	# A pit lane kerb in red and white along both edges of the roof.
	var kerbs: int = maxi(4, int(half_len * 2.0 / 0.7))
	for s: float in [-1.0, 1.0]:
		for k: int in kerbs:
			var za: float = lerpf(-half_len, half_len, float(k) / float(kerbs))
			var zb: float = lerpf(-half_len, half_len, float(k + 1) / float(kerbs))
			var xa: float = s * (roof_w - 0.42)
			var xb: float = s * (roof_w - 0.12)
			S.quad2(kit, xf, Vector3(xa, top + 0.03, za), Vector3(xa, top + 0.03, zb), Vector3(xb, top + 0.03, zb), Vector3(xb, top + 0.03, za), red if k % 2 == 0 else _white())
	# The sawtooth: teeth across the roof, each with a lit skylight.
	var teeth: int = maxi(2, int(round(half_len * 2.0 / 1.8)))
	var pitch: float = half_len * 2.0 / float(teeth)
	var tw: float = roof_w - 0.8
	for k: int in teeth:
		var z0: float = -half_len + float(k) * pitch
		_tooth(kit, small, xf, tw, z0, z0 + pitch, top, 0.8, matte, ModelStyle.matte(Palette.color(BAYS[(hsh + k) % BAYS.size()])))
	# A big pit number on a board on each long edge, a color for each bay.
	var bay: String = BAYS[hsh % BAYS.size()]
	var digit_n: int = 1 + (hsh / 7) % 9
	for s: float in [-1.0, 1.0]:
		var bx: float = s * (roof_w - 0.25)
		S.box(kit, xf, Vector3(bx, top + 0.55, 0.0), Vector3(0.05, 0.5, 0.95), ModelStyle.gloss(Palette.color(bay)))
		S.box(small, xf, Vector3(bx, top + 0.04, 0.0), Vector3(0.05, 0.05, 0.1), support)
		var fxf: Transform3D = Transform3D(xf.basis, xf * Vector3(bx + s * 0.052, 0.0, 0.0))
		S.digit(small, fxf, s, top + 0.55, 0.0, 0.8, digit_n, _white())
	# Pennants across the roof from mast to mast.
	var cols: PackedColorArray = PackedColorArray()
	for key: String in ["red", "yellow", "white", "mint", "orange", "sky"]:
		cols.append(ModelStyle.gloss(Palette.color(key)))
	var zp: float = half_len * 0.5 * (-1.0 if variant % 2 == 0 else 1.0)
	for s: float in [-1.0, 1.0]:
		S.box(small, xf, Vector3(s * (roof_w - 0.3), top + 0.9, zp), Vector3(0.03, 0.9, 0.03), support)
	kit.bunting(xf * Vector3(-(roof_w - 0.3), top + 1.75, zp), xf * Vector3(roof_w - 0.3, top + 1.75, zp), 0.45, 9, cols, 0.3, ModelStyle.matte(Palette.color("steel_dark")))
	# A static roof ventilator on every other piece: a drum with a cap.
	if variant % 2 == 1:
		var vx: float = -(roof_w - 1.3)
		kit.cylinder(xf * Vector3(vx, top, -half_len * 0.4), xf * Vector3(vx, top + 0.5, -half_len * 0.4), 0.3, 0.3, 8, ModelStyle.metal(Palette.color("steel")), false, false)
		kit.cylinder(xf * Vector3(vx, top + 0.5, -half_len * 0.4), xf * Vector3(vx, top + 0.62, -half_len * 0.4), 0.42, 0.04, 8, ModelStyle.metal(Palette.color("steel_dark")), true, false)


## A little race car, nose to -z: body, cockpit, two wings, four wheels.
static func _spare_car(kit: MeshKit, xf: Transform3D, at: Vector3, col: Color, trim: Color) -> void:
	S.box(kit, xf, at + Vector3(0.0, 0.3, 0.0), Vector3(0.35, 0.14, 1.0), col, 0.0)
	S.box(kit, xf, at + Vector3(0.0, 0.34, -0.85), Vector3(0.18, 0.08, 0.35), col, 0.0)
	S.box(kit, xf, at + Vector3(0.0, 0.52, 0.2), Vector3(0.18, 0.14, 0.32), _black(), 0.0)
	S.box(kit, xf, at + Vector3(0.0, 0.6, 0.95), Vector3(0.5, 0.025, 0.14), trim, 0.0)
	S.box(kit, xf, at + Vector3(0.0, 0.3, -1.2), Vector3(0.45, 0.025, 0.12), trim, 0.0)
	for z: float in [-0.7, 0.65]:
		for s: float in [-1.0, 1.0]:
			kit.cylinder(xf * (at + Vector3(s * 0.4, 0.2, z)), xf * (at + Vector3(s * 0.5, 0.2, z)), 0.2, 0.2, 8, _black(), true, false)


static func once(kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	var train_col: Color = look["train_color"] as Color
	var support: Color = ModelStyle.gloss(look["support"] as Color)
	var red: Color = ModelStyle.gloss(Palette.color("red"))
	var matte: Color = ModelStyle.matte(S.roof_color(look))
	# The exit end (-z): roof overhang, a finish banner on a gantry, a beacon.
	var lx: Transform3D = last["xf"]
	var lp: Dictionary = _p(last)
	var eave: float = lp["eave"]
	var hl: float = last["half_len"]
	var zo: float = -float(lp["over"])
	var rw: float = lp["roof_w"]
	var top: float = eave + SLAB_UP
	S.box(kit, lx, Vector3(0.0, eave + 0.2, (zo - hl) * 0.5), Vector3(rw, 0.2, 0.25), matte)
	for s: float in [-1.0, 1.0]:
		_checks(kit, lx, s * (rw + 0.012), zo, -hl, eave + 0.01, eave + 0.39, 2, 2)
		S.box(kit, lx, Vector3(s * (rw - 0.1), eave + 0.9, zo - 0.1), Vector3(0.08, 0.7, 0.08), support)
	S.box(kit, lx, Vector3(0.0, eave + 1.6, zo - 0.1), Vector3(rw, 0.1, 0.08), support)
	var cells: int = 12
	S.quad2(kit, lx, Vector3(-rw + 0.1, eave + 1.0, zo - 0.1), Vector3(rw - 0.1, eave + 1.0, zo - 0.1), Vector3(rw - 0.1, eave + 1.5, zo - 0.1), Vector3(-rw + 0.1, eave + 1.5, zo - 0.1), _white())
	for r: int in 2:
		for c: int in cells:
			if (r + c) % 2 == 0:
				continue
			var xa: float = lerpf(-rw + 0.1, rw - 0.1, float(c) / float(cells))
			var xb: float = lerpf(-rw + 0.1, rw - 0.1, float(c + 1) / float(cells))
			var ya: float = lerpf(eave + 1.0, eave + 1.5, float(r) / 2.0)
			var yb: float = lerpf(eave + 1.0, eave + 1.5, float(r + 1) / 2.0)
			S.quad2(kit, lx, Vector3(xa, ya, zo - 0.105), Vector3(xb, ya, zo - 0.105), Vector3(xb, yb, zo - 0.105), Vector3(xa, yb, zo - 0.105), _black())
	# The entry end (+z): roof overhang, a pit light, tires and a spare car.
	var ex: Transform3D = entry["xf"]
	var ep: Dictionary = _p(entry)
	var ze: float = float(ep["over"])
	var ehl: float = entry["half_len"]
	S.box(kit, ex, Vector3(0.0, eave + 0.2, (ze + ehl) * 0.5), Vector3(rw, 0.2, 0.25), matte)
	for s: float in [-1.0, 1.0]:
		_checks(kit, ex, s * (rw + 0.012), ehl, ze, eave + 0.01, eave + 0.39, 2, 2)
	var px: float = float(ep["outer"]) - 0.3
	S.box(kit, ex, Vector3(-px, 1.2, ze - 0.4), Vector3(0.05, 1.2, 0.05), support)
	S.box(kit, ex, Vector3(-px, 2.5, ze - 0.4), Vector3(0.2, 0.5, 0.14), _black())
	S.box(small, ex, Vector3(-px, 2.85, ze - 0.26), Vector3(0.09, 0.09, 0.03), _lamp("red"))
	S.box(small, ex, Vector3(-px, 2.5, ze - 0.26), Vector3(0.09, 0.09, 0.03), _lamp("yellow"))
	S.box(small, ex, Vector3(-px, 2.15, ze - 0.26), Vector3(0.09, 0.09, 0.03), _lamp("lime"))
	for i: int in 3:
		kit.cylinder(ex * Vector3(px - 0.35, 0.06 + 0.22 * float(i), ze - 0.6), ex * Vector3(px - 0.35, 0.06 + 0.22 * float(i) + 0.2, ze - 0.6), 0.34, 0.34, 8, _black() if i != 1 else ModelStyle.gloss(Palette.color("yellow")), true, false)
	# Two stacks of tires on the roof at the entry end, and a spare car.
	for k: int in 2:
		for i: int in 3:
			var tx: float = (-1.0 + 2.0 * float(k)) * (rw - 1.1)
			kit.cylinder(ex * Vector3(tx, top + 0.04 + 0.24 * float(i), ehl - 0.6), ex * Vector3(tx, top + 0.04 + 0.24 * float(i) + 0.22, ehl - 0.6), 0.4, 0.4, 8, _black() if i != 2 else ModelStyle.gloss(Palette.color("white")), true, false)
	_spare_car(kit, ex, Vector3(0.0, top, ehl - 1.4), ModelStyle.gloss(train_col), ModelStyle.gloss(Palette.color("yellow")))
	# The scoreboard, twice the size, at the front edge of the roof in the middle.
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	var mp: Dictionary = _p(mid)
	var mtop: float = float(mp["eave"]) + SLAB_UP
	var bx: float = float(mp["roof_w"]) - 1.4
	var half_z: float = clampf(run_over - 1.0, 2.0, 3.4)
	for sz: float in [-1.0, 1.0]:
		S.box(kit, mx, Vector3(bx, mtop + 0.8, sz * (half_z - 0.3)), Vector3(0.09, 0.8, 0.09), support)
	var cy: float = mtop + 2.35
	S.box(kit, mx, Vector3(bx, cy, 0.0), Vector3(0.12, 1.1, half_z), ModelStyle.gloss(Palette.color("navy")))
	for s: float in [-1.0, 1.0]:
		var x: float = bx + s * 0.135
		_checks(kit, mx, x, -half_z + 0.1, half_z - 0.1, cy + 0.68, cy + 1.0, 18, 2)
		for k: int in 6:
			var key: String = ["red", "yellow", "lime", "yellow", "lime", "red"][k]
			S.box(small, mx, Vector3(x, cy + 0.2, lerpf(-half_z + 0.6, half_z - 0.6, float(k) / 5.0)), Vector3(0.03, 0.3, 0.3), _lamp(key))
		S.box(small, mx, Vector3(x, cy - 0.5, 0.0), Vector3(0.03, 0.1, half_z - 0.4), ModelStyle.gloss(train_col))
		S.box(small, mx, Vector3(x, cy - 0.78, 0.0), Vector3(0.03, 0.05, half_z - 0.8), _lamp("bulb"))
	# Two roof ventilators near the exit end; the one on the left turns.
	var ik: MeshKit = MeshKit.new()
	var steel: Color = ModelStyle.metal(Palette.color("steel"))
	ik.cylinder(Vector3.ZERO, Vector3(0.0, 0.12, 0.0), 0.34, 0.34, 8, ModelStyle.metal(Palette.color("steel_dark")), true, false)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		ik.box(Transform3D(Basis(Vector3.UP, -a), Vector3(0.0, 0.34, 0.0) + dir * 0.2) * Transform3D(Basis(Vector3.BACK, 0.35), Vector3.ZERO), Vector3(0.2, 0.2, 0.025), steel, 0.0)
	ik.cylinder(Vector3(0.0, 0.1, 0.0), Vector3(0.0, 0.62, 0.0), 0.03, 0.03, 4, steel, false, false)
	var vz: float = -(hl - 1.0)
	var vleft: Vector3 = Vector3(-(rw - 1.4), top, vz)
	var vright: Vector3 = Vector3(-(rw - 1.4), top, vz + 2.2)
	kit.cylinder(lx * vleft, lx * (vleft + Vector3(0.0, 0.14, 0.0)), 0.4, 0.4, 8, ModelStyle.metal(Palette.color("steel_dark")), true, false)
	kit.cylinder(lx * vright, lx * (vright + Vector3(0.0, 0.5, 0.0)), 0.3, 0.3, 8, steel, false, false)
	kit.cylinder(lx * (vright + Vector3(0.0, 0.5, 0.0)), lx * (vright + Vector3(0.0, 0.62, 0.0)), 0.42, 0.04, 8, ModelStyle.metal(Palette.color("steel_dark")), true, false)
	S.box(kit, lx, Vector3(rw - 0.7, top + 0.12, vz), Vector3(0.3, 0.12, 0.3), red)
	idles.append({"kit": ik, "pivot": Transform3D(lx.basis, lx * (vleft + Vector3(0.0, 0.12, 0.0))), "kind": "turn"})


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var rw: float = p["roof_w"]
	var roof: Color = S.roof_color(look)
	S.box(kit, xf, Vector3(0.0, eave + 0.2, 0.0), Vector3(rw, 0.2, over), ModelStyle.matte(roof))
	for s: float in [-1.0, 1.0]:
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.1, eave * 0.5, float(p["half_len"]) - 0.3), _white())
		S.box(kit, xf, Vector3(s * (rw + 0.01), eave + 0.2, 0.0), Vector3(0.03, 0.2, over), _black())
	S.box(kit, xf, Vector3(0.0, eave + 0.7, 0.0), Vector3(rw - 0.8, 0.3, over), ModelStyle.glass(Palette.color("glass")))


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	var xf: Transform3D = mid["xf"]
	kit.box(Transform3D(xf.basis, c), Vector3(0.15, 1.1, 3.0), ModelStyle.gloss(Palette.color("navy")), 0.0)
	kit.box(Transform3D(xf.basis, c + xf.basis.y * 0.85), Vector3(0.17, 0.2, 3.0), _white(), 0.0)
