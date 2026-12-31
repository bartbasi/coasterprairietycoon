# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideMove
extends CommandArea
## Moving a whole ride to another place (DESIGN 9.3): one command, one undo.
##
## ride_move(ride, x, y, z, rot) puts a tracked ride's first station with its
## first tile at (x, y), its platform at height z and running rot
## (World.DIRS), or a flat ride's corner tile (its footprint's lowest x and y)
## at (x, y) turned to rot, its z being -1 (on the ground there, the usual)
## or the ground's height there. Everything else keeps its place relative to
## that: every piece, platform and gate. The ride keeps its id, name, colors,
## cars, prices, settings, history, extras, trains and the result of its last
## test: the track is the same track, so its speeds and forces are too
## (tests/sim/rides/test_ride_move.gd measures them again to show it).
##
## A ride may move while it is building or closed and empty: nobody aboard
## or in line, no train moving or stopped by a fault, not testing, broken,
## crashed, overhauled or waiting to be demolished. A boat hire does not
## move. The new place follows every rule of building there: owned land on
## the map, nothing in the way, not too high or too low, dry, no wall across,
## jets and confetti above the ground. The ride's own old place never counts
## as in the way. The map's own trees in the way are cleared as for any
## building (TreeClearing). Paths, queues and scenery stay where they are;
## the queue is joined again by the tools (ToolHost.connect_ride).
## A mechanic on its way to the ride or at work on it drops the job
## (StaffStore.recall); a guest who reaches the old line chooses again
## (GuestStore._at_ride).
##
## Gates come along to the same place beside their station where they fit
## there; the others are taken off, paid back, and listed in the result's
## "gates_off" ({which, station, tile, error}).
##
## Money: free for a ride that has never opened, else MOVE_PCT of what the
## ride cost, in whole dollars ("fee"). On top, the difference in what its
## pieces and gates cost at the new place ("build": supports, and the extra
## for pieces and gates under the ground): more is paid, less is paid back
## as taking a piece away would be (full on a ride never opened, else half).
## The pieces then count at what they cost where they stand.
##
## The undo is a ride_move back that carries the state it expects ("undo"),
## so it brings the park back exactly, money too. Only the
## track's version count goes on: views and caches see the track by it, and
## a number used once for one place is never used for another. An undo is
## refused with "changed" once the ride stands somewhere else or its track
## has other pieces than the move left it with (shape_key: a piece built
## and taken off again leaves the same track), and with "undo_blocked" once guests have ridden it since (DESIGN
## 21.2). The undo of an undo ("redo") moves it again with the same money.
##
## An undo carries the move's sum ("paid", cents, below 0 for a move that
## paid back): it gives back what the move paid and takes back what the move
## gave, to the cent, even when the ground or the prices changed in between.
## It also carries what the move changed ride.paid by ("worth"), and moves
## ride.paid back by that, so later refunds are worked from the same sum (a
## rise only as far as today's prices go).
## An undo without that field (made before it) works its money out from its
## own plan, by the move's rules turned round: the fee comes back, a change
## that was paid for in full comes back in full, and a change that was paid
## back at the refund rate (TrackArea.refund_of) is charged back at that rate.
## Either way, what it gives the player is never more than the ride's
## move_credit: what its moves have taken and not given back. A redo goes by
## the move's own rules, fee and all. So no undo, real or made up, pays out
## money no move took.
##
## Undo fields, checked like any other: "from" [x, y, z, rot] (where the ride
## must stand now), "paid" (what the move paid, as above), "worth" (what it
## changed ride.paid by, as above), "shape" (a tracked
## ride's shape_key now), "riders"
## (riders_total when the move it takes back was made), "redo" (true for the
## undo of an undo), "costs" (a tracked ride's piece costs at the target, in
## segment order: each counts for no more than the piece costs there now),
## "off" ([[which, station], ...] gates to take off) and "back" ([[which,
## station, x, y, dir], ...] gates to put back at the target, at its tiles).
## A gate named twice in "off" or in "back" is refused.

const TYPES: PackedStringArray = ["ride_move"]
const GATES: PackedStringArray = ["entrance", "exit"]
## The fee for moving a ride that has opened: this percent of what it cost.
const MOVE_PCT: int = 10
## Gates a ride can have: an entrance and an exit at each of four stations.
const MOST_GATES: int = 8

## How many plans plan_move() has made, for the tests that show a move is
## planned once, or again after trees were cut. Not saved.
static var plans_made: int = 0


static func ride_move(ride_id: int, x: int, y: int, z: int, rot: int) -> Dictionary:
	return {"type": "ride_move", "ride": ride_id, "x": x, "y": y, "z": z, "rot": rot}


func types() -> PackedStringArray:
	return TYPES


## Would the ride fit there, and what would it cost. Pure: the tool calls it
## every time the ghost moves. On a refusal the data names the first problem
## as placing a design does: "index" (the piece, 0 for the station, -1 for
## the whole ride), "piece" and "tile", plus the data the rule gives
## (blocker, max, ...). On success the data holds "cost" (what is paid),
## "refund" (what comes back), "fee", "build" (the change in what the pieces
## and gates cost, below 0 for less), "gates" (those that come along:
## {which, station, x, y, dir}), "gates_off", "box" ([x0, y0, x1, y1] in map
## tiles) and "z" (where the ride stands).
func check(park: Park, command: Dictionary) -> CommandResult:
	return plan_move(park, command)["result"]


## The check and its plan, for Park.apply_pending (CommandArea.plan_of).
func plan_of(park: Park, command: Dictionary) -> Dictionary:
	return plan_move(park, command)


func apply(park: Park, command: Dictionary) -> CommandResult:
	return apply_plan(park, command, plan_move(park, command))


## The apply with the plan plan_move() just made for this command, the park
## unchanged since.
func apply_plan(park: Park, command: Dictionary, plan: Dictionary) -> CommandResult:
	var result: CommandResult = plan["result"]
	if not result.ok:
		return result
	var r: Ride = plan["ride"]
	var w: World = park.world
	var before: Array[int] = place_of(r)
	var at: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
	var rot: int = int(command["rot"])
	var z: int = int(plan["z"])
	var old_costs: Array = []
	var old_tiles: Array[Vector2i] = []
	if not r.is_tracked():
		old_tiles.append_array(r.tiles)
	var redo_back: Array = []
	for g: Array in plan["off"]:
		var tile: Vector2i = RideArea._gate(r, str(g[0]), int(g[1]))
		redo_back.append([g[0], g[1], tile.x, tile.y, RideArea._gate_dir(r, str(g[0]), int(g[1]))])
		old_tiles.append(tile)
	for g: Array in plan["keep"]:
		old_tiles.append(RideArea._gate(r, str(g[0]), int(g[1])))
	if r.is_tracked():
		var t: TrackRide = r.track
		for seg: TrackSegment in t.segments:
			old_costs.append(seg.cost)
		# The same track, rebuilt at the new place from its own save, so the
		# trains, the test and every setting come along as a load keeps them.
		var moved: TrackRide = _rebuilt(park, r, at, z, rot, plan["costs"], plan["segs"])
		if moved == null:
			return CommandResult.failure("bad_value", {"index": -1})
		var old_version: int = t.version
		r.track = moved
		if r.track_version == old_version:
			r.track_version = moved.version
		w.remove_elements(World.EL_TRACK, r.id)
		for seg: TrackSegment in moved.segments:
			for box: Array in seg.boxes:
				w.add_element(Vector2i(int(box[0]), int(box[1])), World.EL_TRACK, r.id, maxi(0, int(box[2])), int(box[3]))
	else:
		r.tiles = plan["tiles"]
	r.tile = at
	r.base_z = z
	r.rot = rot
	for g: Array in plan["off"]:
		RideArea._set_gate(r, str(g[0]), int(g[1]), Vector2i(-1, -1), 0)
	for g: Array in plan["keep"]:
		RideArea._set_gate(r, str(g[0]), int(g[1]), g[2], int(g[3]))
	for g: Array in plan["back"]:
		RideArea._set_gate(r, str(g[0]), int(g[1]), g[2], int(g[3]))
	for tile: Vector2i in old_tiles:
		if tile.x >= 0 and w.in_map(tile):
			w.mark_dirty(World.LAYER_SCENERY, tile)
	park.rides.set_elements(park, r)
	park.rides.sync_platforms(park, r)
	park.rides.refresh_links(park, r, false)
	r.bonus_dirty = true
	var pay: int = int(plan["pay"])
	if pay != 0:
		park.finance.add(park, "L20", -pay, r.id)
	r.paid = clampi(r.paid + int(plan["worth"]), 0, TrackArea.MAX_CENTS)
	r.move_credit = int(plan["credit"])
	# A mechanic on its way to the old place, or at work there, goes off.
	if r.mechanic != 0:
		park.staff.recall(park, r)
	var pos: Vector3 = park.rides.position_of(park, r)
	if pay > 0:
		park.events.push("money.spent", {"amount": pay, "pos": pos})
	park.events.push("ride.moved", {"ride": r.id, "pos": pos})
	var back: Dictionary = ride_move(r.id, before[0], before[1], before[2], before[3])
	back["undo"] = true
	back["from"] = place_of(r)
	if r.is_tracked():
		back["shape"] = shape_key(r.track)
		back["costs"] = old_costs
	back["riders"] = r.riders_total
	if not CommandInput.get_bool(command, "undo") or CommandInput.get_bool(command, "redo"):
		# A move priced by the move's rules: its undo gives that back, and
		# moves ride.paid back by what the move moved it.
		back["paid"] = pay
		back["worth"] = int(plan["worth"])
	if CommandInput.get_bool(command, "undo") and not CommandInput.get_bool(command, "redo"):
		back["redo"] = true
	var redo_off: Array = []
	for g: Array in plan["back"]:
		redo_off.append([g[0], g[1]])
	back["off"] = redo_off
	back["back"] = redo_back
	result.inverse = [back]
	return result


## Where the ride stands now, as the command gives it: [x, y, z, rot].
static func place_of(r: Ride) -> Array[int]:
	if r.track != null:
		return [r.track.station_tile.x, r.track.station_tile.y, r.track.station_z, r.track.station_dir]
	return [r.tile.x, r.tile.y, r.base_z, r.rot]


## What a move's undo checks a track by: its pieces in segment order with
## their flags, brakes and effects, and how they split into front, back and
## loose, as one short text. The same pieces give the same text whatever the
## track's version count. Pure.
static func shape_key(t: TrackRide) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%d %d %d %d %s" % [t.station_length, t.front_count, t.back_count, t.loose_count, t.operation])
	for seg: TrackSegment in t.segments:
		parts.append("%s %d %d %d %d" % [seg.piece, seg.flags, seg.brake_speed, seg.fx, seg.fx_sound])
	return ";".join(parts).md5_text()


## Why the ride can not move now, or "": the rules of changing its track.
## Pure.
static func busy(park: Park, r: Ride) -> String:
	if r.demolish_pending:
		return "demolishing"
	if r.boats != null:
		return "not_for_type"
	match r.state:
		Ride.State.OPEN:
			return "not_closed"
		Ride.State.TESTING:
			return "testing"
		Ride.State.BROKEN:
			return "broken"
		Ride.State.CRASHED:
			return "crashed"
	if r.breakdown != "":
		return "broken"
	if r.overhaul_until > 0:
		return "overhaul"
	if not park.rides.is_empty(r):
		return "not_empty"
	if r.track != null:
		if r.track.test_state == TrackRide.TestState.RUNNING:
			return "testing"
		if r.track.hazard == TrackRide.Hazard.CRASHED:
			return "crashed"
		for tr: TrackTrain in r.track.trains:
			if tr.frozen or absf(tr.speed) > 0.01:
				return "not_empty"
	return ""


## The whole check, and what apply needs: {"result": CommandResult} and, on
## success, the ride and the plan. Pure: the world's ghost fields are set
## back before it returns. as_closed leaves out the ride's own state (busy):
## the check as if it were closed and empty, for check_as_closed only. The
## command itself always checks the state.
static func plan_move(park: Park, command: Dictionary, as_closed: bool = false) -> Dictionary:
	plans_made += 1
	var r: Ride = RideArea._ride(park, command)
	if r == null:
		return {"result": CommandResult.failure("unknown_id")}
	if not (CommandInput.has_int(command, "x", -4096, 4096) and CommandInput.has_int(command, "y", -4096, 4096)
			and CommandInput.has_int(command, "z", -1000, 1000) and CommandInput.has_int(command, "rot", 0, 3)):
		return {"result": CommandResult.failure("bad_value")}
	if command.has("undo") and not (command["undo"] is bool):
		return {"result": CommandResult.failure("bad_value", {"field": "undo"})}
	if command.has("redo") and not (command["redo"] is bool):
		return {"result": CommandResult.failure("bad_value", {"field": "redo"})}
	if command.has("paid") and not CommandInput.has_int(command, "paid", -TrackArea.MAX_CENTS, TrackArea.MAX_CENTS):
		return {"result": CommandResult.failure("bad_value", {"field": "paid"})}
	if command.has("worth") and not CommandInput.has_int(command, "worth", -TrackArea.MAX_CENTS, TrackArea.MAX_CENTS):
		return {"result": CommandResult.failure("bad_value", {"field": "worth"})}
	var why: String = "" if as_closed else busy(park, r)
	if why != "":
		return {"result": CommandResult.failure(why, {"ride": r.id, "index": -1})}
	var undo: bool = CommandInput.get_bool(command, "undo")
	if undo:
		var stale: CommandResult = _stale(r, command)
		if stale != null:
			return {"result": stale}
	var place: Array[int] = [int(command["x"]), int(command["y"]), int(command["z"]), int(command["rot"])]
	var now: Array[int] = place_of(r)
	if place == now or (not r.is_tracked() and place[2] == -1 and place[0] == now[0] and place[1] == now[1] and place[3] == now[3]):
		return {"result": CommandResult.failure("no_change", {"ride": r.id, "index": -1})}
	var w: World = park.world
	var was_on: bool = w.ghost_on
	var was_ride: int = w.ghost_ride
	w.ghost_on = true
	w.ghost_ride = r.id
	var plan: Dictionary = _plan_tracked(park, r, command, undo) if r.is_tracked() else _plan_flat(park, r, command, undo)
	w.ghost_on = was_on
	w.ghost_ride = was_ride
	plan["ride"] = r
	return plan


## Whether the move (an undo's move back, say) would pass if the ride were
## closed and empty now: everything a ride_move checks but the ride's own
## state, so a tool can ask before it closes an open ride. What is built on
## the place since, the land, the money and the undo's own refusals (stale,
## ridden since) all count. Pure.
static func check_as_closed(park: Park, command: Dictionary) -> CommandResult:
	park.world.clear_ghosts()
	return plan_move(park, command, true)["result"]


## The undo's own refusals: the ride is not as the move left it, or guests
## have ridden since. null when it may go on.
static func _stale(r: Ride, command: Dictionary) -> CommandResult:
	var from: Variant = command.get("from")
	if not (from is Array) or (from as Array).size() != 4:
		return CommandResult.failure("bad_value", {"field": "from"})
	for k: int in 4:
		if not CommandInput.is_int((from as Array)[k], -4096, 4096):
			return CommandResult.failure("bad_value", {"field": "from"})
		if int((from as Array)[k]) != place_of(r)[k]:
			return CommandResult.failure("changed", {"ride": r.id})
	if r.is_tracked():
		if not (command.get("shape") is String):
			return CommandResult.failure("bad_value", {"field": "shape"})
		if str(command["shape"]) != shape_key(r.track):
			return CommandResult.failure("changed", {"ride": r.id})
	if not CommandInput.has_int(command, "riders", 0, r.riders_total):
		return CommandResult.failure("bad_value", {"field": "riders"})
	if r.riders_total > int(command["riders"]):
		return CommandResult.failure("undo_blocked", {"ride": r.id})
	return null


static func _plan_tracked(park: Park, r: Ride, command: Dictionary, undo: bool) -> Dictionary:
	var t: TrackRide = r.track
	var at: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
	var z: int = int(command["z"])
	var rot: int = int(command["rot"])
	if z < 0:
		return {"result": CommandResult.failure("too_low", {"index": 0, "piece": "Station", "tile": SimRead.tile_to(at)})}
	if z > World.MAX_HEIGHT:
		return {"result": CommandResult.failure("too_high", {"index": 0, "piece": "Station", "tile": SimRead.tile_to(at), "max": World.MAX_HEIGHT})}
	var turn: int = posmod(rot - t.station_dir, 4)
	var rise: int = z - t.station_z
	# Piece by piece in segment order, each made at its new place and checked
	# as building it there would be, so the first problem ends the check.
	var carried: Variant = command.get("costs")
	if undo and not (carried is Array and (carried as Array).size() == t.segments.size()):
		return {"result": CommandResult.failure("bad_value", {"field": "costs"})}
	var segs: Array[TrackSegment] = []
	var costs: Array = []
	var build: int = 0
	var plain: TrackRide = TrackRide.new()
	var closed: bool = t.is_circuit_complete()
	for i: int in t.segments.size():
		var seg: TrackSegment = t.segments[i]
		var made: TrackSegment = moved_segment(t, i, at, turn, rise)
		if made == null:
			return {"result": CommandResult.failure("bad_value", {"index": -1})}
		segs.append(made)
		# The piece before it in segment order is the one it joins end to end
		# (walls_across_track), but for the gap of an open track.
		var joins: Array = []
		if i >= 1 and (i != t.front_count + 1 or closed):
			joins.append(segs[i - 1])
		var clear: Dictionary = TrackArea.clearance(park, r.id, plain, made, -1, joins)
		if not clear.is_empty():
			return {"result": _piece_failure(t, i, clear)}
		if seg.fx == TrackSegment.FX_JETS or seg.fx == TrackSegment.FX_CONFETTI:
			for box: Array in made.boxes:
				if Underground.box_state(park.world, box) != Underground.SURFACE:
					return {"result": _piece_failure(t, i, {"error": "fx_underground", "tile": [int(box[0]), int(box[1])]})}
		var cost: int = piece_cost_at(park, r.def, t, i, made)
		if undo:
			var c: Variant = (carried as Array)[i]
			if not CommandInput.is_int(c, 0, TrackArea.MAX_CENTS):
				return {"result": CommandResult.failure("bad_value", {"field": "costs"})}
			# A piece counts for no more than it is worth here.
			cost = mini(int(c), cost)
		costs.append(cost)
		build += cost - seg.cost
	# The joint at the station's back: the oldest back piece, or the last
	# front piece of a circuit closed there.
	var last: int = segs.size() - 1
	if last >= 1 and (t.back_count > 0 or closed):
		var wall: Dictionary = TrackArea.wall_across(park, segs[0], [segs[last]])
		if not wall.is_empty():
			var at_tile: Array = wall["tile"]
			wall.erase("tile")
			return {"result": _piece_failure(t, 0, {"error": "blocked", "blocker": wall, "tile": at_tile})}
	var gates: Array[Dictionary] = []
	for s: int in park.rides.station_count(r):
		var body: Array[Vector2i] = []
		for tile: Vector2i in t.station_tiles(s):
			body.append(at + TrackDesign.turn(tile - t.station_tile, turn))
		var level: int = t.station_ground(s) + rise
		for which: String in GATES:
			var tile: Vector2i = RideArea._gate(r, which, s)
			var dir: int = RideArea._gate_dir(r, which, s)
			var to: Vector2i = at + TrackDesign.turn(tile - t.station_tile, turn) if tile.x >= 0 else tile
			gates.append({"which": which, "station": s, "tile": tile, "dir": dir, "to": to, "to_dir": posmod(dir + turn, 4),
				"body": body, "level": level, "old_level": t.station_ground(s)})
	var plan: Dictionary = _gates_and_money(park, r, command, undo, gates, segs, build)
	if not (plan["result"] as CommandResult).ok:
		return plan
	plan["segs"] = segs
	plan["costs"] = costs
	plan["z"] = z
	var box: Rect2i = Rect2i()
	for seg: TrackSegment in segs:
		box = seg.box_rect if box.size.x <= 0 else box.merge(seg.box_rect)
	var data: Dictionary = (plan["result"] as CommandResult).data
	data["box"] = [box.position.x, box.position.y, box.end.x - 1, box.end.y - 1]
	data["z"] = z
	return plan


static func _plan_flat(park: Park, r: Ride, command: Dictionary, undo: bool) -> Dictionary:
	var at: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
	var rot: int = int(command["rot"])
	var tiles: Array[Vector2i] = RideStore.footprint(r.def, at, rot)
	var site: Dictionary = RideArea.check_site(park, tiles, r.def.clearance, World.EL_RIDE, r.id)
	if site.has("error"):
		var code: String = str(site["error"])
		site.erase("error")
		site["index"] = 0
		return {"result": CommandResult.failure(code, site)}
	var z: int = int(site["z"])
	if int(command["z"]) != -1 and int(command["z"]) != z:
		return {"result": CommandResult.failure("not_level", {"index": 0, "tile": SimRead.tile_to(at), "ground": z, "needed": int(command["z"])})}
	var wall: int = WorldArea.wall_inside(park, tiles, z, z + r.def.clearance)
	if wall != 0:
		return {"result": CommandResult.failure("wall", {"index": 0, "tile": SimRead.tile_to(tiles[0]), "blocker": WorldArea._named(park, {"kind": World.EL_SCENERY, "id": wall})})}
	var turns: int = posmod(rot - r.rot, 4)
	var size: Vector2i = r.def.footprint if r.rot % 2 == 0 else Vector2i(r.def.footprint.y, r.def.footprint.x)
	var gates: Array[Dictionary] = []
	for which: String in GATES:
		var tile: Vector2i = RideArea._gate(r, which, 0)
		var dir: int = RideArea._gate_dir(r, which, 0)
		var to: Vector2i = at + flat_turn(tile - r.tile, size, turns) if tile.x >= 0 else tile
		gates.append({"which": which, "station": 0, "tile": tile, "dir": dir, "to": to, "to_dir": posmod(dir - turns, 4),
			"body": tiles, "level": z, "old_level": r.base_z})
	var plan: Dictionary = _gates_and_money(park, r, command, undo, gates, [], 0)
	if not (plan["result"] as CommandResult).ok:
		return plan
	plan["tiles"] = tiles
	plan["z"] = z
	var data: Dictionary = (plan["result"] as CommandResult).data
	var end: Vector2i = tiles[tiles.size() - 1]
	data["box"] = [at.x, at.y, end.x, end.y]
	data["z"] = z
	return plan


## A flat ride's tile offset from its corner, its footprint size before the
## turn, after turns quarter turns. The model turns a quarter the other way
## round from World.DIRS for each step of rot (east toward north), so the
## offset does too. Pure.
static func flat_turn(v: Vector2i, size: Vector2i, turns: int) -> Vector2i:
	var p: Vector2i = v
	var s: Vector2i = size
	for k: int in posmod(turns, 4):
		p = Vector2i(p.y, s.x - 1 - p.x)
		s = Vector2i(s.y, s.x)
	return p


## The gates at the new place, and the money. gates: one entry per gate the
## ride could have ({which, station, tile, dir, to, to_dir, body, level,
## old_level}), tile x below 0 for none. build: the change in what the pieces
## cost. Fills "keep" ([which, station, tile, dir]), "off" ([which, station])
## and "back" ([which, station, tile, dir]), "pay" (what the player pays, below
## 0 for paid back) and "worth" (the change in what the ride cost).
static func _gates_and_money(park: Park, r: Ride, command: Dictionary, undo: bool, gates: Array[Dictionary], segs: Array, build: int) -> Dictionary:
	var off_named: Array = []
	var back_list: Array = []
	if undo:
		var off_value: Variant = command.get("off", [])
		var back_value: Variant = command.get("back", [])
		if not (off_value is Array) or not (back_value is Array) or (off_value as Array).size() > MOST_GATES or (back_value as Array).size() > MOST_GATES:
			return {"result": CommandResult.failure("bad_value", {"field": "gates"})}
		for v: Variant in off_value:
			var key: String = _gate_key(v, 2)
			if key == "" or off_named.has(key):
				return {"result": CommandResult.failure("bad_value", {"field": "off"})}
			off_named.append(key)
		var back_named: Array = []
		for v: Variant in back_value:
			var key: String = _gate_key(v, 5)
			if key == "" or back_named.has(key) or not CommandInput.is_int((v as Array)[2], -4096, 4096) or not CommandInput.is_int((v as Array)[3], -4096, 4096) or not CommandInput.is_int((v as Array)[4], 0, 3):
				return {"result": CommandResult.failure("bad_value", {"field": "back"})}
			back_named.append(key)
			back_list.append(v)
	var keep: Array = []
	var off: Array = []
	var back: Array = []
	var fitting: Array = []
	var skipped: Array = []
	var used: Array[Vector2i] = []
	var off_refund: int = 0
	var back_cost: int = 0
	for g: Dictionary in gates:
		var tile: Vector2i = g["tile"]
		var which: String = str(g["which"])
		var s: int = int(g["station"])
		var key: String = "%s:%d" % [which, s]
		if tile.x < 0:
			if off_named.has(key):
				return {"result": CommandResult.failure("changed", {"ride": r.id})}
			continue
		var price_here: int = RideArea.gate_price(park, which, RideArea.gate_dug(park, tile, int(g["old_level"])))
		if off_named.has(key):
			off.append([which, s])
			off_refund += price_here
			continue
		var to: Vector2i = g["to"]
		var problem: Dictionary = gate_problem(park, g["body"], int(g["level"]), to, int(g["to_dir"]), used, which, r.id, segs)
		if not problem.is_empty():
			if undo:
				var code: String = str(problem["error"])
				problem.erase("error")
				problem["index"] = -1
				problem["gate"] = which
				return {"result": CommandResult.failure(code, problem)}
			off.append([which, s])
			off_refund += price_here
			skipped.append({"which": which, "station": s, "tile": SimRead.tile_to(to), "error": problem["error"]})
			continue
		used.append(to)
		keep.append([which, s, to, int(g["to_dir"])])
		fitting.append({"which": which, "station": s, "x": to.x, "y": to.y, "dir": int(g["to_dir"])})
		build += RideArea.gate_price(park, which, RideArea.gate_dug(park, to, int(g["level"]))) - price_here
	for v: Variant in back_list:
		var b: Array = v
		var which: String = str(b[0])
		var s: int = int(b[1])
		var found: Dictionary = {}
		for g: Dictionary in gates:
			if str(g["which"]) == which and int(g["station"]) == s:
				found = g
		# Only a gate the ride has not got, or takes off now, comes back.
		if found.is_empty() or ((found["tile"] as Vector2i).x >= 0 and not off_named.has("%s:%d" % [which, s])):
			return {"result": CommandResult.failure("changed", {"ride": r.id})}
		var to: Vector2i = Vector2i(int(b[2]), int(b[3]))
		var problem: Dictionary = gate_problem(park, found["body"], int(found["level"]), to, int(b[4]), used, which, r.id, segs)
		if not problem.is_empty():
			var code: String = str(problem["error"])
			problem.erase("error")
			problem["index"] = -1
			problem["gate"] = which
			return {"result": CommandResult.failure(code, problem)}
		used.append(to)
		back.append([which, s, to, int(b[4])])
		back_cost += RideArea.gate_price(park, which, RideArea.gate_dug(park, to, int(found["level"])))
	var worth: int = build + back_cost - off_refund
	var fee: int = fee_of(r)
	var pay: int = 0
	var credit: int = r.move_credit
	var data: Dictionary = {"gates": fitting, "gates_off": skipped, "build": build}
	if undo and not CommandInput.get_bool(command, "redo"):
		# The move's rules turned round. The fee it gives back is the fee of
		# what the ride will have cost, as the move worked it out before.
		var after: int = clampi(r.paid + worth, 0, TrackArea.MAX_CENTS)
		var fee_back: int = 0 if r.opened_tick < 0 and not r.scenario_placed else fee_of_paid(after)
		var pieces: int = build if build < 0 else TrackArea.refund_of(r, build, false)
		pay = -fee_back + pieces + back_cost - off_refund
		if command.has("paid"):
			# What the move paid, back; what it gave, taken back.
			pay = -int(command["paid"])
		if command.has("worth"):
			# ride.paid goes back by what the move moved it. Down to the
			# cent; up by no more than the plan prices it today, so a made
			# up sum never raises what later refunds are worked from.
			var asked: int = -int(command["worth"])
			worth = asked if asked <= 0 else mini(asked, maxi(worth, 0))
		if pay < 0:
			# Never more than its moves took.
			pay = -mini(-pay, credit)
			credit += pay
		fee = 0
	else:
		var back_money: int = TrackArea.refund_of(r, -build, false) if build < 0 else 0
		pay = fee + maxi(build, 0) - back_money - off_refund + back_cost
		credit = mini(credit + maxi(pay, 0), TrackArea.MAX_CENTS)
	data["fee"] = fee
	var cost: int = maxi(0, pay)
	var refund: int = maxi(0, -pay)
	data["cost"] = cost
	data["refund"] = refund
	data["pay"] = pay
	var plan: Dictionary = {"keep": keep, "off": off, "back": back, "pay": pay, "worth": worth, "credit": credit}
	var rolled_back: bool = undo and WorldArea.sum_checked(command)
	if pay > 0 and not rolled_back and not park.finance.can_pay(pay):
		data["cash"] = park.finance.cash
		plan["result"] = CommandResult.failure("no_cash", data, pay)
		return plan
	plan["result"] = CommandResult.success(cost, refund, data)
	return plan


## "which:station" for a gate entry [which, station, ...] of size n, or "".
static func _gate_key(v: Variant, n: int) -> String:
	if not (v is Array) or (v as Array).size() != n:
		return ""
	var a: Array = v
	if not (a[0] is String) or not GATES.has(str(a[0])) or not CommandInput.is_int(a[1], 0, 3):
		return ""
	return "%s:%d" % [str(a[0]), int(a[1])]


## The fee for moving this ride now (MOVE_PCT of what it cost, in whole
## dollars), 0 when it has never opened. Pure.
static func fee_of(r: Ride) -> int:
	if r.opened_tick < 0 and not r.scenario_placed:
		return 0
	return fee_of_paid(r.paid)


static func fee_of_paid(paid: int) -> int:
	@warning_ignore("integer_division")
	return maxi(0, paid) * MOVE_PCT / 100 / 100 * 100


## Segment i of t as it would stand with the station moved to at, turned
## turn quarter turns and raised rise meters: the piece made again at its own
## place, turned and moved, as rebuilding the track there would make it
## (TrackSegment.make takes whole tiles, quarter turns and whole meters, so
## the boxes are exact). null for an unknown piece. Pure.
static func moved_segment(t: TrackRide, i: int, at: Vector2i, turn: int, rise: int) -> TrackSegment:
	var seg: TrackSegment = t.segments[i]
	var p: TrackPiece = TrackCatalog.station(t.station_length) if i == 0 else TrackCatalog.piece(seg.piece)
	if p == null:
		return null
	var made: TrackSegment = TrackSegment.make(p, at + TrackDesign.turn(seg.place_tile - t.station_tile, turn), posmod(seg.place_dir + turn, 4),
		seg.place_z + rise, seg.reversed, t.clearance_above(), t.clearance_below(), t.hangs())
	made.flags = seg.flags
	made.piece = seg.piece
	return made


## What piece i of t costs where seg stands: the piece, its supports and the
## extra under the ground, as building it there costs (TrackArea). Pure.
static func piece_cost_at(park: Park, ride_def: RideDef, t: TrackRide, i: int, seg: TrackSegment) -> int:
	var p: TrackPiece = TrackCatalog.station(t.station_length) if i == 0 else TrackCatalog.piece(t.segments[i].piece)
	var base: int = TrackArea.piece_cost(ride_def, p, "" if i == 0 else TrackArea.modifier_of(t.segments[i]))
	return base + TrackArea.support_cost(park, ride_def, seg, p.units) + Underground.track_extra(park, seg, base)


## The refusal for piece i, from a clearance answer {"error", ...}.
static func _piece_failure(t: TrackRide, i: int, clear: Dictionary) -> CommandResult:
	var code: String = str(clear["error"])
	clear.erase("error")
	clear["index"] = i
	if i == 0:
		clear["piece"] = "Station"
	else:
		var p: TrackPiece = TrackCatalog.piece(t.segments[i].piece)
		clear["piece"] = p.name if p != null else ""
	return CommandResult.failure(code, clear)


## Why a gate can't stand at tile, facing dir, beside body (the tiles of its
## station or flat ride) at this level: {} when it can, else {"error", "tile",
## ...}. The rules of RideArea's ride_gate check: not on the body or another
## gate (used), beside the body, level with it on the ground or a plinth or
## dug out, nothing in front it must not open onto. segs: the track it would
## stand beside, whose boxes it must keep clear of (the world's own boxes of
## ride_id are left to the caller). DesignArea asks it of a design too. Pure.
static func gate_problem(park: Park, body: Array[Vector2i], level: int, tile: Vector2i, dir: int, used: Array[Vector2i], which: String, ride_id: int, segs: Array) -> Dictionary:
	if body.has(tile) or used.has(tile):
		return {"error": "blocked", "tile": SimRead.tile_to(tile)}
	if not body.has(tile - World.DIRS[dir]):
		return {"error": "not_beside", "tile": SimRead.tile_to(tile)}
	var site: Dictionary = RideArea.gate_site(park, tile, level, ride_id, RideArea.gate_dug(park, tile, level))
	if site.has("error"):
		return site
	if int(site["z"]) != level:
		return {"error": "not_level", "tile": SimRead.tile_to(tile), "ground": site["z"], "needed": level}
	for item: Variant in segs:
		var seg: TrackSegment = item
		for b: Array in seg.boxes:
			if int(b[0]) == tile.x and int(b[1]) == tile.y and maxi(0, int(b[2])) < level + 4 and int(site.get("from", level)) < int(b[3]):
				return {"error": "blocked", "tile": SimRead.tile_to(tile)}
	var front: Dictionary = RideArea.gate_front_problem(park, tile, dir, level, which, ride_id)
	if not front.is_empty():
		var out: Dictionary = (front["data"] as Dictionary).duplicate()
		out["error"] = front["error"]
		return out
	return {}


## The ride's track rebuilt with its station at (at, z) running rot and its
## pieces at costs, from its own save as a load would read it, with the next
## version count. null when it does not come out as planned (segs). Pure.
static func _rebuilt(park: Park, r: Ride, at: Vector2i, z: int, rot: int, costs: Array, segs: Array[TrackSegment]) -> TrackRide:
	var t: TrackRide = r.track
	var d: Dictionary = t.to_dict()
	d["station"] = {"x": at.x, "y": at.y, "z": z, "dir": rot, "length": t.station_length, "cost": int(costs[0])}
	d["version"] = t.version + 1
	var front: Array = d["front"]
	for k: int in front.size():
		(front[k] as Dictionary)["cost"] = int(costs[k + 1])
	var back: Array = d["back"]
	var n: int = t.segments.size()
	for j: int in back.size():
		(back[j] as Dictionary)["cost"] = int(costs[n - 1 - j])
	if d.has("loose"):
		var loose: Array = d["loose"]
		for k: int in loose.size():
			(loose[k] as Dictionary)["cost"] = int(costs[t.front_count + 1 + k])
	var moved: TrackRide = TrackRide.new()
	moved.def = r.def
	if not moved.from_dict(park, d) or moved.segments.size() != segs.size() or moved.trains_cut != 0:
		return null
	for i: int in segs.size():
		if moved.segments[i].boxes != segs[i].boxes or moved.segments[i].cost != int(costs[i]):
			return null
	return moved
