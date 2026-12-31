# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The tree house station: trunk posts with bark rings and branch stubs, a roof
## of leaf shingles with puffs of foliage along the ridge, bunting and rope
## lanterns along the eaves, a plank gable with a round window, a crow's nest
## on the ridge with a pennant, and a carved name board on ropes. A lantern
## swings in the crow's nest (the idle). See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Cabin = preload("res://src/models/trains/station_cabin.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")


static func _bark() -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("timber"), 0.85))


static func _plank() -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("timber"), 1.1))


static func _lamp() -> Color:
	return ModelStyle.glow(Palette.color("bulb"))


static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


static func _leaf(h: int) -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("leaf"), 0.75 + 0.1 * float(h % 4)))


## The roof between z0 and z1: leaf shingles, a ridge log and puffs of foliage.
static func _roof(kit: MeshKit, small: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, tag: int) -> void:
	var ridge: float = p["ridge"]
	var hsh: int = int(p.get("hash", 0)) + tag
	S.shingles(kit, xf, p, z0, z1, Palette.color("leaf"), hsh, true, 14)
	S.roof_under(kit, xf, p, z0, z1, ModelStyle.matte(Palette.color("timber_dark")))
	S.log_beam(kit, xf, Vector3(0.0, ridge + 0.05, z0), Vector3(0.0, ridge + 0.05, z1), 0.1, _bark())
	var puffs: int = clampi(int(round((z1 - z0) / 1.6)), 1, 5)
	for k: int in puffs:
		var r: int = absi(hash(Vector3i(k + int(z0 * 2.0), hsh, 3))) % 100
		var z: float = lerpf(z0, z1, (float(k) + 0.3 + float(r % 5) * 0.1) / float(puffs))
		var x: float = (float(r % 7) - 3.0) * 0.12
		kit.sphere(xf * Vector3(x, ridge + 0.1, z), 0.6 + float(r % 4) * 0.09, _leaf(r), 7, 4, true, Vector3(1.0, 0.7, 1.0))
		if r % 3 == 0:
			kit.sphere(xf * Vector3(x + 0.35, ridge + 0.45, z + 0.3), 0.4, _leaf(r + 2), 6, 4, true)


static func piece(kit: MeshKit, small: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var half_len: float = p["half_len"]
	var outer: float = p["outer"]
	var eave: float = p["eave"]
	var variant: int = p["var"]
	var posts: int = clampi(int(half_len * 2.0 / 6.0) + 1, 2, 5)
	var base: float = minf(float(p["bottom"]), 0.0)
	for k: int in posts:
		var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
		for s: float in [-1.0, 1.0]:
			var x: float = s * (outer - 0.3)
			kit.cylinder(xf * Vector3(x, base, z), xf * Vector3(x, eave, z), 0.2, 0.15, 7, _bark(), false, false)
			# Bark rings and a branch stub, in a different place on each trunk.
			for r: int in 2:
				S.box(small, xf, Vector3(x, 0.5 + float(r) * 1.4 + float((k + variant) % 3) * 0.15, z), Vector3(0.21, 0.04, 0.21), ModelStyle.matte(Palette.shade(Palette.color("timber_dark"), 0.9)))
			S.log_beam(small, xf, Vector3(x, eave - 1.1, z), Vector3(x - s * 0.55, eave - 0.55, z + 0.2), 0.06, _bark(), 5)
		S.log_beam(kit, xf, Vector3(-(outer - 0.3), eave - 0.1, z), Vector3(outer - 0.3, eave - 0.1, z), 0.1, _bark())
		# A rope lantern on alternate posts, a flower pot on the others.
		var side: float = -1.0 if (k + variant) % 2 == 0 else 1.0
		var lx: float = side * (outer - 0.7)
		if (k + variant) % 2 == 0:
			S.box(small, xf, Vector3(lx, eave - 0.3, z), Vector3(0.012, 0.2, 0.012), _bark())
			S.box(small, xf, Vector3(lx, eave - 0.6, z), Vector3(0.12, 0.16, 0.12), _lamp())
		else:
			S.box(small, xf, Vector3(lx, eave - 0.45, z), Vector3(0.1, 0.08, 0.1), ModelStyle.matte(Palette.color("rust")))
			kit.sphere(xf * Vector3(lx, eave - 0.3, z), 0.13, ModelStyle.matte(Palette.color("pink" if variant % 2 == 0 else "yellow")), 5, 3, true)
	_roof(kit, small, xf, p, -half_len, half_len, 0)
	# Bunting along both eaves.
	var cols: PackedColorArray = PackedColorArray()
	for key: String in ["red", "yellow", "sky", "orange", "mint"]:
		cols.append(ModelStyle.gloss(Palette.color(key)))
	for s: float in [-1.0, 1.0]:
		kit.bunting(xf * Vector3(s * float(p["roof_w"]), eave - 0.1, -half_len), xf * Vector3(s * float(p["roof_w"]), eave - 0.1, half_len), 0.25, clampi(int(half_len * 2.0 / 0.6), 3, 14), cols, 0.25, _bark())


static func once(kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	var train_col: Color = look["train_color"] as Color
	var lx: Transform3D = last["xf"]
	var lp: Dictionary = _p(last)
	_roof(kit, small, lx, lp, -float(lp["over"]), -float(last["half_len"]), 1)
	Cabin._gable_end(kit, lx, lp, -1.0)
	var ex: Transform3D = entry["xf"]
	var ep: Dictionary = _p(entry)
	_roof(kit, small, ex, ep, float(entry["half_len"]), float(ep["over"]), 2)
	Cabin._gable_end(kit, ex, ep, 1.0)
	var eave: float = ep["eave"]
	var ze: float = ep["over"]
	# The carved name board on two ropes at the entry.
	S.box(kit, ex, Vector3(0.0, eave - 0.8, ze + 0.1), Vector3(1.1, 0.3, 0.05), _bark())
	S.box(kit, ex, Vector3(0.0, eave - 0.8, ze + 0.15), Vector3(0.96, 0.2, 0.02), ModelStyle.gloss(train_col))
	for sx: float in [-0.9, 0.9]:
		S.box(small, ex, Vector3(sx, eave - 0.3, ze + 0.1), Vector3(0.012, 0.25, 0.012), _bark())
	# The crow's nest on the ridge: a small plank hut with a round roof of
	# leaves, a pennant, a star board and a lantern that swings.
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	var mp: Dictionary = _p(mid)
	var ridge: float = mp["ridge"]
	S.box(kit, mx, Vector3(0.0, ridge + 0.55, 0.0), Vector3(0.7, 0.55, 0.7), _plank())
	for s: float in [-1.0, 1.0]:
		S.box(small, mx, Vector3(s * 0.71, ridge + 0.6, 0.0), Vector3(0.015, 0.2, 0.3), ModelStyle.glow(Palette.shade(Palette.color("sun"), 0.6)))
		S.box(small, mx, Vector3(0.0, ridge + 0.6, s * 0.71), Vector3(0.3, 0.2, 0.015), ModelStyle.glow(Palette.shade(Palette.color("sun"), 0.6)))
	kit.sphere(mx * Vector3(0.0, ridge + 1.1, 0.0), 0.95, _leaf(1), 8, 4, true, Vector3(1.0, 0.55, 1.0))
	kit.sphere(mx * Vector3(0.5, ridge + 1.25, 0.3), 0.4, _leaf(3), 6, 4, true)
	var star: Color = ModelStyle.gloss(Palette.color("white"))
	S.box(kit, mx, Vector3(0.0, ridge + 2.15, 0.0), Vector3(0.1, 0.4, 0.85), ModelStyle.gloss(train_col))
	S.star_x(kit, mx, Vector3(0.11, ridge + 2.15, 0.0), 0.3, star)
	S.star_x(kit, mx, Vector3(-0.11, ridge + 2.15, 0.0), 0.3, star)
	for sz: float in [-0.6, 0.6]:
		S.box(small, mx, Vector3(0.0, ridge + 1.6, sz), Vector3(0.03, 0.25, 0.03), _bark())
	var ik: MeshKit = MeshKit.new()
	ik.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), Vector3(0.012, 0.1, 0.012), _bark(), 0.0)
	ik.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.18, 0.0)), Vector3(0.13, 0.17, 0.13), _lamp(), 0.0)
	ik.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.02, 0.0)), Vector3(0.16, 0.03, 0.16), _bark(), 0.0)
	idles.append({"kit": ik, "pivot": Transform3D(mx.basis, mx * Vector3(0.0, ridge + 1.05, 0.9)), "kind": "swing"})


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var w: float = p["roof_w"]
	for s: float in [-1.0, 1.0]:
		var n: Vector3 = (xf.basis * Vector3(s * (float(p["ridge"]) - eave), w, 0.0)).normalized()
		kit.quad_flat(xf * Vector3(0.0, float(p["ridge"]), -over), xf * Vector3(0.0, float(p["ridge"]), over), xf * Vector3(s * w, eave, over), xf * Vector3(s * w, eave, -over), _leaf(1), n)
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.12, eave * 0.5, float(p["half_len"]) - 0.3), _bark())
	kit.sphere(xf * Vector3(0.0, float(p["ridge"]) + 0.1, 0.0), 0.5, _leaf(2), 5, 3, true, Vector3(1.0, 0.7, float(over)))


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	var xf: Transform3D = mid["xf"]
	kit.box(Transform3D(xf.basis, c + xf.basis.y * 1.3), Vector3(0.7, 0.55, 0.7), _plank(), 0.0)
