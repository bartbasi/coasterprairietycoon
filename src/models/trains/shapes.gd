# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Small shape helpers shared by the track, station and train builders.

const LeanKit = preload("res://src/models/trains/lean_kit.gd")


## A square beam from a to b, w half wide, no end caps. side picks the beam's
## flat face direction; it falls back to any direction square to the beam.
static func beam(kit: MeshKit, a: Vector3, b: Vector3, w: float, col: Color, side: Vector3 = Vector3.UP) -> void:
	var d: Vector3 = b - a
	if d.length_squared() < 1e-8 or (kit is LeanKit and w < LeanKit.THIN):
		return
	var dn: Vector3 = d.normalized()
	var s: Vector3 = side - dn * side.dot(dn)
	if s.length_squared() < 1e-6:
		s = Vector3.RIGHT - dn * dn.x
		if s.length_squared() < 1e-6:
			s = Vector3.FORWARD - dn * dn.z
	s = s.normalized() * w
	var t: Vector3 = dn.cross(s).normalized() * w
	if kit is LeanKit:
		# A shadow only copy: three sides, as wide on average seen from
		# any side as the square.
		var tri: Array[Vector3] = []
		for k: int in 3:
			var ang: float = TAU * float(k) / 3.0 + PI * 0.5
			tri.append((s * cos(ang) + t * sin(ang)) * 1.54)
		for k: int in 3:
			var p0: Vector3 = tri[k]
			var q0: Vector3 = tri[(k + 1) % 3]
			kit.quad_flat(a + p0, a + q0, b + q0, b + p0, col, (p0 + q0))
		return
	var c: Array[Vector3] = [s + t, -s + t, -s - t, s - t]
	for k: int in 4:
		var p: Vector3 = c[k]
		var q: Vector3 = c[(k + 1) % 4]
		kit.quad_flat(a + p, a + q, b + q, b + p, col, (p + q))
