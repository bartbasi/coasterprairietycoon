# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackSegment
extends RefCounted
## One built piece of track: a center line with a frame at every point.
## Physics, measurement, drawing and the ride camera read only this.
##
## Everything is in train order: distance 0 is where trains enter, and the
## frames face the way trains run, also on pieces built backward.

const FLAG_STATION: int = 1
const FLAG_LIFT: int = 2
const FLAG_BRAKE: int = 4
const FLAG_BLOCK: int = 8
const FLAG_LAUNCH: int = 16
const FLAG_PHOTO: int = 32

## A tiny margin so a rail height of 11.9999 still counts as 12.
const ROUNDING: float = 0.01

## Who built a piece (see origin).
const ORIGIN_UNKNOWN: int = 0
const ORIGIN_PLAYER: int = 1
const ORIGIN_CLOSE: int = 2

var id: int = 0
## Piece id in the catalog, for panels and undo. The physics never reads it.
var piece: String = ""
var flags: int = 0
## Meters along the center line.
var length: float = 0.0
## Trim brake speed in tenths of m/s.
var brake_speed: int = 0
## Tiles this piece covers with its clearance: [x, y, from, to, rail] per
## tile, where rail is the lowest rail height over that tile. For a type whose
## riders hang under the rail, rail is instead the lowest a rider gets: the
## ground must stay below it. Set whole, never changed in place, so box_rect
## stays true.
var boxes: Array = []:
	set(value):
		boxes = value
		box_rect = rect_of(value)
## The smallest rectangle of tiles that holds every box's tile, or an empty
## one with no boxes: a quick test before the boxes (TrackArea.clearance).
var box_rect: Rect2i = Rect2i()
## True when the piece was built from the back end, against the trains.
var reversed: bool = false
## Where trains come in: the piece's first tile, heading, rail height, slope
## and bank.
var tile_in: Vector2i = Vector2i.ZERO
var dir_in: int = 0
var z_in: int = 0
var slope_in: int = 0
var bank_in: int = 0
## Where trains go out: the tile the next piece starts in, heading, rail
## height, slope and bank.
var tile_out: Vector2i = Vector2i.ZERO
var dir_out: int = 0
var z_out: int = 0
var slope_out: int = 0
var bank_out: int = 0
## Cents paid for the piece, its supports and its modifier, for refunds.
var cost: int = 0
## Highest and lowest rail point in world meters.
var top: float = 0.0
var bottom: float = 0.0
## How it was placed, for saves: the tile, heading and height of the end it
## was built from, looking the way it was built.
var place_tile: Vector2i = Vector2i.ZERO
var place_dir: int = 0
var place_z: int = 0
## Who built it, for the piece that hurts (TrackArea.sore_spots): the player
## (any piece built now, a design's too), Close (a piece of the way home,
## TrackBuilder.route_command), or not known: a piece loaded from a save.
## Not saved. The physics never reads it.
var origin: int = ORIGIN_PLAYER
## The track effect on the piece (FEATURES F20): one of FX_*, FX_NONE for
## none. The view sets it off when a train's front car enters the piece; the
## physics never reads it. Set by the track_fx command (TrackArea).
var fx: int = FX_NONE
## The sound of an FX_SOUND effect: one of SOUND_*. 0 otherwise.
var fx_sound: int = SOUND_HORN
## Cents paid for the effect, for its refund. Not part of cost.
var fx_cost: int = 0

## Track effects, in the order of the card's buttons.
const FX_NONE: int = 0
const FX_JETS: int = 1
const FX_FOG: int = 2
const FX_CONFETTI: int = 3
const FX_RINGS: int = 4
const FX_SOUND: int = 5
## The sounds of FX_SOUND.
const SOUND_HORN: int = 0
const SOUND_WHOOSH: int = 1
const SOUND_ROAR: int = 2
const SOUND_CHIMES: int = 3

var _step: float = 0.25
var _pos: PackedVector3Array = PackedVector3Array()
var _rot: PackedVector4Array = PackedVector4Array()
var _curv: PackedVector3Array = PackedVector3Array()


## Places a catalog piece with its start at a tile, heading and rail height,
## seen the way it is built. reversed means it was built from the back end,
## so trains run it from its far end. above and below are the coaster type's
## clearance in meters, and hang is true for a type whose riders hang under
## the rail (see boxes_for).
static func make(p: TrackPiece, tile: Vector2i, dir: int, z: int, is_reversed: bool, above: float = 3.0, below: float = 1.0, hang: bool = false) -> TrackSegment:
	var seg: TrackSegment = TrackSegment.new()
	var d: int = posmod(dir, 4)
	var fwd: Vector2i = World.DIRS[d]
	var right: Vector2i = World.DIRS[(d + 1) % 4]
	seg.piece = p.id
	seg.length = p.length
	seg.reversed = is_reversed
	seg.place_tile = tile
	seg.place_dir = d
	seg.place_z = z
	seg._step = p.step
	var rot: Basis = Basis(Vector3(right.x, 0.0, right.y), Vector3.UP, Vector3(-fwd.x, 0.0, -fwd.y))
	var rot_q: Quaternion = rot.get_rotation_quaternion()
	var origin: Vector3 = Vector3(tile.x * World.TILE + 2.0 - 2.0 * fwd.x, z, tile.y * World.TILE + 2.0 - 2.0 * fwd.y)
	var n: int = p.pos.size()
	seg._pos.resize(n)
	seg._rot.resize(n)
	seg._curv.resize(n)
	var turn_back: Quaternion = Quaternion(0.0, 1.0, 0.0, 0.0)
	for i: int in n:
		var k: int = n - 1 - i if is_reversed else i
		var q4: Vector4 = p.rot[k]
		var q: Quaternion = rot_q * Quaternion(q4.x, q4.y, q4.z, q4.w)
		if is_reversed:
			q = q * turn_back
		seg._pos[i] = rot * p.pos[k] + origin
		seg._rot[i] = Vector4(q.x, q.y, q.z, q.w)
		seg._curv[i] = rot * p.curv[k]
	var exit_tile: Vector2i = tile + fwd * p.next_tile.x + right * p.next_tile.y
	var exit_dir: int = (d + p.turn) % 4
	var exit_z: int = z + p.rise
	if is_reversed:
		seg.tile_in = exit_tile - World.DIRS[exit_dir]
		seg.dir_in = (exit_dir + 2) % 4
		seg.z_in = exit_z
		seg.slope_in = -p.slope_out
		seg.bank_in = -p.bank_out
		seg.tile_out = tile - fwd
		seg.dir_out = (d + 2) % 4
		seg.z_out = z
		seg.slope_out = -p.slope_in
		seg.bank_out = -p.bank_in
	else:
		seg.tile_in = tile
		seg.dir_in = d
		seg.z_in = z
		seg.slope_in = p.slope_in
		seg.bank_in = p.bank_in
		seg.tile_out = exit_tile
		seg.dir_out = exit_dir
		seg.z_out = exit_z
		seg.slope_out = p.slope_out
		seg.bank_out = p.bank_out
	seg.top = z + p.top
	seg.bottom = z + p.bottom
	seg.boxes = boxes_for(p, tile, d, z, above, below, hang)
	return seg


## A twin of this piece with every field the same: for a planning copy that
## tries a change on one piece (TrackRide.max_trains_if) and leaves the built
## one as it is. The packed samples are shared until either changes them.
func copy() -> TrackSegment:
	var c: TrackSegment = TrackSegment.new()
	c.id = id
	c.piece = piece
	c.flags = flags
	c.length = length
	c.brake_speed = brake_speed
	c.boxes = boxes.duplicate(true)
	c.reversed = reversed
	c.tile_in = tile_in
	c.dir_in = dir_in
	c.z_in = z_in
	c.slope_in = slope_in
	c.bank_in = bank_in
	c.tile_out = tile_out
	c.dir_out = dir_out
	c.z_out = z_out
	c.slope_out = slope_out
	c.bank_out = bank_out
	c.cost = cost
	c.top = top
	c.bottom = bottom
	c.place_tile = place_tile
	c.place_dir = place_dir
	c.place_z = place_z
	c.origin = origin
	c.fx = fx
	c.fx_sound = fx_sound
	c.fx_cost = fx_cost
	c._step = _step
	c._pos = _pos
	c._rot = _rot
	c._curv = _curv
	return c


## The smallest rectangle of tiles that holds the tile of every box, or an
## empty one for none (box_rect). Pure.
static func rect_of(list: Array) -> Rect2i:
	if list.is_empty():
		return Rect2i()
	var lo: Vector2i = Vector2i(2147483647, 2147483647)
	var hi: Vector2i = Vector2i(-2147483647, -2147483647)
	for box: Variant in list:
		if not (box is Array) or (box as Array).size() < 2:
			continue
		var tile: Vector2i = Vector2i(int((box as Array)[0]), int((box as Array)[1]))
		lo = Vector2i(mini(lo.x, tile.x), mini(lo.y, tile.y))
		hi = Vector2i(maxi(hi.x, tile.x), maxi(hi.y, tile.y))
	if hi.x < lo.x:
		return Rect2i()
	return Rect2i(lo, hi - lo + Vector2i.ONE)


## The clearance boxes a piece would have, without building its samples:
## [x, y, from, to, rail] per tile, rail being the lowest rail over the tile.
## When hang is true the riders hang below the rail, so rail is the lowest
## point a rider reaches: below the rail where it is upright, the rail itself
## where it is upside down. The ground must stay under that.
static func boxes_for(p: TrackPiece, tile: Vector2i, dir: int, z: int, above: float, below: float, hang: bool = false) -> Array:
	var fwd: Vector2i = World.DIRS[posmod(dir, 4)]
	var right: Vector2i = World.DIRS[(posmod(dir, 4) + 1) % 4]
	var out: Array = []
	for t: PackedFloat64Array in p.tiles:
		var at: Vector2i = tile + fwd * int(t[0]) + right * int(t[1])
		var low: float = minf(t[2] - below, t[4] - above)
		var high: float = maxf(t[3] + above, t[5] + below)
		var rail: float = minf(t[2] - below, t[4]) if hang else minf(t[2], t[4])
		# The lowest the riders reach upside down on this tile: they hang under
		# the rail by the room kept above it. Far up when they never turn over
		# here, or when they ride under the rail anyway (counted in rail).
		var flipped: float = t[4] - above if t[4] < 1.0e8 and not hang else 1.0e6
		out.append([at.x, at.y, z + floori(low + ROUNDING), z + ceili(high - ROUNDING), z + floori(rail + ROUNDING), z + floori(flipped + ROUNDING)])
	return out


## The rail frame at a distance from the start of the piece, in Godot world
## space. Origin on the center line; basis x right, y up, -z forward.
func frame_at(distance: float) -> Transform3D:
	var n: int = _pos.size() - 1
	if n < 1:
		return Transform3D.IDENTITY
	var at: float = clampf(distance, 0.0, length) / _step
	var k: int = clampi(int(at), 0, n - 1)
	var t: float = at - k
	var q0: Vector4 = _rot[k]
	var q1: Vector4 = _rot[k + 1]
	var q: Quaternion = Quaternion(q0.x, q0.y, q0.z, q0.w).slerp(Quaternion(q1.x, q1.y, q1.z, q1.w), t)
	return Transform3D(Basis(q), _pos[k].lerp(_pos[k + 1], t))


func position_at(distance: float) -> Vector3:
	var n: int = _pos.size() - 1
	if n < 1:
		return Vector3.ZERO
	var at: float = clampf(distance, 0.0, length) / _step
	var k: int = clampi(int(at), 0, n - 1)
	return _pos[k].lerp(_pos[k + 1], at - k)


## Rail height in world meters. The physics reads this every substep.
func height_at(distance: float) -> float:
	var n: int = _pos.size() - 1
	if n < 1:
		return 0.0
	var at: float = clampf(distance, 0.0, length) / _step
	var k: int = clampi(int(at), 0, n - 1)
	return lerpf(_pos[k].y, _pos[k + 1].y, at - k)


## How fast the forward direction turns per meter: points toward the center
## of the bend, its length is 1 / radius.
func curvature_at(distance: float) -> Vector3:
	var n: int = _curv.size() - 1
	if n < 1:
		return Vector3.ZERO
	var at: float = clampf(distance, 0.0, length) / _step
	var k: int = clampi(int(at), 0, n - 1)
	return _curv[k].lerp(_curv[k + 1], at - k)


## True when every curvature sample is exactly zero, so curvature_at() is
## zero everywhere on the piece.
func straight() -> bool:
	for c: Vector3 in _curv:
		if c != Vector3.ZERO:
			return false
	return true


## Train order: the samples' count, for tools that walk the whole piece.
func sample_count() -> int:
	return _pos.size()
