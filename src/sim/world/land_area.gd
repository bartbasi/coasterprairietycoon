# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name LandArea
extends CommandArea
## Terrain, water and land commands (DESIGN 5.2 to 5.5, ECONOMY 2.3). Use the
## static functions to make them.
##
## A selection is a rectangle of tiles. Its corners are every corner of those
## tiles, so a 3 by 3 selection moves 16 corners.
## - land_raise moves every selected corner up or down by the same steps.
## - land_level sets every selected corner to one height.
## - land_smooth moves each selected corner 1 m toward the mean of its four
##   neighbors (more than half a meter away, or it stays).
## - land_shape sets the corners it lists, each to its own height: what the
##   game's own planners make (GateGround), priced and undone like the rest.
## - water_set sets the water level of the selected tiles. A tile whose ground
##   is all at or above the level is dry (level 0).
## - land_buy buys tiles that are for sale.
## - land_paint sets the ground paint of the selected tiles (DESIGN 5.2):
##   owned tiles only; others in the rectangle are skipped. It costs
##   paint_cost_per_tile for each tile whose paint changes (ECONOMY 2.3,
##   $2 until the balance file says otherwise), nothing in the scenario
##   editor. Its undo, land_unpaint, puts the old paint back and refunds.
## After a terrain change, corners outside the selection move by the least
## amount that keeps every tile within the 4 m rule, one ring at a time, lower
## y then lower x within a ring (DESIGN 5.3, 1.7).
##
## A change is refused as a whole (DESIGN 5.3, 5.4) when a moved corner or a
## changed water tile is on land the park does not own, when something rests
## on the ground of a tile with a moved corner, when the new ground would cut
## through something above or below it, or when water would reach something
## that must stay 1 m above it.
##
## Errors. result.error is a stable code; result.data says where and what:
## "tile" (Vector2i), "blocker" (World.blocker() shape with "name" when the
## thing has one), "bad" (up to MAX_BAD refused tiles, for the preview).
## Codes: bad_value, off_map, not_owned (data "pushed": true when only the
## 4 m rule took the change there), ground (something rests on the ground),
## cuts (the new ground would pass through something), water (the water would
## reach something), needs_water (a water plant would be left dry), too_high,
## too_low, too_steep, no_change, no_cash, not_for_sale (data "owned": true
## when the park owns it already), cannot_sell, changed, blocked.
##
## A good result's data: "corners" [[cx, cy, old, new], ...] and "water"
## [[x, y, old, new], ...] in y then x order, "pushed" (corners moved by the
## 4 m rule), "meters" (meters moved in all), "warnings" [{"kind": "dock",
## "ride": id, "name": text, "error": BoatHire.dock_problem() code}] for a boat
## dock that would lose its lake.
##
## Undo. Applying a change fills result.inverse with a land_restore that puts
## the old heights back and refunds 100% (DESIGN 21.2). It is refused when the
## heights have changed since ("changed") or something now stands in the way.
## A purchase's inverse is a land_unbuy, refused once something is built there.
## The undo commands have inverses too, so a refused step later in the same
## undo can be rolled back: a land_restore or land_unpaint that paid back R
## gives one the other way with "charge" R, which charges instead of paying
## back, and one with a charge gives one with "refund" capped at it. A
## land_unbuy gives a land_buy marked "undo". "sum_checked" skips an undo's
## own cash check (WorldArea, ToolHost.undo).
## Ground may rise to just touch a raised path, ride or other object from
## below. Touching, it rests on the ground and blocks later changes, so the
## change lists those objects in data "touched" [[kind, id], ...] and its
## land_restore carries the list: the undo may take the ground away from
## under them again.

## ECONOMY 2.3 in cents. data/balance/ may override them by
## [terrain_cost_per_corner_m] and [water_cost_per_tile_m].
const TERRAIN_PER_M: int = 300
const WATER_PER_M: int = 800
const L_WORK: String = "L23"
const L_LAND: String = "L24"
## The most two corners of one tile may differ (DESIGN 5.2).
const TILE_RULE: int = 4
## Far ceilings: corners or tiles listed in one command, refused tiles listed
## for the preview.
const MAX_LIST: int = (World.MAX_SIZE + 1) * (World.MAX_SIZE + 1)
const MAX_BAD: int = 64
## Ground paint values (World.paint): grass, short grass, sand, dirt, rock.
const PAINT_KINDS: int = 5
## ECONOMY 2.3: $2 per tile whose paint changes.
const PAINT_PER_TILE: int = 200


static func raise(rect: Rect2i, steps: int) -> Dictionary:
	return {"type": "land_raise", "x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y, "steps": steps}


static func level(rect: Rect2i, height: int) -> Dictionary:
	return {"type": "land_level", "x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y, "height": height}


## Each corner listed as [cx, cy, height] set to its height (GateGround).
static func shape(corners: Array) -> Dictionary:
	return {"type": "land_shape", "corners": corners}


static func smooth(rect: Rect2i) -> Dictionary:
	return {"type": "land_smooth", "x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y}


static func water(rect: Rect2i, level_m: int) -> Dictionary:
	return {"type": "water_set", "x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y, "level": level_m}


## Ground paint on a rectangle (0 grass, 1 short grass, 2 sand, 3 dirt,
## 4 rock). One action for undo.
static func paint(rect: Rect2i, surface: int) -> Dictionary:
	return {"type": "land_paint", "x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y, "surface": surface}


static func paint_per_tile(park: Park) -> int:
	return WorldArea._balance(park, "paint_cost_per_tile", PAINT_PER_TILE)


static func buy(tiles: Array[Vector2i]) -> Dictionary:
	var list: Array = []
	for t: Vector2i in tiles:
		list.append([t.x, t.y])
	return {"type": "land_buy", "tiles": list}


## The water level a selection starts from: the highest level among its water
## tiles, or the lowest ground in it when it holds no water. The water tool
## adds its steps to this. Pure.
static func water_base(w: World, rect: Rect2i) -> int:
	var wet: int = -1
	var low: int = World.MAX_HEIGHT
	for y: int in range(maxi(rect.position.y, 0), mini(rect.end.y, w.height)):
		for x: int in range(maxi(rect.position.x, 0), mini(rect.end.x, w.width)):
			var t: Vector2i = Vector2i(x, y)
			low = mini(low, w.tile_low(t))
			if w.is_water(t):
				wet = maxi(wet, w.water_level(t))
	return wet if wet >= 0 else low


## Cost of moving one corner one meter, and of one tile of water one meter.
static func terrain_per_m(park: Park) -> int:
	return WorldArea._balance(park, "terrain_cost_per_corner_m", TERRAIN_PER_M)


static func water_per_m(park: Park) -> int:
	return WorldArea._balance(park, "water_cost_per_tile_m", WATER_PER_M)


func types() -> PackedStringArray:
	return PackedStringArray(["land_raise", "land_level", "land_smooth", "land_shape", "water_set", "land_restore", "land_buy", "land_unbuy", "land_paint", "land_unpaint"])


func check(park: Park, command: Dictionary) -> CommandResult:
	return _plan(park, command)


func apply(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _plan(park, command)
	if not result.ok:
		return result
	var w: World = park.world
	var type: String = str(command["type"])
	if type == "land_paint" or type == "land_unpaint":
		var changes: Array = result.data["changes"]
		var back: Array = []
		for v: Variant in changes:
			var e: Array = v
			w.paint[int(e[1]) * w.width + int(e[0])] = int(e[3])
			# The views redraw the chunk; the ride bonuses do not read paint.
			w.mark_dirty(World.LAYER_TERRAIN, Vector2i(int(e[0]), int(e[1])), false)
			back.append([e[0], e[1], e[3], e[2]])
		if type == "land_paint":
			if result.cost > 0:
				park.finance.add(park, L_WORK, -result.cost)
			result.inverse = [{"type": "land_unpaint", "tiles": back, "undo": true}]
		else:
			if result.refund > 0:
				park.finance.add(park, L_WORK, result.refund)
			if result.cost > 0:
				park.finance.add(park, L_WORK, -result.cost)
			result.inverse = [_turned({"type": "land_unpaint", "tiles": back, "undo": true}, result)]
		park.events.push("land.painted", {"tiles": changes.size(), "cost": result.cost, "refund": result.refund})
		result.data.erase("changes")
		return result
	if type == "land_buy" or type == "land_unbuy":
		var bought: bool = type == "land_buy"
		var list: Array = result.data["list"]
		for v: Variant in list:
			w.set_owned(v, bought)
		if bought:
			park.finance.add(park, L_LAND, -result.cost)
			result.inverse = [{"type": "land_unbuy", "tiles": command["tiles"], "undo": true}]
			park.events.push("land.bought", {"tiles": list.size(), "cost": result.cost})
		else:
			park.finance.add(park, L_LAND, result.refund)
			result.inverse = [{"type": "land_buy", "tiles": command["tiles"], "undo": true}]
			park.events.push("land.unbought", {"tiles": list.size(), "refund": result.refund})
		result.data.erase("list")
		return result
	var corners: Array = result.data["corners"]
	var waters: Array = result.data["water"]
	var back_corners: Array = []
	var back_water: Array = []
	for c: Variant in corners:
		var e: Array = c
		w.set_corner(int(e[0]), int(e[1]), int(e[3]))
		back_corners.append([e[0], e[1], e[3], e[2]])
	for c: Variant in waters:
		var e: Array = c
		w.set_water(Vector2i(int(e[0]), int(e[1])), int(e[3]))
		back_water.append([e[0], e[1], e[3], e[2]])
	if type == "land_restore":
		if result.refund > 0:
			park.finance.add(park, L_WORK, result.refund)
		if result.cost > 0:
			park.finance.add(park, L_WORK, -result.cost)
		result.inverse = [_turned(_restore_of(back_corners, back_water, result), result)]
	else:
		if result.cost > 0:
			park.finance.add(park, L_WORK, -result.cost)
		result.inverse = [_restore_of(back_corners, back_water, result)]
	park.events.push("land.changed", {"corners": corners.size(), "water": waters.size(), "cost": result.cost, "refund": result.refund})
	return result


# Planning (pure) -----------------------------------------------------------


## The land_restore that puts back the corners and water a change moved, with
## the objects the change brought the ground up against.
static func _restore_of(back_corners: Array, back_water: Array, result: CommandResult) -> Dictionary:
	var out: Dictionary = {"type": "land_restore", "corners": back_corners, "water": back_water, "undo": true}
	if result.data.has("touched"):
		out["touched"] = result.data["touched"]
	return out


## A key for one object of World.elements_at(), for the "touched" lists.
static func _touch_key(kind: int, id: int) -> int:
	return id * 8 + kind


## The inverse of an undo land command that ran with result: what it paid
## back becomes a charge, what it charged caps the refund. Pure.
static func _turned(inverse: Dictionary, result: CommandResult) -> Dictionary:
	if result.cost > 0:
		inverse["refund"] = result.cost
	else:
		inverse["charge"] = result.refund
	return inverse


## Applies an undo land command's "charge" or "refund" cap to its result:
## with a charge it pays nothing back and costs the charge, checked against
## the cash unless the undo's sum was checked. Pure.
static func _undo_money(park: Park, command: Dictionary, out: CommandResult) -> CommandResult:
	if command.has("charge"):
		if not CommandInput.has_int(command, "charge", 0, 1000000000):
			return CommandResult.failure("bad_value", {"field": "charge"})
		var charge: int = int(command["charge"])
		if charge > 0 and not CommandInput.get_bool(command, "sum_checked") and not park.finance.can_pay(charge):
			return CommandResult.failure("no_cash", {"cash": park.finance.cash, "cost": charge}, charge)
		out.cost = charge
		out.refund = 0
		return out
	if command.has("refund"):
		if not CommandInput.has_int(command, "refund", 0, 1000000000):
			return CommandResult.failure("bad_value", {"field": "refund"})
		out.refund = mini(out.refund, int(command["refund"]))
	return out


func _plan(park: Park, command: Dictionary) -> CommandResult:
	var type: String = str(command.get("type", ""))
	match type:
		"land_raise", "land_level", "land_smooth":
			return _plan_terrain(park, command, type)
		"land_shape":
			return _plan_shape(park, command)
		"water_set":
			return _plan_water(park, command)
		"land_restore":
			return _plan_restore(park, command)
		"land_buy":
			return _plan_buy(park, command)
		"land_unbuy":
			return _plan_unbuy(park, command)
		"land_paint":
			return _plan_paint(park, command)
		"land_unpaint":
			return _plan_unpaint(park, command)
	return CommandResult.failure("unknown_command")


## The rectangle of a command, inside the map, or a refusal.
static func _rect(w: World, command: Dictionary) -> Variant:
	if not (CommandInput.has_int(command, "x", -1000000, 1000000) and CommandInput.has_int(command, "y", -1000000, 1000000)
			and CommandInput.has_int(command, "w", 1, World.MAX_SIZE) and CommandInput.has_int(command, "h", 1, World.MAX_SIZE)):
		return CommandResult.failure("bad_value")
	var rect: Rect2i = Rect2i(int(command["x"]), int(command["y"]), int(command["w"]), int(command["h"]))
	if not w.in_map(rect.position) or not w.in_map(rect.end - Vector2i.ONE):
		return CommandResult.failure("off_map", {"tile": rect.position})
	return rect


func _plan_terrain(park: Park, command: Dictionary, type: String) -> CommandResult:
	var w: World = park.world
	var got: Variant = _rect(w, command)
	if got is CommandResult:
		return got
	var rect: Rect2i = got
	var row: int = w.width + 1
	var next: Dictionary[int, int] = {}
	var keys: PackedInt32Array = PackedInt32Array()
	var steps: int = 0
	var target: int = 0
	if type == "land_raise":
		if not CommandInput.has_int(command, "steps", -World.MAX_HEIGHT, World.MAX_HEIGHT) or int(command["steps"]) == 0:
			return CommandResult.failure("bad_value", {"field": "steps"})
		steps = int(command["steps"])
	elif type == "land_level":
		if not CommandInput.has_int(command, "height", 0, World.MAX_HEIGHT):
			return CommandResult.failure("bad_value", {"field": "height"})
		target = int(command["height"])
	for cy: int in range(rect.position.y, rect.end.y + 1):
		for cx: int in range(rect.position.x, rect.end.x + 1):
			var h: int = w.corner(cx, cy)
			var nh: int = h
			match type:
				"land_raise":
					nh = h + steps
				"land_level":
					nh = target
				"land_smooth":
					nh = h + _smooth_step(w, cx, cy)
			if nh > World.MAX_HEIGHT:
				return CommandResult.failure("too_high", {"top": World.MAX_HEIGHT, "tile": _tile_of(w, cx, cy)})
			if nh < 0:
				return CommandResult.failure("too_low", {"tile": _tile_of(w, cx, cy)})
			next[cy * row + cx] = nh
			keys.append(cy * row + cx)
	var selected: int = keys.size()
	var spread: Dictionary = _spread(w, rect, next, keys)
	if not spread.is_empty():
		return CommandResult.failure("too_steep", spread)
	keys.sort()
	var corners: Array = []
	var pushed: int = 0
	var meters: int = 0
	var x0: int = rect.position.x
	var y0: int = rect.position.y
	for key: int in keys:
		var cx: int = key % row
		var cy: int = key / row
		var old: int = w.corner(cx, cy)
		var nh: int = next[key]
		if nh == old:
			continue
		corners.append([cx, cy, old, nh])
		meters += absi(nh - old)
		if cx < x0 or cy < y0 or cx > rect.end.x or cy > rect.end.y:
			pushed += 1
	if corners.is_empty():
		return CommandResult.failure("no_change")
	var cost: int = meters * terrain_per_m(park)
	var out: CommandResult = _finish(park, corners, [], cost, 0, false, rect)
	if out.ok or out.error == "no_cash":
		out.data["pushed"] = pushed
		out.data["meters"] = meters
		out.data["selected"] = selected
	return out


## A land_shape: the corners listed, each to its height, then the 4 m rule
## outside the box around them, as for a selection. A corner inside that box
## that is not listed stays, and a tile it leaves too steep refuses the
## change. Pure.
func _plan_shape(park: Park, command: Dictionary) -> CommandResult:
	var w: World = park.world
	var raw: Variant = command.get("corners")
	if not (raw is Array) or (raw as Array).is_empty() or (raw as Array).size() > MAX_LIST:
		return CommandResult.failure("bad_value", {"field": "corners"})
	var row: int = w.width + 1
	var next: Dictionary[int, int] = {}
	var keys: PackedInt32Array = PackedInt32Array()
	var lo: Vector2i = Vector2i(w.width, w.height)
	var hi: Vector2i = Vector2i(0, 0)
	for v: Variant in raw:
		if not (v is Array) or (v as Array).size() != 3:
			return CommandResult.failure("bad_value", {"field": "corners"})
		var e: Array = v
		if not (CommandInput.is_int(e[0], 0, w.width) and CommandInput.is_int(e[1], 0, w.height)):
			return CommandResult.failure("off_map", {"field": "corners"})
		if not CommandInput.is_int(e[2], -World.MAX_HEIGHT, 2 * World.MAX_HEIGHT):
			return CommandResult.failure("bad_value", {"field": "corners"})
		var cx: int = int(e[0])
		var cy: int = int(e[1])
		var nh: int = int(e[2])
		if nh > World.MAX_HEIGHT:
			return CommandResult.failure("too_high", {"top": World.MAX_HEIGHT, "tile": _tile_of(w, cx, cy)})
		if nh < 0:
			return CommandResult.failure("too_low", {"tile": _tile_of(w, cx, cy)})
		var key: int = cy * row + cx
		if next.has(key):
			return CommandResult.failure("bad_value", {"field": "corners"})
		next[key] = nh
		keys.append(key)
		lo = Vector2i(mini(lo.x, cx), mini(lo.y, cy))
		hi = Vector2i(maxi(hi.x, cx), maxi(hi.y, cy))
	var box: Rect2i = Rect2i(lo, hi - lo)
	var spread: Dictionary = _spread(w, box, next, keys)
	if not spread.is_empty():
		return CommandResult.failure("too_steep", spread)
	keys.sort()
	var corners: Array = []
	var meters: int = 0
	var pushed: int = 0
	for key: int in keys:
		var cx: int = key % row
		var cy: int = key / row
		var old: int = w.corner(cx, cy)
		var nh: int = next[key]
		if nh == old:
			continue
		corners.append([cx, cy, old, nh])
		meters += absi(nh - old)
		if cx < box.position.x or cy < box.position.y or cx > box.end.x or cy > box.end.y:
			pushed += 1
	if corners.is_empty():
		return CommandResult.failure("no_change")
	var cost: int = meters * terrain_per_m(park)
	var out: CommandResult = _finish(park, corners, [], cost, 0, false, box)
	if out.ok or out.error == "no_cash":
		out.data["pushed"] = pushed
		out.data["meters"] = meters
		out.data["selected"] = (raw as Array).size()
	return out


## Smoothing one corner: +1, -1 or 0 toward the mean of its neighbors.
static func _smooth_step(w: World, cx: int, cy: int) -> int:
	var h: int = w.corner(cx, cy)
	var n: int = 0
	var sum: int = 0
	for d: Vector2i in World.DIRS:
		var ox: int = cx + d.x
		var oy: int = cy + d.y
		if ox < 0 or oy < 0 or ox > w.width or oy > w.height:
			continue
		n += 1
		sum += w.corner(ox, oy)
	if n == 0:
		return 0
	var diff: int = sum - n * h
	if 2 * diff > n:
		return 1
	if 2 * diff < -n:
		return -1
	return 0


## The tile a corner belongs to for messages: the one to its south east,
## clamped into the map.
static func _tile_of(w: World, cx: int, cy: int) -> Vector2i:
	return Vector2i(clampi(cx, 0, w.width - 1), clampi(cy, 0, w.height - 1))


## Pushes corners outside the selection by the least amount that keeps the
## 4 m rule (DESIGN 5.3). Ring k is the corners at k steps from the selection.
## A corner looks only at corners already settled: the selection, nearer
## rings, and corners of its own ring that come first (lower y, then lower x).
## It moves into the range those allow, the least it can. When a ring moves
## nothing, the rest of the map is untouched. next and keys get the pushed
## corners. Returns {} or {"tile": ...} when no height would do.
static func _spread(w: World, rect: Rect2i, next: Dictionary[int, int], keys: PackedInt32Array) -> Dictionary:
	var row: int = w.width + 1
	var x0: int = rect.position.x
	var y0: int = rect.position.y
	var x1: int = rect.end.x
	var y1: int = rect.end.y
	var k: int = 1
	while true:
		var gx0: int = x0 - k
		var gy0: int = y0 - k
		var gx1: int = x1 + k
		var gy1: int = y1 + k
		if gx0 < 0 and gy0 < 0 and gx1 > w.width and gy1 > w.height:
			break
		var moved: bool = false
		for cy: int in range(maxi(gy0, 0), mini(gy1, w.height) + 1):
			var edge_row: bool = cy == gy0 or cy == gy1
			var xs: PackedInt32Array = PackedInt32Array()
			if edge_row:
				for cx: int in range(maxi(gx0, 0), mini(gx1, w.width) + 1):
					xs.append(cx)
			else:
				if gx0 >= 0:
					xs.append(gx0)
				if gx1 <= w.width:
					xs.append(gx1)
			for cx: int in xs:
				var lo: int = -1000
				var hi: int = 1000
				for ty: int in [cy - 1, cy]:
					for tx: int in [cx - 1, cx]:
						if tx < 0 or ty < 0 or tx >= w.width or ty >= w.height:
							continue
						for oy: int in [ty, ty + 1]:
							for ox: int in [tx, tx + 1]:
								if ox == cx and oy == cy:
									continue
								var d: int = maxi(maxi(x0 - ox, ox - x1), maxi(y0 - oy, oy - y1))
								if d > k or (d == k and (oy > cy or (oy == cy and ox > cx))):
									continue
								var ho: int = next.get(oy * row + ox, w.corner(ox, oy))
								lo = maxi(lo, ho - TILE_RULE)
								hi = mini(hi, ho + TILE_RULE)
				if lo > hi:
					return {"tile": _tile_of(w, cx, cy)}
				var h: int = w.corner(cx, cy)
				var nh: int = clampi(h, lo, hi)
				if nh != h:
					next[cy * row + cx] = nh
					keys.append(cy * row + cx)
					moved = true
		if not moved:
			break
		k += 1
	return {}


func _plan_water(park: Park, command: Dictionary) -> CommandResult:
	var w: World = park.world
	var got: Variant = _rect(w, command)
	if got is CommandResult:
		return got
	var rect: Rect2i = got
	if not CommandInput.has_int(command, "level", 0, World.MAX_HEIGHT):
		return CommandResult.failure("bad_value", {"field": "level"})
	var target: int = int(command["level"])
	var waters: Array = []
	var meters: int = 0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var t: Vector2i = Vector2i(x, y)
			var low: int = w.tile_low(t)
			var old: int = w.water_level(t)
			var nw: int = target if target > low else 0
			var was: int = old if old > low else low
			var now: int = nw if nw > low else low
			if was == now:
				continue
			waters.append([x, y, old, nw])
			meters += absi(now - was)
	if waters.is_empty():
		return CommandResult.failure("no_change")
	var out: CommandResult = _finish(park, [], waters, meters * water_per_m(park), 0, false)
	if out.ok or out.error == "no_cash":
		out.data["meters"] = meters
		out.data["level"] = target
	return out


## Undo of a terrain or water change: the corners and water levels as they
## were. Each entry is [x, y, now, back]: the value it must have now and the
## one it gets back. The refund is worked out here, never read from the
## command, and is never more than the park has spent on landscaping.
func _plan_restore(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.get_bool(command, "undo"):
		return CommandResult.failure("bad_value", {"field": "undo"})
	var w: World = park.world
	var raw_c: Variant = command.get("corners", [])
	var raw_w: Variant = command.get("water", [])
	if not (raw_c is Array) or not (raw_w is Array) or (raw_c as Array).size() > MAX_LIST or (raw_w as Array).size() > MAX_LIST:
		return CommandResult.failure("bad_value")
	if (raw_c as Array).is_empty() and (raw_w as Array).is_empty():
		return CommandResult.failure("bad_value")
	var corners: Array = []
	var waters: Array = []
	var seen: Dictionary[int, bool] = {}
	var meters: int = 0
	for v: Variant in raw_c:
		if not (v is Array) or (v as Array).size() != 4:
			return CommandResult.failure("bad_value")
		var e: Array = v
		if not (CommandInput.is_int(e[0], 0, w.width) and CommandInput.is_int(e[1], 0, w.height)
				and CommandInput.is_int(e[2], 0, World.MAX_HEIGHT) and CommandInput.is_int(e[3], 0, World.MAX_HEIGHT)):
			return CommandResult.failure("bad_value")
		var cx: int = int(e[0])
		var cy: int = int(e[1])
		var key: int = cy * (w.width + 1) + cx
		if seen.has(key):
			return CommandResult.failure("bad_value")
		seen[key] = true
		if w.corner(cx, cy) != int(e[2]):
			return CommandResult.failure("changed", {"tile": _tile_of(w, cx, cy)})
		if int(e[2]) != int(e[3]):
			corners.append([cx, cy, int(e[2]), int(e[3])])
			meters += absi(int(e[3]) - int(e[2]))
	var water_m: int = 0
	var seen_w: Dictionary[int, bool] = {}
	for v: Variant in raw_w:
		if not (v is Array) or (v as Array).size() != 4:
			return CommandResult.failure("bad_value")
		var e: Array = v
		if not (CommandInput.is_int(e[0], 0, w.width - 1) and CommandInput.is_int(e[1], 0, w.height - 1)
				and CommandInput.is_int(e[2], 0, World.MAX_HEIGHT) and CommandInput.is_int(e[3], 0, World.MAX_HEIGHT)):
			return CommandResult.failure("bad_value")
		var t: Vector2i = Vector2i(int(e[0]), int(e[1]))
		var key: int = t.y * w.width + t.x
		if seen_w.has(key):
			return CommandResult.failure("bad_value")
		seen_w[key] = true
		if w.water_level(t) != int(e[2]):
			return CommandResult.failure("changed", {"tile": t})
		if int(e[2]) != int(e[3]):
			waters.append([t.x, t.y, int(e[2]), int(e[3])])
	corners.sort_custom(_before)
	waters.sort_custom(_before)
	var allowed: Dictionary[int, bool] = {}
	var raw_t: Variant = command.get("touched", [])
	if not (raw_t is Array) or (raw_t as Array).size() > MAX_LIST:
		return CommandResult.failure("bad_value", {"field": "touched"})
	for v: Variant in raw_t:
		if not (v is Array) or (v as Array).size() != 2:
			return CommandResult.failure("bad_value", {"field": "touched"})
		var e: Array = v
		if not (CommandInput.is_int(e[0], 0, World.EL_GATE) and CommandInput.is_int(e[1], 0, 1000000000)):
			return CommandResult.failure("bad_value", {"field": "touched"})
		allowed[_touch_key(int(e[0]), int(e[1]))] = true
	var out: CommandResult = _finish(park, corners, waters, 0, 0, true, Rect2i(), allowed)
	if not out.ok:
		return out
	# Water meters are counted with the ground as it will be, as the change was.
	var next: Dictionary[int, int] = {}
	for c: Variant in corners:
		next[int(c[1]) * (w.width + 1) + int(c[0])] = int(c[3])
	for c: Variant in waters:
		var t: Vector2i = Vector2i(int(c[0]), int(c[1]))
		var low: int = _low_after(w, t, next)
		var was: int = maxi(int(c[2]), low)
		var now: int = maxi(int(c[3]), low)
		water_m += absi(now - was)
	var refund: int = meters * terrain_per_m(park) + water_m * water_per_m(park)
	refund = mini(refund, maxi(0, -park.finance.life_total(L_WORK)))
	out.refund = refund
	return _undo_money(park, command, out)


static func _before(a: Variant, b: Variant) -> bool:
	var ea: Array = a
	var eb: Array = b
	return int(ea[1]) < int(eb[1]) or (int(ea[1]) == int(eb[1]) and int(ea[0]) < int(eb[0]))


## Checks every tile a change touches and builds the result. corners and
## waters are the changes, [x, y, old, new], in y then x order. restore is
## true for an undo, which never pushes corners: a tile that would break the
## 4 m rule then means the land changed since. allowed holds the _touch_key
## of each object a restore may take the ground away from ("touched"). Pure.
func _finish(park: Park, corners: Array, waters: Array, cost: int, refund: int, restore: bool, selection: Rect2i = Rect2i(), allowed: Dictionary[int, bool] = {}) -> CommandResult:
	var w: World = park.world
	var row: int = w.width + 1
	var next: Dictionary[int, int] = {}
	var water_next: Dictionary[int, int] = {}
	var tiles: Dictionary[int, bool] = {}
	var order: PackedInt32Array = PackedInt32Array()
	for c: Variant in corners:
		var e: Array = c
		var cx: int = int(e[0])
		var cy: int = int(e[1])
		next[cy * row + cx] = int(e[3])
		for ty: int in [cy - 1, cy]:
			for tx: int in [cx - 1, cx]:
				if tx >= 0 and ty >= 0 and tx < w.width and ty < w.height and not tiles.has(ty * w.width + tx):
					tiles[ty * w.width + tx] = true
					order.append(ty * w.width + tx)
	for c: Variant in waters:
		var e: Array = c
		var key: int = int(e[1]) * w.width + int(e[0])
		water_next[key] = int(e[3])
		if not tiles.has(key):
			tiles[key] = true
			order.append(key)
	order.sort()
	# Land under a wall or fence on a tile edge stays put (DESIGN 18.1).
	if w.has_edge_pieces():
		for c: Variant in corners:
			var e: Array = c
			var cx: int = int(e[0])
			var cy: int = int(e[1])
			if int(e[3]) == w.corner(cx, cy):
				continue
			var walls: PackedInt32Array = w.edge_pieces_at_corner(cx, cy)
			if walls.is_empty():
				continue
			var item: Dictionary = w.scenery_item(walls[0])
			var tile: Vector2i = item["tile"]
			return CommandResult.failure("wall", {"tile": tile, "edge": int(item["edge"]), "level": int(item["level"]),
				"blocker": WorldArea._named(park, {"kind": World.EL_SCENERY, "id": walls[0]}), "bad": [tile]}, cost)
	var first: Dictionary = {}
	var bad: Array[Vector2i] = []
	var touched: Array = []
	for index: int in order:
		var t: Vector2i = Vector2i(index % w.width, index / w.width)
		var problem: Dictionary = _tile_problem(park, t, next, water_next, restore, allowed, touched)
		if str(problem.get("error", "")) == "not_owned" and selection.size.x > 0:
			# No selected corner on this tile: only the 4 m rule took the change here.
			problem["pushed"] = t.x < selection.position.x - 1 or t.y < selection.position.y - 1 or t.x > selection.end.x or t.y > selection.end.y
		if problem.is_empty():
			continue
		if first.is_empty():
			first = problem
		if bad.size() < MAX_BAD:
			bad.append(t)
	if not first.is_empty():
		var code: String = str(first["error"])
		first.erase("error")
		first["bad"] = bad
		return CommandResult.failure(code, first, cost)
	var data: Dictionary = {"corners": corners, "water": waters, "tiles": order.size()}
	if not touched.is_empty():
		data["touched"] = touched
	data["warnings"] = _dock_warnings(park, corners, waters, [], false)
	if cost > 0 and not park.finance.can_pay(cost):
		data["cash"] = park.finance.cash
		data["cost"] = cost
		return CommandResult.failure("no_cash", data, cost)
	return CommandResult.success(cost, refund, data)


## The lowest corner of a tile with the new heights in next.
static func _low_after(w: World, t: Vector2i, next: Dictionary[int, int]) -> int:
	var row: int = w.width + 1
	var low: int = World.MAX_HEIGHT
	for oy: int in [t.y, t.y + 1]:
		for ox: int in [t.x, t.x + 1]:
			low = mini(low, next.get(oy * row + ox, w.corner(ox, oy)))
	return low


## Why one tile cannot take the change, as {"error": code, "tile", ...}, or
## an empty dictionary. Appends [kind, id] to touched, once each, for an
## object the new ground comes up to touch from below. Pure for the park.
func _tile_problem(park: Park, t: Vector2i, next: Dictionary[int, int], water_next: Dictionary[int, int], restore: bool,
		allowed: Dictionary[int, bool], touched: Array) -> Dictionary:
	var w: World = park.world
	var row: int = w.width + 1
	var old_low: int = World.MAX_HEIGHT
	var old_top: int = 0
	var new_low: int = World.MAX_HEIGHT
	var new_top: int = 0
	var terrain_changed: bool = false
	for oy: int in [t.y, t.y + 1]:
		for ox: int in [t.x, t.x + 1]:
			var h: int = w.corner(ox, oy)
			var nh: int = next.get(oy * row + ox, h)
			old_low = mini(old_low, h)
			old_top = maxi(old_top, h)
			new_low = mini(new_low, nh)
			new_top = maxi(new_top, nh)
			if nh != h:
				terrain_changed = true
	if not w.is_owned(t):
		return {"error": "not_owned", "tile": t}
	if new_top - new_low > TILE_RULE:
		return {"error": "changed" if restore else "too_steep", "tile": t}
	var index: int = t.y * w.width + t.x
	var old_w: int = w.water[index]
	var new_w: int = water_next.get(index, old_w)
	var old_wet: bool = old_w > old_low
	var new_wet: bool = new_w > new_low
	var water_changed: bool = old_wet != new_wet or (new_wet and new_w != old_w)
	if not terrain_changed and not water_changed:
		return {}
	if water_changed and new_wet and w.has_edge_pieces():
		# A wall or fence stands on dry land (DESIGN 18.1a): water does not
		# rise onto the tile it belongs to.
		for side: int in 4:
			for id: int in w.edge_pieces(t, side):
				if id == 0:
					continue
				var item: Dictionary = w.scenery_item(id)
				if item["tile"] == t and not _water_plant(park, {"kind": World.EL_SCENERY, "id": id}):
					return {"error": "wall", "tile": t, "edge": side, "level": int(item["level"]),
						"blocker": WorldArea._named(park, {"kind": World.EL_SCENERY, "id": id})}
	for e: Dictionary in w.elements_at(t):
		var from: int = int(e["from"])
		var to: int = int(e["to"])
		var problem: Dictionary = {}
		if terrain_changed:
			var key: int = _touch_key(int(e["kind"]), int(e["id"]))
			var posts: bool = WorldArea.on_posts(park, e) or WorldArea.roof_on_walls(park, e)
			if to <= old_low:
				# Below the ground: the new ground may not cut down into it.
				if new_low < to:
					problem = {"error": "cuts", "tile": t, "blocker": WorldArea._named(park, e)}
			elif restore and from == old_top and not posts and allowed.has(key):
				# The change being undone brought the ground up to it: the
				# undo may take it away again.
				if new_top > from:
					problem = {"error": "cuts", "tile": t, "blocker": WorldArea._named(park, e), "height": from}
			elif from <= old_top or posts:
				# A roof on posts rests on the ground too (SceneryDef.over_path).
				problem = {"error": "ground", "tile": t, "blocker": WorldArea._named(park, e)}
			elif new_top > from:
				problem = {"error": "cuts", "tile": t, "blocker": WorldArea._named(park, e), "height": from}
			elif new_top == from and not touched.has([int(e["kind"]), int(e["id"])]):
				touched.append([int(e["kind"]), int(e["id"])])
		if problem.is_empty() and water_changed:
			if _water_plant(park, e):
				if not new_wet:
					problem = {"error": "needs_water", "tile": t, "blocker": WorldArea._named(park, e)}
			elif new_wet and from < new_w + 1 and not (w.underground and to <= new_low):
				# A tunnel may lie under a lake while ground still covers it
				# (DESIGN 5.9).
				problem = {"error": "water", "tile": t, "blocker": WorldArea._named(park, e)}
		if problem.is_empty():
			continue
		# A map tree or plant in the way is cleared with the change
		# (TreeClearing, DESIGN 5.8).
		if w.ghost_on and int(e["kind"]) == World.EL_SCENERY and w.ghost_skip(int(e["id"])):
			continue
		return problem
	return {}


## True for scenery that stands in water (lily pads, ROSTER 11).
static func _water_plant(park: Park, e: Dictionary) -> bool:
	if int(e["kind"]) != World.EL_SCENERY:
		return false
	var item: Dictionary = park.world.scenery_item(int(e["id"]))
	var def: SceneryDef = park.defs.scenery_item(str(item.get("def", "")))
	return def != null and WorldArea.scenery_on_water(def)


## Boat docks that stand on the shore of their lake now and would not after
## the change (DESIGN 5.4, BoatHire.dock_problem). To ask the same question
## the docks ask every tick, this writes the new values into the world's
## arrays, asks, and writes the old values straight back. Nothing else runs in
## between and no counter, cache or dirty mark is touched, so the park is the
## same afterwards. owned lists tiles as Vector2i whose ownership becomes
## owned_value. Pure in effect.
static func _dock_warnings(park: Park, corners: Array, waters: Array, owned: Array, owned_value: bool) -> Array:
	var out: Array = []
	var docks: Array[Ride] = []
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.boats != null and r.boats.dock_ok(park, r):
			docks.append(r)
	if docks.is_empty():
		return out
	var w: World = park.world
	var row: int = w.width + 1
	for c: Variant in corners:
		w.corners[int(c[1]) * row + int(c[0])] = int(c[3])
	for c: Variant in waters:
		w.water[int(c[1]) * w.width + int(c[0])] = int(c[3])
	var old_owned: PackedByteArray = PackedByteArray()
	for v: Variant in owned:
		var t: Vector2i = v
		old_owned.append(w.owned[t.y * w.width + t.x])
		w.owned[t.y * w.width + t.x] = 1 if owned_value else 0
	for r: Ride in docks:
		var site: Dictionary = BoatHire.dock_problem(park, r.tiles, r.rot, r.base_z, r.id)
		if site.has("error") or int(site.get("level", -1)) != r.boats.level:
			out.append({"kind": "dock", "ride": r.id, "name": r.name, "error": str(site.get("error", "no_shore"))})
	for c: Variant in corners:
		w.corners[int(c[1]) * row + int(c[0])] = int(c[2])
	for c: Variant in waters:
		w.water[int(c[1]) * w.width + int(c[0])] = int(c[2])
	for i: int in owned.size():
		var t: Vector2i = owned[i]
		w.owned[t.y * w.width + t.x] = old_owned[i]
	return out


# Land ----------------------------------------------------------------------


## The tiles of a buy or unbuy command, each once, in the order given, or a
## refusal.
static func _tile_list(w: World, command: Dictionary) -> Variant:
	var raw: Variant = command.get("tiles")
	if not (raw is Array) or (raw as Array).is_empty() or (raw as Array).size() > MAX_LIST:
		return CommandResult.failure("bad_value")
	var out: Array[Vector2i] = []
	var seen: Dictionary[int, bool] = {}
	for v: Variant in raw:
		if not (v is Array) or (v as Array).size() != 2 or not CommandInput.is_int(v[0], -1000000, 1000000) or not CommandInput.is_int(v[1], -1000000, 1000000):
			return CommandResult.failure("bad_value")
		var t: Vector2i = Vector2i(int(v[0]), int(v[1]))
		if not w.in_map(t):
			return CommandResult.failure("off_map", {"tile": t})
		if seen.has(t.y * w.width + t.x):
			continue
		seen[t.y * w.width + t.x] = true
		out.append(t)
	return out


func _plan_buy(park: Park, command: Dictionary) -> CommandResult:
	var w: World = park.world
	var got: Variant = _tile_list(w, command)
	if got is CommandResult:
		return got
	var list: Array[Vector2i] = got
	var cost: int = 0
	for t: Vector2i in list:
		if not w.is_for_sale(t):
			return CommandResult.failure("not_for_sale", {"tile": t, "owned": w.is_owned(t)})
		cost += w.sale_price(t)
	var data: Dictionary = {"list": list, "count": list.size(), "warnings": _dock_warnings(park, [], [], list, true)}
	# Buying back in the roll back of an undo is not a new purchase.
	var rolled_back: bool = CommandInput.get_bool(command, "undo") and CommandInput.get_bool(command, "sum_checked")
	if not rolled_back and not park.finance.can_pay(cost):
		data["cash"] = park.finance.cash
		data["cost"] = cost
		return CommandResult.failure("no_cash", data, cost)
	return CommandResult.success(cost, 0, data)


## Undo of a purchase: the tiles go back on sale and their price comes back.
## Refused once anything but the scenario's own trees and scenery stands on
## them (DESIGN 21.2). Land is never sold any other way (DESIGN 5.5).
func _plan_unbuy(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.get_bool(command, "undo"):
		return CommandResult.failure("cannot_sell")
	var w: World = park.world
	var got: Variant = _tile_list(w, command)
	if got is CommandResult:
		return got
	var list: Array[Vector2i] = got
	var refund: int = 0
	for t: Vector2i in list:
		if not w.is_owned(t) or w.sale_price(t) <= 0:
			return CommandResult.failure("changed", {"tile": t})
		for e: Dictionary in w.elements_at(t):
			if int(e["kind"]) == World.EL_SCENERY and bool(w.scenery_item(int(e["id"])).get("scen", false)):
				continue
			return CommandResult.failure("blocked", {"tile": t, "blocker": WorldArea._named(park, e)})
		refund += w.sale_price(t)
	return CommandResult.success(0, refund, {"list": list, "count": list.size(), "warnings": _dock_warnings(park, [], [], list, false)})


## Painting: the owned tiles of the rectangle are painted and the others
## skipped (any tile in the scenario editor); refused as "not_owned" only
## when no tile is owned. Tiles that already have the paint cost nothing; a
## rectangle where nothing changes is refused as "no_change". The changes
## are [x, y, old, new] in y then x order; data "skipped" counts the tiles
## left out. Pure.
func _plan_paint(park: Park, command: Dictionary) -> CommandResult:
	var w: World = park.world
	var got: Variant = _rect(w, command)
	if got is CommandResult:
		return got
	if not CommandInput.has_int(command, "surface", 0, PAINT_KINDS - 1):
		return CommandResult.failure("bad_value", {"field": "surface"})
	var rect: Rect2i = got
	var surface: int = int(command["surface"])
	var editor: bool = park.scenario != null and park.scenario.def != null and park.scenario.def.editor
	var changes: Array = []
	var bad: Array[Vector2i] = []
	var skipped: int = 0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var t: Vector2i = Vector2i(x, y)
			if not editor and not w.is_owned(t):
				skipped += 1
				if bad.size() < MAX_BAD:
					bad.append(t)
				continue
			var old: int = w.paint[y * w.width + x]
			if old != surface:
				changes.append([x, y, old, surface])
	if skipped == rect.size.x * rect.size.y:
		return CommandResult.failure("not_owned", {"tile": bad[0], "bad": bad})
	if changes.is_empty():
		return CommandResult.failure("no_change")
	var cost: int = 0 if editor else changes.size() * paint_per_tile(park)
	var data: Dictionary = {"changes": changes, "tiles": changes.size(), "skipped": skipped}
	if cost > 0 and not park.finance.can_pay(cost):
		data["cash"] = park.finance.cash
		data["cost"] = cost
		return CommandResult.failure("no_cash", data, cost)
	return CommandResult.success(cost, 0, data)


## Undo of a paint: each listed tile must still have the paint it was given.
## The refund is what painting them cost, never more than the park has paid
## for land work. Pure.
func _plan_unpaint(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.get_bool(command, "undo"):
		return CommandResult.failure("bad_value", {"field": "undo"})
	var w: World = park.world
	var editor: bool = park.scenario != null and park.scenario.def != null and park.scenario.def.editor
	var raw: Variant = command.get("tiles")
	if not (raw is Array) or (raw as Array).is_empty() or (raw as Array).size() > w.width * w.height:
		return CommandResult.failure("bad_value")
	var changes: Array = []
	var seen: Dictionary[int, bool] = {}
	for v: Variant in raw:
		if not (v is Array) or (v as Array).size() != 4:
			return CommandResult.failure("bad_value")
		var e: Array = v
		if not (CommandInput.is_int(e[0], 0, w.width - 1) and CommandInput.is_int(e[1], 0, w.height - 1)
				and CommandInput.is_int(e[2], 0, PAINT_KINDS - 1) and CommandInput.is_int(e[3], 0, PAINT_KINDS - 1)):
			return CommandResult.failure("bad_value")
		var key: int = int(e[1]) * w.width + int(e[0])
		if seen.has(key):
			return CommandResult.failure("bad_value")
		seen[key] = true
		if w.paint[key] != int(e[2]):
			return CommandResult.failure("changed", {"tile": Vector2i(int(e[0]), int(e[1]))})
		if not editor and not w.is_owned(Vector2i(int(e[0]), int(e[1]))):
			return CommandResult.failure("not_owned", {"tile": Vector2i(int(e[0]), int(e[1]))})
		if int(e[2]) != int(e[3]):
			changes.append([int(e[0]), int(e[1]), int(e[2]), int(e[3])])
	if changes.is_empty():
		return CommandResult.failure("bad_value")
	changes.sort_custom(_before)
	var refund: int = 0 if editor else changes.size() * paint_per_tile(park)
	refund = mini(refund, maxi(0, -park.finance.life_total(L_WORK)))
	return _undo_money(park, command, CommandResult.success(0, refund, {"changes": changes, "tiles": changes.size()}))
