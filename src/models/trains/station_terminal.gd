# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The steel and glass terminal station: slim steel columns and a glass
## barrel vault with steel ribs in the rail color, light and dark panes and a
## few lit warm at night, open ends, a tall blade sign with a ring over the middle and
## a turning radar bar on a mast (the idle). See station_styles.gd.

const S = preload("res://src/models/trains/station_styles.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")


static func _steel() -> Color:
	return ModelStyle.metal(Palette.color("steel"))


static func _slab() -> Color:
	return ModelStyle.matte(Palette.shade(Palette.color("steel_dark"), 0.8))


const RISE: float = 1.7


static func _glass() -> Color:
	return ModelStyle.glass(Palette.shade(Palette.color("sky"), 0.4))


static func _strip(look: Dictionary) -> Color:
	return ModelStyle.glow(Palette.shade(look["train_color"] as Color, 1.1))


static func _p(f: Dictionary) -> Dictionary:
	var p: Dictionary = f.duplicate()
	p["over"] = float(f["half_len"]) + 0.5
	p["eave"] = float(f["ridge"]) - 1.2
	p["roof_w"] = float(f["outer"]) + 0.45
	return p


## A glass barrel vault between z0 and z1: bent panes between steel ribs in
## the rail color that stand out above the glass. Panes are light, dark or
## (a few) lit warm from inside at night, so the roof sparkles. The ends are
## open. phase and tag make every piece and every end different.
static func _roof(kit: MeshKit, small: MeshKit, xf: Transform3D, p: Dictionary, z0: float, z1: float, look: Dictionary, tag: int) -> void:
	var eave: float = p["eave"]
	var w: float = p["roof_w"]
	var rise: float = RISE
	var rib: Color = ModelStyle.gloss(look["rail"] as Color)
	var bays: int = maxi(1, int(round((z1 - z0) / 1.0)))
	var segs: int = 6
	var hsh: int = int(p.get("hash", 0)) + tag * 977
	var storm: bool = str(look.get("track", "")) == "storm_rail"
	var light: Color = ModelStyle.glass(Palette.shade(Palette.color("sky"), 0.28 if storm else 0.62))
	var dark: Color = ModelStyle.glass(Palette.shade(Palette.color("sky"), 0.08 if storm else 0.22))
	var warm: Color = ModelStyle.glow(Palette.shade(Palette.color("violet" if storm else "sun"), 0.7 if storm else 0.55))
	for k: int in bays:
		var za: float = lerpf(z0, z1, float(k) / float(bays))
		var zb: float = lerpf(z0, z1, float(k + 1) / float(bays))
		for i: int in segs:
			# One ordered pattern: light and dark panes in a chequer, a lit pane
			# in a regular place (every third bay, on every second row).
			var col: Color = light if (k + i) % 2 == 0 else dark
			if k % 3 == 1 and i % 2 == 1:
				col = warm
			var a0: float = PI - PI * float(i) / float(segs)
			var a1: float = PI - PI * float(i + 1) / float(segs)
			var p0: Vector2 = Vector2(w * cos(a0), eave + rise * sin(a0))
			var p1: Vector2 = Vector2(w * cos(a1), eave + rise * sin(a1))
			S.quad2(kit, xf, Vector3(p0.x, p0.y, za), Vector3(p0.x, p0.y, zb), Vector3(p1.x, p1.y, zb), Vector3(p1.x, p1.y, za), col)
	# Ribs on every bay line, a little proud of the glass.
	for k: int in bays + 1:
		var z: float = lerpf(z0, z1, float(k) / float(bays))
		for i: int in segs:
			var a0: float = PI - PI * float(i) / float(segs)
			var a1: float = PI - PI * float(i + 1) / float(segs)
			var o0: Vector3 = Vector3((w + 0.07) * cos(a0), eave + (rise + 0.07) * sin(a0), z)
			var o1: Vector3 = Vector3((w + 0.07) * cos(a1), eave + (rise + 0.07) * sin(a1), z)
			S.log_beam(kit, xf, o0, o1, 0.06, rib, 4)
	# Long beams at the springing and along the crown.
	for sd: float in [-1.0, 1.0]:
		S.box(kit, xf, Vector3(sd * w, eave, (z0 + z1) * 0.5), Vector3(0.09, 0.1, (z1 - z0) * 0.5), rib)
		S.box(small, xf, Vector3(sd * (w - 0.2), eave - 0.1, (z0 + z1) * 0.5), Vector3(0.04, 0.03, (z1 - z0) * 0.5), _strip(look))
	S.box(kit, xf, Vector3(0.0, eave + rise + 0.07, (z0 + z1) * 0.5), Vector3(0.06, 0.05, (z1 - z0) * 0.5), rib)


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
			S.box(kit, xf, Vector3(x, eave * 0.5, z), Vector3(0.07, eave * 0.5, 0.07), _steel())
			S.box(small, xf, Vector3(x, 0.1, z), Vector3(0.16, 0.05, 0.16), ModelStyle.matte(Palette.color("steel_dark")))
			# A V brace under the roof, leaning the other way on alternate posts.
			var lean: float = s * (1.0 if (k + variant) % 2 == 0 else -1.0)
			S.log_beam(small, xf, Vector3(x, eave - 1.0, z), Vector3(x - lean * 0.7, eave, z + 0.05), 0.04, _steel(), 4)
			S.log_beam(small, xf, Vector3(x, eave - 1.0, z), Vector3(x - lean * 0.7, eave, z - 0.05), 0.04, _steel(), 4)
		# A glass screen between two posts at the side away from the guests,
		# on alternate bays, lit from inside at night.
		if (k + variant) % 2 == 1 and k > 0:
			var z0: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k - 1) / float(posts - 1))
			var xs: float = (outer - 0.3)
			S.box(small, xf, Vector3(xs, eave * 0.5 + 0.5, (z + z0) * 0.5), Vector3(0.02, eave * 0.35, absf(z - z0) * 0.5 - 0.1), _glass())
	_roof(kit, small, xf, p, -half_len, half_len, look, 0)


## A lightning bolt on both faces of the blade sign (the storm look).
static func _bolt(kit: MeshKit, xf: Transform3D, y: float, col: Color) -> void:
	var top: Array[Vector2] = [Vector2(0.28, 0.6), Vector2(-0.3, -0.04), Vector2(0.08, -0.04)]
	var low: Array[Vector2] = [Vector2(-0.08, 0.04), Vector2(0.3, 0.04), Vector2(-0.22, -0.62)]
	for tri: Array[Vector2] in [top, low]:
		for sx: float in [-1.0, 1.0]:
			var pts: Array[Vector3] = []
			for q: Vector2 in tri:
				pts.append(xf * Vector3(sx * 0.125, y + q.y, q.x))
			kit.tri_flat(pts[0], pts[1] if sx > 0.0 else pts[2], pts[2] if sx > 0.0 else pts[1], col, xf.basis.x * sx)


static func once(kit: MeshKit, small: MeshKit, entry: Dictionary, last: Dictionary, mid: Dictionary, at: Vector3, run_over: float, look: Dictionary, idles: Array) -> void:
	var train_col: Color = look["train_color"] as Color
	var lx: Transform3D = last["xf"]
	var lp: Dictionary = _p(last)
	_roof(kit, small, lx, lp, -float(lp["over"]), -float(last["half_len"]), look, 1)
	var ex: Transform3D = entry["xf"]
	var ep: Dictionary = _p(entry)
	_roof(kit, small, ex, ep, float(entry["half_len"]), float(ep["over"]), look, 2)
	# The blade sign over the middle: a tall slim slab on two steel legs with
	# a ring of light, and the star.
	var mx: Transform3D = mid["xf"]
	mx.origin = Vector3(at.x, mx.origin.y, at.z)
	var mp: Dictionary = _p(mid)
	var top: float = float(mp["eave"]) + RISE + 0.1
	var face: Color = ModelStyle.gloss(train_col)
	for sz: float in [-1.0, 1.0]:
		S.box(kit, mx, Vector3(0.0, top + 0.9, sz * 1.3), Vector3(0.05, 0.9, 0.05), _steel())
	S.box(kit, mx, Vector3(0.0, top + 2.1, 0.0), Vector3(0.1, 0.9, 1.8), ModelStyle.matte(Palette.color("steel_dark")))
	S.box(kit, mx, Vector3(0.0, top + 2.1, 0.0), Vector3(0.12, 0.72, 1.62), face)
	var ink: Color = ModelStyle.gloss(Palette.color("white"))
	if str(look.get("track", "")) == "storm_rail":
		_bolt(kit, mx, top + 2.1, ModelStyle.glow(Palette.color("sun")))
	else:
		S.star_x(kit, mx, Vector3(0.12, top + 2.1, 0.0), 0.5, ink)
		S.star_x(kit, mx, Vector3(-0.12, top + 2.1, 0.0), 0.5, ink)
	for sx: float in [-1.0, 1.0]:
		S.box(small, mx, Vector3(sx * 0.115, top + 3.04, 0.0), Vector3(0.02, 0.04, 1.8), _strip(look))
		S.box(small, mx, Vector3(sx * 0.115, top + 1.16, 0.0), Vector3(0.02, 0.04, 1.8), _strip(look))
	# The radar bar: a mast near the exit end, a bar that turns.
	var rw: float = mp["roof_w"]
	var mz: float = -(float(last["half_len"]) - 0.8)
	var mast: Vector3 = lx * Vector3(0.0, float(lp["eave"]) + RISE + 0.1, mz)
	kit.cylinder(mast, mast + Vector3(0.0, 0.9, 0.0), 0.04, 0.04, 5, _steel(), false, false)
	var ik: MeshKit = MeshKit.new()
	ik.box(Transform3D.IDENTITY, Vector3(0.7, 0.05, 0.09), ModelStyle.gloss(train_col), 0.0)
	ik.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), Vector3(0.1, 0.1, 0.1), _steel(), 0.0)
	ik.box(Transform3D(Basis.IDENTITY, Vector3(0.62, 0.1, 0.0)), Vector3(0.05, 0.05, 0.05), ModelStyle.glow(Palette.color("red")), 0.0)
	idles.append({"kit": ik, "pivot": Transform3D(lx.basis, mast + Vector3(0.0, 0.95, 0.0)), "kind": "turn"})


static func far(kit: MeshKit, p: Dictionary, look: Dictionary) -> void:
	var xf: Transform3D = p["xf"]
	var eave: float = p["eave"]
	var over: float = p["over"]
	var w: float = p["roof_w"]
	for i: int in 4:
		var a0: float = PI - PI * float(i) / 4.0
		var a1: float = PI - PI * float(i + 1) / 4.0
		var col: Color = ModelStyle.glass(Palette.shade(Palette.color("sky"), 0.7 if i % 2 == 0 else 0.35))
		S.quad2(kit, xf, Vector3(w * cos(a0), eave + RISE * sin(a0), -over), Vector3(w * cos(a0), eave + RISE * sin(a0), over), Vector3(w * cos(a1), eave + RISE * sin(a1), over), Vector3(w * cos(a1), eave + RISE * sin(a1), -over), col)
	S.box(kit, xf, Vector3(0.0, eave + RISE + 0.05, 0.0), Vector3(0.08, 0.06, over), ModelStyle.gloss(look["rail"] as Color))
	for s: float in [-1.0, 1.0]:
		S.box(kit, xf, Vector3(s * (float(p["outer"]) - 0.3), eave * 0.5, 0.0), Vector3(0.08, eave * 0.5, float(p["half_len"]) - 0.3), _steel())
		S.box(kit, xf, Vector3(s * float(p["roof_w"]), eave, 0.0), Vector3(0.09, 0.1, over), ModelStyle.matte(look["rail"] as Color))


static func far_sign(kit: MeshKit, mid: Dictionary, c: Vector3, look: Dictionary) -> void:
	kit.box(Transform3D((mid["xf"] as Transform3D).basis, c + (mid["xf"] as Transform3D).basis.y * 0.9), Vector3(0.12, 0.9, 1.8), ModelStyle.gloss(look["train_color"] as Color), 0.0)
