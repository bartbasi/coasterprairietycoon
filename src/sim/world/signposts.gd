# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Signposts
extends RefCounted
## Signposts (FEATURES F24). A guest whose tile is within REACH tiles of a
## working signpost sees rides and stalls SIGHT_BONUS tiles further for its
## choices (DESIGN 7.8). ServiceCache keeps the count of working signposts
## covering each tile. This class holds the numbers and the arrows the view
## draws: the nearest ride entrances. Pure reads only.

## Tiles from a signpost's tile, a square (DESIGN 1.7), that it covers.
const REACH: int = 2
## Tiles further a guest near a signpost sees rides and stalls.
const SIGHT_BONUS: int = 16
## Arrows on one signpost.
const ARROWS: int = 3


## The rides whose entrances are nearest to a tile in a straight line, for
## the arrows of a signpost there: at most count of {"ride": id, "name",
## "entrance": Vector2i, "to": Vector2 (unit length, from the tile toward the
## entrance; zero when it is the same tile)}, nearest first, ties to the lower
## ride id. A ride with more than one station counts its nearest entrance.
## Rides with no entrance placed are left out. Pure.
static func nearest_rides(park: Park, tile: Vector2i, count: int = ARROWS) -> Array[Dictionary]:
	var found: Array = []
	for ride_id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(ride_id)
		if ride == null:
			continue
		var best: int = -1
		var best_at: Vector2i = Vector2i(-1, -1)
		var gates: Array[Vector2i] = [ride.entrance]
		for station: TrackStation in ride.platforms:
			gates.append(station.entrance)
		for at: Vector2i in gates:
			if at.x < 0:
				continue
			var d: Vector2i = at - tile
			var dist: int = d.x * d.x + d.y * d.y
			if best < 0 or dist < best:
				best = dist
				best_at = at
		if best >= 0:
			found.append([best, ride_id, best_at])
	found.sort_custom(func(a: Array, b: Array) -> bool:
		return int(a[0]) < int(b[0]) or (int(a[0]) == int(b[0]) and int(a[1]) < int(b[1])))
	var out: Array[Dictionary] = []
	for k: int in mini(maxi(count, 0), found.size()):
		var f: Array = found[k]
		var at: Vector2i = f[2]
		var ride: Ride = park.rides.ride(int(f[1]))
		out.append({"ride": int(f[1]), "name": ride.name, "entrance": at, "to": Vector2(at - tile).normalized()})
	return out
