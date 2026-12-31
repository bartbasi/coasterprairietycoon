# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers for the thrill ride models: colors with a finish, round shapes,
## bulbs, railings, stairs, flags, bunting and the detailed ride bases. Colors
## are written here as hex from docs/art/DIRECTION.md so the rides do not depend
## on the palette keys. Every color a helper takes already carries its finish.

const RED: String = "#F0353F"
const CORAL: String = "#FF6B57"
const ORANGE: String = "#FF9326"
const SUN: String = "#FFD02E"
const GOLD: String = "#F2B134"
const MINT: String = "#4EDBA6"
const TEAL: String = "#12B5B0"
const SKY: String = "#38B6FF"
const ROYAL: String = "#2B5BE3"
const VIOLET: String = "#8450E6"
const MAGENTA: String = "#E83E9C"
const PINK: String = "#FF8FC4"
const WHITE: String = "#FFFFFF"
const WARM: String = "#FFF6E5"
const NAVY: String = "#22305C"


static func lin(hex: String) -> Color:
	return ModelStyle.hex_lin(hex)


static func matte(hex: String) -> Color:
	return ModelStyle.matte(lin(hex))


static func gloss(hex: String) -> Color:
	return ModelStyle.gloss(lin(hex))


static func metal(hex: String) -> Color:
	return ModelStyle.metal(lin(hex))


static func glass(hex: String) -> Color:
	return ModelStyle.glass(lin(hex))


static func glow(hex: String) -> Color:
	return ModelStyle.glow(lin(hex))


## Lighter (f above 0) or darker (f below 0) while keeping the finish.
static func tone(c: Color, f: float) -> Color:
	var rgb: Color = c.lerp(Color.WHITE, f) if f >= 0.0 else c.lerp(Color.BLACK, -f)
	return Color(rgb.r, rgb.g, rgb.b, c.a)


## The same color with another finish.
static func finish(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, alpha)


# ---------------------------------------------------------------- shapes

## A box with sharp edges (cheap, for small parts).
static func bx(kit: MeshKit, xf: Transform3D, half: Vector3, col: Color) -> void:
	kit.box(xf, half, col, 0.0)


static func tube(kit: MeshKit, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, sides: int = 8, caps: bool = true) -> void:
	# Thin tubes need fewer sides: under 0.3 m they are a few pixels wide.
	var rt: float = maxf(r0, r1)
	var n: int = sides
	if rt < 0.12:
		n = mini(sides, 5)
	elif rt < 0.3:
		n = mini(sides, 6)
	kit.cylinder(a, b, r0, r1, n, col, caps, true)


static func ball(kit: MeshKit, center: Vector3, r: float, col: Color, sides: int = 12, rings: int = 8, scale: Vector3 = Vector3.ONE) -> void:
	var n: int = sides
	var m: int = rings
	if r < 0.3:
		n = mini(sides, 7)
		m = mini(rings, 4)
	elif r < 0.8:
		n = mini(sides, 10)
		m = mini(rings, 6)
	kit.sphere(center, r, col, n, m, true, scale)


## Upper half of a sphere, optionally squashed (sy), with a flat floor.
static func dome(kit: MeshKit, center: Vector3, r: float, col: Color, sides: int = 16, rings: int = 6, sy: float = 1.0) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	prof.append(Vector2(0.0, 0.0))
	for j: int in rings + 1:
		var t: float = PI * 0.5 * float(j) / float(rings)
		prof.append(Vector2(r * cos(t), r * sin(t) * sy))
	kit.lathe(Transform3D(Basis.IDENTITY, center), prof, sides, col, true)


## A smooth ring (doughnut) around the local Y axis of xf.
static func torus(kit: MeshKit, xf: Transform3D, major: float, minor: float, col: Color, segs: int = 24, sides: int = 6) -> void:
	# Thin rings need fewer tube sides, and small ones fewer segments.
	var ts: int = sides
	if minor < 0.12:
		ts = mini(sides, 4)
	elif minor < 0.25:
		ts = mini(sides, 5)
	var sg: int = mini(segs, maxi(12, int(major * 10.0)))
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in ts + 1:
		var t: float = -PI * 0.5 + TAU * float(j) / float(ts)
		prof.append(Vector2(major + minor * cos(t), minor * sin(t)))
	kit.lathe(xf, prof, sg, col, true)


## A flat ring face (annulus) at height y, facing up.
static func annulus(kit: MeshKit, y: float, r0: float, r1: float, col: Color, sides: int = 24, xf: Transform3D = Transform3D.IDENTITY) -> void:
	kit.lathe(xf, PackedVector2Array([Vector2(r1, y), Vector2(r0, y)]), sides, col, false)


## A flat disc of alternating sectors (a pinwheel) at height y.
static func sectors(kit: MeshKit, y: float, r0: float, r1: float, ca: Color, cb: Color, sides: int = 24, phase: float = 0.0, xf: Transform3D = Transform3D.IDENTITY) -> void:
	kit.lathe(xf, PackedVector2Array([Vector2(r1, y), Vector2(r0, y)]), sides, ca, false, phase, PackedColorArray([ca, cb]))


## A straight wall ring from y0 to y1 at radius r, facing outward.
static func wall(kit: MeshKit, y0: float, y1: float, r: float, col: Color, sides: int = 24, xf: Transform3D = Transform3D.IDENTITY) -> void:
	kit.lathe(xf, PackedVector2Array([Vector2(r, y0), Vector2(r, y1)]), sides, col, false)


## Stripes around a drum or cone: a profile spun with alternating side colors.
static func striped(kit: MeshKit, xf: Transform3D, prof: PackedVector2Array, ca: Color, cb: Color, sides: int) -> void:
	kit.lathe(xf, prof, sides, ca, false, 0.0, PackedColorArray([ca, cb]))


static func ellipse(rx: float, rz: float, n: int = 20, off: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		out.append(off + Vector2(cos(a) * rx, sin(a) * rz))
	return out


## A star outline in the flat plane.
## A thin plate standing in the local XY plane of xf, thickness along local Z,
## from an outline given as (x, y) points.
static func plate(kit: MeshKit, pts_xy: PackedVector2Array, thick: float, xf: Transform3D, col: Color) -> void:
	var flat: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts_xy:
		flat.append(Vector2(p.x, -p.y))
	kit.extrude(flat, -thick * 0.5, thick * 0.5, col, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))


static func star_outline(outer: float, inner: float, points: int = 5) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in points * 2:
		var r: float = outer if i % 2 == 0 else inner
		var a: float = -PI * 0.5 + PI * float(i) / float(points)
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


## A star standing up, facing along basis.y... it is built flat, then turned so
## its face looks along +Z (rotated by yaw about Y).
static func star(kit: MeshKit, center: Vector3, outer: float, inner: float, thick: float, col: Color, yaw: float = 0.0, points: int = 5, tilt: float = 0.0) -> void:
	var b: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, tilt)
	kit.extrude(star_outline(outer, inner, points), -thick * 0.5, thick * 0.5, col, Transform3D(b, center))


# ---------------------------------------------------------------- bulbs

static func bulb(kit: MeshKit, p: Vector3, r: float, col: Color) -> void:
	if r <= 0.12:
		kit.sphere(p, r, col, 5, 2, true)
	else:
		kit.sphere(p, r, col, 6, 3, true)


## Bulbs around a circle in the plane of xf (local XZ), colors taken in turn.
static func bulb_circle(kit: MeshKit, xf: Transform3D, radius: float, count: int, r: float, cols: Array[Color], start: float = 0.0) -> void:
	for i: int in count:
		var a: float = start + TAU * float(i) / float(count)
		bulb(kit, xf * Vector3(cos(a) * radius, 0.0, sin(a) * radius), r, cols[i % cols.size()])


## Bulbs in a straight row from a to b.
static func bulb_row(kit: MeshKit, a: Vector3, b: Vector3, count: int, r: float, cols: Array[Color]) -> void:
	for i: int in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		bulb(kit, a.lerp(b, t), r, cols[i % cols.size()])


## Bulbs along a sagging cable from a to b.
static func bulb_swag(kit: MeshKit, a: Vector3, b: Vector3, sag: float, count: int, r: float, cols: Array[Color]) -> void:
	for i: int in count:
		var t: float = (float(i) + 0.5) / float(count)
		bulb(kit, a.lerp(b, t) + Vector3(0.0, -sag * 4.0 * t * (1.0 - t), 0.0), r, cols[i % cols.size()])


## A thin cable that sags between two points.
static func cable(kit: MeshKit, a: Vector3, b: Vector3, sag: float, col: Color, segs: int = 6, r: float = 0.025) -> void:
	var prev: Vector3 = a
	for i: int in range(1, segs + 1):
		var t: float = float(i) / float(segs)
		var p: Vector3 = a.lerp(b, t) + Vector3(0.0, -sag * 4.0 * t * (1.0 - t), 0.0)
		kit.cylinder(prev, p, r, r, 4, col, false, false)
		prev = p


# ---------------------------------------------------------------- flags

## A triangular pennant flying from a to a point along dir (flat, two sided).
static func pennant(kit: MeshKit, a: Vector3, dir: Vector3, size: float, col: Color) -> void:
	var tip: Vector3 = a + dir * size
	var up: Vector3 = Vector3.UP * size * 0.28
	kit.tri_flat(a + up, a - up, tip, col, Vector3.UP.cross(dir))
	kit.tri_flat(a + up, a - up, tip, col, -Vector3.UP.cross(dir))


## A flag pole with a gold ball and one or two pennants.
static func flag_pole(kit: MeshKit, base: Vector3, h: float, pole: Color, col: Color, col2: Color, dir: Vector3 = Vector3.RIGHT, size: float = 1.1) -> void:
	tube(kit, base, base + Vector3(0.0, h, 0.0), 0.045, 0.035, pole, 6, false)
	ball(kit, base + Vector3(0.0, h + 0.05, 0.0), 0.09, metal(GOLD), 8, 5)
	pennant(kit, base + Vector3(0.0, h - 0.1, 0.0), dir, size, col)
	if col2.a > 0.0:
		pennant(kit, base + Vector3(0.0, h - 0.1 - size * 0.34, 0.0), dir, size * 0.8, col2)


## Triangle flags hanging from a sagging string.
static func bunting(kit: MeshKit, a: Vector3, b: Vector3, sag: float, count: int, size: float, cols: Array[Color], string: Color) -> void:
	cable(kit, a, b, sag, string, 6, 0.02)
	var along: Vector3 = (b - a).normalized()
	for i: int in count:
		var t: float = (float(i) + 0.5) / float(count)
		var p: Vector3 = a.lerp(b, t) + Vector3(0.0, -sag * 4.0 * t * (1.0 - t), 0.0)
		var half: Vector3 = along * size * 0.36
		var tip: Vector3 = p + Vector3(0.0, -size, 0.0)
		var side: Vector3 = Vector3.UP.cross(along)
		kit.tri_flat(p - half, p + half, tip, cols[i % cols.size()], side)
		kit.tri_flat(p - half, p + half, tip, cols[i % cols.size()], -side)


# ---------------------------------------------------------------- railings

static func lamp(kit: MeshKit, base: Vector3, h: float, pole: Color, head: Color) -> void:
	tube(kit, base, base + Vector3(0.0, h, 0.0), 0.06, 0.045, pole, 6, true)
	ball(kit, base + Vector3(0.0, h + 0.12, 0.0), 0.2, head, 8, 5)


static func railing(kit: MeshKit, a: Vector3, b: Vector3, h: float, post: Color, rail: Color, spacing: float = 0.9) -> void:
	var n: int = maxi(1, int(ceil(a.distance_to(b) / spacing)))
	for i: int in n + 1:
		var p: Vector3 = a.lerp(b, float(i) / float(n))
		tube(kit, p, p + Vector3(0.0, h, 0.0), 0.045, 0.045, post, 5, false)
	tube(kit, a + Vector3(0.0, h, 0.0), b + Vector3(0.0, h, 0.0), 0.055, 0.055, rail, 6, true)
	tube(kit, a + Vector3(0.0, h * 0.5, 0.0), b + Vector3(0.0, h * 0.5, 0.0), 0.035, 0.035, rail, 5, true)


## A round railing at height y, with a gap centered on gap_angle (radians in
## the XZ plane, 0 is +X, PI/2 is +Z). A gap half width of 0 closes the ring.
static func railing_ring(kit: MeshKit, y: float, radius: float, h: float, posts: int, post: Color, rail: Color, gap_angle: float = 0.0, gap_half: float = 0.0) -> void:
	var prev: Vector3 = Vector3.ZERO
	var have_prev: bool = false
	for i: int in posts + 1:
		var a: float = TAU * float(i) / float(posts)
		var d: float = absf(wrapf(a - gap_angle, -PI, PI))
		var p: Vector3 = Vector3(cos(a) * radius, y, sin(a) * radius)
		if d < gap_half:
			have_prev = false
			continue
		tube(kit, p, p + Vector3(0.0, h, 0.0), 0.045, 0.045, post, 4, false)
		if have_prev:
			tube(kit, prev + Vector3(0.0, h, 0.0), p + Vector3(0.0, h, 0.0), 0.055, 0.055, rail, 5, false)
			tube(kit, prev + Vector3(0.0, h * 0.5, 0.0), p + Vector3(0.0, h * 0.5, 0.0), 0.035, 0.035, rail, 3, false)
		prev = p
		have_prev = true


## Steps rising toward local -Z from origin (the foot, at floor level), turned
## by yaw. width along X.
static func stairs(kit: MeshKit, origin: Vector3, yaw: float, width: float, steps: int, rise: float, run: float, col: Color, side: Color) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	for i: int in steps:
		var h: float = rise * float(i + 1)
		var c: Vector3 = origin + b * Vector3(0.0, h * 0.5, -run * (float(i) + 0.5))
		bx(kit, Transform3D(b, c), Vector3(width * 0.5, h * 0.5, run * 0.5), col if i % 2 == 0 else tone(col, 0.18))
		for sx: float in [-1.0, 1.0]:
			bx(kit, Transform3D(b, origin + b * Vector3(sx * (width * 0.5 + 0.06), h * 0.5, -run * (float(i) + 0.5))), Vector3(0.06, h * 0.5 + 0.05, run * 0.5), side)


# ---------------------------------------------------------------- seats

## A bucket seat for one rider. The rider origin is the anchor, looking along
## local -Z. Flat boxes only, so a ride with forty seats stays cheap.
static func seat(kit: MeshKit, xf: Transform3D, col: Color, bar: Color, width: float = 0.5, with_bar: bool = true) -> void:
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), Vector3(width * 0.5, 0.06, 0.26), col)
	bx(kit, xf * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.26, 0.27)), Vector3(width * 0.5, 0.34, 0.05), col)
	if with_bar:
		bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, -0.26)), Vector3(width * 0.5 + 0.02, 0.035, 0.035), bar)


# ---------------------------------------------------------------- booth and signs

## A small control booth. Its front (the window side) faces local +Z, turned by
## yaw. Walls in body, a glass band, an overhanging roof and a lit knob.
static func booth(kit: MeshKit, at: Vector3, yaw: float, body: Color, roof: Color, trim: Color, win: Color, bulbs: Color) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	var xf: Transform3D = Transform3D(b, at)
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), Vector3(0.75, 0.5, 0.65), body)
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.08, 0.0)), Vector3(0.8, 0.08, 0.7), trim)
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.45, 0.0)), Vector3(0.66, 0.45, 0.56), win)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(sx * 0.7, 1.45, sz * 0.6)), Vector3(0.07, 0.47, 0.07), trim)
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.95, 0.0)), Vector3(0.95, 0.07, 0.82), roof)
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.1, 0.0)), Vector3(0.6, 0.1, 0.5), tone(roof, 0.15))
	ball(kit, xf * Vector3(0.0, 2.3, 0.0), 0.14, bulbs, 8, 5)
	for sx2: float in [-1.0, 1.0]:
		bulb(kit, xf * Vector3(sx2 * 0.9, 1.95, 0.8), 0.07, bulbs)
		bulb(kit, xf * Vector3(sx2 * 0.45, 1.95, 0.8), 0.07, bulbs)
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.7)), Vector3(0.7, 0.04, 0.12), trim)


## A sign on two posts: a board in the XY plane facing +Z (turned by yaw) with a
## bulb border. The caller adds a shape on it.
static func sign_board(kit: MeshKit, at: Vector3, yaw: float, w: float, h: float, board: Color, frame: Color, bulbs: Color, post: Color) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	var xf: Transform3D = Transform3D(b, at)
	for sx: float in [-1.0, 1.0]:
		tube(kit, xf * Vector3(sx * w * 0.38, 0.0, 0.0), xf * Vector3(sx * w * 0.38, h, 0.0), 0.06, 0.06, post, 6, true)
	var cy: float = h + h * 0.55
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, cy, 0.0)), Vector3(w * 0.5, h * 0.5, 0.06), frame)
	bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, cy, 0.04)), Vector3(w * 0.5 - 0.1, h * 0.5 - 0.1, 0.05), board)
	var n: int = maxi(4, int(w / 0.28))
	for i: int in n + 1:
		var x: float = -w * 0.5 + w * float(i) / float(n)
		bulb(kit, xf * Vector3(x, cy + h * 0.5, 0.1), 0.06, bulbs)
		bulb(kit, xf * Vector3(x, cy - h * 0.5, 0.1), 0.06, bulbs)
	for j: int in 3:
		var y: float = cy - h * 0.5 + h * float(j + 1) / 4.0
		bulb(kit, xf * Vector3(-w * 0.5, y, 0.1), 0.06, bulbs)
		bulb(kit, xf * Vector3(w * 0.5, y, 0.1), 0.06, bulbs)


# ---------------------------------------------------------------- bases

## A patterned round base: a white skirt, a colored curb with a bulb ring, a
## deck (pattern 0 pinwheel, 1 rings, 2 polar checks), a railing with a gap at
## the front, steps, a control booth, bunting poles and flags. Returns the deck
## height. pal holds "a", "b", "c" (finished colors), "bulb" and "gold".
static func round_base(kit: MeshKit, radius: float, pal: Dictionary, pattern: int = 0, sides: int = 28, booth_angle: float = 0.9, poles: int = 4, fence: bool = true, pole_start: float = PI * 0.25, with_booth: bool = true, swags: bool = true) -> float:
	var a: Color = pal["a"]
	var b: Color = pal["b"]
	var c: Color = pal["c"]
	var white: Color = gloss(WHITE)
	var deck_y: float = 0.42
	var r: float = radius
	sides = mini(sides, 24)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, 0.16), Vector2(r - 0.12, 0.24), Vector2(r - 0.12, 0.3)]), sides, white, true, 0.0, PackedColorArray(), 20.0)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r - 0.1, 0.26), Vector2(r - 0.1, deck_y), Vector2(r - 0.55, deck_y)]), sides, a, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r - 0.1, 0.1), Vector2(r - 0.1, 0.26)]), sides, c, false)
	match pattern:
		0:
			sectors(kit, deck_y, 0.0, r - 0.55, b, tone(b, 0.55), sides)
			annulus(kit, deck_y + 0.01, r - 1.0, r - 0.55, a, sides)
		1:
			var steps: int = int(floor((r - 0.55) / 0.55))
			for i: int in steps:
				var r1: float = r - 0.55 - float(i) * 0.55
				var r0: float = maxf(r1 - 0.55, 0.0)
				var col: Color = b if i % 2 == 0 else tone(b, 0.6)
				if i % 3 == 2:
					col = c
				annulus(kit, deck_y + 0.002 * float(i), r0, r1, col, sides)
		_:
			var bands: int = int(floor((r - 0.55) / 0.9))
			for i: int in bands:
				var r1: float = r - 0.55 - float(i) * 0.9
				var r0: float = maxf(r1 - 0.9, 0.0)
				var ca: Color = b if i % 2 == 0 else tone(b, 0.6)
				var cb: Color = tone(b, 0.6) if i % 2 == 0 else b
				sectors(kit, deck_y + 0.002 * float(i), r0, r1, ca, cb, 24)
	# Bulbs along the curb.
	var bulb_cols: Array[Color] = [pal["bulb"], pal["gold"]]
	bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), r + 0.02, int(r * 3.2), 0.1, bulb_cols)
	# Front steps at +Z, tucked into the rim.
	stairs(kit, Vector3(0.0, 0.0, r + 0.4), 0.0, 1.8, 2, 0.21, 0.5, tone(a, 0.1), white)
	if fence:
		railing_ring(kit, deck_y, r - 0.35, 0.85, int(r * 2.4), white, tone(c, 0.0), PI * 0.5, 0.2)
	# Control booth to the front right.
	var ba: float = PI * 0.5 - booth_angle
	var bp: Vector3 = Vector3(cos(ba), 0.0, sin(ba)) * (r - 1.2) + Vector3(0.0, deck_y, 0.0)
	if with_booth:
		booth(kit, bp, atan2(-cos(ba), -sin(ba)), tone(a, 0.0), c, white, glass(SKY), pal["bulb"])
	# Bunting poles.
	var tops: Array[Vector3] = []
	for i: int in poles:
		var pa: float = pole_start + TAU * float(i) / float(poles)
		var base: Vector3 = Vector3(cos(pa), 0.0, sin(pa)) * (r - 0.45) + Vector3(0.0, deck_y, 0.0)
		var top: Vector3 = base + Vector3(0.0, 3.4, 0.0)
		tube(kit, base, top, 0.07, 0.05, white, 6, true)
		ball(kit, top + Vector3(0.0, 0.1, 0.0), 0.14, metal(GOLD), 8, 5)
		tops.append(top)
	var flag_cols: Array[Color] = [a, white, b, c, matte(SUN)]
	for i: int in (poles if swags else 0):
		bunting(kit, tops[i] + Vector3(0.0, -0.1, 0.0), tops[(i + 1) % poles] + Vector3(0.0, -0.1, 0.0), 0.7, 9, 0.55, flag_cols, white)
	return deck_y


## A patterned rectangular base, half sizes hx and hz.
static func rect_base(kit: MeshKit, hx: float, hz: float, pal: Dictionary, stripes: bool = true) -> float:
	var a: Color = pal["a"]
	var b: Color = pal["b"]
	var c: Color = pal["c"]
	var white: Color = gloss(WHITE)
	var deck_y: float = 0.42
	kit.block(Vector3(-hx, 0.0, -hz), Vector3(hx, 0.22, hz), white, 0.08, 1)
	kit.block(Vector3(-hx + 0.12, 0.22, -hz + 0.12), Vector3(hx - 0.12, deck_y, hz - 0.12), a)
	var n: int = int(floor((hx * 2.0 - 1.4) / 1.2))
	for i: int in n:
		var x0: float = -hx + 0.7 + float(i) * 1.2
		var col: Color = b if i % 2 == 0 else tone(b, 0.6)
		if not stripes:
			col = b
		kit.block(Vector3(x0, deck_y, -hz + 0.7), Vector3(x0 + 1.2, deck_y + 0.01, hz - 0.7), col, 0.0)
	kit.block(Vector3(-hx + 0.55, deck_y, -hz + 0.55), Vector3(hx - 0.55, deck_y + 0.02, -hz + 0.7), c, 0.0)
	kit.block(Vector3(-hx + 0.55, deck_y, hz - 0.7), Vector3(hx - 0.55, deck_y + 0.02, hz - 0.55), c, 0.0)
	var bulb_cols: Array[Color] = [pal["bulb"], pal["gold"]]
	bulb_row(kit, Vector3(-hx + 0.1, 0.15, hz + 0.02), Vector3(hx - 0.1, 0.15, hz + 0.02), int(hx * 2.0 / 0.7), 0.07, bulb_cols)
	bulb_row(kit, Vector3(-hx + 0.1, 0.15, -hz - 0.02), Vector3(hx - 0.1, 0.15, -hz - 0.02), int(hx * 2.0 / 0.7), 0.07, bulb_cols)
	bulb_row(kit, Vector3(hx + 0.02, 0.15, -hz + 0.1), Vector3(hx + 0.02, 0.15, hz - 0.1), int(hz * 2.0 / 0.7), 0.07, bulb_cols)
	bulb_row(kit, Vector3(-hx - 0.02, 0.15, -hz + 0.1), Vector3(-hx - 0.02, 0.15, hz - 0.1), int(hz * 2.0 / 0.7), 0.07, bulb_cols)
	return deck_y


# ---------------------------------------------------------------- lofts

## Skins a surface over rings of points (each ring the same length). Normals
## come from the neighbours. cols holds one color per segment around the ring
## (one color is used for all). hint, when not zero, makes every normal face
## that way; otherwise normals face away from the ring's middle, or toward it
## when inward is set. two_sided adds the back as well.
static func loft(kit: MeshKit, rings: Array[PackedVector3Array], cols: PackedColorArray, hint: Vector3 = Vector3.ZERO, inward: bool = false, two_sided: bool = false, closed_ring: bool = false) -> void:
	var rows: int = rings.size()
	if rows < 2:
		return
	var n: int = rings[0].size()
	var norms: Array[PackedVector3Array] = []
	for i: int in rows:
		var ring: PackedVector3Array = rings[i]
		var mid: Vector3 = Vector3.ZERO
		for p: Vector3 in ring:
			mid += p
		mid /= float(n)
		var row_n: PackedVector3Array = PackedVector3Array()
		for j: int in n:
			var du: Vector3 = rings[mini(i + 1, rows - 1)][j] - rings[maxi(i - 1, 0)][j]
			var j0: int = (j - 1 + n) % n if closed_ring else maxi(j - 1, 0)
			var j1: int = (j + 1) % n if closed_ring else mini(j + 1, n - 1)
			var dv: Vector3 = ring[j1] - ring[j0]
			var nn: Vector3 = du.cross(dv)
			if nn.length_squared() < 1e-12:
				nn = Vector3.UP
			nn = nn.normalized()
			if hint != Vector3.ZERO:
				if nn.dot(hint) < 0.0:
					nn = -nn
			else:
				var away: Vector3 = ring[j] - mid
				var want: float = -1.0 if inward else 1.0
				if nn.dot(away) * want < 0.0:
					nn = -nn
			row_n.append(nn)
		norms.append(row_n)
	var segs: int = n if closed_ring else n - 1
	for i: int in rows - 1:
		for j: int in segs:
			var j1: int = (j + 1) % n
			var col: Color = cols[j % cols.size()]
			kit.quad(rings[i][j], rings[i][j1], rings[i + 1][j1], rings[i + 1][j], norms[i][j], norms[i][j1], norms[i + 1][j1], norms[i + 1][j], col, col, col, col)
			if two_sided:
				kit.quad(rings[i][j], rings[i][j1], rings[i + 1][j1], rings[i + 1][j], -norms[i][j], -norms[i][j1], -norms[i + 1][j1], -norms[i + 1][j], col, col, col, col)


## A tapering neck of tubes along a curve, ending in a head. Used for serpent
## and dragon figureheads. fwd is the flat direction it leans toward.
static func serpent(kit: MeshKit, base: Vector3, fwd: Vector3, height: float, reach: float, body: Color, belly: Color, crest: Color, eye: Color, pupil: Color, r0: float = 0.4) -> void:
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var count: int = 9
	for i: int in count:
		var t: float = float(i) / float(count - 1)
		var out: float = reach * (sin(t * 1.9) / sin(1.9)) * 0.8 + reach * 0.2 * t
		pts.append(base + fwd * out + Vector3(0.0, height * pow(t, 0.85), 0.0))
		radii.append(r0 * (1.0 - 0.45 * t))
	for i: int in count - 1:
		tube(kit, pts[i], pts[i + 1], radii[i], radii[i + 1], body, 8, false)
		ball(kit, pts[i + 1], radii[i + 1] * 1.02, body, 8, 4)
		# A crest fin on the back of each link.
		var back: Vector3 = (Vector3.UP * 0.4 - fwd).normalized()
		var mid: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		var side: Vector3 = fwd.cross(Vector3.UP)
		var tip: Vector3 = mid + back * (radii[i] + 0.55)
		kit.tri_flat(mid + fwd * 0.3, mid - fwd * 0.3, tip, crest, side)
		kit.tri_flat(mid + fwd * 0.3, mid - fwd * 0.3, tip, crest, -side)
	var head: Vector3 = pts[count - 1]
	var side2: Vector3 = fwd.cross(Vector3.UP).normalized()
	var yaw: Basis = Basis.looking_at(-fwd, Vector3.UP)
	ball(kit, head + fwd * 0.22, r0 * 0.95, body, 10, 7, Vector3(1.0, 0.85, 1.35))
	kit.box(Transform3D(yaw, head + fwd * 0.62 + Vector3(0.0, -0.12, 0.0)), Vector3(0.24, 0.13, 0.34), belly)
	kit.box(Transform3D(yaw, head + fwd * 0.5 + Vector3(0.0, 0.12, 0.0)), Vector3(0.26, 0.1, 0.4), body)
	for s: float in [-1.0, 1.0]:
		ball(kit, head + fwd * 0.2 + side2 * s * 0.3 + Vector3(0.0, 0.2, 0.0), 0.13, eye, 8, 5)
		ball(kit, head + fwd * 0.28 + side2 * s * 0.32 + Vector3(0.0, 0.2, 0.0), 0.07, pupil, 6, 4)
		kit.tri_flat(head + side2 * s * 0.3 + Vector3(0.0, 0.3, 0.0), head - fwd * 0.15 + side2 * s * 0.55 + Vector3(0.0, 0.7, 0.0), head - fwd * 0.4 + side2 * s * 0.3 + Vector3(0.0, 0.25, 0.0), crest, side2 * s)
		kit.tri_flat(head + side2 * s * 0.3 + Vector3(0.0, 0.3, 0.0), head - fwd * 0.15 + side2 * s * 0.55 + Vector3(0.0, 0.7, 0.0), head - fwd * 0.4 + side2 * s * 0.3 + Vector3(0.0, 0.25, 0.0), crest, -side2 * s)
	ball(kit, head + fwd * 0.98 + Vector3(0.0, 0.0, 0.0), 0.1, pupil, 6, 4)
	# Teeth.
	for k: int in 3:
		var tp: Vector3 = head + fwd * (0.45 + 0.17 * float(k)) + Vector3(0.0, -0.05, 0.0)
		for s2: float in [-1.0, 1.0]:
			kit.tri_flat(tp + side2 * s2 * 0.22, tp + side2 * s2 * 0.22 + fwd * 0.1, tp + side2 * s2 * 0.22 + Vector3(0.0, -0.2, 0.0), matte(WHITE), side2 * s2)
			kit.tri_flat(tp + side2 * s2 * 0.22, tp + side2 * s2 * 0.22 + fwd * 0.1, tp + side2 * s2 * 0.22 + Vector3(0.0, -0.2, 0.0), matte(WHITE), -side2 * s2)


## A column made of short drums, each turned a little from the one below, so
## two stripe colors wind up it like a barber pole.
static func spiral_column(kit: MeshKit, y0: float, y1: float, r0: float, r1: float, ca: Color, cb: Color, sides: int = 12, seg: float = 1.0, twist: float = 0.25) -> void:
	var n: int = maxi(1, int(round((y1 - y0) / seg)))
	var h: float = (y1 - y0) / float(n)
	for i: int in n:
		var ya: float = y0 + h * float(i)
		var yb: float = ya + h
		var ra: float = lerpf(r0, r1, float(i) / float(n))
		var rb: float = lerpf(r0, r1, float(i + 1) / float(n))
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(ra, ya), Vector2(rb, yb)]), sides, ca, false, twist * float(i), PackedColorArray([ca, cb]))
