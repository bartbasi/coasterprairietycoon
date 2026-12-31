# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Shared helpers of ride pack H (propeller, double_blast, whirlwind_tower,
## crossfire, ice_breaker, nova_wheel). Pure mesh code.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


## Marks the colors of a finished kit as the four paint slots (Main, Second,
## Trim, Base). A slot with alpha 0 is left out. Call it last.
static func paint(kit: MeshKit, own: Array[Color]) -> void:
	for slot: int in mini(own.size(), 4):
		if own[slot].a > 0.0:
			kit.paint_color(slot, own[slot])


## A square tapering lattice tower from base (its floor center) up by h. The
## legs change color panel by panel, with a diagonal in each face of each
## panel and a thin ring at every level.
static func lattice(kit: MeshKit, base: Vector3, h: float, half0: float, half1: float, panels: int, leg_a: Color, leg_b: Color, brace: Color, ring: Color, leg_r: float = 0.2) -> void:
	for i: int in panels:
		var t0: float = float(i) / float(panels)
		var t1: float = float(i + 1) / float(panels)
		var h0: float = lerpf(half0, half1, t0)
		var h1: float = lerpf(half0, half1, t1)
		var y0: float = base.y + h * t0
		var y1: float = base.y + h * t1
		var col: Color = leg_a if i % 2 == 0 else leg_b
		var r0: float = leg_r * (1.0 - 0.35 * t0)
		var r1: float = leg_r * (1.0 - 0.35 * t1)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				U.tube(kit, Vector3(base.x + sx * h0, y0, base.z + sz * h0), Vector3(base.x + sx * h1, y1, base.z + sz * h1), r0, r1, col, 5, false)
		var flip: bool = i % 2 == 1
		for f: int in 4:
			var ax: Vector3 = Vector3.RIGHT if f % 2 == 0 else Vector3.BACK
			var nrm: Vector3 = Vector3.BACK if f % 2 == 0 else Vector3.RIGHT
			var sgn: float = 1.0 if f < 2 else -1.0
			var lo: Vector3 = base + nrm * sgn * h0 + ax * (h0 if not flip else -h0)
			var hi: Vector3 = base + nrm * sgn * h1 + ax * (-h1 if not flip else h1)
			lo.y = y0
			hi.y = y1
			U.tube(kit, lo, hi, r1 * 0.5, r1 * 0.5, brace, 4, false)
	for i2: int in panels + 1:
		var t: float = float(i2) / float(panels)
		var hh: float = lerpf(half0, half1, t)
		var y: float = base.y + h * t
		var c0: Vector3 = Vector3(base.x - hh, y, base.z - hh)
		var c1: Vector3 = Vector3(base.x + hh, y, base.z - hh)
		var c2: Vector3 = Vector3(base.x + hh, y, base.z + hh)
		var c3: Vector3 = Vector3(base.x - hh, y, base.z + hh)
		U.tube(kit, c0, c1, 0.07, 0.07, ring, 4, false)
		U.tube(kit, c1, c2, 0.07, 0.07, ring, 4, false)
		U.tube(kit, c2, c3, 0.07, 0.07, ring, 4, false)
		U.tube(kit, c3, c0, 0.07, 0.07, ring, 4, false)


## A flat A in the plane of constant z through apex: two legs from feet at
## apex.x +- foot_dx on the deck, white bands, two cross bars and bulbs.
static func aframe(kit: MeshKit, apex: Vector3, deck_y: float, foot_dx: float, r: float, leg: Color, band: Color, bar: Color, bulb_cols: Array[Color], bulb_r: float = 0.11) -> void:
	for sx: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(apex.x + sx * foot_dx, deck_y, apex.z)
		U.tube(kit, foot, apex, r, r * 0.62, leg, 6, true)
		for t: float in [0.16, 0.5, 0.82]:
			U.tube(kit, foot.lerp(apex, t), foot.lerp(apex, t + 0.045), r * (1.0 - 0.38 * t) * 1.18, r * (1.0 - 0.38 * (t + 0.045)) * 1.18, band, 6, true)
		U.ball(kit, foot + Vector3(0.0, 0.1, 0.0), r * 1.5, band, 8, 4, Vector3(1.0, 0.5, 1.0))
		for k: int in 7:
			var tt: float = 0.1 + 0.8 * float(k) / 6.0
			var side: float = 1.0 if k % 2 == 0 else -1.0
			U.bulb(kit, foot.lerp(apex, tt) + Vector3(0.0, 0.0, side * (r * (1.0 - 0.38 * tt) + 0.06)), bulb_r, bulb_cols[k % bulb_cols.size()])
	for t2: float in [0.3, 0.62]:
		var a: Vector3 = Vector3(apex.x - foot_dx * (1.0 - t2), deck_y + (apex.y - deck_y) * t2, apex.z)
		var b: Vector3 = Vector3(apex.x + foot_dx * (1.0 - t2), deck_y + (apex.y - deck_y) * t2, apex.z)
		U.tube(kit, a, b, r * 0.4, r * 0.4, bar, 6, true)


## A flame outline (x, y) leaning a little, w wide and h high, tip up.
static func flame_outline(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.12 * w, h), Vector2(0.28 * w, 0.72 * h), Vector2(0.52 * w, 0.46 * h),
		Vector2(0.5 * w, 0.18 * h), Vector2(0.28 * w, 0.02 * h), Vector2(-0.28 * w, 0.02 * h),
		Vector2(-0.5 * w, 0.2 * h), Vector2(-0.42 * w, 0.46 * h), Vector2(-0.2 * w, 0.58 * h),
		Vector2(-0.18 * w, 0.8 * h)])


## A lightning bolt outline (x, y), unit height 2 centered on the origin.
static func bolt_outline(s: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([
		Vector2(0.3, 1.0), Vector2(-0.5, 0.05), Vector2(-0.06, 0.05), Vector2(-0.34, -1.0),
		Vector2(0.52, 0.12), Vector2(0.08, 0.12)])
	for i: int in out.size():
		out[i] *= s
	return out


## A six sided crystal standing on base, leaning along lean (a vector added at
## the tip), r wide, h high. Faceted, so it catches the light in planes.
static func crystal(kit: MeshKit, base: Vector3, h: float, r: float, col: Color, lean: Vector3 = Vector3.ZERO, sides: int = 6) -> void:
	var tip: Vector3 = base + Vector3(0.0, h, 0.0) + lean
	var tilt: Transform3D = MeshKit.frame_between(base, tip)
	var len: float = base.distance_to(tip)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r * 1.08, len * 0.66), Vector2(0.0, len)])
	kit.lathe(tilt, prof, sides, col, false)


## A seat on a ride that turns riders over: the bucket seat of the shared
## helpers with a lap bar and two shoulder pads, kept thin.
static func seat(kit: MeshKit, xf: Transform3D, col: Color, bar: Color, width: float = 0.5, hoop: bool = false) -> void:
	U.seat(kit, xf, col, bar, width, true)
	if hoop:
		for sx2: float in [-1.0, 1.0]:
			U.tube(kit, xf * Vector3(sx2 * width * 0.5, 0.3, 0.3), xf * Vector3(sx2 * width * 0.5, 1.12, 0.24), 0.035, 0.035, bar, 4, false)
		U.tube(kit, xf * Vector3(-width * 0.5, 1.12, 0.24), xf * Vector3(width * 0.5, 1.12, 0.24), 0.04, 0.04, bar, 4, false)
	for sx: float in [-1.0, 1.0]:
		U.bx(kit, xf * Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(sx * (width * 0.5 - 0.04), 0.52, 0.2)), Vector3(0.04, 0.05, 0.12), bar)


## A rider seat anchor looking along out (flat), at p.
static func seat_at(p: Vector3, out: Vector3) -> Transform3D:
	return Transform3D(ContentUtil.yaw_forward(out), p)


## A dish of fire: a bowl on a post with glowing flame cones.
static func flame_bowl(kit: MeshKit, base: Vector3, h: float, bowl: Color, post: Color, outer: Color, inner: Color) -> void:
	U.tube(kit, base, base + Vector3(0.0, h, 0.0), 0.26, 0.2, post, 8, true)
	U.tube(kit, base + Vector3(0.0, h * 0.45, 0.0), base + Vector3(0.0, h * 0.5, 0.0), 0.42, 0.42, bowl, 8, true)
	kit.lathe(Transform3D(Basis.IDENTITY, base + Vector3(0.0, h, 0.0)), PackedVector2Array([Vector2(0.1, -0.12), Vector2(0.4, 0.0), Vector2(0.62, 0.34), Vector2(0.55, 0.38), Vector2(0.0, 0.18)]), 10, bowl, true)
	var top: Vector3 = base + Vector3(0.0, h + 0.28, 0.0)
	kit.cylinder(top, top + Vector3(0.0, 1.5, 0.0), 0.42, 0.0, 6, outer, false, true)
	kit.cylinder(top + Vector3(0.18, 0.0, 0.0), top + Vector3(0.36, 1.0, 0.0), 0.26, 0.0, 5, outer, false, true)
	kit.cylinder(top + Vector3(-0.2, 0.0, 0.1), top + Vector3(-0.38, 0.9, 0.0), 0.24, 0.0, 5, outer, false, true)
	kit.cylinder(top, top + Vector3(0.0, 0.95, 0.0), 0.24, 0.0, 5, inner, false, true)


## A rectangular ground with levels: a low slab, a raised top inside a rim of
## uneven stones, glowing cracks across the top and a gap in the rim at the
## front (+Z). Returns the height of the top.
static func stone_base(kit: MeshKit, hx: float, hz: float, stone: Color, top: Color, rim: Color, crack: Color, seed_value: int, top2: Color = Color(0, 0, 0, 0), crack2: Color = Color(0, 0, 0, 0)) -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var split: bool = top2.a > 0.0
	kit.block(Vector3(-hx, 0.0, -hz), Vector3(hx, 0.45, hz), stone, 0.14, 1)
	if split:
		kit.block(Vector3(-hx + 0.9, 0.45, -hz + 0.9), Vector3(0.0, 0.8, hz - 0.9), top, 0.06, 1)
		kit.block(Vector3(0.0, 0.45, -hz + 0.9), Vector3(hx - 0.9, 0.8, hz - 0.9), top2, 0.06, 1)
	else:
		kit.block(Vector3(-hx + 0.9, 0.45, -hz + 0.9), Vector3(hx - 0.9, 0.8, hz - 0.9), top, 0.1, 1)
	var edges: Array[Array] = [[-1, -1, 1, -1], [-1, 1, 1, 1], [-1, -1, -1, 1], [1, -1, 1, 1]]
	for e: Array in edges:
		var a: Vector3 = Vector3(float(e[0]) * (hx - 0.45), 0.0, float(e[1]) * (hz - 0.45))
		var b: Vector3 = Vector3(float(e[2]) * (hx - 0.45), 0.0, float(e[3]) * (hz - 0.45))
		var len: float = a.distance_to(b)
		var n: int = maxi(3, int(len / 1.5))
		for i: int in n:
			var t: float = (float(i) + 0.5) / float(n)
			var p: Vector3 = a.lerp(b, t)
			if p.z > hz - 1.0 and absf(p.x) < 1.6:
				continue
			var w: float = len / float(n) * 0.5 - 0.05
			var h: float = 0.35 + rng.randf() * 0.5
			var along: Vector3 = (b - a).normalized()
			var yaw: Basis = Basis(Vector3.UP, atan2(-along.z, along.x))
			kit.box(Transform3D(yaw, Vector3(p.x, 0.8 + h * 0.5, p.z)), Vector3(w, h * 0.5, 0.42), rim if i % 3 != 1 else stone, 0.0)
	# Cracks: short glowing strips laid end to end in a wandering line.
	for line: int in 6:
		var pos: Vector3 = Vector3(rng.randf_range(-hx * 0.7, hx * 0.7), 0.82, rng.randf_range(-hz * 0.5, hz * 0.5))
		var ang: float = rng.randf() * TAU
		for s: int in 6:
			var len2: float = 0.9 + rng.randf() * 0.8
			var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			var mid: Vector3 = pos + dir * len2 * 0.5
			if absf(mid.x) < hx - 1.6 and absf(mid.z) < hz - 1.6:
				kit.box(Transform3D(Basis(Vector3.UP, -ang), mid), Vector3(len2 * 0.5, 0.02, 0.15), crack2 if (split and mid.x > 0.0) else crack, 0.0)
			pos += dir * len2
			ang += rng.randf_range(-0.7, 0.7)
	return 0.8


## A round hill in terraces with a rim of uneven stones all round (a gap at
## the front, +Z). Returns the height of the top.
static func mound(kit: MeshKit, r: float, wall: Color, top: Color, rim: Color, crack: Color, seed_value: int, rim_scale: float = 1.0, rim_inset: float = 1.2, front_gap: float = 0.2, broken: float = 0.0) -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r - 0.15, 0.55), Vector2(r - 0.9, 0.55)]), 20, wall, true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r - 0.9, 0.55), Vector2(r - 1.0, 0.85), Vector2(r - 1.9, 0.9), Vector2(0.0, 0.9)]), 20, top, true)
	var n: int = int(r * 2.6)
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < front_gap:
			continue
		var h: float = (0.4 + rng.randf() * 0.7) * rim_scale
		if broken > 0.0 and rng.randf() < broken:
			h *= 0.3
		var p: Vector3 = Vector3(cos(a) * (r - rim_inset), 0.9 + h * 0.5, sin(a) * (r - rim_inset))
		kit.box(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), p), Vector3(0.55, h * 0.5, 0.35 + rng.randf() * 0.15), rim if i % 3 != 1 else wall, 0.12)
	for k: int in 14:
		var a2: float = rng.randf() * TAU
		var rr: float = rng.randf_range(2.0, r - 3.0)
		var dir: Vector3 = Vector3(cos(a2 + 1.5), 0.0, sin(a2 + 1.5))
		kit.box(Transform3D(Basis(Vector3.UP, -(a2 + 1.5)), Vector3(cos(a2) * rr, 0.92, sin(a2) * rr)), Vector3(0.7 + rng.randf() * 0.6, 0.015, 0.08), crack, 0.0)
		var _d: Vector3 = dir
	return 0.9
