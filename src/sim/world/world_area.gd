# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name WorldArea
extends CommandArea
## Path, path item and scenery commands. Use the static functions to make them.
##
## Errors. result.error is a stable code. result.data says why in detail:
## - path_place: "tiles" lists every refused piece as {"i": index in the
##   stroke, "tile": Vector2i, "error": code, "blocker": blocker dictionary
##   (World.blocker) with "name" added when the thing has one}. "ok_count" and
##   result.cost cover the pieces that would be built, so a tool can offer
##   "Build 12 of 14 tiles" and send those alone.
## - other commands: "tile", "blocker", "cost", "cash" as they apply.
## Codes: bad_value, unknown_id, off_map, not_owned, terrain, water, too_high,
## too_low, blocked, exists, occupied, empty, road, queue_item, needs_queue,
## not_available, no_cash, changed, gate (the park gate and the path piece on
## it, which can never be removed or built over).
##
## Undo. Applying a build fills result.inverse with a remove marked "undo",
## which refunds 100% into the build's own ledger line (DESIGN 21.2). Applying
## a demolish fills it with a restore that puts the pieces back with their ids
## and charges the refund back. Every undo command fills result.inverse too,
## so a refused step later in the same undo can be rolled back: a restore
## gives a remove marked "undo" whose "refund" caps what it pays back at what
## the restore charged, a remove marked "undo" gives a restore. "book" keeps
## the money in the ledger line it came from. An undo command with
## "sum_checked" true skips its own cash check: the undo is not a purchase,
## and the tool host checks the sum of the whole undo once, before its first
## step (ToolHost.undo).

## Path costs in cents (ECONOMY 2.2). data/balance/economy.json may override
## each one by the key in brackets: [path_gravel_cost], [path_paved_cost],
## [path_brick_cost], [path_boardwalk_cost], [path_themed_cost], [queue_cost],
## [path_slope_extra], [path_elevated_extra_per_m] (and [path_tunnel_extra],
## Underground.PATH_EXTRA).
const PATH_COSTS: Dictionary = {"gravel": 800, "paved": 1200, "brick": 1500, "boardwalk": 1800}
const THEMED_PATH_COST: int = 1600
## Theme path styles (DESIGN 5.7, 18.6). Cosmetic; they cost the themed price.
const THEMED_STYLES: PackedStringArray = ["fair", "western", "pirate", "space", "jungle", "castle", "spooky", "candy"]
const QUEUE_COST: int = 1000
const SLOPE_EXTRA: int = 200
const ELEVATED_PER_M: int = 200
## Refund shares (ECONOMY 3), in percent.
const REFUND_RECENT: int = 100
const REFUND_OLD: int = 25
## Far ceiling on pieces in one command. A stroke across the whole map is
## about 256 tiles.
const MAX_PIECES: int = 4096
const L_PATHS: String = "L22"
const L_REFUNDS: String = "L16"


## tiles: one [x, y, z, slope] per piece. kind: PathNode.KIND_PATH or KIND_QUEUE.
static func path_place(tiles: Array, kind: int, style: String) -> Dictionary:
	return {"type": "path_place", "tiles": tiles, "kind": kind, "style": style}


## Undo of a queue drawn over a path: puts each piece's kind and style back.
## pieces: [{"id", "kind", "style", "paid", "day"}], refund: what turning cost.
static func path_revert(pieces: Array, refund: int) -> Dictionary:
	return {"type": "path_revert", "pieces": pieces, "refund": refund}


static func path_remove(node_ids: Array) -> Dictionary:
	return {"type": "path_remove", "nodes": node_ids}


static func item_place(node_id: int, edge: int, def_id: String) -> Dictionary:
	return {"type": "item_place", "node": node_id, "edge": edge, "def": def_id}


static func item_remove(node_id: int, edge: int) -> Dictionary:
	return {"type": "item_remove", "node": node_id, "edge": edge}


## paint, when given: the colors to build it in (scenery_paint).
static func scenery_place(def_id: String, x: int, y: int, rot: int, paint: Array = []) -> Dictionary:
	var out: Dictionary = {"type": "scenery_place", "def": def_id, "x": x, "y": y, "rot": rot}
	if not paint.is_empty():
		out["paint"] = paint
	return out


## A wall, fence or other edge piece (DESIGN 18.1, size "E") on one side of a
## tile (edge: 0 north, 1 east, 2 south, 3 west) at a level (0 to 3, 3 m
## each). level -1 takes the next free level (World.next_edge_level). Its
## scenery value counts for the tile x, y, which it faces. A scenery_place
## of an edge def without "edge" stands on the side posmod(4 - rot, 4).
static func scenery_place_edge(def_id: String, x: int, y: int, edge: int, level: int = -1, paint: Array = []) -> Dictionary:
	var out: Dictionary = {"type": "scenery_place", "def": def_id, "x": x, "y": y, "rot": World.edge_rot(edge), "edge": edge}
	if level >= 0:
		out["level"] = level
	if not paint.is_empty():
		out["paint"] = paint
	return out


## A face piece (FEATURES F26): a poster, awning or neon sign on the wall at
## the tile x, y, side edge and level, on the face toward that tile (face 0)
## or toward the tile across the edge (face 1). It needs a wall there, one
## face piece per face; asked from the tile across the edge it is turned
## round, so the record always keeps the wall's own tile and side.
static func scenery_place_face(def_id: String, x: int, y: int, edge: int, level: int = 0, face: int = 0, paint: Array = []) -> Dictionary:
	var out: Dictionary = {"type": "scenery_place", "def": def_id, "x": x, "y": y, "rot": World.edge_rot(edge), "edge": edge, "level": level, "face": face}
	if not paint.is_empty():
		out["paint"] = paint
	return out


## Removes any scenery item by id, edge pieces too. An edge piece with one
## standing on it is refused ("holds_up"): take the stack down from the top.
static func scenery_remove(scenery_id: int) -> Dictionary:
	return {"type": "scenery_remove", "id": scenery_id}


## Swaps one standing edge piece for another edge def in place (DESIGN
## 18.1a): the same tile, edge, level, face and id. Pieces above it and roofs
## on it stay. It costs the new build cost less what removing the old piece
## would pay back, which may come out as a refund.
static func scenery_swap_edge(scenery_id: int, def_id: String) -> Dictionary:
	return {"type": "scenery_swap_edge", "id": scenery_id, "def": def_id}


## Paints a scenery item: paint is PaintPalette.SLOTS ints, each a color
## index or -1 for the model's own color. Free and undoable. Refused with
## "not_paintable" when the item's definition has no paint slots, or a slot
## past the ones it names is not -1. The item keeps "paint" in its record
## only while it is not all -1.
static func scenery_paint(scenery_id: int, paint: Array) -> Dictionary:
	return {"type": "scenery_paint", "id": scenery_id, "paint": paint}


## The words on a sign item (FEATURES F12), cleaned like a ride name and cut
## to SIGN_TEXT_MAX characters. Free and undoable. Refused with "not_a_sign"
## for an item that shows no words. The item keeps "text" in its record only
## while it is not empty.
static func scenery_text(scenery_id: int, text: String) -> Dictionary:
	return {"type": "scenery_text", "id": scenery_id, "text": text}


## Longest text on a sign (FEATURES F12).
const SIGN_TEXT_MAX: int = 24


## True when items of this definition show words: the sign with your own
## words, or any item whose model draws a word board.
static func shows_text(def: SceneryDef) -> bool:
	return def != null and (def.id == "text_sign" or def.model_params.has("board"))


## What removing a scenery item would pay back now, by the rule of
## scenery_remove (ECONOMY 2.6). 0 for an unknown id. Pure.
static func scenery_refund(park: Park, scenery_id: int) -> int:
	var item: Dictionary = park.world.scenery_item(scenery_id)
	if item.is_empty():
		return 0
	return _refund_of(park, int(item["paid"]), int(item["day"]), bool(item["scen"]), true)


## The piece a path on the ground of this tile would be: [x, y, z, slope], or
## an empty array where the ground is too uneven. Tools use it for the Follow
## ground mode (UX 5.2). Pure.
static func ground_tile(world: World, tile: Vector2i) -> Array:
	var g: Vector2i = world.ground_piece(tile)
	if g.x < 0:
		return []
	return [tile.x, tile.y, g.x, g.y]


func types() -> PackedStringArray:
	return PackedStringArray([
		"path_place", "path_remove", "path_restore", "path_revert",
		"item_place", "item_remove", "item_restore",
		"scenery_place", "scenery_remove", "scenery_restore", "scenery_swap_edge",
		"scenery_paint", "scenery_text",
	])


func check(park: Park, command: Dictionary) -> CommandResult:
	match str(command.get("type", "")):
		"path_place":
			return _plan_paths(park, command)["result"]
		"path_remove":
			return _check_path_remove(park, command)
		"path_restore":
			return _plan_restore(park, command)["result"]
		"path_revert":
			return _check_path_revert(park, command)
		"item_place":
			return _check_item_place(park, command)
		"item_remove":
			return _check_item_remove(park, command)
		"item_restore":
			return _check_item_restore(park, command)
		"scenery_place":
			return _plan_scenery(park, command, false)["result"]
		"scenery_remove":
			return _check_scenery_remove(park, command)
		"scenery_restore":
			return _plan_scenery(park, command, true)["result"]
		"scenery_swap_edge":
			return _check_swap_edge(park, command)
		"scenery_paint":
			return _check_scenery_paint(park, command)
		"scenery_text":
			return _check_scenery_text(park, command)
	return CommandResult.failure("unknown_command")


func apply(park: Park, command: Dictionary) -> CommandResult:
	match str(command.get("type", "")):
		"path_place":
			return _apply_path_place(park, command)
		"path_remove":
			return _apply_path_remove(park, command)
		"path_restore":
			return _apply_path_restore(park, command)
		"path_revert":
			return _apply_path_revert(park, command)
		"item_place":
			return _apply_item_place(park, command)
		"item_remove":
			return _apply_item_remove(park, command)
		"item_restore":
			return _apply_item_restore(park, command)
		"scenery_place":
			return _apply_scenery_place(park, command, false)
		"scenery_remove":
			return _apply_scenery_remove(park, command)
		"scenery_restore":
			return _apply_scenery_place(park, command, true)
		"scenery_swap_edge":
			return _apply_swap_edge(park, command)
		"scenery_paint":
			return _apply_scenery_paint(park, command)
		"scenery_text":
			return _apply_scenery_text(park, command)
	return CommandResult.failure("unknown_command")


# Shared --------------------------------------------------------------------


static func _today(park: Park) -> int:
	@warning_ignore("integer_division")
	return park.clock.tick / SimClock.TICKS_PER_DAY


## ECONOMY 3: 100% for a piece built today or yesterday, else 25%. Scenario
## scenery refunds nothing (ECONOMY 2.6); scenario paths refund 25%.
static func _refund_of(park: Park, paid_cents: int, day: int, by_scenario: bool, is_scenery: bool) -> int:
	if by_scenario:
		@warning_ignore("integer_division")
		return 0 if is_scenery else paid_cents * REFUND_OLD / 100
	if _today(park) - day <= 1:
		return paid_cents
	@warning_ignore("integer_division")
	return paid_cents * REFUND_OLD / 100


## The day a restore records: never later than today, so a piece put back
## is never "new" for longer than one built today. Pure.
static func _restore_day(park: Park, day: int) -> int:
	return mini(day, _today(park))


static func _balance(park: Park, key: String, fallback: int) -> int:
	var v: Variant = park.defs.balance.get(key)
	return int(v) if CommandInput.is_int(v, 0, 100000000) else fallback


## The list price of one flat piece of a path style or of queue (ECONOMY 2.2). Pure.
static func style_cost(park: Park, kind: int, style: String) -> int:
	if kind == PathNode.KIND_QUEUE:
		return _balance(park, "queue_cost", QUEUE_COST)
	if PATH_COSTS.has(style):
		return _balance(park, "path_%s_cost" % style, int(PATH_COSTS[style]))
	return _balance(park, "path_themed_cost", THEMED_PATH_COST)


## True for a path style the game has: a plain one or a theme's. Pure.
static func style_ok(style: String) -> bool:
	return PATH_COSTS.has(style) or THEMED_STYLES.has(style)


## Old name of style_cost, kept until src/tools/tool_host.gd has moved over.
static func _style_cost(park: Park, kind: int, style: String) -> int:
	return style_cost(park, kind, style)


## Old name of style_ok, kept until src/tools/tool_host.gd has moved over.
static func _style_ok(style: String) -> bool:
	return style_ok(style)


## List cost of one piece where it stands (ECONOMY 2.2).
static func piece_cost(park: Park, tile: Vector2i, z: int, slope: int, kind: int, style: String) -> int:
	var cost: int = style_cost(park, kind, style)
	if slope >= 0:
		cost += _balance(park, "path_slope_extra", SLOPE_EXTRA)
	var lift: int = park.world.deck_elevation(tile, z, slope)
	if lift >= 1:
		cost += lift * _balance(park, "path_elevated_extra_per_m", ELEVATED_PER_M)
	if park.world.underground and Underground.is_tunnel(park.world, tile, z, slope):
		cost += _balance(park, "path_tunnel_extra", Underground.PATH_EXTRA)
	return cost


static func _available(park: Park, def_id: String) -> bool:
	return RideArea.is_available(park, def_id)


## Why something can't be built here: still in research, or not in this park.
static func _not_available(park: Park, def: SceneryDef) -> CommandResult:
	# A whole theme still in research (DESIGN 15.3): say the theme's name.
	var theme: String = park.research.locked_theme(park, def.id)
	if theme != "":
		return CommandResult.failure("research", {"name": Research.name_of(park, theme), "theme": theme, "def": def.id})
	if park.research.is_locked(park, def.id):
		return CommandResult.failure("research", {"name": def.name})
	return CommandResult.failure("not_available", {"def": def.id})


## Adds the thing's name to a blocker so the tool can say "Blocked by ...".
static func _named(park: Park, b: Dictionary) -> Dictionary:
	if b.is_empty() or int(b.get("kind", -1)) < 0:
		return b
	var out: Dictionary = b.duplicate()
	var id: int = int(b["id"])
	match int(b["kind"]):
		World.EL_SCENERY:
			var item: Dictionary = park.world.scenery_item(id)
			var def: SceneryDef = park.defs.scenery_item(str(item.get("def", "")))
			if def != null:
				out["name"] = def.name
				out["def"] = def.id
		World.EL_RIDE:
			var ride: Ride = park.rides.ride(id)
			if ride != null:
				out["name"] = ride.name
		World.EL_STALL:
			var stall: Stall = park.stalls.stall(id)
			if stall != null:
				out["name"] = stall.name
		World.EL_PATH:
			var n: PathNode = park.world.paths.node(id)
			if n != null:
				out["path_kind"] = n.kind
	return out


## "gate" when the thing in the way is the park gate or the path on it, else
## "blocked".
static func _block_code(world: World, b: Dictionary) -> String:
	var kind: int = int(b.get("kind", -1))
	if kind == World.EL_GATE or (kind == World.EL_PATH and world.gate_node != 0 and int(b.get("id", 0)) == world.gate_node):
		return "gate"
	return "blocked"


static func _no_cash(park: Park, cost: int) -> CommandResult:
	return CommandResult.failure("no_cash", {"cost": cost, "cash": park.finance.cash}, cost)


## True when an undo command's cash was checked for the whole undo (see the
## top of this file). Pure.
static func sum_checked(command: Dictionary) -> bool:
	return CommandInput.get_bool(command, "sum_checked")


## The ledger line an undo command books to: its "book" when that is one of
## the two path and scenery lines, else fallback. Pure.
static func _book(command: Dictionary, fallback: String) -> String:
	var b: String = CommandInput.get_string(command, "book")
	return b if b == L_PATHS or b == L_REFUNDS else fallback


## Caps an undo remove's refund at its "refund" field, when it has one (the
## inverse of a restore pays back what the restore charged, never more).
## Returns -1 when the field is there but bad. Pure.
static func _capped(command: Dictionary, refund: int) -> int:
	if not command.has("refund"):
		return refund
	if not CommandInput.has_int(command, "refund", 0, 1000000000):
		return -1
	return mini(refund, int(command["refund"]))


## Why a path deck cannot go here, or "" when only elements remain to check.
static func ground_error(world: World, tile: Vector2i, z: int, slope: int) -> String:
	if not world.in_map(tile):
		return "off_map"
	if not world.is_owned(tile):
		return "not_owned"
	if z < 0:
		return "too_low"
	if z + (PathNode.SLOPE_RISE if slope >= 0 else 0) > World.MAX_HEIGHT:
		return "too_high"
	# With underground building (DESIGN 5.9) a deck may go into the ground,
	# and under a lake when its whole head room stays under the lake bed.
	if not world.underground and not world.deck_clears_terrain(tile, z, slope):
		return "terrain"
	if world.is_water(tile) and z < world.water_level(tile) + 1:
		if not world.underground or Underground.path_state_at(world, tile, z, slope) != Underground.BELOW:
			return "water"
	return ""


# Paths ---------------------------------------------------------------------


## Works out a path stroke. Returns {"result": CommandResult, "pieces": [[x,
## y, z, slope, cost], ...] to build in stroke order, "turned": [[id, list
## price, charge], ...] paths that become queue, "line": the whole stroke in
## order, a node id for a piece that is there and -1 - index for a new one}. Pure.
##
## A queue drawn over a path. A path piece that leads nowhere but along the
## stroke turns into queue: the player laid a path to the ride first and now
## draws the queue on top. The first piece that leads anywhere else stays a
## path, and the queue joins it there.
func _plan_paths(park: Park, command: Dictionary) -> Dictionary:
	var pieces: Array = []
	var turned: Array = []
	var line: PackedInt32Array = PackedInt32Array()
	var fail: Dictionary = {"result": null, "pieces": pieces, "turned": turned, "line": line}
	if not CommandInput.has_int(command, "kind", PathNode.KIND_PATH, PathNode.KIND_QUEUE):
		fail["result"] = CommandResult.failure("bad_value", {"field": "kind"})
		return fail
	var kind: int = int(command["kind"])
	var style: String = CommandInput.get_string(command, "style")
	if not style_ok(style):
		fail["result"] = CommandResult.failure("bad_value", {"field": "style"})
		return fail
	var tiles: Variant = command.get("tiles")
	if not (tiles is Array) or (tiles as Array).is_empty() or (tiles as Array).size() > MAX_PIECES:
		fail["result"] = CommandResult.failure("bad_value", {"field": "tiles"})
		return fail
	var world: World = park.world
	var bad: Array = []
	var cost: int = 0
	var existing: int = 0
	var joined: bool = false
	var under: Dictionary[int, bool] = {}
	# Whose queue this is, and which pieces and steps other rides need.
	var owner: int = 0
	var lines: Dictionary[int, int] = {}
	if kind == PathNode.KIND_QUEUE:
		under = _nodes_under(world, tiles)
		lines = _ride_lines(park)
	# Boxes taken by earlier pieces of this stroke, per tile.
	var taken: Dictionary[Vector2i, Array] = {}
	var list: Array = tiles
	for i: int in list.size():
		var entry: Variant = list[i]
		if not (entry is Array) or (entry as Array).size() != 4:
			bad.append({"i": i, "error": "bad_value"})
			continue
		var e: Array = entry
		if not (CommandInput.is_int(e[0], -1000000, 1000000) and CommandInput.is_int(e[1], -1000000, 1000000)
				and CommandInput.is_int(e[2], -1000000, 1000000) and CommandInput.is_int(e[3], -1, 3)):
			bad.append({"i": i, "error": "bad_value"})
			continue
		var tile: Vector2i = Vector2i(int(e[0]), int(e[1]))
		var z: int = int(e[2])
		var slope: int = int(e[3])
		var code: String = ground_error(world, tile, z, slope)
		if code != "":
			bad.append({"i": i, "tile": tile, "error": code})
			continue
		var top: int = z + (PathNode.SLOPE_RISE if slope >= 0 else 0) + PathNode.CLEARANCE
		var b: Dictionary = world.element_blocker(tile, z, top)
		if kind == PathNode.KIND_QUEUE:
			# One stroke is one ride's queue. Another ride's line, or the step
			# in front of its entrance, is left alone: joining it would cut
			# that ride off.
			var here: PathNode = world.paths.node(int(b["id"])) if int(b.get("kind", -1)) == World.EL_PATH else null
			var whose: int = 0
			if here != null and here.kind == PathNode.KIND_QUEUE and here.z == z:
				whose = int(lines.get(here.id, 0))
			if whose == 0 and (here == null or here.kind == PathNode.KIND_QUEUE):
				whose = door_ride(park, tile, z, slope, owner)
			if whose != 0 and whose != owner:
				var theirs: Ride = park.rides.ride(whose)
				if owner != 0 or (i > 0 and int(park.rides.find_links(park, theirs)["join"]) != 0):
					bad.append({"i": i, "tile": tile, "error": "other_queue", "name": theirs.name})
					continue
				owner = whose
			elif owner == 0 and here != null and here.kind == PathNode.KIND_PATH and i == 0:
				# Drawn over a path that already leads to the ride's door.
				owner = door_ride(park, tile, z, slope, 0)
		if not b.is_empty():
			var same: PathNode = world.paths.node(int(b["id"])) if int(b["kind"]) == World.EL_PATH else null
			if same != null and same.z == z and same.slope == slope and same.kind == kind:
				existing += 1
				if not line.has(same.id):
					line.append(same.id)
				continue
			if same != null and same.z == z and same.slope == slope and kind == PathNode.KIND_QUEUE and same.kind == PathNode.KIND_PATH:
				if line.has(same.id):
					continue
				line.append(same.id)
				if joined or not can_turn(park, same, under, owner):
					joined = true
					existing += 1
					continue
				# A queue links where a path did not: never through a wall.
				var turn_wall: int = _wall_beside(park, tile, z, top, taken)
				if turn_wall != 0:
					bad.append({"i": i, "tile": tile, "error": "wall", "why": "path", "blocker": _named(park, {"kind": World.EL_SCENERY, "id": turn_wall})})
					continue
				var price: int = piece_cost(park, tile, z, slope, kind, style)
				var charge: int = maxi(0, price - _refund_of(park, same.paid, same.built_day, same.by_scenario, false))
				cost += charge
				turned.append([same.id, price, charge])
				continue
			bad.append({"i": i, "tile": tile, "error": _block_code(world, b), "blocker": _named(park, b)})
			continue
		var clash: bool = false
		for box: Variant in taken.get(tile, []):
			var bx: Vector2i = box
			if bx.x < top and z < bx.y:
				clash = true
		if clash:
			# The same tile twice in one stroke: keep the first.
			if (taken[tile] as Array).has(Vector2i(z, top)):
				existing += 1
				continue
			bad.append({"i": i, "tile": tile, "error": "blocked", "blocker": {"kind": World.EL_PATH, "id": 0, "from": z, "to": top}})
			continue
		var wall: int = _wall_beside(park, tile, z, top, taken)
		if wall != 0:
			bad.append({"i": i, "tile": tile, "error": "wall", "why": "path", "blocker": _named(park, {"kind": World.EL_SCENERY, "id": wall})})
			continue
		var boxes: Array = taken.get(tile, [])
		boxes.append(Vector2i(z, top))
		taken[tile] = boxes
		var piece_price: int = piece_cost(park, tile, z, slope, kind, style)
		cost += piece_price
		pieces.append([tile.x, tile.y, z, slope, piece_price])
		line.append(-pieces.size())
	fail["line"] = line
	var changes: int = pieces.size() + turned.size()
	var result: CommandResult
	if not bad.is_empty():
		result = CommandResult.failure(str(bad[0]["error"]), {"tiles": bad, "ok_count": changes, "existing": existing}, cost)
	elif changes == 0 and not (kind == PathNode.KIND_QUEUE and _line_joins(world, line)):
		var code: String = "gate" if kind == PathNode.KIND_QUEUE and line.size() == 1 and line[0] == world.gate_node else "exists"
		result = CommandResult.failure(code, {"tiles": [], "ok_count": 0, "existing": existing})
	elif not park.finance.can_pay(cost):
		result = _no_cash(park, cost)
	else:
		result = CommandResult.success(cost, 0, {"tiles": [], "ok_count": changes, "existing": existing, "turned": turned.size()})
	fail["result"] = result
	return fail


## Ids of the path pieces a stroke runs over at their own height. Pure.
static func _nodes_under(world: World, tiles: Array) -> Dictionary[int, bool]:
	var out: Dictionary[int, bool] = {}
	for entry: Variant in tiles:
		if not (entry is Array) or (entry as Array).size() != 4:
			continue
		var e: Array = entry
		if not (CommandInput.is_int(e[0], 0, World.MAX_SIZE) and CommandInput.is_int(e[1], 0, World.MAX_SIZE) and CommandInput.is_int(e[2], 0, World.MAX_HEIGHT)):
			continue
		for n: PathNode in world.paths.nodes_at(Vector2i(int(e[0]), int(e[1]))):
			if n.z == int(e[2]):
				out[n.id] = true
	return out


## Whether a queue drawn over this path may take its place: it is not the gate,
## carries no items, no other ride or stall uses it, and it leads to no path
## and no queue outside the stroke. under: the ids the stroke runs over. owner:
## the ride the queue is for, or 0. Pure.
static func can_turn(park: Park, n: PathNode, under: Dictionary[int, bool], owner: int = 0) -> bool:
	if n.kind != PathNode.KIND_PATH or n.id == park.world.gate_node:
		return false
	for dir: int in 4:
		if n.items[dir] != "":
			return false
		var other: PathNode = park.world.paths.node(n.links[dir])
		if other != null and not under.has(other.id):
			return false
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.exit.x >= 0 and r.exit + World.DIRS[r.exit_dir] == n.tile:
			return false
		if r != null and r.id != owner and r.entrance.x >= 0 and r.entrance + World.DIRS[r.entrance_dir] == n.tile:
			return false
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s != null and s.tile + World.DIRS[s.rot] == n.tile:
			return false
	return true


## The other ride whose line holds the queue piece that an entrance at tile,
## facing dir, at height level would open onto, or null (DESIGN 5.7: two
## lines never share a piece). Pure.
static func line_in_front(park: Park, tile: Vector2i, dir: int, level: int, ride_id: int) -> Ride:
	var front: Vector2i = tile + World.DIRS[dir]
	var back: int = (dir + 2) % 4
	var lines: Dictionary[int, int] = {}
	var found: bool = false
	for n: PathNode in park.world.paths.nodes_at(front):
		if n.kind != PathNode.KIND_QUEUE:
			continue
		var edge: int = n.z if n.slope < 0 or back == (n.slope + 2) % 4 else (n.z + PathNode.SLOPE_RISE if back == n.slope else -1)
		if edge != level:
			continue
		if not found:
			lines = _ride_lines(park)
			found = true
		var whose: int = int(lines.get(n.id, 0))
		if whose != 0 and whose != ride_id:
			return park.rides.ride(whose)
	return null


## Queue piece id to the ride whose line it is in. Pure.
static func _ride_lines(park: Park) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.entrance.x < 0:
			continue
		for node_id: int in park.rides.find_links(park, r)["queue"]:
			if not out.has(node_id):
				out[node_id] = id
	return out


## The ride whose entrance a piece here would stand in front of, level with it,
## or 0. When two entrances share the tile, the one asked for wins. Pure.
static func door_ride(park: Park, tile: Vector2i, z: int, slope: int, asked: int) -> int:
	var first: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.entrance.x < 0 or r.entrance + World.DIRS[r.entrance_dir] != tile:
			continue
		var back: int = (r.entrance_dir + 2) % 4
		var edge: int = z if slope < 0 or back == (slope + 2) % 4 else (z + PathNode.SLOPE_RISE if back == slope else -1)
		if edge != r.base_z:
			continue
		if id == asked:
			return id
		if first == 0:
			first = id
	return first


## Whether a stroke over pieces that are all there would still join two. Pure.
static func _line_joins(world: World, line: PackedInt32Array) -> bool:
	for i: int in range(1, line.size()):
		var a: PathNode = world.paths.node(line[i - 1])
		var b: PathNode = world.paths.node(line[i])
		if a != null and b != null and world.paths.would_join(a, b):
			return true
	return false


## Queue pieces right in front of a ride's entrance, where a line starts.
static func _doors(park: Park) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.entrance.x < 0:
			continue
		var n: PathNode = park.world.paths.node_at_edge(r.entrance + World.DIRS[r.entrance_dir], (r.entrance_dir + 2) % 4, r.base_z)
		if n != null and n.kind == PathNode.KIND_QUEUE:
			out.append(n.id)
	return out


func _apply_path_place(park: Park, command: Dictionary) -> CommandResult:
	var plan: Dictionary = _plan_paths(park, command)
	var result: CommandResult = plan["result"]
	if not result.ok:
		return result
	var kind: int = int(command["kind"])
	var style: String = str(command["style"])
	var day: int = _today(park)
	var order: PackedInt32Array = PackedInt32Array()
	var back: Array = []
	var turn_cost: int = 0
	for t: Variant in plan["turned"]:
		var turn: Array = t
		var old: PathNode = park.world.paths.node(int(turn[0]))
		back.append({"id": old.id, "kind": old.kind, "style": old.style, "paid": old.paid, "day": old.built_day, "links": Array(old.links)})
		park.world.paths.set_kind(old.id, kind, style)
		old.paid = int(turn[1])
		old.built_day = day
		turn_cost += int(turn[2])
	for p: Variant in plan["pieces"]:
		var piece: Array = p
		var n: PathNode = park.world.add_path(Vector2i(piece[0], piece[1]), piece[2], piece[3], kind, style)
		n.paid = piece[4]
		n.built_day = day
		order.append(n.id)
	# Link along the whole stroke, the pieces that were there before included.
	var whole: PackedInt32Array = PackedInt32Array()
	var old_links: Array = []
	for v: int in plan["line"]:
		whole.append(v if v > 0 else order[-v - 1])
		if v > 0:
			old_links.append([v, park.world.paths.node(v).links.duplicate()])
	park.world.link_paths(whole, _doors(park))
	# A queue piece keeps two links, so a stroke over the end of a line may
	# drop an old link; the undo puts it back.
	var relink: Array = []
	for entry: Array in old_links:
		var now: PackedInt32Array = park.world.paths.node(int(entry[0])).links
		for dir: int in 4:
			var was: int = (entry[1] as PackedInt32Array)[dir]
			if was != 0 and now[dir] != was:
				relink.append([int(entry[0]), dir, was])
	if result.cost > 0:
		park.finance.add(park, L_PATHS, -result.cost)
	result.data["ids"] = Array(order)
	result.data["id"] = order[0] if not order.is_empty() else (whole[0] if not whole.is_empty() else 0)
	if not order.is_empty():
		var remove: Dictionary = {"type": "path_remove", "nodes": Array(order), "undo": true}
		if not relink.is_empty():
			remove["relink"] = relink
		result.inverse.append(remove)
	if not back.is_empty():
		result.inverse.append(path_revert(back, turn_cost))
	park.events.push("world.paths_built", {"count": order.size() + back.size(), "cost": result.cost})
	return result


## Undo of path pieces turned into queue. Refused when a piece is gone or has
## changed since.
func _check_path_revert(park: Park, command: Dictionary) -> CommandResult:
	var raw: Array = CommandInput.get_array(command, "pieces", MAX_PIECES)
	if raw.is_empty() or not CommandInput.has_int(command, "refund", 0, 1000000000):
		return CommandResult.failure("bad_value")
	# A roll back of a revert turns the paths into queues again and charges
	# what the revert paid back.
	var charge: int = 0
	if command.has("charge"):
		if not CommandInput.has_int(command, "charge", 0, 1000000000):
			return CommandResult.failure("bad_value", {"field": "charge"})
		charge = int(command["charge"])
	# At most what the queue pieces cost, less what the paths put back are
	# worth, so turning back never makes money. Turning paths into queues
	# pays nothing back.
	var most: int = 0
	var seen: Dictionary[int, bool] = {}
	for entry: Variant in raw:
		if not (entry is Dictionary):
			return CommandResult.failure("bad_value")
		var d: Dictionary = entry
		if not (CommandInput.has_int(d, "id", 1, 2147483647) and CommandInput.has_int(d, "kind", PathNode.KIND_PATH, PathNode.KIND_QUEUE)
				and CommandInput.has_int(d, "paid", 0, 1000000000) and CommandInput.has_int(d, "day", -1000000, 100000000)
				and style_ok(CommandInput.get_string(d, "style"))):
			return CommandResult.failure("bad_value")
		var id: int = int(d["id"])
		var n: PathNode = park.world.paths.node(id)
		if n == null:
			return CommandResult.failure("unknown_id", {"id": id})
		var to_queue: bool = int(d["kind"]) == PathNode.KIND_QUEUE
		if seen.has(id) or n.kind != (PathNode.KIND_PATH if to_queue else PathNode.KIND_QUEUE):
			return CommandResult.failure("changed", {"id": id, "tile": n.tile})
		for edge: int in 4:
			if n.items[edge] != "":
				return CommandResult.failure("changed", {"id": id, "tile": n.tile})
		var links: Array = CommandInput.get_array(d, "links", 4)
		for l: Variant in links:
			if not CommandInput.is_int(l, 0, 2147483647):
				return CommandResult.failure("bad_value")
		seen[id] = true
		if not to_queue:
			most += n.paid - _refund_of(park, _reverted_paid(park, n, d), mini(int(d["day"]), n.built_day), n.by_scenario, false)
	if int(command["refund"]) > maxi(0, most):
		return CommandResult.failure("bad_value", {"field": "refund"})
	if charge > 0 and not sum_checked(command) and not park.finance.can_pay(charge):
		return _no_cash(park, charge)
	return CommandResult.success(charge, int(command["refund"]), {"count": raw.size()})


## What a piece turned back into a path counts as paid: never over its price.
static func _reverted_paid(park: Park, n: PathNode, d: Dictionary) -> int:
	return mini(int(d["paid"]), piece_cost(park, n.tile, n.z, n.slope, int(d["kind"]), str(d["style"])))


func _apply_path_revert(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_path_revert(park, command)
	if not result.ok:
		return result
	var order: PackedInt32Array = PackedInt32Array()
	var back: Array = []
	var exact: bool = true
	for entry: Variant in command["pieces"]:
		var d: Dictionary = entry
		var n: PathNode = park.world.paths.node(int(d["id"]))
		back.append({"id": n.id, "kind": n.kind, "style": n.style, "paid": n.paid, "day": n.built_day, "links": Array(n.links)})
		if CommandInput.get_array(d, "links", 4).size() != 4:
			exact = false
		n.paid = _reverted_paid(park, n, d)
		n.built_day = int(d["day"]) if int(d["kind"]) == PathNode.KIND_QUEUE else mini(int(d["day"]), n.built_day)
		park.world.paths.set_kind(n.id, int(d["kind"]), str(d["style"]))
		order.append(n.id)
	if exact:
		# The links each piece had, put back as they were.
		for entry: Variant in command["pieces"]:
			var d: Dictionary = entry
			var links: Array = d["links"]
			for dir: int in 4:
				if int(links[dir]) != 0:
					_relink_unless_wall(park, int(d["id"]), dir, int(links[dir]))
	else:
		park.world.link_paths(order, _doors(park))
	if result.refund > 0:
		park.finance.add(park, L_PATHS, result.refund)
	if result.cost > 0:
		park.finance.add(park, L_PATHS, -result.cost)
	var inverse: Dictionary = path_revert(back, result.cost)
	inverse["charge"] = result.refund
	result.inverse = [inverse]
	park.events.push("world.paths_built", {"count": order.size(), "cost": result.cost})
	return result


## The ids in a path_remove, each once, in the order given, or null data.
func _node_list(park: Park, command: Dictionary) -> Dictionary:
	var raw: Variant = command.get("nodes")
	if not (raw is Array) or (raw as Array).is_empty() or (raw as Array).size() > MAX_PIECES:
		return {"error": "bad_value"}
	var ids: PackedInt32Array = PackedInt32Array()
	for v: Variant in raw:
		if not CommandInput.is_int(v, 1, 2147483647):
			return {"error": "bad_value"}
		var id: int = int(v)
		if not park.world.paths.has(id):
			return {"error": "unknown_id", "id": id}
		if not ids.has(id):
			ids.append(id)
	return {"error": "", "ids": ids}


func _check_path_remove(park: Park, command: Dictionary) -> CommandResult:
	var got: Dictionary = _node_list(park, command)
	if got["error"] != "":
		return CommandResult.failure(got["error"], got)
	var undo: bool = CommandInput.get_bool(command, "undo")
	if command.has("relink") and not _relink_ok(command.get("relink")):
		return CommandResult.failure("bad_value", {"field": "relink"})
	# The roll back of a restore takes the pieces up with their items.
	var with_items: bool = undo and CommandInput.get_bool(command, "items")
	var refund: int = 0
	for id: int in got["ids"]:
		var n: PathNode = park.world.paths.node(id)
		if n.kind == PathNode.KIND_ROAD:
			return CommandResult.failure("road", {"id": id, "tile": n.tile})
		if id == park.world.gate_node:
			return CommandResult.failure("gate", {"id": id, "tile": n.tile})
		if not park.world.is_owned(n.tile):
			return CommandResult.failure("not_owned", {"id": id, "tile": n.tile})
		if undo:
			for edge: int in 4:
				if n.items[edge] != "":
					if not with_items:
						return CommandResult.failure("changed", {"id": id, "tile": n.tile})
					refund += n.item_paid[edge]
			refund += _refund_of(park, n.paid, n.built_day, true, false) if n.by_scenario else n.paid
			continue
		refund += _refund_of(park, n.paid, n.built_day, n.by_scenario, false)
		for edge: int in 4:
			if n.items[edge] != "":
				refund += _refund_of(park, n.item_paid[edge], n.item_day[edge], false, false)
	if undo:
		refund = _capped(command, refund)
		if refund < 0:
			return CommandResult.failure("bad_value", {"field": "refund"})
	return CommandResult.success(0, refund, {"count": (got["ids"] as PackedInt32Array).size()})


func _apply_path_remove(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_path_remove(park, command)
	if not result.ok:
		return result
	var ids: PackedInt32Array = _node_list(park, command)["ids"]
	var undo: bool = CommandInput.get_bool(command, "undo")
	var pieces: Array = []
	for id: int in ids:
		var n: PathNode = park.world.paths.node(id)
		pieces.append({
			"id": n.id, "x": n.tile.x, "y": n.tile.y, "z": n.z, "slope": n.slope,
			"kind": n.kind, "style": n.style, "paid": n.paid, "day": n.built_day,
			"scen": n.by_scenario, "items": Array(n.items),
			"item_paid": Array(n.item_paid), "item_day": Array(n.item_day),
			"item_broken": Array(n.item_broken), "links": Array(n.links),
		})
		park.world.remove_path(id)
	# The old links a stroke took away (_apply_path_place), where they still fit.
	for link: Variant in command.get("relink", []):
		_relink_unless_wall(park, int(link[0]), int(link[1]), int(link[2]))
	var book: String = _book(command, L_PATHS if undo else L_REFUNDS)
	if result.refund > 0:
		park.finance.add(park, book, result.refund)
	result.inverse = [{"type": "path_restore", "pieces": pieces, "charge": result.refund, "book": book}]
	park.events.push("world.paths_removed", {"count": ids.size(), "refund": result.refund})
	return result


## Puts back one link an undo wrote down, unless a wall stands on that edge
## now: a wall never cuts a path link (DESIGN 18.1).
static func _relink_unless_wall(park: Park, a_id: int, dir: int, b_id: int) -> void:
	var n: PathNode = park.world.paths.node(a_id)
	if n == null or wall_between(park, n.tile, dir, n.z, n.box_to()) != 0:
		return
	park.world.relink_path(a_id, dir, b_id)


## True for a list of [node id, side 0 to 3, node id] links to put back.
## Pure.
static func _relink_ok(value: Variant) -> bool:
	if not (value is Array) or (value as Array).size() > MAX_PIECES * 4:
		return false
	for link: Variant in value:
		if not (link is Array and (link as Array).size() == 3 and CommandInput.is_int(link[0], 1, 2147483647)
				and CommandInput.is_int(link[1], 0, 3) and CommandInput.is_int(link[2], 1, 2147483647)):
			return false
	return true


## Works out an undo of a path demolish. Returns {"result", "pieces"} where
## each piece is a checked dictionary. Pure.
func _plan_restore(park: Park, command: Dictionary) -> Dictionary:
	var pieces: Array = []
	var out: Dictionary = {"result": null, "pieces": pieces}
	var raw: Array = CommandInput.get_array(command, "pieces", MAX_PIECES)
	if raw.is_empty() or not CommandInput.has_int(command, "charge", 0, 1000000000):
		out["result"] = CommandResult.failure("bad_value")
		return out
	var world: World = park.world
	var total_paid: int = 0
	# What removing the pieces again would refund now: the charge is never
	# less, so putting back and taking up again never gains anything (the
	# rule track_area uses for its pieces).
	var least: int = 0
	var seen: Dictionary[int, bool] = {}
	# The boxes of the pieces coming back so far, by tile, for the wall check.
	var taken: Dictionary[Vector2i, Array] = {}
	for entry: Variant in raw:
		if not (entry is Dictionary):
			out["result"] = CommandResult.failure("bad_value")
			return out
		var d: Dictionary = entry
		if not (CommandInput.has_int(d, "id", 1, 2147483647) and CommandInput.has_int(d, "x", -1000000, 1000000)
				and CommandInput.has_int(d, "y", -1000000, 1000000) and CommandInput.has_int(d, "z", -1000000, 1000000)
				and CommandInput.has_int(d, "slope", -1, 3) and CommandInput.has_int(d, "kind", PathNode.KIND_PATH, PathNode.KIND_QUEUE)
				and style_ok(CommandInput.get_string(d, "style"))):
			out["result"] = CommandResult.failure("bad_value")
			return out
		var id: int = int(d["id"])
		var tile: Vector2i = Vector2i(int(d["x"]), int(d["y"]))
		var z: int = int(d["z"])
		var slope: int = int(d["slope"])
		var kind: int = int(d["kind"])
		var style: String = str(d["style"])
		if world.paths.has(id) or seen.has(id):
			out["result"] = CommandResult.failure("changed", {"id": id})
			return out
		seen[id] = true
		var code: String = ground_error(world, tile, z, slope)
		if code != "":
			out["result"] = CommandResult.failure(code, {"tile": tile})
			return out
		var top: int = z + (PathNode.SLOPE_RISE if slope >= 0 else 0) + PathNode.CLEARANCE
		var b: Dictionary = world.element_blocker(tile, z, top)
		if not b.is_empty():
			out["result"] = CommandResult.failure(_block_code(world, b), {"tile": tile, "blocker": _named(park, b)})
			return out
		for other: Variant in pieces:
			var o: Dictionary = other
			if o["tile"] == tile and int(o["z"]) < top and z < int(o["top"]):
				out["result"] = CommandResult.failure("blocked", {"tile": tile})
				return out
		# A wall built since would be cut by the links coming back, to a
		# path there now or to another piece coming back with this one.
		var wall: int = _wall_beside(park, tile, z, top, taken)
		if wall != 0:
			out["result"] = CommandResult.failure("wall", {"why": "path", "tile": tile, "blocker": _named(park, {"kind": World.EL_SCENERY, "id": wall})})
			return out
		var boxes: Array = taken.get(tile, [])
		boxes.append(Vector2i(z, top))
		taken[tile] = boxes
		var paid: int = clampi(CommandInput.get_int(d, "paid", 0, 1000000000), 0, piece_cost(park, tile, z, slope, kind, style))
		var items: Array = []
		var raw_items: Array = CommandInput.get_array(d, "items", 4)
		var raw_paid: Array = CommandInput.get_array(d, "item_paid", 4)
		var raw_day: Array = CommandInput.get_array(d, "item_day", 4)
		var raw_broken: Array = CommandInput.get_array(d, "item_broken", 4)
		for edge: int in 4:
			var def_id: String = raw_items[edge] if edge < raw_items.size() and raw_items[edge] is String else ""
			if def_id == "":
				items.append(null)
				continue
			var def: SceneryDef = park.defs.scenery_item(def_id)
			if def == null or def.kind != "path_item":
				out["result"] = CommandResult.failure("unknown_id", {"def": def_id})
				return out
			var item_paid: int = int(raw_paid[edge]) if edge < raw_paid.size() and CommandInput.is_int(raw_paid[edge], 0, def.build_cost) else 0
			var item_day: int = int(raw_day[edge]) if edge < raw_day.size() and CommandInput.is_int(raw_day[edge], -1000000, 100000000) else 0
			item_day = _restore_day(park, item_day)
			var broken: bool = edge < raw_broken.size() and CommandInput.is_int(raw_broken[edge], 1, 1)
			items.append({"def": def_id, "bin": def.role == "bin", "paid": item_paid, "day": item_day, "value": def.value, "broken": broken})
			total_paid += item_paid
			least += _refund_of(park, item_paid, item_day, false, false)
		total_paid += paid
		var day: int = _restore_day(park, CommandInput.get_int(d, "day", -1000000, 100000000))
		var scen: bool = CommandInput.get_bool(d, "scen")
		least += _refund_of(park, paid, day, scen, false)
		# The links it had, when the demolish wrote them down (older undo
		# commands have none: the pieces then link as if laid again).
		var links: PackedInt32Array = PackedInt32Array()
		var raw_links: Array = CommandInput.get_array(d, "links", 4)
		if raw_links.size() == 4:
			for l: Variant in raw_links:
				if CommandInput.is_int(l, 0, 2147483647):
					links.append(int(l))
		pieces.append({
			"id": id, "tile": tile, "z": z, "slope": slope, "kind": kind, "style": style, "top": top,
			"paid": paid, "day": day, "scen": scen, "items": items, "links": links,
		})
	var charge: int = int(command["charge"])
	if charge > total_paid or charge < least:
		out["result"] = CommandResult.failure("bad_value", {"field": "charge"})
	elif charge > 0 and not sum_checked(command) and not park.finance.can_pay(charge):
		out["result"] = _no_cash(park, charge)
	else:
		out["result"] = CommandResult.success(charge, 0, {"count": pieces.size()})
	return out


func _apply_path_restore(park: Park, command: Dictionary) -> CommandResult:
	var plan: Dictionary = _plan_restore(park, command)
	var result: CommandResult = plan["result"]
	if not result.ok:
		return result
	var order: PackedInt32Array = PackedInt32Array()
	for p: Variant in plan["pieces"]:
		var d: Dictionary = p
		var n: PathNode = park.world.add_path(d["tile"], d["z"], d["slope"], d["kind"], d["style"], d["id"])
		n.paid = d["paid"]
		n.built_day = d["day"]
		n.by_scenario = d["scen"]
		var items: Array = d["items"]
		for edge: int in 4:
			if items[edge] is Dictionary:
				var item: Dictionary = items[edge]
				park.world.set_item(n.id, edge, item["def"], item["bin"], item["paid"], item["day"], item["value"], item["broken"])
		order.append(n.id)
	# Put back exactly the links that were taken away, when they were written
	# down, so an undo leaves the paths as they were.
	var exact: bool = true
	for p: Variant in plan["pieces"]:
		if ((p as Dictionary)["links"] as PackedInt32Array).size() != 4:
			exact = false
	if exact:
		for p: Variant in plan["pieces"]:
			var d: Dictionary = p
			var links: PackedInt32Array = d["links"]
			for dir: int in 4:
				if links[dir] != 0:
					park.world.relink_path(int(d["id"]), dir, links[dir])
		# A plain path laid beside a piece since it was taken up: plain paths
		# join every piece they meet, so one there at the time was joined
		# already. Queues are left as they were: their links are chosen.
		var g: PathGraph = park.world.paths
		for p: Variant in plan["pieces"]:
			var n: PathNode = g.node(int((p as Dictionary)["id"]))
			if n == null or n.kind != PathNode.KIND_PATH:
				continue
			for dir: int in 4:
				var m: PathNode = g.facing(n, dir) if n.links[dir] == 0 else null
				if m != null and m.kind == PathNode.KIND_PATH and not order.has(m.id):
					park.world.relink_path(n.id, dir, m.id)
	else:
		park.world.link_paths(order, _doors(park))
	var book: String = _book(command, L_REFUNDS)
	if result.cost > 0:
		park.finance.add(park, book, -result.cost)
	result.data["ids"] = Array(order)
	result.inverse = [{"type": "path_remove", "nodes": Array(order), "undo": true, "items": true, "refund": result.cost, "book": book}]
	park.events.push("world.paths_built", {"count": order.size(), "cost": result.cost})
	return result


# Path items ----------------------------------------------------------------


## The node and edge of an item command, or an error result.
func _item_target(park: Park, command: Dictionary) -> Variant:
	if not (CommandInput.has_int(command, "node", 1, 2147483647) and CommandInput.has_int(command, "edge", 0, 3)):
		return CommandResult.failure("bad_value")
	var n: PathNode = park.world.paths.node(int(command["node"]))
	if n == null:
		return CommandResult.failure("unknown_id", {"id": int(command["node"])})
	if n.kind == PathNode.KIND_ROAD:
		return CommandResult.failure("road", {"tile": n.tile})
	if not park.world.is_owned(n.tile):
		return CommandResult.failure("not_owned", {"tile": n.tile})
	return n


## Checks an item def for a node. Returns the def or an error result.
func _item_def(park: Park, n: PathNode, def_id: String) -> Variant:
	var def: SceneryDef = park.defs.scenery_item(def_id)
	if def == null or def.kind != "path_item":
		return CommandResult.failure("unknown_id", {"def": def_id})
	# Queue screens and misters (FEATURES F10) stand only on queue tiles.
	var queue_only: bool = def.role == "screen" or def.role == "mister"
	if n.kind == PathNode.KIND_QUEUE and not queue_only:
		return CommandResult.failure("queue_item", {"tile": n.tile, "def": def_id})
	if n.kind != PathNode.KIND_QUEUE and queue_only:
		return CommandResult.failure("needs_queue", {"tile": n.tile, "def": def_id})
	return def


func _check_item_place(park: Park, command: Dictionary) -> CommandResult:
	var target: Variant = _item_target(park, command)
	if target is CommandResult:
		return target
	var n: PathNode = target
	var edge: int = int(command["edge"])
	var def_id: String = CommandInput.get_string(command, "def")
	var got: Variant = _item_def(park, n, def_id)
	if got is CommandResult:
		return got
	var def: SceneryDef = got
	if not _available(park, def_id):
		return _not_available(park, def)
	if n.items[edge] != "":
		return CommandResult.failure("occupied", {"tile": n.tile, "def": n.items[edge]})
	if not park.finance.can_pay(def.build_cost):
		return _no_cash(park, def.build_cost)
	return CommandResult.success(def.build_cost, 0, {"tile": n.tile})


func _apply_item_place(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_item_place(park, command)
	if not result.ok:
		return result
	var node_id: int = int(command["node"])
	var edge: int = int(command["edge"])
	var def: SceneryDef = park.defs.scenery_item(str(command["def"]))
	park.world.set_item(node_id, edge, def.id, def.role == "bin", def.build_cost, _today(park), def.value)
	park.finance.add(park, L_PATHS, -def.build_cost)
	result.inverse = [{"type": "item_remove", "node": node_id, "edge": edge, "def": def.id, "undo": true}]
	park.events.push("world.item_built", {"node": node_id, "edge": edge, "def": def.id})
	return result


func _check_item_remove(park: Park, command: Dictionary) -> CommandResult:
	var target: Variant = _item_target(park, command)
	if target is CommandResult:
		return target
	var n: PathNode = target
	var edge: int = int(command["edge"])
	if n.items[edge] == "":
		return CommandResult.failure("empty", {"tile": n.tile})
	if CommandInput.get_bool(command, "undo"):
		if command.has("def") and CommandInput.get_string(command, "def") != n.items[edge]:
			return CommandResult.failure("changed", {"tile": n.tile})
		var back: int = _capped(command, n.item_paid[edge])
		if back < 0:
			return CommandResult.failure("bad_value", {"field": "refund"})
		return CommandResult.success(0, back, {"tile": n.tile})
	return CommandResult.success(0, _refund_of(park, n.item_paid[edge], n.item_day[edge], false, false), {"tile": n.tile})


func _apply_item_remove(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_item_remove(park, command)
	if not result.ok:
		return result
	var undo: bool = CommandInput.get_bool(command, "undo")
	var node_id: int = int(command["node"])
	var edge: int = int(command["edge"])
	var n: PathNode = park.world.paths.node(node_id)
	var restore: Dictionary = {
		"type": "item_restore", "node": node_id, "edge": edge, "def": n.items[edge],
		"paid": n.item_paid[edge], "day": n.item_day[edge], "charge": result.refund,
		"broken": n.item_broken[edge] != 0,
	}
	var book: String = _book(command, L_PATHS if undo else L_REFUNDS)
	restore["book"] = book
	park.world.clear_item(node_id, edge)
	if result.refund > 0:
		park.finance.add(park, book, result.refund)
	result.inverse = [restore]
	park.events.push("world.item_removed", {"node": node_id, "edge": edge})
	return result


func _check_item_restore(park: Park, command: Dictionary) -> CommandResult:
	var target: Variant = _item_target(park, command)
	if target is CommandResult:
		return target
	var n: PathNode = target
	var edge: int = int(command["edge"])
	var got: Variant = _item_def(park, n, CommandInput.get_string(command, "def"))
	if got is CommandResult:
		return got
	var def: SceneryDef = got
	if n.items[edge] != "":
		return CommandResult.failure("occupied", {"tile": n.tile, "def": n.items[edge]})
	if not (CommandInput.has_int(command, "paid", 0, def.build_cost) and CommandInput.has_int(command, "charge", 0, def.build_cost)
			and CommandInput.has_int(command, "day", -1000000, 100000000)):
		return CommandResult.failure("bad_value")
	var charge: int = int(command["charge"])
	var day: int = _restore_day(park, int(command["day"]))
	if charge > int(command["paid"]) or charge < _refund_of(park, int(command["paid"]), day, false, false):
		return CommandResult.failure("bad_value", {"field": "charge"})
	if charge > 0 and not sum_checked(command) and not park.finance.can_pay(charge):
		return _no_cash(park, charge)
	return CommandResult.success(charge, 0, {"tile": n.tile})


func _apply_item_restore(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_item_restore(park, command)
	if not result.ok:
		return result
	var def: SceneryDef = park.defs.scenery_item(str(command["def"]))
	# A broken item comes back broken, so undo is never a free repair.
	park.world.set_item(int(command["node"]), int(command["edge"]), def.id, def.role == "bin", int(command["paid"]), _restore_day(park, int(command["day"])), def.value, CommandInput.get_bool(command, "broken"))
	var book: String = _book(command, L_REFUNDS)
	if result.cost > 0:
		park.finance.add(park, book, -result.cost)
	result.inverse = [{"type": "item_remove", "node": int(command["node"]), "edge": int(command["edge"]), "def": def.id,
		"undo": true, "refund": result.cost, "book": book}]
	park.events.push("world.item_built", {"node": int(command["node"]), "edge": int(command["edge"]), "def": def.id})
	return result


# Scenery -------------------------------------------------------------------


## Tiles a side for a scenery def. Phase 2 reads the size the content files
## give the model ("2x2" is 2; full, quarter and edge items take a whole tile).
static func scenery_size(def: SceneryDef) -> int:
	return 2 if str(def.model_params.get("size", "F")) == "2x2" else 1


## True for an edge piece def: walls, fences, hedges ("E" in ROSTER 10, 11).
## New ones stand on a tile edge (DESIGN 18.1). Pure.
static func is_edge_def(def: SceneryDef) -> bool:
	return def != null and def.kind == "scenery" and str(def.model_params.get("size", "F")) == "E"


## True for items that stand in water (lily pads, pier posts, ROSTER 11).
static func scenery_on_water(def: SceneryDef) -> bool:
	return str(def.model_params.get("piece", "")) == "water"


## True for a scenery element whose posts stand on the ground although its
## box starts higher up (SceneryDef.over_path). Pure.
static func on_posts(park: Park, e: Dictionary) -> bool:
	if int(e.get("kind", -1)) != World.EL_SCENERY:
		return false
	var item: Dictionary = park.world.scenery_item(int(e["id"]))
	var def: SceneryDef = park.defs.scenery_item(str(item.get("def", "")))
	# A roof walls carry has no posts (DESIGN 18.1b).
	return def != null and def.over_path and not item.has("roof")


## Works out a scenery_place, or a scenery_restore when restore is true.
## Returns {"result", "def", "tile", "size", "from", "to"}. Pure.
func _plan_scenery(park: Park, command: Dictionary, restore: bool) -> Dictionary:
	var out: Dictionary = {"result": null}
	if not (CommandInput.has_int(command, "x", -1000000, 1000000) and CommandInput.has_int(command, "y", -1000000, 1000000)
			and CommandInput.has_int(command, "rot", 0, 3)):
		out["result"] = CommandResult.failure("bad_value")
		return out
	var def_id: String = CommandInput.get_string(command, "def")
	var def: SceneryDef = park.defs.scenery_item(def_id)
	if def == null or def.kind != "scenery":
		out["result"] = CommandResult.failure("unknown_id", {"def": def_id})
		return out
	if not restore and not _available(park, def_id):
		out["result"] = _not_available(park, def)
		return out
	if command.has("paint"):
		var paint_problem: String = PaintPalette.problem(command["paint"], def.paint_slots.size())
		if paint_problem != "":
			out["result"] = CommandResult.failure(paint_problem, {"field": "paint"})
			return out
	if command.has("text") and not (command["text"] is String and shows_text(def)):
		out["result"] = CommandResult.failure("bad_value", {"field": "text"})
		return out
	# New walls and fences stand on an edge; a restore without "edge" puts
	# back a whole tile one from a save made before edges.
	if command.has("edge") or command.has("face") or def.face or (is_edge_def(def) and (command.has("level") or not restore)):
		return _plan_edge(park, command, def, restore)
	var world: World = park.world
	var tile: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
	var size: int = scenery_size(def)
	var low: int = World.MAX_BOX
	var high: int = 0
	for t: Vector2i in world.footprint_tiles(tile, size):
		if not world.in_map(t):
			out["result"] = CommandResult.failure("off_map", {"tile": t})
			return out
		if not world.is_owned(t):
			out["result"] = CommandResult.failure("not_owned", {"tile": t})
			return out
		if world.is_water(t) != scenery_on_water(def):
			out["result"] = CommandResult.failure("water", {"tile": t, "needs_water": scenery_on_water(def)})
			return out
		low = mini(low, world.tile_low(t))
		high = maxi(high, world.tile_top(t))
	var from_h: int = low
	var to_h: int = high + maxi(1, def.clearance)
	# Wall levels a roof stands on (DESIGN 18.1b), 0 for a roof on posts.
	var roof: int = 0
	if def.over_path:
		# A roof on posts: free below path height (DESIGN 18.2).
		from_h = high + PathNode.CLEARANCE
		to_h = high + maxi(PathNode.CLEARANCE + 1, def.clearance)
		var asked: int = -1
		if command.has("level"):
			if not CommandInput.has_int(command, "level", 0, World.EDGE_LEVELS):
				out["result"] = CommandResult.failure("bad_value", {"field": "level"})
				return out
			asked = int(command["level"])
		if size == 1:
			if asked < 0:
				roof = roof_walls(park, tile)
			elif asked >= 1 and roof_carried(park, tile, asked):
				roof = asked
		if asked >= 1 and roof == 0:
			out["result"] = CommandResult.failure("no_support", {"tile": tile, "level": asked})
			return out
		if roof >= 1:
			from_h = high + World.EDGE_LEVEL_M * roof
			to_h = from_h + maxi(1, def.clearance - PathNode.CLEARANCE)
	elif command.has("level"):
		out["result"] = CommandResult.failure("bad_value", {"field": "level"})
		return out
	for t: Vector2i in world.footprint_tiles(tile, size):
		var b: Dictionary = world.element_blocker(t, from_h, to_h)
		if not b.is_empty():
			out["result"] = CommandResult.failure(_block_code(world, b), {"tile": t, "blocker": _named(park, b)})
			return out
	# A 2 by 2 item never stands across a wall (DESIGN 18.1a), placed or put back.
	var inner: int = wall_inside(park, world.footprint_tiles(tile, size), from_h, to_h)
	if inner != 0:
		out["result"] = CommandResult.failure("wall", {"tile": tile, "blocker": _named(park, {"kind": World.EL_SCENERY, "id": inner})})
		return out
	# A fireworks launch pad needs open sky and the park holds 16 (DESIGN 19.1).
	if def.role == Fireworks.LAUNCH_PAD:
		var sky: Dictionary = world.element_blocker(tile, to_h, World.MAX_BOX)
		if not sky.is_empty():
			out["result"] = CommandResult.failure("no_sky", {"tile": tile, "blocker": _named(park, sky)})
			return out
		if Fireworks.pad_ids(park).size() >= Fireworks.MAX_PADS:
			out["result"] = CommandResult.failure("too_many_pads", {"max": Fireworks.MAX_PADS})
			return out
	var cost: int = def.build_cost
	if restore:
		if not (CommandInput.has_int(command, "id", 1, 2147483647) and CommandInput.has_int(command, "charge", 0, def.build_cost)
				and CommandInput.has_int(command, "paid", 0, def.build_cost) and CommandInput.has_int(command, "day", -1000000, 100000000)):
			out["result"] = CommandResult.failure("bad_value")
			return out
		if world.scenery.has(int(command["id"])):
			out["result"] = CommandResult.failure("changed", {"id": int(command["id"])})
			return out
		cost = int(command["charge"])
		var least: int = _refund_of(park, int(command["paid"]), _restore_day(park, int(command["day"])), CommandInput.get_bool(command, "scen"), true)
		if cost > int(command["paid"]) or cost < least:
			out["result"] = CommandResult.failure("bad_value", {"field": "charge"})
			return out
	if not (restore and (cost == 0 or sum_checked(command))) and not park.finance.can_pay(cost):
		out["result"] = _no_cash(park, cost)
		return out
	var data: Dictionary = {"tile": tile}
	if def.over_path:
		data["level"] = roof
		data["posts"] = roof == 0
		data["from"] = from_h
		data["to"] = to_h
	out["result"] = CommandResult.success(cost, 0, data)
	out["def"] = def
	out["tile"] = tile
	out["size"] = size
	out["from"] = from_h
	out["to"] = to_h
	out["roof"] = roof
	return out


## The most tiles from wall to wall a roof on walls spans (DESIGN 18.1b).
const ROOF_SPAN: int = 12


## True when walls carry a roof on this tile at a level (1 to 4, DESIGN
## 18.1b): going straight from the tile both ways, along its row or along its
## column, a piece at level - 1 that is not a cap is met on each side, at most
## ROOF_SPAN tiles from wall to wall. Roofs never carry each other. ignore
## leaves out one edge piece, as if it were gone. Pure.
static func roof_carried(park: Park, tile: Vector2i, level: int, ignore: int = 0) -> bool:
	var w: World = park.world
	if level < 1 or level > World.EDGE_LEVELS or not w.has_edge_pieces() or not w.in_map(tile):
		return false
	for axis: int in 2:
		var one: int = _wall_reach(park, tile, axis, level - 1, ignore, ROOF_SPAN)
		if one < 0:
			continue
		var two: int = _wall_reach(park, tile, axis + 2, level - 1, ignore, ROOF_SPAN + 1 - one)
		if two >= 0:
			return true
	return false


## How many tiles from this one, itself counted, to the first carrying piece
## (not a cap, not ignore) at a level going straight toward side: 1 when it
## stands on this tile's own edge. -1 when none is met within most tiles or
## before the map ends. Pure.
static func _wall_reach(park: Park, tile: Vector2i, side: int, level: int, ignore: int, most: int) -> int:
	var w: World = park.world
	var t: Vector2i = tile
	for steps: int in range(1, most + 1):
		var id: int = w.edge_piece(t, side, level)
		if id != 0 and id != ignore:
			var def: SceneryDef = park.defs.scenery_item(str(w.scenery_item(id).get("def", "")))
			if def == null or not def.cap:
				return steps
		t += World.DIRS[side]
		if not w.in_map(t):
			return -1
	return -1


## The highest level (1 to 4) at which walls carry a roof on this tile, 0
## when they carry none: where a roof placed with no level stands. Pure.
static func roof_walls(park: Park, tile: Vector2i) -> int:
	for level: int in range(World.EDGE_LEVELS, 0, -1):
		if roof_carried(park, tile, level):
			return level
	return 0


## A roof that this edge piece carries and that would lose its walls with
## it gone: a roof at the level above the piece on a tile in the line across
## the edge, up to ROOF_SPAN tiles on each side. 0 for none. Pure.
static func _roof_held_by(park: Park, item: Dictionary, id: int) -> int:
	var w: World = park.world
	var side: int = int(item["edge"])
	var level: int = int(item["level"]) + 1
	if level > World.EDGE_LEVELS:
		return 0
	var inside: Vector2i = item["tile"]
	var back: int = (side + 2) % 4
	# The tiles on the inside going away from the edge, then the ones beyond it.
	for start: Array in [[inside, back], [inside + World.DIRS[side], side]]:
		var t: Vector2i = start[0]
		for i: int in ROOF_SPAN:
			if not w.in_map(t):
				break
			for e: Dictionary in w.elements_at(t):
				if int(e["kind"]) != World.EL_SCENERY:
					continue
				var roof: Dictionary = w.scenery_item(int(e["id"]))
				if int(roof.get("roof", 0)) == level and not roof_carried(park, t, level, id):
					return int(e["id"])
			t += World.DIRS[int(start[1])]
	return 0


## True for a roof that stands on walls (DESIGN 18.1b), which holds the land
## under it as one on posts does. Pure.
static func roof_on_walls(park: Park, e: Dictionary) -> bool:
	return int(e.get("kind", -1)) == World.EL_SCENERY and park.world.roof_level(int(e["id"])) > 0


## Works out an edge piece (DESIGN 18.1) for _plan_scenery. Returns its
## {"result", "def", "tile", "edge", "level"}. The result data on success:
## "tile", "edge", "level", "from", "to" (its box in meters), "rot" and
## "pos" ([x, y, z], where its model stands), for the tool's ghost. Pure.
func _plan_edge(park: Park, command: Dictionary, def: SceneryDef, restore: bool) -> Dictionary:
	var out: Dictionary = {"result": null}
	var world: World = park.world
	if not is_edge_def(def):
		out["result"] = CommandResult.failure("not_edge", {"def": def.id})
		return out
	if def.face:
		return _plan_face(park, command, def, restore)
	if command.has("face"):
		out["result"] = CommandResult.failure("bad_value", {"field": "face"})
		return out
	var tile: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
	var side: int = posmod(4 - int(command["rot"]), 4)
	if command.has("edge"):
		if not CommandInput.has_int(command, "edge", 0, 3):
			out["result"] = CommandResult.failure("bad_value", {"field": "edge"})
			return out
		side = int(command["edge"])
	if not world.in_map(tile):
		out["result"] = CommandResult.failure("off_map", {"tile": tile})
		return out
	var level: int = world.next_edge_level(tile, side)
	if command.has("level"):
		if not CommandInput.has_int(command, "level", 0, World.EDGE_LEVELS - 1):
			out["result"] = CommandResult.failure("bad_value", {"field": "level"})
			return out
		level = int(command["level"])
	var where: Dictionary = {"tile": tile, "edge": side, "level": level}
	if not world.is_owned(tile):
		out["result"] = CommandResult.failure("not_owned", where)
		return out
	if world.is_water(tile) != scenery_on_water(def):
		where["needs_water"] = scenery_on_water(def)
		out["result"] = CommandResult.failure("water", where)
		return out
	if level < 0:
		out["result"] = CommandResult.failure("full", where)
		return out
	var taken: int = world.edge_piece(tile, side, level)
	if taken != 0:
		where["blocker"] = _named(park, {"kind": World.EL_SCENERY, "id": taken})
		out["result"] = CommandResult.failure("occupied", where)
		return out
	if level > 0 and world.edge_piece(tile, side, level - 1) == 0:
		out["result"] = CommandResult.failure("no_support", where)
		return out
	if level > 0:
		# Nothing stands on a cap, such as a top trim (SceneryDef.cap).
		var under: int = world.edge_piece(tile, side, level - 1)
		var under_def: SceneryDef = park.defs.scenery_item(str(world.scenery_item(under).get("def", "")))
		if under_def != null and under_def.cap:
			where["blocker"] = _named(park, {"kind": World.EL_SCENERY, "id": under})
			out["result"] = CommandResult.failure("on_cap", where)
			return out
	var band: Vector2i = world.edge_band(tile, side, level)
	var why: Dictionary = edge_problem(park, tile, side, band.x, band.y, def.role == "gate")
	if not why.is_empty():
		var code: String = str(why["error"])
		why.erase("error")
		why.merge(where)
		out["result"] = CommandResult.failure(code, why)
		return out
	var cost: int = def.build_cost
	if restore:
		if not (CommandInput.has_int(command, "id", 1, 2147483647) and CommandInput.has_int(command, "charge", 0, def.build_cost)
				and CommandInput.has_int(command, "paid", 0, def.build_cost) and CommandInput.has_int(command, "day", -1000000, 100000000)):
			out["result"] = CommandResult.failure("bad_value")
			return out
		if world.scenery.has(int(command["id"])):
			out["result"] = CommandResult.failure("changed", {"id": int(command["id"])})
			return out
		cost = int(command["charge"])
		var least: int = _refund_of(park, int(command["paid"]), _restore_day(park, int(command["day"])), CommandInput.get_bool(command, "scen"), true)
		if cost > int(command["paid"]) or cost < least:
			out["result"] = CommandResult.failure("bad_value", {"field": "charge"})
			return out
	if not (restore and (cost == 0 or sum_checked(command))) and not park.finance.can_pay(cost):
		out["result"] = _no_cash(park, cost)
		return out
	var pos: Vector3 = world.edge_pos(tile, side, level)
	out["result"] = CommandResult.success(cost, 0, {"tile": tile, "edge": side, "level": level, "from": band.x, "to": band.y,
		"rot": World.edge_rot(side), "pos": [pos.x, pos.y, pos.z]})
	out["def"] = def
	out["tile"] = tile
	out["edge"] = side
	out["level"] = level
	return out


## Works out a face piece (FEATURES F26) for _plan_edge: on the wall at the
## command's tile, edge and level (0 when left out), on face 0 or 1 (0 when
## left out). It takes no room and blocks nothing. The record keeps the
## wall's own tile and side, so a face asked from the tile across the edge
## is turned round. Returns {"result", "def", "tile", "edge", "level",
## "face"}; the result data on success as for an edge piece, with "face".
## Pure.
func _plan_face(park: Park, command: Dictionary, def: SceneryDef, restore: bool) -> Dictionary:
	var out: Dictionary = {"result": null}
	var world: World = park.world
	var tile: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
	var side: int = posmod(4 - int(command["rot"]), 4)
	var level: int = 0
	var face: int = 0
	for key: String in ["edge", "level", "face"]:
		if command.has(key) and not CommandInput.has_int(command, key, 0, {"edge": 3, "level": World.EDGE_LEVELS - 1, "face": 1}[key]):
			out["result"] = CommandResult.failure("bad_value", {"field": key})
			return out
	if command.has("edge"):
		side = int(command["edge"])
	if command.has("level"):
		level = int(command["level"])
	if command.has("face"):
		face = int(command["face"])
	if not world.in_map(tile) and not world.in_map(tile + World.DIRS[side]):
		out["result"] = CommandResult.failure("off_map", {"tile": tile})
		return out
	var wall: int = world.edge_piece(tile, side, level)
	if wall == 0:
		out["result"] = CommandResult.failure("no_wall", {"tile": tile, "edge": side, "level": level, "face": face})
		return out
	var wall_item: Dictionary = world.scenery_item(wall)
	if wall_item["tile"] != tile:
		tile = wall_item["tile"]
		side = int(wall_item["edge"])
		face = 1 - face
	var where: Dictionary = {"tile": tile, "edge": side, "level": level, "face": face}
	if not world.is_owned(tile):
		out["result"] = CommandResult.failure("not_owned", where)
		return out
	var taken: int = world.face_piece(tile, side, level, face)
	if taken != 0:
		where["blocker"] = _named(park, {"kind": World.EL_SCENERY, "id": taken})
		out["result"] = CommandResult.failure("occupied", where)
		return out
	var cost: int = def.build_cost
	if restore:
		if not (CommandInput.has_int(command, "id", 1, 2147483647) and CommandInput.has_int(command, "charge", 0, def.build_cost)
				and CommandInput.has_int(command, "paid", 0, def.build_cost) and CommandInput.has_int(command, "day", -1000000, 100000000)):
			out["result"] = CommandResult.failure("bad_value")
			return out
		if world.scenery.has(int(command["id"])):
			out["result"] = CommandResult.failure("changed", {"id": int(command["id"])})
			return out
		cost = int(command["charge"])
		var least: int = _refund_of(park, int(command["paid"]), _restore_day(park, int(command["day"])), CommandInput.get_bool(command, "scen"), true)
		if cost > int(command["paid"]) or cost < least:
			out["result"] = CommandResult.failure("bad_value", {"field": "charge"})
			return out
	if not (restore and (cost == 0 or sum_checked(command))) and not park.finance.can_pay(cost):
		out["result"] = _no_cash(park, cost)
		return out
	var band: Vector2i = world.edge_band(tile, side, level)
	var pos: Vector3 = world.edge_pos(tile, side, level)
	out["result"] = CommandResult.success(cost, 0, {"tile": tile, "edge": side, "level": level, "face": face, "from": band.x, "to": band.y,
		"rot": World.edge_rot(side if face == 0 else side + 2), "pos": [pos.x, pos.y, pos.z]})
	out["def"] = def
	out["tile"] = tile
	out["edge"] = side
	out["level"] = level
	out["face"] = face
	return out


## Why an edge piece may not take the box from, to on this side of the tile,
## as {"error", ...}, or an empty dictionary (DESIGN 18.1). A wall never cuts
## a path: it is refused where a path link crosses the edge ("path_link")
## and in front of a ride gate or a stall counter ("door"); only a gate
## piece (gate true) may stand there, and it blocks nothing. It is refused
## across anything that spans the edge ("blocked"): track running over it,
## or one ride, stall, gate or 2 by 2 item on both tiles. A map tree in the
## way is looked through while TreeClearing collects (World.ghost_skip).
## Pure.
static func edge_problem(park: Park, tile: Vector2i, side: int, from: int, to: int, gate: bool) -> Dictionary:
	var w: World = park.world
	var other: Vector2i = tile + World.DIRS[side]
	var back: int = (side + 2) % 4
	var inside: bool = w.in_map(other)
	if not gate:
		for n: PathNode in w.paths.nodes_at(tile):
			if n.links[side] != 0 and n.z < to and from < n.box_to():
				return {"error": "path_link", "node": n.id}
		if inside:
			for n: PathNode in w.paths.nodes_at(other):
				if n.links[back] != 0 and n.z < to and from < n.box_to():
					return {"error": "path_link", "node": n.id}
		for id: int in park.rides.ids:
			var r: Ride = park.rides.ride(id)
			if (r.entrance == tile and r.entrance_dir == side) or (r.entrance == other and r.entrance_dir == back) \
					or (r.exit == tile and r.exit_dir == side) or (r.exit == other and r.exit_dir == back):
				return {"error": "door", "blocker": _named(park, {"kind": World.EL_RIDE, "id": id})}
			# The gates of a ride's other stations too.
			for p: TrackStation in r.platforms:
				if (p.entrance == tile and p.entrance_dir == side) or (p.entrance == other and p.entrance_dir == back) \
						or (p.exit == tile and p.exit_dir == side) or (p.exit == other and p.exit_dir == back):
					return {"error": "door", "blocker": _named(park, {"kind": World.EL_RIDE, "id": id})}
		for id: int in park.stalls.ids:
			var st: Stall = park.stalls.stall(id)
			if (st.tile == tile and st.rot == side) or (st.tile == other and st.rot == back):
				return {"error": "door", "blocker": _named(park, {"kind": World.EL_STALL, "id": id})}
	if not inside:
		return {}
	var there: Array[Dictionary] = w.elements_at(other)
	for e: Dictionary in w.elements_at(tile):
		var kind: int = int(e["kind"])
		var id: int = int(e["id"])
		if kind == World.EL_PATH or not (int(e["from"]) < to and from < int(e["to"])):
			continue
		var spans: bool = false
		if kind == World.EL_TRACK:
			spans = _track_crosses(park, id, tile, other, from, to)
		else:
			for f: Dictionary in there:
				if int(f["kind"]) == kind and int(f["id"]) == id and int(f["from"]) < to and from < int(f["to"]):
					spans = true
					break
		if not spans:
			continue
		if w.ghost_on and kind == World.EL_SCENERY and w.ghost_skip(id):
			continue
		return {"error": _block_code(w, e), "blocker": _named(park, e)}
	return {}


## True when the ride's track runs across the edge between tiles a and b
## inside the box from, to: one piece over both tiles, or one piece on a
## and the next on b. Pure.
static func _track_crosses(park: Park, ride_id: int, a: Vector2i, b: Vector2i, from: int, to: int) -> bool:
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null:
		return true
	var segs: Array = r.track.segments
	var n: int = segs.size()
	var on_a: PackedByteArray = PackedByteArray()
	var on_b: PackedByteArray = PackedByteArray()
	on_a.resize(n)
	on_b.resize(n)
	for i: int in n:
		var seg: TrackSegment = segs[i]
		for box: Array in seg.boxes:
			if not (int(box[2]) < to and from < int(box[3])):
				continue
			var t: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if t == a:
				on_a[i] = 1
			elif t == b:
				on_b[i] = 1
	var ring: bool = r.track.is_circuit_complete()
	for i: int in n:
		if on_a[i] != 0 and on_b[i] != 0:
			return true
		var j: int = i + 1
		if j >= n:
			if not ring:
				continue
			j = 0
		if (on_a[i] != 0 and on_b[j] != 0) or (on_b[i] != 0 and on_a[j] != 0):
			return true
	return false


## The edge piece that keeps a new path piece on tile from z to top from its
## neighbor: one standing on a side of the tile, across from a path piece
## (built, or earlier in the stroke: taken) at that height, that is not a
## gate. A wall never cuts a path link, so the path is refused instead. 0 for
## none. Pure.
static func _wall_beside(park: Park, tile: Vector2i, z: int, top: int, taken: Dictionary[Vector2i, Array]) -> int:
	var w: World = park.world
	if not w.has_edge_pieces():
		return 0
	for side: int in 4:
		var id: int = wall_between(park, tile, side, z, top)
		if id == 0:
			continue
		var other: Vector2i = tile + World.DIRS[side]
		for n: PathNode in w.paths.nodes_at(other):
			if n.z < top and z < n.box_to():
				return id
		for box: Variant in taken.get(other, []):
			var bx: Vector2i = box
			if bx.x < top and z < bx.y:
				return id
	return 0


## A wall that stands between two of these tiles, side by side, inside the
## heights from and to: the lowest id found that is not a gate (DESIGN
## 18.1a). 0 for none. For anything of more than one tile. Pure.
static func wall_inside(park: Park, tiles: Array[Vector2i], from: int, to: int) -> int:
	if tiles.size() < 2 or not park.world.has_edge_pieces():
		return 0
	var found: int = 0
	for t: Vector2i in tiles:
		for side: int in [1, 2]:
			if not tiles.has(t + World.DIRS[side]):
				continue
			var id: int = wall_between(park, t, side, from, to)
			if id != 0 and (found == 0 or id < found):
				found = id
	return found


## The edge piece on this side of the tile that stops a way through between
## the heights from and to: the lowest one in that band that is not a gate
## (DESIGN 18.1). 0 for none. For anything that would open across an edge.
## Pure.
static func wall_between(park: Park, tile: Vector2i, side: int, from: int, to: int) -> int:
	var w: World = park.world
	if not w.has_edge_pieces():
		return 0
	for id: int in w.edge_pieces(tile, side):
		if id == 0:
			continue
		var item: Dictionary = w.scenery_item(id)
		if not (int(item["z"]) < to and from < int(item["to"])):
			continue
		var def: SceneryDef = park.defs.scenery_item(str(item["def"]))
		if def != null and def.role == "gate":
			continue
		return id
	return 0


func _apply_scenery_place(park: Park, command: Dictionary, restore: bool) -> CommandResult:
	var plan: Dictionary = _plan_scenery(park, command, restore)
	var result: CommandResult = plan["result"]
	if not result.ok:
		return result
	var def: SceneryDef = plan["def"]
	if plan.has("face"):
		return _apply_face_place(park, command, restore, plan)
	if plan.has("edge"):
		return _apply_edge_place(park, command, restore, plan)
	var rot: int = int(command["rot"])
	var id: int
	if restore:
		id = park.world.add_scenery(def.id, plan["tile"], plan["size"], rot, plan["from"], plan["to"], def.value,
				int(command["paid"]), _restore_day(park, int(command["day"])), CommandInput.get_bool(command, "scen"), int(command["id"]))
		var book: String = _book(command, L_REFUNDS)
		if result.cost > 0:
			park.finance.add(park, book, -result.cost)
		result.inverse = [{"type": "scenery_remove", "id": id, "undo": true, "refund": result.cost, "book": book}]
	else:
		id = park.world.add_scenery(def.id, plan["tile"], plan["size"], rot, plan["from"], plan["to"], def.value,
				def.build_cost, _today(park), false)
		park.finance.add(park, L_PATHS, -result.cost)
		result.inverse = [{"type": "scenery_remove", "id": id, "undo": true}]
	if int(plan.get("roof", 0)) >= 1:
		park.world.set_roof_walls(id, int(plan["roof"]))
	result.data["id"] = id
	if command.has("paint"):
		_store_paint(park, id, PaintPalette.from_command(command["paint"]), false)
	if command.has("text"):
		_store_text(park, id, str(command["text"]), false)
	park.events.push("world.scenery_built", {"id": id, "def": def.id})
	return result


func _apply_edge_place(park: Park, command: Dictionary, restore: bool, plan: Dictionary) -> CommandResult:
	var result: CommandResult = plan["result"]
	var def: SceneryDef = plan["def"]
	var tile: Vector2i = plan["tile"]
	var side: int = int(plan["edge"])
	var level: int = int(plan["level"])
	var id: int
	if restore:
		id = park.world.add_edge_scenery(def.id, tile, side, level, def.value, int(command["paid"]),
				_restore_day(park, int(command["day"])), CommandInput.get_bool(command, "scen"), int(command["id"]))
		var book: String = _book(command, L_REFUNDS)
		if result.cost > 0:
			park.finance.add(park, book, -result.cost)
		result.inverse = [{"type": "scenery_remove", "id": id, "undo": true, "refund": result.cost, "book": book}]
	else:
		id = park.world.add_edge_scenery(def.id, tile, side, level, def.value, def.build_cost, _today(park), false)
		park.finance.add(park, L_PATHS, -result.cost)
		result.inverse = [{"type": "scenery_remove", "id": id, "undo": true}]
	result.data["id"] = id
	if command.has("paint"):
		_store_paint(park, id, PaintPalette.from_command(command["paint"]), false)
	park.events.push("world.scenery_built", {"id": id, "def": def.id})
	return result


func _apply_face_place(park: Park, command: Dictionary, restore: bool, plan: Dictionary) -> CommandResult:
	var result: CommandResult = plan["result"]
	var def: SceneryDef = plan["def"]
	var tile: Vector2i = plan["tile"]
	var id: int
	if restore:
		id = park.world.add_face_scenery(def.id, tile, int(plan["edge"]), int(plan["level"]), int(plan["face"]), def.value, int(command["paid"]),
				_restore_day(park, int(command["day"])), CommandInput.get_bool(command, "scen"), int(command["id"]))
		var book: String = _book(command, L_REFUNDS)
		if result.cost > 0:
			park.finance.add(park, book, -result.cost)
		result.inverse = [{"type": "scenery_remove", "id": id, "undo": true, "refund": result.cost, "book": book}]
	else:
		id = park.world.add_face_scenery(def.id, tile, int(plan["edge"]), int(plan["level"]), int(plan["face"]), def.value, def.build_cost, _today(park), false)
		park.finance.add(park, L_PATHS, -result.cost)
		result.inverse = [{"type": "scenery_remove", "id": id, "undo": true}]
	result.data["id"] = id
	if command.has("paint"):
		_store_paint(park, id, PaintPalette.from_command(command["paint"]), false)
	park.events.push("world.scenery_built", {"id": id, "def": def.id})
	return result


## Checks an edge piece swap. A good result's cost is what the player pays
## and its refund what they get back (one of them is 0); data "id", "def"
## and "money" (paid out of cash, below 0 for money back). With "undo" the
## command puts back the old piece: "paid", "day" and "scen" of the old
## piece, and "money", what goes back to the player (below 0 to charge).
func _check_swap_edge(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.has_int(command, "id", 1, 2147483647) or not (command.get("def") is String):
		return CommandResult.failure("bad_value")
	var w: World = park.world
	var id: int = int(command["id"])
	var item: Dictionary = w.scenery_item(id)
	if item.is_empty():
		return CommandResult.failure("unknown_id", {"id": id})
	if not item.has("edge") or item.has("face"):
		return CommandResult.failure("not_edge", {"id": id})
	var def_id: String = str(command["def"])
	var def: SceneryDef = park.defs.scenery_item(def_id)
	if def == null or def.kind != "scenery":
		return CommandResult.failure("unknown_id", {"def": def_id})
	if not is_edge_def(def) or def.face:
		return CommandResult.failure("not_edge", {"def": def_id})
	var undo: bool = CommandInput.get_bool(command, "undo")
	if not undo and not _available(park, def_id):
		return _not_available(park, def)
	var tile: Vector2i = item["tile"]
	var side: int = int(item["edge"])
	var level: int = int(item["level"])
	var where: Dictionary = {"tile": tile, "edge": side, "level": level}
	if not w.is_owned(tile):
		return CommandResult.failure("not_owned", where)
	if w.is_water(tile) != scenery_on_water(def):
		where["needs_water"] = scenery_on_water(def)
		return CommandResult.failure("water", where)
	if def.cap:
		# Nothing stands on a cap: not a piece above, not a roof it carries.
		var above: int = w.edge_piece(tile, side, level + 1)
		if above == 0:
			above = _roof_held_by(park, item, id)
		if above != 0:
			where["above"] = above
			return CommandResult.failure("holds_up", where)
	var why: Dictionary = edge_problem(park, tile, side, int(item["z"]), int(item["to"]), def.role == "gate")
	if not why.is_empty():
		var code: String = str(why["error"])
		why.erase("error")
		where.merge(why)
		return CommandResult.failure(code, where)
	var money: int = def.build_cost - scenery_refund(park, id)
	if undo:
		var old: SceneryDef = park.defs.scenery_item(str(item["def"]))
		var top: int = old.build_cost if old != null else 0
		if not (CommandInput.has_int(command, "money", -def.build_cost, top) and CommandInput.has_int(command, "paid", 0, def.build_cost)
				and CommandInput.has_int(command, "day", -1000000, 100000000)):
			return CommandResult.failure("bad_value")
		# Never more than taking the piece up now would pay back, less what
		# putting the old one back would refund (ARCHITECTURE 5.4): the rule
		# of a restore. The swap's own undo on the same day pays exactly that.
		var most: int = scenery_refund(park, id) - _refund_of(park, int(command["paid"]), _restore_day(park, int(command["day"])), CommandInput.get_bool(command, "scen"), true)
		if int(command["money"]) > most:
			return CommandResult.failure("bad_value", {"field": "money"})
		money = -int(command["money"])
	if money > 0 and not (undo and sum_checked(command)) and not park.finance.can_pay(money):
		return _no_cash(park, money)
	return CommandResult.success(maxi(money, 0), maxi(-money, 0), {"id": id, "def": def_id, "money": money, "tile": tile, "edge": side, "level": level})


func _apply_swap_edge(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_swap_edge(park, command)
	if not result.ok:
		return result
	var w: World = park.world
	var id: int = int(command["id"])
	var item: Dictionary = w.scenery_item(id)
	var def: SceneryDef = park.defs.scenery_item(str(command["def"]))
	var money: int = int(result.data["money"])
	var undo: bool = CommandInput.get_bool(command, "undo")
	var back: Dictionary = {
		"type": "scenery_swap_edge", "id": id, "def": item["def"], "undo": true,
		"paid": item["paid"], "day": item["day"], "scen": item["scen"], "money": money,
	}
	if undo:
		w.swap_edge_scenery(id, def.id, def.value, int(command["paid"]), _restore_day(park, int(command["day"])), CommandInput.get_bool(command, "scen"))
		# Money goes back the way it came (DESIGN 13.2, 21.2).
		if money < 0:
			park.finance.add(park, L_PATHS, -money)
		elif money > 0:
			park.finance.add(park, L_REFUNDS, -money)
	else:
		w.swap_edge_scenery(id, def.id, def.value, def.build_cost, _today(park), false)
		if money != 0:
			park.finance.add(park, L_PATHS if money > 0 else L_REFUNDS, -money)
	result.inverse = [back]
	park.events.push("world.scenery_swapped", {"id": id, "def": def.id})
	return result


func _check_scenery_remove(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.has_int(command, "id", 1, 2147483647):
		return CommandResult.failure("bad_value")
	var id: int = int(command["id"])
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty():
		return CommandResult.failure("unknown_id", {"id": id})
	var tile: Vector2i = item["tile"]
	for t: Vector2i in park.world.footprint_tiles(tile, int(item["size"])):
		if not park.world.is_owned(t):
			return CommandResult.failure("not_owned", {"tile": t})
	if item.has("edge") and not item.has("face"):
		# A stack comes down from the top (DESIGN 18.1).
		var above: int = park.world.edge_piece(tile, int(item["edge"]), int(item["level"]) + 1)
		if above != 0:
			return CommandResult.failure("holds_up", {"tile": tile, "edge": int(item["edge"]), "level": int(item["level"]), "above": above})
		var roof: int = _roof_held_by(park, item, id)
		if roof != 0:
			return CommandResult.failure("holds_up", {"tile": tile, "edge": int(item["edge"]), "level": int(item["level"]), "above": roof})
	# Its face pieces (F26) go with a wall, by the same refund rule.
	var faces_back: int = 0
	for face_id: int in _faces_of(park, item):
		faces_back += _face_refund(park, park.world.scenery_item(face_id), CommandInput.get_bool(command, "undo"))
	if CommandInput.get_bool(command, "undo"):
		var back: int = _capped(command, 0 if bool(item["scen"]) else int(item["paid"]))
		if back < 0:
			return CommandResult.failure("bad_value", {"field": "refund"})
		return CommandResult.success(0, back + faces_back, {"tile": tile})
	return CommandResult.success(0, _refund_of(park, int(item["paid"]), int(item["day"]), bool(item["scen"]), true) + faces_back, {"tile": tile})


## The face pieces on a wall (FEATURES F26), ascending; none for anything
## that is not a wall. Pure.
static func _faces_of(park: Park, item: Dictionary) -> PackedInt32Array:
	if not item.has("edge") or item.has("face"):
		return PackedInt32Array()
	return park.world.faces_on(item["tile"], int(item["edge"]), int(item["level"]))


## What a face piece pays back when its wall goes: all it cost on an undo, by
## the rule of scenery_remove otherwise. Pure.
func _face_refund(park: Park, face: Dictionary, undo: bool) -> int:
	if undo:
		return 0 if bool(face["scen"]) else int(face["paid"])
	return _refund_of(park, int(face["paid"]), int(face["day"]), bool(face["scen"]), true)


func _apply_scenery_remove(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_scenery_remove(park, command)
	if not result.ok:
		return result
	var undo: bool = CommandInput.get_bool(command, "undo")
	var id: int = int(command["id"])
	var item: Dictionary = park.world.scenery_item(id)
	var tile: Vector2i = item["tile"]
	var restore: Dictionary = {
		"type": "scenery_restore", "id": id, "def": item["def"], "x": tile.x, "y": tile.y,
		"rot": item["rot"], "paid": item["paid"], "day": item["day"], "scen": item["scen"],
		"charge": result.refund,
	}
	if item.has("edge"):
		restore["edge"] = item["edge"]
		restore["level"] = item["level"]
	if item.has("face"):
		restore["face"] = item["face"]
	if item.has("paint"):
		restore["paint"] = (item["paint"] as Array).duplicate()
	if item.has("text"):
		restore["text"] = str(item["text"])
	if not item.has("edge"):
		var def: SceneryDef = park.defs.scenery_item(str(item["def"]))
		if def != null and def.over_path:
			# A roof comes back at its own height, on posts or on walls.
			restore["level"] = int(item.get("roof", 0))
	var book: String = _book(command, L_PATHS if undo else L_REFUNDS)
	restore["book"] = book
	# Face pieces come off first and go back after their wall.
	var inverse: Array[Dictionary] = [restore]
	for face_id: int in _faces_of(park, item):
		var face: Dictionary = park.world.scenery_item(face_id)
		var face_tile: Vector2i = face["tile"]
		var back: Dictionary = {
			"type": "scenery_restore", "id": face_id, "def": face["def"], "x": face_tile.x, "y": face_tile.y,
			"rot": face["rot"], "paid": face["paid"], "day": face["day"], "scen": face["scen"],
			"charge": _face_refund(park, face, undo), "edge": face["edge"], "level": face["level"], "face": face["face"], "book": book,
		}
		if face.has("paint"):
			back["paint"] = (face["paint"] as Array).duplicate()
		inverse.append(back)
		# The wall's own restore charges only what the wall paid back.
		restore["charge"] = int(restore["charge"]) - int(back["charge"])
		park.world.remove_scenery(face_id)
		park.events.push("world.scenery_removed", {"id": face_id})
	park.world.remove_scenery(id)
	if result.refund > 0:
		park.finance.add(park, book, result.refund)
	result.inverse = inverse
	park.events.push("world.scenery_removed", {"id": id})
	return result


# Paint ---------------------------------------------------------------------


## The check of scenery_paint: a known item on owned land whose definition
## has paint slots, and a good paint list. Free. Pure.
func _check_scenery_paint(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.has_int(command, "id", 1, 2147483647):
		return CommandResult.failure("bad_value")
	var id: int = int(command["id"])
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty():
		return CommandResult.failure("unknown_id", {"id": id})
	var tile: Vector2i = item["tile"]
	if not park.world.is_owned(tile):
		return CommandResult.failure("not_owned", {"tile": tile})
	var def: SceneryDef = park.defs.scenery_item(str(item["def"]))
	if def == null or def.paint_slots.is_empty():
		return CommandResult.failure("not_paintable", {"id": id})
	var problem: String = PaintPalette.problem(command.get("paint"), def.paint_slots.size())
	if problem != "":
		return CommandResult.failure(problem, {"id": id})
	return CommandResult.success(0, 0, {"id": id, "tile": tile})


func _apply_scenery_paint(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_scenery_paint(park, command)
	if not result.ok:
		return result
	var id: int = int(command["id"])
	var back: Dictionary = scenery_paint(id, PaintPalette.to_save(scenery_paint_of(park, id)))
	back["undo"] = true
	result.inverse = [back]
	_store_paint(park, id, PaintPalette.from_command(command["paint"]), true)
	return result


## The check of scenery_text: a known sign item on owned land and a text.
func _check_scenery_text(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.has_int(command, "id", 1, 2147483647) or not (command.get("text") is String):
		return CommandResult.failure("bad_value")
	var id: int = int(command["id"])
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty():
		return CommandResult.failure("unknown_id", {"id": id})
	var tile: Vector2i = item["tile"]
	if not park.world.is_owned(tile):
		return CommandResult.failure("not_owned", {"tile": tile})
	if not shows_text(park.defs.scenery_item(str(item["def"]))):
		return CommandResult.failure("not_a_sign", {"id": id})
	return CommandResult.success(0, 0, {"id": id, "tile": tile})


func _apply_scenery_text(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = _check_scenery_text(park, command)
	if not result.ok:
		return result
	var id: int = int(command["id"])
	var back: Dictionary = scenery_text(id, str(park.world.scenery_item(id).get("text", "")))
	back["undo"] = true
	result.inverse = [back]
	_store_text(park, id, str(command["text"]), true)
	result.data["text"] = str(park.world.scenery_item(id).get("text", ""))
	return result


## Keeps a sign's words in its record ("text", cleaned, only while not
## empty), marks its chunk for the scenery view and, when told, pushes a
## "scenery.text" event naming the item.
static func _store_text(park: Park, id: int, text: String, tell: bool) -> void:
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty():
		return
	var clean: String = CommandInput.clean_text(text, SIGN_TEXT_MAX)
	if clean == "":
		item.erase("text")
	else:
		item["text"] = clean
	park.world.mark_dirty(World.LAYER_SCENERY, item["tile"], false)
	if tell:
		park.events.push("scenery.text", {"id": id})


## A scenery item's colors: SLOTS ints, -1 where it keeps the model's own.
## Pure.
static func scenery_paint_of(park: Park, id: int) -> PackedInt32Array:
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty() or not item.has("paint"):
		return PaintPalette.default_paint()
	return PaintPalette.from_save(item["paint"], PaintPalette.SLOTS)


## Keeps the colors in the item's record ("paint", only while not all -1),
## marks its chunk for the scenery view and, when told, pushes a
## "scenery.painted" event naming the item.
static func _store_paint(park: Park, id: int, paint: PackedInt32Array, tell: bool) -> void:
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty():
		return
	if PaintPalette.is_default(paint):
		item.erase("paint")
	else:
		item["paint"] = PaintPalette.to_save(paint)
	# Only looks: the ride bonuses do not need working out again.
	park.world.mark_dirty(World.LAYER_SCENERY, item["tile"], false)
	if tell:
		park.events.push("scenery.painted", {"id": id})
