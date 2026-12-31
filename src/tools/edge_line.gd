# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name EdgeLine
extends RefCounted
## Turns a finger's way over the ground into one clean row of tile edges for
## walls and fences (UX 5.3 "Walls and fences", DESIGN 18.1a). Pure helpers,
## no park state. Positions are in tiles: the ground point divided by
## World.TILE, so corner (i, j) of the tile grid is at (i, j).
##
## A line is a list of grid corners, each beside the one before. Each step
## between two corners is one edge.

## How far the finger may stray from the line it is on, in tiles, before the
## line turns: a shaky finger, even one running down the middle of a row of
## tiles, stays on its line; a real turn moves it.
const HOLD: float = 1.0
## How far ahead of the finger the line reaches, in tiles: a finger in the
## far half of a tile covers that tile, and one on a corner stays on it.
const REACH: float = 0.25
## The most edges in one row.
const MAX_EDGES: int = 64


## The line so far: grid corners, each beside the one before.
var corners: Array[Vector2i] = []
## Where the finger began, in tiles.
var start: Vector2 = Vector2.ZERO
## While the line has not turned yet, its row follows the finger's average
## across it, so a row picked from a shaky first touch moves onto the right
## one. After the first turn every row stays where it is.
var _first_leg: bool = true
var _across_sum: float = 0.0
var _across_count: int = 0
var _along_x: bool = true
## How far the finger must go before the line picks its way.
var _need: float = 1.25


## The corner a line starts at: the nearest one to the finger.
static func start_corner(f: Vector2) -> Vector2i:
	return Vector2i(roundi(f.x), roundi(f.y))


## Carries the line on toward the finger at f. The first point starts it.
## Along its way the line reaches REACH past the finger, so a drag over tile
## middles gives one piece a tile, like a drag along the edges. A finger that
## strays less than HOLD across the line keeps it on its row; more is a turn,
## and the corner goes where the finger left the row. The line grows one
## corner at a time. A step straight back onto the corner before takes the
## end off.
func add(f: Vector2) -> void:
	if corners.is_empty():
		start = f
		corners.append(start_corner(f))
		return
	if corners.size() == 1 and _across_count == 0:
		# No way yet: wait for a tile and a quarter, so even a shaky finger
		# has shown which way it goes, then put the first corner behind the
		# tile the finger began on. Nothing is lost: the row still starts
		# there.
		var d: Vector2 = f - start
		if maxf(absf(d.x), absf(d.y)) < _need:
			return
		_along_x = absf(d.x) >= absf(d.y)
		if _along_x:
			corners[0] = Vector2i(roundi(start.x - REACH * signf(d.x)), roundi(start.y))
		else:
			corners[0] = Vector2i(roundi(start.x), roundi(start.y - REACH * signf(d.y)))
		_across_sum = start.y if _along_x else start.x
		_across_count = 1
	if corners.size() >= 2:
		var last: Vector2i = corners[corners.size() - 1]
		_along_x = last.y == corners[corners.size() - 2].y
	if _first_leg:
		_across_sum += f.y if _along_x else f.x
		_across_count += 1
		var row: int = roundi(_across_sum / float(_across_count))
		for i: int in corners.size():
			if _along_x:
				corners[i].y = row
			else:
				corners[i].x = row
	var cur: Vector2i = corners[corners.size() - 1]
	var across: float = (f.y - cur.y) if _along_x else (f.x - cur.x)
	# On the first leg the finger is measured from its own average, not the
	# rounded row: a row half a tile off the finger's line is not a turn yet.
	var off: float = across
	if _first_leg:
		off = (f.y if _along_x else f.x) - _across_sum / float(_across_count)
	if absf(off) > HOLD:
		# A turn. First the end goes to where the finger left the row.
		_first_leg = false
		var corner: Vector2i = cur
		if _along_x:
			corner.x = roundi(f.x)
		else:
			corner.y = roundi(f.y)
		_walk(corner)
		cur = corners[corners.size() - 1]
		var target: Vector2i = cur
		if _along_x:
			target.y = roundi(f.y + REACH * signf(across))
		else:
			target.x = roundi(f.x + REACH * signf(across))
		_walk(target)
		return
	# Along the row, a little ahead of the finger the way the row runs.
	var way: float
	if corners.size() >= 2:
		var step: Vector2i = cur - corners[corners.size() - 2]
		way = float(step.x if _along_x else step.y)
	else:
		way = signf((f.x - cur.x) if _along_x else (f.y - cur.y))
	var to: Vector2i = cur
	if _along_x:
		to.x = roundi(f.x + REACH * way)
	else:
		to.y = roundi(f.y + REACH * way)
	_walk(to)


## The finger lifted at f: a short drag that never picked its way still
## counts from half a tile, so a one tile drag gives one piece.
func finish(f: Vector2) -> void:
	_need = 0.5
	add(f)


## Walks the end of the line to target one corner at a time, the longer way
## first, taking the end off where a step goes straight back.
func _walk(target: Vector2i) -> void:
	var cur: Vector2i = corners[corners.size() - 1]
	var guard: int = 0
	while cur != target and guard < MAX_EDGES * 2:
		guard += 1
		var diff: Vector2i = target - cur
		var next: Vector2i = cur
		if absi(diff.x) >= absi(diff.y):
			next.x += signi(diff.x)
		else:
			next.y += signi(diff.y)
		if corners.size() >= 2 and corners[corners.size() - 2] == next:
			corners.pop_back()
		elif corners.size() <= MAX_EDGES:
			corners.append(next)
		else:
			break
		cur = next


## The edges of a line as [x, y, side] of the tile each piece faces (its
## owner tile; side 0 north, 1 east, 2 south, 3 west). The front, with its
## doors and windows, looks into that tile (DESIGN 18.1a, UX 5.3):
## - On a bent line or a loop the fronts face out: a house or a garden
##   fence shows its good side to the park. extra holds far corners of
##   walls standing at the line's ends, so a row added to them bends with
##   them.
## - On a straight line they face the viewer (toward, a ground direction in
##   tiles, pointing at the camera), unless same says which side a standing
##   wall on the same line faces (1 the larger x or y, -1 the smaller).
## flip turns them all. An edge the line crosses twice is given once.
static func edges(corners: Array[Vector2i], flip: bool, toward: Vector2 = Vector2(1, 1), extra: Array[Vector2i] = [], same: int = 0) -> Array[Vector3i]:
	var list: Array[Vector3i] = []
	if corners.size() < 2:
		return list
	var all: Array[Vector2i] = corners.duplicate()
	all.append_array(extra)
	var mid: Vector2 = Vector2.ZERO
	var same_x: bool = true
	var same_y: bool = true
	for c: Vector2i in all:
		mid += Vector2(c)
		same_x = same_x and c.x == all[0].x
		same_y = same_y and c.y == all[0].y
	mid /= float(all.size())
	var straight: bool = same_x or same_y
	var seen: Dictionary[Vector3i, bool] = {}
	for i: int in range(1, corners.size()):
		var a: Vector2i = corners[i - 1]
		var b: Vector2i = corners[i]
		var e: Vector3i
		if a.y == b.y:
			var x0: int = mini(a.x, b.x)
			var key: Vector3i = Vector3i(x0, a.y, 0)
			if seen.has(key):
				continue
			seen[key] = true
			var below: bool = _larger_side(mid.y, float(a.y), straight, toward.y, same)
			if flip:
				below = not below
			# The tile below the line faces north to it, the one above south.
			e = Vector3i(x0, a.y, 0) if below else Vector3i(x0, a.y - 1, 2)
		else:
			var y0: int = mini(a.y, b.y)
			var key: Vector3i = Vector3i(a.x, y0, 1)
			if seen.has(key):
				continue
			seen[key] = true
			var right: bool = _larger_side(mid.x, float(a.x), straight, toward.x, same)
			if flip:
				right = not right
			# The tile right of the line faces west to it, the one left east.
			e = Vector3i(a.x, y0, 3) if right else Vector3i(a.x - 1, y0, 1)
		list.append(e)
	return list


## True when the front faces the tile on the larger side of a line at line.
static func _larger_side(mid: float, line: float, straight: bool, toward: float, same: int) -> bool:
	if not straight and absf(mid - line) > 0.01:
		# Out of the bend: away from the middle of the shape.
		return mid < line
	if same != 0:
		return same > 0
	return toward >= 0.0


## The edge a tap at f picks: the side of the tile under the finger that the
## finger is nearest, facing that tile. out faces it the other way, from the
## tile across. [x, y, side].
static func tap_edge(f: Vector2, out: bool) -> Vector3i:
	var t: Vector2i = Vector2i(floori(f.x), floori(f.y))
	var local: Vector2 = f - Vector2(t)
	var near: Array[float] = [local.y, 1.0 - local.x, 1.0 - local.y, local.x]
	var side: int = 0
	for s: int in range(1, 4):
		if near[s] < near[side]:
			side = s
	if out:
		var across: Vector2i = t + World.DIRS[side]
		return Vector3i(across.x, across.y, (side + 2) % 4)
	return Vector3i(t.x, t.y, side)


## The two grid corners at the ends of an edge [x, y, side].
static func corners_of(e: Vector3i) -> Array[Vector2i]:
	match e.z:
		0:
			return [Vector2i(e.x, e.y), Vector2i(e.x + 1, e.y)]
		1:
			return [Vector2i(e.x + 1, e.y), Vector2i(e.x + 1, e.y + 1)]
		2:
			return [Vector2i(e.x, e.y + 1), Vector2i(e.x + 1, e.y + 1)]
		_:
			return [Vector2i(e.x, e.y), Vector2i(e.x, e.y + 1)]


## The same edge seen from the tile across: [x, y, side].
static func across(e: Vector3i) -> Vector3i:
	var t: Vector2i = Vector2i(e.x, e.y) + World.DIRS[e.z]
	return Vector3i(t.x, t.y, (e.z + 2) % 4)
