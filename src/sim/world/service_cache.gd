# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ServiceCache
extends RefCounted
## Lookups built from the park, rebuilt only when something they depend on
## changed (DESIGN 7.22). Not saved: they are rebuilt from the saved park.
## - Queue screen reach (11.7, 7.9): a queue tile is covered when a working
##   screen stands on the same ride's line within 4 tiles along it.
## - Mister reach (FEATURES F10): the same, for a working queue mister.
## - Photo booth links (11.5): each tracked ride with an on-ride photo piece
##   links to one photo booth within 5 tiles of its exit (a square, 1.7),
##   and each booth to one ride. Rides go in id order, each taking the lowest
##   free booth id.
## - Covered for rain (16.4): a path piece is covered when its deck is in a
##   tunnel (the terrain pokes through it) or a roof scenery item stands on
##   its tile above the deck. A tracked ride is covered when 80% or more of
##   its track length is underground or under a roof, judged at the middle
##   of each piece.
## - Tables and fountains (FEATURES F23, F25): per tile, the working tables
##   within 3 tiles (a square, 1.7), like the bins nearby (DESIGN 7.22); the
##   working drinking fountains; and what the path items with a running cost
##   cost a month. Built again only when World.items_version, the map size or
##   the reused path ids changed, so a guest reads one stored list.
## - Signposts (F24): per tile, the working signposts within
##   Signposts.REACH tiles (a square), built with the tables.
## mark_dirty() is called for every applied command and for items that break
## or are repaired; refresh() runs inside the tick, before the guests. The
## screens and photo links are cheap and are built again on every mark. The
## cover is not: path pieces are judged again only when the paths, the ground
## or the roof items changed, and a tracked ride only when its track, the
## ground or the roof items changed, so placing a tree or a piece of track
## costs little with many coasters in the park.
@warning_ignore_start("integer_division")

const SCREEN_REACH: int = 4
const PHOTO_REACH: int = 5
## Share of track length that must be covered, in percent (16.4).
const COVERED_TRACK: int = 80

var _dirty: bool = true
var _paths_version: int = -1
var _w: int = 0
var _h: int = 0
## Per tile: 1 when a working screen's reach covers a queue piece there.
var _screen: PackedByteArray = PackedByteArray()
var _screens_any: bool = false
## Per tile: 1 when a working mister's reach covers a queue piece there.
var _mister: PackedByteArray = PackedByteArray()
var _misters_any: bool = false
## Ride id to its photo booth's stall id.
var _photo: Dictionary[int, int] = {}
## Per path node id: 1 under a roof, 2 in a tunnel, 0 open to the sky.
var _covered: PackedByteArray = PackedByteArray()
## Tracked ride ids that count as covered.
var _covered_rides: Dictionary[int, bool] = {}
## What the cover was judged against: path version, World.ground_version, roof
## version and map size. -1 to judge everything again.
var _cover_paths: int = -1
var _cover_shape: int = -1
var _cover_roofs: int = -1
var _cover_size: Vector2i = Vector2i(-1, -1)
## PathGraph.next_id and reused_version at the last cover build: after a
## path edit only the new ids are judged.
var _cover_next: int = 0
var _cover_reused: int = -1
## Roof scenery ids, ascending, found again when scenery was added or removed
## (the key is the scenery count and next id). _roof_version goes up when the
## list changes.
var _roof_ids: PackedInt32Array = PackedInt32Array()
var _roof_key: Vector2i = Vector2i(-1, -1)
var _roof_version: int = 0
## Per tracked ride id: Vector3i(track version, ground version, roof version)
## its cover was judged at. Only looked up, never walked.
var _ride_keys: Dictionary[int, Vector3i] = {}
## Tables within this many tiles of a guest's tile (FEATURES F23).
const TABLE_REACH: int = 3
## Tile index to the working tables within TABLE_REACH, as node id * 4 +
## edge, ascending. Only looked up, never walked.
var _tables: Dictionary[int, PackedInt32Array] = {}
## Working drinking fountains (F25), as node id * 4 + edge, ascending.
var _fountains: PackedInt32Array = PackedInt32Array()
## Per tile index: working signposts within Signposts.REACH (F24). Empty
## while the park has none.
var _signs: PackedInt32Array = PackedInt32Array()
## Monthly running cost in cents of every path item that stands, broken or
## not (F25: the fountain runs $5 a month).
var _item_run_cost: int = 0
## What the lists above were built against: World.items_version, the map
## width and height, and PathGraph.reused_version. -1 to build again.
var _items_key: Vector4i = Vector4i(-1, -1, -1, -1)
## Path items that broke or work again since the lists above were built, in
## order, each [items version before, items version after, 1 when the item
## is a table, a fountain or a signpost, else 0]. When only items of other
## kinds switched, the lists and the running cost (which counts broken items
## too) are the same, so _refresh_items() keeps them. Never saved.
var _switched: Array[PackedInt64Array] = []
const SWITCHED_MAX: int = 64


func mark_dirty() -> void:
	_dirty = true


## A path item on edge of piece n broke or works again, and the world has
## counted it (World.items_version is past version_before). Marks the cache
## dirty, as mark_dirty() does, and notes the change for _refresh_items().
func item_switched(park: Park, n: PathNode, edge: int, version_before: int) -> void:
	_dirty = true
	if park.world.items_version == version_before:
		return
	if _switched.size() >= SWITCHED_MAX:
		# The chain breaks, so the lists are built again.
		_switched.clear()
		return
	var def: SceneryDef = park.defs.scenery_item(n.items[edge])
	var listed: int = 1 if def != null and (def.role == "table" or def.role == "fountain" or def.role == "signpost") else 0
	_switched.append(PackedInt64Array([version_before, park.world.items_version, listed]))


## True when the lists were built for _items_key and the only change since
## is items noted in _switched that no list holds, one after the other.
func _only_unlisted_switched(key: Vector4i) -> bool:
	if _switched.is_empty() or key.y != _items_key.y or key.z != _items_key.z or key.w != _items_key.w:
		return false
	var version: int = _items_key.x
	for s: PackedInt64Array in _switched:
		if s[0] != version or s[2] != 0:
			return false
		version = s[1]
	return version == key.x


## Rebuilds when dirty, when the paths changed or the map size changed.
func refresh(park: Park) -> void:
	var w: World = park.world
	_refresh_items(park)
	if not _dirty and _paths_version == w.paths.version and _w == w.width and _h == w.height:
		return
	_dirty = false
	_paths_version = w.paths.version
	_w = w.width
	_h = w.height
	_rebuild_screens(park)
	_rebuild_photo(park)
	_refresh_roofs(park)
	_rebuild_covered(park)


## True when a working queue screen reaches the queue piece on this tile. Pure.
func screen_covers(tile: Vector2i) -> bool:
	if not _screens_any or tile.x < 0 or tile.y < 0 or tile.x >= _w or tile.y >= _h:
		return false
	var i: int = tile.y * _w + tile.x
	return i < _screen.size() and _screen[i] != 0


## True when a working queue mister reaches the queue piece on this tile
## (FEATURES F10). Pure.
func mister_covers(tile: Vector2i) -> bool:
	if not _misters_any or tile.x < 0 or tile.y < 0 or tile.x >= _w or tile.y >= _h:
		return false
	var i: int = tile.y * _w + tile.x
	return i < _mister.size() and _mister[i] != 0


## True when any working mister reaches a queue piece. Pure.
func has_misters() -> bool:
	return _misters_any


## True when the path piece is in a tunnel or under a roof. Pure.
func covered_node(node_id: int) -> bool:
	return node_id > 0 and node_id < _covered.size() and _covered[node_id] != 0


## True when the path piece is in a tunnel (no scenery seen, 18.4). Pure.
func tunnel_node(node_id: int) -> bool:
	return node_id > 0 and node_id < _covered.size() and _covered[node_id] == 2


## True when the ride keeps its riders dry: a flat ride whose definition says
## covered, or a tracked ride with 80% of its length covered. Pure.
func ride_covered(ride: Ride) -> bool:
	if ride == null:
		return false
	if ride.def != null and ride.def.covered:
		return true
	return _covered_rides.has(ride.id)


## The stall id of the photo booth linked to a ride, 0 for none. Pure.
func photo_booth(ride_id: int) -> int:
	return int(_photo.get(ride_id, 0))


## The ride a photo booth is linked to, 0 for none. Pure.
func photo_ride(stall_id: int) -> int:
	var keys: Array = _photo.keys()
	keys.sort()
	for ride_id: Variant in keys:
		if int(_photo[ride_id]) == stall_id:
			return int(ride_id)
	return 0


## Working tables within 3 tiles of the node's tile, as node id * 4 + edge,
## ascending (FEATURES F23). Built at the last refresh: the guest checks the
## item still works and its layer. Pure.
func tables_near(park: Park, node_id: int) -> PackedInt32Array:
	if _tables.is_empty():
		return PackedInt32Array()
	var n: PathNode = park.world.paths.node(node_id)
	# The lists were built for this map size.
	var w: int = _items_key.y
	if n == null or n.tile.x < 0 or n.tile.y < 0 or n.tile.x >= w or n.tile.y >= _items_key.z:
		return PackedInt32Array()
	return _tables.get(n.tile.y * w + n.tile.x, PackedInt32Array())


## Working drinking fountains, as node id * 4 + edge, ascending (F25). A
## copy. Pure.
func fountains() -> PackedInt32Array:
	return _fountains.duplicate()


func has_fountains() -> bool:
	return not _fountains.is_empty()


## Working signposts whose reach covers this tile (FEATURES F24). Built at
## the last refresh. 0 off the map. Pure.
func signposts_near(tile: Vector2i) -> int:
	if _signs.is_empty() or tile.x < 0 or tile.y < 0 or tile.x >= _items_key.y or tile.y >= _items_key.z:
		return 0
	return _signs[tile.y * _items_key.y + tile.x]


## What the path items that stand cost a month in cents, broken or not. Pure.
func item_run_cost() -> int:
	return _item_run_cost


## Builds the table and fountain lists and the running cost again when an
## item was placed, removed, broken or repaired, or the map changed.
func _refresh_items(park: Park) -> void:
	var w: World = park.world
	var key: Vector4i = Vector4i(w.items_version, w.width, w.height, w.paths.reused_version)
	if key == _items_key:
		_switched.clear()
		return
	if _only_unlisted_switched(key):
		_switched.clear()
		_items_key = key
		return
	_switched.clear()
	_items_key = key
	_tables = {}
	_fountains = PackedInt32Array()
	_signs = PackedInt32Array()
	_item_run_cost = 0
	var memo: Dictionary[String, SceneryDef] = {}
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.nodes[id]
		for edge: int in 4:
			var def_id: String = n.items[edge]
			if def_id == "":
				continue
			if not memo.has(def_id):
				memo[def_id] = park.defs.scenery_item(def_id)
			var def: SceneryDef = memo[def_id]
			if def == null:
				continue
			_item_run_cost += def.run_cost
			if n.item_broken[edge] != 0:
				continue
			if def.role == "table":
				_add_table(w, n, id * 4 + edge)
			elif def.role == "fountain":
				_fountains.append(id * 4 + edge)
			elif def.role == "signpost":
				_add_sign(w, n)
	# PathGraph.ids is ascending, but sort so the lists never depend on it.
	_fountains.sort()


## One more working signpost covers the tiles within its reach.
func _add_sign(w: World, n: PathNode) -> void:
	if _signs.is_empty():
		_signs.resize(w.width * w.height)
		_signs.fill(0)
	var r: int = Signposts.REACH
	for y: int in range(maxi(0, n.tile.y - r), mini(w.height, n.tile.y + r + 1)):
		for x: int in range(maxi(0, n.tile.x - r), mini(w.width, n.tile.x + r + 1)):
			_signs[y * w.width + x] += 1


func _add_table(w: World, n: PathNode, key: int) -> void:
	for y: int in range(maxi(0, n.tile.y - TABLE_REACH), mini(w.height, n.tile.y + TABLE_REACH + 1)):
		for x: int in range(maxi(0, n.tile.x - TABLE_REACH), mini(w.width, n.tile.x + TABLE_REACH + 1)):
			var index: int = y * w.width + x
			var list: PackedInt32Array = _tables.get(index, PackedInt32Array())
			var at: int = list.bsearch(key)
			if at < list.size() and list[at] == key:
				continue
			list.insert(at, key)
			_tables[index] = list


func _rebuild_screens(park: Park) -> void:
	_screen = PackedByteArray()
	_screen.resize(_w * _h)
	_screen.fill(0)
	_mister = PackedByteArray()
	_mister.resize(_w * _h)
	_mister.fill(0)
	# Both reaches in one walk along the lines, each item's role looked up
	# once.
	var roles: Dictionary[String, String] = {}
	var paths: PathGraph = park.world.paths
	for ride_id: int in park.rides.ids:
		var line: PackedInt32Array = park.rides.ride(ride_id).queue_nodes
		for i: int in line.size():
			var n: PathNode = paths.node(line[i])
			if n == null:
				continue
			var screen: bool = false
			var mister: bool = false
			for edge: int in 4:
				var def_id: String = n.items[edge]
				if def_id == "" or n.item_broken[edge] != 0:
					continue
				if not roles.has(def_id):
					var def: SceneryDef = park.defs.scenery_item(def_id)
					roles[def_id] = def.role if def != null else ""
				var role: String = roles[def_id]
				if role == "screen":
					screen = true
				elif role == "mister":
					mister = true
			if screen:
				_reach_mark(paths, line, i, false)
			if mister:
				_reach_mark(paths, line, i, true)
	_screens_any = _screen.has(1)
	_misters_any = _mister.has(1)


## Marks the queue pieces within SCREEN_REACH of piece i along the line, on
## the same ride's line: in _mister when mister, else in _screen. Writes the
## members themselves (a packed array passed in would be copied on write).
func _reach_mark(paths: PathGraph, line: PackedInt32Array, i: int, mister: bool) -> void:
	for j: int in range(maxi(0, i - SCREEN_REACH), mini(line.size(), i + SCREEN_REACH + 1)):
		var n: PathNode = paths.node(line[j])
		if n != null and n.tile.x < _w and n.tile.y < _h:
			if mister:
				_mister[n.tile.y * _w + n.tile.x] = 1
			else:
				_screen[n.tile.y * _w + n.tile.x] = 1


func _rebuild_photo(park: Park) -> void:
	_photo = {}
	var booths: PackedInt32Array = PackedInt32Array()
	for stall_id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(stall_id)
		if s.def != null and s.def.service_kind() == "photo":
			booths.append(stall_id)
	if booths.is_empty():
		return
	var taken: Dictionary[int, bool] = {}
	for ride_id: int in park.rides.ids:
		var r: Ride = park.rides.ride(ride_id)
		if r.track == null or r.exit.x < 0 or TrackArea._photo_index(r.track, -1) < 0:
			continue
		for stall_id: int in booths:
			if taken.has(stall_id):
				continue
			var tile: Vector2i = park.stalls.stall(stall_id).tile
			if absi(tile.x - r.exit.x) <= PHOTO_REACH and absi(tile.y - r.exit.y) <= PHOTO_REACH:
				_photo[ride_id] = stall_id
				taken[stall_id] = true
				break


## Finds the roof items again when scenery was added or removed.
func _refresh_roofs(park: Park) -> void:
	var w: World = park.world
	var key: Vector2i = Vector2i(w.scenery_ids.size(), w.next_scenery_id)
	if key == _roof_key:
		return
	_roof_key = key
	var found: PackedInt32Array = PackedInt32Array()
	var memo: Dictionary[String, bool] = {}
	for id: int in w.scenery_ids:
		var def_id: String = str(w.scenery[id]["def"])
		if not memo.has(def_id):
			memo[def_id] = _is_roof(park, def_id)
		if memo[def_id]:
			found.append(id)
	if found != _roof_ids:
		_roof_ids = found
		_roof_version += 1


func _rebuild_covered(park: Park) -> void:
	var w: World = park.world
	var roofs: bool = not _roof_ids.is_empty()
	var size: Vector2i = Vector2i(w.width, w.height)
	var ground_or_roofs: bool = _cover_shape != w.ground_version or _cover_roofs != _roof_version or _cover_size != size
	if ground_or_roofs or _cover_reused != w.paths.reused_version or _cover_paths < 0:
		_covered = PackedByteArray()
		_covered.resize(w.paths.next_id + 1)
		_covered.fill(0)
		for id: int in w.paths.ids:
			_covered[id] = _cover_of(park, w.paths.nodes[id], roofs)
	elif _cover_paths != w.paths.version:
		# Only new pieces: the others kept their place, and gone ones are
		# never asked about.
		_covered.resize(w.paths.next_id + 1)
		for id: int in range(_cover_next, w.paths.next_id):
			var n: PathNode = w.paths.nodes.get(id)
			_covered[id] = _cover_of(park, n, roofs) if n != null else 0
	_cover_next = w.paths.next_id
	_cover_reused = w.paths.reused_version
	_cover_paths = w.paths.version
	_cover_shape = w.ground_version
	_cover_roofs = _roof_version
	_cover_size = size
	var old_rides: Dictionary[int, bool] = _covered_rides
	var old_keys: Dictionary[int, Vector3i] = _ride_keys
	_covered_rides = {}
	_ride_keys = {}
	for ride_id: int in park.rides.ids:
		var r: Ride = park.rides.ride(ride_id)
		if r.track == null or r.track.segments.is_empty():
			continue
		var key: Vector3i = Vector3i(r.track.version, w.ground_version, _roof_version)
		_ride_keys[ride_id] = key
		if old_keys.get(ride_id, Vector3i(-1, -1, -1)) == key:
			if old_rides.has(ride_id):
				_covered_rides[ride_id] = true
			continue
		var total: float = 0.0
		var dry: float = 0.0
		for seg: TrackSegment in r.track.segments:
			var mid: Vector3 = seg.frame_at(seg.length * 0.5).origin
			total += seg.length
			var tile: Vector2i = Vector2i(floori(mid.x / World.TILE), floori(mid.z / World.TILE))
			if mid.y < w.ground_at(mid.x, mid.z) or (roofs and _roof_above(park, tile, ceili(mid.y))):
				dry += seg.length
		if total > 0.0 and dry * 100.0 >= total * COVERED_TRACK:
			_covered_rides[ride_id] = true


## 2 in a tunnel, 1 under a roof, 0 open to the sky.
func _cover_of(park: Park, n: PathNode, roofs: bool) -> int:
	if not park.world.deck_clears_terrain(n.tile, n.z, n.slope):
		return 2
	if roofs and _roof_above(park, n.tile, n.z + 1):
		return 1
	return 0


## True when a roof scenery item on the tile starts at or above this height.
func _roof_above(park: Park, tile: Vector2i, at_height: int) -> bool:
	for e: Dictionary in park.world.elements_at(tile):
		if int(e["kind"]) != World.EL_SCENERY or int(e["from"]) < at_height:
			continue
		if _is_roof(park, str(park.world.scenery_item(int(e["id"])).get("def", ""))):
			return true
	return false


func _is_roof(park: Park, def_id: String) -> bool:
	var def: SceneryDef = park.defs.scenery_item(def_id)
	return def != null and str(def.model_params.get("piece", "")) == "roof"
