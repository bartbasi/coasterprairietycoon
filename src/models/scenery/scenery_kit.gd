# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SceneryKit
extends RefCounted
## Shared drawing helpers for the scenery builders: colors from the
## DIRECTION.md palette (with finishes), soft blobs for foliage, and small
## trim shapes (bulbs, bunting, rails, stars, rings). Colors keep their finish
## in alpha, so every helper here keeps alpha when it shades a color.
##
## Size rules for pieces that must fit together on the 4 m tile grid:
##   wall (E): lies along X from -2 to 2, 0.4 thick, 3.0 tall, front +Z.
##   roof (F): sits on y = 3.0 (the top of a wall) and covers 4.2 by 4.2.
##   Q piece: stays inside 2 by 2 m. F piece: inside 3.8 by 3.8 m.
##   2x2 piece: inside 7.6 by 7.6 m, origin at the middle.
const WALL_H: float = 3.0
const WALL_HALF: float = 2.0
const WALL_THICK: float = 0.2
const ROOF_Y: float = 3.0

## Palette (DIRECTION.md) plus theme colors.
const HEX: Dictionary[String, String] = {
	"leaf_dark": "#2E8B57", "leaf": "#3FA34D", "leaf_mid": "#63BF4B", "leaf_light": "#A4D65E",
	"leaf_teal": "#1F7A5A",
	"pink": "#FF8FB8", "pink_light": "#FFC2D9", "sun": "#FFD166",
	"paving": "#F4E3C3", "joint": "#DCC49A",
	"red": "#F0353F", "coral": "#FF6B57", "orange": "#FF9326", "yellow": "#FFD02E", "gold": "#F2B134",
	"mint": "#4EDBA6", "teal": "#12B5B0", "sky": "#38B6FF", "royal": "#2B5BE3",
	"violet": "#8450E6", "magenta": "#E83E9C", "hot_pink": "#FF8FC4",
	"white": "#FFFFFF", "warm_white": "#FFF6E5", "navy": "#22305C",
	"water": "#4FD6E0", "water_deep": "#1488C8",
	"trunk": "#9A6642", "trunk_dark": "#6E4530", "bark_pale": "#F2EBDD",
	"stone": "#C4BAD6", "stone_warm": "#E0CBA8", "stone_dark": "#9288AE",
	"stone_moss": "#8FB58A",
}

## Foliage shade shift: shade of a color that stays colorful (cool, not grey).
const SHADE_TINT: Color = Color(0.45, 0.5, 0.85)


static func col(key: String) -> Color:
	var hex: String = HEX[key] if HEX.has(key) else key
	return ModelStyle.hex_lin(hex)


## Matte, gloss, metal, glass and glow versions of a palette key or hex.
static func mt(key: String) -> Color:
	return ModelStyle.matte(col(key))


static func gl(key: String) -> Color:
	return ModelStyle.gloss(col(key))


static func me(key: String) -> Color:
	return ModelStyle.metal(col(key))


static func gs(key: String) -> Color:
	return ModelStyle.glass(col(key))


static func gw(key: String) -> Color:
	return ModelStyle.glow(col(key))


## A color a little lighter (f > 0, toward warm white) or darker (f < 0, toward
## a cool tint of itself). Keeps alpha, so it keeps the finish.
static func sh(c: Color, f: float) -> Color:
	var out: Color
	if f >= 0.0:
		out = c.lerp(Color(1.0, 0.97, 0.85), clampf(f, 0.0, 1.0))
	else:
		var dark: Color = Color(c.r * SHADE_TINT.r, c.g * SHADE_TINT.g, c.b * SHADE_TINT.b)
		out = c.lerp(dark, clampf(-f * 2.0, 0.0, 1.0))
	out.a = c.a
	return out


## A soft smooth blob: an ellipsoid with smooth normals, a gentle lumpy shape
## and a vertical color grade (darker underneath, lighter on top).
static func blob(kit: MeshKit, center: Vector3, r: float, c: Color, seed_value: int, scale: Vector3 = Vector3.ONE, sides: int = 9, rings: int = 6, bump: float = 0.1, under: float = -0.3, top: float = 0.14) -> void:
	var st: int = kit.size()
	kit.sphere(center, r, c, sides, rings, true, scale)
	var s: float = float(seed_value)
	for i: int in range(st, kit.verts.size()):
		var p: Vector3 = kit.verts[i]
		var d: Vector3 = (p - center)
		var u: Vector3 = d.normalized() if d.length_squared() > 1e-8 else Vector3.UP
		var n: float = sin(u.x * 3.1 + s) * sin(u.z * 2.7 + s * 1.7) + 0.5 * sin(u.y * 4.3 + u.x * 2.0 + s * 0.6)
		kit.verts[i] = p + d * (bump * n)
		var t: float = clampf((u.y + 1.0) * 0.5, 0.0, 1.0)
		var lo: Color = sh(c, under)
		var hi: Color = sh(c, top)
		kit.cols[i] = lo.lerp(c, clampf(t * 2.0, 0.0, 1.0)).lerp(hi, clampf(t * 2.0 - 1.0, 0.0, 1.0))


## A hemisphere dome on y = center.y, smooth, with optional squash on Y.
static func dome(kit: MeshKit, center: Vector3, r: float, c: Color, sides: int = 12, rings: int = 5, height_scale: float = 1.0) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in rings + 1:
		var a: float = PI * 0.5 * float(j) / float(rings)
		prof.append(Vector2(r * cos(a), r * sin(a) * height_scale))
	kit.lathe(Transform3D(Basis.IDENTITY, center), prof, sides, c, true)


## A smooth cylinder or cone from a to b with caps.
static func tube(kit: MeshKit, a: Vector3, b: Vector3, r0: float, r1: float, c: Color, sides: int = 6, caps: bool = true) -> void:
	kit.cylinder(a, b, r0, r1, sides, c, caps, true)


## A ring (torus) around a center, its hole facing along axis.
static func torus(kit: MeshKit, center: Vector3, big: float, small: float, c: Color, axis: Vector3 = Vector3.UP, segs: int = 12, tube_sides: int = 5) -> void:
	var xf: Transform3D = MeshKit.frame_between(Vector3.ZERO, axis.normalized())
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for i: int in segs:
		var a: float = TAU * float(i) / float(segs)
		var radial: Vector3 = xf.basis * Vector3(cos(a), 0.0, sin(a))
		pts.append(center + radial * big)
		rights.append(radial)
		ups.append(xf.basis.y)
	kit.sweep(pts, rights, ups, MeshKit.ring_shape(small, tube_sides), Vector2.ZERO, c, true, true)


## A flat five point star (or any n), in the plane facing +Z, then moved by xf.
static func star(kit: MeshKit, xf: Transform3D, r: float, thick: float, c: Color, points: int = 5) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in points * 2:
		var a: float = PI * 0.5 + PI * float(i) / float(points)
		var rr: float = r if i % 2 == 0 else r * 0.45
		out.append(Vector2(cos(a) * rr, -sin(a) * rr))
	# extrude() stands the shape on X and Z and lifts along Y, so lay it down
	# and turn it to face +Z.
	var turn: Transform3D = xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, thick * 0.5))
	kit.extrude(out, 0.0, thick, c, turn)


## A small glowing bulb (an octahedron-ish gem). Cheap: 8 to 16 triangles.
static func bulb(kit: MeshKit, p: Vector3, r: float, c: Color) -> void:
	kit.sphere(p, r, c, 5, 2, true)


## A string of bulbs between a and b with a sag. Bulbs alternate the colors.
static func bulb_string(kit: MeshKit, a: Vector3, b: Vector3, sag: float, count: int, colors: Array[Color], r: float = 0.07) -> void:
	for i: int in count:
		var t: float = (float(i) + 0.5) / float(count)
		var p: Vector3 = a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		bulb(kit, p, r, colors[i % colors.size()])


## Hanging triangle flags between a and b, double sided, one color each in turn.
static func bunting(kit: MeshKit, a: Vector3, b: Vector3, sag: float, count: int, colors: Array[Color], size: float = 0.28) -> void:
	for i: int in count:
		var t0: float = float(i) / float(count)
		var t1: float = (float(i) + 0.8) / float(count)
		var p0: Vector3 = a.lerp(b, t0)
		var p1: Vector3 = a.lerp(b, t1)
		p0.y -= sag * 4.0 * t0 * (1.0 - t0)
		p1.y -= sag * 4.0 * t1 * (1.0 - t1)
		var tip: Vector3 = (p0 + p1) * 0.5 + Vector3(0.0, -size, 0.0)
		var side: Vector3 = (p1 - p0).cross(Vector3.UP).normalized()
		kit.tri_flat(p0, p1, tip, colors[i % colors.size()], side)
		kit.tri_flat(p0, p1, tip, colors[i % colors.size()], -side)


## A railing along X at z: posts and a top rail, from x0 to x1.
static func railing(kit: MeshKit, x0: float, x1: float, y0: float, z: float, h: float, posts: int, post_c: Color, rail_c: Color) -> void:
	for i: int in posts:
		var x: float = lerpf(x0, x1, float(i) / float(posts - 1))
		kit.block(Vector3(x - 0.04, y0, z - 0.04), Vector3(x + 0.04, y0 + h, z + 0.04), post_c)
	kit.block(Vector3(x0, y0 + h, z - 0.05), Vector3(x1, y0 + h + 0.07, z + 0.05), rail_c)
	kit.block(Vector3(x0, y0 + h * 0.5, z - 0.03), Vector3(x1, y0 + h * 0.5 + 0.05, z + 0.03), rail_c)


## A wall slab for a theme: along X, 3.0 tall, thickness WALL_THICK each side.
static func wall_slab(kit: MeshKit, c: Color, y0: float = 0.0, y1: float = WALL_H, half_t: float = WALL_THICK) -> void:
	kit.block(Vector3(-WALL_HALF, y0, -half_t), Vector3(WALL_HALF, y1, half_t), c)


## A flat sloped roof panel from the eave at z = -h to z = +h that rises to
## ridge_y along the middle (a gable), 4.2 wide. Both slopes get a color.
static func gable(kit: MeshKit, half_x: float, half_z: float, y0: float, ridge_y: float, c_front: Color, c_back: Color, thick: float = 0.12) -> void:
	var ridge: float = ridge_y
	var a0: Vector3 = Vector3(-half_x, y0, half_z)
	var a1: Vector3 = Vector3(half_x, y0, half_z)
	var r1: Vector3 = Vector3(half_x, ridge, 0.0)
	var r0: Vector3 = Vector3(-half_x, ridge, 0.0)
	kit.quad_flat(a0, a1, r1, r0, c_front, Vector3(0.0, 1.0, 1.0))
	var b0: Vector3 = Vector3(-half_x, y0, -half_z)
	var b1: Vector3 = Vector3(half_x, y0, -half_z)
	kit.quad_flat(b0, b1, r1, r0, c_back, Vector3(0.0, 1.0, -1.0))
	# Thickness: a slab under each slope edge.
	var d: Vector3 = Vector3(0.0, -thick, 0.0)
	kit.quad_flat(a0, a1, a1 + d, a0 + d, c_front, Vector3(0.0, 0.0, 1.0))
	kit.quad_flat(b0, b1, b1 + d, b0 + d, c_back, Vector3(0.0, 0.0, -1.0))
	kit.tri_flat(a0, r0, b0, c_front, Vector3.LEFT)
	kit.tri_flat(a1, r1, b1, c_front, Vector3.RIGHT)


## A wall face of flat brick (or stone block) quads at depth z, facing front
## (+Z) or back (-Z). Courses are offset. Colors come from the list in turn.
static func bricks(kit: MeshKit, x0: float, x1: float, y0: float, y1: float, z: float, front: bool, bw: float, bh: float, gap: float, colors: Array[Color]) -> void:
	var rows: int = int(roundf((y1 - y0) / bh))
	var hint: Vector3 = Vector3.BACK if front else Vector3.FORWARD
	for row: int in rows:
		var ya: float = y0 + float(row) * bh + gap * 0.5
		var yb: float = y0 + float(row + 1) * bh - gap * 0.5
		var x: float = x0 - (bw * 0.5 if row % 2 == 1 else 0.0)
		var n: int = 0
		while x < x1 - 0.01:
			var xa: float = maxf(x + gap * 0.5, x0 + gap * 0.5)
			var xb: float = minf(x + bw - gap * 0.5, x1 - gap * 0.5)
			if xb - xa > 0.12:
				var c: Color = colors[(row * 5 + n * 3 + (row >> 1)) % colors.size()]
				kit.quad_flat(Vector3(xa, ya, z), Vector3(xb, ya, z), Vector3(xb, yb, z), Vector3(xa, yb, z), c, hint)
			x += bw
			n += 1


## A droplet arc (a parabola as short tubes) from a to b rising by peak.
static func arc(kit: MeshKit, a: Vector3, b: Vector3, peak: float, r: float, c: Color, segs: int = 4) -> void:
	var prev: Vector3 = a
	for i: int in range(1, segs + 1):
		var t: float = float(i) / float(segs)
		var p: Vector3 = a.lerp(b, t)
		p.y += peak * 4.0 * t * (1.0 - t)
		kit.cylinder(prev, p, r, r, 4, c, false, true)
		prev = p


## A sharp edged block (12 triangles), for many small parts.
static func sb(kit: MeshKit, lo: Vector3, hi: Vector3, c: Color) -> void:
	kit.block(lo, hi, c, 0.0)


## A turned box: center, half size, yaw about Y.
static func rbox(kit: MeshKit, center: Vector3, half: Vector3, yaw: float, c: Color, bevel: float = 0.0) -> void:
	kit.box(Transform3D(Basis(Vector3.UP, yaw), center), half, c, bevel)


## A leaning beam from a to b with a square section of the given half size.
static func beam(kit: MeshKit, a: Vector3, b: Vector3, half: float, c: Color) -> void:
	var xf: Transform3D = MeshKit.frame_between(a, b)
	xf.origin = (a + b) * 0.5
	kit.box(xf, Vector3(half, a.distance_to(b) * 0.5, half), c, 0.0)


## A grid of flat quads on the sloped panel p00 p10 p11 p01 (bottom left,
## bottom right, top right, top left). Colors come from the list by cell.
## stagger shifts every second row by half a cell, like shingles or brick.
static func grid_quad(kit: MeshKit, p00: Vector3, p10: Vector3, p11: Vector3, p01: Vector3, rows: int, cols: int, colors: Array[Color], hint: Vector3, stagger: bool = true, gap: float = 0.0) -> void:
	for r: int in rows:
		var v0: float = float(r) / float(rows)
		var v1: float = float(r + 1) / float(rows)
		for c: int in cols:
			var u0: float = float(c) / float(cols)
			var u1: float = float(c + 1) / float(cols)
			if stagger and r % 2 == 1:
				u0 -= 0.5 / float(cols)
				u1 -= 0.5 / float(cols)
			u0 = clampf(u0, 0.0, 1.0)
			u1 = clampf(u1, 0.0, 1.0)
			if u1 - u0 < 0.5 / float(cols) * 0.5:
				continue
			var d: float = gap
			var a: Vector3 = _bil(p00, p10, p11, p01, u0 + d, v0 + d)
			var b: Vector3 = _bil(p00, p10, p11, p01, u1 - d, v0 + d)
			var e: Vector3 = _bil(p00, p10, p11, p01, u1 - d, v1 - d)
			var f: Vector3 = _bil(p00, p10, p11, p01, u0 + d, v1 - d)
			kit.quad_flat(a, b, e, f, colors[(r * 3 + c * 2 + (r >> 1)) % colors.size()], hint)


## Marks paint slot 0 on every vertex from index start on whose color is one of
## shades. A roof laid in several shades of one color then takes a player color
## whole: the slot is found by color later, and that only finds the main shade.
static func paint_shades(kit: MeshKit, start: int, shades: Array[Color]) -> void:
	for i: int in range(maxi(start, 0), kit.cols.size()):
		var c: Color = kit.cols[i]
		for s: Color in shades:
			if c.is_equal_approx(s):
				kit._paint_vertex(i, 0, false)
				break
	if not shades.is_empty() and kit.paint_lum[0] <= 0.0:
		kit.paint_lum[0] = MeshKit.lum(shades[0])


static func _bil(p00: Vector3, p10: Vector3, p11: Vector3, p01: Vector3, u: float, v: float) -> Vector3:
	return p00.lerp(p10, u).lerp(p01.lerp(p11, u), v)


## A leaf or frond: a folded strip that starts at base, runs along dir (flat),
## lifts and droops, and tapers. Double sided, colors from c0 at the base to c1
## at the tip.
static func frond(kit: MeshKit, base: Vector3, dir: Vector3, length: float, width: float, lift: float, droop: float, c0: Color, c1: Color, segs: int = 4) -> void:
	var d: Vector3 = Vector3(dir.x, 0.0, dir.z).normalized()
	var side: Vector3 = d.cross(Vector3.UP).normalized()
	var prev_l: Vector3 = base
	var prev_r: Vector3 = base
	var prev_m: Vector3 = base
	var prev_c: Color = c0
	for i: int in range(1, segs + 1):
		var t: float = float(i) / float(segs)
		var m: Vector3 = base + d * (length * t) + Vector3.UP * (lift * t - droop * t * t)
		var w: float = width * (sin(PI * minf(t * 0.9 + 0.1, 1.0)) * 0.75 + 0.25 * (1.0 - t))
		var l: Vector3 = m + side * w - Vector3.UP * (w * 0.25)
		var r: Vector3 = m - side * w - Vector3.UP * (w * 0.25)
		var cc: Color = c0.lerp(c1, t)
		for up: float in [1.0, -1.0]:
			var n: Vector3 = Vector3.UP * up
			kit.quad(prev_m, m, l, prev_l, n, n, n, n, prev_c, cc, cc, prev_c)
			kit.quad(prev_m, m, r, prev_r, n, n, n, n, prev_c, cc, cc, prev_c)
		prev_l = l
		prev_r = r
		prev_m = m
		prev_c = cc


## A wheel with its axle along Z: a rim, a hub and spokes.
static func wheel(kit: MeshKit, c: Vector3, r: float, w: float, rim: Color, hub: Color, spokes: int = 6) -> void:
	kit.cylinder(c - Vector3(0.0, 0.0, w * 0.5), c + Vector3(0.0, 0.0, w * 0.5), r, r, 10, rim, true, true)
	kit.cylinder(c - Vector3(0.0, 0.0, w * 0.7), c + Vector3(0.0, 0.0, w * 0.7), r * 0.28, r * 0.28, 6, hub, true, true)
	for i: int in spokes:
		var a: float = PI * float(i) / float(spokes)
		var o: Vector3 = Vector3(cos(a), sin(a), 0.0) * r * 0.95
		kit.cylinder(c - o, c + o, r * 0.05, r * 0.05, 4, hub, false, false)


## Tubes along a path of points, tapering from r0 to r1, with round joints.
static func path_tube(kit: MeshKit, pts: PackedVector3Array, r0: float, r1: float, c: Color, sides: int = 6) -> void:
	var n: int = pts.size()
	for i: int in n - 1:
		var ra: float = lerpf(r0, r1, float(i) / float(n - 1))
		var rb: float = lerpf(r0, r1, float(i + 1) / float(n - 1))
		kit.cylinder(pts[i], pts[i + 1], ra, rb, sides, c, false, true)
		if i > 0 and ra > 0.06:
			kit.sphere(pts[i], ra, c, sides, 3, true)


## A flat cloth panel from a (top left) to b (top right), hanging down h, double
## sided, with a gentle wave and an optional swallow tail.
static func cloth(kit: MeshKit, a: Vector3, b: Vector3, h: float, c: Color, wave: float = 0.1, tail: bool = false) -> void:
	var cols: int = 4
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized()
	for i: int in cols:
		var t0: float = float(i) / float(cols)
		var t1: float = float(i + 1) / float(cols)
		var z0: Vector3 = side * (sin(t0 * 6.0) * wave)
		var z1: Vector3 = side * (sin(t1 * 6.0) * wave)
		var top0: Vector3 = a.lerp(b, t0) + z0
		var top1: Vector3 = a.lerp(b, t1) + z1
		var drop0: float = h
		var drop1: float = h
		if tail:
			drop0 = h * (1.0 - 0.3 * (1.0 - absf(t0 - 0.5) * 2.0))
			drop1 = h * (1.0 - 0.3 * (1.0 - absf(t1 - 0.5) * 2.0))
		var bot0: Vector3 = top0 + Vector3(0.0, -drop0, 0.0)
		var bot1: Vector3 = top1 + Vector3(0.0, -drop1, 0.0)
		kit.quad_flat(top0, top1, bot1, bot0, c, side)
		kit.quad_flat(top0, top1, bot1, bot0, c, -side)


## A dark panel just under a tiled slope, so the gaps between tiles are not
## see-through.
static func underlay(kit: MeshKit, p00: Vector3, p10: Vector3, p11: Vector3, p01: Vector3, c: Color, hint: Vector3) -> void:
	var d: Vector3 = Vector3(0.0, -0.04, 0.0)
	kit.quad_flat(p00 + d, p10 + d, p11 + d, p01 + d, c, hint)


## A slim post at both ends of an edge piece (4 m long, centered on x = 0),
## 3.02 tall and half = half its width. Two walls that meet at a tile corner
## then close by themselves, from all four turns: the post is wider than the
## wall is thick. Every wall of a theme uses the same color, so posts of
## neighbors that overlap show no flicker.
static func wall_posts(kit: MeshKit, half: float, col: Color) -> void:
	for sx: float in [-2.0, 2.0]:
		kit.block(Vector3(sx - half, 0.0, -half), Vector3(sx + half, 3.02, half), col, 0.0)


## Makes a roof that has no posts fit a tile that stands on walls: shrinks it
## in x and z so nothing reaches past the 4 m tile (neighbors then meet edge to
## edge, with no overlap to flicker), and closes the eave with a low fascia
## ring that covers the wall tops (y 2.9 to 3.08, 0.15 wide) so no sky shows
## between the roof and the wall below.
static func roof_fit(kit: MeshKit, fascia: Color) -> void:
	var reach: float = 0.0
	for v: Vector3 in kit.verts:
		reach = maxf(reach, maxf(absf(v.x), absf(v.z)))
	if reach > 2.0:
		var s: float = 2.0 / reach
		kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(s, 1.0, s)), Vector3.ZERO))
	kit.block(Vector3(-2.0, 2.9, -2.0), Vector3(2.0, 3.08, -1.85), fascia, 0.0)
	kit.block(Vector3(-2.0, 2.9, 1.85), Vector3(2.0, 3.08, 2.0), fascia, 0.0)
	kit.block(Vector3(-2.0, 2.9, -1.85), Vector3(-1.85, 3.08, 1.85), fascia, 0.0)
	kit.block(Vector3(1.85, 2.9, -1.85), Vector3(2.0, 3.08, 1.85), fascia, 0.0)


## Slim corner posts under a roof (F, covers 4.2 by 4.2): four posts from the
## ground to the roof at y = 3.0, so the roof stands on a bare tile. They sit
## 0.25 m inside the roof edge, clear of a wall that lies along the middle of
## the tile, and inside the 3.8 m footprint rule. One plain box each, to keep
## the roofs inside their triangle budget; the second color is spare.
static func roof_posts(kit: MeshKit, post: Color, _trim: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x: float = sx * 1.85
			var z: float = sz * 1.85
			kit.block(Vector3(x - 0.08, 0.0, z - 0.08), Vector3(x + 0.08, 3.0, z + 0.08), post, 0.0)
