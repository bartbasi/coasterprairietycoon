# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The boat house station: white piles with rope wraps, a roof with awning
## stripes across the run, planked gable ends with a porthole, lifebuoys, a
## cupola with a lamp and a flag (the idle) in the middle, and a name board on
## two posts at the entry. See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")


static func _pile() -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("timber"), 0.9))


static func _white() -> Color:
	return ModelStyle.matte(Palette.color("white"))


static func _lamp() -> Color:
	return ModelStyle.glow(Palette.color("bulb"))


static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


## The roof stripe color: the rail color, or the train color when the rail is a
## warm timber or orange (so it does not read as the striped hall).
static func _blue(look: Dictionary) -> Color:
	var rail: Color = look["rail"] as Color
	var train: Color = look["train_color"] as Color
	if rail.h > 0.02 and rail.h < 0.14 and rail.s > 0.3 and not (train.h > 0.02 and train.h < 0.14):
		return train
	return S.roof_color(look)


## Awning stripes across both slopes between z0 and z1, in cells of 0.6.
static func _roof(kit: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, a: Color, b: Color, under: Color, phase: int, cell: float = 0.6) -> void:
	var eave: float = p["eave"]
	var ridge: float = p["ridge"]
	var w: float = p["roof_w"]
	var cells: int = maxi(1, int(round((z1 - z0) / cell)))
	for k: int in cells:
		var za: float = lerpf(z0, z1, float(k) / float(cells))
		var zb: float = lerpf(z0, z1, float(k + 1) / float(cells))
		var col: Color = a if (k + phase) % 2 == 0 else b
		for s: float in [-1.0, 1.0]:
			S.quad2(kit, xf, Vector3(0.0, ridge, za), Vector3(0.0, ridge, zb), Vector3(s * w, eave, zb), Vector3(s * w, eave, za), col)
	S.roof_under(kit, xf, p, z0, z1, under)


static func piece(kit: MeshKit, small: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var half_len: float = p["half_len"]
	var outer: float = p["outer"]
	var eave: float = p["eave"]
	var roof_w: float = p["roof_w"]
	var variant: int = p["var"]
	var bottom: float = p["bottom"]
	var posts: int = maxi(2, int(half_len * 2.0 / 4.0) + 1)
	for k: int in posts:
		var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
		for s: float in [-1.0, 1.0]:
			var x: float = s * (outer - 0.3)
			S.log_beam(kit, xf, Vector3(x, minf(bottom, 0.0), z), Vector3(x, eave, z), 0.16, _pile(), 7)
			S.box(small, xf, Vector3(x, 0.45, z), Vector3(0.19, 0.06, 0.19), _white())
			S.box(small, xf, Vector3(x, 0.65, z), Vector3(0.19, 0.06, 0.19), _white())
			S.log_beam(small, xf, Vector3(x, eave - 0.9, z), Vector3(x - s * 0.6, eave - 0.1, z), 0.06, _pile(), 5)
		S.box(kit, xf, Vector3(0.0, eave - 0.08, z), Vector3(outer - 0.3, 0.1, 0.1), _pile())
		# A lifebuoy on every other post, a lantern on the others.
		var x1: float = (outer - 0.55) * (-1.0 if (k + variant) % 2 == 0 else 1.0)
		if (k + variant) % 2 == 0:
			var o: Vector3 = Vector3(x1 + (0.1 if x1 < 0.0 else -0.1), eave - 0.55, z)
			S.box(small, xf, o, Vector3(0.05, 0.3, 0.3), ModelStyle.gloss(Palette.color("red")))
			S.box(small, xf, o, Vector3(0.06, 0.12, 0.5), _white())
		else:
			S.box(small, xf, Vector3(x1, eave - 0.2, z), Vector3(0.012, 0.1, 0.012), _pile())
			S.box(small, xf, Vector3(x1, eave - 0.45, z), Vector3(0.11, 0.14, 0.11), _lamp())
	var a: Color = ModelStyle.matte(_blue(look))
	var b: Color = ModelStyle.matte(Palette.color("warm_white"))
	_roof(kit, xf, p, -half_len, half_len, a, b, ModelStyle.matte(Palette.color("timber_dark")), int(p.get("hash", 0)) % 2)
	for s: float in [-1.0, 1.0]:
		S.log_beam(kit, xf, Vector3(s * roof_w, eave - 0.04, -half_len), Vector3(s * roof_w, eave - 0.04, half_len), 0.09, _white())
		S.box(small, xf, Vector3(s * (roof_w - 0.12), eave - 0.28, 0.0), Vector3(0.03, 0.2, half_len), ModelStyle.matte(Palette.color("timber_dark")))
	S.log_beam(kit, xf, Vector3(0.0, float(p["ridge"]) + 0.03, -half_len), Vector3(0.0, float(p["ridge"]) + 0.03, half_len), 0.12, _white())


static func _gable(kit: MeshKit, xf: Transform3D, p: Dictionary, e: float, look: Dictionary) -> void:
	var eave: float = p["eave"]
	var ridge: float = p["ridge"]
	var w: float = p["roof_w"]
	var z: float = e * float(p["over"])
	var plank: Color = ModelStyle.matte(Palette.shade(Palette.color("timber"), 1.1))
	var tp: Vector3 = xf * Vector3(0.0, ridge, z)
	var tl: Vector3 = xf * Vector3(-w, eave, z)
	var tr: Vector3 = xf * Vector3(w, eave, z)
	kit.tri_flat(tp, tl, tr, plank, xf.basis.z * e)
	kit.tri_flat(tp, tl, tr, plank, -xf.basis.z * e)
	for row: int in 3:
		var y: float = eave + 0.3 + 0.32 * float(row)
		var hw: float = w * (ridge - y) / (ridge - eave)
		S.box(kit, xf, Vector3(0.0, y, z + e * 0.02), Vector3(hw, 0.015, 0.02), ModelStyle.matte(Palette.color("timber_dark")))
	S.box(kit, xf, Vector3(0.0, eave + 0.04, z), Vector3(w, 0.08, 0.07), _white())
	# A round porthole in a white ring.
	var c: Vector3 = xf * Vector3(0.0, eave + 0.62, z + e * 0.04)
	kit.cylinder(c, c + xf.basis.z * e * 0.05, 0.36, 0.36, 10, _white(), true, false)
	kit.cylinder(c + xf.basis.z * e * 0.04, c + xf.basis.z * e * 0.09, 0.26, 0.26, 10, ModelStyle.glass(Palette.color("bulb")), true, false)


static func once(kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	var a: Color = ModelStyle.matte(_blue(look))
	var b: Color = ModelStyle.matte(Palette.color("warm_white"))
	var under: Color = ModelStyle.matte(Palette.color("timber_dark"))
	var train_col: Color = look["train_color"] as Color
	var lx: Transform3D = last["xf"]
	var lp: Dictionary = _p(last)
	var hl: float = last["half_len"]
	_roof(kit, lx, lp, -float(lp["over"]), -hl, a, b, under, 0)
	_gable(kit, lx, lp, -1.0, look)
	var ex: Transform3D = entry["xf"]
	var ep: Dictionary = _p(entry)
	var ehl: float = entry["half_len"]
	_roof(kit, ex, ep, ehl, float(ep["over"]), a, b, under, 0)
	_gable(kit, ex, ep, 1.0, look)
	var eave: float = ep["eave"]
	var ze: float = ep["over"]
	# The name board on two posts at the entry.
	var board: Color = ModelStyle.gloss(train_col)
	S.box(kit, ex, Vector3(0.0, eave - 0.8, ze + 0.1), Vector3(1.1, 0.32, 0.05), _white())
	S.box(kit, ex, Vector3(0.0, eave - 0.8, ze + 0.15), Vector3(0.98, 0.22, 0.02), board)
	for sx: float in [-0.9, 0.9]:
		S.box(small, ex, Vector3(sx, eave - 0.3, ze + 0.1), Vector3(0.015, 0.2, 0.015), _pile())
	# The cupola in the middle with a lamp, a name sign on the ridge and a flag.
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	var mp: Dictionary = _p(mid)
	var ridge: float = mp["ridge"]
	S.box(kit, mx, Vector3(0.0, ridge + 0.5, 0.0), Vector3(0.6, 0.45, 0.6), _white())
	S.box(kit, mx, Vector3(0.0, ridge + 0.6, 0.0), Vector3(0.62, 0.2, 0.62), _lamp())
	for s: float in [-1.0, 1.0]:
		S.box(small, mx, Vector3(s * 0.64, ridge + 0.6, 0.0), Vector3(0.01, 0.26, 0.4), ModelStyle.matte(Palette.color("steel_dark")))
		S.box(small, mx, Vector3(0.0, ridge + 0.6, s * 0.64), Vector3(0.4, 0.26, 0.01), ModelStyle.matte(Palette.color("steel_dark")))
	kit.cylinder(mx * Vector3(0.0, ridge + 0.95, 0.0), mx * Vector3(0.0, ridge + 1.2, 0.0), 0.82, 0.0, 4, a, false, false)
	# The sign board across the ridge, both sides, over the cupola.
	var by: float = ridge + 2.3
	for sz: float in [-1.0, 1.0]:
		S.log_beam(kit, mx, Vector3(0.0, ridge, sz * 1.5), Vector3(0.0, by - 0.6, sz * 1.5), 0.08, _pile())
	S.box(kit, mx, Vector3(0.0, by, 0.0), Vector3(0.1, 0.55, 1.9), _white())
	S.box(kit, mx, Vector3(0.0, by, 0.0), Vector3(0.12, 0.42, 1.75), board)
	var ink: Color = ModelStyle.gloss(Palette.color("white"))
	for sx: float in [-1.0, 1.0]:
		S.star_x(kit, mx, Vector3(sx * 0.12, by, 0.0), 0.34, ink)
		# Two small waves each side of the star.
		for sz: float in [-1.0, 1.0]:
			S.box(small, mx, Vector3(sx * 0.125, by - 0.2, sz * 1.05), Vector3(0.01, 0.03, 0.4), ink)
			S.box(small, mx, Vector3(sx * 0.125, by + 0.05, sz * 1.05), Vector3(0.01, 0.03, 0.25), ink)
	# The flag, the one thing that moves: a pennant on a short mast.
	var ik: MeshKit = MeshKit.new()
	ik.cylinder(Vector3.ZERO, Vector3(0.0, 0.9, 0.0), 0.03, 0.03, 4, ModelStyle.matte(Palette.color("steel")), false, false)
	var fl: Color = ModelStyle.gloss(train_col)
	ik.tri_flat(Vector3(0.0, 0.9, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.7, -0.8), fl, Vector3.RIGHT)
	ik.tri_flat(Vector3(0.0, 0.9, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.7, -0.8), fl, Vector3.LEFT)
	idles.append({"kit": ik, "pivot": Transform3D(mx.basis, mx * Vector3(0.0, ridge + 1.2, 0.0)), "kind": "swing"})


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var a: Color = ModelStyle.matte(_blue(look))
	_roof(kit, xf, p, -over, over, a, ModelStyle.matte(Palette.color("warm_white")), ModelStyle.matte(Palette.color("timber_dark")), 0, 3.0)
	for s: float in [-1.0, 1.0]:
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.1, eave * 0.5, float(p["half_len"]) - 0.3), _pile())


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	kit.box(Transform3D((mid["xf"] as Transform3D).basis, c), Vector3(0.15, 0.9, 2.0), ModelStyle.gloss(look["train_color"] as Color), 0.0)
