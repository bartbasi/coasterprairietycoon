# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SimFuzzer
extends RefCounted
## A seeded command fuzzer for the simulation. It throws random commands at a
## park through Park.execute, valid and invalid mixed, with undo at any depth
## and ticks in between, and checks after every step:
## 1. no script error;
## 2. check() changes nothing (the state hash before and after);
## 3. a refused command changes nothing, and check() and execute() agree;
## 4. a command undone at once, or a run of commands undone with nothing in
##    between, gives the state before it back, apart from what undo keeps on
##    purpose: money and id counters (UNDO_KEEPS), route fields and stale
##    ride links (PATH_KEEPS, undo_text) and what people did about the
##    change (the guests, RIDE_PEOPLE);
## 5. at every save step: save, load, the same hash, the same kept totals
##    (the loaded park counts them afresh), and both play RUN_ON ticks the
##    same;
## 6. every reference points to something that exists. A guest or staff
##    member may still stand on a path piece taken away less than LAZY ticks
##    ago: each of them finds its way off at its next step (GuestStore
##    _check_stranded), so that is not counted. A ride finds its line and
##    doors again at the first tick after a path change, so until then its
##    old ones are not counted either;
## 7. kept totals equal a full count.
##
## Every step is written down in ops, so a run can be replayed exactly and a
## failing run shrunk to the fewest steps (shrink()), then printed as a test
## (as_test()). The parks are sandboxes of MAP tiles: flat, hills or lake,
## with GUESTS guests placed at the start and an open carousel they ride
## (_scaffold), or a scenario editor session.
##
## Ops: {"cmd": command, "now": undo at once}, {"undo": depth}, {"tick":
## ticks}, {"save": true}.

## "editor" is a scenario editor session (DESIGN 4.3): at every save step
## its draft is played and must come back with every piece.
const PARKS: PackedStringArray = ["flat", "hills", "lake", "editor"]
const MAP: int = 48
const GUESTS: int = 80
const RUN_ON: int = 200
## Ticks after a change in which a guest or staff member may still stand on
## a path piece that is gone (check 6).
const LAZY: int = 40
## What undo keeps on purpose: money (a refund is booked in the ledger),
## the id counters (a new id is never given twice), the path graph version
## (caches keyed on it are rebuilt) and the land version.
const UNDO_KEEPS: PackedStringArray = ["finance", "next_id", "next_scenery_id", "next_cue", "version", "land_version"]
## The route fields of the path graph, built over the next ticks for the
## pieces that changed; undo is one more change to them.
const PATH_KEEPS: PackedStringArray = ["fields", "todo", "stale"]
## What a ride keeps of the people on it, left out of the undo view with
## the guests themselves.
const RIDE_PEOPLE: PackedStringArray = ["queue", "riders", "rider_station", "phase", "phase_start", "phase_end"]
## Kept totals and caches the loaded park counts afresh (check 5 and 7).
const WORLD_CACHES: PackedStringArray = ["_litter_win", "_vomit_win", "path_pieces", "path_dirt", "_scenery_sum", "_scenery_win",
	"_path_near", "_edge_slots", "_broken_win", "_broken_keys", "_bins", "_scenery_by_chunk"]
## Findings already reported, each [check, a piece of its text], with the
## owner. While one is open the runs count it in stats "known" and go on.
## Take a line out when its fix lands.
const KNOWN: Array = [
]
const PATH_STYLES: PackedStringArray = ["gravel", "paved", "brick", "boardwalk", "fair", "western", "pirate", "space", "jungle", "castle", "spooky", "candy"]
const HOSTILE: Array = [null, "", "x", true, -1, 0, 1, 2147483647, -2147483648, 0.5, 1e300, INF, -INF, NAN, 999999,
	[], [1, 2], [[1, 2, 3, 4]], {}, {"a": 1}, "a"]


## Collects script errors raised while the fuzzer runs.
class ErrorCatcher extends Logger:
	var _mutex: Mutex = Mutex.new()
	var _errors: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_SCRIPT:
			return
		_mutex.lock()
		_errors.append("%s() at %s:%d: %s" % [function, file, line, rationale if not rationale.is_empty() else code])
		_mutex.unlock()

	func take() -> PackedStringArray:
		_mutex.lock()
		var out: PackedStringArray = _errors
		_errors = PackedStringArray()
		_mutex.unlock()
		return out


var lib: DefLibrary
var park: Park
var kind: String = "flat"
var seed_value: int = 1
var save_every: int = 40
## False to stop on known findings too (KNOWN), to shrink one of them.
static var use_known: bool = true
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var ops: Array[Dictionary] = []
## Empty until a check fails, then {"step", "check", "text"}.
var failure: Dictionary = {}
var stats: Dictionary = {"queued": 0, "riding": 0, "known": 0, "commands": 0, "ok": 0, "refused": 0, "undone": 0, "ticks": 0, "saves": 0, "hostile": 0}
## A run that leans on some track pieces: when focus_pieces is set, every
## other step is a track step, new tracks are of the types in focus_types,
## and most pieces tried are focus pieces the ride's type has where one
## fits the end. Built ones
## are counted in stats["focus_built"]. Left empty, a run takes exactly the
## same random steps as before.
var focus_pieces: PackedStringArray = PackedStringArray()
var focus_types: PackedStringArray = PackedStringArray()
var _stack: Array[Dictionary] = []
var _edit_tick: int = -1000000
var _recent: Array[Dictionary] = []
var _catcher: ErrorCatcher = null
var _flat: PackedStringArray = PackedStringArray()
var _tracked: PackedStringArray = PackedStringArray()
var _stall_defs: PackedStringArray = PackedStringArray()
var _scenery: PackedStringArray = PackedStringArray()
var _edges: PackedStringArray = PackedStringArray()
## Face piece defs (FEATURES F26): posters, awnings and neon signs.
var _faces: PackedStringArray = PackedStringArray()
var _roofs: PackedStringArray = PackedStringArray()
var _items: PackedStringArray = PackedStringArray()
var _pieces: PackedStringArray = PackedStringArray()
var _designs: PackedStringArray = PackedStringArray()


static func make_park(library: DefLibrary, park_kind: String, seed_number: int) -> Park:
	if park_kind == "editor":
		var e: Park = ScenarioEditor.new_session(library, MAP, MAP, seed_number)
		e.execute(ScenarioEditArea.land(Rect2i(0, 0, MAP, MAP - 4), "owned"))
		e.execute(ScenarioEditArea.gate(MAP / 2, MAP - 5, 2))
		var road: Array = []
		for y: int in range(MAP - 1, MAP - 5, -1):
			road.append([MAP / 2, y, ScenarioEditor.NEW_BASE, -1])
		e.execute(ScenarioEditArea.road(road))
		e.execute(ScenarioEditArea.arrival(MAP / 2, MAP - 1))
		return e
	var def: ScenarioDef = ScenarioDef.make_sandbox({"size": MAP, "terrain": park_kind, "seed": seed_number,
		"cash": 500000000, "max_loan": 100000000})
	var p: Park = Park.new(library, seed_number)
	p.scenario.start(p, def)
	p.guests.place_at_start(p, GUESTS, 5, seed_number)
	_scaffold(p)
	return p


## A carousel west of the sandbox's start path (x MAP / 2, from the gate
## north), its queue and exit joined to it, open, so guests queue and ride
## from the start. The land there is always flat (ScenarioDef.make_sandbox);
## trees in the way are taken out first.
static func _scaffold(p: Park) -> void:
	var sx: int = MAP / 2
	var z: int = p.world.tile_low(Vector2i(sx, MAP - 4))
	for y: int in range(MAP - 10, MAP - 3):
		for x: int in range(sx - 4, sx):
			for e: Dictionary in p.world.elements_at(Vector2i(x, y)):
				if int(e["kind"]) == World.EL_SCENERY:
					p.execute(WorldArea.scenery_remove(int(e["id"])))
	var r: CommandResult = p.execute(RideArea.ride_place("carousel", sx - 4, MAP - 10, 0))
	if not r.ok:
		return
	var id: int = int(r.data["id"])
	p.execute(WorldArea.path_place([[sx - 3, MAP - 6, z, -1], [sx - 3, MAP - 5, z, -1]], PathNode.KIND_QUEUE, "paved"))
	p.execute(WorldArea.path_place([[sx - 3, MAP - 4, z, -1], [sx - 2, MAP - 4, z, -1], [sx - 1, MAP - 4, z, -1]], PathNode.KIND_PATH, "paved"))
	p.execute(RideArea.ride_gate(id, "entrance", sx - 3, MAP - 7, 2))
	p.execute(RideArea.ride_gate(id, "exit", sx - 1, MAP - 9, 1))
	p.execute(RideArea.ride_open(id))


func _init(library: DefLibrary, park_kind: String, seed_number: int) -> void:
	lib = library
	kind = park_kind
	seed_value = seed_number
	rng.seed = seed_number * 7919 + PARKS.find(park_kind)
	park = make_park(library, park_kind, seed_number)
	var keys: Array = lib.rides.keys()
	keys.sort()
	for id: String in keys:
		if lib.rides[id].kind == "tracked":
			_tracked.append(id)
		else:
			_flat.append(id)
	keys = lib.stalls.keys()
	keys.sort()
	for id: String in keys:
		_stall_defs.append(id)
	keys = lib.scenery.keys()
	keys.sort()
	for id: String in keys:
		var s: SceneryDef = lib.scenery[id]
		if s.kind == "path_item":
			_items.append(id)
		elif s.face:
			_faces.append(id)
		elif WorldArea.is_edge_def(s):
			_edges.append(id)
		elif s.over_path:
			_roofs.append(id)
		else:
			_scenery.append(id)
	_pieces = TrackCatalog.ids()
	_designs = lib.design_ids()


# Running ------------------------------------------------------------------------

## Runs steps generated steps. Stops at the first failure.
func run(steps: int) -> void:
	_catch(true)
	for i: int in steps:
		if not failure.is_empty():
			break
		if save_every > 0 and ops.size() > 0 and ops.size() % save_every == 0:
			apply_op({"save": true})
			continue
		var roll: int = rng.randi_range(0, 99)
		if roll < 7:
			var n: int = [1, 1, 5, 20, 60, 200][rng.randi_range(0, 5)]
			apply_op({"tick": n})
		elif roll < 13:
			apply_op({"undo": rng.randi_range(1, 4)})
		else:
			for command: Dictionary in _generate():
				if not failure.is_empty():
					break
				apply_op({"cmd": command, "now": rng.randi_range(0, 99) < 25})
	_catch(false)


## Replays recorded ops on a fresh park. Returns the failure, empty if none.
static func replay(library: DefLibrary, park_kind: String, seed_number: int, list: Array, every: int = 0) -> Dictionary:
	var f: SimFuzzer = SimFuzzer.new(library, park_kind, seed_number)
	f.save_every = every
	f._catch(true)
	for op: Dictionary in list:
		if not f.failure.is_empty():
			break
		f.apply_op(op)
	f._catch(false)
	return f.failure


func _catch(on: bool) -> void:
	if on and _catcher == null:
		_catcher = ErrorCatcher.new()
		OS.add_logger(_catcher)
	elif not on and _catcher != null:
		OS.remove_logger(_catcher)
		_catcher = null


func _fail(check: String, text: String) -> void:
	for k: Array in KNOWN if use_known else []:
		if check == str(k[0]) and text.contains(str(k[1])):
			stats["known"] += 1
			return
	if failure.is_empty():
		failure = {"step": ops.size() - 1, "check": check, "text": text.left(1500)}


func _errors(where: String) -> void:
	if _catcher == null:
		return
	var got: PackedStringArray = _catcher.take()
	if not got.is_empty():
		_fail("script_error", "%s: %s" % [where, got[0]])


func apply_op(op: Dictionary) -> void:
	ops.append(op)
	if op.has("cmd"):
		_apply_command(op["cmd"], bool(op.get("now", false)))
	elif op.has("undo"):
		_undo(int(op["undo"]))
	elif op.has("tick"):
		for i: int in int(op["tick"]):
			park.tick()
		stats["ticks"] += int(op["tick"])
		_errors("tick")
		var queued: int = 0
		var riding: int = 0
		for gid: int in park.guests.ids:
			var g: Guest = park.guests.by_id[gid]
			queued += 1 if g.state == Guest.State.QUEUING else 0
			riding += 1 if g.state == Guest.State.RIDING else 0
		stats["queued"] = maxi(int(stats["queued"]), queued)
		stats["riding"] = maxi(int(stats["riding"]), riding)
		_stale()
	elif op.has("save"):
		_save_check()
	if failure.is_empty():
		var bad: Array = audit(park, park.clock.tick - _edit_tick < LAZY)
		if not bad.is_empty():
			_fail(str(bad[0]), str(bad[1]))


static func state_text(p: Park) -> String:
	return JSON.stringify(SaveStore.park_to_dict(p), "", true, true)


## The state without what undo keeps on purpose (UNDO_KEEPS).
static func undo_text(p: Park) -> String:
	var d: Dictionary = SaveStore.park_to_dict(p)
	var paths: Variant = (d.get("world", {}) as Dictionary).get("paths") if d.get("world") is Dictionary else null
	if paths is Dictionary:
		for key: String in PATH_KEEPS:
			(paths as Dictionary).erase(key)
	# Ride links from before a path change, kept until the next tick finds
	# them again (RideStore._saved_links): undo is one more change.
	var rides: Variant = d.get("rides")
	if rides is Dictionary:
		(rides as Dictionary).erase("links_at")
		for r: Variant in SimRead.array_at(rides, "rides"):
			if r is Dictionary:
				(r as Dictionary).erase("links")
				for key: String in RIDE_PEOPLE:
					(r as Dictionary).erase(key)
	# Undo puts the build back, not what people did about it: guests sent
	# out of a line or off a ride, and their thoughts, stay as they are.
	d.erase("guests")
	return JSON.stringify(_strip(d), "", true, true)


static func _strip(value: Variant) -> Variant:
	if value is Dictionary:
		var out: Dictionary = {}
		for key: Variant in value:
			if not UNDO_KEEPS.has(str(key)):
				out[key] = _strip(value[key])
		return out
	if value is Array:
		var list: Array = []
		for item: Variant in value:
			list.append(_strip(item))
		return list
	return value


func _apply_command(command: Dictionary, now: bool) -> void:
	stats["commands"] += 1
	var before: String = state_text(park)
	var checked: CommandResult = park.check(command)
	_errors("check %s" % str(command.get("type", "")))
	if state_text(park) != before:
		_fail("check_changed", "check() changed the park: %s; %s" % [_short(command), first_difference(before, state_text(park))])
		return
	var view: String = undo_text(park) if checked.ok else ""
	var result: CommandResult = park.execute(command)
	_errors("execute %s" % str(command.get("type", "")))
	if not failure.is_empty():
		return
	if result.ok != checked.ok:
		_fail("check_execute_disagree", "check said %s (%s), execute said %s (%s): %s" % [checked.ok, checked.error, result.ok, result.error, _short(command)])
		return
	if not result.ok:
		stats["refused"] += 1
		var after: String = state_text(park)
		if after != before:
			_fail("refused_changed", "refused (%s) but changed: %s; %s" % [result.error, _short(command), first_difference(before, after)])
		return
	stats["ok"] += 1
	if not focus_pieces.is_empty() and str(command.get("type", "")) == "track_build" and focus_pieces.has(str(command.get("piece", ""))):
		stats["focus_built"] = int(stats.get("focus_built", 0)) + 1
	_edit_tick = park.clock.tick
	if str(command.get("type", "")).begins_with("editor_") and not ScenarioEditor.is_session(park):
		_fail("editor_in_park", "an editor command passed in a park: %s" % _short(command))
		return
	if result.inverse.is_empty():
		_stale()
		return
	var inverse: Array[Dictionary] = result.inverse.duplicate(true)
	if now:
		_run_undo(inverse, view, true, _short(command))
	else:
		_stack.append({"inverse": inverse, "view": view, "fresh": true, "what": _short(command)})


## Undoes depth entries, newest first. An entry with nothing in between must
## undo cleanly and give its state back.
func _undo(depth: int) -> void:
	for i: int in depth:
		if _stack.is_empty() or not failure.is_empty():
			return
		var e: Dictionary = _stack.pop_back()
		if not _run_undo(e["inverse"], str(e["view"]), bool(e["fresh"]), str(e["what"])):
			_stale()
			return


func _run_undo(inverse: Array, view: String, fresh: bool, what: String) -> bool:
	for command: Dictionary in inverse:
		var c: Dictionary = command.duplicate(true)
		c["sum_checked"] = true
		var r: CommandResult = park.execute(c)
		_errors("undo %s" % str(c.get("type", "")))
		if r.ok:
			_edit_tick = park.clock.tick
		if not r.ok:
			if fresh:
				_fail("undo_refused", "undo of %s refused (%s) with nothing in between: %s" % [what, r.error, _short(c)])
			return false
	stats["undone"] += 1
	if fresh:
		var now_view: String = undo_text(park)
		if now_view != view:
			_fail("undo_differs", "undo of %s did not give the state back: %s" % [what, first_difference(view, now_view)])
	return true


func _stale() -> void:
	for e: Dictionary in _stack:
		e["fresh"] = false


func _save_check() -> void:
	stats["saves"] += 1
	var text: String = JSON.stringify(SaveStore.park_to_dict(park))
	var back: Park = SaveStore.park_from_dict(JSON.parse_string(text), lib)
	_errors("load")
	if back == null:
		_fail("save_load", "the save does not load: %s" % SaveStore.last_error)
		return
	var a: String = state_text(park)
	var b: String = state_text(back)
	if a != b:
		var lost: PackedStringArray = PackedStringArray()
		for id: int in park.rides.ids:
			if back.rides.ride(id) == null:
				lost.append(park.rides.ride(id).def.id)
		_fail("save_hash", "loaded park differs: %s%s" % [first_difference(a, b), " (rides lost on load: %s)" % ", ".join(lost) if not lost.is_empty() else ""])
		return
	var caches: String = cache_difference(park, back)
	if caches != "":
		_fail("kept_total", "a kept total differs from a full count: %s" % caches)
		return
	if ScenarioEditor.is_session(park):
		var played: Dictionary = ScenarioEditor.test_play(park)
		_errors("test play")
		if played["park"] == null:
			_fail("draft_load", "the draft does not play: %s" % str(played["errors"]))
			return
		var mine: String = JSON.stringify(scenery_facts(park))
		var theirs: String = JSON.stringify(scenery_facts(played["park"]))
		if mine != theirs:
			_fail("draft_pieces", "the draft came back without every piece: %s; %s" % [_diff(JSON.parse_string(mine), JSON.parse_string(theirs), ""), str(played["errors"]).left(300)])
			return
	for i: int in RUN_ON:
		park.tick()
		back.tick()
	_errors("run on")
	stats["ticks"] += RUN_ON
	_stale()
	a = state_text(park)
	b = state_text(back)
	if a != b:
		_fail("save_run", "after %d ticks the loaded park went another way: %s" % [RUN_ON, first_difference(a, b)])


# Checks 6 and 7 ------------------------------------------------------------------

## [check, text] for the first broken reference or count, else []. Pure.
static func audit(p: Park, lazy: bool = false) -> Array:
	var w: World = p.world
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n == null:
			return ["refs_paths", "path %d is listed but gone" % id]
		for d: int in 4:
			var m: int = n.links[d]
			if m == 0:
				continue
			var o: PathNode = w.paths.node(m)
			if o == null:
				return ["refs_paths", "path %d at %s links to gone path %d" % [id, str(n.tile), m]]
			if o.links[(d + 2) % 4] != id:
				return ["refs_paths", "path %d at %s links to %d at %s, which does not link back" % [id, str(n.tile), m, str(o.tile)]]
	if w.scenery.size() != w.scenery_ids.size():
		return ["counts_scenery", "%d scenery records against %d listed" % [w.scenery.size(), w.scenery_ids.size()]]
	var face_count: int = 0
	for sid: int in w.scenery_ids:
		if w.scenery_item(sid).has("face"):
			face_count += 1
	if face_count != w.face_ids().size():
		return ["counts_faces", "%d face pieces against %d listed" % [face_count, w.face_ids().size()]]
	for sid: int in w.scenery_ids:
		var item: Dictionary = w.scenery_item(sid)
		if item.is_empty():
			return ["refs_scenery", "scenery %d is listed but gone" % sid]
		var tile: Vector2i = item["tile"]
		if item.has("face"):
			# A face piece (F26): in its own slot, on a wall of its own tile.
			var f_side: int = int(item["edge"])
			var f_level: int = int(item["level"])
			if w.face_piece(tile, f_side, f_level, int(item["face"])) != sid or not w.face_ids().has(sid):
				return ["refs_edges", "face piece %d at %s side %d level %d is not in its slot" % [sid, str(tile), f_side, f_level]]
			var wall: int = w.edge_piece(tile, f_side, f_level)
			if wall == 0 or w.scenery_item(wall)["tile"] != tile:
				return ["refs_edges", "face piece %d at %s side %d level %d has no wall of its tile" % [sid, str(tile), f_side, f_level]]
			# It has no element of its own: it hangs on the wall.
			continue
		elif item.has("edge"):
			if w.edge_piece(tile, int(item["edge"]), int(item["level"])) != sid:
				return ["refs_edges", "edge piece %d at %s side %d level %d is not in its slot" % [sid, str(tile), int(item["edge"]), int(item["level"])]]
			if int(item["level"]) > 0 and w.edge_piece(tile, int(item["edge"]), int(item["level"]) - 1) == 0:
				return ["refs_edges", "edge piece %d at %s stands on nothing" % [sid, str(tile)]]
			continue
		if int(item.get("roof", 0)) >= 1 and not WorldArea.roof_carried(p, tile, int(item["roof"])):
			return ["refs_roofs", "roof %d at %s on level %d has no walls under it" % [sid, str(tile), int(item["roof"])]]
		for t: Vector2i in w.footprint_tiles(tile, int(item["size"])):
			var found: bool = false
			for e: Dictionary in w.elements_at(t):
				found = found or (int(e["kind"]) == World.EL_SCENERY and int(e["id"]) == sid)
			if not found:
				return ["refs_scenery", "scenery %d has no element on %s" % [sid, str(t)]]
	for y: int in w.height:
		for x: int in w.width:
			for e: Dictionary in w.elements_at(Vector2i(x, y)):
				var id: int = int(e["kind"])
				var owner: int = int(e["id"])
				var gone: bool = false
				match id:
					World.EL_SCENERY:
						gone = w.scenery_item(owner).is_empty()
					World.EL_RIDE, World.EL_TRACK:
						gone = p.rides.ride(owner) == null
					World.EL_STALL:
						gone = p.stalls.stall(owner) == null
					World.EL_PATH:
						gone = w.paths.node(owner) == null
				if gone:
					return ["refs_elements", "an element of kind %d on %s belongs to gone %d" % [id, str(Vector2i(x, y)), owner]]
	var queuing: Dictionary[int, int] = {}
	var inside: int = 0
	for gid: int in p.guests.ids:
		var g: Guest = p.guests.by_id.get(gid)
		if g == null:
			return ["refs_guests", "guest %d is listed but gone" % gid]
		if g.inside:
			inside += 1
		if g.state == Guest.State.GONE:
			continue
		# A rider is on the ride: it gets off at the exit, or at the nearest
		# path to the gate when the exit is cut (GuestStore._put_at_exit).
		if g.inside and g.node != 0 and w.paths.node(g.node) == null and not lazy and g.state != Guest.State.RIDING:
			return ["refs_guests", "guest %d stands on gone path %d" % [gid, g.node]]
		if g.state == Guest.State.QUEUING:
			var r: Ride = p.rides.ride(g.goal_id)
			if r == null or not r.queue.has(gid):
				return ["refs_guests", "guest %d queues for ride %d, which does not hold it" % [gid, g.goal_id]]
			queuing[g.goal_id] = int(queuing.get(g.goal_id, 0)) + 1
		elif g.state == Guest.State.RIDING:
			var r2: Ride = p.rides.ride(g.goal_id)
			if r2 == null or not r2.riders.has(gid):
				return ["refs_guests", "guest %d rides %d, which does not carry it" % [gid, g.goal_id]]
	if inside != p.guests.in_park:
		return ["counts_guests", "in_park says %d, a count gives %d" % [p.guests.in_park, inside]]
	for rid: int in p.rides.ids:
		var r: Ride = p.rides.ride(rid)
		if r == null:
			return ["refs_rides", "ride %d is listed but gone" % rid]
		for gid: int in r.queue:
			var g: Guest = p.guests.by_id.get(gid)
			if g == null or g.state != Guest.State.QUEUING or g.goal_id != rid:
				return ["refs_rides", "ride %d queue holds guest %d, who is not queuing for it" % [rid, gid]]
		if r.queue.size() != int(queuing.get(rid, 0)):
			return ["counts_rides", "ride %d queue holds %d, %d guests queue for it" % [rid, r.queue.size(), int(queuing.get(rid, 0))]]
		for gid: int in r.riders:
			if gid > 0 and p.guests.by_id.get(gid) == null:
				return ["refs_rides", "ride %d carries gone guest %d" % [rid, gid]]
		# A ride finds its line and doors again at the first tick after a
		# path change (RideStore.refresh_links); until then the old ones
		# may be gone.
		var fresh: bool = r.paths_version == w.paths.version
		for qn: int in r.queue_nodes:
			if w.paths.node(qn) == null and fresh:
				return ["refs_rides", "ride %d queue line has gone path %d" % [rid, qn]]
		for which: int in [r.join_node, r.exit_node]:
			if which != 0 and w.paths.node(which) == null and fresh:
				return ["refs_rides", "ride %d door joins gone path %d" % [rid, which]]
	for sid: int in p.stalls.ids:
		var s: Stall = p.stalls.stall(sid)
		if s == null:
			return ["refs_stalls", "stall %d is listed but gone" % sid]
		if s.node != 0 and w.paths.node(s.node) == null and not lazy:
			return ["refs_stalls", "stall %d joins gone path %d" % [sid, s.node]]
		for gid: int in s.queue:
			if p.guests.by_id.get(gid) == null:
				return ["refs_stalls", "stall %d queue holds gone guest %d" % [sid, gid]]
	for mid: int in p.staff.ids:
		var m: StaffMember = p.staff.member(mid)
		if m == null:
			return ["refs_staff", "staff %d is listed but gone" % mid]
		if m.node != 0 and w.paths.node(m.node) == null and not lazy:
			return ["refs_staff", "staff %d (%s) stands on gone path %d" % [mid, m.kind, m.node]]
		if m.job_node != 0 and w.paths.node(m.job_node) == null and not lazy:
			return ["refs_staff", "staff %d (%s) works toward gone path %d" % [mid, m.kind, m.job_node]]
		if m.kind == "mechanic" and m.job_target != 0 and m.job != "" and p.rides.ride(m.job_target) == null:
			return ["refs_staff", "mechanic %d has a job on gone ride %d" % [mid, m.job_target]]
	var dirt: int = 0

	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n.kind != PathNode.KIND_ROAD:
			dirt += n.litter + 3 * n.vomit
	if dirt != w.path_dirt:
		return ["counts_dirt", "path_dirt says %d, a count gives %d" % [w.path_dirt, dirt]]
	return []


## Every scenery item as [def, x, y, rot, z, to, side, level, roof, face],
## sorted.
static func scenery_facts(p: Park) -> Array:
	var out: Array = []
	for id: int in p.world.scenery_ids:
		var s: Dictionary = p.world.scenery[id]
		var t: Vector2i = s["tile"]
		out.append([str(s["def"]), t.x, t.y, int(s["rot"]), int(s["z"]), int(s["to"]), int(s.get("edge", -1)), int(s.get("level", -1)), int(s.get("roof", 0)), int(s.get("face", -1))])
	out.sort()
	return out


## The first kept total or cache that differs between two parks, or "".
static func cache_difference(a: Park, b: Park) -> String:
	for name: String in WORLD_CACHES:
		var va: String = _plain(a.world.get(name))
		var vb: String = _plain(b.world.get(name))
		if va != vb:
			return "world.%s: %s against %s" % [name, va.left(300), vb.left(300)]
	if a.guests.in_park != b.guests.in_park:
		return "guests.in_park: %d against %d" % [a.guests.in_park, b.guests.in_park]
	return ""


## A value as text with dictionary keys sorted, so order does not count.
static func _plain(value: Variant) -> String:
	if value is Dictionary:
		var keys: Array = (value as Dictionary).keys()
		keys.sort()
		var parts: PackedStringArray = PackedStringArray()
		for key: Variant in keys:
			parts.append("%s=%s" % [str(key), _plain(value[key])])
		return "{" + ",".join(parts) + "}"
	return var_to_str(value)


## Where two state texts first differ, as a key path and both values.
static func first_difference(a: String, b: String) -> String:
	var da: Variant = JSON.parse_string(a)
	var db: Variant = JSON.parse_string(b)
	return _diff(da, db, "")


static func _diff(a: Variant, b: Variant, at: String) -> String:
	if a is Dictionary and b is Dictionary:
		var keys: Array = (a as Dictionary).keys()
		for key: Variant in (b as Dictionary).keys():
			if not keys.has(key):
				keys.append(key)
		keys.sort()
		for key: Variant in keys:
			if not (a as Dictionary).has(key) or not (b as Dictionary).has(key):
				return "%s.%s only on one side" % [at, str(key)]
			var d: String = _diff(a[key], b[key], "%s.%s" % [at, str(key)])
			if d != "":
				return d
		return ""
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return "%s: %d items against %d" % [at, (a as Array).size(), (b as Array).size()]
		for i: int in (a as Array).size():
			var d: String = _diff(a[i], b[i], "%s[%d]" % [at, i])
			if d != "":
				return d
		return ""
	if JSON.stringify(a) != JSON.stringify(b):
		return "%s: %s against %s" % [at, JSON.stringify(a).left(200), JSON.stringify(b).left(200)]
	return ""


static func _short(command: Dictionary) -> String:
	return JSON.stringify(command).left(400)


# Shrinking -------------------------------------------------------------------------

## The fewest ops that still fail the same check, within budget replays.
static func shrink(library: DefLibrary, park_kind: String, seed_number: int, list: Array, check: String, budget: int = 200, every: int = 0) -> Array:
	var best: Array = list.duplicate(true)
	var first: Dictionary = replay(library, park_kind, seed_number, best, every)
	if first.is_empty() or str(first["check"]) != check:
		return best
	best = best.slice(0, int(first["step"]) + 1)
	var runs: int = 1
	# Save steps are slow (200 ticks twice each): try without them first.
	var quick: Array = best.filter(func(op: Dictionary) -> bool: return not op.has("save"))
	if quick.size() < best.size():
		runs += 1
		var got: Dictionary = replay(library, park_kind, seed_number, quick, every)
		if not got.is_empty() and str(got["check"]) == check:
			best = quick.slice(0, int(got["step"]) + 1)
	var chunk: int = maxi(1, best.size() / 2)
	while chunk >= 1 and runs < budget:
		var i: int = 0
		var cut: bool = false
		while i < best.size() and runs < budget:
			var trial: Array = best.slice(0, i)
			trial.append_array(best.slice(i + chunk))
			runs += 1
			var got: Dictionary = replay(library, park_kind, seed_number, trial, every)
			if not got.is_empty() and str(got["check"]) == check:
				best = trial.slice(0, int(got["step"]) + 1)
				cut = true
			else:
				i += chunk
		if not cut:
			chunk /= 2
	return best


## A shrunk case as a test function to paste into test_fuzz.gd.
static func as_test(park_kind: String, seed_number: int, list: Array, found: Dictionary, every: int = 0) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("## Found by the fuzzer: %s" % str(found.get("text", "")).left(200).replace("\n", " "))
	lines.append("func test_fuzz_case_%s_%s_%d() -> void:" % [str(found.get("check", "x")), park_kind, seed_number])
	lines.append("\tvar ops: Array = [")
	for op: Variant in list:
		lines.append("\t\t%s," % literal(op))
	lines.append("\t]")
	lines.append("\tvar got: Dictionary = SimFuzzer.replay(_defs(), \"%s\", %d, ops, %d)" % [park_kind, seed_number, every])
	lines.append("\tassert_true(got.is_empty(), str(got))")
	return "\n".join(lines)


## A value as GDScript source.
static func literal(value: Variant) -> String:
	if value == null:
		return "null"
	if value is bool:
		return "true" if value else "false"
	if value is int:
		return str(value)
	if value is float:
		if is_nan(value):
			return "NAN"
		if is_inf(value):
			return "INF" if value > 0 else "-INF"
		var text: String = "%.17g" % value
		return text if text.contains(".") or text.contains("e") else text + ".0"
	if value is String:
		return "\"%s\"" % (value as String).c_escape()
	if value is Array:
		var parts: PackedStringArray = PackedStringArray()
		for item: Variant in value:
			parts.append(literal(item))
		return "[" + ", ".join(parts) + "]"
	if value is Dictionary:
		var parts: PackedStringArray = PackedStringArray()
		for key: Variant in value:
			parts.append("%s: %s" % [literal(key), literal(value[key])])
		return "{" + ", ".join(parts) + "}"
	if value is PackedInt32Array:
		return "PackedInt32Array(%s)" % literal(Array(value))
	return literal(str(value))


# Commands ---------------------------------------------------------------------------

func _pick(list: Variant) -> Variant:
	var size: int = (list as Array).size() if list is Array else (list as PackedStringArray).size() if list is PackedStringArray else (list as PackedInt32Array).size()
	if size == 0:
		return null
	return list[rng.randi_range(0, size - 1)]


func _tile() -> Vector2i:
	var w: World = park.world
	if not w.paths.ids.is_empty() and rng.randi_range(0, 99) < 60:
		var n: PathNode = w.paths.node(int(_pick(w.paths.ids)))
		if n != null:
			var t: Vector2i = n.tile + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
			return Vector2i(clampi(t.x, 0, w.width - 1), clampi(t.y, 0, w.height - 1))
	return Vector2i(rng.randi_range(0, w.width - 1), rng.randi_range(0, w.height - 1))


func _rect() -> Rect2i:
	var t: Vector2i = _tile()
	return Rect2i(t, Vector2i(rng.randi_range(1, 4), rng.randi_range(1, 4)))


func _id(ids: PackedInt32Array) -> int:
	if ids.is_empty() or rng.randi_range(0, 99) < 5:
		return rng.randi_range(1, 400)
	return int(_pick(ids))


## A few commands for one step. Most steps are one command.
func _generate() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var w: World = park.world
	if not focus_pieces.is_empty() and rng.randi_range(0, 1) == 0:
		out.append(_focus_step())
		return out
	var roll: int = rng.randi_range(0, 239)
	if roll < 30:
		out.append(_path_stroke())
	elif roll < 34:
		var ids: Array = []
		for i: int in rng.randi_range(1, 3):
			ids.append(_id(w.paths.ids))
		out.append(WorldArea.path_remove(ids))
	elif roll < 40:
		out.append(WorldArea.item_place(_id(w.paths.ids), rng.randi_range(0, 3), str(_pick(_items))))
	elif roll < 42:
		out.append(WorldArea.item_remove(_id(w.paths.ids), rng.randi_range(0, 3)))
	elif roll < 52:
		var t: Vector2i = _tile()
		out.append(WorldArea.scenery_place(str(_pick(_scenery)), t.x, t.y, rng.randi_range(0, 3)))
	elif roll < 60:
		out.append_array(_edge_row())
	elif roll < 64:
		out.append(_roof())
	elif roll < 69:
		out.append(WorldArea.scenery_remove(_id(w.scenery_ids)))
	elif roll < 71:
		out.append(WorldArea.scenery_swap_edge(_id(w.scenery_ids), str(_pick(_edges))))
	elif roll < 76:
		out.append(LandArea.raise(_rect(), [-2, -1, 1, 2][rng.randi_range(0, 3)]))
	elif roll < 79:
		out.append(LandArea.level(_rect(), rng.randi_range(4, 24)))
	elif roll < 81:
		out.append(LandArea.smooth(_rect()))
	elif roll < 85:
		out.append(LandArea.water(_rect(), rng.randi_range(6, 20)))
	elif roll < 87:
		out.append(LandArea.paint(_rect(), rng.randi_range(0, 4)))
	elif roll < 88:
		var tiles: Array[Vector2i] = [_tile()]
		out.append(LandArea.buy(tiles))
	elif roll < 96:
		var t: Vector2i = _tile()
		out.append(RideArea.ride_place(str(_pick(_flat)), t.x, t.y, rng.randi_range(0, 3)))
	elif roll < 104:
		out.append(_gate())
	elif roll < 112:
		var rid: int = _id(park.rides.ids)
		match rng.randi_range(0, 9):
			0, 1:
				out.append(RideArea.ride_open(rid))
			2:
				out.append(RideArea.ride_close(rid))
			3:
				out.append(RideArea.ride_test(rid, rng.randi_range(0, 1) == 1))
			4:
				out.append(RideArea.ride_rename(rid, "Ride %d" % rng.randi_range(1, 99)))
			5:
				out.append(RideArea.ride_demolish(rid))
			6:
				out.append(RideArea.ride_clear(rid))
			7:
				out.append(RideArea.ride_undemolish(rid))
			8:
				out.append(RideArea.ride_demolish_cancel(rid))
			_:
				out.append(RideArea.ride_gate_remove(rid, ["entrance", "exit"][rng.randi_range(0, 1)]))
	elif roll < 118:
		out.append(_ride_set())
	elif roll < 124:
		var t: Vector2i = _tile()
		out.append(RideArea.stall_place(str(_pick(_stall_defs)), t.x, t.y, rng.randi_range(0, 3)))
	elif roll < 128:
		var sid: int = _id(park.stalls.ids)
		match rng.randi_range(0, 4):
			0:
				out.append(RideArea.stall_price(sid, rng.randi_range(0, 2000)))
			1:
				out.append(RideArea.stall_open(sid, rng.randi_range(0, 1) == 1))
			2:
				out.append(RideArea.stall_demolish(sid))
			3:
				out.append(RideArea.stall_undemolish(sid))
			_:
				out.append(RideArea.stall_price(sid, rng.randi_range(-5, 5)))
	elif roll < 134:
		var t: Vector2i = _tile()
		out.append(TrackArea.track_start(str(_pick(focus_types if not focus_types.is_empty() else _tracked)), t.x, t.y,
			w.tile_low(t) + [0, 0, 2, 4][rng.randi_range(0, 3)], rng.randi_range(0, 3), rng.randi_range(2, 8)))
	elif roll < 156:
		out.append(_track_piece())
	elif roll < 160:
		var rid: int = _tracked_ride()
		match rng.randi_range(0, 5):
			0, 1:
				out.append(TrackArea.track_remove_last(rid, rng.randi_range(0, 3) > 0))
			2:
				var close: Dictionary = TrackBuilder.close_circuit(park, rid) if park.rides.ride(rid) != null and park.rides.ride(rid).track != null else {}
				if not close.is_empty():
					out.append(close)
			3:
				out.append(TrackArea.track_trains(rid, rng.randi_range(1, 4), rng.randi_range(1, 8)))
			4:
				out.append(TrackArea.track_speed(rid, ["lift", "launch", "drive"][rng.randi_range(0, 2)], rng.randi_range(0, 300)))
			_:
				var r: Ride = park.rides.ride(rid)
				var seg: int = r.track.segments[rng.randi_range(0, r.track.segments.size() - 1)].id if r != null and r.track != null and not r.track.segments.is_empty() else 1
				out.append(TrackArea.track_modify(rid, seg, str(_pick(TrackArea.MODIFIERS)), rng.randi_range(0, 100)))
	elif roll < 162:
		if not _designs.is_empty():
			var t: Vector2i = _tile()
			var design: TrackDesign = lib.designs[str(_pick(_designs))]
			out.append(DesignArea.design_place(design.to_dict(), t.x, t.y, w.tile_low(t), rng.randi_range(0, 3)))
	elif roll < 172:
		out.append(_staff())
	elif roll < 182:
		out.append(_money())
	elif roll < 185:
		out.append(_fireworks())
	elif roll < 187:
		out.append({"type": str(_pick(ScenarioEditArea.TYPES)), "x": rng.randi_range(0, 47), "y": rng.randi_range(0, 47), "id": 1})
	elif roll < 200:
		var hostile: Dictionary = _hostile()
		if not hostile.is_empty():
			out.append(hostile)
	elif roll < 216:
		out.append(_wave())
	else:
		out.append(_path_stroke())
	for c: Dictionary in out:
		_recent.append(c.duplicate(true))
		if _recent.size() > 60:
			_recent.pop_front()
	return out


## The commands added on 2026-12-24 (FEATURES waves 1 and 2): extras,
## overhaul, recipes, today's special, track effects, paint, the shuttle
## operation, sign words and tables with parasols.
func _wave() -> Dictionary:
	var rid: int = _id(park.rides.ids)
	var sid: int = _id(park.stalls.ids)
	match rng.randi_range(0, 14):
		0:
			return RideArea.ride_extra(rid, str(_pick(RideStore.EXTRA_IDS)) if rng.randi_range(0, 9) > 0 else "x")
		1:
			return RideArea.ride_overhaul(rid)
		2:
			return RideArea.stall_recipe(sid, str(_pick(StallRecipes.IDS)) if rng.randi_range(0, 9) > 0 else "y")
		3:
			return ParkArea.stall_special(sid if rng.randi_range(0, 4) > 0 else 0)
		4:
			var r: Ride = park.rides.ride(_tracked_ride())
			var seg: int = 1
			if r != null and r.track != null and not r.track.segments.is_empty():
				seg = r.track.segments[rng.randi_range(0, r.track.segments.size() - 1)].id
			return TrackArea.track_fx(r.id if r != null else rid, seg, rng.randi_range(-1, TrackRide.FX_NAMES.size()), rng.randi_range(-1, 4))
		5:
			return RideArea.ride_paint(rid, _paint())
		6:
			return RideArea.stall_paint(sid, _paint())
		7:
			return WorldArea.scenery_paint(_id(park.world.scenery_ids), _paint())
		8:
			return TrackArea.track_operation(_tracked_ride(), ["circuit", "shuttle", "loop"][rng.randi_range(0, 2)])
		9:
			var words: Array = ["Welcome", "Coasters this way \n and more words than fit", "", "\u0007 bell", "Food"]
			return WorldArea.scenery_text(_id(park.world.scenery_ids), str(_pick(words)))
		10:
			var t: Vector2i = _tile()
			return WorldArea.scenery_place("text_sign", t.x, t.y, rng.randi_range(0, 3))
		11, 12:
			return _face_piece()
		13:
			return WorldArea.item_place(_id(park.world.paths.ids), rng.randi_range(0, 3), "signpost")
	return WorldArea.item_place(_id(park.world.paths.ids), rng.randi_range(0, 3), "parasol_table")


## A poster, awning or neon sign (FEATURES F26) on a wall that stands, from
## its own tile or the one across, on either face; now and then a bad face,
## a level with no wall, or a bare edge.
func _face_piece() -> Dictionary:
	var def_id: String = str(_pick(_faces))
	var walls: PackedInt32Array = PackedInt32Array()
	for id: int in park.world.scenery_ids:
		var s: Dictionary = park.world.scenery[id]
		if s.has("edge") and not s.has("face"):
			walls.append(id)
	var t: Vector2i = _tile()
	var side: int = rng.randi_range(0, 3)
	var level: int = rng.randi_range(0, 3)
	if not walls.is_empty() and rng.randi_range(0, 9) > 0:
		var wall: Dictionary = park.world.scenery[int(_pick(walls))]
		t = wall["tile"]
		side = int(wall["edge"])
		level = int(wall["level"])
		if rng.randi_range(0, 1) == 0:
			t += World.DIRS[side]
			side = (side + 2) % 4
	var face: int = rng.randi_range(0, 1) if rng.randi_range(0, 19) > 0 else [-1, 2, 7][rng.randi_range(0, 2)]
	var c: Dictionary = WorldArea.scenery_place_face(def_id, t.x, t.y, side, level, face, _paint() if rng.randi_range(0, 3) == 0 else [])
	if rng.randi_range(0, 29) == 0:
		c.erase("level")
	return c


## Four paint slots, now and then one out of range.
func _paint() -> Array:
	var out: Array = []
	for i: int in PaintPalette.SLOTS:
		out.append(rng.randi_range(-1, PaintPalette.count() - 1) if rng.randi_range(0, 19) > 0 else rng.randi_range(-3, 99))
	return out


func _path_stroke() -> Dictionary:
	var w: World = park.world
	var start: Vector2i = _tile()
	var dir: int = rng.randi_range(0, 3)
	var queue: bool = rng.randi_range(0, 99) < 25
	# A queue from a ride's entrance, going out from it.
	if queue and not park.rides.ids.is_empty():
		var r: Ride = park.rides.ride(int(_pick(park.rides.ids)))
		if r != null and w.in_map(r.entrance):
			dir = r.entrance_dir
			start = r.entrance + World.DIRS[dir]
	var mode: int = rng.randi_range(0, 99)
	var lift: int = 0
	if mode < 12:
		lift = PathNode.SLOPE_RISE * rng.randi_range(1, 3)
	elif mode < 20 and park.world.underground:
		lift = -PathNode.SLOPE_RISE * rng.randi_range(2, 5)
	var tiles: Array = []
	var t: Vector2i = start
	for i: int in rng.randi_range(1, 6):
		if not w.in_map(t):
			break
		if lift == 0:
			var g: Array = WorldArea.ground_tile(w, t)
			if g.is_empty():
				break
			tiles.append(g)
		else:
			var slope: int = -1
			if rng.randi_range(0, 99) < 20:
				slope = [dir, (dir + 2) % 4][rng.randi_range(0, 1)]
			tiles.append([t.x, t.y, maxi(0, w.tile_low(t) + lift), slope])
		if rng.randi_range(0, 99) < 15:
			dir = (dir + [1, 3][rng.randi_range(0, 1)]) % 4
		t += World.DIRS[dir]
	if tiles.is_empty():
		tiles.append([start.x, start.y, w.tile_low(start), -1])
	return WorldArea.path_place(tiles, PathNode.KIND_QUEUE if queue else PathNode.KIND_PATH, str(_pick(PATH_STYLES)))


func _edge_row() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var t: Vector2i = _tile()
	var along: int = rng.randi_range(0, 3)
	var side: int = (along + [1, 3][rng.randi_range(0, 1)]) % 4
	var def_id: String = str(_pick(_edges))
	var level: int = [-1, -1, -1, 0, 1, 2, 3][rng.randi_range(0, 6)]
	for i: int in rng.randi_range(1, 6):
		var at: Vector2i = t + World.DIRS[along] * i
		out.append(WorldArea.scenery_place_edge(def_id, at.x, at.y, side, level))
	# Sometimes a box: walls on all four sides of one tile.
	if rng.randi_range(0, 99) < 20:
		for s: int in 4:
			out.append(WorldArea.scenery_place_edge(def_id, t.x, t.y, s, -1))
	return out


func _roof() -> Dictionary:
	var w: World = park.world
	var t: Vector2i = _tile()
	for i: int in 6:
		if w.scenery_ids.is_empty():
			break
		var item: Dictionary = w.scenery_item(int(_pick(w.scenery_ids)))
		if item.has("edge"):
			t = item["tile"]
			break
	var c: Dictionary = WorldArea.scenery_place(str(_pick(_roofs)), t.x, t.y, rng.randi_range(0, 3))
	if rng.randi_range(0, 99) < 30:
		c["level"] = rng.randi_range(0, 4)
	return c


func _gate() -> Dictionary:
	var rid: int = _id(park.rides.ids)
	var r: Ride = park.rides.ride(rid)
	var tiles: Array[Vector2i] = []
	var station: int = 0
	if r != null and r.track != null:
		var s: Vector2i = r.track.station_tile
		for i: int in r.track.station_length:
			tiles.append(s + World.DIRS[r.track.station_dir] * i)
		if not r.platforms.is_empty() and rng.randi_range(0, 99) < 20:
			station = rng.randi_range(1, r.platforms.size())
	elif r != null:
		tiles = r.tiles
	if tiles.is_empty():
		tiles.append(_tile())
	var base: Vector2i = tiles[rng.randi_range(0, tiles.size() - 1)]
	var d: int = rng.randi_range(0, 3)
	var at: Vector2i = base + World.DIRS[d]
	return RideArea.ride_gate(rid, ["entrance", "exit"][rng.randi_range(0, 1)], at.x, at.y, d, station)


func _ride_set() -> Dictionary:
	var key: String = str(_pick(RideArea.SET_KEYS))
	var ranges: Dictionary = {"price": [0, 2000], "duration_s": [5, 400], "power": [0, 12], "laps": [0, 8], "min_wait_s": [0, 200],
		"max_wait_s": [0, 200], "load_rule": [0, 5], "inspect_days": [0, 40], "boats": [0, 20]}
	var r: Array = ranges.get(key, [0, 10])
	return RideArea.ride_set(_id(park.rides.ids), key, rng.randi_range(int(r[0]), int(r[1])))


func _tracked_ride() -> int:
	var list: PackedInt32Array = PackedInt32Array()
	for rid: int in park.rides.ids:
		var r: Ride = park.rides.ride(rid)
		if r != null and r.track != null:
			list.append(rid)
	return _id(list)


## A step of a focused run (focus_pieces): mostly a piece on a track of the
## focus types, now and then a new track of one of them, the last piece
## taken off, the way home, trains or a few ticks.
func _focus_step() -> Dictionary:
	var rid: int = _tracked_ride()
	var r: Ride = park.rides.ride(rid)
	var roll: int = rng.randi_range(0, 99)
	if r == null or r.track == null or roll < 10:
		var t: Vector2i = _tile()
		return TrackArea.track_start(str(_pick(focus_types if not focus_types.is_empty() else _tracked)), t.x, t.y,
			park.world.tile_low(t) + [0, 4, 12, 24, 40][rng.randi_range(0, 4)], rng.randi_range(0, 3), rng.randi_range(2, 8))
	if roll < 16:
		return TrackArea.track_remove_last(rid, rng.randi_range(0, 3) > 0)
	if roll < 19:
		var close: Dictionary = TrackBuilder.close_circuit(park, rid)
		if not close.is_empty():
			return close
	if roll < 22:
		return TrackArea.track_trains(rid, rng.randi_range(1, 4), rng.randi_range(1, 8))
	return _track_piece()


func _track_piece() -> Dictionary:
	var rid: int = _tracked_ride()
	var r: Ride = park.rides.ride(rid)
	var front: bool = rng.randi_range(0, 99) < 80
	var piece: String = str(_pick(_pieces))
	if r != null and r.track != null and rng.randi_range(0, 99) < 75:
		var slope: int = 0
		var bank: int = 0
		if not r.track.segments.is_empty():
			# Segment 0 is the station, then the front pieces, then the back
			# pieces from the far end in.
			var t: TrackRide = r.track
			var at: int = (t.front_count if front else (t.segments.size() - 1 if t.back_count > 0 else 0))
			var last: TrackSegment = t.segments[clampi(at, 0, t.segments.size() - 1)]
			var p: TrackPiece = TrackCatalog.piece(last.piece)
			if p != null:
				slope = p.slope_out if front else p.slope_in
				bank = p.bank_out if front else p.bank_in
		var fits: Array[TrackPiece] = TrackCatalog.entering(slope, bank)
		if not focus_pieces.is_empty():
			var mine: Array[TrackPiece] = []
			for q: TrackPiece in fits:
				if focus_pieces.has(q.id) and TrackBuilder.piece_allowed(park, r.def, q):
					mine.append(q)
			if not mine.is_empty() and rng.randi_range(0, 99) < 70:
				fits = mine
		if not fits.is_empty():
			piece = fits[rng.randi_range(0, fits.size() - 1)].id
	var modifier: String = "" if rng.randi_range(0, 99) < 80 else str(_pick(TrackArea.MODIFIERS))
	return TrackArea.track_build(rid, front, piece, modifier, rng.randi_range(0, 60) if modifier == "brake" or modifier == "block" else 0)


func _staff() -> Dictionary:
	var mid: int = _id(park.staff.ids)
	match rng.randi_range(0, 9):
		0, 1, 2:
			return StaffArea.staff_hire(str(_pick(StaffStore.KINDS)))
		3:
			return StaffArea.staff_fire(mid)
		4:
			return StaffArea.staff_train(mid)
		5, 6:
			var cells: Array = []
			var c: Vector2i = Vector2i(rng.randi_range(0, 11), rng.randi_range(0, 11))
			for i: int in rng.randi_range(0, 6):
				cells.append([clampi(c.x + rng.randi_range(-1, 1), 0, 11), clampi(c.y + rng.randi_range(-1, 1), 0, 11)])
			return StaffArea.staff_zone(mid, cells)
		7:
			return StaffArea.staff_zone_copy(mid, [_id(park.staff.ids)])
		8:
			return StaffArea.staff_duty(mid, str(_pick(StaffStore.DUTIES)), rng.randi_range(0, 1) == 1)
		_:
			return StaffArea.staff_costume(mid, str(_pick(StaffStore.COSTUMES)))


func _money() -> Dictionary:
	match rng.randi_range(0, 11):
		0:
			return ParkArea.park_open(rng.randi_range(0, 3) > 0)
		1:
			return ParkArea.park_rename("Park %d" % rng.randi_range(1, 99))
		2:
			return ParkArea.entrance_fee(rng.randi_range(0, 5000))
		3:
			return ParkArea.take_loan(rng.randi_range(1, 50) * 100000)
		4:
			return ParkArea.repay_loan(rng.randi_range(1, 50) * 100000)
		5:
			return ParkArea.set_research(rng.randi_range(0, 3))
		6:
			return ParkArea.set_research_priority(str(_pick(Research.CATEGORIES)), rng.randi_range(0, 1) == 1)
		7, 8:
			var stall: String = str(_pick(_stall_defs))
			return ParkArea.start_campaign(str(_pick(Marketing.TYPES)), rng.randi_range(1, 6), _id(park.rides.ids), stall)
		9:
			return ParkArea.stop_campaign(rng.randi_range(1, 20))
		_:
			return ParkArea.park_open(true)


func _fireworks() -> Dictionary:
	match rng.randi_range(0, 3):
		0:
			var tracks: PackedStringArray = lib.show_track_ids()
			return FireworksArea.show_add("Show %d" % rng.randi_range(1, 9), str(_pick(tracks)) if not tracks.is_empty() else "")
		1:
			return FireworksArea.show_delete(rng.randi_range(0, 5))
		_:
			var cues: Array[Dictionary] = []
			for i: int in rng.randi_range(1, 4):
				cues.append(FireworksArea.cue(rng.randi_range(0, 120000), rng.randi_range(0, 20), str(_pick(Fireworks.EFFECTS)),
					str(_pick(Fireworks.COLORS)), str(_pick(Fireworks.HEIGHTS))))
			return FireworksArea.cue_add(rng.randi_range(0, 5), cues)


## A recent command with one field made hostile.
func _hostile() -> Dictionary:
	if _recent.is_empty():
		return {}
	var c: Dictionary = (_pick(_recent) as Dictionary).duplicate(true)
	var keys: Array = c.keys()
	keys.sort()
	var key: Variant = _pick(keys)
	if key == "type" and rng.randi_range(0, 3) > 0:
		return {}
	if rng.randi_range(0, 99) < 15:
		c.erase(key)
	else:
		c[key] = HOSTILE[rng.randi_range(0, HOSTILE.size() - 1)]
	stats["hostile"] += 1
	return c
