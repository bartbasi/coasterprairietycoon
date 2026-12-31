# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GateTool
extends ParkTool
## Places a ride's entrance, then its exit (UX 4.19, 5.7). Every valid spot
## beside the ride is marked. The best one is suggested: for the entrance, the
## spot with the shortest walk over free tiles to a path; for the exit, a spot
## on the same side that also reaches a path without crossing the entrance's
## way. With no path in walking reach, the spot whose front is nearest a path.
## A tap on a marked spot places the gate there at once; Place takes the
## suggestion.

## How far to look for a path when ranking spots, in tiles.
const PATH_SEARCH: int = 8
## How far a walk to a path is followed, in steps.
const WALK_LIMIT: int = 60

## Called with the ride id after both gates are placed.
signal finished(ride_id: int)
## Every gate stands, placed by something else while the tool was open (the
## Connect card's one tap, say): the gate step is over (refresh()).
signal all_placed(ride_id: int)

var ride_id: int = 0
## The station being fitted: 0 for the first, or one of a transport ride's others.
var station: int = 0
## "entrance" or "exit".
var which: String = "entrance"
## Valid spots: [tile: Vector2i, dir: int] each, best first.
var spots: Array = []
var _chosen: int = -1
var _text: String = ""


func tool_name() -> String:
	return "gates"


func begin() -> void:
	_next_gate()


## True while a gate is still missing, at any station.
func pending() -> bool:
	var ride: Ride = park().rides.ride(ride_id)
	return ride != null and not _first_missing(ride).is_empty()


## [station, "entrance" or "exit"] for the first gate not placed, station by
## station, or [] when every gate is there.
static func _first_missing(ride: Ride) -> Array:
	for s: int in RideLink.station_count(ride):
		var g: Dictionary = RideLink.gates_of(ride, s)
		if (g["entrance"] as Vector2i).x < 0:
			return [s, "entrance"]
		if (g["exit"] as Vector2i).x < 0:
			return [s, "exit"]
	return []


## "Station 2 of 3. " for a ride with more than one station, else "".
func station_words() -> String:
	var ride: Ride = park().rides.ride(ride_id)
	var total: int = RideLink.station_count(ride) if ride != null else 1
	return "Station %d of %d. " % [station + 1, total] if total > 1 else ""


func tap(at: Vector2) -> void:
	var t: Vector2i = tile_at(at)
	# Through the Underground view the marked tiles are seen at the station's
	# floor, under the ground.
	var ride: Ride = park().rides.ride(ride_id)
	if ride != null and host != null and host.underground_on():
		t = tile_at_height(at, float(int(RideLink.gates_of(ride, station)["z"])))
	for i: int in spots.size():
		if spots[i][0] == t:
			_chosen = i
			_place()
			return
	# A finger is wider than a tile: a near miss takes the marked tile beside it.
	var near: int = -1
	var near_d: int = 3
	for i: int in spots.size():
		var d: int = absi(spots[i][0].x - t.x) + absi(spots[i][0].y - t.y)
		if maxi(absi(spots[i][0].x - t.x), absi(spots[i][0].y - t.y)) == 1 and d < near_d:
			near = i
			near_d = d
	if near >= 0:
		_chosen = near
		_place()
		return
	say("Tap one of the marked tiles beside the ride.")


func confirm() -> void:
	_place()


func cancel() -> bool:
	return false


func refresh() -> void:
	if ride_id == 0:
		return
	var ride: Ride = park().rides.ride(ride_id)
	var missing: Array = _first_missing(ride) if ride != null else []
	if ride != null and missing.is_empty():
		spots.clear()
		_chosen = -1
		_text = ""
		all_placed.emit(ride_id)
		return
	if not missing.is_empty() and (int(missing[0]) != station or str(missing[1]) != which):
		# The gate asked for stands now (or one came back with an undo): on to the one missing.
		station = int(missing[0])
		which = str(missing[1])
	_find_spots()


func info() -> Dictionary:
	var out: Dictionary = super.info()
	out["text"] = _text
	out["ok"] = _chosen >= 0
	out["can_confirm"] = _chosen >= 0
	out["label"] = "Place %s" % which
	out["station"] = station
	if _chosen >= 0:
		var r: CommandResult = park().check(_command(_chosen))
		out["cost"] = r.cost
	return out


func _next_gate() -> void:
	var ride: Ride = park().rides.ride(ride_id)
	if ride == null:
		spots.clear()
		_chosen = -1
		changed.emit()
		return
	var missing: Array = _first_missing(ride)
	if missing.is_empty():
		finished.emit(ride_id)
		return
	station = int(missing[0])
	which = str(missing[1])
	_find_spots()


func _place() -> void:
	if _chosen < 0 or _chosen >= spots.size():
		say("No room for the %s beside this ride." % which)
		return
	var ride: Ride = park().rides.ride(ride_id)
	var label: String = "%s %s" % [ride.name if ride != null else "Ride", which]
	if station > 0:
		label += ", station %d" % (station + 1)
	var result: CommandResult = host.run(_command(_chosen), label, ride_id)
	if not result.ok:
		return
	_next_gate()


func _command(i: int) -> Dictionary:
	var spot: Array = spots[i]
	var t: Vector2i = spot[0]
	return RideArea.ride_gate(ride_id, which, t.x, t.y, int(spot[1]), station)


## Every tile beside the ride where the gate passes the check, best first.
func _find_spots() -> void:
	spots.clear()
	_chosen = -1
	var p: Park = park()
	var ride: Ride = p.rides.ride(ride_id)
	if ride == null:
		changed.emit()
		return
	var gates: Dictionary = RideLink.gates_of(ride, station)
	var other: Vector2i = gates["entrance"] if which == "exit" else gates["exit"]
	var valid: Array = []
	for cand: Array in candidates(p, ride, station):
		var t: Vector2i = cand[0]
		if t == other:
			continue
		var dir: int = int(cand[1])
		if p.check(RideArea.ride_gate(ride_id, which, t.x, t.y, dir, station)).ok:
			valid.append([t, dir])
	# Walks to a path, worked out once for this gate. The exit's walk may not
	# cross the entrance or the entrance's own way to a path.
	var area: Rect2i = _walk_area(valid, other)
	var blocked: Dictionary[Vector2i, bool] = {}
	var entrance_dir: int = -1
	var own_entrance: Vector2i = gates["entrance"]
	if which == "exit" and own_entrance.x >= 0:
		entrance_dir = int(gates["entrance_dir"])
		blocked[own_entrance] = true
		var first: Dictionary = walk_field(p.world, area, {})
		for step: Vector2i in walk_way(first, own_entrance + World.DIRS[entrance_dir]):
			blocked[step] = true
	var field: Dictionary = walk_field(p.world, area, blocked)
	var dist: Dictionary = field["dist"]
	var any_walk: bool = false
	for v: Array in valid:
		if dist.has(v[0] + World.DIRS[int(v[1])]):
			any_walk = true
			break
	var scored: Array = []
	for v: Array in valid:
		var t: Vector2i = v[0]
		var dir: int = int(v[1])
		var front: Vector2i = t + World.DIRS[dir]
		# Without any walk in reach, the old rule: the front nearest a path.
		var score: int = _path_distance(p.world, front) * 1000
		if any_walk:
			if dist.has(front):
				score = int(dist[front]) * 10
				if entrance_dir >= 0 and dir != entrance_dir:
					score += 100000
			else:
				score += 1000000
		if other.x >= 0:
			# The exit prefers to be a little away from the entrance.
			score -= mini(absi(t.x - other.x) + absi(t.y - other.y), 9)
		scored.append([score, scored.size(), t, dir])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for s: Array in scored:
		spots.append([s[2], s[3]])
	if not spots.is_empty():
		_chosen = 0
		_text = "%sTap a marked tile for the %s, or Place for the one shown." % [station_words(), which]
	else:
		_text = "%sNo room for the %s beside this ride." % [station_words(), which]
	_show()
	changed.emit()


func _show() -> void:
	if host == null or host.view == null:
		return
	host.view.clear_ghost()
	# The view shows one ghost at a time: the marked spots, the suggestion first.
	var tiles: Array[Vector2i] = []
	for s: Array in spots:
		tiles.append(s[0])
	host.view.show_tiles(tiles, true)


## Spots beside a ride: [tile, dir pointing away from the ride]. Flat rides use
## their footprint. Tracked rides use the sides of the station.
static func candidates(p: Park, ride: Ride, for_station: int = 0) -> Array:
	var out: Array = []
	var seen: Dictionary[Vector2i, bool] = {}
	if ride.track != null and for_station > 0:
		# Another station of a transport ride: every side of its platform.
		var platform: Array[Vector2i] = ride.track.station_tiles(for_station)
		for t: Vector2i in platform:
			for side: int in 4:
				var n: Vector2i = t + World.DIRS[side]
				if p.world.in_map(n) and not seen.has(n) and not platform.has(n):
					seen[n] = true
					out.append([n, side])
		return out
	if ride.track != null:
		var tr: TrackRide = ride.track
		var station: Array[Vector2i] = []
		for i: int in tr.station_length:
			station.append(tr.station_tile + World.DIRS[tr.station_dir] * i)
		for side: int in [(tr.station_dir + 3) % 4, (tr.station_dir + 1) % 4]:
			for t: Vector2i in station:
				var n: Vector2i = t + World.DIRS[side]
				if p.world.in_map(n) and not seen.has(n) and not station.has(n):
					seen[n] = true
					out.append([n, side])
		return out
	var body: Array[Vector2i] = footprint(ride)
	for t: Vector2i in body:
		for dir: int in 4:
			var n: Vector2i = t + World.DIRS[dir]
			if body.has(n) or seen.has(n) or not p.world.in_map(n):
				continue
			seen[n] = true
			out.append([n, dir])
	return out


## The tiles a flat ride stands on.
static func footprint(ride: Ride) -> Array[Vector2i]:
	if not ride.tiles.is_empty():
		return ride.tiles
	var size: Vector2i = ride.def.footprint if ride.def != null else Vector2i.ONE
	if ride.rot % 2 == 1:
		size = Vector2i(size.y, size.x)
	var out: Array[Vector2i] = []
	for y: int in size.y:
		for x: int in size.x:
			out.append(ride.tile + Vector2i(x, y))
	return out


## The tiles a walk from the gate spots may use: around the spots, WALK_LIMIT
## out on every side.
static func _walk_area(valid: Array, other: Vector2i) -> Rect2i:
	var area: Rect2i = Rect2i()
	var started: bool = false
	for v: Array in valid:
		var t: Vector2i = v[0]
		if not started:
			area = Rect2i(t, Vector2i.ONE)
			started = true
		else:
			area = area.expand(t).expand(t + Vector2i.ONE)
	if other.x >= 0:
		area = area.expand(other).expand(other + Vector2i.ONE) if started else Rect2i(other, Vector2i.ONE)
	return area.grow(WALK_LIMIT) if started or other.x >= 0 else Rect2i()


## Steps from each free tile in the area to the nearest ground level path,
## breadth first out from the paths, up to WALK_LIMIT steps. Free means owned,
## dry, not too steep for a path, and nothing standing on it. Returns
## {"dist": {tile: steps}, "next": {tile: the tile one step nearer a path}}.
## Pure: it only reads the world.
static func walk_field(w: World, area: Rect2i, blocked: Dictionary[Vector2i, bool]) -> Dictionary:
	var dist: Dictionary[Vector2i, int] = {}
	var next: Dictionary[Vector2i, Vector2i] = {}
	var queue: Array[Vector2i] = []
	var box: Rect2i = area.intersection(Rect2i(0, 0, w.width, w.height))
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			var t: Vector2i = Vector2i(x, y)
			if blocked.has(t):
				continue
			for n: PathNode in w.paths.nodes_at(t):
				if n.kind == PathNode.KIND_PATH and n.z <= w.tile_top(t):
					dist[t] = 0
					queue.append(t)
					break
	var head: int = 0
	while head < queue.size():
		var t: Vector2i = queue[head]
		head += 1
		var d: int = dist[t]
		if d >= WALK_LIMIT:
			continue
		for dir: int in 4:
			var n: Vector2i = t + World.DIRS[dir]
			if dist.has(n) or blocked.has(n) or not box.has_point(n) or not _free(w, n):
				continue
			dist[n] = d + 1
			next[n] = t
			queue.append(n)
	return {"dist": dist, "next": next}


## The tiles of the walk from a tile to its path, the tile itself first and
## the path tile left out. Empty when no walk reaches it.
static func walk_way(field: Dictionary, from: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dist: Dictionary = field["dist"]
	var next: Dictionary = field["next"]
	var t: Vector2i = from
	while dist.has(t) and int(dist[t]) > 0 and out.size() <= WALK_LIMIT:
		out.append(t)
		t = next[t]
	return out


## A tile a path could be laid on to walk over.
static func _free(w: World, t: Vector2i) -> bool:
	if not w.is_owned(t) or w.is_water(t):
		return false
	var low: int = w.tile_low(t)
	var top: int = w.tile_top(t)
	if top - low > PathNode.SLOPE_RISE:
		return false
	return w.element_blocker(t, low, top + PathNode.CLEARANCE).is_empty()


## Tiles from t to the nearest path tile, counted in rings, or a large number.
static func _path_distance(w: World, t: Vector2i) -> int:
	for r: int in PATH_SEARCH + 1:
		for y: int in range(t.y - r, t.y + r + 1):
			for x: int in range(t.x - r, t.x + r + 1):
				if maxi(absi(x - t.x), absi(y - t.y)) != r:
					continue
				var c: Vector2i = Vector2i(x, y)
				if w.in_map(c) and not w.paths.nodes_at(c).is_empty():
					return r
	return PATH_SEARCH + 1
