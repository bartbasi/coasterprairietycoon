# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StallKit
extends RefCounted
## Local helpers for the stall, shop and facility builders: the bright day
## palette, finish shortcuts and shapes the shared kit does not have (domes,
## tori, awnings, bulb strings, bunting, wavy discs). Every stall is one
## tile (4 by 4 m), front facing +Z.

const P_RED: String = "#F0353F"
const P_CORAL: String = "#FF6B57"
const P_ORANGE: String = "#FF9326"
const P_YELLOW: String = "#FFD02E"
const P_GOLD: String = "#F2B134"
const P_MINT: String = "#4EDBA6"
const P_TEAL: String = "#12B5B0"
const P_SKY: String = "#38B6FF"
const P_ROYAL: String = "#2B5BE3"
const P_VIOLET: String = "#8450E6"
const P_MAGENTA: String = "#E83E9C"
const P_PINK: String = "#FF8FC4"
const P_BLUSH: String = "#FFC2D9"
const P_WHITE: String = "#FFFFFF"
const P_WARM: String = "#FFF6E5"
const P_NAVY: String = "#22305C"
const P_LEAF: String = "#3FA34D"
const P_LIME: String = "#63BF4B"
const P_BROWN: String = "#8A4B2A"
const P_DARKBROWN: String = "#5A2E1B"
const P_TAN: String = "#E9A950"
const P_CREAM: String = "#F8E2B0"


## Matte color from a hex string, linear.
static func c(hex: String) -> Color:
	return ModelStyle.hex_lin(hex)


static func g(hex: String) -> Color:
	return ModelStyle.gloss(ModelStyle.hex_lin(hex))


static func m(hex: String) -> Color:
	return ModelStyle.metal(ModelStyle.hex_lin(hex))


static func gl(hex: String) -> Color:
	return ModelStyle.glass(ModelStyle.hex_lin(hex))


static func w(hex: String) -> Color:
	return ModelStyle.glow(ModelStyle.hex_lin(hex))


## A color lighter (f > 0) or darker (f < 0), keeping its finish alpha.
static func tone(col: Color, f: float) -> Color:
	var a: float = col.a
	var out: Color = col.lerp(Color.WHITE, f) if f >= 0.0 else col.lerp(Color(0.02, 0.02, 0.06), -f)
	out.a = a
	return out


## A turn that puts local +Y on world +Z (a lathe becomes a disc facing front).
static func face_front() -> Basis:
	return Basis(Vector3.RIGHT, PI * 0.5)


## A turn that puts local +Y on world +X (a lathe lies along x).
static func along_x() -> Basis:
	return Basis(Vector3.BACK, -PI * 0.5)


## A lathe at a position, with an optional turn.
static func spin_shape(kit: MeshKit, pos: Vector3, profile: PackedVector2Array, sides: int, col: Color, smooth: bool = true, rot: Basis = Basis.IDENTITY) -> void:
	kit.lathe(Transform3D(rot, pos), profile, sides, col, smooth)


## A dome (top half of a sphere) with radius r, scaled in y by sy. Open base.
static func dome(kit: MeshKit, center: Vector3, r: float, col: Color, sides: int = 10, rings: int = 4, sy: float = 1.0, rot: Basis = Basis.IDENTITY) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in rings + 1:
		var a: float = PI * 0.5 * float(j) / float(rings)
		prof.append(Vector2(r * cos(a), r * sin(a) * sy))
	kit.lathe(Transform3D(rot, center), prof, sides, col, true, 0.0, PackedColorArray(), 89.0)


## A smooth ball.
static func ball(kit: MeshKit, center: Vector3, r: float, col: Color, sides: int = 8, rings: int = 5, scale: Vector3 = Vector3.ONE, rot: Basis = Basis.IDENTITY) -> void:
	kit.sphere(center, r, col, sides, rings, true, scale, rot)


## A glowing bulb.
static func bulb(kit: MeshKit, p: Vector3, r: float, col: Color) -> void:
	kit.sphere(p, r, col, 5, 3, true)


## Bulbs in a row from a to b, colors cycling.
static func bulb_row(kit: MeshKit, a: Vector3, b: Vector3, count: int, r: float, cols: Array[Color], sag: float = 0.0) -> void:
	for i: int in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var p: Vector3 = a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		bulb(kit, p, r, cols[i % cols.size()])


## A torus around local Y, centered at the origin of xf. Tube angle 0 points
## outward, 90 degrees up. Only the tube arc a0 to a1 (radians) is built, and
## wave_amp / wave_freq make the arc end wobble around the ring (icing edge).
static func torus(kit: MeshKit, xf: Transform3D, big_r: float, tube_r: float, col: Color, ring_sides: int = 16, tube_sides: int = 8, a0: float = 0.0, a1: float = TAU, wave_amp: float = 0.0, wave_freq: float = 0.0) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	var full: bool = a1 - a0 >= TAU - 0.001
	for i: int in ring_sides:
		var th0: float = TAU * float(i) / float(ring_sides)
		var th1: float = TAU * float(i + 1) / float(ring_sides)
		var e0: float = a1 + wave_amp * sin(th0 * wave_freq)
		var e1: float = a1 + wave_amp * sin(th1 * wave_freq)
		for j: int in tube_sides:
			var f0: float = float(j) / float(tube_sides)
			var f1: float = float(j + 1) / float(tube_sides)
			var s00: float = lerpf(a0, e0, f0)
			var s01: float = lerpf(a0, e0, f1)
			var s10: float = lerpf(a0, e1, f0)
			var s11: float = lerpf(a0, e1, f1)
			if full:
				s00 = a0 + (a1 - a0) * f0
				s01 = a0 + (a1 - a0) * f1
				s10 = s00
				s11 = s01
			var q: Array[Vector3] = [_tp(xf, big_r, tube_r, th0, s00), _tp(xf, big_r, tube_r, th1, s10), _tp(xf, big_r, tube_r, th1, s11), _tp(xf, big_r, tube_r, th0, s01)]
			var n: Array[Vector3] = [_tn(nb, th0, s00), _tn(nb, th1, s10), _tn(nb, th1, s11), _tn(nb, th0, s01)]
			kit.quad(q[0], q[1], q[2], q[3], n[0], n[1], n[2], n[3], col, col, col, col)


static func _tp(xf: Transform3D, big_r: float, tube_r: float, th: float, s: float) -> Vector3:
	var out: Vector3 = Vector3(cos(th), 0.0, sin(th))
	return xf * (out * (big_r + tube_r * cos(s)) + Vector3.UP * (tube_r * sin(s)))


static func _tn(nb: Basis, th: float, s: float) -> Vector3:
	var out: Vector3 = Vector3(cos(th), 0.0, sin(th))
	return (nb * (out * cos(s) + Vector3.UP * sin(s))).normalized()


## A disc with a wobbling rim, in the XZ plane, thickness t from y up. Used for
## lettuce, cheese skirts and icing.
static func wavy_disc(kit: MeshKit, center: Vector3, r: float, amp: float, waves: float, t: float, col: Color, segs: int = 16) -> void:
	for i: int in segs:
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var r0: float = r + amp * sin(a0 * waves)
		var r1: float = r + amp * sin(a1 * waves)
		var p0: Vector3 = center + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
		var p1: Vector3 = center + Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)
		var up: Vector3 = Vector3(0.0, t, 0.0)
		kit.tri_flat(center + up, p0 + up, p1 + up, col, Vector3.UP)
		kit.tri_flat(center, p0, p1, col, Vector3.DOWN)
		var mid: Vector3 = (p0 + p1) * 0.5 - center
		mid.y = 0.0
		kit.quad_flat(p0, p1, p1 + up, p0 + up, col, mid)


## A flat shape (points in x, y) extruded toward the viewer from z0 to z1,
## standing upright. xf moves and turns the whole thing.
static func plate(kit: MeshKit, pts: PackedVector2Array, z0: float, z1: float, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var flipped: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		flipped.append(Vector2(p.x, -p.y))
	var base: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, z0))
	kit.extrude(flipped, 0.0, z1 - z0, col, xf * base)


## A flat disc facing front with a given thickness, centered at p.
static func disc(kit: MeshKit, p: Vector3, r: float, thick: float, col: Color, sides: int = 14) -> void:
	kit.lathe(Transform3D(face_front(), p - Vector3(0.0, 0.0, thick * 0.5)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, thick), Vector2(0.0, thick)]), sides, col, false)


## A disc facing front with a rounded edge (a button, a lens, a coin).
static func coin(kit: MeshKit, p: Vector3, r: float, thick: float, col: Color, sides: int = 16, xf_rot: Basis = Basis.IDENTITY) -> void:
	var h: float = thick * 0.5
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, -h), Vector2(r * 0.9, -h), Vector2(r, -h * 0.4), Vector2(r, h * 0.4), Vector2(r * 0.9, h), Vector2(0.0, h)])
	kit.lathe(Transform3D(xf_rot * face_front(), p), prof, sides, col, true, 0.0, PackedColorArray(), 40.0)


## A tube through a list of points, smooth, round section.
static func tube(kit: MeshKit, pts: PackedVector3Array, r: float, col: Color, sides: int = 6, taper: float = 1.0) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for i: int in n:
		var d: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var ref: Vector3 = Vector3.UP if absf(d.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var rt: Vector3 = d.cross(ref).normalized()
		var up: Vector3 = rt.cross(d).normalized()
		var s: float = lerpf(1.0, taper, float(i) / float(n - 1))
		rights.append(rt * s)
		ups.append(up * s)
	kit.sweep(pts, rights, ups, MeshKit.ring_shape(r, sides), Vector2.ZERO, col, true)


## Catmull-Rom samples through control points.
static func spline(ctrl: PackedVector3Array, per: int) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var n: int = ctrl.size()
	for i: int in n - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, n - 1)]
		for k: int in per:
			var t: float = float(k) / float(per)
			out.append(p1.cubic_interpolate(p2, p0, p3, t))
	out.append(ctrl[n - 1])
	return out


## A sloped striped awning from the wall (y_back, z_back) down and out to the
## hem (y_front, z_front), x0 to x1, with a scalloped hem and a bulb on each
## point. Returns nothing. count panels alternate col_a and col_b.
static func awning(kit: MeshKit, x0: float, x1: float, y_back: float, z_back: float, y_front: float, z_front: float, col_a: Color, col_b: Color, count: int, bulbs: bool = true, bulb_col: Color = Color.WHITE) -> void:
	var step: float = (x1 - x0) / float(count)
	var drop: float = minf(step * 0.5, 0.3)
	for i: int in count:
		var xa: float = x0 + step * float(i)
		var xb: float = xa + step
		var col: Color = col_a if i % 2 == 0 else col_b
		var a: Vector3 = Vector3(xa, y_back, z_back)
		var b: Vector3 = Vector3(xb, y_back, z_back)
		var cc: Vector3 = Vector3(xb, y_front, z_front)
		var d: Vector3 = Vector3(xa, y_front, z_front)
		kit.quad_flat(a, b, cc, d, col, Vector3.UP)
		kit.quad_flat(a, b, cc, d, tone(col, -0.2), Vector3.DOWN)
		var xm: float = (xa + xb) * 0.5
		for s: int in 4:
			var t0: float = PI * float(s) / 4.0
			var t1: float = PI * float(s + 1) / 4.0
			var q0: Vector3 = Vector3(xm + cos(t0) * step * 0.5, y_front - sin(t0) * drop, z_front)
			var q1: Vector3 = Vector3(xm + cos(t1) * step * 0.5, y_front - sin(t1) * drop, z_front)
			var mid: Vector3 = Vector3(xm, y_front, z_front)
			kit.tri_flat(mid, q0, q1, col, Vector3(0.0, 0.0, 1.0))
			kit.tri_flat(mid, q0, q1, tone(col, -0.2), Vector3(0.0, 0.0, -1.0))
		if bulbs:
			bulb(kit, Vector3(xm, y_front - drop - 0.05, z_front + 0.03), 0.07, bulb_col)


## Triangle flags along a sagging line from a to b.
static func bunting(kit: MeshKit, a: Vector3, b: Vector3, count: int, cols: Array[Color], sag: float = 0.2, size: float = 0.2) -> void:
	var prev: Vector3 = a
	for i: int in count + 1:
		var t: float = float(i) / float(count)
		var p: Vector3 = a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		if i > 0:
			kit.cylinder(prev, p, 0.012, 0.012, 3, Color(0.1, 0.1, 0.12, 1.0), false, false)
			var mid: Vector3 = (prev + p) * 0.5
			var col: Color = cols[(i - 1) % cols.size()]
			var tip: Vector3 = mid + Vector3(0.0, -size * 1.6, 0.0)
			kit.tri_flat(prev, p, tip, col, Vector3(0.0, 0.3, 1.0))
			kit.tri_flat(prev, p, tip, col, Vector3(0.0, 0.3, -1.0))
		prev = p


## A chalk menu board on a stand, facing front, with little picture dots.
static func menu_board(kit: MeshKit, p: Vector3, size: Vector2, frame: Color, dots: Array[Color]) -> void:
	var hx: float = size.x * 0.5
	kit.block(p + Vector3(-hx, 0.0, -0.04), p + Vector3(-hx + 0.06, size.y, 0.04), frame)
	kit.block(p + Vector3(hx - 0.06, 0.0, -0.04), p + Vector3(hx, size.y, 0.04), frame)
	kit.block(p + Vector3(-hx, size.y * 0.35, -0.05), p + Vector3(hx, size.y, 0.05), frame)
	kit.block(p + Vector3(-hx + 0.05, size.y * 0.35 + 0.05, 0.0), p + Vector3(hx - 0.05, size.y - 0.05, 0.07), c(P_NAVY))
	for i: int in dots.size():
		var cx: float = -hx + 0.18 + (size.x - 0.36) * (float(i) + 0.5) / float(dots.size())
		var cy: float = p.y + size.y * 0.7
		kit.sphere(Vector3(p.x + cx, cy, p.z + 0.08), 0.07, dots[i], 6, 3, true)
		kit.block(Vector3(p.x + cx - 0.08, cy - 0.17, p.z + 0.07), Vector3(p.x + cx + 0.08, cy - 0.13, p.z + 0.1), c(P_WARM))


## A wooden crate with a lighter lid band.
static func crate(kit: MeshKit, p: Vector3, half: Vector3, col: Color, goods: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	kit.block(p - Vector3(half.x, 0.0, half.z), p + Vector3(half.x, half.y * 2.0, half.z), col, 0.03, 1)
	kit.block(p + Vector3(-half.x - 0.02, half.y * 1.5, -half.z - 0.02), p + Vector3(half.x + 0.02, half.y * 1.7, half.z + 0.02), tone(col, 0.25))
	if goods.a > 0.0:
		for i: int in 3:
			var gx: float = -half.x * 0.6 + half.x * 0.6 * float(i)
			ball(kit, p + Vector3(gx, half.y * 2.0 + 0.05, 0.0), minf(half.x, half.z) * 0.4, goods, 6, 3)


## A small stool.
static func stool(kit: MeshKit, p: Vector3, col: Color) -> void:
	kit.cylinder(p, p + Vector3(0.0, 0.6, 0.0), 0.05, 0.05, 5, m(P_WHITE))
	kit.cylinder(p + Vector3(0.0, 0.6, 0.0), p + Vector3(0.0, 0.7, 0.0), 0.2, 0.2, 10, col)


## A flower pot with a round bloom.
static func pot(kit: MeshKit, p: Vector3, col: Color, bloom: Color) -> void:
	spin_shape(kit, p, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.2, 0.3), Vector2(0.0, 0.3)]), 8, col, false)
	ball(kit, p + Vector3(0.0, 0.42, 0.0), 0.2, c(P_LEAF), 7, 4)
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0
		ball(kit, p + Vector3(cos(a) * 0.14, 0.5, sin(a) * 0.14), 0.07, bloom, 5, 3)


## A puff of steam made of three balls, bottom first.
static func steam(kit: MeshKit, p: Vector3, r: float) -> void:
	var cl: Color = Color(1.0, 1.0, 1.0, 1.0)
	ball(kit, p, r, cl, 7, 4)
	ball(kit, p + Vector3(r * 0.5, r * 1.5, 0.0), r * 0.8, cl, 7, 4)
	ball(kit, p + Vector3(-r * 0.2, r * 2.7, 0.0), r * 0.6, cl, 6, 3)


## A repeatable pseudo random number in 0..1 from an index, so builds repeat.
static func rnd(i: int, salt: int = 0) -> float:
	return fposmod(sin(float(i * 127 + salt * 311) * 12.9898) * 43758.5453, 1.0)


## A half pipe: the lower half of a tube along local X, open on top. Outer
## radius r, wall t, length len. Used for taco shells, canoes and gutters.
static func half_pipe(kit: MeshKit, xf: Transform3D, r: float, t: float, len: float, col: Color, segs: int = 10, inner_col: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var nb: Basis = xf.basis.inverse().transposed()
	var ic: Color = inner_col if inner_col.a > 0.0 else col
	var h: float = len * 0.5
	for i: int in segs:
		var a0: float = PI + PI * float(i) / float(segs)
		var a1: float = PI + PI * float(i + 1) / float(segs)
		var o0: Vector3 = Vector3(0.0, sin(a0), cos(a0))
		var o1: Vector3 = Vector3(0.0, sin(a1), cos(a1))
		var ri: float = r - t
		kit.quad(xf * (o0 * r + Vector3(-h, 0.0, 0.0)), xf * (o0 * r + Vector3(h, 0.0, 0.0)), xf * (o1 * r + Vector3(h, 0.0, 0.0)), xf * (o1 * r + Vector3(-h, 0.0, 0.0)), nb * o0, nb * o0, nb * o1, nb * o1, col, col, col, col)
		kit.quad(xf * (o0 * ri + Vector3(-h, 0.0, 0.0)), xf * (o0 * ri + Vector3(h, 0.0, 0.0)), xf * (o1 * ri + Vector3(h, 0.0, 0.0)), xf * (o1 * ri + Vector3(-h, 0.0, 0.0)), nb * -o0, nb * -o0, nb * -o1, nb * -o1, ic, ic, ic, ic)
		for s: float in [-1.0, 1.0]:
			var en: Vector3 = nb * Vector3(s, 0.0, 0.0)
			kit.quad_flat(xf * (o0 * r + Vector3(s * h, 0.0, 0.0)), xf * (o1 * r + Vector3(s * h, 0.0, 0.0)), xf * (o1 * ri + Vector3(s * h, 0.0, 0.0)), xf * (o0 * ri + Vector3(s * h, 0.0, 0.0)), col, en)
	# Rim at the two top edges.
	for sd: float in [0.0, 1.0]:
		var a: float = PI if sd == 0.0 else TAU
		var o: Vector3 = Vector3(0.0, sin(a), cos(a))
		kit.quad_flat(xf * (o * r + Vector3(-h, 0.0, 0.0)), xf * (o * r + Vector3(h, 0.0, 0.0)), xf * (o * (r - t) + Vector3(h, 0.0, 0.0)), xf * (o * (r - t) + Vector3(-h, 0.0, 0.0)), col, nb * Vector3.UP)


## A capsule-ish drip: a stretched ball hanging from p, length len.
static func drip(kit: MeshKit, p: Vector3, r: float, len: float, col: Color) -> void:
	kit.cylinder(p, p + Vector3(0.0, -len, 0.0), r, r, 6, col, false, true)
	ball(kit, p + Vector3(0.0, -len, 0.0), r * 1.25, col, 6, 4)


## Scales everything added since index start about a point.
static func scale_about(kit: MeshKit, start: int, o: Vector3, s: float) -> void:
	var sc: Vector3 = Vector3(s, s, s)
	kit.transform_from(start, Transform3D(Basis.from_scale(sc), o - sc * o))


## A drumstick along local +Y from the knuckle at the origin. Meat is a
## teardrop and the bone sticks out the bottom.
static func drumstick(kit: MeshKit, xf: Transform3D, meat: Color, crisp: Color, bone: Color) -> void:
	kit.lathe(xf, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 1.5)]), 6, bone, true)
	kit.sphere(xf * Vector3(0.12, 0.0, 0.0), 0.15, bone, 7, 4, true)
	kit.sphere(xf * Vector3(-0.12, 0.0, 0.0), 0.15, bone, 7, 4, true)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 1.1), Vector2(0.17, 1.12), Vector2(0.3, 1.35), Vector2(0.55, 1.85), Vector2(0.72, 2.4), Vector2(0.66, 2.9), Vector2(0.4, 3.25), Vector2(0.0, 3.35)])
	kit.lathe(xf, prof, 10, meat, true)
	for i: int in 7:
		var a: float = TAU * rnd(i, 21)
		var y: float = 1.7 + 1.4 * rnd(i, 22)
		var rr: float = 0.55 + 0.1 * rnd(i, 23)
		kit.sphere(xf * Vector3(cos(a) * rr, y, sin(a) * rr), 0.11, crisp, 5, 3, true)
