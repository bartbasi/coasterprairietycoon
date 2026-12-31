# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ScenarioEditArea
extends CommandArea
## Scenario editor commands (DESIGN 4.3, UX 11.2) for what the normal tools
## do not cover. They work only in an editing session (ScenarioEditor) and
## refuse with "not_editing" anywhere else. Each one's result carries its
## undo in inverse, like every build command.
##
## Map: editor_map_size (only while the map is untouched), editor_land,
## editor_gate and editor_gate_clear, editor_road and editor_road_remove,
## editor_arrival. Park: editor_ride, editor_stall, editor_item,
## editor_litter, editor_guests. Content: editor_content. Rules: editor_rule, editor_goal.
## Name: editor_info. The *_put commands are the undo of the ones before.

const TYPES: PackedStringArray = [
	"editor_map_size", "editor_land", "editor_land_put", "editor_gate", "editor_gate_clear", "editor_road",
	"editor_road_remove", "editor_arrival", "editor_ride", "editor_stall", "editor_item", "editor_litter", "editor_guests",
	"editor_content", "editor_content_put", "editor_rule", "editor_goal", "editor_info",
]
const MIN_MAP: int = 32
const LAND_STATES: PackedStringArray = ["owned", "sale", "none"]
const CONTENT_STATES: PackedStringArray = ["available", "research", "none"]
const RIDE_KEYS: PackedStringArray = ["state", "age_months", "condition", "price_factor"]
## Most tiles in one road command.
const MAX_ROAD: int = 1024


static func map_size(w: int, h: int) -> Dictionary:
	return {"type": "editor_map_size", "w": w, "h": h}


## state: "owned", "sale" (price in cents per tile) or "none" (not available).
static func land(rect: Rect2i, state: String, price: int = 0) -> Dictionary:
	return {"type": "editor_land", "x0": rect.position.x, "y0": rect.position.y, "x1": rect.end.x - 1, "y1": rect.end.y - 1, "state": state, "price": price}


static func gate(x: int, y: int, dir: int) -> Dictionary:
	return {"type": "editor_gate", "x": x, "y": y, "dir": dir}


static func gate_clear() -> Dictionary:
	return {"type": "editor_gate_clear"}


## tiles: [[x, y, z, slope], ...] linked in order. slope -1 is flat, else the
## direction the piece rises toward (2 m per tile).
static func road(tiles: Array) -> Dictionary:
	return {"type": "editor_road", "tiles": tiles}


## tiles: [[x, y, z], ...], road pieces to take away.
static func road_remove(tiles: Array) -> Dictionary:
	return {"type": "editor_road_remove", "tiles": tiles}


## The road tile at the map edge where guests arrive. (-1, -1) clears it.
static func arrival(x: int, y: int) -> Dictionary:
	return {"type": "editor_arrival", "x": x, "y": y}


## key "state" takes "open", "closed", "broken" or "untested" (tracked rides
## only); "age_months", "condition" (0 to 100) and "price_factor" (percent
## of the fair price, 0 for the ride's own price) take whole numbers.
static func ride(ride_id: int, key: String, value: Variant) -> Dictionary:
	return {"type": "editor_ride", "ride": ride_id, "key": key, "value": value}


static func stall(stall_id: int, price_factor: int) -> Dictionary:
	return {"type": "editor_stall", "stall": stall_id, "price_factor": price_factor}


static func item(node_id: int, edge: int, broken: bool) -> Dictionary:
	return {"type": "editor_item", "node": node_id, "edge": edge, "broken": broken}


static func litter(count: int, seed_value: int) -> Dictionary:
	return {"type": "editor_litter", "count": count, "seed": seed_value}


## Guests at the start (DESIGN 4.3 step 2): count, the percent that start
## lost, a seed. A count of 0 means none.
static func guests(count: int, lost_pct: int, seed_value: int) -> Dictionary:
	return {"type": "editor_guests", "count": count, "lost": lost_pct, "seed": seed_value}


## state "available", "research" (order: its place in the research list,
## 0 first) or "none" (not in this scenario).
static func content(id: String, state: String, order: int = 1000000) -> Dictionary:
	return {"type": "editor_content", "id": id, "state": state, "order": order}


## A ScenarioDraft.INT_RULES key with a whole number (bools 0 or 1), or
## "admission" or "climate" with a text value.
static func rule(key: String, value: Variant) -> Dictionary:
	return {"type": "editor_rule", "key": key, "value": value}


## The objective ({} for none) and up to 5 milestones (DESIGN 20).
static func goal(objective: Dictionary, milestones: Array) -> Dictionary:
	return {"type": "editor_goal", "objective": objective, "milestones": milestones}


static func info(name: String, blurb: String, difficulty: int) -> Dictionary:
	return {"type": "editor_info", "name": name, "blurb": blurb, "difficulty": difficulty}


func types() -> PackedStringArray:
	return TYPES


# Checks ------------------------------------------------------------------------------

func check(park: Park, command: Dictionary) -> CommandResult:
	if not ScenarioEditor.is_session(park):
		return CommandResult.failure("not_editing")
	var d: ScenarioDraft = park.scenario.draft
	var w: World = park.world
	match str(command.get("type", "")):
		"editor_map_size":
			if not (CommandInput.has_int(command, "w", MIN_MAP, World.MAX_SIZE) and CommandInput.has_int(command, "h", MIN_MAP, World.MAX_SIZE)):
				return CommandResult.failure("bad_value", {"min": MIN_MAP, "max": World.MAX_SIZE})
			if not _untouched(park):
				return CommandResult.failure("map_in_use")
			return CommandResult.success()
		"editor_land", "editor_land_put":
			var rect: Variant = _rect(w, command)
			if rect == null:
				return CommandResult.failure("bad_value")
			var r: Rect2i = rect
			if str(command["type"]) == "editor_land_put":
				var n: int = r.size.x * r.size.y
				var o: Array = CommandInput.get_array(command, "owned", n)
				var s: Array = CommandInput.get_array(command, "sale", n)
				if o.size() != n or s.size() != n:
					return CommandResult.failure("bad_value")
				for i: int in n:
					if not CommandInput.is_int(o[i], 0, 1) or not CommandInput.is_int(s[i], 0, World.MAX_LAND_PRICE):
						return CommandResult.failure("bad_value")
				return CommandResult.success()
			var state: String = CommandInput.get_string(command, "state", "")
			if not LAND_STATES.has(state):
				return CommandResult.failure("bad_value")
			if state == "sale" and not CommandInput.has_int(command, "price", 1, World.MAX_LAND_PRICE):
				return CommandResult.failure("bad_value", {"field": "price"})
			return CommandResult.success(0, 0, {"tiles": r.size.x * r.size.y})
		"editor_gate":
			return _check_gate(park, command)
		"editor_gate_clear":
			return CommandResult.success() if w.in_map(w.gate_tile) else CommandResult.failure("no_change")
		"editor_road":
			return _check_road(park, command)
		"editor_road_remove":
			var nodes: Variant = _road_nodes(w, command)
			return CommandResult.failure("bad_value") if nodes == null else CommandResult.success()
		"editor_arrival":
			if not (CommandInput.has_int(command, "x", -1, World.MAX_SIZE) and CommandInput.has_int(command, "y", -1, World.MAX_SIZE)):
				return CommandResult.failure("bad_value")
			var t: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
			if t.x < 0:
				return CommandResult.success()
			if not w.in_map(t) or (t.x != 0 and t.y != 0 and t.x != w.width - 1 and t.y != w.height - 1):
				return CommandResult.failure("not_edge", {"tile": [t.x, t.y]})
			if _road_at(w, t) == null:
				return CommandResult.failure("no_road", {"tile": [t.x, t.y]})
			return CommandResult.success()
		"editor_ride":
			return _check_ride(park, command)
		"editor_stall":
			if not CommandInput.has_int(command, "stall", 1, 2147483647) or park.stalls.stall(int(command["stall"])) == null:
				return CommandResult.failure("unknown_id")
			if not CommandInput.has_int(command, "price_factor", 0, StartingPark.MAX_FACTOR):
				return CommandResult.failure("bad_value")
			return CommandResult.success()
		"editor_item":
			if not (CommandInput.has_int(command, "node", 1, 2147483647) and CommandInput.has_int(command, "edge", 0, 3) and command.get("broken") is bool):
				return CommandResult.failure("bad_value")
			var n: PathNode = w.paths.node(int(command["node"]))
			if n == null or n.items[int(command["edge"])] == "":
				return CommandResult.failure("unknown_id")
			if (n.item_broken[int(command["edge"])] != 0) == bool(command["broken"]):
				return CommandResult.failure("no_change")
			return CommandResult.success()
		"editor_litter":
			if not (CommandInput.has_int(command, "count", 0, ScenarioDraft.MAX_LITTER) and CommandInput.has_int(command, "seed", 0, 2147483647)):
				return CommandResult.failure("bad_value")
			return CommandResult.success()
		"editor_guests":
			if not (CommandInput.has_int(command, "count", 0, StartingPark.MAX_START_GUESTS) and CommandInput.has_int(command, "lost", 0, 100)
					and CommandInput.has_int(command, "seed", 0, 2147483647)):
				return CommandResult.failure("bad_value")
			return CommandResult.success()
		"editor_content":
			var id: String = CommandInput.get_string(command, "id", "")
			if not ScenarioEditor.known_content_ids(park.defs).has(id):
				return CommandResult.failure("unknown_id")
			if not CONTENT_STATES.has(CommandInput.get_string(command, "state", "")) or not CommandInput.has_int(command, "order", 0, 1000000):
				return CommandResult.failure("bad_value")
			return CommandResult.success()
		"editor_content_put":
			var known: PackedStringArray = ScenarioEditor.known_content_ids(park.defs)
			for key: String in ["available", "research"]:
				var list: Variant = command.get(key)
				if not (list is Array) or (list as Array).size() > known.size():
					return CommandResult.failure("bad_value")
				for item: Variant in list:
					if not (item is String) or not known.has(item):
						return CommandResult.failure("bad_value")
			return CommandResult.success()
		"editor_rule":
			return _check_rule(command)
		"editor_goal":
			var o: Variant = command.get("objective")
			if not (o is Dictionary) or Objectives.objective_problem(o) != "":
				return CommandResult.failure("bad_goal", {"text": Objectives.objective_problem(o) if o is Dictionary else ""})
			var list: Array = CommandInput.get_array(command, "milestones", ScenarioDraft.MAX_MILESTONES)
			if not (command.get("milestones") is Array) or list.size() != (command["milestones"] as Array).size():
				return CommandResult.failure("bad_value", {"max": ScenarioDraft.MAX_MILESTONES})
			for i: int in list.size():
				if not (list[i] is Dictionary) or Objectives.milestone_problem(list[i]) != "":
					return CommandResult.failure("bad_goal", {"index": i})
			return CommandResult.success()
		"editor_info":
			if not (command.get("name") is String and command.get("blurb") is String and CommandInput.has_int(command, "difficulty", 1, 5)):
				return CommandResult.failure("bad_value")
			if (command["name"] as String).length() > CommandInput.MAX_TEXT or (command["blurb"] as String).length() > CommandInput.MAX_TEXT:
				return CommandResult.failure("bad_value")
			return CommandResult.success()
	return CommandResult.failure("unknown_command")


## True while the map is as new: flat, dry, unpainted, no land set, nothing
## built and no gate.
static func _untouched(park: Park) -> bool:
	var w: World = park.world
	var d: ScenarioDraft = park.scenario.draft
	if w.in_map(w.gate_tile) or not w.paths.ids.is_empty() or not w.scenery_ids.is_empty():
		return false
	if not park.rides.ids.is_empty() or not park.stalls.ids.is_empty() or not park.staff.ids.is_empty():
		return false
	if d.owned.has(1) or d.sale.count(0) != d.sale.size():
		return false
	for c: int in w.corners:
		if c != w.corners[0]:
			return false
	for i: int in w.water.size():
		if w.water[i] != 0 or w.paint[i] != 0:
			return false
	return true


static func _rect(w: World, command: Dictionary) -> Variant:
	for key: String in ["x0", "y0", "x1", "y1"]:
		if not CommandInput.has_int(command, key, 0, World.MAX_SIZE - 1):
			return null
	var r: Rect2i = Rect2i(int(command["x0"]), int(command["y0"]), int(command["x1"]) - int(command["x0"]) + 1, int(command["y1"]) - int(command["y0"]) + 1)
	if r.size.x <= 0 or r.size.y <= 0 or not w.in_map(r.position) or not w.in_map(r.end - Vector2i.ONE):
		return null
	return r


func _check_gate(park: Park, command: Dictionary) -> CommandResult:
	var w: World = park.world
	if not (CommandInput.has_int(command, "x", 0, World.MAX_SIZE - 1) and CommandInput.has_int(command, "y", 0, World.MAX_SIZE - 1) and CommandInput.has_int(command, "dir", 0, 3)):
		return CommandResult.failure("bad_value")
	var tile: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
	var dir: int = int(command["dir"])
	if tile == w.gate_tile and dir == w.gate_dir:
		return CommandResult.failure("no_change")
	var side: Vector2i = World.DIRS[(dir + 1) % 4]
	if not w.in_map(tile):
		return CommandResult.failure("off_map", {"tile": [tile.x, tile.y]})
	var z: int = w.tile_low(tile)
	for t: Vector2i in [tile - side, tile, tile + side]:
		if not w.in_map(t):
			return CommandResult.failure("off_map", {"tile": [t.x, t.y]})
		var b: Dictionary = w.element_blocker(t, z, z + ScenarioState.GATE_HEIGHT, World.EL_GATE, 1)
		# The old gate's own path piece may be in the way: it moves too.
		if not b.is_empty() and not (int(b.get("kind", -1)) == World.EL_PATH and int(b.get("id", 0)) == w.gate_node):
			return CommandResult.failure("blocked", {"blocker": b, "tile": [t.x, t.y]})
		if w.is_water(t):
			return CommandResult.failure("water", {"tile": [t.x, t.y]})
	return CommandResult.success()


func _check_road(park: Park, command: Dictionary) -> CommandResult:
	var w: World = park.world
	var d: ScenarioDraft = park.scenario.draft
	var list: Array = CommandInput.get_array(command, "tiles", MAX_ROAD)
	if list.is_empty():
		return CommandResult.failure("bad_value")
	var seen: Dictionary[Vector2i, bool] = {}
	for value: Variant in list:
		var t: Array = StartingPark._path_tile(value)
		if t.size() != 4:
			return CommandResult.failure("bad_value")
		var tile: Vector2i = Vector2i(t[0], t[1])
		var z: int = int(t[2])
		var slope: int = int(t[3])
		if not w.in_map(tile):
			return CommandResult.failure("off_map", {"tile": [tile.x, tile.y]})
		if seen.has(tile):
			return CommandResult.failure("bad_value", {"tile": [tile.x, tile.y]})
		seen[tile] = true
		if d.tile_owned(tile):
			return CommandResult.failure("road_inside", {"tile": [tile.x, tile.y]})
		var ground: Vector2i = w.ground_piece(tile)
		var on_ground: bool = ground.x == z and ground.y == slope
		if not on_ground and z < w.tile_top(tile):
			return CommandResult.failure("too_low", {"tile": [tile.x, tile.y]})
		if w.is_water(tile) and z < w.water_level(tile):
			return CommandResult.failure("water", {"tile": [tile.x, tile.y]})
		var top: int = z + (2 if slope >= 0 else 0) + PathNode.CLEARANCE
		if z + 2 > World.MAX_BOX - PathNode.CLEARANCE:
			return CommandResult.failure("too_high", {"tile": [tile.x, tile.y]})
		var b: Dictionary = w.element_blocker(tile, z, top)
		if not b.is_empty():
			return CommandResult.failure("blocked", {"blocker": b, "tile": [tile.x, tile.y]})
	return CommandResult.success(0, 0, {"tiles": list.size()})


## The road pieces a road_remove names, or null when one is not there.
static func _road_nodes(w: World, command: Dictionary) -> Variant:
	var list: Array = CommandInput.get_array(command, "tiles", MAX_ROAD)
	if list.is_empty():
		return null
	var out: Array[PathNode] = []
	for value: Variant in list:
		if not (value is Array) or (value as Array).size() != 3 or not CommandInput.is_int(value[0], 0, World.MAX_SIZE) \
				or not CommandInput.is_int(value[1], 0, World.MAX_SIZE) or not CommandInput.is_int(value[2], 0, World.MAX_BOX):
			return null
		var found: PathNode = null
		for n: PathNode in w.paths.nodes_at(Vector2i(int(value[0]), int(value[1]))):
			if n.kind == PathNode.KIND_ROAD and n.z == int(value[2]):
				found = n
		if found == null or out.has(found):
			return null
		out.append(found)
	return out


static func _road_at(w: World, t: Vector2i) -> PathNode:
	for n: PathNode in w.paths.nodes_at(t):
		if n.kind == PathNode.KIND_ROAD:
			return n
	return null


func _check_ride(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.has_int(command, "ride", 1, 2147483647):
		return CommandResult.failure("unknown_id")
	var r: Ride = park.rides.ride(int(command["ride"]))
	if r == null:
		return CommandResult.failure("unknown_id")
	var key: String = CommandInput.get_string(command, "key", "")
	var value: Variant = command.get("value")
	match key:
		"state":
			if not (value is String) or not ScenarioDraft.RIDE_STATES.has(value) or (value == "untested" and r.track == null):
				return CommandResult.failure("bad_value")
		"age_months":
			if not CommandInput.is_int(value, 0, Ride.MAX_AGE_START):
				return CommandResult.failure("bad_value", {"max": Ride.MAX_AGE_START})
		"condition":
			if not CommandInput.is_int(value, 0, 100):
				return CommandResult.failure("bad_value")
		"price_factor":
			if not CommandInput.is_int(value, 0, StartingPark.MAX_FACTOR):
				return CommandResult.failure("bad_value")
		_:
			return CommandResult.failure("bad_key")
	return CommandResult.success()


func _check_rule(command: Dictionary) -> CommandResult:
	var key: String = CommandInput.get_string(command, "key", "")
	var value: Variant = command.get("value")
	if key == "admission":
		return CommandResult.success() if value is String and ScenarioDraft.ADMISSIONS.has(value) else CommandResult.failure("bad_value")
	if key == "climate":
		return CommandResult.success() if value is String and ScenarioDraft.CLIMATES.has(value) else CommandResult.failure("bad_value")
	var r: Array = ScenarioDraft.rule_range(key)
	if r.is_empty():
		return CommandResult.failure("bad_key")
	if not CommandInput.is_int(value, int(r[1]), int(r[2])):
		return CommandResult.failure("bad_value", {"min": int(r[1]), "max": int(r[2])})
	return CommandResult.success()


# Applying -----------------------------------------------------------------------------

func apply(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = check(park, command)
	if not result.ok:
		return result
	var d: ScenarioDraft = park.scenario.draft
	var w: World = park.world
	match str(command["type"]):
		"editor_map_size":
			result.inverse.assign([map_size(w.width, w.height)])
			var base: int = w.corners[0]
			w.setup(int(command["w"]), int(command["h"]), base)
			w.set_owned_rect(Rect2i(0, 0, w.width, w.height), true)
			w.gate_tile = Vector2i(-1, -1)
			w.gate_dir = 0
			d.set_size(w.width, w.height)
		"editor_land", "editor_land_put":
			var r: Rect2i = _rect(w, command)
			var old_owned: Array = []
			var old_sale: Array = []
			var i: int = 0
			for y: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					var at: int = y * d.width + x
					old_owned.append(d.owned[at])
					old_sale.append(d.sale[at])
					match str(command["type"]) + ":" + str(command.get("state", "")):
						"editor_land:owned":
							d.owned[at] = 1
							d.sale[at] = 0
						"editor_land:sale":
							d.owned[at] = 0
							d.sale[at] = int(command["price"])
						"editor_land:none":
							d.owned[at] = 0
							d.sale[at] = 0
						_:
							d.owned[at] = int(command["owned"][i])
							d.sale[at] = 0 if d.owned[at] == 1 else int(command["sale"][i])
					i += 1
			w.land_version += 1
			var undo: Dictionary = {"type": "editor_land_put", "x0": r.position.x, "y0": r.position.y, "x1": r.end.x - 1, "y1": r.end.y - 1, "owned": old_owned, "sale": old_sale}
			result.inverse.assign([undo])
		"editor_gate":
			result.inverse.assign([gate(w.gate_tile.x, w.gate_tile.y, w.gate_dir)] if w.in_map(w.gate_tile) else [gate_clear()])
			_remove_gate(w)
			var tile: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
			ScenarioState.place_gate(w, tile, int(command["dir"]), w.tile_low(tile))
		"editor_gate_clear":
			result.inverse.assign([gate(w.gate_tile.x, w.gate_tile.y, w.gate_dir)])
			_remove_gate(w)
		"editor_road":
			var order: PackedInt32Array = PackedInt32Array()
			var undo_tiles: Array = []
			for value: Variant in command["tiles"]:
				var t: Array = StartingPark._path_tile(value)
				order.append(w.add_path(Vector2i(t[0], t[1]), int(t[2]), int(t[3]), PathNode.KIND_ROAD, "road").id)
				undo_tiles.append([t[0], t[1], t[2]])
			w.link_paths(order)
			var back: Variant = SimRead.tile(command.get("arrival"))
			if back != null and _road_at(w, back) != null:
				w.arrival_node = _road_at(w, back).id
			result.inverse.assign([road_remove(undo_tiles)])
		"editor_road_remove":
			var put_back: Array = []
			var undo: Dictionary = road(put_back)
			for n: PathNode in _road_nodes(w, command):
				put_back.append([n.tile.x, n.tile.y, n.z, n.slope])
				if n.id == w.arrival_node:
					undo["arrival"] = [n.tile.x, n.tile.y]
					w.arrival_node = 0
				w.remove_path(n.id)
			result.inverse.assign([undo])
		"editor_arrival":
			var old: PathNode = w.paths.node(w.arrival_node)
			result.inverse.assign([arrival(old.tile.x, old.tile.y) if old != null else arrival(-1, -1)])
			var t: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
			w.arrival_node = _road_at(w, t).id if t.x >= 0 else 0
		"editor_ride":
			var id: int = int(command["ride"])
			var key: String = str(command["key"])
			var s: Dictionary = d.ride_settings(id)
			result.inverse.assign([ride(id, key, s[key])])
			s[key] = command["value"] if key == "state" else int(command["value"])
			d.rides[id] = s
			if JSON.stringify(s, "", true) == JSON.stringify(ScenarioDraft.new().ride_settings(0), "", true):
				d.rides.erase(id)
		"editor_stall":
			var id: int = int(command["stall"])
			result.inverse.assign([stall(id, d.stall_factor(id))])
			d.stalls[id] = {"price_factor": int(command["price_factor"])}
			if int(command["price_factor"]) == 0:
				d.stalls.erase(id)
		"editor_item":
			var n: PathNode = w.paths.node(int(command["node"]))
			var edge: int = int(command["edge"])
			result.inverse.assign([item(n.id, edge, not bool(command["broken"]))])
			if bool(command["broken"]):
				w.break_item(n.id, edge)
			else:
				var def: SceneryDef = park.defs.scenery_item(n.items[edge])
				w.repair_item(n.id, edge, def != null and def.role == "bin")
		"editor_litter":
			result.inverse.assign([litter(d.litter_count, d.litter_seed)])
			d.litter_count = int(command["count"])
			d.litter_seed = int(command["seed"])
		"editor_guests":
			result.inverse.assign([guests(d.guest_count, d.guest_lost, d.guest_seed)])
			d.guest_count = int(command["count"])
			d.guest_lost = int(command["lost"])
			d.guest_seed = int(command["seed"])
		"editor_content":
			result.inverse.assign([{"type": "editor_content_put", "available": Array(d.available), "research": Array(d.research)}])
			_set_content(park, str(command["id"]), str(command["state"]), int(command["order"]))
		"editor_content_put":
			result.inverse.assign([{"type": "editor_content_put", "available": Array(d.available), "research": Array(d.research)}])
			d.available = PackedStringArray(command["available"])
			d.research = PackedStringArray(command["research"])
		"editor_rule":
			var key: String = str(command["key"])
			match key:
				"admission":
					result.inverse.assign([rule(key, d.admission)])
					d.admission = str(command["value"])
				"climate":
					result.inverse.assign([rule(key, d.climate)])
					d.climate = str(command["value"])
				_:
					result.inverse.assign([rule(key, d.rule(key))])
					d.rules[key] = int(command["value"])
		"editor_goal":
			result.inverse.assign([goal(d.objective.duplicate(true), d.milestones.duplicate(true))])
			d.objective = (command["objective"] as Dictionary).duplicate(true)
			d.milestones = []
			for m: Variant in command["milestones"]:
				d.milestones.append((m as Dictionary).duplicate(true))
		"editor_info":
			result.inverse.assign([info(d.name, d.blurb, d.rule("difficulty"))])
			d.name = ScenarioDraft.clean_text(str(command["name"]), ScenarioDraft.MAX_NAME)
			d.blurb = ScenarioDraft.clean_text(str(command["blurb"]), ScenarioDraft.MAX_BLURB)
			d.rules["difficulty"] = int(command["difficulty"])
	return result


static func _remove_gate(w: World) -> void:
	w.remove_elements(World.EL_GATE, 1)
	if w.gate_node != 0 and w.paths.node(w.gate_node) != null:
		w.remove_path(w.gate_node)
	w.gate_node = 0
	w.gate_tile = Vector2i(-1, -1)
	w.gate_dir = 0


## Sets one item's content state, keeping the research order of the rest.
static func _set_content(park: Park, id: String, state: String, order: int) -> void:
	var d: ScenarioDraft = park.scenario.draft
	if d.available.is_empty():
		# Everything was available by default: list it all, then change one.
		for item: String in ScenarioEditor.content_ids(park.defs):
			if not d.research.has(item):
				d.available.append(item)
	var a: int = d.available.find(id)
	if a >= 0:
		d.available.remove_at(a)
	var r: int = d.research.find(id)
	if r >= 0:
		d.research.remove_at(r)
	match state:
		"available":
			d.available.insert(d.available.bsearch(id), id)
		"research":
			d.research.insert(clampi(order, 0, d.research.size()), id)
