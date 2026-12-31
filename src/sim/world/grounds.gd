# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Grounds
extends RefCounted
## Garden beds that dry out and grass that grows (DESIGN 11.8, 12.2), behind
## the scenario's "gardens" switch. Two small numbers per tile, changed once a
## day at the day's end and by handymen, never per tick:
## - Days since a bed tile was watered, 0 to 16. Its water level is
##   100 - days x 100 / 16; below 30 the beds on it wilt and count at 25% of
##   their scenery value (World.set_wilted), and below 50 a handyman may water
##   it (back to 100).
## - Days a grass tile has grown, 0 to 24. Its length is days / 8, 0 to 3. An
##   owned tile with grass paint, no water and nothing on it grows; anything
##   else stays at 0. Length 3 is long grass: each of the 8 neighbors loses one
##   point of scenery value (World.set_long_grass), but only while a handyman
##   could reach it, from a path piece within one tile (World keeps that
##   reach as paths come and go). A handyman may mow any
##   tile at length 1 or more, back to 0.
## Beds dry at the day's end. Grass grows a few rows at a time through the
## day (row y on the tick (y x 1200 / height) of the day), so the day's end
## costs no more than a frame can spare; every tile still grows once a day.
## A handyman works a tile from a path piece within one tile of it (a 3 by 3
## square). The job list is rebuilt at each day's end, in path id order, so
## each tile belongs to its lowest numbered neighboring path piece. So the
## day's end does not visit every path piece, that list is kept up to date as
## paths, beds and grass change (with each tile's lowest numbered path piece
## within reach), and the day's end only copies it. The kept list is not
## saved; a load builds it again from the paths and the tiles.
## The bed tiles and the job list are saved as they are (both are snapshots
## from the last day's end), so a park loaded in the middle of a day goes on
## exactly like one never saved. Saves from before that build both again at
## the load.
##
## For the view: water_level(tile), wilted_tile(tile), grass_length(tile) and
## World.is_wilted(scenery id). A bed that wilts or recovers marks its chunk
## dirty in World.LAYER_SCENERY. A grass tile whose length changes marks
## nothing: the garden view reads grass_length() per tile itself, so growth
## never rebuilds terrain chunks.
@warning_ignore_start("integer_division")

const DRY_DAYS: int = 16
const WILT_BELOW: int = 30
const WATER_BELOW: int = 50
const GROW_DAYS: int = 8
const LONG_LENGTH: int = 3
const MAX_GROW: int = GROW_DAYS * LONG_LENGTH
## Days dry above which a bed needs water (level under WATER_BELOW).
const WATER_DAYS: int = (100 - WATER_BELOW) * DRY_DAYS / 100
## Job kinds in the job list.
const JOB_WATER: int = 0
const JOB_MOW: int = 1
## 2: the bed tiles and the job list are saved.
const SAVE_VERSION: int = 2

## True when the scenario turns the rules on. Off: nothing dries or grows.
var enabled: bool = false
var _w: int = 0
var _h: int = 0
var _dry: PackedByteArray = PackedByteArray()
var _grow: PackedByteArray = PackedByteArray()
## Per tile: 1 where a garden bed stands. Found again at a day's end when
## gardens came or went, and on load.
var _bed: PackedByteArray = PackedByteArray()
## The tile indexes where _bed is 1.
var _bed_tiles: PackedInt32Array = PackedInt32Array()
## The garden ids _bed was last found from, and false until it has been
## (after a load or a new map), so an unchanged garden set skips _find_beds.
var _beds_from: PackedInt32Array = PackedInt32Array()
var _beds_known: bool = false
## Path node id to its job tiles, as tile index * 2 + kind. Rebuilt each day.
var _jobs: Dictionary[int, PackedInt32Array] = {}
## The same jobs as a flat list [node, tile index * 2 + kind, ...] in path id
## order, for the handyman's quick "is there anything" check.
var _job_list: PackedInt32Array = PackedInt32Array()
## The next grass row to grow today. Follows from the clock, so not saved.
var _row: int = 0
## Garden bed scenery ids, ascending, and the scenery ids they were found
## in. Not saved.
var _gardens: PackedInt32Array = PackedInt32Array()
var _garden_seen: PackedInt32Array = PackedInt32Array()
var _row_buf: PackedByteArray = PackedByteArray()
## Kept for the day's end, not saved:
## - _owner: per tile, the lowest numbered path piece (not road) within one
##   tile, 0 for none.
## - _seen_paths and _seen_at: the path ids _owner follows, ascending, and
##   each one's tile index (-1 for road).
## - The job list as it would be built right now, in the same order and
##   shape as _job_list and _jobs: _live_list, _live_jobs, and _live_keys
##   (owner x tiles + tile index, ascending, one per job, to find where a
##   job goes). Per tile, _live_code is its job code there (-1 for none) and
##   _live_owner the piece it is under.
var _owner: PackedInt32Array = PackedInt32Array()
var _seen_paths: PackedInt32Array = PackedInt32Array()
var _seen_at: PackedInt32Array = PackedInt32Array()
var _live_list: PackedInt32Array = PackedInt32Array()
var _live_jobs: Dictionary[int, PackedInt32Array] = {}
var _live_keys: PackedInt64Array = PackedInt64Array()
var _live_code: PackedInt32Array = PackedInt32Array()
var _live_owner: PackedInt32Array = PackedInt32Array()


func start(park: Park, def: ScenarioDef) -> void:
	enabled = def != null and def.gardens
	_fit(park)
	_jobs = {}
	_job_list = PackedInt32Array()
	_row = 0


## Water level of a tile, 0 to 100. 100 where no bed dries. Pure.
func water_level(tile: Vector2i) -> int:
	if not _has(tile):
		return 100
	return maxi(0, 100 - _dry[_index(tile)] * 100 / DRY_DAYS)


## True when the beds on the tile are wilted. Pure.
func wilted_tile(tile: Vector2i) -> bool:
	return enabled and _has(tile) and _bed[_index(tile)] != 0 and water_level(tile) < WILT_BELOW


## Grass length on a tile, 0 to 3. Pure.
func grass_length(tile: Vector2i) -> int:
	if not _has(tile):
		return 0
	return mini(LONG_LENGTH, _grow[_index(tile)] / GROW_DAYS)


## True when the tile still needs this job (JOB_WATER or JOB_MOW). Pure.
func needs(tile: Vector2i, kind: int) -> bool:
	if not enabled or not _has(tile):
		return false
	if kind == JOB_WATER:
		return _bed[_index(tile)] != 0 and water_level(tile) < WATER_BELOW
	return grass_length(tile) >= 1


## The job tiles a handyman can work from this path piece, as
## tile index * 2 + kind. Pure.
func jobs_at(node_id: int) -> PackedInt32Array:
	return _jobs.get(node_id, PackedInt32Array())


## [node, tile index * 2 + kind, ...] for every job. Pure.
func job_list() -> PackedInt32Array:
	return _job_list


func tile_of(code: int) -> Vector2i:
	var index: int = code / 2
	return Vector2i(index % maxi(1, _w), index / maxi(1, _w))


## Every tick: the grass rows whose turn has come today, and the path
## pieces within reach of each tile when paths changed.
func tick(park: Park) -> void:
	if not enabled or _h <= 0:
		return
	_sync_paths(park)
	var upto: int = mini(_h, (park.clock.tick % SimClock.TICKS_PER_DAY + 1) * _h / SimClock.TICKS_PER_DAY)
	while _row < upto:
		grow_row(park, _row)
		_row += 1


## One day's growth on a row of tiles.
func grow_row(park: Park, y: int) -> void:
	park.world.grass_row(y, _row_buf)
	var row: int = y * _w
	for x: int in _w:
		var old: int = _grow[row + x]
		var value: int = mini(MAX_GROW, old + 1) if _row_buf[x] != 0 else 0
		if value != old:
			_set_grow(park, Vector2i(x, y), value)


## The day's end: the rows not grown yet, then beds dry and wilt, and the job
## list is rebuilt.
func end_day(park: Park) -> void:
	if not enabled:
		return
	var w: World = park.world
	if _w != w.width or _h != w.height:
		_fit(park)
	while _row < _h:
		grow_row(park, _row)
		_row += 1
	_row = 0
	_find_beds(park)
	for i: int in _bed_tiles:
		_dry[i] = mini(DRY_DAYS, _dry[i] + 1)
		_relive(i)
	_apply_wilt(park)
	_rebuild_jobs(park)
	park.staff.grounds_changed()


## A handyman watered the tile: back to 100, beds fresh again.
func water(park: Park, tile: Vector2i) -> void:
	if not _has(tile):
		return
	_dry[_index(tile)] = 0
	_relive(_index(tile))
	_apply_wilt_at(park, tile)
	_drop_job(tile, JOB_WATER)


## A handyman mowed the tile: length 0.
func mow(park: Park, tile: Vector2i) -> void:
	if not _has(tile):
		return
	_set_grow(park, tile, 0)
	_drop_job(tile, JOB_MOW)


func _has(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < _w and tile.y < _h and _dry.size() == _w * _h


func _index(tile: Vector2i) -> int:
	return tile.y * _w + tile.x


func _fit(park: Park) -> void:
	_w = park.world.width
	_h = park.world.height
	_dry = PackedByteArray()
	_dry.resize(_w * _h)
	_dry.fill(0)
	_grow = _dry.duplicate()
	_bed = _dry.duplicate()
	_bed_tiles = PackedInt32Array()
	_beds_from = PackedInt32Array()
	_beds_known = false
	_gardens = PackedInt32Array()
	_garden_seen = PackedInt32Array()
	_owner = PackedInt32Array()
	_owner.resize(_w * _h)
	_owner.fill(0)
	_seen_paths = PackedInt32Array()
	_seen_at = PackedInt32Array()
	_live_list = PackedInt32Array()
	_live_jobs = {}
	_live_keys = PackedInt64Array()
	_live_code = PackedInt32Array()
	_live_code.resize(_w * _h)
	_live_code.fill(-1)
	_live_owner = _owner.duplicate()


static func is_garden(def: SceneryDef) -> bool:
	return def != null and str(def.model_params.get("piece", "")) == "garden"


## Garden bed ids, found again only when scenery was added or removed.
func _garden_ids(park: Park) -> PackedInt32Array:
	var w: World = park.world
	if w.scenery_ids == _garden_seen:
		return _gardens
	_garden_seen = w.scenery_ids.duplicate()
	_gardens = PackedInt32Array()
	var memo: Dictionary[String, bool] = {}
	for id: int in w.scenery_ids:
		var def_id: String = str(w.scenery[id]["def"])
		if not memo.has(def_id):
			memo[def_id] = is_garden(park.defs.scenery_item(def_id))
		if memo[def_id]:
			_gardens.append(id)
	return _gardens


## Marks the bed tiles again. A tile whose bed has gone loses its record.
## The same garden ids stand on the same tiles, so with no garden added or
## removed since the last time nothing would change.
func _find_beds(park: Park) -> void:
	var gardens: PackedInt32Array = _garden_ids(park)
	if _beds_known and gardens == _beds_from:
		return
	_beds_known = true
	_beds_from = gardens
	var old: PackedInt32Array = _bed_tiles
	for i: int in old:
		_bed[i] = 0
	_bed_tiles = PackedInt32Array()
	var w: World = park.world
	for id: int in _garden_ids(park):
		var item: Dictionary = w.scenery[id]
		var tile: Vector2i = item["tile"]
		var size: int = int(item["size"])
		for dy: int in size:
			for dx: int in size:
				var t: Vector2i = tile + Vector2i(dx, dy)
				if _has(t) and _bed[_index(t)] == 0:
					_bed[_index(t)] = 1
					_bed_tiles.append(_index(t))
	for i: int in old:
		if _bed[i] == 0:
			_dry[i] = 0
			_relive(i)
	for i: int in _bed_tiles:
		_relive(i)


## Every garden item wilts or recovers with the water on its tile.
func _apply_wilt(park: Park) -> void:
	var w: World = park.world
	for id: int in _garden_ids(park):
		var item: Dictionary = w.scenery[id]
		w.set_wilted(id, enabled and water_level(item["tile"]) < WILT_BELOW)


func _apply_wilt_at(park: Park, tile: Vector2i) -> void:
	var w: World = park.world
	for e: Dictionary in w.elements_at(tile):
		if int(e["kind"]) != World.EL_SCENERY:
			continue
		var id: int = int(e["id"])
		var item: Dictionary = w.scenery_item(id)
		if not item.is_empty() and is_garden(park.defs.scenery_item(str(item["def"]))):
			w.set_wilted(id, enabled and water_level(item["tile"]) < WILT_BELOW)


func _set_grow(park: Park, tile: Vector2i, value: int) -> void:
	var i: int = _index(tile)
	var old: int = _grow[i]
	if old == value:
		return
	_grow[i] = value
	if (old >= GROW_DAYS) != (value >= GROW_DAYS):
		_relive(i)
	var was_long: bool = old >= MAX_GROW
	var is_long: bool = value >= MAX_GROW
	if was_long != is_long:
		park.world.set_long_grass(tile, is_long)


## The day's job list: a copy of the kept one, which is the list a visit of
## every path piece in id order would build, each one's tiles in map order.
func _rebuild_jobs(park: Park) -> void:
	_jobs = {}
	_job_list = PackedInt32Array()
	if _dry.size() != _w * _h:
		return
	_sync_paths(park)
	_job_list = _live_list.duplicate()
	_jobs = _live_jobs.duplicate()


## JOB_WATER for a bed dry past WATER_DAYS, else JOB_MOW for grass that has
## grown GROW_DAYS, else -1. Pure.
func _job_kind(i: int) -> int:
	if _bed[i] != 0 and _dry[i] > WATER_DAYS:
		return JOB_WATER
	if _grow[i] >= GROW_DAYS:
		return JOB_MOW
	return -1


## Puts tile i's job in the kept list as it stands now: under its nearest
## path piece, or out when it needs nothing or no piece reaches it.
func _relive(i: int) -> void:
	var owner: int = _owner[i]
	var kind: int = _job_kind(i) if owner != 0 else -1
	var code: int = i * 2 + kind if kind >= 0 else -1
	if code == _live_code[i] and (code < 0 or owner == _live_owner[i]):
		return
	var cells: int = _w * _h
	if _live_code[i] >= 0:
		var old_owner: int = _live_owner[i]
		var at: int = _live_keys.bsearch(old_owner * cells + i)
		_live_keys.remove_at(at)
		_live_list.remove_at(2 * at)
		_live_list.remove_at(2 * at)
		# A fresh array each time, so the day's _jobs never shares one.
		var list: PackedInt32Array = _live_jobs[old_owner].duplicate()
		list.remove_at(list.bsearch(_live_code[i]))
		if list.is_empty():
			_live_jobs.erase(old_owner)
		else:
			_live_jobs[old_owner] = list
	_live_code[i] = code
	_live_owner[i] = owner if code >= 0 else 0
	if code >= 0:
		var key: int = owner * cells + i
		var at: int = _live_keys.bsearch(key)
		_live_keys.insert(at, key)
		_live_list.insert(2 * at, code)
		_live_list.insert(2 * at, owner)
		var list: PackedInt32Array = _live_jobs.get(owner, PackedInt32Array()).duplicate()
		list.insert(list.bsearch(code), code)
		_live_jobs[owner] = list


## Follows paths.ids since the last look: a piece that came gives its reach
## to each tile near it it is lower than, and a tile whose piece went looks
## again among the pieces still near it. Cheap when nothing changed.
func _sync_paths(park: Park) -> void:
	var paths: PathGraph = park.world.paths
	var ids: PackedInt32Array = paths.ids
	if ids == _seen_paths or _owner.size() != _w * _h:
		return
	var at: PackedInt32Array = PackedInt32Array()
	var gone: PackedInt32Array = PackedInt32Array()
	var came: PackedInt32Array = PackedInt32Array()
	var a: int = 0
	for id: int in ids:
		while a < _seen_paths.size() and _seen_paths[a] < id:
			gone.append(_seen_paths[a])
			gone.append(_seen_at[a])
			a += 1
		if a < _seen_paths.size() and _seen_paths[a] == id:
			at.append(_seen_at[a])
			a += 1
			continue
		var n: PathNode = paths.node(id)
		var t: int = _index(n.tile) if n.kind != PathNode.KIND_ROAD and _has(n.tile) else -1
		at.append(t)
		came.append(id)
		came.append(t)
	while a < _seen_paths.size():
		gone.append(_seen_paths[a])
		gone.append(_seen_at[a])
		a += 1
	_seen_paths = ids.duplicate()
	_seen_at = at
	for k: int in range(0, gone.size(), 2):
		if gone[k + 1] >= 0:
			_lose_reach(paths, gone[k], gone[k + 1])
	for k: int in range(0, came.size(), 2):
		if came[k + 1] >= 0:
			_give_reach(came[k], came[k + 1])


## Path piece id on tile index t: the lowest piece within reach of each tile
## around it.
func _give_reach(id: int, t: int) -> void:
	var cx: int = t % _w
	var cy: int = t / _w
	for y: int in range(maxi(0, cy - 1), mini(_h - 1, cy + 1) + 1):
		for x: int in range(maxi(0, cx - 1), mini(_w - 1, cx + 1) + 1):
			var i: int = y * _w + x
			if _owner[i] == 0 or id < _owner[i]:
				_owner[i] = id
				_relive(i)


## Path piece id on tile index t is gone: each tile around it that it reached
## first takes the lowest piece still near it, or none.
func _lose_reach(paths: PathGraph, id: int, t: int) -> void:
	var cx: int = t % _w
	var cy: int = t / _w
	for y: int in range(maxi(0, cy - 1), mini(_h - 1, cy + 1) + 1):
		for x: int in range(maxi(0, cx - 1), mini(_w - 1, cx + 1) + 1):
			var i: int = y * _w + x
			if _owner[i] == id:
				_owner[i] = _lowest_near(paths, x, y)
				_relive(i)


## The lowest numbered path piece (not road) within one tile of (x, y), or 0.
## Pure.
func _lowest_near(paths: PathGraph, x: int, y: int) -> int:
	var best: int = 0
	for ny: int in range(maxi(0, y - 1), mini(_h - 1, y + 1) + 1):
		for nx: int in range(maxi(0, x - 1), mini(_w - 1, x + 1) + 1):
			for id: int in paths.ids_at(Vector2i(nx, ny)):
				if (best == 0 or id < best) and paths.node(id).kind != PathNode.KIND_ROAD:
					best = id
	return best


func _drop_job(tile: Vector2i, kind: int) -> void:
	var code: int = _index(tile) * 2 + kind
	var i: int = 0
	while i < _job_list.size():
		if _job_list[i + 1] != code:
			i += 2
			continue
		var node_id: int = _job_list[i]
		_job_list.remove_at(i + 1)
		_job_list.remove_at(i)
		# A fresh array: the day's _jobs may share its arrays with the kept list.
		var list: PackedInt32Array = _jobs.get(node_id, PackedInt32Array()).duplicate()
		var at: int = list.find(code)
		if at >= 0:
			list.remove_at(at)
		if list.is_empty():
			_jobs.erase(node_id)
		else:
			_jobs[node_id] = list
		return


func to_dict() -> Dictionary:
	var out: Dictionary = {"version": SAVE_VERSION, "enabled": enabled}
	if enabled:
		out["dry"] = SaveCodec.rle(_dry)
		out["grow"] = SaveCodec.rle(_grow)
		out["beds"] = Array(_bed_tiles)
		out["jobs"] = Array(_job_list)
	return out


## Reads the record and puts wilting, long grass and the job list back. Bad or
## missing numbers fall back to fresh beds and short grass.
func from_dict(park: Park, data: Dictionary) -> bool:
	enabled = data.get("enabled", false) is bool and bool(data.get("enabled", false))
	_fit(park)
	_jobs = {}
	_job_list = PackedInt32Array()
	if not enabled:
		return true
	_row = (park.clock.tick % SimClock.TICKS_PER_DAY) * _h / SimClock.TICKS_PER_DAY
	var dry: PackedInt32Array = SaveCodec.unrle_ints(data.get("dry"), _w * _h, 0, DRY_DAYS)
	var grow: PackedInt32Array = SaveCodec.unrle_ints(data.get("grow"), _w * _h, 0, MAX_GROW)
	for i: int in dry.size():
		_dry[i] = dry[i]
	for i: int in grow.size():
		_grow[i] = grow[i]
		if grow[i] >= MAX_GROW:
			park.world.set_long_grass(Vector2i(i % _w, i / _w), true)
	var beds: Variant = SimRead.ints(data.get("beds"), 0, _w * _h - 1, _w * _h)
	var jobs: Variant = SimRead.ints(data.get("jobs"), 0, 2147483647, 2 * _w * _h)
	if beds == null or not _jobs_valid(park, jobs):
		# A save from before version 2, or a damaged list: build both from
		# the numbers, and the wilting with them.
		_find_beds(park)
		_apply_wilt(park)
		_rebuild_jobs(park)
		return true
	for i: int in beds:
		if _bed[i] == 0:
			_bed[i] = 1
			_bed_tiles.append(i)
	_job_list = jobs
	for k: int in range(0, _job_list.size(), 2):
		var list: PackedInt32Array = _jobs.get(_job_list[k], PackedInt32Array())
		list.append(_job_list[k + 1])
		_jobs[_job_list[k]] = list
	return true


## A saved job list: pairs of a path piece id and a tile code on the map,
## each tile once. The piece may have gone since the day's end (the list is
## that day's), so any id the park has given out passes; the handymen skip a
## piece that is gone.
func _jobs_valid(park: Park, jobs: Variant) -> bool:
	if jobs == null:
		return false
	var list: PackedInt32Array = jobs
	if list.size() % 2 != 0:
		return false
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(_w * _h)
	seen.fill(0)
	for k: int in range(0, list.size(), 2):
		var code: int = list[k + 1]
		if list[k] < 1 or list[k] >= park.world.paths.next_id or code >= 2 * _w * _h or seen[code / 2] != 0:
			return false
		seen[code / 2] = 1
	return true
