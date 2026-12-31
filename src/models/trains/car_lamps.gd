# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Head and tail lamps for every train car, so a train can be followed at
## night: two warm white lamps on the face of its front, two small red ones
## on its back. Every car gets both, found from the car's own shape (front
## toward -Z), so every look has them, hanging cars and boats too. Head
## lamps go on front cars and engines, tail lamps on every car but an engine
## (TrainCars._finish()). On a train the solid shader shows the head lamps
## only on the first car and the tail lamps only on the last (TrackView gives each car copy its role). By
## day they are small lamps; at night they glow, and TrackView adds their
## soft glow and a short cone of light ahead (shaders/headlight.gdshader).

## Looks with no lamps: a chairlift chair is not a vehicle.
const NONE: PackedStringArray = ["chair"]
## The band at each end of the car the lamps are looked for in, meters.
const BAND: float = 0.45
const HEAD_HALF: float = 0.11
const TAIL_HALF: float = 0.07
const HEAD_COLOR: Color = Color(1.0, 0.93, 0.72)
const TAIL_COLOR: Color = Color(0.95, 0.06, 0.04)


## Adds the lamps to a built car's kit. Returns their centers in car space,
## {"head": PackedVector3Array, "tail": PackedVector3Array}, or {} for none.
static func add(kit: MeshKit, train: String, with_head: bool = true, with_tail: bool = true) -> Dictionary:
	if train in NONE or kit.verts.size() < 3:
		return {}
	var lo_z: float = INF
	var hi_z: float = -INF
	for p: Vector3 in kit.verts:
		lo_z = minf(lo_z, p.z)
		hi_z = maxf(hi_z, p.z)
	# On a hanging car the front end is its nose up by the rail: the lamps
	# go there, as on the front of a train.
	var head: PackedVector3Array = _pair(kit, lo_z, -1.0, HEAD_HALF) if with_head else PackedVector3Array()
	var tail: PackedVector3Array = _pair(kit, hi_z, 1.0, TAIL_HALF) if with_tail else PackedVector3Array()
	# One flat face each, facing out: two triangles a lamp, so a car stays
	# inside its triangle budget.
	for p: Vector3 in head:
		_face(kit, p, HEAD_HALF, -1.0, ModelStyle.lamp(HEAD_COLOR))
	for p: Vector3 in tail:
		_face(kit, p, TAIL_HALF, 1.0, ModelStyle.lamp(TAIL_COLOR))
	return {"head": head, "tail": tail}


## A square lamp face at p, half wide, facing along z (way).
static func _face(kit: MeshKit, p: Vector3, half: float, way: float, col: Color) -> void:
	var n: Vector3 = Vector3(0.0, 0.0, way)
	var a: Vector3 = p + Vector3(-half, -half, 0.0)
	var b: Vector3 = p + Vector3(half, -half, 0.0)
	var c: Vector3 = p + Vector3(half, half, 0.0)
	var d: Vector3 = p + Vector3(-half, half, 0.0)
	kit.tri(a, b, c, n, n, n, col, col, col)
	kit.tri(a, c, d, n, n, n, col, col, col)


## Two lamps on the end of the car at end_z (way -1 the front, 1 the back):
## left and right of the middle, a little under halfway up that end, set on
## the surface found there.
static func _pair(kit: MeshKit, end_z: float, way: float, half: float) -> PackedVector3Array:
	var y_lo: float = INF
	var y_hi: float = -INF
	var wide: float = 0.0
	for p: Vector3 in kit.verts:
		if absf(p.z - end_z) <= BAND:
			y_lo = minf(y_lo, p.y)
			y_hi = maxf(y_hi, p.y)
			wide = maxf(wide, absf(p.x))
	if y_lo > y_hi:
		return PackedVector3Array()
	var x: float = clampf(wide * 0.55, half + 0.02, 0.42)
	var y: float = y_lo + (y_hi - y_lo) * 0.42
	# The surface at that place: the vertex farthest out near the lamp's
	# x and height, so the lamp sits on the body, not in the air ahead.
	var face: float = -INF
	for p: Vector3 in kit.verts:
		if absf(absf(p.x) - x) < 0.18 and absf(p.y - y) < 0.3 and absf(p.z - end_z) <= BAND * 2.0:
			face = maxf(face, p.z * way)
	var z: float = end_z if face == -INF else face * way
	z += way * 0.03
	return PackedVector3Array([Vector3(-x, y, z), Vector3(x, y, z)])
