# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The little country railway station: white painted posts with scroll
## brackets, a slate canopy roof with a scalloped valance in the train color,
## lamps, gable ends with a round vent, and a clock tower with a pyramid roof
## and a clock on both faces over the middle. The clock hands turn (the
## idle). See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")


static func _white() -> Color:
	return ModelStyle.matte(Palette.color("white"))


static func _slate(h: int = 0) -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("steel_dark"), 0.92 + 0.06 * float(h % 3)))


static func _lamp() -> Color:
	return ModelStyle.glow(Palette.color("bulb"))


static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


## Slate roof in cross rows of 0.5 m, a few rows lighter, with a scalloped
## valance of small triangles under both eaves in the train color.
static func _roof(kit: MeshKit, small: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, look: Dictionary, tag: int) -> void:
	var eave: float = p["eave"]
	var ridge: float = p["ridge"]
	var w: float = p["roof_w"]
	var hsh: int = int(p.get("hash", 0)) + tag
	S.shingles(kit, xf, p, z0, z1, Palette.shade(Palette.color("rust"), 1.05), hsh, true, 14)
	S.roof_under(kit, xf, p, z0, z1, ModelStyle.matte(Palette.color("timber_dark")))
	S.box(kit, xf, Vector3(0.0, ridge + 0.04, (z0 + z1) * 0.5), Vector3(0.09, 0.07, (z1 - z0) * 0.5), _white())
	var tcol: Color = ModelStyle.gloss(look["train_color"] as Color)
	var scal: int = clampi(int(round((z1 - z0) / 0.45)), 2, 20)
	for s: float in [-1.0, 1.0]:
		S.box(kit, xf, Vector3(s * w, eave - 0.02, (z0 + z1) * 0.5), Vector3(0.05, 0.05, (z1 - z0) * 0.5), _white())
		for k: int in scal:
			var za: float = lerpf(z0, z1, float(k) / float(scal))
			var zb: float = lerpf(z0, z1, float(k + 1) / float(scal))
			var zm: float = (za + zb) * 0.5
			small.tri_flat(xf * Vector3(s * w, eave - 0.05, za), xf * Vector3(s * w, eave - 0.05, zb), xf * Vector3(s * w, eave - 0.4, zm), tcol, xf.basis.x * s)
			small.tri_flat(xf * Vector3(s * w, eave - 0.05, za), xf * Vector3(s * w, eave - 0.05, zb), xf * Vector3(s * w, eave - 0.4, zm), tcol, -xf.basis.x * s)


static func piece(kit: MeshKit, small: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var half_len: float = p["half_len"]
	var outer: float = p["outer"]
	var eave: float = p["eave"]
	var variant: int = p["var"]
	var posts: int = maxi(2, int(half_len * 2.0 / 4.0) + 1)
	for k: int in posts:
		var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
		for s: float in [-1.0, 1.0]:
			var x: float = s * (outer - 0.3)
			S.log_beam(kit, xf, Vector3(x, 0.1, z), Vector3(x, eave, z), 0.1, _white(), 8)
			S.box(small, xf, Vector3(x, 0.2, z), Vector3(0.17, 0.2, 0.17), _white())
			S.box(small, xf, Vector3(x, eave - 0.9, z), Vector3(0.13, 0.05, 0.13), _white())
			# Scroll brackets, two stepped boxes each side along the run.
			for dz: float in [-1.0, 1.0]:
				S.box(small, xf, Vector3(x, eave - 0.2, z + dz * 0.25), Vector3(0.04, 0.2, 0.12), _white())
				S.box(small, xf, Vector3(x, eave - 0.1, z + dz * 0.5), Vector3(0.04, 0.1, 0.12), _white())
		var side: float = -1.0 if (k + variant) % 2 == 0 else 1.0
		var lx: float = side * (outer - 0.7)
		S.box(small, xf, Vector3(lx, eave - 0.18, z), Vector3(0.012, 0.12, 0.012), _white())
		S.box(small, xf, Vector3(lx, eave - 0.45, z), Vector3(0.12, 0.16, 0.12), _lamp())
		S.box(small, xf, Vector3(lx, eave - 0.3, z), Vector3(0.15, 0.03, 0.15), ModelStyle.matte(Palette.color("steel_dark")))
	_roof(kit, small, xf, p, -half_len, half_len, look, 0)


static func _gable(kit: MeshKit, xf: Transform3D, p: Dictionary, e: float, look: Dictionary) -> void:
	var eave: float = p["eave"]
	var ridge: float = p["ridge"]
	var w: float = p["roof_w"]
	var z: float = e * float(p["over"])
	var wall: Color = ModelStyle.matte(Palette.color("warm_white"))
	var tp: Vector3 = xf * Vector3(0.0, ridge, z)
	var tl: Vector3 = xf * Vector3(-w, eave, z)
	var tr: Vector3 = xf * Vector3(w, eave, z)
	kit.tri_flat(tp, tl, tr, wall, xf.basis.z * e)
	kit.tri_flat(tp, tl, tr, wall, -xf.basis.z * e)
	S.box(kit, xf, Vector3(0.0, eave + 0.03, z), Vector3(w, 0.05, 0.06), _white())
	for s: float in [-1.0, 1.0]:
		S.log_beam(kit, xf, Vector3(0.0, ridge, z), Vector3(s * w, eave, z), 0.06, _white(), 4)
	# A round vent in the gable.
	var c: Vector3 = xf * Vector3(0.0, eave + 0.55, z + e * 0.03)
	kit.cylinder(c, c + xf.basis.z * e * 0.04, 0.28, 0.28, 10, _white(), true, false)
	kit.cylinder(c + xf.basis.z * e * 0.03, c + xf.basis.z * e * 0.07, 0.19, 0.19, 10, ModelStyle.glass(Palette.color("bulb")), true, false)


static func once(kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	var train_col: Color = look["train_color"] as Color
	var lx: Transform3D = last["xf"]
	var lp: Dictionary = _p(last)
	_roof(kit, small, lx, lp, -float(lp["over"]), -float(last["half_len"]), look, 1)
	_gable(kit, lx, lp, -1.0, look)
	var ex: Transform3D = entry["xf"]
	var ep: Dictionary = _p(entry)
	_roof(kit, small, ex, ep, float(entry["half_len"]), float(ep["over"]), look, 2)
	_gable(kit, ex, ep, 1.0, look)
	var eave: float = ep["eave"]
	var ze: float = ep["over"]
	# The name board hangs at the entry.
	S.box(kit, ex, Vector3(0.0, eave - 0.75, ze + 0.1), Vector3(1.1, 0.3, 0.05), _white())
	S.box(kit, ex, Vector3(0.0, eave - 0.75, ze + 0.15), Vector3(0.96, 0.2, 0.02), ModelStyle.gloss(train_col))
	# The clock tower over the middle: a white box with a pyramid roof and a
	# clock on both long faces.
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	var mp: Dictionary = _p(mid)
	var ridge: float = mp["ridge"]
	var th: float = 2.2
	var tw: float = 0.85
	S.box(kit, mx, Vector3(0.0, ridge + th * 0.5, 0.0), Vector3(tw, th * 0.5, tw), ModelStyle.matte(Palette.color("warm_white")))
	for sx: float in [-1.0, 1.0]:
		S.box(small, mx, Vector3(sx * tw, ridge + th * 0.5, 0.0), Vector3(0.03, th * 0.5, 0.06), _white())
		S.box(small, mx, Vector3(0.0, ridge + th * 0.5, sx * tw), Vector3(0.06, th * 0.5, 0.03), _white())
	var base: float = ridge + th
	var apex: Vector3 = mx * Vector3(0.0, base + 1.3, 0.0)
	var corners: Array[Vector3] = [Vector3(-tw - 0.12, base, -tw - 0.12), Vector3(tw + 0.12, base, -tw - 0.12), Vector3(tw + 0.12, base, tw + 0.12), Vector3(-tw - 0.12, base, tw + 0.12)]
	var roof: Color = ModelStyle.matte(Palette.shade(Palette.color("rust"), 0.85))
	for i: int in 4:
		var a: Vector3 = mx * corners[i]
		var b: Vector3 = mx * corners[(i + 1) % 4]
		var n: Vector3 = ((b - a).cross(apex - a)).normalized()
		kit.tri_flat(a, b, apex, roof, n)
		kit.tri_flat(b, a, apex, roof, -n)
	S.box(small, mx, Vector3(0.0, base + 1.4, 0.0), Vector3(0.03, 0.25, 0.03), _white())
	# The clock faces (both long sides), a gold rim and a white face.
	var cy: float = ridge + th * 0.6
	for sx: float in [-1.0, 1.0]:
		var c: Vector3 = mx * Vector3(sx * (tw + 0.01), cy, 0.0)
		kit.cylinder(c, c + mx.basis.x * sx * 0.05, 0.52, 0.52, 14, ModelStyle.metal(Palette.color("gold")), true, false)
		kit.cylinder(c + mx.basis.x * sx * 0.03, c + mx.basis.x * sx * 0.08, 0.43, 0.43, 14, _white(), true, false)
		for k: int in 4:
			var a: float = TAU * float(k) / 4.0
			S.box(small, mx, Vector3(sx * (tw + 0.1), cy + cos(a) * 0.37, sin(a) * 0.37), Vector3(0.01, 0.04 if k % 2 == 1 else 0.05, 0.04 if k % 2 == 0 else 0.05), ModelStyle.matte(Palette.color("navy")))
	# The hands, one mesh that turns about the clock's axis: minute hand and
	# hour hand through both faces.
	var ik: MeshKit = MeshKit.new()
	var navy: Color = ModelStyle.matte(Palette.color("navy"))
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (tw + 0.1)
		ik.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.17, 0.0)), Vector3(0.02, 0.19, 0.03), navy, 0.0)
		ik.box(Transform3D(Basis.IDENTITY, Vector3(x + sx * 0.012, 0.11, 0.0)), Vector3(0.015, 0.13, 0.045), navy, 0.0)
		ik.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)), Vector3(0.03, 0.04, 0.04), ModelStyle.metal(Palette.color("gold")), 0.0)
	idles.append({"kit": ik, "pivot": Transform3D(mx.basis, mx * Vector3(0.0, cy, 0.0)), "kind": "clock"})


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var w: float = p["roof_w"]
	for s: float in [-1.0, 1.0]:
		var n: Vector3 = (xf.basis * Vector3(s * (float(p["ridge"]) - eave), w, 0.0)).normalized()
		kit.quad_flat(xf * Vector3(0.0, float(p["ridge"]), -over), xf * Vector3(0.0, float(p["ridge"]), over), xf * Vector3(s * w, eave, over), xf * Vector3(s * w, eave, -over), ModelStyle.matte(Palette.color("rust")), n)
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.1, eave * 0.5, float(p["half_len"]) - 0.3), _white())
		S.box(kit, xf, Vector3(s * w, eave - 0.15, 0.0), Vector3(0.04, 0.12, over), ModelStyle.gloss(look["train_color"] as Color))


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	var xf: Transform3D = mid["xf"]
	kit.box(Transform3D(xf.basis, c + xf.basis.y * 1.0), Vector3(0.7, 1.0, 0.7), ModelStyle.matte(Palette.color("warm_white")), 0.0)
