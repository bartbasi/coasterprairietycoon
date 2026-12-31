# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The ironworks station: heavy square timber posts with iron straps, iron X
## braces under the beams, a roof of iron plates with rows of rivets and a red
## ridge, plate gables with a ring of rivets and a toothed gear, and a big gear
## that turns slowly on a frame over the middle (the idle). See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")


static func _iron(k: float = 1.0) -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("steel_dark"), k))


static func _timber() -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("timber_dark"), 1.0))


static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


## A toothed gear in the plane YZ (normal x) at the origin of kit: a ring, a
## hub, four spokes and teeth. Radius r, thickness t.
static func gear(kit: MeshKit, c: Vector3, r: float, t: float, col: Color, hub: Color, teeth: int) -> void:
	kit.cylinder(c - Vector3(t, 0.0, 0.0), c + Vector3(t, 0.0, 0.0), r, r, 14, col, true, false)
	kit.cylinder(c - Vector3(t * 1.4, 0.0, 0.0), c + Vector3(t * 1.4, 0.0, 0.0), r * 0.22, r * 0.22, 8, hub, true, false)
	for k: int in teeth:
		var a: float = TAU * float(k) / float(teeth)
		var at: Vector3 = c + Vector3(0.0, cos(a) * (r + r * 0.11), sin(a) * (r + r * 0.11))
		kit.box(Transform3D(Basis(Vector3.RIGHT, -a), at), Vector3(t, r * 0.13, r * 0.1), col, 0.0)
	# Spokes show as dark bars across a lighter face.
	for k: int in 2:
		var a: float = PI * float(k) / 2.0
		kit.box(Transform3D(Basis(Vector3.RIGHT, -a), c + Vector3(t * 1.05, 0.0, 0.0)), Vector3(t * 0.3, r * 0.86, r * 0.1), hub, 0.0)
		kit.box(Transform3D(Basis(Vector3.RIGHT, -a), c - Vector3(t * 1.05, 0.0, 0.0)), Vector3(t * 0.3, r * 0.86, r * 0.1), hub, 0.0)


## The roof between z0 and z1: plates across the run in two irons, a row of
## rivets at every seam, a red ridge band.
static func _roof(kit: MeshKit, small: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, look: Dictionary, tag: int) -> void:
	var eave: float = p["eave"]
	var ridge: float = p["ridge"]
	var w: float = p["roof_w"]
	var cells: int = clampi(int(round((z1 - z0) / 0.9)), 1, 10)
	var rivet: Color = ModelStyle.metal(Palette.color("steel"))
	for s: float in [-1.0, 1.0]:
		var n: Vector3 = (xf.basis * Vector3(s * (ridge - eave), w, 0.0)).normalized()
		for k: int in cells:
			var za: float = lerpf(z0, z1, float(k) / float(cells))
			var zb: float = lerpf(z0, z1, float(k + 1) / float(cells))
			var col: Color = _iron(1.0 if (k + tag) % 2 == 0 else 0.82)
			kit.quad_flat(xf * Vector3(s * w * 0.06, lerpf(ridge, eave, 0.06), za), xf * Vector3(s * w * 0.06, lerpf(ridge, eave, 0.06), zb), xf * Vector3(s * w, eave, zb), xf * Vector3(s * w, eave, za), col, n)
			# Rivets along the seam at za.
			for r: int in 4:
				var t: float = 0.2 + 0.2 * float(r)
				var c: Vector3 = xf * Vector3(s * w * t, lerpf(ridge, eave, t) + 0.02, za)
				small.box(Transform3D(Basis(), c), Vector3(0.05, 0.03, 0.05), rivet, 0.0)
		kit.quad_flat(xf * Vector3(0.0, ridge, z0), xf * Vector3(0.0, ridge, z1), xf * Vector3(s * w * 0.06, lerpf(ridge, eave, 0.06), z1), xf * Vector3(s * w * 0.06, lerpf(ridge, eave, 0.06), z0), ModelStyle.gloss(look["rail"] as Color), n)
	S.roof_under(kit, xf, p, z0, z1, ModelStyle.matte(Palette.color("steel_dark")))
	for s: float in [-1.0, 1.0]:
		S.box(kit, xf, Vector3(s * w, eave - 0.02, (z0 + z1) * 0.5), Vector3(0.07, 0.08, (z1 - z0) * 0.5), _iron(1.2))


static func piece(kit: MeshKit, small: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var half_len: float = p["half_len"]
	var outer: float = p["outer"]
	var eave: float = p["eave"]
	var posts: int = clampi(int(half_len * 2.0 / 4.0) + 1, 2, 5)
	for k: int in posts:
		var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
		for s: float in [-1.0, 1.0]:
			var x: float = s * (outer - 0.3)
			S.box(kit, xf, Vector3(x, eave * 0.5, z), Vector3(0.2, eave * 0.5, 0.2), _timber())
			for b: int in 3:
				S.box(small, xf, Vector3(x, 0.7 + float(b) * (eave - 1.4) * 0.5, z), Vector3(0.23, 0.08, 0.23), _iron(0.9))
			S.box(small, xf, Vector3(x, 0.12, z), Vector3(0.3, 0.1, 0.3), _iron(0.8))
		# An iron X brace under the beam between the two posts.
		var xi: float = outer - 0.3
		S.log_beam(small, xf, Vector3(-xi, eave - 0.1, z), Vector3(xi, eave - 1.1, z), 0.045, _iron(1.1), 4)
		S.log_beam(small, xf, Vector3(xi, eave - 0.1, z), Vector3(-xi, eave - 1.1, z), 0.045, _iron(1.1), 4)
		S.box(kit, xf, Vector3(0.0, eave - 0.1, z), Vector3(xi, 0.14, 0.14), _timber())
	_roof(kit, small, xf, p, -half_len, half_len, look, int(p["var"]))


static func _gable(kit: MeshKit, small: MeshKit, xf: Transform3D, p: Dictionary, e: float, big_gear: bool) -> void:
	var eave: float = p["eave"]
	var ridge: float = p["ridge"]
	var w: float = p["roof_w"]
	var z: float = e * float(p["over"])
	var plate: Color = _iron(0.9)
	var tp: Vector3 = xf * Vector3(0.0, ridge, z)
	var tl: Vector3 = xf * Vector3(-w, eave, z)
	var tr: Vector3 = xf * Vector3(w, eave, z)
	kit.tri_flat(tp, tl, tr, plate, xf.basis.z * e)
	kit.tri_flat(tp, tl, tr, plate, -xf.basis.z * e)
	S.box(kit, xf, Vector3(0.0, eave + 0.04, z), Vector3(w, 0.08, 0.1), _timber())
	for s: float in [-1.0, 1.0]:
		S.log_beam(kit, xf, Vector3(0.0, ridge, z), Vector3(s * w, eave, z), 0.08, _timber(), 4)
	# A ring of rivets inside the plate edge.
	for k: int in 9:
		var t: float = float(k) / 8.0
		var x: float = lerpf(-w + 0.35, w - 0.35, t)
		small.box(Transform3D(Basis(), xf * Vector3(x, eave + 0.2, z + e * 0.07)), Vector3(0.05, 0.05, 0.03), ModelStyle.metal(Palette.color("steel")), 0.0)
	if big_gear:
		# A small gear standing in the gable, facing out (its plane is x-y).
		var c: Vector3 = xf * Vector3(0.0, eave + 0.55, z + e * 0.12)
		var gb: Transform3D = Transform3D(xf.basis * Basis(Vector3.UP, PI * 0.5), c)
		var g: MeshKit = MeshKit.new()
		gear(g, Vector3.ZERO, 0.42, 0.05, _iron(1.3), _iron(0.7), 8)
		kit.append_kit(g, gb)



static func once(kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	var train_col: Color = look["train_color"] as Color
	var lx: Transform3D = last["xf"]
	var lp: Dictionary = _p(last)
	_roof(kit, small, lx, lp, -float(lp["over"]), -float(last["half_len"]), look, 1)
	_gable(kit, small, lx, lp, -1.0, false)
	var ex: Transform3D = entry["xf"]
	var ep: Dictionary = _p(entry)
	_roof(kit, small, ex, ep, float(entry["half_len"]), float(ep["over"]), look, 2)
	_gable(kit, small, ex, ep, 1.0, true)
	var eave: float = ep["eave"]
	var ze: float = ep["over"]
	S.box(kit, ex, Vector3(0.0, eave - 0.8, ze + 0.1), Vector3(1.1, 0.3, 0.05), _iron(0.7))
	S.box(kit, ex, Vector3(0.0, eave - 0.8, ze + 0.15), Vector3(0.96, 0.2, 0.02), ModelStyle.gloss(train_col))
	# The big gear on a timber frame over the middle, turning on its axle.
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	var mp: Dictionary = _p(mid)
	var ridge: float = mp["ridge"]
	var r: float = 1.25
	var cy: float = ridge + r + 0.45
	for sz: float in [-1.0, 1.0]:
		S.box(kit, mx, Vector3(0.0, (ridge + cy) * 0.5, sz * 0.75), Vector3(0.16, (cy - ridge) * 0.5 + 0.1, 0.1), _timber())
	S.box(kit, mx, Vector3(0.0, cy, 0.0), Vector3(0.2, 0.05, 0.85), _timber())
	var ik: MeshKit = MeshKit.new()
	gear(ik, Vector3.ZERO, r, 0.1, ModelStyle.metal(Palette.shade(Palette.color("gold"), 0.85)), _iron(0.75), 12)
	idles.append({"kit": ik, "pivot": Transform3D(mx.basis, mx * Vector3(0.0, cy, 0.0)), "kind": "clock"})


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var w: float = p["roof_w"]
	for s: float in [-1.0, 1.0]:
		var n: Vector3 = (xf.basis * Vector3(s * (float(p["ridge"]) - eave), w, 0.0)).normalized()
		kit.quad_flat(xf * Vector3(0.0, float(p["ridge"]), -over), xf * Vector3(0.0, float(p["ridge"]), over), xf * Vector3(s * w, eave, over), xf * Vector3(s * w, eave, -over), _iron(1.0), n)
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.14, eave * 0.5, float(p["half_len"]) - 0.3), _timber())
	S.box(kit, xf, Vector3(0.0, float(p["ridge"]) + 0.05, 0.0), Vector3(0.1, 0.07, over), ModelStyle.gloss(look["rail"] as Color))


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	var xf: Transform3D = mid["xf"]
	kit.box(Transform3D(xf.basis, c + xf.basis.y * 2.2), Vector3(0.2, 1.2, 1.2), ModelStyle.metal(Palette.shade(Palette.color("gold"), 0.85)), 0.0)
