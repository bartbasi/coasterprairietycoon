# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The log cabin station: round log posts and tie beams, a roof of real
## shingles (rows of cells, a few in other browns, a stepped lower edge) with
## moss along the ridge, dormers with a lit window and a flower box, log ends
## sticking out at the gables, a stone chimney with smoke (the idle), a woodpile
## and a carved name board on the ridge. See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")


static func _log() -> Color:
	return ModelStyle.matte(Palette.color("timber"))


static func _log_dark() -> Color:
	return ModelStyle.matte(Palette.color("timber_dark"))


static func _lamp() -> Color:
	return ModelStyle.glow(Palette.color("bulb"))


static func piece(kit: MeshKit, small: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var half_len: float = p["half_len"]
	var outer: float = p["outer"]
	var eave: float = p["eave"]
	var roof_w: float = p["roof_w"]
	var variant: int = p["var"]
	var rock: Color = ModelStyle.matte(Palette.color("rock"))
	var posts: int = maxi(2, int(half_len * 2.0 / 4.0) + 1)
	for k: int in posts:
		var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
		for s: float in [-1.0, 1.0]:
			var x: float = s * (outer - 0.3)
			S.log_beam(kit, xf, Vector3(x, 0.3, z), Vector3(x, eave, z), 0.17, _log())
			S.box(kit, xf, Vector3(x, 0.2, z), Vector3(0.26, 0.14, 0.26), rock)
			S.log_beam(small, xf, Vector3(x, eave - 0.9, z), Vector3(x - s * 0.6, eave - 0.1, z), 0.07, _log_dark(), 5)
		S.log_beam(kit, xf, Vector3(-(outer - 0.3), eave - 0.08, z), Vector3(outer - 0.3, eave - 0.08, z), 0.12, _log_dark())
		var side: float = -1.0 if (k + variant) % 2 == 0 else 1.0
		var lx: float = side * (outer - 1.05)
		S.box(small, xf, Vector3(lx, eave - 0.2, z), Vector3(0.015, 0.1, 0.015), _log_dark())
		S.box(small, xf, Vector3(lx, eave - 0.45, z), Vector3(0.11, 0.14, 0.11), _lamp())
	# The shingled roof over this piece only; the overhang at the two ends
	# comes with the run (once()), so neighbors never draw the same place.
	var roof: Color = S.timber_roof(look)
	S.shingles(kit, xf, p, -half_len, half_len, roof, int(p.get("hash", 0)))
	S.roof_under(kit, xf, p, -half_len, half_len, ModelStyle.matte(Palette.color("timber_dark")))
	for s: float in [-1.0, 1.0]:
		S.log_beam(kit, xf, Vector3(s * roof_w, eave - 0.04, -half_len), Vector3(s * roof_w, eave - 0.04, half_len), 0.1, _log_dark())
		S.box(kit, xf, Vector3(s * (roof_w - 0.15), eave - 0.3, 0.0), Vector3(0.04, 0.22, half_len), _log_dark())
	S.log_beam(kit, xf, Vector3(0.0, float(p["ridge"]) + 0.04, -half_len), Vector3(0.0, float(p["ridge"]) + 0.04, half_len), 0.14, _log())
	# Moss in patches along the ridge, a different place on every piece.
	var moss: Color = ModelStyle.matte(Palette.shade(Palette.color("leaf"), 0.8))
	for m: int in 3:
		var r1: float = float(absi(hash(Vector2i(int(p.get("hash", 0)) % 1000, m))) % 100) / 100.0
		var zc: float = lerpf(-half_len + 0.6, half_len - 0.6, r1)
		var len: float = 0.35 + float((m + variant) % 3) * 0.2
		for s: float in [-1.0, 1.0]:
			var n: Vector3 = (xf.basis * Vector3(s * (float(p["ridge"]) - eave), roof_w, 0.0)).normalized()
			var w1: float = roof_w * (0.1 + 0.05 * float(m))
			kit_quad(kit, xf, Vector3(s * 0.1, S.slope_y(p, 0.1) + 0.02, zc - len), Vector3(s * 0.1, S.slope_y(p, 0.1) + 0.02, zc + len), Vector3(s * w1, S.slope_y(p, w1) + 0.02, zc + len * 0.6), Vector3(s * w1, S.slope_y(p, w1) + 0.02, zc - len * 0.6), moss, n)


static func kit_quad(kit: MeshKit, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n: Vector3) -> void:
	kit.quad_flat(xf * a, xf * b, xf * c, xf * d, col, n)


## A gable end wall in logs at the end of the roof (e is +1 for a +z end):
## a triangle of planks, two rows of logs, and log ends sticking out.
static func _gable_end(kit: MeshKit, xf: Transform3D, p: Dictionary, e: float) -> void:
	var eave: float = p["eave"]
	var ridge: float = p["ridge"]
	var w: float = p["roof_w"]
	var z: float = e * float(p["over"])
	var plank: Color = ModelStyle.matte(Palette.color("timber_dark"))
	var tp: Vector3 = xf * Vector3(0.0, ridge, z)
	var tl: Vector3 = xf * Vector3(-w, eave, z)
	var tr: Vector3 = xf * Vector3(w, eave, z)
	kit.tri_flat(tp, tl, tr, plank, xf.basis.z * e)
	kit.tri_flat(tp, tl, tr, plank, -xf.basis.z * e)
	for row: int in 2:
		var y: float = eave + 0.35 + 0.5 * float(row)
		var hw: float = w * (ridge - y) / (ridge - eave)
		S.log_beam(kit, xf, Vector3(-hw, y, z), Vector3(hw, y, z), 0.09, _log())
	S.log_beam(kit, xf, Vector3(-w, eave, z), Vector3(w, eave, z), 0.13, _log())
	# Log ends that stick out past the wall, with round faces.
	for x: float in [-w + 0.3, -w * 0.5, w * 0.5, w - 0.3]:
		kit.cylinder(xf * Vector3(x, eave + 0.18, z), xf * Vector3(x, eave + 0.18, z + e * 0.38), 0.11, 0.11, 6, _log(), true, false)
	kit.cylinder(xf * Vector3(0.0, ridge - 0.14, z), xf * Vector3(0.0, ridge - 0.14, z + e * 0.5), 0.1, 0.1, 6, _log(), true, false)
	for x: float in [-w * 0.3, w * 0.3]:
		kit.cylinder(xf * Vector3(x, eave + 0.95, z), xf * Vector3(x, eave + 0.95, z + e * 0.3), 0.08, 0.08, 6, _log_dark(), true, false)


## A dormer on the slope at side s (+1 or -1), z along the run: walls in log,
## a lit window with a frame, a flower box with three blooms, and a small
## gable roof that ends over the outer wall.
static func _dormer(kit: MeshKit, small: MeshKit, xf: Transform3D, p: Dictionary, s: float, z: float, roof_col: Color) -> void:
	var dx: float = float(p["roof_w"]) * 0.5
	var x_in: float = s * (dx - 0.8)
	var x_out: float = s * (dx + 0.8)
	var y_low: float = S.slope_y(p, dx + 0.8) - 0.12
	var y_top: float = S.slope_y(p, dx) + 1.05
	var wall: Color = ModelStyle.matte(Palette.color("timber_dark"))
	S.box(kit, xf, Vector3(s * dx, (y_low + y_top) * 0.5, z), Vector3(0.8, (y_top - y_low) * 0.5, 0.62), wall)
	var wy: float = y_top - 0.5
	S.box(small, xf, Vector3(x_out + s * 0.005, wy, z), Vector3(0.04, 0.38, 0.44), _log())
	S.box(small, xf, Vector3(x_out + s * 0.03, wy, z), Vector3(0.03, 0.3, 0.36), ModelStyle.glass(Palette.color("bulb")))
	S.box(small, xf, Vector3(x_out + s * 0.05, wy, z), Vector3(0.02, 0.3, 0.03), _log())
	# The flower box under the window.
	S.box(small, xf, Vector3(x_out + s * 0.14, wy - 0.5, z), Vector3(0.12, 0.09, 0.46), _log())
	var blooms: Array[String] = ["red", "yellow", "pink"]
	for k: int in 3:
		S.box(small, xf, Vector3(x_out + s * 0.14, wy - 0.36, z + (float(k) - 1.0) * 0.28), Vector3(0.07, 0.07, 0.07), ModelStyle.gloss(Palette.color(blooms[k])))
	# The small gable roof, its ridge running out over the wall.
	var ridge_y: float = y_top + 0.62
	var r_in: Vector3 = xf * Vector3(x_in, ridge_y, z)
	var r_out: Vector3 = xf * Vector3(x_out + s * 0.22, ridge_y - 0.1, z)
	for sz: float in [-1.0, 1.0]:
		var e_in: Vector3 = xf * Vector3(x_in, y_top + 0.04, z + sz * 0.78)
		var e_out: Vector3 = xf * Vector3(x_out + s * 0.22, y_top - 0.06, z + sz * 0.78)
		var nrm: Vector3 = (xf.basis * Vector3(0.0, 0.78, sz * 0.6)).normalized()
		kit.quad_flat(r_in, r_out, e_out, e_in, roof_col, nrm)
	var gp: Vector3 = xf * Vector3(x_out + s * 0.22, ridge_y - 0.1, z)
	var ga: Vector3 = xf * Vector3(x_out + s * 0.22, y_top - 0.06, z - 0.78)
	var gb: Vector3 = xf * Vector3(x_out + s * 0.22, y_top - 0.06, z + 0.78)
	kit.tri_flat(gp, ga, gb, wall, xf.basis.x * s)
	kit.tri_flat(gp, ga, gb, wall, -xf.basis.x * s)


## A small pine for the name board, facing along the frame's x (both faces).
static func _pine(kit: MeshKit, xf: Transform3D, y: float, z: float, h: float, col: Color) -> void:
	for tier: int in 3:
		var t0: float = float(tier) / 3.0
		var wd: float = h * 0.34 * (1.0 - t0 * 0.55)
		var yb: float = y + h * t0 * 0.7
		var tip: float = yb + h * 0.5
		for s: float in [-1.0, 1.0]:
			kit.tri_flat(xf * Vector3(s * 0.175, tip, z), xf * Vector3(s * 0.175, yb, z - wd), xf * Vector3(s * 0.175, yb, z + wd), col, xf.basis.x * s)


## What a run has once. entry/last/mid are station_house frames.
static func once(kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	var rock: Color = ModelStyle.matte(Palette.color("rock"))
	var gold: Color = ModelStyle.metal(Palette.color("gold"))
	var train_col: Color = look["train_color"] as Color
	var roof: Color = S.timber_roof(look)
	var under: Color = ModelStyle.matte(Palette.color("timber_dark"))
	# The exit end (-z): roof overhang, gable, round window, chimney with smoke.
	var lx: Transform3D = last["xf"]
	var lp: Dictionary = _p(last)
	var hl: float = last["half_len"]
	S.shingles(kit, lx, lp, -float(lp["over"]), -hl, roof, 7)
	S.roof_under(kit, lx, lp, -float(lp["over"]), -hl, under)
	_end_logs(kit, lx, lp, -1.0)
	_gable_end(kit, lx, lp, -1.0)
	var zo: float = -float(lp["over"])
	var eave: float = lp["eave"]
	kit.cylinder(lx * Vector3(0.0, eave + 0.62, zo - 0.03), lx * Vector3(0.0, eave + 0.62, zo - 0.1), 0.34, 0.34, 10, _log_dark(), true, false)
	kit.cylinder(lx * Vector3(0.0, eave + 0.62, zo - 0.08), lx * Vector3(0.0, eave + 0.62, zo - 0.13), 0.26, 0.26, 10, ModelStyle.glass(Palette.color("bulb")), true, false)
	var cx: float = float(lp["roof_w"]) * 0.55
	var cz: float = -(hl - 0.9)
	var cy: float = S.slope_y(lp, cx)
	S.box(kit, lx, Vector3(cx, cy + 0.55, cz), Vector3(0.4, 0.85, 0.4), rock)
	S.box(kit, lx, Vector3(cx, cy + 1.45, cz), Vector3(0.5, 0.08, 0.5), ModelStyle.matte(Palette.color("concrete")))
	S.box(small, lx, Vector3(cx, cy + 1.6, cz), Vector3(0.14, 0.1, 0.14), ModelStyle.matte(Palette.color("rust_dark")))
	# A lantern hangs under the exit beam.
	S.box(small, lx, Vector3(0.0, eave - 0.45, zo + 0.3), Vector3(0.12, 0.17, 0.12), _lamp())
	S.log_beam(small, lx, Vector3(0.0, eave - 0.1, zo + 0.3), Vector3(0.0, eave - 0.28, zo + 0.3), 0.012, _log_dark(), 4)
	# The entry end (+z): roof overhang, gable, a name board and a woodpile.
	var ex: Transform3D = entry["xf"]
	var ep: Dictionary = _p(entry)
	var ehl: float = entry["half_len"]
	S.shingles(kit, ex, ep, ehl, float(ep["over"]), roof, 11)
	S.roof_under(kit, ex, ep, ehl, float(ep["over"]), under)
	_end_logs(kit, ex, ep, 1.0)
	_gable_end(kit, ex, ep, 1.0)
	var ze: float = float(ep["over"])
	var board: Color = ModelStyle.gloss(train_col)
	S.box(kit, ex, Vector3(0.0, eave - 0.75, ze + 0.1), Vector3(1.1, 0.3, 0.05), _log_dark())
	S.box(kit, ex, Vector3(0.0, eave - 0.75, ze + 0.15), Vector3(0.95, 0.2, 0.02), board)
	for sx: float in [-0.8, 0.8]:
		S.box(small, ex, Vector3(sx, eave - 0.3, ze + 0.1), Vector3(0.015, 0.2, 0.015), _log_dark())
	if float(ep["bottom"]) > -1.3:
		var wx: float = float(ep["roof_w"]) + 0.6
		var wy: float = float(ep["bottom"]) + 0.2
		for row: int in 2:
			for k: int in 3 - row:
				var x: float = wx + (float(k) - float(2 - row) * 0.5) * 0.4
				S.log_beam(small, ex, Vector3(x, wy + 0.34 * float(row), ze - 1.4), Vector3(x, wy + 0.34 * float(row), ze - 0.2), 0.17, _log(), 6)
	# Dormers along the run, on alternating slopes.
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	var mp: Dictionary = _p(mid)
	var reach: float = maxf(0.0, run_over - 2.2)
	var roof_col: Color = ModelStyle.matte(Palette.shade(roof, 0.82))
	var spots: Array[Vector2] = [Vector2(0.0, 1.0)]
	if run_over > 9.0:
		spots = [Vector2(-0.62 * reach, 1.0), Vector2(0.0, -1.0), Vector2(0.62 * reach, 1.0)]
	elif run_over > 5.0:
		spots = [Vector2(-0.5 * reach, 1.0), Vector2(0.5 * reach, -1.0)]
	for sp: Vector2 in spots:
		_dormer(kit, small, mx, mp, sp.y, sp.x, roof_col)
	# The carved name board on two logs on the ridge, with the ride's star
	# between two pines.
	var ridge: float = mp["ridge"]
	var by: float = ridge + 1.95
	for sz: float in [-1.0, 1.0]:
		S.log_beam(kit, mx, Vector3(0.0, ridge, sz * 1.7), Vector3(0.0, by, sz * 1.7), 0.1, _log_dark())
	S.box(kit, mx, Vector3(0.0, by, 0.0), Vector3(0.12, 0.95, 2.35), _log_dark())
	S.box(kit, mx, Vector3(0.0, by + 0.0, 0.0), Vector3(0.14, 0.8, 2.2), _log())
	S.box(kit, mx, Vector3(0.0, by, 0.0), Vector3(0.16, 0.66, 2.05), board)
	S.box(small, mx, Vector3(0.0, by + 0.72, 0.0), Vector3(0.17, 0.05, 2.1), gold)
	S.box(small, mx, Vector3(0.0, by - 0.72, 0.0), Vector3(0.17, 0.05, 2.1), gold)
	var ink: Color = ModelStyle.gloss(Palette.color("navy" if train_col.get_luminance() > 0.6 else "white"))
	S.star_x(kit, mx, Vector3(0.16, by, 0.0), 0.5, ink)
	S.star_x(kit, mx, Vector3(-0.16, by, 0.0), 0.5, ink)
	for sz: float in [-1.0, 1.0]:
		_pine(kit, mx, by - 0.5, sz * 1.5, 0.95, ink)
	# Smoke over the chimney, the one thing that moves.
	var ik: MeshKit = MeshKit.new()
	var puff: Color = ModelStyle.matte(Color(0.92, 0.92, 0.94))
	ik.sphere(Vector3(0.0, 0.32, 0.0), 0.22, puff, 6, 4, true)
	ik.sphere(Vector3(0.1, 0.82, 0.04), 0.3, puff, 6, 4, true)
	ik.sphere(Vector3(-0.06, 1.42, -0.04), 0.38, puff, 6, 4, true)
	idles.append({"kit": ik, "pivot": Transform3D(lx.basis, lx * Vector3(cx, cy + 1.7, cz)), "kind": "smoke"})


## Log stubs along the end overhang: nothing here, the end logs belong to the
## gable. Kept as a hook for the eave log across the overhang.
static func _end_logs(kit: MeshKit, xf: Transform3D, p: Dictionary, e: float) -> void:
	var eave: float = p["eave"]
	var roof_w: float = p["roof_w"]
	var hl: float = p["half_len"]
	var over: float = p["over"]
	for s: float in [-1.0, 1.0]:
		S.log_beam(kit, xf, Vector3(s * roof_w, eave - 0.04, e * hl), Vector3(s * roof_w, eave - 0.04, e * over), 0.1, _log_dark())
	S.log_beam(kit, xf, Vector3(0.0, float(p["ridge"]) + 0.04, e * hl), Vector3(0.0, float(p["ridge"]) + 0.04, e * over), 0.14, _log())


## The frame dictionary of a station_house frame with the style's keys.
static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var roof: Color = S.timber_roof(look)
	var cols: Array[Color] = [ModelStyle.matte(roof), ModelStyle.matte(Palette.shade(roof, 0.8)), ModelStyle.matte(roof)]
	S.gable_roof(kit, xf, p, -over, over, cols, ModelStyle.matte(Palette.color("timber_dark")))
	for s: float in [-1.0, 1.0]:
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.1, eave * 0.5, float(p["half_len"]) - 0.3), ModelStyle.gloss(Palette.color("timber")))
	var plank: Color = ModelStyle.gloss(Palette.color("timber_dark"))
	for e: float in [-1.0, 1.0]:
		var z: float = e * over
		kit.tri_flat(xf * Vector3(0.0, float(p["ridge"]), z), xf * Vector3(-float(p["roof_w"]), eave, z), xf * Vector3(float(p["roof_w"]), eave, z), plank, xf.basis.z * e)
		kit.tri_flat(xf * Vector3(0.0, float(p["ridge"]), z), xf * Vector3(-float(p["roof_w"]), eave, z), xf * Vector3(float(p["roof_w"]), eave, z), plank, -xf.basis.z * e)


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	kit.box(Transform3D((mid["xf"] as Transform3D).basis, c), Vector3(0.15, 0.9, 2.3), ModelStyle.gloss(look["train_color"] as Color), 0.0)
