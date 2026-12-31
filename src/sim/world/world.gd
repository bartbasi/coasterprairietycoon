# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name World
extends RefCounted
## Terrain, what stands on each tile, and the path graph (ARCHITECTURE 6).
## Tile (x, y) is 4 m square: Godot X = 4x, Z = 4y, height = Y.
## Directions: 0 north (toward smaller y), 1 east, 2 south, 3 west.
##
## Saving. The world saves every tile element itself, whoever added it. A
## store that adds elements (rides, track, stalls) must not add them again in
## its own from_dict(). Counters (litter and scenery windows, bins nearby) are
## rebuilt on load from the saved pieces.

const TILE: float = 4.0
const CHUNK: int = 16
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const LAYER_TERRAIN: int = 0
const LAYER_PATHS: int = 1
const LAYER_SCENERY: int = 2
const LAYER_COUNT: int = 3
## Element kinds.
const EL_PATH: int = 0
const EL_RIDE: int = 1
const EL_TRACK: int = 2
const EL_STALL: int = 3
const EL_SCENERY: int = 4
const EL_GATE: int = 5
## Heights (ARCHITECTURE 6, DESIGN 5.2), and a far ceiling for element boxes,
## which may stand above the terrain limit (track on tall supports).
const MAX_HEIGHT: int = 64
const MAX_BOX: int = 255
const MIN_SIZE: int = 1
const MAX_SIZE: int = 128
## Window radii for the surroundings counters (DESIGN 7.13, 7.22, 18.4).
const DIRT_RADIUS: int = 2
const SCENERY_RADIUS: int = 2
const BIN_RADIUS: int = 3
const BROKEN_RADIUS: int = 2
const MAX_TILE_VALUE: int = 12
## Walls and fences on a tile edge (DESIGN 18.1): up to 4 levels of 3 m.
const EDGE_LEVELS: int = 4
const EDGE_LEVEL_M: int = 3
## How far spilled litter looks for room (DESIGN 7.13). Beyond it, it is lost.
const LITTER_SEARCH: int = 16
## Far ceiling on the price of one tile of land: $1,000,000.
const MAX_LAND_PRICE: int = 100000000

var width: int = 0
var height: int = 0
## (width + 1) * (height + 1) corner heights in meters, row by row.
var corners: PackedInt32Array = PackedInt32Array()
## Per tile: surface paint (0 grass, 1 short grass, 2 sand, 3 dirt, 4 rock),
## water level (0 none), owned (0 or 1).
var paint: PackedByteArray = PackedByteArray()
var water: PackedInt32Array = PackedInt32Array()
var owned: PackedByteArray = PackedByteArray()
## Per tile: the scenario's price for the tile in cents, 0 when it was never
## for sale (DESIGN 5.5). A tile is for sale while it is not owned and has a
## price. A bought tile keeps its price, so undoing the purchase knows what to
## give back. Read it through sale_price() and is_for_sale().
var sale: PackedInt32Array = PackedInt32Array()
var paths: PathGraph = PathGraph.new()
## Park gate: the middle tile, the direction out of the park, and node ids.
var gate_tile: Vector2i = Vector2i.ZERO
var gate_dir: int = 0
## First path node inside the park, and the far end of the public road.
var gate_node: int = 0
var arrival_node: int = 0
## Placed scenery by id: {"id", "def", "tile": Vector2i, "size": 1 or 2,
## "rot", "z", "to", "value", "paid", "day", "scen": bool}. Read it through
## scenery_item() and scenery_in_chunk().
var scenery: Dictionary[int, Dictionary] = {}
var scenery_ids: PackedInt32Array = PackedInt32Array()
var next_scenery_id: int = 1

## Per tile: elements as 4 ints each (kind, id, from, to), sorted by from,
## then kind, then id.
var _els: Array[PackedInt32Array] = []
## Element key (id * 8 + kind) to the tile indexes it sits on.
var _el_tiles: Dictionary[int, PackedInt32Array] = {}
## Scenery ids element_blocker() looks through for the length of one pure
## check (DesignArea: the map's own trees a design would clear). Always
## empty outside that check. Not saved.
var ghost_clear: Dictionary[int, bool] = {}
## True while ghost_clear is in use or ghost_collect is on, so the blocker
## test costs one bool when neither is. Not saved.
var ghost_on: bool = false
## For the length of one pure check (TreeClearing): element_blocker() and
## LandArea look through the map's own trees and plants, scenery placed by
## the scenario whose def id is in ghost_defs, and list each one they pass in
## ghost_found, in the order met. Off and empty outside that check. Not saved.
var ghost_collect: bool = false
var ghost_defs: Dictionary[String, bool] = {}
var ghost_found: PackedInt32Array = PackedInt32Array()
## How many scenery defs ghost_defs was built from (TreeClearing). Not saved.
var ghost_defs_count: int = -1
## For the length of one pure check (RideMove): while ghost_on, the boxes of
## this ride (its track, body and gates) are looked through, so a ride being
## moved never stands in its own way. 0 for none. Not saved.
var ghost_ride: int = 0
## For the length of one plan (RideLink with GateGround): the ground as a
## land change not made yet would leave it, so the plan's checks of gates
## and paths see that ground. ghost_ground() sets it and end_ghost_ground()
## puts the true corners back. Park.check leaves it on, so the plan can
## check; Park.tick, a command being applied (Park._plan_of) and pack() end
## it first, so nothing is ever built, ticked or saved on ground that is not
## there. Not saved.
var ghost_ground_on: bool = false
var _true_corners: PackedInt32Array = PackedInt32Array()
## Dirty chunk indexes per layer, for the view only. Not simulation state.
var _dirty: Array[Dictionary] = []
## Per tile window sums: litter and vomit within 2 tiles, scenery value s
## within 2 tiles, and s itself before the cap. GuestStore._second reads
## _litter_win, _vomit_win, _broken_win, _broken_keys and _scenery_win
## directly, because a function call per read costs too much there.
var _litter_win: PackedInt32Array = PackedInt32Array()
var _vomit_win: PackedInt32Array = PackedInt32Array()
## Path and queue pieces (not road) and their dirt, litter + 3 x vomit, kept
## as pieces and dirt change, for the park rating. Not saved: a load counts
## them again.
var path_pieces: int = 0
var path_dirt: int = 0
var _scenery_sum: PackedInt32Array = PackedInt32Array()
var _scenery_win: PackedInt32Array = PackedInt32Array()
## Chunks where terrain, water or scenery changed, for the ride bonuses
## (RATINGS 9.7). Simulation side but not saved: a loaded park works every
## bonus out again.
var _bonus_chunks: Dictionary[Vector2i, bool] = {}
## Per tile: how many of its 8 neighbors have long grass that counts (DESIGN
## 12.2, 18.4). Set by Grounds; rebuilt from the grounds record on load.
var _long_near: PackedByteArray = PackedByteArray()
## Per tile: 1 where the grass is long (Grounds, set_long_grass). It costs its
## neighbors scenery value only while a handyman could mow it: while a path
## piece that is not road stands within one tile (_path_near > 0).
var _long: PackedByteArray = PackedByteArray()
## Per tile: path pieces that are not road within one tile, the 3 by 3
## square a handyman works from (Grounds). Kept by add_path and remove_path,
## rebuilt on load.
var _path_near: PackedInt32Array = PackedInt32Array()
## Edge pieces (DESIGN 18.1): scenery items with "edge" (the side of their
## tile they stand on, a DIRS index) and "level" (0 to 3). They take no tile
## element. This holds them by slot, edge_key() * EDGE_LEVELS + level, to the
## scenery id. Rebuilt from the scenery records on load. Only looked up,
## never walked through.
var _edge_slots: Dictionary[int, int] = {}
## Face pieces (FEATURES F26): posters, awnings and neon signs on one face
## of a wall. Records like edge pieces, with "face": 0 when it hangs on the
## face toward its own tile (the wall's tile), 1 toward the tile across the
## edge. Slot face_slot() to the scenery id. Rebuilt on load, only looked up.
var _face_slots: Dictionary[int, int] = {}
## Every face piece id, ascending.
var _face_ids: PackedInt32Array = PackedInt32Array()
## Goes up when a face piece is added or removed, for the lit path count.
var face_version: int = 0
## Per tile: broken path items within 2 tiles (DESIGN 7.22, T37).
var _broken_win: PackedInt32Array = PackedInt32Array()
## Every broken path item as node id * 4 + edge, ascending. Rebuilt on load.
## Read it through broken_items().
var _broken_keys: PackedInt32Array = PackedInt32Array()
## Tile index to the bins within 3 tiles, as node id * 4 + edge, ascending.
var _bins: Dictionary[int, PackedInt32Array] = {}
var _scenery_by_chunk: Dictionary[Vector2i, PackedInt32Array] = {}
## Goes up on every change to corners, water or elements. Caches that depend on
## the ground, water and what stands on it (boat routes) compare it. Not saved:
## a cache built after a load reads the loaded world.
var shape_version: int = 0
## Goes up when a tile is bought or put up for sale. For the view only (the
## land tool's for sale marks). Not saved.
var land_version: int = 0
## Goes up when a path item is placed, removed, broken or repaired. For the
## caches built from path items (night lights). Not saved.
var items_version: int = 0
## Goes up when an edge piece changes in place, keeping its id and so the count
## of scenery: a swap for another def (a hedge for a gate), a roof marked on or
## off walls. Plans that read what a wall is (RideLink) compare it. Not saved,
## not part of any hash, no effect on the simulation.
var edge_version: int = 0
## Goes up on every change to a corner height only (shape_version also counts
## water and everything placed). For the caches that read the ground alone
## (tunnel cover). Not saved.
var ground_version: int = 0
## The ride link planner's guide for this park (RideLink._guide_co) and what it
## was worked out for. Kept here so it goes with the park. Not saved, not
## part of any hash, no effect on the simulation.
var link_guide: PackedInt32Array = PackedInt32Array()
var link_guide_key: Array = []
## True when the scenario allows underground building (DESIGN 5.9,
## ScenarioDef.underground): blocker() lets boxes into the terrain. Set by
## ScenarioState from the scenario's rules at the start and after a load.
var underground: bool = false


func _init() -> void:
	for i: int in LAYER_COUNT:
		_dirty.append({})


## Makes an empty map: flat at base_height, grass, no water, nothing owned.
func setup(w: int, h: int, base_height: int) -> void:
	width = clampi(w, MIN_SIZE, MAX_SIZE)
	height = clampi(h, MIN_SIZE, MAX_SIZE)
	corners = PackedInt32Array()
	corners.resize((width + 1) * (height + 1))
	corners.fill(clampi(base_height, 0, MAX_HEIGHT))
	paint = PackedByteArray()
	paint.resize(width * height)
	paint.fill(0)
	water = PackedInt32Array()
	water.resize(width * height)
	water.fill(0)
	owned = PackedByteArray()
	owned.resize(width * height)
	owned.fill(0)
	sale = PackedInt32Array()
	sale.resize(width * height)
	sale.fill(0)
	land_version += 1
	paths = PathGraph.new()
	path_pieces = 0
	path_dirt = 0
	gate_tile = Vector2i.ZERO
	gate_dir = 0
	gate_node = 0
	arrival_node = 0
	scenery.clear()
	scenery_ids = PackedInt32Array()
	next_scenery_id = 1
	_reset_tiles()
	shape_version += 1
	ground_version += 1
	for layer: int in LAYER_COUNT:
		_mark_all(layer)


func _reset_tiles() -> void:
	var n: int = width * height
	_els.clear()
	_els.resize(n)
	for i: int in n:
		_els[i] = PackedInt32Array()
	_el_tiles.clear()
	_litter_win = PackedInt32Array()
	_litter_win.resize(n)
	_litter_win.fill(0)
	_vomit_win = _litter_win.duplicate()
	_scenery_sum = _litter_win.duplicate()
	_scenery_win = _litter_win.duplicate()
	_long_near = PackedByteArray()
	_long_near.resize(n)
	_long_near.fill(0)
	_long = _long_near.duplicate()
	_path_near = PackedInt32Array()
	_path_near.resize(n)
	_path_near.fill(0)
	_broken_win = _litter_win.duplicate()
	_broken_keys = PackedInt32Array()
	_edge_slots.clear()
	_face_slots.clear()
	_face_ids = PackedInt32Array()
	face_version += 1
	_bins.clear()
	_scenery_by_chunk.clear()


func in_map(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < width and tile.y < height


func is_owned(tile: Vector2i) -> bool:
	return in_map(tile) and owned[tile.y * width + tile.x] == 1


## Marks a rectangle of tiles owned or not. For scenario setup and tests.
func set_owned_rect(rect: Rect2i, value: bool) -> void:
	for y: int in range(maxi(rect.position.y, 0), mini(rect.end.y, height)):
		for x: int in range(maxi(rect.position.x, 0), mini(rect.end.x, width)):
			set_owned(Vector2i(x, y), value)


## Marks one tile owned or not. The fence runs along the edge of the owned
## land, so the neighbors' chunks are redrawn too. No checks: the land
## commands check first.
func set_owned(tile: Vector2i, value: bool) -> void:
	if not in_map(tile):
		return
	owned[tile.y * width + tile.x] = 1 if value else 0
	land_version += 1
	mark_dirty(LAYER_TERRAIN, tile)
	for d: Vector2i in DIRS:
		mark_dirty(LAYER_TERRAIN, tile + d)


## Puts a rectangle of tiles up for sale at a price per tile in cents, or takes
## them off sale with 0. Owned tiles are left as they are. For scenario setup.
func set_sale_rect(rect: Rect2i, price: int) -> void:
	var cents: int = clampi(price, 0, MAX_LAND_PRICE)
	for y: int in range(maxi(rect.position.y, 0), mini(rect.end.y, height)):
		for x: int in range(maxi(rect.position.x, 0), mini(rect.end.x, width)):
			if owned[y * width + x] == 0:
				sale[y * width + x] = cents
				mark_dirty(LAYER_TERRAIN, Vector2i(x, y))
	land_version += 1


## The scenario's price for a tile in cents, 0 when it was never for sale.
func sale_price(tile: Vector2i) -> int:
	return sale[tile.y * width + tile.x] if in_map(tile) and sale.size() == width * height else 0


## True while the tile can be bought (DESIGN 5.5).
func is_for_sale(tile: Vector2i) -> bool:
	return in_map(tile) and owned[tile.y * width + tile.x] == 0 and sale_price(tile) > 0


func corner(x: int, y: int) -> int:
	return corners[clampi(y, 0, height) * (width + 1) + clampi(x, 0, width)]


## Sets one corner height. For scenario setup and the terrain tool; it does no
## checks of its own.
func set_corner(x: int, y: int, value: int) -> void:
	if x < 0 or y < 0 or x > width or y > height:
		return
	corners[y * (width + 1) + x] = clampi(value, 0, MAX_HEIGHT)
	shape_version += 1
	ground_version += 1
	for dy: int in [-1, 0]:
		for dx: int in [-1, 0]:
			var t: Vector2i = Vector2i(x + dx, y + dy)
			if in_map(t):
				mark_dirty(LAYER_TERRAIN, t)


## Highest and lowest corner of a tile.
func tile_top(tile: Vector2i) -> int:
	return maxi(maxi(corner(tile.x, tile.y), corner(tile.x + 1, tile.y)), maxi(corner(tile.x, tile.y + 1), corner(tile.x + 1, tile.y + 1)))


func tile_low(tile: Vector2i) -> int:
	return mini(mini(corner(tile.x, tile.y), corner(tile.x + 1, tile.y)), mini(corner(tile.x, tile.y + 1), corner(tile.x + 1, tile.y + 1)))


## The two corners on one edge of a tile, as corner heights.
func edge_corners(tile: Vector2i, dir: int) -> Vector2i:
	var nw: int = corner(tile.x, tile.y)
	var ne: int = corner(tile.x + 1, tile.y)
	var sw: int = corner(tile.x, tile.y + 1)
	var se: int = corner(tile.x + 1, tile.y + 1)
	match dir:
		0:
			return Vector2i(nw, ne)
		1:
			return Vector2i(ne, se)
		2:
			return Vector2i(sw, se)
	return Vector2i(nw, sw)


## Ground height at a world position, bilinear inside the tile.
func ground_at(wx: float, wz: float) -> float:
	var fx: float = clampf(wx / TILE, 0.0, width)
	var fy: float = clampf(wz / TILE, 0.0, height)
	var x: int = mini(int(fx), width - 1)
	var y: int = mini(int(fy), height - 1)
	var top: float = lerpf(corner(x, y), corner(x + 1, y), fx - x)
	var bottom: float = lerpf(corner(x, y + 1), corner(x + 1, y + 1), fx - x)
	return lerpf(top, bottom, fy - y)


## Sets one tile's water level. For the water tool and tests; it does no
## checks of its own.
func set_water(tile: Vector2i, level: int) -> void:
	if not in_map(tile):
		return
	water[tile.y * width + tile.x] = clampi(level, 0, MAX_HEIGHT)
	shape_version += 1
	mark_dirty(LAYER_TERRAIN, tile)


func water_level(tile: Vector2i) -> int:
	return water[tile.y * width + tile.x] if in_map(tile) else 0


## A water tile has its level above its lowest corner (DESIGN 5.4).
func is_water(tile: Vector2i) -> bool:
	return in_map(tile) and water[tile.y * width + tile.x] > tile_low(tile)


## The path piece that lies on the ground of a tile: Vector2i(deck z, slope),
## slope -1 for flat. (-1, -1) when the ground is neither flat nor a 2 m path
## slope (DESIGN 5.2), so a path there would need to be raised. Pure.
func ground_piece(tile: Vector2i) -> Vector2i:
	if not in_map(tile):
		return Vector2i(-1, -1)
	var n: Vector2i = edge_corners(tile, 0)
	var s: Vector2i = edge_corners(tile, 2)
	var w: Vector2i = edge_corners(tile, 3)
	var e: Vector2i = edge_corners(tile, 1)
	if n.x == n.y and s.x == s.y and n.x == s.x:
		return Vector2i(n.x, -1)
	if n.x == n.y and s.x == s.y:
		if n.x == s.x + PathNode.SLOPE_RISE:
			return Vector2i(s.x, 0)
		if s.x == n.x + PathNode.SLOPE_RISE:
			return Vector2i(n.x, 2)
	if w.x == w.y and e.x == e.y:
		if e.x == w.x + PathNode.SLOPE_RISE:
			return Vector2i(w.x, 1)
		if w.x == e.x + PathNode.SLOPE_RISE:
			return Vector2i(e.x, 3)
	return Vector2i(-1, -1)


## True when a deck at z with this slope is at or above the ground at every
## corner of the tile. False means the terrain pokes through (a tunnel, which
## needs underground building, DESIGN 5.9).
func deck_clears_terrain(tile: Vector2i, z: int, slope: int) -> bool:
	for dir: int in 4:
		var deck: int = z
		if slope >= 0:
			if dir == slope:
				deck = z + PathNode.SLOPE_RISE
			elif dir != (slope + 2) % 4:
				continue
		var c: Vector2i = edge_corners(tile, dir)
		if c.x > deck or c.y > deck:
			return false
	return true


## Whole meters from the ground to the middle of a deck, 0 on the ground.
func deck_elevation(tile: Vector2i, z: int, slope: int) -> int:
	var deck4: int = 4 * z + (4 if slope >= 0 else 0)
	var ground4: int = corner(tile.x, tile.y) + corner(tile.x + 1, tile.y) + corner(tile.x, tile.y + 1) + corner(tile.x + 1, tile.y + 1)
	@warning_ignore("integer_division")
	return maxi(0, (deck4 - ground4) / 4)


# Elements -----------------------------------------------------------------


## What blocks a clearance box on a tile, or an empty dictionary when it is
## clear. A blocker is {"kind": EL_*, "id": int, "from": int, "to": int}, or
## {"kind": -1, "reason": "terrain" | "not_owned" | "off_map" | "water"}.
## ignore_kind and ignore_id skip the caller's own elements.
## Terrain blocks a box that starts below the tile's highest corner. Water
## blocks a box on a water tile that starts less than 1 m above the water.
## Boxes are half open: from 0 to 3 and from 3 to 6 do not meet.
func blocker(tile: Vector2i, from_height: int, to_height: int, ignore_kind: int = -1, ignore_id: int = 0) -> Dictionary:
	if not in_map(tile):
		return {"kind": -1, "reason": "off_map"}
	if not is_owned(tile):
		return {"kind": -1, "reason": "not_owned"}
	# Underground building (DESIGN 5.9): the terrain is dug out, and a box
	# wholly under the ground may lie below a lake.
	if from_height < tile_top(tile) and not underground:
		return {"kind": -1, "reason": "terrain"}
	if is_water(tile) and from_height < water_level(tile) + 1 and not (underground and to_height <= tile_low(tile)):
		return {"kind": -1, "reason": "water"}
	return element_blocker(tile, from_height, to_height, ignore_kind, ignore_id)


func is_clear(tile: Vector2i, from_height: int, to_height: int) -> bool:
	return blocker(tile, from_height, to_height).is_empty()


## Only the elements part of blocker(): no map, land, terrain or water test.
## For callers that test the ground their own way (sloped paths, scenery).
func element_blocker(tile: Vector2i, from_height: int, to_height: int, ignore_kind: int = -1, ignore_id: int = 0) -> Dictionary:
	if not in_map(tile):
		return {"kind": -1, "reason": "off_map"}
	var list: PackedInt32Array = _els[tile.y * width + tile.x]
	var i: int = 0
	while i < list.size():
		var kind: int = list[i]
		var id: int = list[i + 1]
		var a: int = list[i + 2]
		var b: int = list[i + 3]
		i += 4
		if kind == ignore_kind and id == ignore_id:
			continue
		if a < to_height and from_height < b:
			if kind == EL_SCENERY and ghost_on and ghost_skip(id):
				continue
			if ghost_on and id == ghost_ride and (kind == EL_TRACK or kind == EL_RIDE):
				continue
			return {"kind": kind, "id": id, "from": a, "to": b}
	return {}


## The ground as if changes ([cx, cy, old, new], as LandArea gives them)
## were made: see ghost_ground_on. A ghost already on is ended first.
func ghost_ground(changes: Array) -> void:
	end_ghost_ground()
	_true_corners = corners
	var next: PackedInt32Array = corners.duplicate()
	var row: int = width + 1
	for v: Variant in changes:
		var e: Array = v
		var cx: int = int(e[0])
		var cy: int = int(e[1])
		if cx >= 0 and cy >= 0 and cx <= width and cy <= height:
			next[cy * row + cx] = clampi(int(e[3]), 0, MAX_HEIGHT)
	corners = next
	ghost_ground_on = true


## The true ground back (ghost_ground).
func end_ghost_ground() -> void:
	if not ghost_ground_on:
		return
	corners = _true_corners
	_true_corners = PackedInt32Array()
	ghost_ground_on = false


## Puts every ghost field of one pure check back to off. Park.check and
## every tick call it first, so a check that stopped half way (a script
## error) never leaves the world looking through anything.
func clear_ghosts() -> void:
	ghost_on = false
	ghost_collect = false
	ghost_ride = 0
	if not ghost_clear.is_empty():
		ghost_clear = {}
	if not ghost_found.is_empty():
		ghost_found = PackedInt32Array()


## True when the scenery id is looked through in the check running now:
## in ghost_clear, or a map tree or plant while ghost_collect is on (then it
## goes on ghost_found once). Only element_blocker() and LandArea call it,
## and only while ghost_on.
func ghost_skip(id: int) -> bool:
	if ghost_clear.has(id):
		return true
	if not ghost_collect:
		return false
	var item: Dictionary = scenery.get(id, {})
	if item.is_empty() or not bool(item.get("scen", false)) or not ghost_defs.has(str(item.get("def", ""))):
		return false
	if not ghost_found.has(id):
		ghost_found.append(id)
	return true


## Adds or removes every element with this kind and id.
func add_element(tile: Vector2i, kind: int, id: int, from_height: int, to_height: int) -> void:
	if not in_map(tile):
		return
	var index: int = tile.y * width + tile.x
	var list: PackedInt32Array = _els[index]
	var at: int = 0
	while at < list.size():
		var a: int = list[at + 2]
		if a > from_height or (a == from_height and (list[at] > kind or (list[at] == kind and list[at + 1] > id))):
			break
		at += 4
	list.insert(at, to_height)
	list.insert(at, from_height)
	list.insert(at, id)
	list.insert(at, kind)
	_els[index] = list
	shape_version += 1
	var key: int = id * 8 + kind
	var tiles: PackedInt32Array = _el_tiles.get(key, PackedInt32Array())
	tiles.append(index)
	_el_tiles[key] = tiles


func remove_elements(kind: int, id: int) -> void:
	var key: int = id * 8 + kind
	if not _el_tiles.has(key):
		return
	var tiles: PackedInt32Array = _el_tiles[key]
	_el_tiles.erase(key)
	shape_version += 1
	for index: int in tiles:
		var list: PackedInt32Array = _els[index]
		var i: int = 0
		while i < list.size():
			if list[i] == kind and list[i + 1] == id:
				for k: int in 4:
					list.remove_at(i)
			else:
				i += 4
		_els[index] = list


## Every box of one element kind and id, as tile index, from, to, repeated,
## tiles in the order they were added. For putting a demolished object back
## exactly as it was (DESIGN 21.2). Pure.
func element_boxes(kind: int, id: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var tiles: PackedInt32Array = _el_tiles.get(id * 8 + kind, PackedInt32Array())
	var seen: Dictionary[int, bool] = {}
	for index: int in tiles:
		if seen.has(index):
			continue
		seen[index] = true
		var list: PackedInt32Array = _els[index]
		var i: int = 0
		while i < list.size():
			if list[i] == kind and list[i + 1] == id:
				out.append(index)
				out.append(list[i + 2])
				out.append(list[i + 3])
			i += 4
	return out


## The ground under a list of boxes (element_boxes()): tile index, lowest
## and highest corner, water level and owned, for each tile once. A change
## in it means the land changed since. Pure.
func ground_of(boxes: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var seen: Dictionary[int, bool] = {}
	for i: int in range(0, boxes.size(), 3):
		var index: int = boxes[i]
		if seen.has(index):
			continue
		seen[index] = true
		var t: Vector2i = Vector2i(index % width, index / width)
		out.append_array(PackedInt32Array([index, tile_low(t), tile_top(t), water_level(t), owned[index]]))
	return out


## Elements on a tile: dictionaries shaped like a blocker, lowest first.
func elements_at(tile: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not in_map(tile):
		return out
	var list: PackedInt32Array = _els[tile.y * width + tile.x]
	var i: int = 0
	while i < list.size():
		out.append({"kind": list[i], "id": list[i + 1], "from": list[i + 2], "to": list[i + 3]})
		i += 4
	return out


## Grass that may grow on row y (DESIGN 12.2): 1 for an owned tile with
## grass paint, no water and nothing on it. Fills out (width bytes). Pure.
func grass_row(y: int, out: PackedByteArray) -> void:
	out.resize(width)
	var row: int = y * width
	for x: int in width:
		var i: int = row + x
		var ok: bool = owned[i] == 1 and paint[i] == 0 and _els[i].is_empty()
		if ok and water[i] > 0:
			ok = not is_water(Vector2i(x, y))
		out[x] = 1 if ok else 0


## Scenery on a tile as [id, from height, ...], without building
## dictionaries. Pure.
func scenery_boxes_at(tile: Vector2i) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if not in_map(tile):
		return out
	var list: PackedInt32Array = _els[tile.y * width + tile.x]
	var i: int = 0
	while i < list.size():
		if list[i] == EL_SCENERY:
			out.append(list[i + 1])
			out.append(list[i + 2])
		i += 4
	return out


## True when anything at all stands on the tile.
func has_elements(tile: Vector2i) -> bool:
	return in_map(tile) and not _els[tile.y * width + tile.x].is_empty()


# Paths --------------------------------------------------------------------


## Makes a path piece with its element and links. No checks: commands check
## first. Scenario setup uses it for the road and the starting paths.
func add_path(tile: Vector2i, z: int, slope: int, kind: int, style: String, id: int = 0) -> PathNode:
	var n: PathNode = paths.add(tile, z, slope, kind, style, id)
	add_element(tile, EL_PATH, n.id, n.z, n.box_to())
	mark_dirty(LAYER_PATHS, tile)
	if kind != PathNode.KIND_ROAD:
		_path_reach(tile, 1)
		path_pieces += 1
	return n


## Links pieces just made, in stroke order (PathGraph.link_new).
func link_paths(order: PackedInt32Array, doors: PackedInt32Array = PackedInt32Array()) -> void:
	paths.link_new(order, doors)
	for id: int in order:
		var n: PathNode = paths.node(id)
		if n != null:
			mark_dirty(LAYER_PATHS, n.tile)
			for dir: int in 4:
				if n.links[dir] != 0:
					mark_dirty(LAYER_PATHS, n.tile + DIRS[dir])


## Puts back one link between two path pieces that touch (PathGraph.relink).
func relink_path(a_id: int, dir: int, b_id: int) -> void:
	if paths.relink(a_id, dir, b_id):
		var n: PathNode = paths.node(a_id)
		mark_dirty(LAYER_PATHS, n.tile)
		mark_dirty(LAYER_PATHS, n.tile + DIRS[dir])


## Removes a path piece, its items, its litter and its element.
func remove_path(id: int) -> void:
	var n: PathNode = paths.node(id)
	if n == null:
		return
	for edge: int in 4:
		if n.items[edge] != "":
			clear_item(id, edge)
	_change_dirt(n, -n.litter, -n.vomit)
	paths.remove(id)
	remove_elements(EL_PATH, id)
	if n.kind != PathNode.KIND_ROAD:
		_path_reach(n.tile, -1)
		path_pieces -= 1
	mark_dirty(LAYER_PATHS, n.tile)
	for dir: int in 4:
		mark_dirty(LAYER_PATHS, n.tile + DIRS[dir])


## Puts a path item on an edge. is_bin adds it to the bins nearby lists
## while it works. value is its scenery value (ROSTER 9), counted on the tile
## while it works (DESIGN 18.1, 18.4). broken puts it back broken (undo).
func set_item(node_id: int, edge: int, def_id: String, is_bin: bool, paid_cents: int, day: int, value: int = 0, broken: bool = false) -> void:
	var n: PathNode = paths.node(node_id)
	if n == null or edge < 0 or edge > 3:
		return
	if n.items[edge] != "":
		clear_item(node_id, edge)
	n.items[edge] = def_id
	n.item_paid[edge] = paid_cents
	n.item_day[edge] = day
	n.item_fill[edge] = 0
	n.item_value[edge] = clampi(value, 0, MAX_TILE_VALUE)
	n.item_broken[edge] = 0
	items_version += 1
	if is_bin:
		_bin_window(n, edge, true)
	_change_scenery_value(n.tile, n.item_value[edge])
	if broken:
		break_item(node_id, edge)
	mark_dirty(LAYER_PATHS, n.tile)


func clear_item(node_id: int, edge: int) -> void:
	var n: PathNode = paths.node(node_id)
	if n == null or edge < 0 or edge > 3 or n.items[edge] == "":
		return
	if n.item_broken[edge] != 0:
		_set_broken(n, edge, false)
	else:
		_change_scenery_value(n.tile, -n.item_value[edge])
	_bin_window(n, edge, false)
	n.items[edge] = ""
	n.item_paid[edge] = 0
	n.item_day[edge] = 0
	n.item_fill[edge] = 0
	n.item_value[edge] = 0
	items_version += 1
	mark_dirty(LAYER_PATHS, n.tile)


## Breaks a working item (DESIGN 7.16). It stops working: a bin leaves the
## bins nearby lists, its scenery value stops counting, and the tiles within
## 2 tiles count one more broken item. False when there was nothing to break.
func break_item(node_id: int, edge: int) -> bool:
	var n: PathNode = paths.node(node_id)
	if n == null or edge < 0 or edge > 3 or n.items[edge] == "" or n.item_broken[edge] != 0:
		return false
	_bin_window(n, edge, false)
	_change_scenery_value(n.tile, -n.item_value[edge])
	_set_broken(n, edge, true)
	mark_dirty(LAYER_PATHS, n.tile)
	return true


## Puts a broken item back to work. is_bin returns it to the bins nearby
## lists. False when it was not broken.
func repair_item(node_id: int, edge: int, is_bin: bool) -> bool:
	var n: PathNode = paths.node(node_id)
	if n == null or edge < 0 or edge > 3 or n.items[edge] == "" or n.item_broken[edge] == 0:
		return false
	_set_broken(n, edge, false)
	_change_scenery_value(n.tile, n.item_value[edge])
	if is_bin:
		_bin_window(n, edge, true)
	mark_dirty(LAYER_PATHS, n.tile)
	return true


## True when an item stands on the edge and works. Pure.
func item_works(node_id: int, edge: int) -> bool:
	var n: PathNode = paths.node(node_id)
	return n != null and edge >= 0 and edge <= 3 and n.items[edge] != "" and n.item_broken[edge] == 0


## True when an item stands on the edge and is broken. Pure.
func item_broken(node_id: int, edge: int) -> bool:
	var n: PathNode = paths.node(node_id)
	return n != null and edge >= 0 and edge <= 3 and n.items[edge] != "" and n.item_broken[edge] != 0


## Every broken item as node id * 4 + edge, ascending. A copy. Pure.
func broken_items() -> PackedInt32Array:
	return _broken_keys.duplicate()


func broken_count() -> int:
	return _broken_keys.size()


## Broken items within 2 tiles of a node (DESIGN 7.6, 7.22). Pure.
func broken_near(node_id: int) -> int:
	if _broken_keys.is_empty():
		return 0
	var n: PathNode = paths.node(node_id)
	if n == null:
		return 0
	return _broken_win[n.tile.y * width + n.tile.x]


## The lowest broken item within 2 tiles of a node, as node id * 4 + edge, or
## -1. Walks the list of broken items, never the tiles. Pure.
func first_broken_near(node_id: int) -> int:
	var here: PathNode = paths.node(node_id)
	if here == null:
		return -1
	for key: int in _broken_keys:
		var n: PathNode = paths.node(key / 4)
		if n != null and absi(n.tile.x - here.tile.x) <= BROKEN_RADIUS and absi(n.tile.y - here.tile.y) <= BROKEN_RADIUS:
			return key
	return -1


func _set_broken(n: PathNode, edge: int, broken: bool) -> void:
	n.item_broken[edge] = 1 if broken else 0
	items_version += 1
	var key: int = n.id * 4 + edge
	var at: int = _broken_keys.bsearch(key)
	var present: bool = at < _broken_keys.size() and _broken_keys[at] == key
	if broken and not present:
		_broken_keys.insert(at, key)
	elif not broken and present:
		_broken_keys.remove_at(at)
	else:
		return
	var delta: int = 1 if broken else -1
	for y: int in range(maxi(0, n.tile.y - BROKEN_RADIUS), mini(height, n.tile.y + BROKEN_RADIUS + 1)):
		for x: int in range(maxi(0, n.tile.x - BROKEN_RADIUS), mini(width, n.tile.x + BROKEN_RADIUS + 1)):
			_broken_win[y * width + x] += delta


func _bin_window(n: PathNode, edge: int, add: bool) -> void:
	var code: int = n.id * 4 + edge
	for y: int in range(maxi(0, n.tile.y - BIN_RADIUS), mini(height, n.tile.y + BIN_RADIUS + 1)):
		for x: int in range(maxi(0, n.tile.x - BIN_RADIUS), mini(width, n.tile.x + BIN_RADIUS + 1)):
			var index: int = y * width + x
			var list: PackedInt32Array = _bins.get(index, PackedInt32Array())
			var at: int = list.bsearch(code)
			var present: bool = at < list.size() and list[at] == code
			if add and not present:
				list.insert(at, code)
			elif not add and present:
				list.remove_at(at)
			else:
				continue
			if list.is_empty():
				_bins.erase(index)
			else:
				_bins[index] = list


## Bins on path tiles within 3 tiles of a node, as node id * 4 + edge,
## ascending (DESIGN 7.13, 7.22). The guest decides if one is full.
func bins_near(node_id: int) -> PackedInt32Array:
	var n: PathNode = paths.node(node_id)
	if n == null:
		return PackedInt32Array()
	return _bins.get(n.tile.y * width + n.tile.x, PackedInt32Array())


# Litter, vomit and scenery value ------------------------------------------


## Cheap surroundings lookups kept by counters (DESIGN 7.22).
## Litter on path pieces within 2 tiles of the node's tile.
func litter_near(node_id: int) -> int:
	var n: PathNode = paths.node(node_id)
	if n == null:
		return 0
	return _litter_win[n.tile.y * width + n.tile.x]


func vomit_near(node_id: int) -> int:
	var n: PathNode = paths.node(node_id)
	if n == null:
		return 0
	return _vomit_win[n.tile.y * width + n.tile.x]


## Scenery value within 2 tiles of a tile (DESIGN 18.4): the sum of s over
## the 5 by 5 window, with wilted beds at 25% and long grass taken off.
func scenery_near(tile: Vector2i) -> int:
	if not in_map(tile):
		return 0
	return _scenery_win[tile.y * width + tile.x]


## Drops litter (amount > 0) or sweeps it (amount < 0). A piece holds at most
## 10; the rest goes to the nearest piece with room (DESIGN 7.13).
func add_litter(node_id: int, amount: int) -> void:
	var n: PathNode = paths.node(node_id)
	if n == null or amount == 0:
		return
	if amount < 0:
		_change_dirt(n, maxi(amount, -n.litter), 0)
		return
	var put: int = mini(amount, PathNode.MAX_LITTER - n.litter)
	_change_dirt(n, put, 0)
	var rest: int = amount - put
	while rest > 0:
		var m: PathNode = _nearest_with_room(n)
		if m == null:
			return
		put = mini(rest, PathNode.MAX_LITTER - m.litter)
		_change_dirt(m, put, 0)
		rest -= put


func add_vomit(node_id: int, amount: int) -> void:
	var n: PathNode = paths.node(node_id)
	if n == null or amount == 0:
		return
	_change_dirt(n, 0, clampi(n.vomit + amount, 0, PathNode.MAX_VOMIT) - n.vomit)


## Nearest other piece with room for litter: the smallest square ring around
## the tile that has one, then lower y, then lower x, then the lowest deck.
func _nearest_with_room(n: PathNode) -> PathNode:
	var c: Vector2i = n.tile
	for r: int in range(1, LITTER_SEARCH + 1):
		for y: int in range(c.y - r, c.y + r + 1):
			if y < 0 or y >= height:
				continue
			var edge_row: bool = y == c.y - r or y == c.y + r
			var x: int = c.x - r
			while x <= c.x + r:
				if x >= 0 and x < width:
					for id: int in paths.ids_at(Vector2i(x, y)):
						var m: PathNode = paths.node(id)
						if m.litter < PathNode.MAX_LITTER:
							return m
				x += 1 if edge_row else 2 * r
	return null


## The path chunk is not marked: the view reads litter on its own once a
## second (PathView.update_litter), and a rebuilt chunk costs a frame.
func _change_dirt(n: PathNode, litter_delta: int, vomit_delta: int) -> void:
	if litter_delta == 0 and vomit_delta == 0:
		return
	n.litter += litter_delta
	n.vomit += vomit_delta
	if n.kind != PathNode.KIND_ROAD:
		path_dirt += litter_delta + 3 * vomit_delta
	_dirt_window(n.tile, litter_delta, vomit_delta)


func _dirt_window(tile: Vector2i, litter_delta: int, vomit_delta: int) -> void:
	for y: int in range(maxi(0, tile.y - DIRT_RADIUS), mini(height, tile.y + DIRT_RADIUS + 1)):
		for x: int in range(maxi(0, tile.x - DIRT_RADIUS), mini(width, tile.x + DIRT_RADIUS + 1)):
			var index: int = y * width + x
			_litter_win[index] += litter_delta
			_vomit_win[index] += vomit_delta


## The sum of the tile scenery values s over the whole map, each tile capped
## at 12 (DESIGN 18.4), for the Picture Postcard award (17.3). Pure. Walks
## every tile, so it is for once a year, not per tick.
func scenery_total() -> int:
	var total: int = 0
	for index: int in _scenery_sum.size():
		total += _tile_s(index)
	return total


## A tile's s (18.4): the capped sum, less one for each long grass neighbor,
## floored at 0.
func _tile_s(index: int) -> int:
	return maxi(0, mini(MAX_TILE_VALUE, _scenery_sum[index]) - _long_near[index])


func _change_scenery_value(tile: Vector2i, delta: int) -> void:
	var index: int = tile.y * width + tile.x
	var old_s: int = _tile_s(index)
	_scenery_sum[index] += delta
	_spread_s(tile, _tile_s(index) - old_s)


## Turns long grass on a tile on or off: each of its 8 neighbors loses or gets
## back one point of s (12.2, 18.4). Grounds keeps the record.
func set_long_grass(tile: Vector2i, on: bool) -> void:
	if not in_map(tile):
		return
	var index: int = tile.y * width + tile.x
	if (_long[index] != 0) == on:
		return
	_long[index] = 1 if on else 0
	if _path_near[index] > 0:
		_apply_long(tile, on)


## True when the tile's grass is long and costs its neighbors value: a
## handyman could reach it (DESIGN 12.2, 18.4). Pure.
func long_grass_counts(tile: Vector2i) -> bool:
	if not in_map(tile):
		return false
	var index: int = tile.y * width + tile.x
	return _long[index] != 0 and _path_near[index] > 0


## A path piece came (delta 1) or went (-1): the 3 by 3 square around it
## gains or loses a handyman's reach, and long grass there starts or stops
## costing value.
func _path_reach(tile: Vector2i, delta: int) -> void:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var t: Vector2i = tile + Vector2i(dx, dy)
			if not in_map(t):
				continue
			var index: int = t.y * width + t.x
			var before: bool = _path_near[index] > 0
			_path_near[index] = maxi(0, _path_near[index] + delta)
			var after: bool = _path_near[index] > 0
			if before != after and _long[index] != 0:
				_apply_long(t, after)


## Long grass on the tile starts (on) or stops costing each of its 8
## neighbors one point.
func _apply_long(tile: Vector2i, on: bool) -> void:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var t: Vector2i = tile + Vector2i(dx, dy)
			if (dx == 0 and dy == 0) or not in_map(t):
				continue
			var index: int = t.y * width + t.x
			var old_s: int = _tile_s(index)
			_long_near[index] = clampi(_long_near[index] + (1 if on else -1), 0, 8)
			_spread_s(t, _tile_s(index) - old_s)


## A wilted garden bed counts at 25% of its scenery value (11.8). No change
## when it already is as asked. Grounds decides; the flag is saved with the
## item (saves before it have none, and Grounds puts it back on load).
func set_wilted(id: int, on: bool) -> void:
	if not scenery.has(id) or bool(scenery[id].get("wilt", false)) == on:
		return
	var item: Dictionary = scenery[id]
	var value: int = int(item["value"])
	var delta: int = value / 4 - value
	item["wilt"] = on
	for t: Vector2i in footprint_tiles(item["tile"], int(item["size"])):
		_change_scenery_value(t, delta if on else -delta)
		mark_dirty(LAYER_SCENERY, t)


## True when the scenery item is a wilted garden bed. For the view. Pure.
func is_wilted(id: int) -> bool:
	return scenery.has(id) and bool(scenery[id].get("wilt", false))


## The scenery value an item counts for now: a quarter while wilted.
func _counted_value(item: Dictionary) -> int:
	var value: int = int(item["value"])
	return value / 4 if bool(item.get("wilt", false)) else value


func _spread_s(tile: Vector2i, change: int) -> void:
	if change == 0:
		return
	for y: int in range(maxi(0, tile.y - SCENERY_RADIUS), mini(height, tile.y + SCENERY_RADIUS + 1)):
		for x: int in range(maxi(0, tile.x - SCENERY_RADIUS), mini(width, tile.x + SCENERY_RADIUS + 1)):
			_scenery_win[y * width + x] += change


# Scenery ------------------------------------------------------------------


## Adds a scenery item with its elements and counters. No checks: commands
## check first. id 0 takes the next id. size is 1 or 2 tiles square.
func add_scenery(def_id: String, tile: Vector2i, size: int, rot: int, from_height: int, to_height: int, value: int, paid_cents: int, day: int, by_scenario: bool, id: int = 0) -> int:
	if id <= 0 or scenery.has(id):
		id = next_scenery_id
	next_scenery_id = maxi(next_scenery_id, id + 1)
	scenery[id] = {
		"id": id, "def": def_id, "tile": tile, "size": size, "rot": rot,
		"z": from_height, "to": to_height, "value": value, "paid": paid_cents,
		"day": day, "scen": by_scenario,
	}
	scenery_ids.insert(scenery_ids.bsearch(id), id)
	for t: Vector2i in footprint_tiles(tile, size):
		add_element(t, EL_SCENERY, id, from_height, to_height)
		_change_scenery_value(t, value)
		mark_dirty(LAYER_SCENERY, t)
	var chunk: Vector2i = Vector2i(tile.x / CHUNK, tile.y / CHUNK)
	var list: PackedInt32Array = _scenery_by_chunk.get(chunk, PackedInt32Array())
	list.insert(list.bsearch(id), id)
	_scenery_by_chunk[chunk] = list
	return id


## Adds an edge piece (DESIGN 18.1) on a side of its tile at a level, with
## its counters. No checks: commands check first. Its scenery value counts
## for its own tile, the inside one. Its box, from and to, is edge_band(); it
## faces into its tile (rot from edge_rot()). id 0 takes the next id. mark
## false leaves the dirty marks to the caller (a load marks everything).
func add_edge_scenery(def_id: String, tile: Vector2i, side: int, level: int, value: int, paid_cents: int, day: int, by_scenario: bool, id: int = 0, mark: bool = true) -> int:
	var band: Vector2i = edge_band(tile, side, level)
	if id <= 0 or scenery.has(id):
		id = next_scenery_id
	next_scenery_id = maxi(next_scenery_id, id + 1)
	scenery[id] = {
		"id": id, "def": def_id, "tile": tile, "size": 1, "rot": edge_rot(side),
		"z": band.x, "to": band.y, "value": value, "paid": paid_cents,
		"day": day, "scen": by_scenario, "edge": side, "level": level,
	}
	scenery_ids.insert(scenery_ids.bsearch(id), id)
	_edge_slots[edge_key(tile, side) * EDGE_LEVELS + level] = id
	if value != 0:
		_change_scenery_value(tile, value)
	# Only its own tile's chunk: the view draws it there (scenery_in_chunk).
	if mark:
		mark_dirty(LAYER_SCENERY, tile)
	var chunk: Vector2i = Vector2i(tile.x / CHUNK, tile.y / CHUNK)
	var list: PackedInt32Array = _scenery_by_chunk.get(chunk, PackedInt32Array())
	list.insert(list.bsearch(id), id)
	_scenery_by_chunk[chunk] = list
	return id


## Adds a face piece (FEATURES F26) on the wall at this tile, side and level,
## facing its own tile (face 0) or the tile across the edge (face 1), with
## its counters. No checks: commands check first, the wall among them. Its
## scenery value counts for its own tile, the wall's inside one. It takes no
## element. id 0 takes the next id.
func add_face_scenery(def_id: String, tile: Vector2i, side: int, level: int, face: int, value: int, paid_cents: int, day: int, by_scenario: bool, id: int = 0, mark: bool = true) -> int:
	var band: Vector2i = edge_band(tile, side, level)
	if id <= 0 or scenery.has(id):
		id = next_scenery_id
	next_scenery_id = maxi(next_scenery_id, id + 1)
	var f: int = clampi(face, 0, 1)
	scenery[id] = {
		"id": id, "def": def_id, "tile": tile, "size": 1, "rot": edge_rot(side if f == 0 else side + 2),
		"z": band.x, "to": band.y, "value": value, "paid": paid_cents,
		"day": day, "scen": by_scenario, "edge": side, "level": level, "face": f,
	}
	scenery_ids.insert(scenery_ids.bsearch(id), id)
	_face_slots[face_slot(tile, side, level, f)] = id
	_face_ids.insert(_face_ids.bsearch(id), id)
	face_version += 1
	if value != 0:
		_change_scenery_value(tile, value)
	if mark:
		mark_dirty(LAYER_SCENERY, tile)
	var chunk: Vector2i = Vector2i(tile.x / CHUNK, tile.y / CHUNK)
	var list: PackedInt32Array = _scenery_by_chunk.get(chunk, PackedInt32Array())
	list.insert(list.bsearch(id), id)
	_scenery_by_chunk[chunk] = list
	return id


## The slot of a face piece: the wall's slot times 2, plus 1 when it faces
## the tile that does not own the edge key (edge_key() belongs to the tile of
## a north or west edge). Either tile of the edge gives the same slot. Pure.
func face_slot(tile: Vector2i, side: int, level: int, face: int) -> int:
	var s: int = posmod(side, 4)
	var toward_owner: bool = (s == 0 or s == 3) == (face == 0)
	return (edge_key(tile, side) * EDGE_LEVELS + level) * 2 + (0 if toward_owner else 1)


## The face piece on a face of the wall at this tile, side and level, or 0.
## Pure.
func face_piece(tile: Vector2i, side: int, level: int, face: int) -> int:
	if _face_slots.is_empty() or level < 0 or level >= EDGE_LEVELS:
		return 0
	return _face_slots.get(face_slot(tile, side, level, face), 0)


## The face pieces on either face of the wall at this tile, side and level,
## ascending. Pure.
func faces_on(tile: Vector2i, side: int, level: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for face: int in 2:
		var id: int = face_piece(tile, side, level, face)
		if id != 0:
			out.append(id)
	out.sort()
	return out


## Every face piece id, ascending. A copy. Pure.
func face_ids() -> PackedInt32Array:
	return _face_ids.duplicate()


## The tile a face piece faces: its own for face 0, the one across the edge
## for face 1. (-1, -1) for anything else. Pure.
func faced_tile(id: int) -> Vector2i:
	var item: Dictionary = scenery.get(id, {})
	if not item.has("face"):
		return Vector2i(-1, -1)
	var tile: Vector2i = item["tile"]
	return tile if int(item["face"]) == 0 else tile + DIRS[posmod(int(item["edge"]), 4)]


## True when any edge piece stands in the park. Pure.
func has_edge_pieces() -> bool:
	return not _edge_slots.is_empty()


## The edge pieces on the four edges that meet at a corner (cx, cy), any
## level, ascending. Land under them may not move (DESIGN 18.1). Pure.
func edge_pieces_at_corner(cx: int, cy: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if _edge_slots.is_empty():
		return out
	# The north edges of the tiles left and right of the corner, the west
	# edges of the tiles above and below it.
	for k: int in [edge_key(Vector2i(cx - 1, cy), 0), edge_key(Vector2i(cx, cy), 0), edge_key(Vector2i(cx, cy - 1), 3), edge_key(Vector2i(cx, cy), 3)]:
		for level: int in EDGE_LEVELS:
			var id: int = _edge_slots.get(k * EDGE_LEVELS + level, 0)
			if id != 0:
				out.append(id)
	out.sort()
	return out


## True for an edge piece (add_edge_scenery). Old whole tile wall and fence
## items from saves made before edges are not. Pure.
## Marks a roof as standing on walls (DESIGN 18.1b): level is how many wall
## levels it stands on, 1 to 4. 0 puts it back on posts. Its box stays as
## placed; commands work it out first.
func set_roof_walls(id: int, level: int) -> void:
	if not scenery.has(id):
		return
	var item: Dictionary = scenery[id]
	if level >= 1:
		item["roof"] = level
	else:
		item.erase("roof")
	edge_version += 1
	mark_dirty(LAYER_SCENERY, item["tile"])


## Puts another def on a standing edge piece, keeping its id, tile, edge,
## level, face and box (DESIGN 18.1a). Its scenery value and money record
## change; a wilted garden piece comes back fresh. No checks: commands check
## first.
func swap_edge_scenery(id: int, def_id: String, value: int, paid_cents: int, day: int, by_scenario: bool) -> void:
	if not scenery.has(id) or not scenery[id].has("edge"):
		return
	set_wilted(id, false)
	var item: Dictionary = scenery[id]
	var tile: Vector2i = item["tile"]
	_change_scenery_value(tile, value - int(item["value"]))
	item["def"] = def_id
	item["value"] = value
	item["paid"] = paid_cents
	item["day"] = day
	item["scen"] = by_scenario
	item.erase("wilt")
	edge_version += 1
	mark_dirty(LAYER_SCENERY, tile)


## The wall levels a roof stands on, 0 for a roof on posts or anything
## else. Pure.
func roof_level(id: int) -> int:
	return int(scenery[id].get("roof", 0)) if scenery.has(id) else 0


func is_edge_item(id: int) -> bool:
	return scenery.has(id) and scenery[id].has("edge")


## One number for a tile edge, the same from both tiles that share it: the
## north (0) or west (3) edge of the tile it belongs to, on a grid one wider
## and one taller than the map. tile may be one step off the map. Pure.
func edge_key(tile: Vector2i, side: int) -> int:
	var t: Vector2i = tile
	var west: int = 0
	match posmod(side, 4):
		1:
			t = tile + Vector2i(1, 0)
			west = 1
		2:
			t = tile + Vector2i(0, 1)
		3:
			west = 1
	return ((t.y + 1) * (width + 2) + t.x + 1) * 2 + west


## The two corner heights at the ends of a tile edge, as (low, high). Pure.
func edge_ground(tile: Vector2i, side: int) -> Vector2i:
	var a: Vector2i
	var b: Vector2i
	match posmod(side, 4):
		0:
			a = tile
			b = tile + Vector2i(1, 0)
		1:
			a = tile + Vector2i(1, 0)
			b = tile + Vector2i(1, 1)
		2:
			a = tile + Vector2i(0, 1)
			b = tile + Vector2i(1, 1)
		_:
			a = tile
			b = tile + Vector2i(0, 1)
	var ha: int = corner(clampi(a.x, 0, width), clampi(a.y, 0, height))
	var hb: int = corner(clampi(b.x, 0, width), clampi(b.y, 0, height))
	return Vector2i(mini(ha, hb), maxi(ha, hb))


## The box an edge piece at a level takes, as (from, to) in meters: 3 m a
## level over the edge's low corner, up to 3 m over its high corner. Pure.
func edge_band(tile: Vector2i, side: int, level: int) -> Vector2i:
	var g: Vector2i = edge_ground(tile, side)
	return Vector2i(g.x + EDGE_LEVEL_M * level, g.y + EDGE_LEVEL_M * (level + 1))


## The rot that turns an edge model (long side along X, front toward +Z) to
## stand on this side of its tile, facing in. Pure.
static func edge_rot(side: int) -> int:
	return posmod(4 - side, 4)


## The edge piece on a side of a tile at a level, or 0. Pure.
func edge_piece(tile: Vector2i, side: int, level: int) -> int:
	if level < 0 or level >= EDGE_LEVELS:
		return 0
	return _edge_slots.get(edge_key(tile, side) * EDGE_LEVELS + level, 0)


## The edge pieces on a side of a tile, one per level from the ground up, 0
## where a level is free. Either tile that shares the edge gives the same.
## Pure.
func edge_pieces(tile: Vector2i, side: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var key: int = edge_key(tile, side) * EDGE_LEVELS
	for level: int in EDGE_LEVELS:
		out.append(_edge_slots.get(key + level, 0))
	return out


## The level a new piece on this edge would take: the lowest free one, each
## standing on the one under it. -1 when all 4 are taken. Pure.
func next_edge_level(tile: Vector2i, side: int) -> int:
	var key: int = edge_key(tile, side) * EDGE_LEVELS
	for level: int in EDGE_LEVELS:
		if not _edge_slots.has(key + level):
			return level
	return -1


## Where an edge piece's model stands: the middle of the edge, on the ground
## there, lifted 3 m a level. Pure.
func edge_pos(tile: Vector2i, side: int, level: int) -> Vector3:
	var d: Vector2i = DIRS[posmod(side, 4)]
	var cx: float = tile.x * TILE + TILE * 0.5 + d.x * TILE * 0.5
	var cz: float = tile.y * TILE + TILE * 0.5 + d.y * TILE * 0.5
	var g: Vector2i = edge_ground(tile, side)
	return Vector3(cx, (g.x + g.y) * 0.5 + EDGE_LEVEL_M * level, cz)


func remove_scenery(id: int) -> void:
	if not scenery.has(id):
		return
	var item: Dictionary = scenery[id]
	var tile: Vector2i = item["tile"]
	if item.has("face"):
		var face_at: int = face_slot(tile, int(item["edge"]), int(item["level"]), int(item["face"]))
		if _face_slots.get(face_at, 0) == id:
			_face_slots.erase(face_at)
		var at_id: int = _face_ids.bsearch(id)
		if at_id < _face_ids.size() and _face_ids[at_id] == id:
			_face_ids.remove_at(at_id)
		face_version += 1
	elif item.has("edge"):
		var side: int = int(item["edge"])
		var slot: int = edge_key(tile, side) * EDGE_LEVELS + int(item["level"])
		if _edge_slots.get(slot, 0) == id:
			_edge_slots.erase(slot)
			# Its face pieces go with it (commands take them off first).
			for face_id: int in faces_on(tile, side, int(item["level"])):
				remove_scenery(face_id)
	for t: Vector2i in footprint_tiles(tile, int(item["size"])):
		_change_scenery_value(t, -_counted_value(item))
		mark_dirty(LAYER_SCENERY, t)
	remove_elements(EL_SCENERY, id)
	scenery.erase(id)
	scenery_ids.remove_at(scenery_ids.bsearch(id))
	var chunk: Vector2i = Vector2i(tile.x / CHUNK, tile.y / CHUNK)
	var list: PackedInt32Array = _scenery_by_chunk.get(chunk, PackedInt32Array())
	var at: int = list.find(id)
	if at >= 0:
		list.remove_at(at)
	if list.is_empty():
		_scenery_by_chunk.erase(chunk)
	else:
		_scenery_by_chunk[chunk] = list


func footprint_tiles(tile: Vector2i, size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy: int in size:
		for dx: int in size:
			out.append(tile + Vector2i(dx, dy))
	return out


## Scenery ids whose top left tile is in the chunk, ascending. Pure.
func scenery_ids_in_chunk(chunk: Vector2i) -> PackedInt32Array:
	return _scenery_by_chunk.get(chunk, PackedInt32Array())


## A loaded item's colors (PaintPalette.from_save): bad values fall back to
## the model's own color, and all -1 keeps no "paint" in the record.
func _load_paint(park: Park, id: int, d: Dictionary) -> void:
	if park == null or not d.has("paint") or not scenery.has(id):
		return
	var def: SceneryDef = park.defs.scenery_item(str(d["def"]))
	var paint: PackedInt32Array = PaintPalette.from_save(d["paint"], def.paint_slots.size() if def != null else 0)
	if not PaintPalette.is_default(paint):
		scenery[id]["paint"] = PaintPalette.to_save(paint)


## A loaded sign's words (FEATURES F12): cleaned again and cut, kept only on
## an item that shows words. Saves without "text" load as before.
func _load_text(park: Park, id: int, d: Dictionary) -> void:
	if park == null or not (d.get("text") is String) or not scenery.has(id):
		return
	if not WorldArea.shows_text(park.defs.scenery_item(str(d["def"]))):
		return
	var text: String = CommandInput.clean_text(str(d["text"]), WorldArea.SIGN_TEXT_MAX)
	if text != "":
		scenery[id]["text"] = text


## The stored record of one scenery item, or an empty dictionary.
func scenery_item(id: int) -> Dictionary:
	return scenery.get(id, {})


## Placed scenery: {"id", "def", "pos": Vector3, "rot": int (0 to 3), "tile"}.
## pos is the center of the item's footprint on the ground. A chunk holds the
## items whose top left tile is in it.
func scenery_in_chunk(chunk: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in _scenery_by_chunk.get(chunk, PackedInt32Array()):
		var item: Dictionary = scenery[id]
		var tile: Vector2i = item["tile"]
		if item.has("edge"):
			# An edge piece stands on the middle of its edge (DESIGN 18.1).
			var side: int = int(item["edge"])
			var level: int = int(item["level"])
			var entry: Dictionary = {"id": id, "def": item["def"], "pos": edge_pos(tile, side, level), "rot": item["rot"], "tile": tile,
				"edge": side, "level": level}
			# A face piece (F26) says which face of the wall it hangs on.
			if item.has("face"):
				entry["face"] = int(item["face"])
			out.append(_with_looks(entry, item))
			continue
		var half: float = TILE * int(item["size"]) * 0.5
		var cx: float = tile.x * TILE + half
		var cz: float = tile.y * TILE + half
		if item.has("roof"):
			# A roof on walls (DESIGN 18.1b): pos is lifted so a model drawn
			# 3 m above it sits on the box, at the top of the walls.
			out.append(_with_looks({"id": id, "def": item["def"], "pos": Vector3(cx, float(int(item["z"]) - PathNode.CLEARANCE), cz),
				"rot": item["rot"], "tile": tile, "roof": int(item["roof"]), "posts": false}, item))
			continue
		out.append(_with_looks({"id": id, "def": item["def"], "pos": Vector3(cx, ground_at(cx, cz), cz), "rot": item["rot"], "tile": tile, "posts": true}, item))
	return out


## Adds what only the view needs from an item's record, when it has it:
## "paint" (WorldArea.scenery_paint, four ints) and "text" (a sign's words).
static func _with_looks(entry: Dictionary, item: Dictionary) -> Dictionary:
	if item.has("paint"):
		entry["paint"] = item["paint"]
	if item.has("text"):
		entry["text"] = item["text"]
	return entry


# Dirty chunks for the view -------------------------------------------------


## bonus false: a change the ride bonuses never read (ground paint), so they
## are not worked out again.
func mark_dirty(layer: int, tile: Vector2i, bonus: bool = true) -> void:
	if layer < 0 or layer >= LAYER_COUNT or not in_map(tile):
		return
	_dirty[layer][Vector2i(tile.x / CHUNK, tile.y / CHUNK)] = true
	if layer != LAYER_PATHS and bonus:
		_bonus_chunks[Vector2i(tile.x / CHUNK, tile.y / CHUNK)] = true


## True when terrain, water or scenery changed in a chunk the rectangle
## touches since the last clear_bonus_changes() (RATINGS 9.7). Pure.
func bonus_changed(rect: Rect2i) -> bool:
	if _bonus_chunks.is_empty():
		return false
	for cy: int in range(maxi(0, rect.position.y) / CHUNK, maxi(0, rect.end.y - 1) / CHUNK + 1):
		for cx: int in range(maxi(0, rect.position.x) / CHUNK, maxi(0, rect.end.x - 1) / CHUNK + 1):
			if _bonus_chunks.has(Vector2i(cx, cy)):
				return true
	return false


func clear_bonus_changes() -> void:
	_bonus_chunks.clear()


func _mark_all(layer: int) -> void:
	for cy: int in range(0, (height + CHUNK - 1) / CHUNK):
		for cx: int in range(0, (width + CHUNK - 1) / CHUNK):
			_dirty[layer][Vector2i(cx, cy)] = true


## Chunks changed in a layer since the last call, sorted by y then x. For the
## view only, so it is not simulation state and not saved.
func take_dirty_chunks(layer: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if layer < 0 or layer >= LAYER_COUNT:
		return out
	for key: Variant in _dirty[layer].keys():
		out.append(key)
	_dirty[layer] = {}
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


# Saving -------------------------------------------------------------------


## The map as copies a save thread can read while the park goes on:
## dict_from_pack() turns them into what to_dict() writes. Every list in it
## is its own copy. Main thread.
func pack() -> Dictionary:
	end_ghost_ground()
	var els: PackedInt32Array = PackedInt32Array()
	for index: int in _els.size():
		var list: PackedInt32Array = _els[index]
		if list.is_empty():
			continue
		var i: int = 0
		while i < list.size():
			# Path and scenery elements are rebuilt from their own records.
			if list[i] != EL_PATH and list[i] != EL_SCENERY:
				els.append_array(PackedInt32Array([index % width, index / width, list[i], list[i + 1], list[i + 2], list[i + 3]]))
			i += 4
	var records: Array = []
	for id: int in scenery_ids:
		records.append(scenery[id].duplicate(true))
	return {
		"w": width, "h": height,
		"corners": corners.duplicate(), "paint": paint.duplicate(),
		"water": water.duplicate(), "owned": owned.duplicate(), "sale": sale.duplicate(),
		"gate": PackedInt32Array([gate_tile.x, gate_tile.y, gate_dir]), "gate_node": gate_node,
		"arrival_node": arrival_node, "elements": els, "ids": scenery_ids.duplicate(),
		"records": records, "next_scenery_id": next_scenery_id, "paths": paths.pack(),
	}


## What to_dict() writes, made from pack(). It reads nothing else, so a save
## thread may call it.
static func dict_from_pack(p: Dictionary) -> Dictionary:
	var ids_in: PackedInt32Array = p["ids"]
	var records: Array = p["records"]
	var items: Array = []
	for k: int in ids_in.size():
		var s: Dictionary = records[k]
		var tile: Vector2i = s["tile"]
		var item: Dictionary = {
			"id": ids_in[k], "def": s["def"], "x": tile.x, "y": tile.y, "size": s["size"],
			"rot": s["rot"], "z": s["z"], "to": s["to"], "value": s["value"],
			"paid": s["paid"], "day": s["day"], "scen": s["scen"],
		}
		# Written only while on, so a park with no gardens saves as before.
		if bool(s.get("wilt", false)):
			item["wilt"] = true
		# Edge pieces only (DESIGN 18.1): saves before them load unchanged.
		if s.has("edge"):
			item["edge"] = s["edge"]
			item["level"] = s["level"]
		# Face pieces only (FEATURES F26), the same way.
		if s.has("face"):
			item["face"] = s["face"]
		# Roofs on walls only (DESIGN 18.1b), the same way.
		if s.has("roof"):
			item["roof"] = s["roof"]
		# Colors only when painted (WorldArea.scenery_paint), the same way.
		if s.has("paint"):
			item["paint"] = s["paint"]
		# A sign's words only when it has some (FEATURES F12).
		if s.has("text"):
			item["text"] = s["text"]
		items.append(item)
	var gate: PackedInt32Array = p["gate"]
	var els: PackedInt32Array = p["elements"]
	var out: Dictionary = {
		"w": p["w"], "h": p["h"],
		"corners": SaveCodec.rle(p["corners"]), "paint": SaveCodec.rle(p["paint"]),
		"water": SaveCodec.rle(p["water"]), "owned": SaveCodec.rle(p["owned"]),
		"gate": [gate[0], gate[1], gate[2]], "gate_node": p["gate_node"],
		"arrival_node": p["arrival_node"], "elements": Array(els),
		"scenery": items, "next_scenery_id": p["next_scenery_id"],
		"paths": PathGraph.dict_from_pack(p["paths"]),
	}
	# Land prices only where a scenario put land up for sale, so a park with
	# none saves (and hashes) as it always did.
	var sale_in: PackedInt32Array = p["sale"]
	for price: int in sale_in:
		if price != 0:
			out["sale"] = SaveCodec.rle(sale_in)
			break
	return out


func to_dict() -> Dictionary:
	return dict_from_pack(pack())


## Reads what to_dict() wrote. False when the map itself cannot be read; a
## bad single piece is dropped. park gives the definitions, for bins.
func from_dict(park: Park, data: Dictionary) -> bool:
	if not (CommandInput.has_int(data, "w", MIN_SIZE, MAX_SIZE) and CommandInput.has_int(data, "h", MIN_SIZE, MAX_SIZE)):
		return false
	var w: int = int(data["w"])
	var h: int = int(data["h"])
	var c: PackedInt32Array = SaveCodec.unrle_ints(data.get("corners"), (w + 1) * (h + 1), 0, MAX_HEIGHT)
	var p: PackedInt32Array = SaveCodec.unrle_ints(data.get("paint"), w * h, 0, 4)
	var wa: PackedInt32Array = SaveCodec.unrle_ints(data.get("water"), w * h, 0, MAX_HEIGHT)
	var o: PackedInt32Array = SaveCodec.unrle_ints(data.get("owned"), w * h, 0, 1)
	if c.is_empty() or p.is_empty() or wa.is_empty() or o.is_empty():
		return false
	setup(w, h, 0)
	corners = c
	water = wa
	for i: int in w * h:
		paint[i] = p[i]
		owned[i] = o[i]
	# Older saves have no land prices: nothing is for sale. A damaged list
	# falls back to the same.
	if data.has("sale"):
		var s: PackedInt32Array = SaveCodec.unrle_ints(data.get("sale"), w * h, 0, MAX_LAND_PRICE)
		if s.size() == w * h:
			sale = s
	var gate: Array = CommandInput.get_array(data, "gate", 3)
	if gate.size() == 3 and CommandInput.is_int(gate[0], 0, w - 1) and CommandInput.is_int(gate[1], 0, h - 1) and CommandInput.is_int(gate[2], 0, 3):
		gate_tile = Vector2i(int(gate[0]), int(gate[1]))
		gate_dir = int(gate[2])
	var raw: Array = CommandInput.get_array(data, "elements", 6 * 4 * MAX_SIZE * MAX_SIZE * 8)
	var i: int = 0
	while i + 5 < raw.size():
		if CommandInput.is_int(raw[i], 0, w - 1) and CommandInput.is_int(raw[i + 1], 0, h - 1) \
				and CommandInput.is_int(raw[i + 2], 0, 63) and CommandInput.is_int(raw[i + 3], 0, 2147483647) \
				and CommandInput.is_int(raw[i + 4], -MAX_BOX, MAX_BOX) and CommandInput.is_int(raw[i + 5], -MAX_BOX, MAX_BOX):
			var kind: int = int(raw[i + 2])
			if kind != EL_PATH and kind != EL_SCENERY:
				add_element(Vector2i(int(raw[i]), int(raw[i + 1])), kind, int(raw[i + 3]), int(raw[i + 4]), int(raw[i + 5]))
		i += 6
	var path_data: Variant = data.get("paths")
	if path_data is Dictionary and not paths.from_dict(path_data, w, h):
		return false
	for id: int in paths.ids:
		var n: PathNode = paths.node(id)
		add_element(n.tile, EL_PATH, id, n.z, n.box_to())
		if n.kind != PathNode.KIND_ROAD:
			_path_reach(n.tile, 1)
			path_pieces += 1
			path_dirt += n.litter + 3 * n.vomit
		_dirt_window(n.tile, n.litter, n.vomit)
		for edge: int in 4:
			var def_id: String = n.items[edge]
			if def_id == "" or park == null:
				continue
			var def: SceneryDef = park.defs.scenery_item(def_id)
			if def == null or def.kind != "path_item":
				# The game no longer has this item: drop it and say so.
				n.items[edge] = ""
				n.item_paid[edge] = 0
				n.item_day[edge] = 0
				n.item_fill[edge] = 0
				n.item_broken[edge] = 0
				park.events.push("save.removed", {"kind": "path_item", "def": def_id})
			else:
				# Counters for the item, as set_item() and break_item() keep them.
				n.item_value[edge] = clampi(def.value, 0, MAX_TILE_VALUE)
				if n.item_broken[edge] != 0:
					n.item_broken[edge] = 0
					_set_broken(n, edge, true)
				else:
					_change_scenery_value(n.tile, n.item_value[edge])
					if def.role == "bin":
						_bin_window(n, edge, true)
	gate_node = CommandInput.get_int(data, "gate_node", 0, 2147483647)
	arrival_node = CommandInput.get_int(data, "arrival_node", 0, 2147483647)
	var faces: Array[Dictionary] = []
	for entry: Variant in CommandInput.get_array(data, "scenery", MAX_SIZE * MAX_SIZE * 16):
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		if not (CommandInput.has_int(d, "id", 1, 2147483647) and CommandInput.has_int(d, "x", 0, w - 1)
				and CommandInput.has_int(d, "y", 0, h - 1) and CommandInput.has_int(d, "size", 1, 2)
				and CommandInput.has_int(d, "z", -MAX_BOX, MAX_BOX) and CommandInput.has_int(d, "to", -MAX_BOX, MAX_BOX)
				and CommandInput.has_string(d, "def")):
			continue
		var tile: Vector2i = Vector2i(int(d["x"]), int(d["y"]))
		var size: int = int(d["size"])
		if not in_map(tile + Vector2i(size - 1, size - 1)) or scenery.has(int(d["id"])):
			continue
		if park != null and park.defs.scenery_item(str(d["def"])) == null:
			park.events.push("save.removed", {"kind": "scenery", "def": str(d["def"])})
			continue
		var face_def: bool = park != null and park.defs.scenery_item(str(d["def"])).face
		if d.has("face") or face_def:
			# A face piece (FEATURES F26) waits until every wall is in. One
			# whose def is not a face piece, or with a bad place, goes.
			if face_def and CommandInput.has_int(d, "edge", 0, 3) and CommandInput.has_int(d, "level", 0, EDGE_LEVELS - 1) and size == 1 \
					and (not d.has("face") or CommandInput.has_int(d, "face", 0, 1)):
				faces.append(d)
			elif park != null:
				park.events.push("save.removed", {"kind": "scenery", "def": str(d["def"])})
			continue
		if d.has("edge") or d.has("level"):
			# An edge piece: a bad side or level, or a slot already taken,
			# drops it.
			# Only an edge definition stands on an edge (face pieces are read
			# above).
			if not (CommandInput.has_int(d, "edge", 0, 3) and CommandInput.has_int(d, "level", 0, EDGE_LEVELS - 1)) or size != 1 \
					or edge_piece(tile, int(d["edge"]), int(d["level"])) != 0 \
					or (park != null and not WorldArea.is_edge_def(park.defs.scenery_item(str(d["def"])))):
				if park != null:
					park.events.push("save.removed", {"kind": "scenery", "def": str(d["def"])})
				continue
			add_edge_scenery(str(d["def"]), tile, int(d["edge"]), int(d["level"]), CommandInput.get_int(d, "value", 0, MAX_TILE_VALUE),
					CommandInput.get_int(d, "paid", 0, 1000000000), CommandInput.get_int(d, "day", -1000000, 100000000),
					CommandInput.get_bool(d, "scen"), int(d["id"]), false)
			_load_paint(park, int(d["id"]), d)
			_load_text(park, int(d["id"]), d)
			if CommandInput.get_bool(d, "wilt"):
				set_wilted(int(d["id"]), true)
			continue
		add_scenery(str(d["def"]), tile, size, CommandInput.get_int(d, "rot", 0, 3),
				int(d["z"]), int(d["to"]), CommandInput.get_int(d, "value", 0, MAX_TILE_VALUE),
				CommandInput.get_int(d, "paid", 0, 1000000000), CommandInput.get_int(d, "day", -1000000, 100000000),
				CommandInput.get_bool(d, "scen"), int(d["id"]))
		_load_paint(park, int(d["id"]), d)
		_load_text(park, int(d["id"]), d)
		if CommandInput.get_bool(d, "wilt"):
			set_wilted(int(d["id"]), true)
		if park != null and size == 1 and CommandInput.has_int(d, "roof", 1, EDGE_LEVELS) \
				and park.defs.scenery_item(str(d["def"])).over_path:
			scenery[int(d["id"])]["roof"] = int(d["roof"])
	# A face piece hangs on a wall that is there, one to each face of it.
	for d: Dictionary in faces:
		var at: Vector2i = Vector2i(int(d["x"]), int(d["y"]))
		var side: int = int(d["edge"])
		var level: int = int(d["level"])
		var face: int = CommandInput.get_int(d, "face", 0, 1, 0)
		if edge_piece(at, side, level) == 0 or face_piece(at, side, level, face) != 0 or scenery.has(int(d["id"])):
			park.events.push("save.removed", {"kind": "scenery", "def": str(d["def"])})
			continue
		add_face_scenery(str(d["def"]), at, side, level, face, CommandInput.get_int(d, "value", 0, MAX_TILE_VALUE),
				CommandInput.get_int(d, "paid", 0, 1000000000), CommandInput.get_int(d, "day", -1000000, 100000000),
				CommandInput.get_bool(d, "scen"), int(d["id"]), false)
		_load_paint(park, int(d["id"]), d)
		_load_text(park, int(d["id"]), d)
	# An edge piece above level 0 stands on a piece that is not a cap (DESIGN
	# 18.1a). A tampered save may say otherwise: such a piece goes, from the
	# bottom up, so one resting on it goes too. Face pieces go with their wall.
	for level: int in range(1, EDGE_LEVELS):
		var loose: PackedInt32Array = PackedInt32Array()
		for id: int in scenery_ids:
			var piece: Dictionary = scenery[id]
			if not piece.has("edge") or piece.has("face") or int(piece["level"]) != level:
				continue
			var under: int = edge_piece(piece["tile"], int(piece["edge"]), level - 1)
			var under_def: SceneryDef = park.defs.scenery_item(str(scenery[under]["def"])) if park != null and under != 0 else null
			if under == 0 or (under_def != null and under_def.cap):
				loose.append(id)
		for id: int in loose:
			if park != null:
				park.events.push("save.removed", {"kind": "scenery", "def": str(scenery[id]["def"])})
			remove_scenery(id)
	# A roof whose walls are not there goes back on posts, at the height it
	# was saved at.
	if park != null:
		for id: int in scenery_ids:
			var roof: Dictionary = scenery[id]
			if roof.has("roof") and not WorldArea.roof_carried(park, roof["tile"], int(roof["roof"])):
				roof.erase("roof")
	next_scenery_id = maxi(next_scenery_id, CommandInput.get_int(data, "next_scenery_id", 1, 2147483647, 1))
	_repair_gate(park)
	for layer: int in LAYER_COUNT:
		_mark_all(layer)
	return true


## A park whose gate path piece is gone can never be entered or left, and the
## gate blocks a new piece there. Saves made before the gate was protected may
## hold that, so put the piece back on the gate tile at the gate's base.
func _repair_gate(park: Park) -> void:
	if not in_map(gate_tile) or (gate_node != 0 and paths.has(gate_node)):
		return
	var base: int = -1
	for e: Dictionary in elements_at(gate_tile):
		if int(e["kind"]) == EL_GATE:
			base = int(e["from"])
			break
	if base < 0:
		return
	for id: int in paths.ids_at(gate_tile):
		if paths.node(id).z == base:
			gate_node = id
			return
	if not element_blocker(gate_tile, base, base + PathNode.CLEARANCE, EL_GATE, 1).is_empty():
		return
	var n: PathNode = add_path(gate_tile, base, -1, PathNode.KIND_PATH, "paved")
	n.by_scenario = true
	gate_node = n.id
	link_paths(PackedInt32Array([n.id]))
	if park != null:
		park.events.push("save.repaired", {"kind": "gate", "tile": gate_tile})
