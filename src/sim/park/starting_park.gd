# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StartingPark
extends RefCounted
## The park that is already there when the player takes over (SCENARIOS 1.1,
## 26; DESIGN 4.3 step 2), from the scenario's "existing" object.
##
## Everything is placed with the real commands and rules, so a starting park
## that breaks a rule (land not owned, a ride that does not fit, a queue that
## does not reach its entrance, a coaster that fails its test) shows up as a
## line in the returned list, which a test checks for every scenario file.
## Money is switched off while it is placed: nothing is charged, nothing is
## booked in the ledger, and the commands are not left in the command log.
## What is placed counts in park value at its list cost (DESIGN 13.7) and is
## marked as the scenario's, so a demolish refunds a quarter (ECONOMY 2.6).
##
## Keys, all optional (SCENARIOS 26 has a worked example):
## - rides: [{def, x, y, rot, entrance: [x, y, dir], exit: [x, y, dir],
##   state: "open" | "closed" | "broken", age_months, condition, price_factor,
##   name}]. price_factor is a percent of the fair price, set at the start.
## - coasters: [{def, layout, x, y, z, dir, station_length, pieces, close,
##   trains, cars, entrance, exit, state ("open", "closed", "broken" or
##   "untested"), age_months, condition, price_factor, name, excitement,
##   intensity, nausea}]. pieces is the named layout: catalog piece ids built
##   forward from the station, each "id", "id:modifier" or
##   "id:brake:speed" (speed in tenths of m/s), or {piece, modifier,
##   brake_speed}. close true finishes the circuit with the closing search.
##   Every state but "untested" runs the test lap at the start. excitement,
##   intensity and nausea are the targets a data test checks within 0.30.
##   Also, from the scenario editor: back (pieces built backward from the
##   station, after pieces), lift, launch and drive (speeds in tenths of
##   m/s), settings and price as for rides.
## - Rides and coasters may hold settings: {key: value} for the ride_set
##   keys in SETTING_KEYS, set before the test, and price: an amount in
##   cents instead of price_factor.
## - stalls: [{def, x, y, rot, open (default true), price_factor, price}].
## - paths: [{tiles, kind ("path" or "queue"), style}]. Each entry is one
##   stroke, linked in order. A tile is [x, y] on the ground, or [x, y, z,
##   slope] (slope -1 flat, else the direction it rises toward) for elevated
##   paths and bridges.
## - items: [{x, y, z, edge, def, broken}]. z picks the path piece on a tile
##   with more than one; it may be left out otherwise.
## - scenery: [{def, x, y, rot, side}]. side (0 north, 1 east, 2 south,
##   3 west) puts a wall, fence or hedge (an edge piece, DESIGN 18.1a) on
##   that side of its tile, on top of any piece already there. Without it an
##   edge piece stands on the side its rot faces, as before.
## - staff: [{kind, level, zone: [[x0, y0, x1, y1], ...] in tiles, duties:
##   [names that are on]}]. A zone covers every 4 by 4 cell the tiles touch.
## - litter: {count, seed}: count pieces of litter dropped one at a time on
##   path and queue tiles chosen with the seed.
## - fee_factor: the entrance fee as a percent of the fair entrance value at
##   the start, rounded down to $0.50 (ScenarioState).
## Order of placing: rides, coasters, paths, items, stalls, scenery, staff,
## then tests, ages, prices, opening and breakdowns, then litter.

## Far ceiling on a price or fee factor, in percent.
const MAX_FACTOR: int = 1000
## Ground paint names, by World.paint value.
const PAINTS: PackedStringArray = ["grass", "short_grass", "sand", "dirt", "rock"]
const RIDE_STATES: PackedStringArray = ["open", "closed", "broken"]
const COASTER_STATES: PackedStringArray = ["open", "closed", "broken", "untested"]
const PATH_KINDS: PackedStringArray = ["path", "queue"]
## A test lap that has not ended after this many ticks (10 game minutes)
## counts as failed.
const TEST_TICKS: int = 12000
## Far ceilings on list sizes.
const MAX_RIDES: int = 256
const MAX_PIECES: int = 2000
const MAX_STROKES: int = 2048
const MAX_TILES: int = 8192
const MAX_ITEMS: int = 8192
const MAX_STAFF: int = 512
const MAX_LITTER: int = 1000000
const MAX_START_GUESTS: int = 2000
const KEYS: PackedStringArray = ["rides", "coasters", "stalls", "paths", "links", "items", "scenery", "staff", "litter", "fee_factor", "guests"]
## Ride settings a starting ride may set, in the order they are set.
const SETTING_KEYS: PackedStringArray = ["duration_s", "power", "laps", "min_wait_s", "max_wait_s", "load_rule", "inspect_days", "boats"]
const MAX_SETTING: int = 100000
const MAX_SPEED: int = 10000


## One rectangle [x0, y0, x1, y1] or a list of them, as int arrays. Bad
## entries are skipped. Pure.
static func rects(value: Variant) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var one: Variant = SimRead.ints(value, 0, World.MAX_SIZE, 4)
	if one != null and (one as PackedInt32Array).size() == 4:
		out.append(one)
		return out
	if not (value is Array) or (value as Array).size() > 256:
		return out
	for item: Variant in value:
		var r: Variant = SimRead.ints(item, 0, World.MAX_SIZE, 4)
		if r != null and (r as PackedInt32Array).size() == 4:
			out.append(r)
	return out


## Ground paint: [{"paint": name, and a shape (MapShapes): "area": [x0, y0,
## x1, y1], "ellipse" or "line", with "wander" and "seed"}], in order. map
## gives the map's seed.
static func paint(w: World, list: Array, map: Dictionary = {}) -> void:
	for item: Variant in list:
		if not (item is Dictionary):
			continue
		var value: int = PAINTS.find(SimRead.text_at(item, "paint", ""))
		var shape: Dictionary = MapShapes.read(item, map)
		if value < 0 or int(shape["kind"]) == MapShapes.Kind.NONE:
			continue
		var mask: PackedByteArray = MapShapes.tile_mask(shape, w.width, w.height)
		for i: int in mask.size():
			if mask[i] == 1:
				w.paint[i] = value
				w.mark_dirty(World.LAYER_TERRAIN, Vector2i(i % w.width, i / w.width))


## The kinds of a scatter entry as [def id, weight] pairs: "def" alone is one
## kind of weight 1, else "mix": [[def, weight], ...]. Bad pairs are
## skipped. Pure.
static func scatter_mix(entry: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	if entry.get("def") is String:
		out.append([entry["def"], 1])
		return out
	var mix: Variant = entry.get("mix")
	if not (mix is Array) or (mix as Array).size() > MAX_MIX:
		return out
	for pair: Variant in mix:
		if pair is Array and (pair as Array).size() == 2 and pair[0] is String and SimRead.is_int_in(pair[1], 1, MAX_WEIGHT):
			out.append([pair[0], int(pair[1])])
	return out


# Validation (the loader) ------------------------------------------------------

## What is wrong with the shape of an "existing" object, one line each.
## Types and ranges only; whether it fits the map is found by placing it.
static func problems(existing: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var keys: Array = existing.keys()
	keys.sort()
	for key: Variant in keys:
		if not (key is String) or not KEYS.has(key):
			out.append("unknown key %s" % str(key))
	var gate: Array = [0, World.MAX_SIZE]
	var age: Array = [0, Ride.MAX_AGE_START]
	_list(existing, "rides", MAX_RIDES, {"def": "", "x": gate, "y": gate, "rot": [0, 3], "entrance": "skip",
		"exit": "skip", "state": RIDE_STATES, "age_months": age, "condition": [0, 100],
		"price_factor": [0, MAX_FACTOR], "name": [], "settings": "skip", "price": [0, RideArea.RIDE_PRICE_MAX]}, ["def", "x", "y"], out)
	_list(existing, "coasters", MAX_RIDES, {"def": "", "layout": "", "x": gate, "y": gate, "z": [0, World.MAX_HEIGHT],
		"dir": [0, 3], "station_length": [1, 64], "pieces": "skip", "close": true, "trains": [1, 32], "cars": [1, 64],
		"entrance": "skip", "exit": "skip", "state": COASTER_STATES, "age_months": age, "condition": [0, 100],
		"price_factor": [0, MAX_FACTOR], "name": [], "excitement": [0, 5000], "intensity": [0, 5000],
		"nausea": [0, 5000], "back": "skip", "loose": "skip", "lift": [0, MAX_SPEED], "launch": [0, MAX_SPEED], "drive": [0, MAX_SPEED],
		"settings": "skip", "price": [0, RideArea.RIDE_PRICE_MAX]}, ["def", "x", "y", "dir", "pieces"], out)
	_list(existing, "stalls", MAX_RIDES * 2, {"def": "", "x": gate, "y": gate, "rot": [0, 3], "open": true,
		"price_factor": [0, MAX_FACTOR], "price": [0, RideArea.RIDE_PRICE_MAX]}, ["def", "x", "y"], out)
	_list(existing, "paths", MAX_STROKES, {"tiles": "skip", "kind": PATH_KINDS, "style": []}, ["tiles"], out)
	_list(existing, "items", MAX_ITEMS, {"x": gate, "y": gate, "z": [0, World.MAX_HEIGHT], "edge": [0, 3],
		"def": "", "broken": true}, ["x", "y", "edge", "def"], out)
	_list(existing, "scenery", MAX_ITEMS, {"def": "", "x": gate, "y": gate, "rot": [0, 3], "side": [0, 3]}, ["def", "x", "y"], out)
	_list(existing, "staff", MAX_STAFF, {"kind": StaffStore.KINDS, "level": [1, 3], "zone": "skip", "duties": "skip"},
		["kind"], out)
	if existing.has("links"):
		var links: Variant = existing["links"]
		var ok: bool = links is Array and (links as Array).size() <= MAX_STROKES
		if ok:
			for pair: Variant in links:
				ok = ok and _link_pair(pair).size() == 2
		if not ok:
			out.append("links must be a list of at most %d pairs [[x, y, z], [x, y, z]]" % MAX_STROKES)
	# The keys the general check skipped.
	for which: String in ["rides", "coasters"]:
		var list: Array = existing.get(which, []) if existing.get(which) is Array else []
		for i: int in list.size():
			if not (list[i] is Dictionary):
				continue
			var d: Dictionary = list[i]
			for gate_key: String in ["entrance", "exit"]:
				if d.has(gate_key) and _gate(d[gate_key]) == null:
					out.append("%s[%d]: %s must be [x, y, dir]" % [which, i, gate_key])
			if d.has("settings"):
				var problem: String = _settings_problem(d["settings"])
				if problem != "":
					out.append("%s[%d]: settings %s" % [which, i, problem])
			if which == "coasters":
				var pieces: Variant = d.get("pieces")
				var back: Variant = d.get("back", [])
				var loose: Variant = d.get("loose", [])
				# No pieces at all is a station alone, which places with a line
				# saying the circuit is not closed (a draft from the editor may
				# hold one, or a track with a gap and its loose stretch).
				var some: bool = pieces is Array and back is Array and loose is Array
				if not some or (pieces as Array).size() > MAX_PIECES or (back as Array).size() > MAX_PIECES or (loose as Array).size() > MAX_PIECES:
					out.append("coasters[%d]: pieces must be a list of at most %d pieces" % [i, MAX_PIECES])
				else:
					for list_key: String in ["pieces", "back", "loose"]:
						var list_value: Array = d.get(list_key, [])
						for j: int in list_value.size():
							if _piece(list_value[j]).is_empty():
								out.append("coasters[%d]: %s[%d] must be \"id\", \"id:modifier\", \"id:brake:speed\" or {piece, modifier, brake_speed}" % [i, list_key, j])
								break
	var strokes: Array = existing.get("paths", []) if existing.get("paths") is Array else []
	for i: int in strokes.size():
		if not (strokes[i] is Dictionary):
			continue
		var tiles: Variant = (strokes[i] as Dictionary).get("tiles")
		if not (tiles is Array) or (tiles as Array).is_empty() or (tiles as Array).size() > MAX_TILES:
			out.append("paths[%d]: tiles must be a list of 1 to %d tiles" % [i, MAX_TILES])
			continue
		for j: int in (tiles as Array).size():
			if _path_tile(tiles[j]).is_empty():
				out.append("paths[%d]: tiles[%d] must be [x, y] or [x, y, z, slope]" % [i, j])
				break
	var team: Array = existing.get("staff", []) if existing.get("staff") is Array else []
	for i: int in team.size():
		if not (team[i] is Dictionary):
			continue
		var d: Dictionary = team[i]
		if d.has("zone") and not _rects_ok(d["zone"]):
			out.append("staff[%d]: zone must be a list of [x0, y0, x1, y1]" % i)
		if d.has("duties"):
			var names: Variant = SimRead.strings(d["duties"], StaffStore.DUTIES.size())
			var bad: bool = names == null
			if not bad:
				for name: String in names:
					bad = bad or not StaffStore.DUTIES.has(name)
			if bad:
				out.append("staff[%d]: duties must be a list of %s" % [i, ", ".join(StaffStore.DUTIES)])
	if existing.has("litter"):
		if not (existing["litter"] is Dictionary):
			out.append("litter must be {count, seed}")
		else:
			var problem: String = Objectives.keys_problem(existing["litter"], {"count": [0, MAX_LITTER], "seed": [0, 2147483647]}, ["count"])
			if problem != "":
				out.append("litter: " + problem)
	if existing.has("guests"):
		if not (existing["guests"] is Dictionary):
			out.append("guests must be {count, lost, seed}")
		else:
			var trouble: String = Objectives.keys_problem(existing["guests"], {"count": [0, MAX_START_GUESTS], "lost": [0, 100], "seed": [0, 2147483647]}, ["count"])
			if trouble != "":
				out.append("guests: " + trouble)
	if existing.has("fee_factor") and not SimRead.is_int_in(existing["fee_factor"], 1, MAX_FACTOR):
		out.append("fee_factor must be a whole number from 1 to %d" % MAX_FACTOR)
	return out


## What is wrong with the sides of edge pieces (DESIGN 18.1a), one line
## each, which needs the definitions: a "side" on a starting scenery entry,
## a scatter entry or a drawn map entry whose item is no wall, fence or
## hedge (a mix needs one among its kinds). shipped true is for the files
## in data/: there a scatter entry with an edge def, alone or in a mix, must
## give its side, so nothing zigzags. A player's scenario made before sides still loads. Pure.
static func side_problems(existing: Dictionary, map: Dictionary, library: DefLibrary, shipped: bool) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var scenery: Array = existing.get("scenery", []) if existing.get("scenery") is Array else []
	for i: int in scenery.size():
		var d: Variant = scenery[i]
		if d is Dictionary and (d as Dictionary).has("side") and not _edge_id(library, (d as Dictionary).get("def")):
			out.append("existing scenery[%d]: side is only for walls, fences and hedges" % i)
	var scatter: Array = map.get("scatter", []) if map.get("scatter") is Array else []
	for i: int in scatter.size():
		if not (scatter[i] is Dictionary):
			continue
		var d: Dictionary = scatter[i]
		var any_edge: bool = false
		for pair: Array in scatter_mix(d):
			any_edge = any_edge or _edge_id(library, pair[0])
		if d.has("side") and not any_edge:
			out.append("map scatter[%d]: side is only for walls, fences and hedges" % i)
		elif shipped and not d.has("side") and any_edge:
			out.append("map scatter[%d]: a wall, fence or hedge needs a side (0 north, 1 east, 2 south, 3 west)" % i)
	var chunks: Array = map.get("scenery", []) if map.get("scenery") is Array else []
	for i: int in mini(chunks.size(), MAX_CHUNKS):
		if not (chunks[i] is Array):
			continue
		for item: Variant in chunks[i]:
			var s: Array = map_scenery(item)
			if not s.is_empty() and int(s[6]) >= 0 and not _edge_id(library, s[0]):
				out.append("map scenery[%d]: side is only for walls, fences and hedges, not %s" % [i, str(s[0])])
				break
	return out


## True when id names an edge piece def in the library.
static func _edge_id(library: DefLibrary, id: Variant) -> bool:
	return id is String and WorldArea.is_edge_def(library.scenery_item(id))


## What is wrong with the map keys this file reads: owned and paint.
static func map_problems(map: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if map.has("owned"):
		if not _rects_ok(map["owned"]):
			out.append("map owned must be [x0, y0, x1, y1] or a list of them")
	if map.has("paint"):
		if not (map["paint"] is Array):
			out.append("map paint must be a list")
		else:
			for i: int in (map["paint"] as Array).size():
				var item: Variant = map["paint"][i]
				var problem: String = "must be an object" if not (item is Dictionary) else \
					_shaped_problem(item, {"paint": PAINTS}, ["paint"])
				if problem != "":
					out.append("map paint[%d]: %s" % [i, problem])
	return out


## What is wrong with an entry that has a shape (MapShapes): its own keys by
## rules, then the shape keys, wander and seed. "" when good.
static func _shaped_problem(item: Dictionary, rules: Dictionary, needed: Array) -> String:
	var all: Dictionary = rules.duplicate()
	for key: String in ["area", "ellipse", "line", "wander", "seed"]:
		all[key] = "skip"
	var problem: String = Objectives.keys_problem(item, all, PackedStringArray(needed))
	return problem if problem != "" else MapShapes.shape_problem(item)


## What is wrong with the kinds of a scatter entry: "def" or "mix", not both,
## and every pair [def, weight] with a weight from 1 to MAX_WEIGHT.
static func _mix_problem(item: Dictionary) -> String:
	if item.has("def") == item.has("mix"):
		return "needs def or mix, not both"
	if not item.has("mix"):
		return ""
	var mix: Variant = item["mix"]
	if not (mix is Array) or (mix as Array).is_empty() or (mix as Array).size() > MAX_MIX:
		return "mix must be a list of 1 to %d pairs" % MAX_MIX
	if scatter_mix(item).size() != (mix as Array).size():
		return "mix must hold [def, weight] pairs with weights from 1 to %d" % MAX_WEIGHT
	for pair: Array in scatter_mix(item):
		if not Objectives._good_id(str(pair[0])):
			return "mix must name definition ids"
	return ""


static func _list(existing: Dictionary, key: String, most: int, rules: Dictionary, needed: Array, out: PackedStringArray) -> void:
	if not existing.has(key):
		return
	var value: Variant = existing[key]
	if not (value is Array) or (value as Array).size() > most:
		out.append("%s must be a list of at most %d" % [key, most])
		return
	for i: int in (value as Array).size():
		if not (value[i] is Dictionary):
			out.append("%s[%d] must be an object" % [key, i])
			continue
		var problem: String = Objectives.keys_problem(value[i], rules, PackedStringArray(needed))
		if problem != "":
			out.append("%s[%d]: %s" % [key, i, problem])


## True for one rectangle [x0, y0, x1, y1] or a non-empty list of them,
## each with x0 <= x1 and y0 <= y1.
static func _rects_ok(value: Variant) -> bool:
	if not (value is Array) or (value as Array).is_empty():
		return false
	var list: Array[PackedInt32Array] = rects(value)
	var one: bool = SimRead.ints(value, 0, World.MAX_SIZE, 4) != null and (value as Array).size() == 4 and not (value[0] is Array)
	if not one and list.size() != (value as Array).size():
		return false
	for r: PackedInt32Array in list:
		if r[0] > r[2] or r[1] > r[3]:
			return false
	return true


## [x, y, dir] as a Vector3i, or null.
static func _gate(value: Variant) -> Variant:
	var g: Variant = SimRead.ints(value, 0, World.MAX_SIZE, 3)
	if g == null or (g as PackedInt32Array).size() != 3 or g[2] > 3:
		return null
	return Vector3i(g[0], g[1], g[2])


## A layout piece as [id, modifier, brake speed], or [] when malformed.
## Saved track designs use the same notation (TrackDesign).
static func layout_piece(value: Variant) -> Array:
	return _piece(value)


## A piece in the layout notation that layout_piece() reads back: "id",
## "id:modifier", or "id:brake:speed" for brakes and block brakes.
static func layout_text(id: String, modifier: String, brake_speed: int) -> String:
	if modifier == "brake" or modifier == "block":
		return "%s:%s:%d" % [id, modifier, brake_speed]
	if modifier != "":
		return "%s:%s" % [id, modifier]
	return id


## A layout piece as [id, modifier, brake speed], or [] when malformed.
static func _piece(value: Variant) -> Array:
	var id: String = ""
	var modifier: String = ""
	var speed: int = 0
	if value is String:
		var parts: PackedStringArray = (value as String).split(":")
		if parts.size() > 3:
			return []
		id = parts[0]
		modifier = parts[1] if parts.size() > 1 else ""
		if parts.size() > 2:
			if not parts[2].is_valid_int():
				return []
			speed = parts[2].to_int()
	elif value is Dictionary:
		if Objectives.keys_problem(value, {"piece": "", "modifier": [], "brake_speed": [0, TrackArea.MAX_BRAKE]}, ["piece"]) != "":
			return []
		id = str(value["piece"])
		modifier = str(value.get("modifier", ""))
		speed = int(value.get("brake_speed", 0))
	else:
		return []
	if not Objectives._good_id(id) or not TrackArea.MODIFIERS.has(modifier) or speed < 0 or speed > TrackArea.MAX_BRAKE:
		return []
	return [id, modifier, speed]


## A path tile as [x, y] (on the ground) or [x, y, z, slope], or [] when
## malformed.
static func _path_tile(value: Variant) -> Array:
	if not (value is Array):
		return []
	var a: Array = value
	if a.size() == 2 and SimRead.is_int_in(a[0], 0, World.MAX_SIZE) and SimRead.is_int_in(a[1], 0, World.MAX_SIZE):
		return [int(a[0]), int(a[1])]
	if a.size() == 4 and SimRead.is_int_in(a[0], 0, World.MAX_SIZE) and SimRead.is_int_in(a[1], 0, World.MAX_SIZE) \
			and SimRead.is_int_in(a[2], 0, World.MAX_HEIGHT) and SimRead.is_int_in(a[3], -1, 3):
		return [int(a[0]), int(a[1]), int(a[2]), int(a[3])]
	return []


# Placing ------------------------------------------------------------------------

## Places the starting park. Returns what went wrong, one line each. Called
## once by ScenarioState.start() on a new park, after the subsystems start.
static func place(park: Park, existing: Dictionary) -> PackedStringArray:
	return place_all(park, existing)["errors"]


## place(), and which entry made which ride and stall: {"errors":
## PackedStringArray, "rides": [[ride id, entry], ...], "stalls": [[stall
## id, entry], ...]}, in placing order.
static func place_all(park: Park, existing: Dictionary) -> Dictionary:
	var errors: PackedStringArray = PackedStringArray()
	var out: Dictionary = {"errors": errors, "rides": [], "stalls": []}
	if existing.is_empty():
		return out
	var money_was: bool = park.finance.enabled
	var log_size: int = park.command_log.size()
	var log_was_full: bool = park.log_full
	var earlier: Array[Dictionary] = park.events.drain()
	park.finance.enabled = false
	var rides: Array[Dictionary] = []
	_place_rides(park, SimRead.array_at(existing, "rides", MAX_RIDES), rides, errors)
	_place_coasters(park, SimRead.array_at(existing, "coasters", MAX_RIDES), rides, errors)
	_place_paths(park, SimRead.array_at(existing, "paths", MAX_STROKES), errors)
	_place_links(park, SimRead.array_at(existing, "links", MAX_STROKES), errors)
	_place_items(park, SimRead.array_at(existing, "items", MAX_ITEMS), errors)
	_place_stalls(park, SimRead.array_at(existing, "stalls", MAX_RIDES * 2), errors, out["stalls"])
	# The scenario's own scenery may be of a theme still in research (15.3).
	park.research.opening = true
	_place_scenery(park, SimRead.array_at(existing, "scenery", MAX_ITEMS), errors)
	park.research.opening = false
	_place_staff(park, SimRead.array_at(existing, "staff", MAX_STAFF), errors)
	for entry: Dictionary in rides:
		_finish_ride(park, entry, errors)
	_drop_litter(park, SimRead.dict_at(existing, "litter"))
	park.finance.enabled = money_was
	park.services.mark_dirty()
	park.command_log.resize(log_size)
	park.log_full = log_was_full
	park.events.drain()
	for e: Dictionary in earlier:
		park.events.push(str(e["kind"]), e["data"])
	for entry: Dictionary in rides:
		(out["rides"] as Array).append([int(entry["ride"]), entry["data"]])
	out["errors"] = errors
	return out


## Runs one command now. On a refusal adds a line naming the object, the
## command, the error and the tile, and returns the result.
static func _run(park: Park, command: Dictionary, where: String, errors: PackedStringArray) -> CommandResult:
	var result: CommandResult = park.execute(command)
	if not result.ok:
		var at: String = ""
		if result.data.has("tile"):
			at = " at %s" % str(result.data["tile"])
		elif result.data.has("tiles") and result.data["tiles"] is Array and not (result.data["tiles"] as Array).is_empty():
			var first: Variant = (result.data["tiles"] as Array)[0]
			if first is Dictionary:
				at = " at %s (%s)" % [str((first as Dictionary).get("tile", "")), str((first as Dictionary).get("error", ""))]
		errors.append("%s: %s refused: %s%s" % [where, str(command.get("type", "")), result.error, at])
	return result


static func _place_rides(park: Park, list: Array, rides: Array[Dictionary], errors: PackedStringArray) -> void:
	for i: int in list.size():
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var where: String = "rides[%d] (%s)" % [i, SimRead.text_at(d, "def", "")]
		var placed: CommandResult = _run(park, RideArea.ride_place(SimRead.text_at(d, "def", ""),
			SimRead.int_at(d, "x", 0, World.MAX_SIZE, 0), SimRead.int_at(d, "y", 0, World.MAX_SIZE, 0),
			SimRead.int_at(d, "rot", 0, 3, 0)), where, errors)
		if not placed.ok:
			continue
		var r: Ride = park.rides.ride(int(placed.data.get("id", 0)))
		_settings(park, r, d, where, errors)
		_gates(park, r, d, where, errors)
		rides.append({"ride": r.id, "data": d, "where": where, "tracked": false})


static func _place_coasters(park: Park, list: Array, rides: Array[Dictionary], errors: PackedStringArray) -> void:
	for i: int in list.size():
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var where: String = "coasters[%d] (%s)" % [i, SimRead.text_at(d, "layout", SimRead.text_at(d, "def", ""))]
		var tile: Vector2i = Vector2i(SimRead.int_at(d, "x", 0, World.MAX_SIZE, 0), SimRead.int_at(d, "y", 0, World.MAX_SIZE, 0))
		var z: int = SimRead.int_at(d, "z", 0, World.MAX_HEIGHT, park.world.tile_low(tile) if park.world.in_map(tile) else 0)
		var started: CommandResult = _run(park, TrackArea.track_start(SimRead.text_at(d, "def", ""), tile.x, tile.y, z,
			SimRead.int_at(d, "dir", 0, 3, 0), SimRead.int_at(d, "station_length", 1, 64, 6)), where, errors)
		if not started.ok:
			continue
		var id: int = int(started.data.get("id", 0))
		var built: bool = true
		var pieces: Array = SimRead.array_at(d, "pieces", MAX_PIECES)
		for j: int in pieces.size():
			var p: Array = _piece(pieces[j])
			if p.is_empty() or not _run(park, TrackArea.track_build(id, true, str(p[0]), str(p[1]), int(p[2])), "%s piece %d (%s)" % [where, j, str(pieces[j])], errors).ok:
				built = false
				break
		var back: Array = SimRead.array_at(d, "back", MAX_PIECES)
		for j: int in back.size():
			if not built:
				break
			var p: Array = _piece(back[j])
			if p.is_empty() or not _run(park, TrackArea.track_build(id, false, str(p[0]), str(p[1]), int(p[2])), "%s back piece %d (%s)" % [where, j, str(back[j])], errors).ok:
				built = false
		# The loose stretch beyond a gap, in ride order. Each piece goes right
		# before the ones already there, so the last one goes first. TrackArea
		# puts a loose piece back only as an undo step, which it is here: the
		# draft held it.
		var loose: Array = SimRead.array_at(d, "loose", MAX_PIECES)
		for j: int in range(loose.size() - 1, -1, -1):
			if not built:
				break
			var p: Array = _piece(loose[j])
			var cmd: Dictionary = TrackArea.track_build(id, false, str(p[0]), str(p[1]), int(p[2])) if not p.is_empty() else {}
			cmd["loose"] = true
			cmd["undo"] = true
			if p.is_empty() or not _run(park, cmd, "%s loose piece %d (%s)" % [where, j, str(loose[j])], errors).ok:
				built = false
		var r: Ride = park.rides.ride(id)
		if built and SimRead.bool_at(d, "close", false) and not r.track.is_circuit_complete():
			var route: Dictionary = TrackBuilder.close_circuit(park, id)
			if route.is_empty():
				errors.append("%s: the closing search found no way into the station" % where)
			else:
				_run(park, route, where, errors)
		if not r.track.is_circuit_complete():
			if built:
				errors.append("%s: the circuit is not closed" % where)
			continue
		if d.has("trains") or d.has("cars"):
			_run(park, TrackArea.track_trains(id, SimRead.int_at(d, "trains", 1, 32, r.track.train_count),
				SimRead.int_at(d, "cars", 1, 64, r.track.cars)), where, errors)
		for which: String in ["lift", "launch", "drive"]:
			if d.has(which):
				_run(park, TrackArea.track_speed(id, which, SimRead.int_at(d, which, 0, MAX_SPEED, 0)), where, errors)
		_settings(park, r, d, where, errors)
		_gates(park, r, d, where, errors)
		rides.append({"ride": r.id, "data": d, "where": where, "tracked": true})


## The ride settings a starting ride asks for, in SETTING_KEYS order.
static func _settings(park: Park, r: Ride, d: Dictionary, where: String, errors: PackedStringArray) -> void:
	var settings: Dictionary = SimRead.dict_at(d, "settings")
	for key: String in SETTING_KEYS:
		if settings.has(key):
			_run(park, RideArea.ride_set(r.id, key, SimRead.int_at(settings, key, 0, MAX_SETTING, 0)), "%s %s" % [where, key], errors)


## What is wrong with a settings object, or "".
static func _settings_problem(value: Variant) -> String:
	if not (value is Dictionary):
		return "must be an object"
	var keys: Array = (value as Dictionary).keys()
	keys.sort()
	for key: Variant in keys:
		if not (key is String) or not SETTING_KEYS.has(key):
			return "has an unknown key %s" % str(key).left(64)
		if not SimRead.is_int_in(value[key], 0, MAX_SETTING):
			return "%s must be a whole number from 0 to %d" % [key, MAX_SETTING]
	return ""


static func _gates(park: Park, r: Ride, d: Dictionary, where: String, errors: PackedStringArray) -> void:
	for which: String in ["entrance", "exit"]:
		var g: Variant = _gate(d.get(which))
		if g != null:
			var v: Vector3i = g
			_run(park, RideArea.ride_gate(r.id, which, v.x, v.y, v.z), "%s %s" % [where, which], errors)


static func _place_paths(park: Park, list: Array, errors: PackedStringArray) -> void:
	for i: int in list.size():
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var where: String = "paths[%d]" % i
		var kind: int = PathNode.KIND_QUEUE if SimRead.text_at(d, "kind", "path") == "queue" else PathNode.KIND_PATH
		var tiles: Array = []
		var ok: bool = true
		for value: Variant in SimRead.array_at(d, "tiles", MAX_TILES):
			var t: Array = _path_tile(value)
			if t.size() == 2:
				t = WorldArea.ground_tile(park.world, Vector2i(t[0], t[1])) if park.world.in_map(Vector2i(t[0], t[1])) else []
				if t.is_empty():
					errors.append("%s: the ground at %s is too uneven for a path" % [where, str(value)])
					ok = false
					break
			if t.is_empty():
				ok = false
				break
			tiles.append(t)
		if not ok or tiles.is_empty():
			continue
		var placed: CommandResult = _run(park, WorldArea.path_place(tiles, kind, SimRead.text_at(d, "style", "paved")), where, errors)
		if placed.ok:
			for id: Variant in placed.data.get("ids", []):
				var n: PathNode = park.world.paths.node(int(id))
				if n != null:
					n.by_scenario = true


## A link between two path pieces as two [x, y, z] tiles, or [] when
## malformed.
static func _link_pair(value: Variant) -> Array:
	if not (value is Array) or (value as Array).size() != 2:
		return []
	var out: Array = []
	for t: Variant in value:
		if not (t is Array) or (t as Array).size() != 3 or not SimRead.is_int_in(t[0], 0, World.MAX_SIZE) \
				or not SimRead.is_int_in(t[1], 0, World.MAX_SIZE) or not SimRead.is_int_in(t[2], 0, World.MAX_BOX):
			return []
		out.append(Vector3i(int(t[0]), int(t[1]), int(t[2])))
	return out


## Links two path pieces that a stroke can't join, such as a queue
## that meets a path from the side (the scenario editor writes these). Both
## pieces must be there and side by side.
static func _place_links(park: Park, list: Array, errors: PackedStringArray) -> void:
	var w: World = park.world
	for i: int in list.size():
		var pair: Array = _link_pair(list[i])
		if pair.size() != 2:
			continue
		var ids: PackedInt32Array = PackedInt32Array()
		for t: Vector3i in pair:
			for n: PathNode in w.paths.nodes_at(Vector2i(t.x, t.y)):
				if n.z == t.z:
					ids.append(n.id)
					break
		var a: PathNode = w.paths.node(ids[0]) if ids.size() == 2 else null
		var b: PathNode = w.paths.node(ids[1]) if ids.size() == 2 else null
		var dir: int = World.DIRS.find(b.tile - a.tile) if a != null and b != null else -1
		if dir < 0:
			errors.append("links[%d]: no two path pieces side by side there" % i)
			continue
		w.link_paths(ids)
		if a.links[dir] != b.id:
			errors.append("links[%d]: those path pieces don't meet" % i)


static func _place_items(park: Park, list: Array, errors: PackedStringArray) -> void:
	for i: int in list.size():
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var where: String = "items[%d] (%s)" % [i, SimRead.text_at(d, "def", "")]
		var tile: Vector2i = Vector2i(SimRead.int_at(d, "x", 0, World.MAX_SIZE, 0), SimRead.int_at(d, "y", 0, World.MAX_SIZE, 0))
		var node: PathNode = null
		for n: PathNode in park.world.paths.nodes_at(tile):
			if not d.has("z") or n.z == SimRead.int_at(d, "z", 0, World.MAX_HEIGHT, -1):
				node = n
				break
		if node == null:
			errors.append("%s: no path piece at %s" % [where, str(tile)])
			continue
		var edge: int = SimRead.int_at(d, "edge", 0, 3, 0)
		if _run(park, WorldArea.item_place(node.id, edge, SimRead.text_at(d, "def", "")), where, errors).ok and SimRead.bool_at(d, "broken", false):
			park.world.break_item(node.id, edge)


static func _place_stalls(park: Park, list: Array, errors: PackedStringArray, made: Array) -> void:
	for i: int in list.size():
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var where: String = "stalls[%d] (%s)" % [i, SimRead.text_at(d, "def", "")]
		var placed: CommandResult = _run(park, RideArea.stall_place(SimRead.text_at(d, "def", ""),
			SimRead.int_at(d, "x", 0, World.MAX_SIZE, 0), SimRead.int_at(d, "y", 0, World.MAX_SIZE, 0),
			SimRead.int_at(d, "rot", 0, 3, 0)), where, errors)
		if not placed.ok:
			continue
		var s: Stall = park.stalls.stall(int(placed.data.get("id", 0)))
		s.scenario_placed = true
		made.append([s.id, d])
		var factor: int = SimRead.int_at(d, "price_factor", 0, MAX_FACTOR, 0)
		if factor > 0 and s.def.kind != "restroom":
			_run(park, RideArea.stall_price(s.id, park.stalls.fair_price(park, s) * factor / 100 / 10 * 10), where, errors)
		elif d.has("price"):
			_run(park, RideArea.stall_price(s.id, SimRead.int_at(d, "price", 0, RideArea.RIDE_PRICE_MAX, 0)), where, errors)
		if not SimRead.bool_at(d, "open", true):
			_run(park, RideArea.stall_open(s.id, false), where, errors)


static func _place_scenery(park: Park, list: Array, errors: PackedStringArray) -> void:
	for i: int in list.size():
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var def_id: String = SimRead.text_at(d, "def", "")
		var x: int = SimRead.int_at(d, "x", 0, World.MAX_SIZE, 0)
		var y: int = SimRead.int_at(d, "y", 0, World.MAX_SIZE, 0)
		var command: Dictionary = WorldArea.scenery_place(def_id, x, y, SimRead.int_at(d, "rot", 0, 3, 0))
		if d.has("side"):
			command = WorldArea.scenery_place_edge(def_id, x, y, SimRead.int_at(d, "side", 0, 3, 0))
		var placed: CommandResult = _run(park, command, "scenery[%d] (%s)" % [i, def_id], errors)
		if not placed.ok:
			continue
		# The scenario's: list cost in park value, no refund (ECONOMY 2.6).
		var item: Dictionary = park.world.scenery_item(int(placed.data.get("id", 0)))
		if not item.is_empty():
			item["scen"] = true
			item["paid"] = 0


static func _place_staff(park: Park, list: Array, errors: PackedStringArray) -> void:
	for i: int in list.size():
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var where: String = "staff[%d] (%s)" % [i, SimRead.text_at(d, "kind", "")]
		var hired: CommandResult = _run(park, StaffArea.staff_hire(SimRead.text_at(d, "kind", "")), where, errors)
		if not hired.ok:
			continue
		var m: StaffMember = park.staff.member(int(hired.data.get("id", 0)))
		m.level = SimRead.int_at(d, "level", 1, 3, 1)
		if d.has("zone"):
			var cells: Array = []
			var seen: Dictionary[Vector2i, bool] = {}
			for r: PackedInt32Array in rects(d["zone"]):
				for cy: int in range(r[1] / StaffStore.ZONE_CELL, r[3] / StaffStore.ZONE_CELL + 1):
					for cx: int in range(r[0] / StaffStore.ZONE_CELL, r[2] / StaffStore.ZONE_CELL + 1):
						if not seen.has(Vector2i(cx, cy)):
							seen[Vector2i(cx, cy)] = true
							cells.append([cx, cy])
			_run(park, StaffArea.staff_zone(m.id, cells), where, errors)
		if d.has("duties") and m.kind == "handyman":
			var on: PackedStringArray = SimRead.strings_kept(d["duties"], StaffStore.DUTIES.size())
			for duty: String in StaffStore.DUTIES:
				if not on.has(duty):
					_run(park, StaffArea.staff_duty(m.id, duty, false), where, errors)


## Test, age, condition, price, then the state the file asks for.
static func _finish_ride(park: Park, entry: Dictionary, errors: PackedStringArray) -> void:
	var r: Ride = park.rides.ride(int(entry["ride"]))
	if r == null:
		return
	var d: Dictionary = entry["data"]
	var where: String = str(entry["where"])
	r.scenario_placed = true
	var state: String = SimRead.text_at(d, "state", "open")
	if d.has("name"):
		_run(park, RideArea.ride_rename(r.id, SimRead.text_at(d, "name", r.name)), where, errors)
	if bool(entry["tracked"]) and state != "untested":
		if _run(park, RideArea.ride_test(r.id, false), where, errors).ok:
			# The ride_test command started it; run the whole lap now.
			if not park.rides.test_now(park, r, TEST_TICKS):
				errors.append("%s: the test failed: %s" % [where, r.test_fail if r.test_fail != "" else "it did not finish"])
				return
	var age: int = SimRead.int_at(d, "age_months", 0, Ride.MAX_AGE_START, 0)
	if age > 0:
		r.age_start = age
		r.opened_tick = park.clock.tick
		r.last_inspection_tick = park.clock.tick
	if d.has("condition"):
		r.condition = SimRead.int_at(d, "condition", 0, 100, 100)
	var factor: int = SimRead.int_at(d, "price_factor", 0, MAX_FACTOR, 0)
	if factor > 0 and park.finance.admission != "entrance":
		_run(park, RideArea.ride_set(r.id, "price", mini(park.rides.fair_price(park, r) * factor / 100 / 10 * 10, RideArea.RIDE_PRICE_MAX)), where, errors)
	elif d.has("price") and park.finance.admission != "entrance":
		_run(park, RideArea.ride_set(r.id, "price", SimRead.int_at(d, "price", 0, RideArea.RIDE_PRICE_MAX, 0)), where, errors)
	if state == "open" or state == "broken":
		if not _run(park, RideArea.ride_open(r.id), where, errors).ok:
			return
	if state == "broken" and not park.rides.break_now(park, r):
		errors.append("%s: this ride has no breakdown it could start broken with" % where)


## Litter dropped one at a time on path and queue tiles chosen with the seed.
## A full tile passes it to the nearest with room (World.add_litter).
static func _drop_litter(park: Park, litter: Dictionary) -> void:
	var count: int = SimRead.int_at(litter, "count", 0, MAX_LITTER, 0)
	if count <= 0:
		return
	var w: World = park.world
	var nodes: PackedInt32Array = PackedInt32Array()
	for id: int in w.paths.ids:
		if w.paths.node(id).kind != PathNode.KIND_ROAD:
			nodes.append(id)
	if nodes.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SimRead.int_at(litter, "seed", 0, 2147483647, 1)
	for i: int in count:
		w.add_litter(nodes[rng.randi_range(0, nodes.size() - 1)], 1)


# A map drawn tile by tile (the scenario editor) ----------------------------------

## Most entries in one map scenery chunk, and most chunks.
const SCENERY_CHUNK: int = 1000
const MAX_CHUNKS: int = 64

## The map keys ScenarioEditor writes, read by ScenarioState.start() when
## "corners" is there in place of the hills recipe. Every grid is a list of
## rows, each row run length coded (SaveCodec.rle), so no list is long:
## - corners: H + 1 rows of W + 1 heights; water_tiles, paint_tiles,
##   owned_tiles (0 or 1) and sale_tiles (price per tile in cents, 0 for not
##   for sale): H rows of W.
## - gate: {x, y, dir, z}. road: strokes, each a list of [x, y, z, slope]
##   linked in order. arrival: [x, y], the road tile guests arrive on.
## - scenery: chunks of [def, x, y, rot, z, to], placed as they are, on any
##   land, as the scenario's (trees and every other scenery item). An edge
##   piece (DESIGN 18.1a) adds a 7th value {"side": 0 to 3, "level": 0
##   to 3}, and a face piece (FEATURES F26) also "face": 0 or 1, on the
##   wall's own tile and side; its box comes from the ground, so z and to
##   are only kept. A roof
##   on walls (18.1b) adds {"roof": wall levels, 1 to 4}. Without the 7th
##   value an edge def is a whole tile wall or fence, as in files made
##   before edge pieces.
## What is wrong with those keys, one line each. Empty for a recipe map.
static func explicit_map_problems(map: Dictionary, size: Vector2i) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not map.has("corners"):
		return out
	var w: int = size.x
	var h: int = size.y
	if rows(map.get("corners"), h + 1, w + 1, 0, World.MAX_HEIGHT).is_empty():
		out.append("map corners must be %d rows of %d heights from 0 to %d" % [h + 1, w + 1, World.MAX_HEIGHT])
	for key: String in ["water_tiles", "paint_tiles", "owned_tiles", "sale_tiles"]:
		var top: int = {"water_tiles": World.MAX_HEIGHT, "paint_tiles": PAINTS.size() - 1, "owned_tiles": 1, "sale_tiles": World.MAX_LAND_PRICE}[key]
		if (map.has(key) or key != "sale_tiles") and rows(map.get(key), h, w, 0, top).is_empty():
			out.append("map %s must be %d rows of %d values from 0 to %d" % [key, h, w, top])
	var gate: Variant = map.get("gate")
	if gate != null:
		var problem: String = "must be an object" if not (gate is Dictionary) else \
			Objectives.keys_problem(gate, {"x": [0, w - 1], "y": [0, h - 1], "dir": [0, 3], "z": [0, World.MAX_HEIGHT]}, ["x", "y", "dir"])
		if problem != "":
			out.append("map gate: " + problem)
	var road: Variant = map.get("road", [])
	if not (road is Array) or (road as Array).size() > MAX_STROKES:
		out.append("map road must be a list of strokes")
	else:
		for i: int in (road as Array).size():
			var stroke: Variant = road[i]
			var bad: bool = not (stroke is Array) or (stroke as Array).is_empty() or (stroke as Array).size() > MAX_TILES
			if not bad:
				for t: Variant in stroke:
					bad = bad or _path_tile(t).size() != 4
			if bad:
				out.append("map road[%d] must be a list of [x, y, z, slope]" % i)
		var stacked: String = _road_overlap(road, map.get("gate"))
		if stacked != "":
			out.append(stacked)
	if map.has("arrival") and SimRead.tile(map["arrival"]) == null:
		out.append("map arrival must be [x, y]")
	var chunks: Variant = map.get("scenery", [])
	if not (chunks is Array) or (chunks as Array).size() > MAX_CHUNKS:
		out.append("map scenery must be a list of at most %d lists" % MAX_CHUNKS)
	else:
		for i: int in (chunks as Array).size():
			var chunk: Variant = chunks[i]
			if not (chunk is Array) or (chunk as Array).size() > SCENERY_CHUNK:
				out.append("map scenery[%d] must be a list of at most %d items" % [i, SCENERY_CHUNK])
				continue
			for item: Variant in chunk:
				if map_scenery(item).is_empty():
					out.append("map scenery[%d] items must be [def, x, y, rot, z, to] with {side, level} or {roof} after them for edge pieces and roofs on walls" % i)
					break
	return out


## The first road piece that shares room with another road piece or with
## the gate, as a line, or "". The editor never writes either; a file edited
## by hand could.
static func _road_overlap(road: Array, gate: Variant) -> String:
	var boxes: Dictionary[Vector2i, Array] = {}
	if gate is Dictionary and SimRead.is_int_in((gate as Dictionary).get("x"), 0, World.MAX_SIZE) \
			and SimRead.is_int_in((gate as Dictionary).get("y"), 0, World.MAX_SIZE) and SimRead.is_int_in((gate as Dictionary).get("dir"), 0, 3):
		var tile: Vector2i = Vector2i(int(gate["x"]), int(gate["y"]))
		var z: Variant = (gate as Dictionary).get("z")
		var low: int = int(z) if SimRead.is_int_in(z, 0, World.MAX_HEIGHT) else -World.MAX_BOX
		var high: int = int(z) + ScenarioState.GATE_HEIGHT if SimRead.is_int_in(z, 0, World.MAX_HEIGHT) else World.MAX_BOX
		var side: Vector2i = World.DIRS[(int(gate["dir"]) + 1) % 4]
		for t: Vector2i in [tile - side, tile, tile + side]:
			boxes[t] = [Vector2i(low, high)]
	for stroke: Variant in road:
		if not (stroke is Array):
			continue
		for value: Variant in stroke:
			var t: Array = _path_tile(value)
			if t.size() != 4:
				continue
			var tile: Vector2i = Vector2i(t[0], t[1])
			var box: Vector2i = Vector2i(int(t[2]), int(t[2]) + (PathNode.SLOPE_RISE if int(t[3]) >= 0 else 0) + PathNode.CLEARANCE)
			var here: Array = boxes.get(tile, [])
			for other: Vector2i in here:
				if other.x < box.y and box.x < other.y:
					return "map road has two pieces, or a piece and the gate, on tile %s" % str(tile)
			here.append(box)
			boxes[tile] = here
	return ""


## A grid from rows of run length coded values, or an empty array when any
## row is not cols values from lo to hi or there are not count rows.
static func rows(value: Variant, count: int, cols: int, lo: int, hi: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if not (value is Array) or (value as Array).size() != count:
		return out
	for row: Variant in value:
		var r: PackedInt32Array = SaveCodec.unrle_ints(row, cols, lo, hi)
		if r.size() != cols:
			return PackedInt32Array()
		out.append_array(r)
	return out


## The rows() form of a grid cols wide.
static func to_rows(values: PackedInt32Array, cols: int) -> Array:
	var out: Array = []
	for y: int in values.size() / cols:
		out.append(SaveCodec.rle(values.slice(y * cols, (y + 1) * cols)))
	return out


## One map scenery entry as [def, x, y, rot, z, to, edge, level, roof, face],
## or [] when malformed. edge is -1 and level 0 for anything but an edge
## piece, roof 0 for anything but a roof on walls, face -1 unless given.
static func map_scenery(item: Variant) -> Array:
	if not (item is Array) or (item as Array).size() < 6 or (item as Array).size() > 7 or not (item[0] is String) or not Objectives._good_id(item[0]):
		return []
	var a: Array = item
	if not (SimRead.is_int_in(a[1], 0, World.MAX_SIZE) and SimRead.is_int_in(a[2], 0, World.MAX_SIZE) and SimRead.is_int_in(a[3], 0, 3)
			and SimRead.is_int_in(a[4], -World.MAX_BOX, World.MAX_BOX) and SimRead.is_int_in(a[5], -World.MAX_BOX, World.MAX_BOX)) or int(a[5]) <= int(a[4]):
		return []
	var edge: int = -1
	var level: int = 0
	var roof: int = 0
	var face: int = -1
	if a.size() == 7:
		if not (a[6] is Dictionary):
			return []
		var extra: Dictionary = a[6]
		if extra.has("roof"):
			if Objectives.keys_problem(extra, {"roof": [1, World.EDGE_LEVELS]}, ["roof"]) != "":
				return []
			roof = int(extra["roof"])
		else:
			if Objectives.keys_problem(extra, {"side": [0, 3], "level": [0, World.EDGE_LEVELS - 1], "face": [0, 1]}, ["side", "level"]) != "":
				return []
			edge = int(extra["side"])
			level = int(extra["level"])
			face = int(extra.get("face", -1))
	return [str(a[0]), int(a[1]), int(a[2]), int(a[3]), int(a[4]), int(a[5]), edge, level, roof, face]


## Places the map's scenery as it is, as the scenario's. Returns a line for
## each item that could not go (unknown, off the map, or in the way). Roofs
## on walls and face pieces go last, so every wall that carries one is there
## first, whatever the order of the file. Ids follow the file's order all the same: entry n
## gets the first free id plus n, so one that cannot go leaves a gap.
static func place_map_scenery(park: Park, chunks: Array) -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	var w: World = park.world
	var list: Array[Array] = []
	for chunk: Variant in chunks:
		if not (chunk is Array):
			continue
		for item: Variant in chunk:
			var s: Array = map_scenery(item)
			if not s.is_empty():
				list.append(s)
	var first_id: int = w.next_scenery_id
	for roofs: bool in [false, true]:
		for n: int in list.size():
			var s: Array = list[n]
			var face_def: SceneryDef = park.defs.scenery_item(str(s[0]))
			var late: bool = int(s[8]) >= 1 or int(s[9]) >= 0 or (face_def != null and face_def.face)
			if late != roofs:
				continue
			var line: String = _place_map_item(park, s, first_id + n)
			if line != "":
				errors.append(line)
	return errors


## Places one map scenery entry (map_scenery()) with this id, or says why
## not.
static func _place_map_item(park: Park, s: Array, id: int) -> String:
	var w: World = park.world
	var def: SceneryDef = park.defs.scenery_item(str(s[0]))
	if def == null or def.kind != "scenery":
		return "map scenery %s: unknown scenery" % str(s[0])
	var tile: Vector2i = Vector2i(int(s[1]), int(s[2]))
	if def.face or int(s[9]) >= 0:
		return _place_map_face(park, def, s, id)
	if int(s[6]) >= 0:
		var why: String = _map_edge_problem(park, def, tile, int(s[6]), int(s[7]))
		if why != "":
			return "map scenery %s at %s side %d level %d: %s" % [def.id, str(tile), int(s[6]), int(s[7]), why]
		w.add_edge_scenery(def.id, tile, int(s[6]), int(s[7]), def.value, 0, 0, true, id)
		return ""
	var size: int = WorldArea.scenery_size(def)
	var fits: bool = w.in_map(tile) and w.in_map(tile + Vector2i(size - 1, size - 1))
	if fits:
		for f: Vector2i in w.footprint_tiles(tile, size):
			fits = fits and w.element_blocker(f, int(s[4]), int(s[5])).is_empty()
	if not fits:
		return "map scenery %s at %s: off the map or in the way" % [def.id, str(tile)]
	var roof: int = int(s[8])
	if roof >= 1 and not (def.over_path and size == 1 and WorldArea.roof_carried(park, tile, roof)):
		return "map scenery %s at %s: no walls carry a roof at level %d there" % [def.id, str(tile), roof]
	var placed: int = w.add_scenery(def.id, tile, size, int(s[3]), int(s[4]), int(s[5]), def.value, 0, 0, true, id)
	if roof >= 1:
		w.set_roof_walls(placed, roof)
	return ""


## Places a face piece of the map (FEATURES F26) with this id on the wall at
## its tile, side and level, as the scenario's, or says why not.
static func _place_map_face(park: Park, def: SceneryDef, s: Array, id: int) -> String:
	var w: World = park.world
	var tile: Vector2i = Vector2i(int(s[1]), int(s[2]))
	var side: int = int(s[6])
	var level: int = int(s[7])
	var face: int = maxi(0, int(s[9]))
	var at: String = "map scenery %s at %s" % [def.id, str(tile)]
	if not def.face:
		return at + ": face is only for posters, awnings and neon signs"
	if side < 0 or not w.in_map(tile):
		return at + ": a face piece needs a wall's side and level"
	var wall: int = w.edge_piece(tile, side, level)
	if wall == 0 or w.scenery_item(wall)["tile"] != tile:
		return at + ": no wall of that tile at side %d level %d" % [side, level]
	if w.face_piece(tile, side, level, face) != 0:
		return at + ": that face is taken"
	w.add_face_scenery(def.id, tile, side, level, face, def.value, 0, 0, true, id)
	return ""


## Why an edge piece of the map may not stand on this side of the tile at
## this level, or "". The same rules a player meets (DESIGN 18.1a), but on
## any land and free. Pure.
static func _map_edge_problem(park: Park, def: SceneryDef, tile: Vector2i, side: int, level: int) -> String:
	var w: World = park.world
	if not WorldArea.is_edge_def(def):
		return "not a wall, fence or hedge"
	if not w.in_map(tile):
		return "off the map"
	if w.edge_piece(tile, side, level) != 0:
		return "that place is taken"
	if level > 0:
		var under: int = w.edge_piece(tile, side, level - 1)
		if under == 0:
			return "nothing under it"
		var under_def: SceneryDef = park.defs.scenery_item(str(w.scenery_item(under).get("def", "")))
		if under_def != null and under_def.cap:
			return "it would stand on a cap"
	var band: Vector2i = w.edge_band(tile, side, level)
	var why: Dictionary = WorldArea.edge_problem(park, tile, side, band.x, band.y, def.role == "gate")
	return "" if why.is_empty() else "in the way (%s)" % str(why["error"])


## Every key a map may have: the hills recipe (SCENARIOS 24.1) and the map
## drawn tile by tile.
const RECIPE_KEYS: PackedStringArray = ["base", "hills", "owned", "for_sale", "gate", "road_from", "water", "paint", "start_path", "trees", "seed", "terraces", "scatter"]
const DRAWN_KEYS: PackedStringArray = ["corners", "water_tiles", "paint_tiles", "owned_tiles", "sale_tiles", "road", "arrival", "scenery"]
## The most entries ScenarioState reads from each list of the recipe.
const RECIPE_LISTS: Dictionary = {"hills": 256, "for_sale": 256, "water": 256, "paint": 256, "start_path": 4096, "trees": 256, "terraces": 64, "scatter": 256}
## Far ceilings for terraces and scatter areas (SCENARIOS 27).
const MAX_TERRACES: int = MapShapes.MAX_TERRACES
const MAX_SLOPE: int = MapShapes.MAX_SLOPE
const MAX_SCATTER: int = 256
const MAX_GAP: int = 8
const MAX_MIX: int = 16
const MAX_WEIGHT: int = 100


## What the hills recipe would skip without a word, one line each: an
## unknown key, a list longer than ScenarioState reads, an entry that is not
## an object, a number out of its range. Empty for a good recipe and for a
## drawn map (explicit_map_problems checks those keys).
static func recipe_problems(map: Dictionary, size: Vector2i) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var keys: Array = map.keys()
	keys.sort()
	for key: Variant in keys:
		if not (key is String) or not (RECIPE_KEYS.has(key) or DRAWN_KEYS.has(key)):
			out.append("map has an unknown key %s" % str(key).left(64))
	if map.has("base") and not SimRead.is_int_in(map["base"], 0, World.MAX_HEIGHT):
		out.append("map base must be a whole number from 0 to %d" % World.MAX_HEIGHT)
	if map.has("seed") and not SimRead.is_int_in(map["seed"], 0, MapShapes.MAX_SEED):
		out.append("map seed must be a whole number from 0 to %d" % MapShapes.MAX_SEED)
	var list_keys: Array = RECIPE_LISTS.keys()
	list_keys.sort()
	for key: String in list_keys:
		if not map.has(key):
			continue
		var most: int = int(RECIPE_LISTS[key])
		if not (map[key] is Array):
			out.append("map %s must be a list" % key)
		elif (map[key] as Array).size() > most:
			out.append("map %s has %d entries but at most %d are read" % [key, (map[key] as Array).size(), most])
	var item_rules: Dictionary = {
		"hills": {"x": [-256, 512], "y": [-256, 512], "r": [0, 128], "h": [-64, 64]},
		"for_sale": {"rect": "rect", "price": [1, World.MAX_LAND_PRICE]},
		"water": {"level": [1, World.MAX_HEIGHT]},
		"trees": {"def": "", "count": [0, 4096], "seed": [0, 2147483647], "inside_owned": true},
		"terraces": {"z": [0, World.MAX_HEIGHT], "slope": [0, MAX_SLOPE]},
		"scatter": {"def": "", "mix": "skip", "density": [1, 100], "path_gap": [0, MAX_GAP], "water_gap": [0, MAX_GAP], "side": [0, 3]},
	}
	var needed: Dictionary = {"hills": ["x", "y", "r", "h"], "for_sale": ["rect", "price"], "water": ["level"], "trees": ["def", "count"],
		"terraces": ["z"], "scatter": []}
	var shaped: PackedStringArray = ["water", "terraces", "scatter"]
	for key: String in ["hills", "for_sale", "water", "trees", "terraces", "scatter"]:
		var list: Variant = map.get(key, [])
		if not (list is Array) or (list as Array).size() > int(RECIPE_LISTS[key]):
			continue
		for i: int in (list as Array).size():
			var item: Variant = list[i]
			var problem: String = "must be an object"
			if item is Dictionary and shaped.has(key):
				problem = _shaped_problem(item, item_rules[key], needed[key])
			elif item is Dictionary:
				problem = Objectives.keys_problem(item, item_rules[key], PackedStringArray(needed[key]))
			if problem == "" and key == "scatter":
				problem = _mix_problem(item)
			if problem != "":
				out.append("map %s[%d]: %s" % [key, i, problem])
	var start: Variant = map.get("start_path", [])
	if start is Array and (start as Array).size() <= int(RECIPE_LISTS["start_path"]):
		for i: int in (start as Array).size():
			if SimRead.tile(start[i]) == null:
				out.append("map start_path[%d] must be [x, y]" % i)
				break
	if map.has("road_from") and SimRead.tile(map["road_from"]) == null:
		out.append("map road_from must be [x, y]")
	if not map.has("corners") and map.has("gate"):
		var gate: Variant = map["gate"]
		var problem: String = "must be an object" if not (gate is Dictionary) else \
			Objectives.keys_problem(gate, {"x": [0, size.x - 1], "y": [0, size.y - 1], "dir": [0, 3]}, [])
		if problem != "":
			out.append("map gate: " + problem)
	return out
