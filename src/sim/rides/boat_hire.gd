# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name BoatHire
extends RefCounted
## The boats of one boat hire ride (DESIGN 5.4, 9.5, ROSTER 6). The ride is a
## 2 by 1 dock on dry land. Its long side faces the water (water_dir()), and
## the two water tiles in front of it are its berth, where idle boats are tied
## up. A boat that leaves backs out of its berth to the launch tile, wanders
## the lake from tile to tile for the hire time, finds its way back to the
## launch tile and glides into its berth.
##
## Boats move only over navigable tiles: owned water at the lake's level with
## the tile's ground under the water and nothing built low over it. Each boat
## holds the tile it is on and the next one (RideStore.boat_claims), so two
## boats are never on one tile. The berths of every dock are ride elements, so
## no boat wanders into them.
##
## Every choice is a pure function of the park, the ride, the boat and the
## tick (pick()), so nothing here draws from a random stream. A boat's
## position is its leg: three tiles and two ticks. Positions between ticks are
## a pure read (transform()).

@warning_ignore_start("integer_division")

enum Boat { DOCKED, LEAVING, OUT, RETURNING, ARRIVING, UNLOADING }
enum Leg { REST, PATH, WAIT, LEAVE, ARRIVE }

## DESIGN 5.4: a water body of at least 24 tiles.
const BODY_MIN: int = 24
## The dock may stand at most this far above the water.
const SHORE_DROP_MAX: int = 1
## Meters of free space over the water a boat needs, and that the berth keeps.
const HEADROOM: int = 2
const BERTH_CLEARANCE: int = 4
const MAX_BOATS: int = 16
## Ticks for one tile of travel (4 m at 1 m/s), the berth glide, a short wait.
const LEG_TICKS: int = 80
const DOCK_TICKS: int = 60
const WAIT_TICKS: int = 20
## A boat on its way home that has waited this long steps aside to any free
## tile, so two boats never stand nose to nose for ever.
const SIDESTEP_TICKS: int = 60
## A safety net: a boat stuck this long on its way home is brought straight
## to the dock. Two boats never share a tile, so a jam must end somehow.
const GIVE_UP_TICKS: int = 1200
## At most one boat out for this many navigable tiles, so boats have room.
const TILES_PER_BOAT: int = 4
## Leg codes for the berth slot, not a tile.
const SLOT: int = -1
## Where berth slots sit, in meters from the shore edge of the dock.
const SLOT_ROW: float = 1.35
const SLOT_ROW_STEP: float = 2.35
const SLOT_DROP_STEP: float = 0.5
const DOCK_LENGTH: float = 8.0

var level: int = 0
var state: PackedInt32Array = PackedInt32Array()
var leg: PackedInt32Array = PackedInt32Array()
## The leg's tiles as tile indexes (y * width + x), or SLOT. A path leg runs
## from the middle of the a-b edge, round the middle of b, to the middle of
## the b-c edge.
var tile_a: PackedInt32Array = PackedInt32Array()
var tile_b: PackedInt32Array = PackedInt32Array()
var tile_c: PackedInt32Array = PackedInt32Array()
var leg_start: PackedInt32Array = PackedInt32Array()
var leg_end: PackedInt32Array = PackedInt32Array()
var hire_end: PackedInt32Array = PackedInt32Array()
## Tick a homeward boat first found its way blocked, -1 when it is not.
var blocked_since: PackedInt32Array = PackedInt32Array()
## Boats tied up and ready, the next to load first.
var dock_order: PackedInt32Array = PackedInt32Array()
## Tick the front boat started loading.
var load_since: int = 0

## The route home, rebuilt from the world when it changes. Not saved: a pure
## function of the world, the dock and the lake level.
var _field: PackedInt32Array = PackedInt32Array()
var _field_version: int = -1
## World.land_version the field was built for: navigable() needs owned
## land, so buying lake tiles changes the field too.
var _field_land: int = -1
var _field_gate: int = -2
var _field_count: int = 0


func count() -> int:
	return state.size()


## The default fleet size for a definition, inside 1 to MAX_BOATS.
static func default_count(def: RideDef) -> int:
	var lo: int = clampi(def.boats_min, 1, MAX_BOATS)
	var hi: int = clampi(def.boats_max, lo, MAX_BOATS)
	return clampi(def.boats_default, lo, hi)


static func count_range(def: RideDef) -> Vector2i:
	var lo: int = clampi(def.boats_min, 1, MAX_BOATS)
	return Vector2i(lo, clampi(def.boats_max, lo, MAX_BOATS))


## What the dock and its boats cost new, in cents.
static func list_cost(def: RideDef, boats: int) -> int:
	return def.build_cost + boats * def.boat_price


## Makes n boats, all tied up in order.
func set_count(n: int) -> void:
	var k: int = clampi(n, 1, MAX_BOATS)
	state = _filled(k, Boat.DOCKED)
	leg = _filled(k, Leg.REST)
	tile_a = _filled(k, SLOT)
	tile_b = _filled(k, SLOT)
	tile_c = _filled(k, SLOT)
	leg_start = _filled(k, 0)
	leg_end = _filled(k, 0)
	hire_end = _filled(k, 0)
	blocked_since = _filled(k, -1)
	dock_order = PackedInt32Array()
	for b: int in k:
		dock_order.append(b)


static func _filled(n: int, value: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(n)
	out.fill(value)
	return out


## True when every boat is tied up with nobody aboard.
func all_home(r: Ride) -> bool:
	for b: int in count():
		if state[b] != Boat.DOCKED:
			return false
	return r.rider_count() == 0


func boats_out() -> int:
	var n: int = 0
	for b: int in count():
		if state[b] != Boat.DOCKED and state[b] != Boat.UNLOADING:
			n += 1
	return n


## True when the boat is moving under its own power now (for oars and paddles).
func moving(b: int) -> bool:
	if b < 0 or b >= count():
		return false
	return leg[b] == Leg.PATH or leg[b] == Leg.LEAVE or leg[b] == Leg.ARRIVE


# The dock and the lake (pure) -------------------------------------------------

## The side of the dock that faces the water. A model's local -Z.
static func water_dir(rot: int) -> int:
	return posmod(-rot, 4)


## The two berth tiles, in front of the dock tiles in the same order.
static func berths(tiles: Array[Vector2i], rot: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step: Vector2i = World.DIRS[water_dir(rot)]
	for t: Vector2i in tiles:
		out.append(t + step)
	return out


## Owned water at this level with its ground under the water and nothing built
## low over it.
static func navigable(w: World, tile: Vector2i, at_level: int) -> bool:
	if not w.is_owned(tile) or not w.is_water(tile) or w.water_level(tile) != at_level:
		return false
	if w.tile_top(tile) > at_level:
		return false
	return w.element_blocker(tile, at_level, at_level + HEADROOM).is_empty()


## Owned water tiles at this level joined to start, counted up to limit. Pure.
static func body_size(w: World, start: Vector2i, at_level: int, limit: int) -> int:
	if not w.is_owned(start) or not w.is_water(start) or w.water_level(start) != at_level:
		return 0
	var seen: Dictionary[int, bool] = {start.y * w.width + start.x: true}
	var todo: Array[Vector2i] = [start]
	var head: int = 0
	while head < todo.size() and seen.size() < limit:
		var t: Vector2i = todo[head]
		head += 1
		for dir: int in 4:
			var n: Vector2i = t + World.DIRS[dir]
			if not w.in_map(n) or seen.has(n.y * w.width + n.x):
				continue
			if w.is_owned(n) and w.is_water(n) and w.water_level(n) == at_level:
				seen[n.y * w.width + n.x] = true
				todo.append(n)
	return mini(seen.size(), limit)


## Why a dock cannot stand on these land tiles at height z, or {"level": w}
## when it can. The land itself was checked by RideArea.check_site. ignore_id
## skips the dock's own berth elements. Pure.
## Errors: no_shore (a dock tile has no water of one level in front of it),
## shore_high (the dock stands more than SHORE_DROP_MAX above the water),
## blocked (something is built on the berth), water_small (the lake has fewer
## than BODY_MIN owned tiles) and water_blocked (no open water to row out on).
static func dock_problem(park: Park, tiles: Array[Vector2i], rot: int, z: int, ignore_id: int = 0) -> Dictionary:
	var w: World = park.world
	var at: Array[Vector2i] = berths(tiles, rot)
	var lake: int = -1
	for b: Vector2i in at:
		if not w.in_map(b) or not w.is_owned(b) or not w.is_water(b) or w.water_level(b) <= 0:
			return {"error": "no_shore", "tile": SimRead.tile_to(b)}
		if lake >= 0 and w.water_level(b) != lake:
			return {"error": "no_shore", "tile": SimRead.tile_to(b)}
		lake = w.water_level(b)
	if z < lake:
		return {"error": "no_shore", "tile": SimRead.tile_to(at[0])}
	if z - lake > SHORE_DROP_MAX:
		return {"error": "shore_high", "tile": SimRead.tile_to(at[0]), "drop": z - lake, "max": SHORE_DROP_MAX}
	for b: Vector2i in at:
		var blocker: Dictionary = w.element_blocker(b, lake, lake + BERTH_CLEARANCE, World.EL_RIDE, ignore_id)
		if not blocker.is_empty():
			return {"error": "blocked", "tile": SimRead.tile_to(b), "blocker": blocker}
	var size: int = body_size(w, at[0], lake, BODY_MIN)
	if size < BODY_MIN:
		return {"error": "water_small", "tile": SimRead.tile_to(at[0]), "tiles": size, "need": BODY_MIN}
	if _launch_tile(w, at, rot, lake) < 0:
		return {"error": "water_blocked", "tile": SimRead.tile_to(at[0])}
	return {"level": lake}


## The open tile boats launch from and come home to: straight out from a berth
## first, then beside one along the shore. -1 when there is none. Pure.
static func _launch_tile(w: World, at: Array[Vector2i], rot: int, at_level: int) -> int:
	var out: Vector2i = World.DIRS[water_dir(rot)]
	var along: Vector2i = World.DIRS[(water_dir(rot) + 1) % 4]
	var tries: Array[Vector2i] = []
	for b: Vector2i in at:
		tries.append(b + out)
	for b: Vector2i in at:
		for side: int in [-1, 1]:
			var t: Vector2i = b + along * side
			if not at.has(t):
				tries.append(t)
	for t: Vector2i in tries:
		if navigable(w, t, at_level):
			return t.y * w.width + t.x
	return -1


func launch_tile(park: Park, r: Ride) -> int:
	return _launch_tile(park.world, berths(r.tiles, r.rot), r.rot, level)


## True while the dock still stands on the shore of its lake. Pure.
func dock_ok(park: Park, r: Ride) -> bool:
	var site: Dictionary = dock_problem(park, r.tiles, r.rot, r.base_z, r.id)
	return not site.has("error") and int(site["level"]) == level


# The tick --------------------------------------------------------------------

## One tick of the fleet: legs that end move on, then the front boat loads.
## RideStore calls this for the ride in ride id order.
func step(park: Park, r: Ride, store: RideStore) -> void:
	var now: int = park.clock.tick
	for b: int in count():
		if now < leg_end[b]:
			continue
		match state[b]:
			Boat.LEAVING:
				state[b] = Boat.OUT
				_set_leg(b, Leg.PATH, tile_b[b], tile_b[b], tile_c[b], now)
			Boat.OUT, Boat.RETURNING:
				_advance(park, r, store, b, now)
			Boat.ARRIVING:
				store.unclaim(tile_b[b])
				state[b] = Boat.UNLOADING
				_set_leg(b, Leg.REST, SLOT, SLOT, SLOT, now)
				leg_end[b] = now + RideStore.UNLOAD_TICKS
				store.end_boat_trip(park, r)
			Boat.UNLOADING:
				var seats: int = r.def.seats
				store.unload_seats(park, r, b * seats, seats)
				state[b] = Boat.DOCKED
				leg_end[b] = 0
				if dock_order.is_empty():
					load_since = now
				dock_order.append(b)
	_load(park, r, store, now)
	if dock_order.size() != count():
		r.phase = Ride.Phase.RUNNING
	else:
		r.phase = Ride.Phase.LOADING if r.state == Ride.State.OPEN else Ride.Phase.IDLE


func _advance(park: Park, r: Ride, store: RideStore, b: int, now: int) -> void:
	var w: World = park.world
	var here: int = tile_c[b]
	var prev: int = tile_b[b]
	if here < 0 or not navigable(w, _tile(w, here), level):
		# The water went away or something was built on it: the boat is
		# brought straight home and its riders step off.
		bring_home(store, b, now)
		return
	if state[b] == Boat.RETURNING and here == prev:
		# At the launch tile: glide into the berth.
		state[b] = Boat.ARRIVING
		_set_leg(b, Leg.ARRIVE, tile_a[b], here, SLOT, now)
		leg_end[b] = now + DOCK_TICKS
		return
	if state[b] == Boat.OUT and now >= hire_end[b]:
		state[b] = Boat.RETURNING
	var next: int = -1
	if state[b] == Boat.RETURNING:
		_ensure_field(park, r)
		if _field_gate < 0 or _field[here] < 0:
			bring_home(store, b, now)
			return
		next = _homeward(w, store, b, here, prev, now)
		if next == -2:
			bring_home(store, b, now)
			return
	else:
		next = _wander(park, r, store, b, here, prev, now)
	if next < 0:
		_set_leg(b, Leg.WAIT, tile_a[b], prev, here, now)
		leg_end[b] = now + WAIT_TICKS
		return
	if next != prev and next != here:
		store.claim(next)
	if prev != here and prev != next:
		store.unclaim(prev)
	if state[b] == Boat.OUT:
		blocked_since[b] = -1
	_set_leg(b, Leg.PATH, prev, here, next, now)


## The next tile on the way home: downhill on the route, free, smallest first.
## When blocked it waits, then steps aside to any free tile, and after
## GIVE_UP_TICKS gives -2: bring it home.
func _homeward(w: World, store: RideStore, b: int, here: int, prev: int, now: int) -> int:
	if _field[here] == 0:
		return here
	var best_free: int = -1
	var aside: int = -1
	for dir: int in 4:
		var t: Vector2i = _tile(w, here) + World.DIRS[dir]
		if not w.in_map(t):
			continue
		var index: int = t.y * w.width + t.x
		var d: int = _field[index]
		if d < 0 or (index != prev and store.claimed(index)):
			continue
		if d < _field[here] and (best_free < 0 or d < _field[best_free]):
			best_free = index
		if index != prev and (aside < 0 or d < _field[aside]):
			aside = index
	if best_free >= 0:
		# Only real progress home clears the wait; stepping aside does not.
		blocked_since[b] = -1
		return best_free
	if blocked_since[b] < 0:
		blocked_since[b] = now
	if now - blocked_since[b] >= GIVE_UP_TICKS:
		return -2
	if aside >= 0 and now - blocked_since[b] >= SIDESTEP_TICKS:
		return aside
	return -1


## A free neighbor to row to: straight on is likelier than a turn. Turns back
## only when nothing else is free.
func _wander(park: Park, r: Ride, store: RideStore, b: int, here: int, prev: int, now: int) -> int:
	var w: World = park.world
	var at: Vector2i = _tile(w, here)
	var heading: Vector2i = at - _tile(w, prev) if prev != here else Vector2i.ZERO
	# Boats out on the lake keep off the launch tile, the way in and out.
	_ensure_field(park, r)
	var options: PackedInt32Array = PackedInt32Array()
	var weights: PackedInt32Array = PackedInt32Array()
	var total: int = 0
	for dir: int in 4:
		var t: Vector2i = at + World.DIRS[dir]
		if not w.in_map(t):
			continue
		var index: int = t.y * w.width + t.x
		if index == prev or index == _field_gate or store.claimed(index) or not navigable(w, t, level):
			continue
		var weight: int = 4 if World.DIRS[dir] == heading else 2
		options.append(index)
		weights.append(weight)
		total += weight
	if options.is_empty():
		return prev if prev != here else -1
	var roll: int = pick(park.park_seed, r.id, b, now) % total
	for k: int in options.size():
		roll -= weights[k]
		if roll < 0:
			return options[k]
	return options[options.size() - 1]


## A boat leaves the water at once: its claims go, and its riders step off
## after the usual unloading time.
func bring_home(store: RideStore, b: int, now: int) -> void:
	for t: int in claims_of(b):
		store.unclaim(t)
	state[b] = Boat.UNLOADING
	blocked_since[b] = -1
	_set_leg(b, Leg.REST, SLOT, SLOT, SLOT, now)
	leg_end[b] = now + RideStore.UNLOAD_TICKS


## The tiles a boat holds now.
func claims_of(b: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	match state[b]:
		Boat.LEAVING, Boat.OUT, Boat.RETURNING:
			if tile_b[b] >= 0:
				out.append(tile_b[b])
			if tile_c[b] >= 0 and tile_c[b] != tile_b[b]:
				out.append(tile_c[b])
		Boat.ARRIVING:
			if tile_b[b] >= 0:
				out.append(tile_b[b])
	return out


func _load(park: Park, r: Ride, store: RideStore, now: int) -> void:
	if dock_order.is_empty():
		return
	var front: int = dock_order[0]
	var seats: int = r.def.seats
	var first: int = front * seats
	var aboard: int = 0
	for seat: int in range(first, mini(first + seats, r.riders.size())):
		if r.riders[seat] != 0:
			aboard += 1
	if r.state == Ride.State.BROKEN:
		# Broken at the dock: the boat cannot go, so its riders step off.
		if aboard > 0:
			store.unload_seats(park, r, first, seats)
		return
	if r.state == Ride.State.OPEN:
		aboard += store.board_seats(park, r, first, seats)
	if aboard == 0:
		if r.state == Ride.State.OPEN:
			r.idle_ticks += 1
		else:
			load_since = now
		return
	var leave: bool = r.state != Ride.State.OPEN or store.may_leave_since(r, aboard, seats, now, load_since)
	if not leave:
		return
	var target: Vector2i = _launch_target(park, r, store)
	if target.x >= 0:
		_dispatch(r, store, front, target.x, target.y, now)
	elif r.state != Ride.State.OPEN and launch_tile(park, r) < 0:
		# Closed with riders aboard and no water to row on: they step off.
		store.unload_seats(park, r, first, seats)


## [launch tile, first tile] for a boat leaving now, or [-1, -1] when it has
## to wait: the lake is full, the launch tile is taken or shut in.
func _launch_target(park: Park, r: Ride, store: RideStore) -> Vector2i:
	_ensure_field(park, r)
	var gate: int = _field_gate
	if gate < 0 or store.claimed(gate) or boats_out() >= maxi(1, _field_count / TILES_PER_BOAT):
		return Vector2i(-1, -1)
	var w: World = park.world
	var at: Vector2i = _tile(w, gate)
	var out: int = water_dir(r.rot)
	for k: int in 4:
		var t: Vector2i = at + World.DIRS[(out + k) % 4]
		if not w.in_map(t):
			continue
		var index: int = t.y * w.width + t.x
		if _field[index] > 0 and not store.claimed(index):
			return Vector2i(gate, index)
	return Vector2i(-1, -1)


func _dispatch(r: Ride, store: RideStore, b: int, gate: int, first: int, now: int) -> void:
	dock_order.remove_at(0)
	load_since = now
	store.record_departure(r, now)
	store.claim(gate)
	store.claim(first)
	state[b] = Boat.LEAVING
	_set_leg(b, Leg.LEAVE, SLOT, gate, first, now)
	leg_end[b] = now + DOCK_TICKS
	hire_end[b] = now + DOCK_TICKS + r.duration_s * SimClock.TICKS_PER_SECOND


func _set_leg(b: int, kind: Leg, a: int, mid: int, c: int, now: int) -> void:
	leg[b] = kind
	tile_a[b] = a
	tile_b[b] = mid
	tile_c[b] = c
	leg_start[b] = now
	leg_end[b] = now + (_path_ticks(a, mid, c) if kind == Leg.PATH else 0)


## Ticks for a path leg: a full straight tile, less for a turn, half a tile at
## the start or the end of a trip.
static func _path_ticks(a: int, b: int, c: int) -> int:
	if a == b or b == c:
		return LEG_TICKS / 2
	if a == c:
		return LEG_TICKS * 7 / 8
	if b - a != c - b:
		return LEG_TICKS * 4 / 5
	return LEG_TICKS


## The route home: walking distance in tiles from every navigable tile to the
## launch tile, -1 where there is no way. Rebuilt when the world changes.
func _ensure_field(park: Park, r: Ride) -> void:
	var w: World = park.world
	var gate: int = launch_tile(park, r)
	if _field_version == w.shape_version and _field_land == w.land_version and _field_gate == gate and _field.size() == w.width * w.height:
		return
	_field_version = w.shape_version
	_field_land = w.land_version
	_field_gate = gate
	_field = PackedInt32Array()
	_field.resize(w.width * w.height)
	_field.fill(-1)
	_field_count = 0
	if gate < 0:
		return
	_field[gate] = 0
	var todo: PackedInt32Array = PackedInt32Array([gate])
	var head: int = 0
	while head < todo.size():
		var index: int = todo[head]
		head += 1
		var t: Vector2i = _tile(w, index)
		for dir: int in 4:
			var n: Vector2i = t + World.DIRS[dir]
			if not w.in_map(n):
				continue
			var ni: int = n.y * w.width + n.x
			if _field[ni] >= 0 or not navigable(w, n, level):
				continue
			_field[ni] = _field[index] + 1
			todo.append(ni)
	_field_count = todo.size()


static func _tile(w: World, index: int) -> Vector2i:
	return Vector2i(index % w.width, index / w.width)


## A whole number from 0 to 2^31 - 1 that depends only on its inputs. The same
## on every machine: integer steps only.
static func pick(seed_value: int, ride_id: int, boat: int, tick: int) -> int:
	var h: int = (seed_value & 0x7fffffff) ^ 0x2545F491
	for v: int in [ride_id, boat, tick]:
		h = (h ^ (v & 0x7fffffff)) & 0xffffffff
		h = (h * 0x45d9f3b) & 0xffffffff
		h = (h ^ (h >> 16)) & 0xffffffff
		h = (h * 0x45d9f3b) & 0xffffffff
		h = (h ^ (h >> 16)) & 0xffffffff
	return h & 0x7fffffff


# Where boats are (pure) -------------------------------------------------------

## A boat in the world, between ticks: fraction is how far into the tick the
## view is, 0 to 1. The origin is on the water surface, the boat's front looks
## along -Z. Pure.
func transform(park: Park, r: Ride, b: int, fraction: float) -> Transform3D:
	if b < 0 or b >= count():
		return Transform3D.IDENTITY
	var w: World = park.world
	var frame: Array[Vector2] = dock_frame(r)
	var v: Vector2 = frame[2]
	var slot: Vector2 = slot_point(r, b)
	var now: float = float(park.clock.tick) + clampf(fraction, 0.0, 1.0)
	var span: float = maxf(1.0, float(leg_end[b] - leg_start[b]))
	var t: float = clampf((now - float(leg_start[b])) / span, 0.0, 1.0)
	var pos: Vector2 = slot
	var heading: Vector2 = -v
	match leg[b]:
		Leg.LEAVE:
			pos = slot.lerp(_center(w, tile_b[b]), _ease(t))
		Leg.ARRIVE:
			pos = _center(w, tile_b[b]).lerp(slot, _ease(t))
			var come: Vector2 = -v
			if tile_a[b] >= 0 and tile_a[b] != tile_b[b]:
				come = (_center(w, tile_b[b]) - _center(w, tile_a[b])).normalized()
			heading = _turn(come, -v, clampf(t * 1.6, 0.0, 1.0))
		Leg.PATH, Leg.WAIT:
			var at: float = t if leg[b] == Leg.PATH else 1.0
			var curve: Array[Vector2] = _curve(w, tile_a[b], tile_b[b], tile_c[b], at)
			pos = curve[0]
			heading = curve[1] if curve[1].length_squared() > 1e-6 else -v
			if tile_a[b] == tile_b[b] and leg[b] == Leg.PATH:
				# Just launched: turn from the berth heading to the way out.
				heading = _turn(-v, heading, clampf(t / 0.6, 0.0, 1.0))
	var yaw: float = atan2(-heading.x, -heading.y)
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, float(level), pos.y))


## [shore edge middle, along the dock (u), out over the water (v)], in world
## meters on the ground plane (x, z).
static func dock_frame(r: Ride) -> Array[Vector2]:
	var fp: Vector2i = r.def.footprint if r.def != null else Vector2i(2, 1)
	if posmod(r.rot, 2) == 1:
		fp = Vector2i(fp.y, fp.x)
	var center: Vector2 = Vector2((r.tile.x + fp.x * 0.5) * World.TILE, (r.tile.y + fp.y * 0.5) * World.TILE)
	var wd: int = water_dir(r.rot)
	var v: Vector2 = Vector2(World.DIRS[wd])
	var u: Vector2 = Vector2(World.DIRS[(wd + 1) % 4])
	var depth: float = float(mini(fp.x, fp.y)) * World.TILE * 0.5
	return [center + v * depth, u, v]


## Where boat b is tied up: in one row of up to 5 along the dock, or two rows.
func slot_point(r: Ride, b: int) -> Vector2:
	var local: Vector2 = slot_local(b, count(), r.base_z - level)
	var frame: Array[Vector2] = dock_frame(r)
	return frame[0] + frame[1] * local.x + frame[2] * local.y


## A slot in dock space: x along the dock from its middle, y out from the shore.
static func slot_local(b: int, n: int, drop: int) -> Vector2:
	var rows: int = 1 if n <= 5 else 2
	var cols: int = (n + rows - 1) / rows
	var pitch: float = minf(1.6, DOCK_LENGTH / float(maxi(1, cols)))
	var row: int = b / maxi(1, cols)
	var col: int = b % maxi(1, cols)
	var x: float = (float(col) + 0.5 - float(cols) * 0.5) * pitch
	return Vector2(x, SLOT_ROW + SLOT_ROW_STEP * float(row) + SLOT_DROP_STEP * float(maxi(0, drop)))


static func _center(w: World, index: int) -> Vector2:
	return Vector2((index % w.width) * World.TILE + World.TILE * 0.5, (index / w.width) * World.TILE + World.TILE * 0.5)


## [position, heading] on a path leg at t. A curve from the middle of the a-b
## edge round b to the middle of the b-c edge; a loop when the boat turns back.
static func _curve(w: World, a: int, b: int, c: int, t: float) -> Array[Vector2]:
	var pb: Vector2 = _center(w, b)
	var p0: Vector2 = (_center(w, a) + pb) * 0.5
	var p2: Vector2 = (pb + _center(w, c)) * 0.5
	if a == c and a != b:
		var dir: Vector2 = (pb - p0).normalized()
		var side: Vector2 = Vector2(-dir.y, dir.x)
		var c1: Vector2 = p0 + dir * 2.5 + side * 1.5
		var c2: Vector2 = p0 + dir * 2.5 - side * 1.5
		var s: float = 1.0 - t
		var pos: Vector2 = p0 * (s * s * s) + c1 * (3.0 * s * s * t) + c2 * (3.0 * s * t * t) + p0 * (t * t * t)
		var tan: Vector2 = (c1 - p0) * (3.0 * s * s) + (c2 - c1) * (6.0 * s * t) + (p0 - c2) * (3.0 * t * t)
		return [pos, tan.normalized()]
	var q: float = 1.0 - t
	var at: Vector2 = p0 * (q * q) + pb * (2.0 * q * t) + p2 * (t * t)
	var d: Vector2 = (pb - p0) * (2.0 * q) + (p2 - pb) * (2.0 * t)
	if d.length_squared() < 1e-6:
		d = p2 - p0
	return [at, d.normalized() if d.length_squared() > 1e-6 else Vector2.ZERO]


static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


## A heading part way from one direction to another, the short way round.
static func _turn(from: Vector2, to: Vector2, t: float) -> Vector2:
	var a: float = from.angle()
	var b: float = to.angle()
	return Vector2.from_angle(lerp_angle(a, b, _ease(t)))


# Saving ------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"level": level, "state": Array(state), "leg": Array(leg),
		"a": Array(tile_a), "b": Array(tile_b), "c": Array(tile_c),
		"start": Array(leg_start), "end": Array(leg_end), "hire_end": Array(hire_end),
		"blocked": Array(blocked_since), "dock_order": Array(dock_order), "load_since": load_since,
	}


## Reads what to_dict() wrote. null when anything is missing, out of range or
## does not fit together; the caller then ties every boat up again.
static func from_dict(data: Dictionary, def: RideDef, tiles_on_map: int) -> BoatHire:
	var top: int = 2147483647
	var states: Variant = SimRead.ints(data.get("state"), 0, Boat.UNLOADING, MAX_BOATS)
	if states == null:
		return null
	var n: int = (states as PackedInt32Array).size()
	var range_ok: Vector2i = count_range(def)
	if n < 1 or n > MAX_BOATS:
		return null
	var boats: BoatHire = BoatHire.new()
	boats.level = SimRead.int_at(data, "level", 1, World.MAX_HEIGHT, -1)
	if boats.level < 0:
		return null
	boats.state = states
	var lists: Array[Variant] = [
		SimRead.ints(data.get("leg"), 0, Leg.ARRIVE, MAX_BOATS),
		SimRead.ints(data.get("a"), SLOT, tiles_on_map - 1, MAX_BOATS),
		SimRead.ints(data.get("b"), SLOT, tiles_on_map - 1, MAX_BOATS),
		SimRead.ints(data.get("c"), SLOT, tiles_on_map - 1, MAX_BOATS),
		SimRead.ints(data.get("start"), 0, top, MAX_BOATS),
		SimRead.ints(data.get("end"), 0, top, MAX_BOATS),
		SimRead.ints(data.get("hire_end"), 0, top, MAX_BOATS),
		SimRead.ints(data.get("blocked"), -1, top, MAX_BOATS),
	]
	for list: Variant in lists:
		if list == null or (list as PackedInt32Array).size() != n:
			return null
	boats.leg = lists[0]
	boats.tile_a = lists[1]
	boats.tile_b = lists[2]
	boats.tile_c = lists[3]
	boats.leg_start = lists[4]
	boats.leg_end = lists[5]
	boats.hire_end = lists[6]
	boats.blocked_since = lists[7]
	var order: Variant = SimRead.ints(data.get("dock_order"), 0, n - 1, MAX_BOATS)
	if order == null:
		return null
	boats.dock_order = order
	boats.load_since = SimRead.int_at(data, "load_since", 0, top, 0)
	# Every tied up boat is in the line once, and only those.
	var docked: int = 0
	for b: int in n:
		var s: int = boats.state[b]
		if s == Boat.DOCKED:
			docked += 1
			if boats.dock_order.count(b) != 1:
				return null
		elif boats.dock_order.has(b):
			return null
		# The leg must suit the state, and boats out must be on tiles.
		var kind: int = boats.leg[b]
		var on_water: bool = s == Boat.LEAVING or s == Boat.OUT or s == Boat.RETURNING or s == Boat.ARRIVING
		if on_water and boats.tile_b[b] < 0:
			return null
		if (s == Boat.OUT or s == Boat.RETURNING) and ((kind != Leg.PATH and kind != Leg.WAIT) or boats.tile_a[b] < 0 or boats.tile_c[b] < 0):
			return null
		if s == Boat.LEAVING and (kind != Leg.LEAVE or boats.tile_c[b] < 0):
			return null
		if s == Boat.ARRIVING and kind != Leg.ARRIVE:
			return null
		if (s == Boat.DOCKED or s == Boat.UNLOADING) and kind != Leg.REST:
			return null
	if docked != boats.dock_order.size():
		return null
	if n < range_ok.x or n > range_ok.y:
		return null
	return boats
