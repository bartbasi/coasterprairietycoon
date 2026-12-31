# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The station of a tracked ride: platforms on both sides level with the car
## floors, railings and air gates, a striped gable roof on white posts with
## bunting and a row of bulbs. build() draws one station piece; build_once()
## adds what a whole station has once: a small control booth with windows, a
## big round sign with a star on it above the ridge, and stairs when the
## platform stands high. A platform up to HIGH_DECK over the ground stands on
## a brick base with arches; a higher one on a braced steel frame.

const Palette = preload("res://src/models/trains/train_palette.gd")
const Registry = preload("res://src/models/trains/registry.gd")
const Shapes = preload("res://src/models/trains/shapes.gd")
const Styles = preload("res://src/models/trains/station_styles.gd")

const DECK_W: float = 1.9
## Over this many meters between the deck and the ground, the platform stands
## on a braced frame instead of a brick base.
const HIGH_DECK: float = 2.4
const BUNTING: Array[String] = ["red", "yellow", "sky", "mint", "magenta", "orange"]


static func build(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var lift: float = float(look.get("lift", 0.42))
	var f0: Transform3D = seg.frame_at(0.0)
	var f1: Transform3D = seg.frame_at(seg.length)
	var fwd: Vector3 = f1.origin - f0.origin
	fwd.y = 0.0
	if fwd.length() < 0.5:
		return
	var half_len: float = fwd.length() * 0.5
	var basis: Basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	var center: Vector3 = (f0.origin + f1.origin) * 0.5 + Vector3(0.0, lift, 0.0)
	var hanging: bool = Registry.hangs(look)
	# A hanging type's rail runs raise meters over its platform, so the decks
	# stand that far below it, on a low step over the platform.
	var drop: float = 0.0
	if hanging:
		drop = lift + float(look.get("raise", 4.0)) - HANG_DECK
		center.y -= drop
	var xf: Transform3D = Transform3D(basis, center)
	var inner: float = Registry.car_half_width(str(look.get("train", ""))) + 0.12
	var rail_col: Color = look["rail"] as Color
	var support_col: Color = look["support"] as Color
	var train_col: Color = look["train_color"] as Color
	var white: Color = ModelStyle.gloss(Palette.color("white"))
	var gold: Color = ModelStyle.metal(Palette.color("gold"))
	var deck: Color = ModelStyle.matte(Palette.color("paving"))
	var yellow: Color = ModelStyle.gloss(Palette.color("yellow"))
	var ground: float = center.y - 1.4
	if world != null and world.width > 0:
		ground = minf(world.ground_at(f0.origin.x, f0.origin.z), world.ground_at(f1.origin.x, f1.origin.z)) - 0.25
	var outer: float = inner + DECK_W
	# Decks and the yellow edge stripe.
	for s: float in [-1.0, 1.0]:
		var mid_x: float = s * (inner + outer) * 0.5
		_box(kit, xf, Vector3(mid_x, -0.02, 0.0), Vector3(DECK_W * 0.5, 0.08, half_len), deck)
		_box(small, xf, Vector3(s * (inner + 0.08), 0.065, 0.0), Vector3(0.08, 0.008, half_len), yellow)
	# What the platform stands on: a brick base with arches, or a braced
	# frame when it is high.
	var bottom: float = ground - center.y
	var high: bool = -0.1 - bottom > HIGH_DECK
	if high:
		_legs(kit, small, xf, inner, outer, half_len, bottom, ModelStyle.gloss(support_col))
	elif -0.1 - bottom > 0.04:
		_brick_base(kit, xf, inner, outer, half_len, bottom)
	var bed_h: float = (center.y - 0.75 - ground) * 0.5
	if high and not hanging:
		_box(kit, xf, Vector3(0.0, -0.87, 0.0), Vector3(inner, 0.12, half_len - 0.04), ModelStyle.gloss(support_col))
	elif bed_h > 0.02 and not hanging:
		_box(kit, xf, Vector3(0.0, -0.75 - bed_h, 0.0), Vector3(inner, bed_h, half_len - 0.04), ModelStyle.matte(Palette.color("rust_dark")))
	elif hanging:
		_box(kit, xf, Vector3(0.0, -0.06, 0.0), Vector3(inner, 0.06, half_len - 0.04), ModelStyle.matte(Palette.color("concrete")))
	var track_kind: String = str(look.get("track", ""))
	if Registry.WATER_TRAINS.has(str(look.get("train", ""))):
		_box(kit, xf, Vector3(0.0, -0.16, 0.0), Vector3(inner, 0.06, half_len - 0.04), ModelStyle.gloss(Palette.shade(Palette.color("water_shallow"), 0.8)))
	if track_kind == "kart_track":
		_start_line(small, xf, -half_len + 0.7, inner)
	if track_kind == "show_tunnel":
		_facade(kit, small, xf, -half_len - 0.1, outer, look)
	# Railings on the outer edges, air gates on the inner edges.
	var rail_steps: int = maxi(2, int(half_len * 2.0 / 1.6))
	for s: float in [-1.0, 1.0]:
		var x: float = s * (outer - 0.08)
		for k: int in rail_steps + 1:
			var z: float = lerpf(-half_len + 0.1, half_len - 0.1, float(k) / float(rail_steps))
			_box(small, xf, Vector3(x, 0.55, z), Vector3(0.035, 0.5, 0.035), white)
		_box(small, xf, Vector3(x, 1.05, 0.0), Vector3(0.045, 0.035, half_len - 0.1), gold)
		_box(small, xf, Vector3(x, 0.55, 0.0), Vector3(0.025, 0.025, half_len - 0.1), white)
		var gates: int = maxi(1, int(half_len * 2.0 / 1.25))
		for k: int in gates:
			var z: float = lerpf(-half_len, half_len, (float(k) + 0.5) / float(gates))
			_box(small, xf, Vector3(s * (inner + 0.24), 0.5, z), Vector3(0.03, 0.42, 0.42), yellow)
			_box(small, xf, Vector3(s * (inner + 0.24), 0.5, z + 0.5), Vector3(0.05, 0.47, 0.05), white)
	# A look with its own station style draws its building here instead.
	var sty: String = Styles.of(look)
	if sty != "":
		var s_eave: float = drop + 1.35 if hanging else 3.3
		var sp: Dictionary = {"xf": xf, "half_len": half_len, "inner": inner, "outer": outer, "eave": s_eave, "ridge": s_eave + 1.2, "roof_w": outer + 0.45, "over": half_len + 0.5, "bottom": bottom, "hash": absi(hash(Vector2i(roundi(center.x), roundi(center.z)))), "var": absi(hash(Vector2i(roundi(center.x), roundi(center.z)))) % 4}
		Styles.piece(sty, kit, small, sp, look)
		# The rail of a hanging type hangs from beams between the posts.
		if hanging:
			for k: int in maxi(2, int(half_len * 2.0 / 4.0) + 1):
				var bz: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(maxi(2, int(half_len * 2.0 / 4.0) + 1) - 1))
				_box(kit, xf, Vector3(0.0, drop + 0.85, bz), Vector3(outer - 0.3, 0.12, 0.12), ModelStyle.gloss(support_col))
		return
	# Posts and the roof.
	var eave: float = drop + 1.35 if hanging else 3.3
	var ridge: float = eave + 1.2
	var roof_w: float = outer + 0.45
	var posts: int = maxi(2, int(half_len * 2.0 / 4.0) + 1)
	for s: float in [-1.0, 1.0]:
		for k: int in posts:
			var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
			var base: Vector3 = xf * Vector3(s * (outer - 0.3), 0.06, z)
			var top: Vector3 = xf * Vector3(s * (outer - 0.3), eave, z)
			kit.cylinder(base, top, 0.13, 0.11, 8, white, false)
			kit.cylinder(base, base + Vector3(0.0, 0.18, 0.0), 0.2, 0.2, 8, gold, true, false)
	# The rail of a hanging type hangs from beams between the posts.
	if hanging:
		for k: int in posts:
			var z: float = lerpf(-half_len + 0.3, half_len - 0.3, float(k) / float(posts - 1))
			_box(kit, xf, Vector3(0.0, drop + 0.85, z), Vector3(outer - 0.3, 0.12, 0.12), ModelStyle.gloss(support_col))
	var bands: int = maxi(2, int(round(half_len * 2.0 / 1.2)))
	var over: float = half_len + 0.5
	# Roof stripes in a color that shows against white.
	var stripe: Color = rail_col
	for c: Color in [rail_col, train_col, support_col, Palette.color("red")]:
		if c.get_luminance() < 0.62:
			stripe = c
			break
	var stripe_a: Color = ModelStyle.gloss(stripe)
	var stripe_b: Color = white
	for k: int in bands:
		var z0: float = lerpf(-over, over, float(k) / float(bands))
		var z1: float = lerpf(-over, over, float(k + 1) / float(bands))
		var col: Color = stripe_a if k % 2 == 0 else stripe_b
		for s: float in [-1.0, 1.0]:
			var a: Vector3 = xf * Vector3(0.0, ridge, z0)
			var b: Vector3 = xf * Vector3(0.0, ridge, z1)
			var c: Vector3 = xf * Vector3(s * roof_w, eave, z1)
			var d: Vector3 = xf * Vector3(s * roof_w, eave, z0)
			var n: Vector3 = basis * Vector3(s * (ridge - eave), roof_w, 0.0).normalized()
			kit.quad_flat(a, b, c, d, col, n)
	# Underside, so the roof has no hole from low angles.
	for s: float in [-1.0, 1.0]:
		var a: Vector3 = xf * Vector3(0.0, ridge - 0.08, -over)
		var b: Vector3 = xf * Vector3(0.0, ridge - 0.08, over)
		var c: Vector3 = xf * Vector3(s * roof_w, eave - 0.08, over)
		var d: Vector3 = xf * Vector3(s * roof_w, eave - 0.08, -over)
		kit.quad_flat(a, b, c, d, ModelStyle.matte(Palette.color("warm_white")), basis * Vector3(-s * (ridge - eave), -roof_w, 0.0))
	# Gable ends in the train color with a gold star.
	for e: float in [-1.0, 1.0]:
		var p: Vector3 = xf * Vector3(0.0, ridge, e * over)
		var l: Vector3 = xf * Vector3(-roof_w, eave, e * over)
		var r: Vector3 = xf * Vector3(roof_w, eave, e * over)
		var gable: Color = ModelStyle.gloss(train_col)
		kit.tri_flat(p, l, r, gable, basis.z * e)
		kit.tri_flat(p, l, r, gable, -basis.z * e)
		_star(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, eave + 0.45, e * (over + 0.03))), 0.32, gold, e)
		# A flag on the peak.
		var pole_top: Vector3 = xf * Vector3(0.0, ridge + 1.3, e * over)
		Shapes.beam(small, p, pole_top, 0.03, white, basis.x)
		var flag: Color = ModelStyle.gloss(Palette.color("yellow"))
		var fa: Vector3 = pole_top
		var fb: Vector3 = xf * Vector3(0.0, ridge + 0.9, e * over)
		var fc: Vector3 = xf * Vector3(0.0, ridge + 1.1, e * (over + 0.8))
		kit.tri_flat(fa, fb, fc, flag, basis.x)
		kit.tri_flat(fa, fb, fc, flag, -basis.x)
	# Fascia boards, bunting under them and bulbs along them and the ridge.
	var bulb: Color = ModelStyle.glow(Palette.color("bulb"))
	for s: float in [-1.0, 1.0]:
		_box(kit, xf, Vector3(s * roof_w, eave - 0.05, 0.0), Vector3(0.06, 0.14, over), gold)
		var flags: int = maxi(2, int(over * 2.0 / 0.55))
		for k: int in flags:
			var z: float = lerpf(-over + 0.2, over - 0.2, (float(k) + 0.5) / float(flags))
			var fc: Color = ModelStyle.gloss(Palette.color(BUNTING[k % BUNTING.size()]))
			var ta: Vector3 = xf * Vector3(s * (roof_w + 0.02), eave - 0.18, z - 0.22)
			var tb: Vector3 = xf * Vector3(s * (roof_w + 0.02), eave - 0.18, z + 0.22)
			var tc: Vector3 = xf * Vector3(s * (roof_w + 0.02), eave - 0.6, z)
			kit.tri_flat(ta, tb, tc, fc, basis.x * s)
			kit.tri_flat(ta, tb, tc, fc, -basis.x * s)
		var bulbs: int = maxi(2, int(over * 2.0 / 0.8))
		for k: int in bulbs:
			var z: float = lerpf(-over + 0.15, over - 0.15, (float(k) + 0.5) / float(bulbs))
			_box(small, xf, Vector3(s * (roof_w + 0.08), eave + 0.1, z), Vector3(0.06, 0.06, 0.06), bulb)
	var ridge_bulbs: int = maxi(2, int(over * 2.0 / 1.0))
	for k: int in ridge_bulbs:
		var z: float = lerpf(-over + 0.2, over - 0.2, (float(k) + 0.5) / float(ridge_bulbs))
		_box(small, xf, Vector3(0.0, ridge + 0.07, z), Vector3(0.07, 0.07, 0.07), bulb)
	_box(kit, xf, Vector3(0.0, ridge + 0.02, 0.0), Vector3(0.1, 0.06, over), gold)


## A shape on the roof that tells the ride apart from far away: a clock turret
## for the miniature railway, tail fins for the monorail, a steering wheel on
## each end for the car ride. Other rides get nothing here.
static func _topper(kit: MeshKit, small: MeshKit, xf: Transform3D, track_kind: String, ridge: float, over: float, white: Color, gold: Color, train_col: Color) -> void:
	var glow: Color = ModelStyle.glow(Palette.color("bulb"))
	match track_kind:
		"railway":
			var brick: Color = ModelStyle.gloss(Palette.color("red"))
			var z: float = -over * 0.55
			_box(kit, xf, Vector3(0.0, ridge + 1.1, z), Vector3(0.75, 1.1, 0.75), brick)
			_box(kit, xf, Vector3(0.0, ridge + 2.25, z), Vector3(0.9, 0.08, 0.9), white)
			kit.lathe(Transform3D(xf.basis, xf * Vector3(0.0, ridge + 2.3, z)), PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.0, 1.5)]), 4, ModelStyle.gloss(train_col), false, PI * 0.25)
			for sx: float in [-1.0, 1.0]:
				var c: Vector3 = xf * Vector3(sx * 0.77, ridge + 1.4, z)
				kit.cylinder(c, c + xf.basis.x * sx * 0.05, 0.5, 0.5, 14, white, true, false)
				kit.cylinder(c + xf.basis.x * sx * 0.05, c + xf.basis.x * sx * 0.08, 0.06, 0.06, 6, gold, true, false)
			_box(small, xf, Vector3(0.0, ridge + 3.9, z), Vector3(0.03, 0.4, 0.03), gold)
		"monorail_beam":
			var fin: Color = ModelStyle.gloss(Palette.color("sky"))
			for e: float in [-1.0, 1.0]:
				var a: Vector3 = xf * Vector3(0.0, ridge, e * over)
				var b: Vector3 = xf * Vector3(0.0, ridge, e * (over - 2.4))
				var c2: Vector3 = xf * Vector3(0.0, ridge + 2.6, e * (over - 2.0))
				kit.tri_flat(a, b, c2, fin, xf.basis.x)
				kit.tri_flat(a, b, c2, fin, -xf.basis.x)
				var g0: Vector3 = xf * Vector3(0.0, ridge + 0.3, e * (over - 0.4))
				var g1: Vector3 = xf * Vector3(0.0, ridge + 2.0, e * (over - 1.8))
				Shapes.beam(small, g0, g1, 0.07, glow, xf.basis.x)
		"guide_rail":
			var red: Color = ModelStyle.gloss(Palette.color("red"))
			for e: float in [-1.0, 1.0]:
				var c3: Vector3 = xf * Vector3(0.0, ridge + 1.6, e * (over + 0.12))
				kit.torus(Transform3D(xf.basis * Basis(Vector3.RIGHT, PI * 0.5), c3), 1.4, 0.16, red, 16, 5)
				kit.cylinder(c3 - xf.basis.z * 0.05, c3 + xf.basis.z * 0.05, 0.35, 0.35, 8, gold, true, false)
				for k: int in 3:
					var ang: float = TAU * float(k) / 3.0 + PI * 0.5
					var tip: Vector3 = c3 + xf.basis.x * cos(ang) * 1.4 + xf.basis.y * sin(ang) * 1.4
					Shapes.beam(small, c3, tip, 0.09, red, xf.basis.z)
				for sx: float in [-1.0, 1.0]:
					kit.sphere(xf * Vector3(sx * 1.4, ridge + 0.35, e * (over + 0.1)), 0.2, glow, 6, 4, true)


## What a whole station has once, for its run of station pieces in track
## order: the control booth where the trains leave, one big sign over the
## middle and, when that end of the platform stands high, stairs down from it.
static func build_once(kit: MeshKit, small: MeshKit, run: Array[TrackSegment], look: Dictionary, world: World, idles: Array = []) -> void:
	if run.is_empty():
		return
	var first: Dictionary = _frame(run[run.size() - 1], look, world)
	if first.is_empty():
		return
	var train_col: Color = look["train_color"] as Color
	var support_col: Color = look["support"] as Color
	var fx: Transform3D = first["xf"]
	var half_len: float = first["half_len"]
	_booth(kit, small, fx, -(float(first["inner"]) + DECK_W * 0.5), -half_len + 1.2, train_col)
	# The sign over the middle of the whole run, along the middle piece.
	@warning_ignore("integer_division")
	var mid: Dictionary = _frame(run[run.size() / 2], look, world)
	if mid.is_empty():
		mid = first
	var a: Vector3 = run[0].frame_at(0.0).origin
	var b: Vector3 = run[run.size() - 1].frame_at(run[run.size() - 1].length).origin
	var at: Vector3 = (a + b) * 0.5
	var sty: String = Styles.of(look)
	if sty != "":
		var entry: Dictionary = _frame(run[0], look, world)
		if entry.is_empty():
			entry = first
		Styles.once(sty, kit, small, entry, first, mid, at, Vector2(a.x - b.x, a.z - b.z).length() * 0.5 + 0.5, look, idles)
		_stairs(kit, small, fx, float(first["inner"]), float(first["outer"]), half_len, float(first["bottom"]), ModelStyle.gloss(support_col))
		return
	var sxf: Transform3D = mid["xf"]
	sxf.origin = Vector3(at.x, sxf.origin.y, at.z)
	_sign(kit, small, sxf, float(mid["ridge"]), train_col, support_col)
	var run_over: float = Vector2(a.x - b.x, a.z - b.z).length() * 0.5 + 0.5
	_topper(kit, small, sxf, str(look.get("track", "")), float(mid["ridge"]), run_over, ModelStyle.gloss(Palette.color("white")), ModelStyle.metal(Palette.color("gold")), train_col)
	_stairs(kit, small, fx, float(first["inner"]), float(first["outer"]), half_len, float(first["bottom"]), ModelStyle.gloss(support_col))


## The frame of a station piece and its sizes: {"xf", "half_len", "inner",
## "outer", "ridge", "bottom" (the ground, in the frame), "hanging"}, or
## empty for a piece too short to have one. Matches build().
static func _frame(seg: TrackSegment, look: Dictionary, world: World) -> Dictionary:
	var lift: float = float(look.get("lift", 0.42))
	var f0: Transform3D = seg.frame_at(0.0)
	var f1: Transform3D = seg.frame_at(seg.length)
	var fwd: Vector3 = f1.origin - f0.origin
	fwd.y = 0.0
	if fwd.length() < 0.5:
		return {}
	var center: Vector3 = (f0.origin + f1.origin) * 0.5 + Vector3(0.0, lift, 0.0)
	var hanging: bool = Registry.hangs(look)
	var drop: float = 0.0
	if hanging:
		drop = lift + float(look.get("raise", 4.0)) - HANG_DECK
		center.y -= drop
	var ground: float = center.y - 1.4
	if world != null and world.width > 0:
		ground = minf(world.ground_at(f0.origin.x, f0.origin.z), world.ground_at(f1.origin.x, f1.origin.z)) - 0.25
	var inner: float = Registry.car_half_width(str(look.get("train", ""))) + 0.12
	var eave: float = drop + 1.35 if hanging else 3.3
	return {
		"xf": Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), center), "half_len": fwd.length() * 0.5,
		"inner": inner, "outer": inner + DECK_W, "ridge": eave + 1.2, "bottom": ground - center.y, "hanging": hanging,
	}


## A braced steel frame under a high platform, in the support color: columns
## under both edges of each deck in bays of about 4 m, beams under the decks
## and the track bed, and X braces on the outer faces in tiers of up to 4 m.
static func _legs(kit: MeshKit, small: MeshKit, xf: Transform3D, inner: float, outer: float, half_len: float, bottom: float, col: Color) -> void:
	var foot: Color = ModelStyle.matte(Palette.color("concrete"))
	var bays: int = maxi(1, int(round(half_len * 2.0 / 4.0)))
	var xs: Array[float] = [-(outer - 0.2), -(inner + 0.1), inner + 0.1, outer - 0.2]
	var zs: Array[float] = []
	for k: int in bays + 1:
		zs.append(lerpf(-half_len + 0.15, half_len - 0.15, float(k) / float(bays)))
	for z: float in zs:
		for x: float in xs:
			Shapes.beam(kit, xf * Vector3(x, bottom, z), xf * Vector3(x, -0.12, z), 0.1, col, xf.basis.z)
			_box(kit, xf, Vector3(x, bottom + 0.1, z), Vector3(0.22, 0.14, 0.22), foot)
		for s: float in [-1.0, 1.0]:
			Shapes.beam(kit, xf * Vector3(s * (inner + 0.02), -0.22, z), xf * Vector3(s * (outer - 0.08), -0.22, z), 0.09, col, xf.basis.y)
		Shapes.beam(kit, xf * Vector3(-(inner + 0.2), -1.06, z), xf * Vector3(inner + 0.2, -1.06, z), 0.09, col, xf.basis.y)
	var tiers: int = maxi(1, ceili((-0.3 - bottom) / 4.0))
	for s: float in [-1.0, 1.0]:
		var x: float = s * (outer - 0.2)
		Shapes.beam(kit, xf * Vector3(x, -0.22, -half_len), xf * Vector3(x, -0.22, half_len), 0.08, col, xf.basis.y)
		for k: int in bays:
			for t: int in tiers:
				var y0: float = lerpf(bottom + 0.25, -0.3, float(t) / float(tiers))
				var y1: float = lerpf(bottom + 0.25, -0.3, float(t + 1) / float(tiers))
				Shapes.beam(small, xf * Vector3(x, y0, zs[k]), xf * Vector3(x, y1, zs[k + 1]), 0.04, col, xf.basis.x)
				Shapes.beam(small, xf * Vector3(x, y1, zs[k]), xf * Vector3(x, y0, zs[k + 1]), 0.04, col, xf.basis.x)
				if t > 0:
					Shapes.beam(small, xf * Vector3(x, y0, zs[k]), xf * Vector3(x, y0, zs[k + 1]), 0.05, col, xf.basis.y)


## A brick base with arches under a low platform: piers, an arch in each bay
## with a dark recess behind it, and a band at the top. Too low for arches,
## it is a plain brick plinth.
static func _brick_base(kit: MeshKit, xf: Transform3D, inner: float, outer: float, half_len: float, bottom: float) -> void:
	var brick: Color = ModelStyle.matte(Palette.color("rust"))
	var dark: Color = ModelStyle.matte(Palette.shade(Palette.color("rust_dark"), 0.7))
	var top: float = -0.1
	var h: float = top - bottom
	var depth: float = 0.36
	for s: float in [-1.0, 1.0]:
		var mid_x: float = s * (inner + outer) * 0.5
		if h < 0.75:
			_box(kit, xf, Vector3(mid_x, (top + bottom) * 0.5, 0.0), Vector3(DECK_W * 0.5 - 0.04, h * 0.5, half_len - 0.02), brick)
			continue
		# The core, dark where the arches open onto it.
		var core_w: float = DECK_W - 0.04 - depth
		_box(kit, xf, Vector3(s * (inner + 0.02 + core_w * 0.5), (top + bottom) * 0.5, 0.0), Vector3(core_w * 0.5, h * 0.5, half_len - 0.02), dark)
		var face_x: float = s * (outer - 0.04)
		var back_x: float = s * (outer - 0.04 - depth)
		var px: float = (face_x + back_x) * 0.5
		var band: float = 0.18
		_box(kit, xf, Vector3(px, top - band * 0.5, 0.0), Vector3(depth * 0.5, band * 0.5, half_len - 0.02), brick)
		var arches: int = maxi(1, int(round(half_len * 2.0 / 1.5)))
		var pw: float = 0.3
		for i: int in arches + 1:
			var z: float = lerpf(-half_len + 0.02, half_len - 0.02, float(i) / float(arches))
			var z0: float = maxf(z - pw * 0.5, -half_len + 0.02)
			var z1: float = minf(z + pw * 0.5, half_len - 0.02)
			_box(kit, xf, Vector3(px, (top - band + bottom) * 0.5, (z0 + z1) * 0.5), Vector3(depth * 0.5, (h - band) * 0.5, (z1 - z0) * 0.5), brick)
		var arch_top: float = top - band
		var out_n: Vector3 = xf.basis.x * s
		for i: int in arches:
			var za: float = lerpf(-half_len + 0.02, half_len - 0.02, float(i) / float(arches)) + pw * 0.5
			var zb: float = lerpf(-half_len + 0.02, half_len - 0.02, float(i + 1) / float(arches)) - pw * 0.5
			var half_span: float = (zb - za) * 0.5
			var zc: float = (za + zb) * 0.5
			var rise: float = minf(half_span, (h - band) * 0.55)
			var spring: float = arch_top - rise
			var n: int = 6
			for j: int in n:
				var a0: float = PI * float(j) / float(n)
				var a1: float = PI * float(j + 1) / float(n)
				var p0: Vector2 = Vector2(zc - cos(a0) * half_span, spring + sin(a0) * rise)
				var p1: Vector2 = Vector2(zc - cos(a1) * half_span, spring + sin(a1) * rise)
				# The face above the curve, then the arch's underside.
				kit.quad_flat(xf * Vector3(face_x, p0.y, p0.x), xf * Vector3(face_x, p1.y, p1.x), xf * Vector3(face_x, arch_top, p1.x), xf * Vector3(face_x, arch_top, p0.x), brick, out_n)
				var mid: Vector2 = (p0 + p1) * 0.5
				var down: Vector3 = xf.basis * Vector3(0.0, spring - mid.y, zc - mid.x).normalized()
				kit.quad_flat(xf * Vector3(face_x, p0.y, p0.x), xf * Vector3(back_x, p0.y, p0.x), xf * Vector3(back_x, p1.y, p1.x), xf * Vector3(face_x, p1.y, p1.x), brick, down)


## Stairs down from the end of a platform where the trains leave (-z), on
## its right side, past the end of the deck, beside the track running on: one flight when it
## is low, a small open tower of flights going back and forth when it is high.
static func _stairs(kit: MeshKit, small: MeshKit, xf: Transform3D, inner: float, outer: float, half_len: float, bottom: float, col: Color) -> void:
	var h: float = 0.06 - bottom
	if h < 0.35:
		return
	var tread: Color = ModelStyle.matte(Palette.color("paving"))
	var rail: Color = ModelStyle.gloss(Palette.color("white"))
	var x0: float = inner + 0.35
	var x1: float = outer - 0.3
	var z_end: float = -half_len
	if h <= HIGH_DECK:
		var steps: int = ceili(h / 0.2)
		var rise: float = h / float(steps)
		for k: int in steps:
			var y: float = 0.06 - rise * float(k + 1)
			var z: float = z_end - 0.3 * float(k) - 0.15
			_box(kit, xf, Vector3((x0 + x1) * 0.5, (y + bottom) * 0.5, z), Vector3((x1 - x0) * 0.5, (y - bottom) * 0.5, 0.15), tread)
		for x: float in [x0, x1]:
			var a: Vector3 = xf * Vector3(x, 1.0, z_end)
			var b: Vector3 = xf * Vector3(x, 1.0 - h, z_end - 0.3 * float(steps))
			Shapes.beam(small, a, b, 0.03, rail, xf.basis.y)
			Shapes.beam(small, b, b - Vector3(0.0, 0.95, 0.0), 0.025, rail, xf.basis.z)
		return
	# A tower of flights going back and forth in two lanes.
	var near_z: float = z_end - 0.7
	var far_z: float = z_end - 2.6
	var flights: int = ceili(h / 1.4)
	var rise_f: float = h / float(flights)
	var xm: float = (x0 + x1) * 0.5
	var lanes: Array[Vector2] = [Vector2(xm + 0.02, x1), Vector2(x0, xm - 0.02)]
	_box(kit, xf, Vector3(xm, 0.0, (z_end + near_z) * 0.5), Vector3((x1 - x0) * 0.5, 0.05, (z_end - near_z) * 0.5), tread)
	for f: int in flights:
		var y_top: float = 0.06 - rise_f * float(f)
		var lane: Vector2 = lanes[f % 2]
		var from_z: float = near_z if f % 2 == 0 else far_z
		var to_z: float = far_z if f % 2 == 0 else near_z
		var steps: int = 7
		for k: int in steps:
			var t: float = (float(k) + 0.5) / float(steps)
			var y: float = y_top - rise_f * (float(k) + 1.0) / float(steps)
			_box(kit, xf, Vector3((lane.x + lane.y) * 0.5, y, lerpf(from_z, to_z, t)), Vector3((lane.y - lane.x) * 0.5, 0.04, absf(to_z - from_z) / float(steps) * 0.5), tread)
		# The landing at the bottom of this flight.
		var land_z: float = (to_z + (far_z - 0.6 if f % 2 == 0 else z_end)) * 0.5
		var land_y: float = y_top - rise_f
		if f < flights - 1:
			_box(kit, xf, Vector3(xm, land_y, land_z), Vector3((x1 - x0) * 0.5, 0.05, 0.3), tread)
	# Corner posts, a top rail and braces.
	var zs: Array[float] = [z_end - 0.05, far_z - 0.6]
	for x: float in [x0 - 0.05, x1 + 0.05]:
		for z: float in zs:
			Shapes.beam(kit, xf * Vector3(x, bottom, z), xf * Vector3(x, 1.0, z), 0.07, col, xf.basis.z)
		Shapes.beam(small, xf * Vector3(x, 1.0, zs[0]), xf * Vector3(x, 1.0, zs[1]), 0.04, rail, xf.basis.y)
	var tiers: int = maxi(1, ceili(h / 3.0))
	for t: int in tiers:
		var y0: float = lerpf(bottom + 0.2, 0.0, float(t) / float(tiers))
		var y1: float = lerpf(bottom + 0.2, 0.0, float(t + 1) / float(tiers))
		var x: float = x1 + 0.05
		Shapes.beam(small, xf * Vector3(x, y0, zs[0]), xf * Vector3(x, y1, zs[1]), 0.035, col, xf.basis.x)
		Shapes.beam(small, xf * Vector3(x, y1, zs[0]), xf * Vector3(x, y0, zs[1]), 0.035, col, xf.basis.x)


## The station as seen from far away: one deck block, a roof in three
## stripes, the gables and the sign disc. About 60 triangles.
static func build_far(kit: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var lift: float = float(look.get("lift", 0.42))
	var f0: Transform3D = seg.frame_at(0.0)
	var f1: Transform3D = seg.frame_at(seg.length)
	var fwd: Vector3 = f1.origin - f0.origin
	fwd.y = 0.0
	if fwd.length() < 0.5:
		return
	var half_len: float = fwd.length() * 0.5
	var basis: Basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	var center: Vector3 = (f0.origin + f1.origin) * 0.5 + Vector3(0.0, lift, 0.0)
	var hanging: bool = Registry.hangs(look)
	var drop: float = 0.0
	if hanging:
		drop = lift + float(look.get("raise", 4.0)) - HANG_DECK
		center.y -= drop
	var xf: Transform3D = Transform3D(basis, center)
	var inner: float = Registry.car_half_width(str(look.get("train", ""))) + 0.12
	var outer: float = inner + DECK_W
	var ground: float = center.y - 1.4
	if world != null and world.width > 0:
		ground = minf(world.ground_at(f0.origin.x, f0.origin.z), world.ground_at(f1.origin.x, f1.origin.z)) - 0.25
	var deck: Color = ModelStyle.matte(Palette.color("paving"))
	var train_col: Color = look["train_color"] as Color
	var rail_col: Color = look["rail"] as Color
	var stripe: Color = rail_col
	for c: Color in [rail_col, train_col, look["support"] as Color, Palette.color("red")]:
		if c.get_luminance() < 0.62:
			stripe = c
			break
	var bottom: float = minf(-0.1, ground - center.y)
	var slab: float = -0.3 if bottom < -0.1 - HIGH_DECK else bottom
	for s: float in [-1.0, 1.0]:
		var mid_x: float = s * (inner + outer) * 0.5
		_box(kit, xf, Vector3(mid_x, (slab + 0.06) * 0.5, 0.0), Vector3(DECK_W * 0.5, (0.06 - slab) * 0.5, half_len), deck)
	var eave: float = drop + 1.35 if hanging else 3.3
	var ridge: float = eave + 1.2
	var roof_w: float = outer + 0.45
	var over: float = half_len + 0.5
	var sty: String = Styles.of(look)
	var hall: bool = sty == ""
	if not hall:
		Styles.far(sty, kit, {"xf": xf, "half_len": half_len, "inner": inner, "outer": outer, "eave": eave, "ridge": ridge, "roof_w": roof_w, "over": over, "bottom": bottom, "var": 0}, look)
	var cols: Array[Color] = [ModelStyle.gloss(stripe), ModelStyle.gloss(Palette.color("white")), ModelStyle.gloss(stripe)]
	for k: int in (3 if hall else 0):
		var z0: float = lerpf(-over, over, float(k) / 3.0)
		var z1: float = lerpf(-over, over, float(k + 1) / 3.0)
		for s: float in [-1.0, 1.0]:
			var n: Vector3 = basis * Vector3(s * (ridge - eave), roof_w, 0.0).normalized()
			kit.quad_flat(xf * Vector3(0.0, ridge, z0), xf * Vector3(0.0, ridge, z1), xf * Vector3(s * roof_w, eave, z1), xf * Vector3(s * roof_w, eave, z0), cols[k], n)
	# Walls under the eaves stand in for the posts.
	for s: float in ([-1.0, 1.0] if hall else []):
		_box(kit, xf, Vector3(s * (outer - 0.3), eave * 0.5, 0.0), Vector3(0.08, eave * 0.5, half_len - 0.3), ModelStyle.gloss(Palette.color("white")))
	var gable: Color = ModelStyle.gloss(train_col)
	for e: float in ([-1.0, 1.0] if hall else []):
		var p: Vector3 = xf * Vector3(0.0, ridge, e * over)
		var l: Vector3 = xf * Vector3(-roof_w, eave, e * over)
		var r: Vector3 = xf * Vector3(roof_w, eave, e * over)
		kit.tri_flat(p, l, r, gable, basis.z * e)
		kit.tri_flat(p, l, r, gable, -basis.z * e)
	# Far out the frame under a high platform shows as its outer columns.
	if bottom < -0.1 - HIGH_DECK:
		var col: Color = ModelStyle.gloss(look["support"] as Color)
		for k: int in maxi(1, int(round(half_len * 2.0 / 4.0))) + 1:
			var z: float = lerpf(-half_len + 0.15, half_len - 0.15, float(k) / float(maxi(1, int(round(half_len * 2.0 / 4.0)))))
			for s: float in [-1.0, 1.0]:
				_box(kit, xf, Vector3(s * (outer - 0.2), (bottom - 0.1) * 0.5, z), Vector3(0.12, (-0.1 - bottom) * 0.5, 0.12), col)


## The sign disc of a whole station seen from far away, over the middle of
## its run of pieces.
static func build_far_sign(kit: MeshKit, run: Array[TrackSegment], look: Dictionary, world: World) -> void:
	if run.is_empty():
		return
	@warning_ignore("integer_division")
	var mid: Dictionary = _frame(run[run.size() / 2], look, world)
	if mid.is_empty():
		return
	var a: Vector3 = run[0].frame_at(0.0).origin
	var b: Vector3 = run[run.size() - 1].frame_at(run[run.size() - 1].length).origin
	var xf: Transform3D = mid["xf"]
	var right: Vector3 = xf.basis.x
	var c: Vector3 = Vector3((a.x + b.x) * 0.5, xf.origin.y + float(mid["ridge"]) + 1.9, (a.z + b.z) * 0.5)
	var sty: String = Styles.of(look)
	if sty != "":
		Styles.far_sign(sty, kit, mid, c, look)
		return
	kit.cylinder(c - right * 0.12, c + right * 0.12, 1.45, 1.45, 8, ModelStyle.metal(Palette.color("gold")), true, false)


## A hanging type's decks stand this far over its platform.
const HANG_DECK: float = 0.5


## A checkered start line across the track.
static func _start_line(kit: MeshKit, xf: Transform3D, z: float, half_w: float) -> void:
	var n: int = 10
	var size: float = half_w * 2.0 / float(n)
	for row: int in 2:
		for i: int in n:
			var col: Color = ModelStyle.gloss(Palette.color("white" if (i + row) % 2 == 0 else "navy"))
			_box(kit, xf, Vector3(-half_w + size * (float(i) + 0.5), 0.015, z + size * (float(row) - 0.5)), Vector3(size * 0.5, 0.01, size * 0.5), col)


## The front of the story ride's show building, where the cars leave the
## station: a painted wall with an arch, a big moon and stars over it, and a
## round tower with a striped cone roof at each corner.
static func _facade(kit: MeshKit, small: MeshKit, xf: Transform3D, z: float, outer: float, look: Dictionary) -> void:
	var wall: Color = ModelStyle.gloss(look["rail"] as Color)
	var trim: Color = ModelStyle.metal(look["support"] as Color)
	var dark: Color = ModelStyle.matte(Palette.shade(Palette.color("navy"), 0.6))
	var w: float = outer + 0.3
	var open_w: float = 1.6
	var open_h: float = 2.9
	var top: float = 6.0
	_box(kit, xf, Vector3(-(w + open_w) * 0.5, top * 0.5 - 0.3, z), Vector3((w - open_w) * 0.5, top * 0.5 + 0.3, 0.25), wall)
	_box(kit, xf, Vector3((w + open_w) * 0.5, top * 0.5 - 0.3, z), Vector3((w - open_w) * 0.5, top * 0.5 + 0.3, 0.25), wall)
	_box(kit, xf, Vector3(0.0, (open_h + top) * 0.5, z), Vector3(open_w, (top - open_h) * 0.5, 0.25), wall)
	# The doorway and its gold arch. It is open, lined in dark paint, so the
	# front rider looks through it into the show and the car never passes
	# through a wall.
	for s: float in [-1.0, 1.0]:
		_box(small, xf, Vector3(s * (open_w - 0.06), open_h * 0.5, z + 0.05), Vector3(0.06, open_h * 0.5, 0.3), dark)
	_box(small, xf, Vector3(0.0, open_h - 0.06, z + 0.05), Vector3(open_w, 0.06, 0.3), dark)
	for k: int in 9:
		var a: float = PI * float(k) / 8.0
		_box(small, xf, Vector3(cos(a) * (open_w + 0.1), open_h - 0.3 + sin(a) * 0.6, z - 0.27), Vector3(0.14, 0.14, 0.04), trim)
	_box(kit, xf, Vector3(0.0, top + 0.05, z), Vector3(w + 0.1, 0.12, 0.32), trim)
	# A big moon and three stars over the arch, facing the way in.
	var face: Basis = xf.basis * Basis(Vector3.UP, PI)
	var moon: Vector3 = xf * Vector3(0.0, 4.6, z - 0.27)
	kit.cylinder(moon, moon - xf.basis.z * 0.06, 0.85, 0.85, 14, ModelStyle.gloss(Palette.color("sun")), true, false)
	kit.cylinder(moon + xf.basis.x * 0.32 + xf.basis.y * 0.18 - xf.basis.z * 0.06, moon + xf.basis.x * 0.32 + xf.basis.y * 0.18 - xf.basis.z * 0.08, 0.7, 0.7, 14, wall, true, false)
	for k: int in 3:
		var p: Vector3 = Vector3(-2.2 + 2.2 * float(k), 3.6 + 0.5 * float(k % 2), z - 0.28)
		_star(kit, Transform3D(face, xf * p), 0.32, ModelStyle.glow(Palette.color("bulb")), 1.0)
	# Towers at both corners.
	for s: float in [-1.0, 1.0]:
		var base: Vector3 = xf * Vector3(s * (w + 0.2), -0.3, z)
		kit.cylinder(base, base + Vector3(0.0, top + 1.2, 0.0), 1.0, 0.95, 10, wall, false)
		var roof_at: Vector3 = base + Vector3(0.0, top + 1.2, 0.0)
		var stripes: PackedColorArray = PackedColorArray([trim, ModelStyle.gloss(Palette.color("white"))])
		kit.lathe(Transform3D(Basis.IDENTITY, roof_at), PackedVector2Array([Vector2(1.25, 0.0), Vector2(0.0, 2.4)]), 10, trim, false, 0.0, stripes)
		Shapes.beam(small, roof_at + Vector3(0.0, 2.3, 0.0), roof_at + Vector3(0.0, 3.1, 0.0), 0.03, trim, xf.basis.x)
		var flag: Color = ModelStyle.gloss(Palette.color("yellow"))
		var fa: Vector3 = roof_at + Vector3(0.0, 3.1, 0.0)
		var fb: Vector3 = roof_at + Vector3(0.0, 2.75, 0.0)
		var fc: Vector3 = fa.lerp(fb, 0.5) + xf.basis.x * 0.6
		kit.tri_flat(fa, fb, fc, flag, xf.basis.z)
		kit.tri_flat(fa, fb, fc, flag, -xf.basis.z)
		for k: int in 2:
			var wy: float = 2.0 + 2.0 * float(k)
			kit.box(Transform3D(xf.basis, base + Vector3(0.0, wy, 0.0) - xf.basis.z * 0.97), Vector3(0.22, 0.4, 0.05), ModelStyle.glow(Palette.color("bulb")), 0.0)


static func _box(kit: MeshKit, xf: Transform3D, at: Vector3, half: Vector3, col: Color, r: float = 0.0) -> void:
	kit.box(xf * Transform3D(Basis.IDENTITY, at), half, col, r)


## A small control booth on the deck: white walls, a band of windows, a
## colored roof with a beacon.
static func _booth(kit: MeshKit, small: MeshKit, xf: Transform3D, x: float, z: float, col: Color) -> void:
	var white: Color = ModelStyle.gloss(Palette.color("warm_white"))
	var glass: Color = ModelStyle.glass(Palette.color("glass"))
	var roof: Color = ModelStyle.gloss(col)
	_box(kit, xf, Vector3(x, 0.6, z), Vector3(0.75, 0.55, 0.65), white, -1.0)
	_box(kit, xf, Vector3(x, 1.45, z), Vector3(0.72, 0.32, 0.62), glass)
	_box(kit, xf, Vector3(x, 1.86, z), Vector3(0.75, 0.1, 0.65), white)
	_box(kit, xf, Vector3(x, 2.04, z), Vector3(0.92, 0.09, 0.82), roof, -1.0)
	_box(small, xf, Vector3(x, 2.25, z), Vector3(0.1, 0.12, 0.1), ModelStyle.glow(Palette.color("red")))
	# A control desk inside the window.
	_box(small, xf, Vector3(x + 0.3, 1.05, z), Vector3(0.2, 0.05, 0.4), ModelStyle.gloss(Palette.color("navy")))


## A round sign above the ridge: a colored disc on a gold rim, a white star
## on both faces and bulbs around the edge.
static func _sign(kit: MeshKit, small: MeshKit, xf: Transform3D, ridge: float, col: Color, second: Color) -> void:
	var r: float = 1.35
	var cy: float = ridge + 0.55 + r
	var gold: Color = ModelStyle.metal(Palette.color("gold"))
	# The star shows against the disc: white, or navy on a light disc.
	var white: Color = ModelStyle.gloss(Palette.color("navy" if col.get_luminance() > 0.6 else "white"))
	var right: Vector3 = xf.basis.x
	var c: Vector3 = xf * Vector3(0.0, cy, 0.0)
	for s: float in [-0.55, 0.55]:
		Shapes.beam(kit, xf * Vector3(0.0, ridge, s), xf * Vector3(0.0, cy - r * 0.6, s), 0.06, gold, right)
	kit.cylinder(c - right * 0.12, c + right * 0.12, r, r, 18, ModelStyle.gloss(col), true, false)
	kit.cylinder(c - right * 0.08, c + right * 0.08, r + 0.16, r + 0.16, 18, gold, true, false)
	# A big white star on both faces.
	for s: float in [-1.0, 1.0]:
		var face: Basis = Basis(xf.basis.z * s, Vector3.UP, right * s)
		_star(kit, Transform3D(face, c + right * s * 0.13), 0.9, white, 1.0)
	var bulbs: int = 14
	for k: int in bulbs:
		var a: float = TAU * float(k) / float(bulbs)
		var p: Vector3 = c + Vector3.UP * cos(a) * (r + 0.2) + xf.basis.z * sin(a) * (r + 0.2)
		small.box(Transform3D(xf.basis, p), Vector3(0.07, 0.07, 0.07), ModelStyle.glow(Palette.color("bulb")), 0.0)


## A flat five point star facing along z (dir picks the face side).
static func _star(kit: MeshKit, xf: Transform3D, r: float, col: Color, dir: float) -> void:
	var c: Vector3 = xf.origin
	for i: int in 5:
		var a0: float = TAU * float(i) / 5.0
		var a1: float = a0 + TAU / 10.0
		var a2: float = a0 - TAU / 10.0
		var tip: Vector3 = xf * Vector3(sin(a0) * r, cos(a0) * r, 0.0)
		var l: Vector3 = xf * Vector3(sin(a1) * r * 0.42, cos(a1) * r * 0.42, 0.0)
		var rr: Vector3 = xf * Vector3(sin(a2) * r * 0.42, cos(a2) * r * 0.42, 0.0)
		kit.tri_flat(tip, l, c, col, xf.basis.z * dir)
		kit.tri_flat(tip, rr, c, col, xf.basis.z * dir)
