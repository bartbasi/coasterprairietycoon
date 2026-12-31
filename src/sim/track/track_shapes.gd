# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackShapes
extends RefCounted
## Center lines and rail frames for the piece catalog, worked out once.
##
## Local space: a piece starts at the origin heading -Z, right is +X, up is +Y.
## A frame is a Basis with x right, y up and z pointing back (forward is -z).
## Every shape brings its curvature to zero at both ends, so position,
## direction, roll and curvature all carry across a join with no kink, and g
## values have no spike there.

## Meters between stored samples.
const STEP: float = 0.25
## Integration steps per stored sample.
const FINE: int = 8
## atan(0.5): the gentle slope, 2 m per 4 m tile.
const GENTLE: float = 0.4636476090008061
## atan(2): the steep slope, 8 m per tile.
const STEEP: float = 1.1071487177940904
## Share of a curve spent easing its curvature in, and again easing out.
const CURVE_EASE: float = 0.25
## Ramp share of a slope transition, both sides of its middle together.
const SLOPE_EASE: float = 0.6
## Half the width of the swept volume that decides which tiles a piece covers.
const HALF_WIDTH: float = 0.8


static func pitch(slope: int) -> float:
	match slope:
		1:
			return GENTLE
		2:
			return STEEP
		3:
			return PI * 0.5
		-1:
			return -GENTLE
		-2:
			return -STEEP
		-3:
			return -PI * 0.5
	return 0.0


## Positive leans right.
static func roll(bank: int) -> float:
	match bank:
		1:
			return PI / 6.0
		2:
			return PI / 3.0
		-1:
			return -PI / 6.0
		-2:
			return -PI / 3.0
	return 0.0


## Heading psi turns right when it grows; 0 is straight ahead (-Z).
static func forward(psi: float, theta: float) -> Vector3:
	var c: float = cos(theta)
	return Vector3(sin(psi) * c, sin(theta), -cos(psi) * c)


## The rail frame for a heading, a pitch (nose up positive) and a roll (lean
## right positive).
static func frame(psi: float, theta: float, beta: float) -> Basis:
	var h: Vector3 = Vector3(sin(psi), 0.0, -cos(psi))
	var r: Vector3 = Vector3(cos(psi), 0.0, sin(psi))
	var f: Vector3 = h * cos(theta) + Vector3.UP * sin(theta)
	var u0: Vector3 = Vector3.UP * cos(theta) - h * sin(theta)
	var up: Vector3 = u0 * cos(beta) + r * sin(beta)
	var right: Vector3 = r * cos(beta) - u0 * sin(beta)
	return Basis(right, up, -f)


## 6t^5 - 15t^4 + 10t^3: zero slope and zero curvature at both ends.
static func smoother(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## The integral of smoother() from 0 to t.
static func smoother_area(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * x * x * (x * (x - 3.0) + 2.5)


## A curvature bump that ramps up over the first share a, holds, and ramps
## down over the last share b, integrated from 0 to u and scaled to end at 1.
static func ease_area(u: float, a: float, b: float) -> float:
	var area: float = 1.0 - 0.5 * a - 0.5 * b
	var w: float = 0.0
	if u <= 0.0:
		return 0.0
	if u >= 1.0:
		return 1.0
	if u <= a:
		w = a * smoother_area(u / a)
	elif u <= 1.0 - b:
		w = 0.5 * a + (u - a)
	else:
		w = 0.5 * a + (1.0 - b - a) + b * (0.5 - smoother_area((1.0 - u) / b))
	return w / area


# Solvers --------------------------------------------------------------------

## Mean cos and sin of a slope transition's pitch, per meter of length.
## total: the share of the length spent easing in and out together.
## solve_slope calls this 51 times over 600 points, so ease_area and
## smoother_area are written out here, the same sums in the same order, and
## what stays the same for every point is worked out once. The points never
## reach 0 or 1, so ease_area's ends are left out.
static func _slope_means(theta0: float, theta1: float, a: float, total: float = SLOPE_EASE) -> PackedFloat64Array:
	var n: int = 600
	var sx: float = 0.0
	var sy: float = 0.0
	var b: float = total - a
	var area: float = 1.0 - 0.5 * a - 0.5 * b
	var held: float = 1.0 - b
	var span: float = theta1 - theta0
	for k: int in n:
		var u: float = (k + 0.5) / n
		var w: float = 0.0
		if u <= a:
			var x: float = clampf(u / a, 0.0, 1.0)
			w = a * (x * x * x * x * (x * (x - 3.0) + 2.5))
		elif u <= held:
			w = 0.5 * a + (u - a)
		else:
			var x: float = clampf((1.0 - u) / b, 0.0, 1.0)
			w = 0.5 * a + (1.0 - b - a) + b * (0.5 - x * x * x * x * (x * (x - 3.0) + 2.5))
		var th: float = theta0 + span * (w / area)
		sx += cos(th)
		sy += sin(th)
	return PackedFloat64Array([sx / n, sy / n])


## The ramp share before the middle that makes a slope transition rise
## exactly rise meters over run meters.
static func solve_slope(theta0: float, theta1: float, run: float, rise: float, total: float = SLOPE_EASE) -> float:
	var want: float = rise / run
	var lo: float = 0.02
	var hi: float = total - 0.02
	var m_lo: PackedFloat64Array = _slope_means(theta0, theta1, lo, total)
	var f_lo: float = m_lo[1] / m_lo[0] - want
	for i: int in 50:
		var mid: float = 0.5 * (lo + hi)
		var m: PackedFloat64Array = _slope_means(theta0, theta1, mid, total)
		var f_mid: float = m[1] / m[0] - want
		if (f_mid < 0.0) == (f_lo < 0.0):
			lo = mid
			f_lo = f_mid
		else:
			hi = mid
	return 0.5 * (lo + hi)


## Mean cos of the heading over a quarter turn that eases in and out.
static func turn_cos_mean(total: float) -> float:
	var n: int = 800
	var s: float = 0.0
	for k: int in n:
		s += cos(total * ease_area((k + 0.5) / n, CURVE_EASE, CURVE_EASE))
	return s / n


## S-bend heading psi = d sin^2(pi u). Returns [d, length] for a shift of
## side meters over run meters.
static func solve_sbend(run: float, side: float) -> PackedFloat64Array:
	var lo: float = 0.01
	var hi: float = 1.4
	var want: float = side / run
	var cos_mean: float = 1.0
	var n: int = 600
	# sin(pi u) at each point, the same for every d tried.
	var s: PackedFloat64Array = PackedFloat64Array()
	s.resize(n)
	for k: int in n:
		s[k] = sin(PI * (k + 0.5) / n)
	for i: int in 50:
		var mid: float = 0.5 * (lo + hi)
		var sx: float = 0.0
		var sy: float = 0.0
		for k: int in n:
			var sk: float = s[k]
			var psi: float = mid * sk * sk
			sx += cos(psi)
			sy += sin(psi)
		cos_mean = sx / n
		if sy / sx < want:
			lo = mid
		else:
			hi = mid
	return PackedFloat64Array([0.5 * (lo + hi), run / cos_mean])


## A quarter turn of plan radius r on a gentle slope. Its pitch is the gentle
## one at both ends, eased by delta sin^2(pi u) in the middle so the turn
## climbs a whole number of meters. Returns [length, delta] for a climb of
## rise meters (pass the size; the caller picks up or down).
static func solve_sloped_curve(radius: float, rise: float) -> PackedFloat64Array:
	# At each of the 800 points, what is the same for every delta tried:
	# sin(pi u), and the cosine of the heading.
	var n: int = 800
	var s: PackedFloat64Array = PackedFloat64Array()
	var turned: PackedFloat64Array = PackedFloat64Array()
	s.resize(n)
	turned.resize(n)
	for k: int in n:
		var u: float = (k + 0.5) / n
		s[k] = sin(PI * u)
		turned[k] = cos(PI * 0.5 * ease_area(u, CURVE_EASE, CURVE_EASE))
	var lo: float = -0.3
	var hi: float = 0.3
	for i: int in 50:
		var mid: float = 0.5 * (lo + hi)
		var means: Vector2 = _sloped_curve_means(mid, s, turned)
		if radius / means.x * means.y < absf(rise):
			lo = mid
		else:
			hi = mid
	var delta: float = 0.5 * (lo + hi)
	return PackedFloat64Array([radius / _sloped_curve_means(delta, s, turned).x, delta])


## For solve_sloped_curve: per meter of length, the mean forward distance
## (x) and the mean climb (y) of the sloped quarter turn. s and turned hold
## sin(pi u) and the cosine of the heading at each point.
static func _sloped_curve_means(delta: float, s: PackedFloat64Array, turned: PackedFloat64Array) -> Vector2:
	var n: int = s.size()
	var sc: float = 0.0
	var sy: float = 0.0
	for k: int in n:
		var sk: float = s[k]
		var theta: float = GENTLE + delta * sk * sk
		sc += cos(theta) * turned[k]
		sy += sin(theta)
	return Vector2(sc / n, sy / n)


## Helix: a half turn of radius r that climbs rise meters with pitch
## theta_max sin^2(pi u). Returns [length, theta_max].
static func solve_helix(radius: float, rise: float) -> PackedFloat64Array:
	var length: float = radius * PI
	var theta_max: float = 0.0
	var n: int = 800
	var half: int = n / 2
	# What stays the same from one try to the next is worked out once: the
	# sines at each point, and the climb sum for each pitch tried, since a
	# round tries many of the last round's pitches again.
	var s: PackedFloat64Array = PackedFloat64Array()
	s.resize(n)
	for k: int in n:
		s[k] = sin(PI * (k + 0.5) / n)
	var s_half: PackedFloat64Array = PackedFloat64Array()
	var turned: PackedFloat64Array = PackedFloat64Array()
	s_half.resize(half)
	turned.resize(half)
	for k: int in half:
		var u: float = (k + 0.5) / n
		s_half[k] = sin(PI * u)
		turned[k] = sin(PI * ease_area(u, CURVE_EASE, CURVE_EASE))
	var sums: Dictionary = {}
	for round_no: int in 8:
		# Pitch for the height at this length.
		var lo: float = 0.0
		var hi: float = 1.2
		for i: int in 50:
			var mid: float = 0.5 * (lo + hi)
			var sy: float = 0.0
			if sums.has(mid):
				sy = sums[mid]
			else:
				for k: int in n:
					var sk: float = s[k]
					sy += sin(mid * sk * sk)
				sums[mid] = sy
			if sy / n * length < absf(rise):
				lo = mid
			else:
				hi = mid
		theta_max = 0.5 * (lo + hi)
		# Length so the middle of the turn sits on the line half way across.
		var side: float = 0.0
		for k: int in half:
			var sk: float = s_half[k]
			side += turned[k] * cos(theta_max * sk * sk)
		length = radius / (side / n)
	return PackedFloat64Array([length, theta_max])


# Builders -------------------------------------------------------------------

## Fills a piece's samples from a curve given by its angles. angles(u) gives
## Vector3(heading, pitch, roll) at u = distance / length. The end lands
## exactly on exit (any tiny error is spread along the piece). step is the
## meters between samples: a very tight piece stores them closer together,
## so its curvature still changes smoothly from one sample to the next.
static func from_angles(piece: TrackPiece, length: float, angles: Callable, exit: Vector3, step: float = STEP) -> void:
	var n: int = maxi(1, ceili(length / step - 0.0001))
	var m: int = n * FINE
	var ds: float = length / m
	var x: float = 0.0
	var y: float = 0.0
	var z: float = 0.0
	var points: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
	for k: int in m:
		var a: Vector3 = angles.call((k + 0.5) / m)
		var c: float = cos(a.y)
		x += sin(a.x) * c * ds
		y += sin(a.y) * ds
		z += -cos(a.x) * c * ds
		if (k + 1) % FINE == 0:
			points.append(Vector3(x, y, z))
	var miss: Vector3 = exit - Vector3(x, y, z)
	var rots: PackedVector4Array = PackedVector4Array()
	var curvs: PackedVector3Array = PackedVector3Array()
	var du: float = 0.25 / m
	for i: int in n + 1:
		var u: float = float(i) / n
		points[i] = points[i] + miss * u
		var a: Vector3 = angles.call(u)
		var q: Quaternion = frame(a.x, a.y, a.z).get_rotation_quaternion()
		rots.append(Vector4(q.x, q.y, q.z, q.w))
		if i == 0 or i == n:
			curvs.append(Vector3.ZERO)
		else:
			var a0: Vector3 = angles.call(u - du)
			var a1: Vector3 = angles.call(u + du)
			curvs.append((forward(a1.x, a1.y) - forward(a0.x, a0.y)) / (2.0 * du * length))
	points[n] = exit
	piece.length = length
	piece.step = length / n
	piece.pos = points
	piece.rot = rots
	piece.curv = curvs


## Fills a piece's samples from fine points and reference up vectors. The
## samples are spaced evenly by length along the points. The first and last
## frames are set to start and finish exactly.
static func from_points(piece: TrackPiece, points: PackedVector3Array, ups: PackedVector3Array, exit: Vector3, start: Basis, finish: Basis, step_size: float = STEP) -> void:
	var m: int = points.size() - 1
	var cum: PackedFloat64Array = PackedFloat64Array()
	cum.resize(m + 1)
	cum[0] = 0.0
	for k: int in m:
		cum[k + 1] = cum[k] + points[k].distance_to(points[k + 1])
	var total: float = cum[m]
	var tangents: PackedVector3Array = PackedVector3Array()
	tangents.resize(m + 1)
	for k: int in m + 1:
		var a: Vector3 = points[maxi(0, k - 1)]
		var b: Vector3 = points[mini(m, k + 1)]
		tangents[k] = (b - a).normalized()
	var n: int = maxi(1, ceili(total / step_size - 0.0001))
	var step: float = total / n
	var out_pos: PackedVector3Array = PackedVector3Array()
	var out_fwd: PackedVector3Array = PackedVector3Array()
	var rots: PackedVector4Array = PackedVector4Array()
	var j: int = 0
	var miss: Vector3 = exit - points[m]
	for i: int in n + 1:
		var s: float = step * i
		while j < m - 1 and cum[j + 1] < s:
			j += 1
		var span: float = cum[j + 1] - cum[j]
		var t: float = 0.0 if span <= 0.0 else clampf((s - cum[j]) / span, 0.0, 1.0)
		var p: Vector3 = points[j].lerp(points[j + 1], t) + miss * (s / total)
		var f: Vector3 = tangents[j].lerp(tangents[j + 1], t).normalized()
		var up_ref: Vector3 = ups[j].lerp(ups[j + 1], t)
		var basis: Basis
		if i == 0:
			basis = start
		elif i == n:
			basis = finish
			p = exit
		else:
			var up: Vector3 = (up_ref - f * up_ref.dot(f)).normalized()
			basis = Basis(f.cross(up), up, -f)
		var q: Quaternion = basis.get_rotation_quaternion()
		out_pos.append(p)
		out_fwd.append(-basis.z)
		rots.append(Vector4(q.x, q.y, q.z, q.w))
	var curvs: PackedVector3Array = PackedVector3Array()
	for i: int in n + 1:
		if i == 0 or i == n:
			curvs.append(Vector3.ZERO)
		else:
			curvs.append((out_fwd[i + 1] - out_fwd[i - 1]) / (2.0 * step))
	piece.length = total
	piece.step = step
	piece.pos = out_pos
	piece.rot = rots
	piece.curv = curvs


## Works out which tiles a piece covers and the rail heights over each, from
## its samples: for each tile [forward, right, upright low, upright high,
## inverted low, inverted high], heights relative to the entry rail. A side
## with no samples holds low 1e9 and high -1e9.
static func cover(piece: TrackPiece) -> void:
	# found[tile] is where the tile's four heights start in boxes (upright
	# low and high, inverted low and high), so a sample changes them in place.
	var found: Dictionary = {}
	var boxes: PackedFloat64Array = PackedFloat64Array()
	var order: Array[Vector2i] = []
	var top: float = -1.0e9
	var bottom: float = 1.0e9
	var pos: PackedVector3Array = piece.pos
	var rot: PackedVector4Array = piece.rot
	var length: float = piece.length
	var step: float = piece.step
	var n: int = pos.size() - 1
	var samples: int = maxi(2, ceili(length / STEP) * 2)
	for i: int in samples + 1:
		var d: float = clampf(length * float(i) / samples, 0.01, length - 0.01)
		var at: float = d / step
		var k: int = clampi(int(at), 0, n - 1)
		var t: float = at - k
		var p: Vector3 = pos[k].lerp(pos[k + 1], t)
		var q0: Vector4 = rot[k]
		var q1: Vector4 = rot[k + 1]
		var b: Basis = Basis(Quaternion(q0.x, q0.y, q0.z, q0.w).slerp(Quaternion(q1.x, q1.y, q1.z, q1.w), t))
		top = maxf(top, p.y)
		bottom = minf(bottom, p.y)
		var side: Vector3 = Vector3(b.x.x, 0.0, b.x.z)
		if side.length() < 0.1:
			side = Vector3(-b.z.z, 0.0, b.z.x)
		side = side.normalized()
		var at_low: int = 2 if b.y.y < 0.0 else 0
		for w: float in [-HALF_WIDTH, 0.0, HALF_WIDTH]:
			var c: Vector3 = p + side * w
			var tile: Vector2i = Vector2i(floori(-c.z / 4.0), floori((c.x + 2.0) / 4.0))
			var slot: int = found.get(tile, -1)
			if slot < 0:
				slot = boxes.size()
				found[tile] = slot
				order.append(tile)
				boxes.append(1.0e9)
				boxes.append(-1.0e9)
				boxes.append(1.0e9)
				boxes.append(-1.0e9)
			boxes[slot + at_low] = minf(boxes[slot + at_low], p.y)
			boxes[slot + at_low + 1] = maxf(boxes[slot + at_low + 1], p.y)
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	var tiles: Array[PackedFloat64Array] = []
	for tile: Vector2i in order:
		var slot: int = found[tile]
		tiles.append(PackedFloat64Array([tile.x, tile.y, boxes[slot], boxes[slot + 1], boxes[slot + 2], boxes[slot + 3]]))
	piece.tiles = tiles
	piece.top = top
	piece.bottom = bottom
