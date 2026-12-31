# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Underground
extends RefCounted
## Underground building (DESIGN 5.9, 1.x layers, ECONOMY 2.2 and 2.4): the
## rules that are not in World.blocker(), and the pure reads the screens and
## the renderer use. A scenario allows it with ScenarioDef.underground;
## World.underground carries that switch.
##
## Each path piece and each tile of a track piece is in one of three states:
## - SURFACE: on or above the ground.
## - PORTAL: it crosses the surface, so the renderer draws a tunnel mouth.
## - BELOW: its whole clearance box is under the lowest corner of its tile.
## An opening is an edge of a PORTAL or BELOW tile that leads to a SURFACE
## piece of the same path or the same track: there the tunnel meets the open
## air. Openings are a bit mask, bit d for World.DIRS[d].

const SURFACE: int = 0
const PORTAL: int = 1
const BELOW: int = 2
## ECONOMY 2.2 and 2.4, in cents. data/balance/economy.json may set each:
## path_tunnel_extra, underground_entrance_extra, underground_stall_extra and
## underground_track_pct (hundredths of the piece cost).
const PATH_EXTRA: int = 2000
const GATE_EXTRA: int = 5000
const STALL_EXTRA: int = 30000
const TRACK_PCT: int = 150


## True when the park's scenario allows underground building. Pure.
static func allowed(park: Park) -> bool:
	return park != null and park.world != null and park.world.underground


# Paths ------------------------------------------------------------------------

## SURFACE, PORTAL or BELOW for a path deck at z with this slope. Pure.
static func path_state_at(w: World, tile: Vector2i, z: int, slope: int) -> int:
	if not w.in_map(tile) or w.deck_clears_terrain(tile, z, slope):
		return SURFACE
	var top: int = z + (PathNode.SLOPE_RISE if slope >= 0 else 0) + PathNode.CLEARANCE
	return BELOW if top <= w.tile_low(tile) else PORTAL


static func path_state(w: World, n: PathNode) -> int:
	return SURFACE if n == null else path_state_at(w, n.tile, n.z, n.slope)


## True for a tunnel tile (ECONOMY 2.2): the ground pokes through the deck.
static func is_tunnel(w: World, tile: Vector2i, z: int, slope: int) -> bool:
	return path_state_at(w, tile, z, slope) != SURFACE


## Meters from the lowest corner of the tile down to z, 0 when z is at or
## above it. For "6 m below ground" (UX 380). Pure.
static func depth(w: World, tile: Vector2i, z: int) -> int:
	if not w.in_map(tile):
		return 0
	return maxi(0, w.tile_low(tile) - z)


## The edges of a path piece in the ground that lead to a piece on the
## surface. 0 for a piece on the surface. Pure.
static func path_openings(w: World, n: PathNode) -> int:
	if path_state(w, n) == SURFACE:
		return 0
	var mask: int = 0
	for dir: int in 4:
		var m: PathNode = w.paths.node(n.links[dir])
		if m != null and path_state(w, m) == SURFACE:
			mask |= 1 << dir
	return mask


## Path pieces in the ground on the tiles of rect, row by row, for the cut
## away view (UX 228). Pure.
static func paths_below(w: World, rect: Rect2i) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var r: Rect2i = rect.intersection(Rect2i(0, 0, w.width, w.height))
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			for id: int in w.paths.ids_at(Vector2i(x, y)):
				if path_state(w, w.paths.node(id)) != SURFACE:
					out.append(id)
	return out


# Track ------------------------------------------------------------------------

## SURFACE, PORTAL or BELOW for one track box: on or above the ground when
## the rail is at or over the highest corner. Pure.
static func box_state(w: World, box: Array) -> int:
	var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
	if not w.in_map(tile) or int(box[4]) >= w.tile_top(tile):
		return SURFACE
	return BELOW if int(box[3]) <= w.tile_low(tile) else PORTAL


## True when every box of the piece is wholly under the ground: it costs
## half as much again (ECONOMY 2.4). Pure.
static func fully_below(w: World, seg: TrackSegment) -> bool:
	if seg.boxes.is_empty():
		return false
	for box: Array in seg.boxes:
		var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
		if not w.in_map(tile) or int(box[3]) > w.tile_low(tile):
			return false
	return true


## The extra cost of a track piece wholly under the ground: the piece cost
## times (underground_track_pct - 100) / 100, rounded down to the dollar. 0
## elsewhere, and while the scenario has no underground building. Pure.
static func track_extra(park: Park, seg: TrackSegment, piece_cents: int) -> int:
	if not allowed(park) or not fully_below(park.world, seg):
		return 0
	var pct: int = balance(park, "underground_track_pct", TRACK_PCT, 100, 1000)
	@warning_ignore("integer_division")
	return piece_cents * (pct - 100) / 100 / 100 * 100


## A whole number from the balance data in [lo, hi], else fallback. Pure.
static func balance(park: Park, key: String, fallback: int, lo: int = 0, hi: int = 100000000) -> int:
	var v: Variant = park.defs.balance.get(key) if park.defs != null else null
	return int(v) if CommandInput.is_int(v, lo, hi) else fallback


## The tiles of a tracked ride that are in the ground, piece by piece: one
## {"segment", "x", "y", "state", "openings", "depth"} per box that is not
## on the surface, in track order. depth is meters from the lowest corner
## down to the rail. Openings lead to a surface box of the same piece or of
## the pieces before and after it. Pure.
static func track_tiles(park: Park, r: Ride) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if r == null or r.track == null:
		return out
	var w: World = park.world
	var segs: Array[TrackSegment] = r.track.segments
	for i: int in segs.size():
		for box: Array in segs[i].boxes:
			var state: int = box_state(w, box)
			if state == SURFACE:
				continue
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			var mask: int = 0
			for dir: int in 4:
				var next: Vector2i = tile + World.DIRS[dir]
				for j: int in [i - 1, i, i + 1]:
					if j < 0 or j >= segs.size():
						continue
					for other: Array in segs[j].boxes:
						if int(other[0]) == next.x and int(other[1]) == next.y and box_state(w, other) == SURFACE:
							mask |= 1 << dir
			out.append({"segment": i, "x": tile.x, "y": tile.y, "state": state, "openings": mask, "depth": depth(w, tile, int(box[4]))})
	return out


## Tracked rides with any tile in the ground on the tiles of rect, by id,
## for the cut away view. Pure.
static func rides_below(park: Park, rect: Rect2i) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.track == null:
			continue
		var found: bool = false
		for seg: TrackSegment in r.track.segments:
			for box: Array in seg.boxes:
				if rect.has_point(Vector2i(int(box[0]), int(box[1]))) and box_state(park.world, box) != SURFACE:
					found = true
					break
			if found:
				break
		if found:
			out.append(id)
	return out


# Whole park ---------------------------------------------------------------------

## The tile of the first path piece, track tile, ride gate or stall that is
## not on the surface, paths first, by id. (-1, -1) when there is none. For the
## scenario editor's check that the underground rule is on. Pure.
static func first_below(park: Park) -> Vector2i:
	var w: World = park.world
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if path_state(w, n) != SURFACE:
			return n.tile
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		if r.track != null:
			for seg: TrackSegment in r.track.segments:
				for box: Array in seg.boxes:
					if box_state(w, box) != SURFACE:
						return Vector2i(int(box[0]), int(box[1]))
		for gate: Vector2i in gate_tiles_below(park, r):
			return gate
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if stall_below(w, st):
			return st.tile
	return Vector2i(-1, -1)


## True for a stall or facility dug into the ground: its floor is below the
## highest corner of its tile. Pure.
static func stall_below(w: World, st: Stall) -> bool:
	return st != null and w.in_map(st.tile) and st.base_z < w.tile_top(st.tile)


## Stalls and facilities dug into the ground on the tiles of rect, by id,
## for the cut away view. Pure.
static func stalls_below(park: Park, rect: Rect2i) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if st != null and rect.has_point(st.tile) and stall_below(park.world, st):
			out.append(id)
	return out


## A ride's entrances and exits that are dug into the ground: their floor is
## below the highest corner of their tile. Pure.
static func gate_tiles_below(park: Park, r: Ride) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var w: World = park.world
	for s: int in park.rides.station_count(r):
		var level: int = r.base_z if s == 0 else r.track.station_ground(s)
		for gate: Vector2i in [RideArea._gate(r, "entrance", s), RideArea._gate(r, "exit", s)]:
			if w.in_map(gate) and level < w.tile_top(gate):
				out.append(gate)
	return out
