# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The hangar station: steel columns carrying a barrel roof of corrugated
## metal in two shades of the rail color, a yellow and black hazard band along
## both eaves, rows of landing lights (glowing at night), a big door frame at
## the entry, and a small control cabin with glass all round on the crown with
## a windsock that swings (the idle). See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

const RISE: float = 1.3


static func _steel() -> Color:
	return ModelStyle.metal(Palette.color("steel"))


static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


static func _lights(small: MeshKit, xf: Transform3D, x: float, y: float, z0: float, z1: float, phase: int) -> void:
	var n: int = clampi(int(round((z1 - z0) / 0.8)), 2, 14)
	for k: int in n:
		var z: float = lerpf(z0, z1, (float(k) + 0.5) / float(n))
		var key: String = "bulb" if (k + phase) % 2 == 0 else "orange"
		S.box(small, xf, Vector3(x, y, z), Vector3(0.07, 0.05, 0.07), ModelStyle.glow(Palette.color(key)))


## The barrel roof between z0 and z1: cells 0.5 m long, two shades.
static func _roof(kit: MeshKit, small: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, look: Dictionary, tag: int) -> void:
	var eave: float = p["eave"]
	var w: float = p["roof_w"]
	var rail: Color = look["rail"] as Color
	var a: Color = ModelStyle.matte(Palette.shade(rail, 1.0))
	var b: Color = ModelStyle.matte(Palette.shade(rail, 0.78))
	var cells: int = clampi(int(round((z1 - z0) / 0.5)), 2, 20)
	var segs: int = 6
	for k: int in cells:
		var za: float = lerpf(z0, z1, float(k) / float(cells))
		var zb: float = lerpf(z0, z1, float(k + 1) / float(cells))
		var col: Color = a if k % 2 == 0 else b
		for i: int in segs:
			var a0: float = PI - PI * float(i) / float(segs)
			var a1: float = PI - PI * float(i + 1) / float(segs)
			var c2: Color = col if i != 2 and i != 3 else ModelStyle.matte(Palette.shade(rail, 1.12 if k % 2 == 0 else 0.9))
			S.quad2(kit, xf, Vector3(w * cos(a0), eave + RISE * sin(a0), za), Vector3(w * cos(a0), eave + RISE * sin(a0), zb), Vector3(w * cos(a1), eave + RISE * sin(a1), zb), Vector3(w * cos(a1), eave + RISE * sin(a1), za), c2)
	var zc: float = (z0 + z1) * 0.5
	var hz: float = (z1 - z0) * 0.5
	# The hazard band, yellow and black, along both eaves.
	for s: float in [-1.0, 1.0]:
		var bands: int = clampi(int(round((z1 - z0) / 0.4)), 2, 24)
		for k: int in bands:
			var za: float = lerpf(z0, z1, float(k) / float(bands))
			var zb: float = lerpf(z0, z1, float(k + 1) / float(bands))
			var col: Color = ModelStyle.gloss(Palette.color("yellow") if k % 2 == 0 else Palette.color("rubber"))
			S.quad2(kit, xf, Vector3(s * (w + 0.01), eave - 0.02, za), Vector3(s * (w + 0.01), eave - 0.02, zb), Vector3(s * (w + 0.01), eave + 0.22, zb), Vector3(s * (w + 0.01), eave + 0.22, za), col)
		_lights(small, xf, s * (w - 0.3), eave + RISE * 0.55 + 0.1, z0, z1, tag)
	# Rib arches at both ends of the span.
	for z: float in [z0, z1]:
		for i: int in segs:
			var a0: float = PI - PI * float(i) / float(segs)
			var a1: float = PI - PI * float(i + 1) / float(segs)
			S.log_beam(kit, xf, Vector3((w + 0.04) * cos(a0), eave + (RISE + 0.04) * sin(a0), z), Vector3((w + 0.04) * cos(a1), eave + (RISE + 0.04) * sin(a1), z), 0.06, ModelStyle.gloss(Palette.shade(rail, 0.6)), 4)
	S.box(kit, xf, Vector3(0.0, eave + RISE + 0.05, zc), Vector3(0.07, 0.05, hz), ModelStyle.gloss(Palette.shade(rail, 0.6)))
	S.roof_under(kit, xf, p, z0, z1, ModelStyle.matte(Palette.color("steel_dark")))


static func piece(kit: MeshKit, small: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var half_len: float = p["half_len"]
	var outer: float = p["outer"]
	var eave: float = p["eave"]
	var posts: int = maxi(2, int(half_len * 2.0 / 4.0) + 1)
	for k: int in posts:
		var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
		for s: float in [-1.0, 1.0]:
			var x: float = s * (outer - 0.3)
			S.box(kit, xf, Vector3(x, eave * 0.5, z), Vector3(0.1, eave * 0.5, 0.1), _steel())
			S.box(small, xf, Vector3(x, 0.08, z), Vector3(0.2, 0.05, 0.2), ModelStyle.matte(Palette.color("steel_dark")))
			S.log_beam(small, xf, Vector3(x, eave - 1.0, z), Vector3(x - s * 0.7, eave, z), 0.04, _steel(), 4)
	_roof(kit, small, xf, p, -half_len, half_len, look, int(p["var"]))


static func once(kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	var train_col: Color = look["train_color"] as Color
	var lx: Transform3D = last["xf"]
	var lp: Dictionary = _p(last)
	_roof(kit, small, lx, lp, -float(lp["over"]), -float(last["half_len"]), look, 1)
	var ex: Transform3D = entry["xf"]
	var ep: Dictionary = _p(entry)
	_roof(kit, small, ex, ep, float(entry["half_len"]), float(ep["over"]), look, 0)
	var eave: float = ep["eave"]
	var w: float = ep["roof_w"]
	var ze: float = ep["over"]
	# The big door frame at the entry: two thick posts and a header carrying
	# the ride's name board with a chevron.
	for s: float in [-1.0, 1.0]:
		S.box(kit, ex, Vector3(s * (w - 0.1), (eave + 0.9) * 0.5, ze), Vector3(0.14, (eave + 0.9) * 0.5, 0.12), ModelStyle.gloss(Palette.color("yellow")))
	S.box(kit, ex, Vector3(0.0, eave + 0.45, ze + 0.02), Vector3(w, 0.45, 0.1), ModelStyle.gloss(Palette.color("rubber")))
	S.box(kit, ex, Vector3(0.0, eave + 0.45, ze + 0.13), Vector3(w - 0.3, 0.3, 0.03), ModelStyle.gloss(train_col))
	for k: int in 5:
		var x: float = lerpf(-w + 0.8, w - 0.8, float(k) / 4.0)
		S.quad2(kit, ex, Vector3(x - 0.15, eave + 0.18, ze + 0.16), Vector3(x + 0.05, eave + 0.45, ze + 0.16), Vector3(x - 0.15, eave + 0.72, ze + 0.16), Vector3(x - 0.3, eave + 0.45, ze + 0.16), ModelStyle.gloss(Palette.color("white")))
	# The control cabin on the crown, glass all round, a flat roof, and the
	# windsock on a mast.
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	var mp: Dictionary = _p(mid)
	var crown: float = float(mp["eave"]) + RISE
	var glass: Color = ModelStyle.glass(Palette.shade(Palette.color("sky"), 0.4))
	S.box(kit, mx, Vector3(0.0, crown + 0.4, 0.0), Vector3(0.9, 0.4, 1.1), glass)
	S.box(kit, mx, Vector3(0.0, crown + 0.85, 0.0), Vector3(1.05, 0.07, 1.25), ModelStyle.matte(Palette.color("steel_dark")))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			S.box(small, mx, Vector3(sx * 0.9, crown + 0.4, sz * 1.1), Vector3(0.04, 0.4, 0.04), _steel())
		S.box(small, mx, Vector3(sx * 0.92, crown + 0.45, 0.0), Vector3(0.01, 0.15, 0.7), ModelStyle.glow(Palette.shade(Palette.color("sun"), 0.6)))
	S.box(small, mx, Vector3(0.0, crown + 0.2, 0.0), Vector3(0.96, 0.12, 1.16), ModelStyle.matte(Palette.color("white")))
	var mast: Vector3 = Vector3(0.0, crown + 0.9, 0.5)
	kit.cylinder(mx * mast, mx * (mast + Vector3(0.0, 1.5, 0.0)), 0.035, 0.035, 5, _steel(), false, false)
	kit.cylinder(mx * (mast + Vector3(0.0, 1.5, 0.0)), mx * (mast + Vector3(0.0, 1.58, 0.0)), 0.07, 0.07, 6, ModelStyle.glow(Palette.color("red")), true, false)
	# The windsock: a striped cone that hangs from the mast and swings.
	var ik: MeshKit = MeshKit.new()
	for k: int in 5:
		var x0: float = float(k) * 0.32
		var c: Color = ModelStyle.matte(Palette.color("orange") if k % 2 == 0 else Palette.color("white"))
		ik.cylinder(Vector3(x0, 0.0, 0.0), Vector3(x0 + 0.32, 0.0, 0.0), 0.24 - 0.036 * float(k), 0.24 - 0.036 * float(k + 1), 6, c, false, false)
	ik.cylinder(Vector3(-0.05, 0.0, 0.0), Vector3(0.0, 0.0, 0.0), 0.27, 0.24, 6, _steel(), false, false)
	idles.append({"kit": ik, "pivot": Transform3D(mx.basis, mx * (mast + Vector3(0.0, 1.3, 0.0))), "kind": "swing"})


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var w: float = p["roof_w"]
	var rail: Color = look["rail"] as Color
	for i: int in 4:
		var a0: float = PI - PI * float(i) / 4.0
		var a1: float = PI - PI * float(i + 1) / 4.0
		var col: Color = ModelStyle.matte(Palette.shade(rail, 1.0 if i % 3 == 0 else 0.8))
		S.quad2(kit, xf, Vector3(w * cos(a0), eave + RISE * sin(a0), -over), Vector3(w * cos(a0), eave + RISE * sin(a0), over), Vector3(w * cos(a1), eave + RISE * sin(a1), over), Vector3(w * cos(a1), eave + RISE * sin(a1), -over), col)
	for s: float in [-1.0, 1.0]:
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.1, eave * 0.5, float(p["half_len"]) - 0.3), _steel())
		S.box(kit, xf, Vector3(s * (w + 0.01), eave + 0.1, 0.0), Vector3(0.03, 0.12, over), ModelStyle.gloss(Palette.color("yellow")))


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	var xf: Transform3D = mid["xf"]
	kit.box(Transform3D(xf.basis, c + xf.basis.y * 1.3), Vector3(0.9, 0.4, 1.1), ModelStyle.glass(Palette.shade(Palette.color("sky"), 0.5)), 0.0)
