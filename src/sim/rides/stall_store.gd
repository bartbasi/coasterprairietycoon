# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StallStore
extends RefCounted
## Every stall and facility. The guest store joins and leaves the line; this
## store serves and calls guests.served(). The guest pays in served(); this
## store books the stock cost (DESIGN 11.2) and counts the sale.

@warning_ignore_start("integer_division")

## Guests waiting on the path in front of a counter (DESIGN 11.1).
const LINE_MAX: int = 6
## A second counter (FEATURES F8): its price as a percent of the build cost,
## rounded to whole dollars, the line it allows, and the running cost then,
## as a percent.
const COUNTER_PRICE_PERCENT: int = 60
const LINE_MAX_TWO: int = 10
const COUNTER_RUN_PERCENT: int = 150
## Fair restroom fee in cents (ECONOMY 4.4).
const RESTROOM_FAIR: int = 100
const MAX_STALLS: int = 10000
## Spacing of waiting guests in meters along the path.
const LINE_SPACING: float = 0.6

var by_id: Dictionary[int, Stall] = {}
var ids: PackedInt32Array = PackedInt32Array()
var next_id: int = 1
var dropped: PackedStringArray = PackedStringArray()
var _paths_version: int = -1
## Today's special (FEATURES F22): the stall, 0 for none, and the day it
## was last set or ended, -1 for never. While a stall is the special the
## game sets its price each day; the player's own price and whether the
## player set it wait here and come back when it ends. All four are saved
## only once the special has been used, so other parks save as before.
var special_stall: int = 0
var special_day: int = -1
var special_own_price: int = 0
var special_own_set: bool = false
## Stalls demolished in this session, newest last, for undo (DESIGN 21.2):
## {"stall": Stall, "refund", "body": world boxes, "ground"}. Not saved.
var _gone: Array[Dictionary] = []


func stall(id: int) -> Stall:
	return by_id.get(id)


## A placed stall. The caller has checked and pays.
func add(park: Park, def: StallDef, tile: Vector2i, rot: int, base_z: int) -> Stall:
	var s: Stall = Stall.new()
	s.id = next_id
	next_id += 1
	s.def = def
	s.name = _free_name(def.name)
	s.tile = tile
	s.rot = rot
	s.base_z = base_z
	s.open = true
	s.built_tick = park.clock.tick
	by_id[s.id] = s
	ids.append(s.id)
	s.price = suggested_price(park, s)
	s.node = find_node(park, s)
	park.world.add_element(tile, World.EL_STALL, s.id, base_z, base_z + def.clearance)
	park.world.mark_dirty(World.LAYER_SCENERY, tile)
	return s


## Notes a stall about to be demolished, so an undo can bring it back.
func remember(park: Park, s: Stall, refund: int, undo: bool = false) -> void:
	var body: PackedInt32Array = park.world.element_boxes(World.EL_STALL, s.id)
	_gone.append({"stall": s, "refund": refund, "body": body, "ground": park.world.ground_of(body), "undo": undo, "tick": park.clock.tick,
		"special": is_special(s)})
	# Whole strokes, as for rides.
	_gone = RideStore.trim_gone(_gone, RideStore.GONE_STROKES, RideStore.GONE_MOST)


## The record of a stall demolished in this session, or {}. Pure.
func gone_record(stall_id: int) -> Dictionary:
	for i: int in range(_gone.size() - 1, -1, -1):
		if (_gone[i]["stall"] as Stall).id == stall_id:
			return _gone[i]
	return {}


## Why a demolished stall can not come back now, as {"error", ...}, or {}.
## Pure.
func restore_problem(park: Park, stall_id: int) -> Dictionary:
	var rec: Dictionary = gone_record(stall_id)
	if rec.is_empty() or by_id.has(stall_id):
		return {"error": "gone"}
	var w: World = park.world
	var body: PackedInt32Array = rec["body"]
	if w.ground_of(body) != rec["ground"]:
		return {"error": "changed", "tile": (rec["stall"] as Stall).tile}
	for i: int in range(0, body.size(), 3):
		var t: Vector2i = Vector2i(body[i] % w.width, body[i] / w.width)
		var b: Dictionary = w.element_blocker(t, body[i + 1], body[i + 2])
		if not b.is_empty():
			return {"error": "blocked", "tile": t, "blocker": b}
	# A wall built since on its front edge (DESIGN 18.1a).
	var s: Stall = rec["stall"]
	if body.size() >= 3:
		var wall: int = WorldArea.wall_between(park, s.tile, s.rot, body[1], body[1] + PathNode.CLEARANCE)
		if wall != 0:
			return {"error": "wall", "why": "counter", "tile": s.tile, "blocker": {"kind": World.EL_SCENERY, "id": wall}}
	return {}


## Puts a demolished stall back as it was, with nobody in line. The caller
## books the money.
func restore(park: Park, stall_id: int) -> Stall:
	var rec: Dictionary = gone_record(stall_id)
	_gone.erase(rec)
	var s: Stall = rec["stall"]
	# Today's special brought back on the day it was demolished: the day's
	# one change of special comes back too (FEATURES F22).
	@warning_ignore("integer_division")
	if bool(rec.get("special", false)) and special_stall == 0 and int(rec["tick"]) / SimClock.TICKS_PER_DAY == park.clock.day_count():
		special_day = -1
	var body: PackedInt32Array = rec["body"]
	for i: int in range(0, body.size(), 3):
		var t: Vector2i = Vector2i(body[i] % park.world.width, body[i] / park.world.width)
		park.world.add_element(t, World.EL_STALL, s.id, body[i + 1], body[i + 2])
		park.world.mark_dirty(World.LAYER_SCENERY, t)
	by_id[s.id] = s
	ids.insert(ids.bsearch(s.id), s.id)
	s.queue = PackedInt32Array()
	s.serving = PackedInt32Array()
	s.serve_end = PackedInt32Array()
	s.node = find_node(park, s)
	park.events.push("stall.placed", {"stall": s.id, "pos": position_of(s), "restored": true})
	return s


## Takes a stall away with no money moving. The line and anyone inside leave.
func remove(park: Park, stall_id: int) -> void:
	var s: Stall = stall(stall_id)
	if s == null:
		return
	if special_stall == stall_id:
		# The special ends with its stall, and the player's own price comes
		# back on it, so an undo brings the stall back as the player set it.
		s.price = special_own_price
		s.price_set_by_player = special_own_set
		special_stall = 0
	_dismiss(park, s, true)
	park.world.remove_elements(World.EL_STALL, s.id)
	park.world.mark_dirty(World.LAYER_SCENERY, s.tile)
	by_id.erase(stall_id)
	var index: int = ids.find(stall_id)
	if index >= 0:
		ids.remove_at(index)


func _free_name(base: String) -> String:
	var n: int = 1
	while n < 100000:
		var candidate: String = "%s %d" % [base, n]
		var used: bool = false
		for id: int in ids:
			if by_id[id].name == candidate:
				used = true
				break
		if not used:
			return candidate
		n += 1
	return base


func tick(park: Park) -> void:
	if park.world.paths.version != _paths_version:
		_paths_version = park.world.paths.version
		for id: int in ids:
			by_id[id].node = find_node(park, by_id[id])
	var now: int = park.clock.tick
	# The guests served here choose what next. Nothing a ride choice reads
	# changes in this loop (rides step before it, cover and fields after), so
	# their choices share one ride table, as the riders a ride lets off do.
	park.guests.begin_unload()
	for id: int in ids:
		var s: Stall = by_id[id]
		# Most stalls stand idle at any one tick: nothing to finish or start.
		if s.serving.is_empty() and s.queue.is_empty():
			continue
		_finish_served(park, s, now)
		_start_serving(park, s, now)
	park.guests.end_unload()


func _finish_served(park: Park, s: Stall, now: int) -> void:
	var i: int = 0
	while i < s.serving.size():
		if s.serve_end[i] > now:
			i += 1
			continue
		var guest_id: int = s.serving[i]
		s.serving.remove_at(i)
		s.serve_end.remove_at(i)
		var g: Guest = park.guests.guest(guest_id)
		var spent_before: int = g.spent if g != null else 0
		park.guests.served(park, guest_id, s)
		# A sale is a guest who paid, or took a free item. One who could not
		# pay walks away and costs no stock.
		if g == null or (g.spent == spent_before and s.price > 0 and park.finance.enabled):
			continue
		s.sold_total += 1
		s.sold_this_month += 1
		var stock: int = StallRecipes.stock_cost(s.def, s.recipe)
		if s.def.kind != "restroom" and stock > 0:
			park.finance.add(park, "L27", -stock, s.id)


## A photo booth sold a photo to a guest leaving its ride (DESIGN 11.5):
## counted as a sale, stock cost booked.
func photo_sold(park: Park, s: Stall) -> void:
	s.sold_total += 1
	s.sold_this_month += 1
	if s.def.stock_cost > 0:
		park.finance.add(park, "L27", -s.def.stock_cost, s.id)


func _start_serving(park: Park, s: Stall, now: int) -> void:
	var places: int = places_of(s)
	var moved: bool = false
	while s.serving.size() < places and s.queue.size() > 0:
		s.serving.append(s.queue[0])
		s.serve_end.append(now + maxi(1, s.def.serve_s) * SimClock.TICKS_PER_SECOND)
		s.queue.remove_at(0)
		moved = true
	if moved:
		_notify(park, s, 0)


## Daily running costs, every day a stall exists (DESIGN 13.3, ECONOMY 6), and
## the monthly sales counters on the last day of the month.
func end_day(park: Park) -> void:
	var day: int = park.clock.day()
	for id: int in ids:
		var s: Stall = by_id[id]
		var part: int = Finance.daily_part(monthly_cost(s), day)
		if part > 0:
			park.finance.add(park, "L26", -part, s.id)
		if park.clock.ends_month():
			s.sold_last_month = s.sold_this_month
			s.sold_this_month = 0
	# Path items that cost money to run, such as the drinking fountain
	# (FEATURES F25), go on the same line, as one amount with no stall.
	var items_part: int = Finance.daily_part(park.services.item_run_cost(), day)
	if items_part > 0:
		park.finance.add(park, "L26", -items_part)
	# The special's price for the new day. The weather has moved on already.
	var special: Stall = stall(special_stall)
	if special != null:
		special.price = special_price(park, special)


# Today's special (FEATURES F22) ------------------------------------------------

## The special sells at 80% of the day's fair price, rounded down to 10 cents.
const SPECIAL_PERCENT: int = 80
## Guests score the special this much higher among food and drink (7.8).
const SPECIAL_SCORE_PERCENT: int = 130
## Chance in percent that a guest buying the special thinks T72.
const SPECIAL_THOUGHT_PERCENT: int = 20


func special_price(park: Park, s: Stall) -> int:
	return (fair_price(park, s) * SPECIAL_PERCENT / 100) / 10 * 10


## True for the stall that is today's special. Pure.
func is_special(s: Stall) -> bool:
	return s != null and special_stall != 0 and s.id == special_stall


## Only food and drink stalls can be the special. Pure.
static func can_be_special(s: Stall) -> bool:
	return s != null and s.def != null and (s.def.kind == "food" or s.def.kind == "drink")


## Why stall_special would be refused, or "" (FEATURES F22). stall_id 0 ends
## the special. Refused: unknown_id, not_food_or_drink, already_special,
## no_special, changed_today (once a game day, ending included). Pure.
func special_problem(park: Park, stall_id: int) -> String:
	if stall_id != 0:
		var s: Stall = stall(stall_id)
		if s == null:
			return "unknown_id"
		if not can_be_special(s):
			return "not_food_or_drink"
		if stall_id == special_stall:
			return "already_special"
	elif special_stall == 0:
		return "no_special"
	if special_day >= 0 and special_day == park.clock.day_count():
		return "changed_today"
	return ""


## Makes the stall today's special, or ends the special for 0. Check
## special_problem() first. The old special gets its player's price back.
func set_special(park: Park, stall_id: int) -> void:
	var old: Stall = stall(special_stall)
	if old != null:
		old.price = special_own_price
		old.price_set_by_player = special_own_set
	special_stall = 0
	special_day = park.clock.day_count()
	var s: Stall = stall(stall_id)
	if s == null:
		return
	special_stall = s.id
	special_own_price = s.price
	special_own_set = s.price_set_by_player
	s.price = special_price(park, s)


## The player sets a price (stall_price). On the special it waits for the
## special to end; on any other stall it is the price.
func set_price(s: Stall, cents: int) -> void:
	if is_special(s):
		special_own_price = cents
		special_own_set = true
		return
	s.price = cents
	s.price_set_by_player = true


## Fair price in cents (ECONOMY 4.4), with the weather weight for food and drink.
func fair_price(park: Park, s: Stall) -> int:
	if s.def.kind == "restroom":
		return RESTROOM_FAIR
	if s.def.kind == "food" or s.def.kind == "drink":
		# Base × (0.8 + 0.2 × weather weight), rounded down (ECONOMY 4.4). The
		# recipe changes both (FEATURES F9).
		var weight: int = weather_weight(park, s) if park != null else 1000
		return StallRecipes.base_price(s.def, s.recipe) * (800000 + 200 * weight) / 1000000
	return s.def.base_price


## The weather weight of what the stall sells (DESIGN 16.5), in thousandths,
## with its recipe (FEATURES F9). Pure.
func weather_weight(park: Park, s: Stall) -> int:
	var weight: int = park.weather.item_weight(s.def.weather)
	if s.recipe == StallRecipes.STANDARD:
		return weight
	return StallRecipes.weather_weight(weight, s.recipe, park.weather.temperature)


func suggested_price(park: Park, s: Stall) -> int:
	if s.def.kind == "restroom":
		return 0
	return RideMath.suggested(fair_price(park, s), 10)


## The path node in front of the counter at the stall's height, or 0. Pure.
func find_node(park: Park, s: Stall) -> int:
	var front: Vector2i = s.tile + World.DIRS[s.rot]
	var edge: int = (s.rot + 2) % 4
	for n: PathNode in park.world.paths.nodes_at(front):
		if n.kind != PathNode.KIND_PATH:
			continue
		var height: int = -1
		if n.slope < 0 or edge == (n.slope + 2) % 4:
			height = n.z
		elif edge == n.slope:
			height = n.z + 2
		if height == s.base_z:
			return n.id
	return 0


func has_room(s: Stall) -> bool:
	return s.open and s.node != 0 and s.queue.size() < line_max(s)


## Guests served at once: the definition's places, twice that with a second
## counter (FEATURES F8).
static func places_of(s: Stall) -> int:
	return maxi(1, s.def.places) * (2 if s.counters == 2 else 1)


## The most guests waiting in front of the counter (DESIGN 11.1, FEATURES F8).
static func line_max(s: Stall) -> int:
	return LINE_MAX_TWO if s.counters == 2 else LINE_MAX


## Running cost a month in cents (ECONOMY 6): half again with two counters.
static func monthly_cost(s: Stall) -> int:
	if s.counters == 2:
		return s.def.run_cost * COUNTER_RUN_PERCENT / 100
	return s.def.run_cost


## True for a food or drink stall or a shop, which may open a second
## counter. Not the restroom, first aid, cash machine, photo booth or kiosk
## (FEATURES F8). Pure.
static func takes_second_counter(def: StallDef) -> bool:
	return (def.kind == "food" or def.kind == "drink" or def.kind == "shop") and def.service_kind() == "" and def.umbrella_price == 0


## What a second counter costs: 60% of the build cost in whole dollars.
static func counter_price(def: StallDef) -> int:
	return (def.build_cost * COUNTER_PRICE_PERCENT / 100 + 50) / 100 * 100


func join(_park: Park, s: Stall, guest_id: int) -> bool:
	if not has_room(s) or s.queue.has(guest_id) or s.serving.has(guest_id):
		return false
	s.queue.append(guest_id)
	return true


func leave(park: Park, s: Stall, guest_id: int) -> void:
	var index: int = s.queue.find(guest_id)
	if index < 0:
		return
	s.queue.remove_at(index)
	_notify(park, s, index)


## Where place number index in the line stands, 0 at the counter.
func queue_place(_park: Park, s: Stall, index: int) -> Vector3:
	var dir: Vector2i = World.DIRS[s.rot]
	var center: Vector3 = Vector3(s.tile.x * World.TILE + 2.0, float(s.base_z), s.tile.y * World.TILE + 2.0)
	var out: float = 2.4 + LINE_SPACING * index
	return center + Vector3(dir.x * out, 0.0, dir.y * out)


func _notify(park: Park, s: Stall, from_index: int) -> void:
	for i: int in range(from_index, s.queue.size()):
		park.guests.queue_moved(park, s.queue[i], queue_place(park, s, i))


## Sends the line away. With everyone true, guests being served leave too.
func _dismiss(park: Park, s: Stall, everyone: bool) -> void:
	var line: PackedInt32Array = s.queue
	s.queue = PackedInt32Array()
	if everyone:
		line.append_array(s.serving)
		s.serving = PackedInt32Array()
		s.serve_end = PackedInt32Array()
	for guest_id: int in line:
		park.guests.queue_dismissed(park, guest_id)


func set_open(park: Park, s: Stall, open: bool) -> void:
	s.open = open
	if not open:
		_dismiss(park, s, false)


## Where events about the stall point the camera.
static func position_of(s: Stall) -> Vector3:
	return Vector3(s.tile.x * World.TILE + 2.0, float(s.base_z), s.tile.y * World.TILE + 2.0)


func to_dict() -> Dictionary:
	var list: Array = []
	for id: int in ids:
		var s: Stall = by_id[id]
		var item: Dictionary = {
			"id": s.id, "def": s.def.id, "name": s.name, "tile": SimRead.tile_to(s.tile), "base_z": s.base_z,
			"rot": s.rot, "open": s.open, "price": s.price, "price_set_by_player": s.price_set_by_player,
			"serving": Array(s.serving), "serve_end": Array(s.serve_end), "queue": Array(s.queue),
			"sold_total": s.sold_total, "sold_this_month": s.sold_this_month, "sold_last_month": s.sold_last_month,
			"paid": s.paid, "scenario_placed": s.scenario_placed, "built_tick": s.built_tick,
		}
		# Colors only when painted, so other parks save as they always did.
		if not PaintPalette.is_default(s.paint):
			item["paint"] = PaintPalette.to_save(s.paint)
		if s.music >= 0:
			item["music"] = s.music
		if s.counters == 2:
			item["counters"] = 2
		if s.recipe != StallRecipes.STANDARD:
			item["recipe"] = s.recipe
		list.append(item)
	var out: Dictionary = {"next_id": next_id, "stalls": list}
	if special_day >= 0:
		out["special"] = {"stall": special_stall, "day": special_day, "own_price": special_own_price, "own_set": special_own_set}
	return out


## Rebuilds every stall from a save. A stall the loader cannot keep is dropped
## like a ride (ARCHITECTURE 11): its tile is freed, what the player paid comes
## back, and a "stall.dropped" event names it. A bad entry in a list is
## skipped, never the whole stall.
func from_dict(park: Park, data: Dictionary) -> bool:
	var loaded: Dictionary[int, Stall] = {}
	var order: PackedInt32Array = PackedInt32Array()
	var lost: Array[Dictionary] = []
	var top_id: int = 0
	dropped = PackedStringArray()
	var big: int = 2147483647
	var now: int = park.clock.tick
	for item: Variant in SimRead.array_at(data, "stalls", MAX_STALLS):
		if not (item is Dictionary):
			return false
		var d: Dictionary = item
		top_id = maxi(top_id, SimRead.int_at(d, "id", 1, big, 0))
		var def: StallDef = park.defs.stall(SimRead.text_at(d, "def", ""))
		var tile_value: Variant = SimRead.tile(d.get("tile"))
		var id: int = SimRead.int_at(d, "id", 1, big, 0)
		if def == null or tile_value == null or id == 0:
			lost.append(d)
			continue
		if loaded.has(id) or (order.size() > 0 and id <= order[order.size() - 1]):
			return false
		var s: Stall = Stall.new()
		s.def = def
		s.id = id
		# Cleaned like a typed name (review 2026-12-24 L8).
		s.name = CommandInput.clean_text(SimRead.text_at(d, "name", def.name, 4000), RideArea.NAME_MAX)
		if s.name.is_empty():
			s.name = def.name
		s.tile = tile_value
		s.base_z = SimRead.int_at(d, "base_z", 0, 64, 0)
		s.rot = SimRead.int_at(d, "rot", 0, 3, 0)
		s.open = SimRead.bool_at(d, "open", true)
		s.price = SimRead.int_at(d, "price", 0, 4000, 0)
		s.price_set_by_player = SimRead.bool_at(d, "price_set_by_player", false)
		s.counters = 2 if SimRead.int_at(d, "counters", 1, 2, 1) == 2 and takes_second_counter(def) else 1
		# Guests being served keep their place with their end tick; a pair that
		# does not read is skipped, and no serving lasts longer than one serve.
		var serving: Array = SimRead.array_at(d, "serving", 64)
		var serve_end: Array = SimRead.array_at(d, "serve_end", 64)
		var longest: int = now + maxi(1, def.serve_s) * SimClock.TICKS_PER_SECOND
		for k: int in mini(serving.size(), serve_end.size()):
			if SimRead.is_int_in(serving[k], 1, big) and SimRead.is_int_in(serve_end[k], 0, big):
				if not s.serving.has(int(serving[k])) and s.serving.size() < places_of(s):
					s.serving.append(int(serving[k]))
					s.serve_end.append(mini(int(serve_end[k]), longest))
		for guest_id: int in SimRead.ints_kept(d.get("queue"), 1, big, 64):
			if not s.queue.has(guest_id) and not s.serving.has(guest_id):
				s.queue.append(guest_id)
		s.sold_total = SimRead.int_at(d, "sold_total", 0, big, 0)
		s.sold_this_month = SimRead.int_at(d, "sold_this_month", 0, big, 0)
		s.sold_last_month = SimRead.int_at(d, "sold_last_month", 0, big, 0)
		s.paid = SimRead.int_at(d, "paid", 0, SimRead.MAX_CENTS, 0)
		s.scenario_placed = SimRead.bool_at(d, "scenario_placed", false)
		s.built_tick = SimRead.int_at(d, "built_tick", 0, CheckedRead.MAX_TICK, 0)
		s.paint = PaintPalette.from_save(d.get("paint"), def.paint_slots.size())
		s.music = SimRead.int_at(d, "music", -1, RideStore.MUSIC_TUNES - 1, -1)
		# An unknown recipe, or one this stall does not offer, is the house one.
		var recipe: String = SimRead.text_at(d, "recipe", StallRecipes.STANDARD, 16)
		s.recipe = recipe if StallRecipes.offers(def, recipe) else StallRecipes.STANDARD
		loaded[s.id] = s
		order.append(s.id)
	by_id = loaded
	ids = order
	next_id = maxi(top_id + 1, SimRead.int_at(data, "next_id", 1, big, 1))
	_load_special(SimRead.dict_at(data, "special"))
	for d: Dictionary in lost:
		_drop(park, d)
	# The world saves stall elements itself. Nodes come back in relink().
	_paths_version = -1
	return true


## Today's special from a save. A stall that is gone or no longer food or
## drink is no special; the day stays, so it can not be changed twice.
func _load_special(d: Dictionary) -> void:
	special_day = SimRead.int_at(d, "day", -1, CheckedRead.MAX_TICK, -1)
	special_stall = SimRead.int_at(d, "stall", 0, 2147483647, 0)
	special_own_price = SimRead.int_at(d, "own_price", 0, 4000, 0)
	special_own_set = SimRead.bool_at(d, "own_set", false)
	if special_day < 0 or not can_be_special(stall(special_stall)):
		special_stall = 0


## Finds every stall's path piece again, as the tick does when the paths
## change. Called by the loader once the whole park is read.
func relink(park: Park) -> void:
	_paths_version = park.world.paths.version
	for id: int in ids:
		by_id[id].node = find_node(park, by_id[id])


## Frees the tile of a stall the loader could not keep, refunds it and tells
## the player. An id another loaded stall uses is left alone.
func _drop(park: Park, d: Dictionary) -> void:
	var id: int = SimRead.int_at(d, "id", 1, 2147483647, 0)
	var name: String = SimRead.text_at(d, "name", "A stall", 40)
	var refund: int = 0
	if not SimRead.bool_at(d, "scenario_placed", false):
		refund = SimRead.int_at(d, "paid", 0, SimRead.MAX_CENTS, 0)
	if id > 0 and not by_id.has(id):
		park.world.remove_elements(World.EL_STALL, id)
	if refund > 0:
		park.finance.add(park, "L16", refund, id)
	dropped.append(name)
	park.events.push("stall.dropped", {"stall": id, "name": name, "refund": refund})
