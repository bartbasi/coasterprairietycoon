# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideLink
extends RefCounted
## Joins a ride to the park's paths: says what is missing, and finds a queue
## from the entrance and a path from the exit that the player can build with
## one tap. Pure: it only reads the park and makes commands for the tools.

## Longest way it looks for first, in tiles, and the most pieces it tries.
## When that leaves a station unjoined, the plan is made once more with no
## such limit (the long try, _long): a way as long as the park needs, the
## price the only brake. MAX_WAY then counts as the map's width and height
## (_way_cap) and the search tries up to MAX_TRIES_LONG pieces. So a ride the
## first try joins keeps its plan to the cent, and the long try costs time
## only where it was needed.
const MAX_WAY: int = 40
const MAX_TRIES: int = 2500
const MAX_TRIES_LONG: int = 100000
## The most queue tiles a plan lays from an entrance; a longer way goes on as
## ordinary path, which the exit path may share (the long try). A queue tile
## holds 6 guests (DESIGN 9.6), so 12 tiles hold 72. At a typical 20 seats a
## dispatch every 60 s that is a wait of ceil(73 / 20) x 60 = 240 s, just
## under the median of the guests' patience (DESIGN 7.9: 150 to 400 s, median
## 275): a full queue waits about as long as a guest will stand.
const QUEUE_TILES: int = 12
## Ways climb at most this far above the ground.
const MAX_LIFT: int = 8

const STEP_COST: int = 10
const TURN_COST: int = 1
const RAMP_COST: int = 5
const LIFT_COST: int = 8
## A tile dug into the ground costs more (ECONOMY 2.2), so a way goes over
## the ground where it can and digs only to reach a gate below it.
const TUNNEL_COST: int = 20
## A step onto a loose path piece a path way keeps as it is (it costs nothing).
const REUSE_COST: int = 3
## A tile where one of the map's own trees or plants would give way (the
## command clears it, TreeClearing). Two and a half steps: a way takes the
## usual step round a tree (two steps and two turns more), and goes through
## a wood when the way round is longer.
const TREE_COST: int = 25
## Taking one wall, hedge or fence piece down so a way can pass: ten steps. A
## way goes round it when the way round is shorter than that, and opens it
## when the way round is longer. A piece that can't come down is never crossed.
const WALL_COST: int = 100
## The same in the money used to compare two ways (cents), so a pair of ways
## with no wall in it wins over one that needs a gap.
const WALL_PENALTY: int = 30000


## The wall, hedge and fence pieces (the ids, lowest first) that would stop a
## new path piece on tile from z to top: those on a side of the tile with a
## path piece across it at that height, built or in mine (tile to the boxes
## [z, top] of the earlier pieces of the same stroke). The same rule as the
## path command (WorldArea.wall_between decides what a wall is and what a gate
## is; WorldArea._wall_beside says whether any stops the piece, and gives only
## the first, which tests/tools/test_connect_walls.gd compares). Pure.
static func walls_beside(park: Park, tile: Vector2i, z: int, top: int, mine: Dictionary = {}) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var w: World = park.world
	if not w.has_edge_pieces():
		return out
	for side: int in 4:
		var id: int = WorldArea.wall_between(park, tile, side, z, top)
		if id == 0 or out.has(id):
			continue
		var other: Vector2i = tile + World.DIRS[side]
		var across: bool = false
		for n: PathNode in w.paths.nodes_at(other):
			if n.z < top and z < n.box_to():
				across = true
		for box: Variant in mine.get(other, []):
			var bx: Vector2i = box
			if bx.x < top and z < bx.y:
				across = true
		if across:
			out.append(id)
	return out


## Whether every piece a plan's commands take down is still a wall by the rule
## of the path command (an edge piece that is not a gate). A plan made before a
## piece was swapped for a gate says no, and is made again. Pure.
static func opens_still_walls(park: Park, commands: Variant) -> bool:
	if not (commands is Array):
		return true
	for c: Variant in commands:
		if not (c is Dictionary) or str((c as Dictionary).get("type", "")) != "scenery_remove":
			continue
		var item: Dictionary = park.world.scenery_item(int((c as Dictionary).get("id", 0)))
		if item.is_empty() or not item.has("edge"):
			return false
		var def: SceneryDef = park.defs.scenery_item(str(item["def"]))
		if def == null or def.role == "gate":
			return false
	return true


## What it takes to open a gap where this wall piece stands: its id and every
## piece stacked on it, the top one first (a piece with another on it is not
## taken down alone).
static func wall_stack(park: Park, id: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty():
		return out
	if not item.has("edge"):
		out.append(id)
		return out
	for level: int in range(World.EDGE_LEVELS - 1, int(item["level"]) - 1, -1):
		var above: int = park.world.edge_piece(item["tile"], int(item["edge"]), level)
		if above != 0:
			out.append(above)
	return out


## The price of one wall in a search: WALL_COST for each piece it takes down,
## or -1 when the player may not take it down (the top piece is checked as the
## remove command checks it). Kept in shapes for the length of one plan, and
## the first reason in shapes["stuck"], in words.
static func _wall_price(park: Park, id: int, shapes: Dictionary) -> int:
	var key: String = "w%d" % id
	if shapes.has(key):
		return int(shapes[key])
	var stack: PackedInt32Array = wall_stack(park, id)
	var price: int = -1
	if not stack.is_empty():
		# The top piece is checked as the remove command checks it. The ones
		# under it come down once it is gone, and then a roof they carry can
		# stop them, which the check only sees with the piece on top gone.
		# So a stack of two or more is left alone on a map with a roof on
		# walls: the planner does not guess.
		var r: CommandResult = park.check(WorldArea.scenery_remove(stack[0]))
		if r.ok and stack.size() > 1:
			var roof: int = _roof_on_walls(park, shapes)
			if roof != 0:
				var top: Dictionary = park.world.scenery_item(stack[0])
				r = CommandResult.failure("holds_up", {"tile": top["tile"], "edge": int(top["edge"]), "level": int(top["level"]), "above": roof})
		if r.ok:
			price = WALL_COST * stack.size()
		elif not shapes.has("stuck"):
			shapes["stuck"] = "%s stands in the way and can't come down. %s" % [ToolText.wall_name(park, id, true), ToolText.reason(park, r)]
	shapes[key] = price
	return price


## The id of a roof that stands on walls anywhere in the park, or 0 for none.
## Looked up once for a plan.
static func _roof_on_walls(park: Park, shapes: Dictionary) -> int:
	if shapes.has("roof"):
		return int(shapes["roof"])
	var found: int = 0
	for id: int in park.world.scenery_ids:
		if park.world.roof_level(id) > 0:
			found = id
			break
	shapes["roof"] = found
	return found


## How many stations a ride has: 1, or a transport ride's platforms too.
static func station_count(ride: Ride) -> int:
	return ride.track.station_count() if ride != null and ride.track != null else 1


## The gates of station s: {"entrance", "entrance_dir", "exit", "exit_dir", "z"}.
## A gate not placed is (-1, -1). A station whose platform record is not made
## yet has no gates.
static func gates_of(ride: Ride, s: int) -> Dictionary:
	if s <= 0:
		return {"entrance": ride.entrance, "entrance_dir": ride.entrance_dir, "exit": ride.exit, "exit_dir": ride.exit_dir, "z": ride.base_z}
	var out: Dictionary = {"entrance": Vector2i(-1, -1), "entrance_dir": 0, "exit": Vector2i(-1, -1), "exit_dir": 0, "z": ride.track.station_ground(s) if ride.track != null else ride.base_z}
	if s <= ride.platforms.size():
		var st: TrackStation = ride.platforms[s - 1]
		out["entrance"] = st.entrance
		out["entrance_dir"] = st.entrance_dir
		out["exit"] = st.exit
		out["exit_dir"] = st.exit_dir
	return out


## The first station that keeps guests away: {"station": s, "problem": code},
## or {} when every station is joined.
static func first_problem(park: Park, ride: Ride) -> Dictionary:
	for s: int in station_count(ride):
		var code: String = problem(park, ride, s)
		if not code.is_empty():
			return {"station": s, "problem": code}
	return {}


## What keeps guests from the ride: "" when nothing does, "entrance_not_connected",
## "exit_not_connected", or "path_cut_off" when the queue joins a path that
## does not lead to the park gate. A missing gate counts as not connected.
## station -1 looks at every station and gives the first problem.
static func problem(park: Park, ride: Ride, station: int = -1) -> String:
	if station < 0:
		var first: Dictionary = first_problem(park, ride)
		return str(first.get("problem", ""))
	var gates: Dictionary = gates_of(ride, station)
	if (gates["entrance"] as Vector2i).x < 0:
		return "entrance_not_connected"
	var links: Dictionary = park.rides.find_links(park, ride, station)
	if int(links["join"]) == 0:
		return "entrance_not_connected"
	if not _leads_home(park, int(links["join"])):
		return "path_cut_off"
	if int(links["exit"]) == 0:
		return "exit_not_connected"
	if not park.rides.leads_to_gate(park, int(links["exit"])):
		return "path_cut_off"
	return ""


## Every thing that keeps guests from the first station that is not joined, the
## entrance side and the exit side on their own, so the ride panel can name both
## when both are missing. Each entry is {"problem": code, "station": s} with the
## codes "entrance_not_connected", "path_cut_off" (the queue's path), then
## "exit_not_connected" and "exit_cut_off". Empty when nothing is wrong. Pure.
static func problems(park: Park, ride: Ride) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var first: Dictionary = first_problem(park, ride)
	if first.is_empty():
		return out
	var s: int = int(first["station"])
	var gates: Dictionary = gates_of(ride, s)
	var links: Dictionary = park.rides.find_links(park, ride, s)
	var join: int = int(links["join"])
	if (gates["entrance"] as Vector2i).x < 0 or join == 0:
		out.append({"problem": "entrance_not_connected", "station": s})
	elif not _leads_home(park, join):
		out.append({"problem": "path_cut_off", "station": s})
	var exit_id: int = int(links["exit"])
	if (gates["exit"] as Vector2i).x >= 0:
		if exit_id == 0:
			out.append({"problem": "exit_not_connected", "station": s})
		elif not park.rides.leads_to_gate(park, exit_id):
			out.append({"problem": "exit_cut_off", "station": s})
	return out


## Path pieces that can be walked to from the park gate, as the simulation
## judges it (RideStore.leads_to_gate). Empty when the park has no gate, and
## then every path counts.
static func reachable(park: Park) -> Dictionary[int, bool]:
	var out: Dictionary[int, bool] = {}
	var graph: PathGraph = park.world.paths
	if park.world.gate_node == 0 or graph.node(park.world.gate_node) == null:
		return out
	for id: int in graph.ids:
		if graph.node(id).kind == PathNode.KIND_PATH and park.rides.leads_to_gate(park, id):
			out[id] = true
	return out


## Most spots weighed for each gate when the plan places or moves gates, and
## the most pairs of spots it works out in full.
const GATE_CHOICES: int = 6
const PAIR_TRIES: int = 6
## How far around the gates the even ground search looks (_flow_ways).
const FLOW_MARGIN: int = 30
## Linked pieces of path that doesn't reach the park gate, from which on it
## counts as a path the player is still laying (_laying).
const LINE_PIECES: int = 3


## Everything still missing between one station and the paths, as commands,
## in the order to run them as one action (loose pieces taken up first, then
## gates, then the ways). For a whole ride with several stations use
## plan_ride.
## {"ok": bool, "commands": Array[Dictionary], "queue": Array, "exit": Array
## (pieces as [x, y, z, slope]), "cost": int (cents, after any refund),
## "text": String (why not, in words), "note": String (what the commands do,
## in words, for the card), "spot": Vector2i (where the trouble is when not
## ok, else (-1, -1)), "replaced": int (loose pieces taken up and laid again),
## "station": int, "clear": Array of the ids of the map's own trees and plants
## the ways clear (TreeClearing)}. ok with no commands means nothing is missing.
## The queue and the exit path are planned together: each order is tried and
## the first leaves room for the second; the cheapest pair wins. Pieces of
## path or queue that lead nowhere may be taken up and laid again. A gate not
## placed yet is placed, and on a closed ride a gate is moved when its spot
## has no way out, choosing the spots with the cheapest pair of ways.
## station -1 plans for the first station that is not joined yet. "station"
## in the result is the station planned. Pure.
static func plan(park: Park, ride_id: int, station: int = -1) -> Dictionary:
	# The card, the button and the tap each ask for the same plan: one worked
	# out before is handed on while nothing it reads has changed. Only the
	# money is weighed again.
	var key: Array = _memo_key(park, ride_id, station)
	for i: int in _memo.size():
		if _memo[i][0] == key:
			if opens_still_walls(park, (_memo[i][1] as Dictionary).get("commands", [])):
				return _with_cash(park, (_memo[i][1] as Dictionary).duplicate(true))
			_memo.remove_at(i)
			break
	var made: Dictionary = _plan_now(park, ride_id, station)
	if not key.is_empty():
		_memo.append([key, made.duplicate(true)])
		if _memo.size() > MEMO_SIZE:
			_memo.pop_front()
	return _with_cash(park, made)


## The last paths read by _context: what they were, the pieces that lead
## home and the steps to them. Read only.
static var _far_key: Array = []
static var _far_home: Dictionary[int, bool] = {}
static var _far: PackedInt32Array = PackedInt32Array()
## The long try's steps to a path that leads home over the park's own land
## (_land_far_co), and what they were worked out for.
static var _land_key: Array = []
static var _land: PackedInt32Array = PackedInt32Array()


## The whole ride in one plan: every station that isn't joined yet, each
## worked out as if the stations before it were built already, so one tap
## builds them all and pays exactly the price shown. Nothing in the park
## changes. {"ok": bool (every station can be joined and the cash is there),
## "commands": Array[Dictionary] (for the stations that can be joined, in
## the order to run them), "cost": int (their sum, cents, after refunds),
## "note": String (what they do, in words), "text": String (why not, in
## words: the first station that can't be joined, or the price), "spot":
## Vector2i (where that trouble is, else (-1, -1)), "stations": Array[int]
## (the stations planned, 0 for the first), "missing": Array[int] (stations
## that can't be joined), "count": int (stations in all), "replaced": int,
## "clear": Array (tree ids, as in plan)}.
## ok with no commands means nothing is missing. When some stations can't be
## joined, commands and cost still cover the ones that can. When the ground by
## the gates stops a station, the plan may change it first (see "Ground the
## gates need" below, and _ground_fields for the fields that says so). wait
## false takes one step of that look and says "looking" until it ends. Pure:
## the ground is only looked at as it would be (World.ghost_ground).
static func plan_ride(park: Park, ride_id: int, wait: bool = true) -> Dictionary:
	park.world.end_ghost_ground()
	var key: Array = _memo_key(park, ride_id, -2)
	for i: int in _memo.size():
		if _memo[i][0] == key:
			if opens_still_walls(park, (_memo[i][1] as Dictionary).get("commands", [])):
				return _ride_cash(park, _ground_fields((_memo[i][1] as Dictionary).duplicate(true)))
			_memo.remove_at(i)
			break
	if key.is_empty():
		return _ride_cash(park, _ground_fields(_plan_ride(park, ride_id)))
	# A plan in slices under way for this ride as it is: on with it.
	if _run != null and _run.key == key:
		return _go_on(park, wait)
	if wait:
		# All of it now, as one call. A plan in slices for another ride stays.
		var box: Slicer = _sync_box()
		_whole_co(box, park, ride_id)
		var made: Dictionary = _sync_done(box)
		_remember(key, made)
		return _ride_cash(park, _ground_fields(made))
	_drop_run()
	var s: Slicer = Slicer.new()
	s.key = key
	s.ride_id = ride_id
	s.park = park
	_run = s
	var was: Slicer = _active
	var was_long: bool = _long
	_active = s
	_long = false
	s.started = Time.get_ticks_usec()
	_whole_co(s, park, ride_id)
	s.long = _long
	_active = was
	_long = was_long
	return _go_on(park, false, true)


## The plan in slices under way: one more slice (unless look_on takes them),
## or all that is left when wait (started: the first slice was just taken). The plan when it ends,
## else what the card shows while it looks.
static func _go_on(park: Park, wait: bool, started: bool = false) -> Dictionary:
	var s: Slicer = _run
	var ride_id: int = s.ride_id
	if not s.done and not started and not s.driven:
		_slice(s)
	while wait and is_instance_valid(s) and _run == s and not s.done:
		_slice(s)
	if not is_instance_valid(s) or _run != s:
		# Dropped within its own slice (_drop_run): start again.
		return plan_ride(park, ride_id, wait)
	if not s.done:
		return _looking(s)
	var made: Dictionary = s.result
	_remember(s.key, made)
	_drop_run()
	return _ride_cash(park, _ground_fields(made.duplicate(true)))


## The station plan of plan(), as one call.
static func _plan_now(park: Park, ride_id: int, station: int) -> Dictionary:
	var box: Slicer = _sync_box()
	_plan_box(box, park, ride_id, station)
	return _sync_done(box)


static func _plan_box(box: Slicer, park: Park, ride_id: int, station: int) -> void:
	var made: Dictionary = await _plan(park, ride_id, station)
	if _stopping():
		return
	var ride: Ride = park.rides.ride(ride_id)
	if not bool(made.get("priced", false)) and ride != null:
		var may: bool = await _may_reach_co(park, ride)
		if _stopping():
			return
		if may:
			_long = true
			made = await _plan(park, ride_id, station)
			if _stopping():
				return
			_long = false
	box.result = made
	box.done = true


## The plain plan of the whole ride, as one call (no look over the ground).
static func _plan_ride(park: Park, ride_id: int) -> Dictionary:
	var box: Slicer = _sync_box()
	_plain_box(box, park, ride_id)
	return _sync_done(box)


static func _plain_box(box: Slicer, park: Park, ride_id: int) -> void:
	box.result = await _plan_ride_co(park, ride_id)
	if _stopping():
		return
	box.done = true


## The whole of plan_ride's work for s: the plain plan, then the look over
## the ground when that may help.
static func _whole_co(s: Slicer, park: Park, ride_id: int) -> void:
	var made: Dictionary = await _plan_ride_co(park, ride_id)
	if _stopping():
		return
	if _may_level(made):
		s.plain = made
		made = await _look_co(s, park, ride_id, made)
		if _stopping():
			return
	s.result = made
	s.done = true


static func _plan_ride_co(park: Park, ride_id: int) -> Dictionary:
	var made: Dictionary = await _plan_ride_pass(park, ride_id)
	if _stopping():
		return {}
	if _long or not bool(made.get("priced", false)) or (made["missing"] as Array).is_empty():
		return made
	# A station left unjoined: the long try, with no limit to the way's length.
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		return made
	var may: bool = await _may_reach_co(park, ride)
	if _stopping():
		return {}
	if not may:
		return made
	_long = true
	var far: Dictionary = await _plan_ride_pass(park, ride_id)
	if _stopping():
		return {}
	_long = false
	var left: int = (far["missing"] as Array).size()
	if left < (made["missing"] as Array).size() or left == int(made["count"]):
		# It joins more; or nothing joins either way, and its words are the
		# true ones (too far only when there is no way at all).
		return far
	return made


## One try at the whole ride (_plan_ride_co): with the first limits, or the
## long try's when _long.
static func _plan_ride_pass(park: Park, ride_id: int) -> Dictionary:
	var out: Dictionary = {"ok": false, "commands": [] as Array[Dictionary], "cost": 0, "note": "", "text": "",
		"spot": Vector2i(-1, -1), "stations": [] as Array[int], "missing": [] as Array[int], "count": 0, "replaced": 0, "clear": []}
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		out["text"] = "That ride isn't there any more."
		return out
	var count: int = station_count(ride)
	var order: Array[int] = []
	for s: int in count:
		if not problem(park, ride, s).is_empty():
			order.append(s)
	var made: Dictionary = await _plan_order(park, ride, order, out.duplicate(true))
	if _stopping():
		return {}
	var missing: Array[int] = made["missing"]
	if not missing.is_empty() and missing.size() < order.size():
		# A station boxed in by the ways of the ones before it: plan the
		# stations that were left first, then the rest, and keep the order
		# that joins more of them (the cheaper one on a tie).
		var again: Array[int] = missing.duplicate()
		for s: int in order:
			if not again.has(s):
				again.append(s)
		var other: Dictionary = await _plan_order(park, ride, again, out.duplicate(true))
		if _stopping():
			return {}
		var left: int = (other["missing"] as Array).size()
		if left < missing.size() or (left == missing.size() and int(other["cost"]) < int(made["cost"])):
			made = other
	return made


## A whole ride planned station by station in the order given, each as if the
## ones before it were built. out is the empty result to fill in. Pure.
static func _plan_order(park: Park, ride: Ride, order: Array[int], out: Dictionary) -> Dictionary:
	var ride_id: int = ride.id
	var count: int = station_count(ride)
	out["count"] = count
	var prior: Dictionary = {"taken": {} as Dictionary[Vector2i, bool], "removed": PackedInt32Array(), "walls": PackedInt32Array()}
	var notes: PackedStringArray = PackedStringArray()
	var why: String = ""
	for s: int in order:
		await _pause()
		if _stopping():
			return {}
		var made: Dictionary = await _plan(park, ride_id, s, prior)
		if _stopping():
			return {}
		var label: String = "Station %d: " % (s + 1) if count > 1 else ""
		if not bool(made.get("priced", false)):
			(out["missing"] as Array[int]).append(s)
			if why.is_empty():
				why = label + str(made["text"])
				out["spot"] = made.get("spot", Vector2i(-1, -1))
			continue
		(out["stations"] as Array[int]).append(s)
		(out["commands"] as Array[Dictionary]).append_array(made["commands"])
		out["cost"] = int(out["cost"]) + int(made["cost"])
		out["replaced"] = int(out["replaced"]) + int(made["replaced"])
		for id: Variant in made.get("clear", []):
			if not (out["clear"] as Array).has(id):
				(out["clear"] as Array).append(id)
		if not str(made["note"]).is_empty():
			notes.append(label + str(made["note"]))
		# What this station builds is taken for the next.
		var taken: Dictionary[Vector2i, bool] = prior["taken"]
		for c: Dictionary in made["commands"]:
			match str(c.get("type", "")):
				"ride_gate":
					var t: Vector2i = Vector2i(int(c["x"]), int(c["y"]))
					taken[t] = true
					taken[t + World.DIRS[int(c["dir"])]] = true
				"path_remove":
					for id: Variant in c["nodes"]:
						(prior["removed"] as PackedInt32Array).append(int(id))
				"scenery_remove":
					(prior["walls"] as PackedInt32Array).append(int(c["id"]))
				"path_place":
					for piece: Array in c["tiles"]:
						taken[Vector2i(int(piece[0]), int(piece[1]))] = true
		var g: Dictionary = gates_of(ride, s)
		for which: String in ["entrance", "exit"]:
			var t: Vector2i = g[which]
			if t.x >= 0:
				taken[t] = true
				taken[t + World.DIRS[int(g[which + "_dir"])]] = true
	out["note"] = " ".join(notes)
	out["text"] = why
	out["priced"] = true
	return out


## Weighs a whole ride's plan against the cash there is now.
static func _ride_cash(park: Park, out: Dictionary) -> Dictionary:
	if not bool(out.get("priced", false)):
		return out
	var cost: int = int(out["cost"])
	var missing: Array = out["missing"]
	if not park.finance.can_pay(cost):
		out["ok"] = false
		out["text"] = _short_words(park, cost)
	else:
		out["ok"] = missing.is_empty()
	return out


## The price, the cash, and what is missing, in words.
static func _short_words(park: Park, cost: int) -> String:
	return "Costs %s. You have %s, %s short." % [ToolText.money(cost), ToolText.money(park.finance.cash), ToolText.money(cost - park.finance.cash)]


## Plans kept for plan(), newest last, as [key, plan].
static var _memo: Array = []
const MEMO_SIZE: int = 4


## Forgets the plans kept. For tests that change a park behind its back.
static func forget() -> void:
	_memo.clear()
	_far_key = []
	_land_key = []
	_drop_run()


## What a plan reads that may change, or [] when the ride is not there. The
## versions go up on every change to the ground, the paths, path items, land
## and anything placed (gates and rides included).
static func _memo_key(park: Park, ride_id: int, station: int) -> Array:
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride == null:
		return []
	var w: World = park.world
	return [park.get_instance_id(), w.get_instance_id(), w.paths.get_instance_id(), ride_id, station, int(ride.state),
		ride.entrance, ride.exit, ride.entrance_dir, ride.exit_dir, w.shape_version, w.paths.version, w.paths.nodes.size(),
		w.items_version, w.land_version, w.gate_node, park.rides.ids.size(), park.finance.enabled,
		w.scenery_ids.size(), w.next_scenery_id, w.edge_version]


## Weighs a priced plan against the cash there is now.
static func _with_cash(park: Park, out: Dictionary) -> Dictionary:
	if not bool(out.get("priced", false)):
		return out
	var cost: int = int(out["cost"])
	out["ok"] = park.finance.can_pay(cost)
	out["text"] = "" if bool(out["ok"]) else _short_words(park, cost)
	if not bool(out["ok"]):
		out["spot"] = out.get("ride_spot", Vector2i(-1, -1))
	else:
		out["spot"] = Vector2i(-1, -1)
	return out


static func _plan(park: Park, ride_id: int, station: int, prior: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"ok": false, "commands": [] as Array[Dictionary], "queue": [], "exit": [], "cost": 0,
		"text": "", "note": "", "spot": Vector2i(-1, -1), "replaced": 0, "station": 0, "clear": []}
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		out["text"] = "That ride isn't there any more."
		return out
	if station < 0:
		station = int(first_problem(park, ride).get("station", 0))
	out["station"] = station
	var ctx: Dictionary = _context(park, ride, station, false, prior)
	await _pause()
	if _stopping():
		return {}
	var best: Dictionary = await _best(park, ride, station, ctx)
	if _stopping():
		return {}
	if not bool(best.get("ok", false)) and not (ctx["laying"] as Dictionary).is_empty():
		# The only way runs through a path that doesn't reach the park yet,
		# which the player may still be laying: take it up then, and say so.
		await _pause()
		if _stopping():
			return {}
		var cut: Dictionary = await _best(park, ride, station, _context(park, ride, station, true, prior))
		if _stopping():
			return {}
		if bool(cut.get("ok", false)):
			best = cut
			best["laying"] = ctx["laying"]
	if not bool(best.get("ok", false)):
		out["text"] = str(best.get("text", "No way to the paths from here."))
		out["spot"] = best.get("spot", _ride_spot(ride, station))
		return out
	await _pause()
	if _stopping():
		return {}
	return _finish(park, ride, out, best, prior)


## The pair of ways for a station, gates moved or placed where needed, or
## {"ok": false, "text", "spot"}.
static func _best(park: Park, ride: Ride, station: int, ctx: Dictionary) -> Dictionary:
	var cur: Dictionary = gates_of(ride, station)
	var has_e: bool = (cur["entrance"] as Vector2i).x >= 0
	var has_x: bool = (cur["exit"] as Vector2i).x >= 0
	var closed: bool = not (ride.state == Ride.State.OPEN or ride.state == Ride.State.BROKEN or ride.state == Ride.State.TESTING)
	var best: Dictionary = {}
	if has_e and has_x:
		var g: Dictionary = cur.duplicate()
		g["cur_e"] = true
		g["cur_x"] = true
		g["gates"] = [] as Array[Dictionary]
		g["gate_cost"] = 0
		g["note"] = ""
		best = await _pair(park, ride, station, g, ctx)
		if _stopping():
			return {}
	if (best.is_empty() or not bool(best["ok"])) and closed:
		var moved: Dictionary = await _gate_search(park, ride, station, cur, ctx, has_e and has_x)
		if _stopping():
			return {}
		if bool(moved.get("ok", false)) or best.is_empty():
			best = moved
	elif best.is_empty():
		best = {"ok": false, "text": "Close %s first. Then one tap places its entrance and exit and joins them to the paths." % ride.name,
			"spot": _ride_spot(ride, station)}
	return best


## The plan's commands, price and words from the pair of ways chosen.
static func _finish(park: Park, ride: Ride, out: Dictionary, best: Dictionary, prior: Dictionary = {}) -> Dictionary:
	var commands: Array[Dictionary] = out["commands"]
	var cost: int = int(best.get("gate_cost", 0))
	# The loose pieces go first: their refund comes before anything is paid,
	# so exactly the price shown is always enough for every step. Pieces an
	# earlier station's plan takes up are gone by then.
	var gone: PackedInt32Array = prior.get("removed", PackedInt32Array())
	var removes: PackedInt32Array = PackedInt32Array()
	for id: int in best.get("removes", PackedInt32Array()):
		if not gone.has(id):
			removes.append(id)
	var cleared: PackedInt32Array = removes + gone
	var gone_walls: PackedInt32Array = prior.get("walls", PackedInt32Array())
	var opens: PackedInt32Array = PackedInt32Array()
	for id: int in best.get("walls", PackedInt32Array()):
		if not gone_walls.has(id):
			opens.append(id)
	var gaps: PackedInt32Array = opens + gone_walls
	if not removes.is_empty():
		var taking: Dictionary = WorldArea.path_remove(Array(removes))
		var took: CommandResult = park.check(taking)
		if not took.ok:
			out["text"] = ToolText.reason(park, took)
			out["spot"] = _ride_spot(ride, int(out["station"]))
			return out
		commands.append(taking)
		cost -= took.refund
	# The walls come down before any path is laid; each stack from the top.
	for id: int in opens:
		var open: Dictionary = WorldArea.scenery_remove(id)
		# A piece with another on it is checked once the ones above it are
		# gone, so only the pieces with nothing above it say what they pay.
		var opened: CommandResult = park.check(open)
		if opened.ok:
			cost -= opened.refund
		elif opened.error != "holds_up":
			out["text"] = ToolText.reason(park, opened)
			out["spot"] = _ride_spot(ride, int(out["station"]))
			return out
		commands.append(open)
	for c: Dictionary in best.get("gates", []):
		commands.append(c)
	var strokes: Array = _split_queue(park, best.get("strokes", []))
	var queue_tiles: int = 0
	var path_tiles: int = 0
	for part: Array in strokes:
		var way: Array = part[0]
		var kind: int = int(part[1])
		var key: String = "queue" if str(part[2]) == "entrance" else ("queue_path" if str(part[2]) == "entrance_path" else "exit")
		var command: Dictionary = WorldArea.path_place(way, kind, "paved")
		# A way that ends on a piece an earlier stroke of this plan lays is
		# priced without that piece: it is there when this one is laid.
		var joint: bool = not _laid(park, way.back())
		var r: CommandResult = park.check(WorldArea.path_place(way.slice(0, way.size() - 1), kind, "paved") if joint else command)
		var fresh: int = 0
		for i: int in way.size() - 1:
			if not _laid(park, way[i]):
				fresh += 1
		if kind == PathNode.KIND_QUEUE:
			queue_tiles += fresh
		else:
			path_tiles += fresh
		# Money is weighed once, for the whole plan, at the end.
		var fits: bool = r.ok or r.error == "no_cash"
		var over: bool = _over_removed(park, way, cleared)
		if fits and not over:
			cost += r.cost
			for id: Variant in r.data.get("clear", []):
				if not (out["clear"] as Array).has(id):
					(out["clear"] as Array).append(id)
		elif r.error == "exists" and not over:
			out[key] = way
			continue
		elif fits or r.error == "exists" or _blocked_only_by(r, cleared, gaps):
			# The check sees the pieces taken up first, and the walls that
			# come down, as still there: price the way as it will be laid,
			# on cleared tiles.
			cost += _way_cost(park, way, kind, cleared)
		else:
			out["text"] = ToolText.reason(park, r)
			out["spot"] = Vector2i(int(way[0][0]), int(way[0][1]))
			return out
		commands.append(command)
		out[key] = way
	out["cost"] = cost
	out["replaced"] = removes.size()
	out["walls"] = opens
	var words: PackedStringArray = PackedStringArray()
	if not str(best.get("note", "")).is_empty():
		words.append(str(best["note"]))
	if _long or strokes.size() > (best.get("strokes", []) as Array).size():
		# A long way: say how much is laid (the card shows the price).
		if queue_tiles > 0 and path_tiles > 0:
			words.append("Lays %s and %s." % [ToolText.count(queue_tiles, "queue tile", "queue tiles"), ToolText.count(path_tiles, "path tile", "path tiles")])
		elif queue_tiles + path_tiles > 0:
			words.append("Lays %s." % ToolText.count(queue_tiles + path_tiles, "queue tile" if path_tiles == 0 else "path tile", "queue tiles" if path_tiles == 0 else "path tiles"))
	if not opens.is_empty():
		words.append(ToolText.gaps(park, opens))
	var laying: Dictionary = best.get("laying", {})
	var cut: int = 0
	for id: int in removes:
		if laying.has(id):
			cut += 1
	if removes.size() > cut:
		words.append("Replaces %s that led nowhere." % ToolText.count(removes.size() - cut, "loose piece of path", "loose pieces of path"))
	if cut > 0:
		words.append("Takes up %s of a path that doesn't reach the park gate yet: there was no other way." % ToolText.count(cut, "piece", "pieces"))
	if not (out["clear"] as Array).is_empty():
		words.append("Clears %s." % ToolText.count((out["clear"] as Array).size(), "tree", "trees"))
	out["note"] = " ".join(words)
	# plan() weighs the cost against the cash.
	out["priced"] = true
	out["ride_spot"] = _ride_spot(ride, int(out["station"]))
	return out


## The strokes of a plan with a long queue cut: a queue way of more than
## QUEUE_TILES new pieces from its gate becomes ordinary path from the next new
## piece on, laid first, and the queue then ends on that piece. A way that carries on a
## queue already there stays as it is.
static func _split_queue(park: Park, strokes: Array) -> Array:
	var out: Array = []
	for part: Array in strokes:
		var way: Array = part[0]
		var cut: int = _queue_cut(park, way) if str(part[2]) == "entrance" and int(part[1]) == PathNode.KIND_QUEUE else -1
		if cut < 0:
			out.append(part)
			continue
		out.append([way.slice(cut), PathNode.KIND_PATH, "entrance_path"])
		out.append([way.slice(0, cut + 1), PathNode.KIND_QUEUE, "entrance"])
	return out


## Where a queue way from a gate turns to path: the index of its first new
## piece after QUEUE_TILES new ones, or -1 when it has no more than that, or
## carries on a line already there.
static func _queue_cut(park: Park, way: Array) -> int:
	if way.is_empty() or _laid(park, way[0]):
		return -1
	var fresh: int = 0
	for i: int in way.size() - 1:
		if _laid(park, way[i]):
			continue
		if fresh == QUEUE_TILES:
			return i
		fresh += 1
	return -1


## Whether a piece [x, y, z, slope] of a way is in the park now.
static func _laid(park: Park, piece: Variant) -> bool:
	var a: Array = piece
	for n: PathNode in park.world.paths.nodes_at(Vector2i(int(a[0]), int(a[1]))):
		if n.z == int(a[2]) and n.slope == int(a[3]):
			return true
	return false


## Whether any piece of a way stands where a piece taken up first lies now.
static func _over_removed(park: Park, way: Array, removes: PackedInt32Array) -> bool:
	if removes.is_empty():
		return false
	for p: Array in way:
		for n: PathNode in park.world.paths.nodes_at(Vector2i(int(p[0]), int(p[1]))):
			if removes.has(n.id):
				return true
	return false


## True when a refused stroke is refused only where a piece it replaces still
## lies (the plan takes those up first).
static func _blocked_only_by(r: CommandResult, removes: PackedInt32Array, walls: PackedInt32Array = PackedInt32Array()) -> bool:
	if (removes.is_empty() and walls.is_empty()) or not (r.data.get("tiles") is Array):
		return false
	var bad: Array = r.data["tiles"]
	if bad.is_empty():
		return false
	for entry: Variant in bad:
		if not (entry is Dictionary):
			return false
		var b: Variant = (entry as Dictionary).get("blocker")
		if not (b is Dictionary):
			return false
		var error: String = str((entry as Dictionary).get("error", ""))
		if error == "wall" and int((b as Dictionary).get("kind", -1)) == World.EL_SCENERY and walls.has(int((b as Dictionary).get("id", 0))):
			continue
		if error != "blocked" or int((b as Dictionary).get("kind", -1)) != World.EL_PATH or not removes.has(int((b as Dictionary).get("id", 0))):
			return false
	return true


## The steps from every tile to the nearest path that leads home (_far), worked
## out again only when the paths have changed.
static func _far_now(park: Park) -> PackedInt32Array:
	var w: World = park.world
	var key: Array = [w.get_instance_id(), w.paths.get_instance_id(), w.paths.version, w.paths.nodes.size(), w.gate_node, w.width, w.height]
	if _far_key != key:
		_far_home = reachable(park)
		_far = _distances(park, _far_home, null)
		_far_key = key
	return _far


## Whether the park's own land joins a tile beside the ride to a path that
## leads home at all, heights and whatever stands on it aside. When it does
## not, no way of any length exists, and the long try is skipped. A slice at
## a time (see _pause).
static func _may_reach_co(park: Park, ride: Ride) -> bool:
	var land: PackedInt32Array = await _land_far_co(park)
	if _stopping():
		return false
	if land.is_empty():
		return false
	var guide: PackedInt32Array = await _guide_co(park)
	if _stopping():
		return false
	var w: World = park.world
	for b: Vector2i in ride.body_tiles():
		for d: int in 4:
			var t: Vector2i = b + World.DIRS[d]
			if not w.in_map(t):
				continue
			var i: int = t.y * w.width + t.x
			if land[i] < w.width + w.height and (guide.is_empty() or guide[i] < GUIDE_NONE):
				return true
	return false


## No way from this tile, in the guide.
const GUIDE_NONE: int = 1 << 30


## The key the guide is kept for: the paths, the ground with all that stands
## on it, and the land the park owns. The corners, the water and the land are
## hashed too, so a change made to them straight away (a test, a load) is
## seen as well as one that counts a version up.
static func _guide_key_now(park: Park) -> Array:
	var w: World = park.world
	return [w.paths.get_instance_id(), w.paths.version, w.paths.nodes.size(), w.gate_node, w.width, w.height, w.shape_version, w.land_version, w.edge_version, hash(w.owned), hash(w.water), hash(w.corners)]


## The guide when it is worked out for the park as it is, else empty.
static func _guide_now(park: Park) -> PackedInt32Array:
	var w: World = park.world
	return w.link_guide if w.link_guide_key == _guide_key_now(park) else PackedInt32Array()


## The long try's guide: for every tile, the least a way from there to a path
## that leads home can still cost in the search's own terms, over tiles alone.
## One search from those paths outwards, each tile priced at the least any
## piece on it costs (_tile_floor). Heights, turns and walls between tiles are
## left out, so it never says more than a way costs, and a tile it can't reach
## (GUIDE_NONE) has no way at all. Kept on the world (World.link_guide), so
## it goes with the park, until the paths, the ground or what stands on it,
## or the land change; never worked out while the ground ghost is on (empty
## then). A slice at a time. Two 32 bit numbers a tile while it is worked
## out, one kept: 64 KB on a 128 by 128 park.
static func _guide_co(park: Park) -> PackedInt32Array:
	var key: Array = _guide_key_now(park)
	var w: World = park.world
	if w.link_guide_key == key:
		return w.link_guide
	if w.ghost_ground_on:
		return PackedInt32Array()
	var far: PackedInt32Array = _far_now(park)
	if far.is_empty():
		return PackedInt32Array()
	var n: int = w.width * w.height
	var floor_cost: PackedInt32Array = PackedInt32Array()
	floor_cost.resize(n)
	var loose: Dictionary[int, bool] = {}
	for i: int in n:
		if i % 8 == 7:
			await _pause()
			if _stopping():
				return PackedInt32Array()
		@warning_ignore("integer_division")
		floor_cost[i] = 0 if far[i] == 0 else _tile_floor(park, Vector2i(i % w.width, i / w.width), loose)
	# Costs a tile are small whole numbers, so the search keeps a bucket of
	# tiles for each cost, round and round (a tile costs less than GUIDE_SPAN).
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(n)
	out.fill(GUIDE_NONE)
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(GUIDE_SPAN)
	for b: int in GUIDE_SPAN:
		buckets[b] = PackedInt32Array()
	var waiting: int = 0
	for i: int in n:
		if far[i] == 0:
			out[i] = 0
			buckets[0].append(i)
			waiting += 1
	var cost: int = 0
	var pops: int = 0
	while waiting > 0:
		var slot: int = cost % GUIDE_SPAN
		var bucket: PackedInt32Array = buckets[slot]
		if bucket.is_empty():
			cost += 1
			continue
		# The whole bucket at once; tiles that cost no more (beside a path
		# that leads home) go in a new one for the same cost.
		buckets[slot] = PackedInt32Array()
		waiting -= bucket.size()
		for i: int in bucket:
			if out[i] != cost:
				continue
			pops += 1
			if pops % 128 == 127:
				await _pause()
				if _stopping():
					return PackedInt32Array()
			# A way that reaches tile i still lays a piece there before it
			# goes on, unless i holds a path that leads home: that is joined.
			var here: int = cost + floor_cost[i]
			var x: int = i % w.width
			@warning_ignore("integer_division")
			var y: int = i / w.width
			for d: int in 4:
				var nx: int = x + World.DIRS[d].x
				var ny: int = y + World.DIRS[d].y
				if nx < 0 or ny < 0 or nx >= w.width or ny >= w.height:
					continue
				var j: int = ny * w.width + nx
				if floor_cost[j] < 0 or here >= out[j]:
					continue
				out[j] = here
				buckets[here % GUIDE_SPAN].append(j)
				waiting += 1
	w.link_guide = out
	w.link_guide_key = key
	return out


## The buckets the guide is worked out with: more than any tile's floor.
const GUIDE_SPAN: int = 256


## The least a path piece on a tile costs in the search's terms (the step, a
## ramp and what _shape_cost adds), or -1 when no piece of any shape fits
## there at any height. Never more than the cheapest piece really costs; held
## under GUIDE_SPAN.
static func _tile_floor(park: Park, t: Vector2i, loose: Dictionary[int, bool]) -> int:
	var w: World = park.world
	var i: int = t.y * w.width + t.x
	if w.owned[i] != 1:
		return -1
	if not w.paths.ids_at(t).is_empty():
		# A path piece there may be kept as it is.
		return REUSE_COST
	var cw: int = w.width + 1
	var nw: int = w.corners[t.y * cw + t.x]
	var ne: int = w.corners[t.y * cw + t.x + 1]
	var sw: int = w.corners[(t.y + 1) * cw + t.x]
	var se: int = w.corners[(t.y + 1) * cw + t.x + 1]
	var has: bool = w.has_elements(t)
	if nw == ne and nw == sw and nw == se and w.water[i] <= nw and not has:
		# Level dry ground with nothing on it, the most common tile by far:
		# a level piece on it costs the step alone (as _shape_cost says).
		return STEP_COST
	var high: int = maxi(maxi(nw, ne), maxi(sw, se))
	var best: int = -1
	var low: int = mini(mini(nw, ne), mini(sw, se))
	var wet: bool = w.water[i] > low
	if w.underground and (has or high > 0) and (not wet or low >= PathNode.CLEARANCE):
		# A level piece in a tunnel at the bottom, with no lift: under dry
		# ground anywhere it doesn't clear, under a lake only wholly under its
		# bed (as _shape_cost says). Where things stand, no dearer than that.
		best = TUNNEL_COST
	if not has:
		# Nothing stands there, so _shape_cost's price is the lift alone,
		# and the lowest height each shape clears the ground (and a lake) at
		# is the cheapest. Worked out here, as _shape_cost would, for speed.
		var sum: int = nw + ne + sw + se
		var dry: int = w.water[i] + 1 if wet else 0
		for slope: int in [-1, 0, 1, 2, 3]:
			var z: int = high
			if slope >= 0:
				var up: Vector2i = Vector2i(nw, ne) if slope == 0 else (Vector2i(ne, se) if slope == 1 else (Vector2i(sw, se) if slope == 2 else Vector2i(nw, sw)))
				var down: Vector2i = Vector2i(sw, se) if slope == 0 else (Vector2i(nw, sw) if slope == 1 else (Vector2i(nw, ne) if slope == 2 else Vector2i(ne, se)))
				z = maxi(maxi(down.x, down.y), maxi(up.x, up.y) - PathNode.SLOPE_RISE)
			z = maxi(maxi(z, dry), 0)
			var rise: int = PathNode.SLOPE_RISE if slope >= 0 else 0
			if z + rise > World.MAX_HEIGHT:
				continue
			@warning_ignore("integer_division")
			var lift: int = maxi(0, (4 * z + 2 * rise - sum) / 4)
			if lift > MAX_LIFT:
				continue
			var c: int = lift * LIFT_COST + (RAMP_COST if slope >= 0 else 0)
			if best < 0 or c < best:
				best = c
		return -1 if best < 0 else mini(STEP_COST + best, GUIDE_SPAN - 1)
	# Every piece above the highest corner lifts at least one step more for
	# each height, so the heights are tried up only while they could win.
	var z: int = maxi(0, high - PathNode.SLOPE_RISE)
	while z <= World.MAX_HEIGHT:
		if best >= 0 and z > high and (z - high) * LIFT_COST >= best:
			break
		for slope: int in [-1, 0, 1, 2, 3]:
			var c: int = _shape_cost(park, t, z, slope, loose)
			if c < 0:
				continue
			c += RAMP_COST if slope >= 0 else 0
			if best < 0 or c < best:
				best = c
		if best == 0:
			break
		z += 1
		if z > high + MAX_LIFT + PathNode.SLOPE_RISE:
			break
	return -1 if best < 0 else mini(STEP_COST + best, GUIDE_SPAN - 1)


## The steps from every tile to the nearest path that leads home, walking
## only on the park's own land: a closer guess than _far's crow steps, so the
## long try's search heads round land it can't use, and gives up on tiles
## that can't reach a path at all (width + height). Empty when no path leads
## home. Kept until the paths or the land change. A slice at a time.
## The key the land steps are kept for: the paths (_far_key, so call _far_now
## first) and the land the park owns, by its version and a hash of the whole
## map, so a tile gained and another lost in one go is seen too.
static func _land_key_now(park: Park) -> Array:
	var w: World = park.world
	return _far_key + [w.land_version, hash(w.owned)]


static func _land_far_co(park: Park) -> PackedInt32Array:
	var far: PackedInt32Array = _far_now(park)
	var w: World = park.world
	var key: Array = _land_key_now(park)
	if _land_key == key:
		return _land
	if far.is_empty():
		_land = PackedInt32Array()
		_land_key = key
		return _land
	var none: int = w.width + w.height
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(w.width * w.height)
	out.fill(none)
	var open: PackedInt32Array = PackedInt32Array()
	for i: int in far.size():
		if i % 4096 == 4095:
			await _pause()
			if _stopping():
				return PackedInt32Array()
		if far[i] == 0:
			out[i] = 0
			open.append(i)
	var at: int = 0
	while at < open.size():
		if at % 1024 == 1023:
			await _pause()
			if _stopping():
				return PackedInt32Array()
		var i: int = open[at]
		at += 1
		var x: int = i % w.width
		@warning_ignore("integer_division")
		var y: int = i / w.width
		for d: int in 4:
			var nx: int = x + World.DIRS[d].x
			var ny: int = y + World.DIRS[d].y
			if nx < 0 or ny < 0 or nx >= w.width or ny >= w.height:
				continue
			var j: int = ny * w.width + nx
			if out[j] == none and w.owned[j] == 1:
				out[j] = out[i] + 1
				open.append(j)
	_land = out
	_land_key = key
	return _land


## What the planner reads again and again: the paths that lead to the gate,
## the pieces it may lay again, and the steps other rides need.
static func _context(park: Park, ride: Ride, station: int, cut_lines: bool, prior: Dictionary = {}) -> Dictionary:
	# The paths that lead home and the steps to them, as the crow walks, are
	# the same for every ride until the paths change. With no park gate every
	# path counts.
	var w: World = park.world
	_far_now(park)
	var home: Dictionary[int, bool] = _far_home
	# The long try steers by the steps over the park's own land, worked out
	# before it starts (_may_reach_co).
	var far: PackedInt32Array = _land if _long and _land_key == _land_key_now(park) else _far
	var ctx: Dictionary = {"home": home, "loose": loose_nodes(park, ride, station), "doors": _door_steps(park, ride, station), "far": far, "ways": {}, "shapes": {}}
	ctx["laying"] = _laying(park, ctx["loose"])
	# What the plans of earlier stations build stays clear, and the pieces
	# they take up may be crossed.
	var doors: Dictionary[Vector2i, bool] = ctx["doors"]
	for t: Vector2i in prior.get("taken", {}):
		doors[t] = true
	for id: int in prior.get("removed", PackedInt32Array()):
		(ctx["loose"] as Dictionary)[id] = true
	# Ramps climb two steps, so a way only ever meets a path whose height
	# is even or odd like its start.
	var levels: Dictionary[int, bool] = {}
	for id: int in home:
		levels[park.world.paths.node(id).z % 2] = true
	ctx["levels"] = levels
	# Loose path pieces a path way can keep as they are.
	var reuse: Dictionary[int, bool] = {}
	var loose: Dictionary[int, bool] = ctx["loose"]
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if loose.has(id) and n.kind == PathNode.KIND_PATH:
			reuse[_key(w.width, n.tile.x, n.tile.y, n.z, n.slope)] = true
	ctx["reuse"] = reuse
	# A path the player may still be laying is kept: a path way may carry it
	# on, but nothing takes it up, unless cut_lines.
	if not cut_lines:
		var gone: PackedInt32Array = prior.get("removed", PackedInt32Array())
		for id: int in (ctx["laying"] as Dictionary):
			if not gone.has(id):
				loose.erase(id)
	return ctx


## Loose path pieces in lines of LINE_PIECES or more linked pieces: a path
## that doesn't reach the park gate yet, which the player may still be
## laying.
static func _laying(park: Park, loose: Dictionary[int, bool]) -> Dictionary[int, bool]:
	var out: Dictionary[int, bool] = {}
	var seen: Dictionary[int, bool] = {}
	var g: PathGraph = park.world.paths
	for id: int in g.ids:
		var n: PathNode = g.node(id)
		if seen.has(id) or not loose.has(id) or n.kind != PathNode.KIND_PATH:
			continue
		var line: Array[int] = [id]
		seen[id] = true
		var at: int = 0
		while at < line.size():
			var m: PathNode = g.node(line[at])
			at += 1
			for dir: int in 4:
				var k: PathNode = g.node(m.links[dir])
				if k != null and not seen.has(k.id) and loose.has(k.id) and k.kind == PathNode.KIND_PATH:
					seen[k.id] = true
					line.append(k.id)
		if line.size() >= LINE_PIECES:
			for k: int in line:
				out[k] = true
	return out


## Pieces of path and queue a plan may take up and lay again: they do not lead
## to the park gate, carry no bench, bin or lamp, and no other ride's line,
## gate step or stall counter needs them. The ride's own line counts when it
## leads nowhere. Empty when the park has no gate. Pure.
static func loose_nodes(park: Park, ride: Ride, station: int) -> Dictionary[int, bool]:
	var out: Dictionary[int, bool] = {}
	var graph: PathGraph = park.world.paths
	var gate: int = park.world.gate_node
	if gate == 0 or graph.node(gate) == null:
		return out
	# Queue piece id to its line: ride id * 8 + station.
	var lines: Dictionary[int, int] = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		for s: int in station_count(r):
			if s > 0 and s > r.platforms.size():
				continue
			for q: int in park.rides.find_links(park, r, s)["queue"]:
				if not lines.has(q):
					lines[q] = id * 8 + s
	var mine: int = ride.id * 8 + station
	var own: Dictionary = park.rides.find_links(park, ride, station)
	var own_works: bool = int(own["join"]) != 0 and _leads_home(park, int(own["join"]))
	var keep: Dictionary[Vector2i, bool] = _door_steps(park, ride, station)
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if st != null:
			keep[st.tile + World.DIRS[st.rot]] = true
	for id: int in graph.ids:
		var n: PathNode = graph.node(id)
		if id == gate or n.kind == PathNode.KIND_ROAD or keep.has(n.tile):
			continue
		if n.items[0] != "" or n.items[1] != "" or n.items[2] != "" or n.items[3] != "":
			continue
		if n.kind == PathNode.KIND_PATH:
			if not park.rides.leads_to_gate(park, id):
				out[id] = true
			continue
		var whose: int = int(lines.get(id, -1))
		if whose == mine:
			if not own_works:
				out[id] = true
		elif whose < 0 and not _leads_home_beside(park, n):
			out[id] = true
	return out


## A queue piece linked to a path that leads to the gate.
static func _leads_home_beside(park: Park, n: PathNode) -> bool:
	for dir: int in 4:
		var m: PathNode = park.world.paths.node(n.links[dir])
		if m != null and m.kind == PathNode.KIND_PATH and park.rides.leads_to_gate(park, m.id):
			return true
	return false


## Where the view goes when a station cannot be joined: its first gate, else
## the middle of its platform or body.
static func _ride_spot(ride: Ride, station: int) -> Vector2i:
	var g: Dictionary = gates_of(ride, station)
	if (g["exit"] as Vector2i).x >= 0:
		return g["exit"]
	if (g["entrance"] as Vector2i).x >= 0:
		return g["entrance"]
	var body: Array[Vector2i] = ride.body_tiles() if station == 0 or ride.track == null else ride.track.station_tiles(station)
	return body[body.size() / 2] if not body.is_empty() else ride.tile


## The ways for one placing of the two gates. g: gates_of() plus "cur_e" and
## "cur_x" (the gate is where it stands now), "gates" (commands that place or
## move them), "gate_cost" and "note". Returns {"ok", "strokes": [[way, kind,
## "entrance" or "exit"], ...] in building order, "removes", "cost", "gates",
## "gate_cost", "note"}, or {"ok": false, "text", "spot"}.
static func _pair(park: Park, ride: Ride, station: int, g: Dictionary, ctx: Dictionary) -> Dictionary:
	var z: int = int(g["z"])
	var e_tile: Vector2i = g["entrance"]
	var x_tile: Vector2i = g["exit"]
	var e_front: Vector2i = e_tile + World.DIRS[int(g["entrance_dir"])]
	var x_front: Vector2i = x_tile + World.DIRS[int(g["exit_dir"])]
	var links: Dictionary = park.rides.find_links(park, ride, station)
	var sides: Array = [
		_entrance_options(park, g, links, e_front, z, ctx),
		_exit_options(park, g, links, x_front, z, ctx),
	]
	var fronts: Array[Vector2i] = [e_front, x_front]
	var dirs: PackedInt32Array = PackedInt32Array([int(g["entrance_dir"]), int(g["exit_dir"])])
	var names: PackedStringArray = PackedStringArray(["entrance", "exit"])
	var base: Dictionary[Vector2i, bool] = _tiles_copy(ctx["doors"])
	base[e_tile] = true
	base[x_tile] = true
	var fail: Dictionary = {"ok": false, "text": "", "spot": x_front}
	for s: int in 2:
		if (sides[s] as Array).is_empty():
			fail["text"] = "Something is in front of the %s. Clear that tile, or move the %s." % [names[s], names[s]]
			fail["spot"] = fronts[s]
			return fail
	var done: Array[bool] = [_is_done(sides[0]), _is_done(sides[1])]
	var result: Dictionary = {"ok": true, "strokes": [], "removes": PackedInt32Array(), "cost": int(g["gate_cost"]),
		"gates": g["gates"], "gate_cost": int(g["gate_cost"]), "note": g["note"]}
	if done[0] and done[1]:
		return result
	if _long and not done[0] and not done[1]:
		# The long try: the queue's way first, then the exit's, which may end
		# on the queue's path. Only when that finds nothing are both worked
		# out alone below (a long search each).
		var shared: Array = await _shared_pair(park, sides, fronts, dirs, z, base, ctx)
		if _stopping():
			return {}
		if not shared.is_empty():
			return _pair_result(park, shared, result, names)
	# Each option worked out alone, as the first way of a pair. It keeps off
	# the other gate's step.
	var alone: Array = [[], []]
	for s: int in 2:
		if done[s]:
			continue
		var taken: Dictionary[Vector2i, bool] = _tiles_copy(base)
		taken[fronts[1 - s]] = true
		for o: Dictionary in sides[s]:
			var one: Dictionary = await _one_way(park, o, fronts[s], dirs[s], z, taken, ctx)
			if _stopping():
				return {}
			(alone[s] as Array).append(one)
		if not _any(alone[s]):
			fail["text"] = _no_clear_way(names[s], ctx)
			fail["spot"] = fronts[s]
			return fail
	var tries: Array = []
	if done[0] or done[1]:
		var s: int = 1 if done[0] else 0
		for i: int in (alone[s] as Array).size():
			var w: Dictionary = alone[s][i]
			if not w.is_empty():
				tries.append([int(w["cost"]), s, i, -1])
	else:
		for i: int in (alone[0] as Array).size():
			for j: int in (alone[1] as Array).size():
				var a: Dictionary = alone[0][i]
				var b: Dictionary = alone[1][j]
				if a.is_empty() or b.is_empty():
					continue
				tries.append([int(a["cost"]) + int(b["cost"]), 0, i, j])
				tries.append([int(a["cost"]) + int(b["cost"]), 1, j, i])
	tries.sort_custom(_by_numbers)
	var best: Array = []
	var best_cost: int = 0
	for t: Array in tries:
		if not best.is_empty() and int(t[0]) >= best_cost:
			break
		var first_side: int = int(t[1])
		var first: Dictionary = alone[first_side][int(t[2])]
		if int(t[3]) < 0:
			best = [[first_side, first]]
			best_cost = int(first["cost"])
			break
		var second_side: int = 1 - first_side
		var o2: Dictionary = sides[second_side][int(t[3])]
		# A line the second side carries on must stay: the first way goes
		# round it.
		var kept: Array = o2.get("protect", [])
		if _crosses(first["tiles"], kept):
			var clear_of: Dictionary[Vector2i, bool] = _tiles_copy(base)
			clear_of[fronts[second_side]] = true
			for p: Vector2i in kept:
				clear_of[p] = true
			first = await _one_way(park, first["option"], fronts[first_side], dirs[first_side], z, clear_of, ctx)
			if _stopping():
				return {}
			if first.is_empty():
				continue
		var taken: Dictionary[Vector2i, bool] = _tiles_copy(base)
		for tile: Vector2i in first["tiles"]:
			taken[tile] = true
		for p: Vector2i in (first["option"] as Dictionary).get("protect", []):
			taken[p] = true
		taken[fronts[first_side]] = true
		var goals: Dictionary = _shared_goals(park, first, first_side) if _long else {}
		var second: Dictionary = await _one_way(park, o2, fronts[second_side], dirs[second_side], z, taken, ctx, goals)
		if _stopping():
			return {}
		if second.is_empty():
			continue
		var total: int = int(first["cost"]) + int(second["cost"])
		if park.world.has_edge_pieces():
			# The second path is laid after the first: a wall between them
			# stops it too, and must be one that may come down.
			var across: int = _cross_walls(park, [first, second], ctx)
			if across < 0:
				continue
			total += WALL_PENALTY * across
		if best.is_empty() or total < best_cost:
			best = [[first_side, first], [second_side, second]]
			best_cost = total
	if best.is_empty():
		best = await _flow_pair(park, sides, done, fronts, dirs, z, base, ctx)
		if _stopping():
			return {}
	if best.is_empty():
		for s: int in 2:
			if not done[s] and not _any(alone[s]):
				fail["text"] = _no_clear_way(names[s], ctx)
				fail["spot"] = fronts[s]
				return fail
		fail["text"] = "The queue and the exit path can't both fit beside the ride. Make some room around its entrance and exit."
		fail["spot"] = e_front
		return fail
	return _pair_result(park, best, result, names)


## The pair of ways of the long try (_pair): each way of the queue, then the
## exit's way that may end on the queue's path, the cheapest pair of them.
## [[side, way], [side, way]] as best in _pair, or [] for none.
static func _shared_pair(park: Park, sides: Array, fronts: Array[Vector2i], dirs: PackedInt32Array, z: int, base: Dictionary[Vector2i, bool], ctx: Dictionary) -> Array:
	var best: Array = []
	var best_cost: int = 0
	var first_taken: Dictionary[Vector2i, bool] = _tiles_copy(base)
	first_taken[fronts[1]] = true
	for o1: Dictionary in sides[0]:
		var a: Dictionary = await _one_way(park, o1, fronts[0], dirs[0], z, first_taken, ctx)
		if _stopping():
			return []
		if a.is_empty():
			continue
		var taken: Dictionary[Vector2i, bool] = _tiles_copy(base)
		for t: Vector2i in a["tiles"]:
			taken[t] = true
		for t: Vector2i in o1.get("protect", []):
			taken[t] = true
		taken[fronts[0]] = true
		var goals: Dictionary = _shared_goals(park, a, 0)
		for o2: Dictionary in sides[1]:
			if _crosses(a["tiles"], o2.get("protect", [])):
				continue
			var b: Dictionary = await _one_way(park, o2, fronts[1], dirs[1], z, taken, ctx, goals)
			if _stopping():
				return []
			if b.is_empty():
				continue
			var total: int = int(a["cost"]) + int(b["cost"])
			if park.world.has_edge_pieces():
				var across: int = _cross_walls(park, [a, b], ctx)
				if across < 0:
					continue
				total += WALL_PENALTY * across
			if best.is_empty() or total < best_cost:
				best = [[0, a], [1, b]]
				best_cost = total
	return best


## _pair's result from the pair of ways chosen: the strokes, the pieces taken
## up, the walls opened and the price added to result.
static func _pair_result(park: Park, best: Array, result: Dictionary, names: PackedStringArray) -> Dictionary:
	var removes: PackedInt32Array = PackedInt32Array()
	var walls: PackedInt32Array = PackedInt32Array()
	# The strokes are laid one after the other: a wall also cuts a piece from
	# one laid before it (the exit path beside the queue).
	var mine: Dictionary = {}
	for part: Array in best:
		var w: Dictionary = part[1]
		(result["strokes"] as Array).append([w["way"], int(w["kind"]), names[int(part[0])]])
		for id: int in w["removes"]:
			if not removes.has(id):
				removes.append(id)
		var opt_tail: PathNode = (w["option"] as Dictionary).get("tail")
		for id: int in way_walls(park, w["way"], int(w["kind"]), 1 if opt_tail != null else 0, w["removes"], mine):
			if not walls.has(id):
				walls.append(id)
		result["cost"] = int(result["cost"]) + int(w["cost"])
	result["removes"] = removes
	result["walls"] = walls
	return result


## The pieces of a first way that the second may end on, in the long try:
## the path part of a long queue's way (past QUEUE_TILES), or every new piece
## of an exit's path. Tile to [z, slope]; empty for a way that carries on a
## line already there.
static func _shared_goals(park: Park, first: Dictionary, side: int) -> Dictionary:
	var out: Dictionary = {}
	if (first["option"] as Dictionary).get("tail") != null:
		return out
	var way: Array = first["way"]
	var start: int = 0
	if side == 0:
		start = _queue_cut(park, way) if int(first["kind"]) == PathNode.KIND_QUEUE else 0
		if start < 0:
			return out
	for i: int in range(start, way.size() - 1):
		var piece: Array = way[i]
		out[Vector2i(int(piece[0]), int(piece[1]))] = [int(piece[2]), int(piece[3])]
	return out


## The steps to a path that leads home or to a piece in goals, whichever is
## nearer, over the park's own land: the guess for a way that may end on
## pieces still to be laid (_shared_goals). Only tiles nearer a goal than a
## path are worked out again. A slice at a time.
static func _goal_far_co(park: Park, far: PackedInt32Array, goals: Dictionary) -> PackedInt32Array:
	var w: World = park.world
	var out: PackedInt32Array = far.duplicate()
	var open: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in goals:
		var i: int = t.y * w.width + t.x
		out[i] = 0
		open.append(i)
	var at: int = 0
	while at < open.size():
		if at % 1024 == 1023:
			await _pause()
			if _stopping():
				return PackedInt32Array()
		var i: int = open[at]
		at += 1
		var x: int = i % w.width
		@warning_ignore("integer_division")
		var y: int = i / w.width
		for d: int in 4:
			var nx: int = x + World.DIRS[d].x
			var ny: int = y + World.DIRS[d].y
			if nx < 0 or ny < 0 or nx >= w.width or ny >= w.height:
				continue
			var j: int = ny * w.width + nx
			if out[i] + 1 < out[j] and w.owned[j] == 1:
				out[j] = out[i] + 1
				open.append(j)
	return out


## Why a gate has no way out. A wall that can't come down, met while the way
## was looked for, comes first, with what to do about it.
static func _no_clear_way(which: String, ctx: Dictionary) -> String:
	var stuck: String = str((ctx["shapes"] as Dictionary).get("stuck", ""))
	if not stuck.is_empty():
		return "No way from the %s to a path that leads to the park gate. %s" % [which, stuck]
	return "No clear way from the %s to a path that leads to the park gate. Lay a path nearer, or clear the way." % which


## How many wall pieces more than those of the ways alone the ways cut when
## laid one after the other (the first way's pieces stop the second one beside
## a wall), or -1 when one of them may not come down. ways: results of
## _one_way, in the order laid.
static func _cross_walls(park: Park, ways: Array, ctx: Dictionary) -> int:
	var mine: Dictionary = {}
	var all: PackedInt32Array = PackedInt32Array()
	var own: int = 0
	for w: Dictionary in ways:
		var opt_tail: PathNode = (w["option"] as Dictionary).get("tail")
		for id: int in way_walls(park, w["way"], int(w["kind"]), 1 if opt_tail != null else 0, w["removes"], mine):
			if _wall_price(park, id, ctx["shapes"]) < 0:
				return -1
			if not all.has(id):
				all.append(id)
		own += (w.get("walls", PackedInt32Array()) as PackedInt32Array).size()
	return maxi(0, all.size() - own)


## Whether a way's tiles meet any of some others.
static func _crosses(tiles: Array, others: Array) -> bool:
	for t: Vector2i in others:
		if tiles.has(t):
			return true
	return false


static func _tiles_copy(from: Dictionary) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for t: Vector2i in from:
		out[t] = true
	return out


## Orders lists of numbers, first number first.
static func _by_numbers(a: Array, b: Array) -> bool:
	for i: int in mini(a.size(), b.size()):
		if int(a[i]) != int(b[i]):
			return int(a[i]) < int(b[i])
	return a.size() < b.size()


static func _is_done(options: Array) -> bool:
	return options.size() == 1 and bool((options[0] as Dictionary).get("done", false))


static func _any(ways: Array) -> bool:
	for w: Dictionary in ways:
		if not w.is_empty():
			return true
	return false


## The ways the entrance side may take: [{"done": true}] when its queue
## already leads to the gate, else options {"kind", "tail" (a piece to carry
## on from, or null to start at the front step), "protect" (tiles of the line
## that is kept)}. Empty when the front step holds something that must stay.
static func _entrance_options(park: Park, g: Dictionary, links: Dictionary, front: Vector2i, z: int, ctx: Dictionary) -> Array:
	var out: Array = []
	var dir: int = int(g["entrance_dir"])
	if bool(g["cur_e"]):
		var join: int = int(links["join"])
		if join != 0 and _leads_home(park, join):
			return [{"done": true}]
		var line: PackedInt32Array = links["queue"]
		var protect: Array[Vector2i] = []
		for id: int in line:
			protect.append(park.world.paths.node(id).tile)
		if join != 0 and _path_beside(park, join) != null:
			# Joined to a path that leads nowhere: carry that path on.
			out.append({"kind": PathNode.KIND_PATH, "tail": _path_beside(park, join), "protect": protect})
		elif not line.is_empty():
			out.append({"kind": PathNode.KIND_QUEUE, "tail": park.world.paths.node(line[line.size() - 1]), "protect": protect})
	else:
		var n: PathNode = park.world.paths.node_at_edge(front, (dir + 2) % 4, z)
		if n != null and n.kind == PathNode.KIND_PATH and _counts_home(n.id, ctx):
			return [{"done": true}]
	if _front_ok(park, front, dir, z, ctx):
		out.append({"kind": PathNode.KIND_QUEUE, "tail": null, "protect": [] as Array[Vector2i]})
	return out


## The same for the exit side.
static func _exit_options(park: Park, g: Dictionary, links: Dictionary, front: Vector2i, z: int, ctx: Dictionary) -> Array:
	var out: Array = []
	var dir: int = int(g["exit_dir"])
	if bool(g["cur_x"]):
		var exit_id: int = int(links["exit"])
		if exit_id != 0 and park.rides.leads_to_gate(park, exit_id):
			return [{"done": true}]
		if exit_id != 0:
			out.append({"kind": PathNode.KIND_PATH, "tail": park.world.paths.node(exit_id), "protect": [] as Array[Vector2i]})
	else:
		var n: PathNode = park.world.paths.node_at_edge(front, (dir + 2) % 4, z)
		if n != null and n.kind == PathNode.KIND_PATH and _counts_home(n.id, ctx):
			return [{"done": true}]
	if _front_ok(park, front, dir, z, ctx):
		out.append({"kind": PathNode.KIND_PATH, "tail": null, "protect": [] as Array[Vector2i]})
	return out


static func _counts_home(id: int, ctx: Dictionary) -> bool:
	var home: Dictionary[int, bool] = ctx["home"]
	return home.is_empty() or home.has(id)


## Whether a new piece may start on a gate's front step: the tile is in the
## map and whatever stands at the gate's height there may be laid again.
static func _front_ok(park: Park, front: Vector2i, dir: int, z: int, ctx: Dictionary) -> bool:
	if not park.world.in_map(front) or (ctx["doors"] as Dictionary).has(front):
		return false
	for n: PathNode in park.world.paths.nodes_at(front):
		var top: int = n.z + (PathNode.SLOPE_RISE if n.slope >= 0 else 0) + PathNode.CLEARANCE
		if n.z < z + PathNode.SLOPE_RISE + PathNode.CLEARANCE and z < top and not (ctx["loose"] as Dictionary).has(n.id):
			return false
	return true


## One way for one option: {"way", "kind", "cost", "removes", "tiles",
## "option"}, or {} when there is none within reach.
static func _one_way(park: Park, o: Dictionary, front: Vector2i, dir: int, z: int, taken: Dictionary[Vector2i, bool], ctx: Dictionary, goals: Dictionary = {}) -> Dictionary:
	var tail: PathNode = o["tail"]
	var gate: Vector2i = front - World.DIRS[dir]
	var levels: Dictionary[int, bool] = ctx["levels"]
	if not levels.is_empty() and not levels.has((tail.z if tail != null else z) % 2):
		return {}
	# A way found before still holds when it crosses no tile taken now. No way
	# found before still holds when every taken tile that search ran into is
	# taken now: it would go the same way again.
	var key: String = "%d,%d,%d,%d,%d" % [front.x, front.y, dir, int(o["kind"]), tail.id if tail != null else 0]
	# A way that may end on pieces still to be laid is never kept: those
	# pieces differ from one first way to the next.
	var cache: Dictionary = ctx["ways"] if goals.is_empty() else {}
	for seen: Array in cache.get(key, []):
		var info: Dictionary = seen[1]
		if info.is_empty():
			var all: bool = true
			for t: Vector2i in (seen[0] as Dictionary):
				if not taken.has(t):
					all = false
					break
			if all:
				return {}
		else:
			var clear: bool = true
			for t: Vector2i in info["tiles"]:
				if taken.has(t):
					clear = false
					break
			if clear:
				info = info.duplicate()
				info["option"] = o
				return info
	var reuse: Dictionary = ctx["reuse"] if int(o["kind"]) == PathNode.KIND_PATH else {}
	var hits: Dictionary[Vector2i, bool] = {}
	var far: PackedInt32Array = ctx["far"]
	if not goals.is_empty():
		far = await _goal_far_co(park, far, goals)
		if _stopping():
			return {}
	var way: Array = await _way_co(park, gate, dir, z, tail, taken, ctx["home"], ctx["loose"], far, ctx["shapes"], reuse, hits, goals)
	if _stopping():
		return {}
	var made: Dictionary = {} if way.is_empty() else _way_info(park, way, int(o["kind"]), tail, o, ctx)
	var list: Array = cache.get(key, [])
	list.append([hits, made])
	cache[key] = list
	return made


## Price, pieces taken up and tiles of a way. The first piece is the tail
## when there is one, the last the path it joins; neither is new.
static func _way_info(park: Park, way: Array, kind: int, tail: PathNode, o: Dictionary, ctx: Dictionary) -> Dictionary:
	var loose: Dictionary[int, bool] = ctx["loose"]
	var removes: PackedInt32Array = PackedInt32Array()
	var tiles: Array[Vector2i] = []
	var first: int = 1 if tail != null else 0
	for i: int in range(first, way.size() - 1):
		var p: Array = way[i]
		var t: Vector2i = Vector2i(int(p[0]), int(p[1]))
		tiles.append(t)
		var pz: int = int(p[2])
		var top: int = pz + (PathNode.SLOPE_RISE if int(p[3]) >= 0 else 0) + PathNode.CLEARANCE
		for n: PathNode in park.world.paths.nodes_at(t):
			var n_top: int = n.z + (PathNode.SLOPE_RISE if n.slope >= 0 else 0) + PathNode.CLEARANCE
			var same: bool = n.kind == PathNode.KIND_PATH and kind == PathNode.KIND_PATH and n.z == pz and n.slope == int(p[3])
			if loose.has(n.id) and not same and n.z < top and pz < n_top and (tail == null or n.id != tail.id) and not removes.has(n.id):
				removes.append(n.id)
	if tail != null:
		tiles.append(tail.tile)
	var walls: PackedInt32Array = way_walls(park, way, kind, first, removes, {})
	var price: int = _way_cost(park, way, kind, removes, first) + WALL_PENALTY * walls.size()
	return {"way": way, "kind": kind, "cost": price, "removes": removes, "walls": walls, "tiles": tiles, "option": o}


## The walls to take down (every piece of each stack, the top first) for the
## new pieces of a way, as the path command would refuse them one after the
## other: against the paths there are, and the pieces in mine (tile to
## [Vector2i(z, top)] of the strokes laid before, this way's own are added).
static func way_walls(park: Park, way: Array, kind: int, first: int, removes: PackedInt32Array, mine: Dictionary) -> PackedInt32Array:
	var walls: PackedInt32Array = PackedInt32Array()
	if not park.world.has_edge_pieces():
		return walls
	for i: int in range(first, way.size() - 1):
		var p: Array = way[i]
		var t: Vector2i = Vector2i(int(p[0]), int(p[1]))
		var pz: int = int(p[2])
		var top: int = pz + (PathNode.SLOPE_RISE if int(p[3]) >= 0 else 0) + PathNode.CLEARANCE
		var stays: bool = false
		for n: PathNode in park.world.paths.nodes_at(t):
			if n.z == pz and n.slope == int(p[3]) and n.kind == kind and not removes.has(n.id):
				stays = true
		if stays:
			continue
		for id: int in walls_beside(park, t, pz, top, mine):
			for down: int in wall_stack(park, id):
				if not walls.has(down):
					walls.append(down)
		var boxes: Array = mine.get(t, [])
		boxes.append(Vector2i(pz, top))
		mine[t] = boxes
	return walls


## What laying a way's new pieces costs: every piece but the first ones
## skipped and the path it joins at the end. A piece taken up first is laid
## new, so it is paid for in full.
static func _way_cost(park: Park, way: Array, kind: int, removes: PackedInt32Array, first: int = 0) -> int:
	var cost: int = 0
	for i: int in range(first, way.size() - 1):
		var p: Array = way[i]
		var t: Vector2i = Vector2i(int(p[0]), int(p[1]))
		var exists: bool = false
		for n: PathNode in park.world.paths.nodes_at(t):
			if n.z == int(p[2]) and n.slope == int(p[3]) and n.kind == kind and not removes.has(n.id):
				exists = true
		if not exists:
			cost += WorldArea.piece_cost(park, t, int(p[2]), int(p[3]), kind, "paved")
	return cost


## Gate spots for a station whose gates are missing, or whose gates have no
## way out on a closed ride. Spots are ranked by how far their step is from a
## path that leads home over even, clear ground, which stands for the price
## of the ways. Pairs are worked out in full in that order, fewest changes
## first, and the first that works is taken. When none of the first few
## works, one search over even ground picks the pair of spots.
static func _gate_search(park: Park, ride: Ride, station: int, cur: Dictionary, ctx: Dictionary, skip_current: bool) -> Dictionary:
	var spots: Array = [_spots(park, ride, station, "entrance", cur, ctx), _spots(park, ride, station, "exit", cur, ctx)]
	var names: PackedStringArray = PackedStringArray(["entrance", "exit"])
	if (cur["entrance"] as Vector2i).x < 0 and (cur["exit"] as Vector2i).x < 0:
		# Two gates need two tiles: with one free, no pair can be.
		var tiles: Array[Vector2i] = []
		for side: Array in spots:
			for spot: Dictionary in side:
				if not tiles.has(spot["tile"]):
					tiles.append(spot["tile"])
		if tiles.size() == 1:
			await _pause()
			if _stopping():
				return {}
		if tiles.size() == 1 and int(_beside(park, ride, station, "entrance", ctx)["steep"]) == 0:
			# Not when ground too steep for a gate is beside it: levelling
			# that gives another tile.
			return {"ok": false, "spot": tiles[0], "text": "Only one tile beside %s is free for a gate, and it needs two: one for the entrance and one for the exit. Clear another tile next to it." % ride.name}
	for s: int in 2:
		if (spots[s] as Array).is_empty():
			var none_free: String = await _no_way_text(park, ride, station, names[s], ctx, "No free spot beside %s for its %s. Clear a tile next to it." % [ride.name, names[s]])
			if _stopping():
				return {}
			return {"ok": false, "text": none_free, "spot": _ride_spot(ride, station)}
	# One search for each gate over all its spots at once finds the cheapest
	# way out; then the other gate's search keeps clear of it.
	await _pause()
	if _stopping():
		return {}
	var fast: Dictionary = await _reach_pair(park, ride, station, spots, cur, ctx)
	if _stopping():
		return {}
	if bool(fast.get("ok", false)) or fast.has("none"):
		return fast
	var pairs: Array = []
	for i: int in mini(GATE_CHOICES, (spots[0] as Array).size()):
		for j: int in mini(GATE_CHOICES, (spots[1] as Array).size()):
			var a: Dictionary = spots[0][i]
			var b: Dictionary = spots[1][j]
			if not _spots_fit(a, b):
				continue
			if skip_current and int(a["moves"]) + int(b["moves"]) == 0 and bool(a["placed"]) and bool(b["placed"]):
				continue
			var changes: int = (int(a["stuck"]) + int(b["stuck"])) * 2 + int(a["moves"]) + int(b["moves"])
			pairs.append([changes, int(a["score"]) + int(b["score"]), i, j])
	pairs.sort_custom(_by_numbers)
	var fail: Dictionary = {}
	for k: int in mini(PAIR_TRIES, pairs.size()):
		var p: Array = pairs[k]
		await _pause()
		if _stopping():
			return {}
		var r: Dictionary = await _try_spots(park, ride, station, spots[0][int(p[2])], spots[1][int(p[3])], cur, ctx)
		if _stopping():
			return {}
		if bool(r["ok"]):
			return r
		if fail.is_empty():
			fail = r
	await _pause()
	if _stopping():
		return {}
	var chosen: Array = await _flow_gates(park, ride, station, spots, ctx)
	if _stopping():
		return {}
	if not chosen.is_empty():
		var r: Dictionary = await _try_spots(park, ride, station, chosen[0], chosen[1], cur, ctx)
		if _stopping():
			return {}
		if bool(r["ok"]):
			return r
		if fail.is_empty():
			fail = r
	if fail.is_empty():
		await _pause()
		if _stopping():
			return {}
		var no_way: String = await _no_way_text(park, ride, station, "entrance", ctx, "No way from any spot beside %s to a path that leads to the park gate. Lay a path nearer." % ride.name)
		if _stopping():
			return {}
		fail = {"ok": false, "text": no_way, "spot": _ride_spot(ride, station)}
	return fail


## What to tell the player when no spot beside a station gives a gate a way
## out: the most frequent reason among the tiles beside it. Ground too steep
## or not level for the gate; land the park owns that joins no path that
## leads to the gate; or a way longer than the planner goes, which is the only
## time it says too far. Any other reason (blocked, or near but no clear way)
## keeps the words given. Waits for the steps over the park's land and the
## guide first (_land_far_co, _guide_co).
static func _no_way_text(park: Park, ride: Ride, station: int, which: String, ctx: Dictionary, other_words: String) -> String:
	await _land_far_co(park)
	if _stopping():
		return ""
	await _guide_co(park)
	if _stopping():
		return ""
	var n: Dictionary = _beside(park, ride, station, which, ctx)
	var steep: int = int(n["steep"])
	var distant: int = int(n["distant"])
	var fenced: int = int(n["fenced"])
	var other: int = int(n["other"]) + int(n["cut"])
	# A gate stands on land: with water on every side where one could go, the
	# station must move.
	if int(n["wet"]) > 0 and int(n["dry"]) == 0 and steep == 0:
		return "Water lies beside %s wherever a gate could go, and a gate needs land. Move it so one side of its station is on land." % ride.name
	if steep > 0 and steep >= distant and steep >= other and steep >= fenced:
		return "The ground beside %s is too steep for an %s. Level it with Land first." % [ride.name, which]
	if fenced > 0 and fenced >= distant and fenced >= other:
		return "The park's own land doesn't join %s to a path that leads to the park gate. Move it, or buy the land between them." % ride.name
	if distant > 0 and distant >= other:
		return "The next path is too far away. Bring a path closer to %s." % ride.name
	# A wall that may not come down was met on the way: say that.
	var stuck: String = str((ctx["shapes"] as Dictionary).get("stuck", ""))
	if not stuck.is_empty():
		return "No way from the %s to a path that leads to the park gate. %s" % [which, stuck]
	return other_words


## The tiles beside a station counted by why a gate can or can't stand there:
## dry (it can), wet (water), steep (the ground), and for a gate that can:
## fenced (no land the park owns joins its step to a path that leads home),
## cut (the guide, _guide_now, finds no way from its step for something else
## in the way), distant (its way is longer than the planner goes: further
## than MAX_WAY in the first try, or the long try ran out of pieces to try,
## shapes["far"]) and other.
static func _beside(park: Park, ride: Ride, station: int, which: String, ctx: Dictionary) -> Dictionary:
	var body: Array[Vector2i] = ride.body_tiles() if station == 0 or ride.track == null else ride.track.station_tiles(station)
	var far: PackedInt32Array = ctx["far"]
	var w: World = park.world
	var guide: PackedInt32Array = _guide_now(park)
	var land: PackedInt32Array = _land if _land_key == _land_key_now(park) else PackedInt32Array()
	var gave_up: bool = _long and bool((ctx["shapes"] as Dictionary).get("far", false))
	var steep: int = 0
	var distant: int = 0
	var fenced: int = 0
	var cut: int = 0
	var other: int = 0
	var wet: int = 0
	var dry: int = 0
	var seen: Dictionary[Vector3i, bool] = {}
	for b: Vector2i in body:
		for d: int in 4:
			var t: Vector2i = b + World.DIRS[d]
			var key: Vector3i = Vector3i(t.x, t.y, d)
			if body.has(t) or seen.has(key) or not w.in_map(t):
				continue
			seen[key] = true
			var r: CommandResult = park.check(RideArea.ride_gate(ride.id, which, t.x, t.y, d, station))
			var front: Vector2i = t + World.DIRS[d]
			if r.ok or r.error == "no_cash":
				dry += 1
			elif r.error == "water" or w.is_water(t):
				# The check may name the lake bed's slope first.
				wet += 1
				continue
			var at: int = front.y * w.width + front.x
			if not r.ok and r.error == "not_level":
				steep += 1
			elif not (r.ok or r.error == "no_cash") or not w.in_map(front):
				other += 1
			elif not land.is_empty() and land[at] >= w.width + w.height:
				fenced += 1
			elif not guide.is_empty() and guide[at] >= GUIDE_NONE:
				cut += 1
			elif gave_up or (not _long and (far.is_empty() or far[at] > MAX_WAY)):
				distant += 1
			else:
				other += 1
	return {"steep": steep, "distant": distant, "fenced": fenced, "cut": cut, "other": other, "wet": wet, "dry": dry}


## The pair of spots that the cheapest ways out pick, worked out by one search
## per gate over all of its spots. The plan for that pair when it works;
## {"ok": false, "none": true, "text", "spot"} when no spot of one gate has a
## way at all; else {} (the slower search over pairs goes on).
static func _reach_pair(park: Park, ride: Ride, station: int, spots: Array, cur: Dictionary, ctx: Dictionary) -> Dictionary:
	var names: PackedStringArray = PackedStringArray(["entrance", "exit"])
	var z: int = int(cur["z"])
	# Each order: the first gate's cheapest way on its own, then the other
	# gate's, keeping clear of it. A gate with no way from any spot ends it.
	for first: int in 2:
		var a: Dictionary = await _side_way(park, spots[first], first, z, _tiles_copy(ctx["doors"]), ctx)
		if _stopping():
			return {}
		if a.has("none"):
			var no_way: String = await _no_way_text(park, ride, station, names[first], ctx, "No way from any spot beside %s for its %s to a path that leads to the park gate. Lay a path nearer, or clear the way." % [ride.name, names[first]])
			if _stopping():
				return {}
			return {"ok": false, "none": true, "spot": _ride_spot(ride, station), "text": no_way}
		if a.is_empty():
			return {}
		var a_spot: Dictionary = a["spot"]
		var taken: Dictionary[Vector2i, bool] = _tiles_copy(ctx["doors"])
		taken[a_spot["tile"]] = true
		taken[a_spot["front"]] = true
		for t: Vector2i in a["tiles"]:
			taken[t] = true
		var others: Array = []
		for spot: Dictionary in spots[1 - first]:
			if _spots_fit(spot, a_spot):
				others.append(spot)
		# In the long try the other gate's way may end on the first one's path.
		var goals: Dictionary = _shared_goals(park, a, first) if _long and a.has("way") else {}
		var b: Dictionary = await _side_way(park, others, 1 - first, z, taken, ctx, goals)
		if _stopping():
			return {}
		if b.is_empty() or b.has("none"):
			continue
		var pair: Array = [a_spot, b["spot"]] if first == 0 else [b["spot"], a_spot]
		var r: Dictionary = await _try_spots(park, ride, station, pair[0], pair[1], cur, ctx)
		if _stopping():
			return {}
		if bool(r["ok"]):
			return r
	return {}


## The cheapest way out from any of one gate's spots, as one search:
## {"spot", "tiles"}; {"none": true} when no spot has one; {} when the search
## can't tell (its way runs back over its own gate's tile). A step that joins
## a path already wins at once. The way found is kept for _one_way.
static func _side_way(park: Park, spots: Array, side: int, z: int, taken: Dictionary[Vector2i, bool], ctx: Dictionary, goals: Dictionary = {}) -> Dictionary:
	if (ctx["far"] as PackedInt32Array).is_empty():
		return {"none": true}
	var roots: Array = []
	var from: Array = []
	for spot: Dictionary in spots:
		if taken.has(spot["tile"]) or taken.has(spot["front"]):
			continue
		if int(spot["score"]) < 0:
			return {"spot": spot, "tiles": [] as Array[Vector2i]}
		if int(spot["stuck"]) == 0:
			roots.append([spot["tile"], int(spot["dir"])])
			from.append(spot)
	if roots.is_empty():
		return {"none": true}
	var kind: int = PathNode.KIND_QUEUE if side == 0 else PathNode.KIND_PATH
	var levels: Dictionary[int, bool] = ctx["levels"]
	if not levels.is_empty() and not levels.has(z % 2):
		return {"none": true}
	var reuse: Dictionary = ctx["reuse"] if kind == PathNode.KIND_PATH else {}
	var far: PackedInt32Array = ctx["far"]
	if not goals.is_empty():
		far = await _goal_far_co(park, far, goals)
		if _stopping():
			return {}
	var found: Array = await _search_co(park, roots, z, null, taken, ctx["home"], ctx["loose"], far, ctx["shapes"], reuse, {}, goals)
	if _stopping():
		return {}
	if found.is_empty():
		return {"none": true}
	var k: int = int(found[1])
	if k < 0:
		return {}
	var spot: Dictionary = from[k]
	var o: Dictionary = {"kind": kind, "tail": null, "protect": [] as Array[Vector2i]}
	var info: Dictionary = _way_info(park, found[0], kind, null, o, ctx)
	if (info["tiles"] as Array).has(spot["tile"]):
		return {}
	if not goals.is_empty():
		# A way that ends on pieces still to be laid is not kept (_one_way).
		return {"spot": spot, "tiles": info["tiles"]}
	# Kept as if _one_way had found it, so the plan for this spot reuses it.
	var front: Vector2i = spot["front"]
	var key: String = "%d,%d,%d,%d,%d" % [front.x, front.y, int(spot["dir"]), kind, 0]
	var cache: Dictionary = ctx["ways"]
	var list: Array = cache.get(key, [])
	list.append([{}, info])
	cache[key] = list
	return {"spot": spot, "tiles": info["tiles"], "way": found[0], "kind": kind, "option": o}


## Whether two gate spots can stand together: apart, and neither on the
## other's step.
static func _spots_fit(a: Dictionary, b: Dictionary) -> bool:
	var at: Vector2i = a["tile"]
	var bt: Vector2i = b["tile"]
	var af: Vector2i = a["front"]
	var bf: Vector2i = b["front"]
	return at != bt and af != bf and af != bt and bf != at


## The ways for one pair of gate spots, with the gate commands and words.
static func _try_spots(park: Park, ride: Ride, station: int, a: Dictionary, b: Dictionary, cur: Dictionary, ctx: Dictionary) -> Dictionary:
	var g: Dictionary = {"entrance": a["tile"], "entrance_dir": int(a["dir"]), "exit": b["tile"], "exit_dir": int(b["dir"]),
		"z": int(cur["z"]), "cur_e": int(a["moves"]) == 0 and bool(a["placed"]), "cur_x": int(b["moves"]) == 0 and bool(b["placed"]),
		"gates": [] as Array[Dictionary], "gate_cost": int(a["cost"]) + int(b["cost"]), "note": _gate_words(a, b, cur)}
	for side: Dictionary in [a, b]:
		if side.has("command"):
			(g["gates"] as Array[Dictionary]).append(side["command"])
	return await _pair(park, ride, station, g, ctx)


## The pair of spots a search over even ground finds: one way from some spot
## of each gate, the two sharing no tile. [entrance spot, exit spot], or []
## when there is none.
static func _flow_gates(park: Park, ride: Ride, station: int, spots: Array, ctx: Dictionary) -> Array:
	var z: int = int(gates_of(ride, station)["z"])
	var groups: Array = []
	var sides: Array[int] = []
	var done: Array = [null, null]
	for s: int in 2:
		var fronts: Array[Vector2i] = []
		for spot: Dictionary in spots[s]:
			if int(spot["score"]) < 0 and done[s] == null:
				done[s] = spot
			# A step with no even way out within MAX_WAY steps gives no way
			# here either.
			if int(spot["stuck"]) == 0:
				fronts.append(spot["front"])
		if done[s] == null:
			if fronts.is_empty():
				return []
			groups.append(fronts)
			sides.append(s)
	var picked: Array = [done[0], done[1]]
	if not groups.is_empty():
		var ways: Array = await _flat_ways_co(park, groups, z, _tiles_copy(ctx["doors"]), ctx["home"], ctx["loose"], FLOW_MARGIN)
		if _stopping():
			return []
		if ways.is_empty():
			return []
		for k: int in sides.size():
			var start: Vector2i = Vector2i(int(ways[k][0][0]), int(ways[k][0][1]))
			var s: int = sides[k]
			for spot: Dictionary in spots[s]:
				if spot["front"] == start and (picked[1 - s] == null or _spots_fit(spot, picked[1 - s])):
					picked[s] = spot
					break
	if picked[0] == null or picked[1] == null or not _spots_fit(picked[0], picked[1]):
		return []
	return picked


## In words, what a pair of spots does to the gates.
static func _gate_words(a: Dictionary, b: Dictionary, cur: Dictionary) -> String:
	var new_e: bool = not bool(a["placed"])
	var new_x: bool = not bool(b["placed"])
	var out: PackedStringArray = PackedStringArray()
	if new_e and new_x:
		out.append("Places the entrance and the exit.")
	elif new_e:
		out.append("Places the entrance.")
	elif new_x:
		out.append("Places the exit.")
	for pair: Array in [[a, "entrance", "entrance_dir"], [b, "exit", "exit_dir"]]:
		var spot: Dictionary = pair[0]
		if bool(spot["placed"]) and int(spot["moves"]) > 0:
			var old_dir: int = int(cur[pair[2]])
			if int(spot["dir"]) == (old_dir + 2) % 4:
				out.append("Moves the %s to the other side." % pair[1])
			elif int(spot["dir"]) == old_dir:
				out.append("Moves the %s along the same side." % pair[1])
			else:
				out.append("Moves the %s round the corner." % pair[1])
	return " ".join(out)


## Every spot one gate may take beside the station: {"tile", "dir", "front"
## (its step), "moves" (1 when it moves a placed gate), "placed" (the gate
## stands somewhere now), "cost", "stuck" (1 when no even, clear way leads
## from its step to a path), "score" (steps of that way, -1 when its step
## already joins such a path), "command" (unless it stays put)}, best first.
## Spots whose step is off the map or holds a piece that must stay are left
## out.
static func _spots(park: Park, ride: Ride, station: int, which: String, cur: Dictionary, ctx: Dictionary) -> Array:
	var now: Vector2i = cur[which]
	var now_dir: int = int(cur[which + "_dir"])
	var placed: bool = now.x >= 0
	var z: int = int(cur["z"])
	var out: Array = []
	if placed:
		var stay: Dictionary = _spot(park, now, now_dir, z, ctx)
		if not stay.is_empty():
			stay["moves"] = 0
			stay["placed"] = true
			stay["cost"] = 0
			out.append(stay)
	var body: Array[Vector2i] = ride.body_tiles() if station == 0 or ride.track == null else ride.track.station_tiles(station)
	var seen: Dictionary[Vector3i, bool] = {}
	var more: Array = []
	for b: Vector2i in body:
		for d: int in 4:
			var t: Vector2i = b + World.DIRS[d]
			var key: Vector3i = Vector3i(t.x, t.y, d)
			if body.has(t) or seen.has(key) or (t == now and d == now_dir):
				continue
			seen[key] = true
			if (ctx["doors"] as Dictionary).has(t):
				continue
			var spot: Dictionary = _spot(park, t, d, z, ctx)
			if spot.is_empty():
				continue
			var command: Dictionary = RideArea.ride_gate(ride.id, which, t.x, t.y, d, station)
			var r: CommandResult = park.check(command)
			if not r.ok and r.error != "no_cash":
				continue
			spot["moves"] = 1 if placed else 0
			spot["placed"] = placed
			spot["cost"] = r.cost
			spot["command"] = command
			more.append(spot)
	more.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if int(x["stuck"]) != int(y["stuck"]):
			return int(x["stuck"]) < int(y["stuck"])
		if int(x["score"]) != int(y["score"]):
			return int(x["score"]) < int(y["score"])
		var xt: Vector2i = x["tile"]
		var yt: Vector2i = y["tile"]
		if xt.y != yt.y:
			return xt.y < yt.y
		if xt.x != yt.x:
			return xt.x < yt.x
		return int(x["dir"]) < int(y["dir"]))
	out.append_array(more)
	return out


## Whether the first piece of a way fits on a gate's step: flat at the gate's
## height or a ramp up from it or down to it, on land the park owns where the
## ground and the water allow it. A step on land that isn't the park's has no
## way out, however near a path is.
static func _front_takes_piece(park: Park, front: Vector2i, dir: int, z: int, ctx: Dictionary) -> bool:
	var loose: Dictionary[int, bool] = ctx["loose"]
	if _shape_cost(park, front, z, -1, loose) >= 0:
		return true
	if _shape_cost(park, front, z, dir, loose) >= 0:
		return true
	return z >= PathNode.SLOPE_RISE and _shape_cost(park, front, z - PathNode.SLOPE_RISE, (dir + 2) % 4, loose) >= 0


## One gate spot's step and how near a path it is, or {} when its step is
## off the map or holds something that must stay.
static func _spot(park: Park, t: Vector2i, d: int, z: int, ctx: Dictionary) -> Dictionary:
	var front: Vector2i = t + World.DIRS[d]
	if not park.world.in_map(front):
		return {}
	var spot: Dictionary = {"tile": t, "dir": d, "front": front, "stuck": 0, "score": 0}
	var n: PathNode = park.world.paths.node_at_edge(front, (d + 2) % 4, z)
	if n != null and n.kind == PathNode.KIND_PATH and _counts_home(n.id, ctx):
		spot["score"] = -1
		return spot
	if not _front_ok(park, front, d, z, ctx) or not _front_takes_piece(park, front, d, z, ctx):
		return {}
	# Steps to the nearest path worth joining, as the crow walks: a step
	# further than any way is laid is stuck.
	var far: PackedInt32Array = ctx["far"]
	spot["score"] = far[front.y * park.world.width + front.x] if not far.is_empty() else 0
	if int(spot["score"]) > _way_cap(park):
		spot["stuck"] = 1
	return spot


## The last try, when the two ways found one by one block each other: two
## ways that never share a tile, flat at the gates' height, found together
## (a max flow over the tiles, each tile used once). Covers every layout where
## such a pair exists within FLOW_MARGIN tiles of the gates. Returns the same
## shape as the pair in _pair, or [] when there is none.
static func _flow_pair(park: Park, sides: Array, done: Array[bool], fronts: Array[Vector2i], dirs: PackedInt32Array, z: int, base: Dictionary[Vector2i, bool], ctx: Dictionary) -> Array:
	var need: Array[int] = []
	for s: int in 2:
		if done[s]:
			continue
		var fresh: bool = false
		for o: Dictionary in sides[s]:
			if o["tail"] == null:
				fresh = true
		if not fresh:
			return []
		need.append(s)
	var groups: Array = []
	for s: int in need:
		groups.append([fronts[s]] as Array[Vector2i])
	var taken: Dictionary[Vector2i, bool] = _tiles_copy(base)
	for s: int in 2:
		if done[s]:
			taken[fronts[s]] = true
	var paths: Array = await _flat_ways_co(park, groups, z, taken, ctx["home"], ctx["loose"], FLOW_MARGIN)
	if _stopping():
		return []
	if paths.is_empty():
		return []
	var out: Array = []
	for k: int in need.size():
		var s: int = need[k]
		var o: Dictionary = {}
		for opt: Dictionary in sides[s]:
			if opt["tail"] == null:
				o = opt
		var kind: int = PathNode.KIND_QUEUE if s == 0 else PathNode.KIND_PATH
		out.append([s, _way_info(park, paths[k], kind, null, o, ctx)])
	return out


## Ways that share no tile, one for each group of starts, from one of the
## group's starts to a path that leads home. All flat at height z, through
## tiles free at that height or holding loose pieces, within margin tiles of
## the starts. Each way is pieces [x, y, z, slope] from its start, ending with
## the path it joins. [] when the groups cannot all get out at once. Pure.
static func flat_ways(park: Park, groups: Array, z: int, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool], margin: int) -> Array:
	var box: Slicer = _sync_box()
	_flat_ways_box(box, park, groups, z, taken, home, loose, margin)
	var got: Dictionary = _sync_done(box)
	return got["v"]


static func _flat_ways_box(box: Slicer, park: Park, groups: Array, z: int, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool], margin: int) -> void:
	box.result = {"v": await _flat_ways_co(park, groups, z, taken, home, loose, margin)}
	if _stopping():
		return
	box.done = true


## flat_ways, a slice at a time (see _pause).
static func _flat_ways_co(park: Park, groups: Array, z: int, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool], margin: int) -> Array:
	var w: World = park.world
	var starts: Dictionary[Vector2i, bool] = {}
	for group: Array in groups:
		for s: Vector2i in group:
			starts[s] = true
	if starts.is_empty():
		return []
	var first: Vector2i = starts.keys()[0]
	var lo: Vector2i = first
	var hi: Vector2i = first
	for s: Vector2i in starts:
		lo = Vector2i(mini(lo.x, s.x), mini(lo.y, s.y))
		hi = Vector2i(maxi(hi.x, s.x), maxi(hi.y, s.y))
	lo = Vector2i(maxi(0, lo.x - margin), maxi(0, lo.y - margin))
	hi = Vector2i(mini(w.width - 1, hi.x + margin), mini(w.height - 1, hi.y + margin))
	# No path worth joining near: nothing to look for.
	var any: bool = false
	for id: int in w.paths.ids:
		var m: PathNode = w.paths.node(id)
		if m.kind == PathNode.KIND_PATH and (home.is_empty() or home.has(id)) and m.tile.x >= lo.x - 1 and m.tile.x <= hi.x + 1 and m.tile.y >= lo.y - 1 and m.tile.y <= hi.y + 1:
			any = true
			break
	if not any:
		return []
	var bw: int = hi.x - lo.x + 1
	var bh: int = hi.y - lo.y + 1
	var cells: int = bw * bh
	var usable: PackedByteArray = PackedByteArray()
	usable.resize(cells)
	var goal: PackedInt32Array = PackedInt32Array()
	goal.resize(cells)
	goal.fill(0)
	var edges: bool = w.has_edge_pieces()
	var top: int = z + PathNode.CLEARANCE
	for c: int in cells:
		if c & SLICE_CELLS == SLICE_CELLS:
			await _pause()
			if _stopping():
				return []
		var t: Vector2i = Vector2i(lo.x + c % bw, lo.y + c / bw)
		if (taken.has(t) and not starts.has(t)) or not _flat_fits(park, t, z, loose):
			continue
		# This way goes round walls: a tile a wall cuts from a path piece
		# there is not used.
		if edges and not walls_beside(park, t, z, top).is_empty():
			continue
		usable[c] = 1
		for d: int in 4:
			var n: PathNode = w.paths.node_at_edge(t + World.DIRS[d], (d + 2) % 4, z)
			if n != null and n.kind == PathNode.KIND_PATH and (home.is_empty() or home.has(n.id)):
				goal[c] = n.id
				break
	# Nodes: 0 source, 1 sink, then one per group, then a cell's way in and
	# its way out.
	var base: int = 2 + groups.size()
	var head: PackedInt32Array = PackedInt32Array()
	head.resize(base + 2 * cells)
	head.fill(-1)
	var to: PackedInt32Array = PackedInt32Array()
	var cap: PackedInt32Array = PackedInt32Array()
	var nxt: PackedInt32Array = PackedInt32Array()
	for k: int in groups.size():
		_edge_add(head, to, cap, nxt, 0, 2 + k)
		for s: Vector2i in groups[k]:
			var c: int = (s.y - lo.y) * bw + (s.x - lo.x)
			if usable[c] == 1:
				_edge_add(head, to, cap, nxt, 2 + k, base + 2 * c)
	for c: int in cells:
		if c & SLICE_CELLS == SLICE_CELLS:
			await _pause()
			if _stopping():
				return []
		if usable[c] == 0:
			continue
		_edge_add(head, to, cap, nxt, base + 2 * c, base + 2 * c + 1)
		if goal[c] != 0:
			_edge_add(head, to, cap, nxt, base + 2 * c + 1, 1)
		var cx: int = c % bw
		var cy: int = c / bw
		for d: int in 4:
			var nx: int = cx + World.DIRS[d].x
			var ny: int = cy + World.DIRS[d].y
			if nx < 0 or ny < 0 or nx >= bw or ny >= bh:
				continue
			var m: int = ny * bw + nx
			if usable[m] == 1 and not (edges and WorldArea.wall_between(park, Vector2i(lo.x + cx, lo.y + cy), d, z, top) != 0):
				_edge_add(head, to, cap, nxt, base + 2 * c + 1, base + 2 * m)
	var flow: int = 0
	var count: int = head.size()
	while flow < groups.size():
		var back: PackedInt32Array = PackedInt32Array()
		back.resize(count)
		back.fill(-1)
		back[0] = -2
		var queue: PackedInt32Array = PackedInt32Array([0])
		var at: int = 0
		while at < queue.size() and back[1] == -1:
			if at & SLICE_NODES == SLICE_NODES:
				await _pause()
				if _stopping():
					return []
			var u: int = queue[at]
			at += 1
			var e: int = head[u]
			while e >= 0:
				if cap[e] > 0 and back[to[e]] == -1:
					back[to[e]] = e
					queue.append(to[e])
				e = nxt[e]
		if back[1] == -1:
			return []
		var v: int = 1
		while v != 0:
			var e: int = back[v]
			cap[e] -= 1
			cap[e ^ 1] += 1
			v = to[e ^ 1]
		flow += 1
	# Read each way off the flow, group by group.
	var out: Array = []
	for k: int in groups.size():
		var c: int = -1
		var e: int = head[2 + k]
		while e >= 0:
			if e % 2 == 0 and cap[e] == 0 and to[e] >= base:
				c = (to[e] - base) / 2
				break
			e = nxt[e]
		if c < 0:
			return []
		var way: Array = []
		var guard: int = 0
		while guard < cells:
			guard += 1
			way.append([lo.x + c % bw, lo.y + c / bw, z, -1])
			var f: int = head[base + 2 * c + 1]
			var next_cell: int = -1
			var ends: bool = false
			while f >= 0:
				if f % 2 == 0 and cap[f] == 0:
					if to[f] == 1:
						ends = true
					else:
						next_cell = (to[f] - base) / 2
					cap[f] = -1
					break
				f = nxt[f]
			if ends:
				var n: PathNode = w.paths.node(goal[c])
				way.append([n.tile.x, n.tile.y, n.z, n.slope])
				break
			if next_cell < 0:
				return []
			c = next_cell
		out.append(way)
	return out


static func _edge_add(head: PackedInt32Array, to: PackedInt32Array, cap: PackedInt32Array, nxt: PackedInt32Array, a: int, b: int) -> void:
	to.append(b)
	cap.append(1)
	nxt.append(head[a])
	head[a] = to.size() - 1
	to.append(a)
	cap.append(0)
	nxt.append(head[b])
	head[b] = to.size() - 1


## Whether a flat piece at height z fits on a tile: the ground allows it, it
## stands no higher above the ground than a way may climb, and nothing stands
## there but loose pieces.
static func _flat_fits(park: Park, t: Vector2i, z: int, loose: Dictionary[int, bool]) -> bool:
	var w: World = park.world
	# Most tiles are owned, dry, flat ground right at deck height.
	if w.in_map(t) and w.is_owned(t) and w.tile_low(t) == z and w.tile_top(t) == z and not w.is_water(t):
		return not w.has_elements(t) or not _blocked(park, t, z, z + PathNode.CLEARANCE, loose)
	if WorldArea.ground_error(park.world, t, z, -1) != "":
		return false
	if park.world.deck_elevation(t, z, -1) > MAX_LIFT:
		return false
	return not _blocked(park, t, z, z + PathNode.CLEARANCE, loose)


## Whether something that must stay stands in a box on a tile. One loose
## piece there does not count: the plan takes it up first.
static func _blocked(park: Park, t: Vector2i, z: int, top: int, loose: Dictionary[int, bool]) -> bool:
	return _passable(park, t, z, top, loose) < 0


## What stands in a box on a tile, for a way: -1 when something that must
## stay is there, 1 when one of the map's own trees or plants is there and
## would give way, 0 when it is clear (a loose piece the plan takes up first
## does not count). element_blocker() skips one element at a time, so two
## things that could go on one tile count as staying. Pure.
static func _passable(park: Park, t: Vector2i, z: int, top: int, loose: Dictionary[int, bool]) -> int:
	var b: Dictionary = park.world.element_blocker(t, z, top)
	if b.is_empty():
		return 0
	var kind: int = int(b.get("kind", -1))
	var id: int = int(b.get("id", 0))
	var tree: bool = TreeClearing.clears(park, kind, id)
	if not tree and (kind != World.EL_PATH or not loose.has(id)):
		return -1
	var again: Dictionary = park.world.element_blocker(t, z, top, kind, id)
	if again.is_empty():
		return 1 if tree else 0
	# A second thing: it may go too only when it is a tree or a loose piece
	# and nothing but the first stands there besides.
	var kind2: int = int(again.get("kind", -1))
	var id2: int = int(again.get("id", 0))
	var tree2: bool = TreeClearing.clears(park, kind2, id2)
	if not tree2 and (kind2 != World.EL_PATH or not loose.has(id2)):
		return -1
	var third: Dictionary = park.world.element_blocker(t, z, top, kind2, id2)
	if third.is_empty() or int(third.get("kind", -1)) != kind or int(third.get("id", 0)) != id:
		return -1
	return 1 if tree or tree2 else 0


## Whether a queue piece, or a path right at the entrance, leads to the gate,
## as the simulation judges it.
static func _leads_home(park: Park, id: int) -> bool:
	if park.rides.leads_to_gate(park, id):
		return true
	var n: PathNode = _path_beside(park, id)
	return n != null and park.rides.leads_to_gate(park, n.id)


## The ordinary path a queue piece is linked to, or the piece itself when it
## is a path. Null for none.
static func _path_beside(park: Park, id: int) -> PathNode:
	var n: PathNode = park.world.paths.node(id)
	if n == null or n.kind == PathNode.KIND_PATH:
		return n
	for dir: int in 4:
		var m: PathNode = park.world.paths.node(n.links[dir])
		if m != null and m.kind == PathNode.KIND_PATH:
			return m
	return null


## The tiles right in front of every other ride's entrance and exit. A way laid
## over them would shut that ride in.
static func _door_steps(park: Park, but: Ride, but_station: int = 0) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		# Every station of every ride, but the one being joined.
		for s: int in station_count(r):
			if r == but and s == but_station:
				continue
			var g: Dictionary = gates_of(r, s)
			if (g["entrance"] as Vector2i).x >= 0:
				out[(g["entrance"] as Vector2i) + World.DIRS[int(g["entrance_dir"])]] = true
			if (g["exit"] as Vector2i).x >= 0:
				out[(g["exit"] as Vector2i) + World.DIRS[int(g["exit_dir"])]] = true
	return out


## The cheapest line of pieces from a gate, or from the end of the line that
## is already there, to a path that leads home. It follows the ground, and
## bridges or ramps where the ground does not allow it. The path it joins is
## the last piece, so building it as one stroke links it. Empty when none.
static func _way(park: Park, gate: Vector2i, dir: int, z: int, tail: PathNode, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool] = {}, far_given: PackedInt32Array = PackedInt32Array(), shapes: Dictionary = {}, reuse: Dictionary = {}, hits: Dictionary = {}) -> Array:
	var search: WaySearch = _way_search(park, gate, dir, z, tail, taken, home, loose, far_given, shapes, reuse, hits)
	search.run(-1)
	return search.way()


## _way, a slice at a time (see _pause).
static func _way_co(park: Park, gate: Vector2i, dir: int, z: int, tail: PathNode, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool] = {}, far_given: PackedInt32Array = PackedInt32Array(), shapes: Dictionary = {}, reuse: Dictionary = {}, hits: Dictionary = {}, goals: Dictionary = {}) -> Array:
	var search: WaySearch = _way_search(park, gate, dir, z, tail, taken, home, loose, far_given, shapes, reuse, hits, goals)
	while not search.run(_slice_left()):
		await _pause()
		if _stopping():
			return []
	return search.way()


## _way as a search to step: WaySearch.run(budget_us) goes on a little at a time
## and ends with the way _way returns (_way is this, run to its end).
static func _way_search(park: Park, gate: Vector2i, dir: int, z: int, tail: PathNode, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool] = {}, far_given: PackedInt32Array = PackedInt32Array(), shapes: Dictionary = {}, reuse: Dictionary = {}, hits: Dictionary = {}, goals: Dictionary = {}) -> WaySearch:
	# With no park gate every path counts, so the steps given would lead back
	# to the piece carried on from. Only then are they worked out again.
	var given: bool = not far_given.is_empty() and (not home.is_empty() or tail == null)
	var far: PackedInt32Array = far_given if given else _distances(park, home, tail)
	var search: WaySearch = WaySearch.new(park, [[gate, dir]] if tail == null else [], z, tail, taken, home, loose, far, shapes, reuse, hits)
	search.goals = goals
	if not goals.is_empty() or not given:
		search.guide = PackedInt32Array()
	if far.is_empty():
		search.done = true
	else:
		search.start()
	return search


## The search behind _way, from several gates at once: the cheapest way from
## any of them. roots: [gate tile, dir] each, or empty to carry on from tail.
## [way, index of the root it starts from (-1 for tail)], or [] when none.
static func _search(park: Park, roots: Array, z: int, tail: PathNode, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool], far: PackedInt32Array, shapes: Dictionary, reuse: Dictionary, hits: Dictionary) -> Array:
	var search: WaySearch = WaySearch.new(park, roots, z, tail, taken, home, loose, far, shapes, reuse, hits)
	search.start()
	search.run(-1)
	return search.result


## _search, a slice at a time (see _pause).
static func _search_co(park: Park, roots: Array, z: int, tail: PathNode, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool], far: PackedInt32Array, shapes: Dictionary, reuse: Dictionary, hits: Dictionary, goals: Dictionary = {}) -> Array:
	var search: WaySearch = WaySearch.new(park, roots, z, tail, taken, home, loose, far, shapes, reuse, hits)
	search.goals = goals
	if not goals.is_empty():
		search.guide = PackedInt32Array()
	search.start()
	while not search.run(_slice_left()):
		await _pause()
		if _stopping():
			return []
	return search.result


## The search of _search, in steps. start() puts the first pieces in the
## frontier; run(budget_us) looks at pieces until the search has its answer or
## budget_us microseconds are used (at least one piece a call; a negative budget
## goes on to the end). Where a call stops makes no difference: the way is the
## one a single call to the end gives, piece for piece. Once done, result is
## [way, index of the root it starts from], or [] when there is none.
## A search under way reads the park, taken, home and far as they were: drop it
## when the tile, turn, height or paths change.
class WaySearch:
	extends RefCounted
	var done: bool = false
	var result: Array = []
	## How many times run() was called (for tests).
	var runs: int = 0
	var _park: Park
	var _roots: Array
	var _z: int
	var _tail: PathNode
	var _taken: Dictionary[Vector2i, bool]
	var _home: Dictionary[int, bool]
	var _loose: Dictionary[int, bool]
	var _far: PackedInt32Array
	var _shapes: Dictionary
	var _reuse: Dictionary
	var _hits: Dictionary
	var _front: Frontier = Frontier.new()
	## The longest way and the most pieces (RideLink._way_cap, _try_cap).
	var _cap: int = MAX_WAY
	var _tries: int = MAX_TRIES
	## Pieces of a way planned before this one, which this way may end on:
	## tile to [z, slope]. Empty for none.
	var goals: Dictionary = {}
	## The long try's guess of the cost still to go from each tile
	## (RideLink._guide_now), or empty for the guess from the steps in far.
	var guide: PackedInt32Array = PackedInt32Array()

	func _init(park: Park, roots: Array, z: int, tail: PathNode, taken: Dictionary[Vector2i, bool], home: Dictionary[int, bool], loose: Dictionary[int, bool], far: PackedInt32Array, shapes: Dictionary, reuse: Dictionary, hits: Dictionary) -> void:
		_cap = RideLink._way_cap(park)
		_tries = RideLink._try_cap()
		guide = RideLink._guide_now(park) if RideLink._long else PackedInt32Array()
		_park = park
		_roots = roots
		_z = z
		_tail = tail
		_taken = taken
		_home = home
		_loose = loose
		_far = far
		_shapes = shapes
		_reuse = reuse
		_hits = hits

	## The way found, or [] (result without the root index).
	func way() -> Array:
		return result[0] if not result.is_empty() else []

	func start() -> void:
		var w: int = _park.world.width
		if _tail == null:
			for r: Array in _roots:
				RideLink._try_tile(_park, (r[0] as Vector2i) + World.DIRS[int(r[1])], int(r[1]), _z, -1, 0, 0, _front, _taken, _far, _loose, _shapes, _reuse, _hits, _cap, guide)
		else:
			_front.add(0, _tail.tile.x, _tail.tile.y, _tail.z, _tail.slope, -1, -1, 0, 0, RideLink._key(w, _tail.tile.x, _tail.tile.y, _tail.z, _tail.slope))

	## True once the search is over (done). False: call again.
	func run(budget_us: int) -> bool:
		if done:
			return true
		runs += 1
		var started: int = Time.get_ticks_usec() if budget_us >= 0 else 0
		var first: bool = true
		var park: Park = _park
		var roots: Array = _roots
		var tail: PathNode = _tail
		var taken: Dictionary[Vector2i, bool] = _taken
		var home: Dictionary[int, bool] = _home
		var loose: Dictionary[int, bool] = _loose
		var far: PackedInt32Array = _far
		var shapes: Dictionary = _shapes
		var reuse: Dictionary = _reuse
		var hits: Dictionary = _hits
		var f: Frontier = _front
		var w: int = park.world.width
		while f.open() and f.cost.size() < _tries:
			if budget_us >= 0:
				if not first and Time.get_ticks_usec() - started >= budget_us:
					return false
				first = false
			var at: int = f.pop()
			var tile: Vector2i = Vector2i(f.x[at], f.y[at])
			var pz: int = f.z[at]
			var slope: int = f.slope[at]
			var walked: int = f.dir[at]
			var cost: int = f.cost[at]
			if cost > f.best[RideLink._key(w, tile.x, tile.y, pz, slope)]:
				continue
			for d: int in 4:
				var h: int = RideLink._edge(pz, slope, d)
				if h < 0 or (walked >= 0 and d == (walked + 2) % 4):
					continue
				var next: Vector2i = tile + World.DIRS[d]
				var goal: PathNode = park.world.paths.node_at_edge(next, (d + 2) % 4, h)
				var planned: Array = goals.get(next, [])
				if not planned.is_empty() and RideLink._edge(int(planned[0]), int(planned[1]), (d + 2) % 4) != h:
					planned = []
				var at_home: bool = goal != null and goal.kind == PathNode.KIND_PATH and goal != tail and (home.has(goal.id) or home.is_empty())
				if at_home or not planned.is_empty():
					var out: Array = [[goal.tile.x, goal.tile.y, goal.z, goal.slope]] if at_home else [[next.x, next.y, int(planned[0]), int(planned[1])]]
					var back: int = at
					var root: int = at
					while back >= 0:
						out.append([f.x[back], f.y[back], f.z[back], f.slope[back]])
						root = back
						back = f.parent[back]
					out.reverse()
					# The root piece stands on a gate's step, walked in its dir.
					var from: int = -1
					for k: int in roots.size():
						var r: Array = roots[k]
						if tail == null and (r[0] as Vector2i) + World.DIRS[int(r[1])] == Vector2i(f.x[root], f.y[root]) and int(r[1]) == f.dir[root]:
							from = k
							break
					result = [out, from]
					done = true
					return true
				if f.steps[at] < _cap:
					var turn: int = TURN_COST if walked >= 0 and d != walked else 0
					RideLink._try_tile(park, next, d, h, at, cost + turn, f.steps[at], f, taken, far, loose, shapes, reuse, hits, _cap, guide)
		if RideLink._long and f.cost.size() >= _tries:
			# Gave up for the pieces it may try: the way is too far for it.
			_shapes["far"] = true
		result = []
		done = true
		return true


## A key for a tile, a height and a shape, for the maps of one search.
static func _key(w: int, x: int, y: int, z: int, slope: int) -> int:
	return ((y * w + x) * 128 + z) * 8 + slope + 1


## The open pieces of one search in packed lists, a heap over them, and the
## cheapest price found for each tile, height and shape (keys from _key).
class Frontier:
	extends RefCounted
	var cost: PackedInt32Array = PackedInt32Array()
	var x: PackedInt32Array = PackedInt32Array()
	var y: PackedInt32Array = PackedInt32Array()
	var z: PackedInt32Array = PackedInt32Array()
	var slope: PackedInt32Array = PackedInt32Array()
	var dir: PackedInt32Array = PackedInt32Array()
	var parent: PackedInt32Array = PackedInt32Array()
	var steps: PackedInt32Array = PackedInt32Array()
	var best: Dictionary[int, int] = {}
	var _heap: PackedInt64Array = PackedInt64Array()

	func open() -> bool:
		return not _heap.is_empty()

	## A new open piece; order is its place in the heap, lowest first.
	func add(c: int, px: int, py: int, pz: int, ps: int, d: int, from: int, n: int, order: int, key: int) -> void:
		best[key] = c
		cost.append(c)
		x.append(px)
		y.append(py)
		z.append(pz)
		slope.append(ps)
		dir.append(d)
		parent.append(from)
		steps.append(n)
		_heap.append(order * 16777216 + cost.size() - 1)
		var i: int = _heap.size() - 1
		while i > 0:
			var up: int = (i - 1) >> 1
			if _heap[up] <= _heap[i]:
				break
			var t: int = _heap[up]
			_heap[up] = _heap[i]
			_heap[i] = t
			i = up

	## Takes the lowest open piece off the heap. Its index.
	func pop() -> int:
		var out: int = _heap[0]
		var last: int = _heap[_heap.size() - 1]
		_heap.resize(_heap.size() - 1)
		var n: int = _heap.size()
		if n > 0:
			_heap[0] = last
			var i: int = 0
			while true:
				var a: int = i * 2 + 1
				if a >= n:
					break
				if a + 1 < n and _heap[a + 1] < _heap[a]:
					a += 1
				if _heap[i] <= _heap[a]:
					break
				var t: int = _heap[a]
				_heap[a] = _heap[i]
				_heap[i] = t
				i = a
		return out & 16777215


## Steps from every tile to the nearest path worth joining, as if nothing stood
## in the way. It steers the search toward a path, so a long way over open
## ground is found as fast as a short one. Empty when there is no such path.
static func _distances(park: Park, home: Dictionary[int, bool], tail: PathNode) -> PackedInt32Array:
	var w: int = park.world.width
	var h: int = park.world.height
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(w * h)
	out.fill(w + h)
	var any: bool = false
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n.kind == PathNode.KIND_PATH and n != tail and (home.is_empty() or home.has(id)):
			out[n.tile.y * w + n.tile.x] = 0
			any = true
	if not any:
		return PackedInt32Array()
	for y: int in h:
		var row: int = y * w
		var v: int = out[row]
		if y > 0:
			v = mini(v, out[row - w] + 1)
		out[row] = v
		for i: int in range(row + 1, row + w):
			v = mini(v + 1, out[i])
			if y > 0:
				v = mini(v, out[i - w] + 1)
			out[i] = v
	for y: int in range(h - 1, -1, -1):
		var row: int = y * w
		var v: int = out[row + w - 1]
		if y < h - 1:
			v = mini(v, out[row + w - 1 + w] + 1)
		out[row + w - 1] = v
		for i: int in range(row + w - 2, row - 1, -1):
			v = mini(v + 1, out[i])
			if y < h - 1:
				v = mini(v, out[i + w] + 1)
			out[i] = v
	return out


static func _try_tile(park: Park, t: Vector2i, d: int, h: int, parent: int, cost: int, steps: int, f: Frontier, taken: Dictionary[Vector2i, bool], far: PackedInt32Array, loose: Dictionary[int, bool], shapes: Dictionary, reuse: Dictionary, hits: Dictionary, cap: int = MAX_WAY, guide: PackedInt32Array = PackedInt32Array()) -> void:
	if taken.has(t):
		hits[t] = true
		return
	var w: World = park.world
	if t.x < 0 or t.y < 0 or t.x >= w.width or t.y >= w.height:
		return
	var left: int = far[t.y * w.width + t.x]
	if steps + left > cap + 1:
		return
	var level: bool = false
	var edges: bool = w.has_edge_pieces()
	for shape: int in 3:
		var z: int = h if shape < 2 else h - PathNode.SLOPE_RISE
		var slope: int = -1 if shape == 0 else (d if shape == 1 else (d + 2) % 4)
		var key: int = _key(w.width, t.x, t.y, z, slope)
		var extra: int = -1
		var kept: bool = reuse.has(key)
		if kept:
			# A loose path piece of this very shape is kept as it is.
			extra = 0
		elif shapes.has(key):
			extra = int(shapes[key])
		else:
			extra = _shape_cost(park, t, z, slope, loose)
			if extra >= 0 and edges:
				extra = _with_walls(park, t, z, slope, extra, shapes)
			shapes[key] = extra
		if shape == 0:
			level = extra == 0
		elif level and _flat_ahead(park, t + World.DIRS[d], h, taken, loose, shapes):
			# On level ground a ramp starts only where the flat way ahead is
			# blocked: anywhere else it can start a step later for the same
			# price, and leaving it out keeps the search small.
			continue
		if extra < 0:
			continue
		var total: int = cost + (REUSE_COST if kept else STEP_COST) + (RAMP_COST if shape > 0 else 0) + extra
		if edges and parent >= 0 and not kept:
			# A wall on the edge between this piece and the one before it.
			var wall: int = WorldArea.wall_between(park, t, (d + 2) % 4, z, z + (PathNode.SLOPE_RISE if slope >= 0 else 0) + PathNode.CLEARANCE)
			if wall != 0:
				var price: int = _wall_price(park, wall, shapes)
				if price < 0:
					continue
				total += price
		if f.best.has(key) and f.best[key] <= total:
			continue
		# The steps still to go weigh half again as much as the price so far:
		# the search heads for the path and looks round far less, for a way
		# that is seldom dearer. Among pieces that promise the same, the one
		# furthest along goes first, so open ground is crossed in a line.
		@warning_ignore("integer_division")
		var ahead: int = maxi(0, left - 1) * STEP_COST * 3 / 2
		if not guide.is_empty():
			# The long try: the least the way can still cost from this tile
			# (_guide_co). Never more than it does, so the first way found
			# is the cheapest.
			ahead = guide[t.y * w.width + t.x]
		f.add(total, t.x, t.y, z, slope, d, parent, steps + 1, (total + ahead) * 64 + 63 - mini(steps + 1, 63), key)


## A shape's extra price with the walls beside it added: each wall that would
## cut it from a path piece already there costs WALL_COST a piece taken down,
## and a wall that can't come down shuts the shape (-1).
static func _with_walls(park: Park, t: Vector2i, z: int, slope: int, extra: int, shapes: Dictionary) -> int:
	var top: int = z + (PathNode.SLOPE_RISE if slope >= 0 else 0) + PathNode.CLEARANCE
	for id: int in walls_beside(park, t, z, top):
		var price: int = _wall_price(park, id, shapes)
		if price < 0:
			return -1
		extra += price
	return extra


## Whether a flat piece at height h fits on a tile, from the shapes worked
## out so far.
static func _flat_ahead(park: Park, t: Vector2i, h: int, taken: Dictionary[Vector2i, bool], loose: Dictionary[int, bool], shapes: Dictionary) -> bool:
	if taken.has(t) or not park.world.in_map(t):
		return false
	var key: int = _key(park.world.width, t.x, t.y, h, -1)
	if not shapes.has(key):
		shapes[key] = _shape_cost(park, t, h, -1, loose)
	return int(shapes[key]) >= 0


## What a piece of this shape costs on a tile beyond a plain step: climbing
## above the ground and tunnelling. -1 when it cannot go there. Pure.
static func _shape_cost(park: Park, t: Vector2i, z: int, slope: int, loose: Dictionary[int, bool]) -> int:
	var w: World = park.world
	if t.x < 0 or t.y < 0 or t.x >= w.width or t.y >= w.height:
		return -1
	var i: int = t.y * w.width + t.x
	if w.owned[i] != 1:
		return -1
	var rise: int = PathNode.SLOPE_RISE if slope >= 0 else 0
	var top: int = z + rise + PathNode.CLEARANCE
	if z < 0 or z + rise > World.MAX_HEIGHT:
		return -1
	# The ground from the four corners alone, by the same rules as
	# WorldArea.ground_error, World.deck_elevation and Underground.is_tunnel.
	var cw: int = w.width + 1
	var nw: int = w.corners[t.y * cw + t.x]
	var ne: int = w.corners[t.y * cw + t.x + 1]
	var sw: int = w.corners[(t.y + 1) * cw + t.x]
	var se: int = w.corners[(t.y + 1) * cw + t.x + 1]
	var low: int = mini(mini(nw, ne), mini(sw, se))
	var clears: bool = true
	if slope < 0:
		clears = maxi(maxi(nw, ne), maxi(sw, se)) <= z
	else:
		# The corners on the edge the ramp climbs to stay under its top, the
		# two on the edge it starts from under z.
		var up: Vector2i = Vector2i(nw, ne) if slope == 0 else (Vector2i(ne, se) if slope == 1 else (Vector2i(sw, se) if slope == 2 else Vector2i(nw, sw)))
		var down: Vector2i = Vector2i(sw, se) if slope == 0 else (Vector2i(nw, sw) if slope == 1 else (Vector2i(nw, ne) if slope == 2 else Vector2i(ne, se)))
		clears = maxi(up.x, up.y) <= z + PathNode.SLOPE_RISE and maxi(down.x, down.y) <= z
	if w.water[i] > low and z < w.water[i] + 1:
		# Under a lake only in a tunnel wholly under its bed.
		if not w.underground or clears or top > low:
			return -1
	if not clears and not w.underground:
		return -1
	@warning_ignore("integer_division")
	var lift: int = maxi(0, (4 * z + 2 * rise - (nw + ne + sw + se)) / 4)
	if lift > MAX_LIFT:
		return -1
	var trees: int = _passable(park, t, z, top, loose) if w.has_elements(t) else 0
	if trees < 0:
		return -1
	return lift * LIFT_COST + (0 if clears else TUNNEL_COST) + trees * TREE_COST


## Height of a piece's edge, or -1 where it cannot join (PathNode.edge_height).
static func _edge(z: int, slope: int, dir: int) -> int:
	if slope < 0 or dir == (slope + 2) % 4:
		return z
	return z + PathNode.SLOPE_RISE if dir == slope else -1


# Finger strokes ---------------------------------------------------------------


## The ride whose entrance a queue stroke is about: the one asked for, else the
## nearest one within reach of either end of the stroke that has no queue
## joined yet. 0 for none.
static func ride_for_stroke(park: Park, stroke: Array[Vector2i], asked: int, reach: int) -> int:
	if stroke.is_empty():
		return 0
	var best: int = 0
	var best_d: int = reach + 1
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.entrance.x < 0 or (asked != 0 and id != asked):
			continue
		# A ride with some queue already: its front step is taken, so the
		# stroke goes on from wherever the finger starts. A plain path at the
		# door can still become a queue.
		var door: Dictionary = door_for_stroke(park, r, stroke)
		if door.is_empty():
			continue
		var d: int = mini(_near_door(r, door, stroke[0]), _near_door(r, door, stroke[stroke.size() - 1]))
		if d < best_d:
			best_d = d
			best = id
	return best


## Tiles from a point to the ride's front step, or 0 on its entrance or body.
static func _near(r: Ride, t: Vector2i) -> int:
	if t == r.entrance or GateTool.footprint(r).has(t):
		return 0
	return steps(t, r.entrance + World.DIRS[r.entrance_dir])


## The same for one station's door (gates_of).
static func _near_door(r: Ride, door: Dictionary, t: Vector2i) -> int:
	var gate: Vector2i = door["entrance"]
	if t == gate or (r.track == null and GateTool.footprint(r).has(t)):
		return 0
	return steps(t, gate + World.DIRS[int(door["entrance_dir"])])


## The station door a queue stroke is about (gates_of, with "station"): of
## the stations with an entrance and no queue yet, the one whose front step
## is nearest an end of the stroke. A ride with one station has one door.
## Empty when every door has its queue. Pure.
static func door_for_stroke(park: Park, r: Ride, stroke: Array[Vector2i]) -> Dictionary:
	var best: Dictionary = {}
	var best_d: int = 1 << 30
	for s: int in station_count(r):
		var g: Dictionary = gates_of(r, s)
		if (g["entrance"] as Vector2i).x < 0:
			continue
		# A door with some queue already: its front step is taken, so the
		# stroke goes on from wherever the finger starts. A plain path at the
		# door can still become a queue.
		if not (park.rides.find_links(park, r, s)["queue"] as PackedInt32Array).is_empty():
			continue
		var d: int = 1 << 30
		if not stroke.is_empty():
			d = mini(_near_door(r, g, stroke[0]), _near_door(r, g, stroke[stroke.size() - 1]))
		if d < best_d:
			best_d = d
			best = g
			best["station"] = s
	return best


static func steps(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## A queue stroke made whole: it starts right in front of the ride's entrance,
## leaves out the ride itself, and ends on the path it reaches or nearly
## reaches. The finger does not have to be exact.
static func snap_queue(park: Park, stroke: Array[Vector2i], ride_id: int, reach: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = stroke.duplicate()
	var ride: Ride = park.rides.ride(ride_id)
	var door: Dictionary = door_for_stroke(park, ride, stroke) if ride != null else {}
	if not door.is_empty():
		var front: Vector2i = (door["entrance"] as Vector2i) + World.DIRS[int(door["entrance_dir"])]
		if _near_door(ride, door, out[out.size() - 1]) < _near_door(ride, door, out[0]):
			out.reverse()
		var at: int = out.find(front)
		if at >= 0:
			out = out.slice(at)
		else:
			while out.size() > 1 and _solid(park, out[0]):
				out.remove_at(0)
			if not _solid(park, out[0]):
				var lead: Array[Vector2i] = bridge(park, front, out[0], reach + 4)
				# A finger that comes from the path at a slant crosses more of
				# the path beside the ride. The door may not reach that tile,
				# because a queue never runs along a path. Then the stroke joins
				# where the door does reach it.
				var next: int = 1
				while lead.is_empty() and next < out.size():
					if not _solid(park, out[next]):
						lead = bridge(park, front, out[next], reach + 4)
						if not lead.is_empty():
							out = out.slice(next)
					next += 1
				# None of its tiles: the path beside the door is near enough.
				if lead.is_empty() and not _solid(park, front):
					var short: Array[Vector2i] = _reach_path(park, [front] as Array[Vector2i], reach)
					if short.size() > 1:
						return short
				if not lead.is_empty():
					# Where the lead meets the stroke further along, skip the detour.
					for i: int in lead.size():
						var meet: int = out.rfind(lead[i])
						if meet >= 0:
							lead = lead.slice(0, i)
							out = out.slice(meet)
							break
					lead.append_array(out)
					out = lead
	while out.size() > 1 and _solid(park, out[0]):
		out.remove_at(0)
	while out.size() > 1 and _solid(park, out[out.size() - 1]):
		out.remove_at(out.size() - 1)
	if not door.is_empty():
		out = _straight_out(park, out, door)
	# Stop at the first path that leads somewhere, and never run along it.
	var under: Dictionary[int, bool] = {}
	for t: Vector2i in out:
		for n: PathNode in ground_nodes(park.world, t):
			under[n.id] = true
	for i: int in range(1, out.size()):
		for n: PathNode in ground_nodes(park.world, out[i]):
			if n.kind == PathNode.KIND_PATH and not WorldArea.can_turn(park, n, under, ride_id):
				return out.slice(0, i + 1)
	# A stroke that comes from a path the other way round starts on it already.
	if door.is_empty() and out.size() > 1 and _open_path(park, out[0]):
		return out
	return _reach_path(park, out, reach)


## A finger going off at a slant steps sideways along the ride first. The
## line leaves the door straight out instead, where it can: a turn right at
## the door can't climb or drop with the ground, and a queue reads better so.
static func _straight_out(park: Park, line: Array[Vector2i], door: Dictionary) -> Array[Vector2i]:
	var dir: int = int(door["entrance_dir"])
	var front: Vector2i = (door["entrance"] as Vector2i) + World.DIRS[dir]
	if line.size() < 3 or line[0] != front:
		return line
	var ahead: Vector2i = front + World.DIRS[dir]
	if line[1] == ahead or line.has(ahead) or steps(line[2], ahead) != 1 or _solid(park, ahead):
		return line
	if not park.world.element_blocker(ahead, park.world.tile_low(ahead), park.world.tile_top(ahead) + PathNode.CLEARANCE).is_empty():
		return line
	# Only on open ground: a path or queue there is the finger's to choose.
	if not park.world.paths.nodes_at(ahead).is_empty() or not park.world.paths.nodes_at(line[1]).is_empty():
		return line
	var out: Array[Vector2i] = line.duplicate()
	out[1] = ahead
	return out


## Adds the last tiles to a path within reach of the stroke's end.
static func _reach_path(park: Park, line: Array[Vector2i], reach: int) -> Array[Vector2i]:
	var end: Vector2i = line[line.size() - 1]
	if _open_path(park, end):
		return line
	var best: Array[Vector2i] = []
	var goals: Array = []
	for y: int in range(end.y - reach, end.y + reach + 1):
		for x: int in range(end.x - reach, end.x + reach + 1):
			var t: Vector2i = Vector2i(x, y)
			if steps(t, end) <= reach and not line.has(t) and _open_path(park, t):
				goals.append(t)
	# Straight on from the stroke first, then the nearest.
	var ahead: Vector2i = end - line[line.size() - 2] if line.size() > 1 else Vector2i.ZERO
	for goal: Vector2i in goals:
		var way: Array[Vector2i] = bridge(park, end, goal, reach + 1, line)
		if way.is_empty():
			continue
		way.remove_at(0)
		way.append(goal)
		if best.is_empty() or way.size() < best.size() or (way.size() == best.size() and way[0] == end + ahead and best[0] != end + ahead):
			best = way
	var out: Array[Vector2i] = line.duplicate()
	out.append_array(best)
	return out


## The path pieces at ground level on a tile. A deck high enough to walk under
## is not in the way of a stroke along the ground.
static func ground_nodes(w: World, t: Vector2i) -> Array[PathNode]:
	var out: Array[PathNode] = []
	for n: PathNode in w.paths.nodes_at(t):
		if n.z < w.tile_top(t) + PathNode.CLEARANCE:
			out.append(n)
	return out


static func _open_path(park: Park, t: Vector2i) -> bool:
	for n: PathNode in ground_nodes(park.world, t):
		if n.kind == PathNode.KIND_PATH:
			return true
	return false


## A ride, a gate, a stall or low track stands on the tile.
static func _solid(park: Park, t: Vector2i) -> bool:
	if not park.world.in_map(t):
		return true
	var top: int = park.world.tile_top(t)
	var b: Dictionary = park.world.element_blocker(t, top, top + PathNode.CLEARANCE)
	var kind: int = int(b.get("kind", -1))
	return kind == World.EL_RIDE or kind == World.EL_STALL or kind == World.EL_TRACK or kind == World.EL_GATE


## The shortest four-connected way over free tiles from a to b, a first and b
## left out, at most limit tiles. Empty when there is none.
static func bridge(park: Park, a: Vector2i, b: Vector2i, limit: int, avoid: Array[Vector2i] = []) -> Array[Vector2i]:
	var from: Dictionary[Vector2i, Vector2i] = {a: a}
	var far: Dictionary[Vector2i, int] = {a: 0}
	var todo: Array[Vector2i] = [a]
	var head: int = 0
	while head < todo.size():
		var t: Vector2i = todo[head]
		head += 1
		if t == b:
			var out: Array[Vector2i] = []
			var c: Vector2i = from[b]
			while c != a:
				out.append(c)
				c = from[c]
			out.append(a)
			out.reverse()
			return out
		if far[t] >= limit:
			continue
		for d: int in 4:
			var n: Vector2i = t + World.DIRS[d]
			if from.has(n) or avoid.has(n) or not park.world.is_owned(n):
				continue
			if n != b and not park.world.element_blocker(n, park.world.tile_low(n), park.world.tile_top(n) + PathNode.CLEARANCE).is_empty():
				continue
			from[n] = t
			far[n] = far[t] + 1
			todo.append(n)
	return []


# Plans in slices ----------------------------------------------------------

## A whole ride's plan can take longer than a frame (a hillside, a big park).
## plan_ride(wait false) works it a slice at a time: the planner is written as
## coroutines that call _pause() between pieces of work, and _pause() stops
## the slice once SLICE_US is used. Nothing else differs: the plan is the one
## the same call with wait gives, piece for piece, wherever the slices fall.
## The park may change between slices, so a plan in slices is kept only for
## the park as it was (its memo key); any change drops it. The ground ghost
## is on only within a slice: _pause() takes it off before the frame goes on
## and puts it back when the next slice starts.
## With no plan in slices running (_active null), _pause() never stops, so
## the plain calls (plan(), plan_ride(wait true), flat_ways()) run to the end
## in one call, as before.
const SLICE_US: int = 5000
## How often the loops of flat_ways ask whether the slice is used up: every
## SLICE_CELLS + 1 tiles, every SLICE_NODES + 1 nodes.
const SLICE_CELLS: int = 31
const SLICE_NODES: int = 255

## One plan worked a slice at a time, or the box of a plain call. An Object,
## freed by hand. Each level of a plan waits on the level below it, down to
## _pause() waiting on go, so freeing the Slicer alone would leave that chain
## waiting for ever, holding the park. A plan dropped half way (_drop_run) is
## stopped instead: go is sent once more, _pause() returns at once, and after
## every await each level returns with nothing, touching neither the park,
## the memo nor the ground ghost. Then the Slicer is freed.
class Slicer:
	extends Object
	signal go
	## Set when the plan is dropped: every level returns at its next await.
	var stopped: bool = false
	var key: Array = []
	var ride_id: int = 0
	var park: Park = null
	var started: int = 0
	var done: bool = false
	var result: Dictionary = {}
	## The plain plan, once known, while the look over the ground goes on.
	var plain: Dictionary = {}
	## The ground changes the plan looks at now (World.ghost_ground), [] for
	## the true ground.
	var ghost: Array = []
	## For a plain call: the plan in slices it interrupts.
	var was: Slicer = null
	var was_long: bool = false
	## _long as this plan left it at its last pause.
	var long: bool = false
	var slices: int = 0
	## The pauses so far, for pause_every.
	var pauses: int = 0
	## look_on() takes its slices: plan_ride() then only reports, so a frame
	## that asks both takes one slice.
	var driven: bool = false

## The plan whose slice runs now (null in a plain call), and the plan in
## slices under way (one at a time).
static var _active: Slicer = null
static var _run: Slicer = null
## True while the long try plans (see MAX_WAY). Set only inside a plan; each
## plan in slices keeps its own (Slicer.long) between its slices, and a plain
## call starts without it.
static var _long: bool = false


## The longest way a search goes, in tiles: MAX_WAY, or in the long try the
## map's width and height.
static func _way_cap(park: Park) -> int:
	return park.world.width + park.world.height if _long else MAX_WAY


## The most pieces a search tries.
static func _try_cap() -> int:
	return MAX_TRIES_LONG if _long else MAX_TRIES


## Tests only: above 0, a slice ends at every pause_every-th pause instead of
## after SLICE_US, and a search within it runs to its end (_slice_left), so how
## many slices a plan takes doesn't depend on how busy the machine is. Always
## 0 in the game. The plan is the same either way.
static var pause_every: int = 0


## Ends the slice when its time is used up (or at every pause_every-th pause),
## and waits for the next one.
static func _pause() -> void:
	var s: Slicer = _active
	if s == null or s.stopped:
		return
	if pause_every > 0:
		s.pauses += 1
		if s.pauses % pause_every != 0:
			return
	elif Time.get_ticks_usec() - s.started < SLICE_US:
		return
	var had: bool = not s.ghost.is_empty()
	if had:
		s.park.world.end_ghost_ground()
	await s.go
	if had and not s.stopped:
		s.park.world.ghost_ground(s.ghost)


## Whether the plan whose slice runs was dropped: the caller returns at once.
static func _stopping() -> bool:
	return _active != null and _active.stopped


## Microseconds left in the slice, for WaySearch.run; -1 with no limit.
static func _slice_left() -> int:
	if _active == null or pause_every > 0:
		return -1
	return maxi(0, SLICE_US - (Time.get_ticks_usec() - _active.started))


## One more slice of s.
static func _slice(s: Slicer) -> void:
	var was: Slicer = _active
	var was_long: bool = _long
	_active = s
	_long = s.long
	s.started = Time.get_ticks_usec()
	s.slices += 1
	s.go.emit()
	s.long = _long
	_active = was
	_long = was_long
	if s.stopped:
		# It was dropped within this slice (_drop_run): its chain is over.
		s.free()


## Drops the plan in slices under way, if any: stops its chain (see Slicer)
## and frees it.
static func _drop_run() -> void:
	if _run == null:
		return
	var s: Slicer = _run
	_run = null
	s.stopped = true
	if s == _active:
		# Dropped from within its own slice: it returns at its next await,
		# and _slice frees it once the slice is over.
		if not s.ghost.is_empty():
			s.park.world.end_ghost_ground()
			s.ghost = []
		return
	if not s.done:
		var was: Slicer = _active
		var was_long: bool = _long
		_active = s
		s.go.emit()
		_active = was
		_long = was_long
	s.free()


## A box for a plain call: no slice is running while it works.
static func _sync_box() -> Slicer:
	var box: Slicer = Slicer.new()
	box.was = _active
	box.was_long = _long
	_active = null
	_long = false
	return box


static func _sync_done(box: Slicer) -> Dictionary:
	_active = box.was
	_long = box.was_long
	var out: Dictionary = box.result
	box.free()
	return out


# Ground the gates need (QA tenth round, finding 2) --------------------------

## When the plain plan of a whole ride leaves a station unjoined, the land by
## its gates may be what stops it: GateGround works out the fewest corners to
## move, and the plan is made again as if they were moved (World.ghost_ground,
## nothing in the park changes). Then the land command goes first in the plan,
## its price in the plan's price, and the queue and paths after it, so one tap
## builds it all and one Undo takes it all back (ToolHost.connect_ride).
## In order: the gate spots and what each needs; the pairs of spots priced;
## the plan on the ground of each of the PAIR_LOOKS cheapest pairs until one
## joins every station; else the spots merged, cheapest first, into one change
## and the plan on that ground; then that change cut down to the spots the
## plan uses, and the plan once more on that ground. While plan_ride works in
## slices the plan says "looking".
## Spots paired (the cheapest), and pairs planned on, at most.
const PAIR_SPOTS: int = 6
const PAIR_LOOKS: int = 4

## What the look found about the gate spots.
class GroundLook:
	## [cost, order, spot] for each gate spot GateGround can make room at.
	var spots: Array = []
	## Why spots could not be used: code to [count, name, tile].
	var whys: Dictionary = {}


## Words for what GateGround says is in the way (ground_why).
static func ground_words(why: String, name: String) -> String:
	match why:
		"owned":
			return "The land by its entrance is not the park's."
		"water":
			return "Water lies by its entrance."
		"path":
			return "A path is in the way of the ground by its entrance."
		"ride":
			return "%s stands too close to its entrance." % name
		"stall":
			return "%s stands in the way of its entrance." % name
		"gate":
			return "The park gate is in the way."
		"land":
			return "%s rests on that ground." % name if not name.is_empty() else "The ground by its entrance can not be changed."
	return "The hill by its entrance rises too steeply to cut a way."


## The fields a plan of the whole ride has for the ground: "levels" (tiles
## whose ground the plan changes, 0 for none), "land_cost" (cents, in "cost"
## already), "looking" (the plan is still being worked out, in slices: the
## price is not known yet), and when no way was found: "ground_why" (a
## GateGround code, "" when the ground was not looked at), "ground_name" (the
## thing in the way), "ground_tile", "ground_help" ("land" when the tile can
## be bought, else "move").
static func _ground_fields(out: Dictionary) -> Dictionary:
	for k: String in ["levels", "land_cost"]:
		if not out.has(k):
			out[k] = 0
	if not out.has("looking"):
		out["looking"] = false
	for k: String in ["ground_why", "ground_name", "ground_help"]:
		if not out.has(k):
			out[k] = ""
	if not out.has("ground_tile"):
		out["ground_tile"] = Vector2i(-1, -1)
	return out


## Whether a plain plan of the whole ride may be helped by the ground.
static func _may_level(made: Dictionary) -> bool:
	return bool(made.get("priced", false)) and not (made.get("missing", []) as Array).is_empty()


## The look over the ground for a plain plan that left stations unjoined:
## the plan with the land first, or the plain plan with the ground's words.
static func _look_co(s: Slicer, park: Park, ride_id: int, plain: Dictionary) -> Dictionary:
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		return plain
	var look: GroundLook = GroundLook.new()
	await _look_spots(park, ride, plain, look)
	if _stopping():
		return {}
	if look.spots.is_empty():
		return _look_failed(park, plain, look)
	var acc: Array = []
	var wide: Dictionary = {}
	for entry: Variant in look.spots:
		await _pause()
		if _stopping():
			return {}
		var sp: Dictionary = (entry as Array)[2]
		var test: Array = acc.duplicate()
		test.append(sp)
		var made: Dictionary = GateGround.plan(park, test)
		if bool(made["ok"]):
			acc = test
			wide = made
	if wide.is_empty() or (wide["command"] as Dictionary).is_empty():
		return _look_failed(park, plain, look)
	var pairs: Array = []
	var n: int = mini(look.spots.size(), PAIR_SPOTS)
	for i: int in n:
		for j: int in range(i + 1, n):
			await _pause()
			if _stopping():
				return {}
			var both: Dictionary = GateGround.plan(park, [(look.spots[i] as Array)[2], (look.spots[j] as Array)[2]])
			if bool(both["ok"]) and not (both["command"] as Dictionary).is_empty():
				pairs.append([int(both["cost"]), i, j, both])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return _by_numbers(a.slice(0, 3), b.slice(0, 3)))
	for k: int in mini(pairs.size(), PAIR_LOOKS):
		var land: Dictionary = (pairs[k] as Array)[3]
		var made: Dictionary = await _plan_on(s, park, ride_id, land)
		if _stopping():
			return {}
		if bool(made.get("priced", false)) and (made["missing"] as Array).is_empty():
			return _with_land(made, land)
	var found: Dictionary = await _plan_on(s, park, ride_id, wide)
	if _stopping():
		return {}
	if not bool(found.get("priced", false)) or (found["missing"] as Array).size() >= (plain["missing"] as Array).size():
		return _look_failed(park, plain, look)
	var chosen: Dictionary = wide
	await _pause()
	if _stopping():
		return {}
	var used: Array = _used_spots(park, ride, found)
	var narrow: Dictionary = GateGround.plan(park, used) if not used.is_empty() else {}
	if not narrow.is_empty() and bool(narrow["ok"]) and not (narrow["command"] as Dictionary).is_empty():
		var made: Dictionary = await _plan_on(s, park, ride_id, narrow)
		if _stopping():
			return {}
		if bool(made.get("priced", false)) and (made["missing"] as Array).size() <= (found["missing"] as Array).size():
			found = made
			chosen = narrow
	return _with_land(found, chosen)


## The gate spots of the stations left unjoined and what each needs: every
## spot beside a closed ride, else the gates where they stand.
static func _look_spots(park: Park, ride: Ride, plain: Dictionary, look: GroundLook) -> void:
	var closed: bool = not (ride.state == Ride.State.OPEN or ride.state == Ride.State.BROKEN or ride.state == Ride.State.TESTING)
	var order: int = 0
	for s: Variant in plain["missing"]:
		var station: int = int(s)
		var level: int = GateGround.level_of(ride, station)
		var places: Array = []
		if closed:
			places = GateTool.candidates(park, ride, station)
		else:
			var g: Dictionary = gates_of(ride, station)
			for which: String in ["entrance", "exit"]:
				if (g[which] as Vector2i).x >= 0:
					places.append([g[which], int(g[which + "_dir"])])
		for place: Variant in places:
			await _pause()
			if _stopping():
				return
			var t: Vector2i = (place as Array)[0]
			var d: int = int((place as Array)[1])
			var sp: Dictionary = GateGround.spot(park, ride.id, t, d, level)
			order += 1
			if not bool(sp["ok"]):
				_count_why(look, str(sp["why"]), str(sp["name"]), sp["tile"])
				continue
			if str(sp["why"]) == "none":
				look.spots.append([0, order, sp])
				continue
			var one: Dictionary = GateGround.plan(park, [sp])
			if not bool(one["ok"]):
				_count_why(look, str(one["why"]), str(one["name"]), one["tile"])
				continue
			look.spots.append([int(one["cost"]), order, sp])
	look.spots.sort()


static func _count_why(look: GroundLook, why: String, name: String, tile: Variant) -> void:
	if not look.whys.has(why):
		look.whys[why] = [0, name, tile]
	(look.whys[why] as Array)[0] = int((look.whys[why] as Array)[0]) + 1


## The plain plan, with the words of what is in the way when the look found
## nothing.
static func _look_failed(park: Park, plain: Dictionary, look: GroundLook) -> Dictionary:
	var out: Dictionary = plain.duplicate(true)
	var best: String = ""
	var most: int = 0
	var codes: Array = look.whys.keys()
	codes.sort()
	for code: Variant in codes:
		var n: int = int((look.whys[code] as Array)[0])
		if n > most:
			most = n
			best = str(code)
	if best.is_empty() and not look.spots.is_empty():
		best = "steep"
	if not best.is_empty():
		var entry: Array = look.whys.get(best, [0, "", Vector2i(-1, -1)])
		out["ground_why"] = best
		out["ground_name"] = str(entry[1])
		out["ground_tile"] = entry[2] if entry[2] is Vector2i else Vector2i(-1, -1)
		var t: Vector2i = out["ground_tile"]
		out["ground_help"] = "land" if best == "owned" and park.world.in_map(t) and park.world.is_for_sale(t) else "move"
		var text: String = str(out.get("text", ""))
		# The plain words ask for the Land tool; these say what is in the way.
		if text.contains("too steep"):
			out["text"] = text.substr(0, text.find("The ground beside")) + ground_words(best, str(entry[1]))
	return out


## The plan of the whole ride as if land (a GateGround.plan) were changed.
## The ghost is on only while this works, and never between slices: _pause()
## takes it off and puts it back (s.ghost). The paths read under it are the
## true ones, but a cache filled under it is dropped all the same.
static func _plan_on(s: Slicer, park: Park, ride_id: int, land: Dictionary) -> Dictionary:
	var far_was: Array = _far_key
	s.ghost = land.get("changes", [])
	park.world.ghost_ground(s.ghost)
	var made: Dictionary = await _plan_ride_co(park, ride_id)
	if _stopping():
		# The ghost is off already (_pause); a cache filled under it goes.
		if _far_key != far_was:
			_far_key = []
		return {}
	park.world.end_ghost_ground()
	s.ghost = []
	if _far_key != far_was:
		_far_key = []
	return made


## The gate spots a plan uses: the gates it places, and those it keeps.
static func _used_spots(park: Park, ride: Ride, made: Dictionary) -> Array:
	var out: Array = []
	for s: Variant in made.get("stations", []):
		var station: int = int(s)
		var g: Dictionary = gates_of(ride, station)
		var at: Dictionary = {"entrance": [g["entrance"], int(g["entrance_dir"])], "exit": [g["exit"], int(g["exit_dir"])]}
		for c: Dictionary in made["commands"]:
			if str(c.get("type", "")) == "ride_gate" and int(c.get("station", 0)) == station:
				at[str(c["which"])] = [Vector2i(int(c["x"]), int(c["y"])), int(c["dir"])]
		for which: String in ["entrance", "exit"]:
			var t: Vector2i = (at[which] as Array)[0]
			if t.x >= 0:
				out.append(GateGround.spot(park, ride.id, t, int((at[which] as Array)[1]), GateGround.level_of(ride, station)))
	return out


## A plan with the land change first: its command, price and tiles.
static func _with_land(made: Dictionary, land: Dictionary) -> Dictionary:
	var out: Dictionary = made.duplicate(true)
	var commands: Array[Dictionary] = [land["command"]]
	commands.append_array(made["commands"])
	out["commands"] = commands
	out["cost"] = int(made["cost"]) + int(land["cost"])
	out["land_cost"] = int(land["cost"])
	out["levels"] = int(land["tiles"])
	return out


## What the card shows while the plan is worked out: the plain plan's fields
## once it is known, and no price to tap.
static func _looking(s: Slicer) -> Dictionary:
	var out: Dictionary
	if s.plain.is_empty():
		out = {"ok": false, "commands": [] as Array[Dictionary], "cost": 0, "note": "", "text": "",
			"spot": Vector2i(-1, -1), "stations": [] as Array[int], "missing": [] as Array[int], "count": 0, "replaced": 0, "clear": []}
		out["text"] = "Looking for a way to the paths."
	else:
		out = s.plain.duplicate(true)
		out["text"] = "Looking for a way over the ground."
	out = _ground_fields(out)
	out["ok"] = false
	out["looking"] = true
	return out


## One slice of the plan under way, for a caller that asks every frame (the
## tool host). True when the plan ended in this call: ask plan_ride again.
## From then on plan_ride(wait false) only reports on that plan, so a frame
## that calls both takes one slice.
static func look_on(park: Park) -> bool:
	if _run == null or park == null:
		return false
	if _memo_key(park, _run.ride_id, -2) != _run.key:
		_drop_run()
		return false
	var s: Slicer = _run
	s.driven = true
	_slice(s)
	if not is_instance_valid(s) or _run != s:
		return false
	if not s.done:
		return false
	_remember(_run.key, _run.result)
	_drop_run()
	return true


## Whether a plan in slices is under way for this ride as it is.
static func looking(park: Park, ride_id: int) -> bool:
	return _run != null and _run.ride_id == ride_id and _memo_key(park, ride_id, -2) == _run.key


static func _remember(key: Array, made: Dictionary) -> void:
	if key.is_empty():
		return
	_memo.append([key, made.duplicate(true)])
	if _memo.size() > MEMO_SIZE:
		_memo.pop_front()
