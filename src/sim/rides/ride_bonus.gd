# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideBonus
extends RefCounted
## A ride's excitement bonus from scenery, tunnels, water and theme
## (DESIGN 18.5, RATINGS 9). All in hundredths.
##
## When: a ride is dirty when terrain, water or scenery changes in a chunk its
## region touches, when its track changes, and after a load. Rides are found
## dirty at each second boundary, and a dirty bonus is worked out in the
## second that follows, on the tick (ride id mod 20) of it, so a scenery
## change near many coasters, or grass growing long beside them, does not pay
## for all of them in one tick (ARCHITECTURE 5.3, work spread by count). The
## monthly refresh of every bonus is spread over the month's first minute:
## ride id i is marked dirty at second (i mod 60). The result goes into the ride's ratings through
## RideStore.set_bonus(): flat rides through RideMath.flat_ratings(), tracked
## rides on top of the excitement their last test measured, so no new test is
## needed.
##
## Choices where RATINGS 9 leaves room:
## - An item stands on the tile under its center: its own tile when it is one
##   tile, the lower right of its four tiles when it is two tiles wide.
## - Only placed scenery counts. Path items (benches, lamps, bins) do not.
## - The story ride's show building (9.2, ROSTER 2.6): its scenes are the
##   scenery inside it. The art code draws one scene on each straight, level
##   piece that is not a station or a lift, the first five spread evenly
##   (src/models/trains/story_scenes.gd); scene_pieces() picks the same
##   pieces. Each scene is worth SCENE_VALUE and counts double, on the middle
##   tile of its piece, and a tile holding a scene caps at 24. RATINGS gives
##   no value for a scene, so it is a small one. Player scenery cannot stand
##   inside the building (its clearance keeps 4 m over the rail), so it counts
##   as it does anywhere else.
## - The theme (9.5) is judged on the player's scenery alone, so the scenes,
##   which carry no theme, never take a theme away from a story ride.
@warning_ignore_start("integer_division")

const REGION: int = 3
const TILE_CAP: int = 1200
const SAME_FULL: int = 6
const TUNNEL_ROOF_M: int = 6
const WATER_REACH_M: int = 8
## Caps in hundredths (9.6).
const CAP_TRACKED: int = 150
const CAP_STORY: int = 200
const CAP_FLAT: int = 80
const THEMED_SHARE: int = 60
const THEMED_MIN: int = 10000
const STORY_RIDE: String = "story_ride"
## The story ride's scenes: as many as the art code has (story_scenes.gd
## ORDER), each needing a straight, level piece this long, worth this much
## scenery value, counted this many times, on a tile capped at this many
## hundredths.
const SCENE_COUNT: int = 5
const SCENE_NEED_M: float = 3.6
const SCENE_VALUE: int = 3
const INSIDE_FACTOR: int = 2
const TILE_CAP_INSIDE: int = 2400
const MINE_TRAIN: String = "mine_train"
const WATER_COASTER: String = "water_coaster"
## Seconds over which the monthly refresh is spread.
const MONTHLY_SPREAD_S: int = 60


## Every tick. At a second boundary, marks the rides whose bonus needs
## working out; on every tick, works out the dirty ones whose turn it is.
static func refresh(park: Park) -> void:
	var w: World = park.world
	var slot: int = park.clock.tick % SimClock.TICKS_PER_SECOND
	if slot == 0:
		var second: int = park.clock.tick % SimClock.TICKS_PER_MONTH / SimClock.TICKS_PER_SECOND
		for id: int in park.rides.ids:
			var r: Ride = park.rides.ride(id)
			if r.bonus_dirty:
				continue
			if second == id % MONTHLY_SPREAD_S:
				r.bonus_dirty = true
			elif r.bonus_rect.size.x > 0 and w.bonus_changed(r.bonus_rect):
				r.bonus_dirty = true
			elif r.track != null and r.track.version != r.bonus_track_version:
				r.bonus_dirty = true
		w.clear_bonus_changes()
	for id: int in park.rides.ids:
		if id % SimClock.TICKS_PER_SECOND != slot:
			continue
		var r: Ride = park.rides.ride(id)
		if r.bonus_dirty:
			var result: Dictionary = compute(park, r)
			r.bonus_dirty = false
			r.bonus_rect = result["rect"]
			r.bonus_track_version = r.track.version if r.track != null else -1
			r.bonus_parts = result["parts"]
			r.bonus_theme = result["theme"]
			r.front_theme = result["front_theme"]
			park.rides.set_bonus(r, int(result["total"]))


## {"total", "parts": [scenery, tunnel, water, theme], "theme", "rect",
## "front_theme"}. Pure.
static func compute(park: Park, r: Ride) -> Dictionary:
	var out: Dictionary = {"total": 0, "parts": PackedInt32Array([0, 0, 0, 0]), "theme": "", "rect": Rect2i(), "front_theme": ""}
	if r == null or r.def == null:
		return out
	var w: World = park.world
	var tiles: PackedInt32Array = ride_tiles(park, r)
	if tiles.is_empty():
		return out
	var rect: Rect2i = Rect2i()
	var region: PackedByteArray = region_mask(park, tiles)
	var lo: Vector2i = Vector2i(w.width, w.height)
	var hi: Vector2i = Vector2i(-1, -1)
	for key: int in tiles:
		lo = Vector2i(mini(lo.x, key % w.width), mini(lo.y, key / w.width))
		hi = Vector2i(maxi(hi.x, key % w.width), maxi(hi.y, key / w.width))
	rect = Rect2i(lo - Vector2i(REGION, REGION), hi - lo + Vector2i(2 * REGION + 1, 2 * REGION + 1)).intersection(Rect2i(0, 0, w.width, w.height))
	out["rect"] = rect
	var inside: PackedInt32Array = PackedInt32Array()
	if r.def.id == STORY_RIDE and r.track != null:
		inside = scene_tiles(park, r)
	var scenery: Dictionary = scenery_sum(park, region, rect, inside, _front_key(park, r, rect))
	out["front_theme"] = scenery["front_theme"]
	var s_total: int = int(scenery["total"])
	var n_ride: int = tiles.size()
	var parts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	# B_scenery = 1.2 x sat(d, 8), d = S / n_ride (S in hundredths).
	parts[0] = _sat_part(120, s_total, 800 * n_ride)
	if r.is_tracked():
		var n_tunnel: int = tunnel_tiles(park, r)
		if r.def.id == MINE_TRAIN:
			n_tunnel *= 2
		parts[1] = _sat_part(50, n_tunnel, 8)
	var n_water: int = water_tiles(park, r, tiles)
	var water: int = _sat_part(40, n_water, 10)
	if r.def.id == WATER_COASTER or r.def.category == "water":
		water *= 2
	parts[2] = water
	var theme: String = str(scenery["theme"])
	if theme != "":
		parts[3] = 30
		out["theme"] = theme
	var cap: int = CAP_FLAT
	if r.is_tracked():
		cap = CAP_STORY if r.def.id == STORY_RIDE else CAP_TRACKED
	out["parts"] = parts
	# Extras add to B before the cap (FEATURES F4).
	# Track effects (FEATURES F20) also go in before the cap.
	var effects: int = r.track.fx_bonus() if r.track != null else 0
	out["total"] = mini(cap, parts[0] + parts[1] + parts[2] + parts[3] + RideStore.extras_bonus(r) + effects)
	return out


## a x sat(x, k) in hundredths, rounded down: a x / (x + k).
static func _sat_part(a: int, x: int, k: int) -> int:
	if x <= 0 or k <= 0:
		return 0
	return a * x / (x + k)


## Tile indexes (y * width + x) that hold the ride (9.1), ascending.
static func ride_tiles(park: Park, r: Ride) -> PackedInt32Array:
	var w: World = park.world
	var seen: Dictionary[int, bool] = {}
	var out: PackedInt32Array = PackedInt32Array()
	var list: Array[Vector2i] = []
	if r.track != null:
		for seg: TrackSegment in r.track.segments:
			for box: Array in seg.boxes:
				list.append(Vector2i(int(box[0]), int(box[1])))
	else:
		list.append_array(r.tiles)
	list.append(r.entrance)
	list.append(r.exit)
	for t: Vector2i in list:
		if not w.in_map(t):
			continue
		var k: int = t.y * w.width + t.x
		if not seen.has(k):
			seen[k] = true
			out.append(k)
	out.sort()
	return out


## The region (9.2): 1 for every tile within 3 tiles of a ride tile, over
## the ride's rectangle grown by 3 and kept inside the map, row by row. Two
## sliding window passes, so the cost is the rectangle's area, not 49 per
## ride tile.
static func region_mask(park: Park, tiles: PackedInt32Array) -> PackedByteArray:
	var w: World = park.world
	var lo: Vector2i = Vector2i(w.width, w.height)
	var hi: Vector2i = Vector2i(-1, -1)
	for key: int in tiles:
		lo = Vector2i(mini(lo.x, key % w.width), mini(lo.y, key / w.width))
		hi = Vector2i(maxi(hi.x, key % w.width), maxi(hi.y, key / w.width))
	var rect: Rect2i = Rect2i(lo - Vector2i(REGION, REGION), hi - lo + Vector2i(2 * REGION + 1, 2 * REGION + 1)).intersection(Rect2i(0, 0, w.width, w.height))
	var rw: int = rect.size.x
	var rh: int = rect.size.y
	var base: PackedByteArray = PackedByteArray()
	base.resize(rw * rh)
	base.fill(0)
	for key: int in tiles:
		base[(key / w.width - rect.position.y) * rw + key % w.width - rect.position.x] = 1
	var across: PackedByteArray = base.duplicate()
	for y: int in rh:
		var row: int = y * rw
		var count: int = 0
		for x: int in range(0, mini(REGION, rw)):
			count += base[row + x]
		for x: int in rw:
			if x + REGION < rw:
				count += base[row + x + REGION]
			if x - REGION - 1 >= 0:
				count -= base[row + x - REGION - 1]
			across[row + x] = 1 if count > 0 else 0
	var out: PackedByteArray = across.duplicate()
	for x: int in rw:
		var count: int = 0
		for y: int in range(0, mini(REGION, rh)):
			count += across[y * rw + x]
		for y: int in rh:
			if y + REGION < rh:
				count += across[(y + REGION) * rw + x]
			if y - REGION - 1 >= 0:
				count -= across[(y - REGION - 1) * rw + x]
			out[y * rw + x] = 1 if count > 0 else 0
	return out


## The counted scenery in the region (9.2, 9.5): {"total" in hundredths,
## "theme": the theme holding 60% of S when S is 100 or more, else ""}.
## region is region_mask() over rect. inside holds the tile index of each
## story ride scene (scene_tiles), one entry a scene: each adds its doubled
## value to that tile, which caps at 24 instead of 12. The theme is judged
## on the player's scenery alone.
static func scenery_sum(park: Park, region: PackedByteArray, rect: Rect2i, inside: PackedInt32Array = PackedInt32Array(), front: int = -1) -> Dictionary:
	var w: World = park.world
	# Items whose center is in the region, in tile order then id order. An
	# item's center may sit one tile past its own chunk.
	var found: Array[PackedInt32Array] = []
	var c0: Vector2i = Vector2i(maxi(0, rect.position.x - 1) / World.CHUNK, maxi(0, rect.position.y - 1) / World.CHUNK)
	var c1: Vector2i = Vector2i((rect.end.x - 1) / World.CHUNK, (rect.end.y - 1) / World.CHUNK)
	for cy: int in range(c0.y, c1.y + 1):
		for cx: int in range(c0.x, c1.x + 1):
			for id: int in w.scenery_ids_in_chunk(Vector2i(cx, cy)):
				var item: Dictionary = w.scenery[id]
				var size: int = int(item["size"])
				var c: Vector2i = (item["tile"] as Vector2i) + Vector2i(size / 2, size / 2)
				if not rect.has_point(c):
					continue
				if region[(c.y - rect.position.y) * rect.size.x + c.x - rect.position.x] == 0:
					continue
				found.append(PackedInt32Array([c.y * w.width + c.x, id]))
	found.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var per_def: Dictionary[String, int] = {}
	var tile_total: Dictionary[int, int] = {}
	var tile_theme: Dictionary[int, Dictionary] = {}
	var tile_order: PackedInt32Array = PackedInt32Array()
	for pair: PackedInt32Array in found:
		var item: Dictionary = w.scenery[pair[1]]
		var def_id: String = str(item["def"])
		var value: int = int(item["value"]) * 100
		if w.is_wilted(pair[1]):
			value = value * 25 / 100
		var n: int = per_def.get(def_id, 0) + 1
		per_def[def_id] = n
		if n > SAME_FULL:
			value = value * 25 / 100
		if not tile_total.has(pair[0]):
			tile_order.append(pair[0])
			tile_total[pair[0]] = 0
			tile_theme[pair[0]] = {}
		tile_total[pair[0]] += value
		var def: SceneryDef = park.defs.scenery_item(def_id)
		if def != null and def.theme != "":
			var by: Dictionary = tile_theme[pair[0]]
			by[def.theme] = int(by.get(def.theme, 0)) + value
	if front >= 0 and not tile_total.has(front):
		tile_order.append(front)
		tile_total[front] = 0
		tile_theme[front] = {}
	var front_theme: String = _add_front(front, tile_order, tile_total, tile_theme)
	var total: int = 0
	var themes: Dictionary[String, int] = {}
	var theme_names: PackedStringArray = PackedStringArray()
	for k: int in tile_order:
		var raw: int = tile_total[k]
		var counted: int = mini(TILE_CAP, raw)
		total += counted
		# A capped tile shares its counted value among themes pro rata.
		var by: Dictionary = tile_theme[k]
		var names: Array = by.keys()
		names.sort()
		for name: Variant in names:
			var part: int = int(by[name]) * counted / maxi(1, raw)
			if not themes.has(str(name)):
				theme_names.append(str(name))
			themes[str(name)] = themes.get(str(name), 0) + part
	# The scenes: what each scene tile counts with them, less what it counted
	# without them.
	var scene_part: int = 0
	var scene_keys: PackedInt32Array = inside.duplicate()
	scene_keys.sort()
	var k_at: int = 0
	while k_at < scene_keys.size():
		var key: int = scene_keys[k_at]
		var extra: int = 0
		while k_at < scene_keys.size() and scene_keys[k_at] == key:
			extra += SCENE_VALUE * 100 * INSIDE_FACTOR
			k_at += 1
		var raw: int = tile_total.get(key, 0)
		scene_part += mini(TILE_CAP_INSIDE, raw + extra) - mini(TILE_CAP, raw)
	var theme: String = ""
	if total >= THEMED_MIN:
		theme_names.sort()
		for name: String in theme_names:
			if themes[name] * 100 >= total * THEMED_SHARE:
				theme = name
				break
	return {"total": total + scene_part, "theme": theme, "front_theme": front_theme}


## The tile key of a themed station's middle tile (FEATURES F27) when it is
## in the bonus region, else -1. Pure.
static func _front_key(park: Park, r: Ride, rect: Rect2i) -> int:
	var t: Vector2i = RideStore.station_front_tile(r)
	if t.x < 0 or not rect.has_point(t):
		return -1
	return t.y * park.world.width + t.x


## A themed station (FEATURES F27) counts as scenery of value
## RideStore.STATION_FRONT_VALUE on the tile with key front, tagged with the
## theme of most value among the items near it (the first by name on a tie),
## or none. Adds it to the tile tables, which already hold the tile, and
## returns that theme. Pure but for the tables it is given.
static func _add_front(front: int, tile_order: PackedInt32Array, tile_total: Dictionary[int, int], tile_theme: Dictionary[int, Dictionary]) -> String:
	if front < 0:
		return ""
	var sums: Dictionary[String, int] = {}
	var names: PackedStringArray = PackedStringArray()
	for k: int in tile_order:
		var by: Dictionary = tile_theme[k]
		var keys: Array = by.keys()
		keys.sort()
		for name: Variant in keys:
			if not sums.has(str(name)):
				names.append(str(name))
				sums[str(name)] = 0
			sums[str(name)] += int(by[name])
	names.sort()
	var best: String = ""
	for name: String in names:
		if best == "" or sums[name] > sums[best]:
			best = name
	var value: int = RideStore.STATION_FRONT_VALUE * 100
	tile_total[front] += value
	if best != "":
		var on_tile: Dictionary = tile_theme[front]
		on_tile[best] = int(on_tile.get(best, 0)) + value
	return best


## The pieces of a story ride that hold a scene, as indexes into its track's
## segments, in track order: of the straight, level pieces at least
## SCENE_NEED_M long that are not a station or a lift, the first SCENE_COUNT
## when there are that many or fewer, else SCENE_COUNT spread evenly from the
## first to the last. The same pieces story_scenes.gd draws on. Pure.
static func scene_pieces(track: TrackRide) -> PackedInt32Array:
	var spots: PackedInt32Array = PackedInt32Array()
	var out: PackedInt32Array = PackedInt32Array()
	if track == null:
		return out
	for i: int in track.segments.size():
		var seg: TrackSegment = track.segments[i]
		if seg.flags & (TrackSegment.FLAG_STATION | TrackSegment.FLAG_LIFT):
			continue
		if seg.dir_in != seg.dir_out or seg.slope_in != 0 or seg.slope_out != 0 or seg.z_in != seg.z_out:
			continue
		if seg.bank_in != 0 or seg.bank_out != 0 or seg.length < SCENE_NEED_M:
			continue
		spots.append(i)
	var n: int = mini(spots.size(), SCENE_COUNT)
	for k: int in n:
		var at: int = k
		if n != spots.size():
			# Rounded half up, as roundi() does for these positive numbers.
			var den: int = maxi(n - 1, 1)
			at = (2 * k * (spots.size() - 1) + den) / (2 * den)
		out.append(spots[at])
	return out


## The tile index (y * width + x) of each story ride scene: the middle tile
## of its piece. Pure.
static func scene_tiles(park: Park, r: Ride) -> PackedInt32Array:
	var w: World = park.world
	var out: PackedInt32Array = PackedInt32Array()
	if r == null or r.track == null:
		return out
	for i: int in scene_pieces(r.track):
		var boxes: Array = r.track.segments[i].boxes
		if boxes.is_empty():
			continue
		var box: Array = boxes[boxes.size() / 2]
		var t: Vector2i = Vector2i(int(box[0]), int(box[1]))
		if w.in_map(t):
			out.append(t.y * w.width + t.x)
	return out


## Ride tiles where the track is under the ground, or where a roof stands
## above the rail within 6 m (9.3), or under a light tunnel effect (FEATURES
## F20). Each tile counts once.
static func tunnel_tiles(park: Park, r: Ride) -> int:
	var w: World = park.world
	var rings: Dictionary[int, bool] = {}
	for t: Vector2i in r.track.fx_ring_tiles():
		if w.in_map(t):
			rings[t.y * w.width + t.x] = true
	var low_rail: Dictionary[int, int] = {}
	var order: PackedInt32Array = PackedInt32Array()
	for seg: TrackSegment in r.track.segments:
		for box: Array in seg.boxes:
			var t: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not w.in_map(t):
				continue
			var k: int = t.y * w.width + t.x
			var rail: int = int(box[4])
			if not low_rail.has(k):
				order.append(k)
				low_rail[k] = rail
			else:
				low_rail[k] = mini(low_rail[k], rail)
	var n: int = 0
	for k: int in order:
		var t: Vector2i = Vector2i(k % w.width, k / w.width)
		var rail: int = low_rail[k]
		if rings.has(k) or rail < w.tile_low(t) or _roof_over(park, t, rail):
			n += 1
	return n


static func _roof_over(park: Park, t: Vector2i, rail: int) -> bool:
	var boxes: PackedInt32Array = park.world.scenery_boxes_at(t)
	var i: int = 0
	while i < boxes.size():
		var from: int = boxes[i + 1]
		var id: int = boxes[i]
		i += 2
		if from <= rail or from > rail + TUNNEL_ROOF_M:
			continue
		var item: Dictionary = park.world.scenery_item(id)
		var def: SceneryDef = park.defs.scenery_item(str(item.get("def", "")))
		if def != null and str(def.model_params.get("piece", "")) == "roof":
			return true
	return false


## True when any tile of the 3 by 3 around (x, y) has a water level set.
static func _water_around(w: World, x: int, y: int) -> bool:
	for v: int in range(maxi(0, y - 1), mini(w.height, y + 2)):
		var row: int = v * w.width
		for u: int in range(maxi(0, x - 1), mini(w.width, x + 2)):
			if w.water[row + u] != 0:
				return true
	return false


## Ride tiles above ground, within 1 tile of terrain water, and at most 8 m
## above that water (9.4).
static func water_tiles(park: Park, r: Ride, tiles: PackedInt32Array) -> int:
	var w: World = park.world
	var heights: Dictionary[int, int] = {}
	var heights_read: bool = false
	var n: int = 0
	for k: int in tiles:
		var t: Vector2i = Vector2i(k % w.width, k / w.width)
		# Most ride tiles have no water at all in the 3 by 3 around them, and
		# the check below counts only a neighbor with water.
		if not _water_around(w, t.x, t.y):
			continue
		if w.water[k] > 0 and w.is_water(t):
			continue
		# The rail heights, read once and only when a tile is near water.
		if not heights_read and r.track != null:
			heights_read = true
			for seg: TrackSegment in r.track.segments:
				for box: Array in seg.boxes:
					var key: int = int(box[1]) * w.width + int(box[0])
					heights[key] = mini(int(heights.get(key, 1 << 20)), int(box[4]))
		var h: int = int(heights.get(k, r.base_z if r.track == null else w.tile_low(t)))
		if h < w.tile_low(t):
			continue
		# A neighbor that is water (its level above its lowest corner) at most
		# WATER_REACH_M below the ride.
		var near: bool = false
		for v: int in range(maxi(0, t.y - 1), mini(w.height, t.y + 2)):
			for u: int in range(maxi(0, t.x - 1), mini(w.width, t.x + 2)):
				var level: int = w.water[v * w.width + u]
				if level != 0 and level > w.tile_low(Vector2i(u, v)) and h - level <= WATER_REACH_M:
					near = true
					break
			if near:
				break
		if near:
			n += 1
	return n
