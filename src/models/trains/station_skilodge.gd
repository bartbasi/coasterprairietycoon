# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The ski lodge station: timber posts, a deep snow roof (white shingles with a
## few dark patches showing through) with snow lumps and icicles along the
## eaves, log gable ends with crossed skis, a stone chimney with smoke (the
## idle), a ski rack at the entry and a carved name board. See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Cabin = preload("res://src/models/trains/station_cabin.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")


static func _log() -> Color:
	return ModelStyle.matte(Palette.color("timber"))


static func _snow() -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("white"), 0.98))


static func _lamp() -> Color:
	return ModelStyle.glow(Palette.color("bulb"))


static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


## A slope quad between two distances t0 and t1 down the slope (0 at the ridge,
## 1 at the eave) and between z0 and z1, lifted by up along the normal.
static func _slab(kit: MeshKit, xf: Transform3D, p: Dictionary, s: float, t0: float, t1: float, z0: float, z1: float, col: Color, up: float) -> void:
	var eave: float = p["eave"]
	var ridge: float = p["ridge"]
	var w: float = p["roof_w"]
	var n: Vector3 = (xf.basis * Vector3(s * (ridge - eave), w, 0.0)).normalized()
	var lift: Vector3 = n * up
	var a: Vector3 = xf * Vector3(s * w * t0, lerpf(ridge, eave, t0), z0) + lift
	var b: Vector3 = xf * Vector3(s * w * t0, lerpf(ridge, eave, t0), z1) + lift
	var c: Vector3 = xf * Vector3(s * w * t1, lerpf(ridge, eave, t1), z1) + lift
	var d: Vector3 = xf * Vector3(s * w * t1, lerpf(ridge, eave, t1), z0) + lift
	kit.quad_flat(a, b, c, d, col, n)


## One thick even snow cover over most of the slope, a strip of bare shingles
## along the eave, and a wavy lip of snow hanging over the eave with icicles
## between the waves.
static func _roof(kit: MeshKit, small: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, tag: int) -> void:
	var eave: float = p["eave"]
	var w: float = p["roof_w"]
	var hsh: int = int(p.get("hash", 0)) + tag
	S.roof_under(kit, xf, p, z0, z1, ModelStyle.matte(Palette.color("timber_dark")))
	var cells: int = maxi(1, int(round((z1 - z0) / 1.2)))
	var wave: int = maxi(3, int(round((z1 - z0) / 0.45)))
	var bare: Color = ModelStyle.matte(Palette.shade(Palette.color("timber_dark"), 1.1))
	var ice: Color = ModelStyle.glass(Palette.shade(Palette.color("sky"), 1.3))
	for s: float in [-1.0, 1.0]:
		for k: int in cells:
			var za: float = lerpf(z0, z1, float(k) / float(cells))
			var zb: float = lerpf(z0, z1, float(k + 1) / float(cells))
			var shade: float = 0.97 + 0.03 * float(absi(hash(Vector3i(k + int(z0 * 2.0), hsh, int(s)))) % 2)
			_slab(kit, xf, p, s, 0.0, 0.78, za, zb, ModelStyle.matte(Palette.shade(Palette.color("white"), shade)), 0.0)
			_slab(kit, xf, p, s, 0.78, 1.0, za, zb, bare, 0.0)
		# The snow lip over the eave: one shape per wave, a different depth each.
		for k: int in wave:
			var za: float = lerpf(z0, z1, float(k) / float(wave))
			var zb: float = lerpf(z0, z1, float(k + 1) / float(wave))
			var zm: float = (za + zb) * 0.5
			var r: int = absi(hash(Vector3i(k + int(z0 * 2.0), hsh, int(s) + 5))) % 100
			var depth: float = 0.18 + 0.22 * float(r % 5) / 4.0
			var lipc: Color = ModelStyle.matte(Palette.shade(Palette.color("white"), 0.98))
			var up: Vector3 = Vector3(s * (w - 0.1), eave + 0.14, 0.0)
			var out: Vector3 = Vector3(s * (w + 0.28), eave - depth, 0.0)
			var n: Vector3 = (xf.basis * Vector3(s, 0.5, 0.0)).normalized()
			kit.quad_flat(xf * Vector3(up.x, up.y, za), xf * Vector3(up.x, up.y, zb), xf * Vector3(out.x, out.y, zb - 0.06), xf * Vector3(out.x, out.y, za + 0.06), lipc, n)
			if r % 2 == 0 and depth < 0.3:
				var tip: float = 0.35 + float(r % 4) * 0.1
				small.tri_flat(xf * Vector3(s * (w + 0.2), out.y, zm - 0.07), xf * Vector3(s * (w + 0.2), out.y, zm + 0.07), xf * Vector3(s * (w + 0.2), out.y - tip, zm), ice, xf.basis.x * s)
				small.tri_flat(xf * Vector3(s * (w + 0.2), out.y, zm + 0.07), xf * Vector3(s * (w + 0.2), out.y, zm - 0.07), xf * Vector3(s * (w + 0.2), out.y - tip, zm), ice, -xf.basis.x * s)
	# A few snow humps on the cover, a different place on every piece.
	for k: int in clampi(int(round((z1 - z0) / 3.0)), 1, 5):
		var r2: int = absi(hash(Vector3i(k + int(z0), hsh, 9))) % 100
		var hz: float = lerpf(z0, z1, (float(k) + 0.3 + 0.4 * float(r2 % 5) / 4.0) / float(clampi(int(round((z1 - z0) / 3.0)), 1, 5)))
		var hs: float = 1.0 if r2 % 2 == 0 else -1.0
		var hx: float = hs * w * (0.25 + 0.2 * float(r2 % 3) / 2.0)
		kit.sphere(xf * Vector3(hx, S.slope_y(p, hx) + 0.05, hz), 0.55, ModelStyle.matte(Palette.shade(Palette.color("white"), 0.99)), 7, 4, true, Vector3(1.2, 0.35, 1.9))
	S.log_beam(kit, xf, Vector3(0.0, float(p["ridge"]) + 0.05, z0), Vector3(0.0, float(p["ridge"]) + 0.05, z1), 0.12, ModelStyle.matte(Palette.color("red")))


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
			S.log_beam(kit, xf, Vector3(x, 0.3, z), Vector3(x, eave, z), 0.17, _log())
			S.box(kit, xf, Vector3(x, 0.2, z), Vector3(0.26, 0.14, 0.26), ModelStyle.matte(Palette.color("rock")))
			# A snow cap on the stone foot.
			S.box(small, xf, Vector3(x, 0.36, z), Vector3(0.24, 0.04, 0.24), _snow())
			S.log_beam(small, xf, Vector3(x, eave - 0.9, z), Vector3(x - s * 0.6, eave - 0.1, z), 0.07, ModelStyle.matte(Palette.color("timber_dark")), 5)
		S.log_beam(kit, xf, Vector3(-(outer - 0.3), eave - 0.08, z), Vector3(outer - 0.3, eave - 0.08, z), 0.12, ModelStyle.matte(Palette.color("timber_dark")))
		var side: float = -1.0 if (k + variant) % 2 == 0 else 1.0
		var lx: float = side * (outer - 1.05)
		S.box(small, xf, Vector3(lx, eave - 0.2, z), Vector3(0.015, 0.1, 0.015), ModelStyle.matte(Palette.color("timber_dark")))
		S.box(small, xf, Vector3(lx, eave - 0.45, z), Vector3(0.11, 0.14, 0.11), _lamp())
	_roof(kit, small, xf, p, -half_len, half_len, 0)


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
	# Crossed skis on the entry gable, and the name board.
	for s: float in [-1.0, 1.0]:
		S.log_beam(small, ex, Vector3(s * 0.7, eave + 0.2, ze + 0.1), Vector3(-s * 0.7, eave + 1.0, ze + 0.1), 0.045, ModelStyle.gloss(train_col), 4)
	S.box(kit, ex, Vector3(0.0, eave - 0.75, ze + 0.1), Vector3(1.1, 0.3, 0.05), ModelStyle.matte(Palette.color("timber_dark")))
	S.box(kit, ex, Vector3(0.0, eave - 0.75, ze + 0.15), Vector3(0.96, 0.2, 0.02), ModelStyle.gloss(train_col))
	# A ski rack beside the entry: a bar with five pairs of skis leaning on it.
	if float(ep["bottom"]) > -1.3:
		var rx: float = float(ep["roof_w"]) + 0.5
		var ry: float = float(ep["bottom"])
		S.box(small, ex, Vector3(rx, ry + 0.7, ze - 1.0), Vector3(0.04, 0.04, 0.6), _log())
		var keys: Array[String] = ["red", "yellow", "sky", "orange", "mint"]
		for k: int in 5:
			S.log_beam(small, ex, Vector3(rx + 0.3, ry, ze - 1.5 + float(k) * 0.25), Vector3(rx, ry + 1.2, ze - 1.5 + float(k) * 0.25), 0.04, ModelStyle.gloss(Palette.color(keys[k])), 4)
	# The stone chimney near the exit end, with smoke.
	var cx: float = float(lp["roof_w"]) * 0.5
	var cz: float = -(float(last["half_len"]) - 0.9)
	var cy: float = S.slope_y(lp, cx)
	# Bare shingles round the chimney, where it is warm.
	var patch: Color = ModelStyle.matte(Palette.shade(Palette.color("timber_dark"), 1.1))
	var t_c: float = clampf(cx / float(lp["roof_w"]), 0.0, 1.0)
	_slab(kit, lx, lp, 1.0, maxf(0.0, t_c - 0.22), minf(1.0, t_c + 0.22), cz - 0.85, cz + 0.85, patch, 0.02)
	S.box(kit, lx, Vector3(cx, cy + 0.6, cz), Vector3(0.42, 0.9, 0.42), ModelStyle.matte(Palette.color("rock")))
	S.box(kit, lx, Vector3(cx, cy + 1.55, cz), Vector3(0.5, 0.08, 0.5), _snow())
	S.box(small, lx, Vector3(cx, cy + 1.65, cz), Vector3(0.14, 0.1, 0.14), ModelStyle.matte(Palette.color("rust_dark")))
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	# A carved board on the ridge: a pine-green panel with the star.
	var mp: Dictionary = _p(mid)
	var ridge: float = mp["ridge"]
	var by: float = ridge + 1.6
	for sz: float in [-1.0, 1.0]:
		S.log_beam(kit, mx, Vector3(0.0, ridge, sz * 1.5), Vector3(0.0, by - 0.6, sz * 1.5), 0.1, ModelStyle.matte(Palette.color("timber_dark")))
	S.box(kit, mx, Vector3(0.0, by, 0.0), Vector3(0.12, 0.55, 2.0), ModelStyle.matte(Palette.color("timber_dark")))
	S.box(kit, mx, Vector3(0.0, by, 0.0), Vector3(0.14, 0.43, 1.85), ModelStyle.gloss(train_col))
	S.star_x(kit, mx, Vector3(0.14, by, 0.0), 0.36, ModelStyle.gloss(Palette.color("white")))
	S.star_x(kit, mx, Vector3(-0.14, by, 0.0), 0.36, ModelStyle.gloss(Palette.color("white")))
	S.box(small, mx, Vector3(0.0, by + 0.6, 0.0), Vector3(0.14, 0.05, 2.0), _snow())
	var ik: MeshKit = MeshKit.new()
	var puff: Color = ModelStyle.matte(Color(0.92, 0.92, 0.94))
	ik.sphere(Vector3(0.0, 0.32, 0.0), 0.22, puff, 6, 4, true)
	ik.sphere(Vector3(0.1, 0.82, 0.04), 0.3, puff, 6, 4, true)
	ik.sphere(Vector3(-0.06, 1.42, -0.04), 0.38, puff, 6, 4, true)
	idles.append({"kit": ik, "pivot": Transform3D(lx.basis, lx * Vector3(cx, cy + 1.7, cz)), "kind": "smoke"})


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var w: float = p["roof_w"]
	for s: float in [-1.0, 1.0]:
		var n: Vector3 = (xf.basis * Vector3(s * (float(p["ridge"]) - eave), w, 0.0)).normalized()
		kit.quad_flat(xf * Vector3(0.0, float(p["ridge"]), -over), xf * Vector3(0.0, float(p["ridge"]), over), xf * Vector3(s * w, eave, over), xf * Vector3(s * w, eave, -over), _snow(), n)
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.1, eave * 0.5, float(p["half_len"]) - 0.3), _log())
	S.box(kit, xf, Vector3(0.0, float(p["ridge"]) + 0.05, 0.0), Vector3(0.09, 0.07, over), ModelStyle.matte(Palette.color("red")))


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	var xf: Transform3D = mid["xf"]
	kit.box(Transform3D(xf.basis, c + xf.basis.y * 1.6), Vector3(0.14, 0.55, 2.0), ModelStyle.gloss(look["train_color"] as Color), 0.0)
