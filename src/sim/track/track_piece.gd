# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackPiece
extends RefCounted
## One shape in the catalog (TrackCatalog), in its own local space
## (TrackShapes). A built TrackSegment copies it into the world. Never changed
## after the catalog builds it.

var id: String = ""
## For panels, for example "Medium curve right, banked".
var name: String = ""
## The ROSTER 2.3 family a coaster type must allow, by the names the coaster
## files use ("straight", "gentle_slope", "curve_medium", "vertical_loop"...).
var family: String = ""
## ECONOMY 2.5 multiplier before modifiers.
var cost_mult: float = 1.0
## "" for plain pieces, else the element id the builder's picker uses:
## "vertical_loop", "s_bend" or "helix".
var element: String = ""
## "", "small", "medium" or "large".
var size: String = ""
## -1 left, 0 none, 1 right: the way it turns, shifts or leans.
var hand: int = 0
## Slope (-3 to 3) and bank (-2 to 2) where trains enter and leave.
var slope_in: int = 0
var slope_out: int = 0
var bank_in: int = 0
var bank_out: int = 0
## Quarter turns to the right from entry to exit, 0 to 3.
var turn: int = 0
## The tile the next piece starts in, from the entry tile: x tiles forward,
## y tiles to the right.
var next_tile: Vector2i = Vector2i(1, 0)
## Meters of height from entry to exit.
var rise: int = 0
## Meters of center line.
var length: float = 0.0
## ECONOMY 2.5 length units: length / 4 m, to the nearest half.
var units: float = 1.0
## Per covered tile: [forward, right, upright low, upright high, inverted low,
## inverted high], rail heights relative to the entry. A side with no rail
## holds low 1e9 and high -1e9.
var tiles: Array[PackedFloat64Array] = []
## Highest and lowest rail point relative to the entry.
var top: float = 0.0
var bottom: float = 0.0
## Samples every step meters, from the entry to the exit.
var step: float = 0.25
var pos: PackedVector3Array = PackedVector3Array()
## Rail frames as quaternions (x, y, z, w).
var rot: PackedVector4Array = PackedVector4Array()
## Change of the forward direction per meter: the curvature vector.
var curv: PackedVector3Array = PackedVector3Array()

## forces() is kept for whole speeds from 0 to this, in m/s.
const FORCE_SPEEDS: int = 61
var _forces: PackedVector3Array = PackedVector3Array()
## turns_over(): -1 until worked out, then 0 or 1.
var _over: int = -1


## True when the rail turns riders past lying on their side somewhere on the
## piece: a loop, a roll, a corkscrew, a half loop, an overbanked turn. The
## lift's drive never runs into one (TrackRide._find_lift_carry). Worked out
## once from the rail frames, in a local and then written once: a park
## loading on a worker thread may ask at the same time as the main thread,
## and neither may read a half made answer.
func turns_over() -> bool:
	if _over < 0:
		var over: int = 0
		for q: Vector4 in rot:
			if Basis(Quaternion(q.x, q.y, q.z, q.w)).y.y < -0.05:
				over = 1
				break
		_over = over
	return _over == 1


## True for a straight that is flat and level: where brakes, block brakes and
## launch sections go.
func is_flat_straight() -> bool:
	return element == "" and turn == 0 and hand == 0 and slope_in == 0 and slope_out == 0 and bank_in == 0 and bank_out == 0 and family == "straight"


## The most a rider feels on this piece at a steady speed, in g, with no
## averaging: x is the largest sideways push either way, y the most and z
## the least vertical. The speed is rounded up to a whole m/s.
func forces(speed: float) -> Vector3:
	var k: int = clampi(ceili(absf(speed)), 0, FORCE_SPEEDS - 1)
	if _forces.is_empty():
		_forces.resize(FORCE_SPEEDS)
		_forces.fill(Vector3(-1.0, 0.0, 0.0))
	if _forces[k].x < 0.0:
		_forces[k] = _measure_forces(float(k))
	return _forces[k]


## Felt force = v^2 x curvature + gravity's pull upward, in the rail frame.
func _measure_forces(v: float) -> Vector3:
	var side: float = 0.0
	var hi: float = -1.0e9
	var lo: float = 1.0e9
	for i: int in pos.size():
		var q: Vector4 = rot[i]
		var b: Basis = Basis(Quaternion(q.x, q.y, q.z, q.w))
		var felt: Vector3 = curv[i] * (v * v) + Vector3(0.0, 9.81, 0.0)
		side = maxf(side, absf(felt.dot(b.x)) / 9.81)
		var up: float = felt.dot(b.y) / 9.81
		hi = maxf(hi, up)
		lo = minf(lo, up)
	return Vector3(side, hi, lo)


## Height of the rail at a point on the piece, relative to the entry.
func height_at(distance: float) -> float:
	var n: int = pos.size() - 1
	var at: float = clampf(distance, 0.0, length) / step
	var k: int = clampi(int(at), 0, n - 1)
	return lerpf(pos[k].y, pos[k + 1].y, at - k)
