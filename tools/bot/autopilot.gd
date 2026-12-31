# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The autopilot bot. It plays the Phase 2 slice (SCENARIOS 24, Clover Meadow)
## through commands only: Park.execute with the typed constructors, and
## TrackBuilder for the coaster. It never touches park state directly. It only
## reads state to decide what to do next, the same way the HUD does.
##
## Call act(park) once per tick, before park.tick(), or call run(). Every
## command it sends is recorded in `log`, so Replay can play the same park
## again. Failed commands are recorded too, with their error code.
##
## Layout (tiles, x east, y south). The start path is the road from the gate
## at (24, 40) north to (24, 30) and a crossbar on row 30 from x 18 to x 30.
##   Flat rides stand north of the crossbar, body y 24 to 26, entrance and
##   exit on y 27, queue and exit path on y 28 and 29. They sit at x 19
##   (carousel), 23 (cups), 11 (ship), then 7 (second carousel) and 4 (second
##   cups). Nothing stands east of x 25, where the coaster needs room.
##   Stalls stand south of the crossbar on y 31, counter facing north.
##   The coaster is the reference coaster of data/balance/reference_coaster.json
##   (SCENARIOS 24.3): station x 34, y 24 to 29 heading north, gates and paths
##   as the file says. A second builder, _build_circuit_coaster, makes a small
##   ride and lets TrackBuilder.close_circuit finish it. One test uses it.
##
## Two ways to play. The default is fast: everything on the first day, the
## coaster as soon as the cash is there. With human = true the bot acts like
## a person: one action every 10 to 15 real seconds (200 to 300 ticks at 1x),
## in the order of SCENARIOS 24.2, and the coaster one piece at a time as soon
## as the cash is there.

@warning_ignore_start("integer_division")

const TICKS_PER_DAY: int = SimClock.TICKS_PER_DAY
const TICKS_PER_MONTH: int = SimClock.TICKS_PER_MONTH

## What the bot keeps in hand before it spends on a second ride, in cents.
const RESERVE: int = 600000
## Cash the bot wants before it starts the coaster, in cents.
const COASTER_CASH: int = 2400000
const COASTER_X: int = 12
const COASTER_Y: int = 10
const CROSSBAR_Y: int = 30
const FLAT_Y: int = 24
const SHIP_X: int = 11
## Cash the human bot wants before it starts the reference coaster: its cost
## ($9,846 with gates and paths) and a little over.
const HUMAN_COASTER_CASH: int = 1150000
## Ticks between two human actions: 10 to 15 seconds at 20 ticks a second.
const HUMAN_GAPS: Array[int] = [240, 200, 300, 260, 220, 280]
const REFERENCE_KEY: String = "reference_coaster"

## Called with the park at the end of every game day (after the tick that
## ends it). The soak and the tests hang their checks here.
var day_hook: Callable = Callable()
## {"tick": int, "command": Dictionary, "ok": bool}, in order.
var log: Array[Dictionary] = []
## The first failures in full: {"tick", "type", "error", "data"}.
var failures: Array[Dictionary] = []
## "type:error" to a count, every failure.
var failure_counts: Dictionary[String, int] = {}
## One row per month, see _month_row().
var months: Array[Dictionary] = []
## Event kind to a count, drained from park.events every day.
var event_counts: Dictionary[String, int] = {}
## Plain lines about what the bot did and why.
var notes: PackedStringArray = PackedStringArray()
## none, waiting, building, testing, open or failed.
var coaster_state: String = "none"
var coaster_id: int = 0
var commands_sent: int = 0
## Ride ids by name ("carousel_1", "cups_1", "ship_1", "carousel_2", "cups_2").
var named_rides: Dictionary[String, int] = {}

var _started: bool = false
var _coaster_step: int = 0
var _coaster_base_height: float = 0.0
var _coaster_step_pieces: int = 0
var _coaster_step_heading: int = 0
var _coaster_retries: int = 0
var _extras_done: Dictionary[String, bool] = {}
var _queue: Array[Dictionary] = []
var _next_action: int = 0
var _ref_scenario: String = ""
## Probing aid: stop the coaster script after this many steps.
var max_steps: int = 4
## Play like a person, see the header.
var human: bool = false
## Actions the human bot has taken.
var actions_taken: int = 0
## How high the lift hill goes above the station, in meters.
var lift_height: int = 9


# Driving ---------------------------------------------------------------------

## Advances the park by count ticks, acting before each one.
func run(park: Park, count: int) -> void:
	for i: int in count:
		act(park)
		park.tick()
		var t: int = park.clock.tick
		if t % TICKS_PER_DAY == 0:
			_drain_events(park)
			if t % TICKS_PER_MONTH == 0:
				months.append(_month_row(park))
			if day_hook.is_valid():
				day_hook.call(park)


## Decides and sends commands for this tick. Does something only on the first
## call and at the start of a game day.
func act(park: Park) -> void:
	if human:
		_act_human(park)
		return
	var t: int = park.clock.tick
	if not _started:
		_started = true
		_setup(park)
		return
	if t % TICKS_PER_DAY != 0:
		return
	_daily(park)


# The first day -----------------------------------------------------------------

func _setup(park: Park) -> void:
	_note(park, "setup: paths, three flat rides, stalls, restroom, benches, bins, staff")
	# Start path comes with the scenario. First the flat rides in a row north of the crossbar.
	_flat_ride(park, "carousel_1", "carousel", 19)
	_flat_ride(park, "cups_1", "spinning_cups", 23)
	_flat_ride(park, "ship_1", "swinging_ship", SHIP_X)
	# Stalls south of the crossbar, counters facing north (rot 0).
	_stall(park, "burger_stall", 19, CROSSBAR_Y + 1, 0)
	_stall(park, "soft_drink_stall", 21, CROSSBAR_Y + 1, 0)
	_stall(park, "fries_stall", 27, CROSSBAR_Y + 1, 0)
	_stall(park, "restroom", 29, CROSSBAR_Y + 1, 0)
	# Benches and bins along the paths.
	_item(park, Vector2i(22, CROSSBAR_Y), "bench", [0, 2])
	_item(park, Vector2i(26, CROSSBAR_Y), "bench", [0, 2])
	_item(park, Vector2i(20, CROSSBAR_Y), "litter_bin", [0, 2])
	_item(park, Vector2i(28, CROSSBAR_Y), "litter_bin", [0, 2])
	_item(park, Vector2i(24, 36), "bench", [1, 3])
	_item(park, Vector2i(24, 34), "litter_bin", [3, 1])
	# Staff.
	_do(park, StaffArea.staff_hire("handyman"))
	_do(park, StaffArea.staff_hire("handyman"))
	_do(park, StaffArea.staff_hire("mechanic"))
	# Open the rides and the park.
	for key: String in named_rides:
		_do(park, RideArea.ride_open(named_rides[key]))
	_do(park, ParkArea.park_open(true))
	coaster_state = "waiting"


# Each day ---------------------------------------------------------------------

func _daily(park: Park) -> void:
	var day: int = park.clock.day()
	if coaster_state == "waiting" and park.finance.cash >= COASTER_CASH:
		if _track_ready(park):
			_build_reference_coaster(park)
		else:
			_note(park, "coaster: track commands are not built yet, skipping the coaster")
			coaster_state = "skipped"
	elif coaster_state == "built":
		var test: CommandResult = _do(park, RideArea.ride_test(coaster_id, true))
		if test.ok:
			coaster_state = "testing"
			_note(park, "coaster: testing")
		else:
			_coaster_fail(park, "ride_test refused: %s" % test.error)
	elif coaster_state == "testing":
		_watch_coaster_test(park)
	if day == 1:
		_adjust_prices(park)
	_expand(park)
	_staffing(park)


func _expand(park: Park) -> void:
	if park.clock.day() != 1 and park.clock.day() != 5:
		return
	var cash: int = park.finance.cash
	var coaster_pending: bool = coaster_state == "waiting" or coaster_state == "building" or coaster_state == "testing"
	# A second carousel, then a second set of cups, once the money is there.
	if not _extras_done.has("carousel_2"):
		var cost: int = _ride_cost(park, "carousel") + 40000
		if not coaster_pending and cash >= cost + RESERVE:
			_extras_done["carousel_2"] = true
			_note(park, "expand: second carousel")
			_flat_ride(park, "carousel_2", "carousel", 7)
			if named_rides.has("carousel_2"):
				_do(park, RideArea.ride_open(named_rides["carousel_2"]))
			return
	if not _extras_done.has("cups_2"):
		var cost2: int = _ride_cost(park, "spinning_cups") + 40000
		if not coaster_pending and cash >= cost2 + RESERVE and _extras_done.has("carousel_2"):
			_extras_done["cups_2"] = true
			_note(park, "expand: second spinning cups")
			_flat_ride(park, "cups_2", "spinning_cups", 4)
			if named_rides.has("cups_2"):
				_do(park, RideArea.ride_open(named_rides["cups_2"]))
			return
	if not _extras_done.has("restroom_2") and cash >= 400000 + RESERVE and park.guests.in_park >= 120:
		_extras_done["restroom_2"] = true
		_note(park, "expand: second restroom and a second drink stall")
		_stall(park, "restroom", 17, CROSSBAR_Y + 1, 0)
		_stall(park, "soft_drink_stall", 25, CROSSBAR_Y + 1, 0)


func _staffing(park: Park) -> void:
	if park.clock.day() != 3:
		return
	var handymen: int = 0
	var mechanics: int = 0
	for id: int in park.staff.ids:
		var member: StaffMember = park.staff.member(id)
		if member == null:
			continue
		if member.kind == "handyman":
			handymen += 1
		elif member.kind == "mechanic":
			mechanics += 1
	if park.guests.in_park > 100 * handymen and park.finance.cash > 300000 + RESERVE and handymen < 6:
		_note(park, "staff: another handyman for %d guests" % park.guests.in_park)
		_do(park, StaffArea.staff_hire("handyman"))
	if park.rides.ids.size() > 4 * mechanics and park.finance.cash > 300000 + RESERVE and mechanics < 3:
		_note(park, "staff: another mechanic for %d rides" % park.rides.ids.size())
		_do(park, StaffArea.staff_hire("mechanic"))


## Raise the price of a ride with a long line. Lower the price of one that
## nobody rides. Stalls follow their sales. Steps are 30 cents, so a price
## stays a multiple of 10 cents.
func _adjust_prices(park: Park) -> void:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.state != Ride.State.OPEN or r.def.kind == "tracked":
			continue
		var fair: int = park.rides.fair_price(park, r)
		var cap: int = park.rides.queue_capacity(r)
		if cap > 0 and r.queue.size() * 10 >= cap * 7 and r.price < fair * 11 / 10:
			_do(park, RideArea.ride_set(id, "price", r.price + 30))
		elif r.queue.size() == 0 and r.riders_last_month == 0 and r.price >= 30 and r.opened_tick >= 0 and park.clock.tick - r.opened_tick > TICKS_PER_MONTH:
			_do(park, RideArea.ride_set(id, "price", r.price - 30))
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s == null or s.def.kind == "restroom":
			continue
		var fair_stall: int = park.stalls.fair_price(park, s)
		if s.price > fair_stall:
			_do(park, RideArea.stall_price(id, fair_stall - fair_stall % 10))
			continue
		if s.sold_last_month == 0 and s.price >= 30 and park.clock.month_count() >= 2:
			_do(park, RideArea.stall_price(id, s.price - 30))


# The flat ride, stalls and items ------------------------------------------------

func _ride_cost(park: Park, def_id: String) -> int:
	var def: RideDef = park.defs.ride(def_id)
	return def.build_cost if def != null else 1000000000


## A flat ride with its body on y 24 and below, entrance under its west end and
## exit under its east end, a queue of two tiles under the entrance and a path
## of two tiles under the exit, both joined to the crossbar on y 30. The
## crossbar is lengthened first when the ride stands past its end.
func _flat_ride(park: Park, key: String, def_id: String, x: int) -> void:
	var def: RideDef = park.defs.ride(def_id)
	if def == null:
		_do(park, RideArea.ride_place(def_id, x, FLAT_Y, 0))
		return
	var w: int = def.footprint.x
	var h: int = def.footprint.y
	var row: Array = []
	for px: int in range(mini(x, 24), maxi(x + w - 1, 24) + 1):
		row.append(Vector2i(px, CROSSBAR_Y))
	_lay_path(park, row, PathNode.KIND_PATH)
	var body: Array = []
	for yy: int in h:
		for xx: int in w:
			body.append(Vector2i(x + xx, FLAT_Y + yy))
	_clear_tiles(park, body, 8)
	var result: CommandResult = _do(park, RideArea.ride_place(def_id, x, FLAT_Y, 0))
	if not result.ok:
		return
	var ride_id: int = int(result.data.get("id", 0))
	named_rides[key] = ride_id
	var gate_y: int = FLAT_Y + h
	var exit_x: int = x + w - 1
	_clear_tiles(park, [Vector2i(x, gate_y), Vector2i(exit_x, gate_y)], 5)
	_do(park, RideArea.ride_gate(ride_id, "entrance", x, gate_y, 2))
	_do(park, RideArea.ride_gate(ride_id, "exit", exit_x, gate_y, 2))
	var queue_tiles: Array = []
	var exit_tiles: Array = []
	for py: int in range(CROSSBAR_Y - 1, gate_y, -1):
		queue_tiles.append(Vector2i(x, py))
		exit_tiles.append(Vector2i(exit_x, py))
	_lay_path(park, queue_tiles, PathNode.KIND_QUEUE)
	_lay_path(park, exit_tiles, PathNode.KIND_PATH)


func _stall(park: Park, def_id: String, x: int, y: int, rot: int) -> void:
	_clear_tiles(park, [Vector2i(x, y)], 5)
	_do(park, RideArea.stall_place(def_id, x, y, rot))


## Puts a bench or a bin on a path node. Tries each edge until one works.
func _item(park: Park, tile: Vector2i, def_id: String, edges: Array) -> void:
	var nodes: Array[PathNode] = park.world.paths.nodes_at(tile)
	if nodes.is_empty():
		return
	for edge: int in edges:
		var command: Dictionary = WorldArea.item_place(nodes[0].id, edge, def_id)
		if park.check(command).ok:
			_do(park, command)
			return
	# Every edge failed: send the first so the failure is on record.
	_do(park, WorldArea.item_place(nodes[0].id, int(edges[0]), def_id))


## Lays path or queue tiles in stroke order. Tiles that already hold a path
## are skipped, and a gap starts a new stroke so each stroke is contiguous.
func _lay_path(park: Park, tiles: Array, kind: int) -> void:
	var stroke: Array = []
	for t: Vector2i in tiles:
		if not park.world.paths.nodes_at(t).is_empty():
			if not stroke.is_empty():
				_send_stroke(park, stroke, kind)
				stroke = []
			continue
		_clear_tiles(park, [t], PathNode.CLEARANCE)
		stroke.append([t.x, t.y, park.world.tile_low(t), -1])
	if not stroke.is_empty():
		_send_stroke(park, stroke, kind)


func _send_stroke(park: Park, stroke: Array, kind: int) -> void:
	_do(park, WorldArea.path_place(stroke, kind, "paved"))


## Removes scenery in the way. The scenario's own trees go for free.
func _clear_tiles(park: Park, tiles: Array, clearance: int) -> void:
	for t: Vector2i in tiles:
		if not park.world.in_map(t):
			continue
		var z: int = park.world.tile_low(t)
		for attempt: int in 6:
			var blocker: Dictionary = park.world.element_blocker(t, z, z + clearance)
			if blocker.is_empty() or int(blocker.get("kind", -1)) != World.EL_SCENERY:
				break
			_do(park, WorldArea.scenery_remove(int(blocker["id"])))


# The coaster --------------------------------------------------------------------

## Each step: a name, the target for TrackBuilder, how it ends and the most
## pieces it may use. "stop" is one of: height_ge, height_le, flat_low,
## turned (heading changed by value quarter turns, right is positive),
## level (bank is 0), count.
func _coaster_script() -> Array[Dictionary]:
	return [
		{"name": "lift hill", "target": TrackBuilder.target(0, 1, 0, "medium", "", "lift"), "stop": "height_ge", "value": lift_height, "max": 16},
		{"name": "crest", "target": TrackBuilder.target(0, 0, 0, "medium", "", "lift"), "stop": "count", "value": 1, "max": 3},
		{"name": "banked turn", "target": TrackBuilder.target(1, 0, 1), "stop": "turned", "value": 2, "max": 8},
		{"name": "level out", "target": TrackBuilder.target(0, 0, 0), "stop": "level", "value": 0, "max": 4},
		{"name": "straight", "target": TrackBuilder.target(0, 0, 0), "stop": "count", "value": 1, "max": 2},
		{"name": "loop", "target": TrackBuilder.target(0, 0, 0, "medium", "vertical_loop"), "stop": "count", "value": 1, "max": 2},
		{"name": "left turn", "target": TrackBuilder.target(-1, 0, -1), "stop": "turned", "value": -1, "max": 6},
		{"name": "right turn", "target": TrackBuilder.target(1, 0, 1), "stop": "turned", "value": 1, "max": 6},
		{"name": "level again", "target": TrackBuilder.target(0, 0, 0), "stop": "level", "value": 0, "max": 4},
		{"name": "brakes", "target": TrackBuilder.target(0, 0, 0, "medium", "", "brake", 8), "stop": "count", "value": 2, "max": 3},
	]


## The reference coaster's plan for this scenario, from the balance data:
## {"station", "gates", "paths", "pieces", "trains", "cars", "ride"}, or an
## empty dictionary when the data or this scenario's entry is missing.
func _reference(park: Park) -> Dictionary:
	var data: Variant = park.defs.balance.get(REFERENCE_KEY)
	if not data is Dictionary:
		return {}
	var plan: Dictionary = data
	var where: Variant = plan.get(park.scenario.def.id)
	if not where is Dictionary or not plan.get("pieces") is Array:
		return {}
	var out: Dictionary = (where as Dictionary).duplicate(true)
	out["pieces"] = plan["pieces"]
	out["ride"] = str(plan.get("ride", "looping_coaster"))
	out["station_length"] = int(plan.get("station_length", 6))
	out["trains"] = int(plan.get("trains", 1))
	out["cars"] = int(plan.get("cars", 6))
	return out


func _track_ready(park: Park) -> bool:
	var plan: Dictionary = _reference(park)
	if plan.is_empty():
		return false
	var st: Dictionary = plan["station"]
	var z: int = park.world.tile_low(Vector2i(int(st["x"]), int(st["y"])))
	var probe: CommandResult = park.check(TrackArea.track_start(str(plan["ride"]), int(st["x"]), int(st["y"]), z, int(st["dir"]), int(plan["station_length"])))
	return probe.error != "unknown_command" and probe.error != "not_built"


## The whole reference coaster at once: station, every piece, the train, the
## gates and the paths. It is tested on the next game day.
func _build_reference_coaster(park: Park) -> void:
	coaster_state = "building"
	_note(park, "coaster: cash %d, building the reference coaster" % park.finance.cash)
	if not _ref_start(park):
		return
	var plan: Dictionary = _reference(park)
	var pieces: Array = plan["pieces"]
	for i: int in pieces.size():
		if not _ref_piece(park, i):
			return
	_ref_train(park)
	_ref_gates(park)
	_ref_paths(park)
	coaster_state = "built"
	_note(park, "coaster: built, waiting one tick to test")


func _ref_start(park: Park) -> bool:
	var plan: Dictionary = _reference(park)
	if plan.is_empty():
		_coaster_fail(park, "no reference coaster for %s in the balance data" % park.scenario.def.id)
		return false
	var st: Dictionary = plan["station"]
	var sx: int = int(st["x"])
	var sy: int = int(st["y"])
	var dir: int = int(st["dir"])
	var tiles: Array = []
	for i: int in int(plan["station_length"]):
		tiles.append(Vector2i(sx, sy) - World.DIRS[dir] * i)
	_clear_tiles(park, tiles, 8)
	var z: int = park.world.tile_low(Vector2i(sx, sy))
	var result: CommandResult = _do(park, TrackArea.track_start(str(plan["ride"]), sx, sy, z, dir, int(plan["station_length"])))
	if not result.ok:
		_coaster_fail(park, "track_start failed: %s" % result.error)
		return false
	coaster_id = int(result.data.get("id", 0))
	return true


## Builds piece number index of the list at the front end. A tree in the way
## is removed once.
func _ref_piece(park: Park, index: int) -> bool:
	var pieces: Array = _reference(park)["pieces"]
	var p: Dictionary = pieces[index]
	var command: Dictionary = TrackArea.track_build(coaster_id, true, str(p["piece"]), str(p.get("modifier", "")), int(p.get("brake_speed", 0)))
	var result: CommandResult = _do(park, command)
	if not result.ok:
		var blocker: Dictionary = result.data.get("blocker", {})
		if int(blocker.get("kind", -1)) == World.EL_SCENERY:
			_do(park, WorldArea.scenery_remove(int(blocker["id"])))
			result = _do(park, command)
	if not result.ok:
		_coaster_fail(park, "piece %d (%s) refused: %s" % [index + 1, str(p["piece"]), result.error])
		return false
	return true


func _ref_train(park: Park) -> void:
	var plan: Dictionary = _reference(park)
	_do(park, TrackArea.track_trains(coaster_id, int(plan["trains"]), int(plan["cars"])))


func _ref_gates(park: Park) -> void:
	var plan: Dictionary = _reference(park)
	for g: Dictionary in plan["gates"]:
		_clear_tiles(park, [Vector2i(int(g["x"]), int(g["y"]))], 5)
		_do(park, RideArea.ride_gate(coaster_id, str(g["which"]), int(g["x"]), int(g["y"]), int(g["dir"])))


func _ref_paths(park: Park) -> void:
	var plan: Dictionary = _reference(park)
	for stroke: Dictionary in plan["paths"]:
		var tiles: Array = []
		for t: Array in stroke["tiles"]:
			tiles.append(Vector2i(int(t[0]), int(t[1])))
		_lay_path(park, tiles, PathNode.KIND_QUEUE if str(stroke["kind"]) == "queue" else PathNode.KIND_PATH)


# The human bot ----------------------------------------------------------------

## One minute of play at 1x is one game day, 1200 ticks.
func _human_plan() -> void:
	var m: int = TICKS_PER_DAY
	_queue = [
		{"at": 2 * m + 800, "what": "flat", "key": "carousel_1", "def": "carousel", "x": 19},
		{"at": 3 * m, "what": "open", "key": "carousel_1"},
		{"at": 4 * m + 900, "what": "stall", "def": "burger_stall", "x": 19},
		{"at": 5 * m, "what": "stall", "def": "soft_drink_stall", "x": 21},
		{"at": 5 * m + 800, "what": "flat", "key": "cups_1", "def": "spinning_cups", "x": 23},
		{"at": 6 * m, "what": "open", "key": "cups_1"},
		{"at": 7 * m + 600, "what": "flat", "key": "ship_1", "def": "swinging_ship", "x": SHIP_X},
		{"at": 8 * m, "what": "open", "key": "ship_1"},
		{"at": 9 * m, "what": "stall", "def": "restroom", "x": 29},
		{"at": 10 * m, "what": "hire", "kind": "handyman"},
		{"at": 10 * m, "what": "hire", "kind": "mechanic"},
		{"at": 11 * m, "what": "item", "def": "bench", "x": 22, "y": CROSSBAR_Y, "edges": [0, 2]},
		{"at": 11 * m, "what": "item", "def": "litter_bin", "x": 20, "y": CROSSBAR_Y, "edges": [0, 2]},
		{"at": 11 * m, "what": "stall", "def": "fries_stall", "x": 27},
		{"at": 11 * m, "what": "item", "def": "bench", "x": 24, "y": 36, "edges": [1, 3]},
		{"at": 11 * m, "what": "item", "def": "litter_bin", "x": 24, "y": 34, "edges": [3, 1]},
		{"at": 0, "what": "coaster_start", "cash": HUMAN_COASTER_CASH},
	]


func _act_human(park: Park) -> void:
	var t: int = park.clock.tick
	if not _started:
		_started = true
		_human_plan()
		_note(park, "human: the park is open, nothing built yet")
		coaster_state = "waiting"
		return
	if t % TICKS_PER_DAY == 0:
		if coaster_state == "testing":
			_watch_coaster_test(park)
		if day_blocked_or_idle(park):
			if park.clock.day() == 1:
				_adjust_prices(park)
			_expand(park)
			_staffing(park)
	if _queue.is_empty() or t < _next_action:
		return
	var item: Dictionary = _queue[0]
	if t < int(item["at"]):
		return
	if item.has("cash") and park.finance.cash < int(item["cash"]):
		return
	_queue.remove_at(0)
	_human_do(park, item)
	_next_action = t + HUMAN_GAPS[actions_taken % HUMAN_GAPS.size()]
	actions_taken += 1


## True when the plan is finished, or waiting for cash.
func day_blocked_or_idle(park: Park) -> bool:
	if _queue.is_empty():
		return true
	var head: Dictionary = _queue[0]
	return head.has("cash") and park.finance.cash < int(head["cash"]) and int(head["at"]) <= park.clock.tick


func _human_do(park: Park, item: Dictionary) -> void:
	match str(item["what"]):
		"flat":
			_flat_ride(park, str(item["key"]), str(item["def"]), int(item["x"]))
		"open":
			if named_rides.has(str(item["key"])):
				_do(park, RideArea.ride_open(named_rides[str(item["key"])]))
		"stall":
			_stall(park, str(item["def"]), int(item["x"]), CROSSBAR_Y + 1, 0)
		"hire":
			_do(park, StaffArea.staff_hire(str(item["kind"])))
		"item":
			_item(park, Vector2i(int(item["x"]), int(item["y"])), str(item["def"]), item["edges"])
		"coaster_start":
			_human_coaster_start(park)
		"coaster_piece":
			if not _ref_piece(park, int(item["index"])):
				_queue.clear()
		"coaster_train":
			_ref_train(park)
		"coaster_gates":
			_ref_gates(park)
		"coaster_paths":
			_ref_paths(park)
		"coaster_test":
			var test: CommandResult = _do(park, RideArea.ride_test(coaster_id, true))
			if test.ok:
				coaster_state = "testing"
				_note(park, "coaster: testing")
			else:
				_coaster_fail(park, "ride_test refused: %s" % test.error)


## The coaster is a person's longest job: the station, then one piece at a
## time, then the train, the gates, the paths and the test.
func _human_coaster_start(park: Park) -> void:
	coaster_state = "building"
	_note(park, "coaster: cash %d, building the reference coaster, one piece at a time" % park.finance.cash)
	if not _ref_start(park):
		return
	var pieces: Array = _reference(park)["pieces"]
	var more: Array[Dictionary] = []
	for i: int in pieces.size():
		more.append({"at": 0, "what": "coaster_piece", "index": i})
	more.append({"at": 0, "what": "coaster_train"})
	more.append({"at": 0, "what": "coaster_gates"})
	more.append({"at": 0, "what": "coaster_paths"})
	more.append({"at": 0, "what": "coaster_test"})
	_queue.append_array(more)


func _build_circuit_coaster(park: Park) -> void:
	coaster_state = "building"
	_note(park, "coaster: cash %d, building" % park.finance.cash)
	# The ground under the station and the first lift hill, then the start.
	var z: int = park.world.tile_low(Vector2i(COASTER_X, COASTER_Y))
	var station: Array = []
	for i: int in 6:
		station.append(Vector2i(COASTER_X + i, COASTER_Y))
	_clear_tiles(park, station, 8)
	var result: CommandResult = _do(park, TrackArea.track_start("looping_coaster", COASTER_X, COASTER_Y, z, 1, 6))
	if not result.ok:
		_coaster_fail(park, "track_start failed: %s" % result.error)
		return
	coaster_id = int(result.data.get("id", 0))
	var point: Dictionary = TrackBuilder.build_point(park, coaster_id, true)
	_coaster_base_height = float(point.get("height", 0.0))
	var script: Array[Dictionary] = _coaster_script()
	for step_index: int in mini(script.size(), max_steps):
		var step: Dictionary = script[step_index]
		if not _run_coaster_step(park, step):
			_note(park, "coaster: step '%s' stopped early, trying to close the circuit anyway" % str(step["name"]))
			break
		if str(step["name"]) == "crest" and not _run_drop(park):
			_note(park, "coaster: the first drop could not be levelled out")
			break
	# Close the circuit: the bot's one touch for the long way home.
	var close: Dictionary = TrackBuilder.close_circuit(park, coaster_id)
	if close.is_empty():
		_coaster_fail(park, "close_circuit found no route")
		return
	var closed: CommandResult = _do(park, close)
	if not closed.ok:
		_coaster_fail(park, "close_circuit command failed: %s" % closed.error)
		return
	# Entrance and exit, then the paths, laid after the circuit is closed so
	# they go around whatever route close_circuit chose.
	var gate_y: int = COASTER_Y - 1
	var exit_x: int = COASTER_X + 5
	_clear_tiles(park, [Vector2i(COASTER_X, gate_y), Vector2i(exit_x, gate_y)], 5)
	_do(park, RideArea.ride_gate(coaster_id, "entrance", COASTER_X, gate_y, 0))
	_do(park, RideArea.ride_gate(coaster_id, "exit", exit_x, gate_y, 0))
	var exit_tiles: Array = [Vector2i(exit_x, gate_y - 1), Vector2i(exit_x, gate_y - 2)]
	var queue_tiles: Array = [Vector2i(COASTER_X, gate_y - 2), Vector2i(COASTER_X, gate_y - 1)]
	_lay_path(park, exit_tiles, PathNode.KIND_PATH)
	_lay_path(park, queue_tiles, PathNode.KIND_QUEUE)
	var avoid: Array = []
	avoid.append_array(exit_tiles)
	avoid.append_array(queue_tiles)
	_lay_path(park, _route(park, exit_tiles[1], avoid), PathNode.KIND_PATH)
	_lay_path(park, _route(park, queue_tiles[0], avoid), PathNode.KIND_PATH)
	coaster_state = "built"
	_note(park, "coaster: built with close_circuit, waiting one tick to test")


## Tiles to lay so that start joins the park paths: a shortest walk over free,
## owned tiles from start to a tile that touches a path outside avoid. Empty
## when start already touches one, or when there is no way.
func _route(park: Park, start: Vector2i, avoid: Array) -> Array:
	if _touches_network(park, start, avoid):
		return []
	var parent: Dictionary[Vector2i, Vector2i] = {start: start}
	var frontier: Array[Vector2i] = [start]
	var head: int = 0
	while head < frontier.size():
		var here: Vector2i = frontier[head]
		head += 1
		for dir: int in 4:
			var next: Vector2i = here + World.DIRS[dir]
			if parent.has(next) or not _free_tile(park, next):
				continue
			parent[next] = here
			if _touches_network(park, next, avoid):
				var out: Array = []
				var at: Vector2i = next
				while at != start:
					out.push_front(at)
					at = parent[at]
				return out
			frontier.append(next)
	return []


func _free_tile(park: Park, t: Vector2i) -> bool:
	if not park.world.in_map(t) or not park.world.is_owned(t) or not park.world.paths.nodes_at(t).is_empty():
		return false
	var z: int = park.world.tile_low(t)
	return park.world.element_blocker(t, z, z + PathNode.CLEARANCE).is_empty()


func _touches_network(park: Park, t: Vector2i, avoid: Array) -> bool:
	for dir: int in 4:
		var n: Vector2i = t + World.DIRS[dir]
		if avoid.has(n) or not park.world.in_map(n):
			continue
		if not park.world.paths.nodes_at(n).is_empty():
			return true
	return false


## The first drop. The catalog's pieces drop by fixed heights, so the bot goes
## down one piece at a time and after each one tries the pieces that level out.
## If the leveling pieces do not fit above the ground, it takes them back and
## goes down one more piece.
func _run_drop(park: Park) -> bool:
	var steep: Dictionary = TrackBuilder.target(0, -1, 0)
	var flat: Dictionary = TrackBuilder.target(0, 0, 0)
	for round: int in 10:
		var here: Dictionary = TrackBuilder.build_point(park, coaster_id, true)
		_note(park, "drop round %d: height %.0f slope %d" % [round, float(here.get("height", 0.0)) - _coaster_base_height, int(here.get("slope", 0))])
		if _try_level_out(park, flat):
			_note(park, "coaster step 'first drop': levelled after %d down pieces" % round)
			return true
		var piece: Dictionary = TrackBuilder.next_piece(park, coaster_id, true, steep)
		if piece.is_empty() or not _do(park, piece).ok:
			break
	return _try_level_out(park, flat)


## Builds leveling pieces. Keeps them when the track ends flat and low. Takes
## them back otherwise.
func _try_level_out(park: Park, flat: Dictionary) -> bool:
	var built: int = 0
	var good: bool = false
	for i: int in 4:
		var point: Dictionary = TrackBuilder.build_point(park, coaster_id, true)
		if int(point.get("slope", 0)) == 0:
			var h: float = float(point.get("height", 0.0)) - _coaster_base_height
			good = h >= -0.5 and h <= 3.5
			break
		var piece: Dictionary = TrackBuilder.next_piece(park, coaster_id, true, flat)
		if piece.is_empty():
			break
		var checked: CommandResult = park.check(piece)
		_note(park, "  level piece %s: %s %s" % [str(piece.get("piece", "?")), str(checked.ok), checked.error])
		if not checked.ok:
			break
		_do(park, piece)
		built += 1
	var end: Dictionary = TrackBuilder.build_point(park, coaster_id, true)
	if int(end.get("slope", 0)) == 0 and not good:
		var h2: float = float(end.get("height", 0.0)) - _coaster_base_height
		good = h2 >= -0.5 and h2 <= 3.5
	if not good:
		for i: int in built:
			_do(park, TrackArea.track_remove_last(coaster_id, true))
	return good


## Builds pieces toward the step's target until it ends. False when no piece
## can be built.
func _run_coaster_step(park: Park, step: Dictionary) -> bool:
	var start_point: Dictionary = TrackBuilder.build_point(park, coaster_id, true)
	_coaster_step_heading = int(start_point.get("dir", 0))
	var target: Dictionary = step["target"]
	var limit: int = int(step["max"])
	var built: int = 0
	var attempts: int = 0
	var ok: bool = true
	while built < limit and attempts < limit * 2:
		attempts += 1
		var point: Dictionary = TrackBuilder.build_point(park, coaster_id, true)
		if bool(point.get("closed", false)):
			break
		if _step_done(step, point, built):
			break
		var piece: Dictionary = TrackBuilder.next_piece(park, coaster_id, true, target)
		if piece.is_empty():
			ok = false
			_note(park, "coaster: no piece toward the target in step '%s'" % str(step["name"]))
			break
		var result: CommandResult = _do(park, piece)
		if not result.ok:
			# Trees on the route are removed once, then the piece is tried again.
			var blocker: Dictionary = result.data.get("blocker", {})
			if int(blocker.get("kind", -1)) == World.EL_SCENERY:
				_do(park, WorldArea.scenery_remove(int(blocker["id"])))
				result = _do(park, piece)
			if not result.ok and result.error == "terrain" and step.has("fallback") and target != step["fallback"]:
				target = step["fallback"]
				continue
			if not result.ok:
				ok = false
				_note(park, "coaster: piece %s refused in step '%s': %s" % [str(piece.get("piece", "?")), str(step["name"]), result.error])
				break
		built += 1
	var end: Dictionary = TrackBuilder.build_point(park, coaster_id, true)
	_note(park, "coaster step '%s': %d pieces, height %.0f, slope %d, bank %d, heading %d" % [str(step["name"]), built, float(end.get("height", 0.0)) - _coaster_base_height, int(end.get("slope", 0)), int(end.get("bank", 0)), int(end.get("dir", 0))])
	return ok


func _step_done(step: Dictionary, point: Dictionary, built: int) -> bool:
	var height: float = float(point.get("height", 0.0)) - _coaster_base_height
	var slope: int = int(point.get("slope", 0))
	var bank: int = int(point.get("bank", 0))
	var heading: int = int(point.get("dir", 0))
	var value: int = int(step["value"])
	match str(step["stop"]):
		"height_ge":
			return height >= float(value)
		"height_le":
			return height <= float(value)
		"flat_low":
			return slope == 0 and height <= float(value) + 0.5
		"turned":
			var turned: int = ((heading - _coaster_step_heading) % 4 + 4) % 4
			return built > 0 and turned == ((value % 4) + 4) % 4
		"level":
			return bank == 0 and built > 0
		"count":
			return built >= value
	return true


func _watch_coaster_test(park: Park) -> void:
	var r: Ride = park.rides.ride(coaster_id)
	if r == null:
		_coaster_fail(park, "the coaster ride is gone")
		return
	match r.state:
		Ride.State.OPEN:
			coaster_state = "open"
			_note(park, "coaster: open, E %d I %d N %d" % [r.excitement, r.intensity, r.nausea])
		Ride.State.CLOSED:
			if r.test_fail != "":
				_coaster_fail(park, "test failed: %s" % r.test_fail)
			elif r.excitement >= 0:
				var result: CommandResult = _do(park, RideArea.ride_open(coaster_id))
				if result.ok:
					coaster_state = "open"
				else:
					_coaster_fail(park, "open refused: %s" % result.error)
		Ride.State.CRASHED, Ride.State.BROKEN:
			pass


func _coaster_fail(park: Park, why: String) -> void:
	coaster_state = "failed"
	_note(park, "coaster failed: %s" % why)


# Commands and records -------------------------------------------------------------

## Sends one command the way a tool does and records what happened.
func _do(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = park.execute(command)
	commands_sent += 1
	log.append({"tick": park.clock.tick, "command": command.duplicate(true), "ok": result.ok})
	if not result.ok:
		var key: String = "%s:%s" % [str(command.get("type", "?")), result.error]
		failure_counts[key] = failure_counts.get(key, 0) + 1
		if failures.size() < 80:
			failures.append({"tick": park.clock.tick, "type": str(command.get("type", "?")), "error": result.error, "data": result.data.duplicate(true), "command": command.duplicate(true)})
	return result


func _note(park: Park, text: String) -> void:
	notes.append("y%d m%d d%d: %s" % [park.clock.year(), park.clock.month() + 1, park.clock.day(), text])


func _drain_events(park: Park) -> void:
	for event: Dictionary in park.events.drain():
		var kind: String = str(event.get("kind", "?"))
		event_counts[kind] = event_counts.get(kind, 0) + 1


## The numbers for one month: guests, cash, open rides, the three most
## common thoughts, ratings of the coaster, and the scenario outcome.
func _month_row(park: Park) -> Dictionary:
	var open_rides: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN:
			open_rides += 1
	var thoughts: PackedStringArray = PackedStringArray()
	var summary: Array[Dictionary] = park.guests.thought_summary(park)
	for i: int in mini(3, summary.size()):
		thoughts.append("%s x%d" % [str(summary[i].get("text", "")), int(summary[i].get("count", 0))])
	var coaster_text: String = coaster_state
	var r2: Ride = park.rides.ride(coaster_id) if coaster_id > 0 else null
	if r2 != null and r2.excitement >= 0:
		coaster_text = "%s E%d I%d N%d" % [coaster_state, r2.excitement, r2.intensity, r2.nausea]
	return {
		"tick": park.clock.tick,
		"date": "y%d m%d" % [park.clock.year(), park.clock.month() + 1],
		"guests": park.guests.in_park,
		"cash": park.finance.cash,
		"rides": park.rides.ids.size(),
		"open_rides": open_rides,
		"stalls": park.stalls.ids.size(),
		"staff": park.staff.ids.size(),
		"arrivals": park.guests.arrivals_this_month,
		"thoughts": thoughts,
		"coaster": coaster_text,
		"outcome": int(park.scenario.outcome),
	}


## The monthly table as plain text lines.
func report_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	out.append("| Month | Guests | Cash | Rides open | Stalls | Staff | Coaster | Top thoughts |")
	out.append("|---|---|---|---|---|---|---|---|")
	for row: Dictionary in months:
		out.append("| %s | %d | %s | %d of %d | %d | %d | %s | %s |" % [
			row["date"], row["guests"], money(int(row["cash"])), row["open_rides"], row["rides"], row["stalls"], row["staff"],
			row["coaster"], "; ".join(row["thoughts"])])
	return out


static func money(cents: int) -> String:
	var sign_text: String = "-" if cents < 0 else ""
	var whole: int = absi(cents) / 100
	return "%s$%d" % [sign_text, whole]
