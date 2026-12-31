# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The pitch coaster as one closed circuit of analytic pieces: station, turn,
## chain lift, crest turn, first drop, vertical loop, banked turn and the run
## back into the station. Sampled into frames (position, forward, up, right)
## about every half meter. World units are meters; flat ground is y = 0.

enum Part { STATION, TURN, LIFT, CREST, DROP, LOOP, RUN, BANKED, BRAKE }

const STATION_Y: float = 0.9
const LOOP_X: float = 32.0
const LOOP_Z: float = 4.0
const LOOP_RH: float = 6.5
const LOOP_RV: float = 8.0
const LOOP_SHIFT: float = 4.0
const LOOP_BASE: float = 1.5
const LIFT_TOP: float = 20.0

var pos: PackedVector3Array = PackedVector3Array()
var fwd: PackedVector3Array = PackedVector3Array()
var up: PackedVector3Array = PackedVector3Array()
var right: PackedVector3Array = PackedVector3Array()
var part: PackedInt32Array = PackedInt32Array()
## Distance along the track at each sample.
var dist: PackedFloat32Array = PackedFloat32Array()
## Loop angle at each loop sample, else -1.
var loop_theta: PackedFloat32Array = PackedFloat32Array()

var _hints: PackedVector3Array = PackedVector3Array()


func _init() -> void:
	_build()
	_frames()


func _add(p: Vector3, hint: Vector3, which: int, theta: float = -1.0) -> void:
	if pos.size() > 0 and pos[pos.size() - 1].distance_to(p) < 0.05:
		return
	pos.append(p)
	_hints.append(hint.normalized())
	part.append(which)
	loop_theta.append(theta)


static func _ease_profile(t: float, y0: float, y1: float, ease_frac: float) -> float:
	# A slope that eases in and out: constant in the middle, zero at the ends.
	# Built from the integral of a trapezoid speed curve.
	var e: float = ease_frac
	var total: float = 1.0 - e
	var s: float
	if t < e:
		s = t * t / (2.0 * e)
	elif t > 1.0 - e:
		var u: float = 1.0 - t
		s = total - u * u / (2.0 * e)
	else:
		s = e * 0.5 + (t - e)
	return y0 + (y1 - y0) * s / total


static func _bank_hint(center_dir: Vector3, angle_deg: float) -> Vector3:
	var a: float = deg_to_rad(angle_deg)
	return Vector3.UP * cos(a) + center_dir.normalized() * sin(a)


func _build() -> void:
	var y0: float = STATION_Y
	# Brake run and station, heading +x at z = 50.
	var x: float = 26.0
	while x < 56.0:
		_add(Vector3(x, y0, 50.0), Vector3.UP, Part.BRAKE if x < 32.0 else Part.STATION)
		x += 0.5
	# Turn left to head -z. Center (56, 40), radius 10.
	var steps: int = 32
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var a: float = t * PI * 0.5
		var p: Vector3 = Vector3(56.0 + 10.0 * sin(a), y0, 40.0 + 10.0 * cos(a))
		var bank: float = 12.0 * sin(t * PI)
		_add(p, _bank_hint(Vector3(56.0, p.y, 40.0) - p, bank), Part.TURN)
	# Chain lift heading -z at x = 66 from z = 40 to z = 12.
	steps = 56
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var z: float = lerpf(40.0, 12.0, t)
		_add(Vector3(66.0, _ease_profile(t, y0, LIFT_TOP, 0.22), z), Vector3.UP, Part.LIFT)
	# Crest turn left to head -x. Center (58, 12), radius 8.
	steps = 26
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var b: float = t * PI * 0.5
		var p: Vector3 = Vector3(58.0 + 8.0 * cos(b), LIFT_TOP, 12.0 - 8.0 * sin(b))
		_add(p, _bank_hint(Vector3(58.0, p.y, 12.0) - p, 18.0 * sin(t * PI)), Part.CREST)
	# First drop heading -x along z = 4.
	steps = 54
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var xx: float = lerpf(58.0, LOOP_X, t)
		_add(Vector3(xx, _ease_profile(t, LIFT_TOP, LOOP_BASE, 0.32), LOOP_Z), Vector3.UP, Part.DROP)
	# Vertical loop. Heading -x, it shifts sideways toward +z as it goes round.
	steps = 110
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var th: float = t * TAU
		var shift: float = LOOP_SHIFT * (t * t * (3.0 - 2.0 * t))
		var p: Vector3 = Vector3(LOOP_X - LOOP_RH * sin(th), LOOP_BASE + LOOP_RV * (1.0 - cos(th)), LOOP_Z + shift)
		var c: Vector3 = Vector3(LOOP_X, LOOP_BASE + LOOP_RV, p.z)
		var hint: Vector3 = (c - p)
		hint.y *= LOOP_RH / LOOP_RV
		if t < 0.02 or t > 0.98:
			hint = Vector3.UP
		_add(p, hint, Part.LOOP, th)
	# Short run out of the loop.
	var exit_z: float = LOOP_Z + LOOP_SHIFT
	x = LOOP_X - 0.5
	while x > 26.0:
		_add(Vector3(x, LOOP_BASE, exit_z), Vector3.UP, Part.RUN)
		x -= 0.5
	# Banked turn left, 180 degrees, back to the station line. Center (26, 29).
	var radius: float = (50.0 - exit_z) * 0.5
	var cz: float = exit_z + radius
	steps = 120
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var c_ang: float = t * PI
		var s: float = t * t * (3.0 - 2.0 * t)
		var y: float = lerpf(LOOP_BASE, y0, s) + 4.5 * sin(t * PI)
		var p: Vector3 = Vector3(26.0 - radius * sin(c_ang), y, cz - radius * cos(c_ang))
		var bank: float = 42.0 * pow(sin(t * PI), 0.6)
		_add(p, _bank_hint(Vector3(26.0, y, cz) - p, bank), Part.BANKED)


func _frames() -> void:
	var n: int = pos.size()
	# Drop the last point if it repeats the first.
	if pos[n - 1].distance_to(pos[0]) < 0.3:
		pos.remove_at(n - 1)
		_hints.remove_at(n - 1)
		part.remove_at(n - 1)
		loop_theta.remove_at(n - 1)
		n -= 1
	fwd.resize(n)
	up.resize(n)
	right.resize(n)
	dist.resize(n)
	var total: float = 0.0
	for i: int in n:
		var f: Vector3 = (pos[(i + 1) % n] - pos[(i - 1 + n) % n]).normalized()
		var u: Vector3 = _hints[i] - f * _hints[i].dot(f)
		u = u.normalized()
		fwd[i] = f
		up[i] = u
		right[i] = f.cross(u).normalized()
		dist[i] = total
		total += pos[i].distance_to(pos[(i + 1) % n])
	# Smooth the up vectors a little so the bank changes evenly.
	for pass_i: int in 3:
		var copy: PackedVector3Array = up.duplicate()
		for i: int in n:
			if part[i] == Part.LOOP:
				continue
			var u: Vector3 = copy[(i - 1 + n) % n] + copy[i] * 2.0 + copy[(i + 1) % n]
			u = u - fwd[i] * u.dot(fwd[i])
			up[i] = u.normalized()
			right[i] = fwd[i].cross(up[i]).normalized()


func length() -> float:
	var n: int = pos.size()
	return dist[n - 1] + pos[n - 1].distance_to(pos[0])


## The sample index nearest to a distance along the track.
func index_at(d: float) -> int:
	var total: float = length()
	var dd: float = fposmod(d, total)
	var best: int = 0
	for i: int in pos.size():
		if dist[i] <= dd:
			best = i
	return best


## A frame at a distance along the track, blended between samples.
func frame_at(d: float) -> Transform3D:
	var total: float = length()
	var dd: float = fposmod(d, total)
	var i: int = index_at(dd)
	var j: int = (i + 1) % pos.size()
	var seg: float = pos[i].distance_to(pos[j])
	var t: float = clampf((dd - dist[i]) / maxf(seg, 0.0001), 0.0, 1.0)
	var p: Vector3 = pos[i].lerp(pos[j], t)
	var f: Vector3 = fwd[i].lerp(fwd[j], t).normalized()
	var u: Vector3 = up[i].lerp(up[j], t)
	u = (u - f * u.dot(f)).normalized()
	var r: Vector3 = f.cross(u).normalized()
	# Local x is right, y is up, z is backward.
	return Transform3D(Basis(r, u, -f), p)
