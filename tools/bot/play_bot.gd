# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bot/autopilot.gd"

const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")
## The all-parks bot. It plays any scenario in data/scenarios/ through commands
## only, as a player would, and tries to touch every system: flat rides, boat
## docks, stalls and facilities, paths and queues, items, scenery, staff of
## every kind, loans, research, prices, marketing, the saved designs, tracked
## rides (circuits, karts, transport with stations) and coasters, a small
## fireworks show, bought land and terrain edits.
##
## It does not play well. It plays everywhere.
##
## The bot keeps no state that changes a decision. Every choice comes from the
## park (what stands in it, what it can afford) and a hash of the seed, the day
## and a salt. So a park that is saved, loaded and handed to a fresh bot goes on
## exactly as the unbroken one would. The counters below (coverage, notes) are
## only for the report.
##
## Once per game day, at the first tick of the day:
##   the caretaker opens and tests what is closed and clears what crashed,
##   money (loans), prices, then one build pass every second day, then staff,
##   research, marketing, and a small random action (the "chaos" step).
##
## A build is a short transaction: every command's inverse is kept, and when a
## later step of the same build fails, the inverses run backwards. Cash and
## ledger end where they began.

@warning_ignore_start("integer_division")

## Cash the bot keeps in hand after a build, in cents.
const KEEP: int = 400000
## Build attempts in one pass, and nodes of the path network tried for one site.
const TRIES: int = 6
const SITE_NODES: int = 40
## How far from a path piece a new ride may stand, in tiles.
const NEAR_MIN: int = 2
const NEAR_MAX: int = 9
const ROUTE_LIMIT: int = 420
## Money a tracked ride needs in hand before the bot tries one, in cents.
const TRACKED_CASH: int = 2500000
const COASTER_CASH_PLAY: int = 4000000

## The fixed layouts of the tracked rides that are not coasters. The same
## lists tests/track/test_track_rides.gd builds. Every layout turns right.
const LAYOUTS: Dictionary = {
	"log_flume": ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
		"curve_medium_r", "slope_0_m2", "slope_m2_m1_short", "slope_m1_0", "splash_pool", "straight", "curve_medium_r", "straight", "straight"],
	"splash_boats": ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
		"curve_medium_r", "curve_medium_r", "slope_0_m2", "slope_m2_m1_short", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "splash_pool", "straight", "straight"],
	"river_rapids": ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "slope_0_m1",
		"slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight", "curve_medium_r", "curve_small_l", "curve_small_r", "straight", "straight"],
	"car_ride": ["straight", "straight", "curve_tight_r", "curve_tight_l", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
		"slope_m1_0", "straight", "curve_small_r", "straight", "straight", "curve_small_r", "straight", "straight", "straight"],
	"story_ride": ["straight", "straight", "curve_tight_r", "curve_tight_l", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
		"slope_m1_0", "straight", "curve_small_r", "straight", "straight", "curve_small_r", "straight", "straight", "straight"],
	"go_karts": ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
		"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"],
	"mini_railway": ["straight", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1", "slope_m1_0", "straight", "curve_large_r",
		"curve_large_r", "straight", "straight", "straight"],
	"monorail": ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "curve_large_r", "curve_large_r",
		"straight", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight"],
	"chairlift": ["straight", "straight", "slope_0_1", "slope_1_2", "slope_2_1", "slope_1_0", "straight", "straight"],
}
## The railway with a second station, as tests/track/test_track_transport.gd.
const RAILWAY_TWO: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]
## The room a layout wants, in tiles: behind the station, ahead, to the left
## (where the gates go) and to the right (the way home).
const ROOM_BACK: int = 3
const ROOM_AHEAD: int = 38
const ROOM_LEFT: int = 5
const ROOM_RIGHT: int = 18

## What the bot built and where it gave up: "ride:carousel" to a count.
var built: Dictionary[String, int] = {}
var gave_up: Dictionary[String, int] = {}
## Command type to the number of times it worked.
var ok_counts: Dictionary[String, int] = {}
## The seed that goes into every choice.
var park_seed: int = 1
## Why rides stayed closed: "def: reason", first lines only.
var closed_reasons: PackedStringArray = PackedStringArray()

## Why the last build attempt failed, by "kind:def". Newest wins.
var gave_up_why: Dictionary[String, String] = {}

## How hard `_try_design` looks for a spot: probes of the map, and checks of the design.
var design_probes: int = 160
var design_tries: int = 24

var _why: String = ""
var _tx_on: bool = false
var _tx: Array[Dictionary] = []
var _tx_ride: int = 0


# The day -----------------------------------------------------------------------

func act(park: Park) -> void:
	if park.clock.tick % TICKS_PER_DAY != 0:
		return
	_day(park)


func _day(park: Park) -> void:
	var d: int = park.clock.day_count()
	_caretaker(park, d)
	_money(park)
	if park.clock.day() == 1:
		_prices(park)
	_build_pass(park, d)
	_staff_pass(park, d)
	if park.clock.day() == 2:
		_research(park)
		_campaigns(park, d)
	_chaos(park, d)
	if d % 7 == 3:
		_extras(park, d)
	# The park closes for three days now and then, and opens again.
	if d % 90 == 45:
		_do(park, ParkArea.park_open(false))
	elif d % 90 == 48 and not park.scenario.park_open:
		_do(park, ParkArea.park_open(true))
	elif not park.scenario.park_open and d % 90 > 48:
		_do(park, ParkArea.park_open(true))


# Numbers from the seed ------------------------------------------------------------

## A hash of the seed and up to three numbers, 0 to 2^31 - 1. No clock, no
## random source: the same inputs give the same number on every run.
func _h(a: int, b: int = 0, c: int = 0) -> int:
	var x: int = (park_seed * 2654435 + 12345) & 0x7FFFFFFF
	for v: int in [a, b, c]:
		x = ((x ^ (v & 0x7FFFFFFF)) * 1103515245 + 12345) & 0x7FFFFFFF
		x = (x ^ (x >> 13)) & 0x7FFFFFFF
		x = (x * 1103515245 + 12345) & 0x7FFFFFFF
	return (x >> 4) & 0x7FFFFFF


func _rnd(n: int, a: int, b: int = 0, c: int = 0) -> int:
	return _h(a, b, c) % maxi(1, n)


# The caretaker ---------------------------------------------------------------------

func _caretaker(park: Park, d: int) -> void:
	var open_count: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		var window: int = (d + r.id) % 30
		match r.state:
			Ride.State.OPEN:
				open_count += 1
				# A third of the rides close for two weeks now and then.
				if window == 0 and r.id % 3 == 0 and park.rides.ids.size() >= 3 and not r.demolish_pending:
					_do(park, RideArea.ride_close(id))
			Ride.State.CLOSED:
				if r.demolish_pending:
					continue
				var parked: bool = r.opened_tick >= 0 and r.id % 3 == 0 and window < 14
				if parked:
					continue
				var problem: String = park.rides.open_problem(park, r)
				if problem == "":
					_do(park, RideArea.ride_open(id))
				elif problem == "needs_test" and r.test_fail == "":
					_do(park, RideArea.ride_test(id, true))
				elif r.test_fail != "":
					_remember_closed(r, "test failed: " + r.test_fail)
				else:
					_remember_closed(r, problem)
			Ride.State.CRASHED:
				_do(park, RideArea.ride_clear(id))
			Ride.State.BROKEN:
				pass
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s != null and not s.open and (d + s.id) % 9 == 0:
			_do(park, RideArea.stall_open(id, true))


func _remember_closed(r: Ride, why: String) -> void:
	var line: String = "%s: %s" % [r.def.id, why]
	if closed_reasons.size() < 60 and not closed_reasons.has(line):
		closed_reasons.append(line)


# Money -------------------------------------------------------------------------------

func _money(park: Park) -> void:
	var f: Finance = park.finance
	if not f.enabled:
		return
	if f.cash < 150000 and f.max_loan > f.loan:
		var room: int = f.max_loan - f.loan
		var amount: int = mini(1000000, room / 100000 * 100000)
		if amount >= 100000:
			_do(park, ParkArea.take_loan(amount))
	elif f.cash > 3000000 and f.loan > 0:
		var pay: int = mini(f.loan, (f.cash - 2000000) / 100000 * 100000)
		if pay >= 100000:
			_do(park, ParkArea.repay_loan(pay))


## Prices follow the fair price: a little under it when a line is short, a
## little over it when a line is long. Stalls are set to their fair price.
func _prices(park: Park) -> void:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.state != Ride.State.OPEN or park.finance.admission == "entrance":
			continue
		var fair: int = park.rides.fair_price(park, r)
		var cap: int = park.rides.queue_capacity(r)
		var want: int = r.price
		if cap > 0 and r.queue.size() * 10 >= cap * 7:
			want = r.price + 30
		elif r.queue.size() == 0 and r.riders_last_month == 0 and r.price >= 30:
			want = r.price - 30
		want = clampi(want, 0, maxi(10, fair * 12 / 10))
		want = want - want % 10
		if want != r.price:
			_do(park, RideArea.ride_set(id, "price", want))
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s == null or s.def.kind == "restroom":
			continue
		var fair_stall: int = park.stalls.fair_price(park, s)
		fair_stall -= fair_stall % 10
		if s.price != fair_stall and fair_stall > 0:
			_do(park, RideArea.stall_price(id, fair_stall))
	if park.finance.admission != "rides" and park.clock.month_count() % 3 == 0:
		var fee: int = ParkArea.suggested_fee(park)
		if fee != park.finance.entrance_fee:
			_do(park, ParkArea.entrance_fee(fee))


# The build pass ----------------------------------------------------------------------

## Wishes: {"kind": "ride", "def": id, "want": n}. The first group is the park
## a visitor needs, in order. The rest are tried from a rotating start so that
## every kind gets its turn.
func _wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rides: Array[RideDef] = _flat_defs(park)
	var land_rides: Array[RideDef] = []
	for def: RideDef in rides:
		if not def.is_boat_hire():
			land_rides.append(def)
	var year_extra: int = clampi(park.clock.year() - 1, 0, 2)
	# Land and terrain are looked at on their own days, ahead of everything else.
	if park.clock.day_count() % 30 == 15:
		out.append({"kind": "land", "def": "", "want": 1})
	if park.clock.day_count() % 40 == 20:
		out.append({"kind": "terrain", "def": "", "want": 1})
	if not land_rides.is_empty():
		out.append({"kind": "ride", "def": land_rides[0].id, "want": 1})
	for pair: Array in [["burger_stall", 1], ["soft_drink_stall", 1], ["restroom", 1]]:
		out.append({"kind": "stall", "def": str(pair[0]), "want": int(pair[1])})
	out.append({"kind": "item", "def": "bench", "want": 2})
	out.append({"kind": "item", "def": "litter_bin", "want": 2})
	out.append({"kind": "staff", "def": "handyman", "want": 1})
	out.append({"kind": "staff", "def": "mechanic", "want": 1})
	if land_rides.size() > 1:
		out.append({"kind": "ride", "def": land_rides[1].id, "want": 1})
	if land_rides.size() > 2:
		out.append({"kind": "ride", "def": land_rides[2].id, "want": 1})
	var rest: Array[Dictionary] = []
	for def: RideDef in rides:
		rest.append({"kind": "ride", "def": def.id, "want": 1 + year_extra})
	for id: String in _tracked_ids(park):
		rest.append({"kind": "tracked", "def": id, "want": 1})
	for id: String in park.defs.design_ids():
		rest.append({"kind": "design", "def": id, "want": 1})
	var stall_ids: Array = park.defs.stalls.keys()
	stall_ids.sort()
	for id: String in stall_ids:
		if RideArea.is_available(park, id):
			rest.append({"kind": "stall", "def": id, "want": 1 + year_extra})
	rest.append({"kind": "item", "def": "lamp", "want": 4 if park.scenario.def != null and park.scenario.def.night else 1})
	if RideArea.is_available(park, "queue_screen"):
		rest.append({"kind": "item", "def": "queue_screen", "want": 1})
	rest.append({"kind": "item", "def": "bench", "want": 6})
	rest.append({"kind": "item", "def": "litter_bin", "want": 6})
	rest.append({"kind": "staff", "def": "handyman", "want": 2 + year_extra})
	rest.append({"kind": "staff", "def": "mechanic", "want": 2})
	rest.append({"kind": "staff", "def": "security", "want": 1})
	rest.append({"kind": "staff", "def": "entertainer", "want": 1})
	rest.append({"kind": "scenery", "def": "", "want": 6 + 6 * year_extra})
	rest.append({"kind": "fireworks", "def": "", "want": 1})
	# A new order every pass, from the seed and the day.
	var d2: int = park.clock.day_count() / 2
	for i: int in range(rest.size() - 1, 0, -1):
		var j: int = _rnd(i + 1, d2, i, 7)
		var tmp: Dictionary = rest[i]
		rest[i] = rest[j]
		rest[j] = tmp
	out.append_array(rest)
	return out


## Flat ride definitions the park may build now, cheapest first.
func _flat_defs(park: Park) -> Array[RideDef]:
	var out: Array[RideDef] = []
	var ids: Array = park.defs.rides.keys()
	ids.sort()
	for id: String in ids:
		var def: RideDef = park.defs.ride(id)
		if def.kind != "flat" or not RideArea.is_available(park, id):
			continue
		out.append(def)
	out.sort_custom(func(a: RideDef, b: RideDef) -> bool: return a.build_cost < b.build_cost or (a.build_cost == b.build_cost and a.id < b.id))
	return out


func _tracked_ids(park: Park) -> Array[String]:
	var out: Array[String] = []
	var ids: Array = park.defs.rides.keys()
	ids.sort()
	for id: String in ids:
		var def: RideDef = park.defs.ride(id)
		if def.kind == "tracked" and RideArea.is_available(park, id):
			out.append(id)
	return out


func _build_pass(park: Park, d: int) -> void:
	var tried: int = 0
	var done: int = 0
	for w: Dictionary in _wishes(park):
		if tried >= TRIES:
			break
		if _have(park, w, d) >= int(w["want"]):
			continue
		if not _afford(park, w):
			continue
		tried += 1
		if _attempt(park, w, d):
			done += 1
			if done >= 2:
				return


## How many of a wish the park has. Land, terrain and scenery wishes are never
## met: they come up every so many days instead.
func _have(park: Park, w: Dictionary, d: int) -> int:
	var def_id: String = str(w["def"])
	var count: int = 0
	match str(w["kind"]):
		"design":
			return 1 if _design_ride_exists(park, def_id) else 0
		"ride", "tracked":
			for id: int in park.rides.ids:
				if park.rides.ride(id).def.id == def_id:
					count += 1
		"stall":
			for id: int in park.stalls.ids:
				if park.stalls.stall(id).def.id == def_id:
					count += 1
		"item":
			for id: int in park.world.paths.ids:
				var n: PathNode = park.world.paths.node(id)
				if n != null and n.items.has(def_id):
					count += 1
		"staff":
			count = park.staff.count_of(def_id)
		"fireworks":
			for slot: int in range(1, Fireworks.MAX_SHOWS + 1):
				if park.day_night.fireworks.show_at(slot) != null:
					count += 1
		"scenery":
			count = 0 if d % 12 == 0 else 99
		"land":
			count = 0 if d % 30 == 15 else 99
		"terrain":
			count = 0 if d % 40 == 20 else 99
	return count


## A saved design counts as built when a ride of its name stands in the park.
func _design_ride_exists(park: Park, design_id: String) -> bool:
	var design: TrackDesign = park.defs.designs.get(design_id)
	if design == null:
		return true
	for id: int in park.rides.ids:
		if park.rides.ride(id).name.begins_with(design.name):
			return true
	return false


func _afford(park: Park, w: Dictionary) -> bool:
	var cash: int = park.finance.cash
	var def_id: String = str(w["def"])
	match str(w["kind"]):
		"ride":
			var def: RideDef = park.defs.ride(def_id)
			var cost: int = BoatHire.list_cost(def, BoatHire.default_count(def)) if def.is_boat_hire() else def.build_cost
			return cash >= cost + 20000 + KEEP
		"tracked", "design":
			return cash >= TRACKED_CASH
		"stall":
			var s: StallDef = park.defs.stall(def_id)
			return s != null and cash >= s.build_cost + KEEP / 2
		"staff":
			return cash >= StaffStore.HIRE_FEE + KEEP
		"land":
			return cash >= 1500000
		"fireworks":
			return cash >= 600000
		"terrain":
			return cash >= 1000000
	return cash >= KEEP


func _attempt(park: Park, w: Dictionary, d: int) -> bool:
	var def_id: String = str(w["def"])
	var kind: String = str(w["kind"])
	var ok: bool = false
	match kind:
		"ride":
			ok = _try_flat(park, def_id, d) > 0
		"tracked":
			ok = _try_tracked(park, def_id, d) > 0
		"design":
			ok = _try_design(park, def_id, d) > 0
		"stall":
			ok = _try_stall(park, def_id, d)
		"item":
			ok = _try_item(park, def_id, d)
		"staff":
			ok = _do(park, StaffArea.staff_hire(def_id)).ok
		"scenery":
			ok = _try_scenery(park, d)
		"fireworks":
			ok = _try_fireworks(park, d)
		"land":
			ok = _try_land(park, d)
		"terrain":
			ok = _try_terrain(park, d)
	var key: String = "%s:%s" % [kind, def_id]
	if not ok:
		gave_up_why[key] = _why
	_why = ""
	if ok:
		built[key] = built.get(key, 0) + 1
		if def_id != "" and kind != "item" and kind != "staff":
			_note(park, "built %s" % key)
	else:
		gave_up[key] = gave_up.get(key, 0) + 1
	return ok


# Transactions ----------------------------------------------------------------------

func _begin_tx() -> void:
	_tx_on = true
	_tx = []
	_tx_ride = 0


func _commit_tx() -> void:
	_tx_on = false
	_tx = []


## Runs the inverses backwards. If the ride is still there, takes it away.
func _rollback(park: Park) -> void:
	_tx_on = false
	for i: int in range(_tx.size() - 1, -1, -1):
		park.execute(_tx[i])
	if _tx_ride > 0 and park.rides.ride(_tx_ride) != null:
		var left: CommandResult = park.execute(RideArea.ride_demolish(_tx_ride, true))
		if not left.ok:
			park.execute(RideArea.ride_demolish(_tx_ride, false))
	_tx = []
	_tx_ride = 0


func _do(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = super._do(park, command)
	if result.ok:
		var type: String = str(command.get("type", "?"))
		ok_counts[type] = ok_counts.get(type, 0) + 1
		if _tx_on and type != "scenery_remove":
			for inv: Dictionary in result.inverse:
				_tx.append(inv)
	return result


# Sites ---------------------------------------------------------------------------------

## True when the tile can take a path piece or a small thing: on the map, owned,
## dry, no path, ground a path can follow, and nothing but scenery in the way.
func _tile_free(park: Park, t: Vector2i, clearance: int = PathNode.CLEARANCE) -> bool:
	var w: World = park.world
	if not w.in_map(t) or not w.is_owned(t) or w.is_water(t):
		return false
	if not w.paths.ids_at(t).is_empty():
		return false
	if WorldArea.ground_tile(w, t).is_empty():
		return false
	var z: int = w.tile_low(t)
	var b: Dictionary = w.element_blocker(t, z, z + clearance)
	return b.is_empty() or int(b.get("kind", -1)) == World.EL_SCENERY


## The height of a ground level site for tiles, or -1: owned, dry, flat, one
## height, and only scenery in the way (it is cleared before the build).
func _land_ok(park: Park, tiles: Array[Vector2i], clearance: int) -> int:
	var w: World = park.world
	var z: int = -1
	for t: Vector2i in tiles:
		if not w.in_map(t) or not w.is_owned(t) or w.is_water(t):
			return -1
		var low: int = w.tile_low(t)
		if low != w.tile_top(t) or (z >= 0 and low != z):
			return -1
		z = low
	for t: Vector2i in tiles:
		var b: Dictionary = w.element_blocker(t, z, z + clearance)
		if not b.is_empty() and int(b.get("kind", -1)) != World.EL_SCENERY:
			return -1
	return z


## Tiles of KIND_PATH pieces, one entry per tile, in node id order.
func _net_tiles(park: Park) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary[Vector2i, bool] = {}
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n != null and n.kind == PathNode.KIND_PATH and not seen.has(n.tile):
			seen[n.tile] = true
			out.append(n.tile)
	return out


func _touches_path(park: Park, t: Vector2i) -> bool:
	for dir: int in 4:
		var n: Vector2i = t + World.DIRS[dir]
		if not park.world.in_map(n):
			continue
		for node: PathNode in park.world.paths.nodes_at(n):
			if node.kind == PathNode.KIND_PATH:
				return true
	return false


## A walk over free tiles from start to a tile that touches the park's paths.
## Returns the tiles from start to that tile, or null. blocked tiles are never
## used.
func _route_from(park: Park, start: Vector2i, blocked: Dictionary) -> Variant:
	if blocked.has(start) or not _tile_free(park, start):
		return null
	var parent: Dictionary[Vector2i, Vector2i] = {start: start}
	var frontier: Array[Vector2i] = [start]
	var head: int = 0
	while head < frontier.size() and head < ROUTE_LIMIT:
		var here: Vector2i = frontier[head]
		head += 1
		if _touches_path(park, here):
			var out: Array[Vector2i] = []
			var at: Vector2i = here
			while at != start:
				out.push_front(at)
				at = parent[at]
			out.push_front(start)
			return out
		for dir: int in 4:
			var next: Vector2i = here + World.DIRS[dir]
			if parent.has(next) or blocked.has(next) or not _tile_free(park, next):
				continue
			parent[next] = here
			frontier.append(next)
	return null


## Lays tiles as path or queue pieces, in strokes. Tiles that already hold a
## path break the stroke. False when a stroke is refused.
func _lay(park: Park, tiles: Array, kind: int, style: String = "paved") -> bool:
	var stroke: Array = []
	var all_ok: bool = true
	for t: Vector2i in tiles:
		if not park.world.paths.ids_at(t).is_empty():
			if not stroke.is_empty():
				all_ok = _do(park, WorldArea.path_place(stroke, kind, style)).ok and all_ok
				stroke = []
			continue
		_clear_tiles(park, [t], PathNode.CLEARANCE)
		var piece: Array = WorldArea.ground_tile(park.world, t)
		if piece.is_empty():
			all_ok = false
			continue
		stroke.append(piece)
	if not stroke.is_empty():
		all_ok = _do(park, WorldArea.path_place(stroke, kind, style)).ok and all_ok
	return all_ok


## The gate of a ride at a station: [tile, dir] or an empty array.
func _gate_of(r: Ride, which: String, s: int) -> Array:
	if s == 0:
		var tile: Vector2i = r.entrance if which == "entrance" else r.exit
		var dir: int = r.entrance_dir if which == "entrance" else r.exit_dir
		return [tile, dir] if tile.x >= 0 else []
	if s - 1 >= r.platforms.size():
		return []
	var st: TrackStation = r.platforms[s - 1]
	var tile2: Vector2i = st.entrance if which == "entrance" else st.exit
	var dir2: int = st.entrance_dir if which == "entrance" else st.exit_dir
	return [tile2, dir2] if tile2.x >= 0 else []


## Puts an entrance and an exit beside a station or a flat ride's body and
## joins each to the park's paths: a queue of up to three tiles and a path.
## Gates that are there already (a placed design) are kept and joined.
func _attach(park: Park, rid: int, body: Array[Vector2i], s: int) -> bool:
	var r: Ride = park.rides.ride(rid)
	if r == null:
		return false
	var edges: Array = []
	var in_body: Dictionary[Vector2i, bool] = {}
	for t: Vector2i in body:
		in_body[t] = true
	for t: Vector2i in body:
		for dir: int in 4:
			var e: Vector2i = t + World.DIRS[dir]
			if not in_body.has(e):
				edges.append([e, dir])
	if edges.is_empty():
		return false
	var spin: int = _rnd(edges.size(), park.clock.day_count(), rid, s)
	var blocked: Dictionary = {}
	for t: Vector2i in body:
		blocked[t] = true
	# The entrance.
	var gate: Array = _gate_of(r, "entrance", s)
	var queue_tiles: Array = []
	if not gate.is_empty():
		var first: Vector2i = gate[0] + World.DIRS[int(gate[1])]
		blocked[gate[0]] = true
		var route: Variant = _route_from(park, first, blocked)
		if route == null:
			_why = "the placed entrance has no way to the paths"
			return false
		queue_tiles = route
	else:
		var placed: bool = false
		for i: int in edges.size():
			var edge: Array = edges[(spin + i) % edges.size()]
			var e: Vector2i = edge[0]
			var dir: int = int(edge[1])
			if not _tile_free(park, e, 5) or not park.check(RideArea.ride_gate(rid, "entrance", e.x, e.y, dir, s)).ok:
				continue
			var b2: Dictionary = blocked.duplicate()
			b2[e] = true
			var route2: Variant = _route_from(park, e + World.DIRS[dir], b2)
			if route2 == null:
				continue
			_clear_tiles(park, [e], 5)
			if not _do(park, RideArea.ride_gate(rid, "entrance", e.x, e.y, dir, s)).ok:
				continue
			blocked[e] = true
			queue_tiles = route2
			placed = true
			break
		if not placed:
			_why = "no entrance spot with a way to the paths"
			return false
	for t: Vector2i in queue_tiles:
		blocked[t] = true
		for dir: int in 4:
			blocked[t + World.DIRS[dir]] = true
	var line: Array = queue_tiles.slice(0, 3)
	var rest: Array = queue_tiles.slice(3)
	if not _lay(park, line, PathNode.KIND_QUEUE):
		_why = "the queue was refused"
		return false
	if not rest.is_empty() and not _lay(park, rest, PathNode.KIND_PATH):
		_why = "the path from the queue was refused"
		return false
	# The exit.
	var out_gate: Array = _gate_of(r, "exit", s)
	var exit_route: Variant = null
	if not out_gate.is_empty():
		var start: Vector2i = out_gate[0] + World.DIRS[int(out_gate[1])]
		blocked.erase(start)
		exit_route = _route_from(park, start, blocked)
	else:
		for i: int in edges.size():
			var edge2: Array = edges[(spin + 3 + i) % edges.size()]
			var x: Vector2i = edge2[0]
			var xdir: int = int(edge2[1])
			if blocked.has(x) or not _tile_free(park, x, 5) or not park.check(RideArea.ride_gate(rid, "exit", x.x, x.y, xdir, s)).ok:
				continue
			var start2: Vector2i = x + World.DIRS[xdir]
			var b3: Dictionary = blocked.duplicate()
			b3[x] = true
			b3.erase(start2)
			var route3: Variant = _route_from(park, start2, b3)
			if route3 == null:
				continue
			_clear_tiles(park, [x], 5)
			if not _do(park, RideArea.ride_gate(rid, "exit", x.x, x.y, xdir, s)).ok:
				continue
			exit_route = route3
			break
	if exit_route == null:
		_why = "no exit spot with a way to the paths"
		return false
	if not _lay(park, exit_route, PathNode.KIND_PATH):
		_why = "the exit path was refused"
		return false
	# A piece that is there but not joined (a cross slope, for one) leaves the
	# gate on an island. A player sees that at once, so the bot checks.
	if s == 0:
		var links: Dictionary = park.rides.find_links(park, r)
		var gate_node: int = park.world.gate_node
		if not ParkWatch.joined(park.world.paths, int(links["join"]), gate_node):
			_why = "the queue does not join the park's paths"
			return false
		if not ParkWatch.joined(park.world.paths, int(links["exit"]), gate_node):
			_why = "the exit path does not join the park's paths"
			return false
	return true


# Flat rides --------------------------------------------------------------------------------

func _try_flat(park: Park, def_id: String, d: int) -> int:
	var def: RideDef = park.defs.ride(def_id)
	if def == null:
		return 0
	var net: Array[Vector2i] = _net_tiles(park)
	if net.is_empty():
		return 0
	var tried: int = 0
	var cands: Array[Vector2i] = []
	if def.is_boat_hire():
		cands = _shore_tiles(park, d)
	else:
		for i: int in SITE_NODES:
			var n: Vector2i = net[_rnd(net.size(), d, i, 1)]
			var dist: int = NEAR_MIN + _rnd(NEAR_MAX - NEAR_MIN + 1, d, i, 2)
			var dir: int = _rnd(4, d, i, 3)
			var side: int = _rnd(2 * dist + 1, d, i, 4) - dist
			cands.append(n + World.DIRS[dir] * dist + World.DIRS[(dir + 1) % 4] * side)
	for i: int in cands.size():
		var at: Vector2i = cands[i]
		var rot: int = _rnd(4, d, i, 5)
		var tiles: Array[Vector2i] = RideStore.footprint(def, at, rot)
		if _land_ok(park, tiles, def.clearance) < 0 and not def.is_boat_hire():
			continue
		tried += 1
		_begin_tx()
		_clear_tiles(park, tiles, def.clearance)
		var placed: CommandResult = _do(park, RideArea.ride_place(def_id, at.x, at.y, rot))
		if not placed.ok:
			_rollback(park)
			continue
		var rid: int = int(placed.data.get("id", 0))
		_tx_ride = rid
		var r: Ride = park.rides.ride(rid)
		if not _attach(park, rid, r.body_tiles(), 0):
			_rollback(park)
			continue
		var problem: String = park.rides.open_problem(park, r)
		if problem != "" and problem != "needs_test":
			_remember_closed(r, "after build: " + problem)
			if problem == "entrance_not_connected" or problem == "exit_not_connected" or problem == "exit_cut_off":
				_rollback(park)
				continue
		_commit_tx()
		_do(park, RideArea.ride_open(rid))
		return rid
	return 0


## Land beside water, for boat docks: owned tiles with a water tile next to them.
func _shore_tiles(park: Park, d: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var w: World = park.world
	var n: int = 0
	var probes: int = 0
	while n < SITE_NODES and probes < 600:
		var t: Vector2i = Vector2i(_rnd(w.width, d, probes, 6), _rnd(w.height, d, probes, 7))
		probes += 1
		if not w.is_owned(t) or w.is_water(t):
			continue
		for dir: int in 4:
			var m: Vector2i = t + World.DIRS[dir]
			if w.in_map(m) and w.is_water(m):
				out.append(t)
				n += 1
				break
	return out


# Stalls, items, scenery -----------------------------------------------------------------------

func _try_stall(park: Park, def_id: String, d: int) -> bool:
	var def: StallDef = park.defs.stall(def_id)
	if def == null or not RideArea.is_available(park, def_id):
		return false
	var net: Array[Vector2i] = _net_tiles(park)
	if net.is_empty():
		return false
	for i: int in SITE_NODES:
		var n: Vector2i = net[_rnd(net.size(), d, i, 21)]
		var dir: int = _rnd(4, d, i, 22)
		var at: Vector2i = n + World.DIRS[dir]
		if _land_ok(park, [at] as Array[Vector2i], def.clearance) < 0:
			continue
		var rot: int = (dir + 2) % 4
		_begin_tx()
		_clear_tiles(park, [at], def.clearance)
		var placed: CommandResult = _do(park, RideArea.stall_place(def_id, at.x, at.y, rot))
		if not placed.ok:
			_rollback(park)
			continue
		var s: Stall = park.stalls.stall(int(placed.data.get("id", 0)))
		if s == null or park.stalls.find_node(park, s) == 0:
			_rollback(park)
			continue
		_commit_tx()
		return true
	return false


func _try_item(park: Park, def_id: String, d: int) -> bool:
	var net: Array[Vector2i] = _net_tiles(park)
	if net.is_empty():
		return false
	for i: int in SITE_NODES:
		var n: Vector2i = net[_rnd(net.size(), d, i, 31)]
		var nodes: Array[PathNode] = park.world.paths.nodes_at(n)
		if nodes.is_empty():
			continue
		for k: int in 4:
			var edge: int = (_rnd(4, d, i, 32) + k) % 4
			var command: Dictionary = WorldArea.item_place(nodes[0].id, edge, def_id)
			if park.check(command).ok:
				return _do(park, command).ok
	return false


func _try_scenery(park: Park, d: int) -> bool:
	var ids: Array = park.defs.scenery.keys()
	ids.sort()
	var net: Array[Vector2i] = _net_tiles(park)
	if ids.is_empty() or net.is_empty():
		return false
	for i: int in 12:
		var def_id: String = str(ids[_rnd(ids.size(), d, i, 41)])
		var def: SceneryDef = park.defs.scenery_item(def_id)
		if def == null or def.kind != "scenery" or def.role == "launch_pad":
			continue
		var n: Vector2i = net[_rnd(net.size(), d, i, 42)]
		var at: Vector2i = n + World.DIRS[_rnd(4, d, i, 43)] * (1 + _rnd(5, d, i, 44))
		var command: Dictionary = WorldArea.scenery_place(def_id, at.x, at.y, _rnd(4, d, i, 45))
		if park.check(command).ok:
			return _do(park, command).ok
	return false


# Tracked rides -----------------------------------------------------------------------------------

func _try_tracked(park: Park, def_id: String, d: int) -> int:
	var def: RideDef = park.defs.ride(def_id)
	if def == null:
		return 0
	var is_coaster: bool = def.category == "coaster"
	if park.finance.cash < (COASTER_CASH_PLAY if is_coaster else TRACKED_CASH):
		return 0
	var w: World = park.world
	var tries: int = 0
	for probe: int in 120:
		if tries >= 5:
			break
		var anchor: Vector2i = Vector2i(_rnd(w.width, d, probe, 51), _rnd(w.height, d, probe, 52))
		var dir: int = _rnd(4, d, probe, 53)
		if not _room_for(park, anchor, dir):
			continue
		tries += 1
		var id: int = _build_tracked(park, def, anchor, dir, d)
		if id > 0:
			return id
	return 0


## Most of the box a layout needs is owned, dry and free of anything but scenery.
func _room_for(park: Park, anchor: Vector2i, dir: int) -> bool:
	var fwd: Vector2i = World.DIRS[dir]
	var right: Vector2i = World.DIRS[(dir + 1) % 4]
	var good: int = 0
	var total: int = 0
	for f: int in range(-ROOM_BACK, ROOM_AHEAD, 2):
		for s: int in range(-ROOM_LEFT, ROOM_RIGHT, 2):
			var t: Vector2i = anchor + fwd * f + right * s
			total += 1
			if not park.world.in_map(t):
				return false
			if park.world.is_owned(t) and not park.world.is_water(t) and park.world.paths.ids_at(t).is_empty():
				var z: int = park.world.tile_low(t)
				var b: Dictionary = park.world.element_blocker(t, z, z + 6)
				if b.is_empty() or int(b.get("kind", -1)) == World.EL_SCENERY:
					good += 1
	return good * 100 >= total * 88


func _build_tracked(park: Park, def: RideDef, anchor: Vector2i, dir: int, d: int) -> int:
	var length: int = 6
	var tiles: Array[Vector2i] = []
	for i: int in length:
		tiles.append(anchor - World.DIRS[dir] * i)
	if _land_ok(park, tiles, 8) < 0:
		return 0
	_begin_tx()
	_clear_tiles(park, tiles, 8)
	var z: int = park.world.tile_low(anchor)
	var started: CommandResult = _do(park, TrackArea.track_start(def.id, anchor.x, anchor.y, z, dir, length))
	if not started.ok:
		_why = "track_start: " + started.error
		_rollback(park)
		return 0
	var rid: int = int(started.data.get("id", 0))
	_tx_ride = rid
	coaster_id = rid
	var layout: Array = LAYOUTS.get(def.id, [])
	var good: bool = false
	if def.id == "mini_railway" and _rnd(2, d, rid, 54) == 0:
		layout = RAILWAY_TWO
	if not layout.is_empty():
		good = _build_layout(park, rid, layout)
	else:
		good = _build_coaster_steps(park, rid)
	var r: Ride = park.rides.ride(rid)
	if good and r != null and not r.track.is_circuit_complete():
		var close: Dictionary = TrackBuilder.close_circuit(park, rid)
		good = not close.is_empty() and _do(park, close).ok
		if not good:
			_why = "close_circuit found no route" if close.is_empty() else "close_circuit command refused"
	if not good or r == null or not r.track.is_circuit_complete():
		if _why == "":
			_why = "circuit not complete"
		_rollback(park)
		return 0
	for s: int in park.rides.station_count(r):
		var body: Array[Vector2i] = r.body_tiles() if s == 0 else r.track.station_tiles(s)
		if not _attach(park, rid, body, s):
			_why = "gates or paths for station %d: %s" % [s, _why]
			_rollback(park)
			return 0
	_commit_tx()
	return rid


func _build_layout(park: Park, rid: int, ids: Array) -> bool:
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		var command: Dictionary = TrackArea.track_build(rid, true, parts[0], parts[1] if parts.size() > 1 else "", 0)
		var result: CommandResult = _do(park, command)
		if not result.ok:
			var blocker: Dictionary = result.data.get("blocker", {})
			if int(blocker.get("kind", -1)) == World.EL_SCENERY:
				_do(park, WorldArea.scenery_remove(int(blocker["id"])))
				result = _do(park, command)
		if not result.ok:
			_why = "%s refused: %s %s" % [str(item), result.error, str(result.data.get("blocker", {}).get("name", ""))]
			return false
	return true


## The generic coaster: a lift, a crest, a first drop, a banked turn and a level
## piece, then the closing search. Pieces the type does not have are skipped.
func _build_coaster_steps(park: Park, rid: int) -> bool:
	var point: Dictionary = TrackBuilder.build_point(park, rid, true)
	_coaster_base_height = float(point.get("height", 0.0))
	var script: Array[Dictionary] = _coaster_script()
	for step_index: int in 4:
		var step: Dictionary = script[step_index]
		if not _run_coaster_step(park, step):
			break
		if str(step["name"]) == "crest" and not _run_drop(park):
			break
	return true


## True when a design that passed its check may be placed here. The all-parks bot takes any spot.
func _design_fits(_checked: CommandResult) -> bool:
	return true


## Where the next try of a saved design puts its station. A spot anywhere on the map.
func _design_spot(park: Park, d: int, probe: int) -> Vector2i:
	return Vector2i(_rnd(park.world.width, d, probe, 61), _rnd(park.world.height, d, probe, 62))


# Saved designs --------------------------------------------------------------------------------------

func _try_design(park: Park, design_id: String, d: int) -> int:
	var design: TrackDesign = park.defs.designs.get(design_id)
	if design == null or not design.availability(park).is_empty():
		return 0
	var w: World = park.world
	var tries: int = 0
	for probe: int in design_probes:
		if tries >= design_tries:
			break
		var at: Vector2i = _design_spot(park, d, probe)
		var rot: int = _rnd(4, d, probe, 63)
		if not w.in_map(at) or not w.is_owned(at):
			continue
		tries += 1
		var z: int = w.tile_low(at)
		var checked: CommandResult = DesignArea.check_design(park, design, at.x, at.y, z, rot)
		if not checked.ok or not _design_fits(checked):
			continue
		_begin_tx()
		var placed: CommandResult = _do(park, DesignArea.design_place(design.to_dict(), at.x, at.y, z, rot))
		if not placed.ok:
			_rollback(park)
			continue
		var rid: int = int(placed.data.get("id", 0))
		_tx_ride = rid
		var r: Ride = park.rides.ride(rid)
		var attached: bool = r != null
		if attached:
			# The one tap of the ride card first: it places the gates that did not fit and
			# lays the queue and the exit path. The bot's own search is the second try.
			var before: int = _tx.size()
			attached = _connect(park, rid)
			if not attached and _tx.size() != before:
				_rollback(park)
				continue
		if r != null and not attached:
			attached = true
			for s: int in park.rides.station_count(r):
				var body: Array[Vector2i] = r.body_tiles() if s == 0 else r.track.station_tiles(s)
				attached = attached and _attach(park, rid, body, s)
		if not attached:
			_rollback(park)
			continue
		_commit_tx()
		return rid
	return 0


## What the Connect button of the ride card does: the game plans the gates, the queue
## and the exit path (RideLink.plan_ride) and the bot runs those commands. True when the
## ride is joined to a path that leads to the park gate afterwards.
func _connect(park: Park, rid: int) -> bool:
	var r: Ride = park.rides.ride(rid)
	if r == null:
		return false
	if RideLink.problem(park, r).is_empty():
		return true
	var made: Dictionary = RideLink.plan_ride(park, rid)
	if not bool(made["ok"]):
		_why = "connect: " + str(made["text"]).left(80)
		return false
	for c: Dictionary in made["commands"]:
		if not _do(park, c).ok:
			_why = "connect: a step was refused"
			return false
	return RideLink.problem(park, r).is_empty()


# Fireworks, land, terrain ----------------------------------------------------------------------------

func _pads(park: Park) -> Array[int]:
	var out: Array[int] = []
	for id: int in park.world.scenery_ids:
		var item: Dictionary = park.world.scenery_item(id)
		if str(item.get("def", "")) == "launch_pad":
			out.append(id)
	return out


## Two launch pads and a show with a dozen cues, shown every night.
func _try_fireworks(park: Park, d: int) -> bool:
	var pads: Array[int] = _pads(park)
	var tracks: PackedStringArray = park.defs.show_track_ids()
	if tracks.is_empty():
		return false
	var net: Array[Vector2i] = _net_tiles(park)
	var attempts: int = 0
	while pads.size() < 2 and attempts < 30 and not net.is_empty():
		var n: Vector2i = net[_rnd(net.size(), d, attempts, 71)]
		var at: Vector2i = n + World.DIRS[_rnd(4, d, attempts, 72)] * (2 + _rnd(4, d, attempts, 73))
		attempts += 1
		var command: Dictionary = WorldArea.scenery_place("launch_pad", at.x, at.y, 0)
		if park.check(command).ok:
			var r: CommandResult = _do(park, command)
			if r.ok:
				pads.append(int(r.data.get("id", 0)))
	if pads.is_empty():
		return false
	var add: CommandResult = _do(park, FireworksArea.show_add("Night Sky", tracks[_rnd(tracks.size(), d, 0, 74)]))
	if not add.ok:
		return false
	var slot: int = int(add.data["slot"])
	var cues: Array[Dictionary] = []
	for i: int in 12:
		cues.append(FireworksArea.cue(i * 4000, pads[i % pads.size()], Fireworks.EFFECTS[i % Fireworks.EFFECTS.size()],
			Fireworks.COLORS[i % Fireworks.COLORS.size()], "mid" if i % 8 != 7 else "ground"))
	_do(park, FireworksArea.cue_add(slot, cues))
	_do(park, FireworksArea.show_set(slot, {"schedule": "every"}))
	return true


## Buys a block of land that is for sale and touches land the park owns.
func _try_land(park: Park, d: int) -> bool:
	var w: World = park.world
	var best: Array[Vector2i] = []
	for probe: int in 200:
		var t: Vector2i = Vector2i(_rnd(w.width, d, probe, 81), _rnd(w.height, d, probe, 82))
		if not w.in_map(t) or not w.is_for_sale(t) or w.is_owned(t):
			continue
		var touches: bool = false
		for dir: int in 4:
			var m: Vector2i = t + World.DIRS[dir]
			touches = touches or (w.in_map(m) and w.is_owned(m))
		if not touches:
			continue
		var cost: int = 0
		var list: Array[Vector2i] = []
		for dy: int in 4:
			for dx: int in 4:
				var u: Vector2i = t + Vector2i(dx, dy)
				if w.in_map(u) and w.is_for_sale(u) and not w.is_owned(u):
					list.append(u)
					cost += w.sale_price(u)
		if list.size() > 0 and cost + KEEP <= park.finance.cash:
			best = list
			break
	if best.is_empty():
		return false
	return _do(park, LandArea.buy(best)).ok


## One terrain edit on a small free rectangle: level it, raise it or smooth it,
## and now and then a small pond.
func _try_terrain(park: Park, d: int) -> bool:
	var w: World = park.world
	for probe: int in 40:
		var at: Vector2i = Vector2i(_rnd(w.width - 4, d, probe, 91) + 1, _rnd(w.height - 4, d, probe, 92) + 1)
		var free: bool = true
		var tiles: Array[Vector2i] = []
		for dy: int in 3:
			for dx: int in 3:
				tiles.append(at + Vector2i(dx, dy))
		for t: Vector2i in tiles:
			free = free and w.in_map(t) and w.is_owned(t) and w.paths.ids_at(t).is_empty() and not w.has_elements(t)
		if not free:
			continue
		var rect: Rect2i = Rect2i(at.x, at.y, 3, 3)
		var low: int = w.tile_low(at)
		var command: Dictionary
		match _rnd(4, d, probe, 93):
			0:
				command = LandArea.level(rect, clampi(low, 1, 30))
			1:
				command = LandArea.raise(rect, 1)
			2:
				command = LandArea.smooth(rect)
			_:
				command = LandArea.water(rect, low + 1)
		if park.check(command).ok:
			return _do(park, command).ok
	return false


# Staff -----------------------------------------------------------------------------------------------------

func _staff_pass(park: Park, d: int) -> void:
	if park.staff.ids.is_empty():
		return
	var pick: int = park.staff.ids[_rnd(park.staff.ids.size(), d, 0, 101)]
	var m: StaffMember = park.staff.member(pick)
	if m == null:
		return
	match _rnd(8, d, 0, 102):
		0:
			_do(park, StaffArea.staff_train(pick))
		1:
			var grid: Vector2i = StaffStore.zone_grid(park)
			var cells: Array = []
			for i: int in 1 + _rnd(6, d, 1, 103):
				cells.append([_rnd(grid.x, d, i, 104), _rnd(grid.y, d, i, 105)])
			_do(park, StaffArea.staff_zone(pick, cells))
		2:
			if m.kind == "handyman":
				_do(park, StaffArea.staff_duty(pick, StaffStore.DUTIES[_rnd(StaffStore.DUTIES.size(), d, 2, 106)], _rnd(3, d, 3, 107) != 0))
		3:
			var same: Array = []
			for id: int in park.staff.ids:
				var other: StaffMember = park.staff.member(id)
				if other != null and other.kind == m.kind and other.id != pick:
					same.append(id)
			if not same.is_empty():
				_do(park, StaffArea.staff_zone_copy(pick, same))
		4:
			# Whole park again.
			_do(park, StaffArea.staff_zone(pick, []))
		5:
			# Now and then somebody leaves, if the park has more than it needs.
			if park.staff.count_of(m.kind) > 2 and _rnd(6, d, 4, 108) == 0:
				_do(park, StaffArea.staff_fire(pick))
		_:
			pass


# Research and marketing --------------------------------------------------------------------------------------

func _research(park: Park) -> void:
	var cash: int = park.finance.cash
	var month: int = park.clock.month_count()
	var level: int = 0
	if cash > 6000000:
		level = 3
	elif cash > 3000000:
		level = 2
	elif cash > 1500000:
		level = 1
	if level != park.research.funding:
		_do(park, ParkArea.set_research(level))
	if month % 2 == 0:
		var category: String = Research.CATEGORIES[_rnd(Research.CATEGORIES.size(), month, 0, 111)]
		_do(park, ParkArea.set_research_priority(category, _rnd(3, month, 1, 112) != 0))


func _campaigns(park: Park, d: int) -> void:
	if park.clock.month_count() % 2 != 1 or park.finance.cash < 2500000:
		return
	var type: String = Marketing.TYPES[(park.clock.month_count() / 2) % Marketing.TYPES.size()]
	var ride_id: int = 0
	var item: String = ""
	for id: int in park.rides.ids:
		if park.rides.ride(id).state == Ride.State.OPEN:
			ride_id = id
			break
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s.def.kind == "food" or s.def.kind == "drink":
			item = s.def.id
			break
	_do(park, ParkArea.start_campaign(type, 1 + _rnd(2, d, 0, 121), ride_id, item))
	if not park.marketing.campaigns.is_empty() and _rnd(5, d, 1, 122) == 0:
		_do(park, ParkArea.stop_campaign(int(park.marketing.campaigns[0].get("id", 0))))


## The commands that the random actions rarely reach: a stall taken down, a
## demolition that is cancelled again, and a path piece laid and then undone
## with the inverse the command gave back (that is what the undo button does).
func _extras(park: Park, d: int) -> void:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.demolish_pending:
			_do(park, RideArea.ride_demolish_cancel(id))
			return
	match (d / 7) % 4:
		0:
			if park.stalls.ids.size() > 8:
				_do(park, RideArea.stall_demolish(park.stalls.ids[_rnd(park.stalls.ids.size(), d, 0, 301)]))
		1:
			if park.rides.ids.size() >= 4:
				var pick: int = park.rides.ids[_rnd(park.rides.ids.size(), d, 1, 302)]
				var r2: Ride = park.rides.ride(pick)
				if r2 != null and r2.state != Ride.State.BUILDING and not r2.is_tracked():
					_do(park, RideArea.ride_demolish(pick))
		_:
			var net: Array[Vector2i] = _net_tiles(park)
			if net.is_empty():
				return
			for i: int in 8:
				var t: Vector2i = net[_rnd(net.size(), d, i, 303)]
				var e: Vector2i = t + World.DIRS[_rnd(4, d, i, 304)]
				if not _tile_free(park, e, 5):
					continue
				var piece: Array = WorldArea.ground_tile(park.world, e)
				if piece.is_empty():
					continue
				var placed: CommandResult = _do(park, WorldArea.path_place([piece], PathNode.KIND_PATH, "paved"))
				if placed.ok:
					for inv: Dictionary in placed.inverse:
						_do(park, inv)
				return


# Chaos: one small random action a day ---------------------------------------------------------------------------------

func _chaos(park: Park, d: int) -> void:
	var rides: PackedInt32Array = park.rides.ids
	var stalls: PackedInt32Array = park.stalls.ids
	match _rnd(16, d, 0, 131):
		0, 1:
			if not rides.is_empty():
				_ride_setting(park, rides[_rnd(rides.size(), d, 1, 132)], d)
		2:
			if not stalls.is_empty():
				var s: Stall = park.stalls.stall(stalls[_rnd(stalls.size(), d, 2, 133)])
				if s != null:
					_do(park, RideArea.stall_price(s.id, clampi(s.price + 10 * (_rnd(5, d, 3, 134) - 2), 0, 2000)))
		3:
			if not stalls.is_empty():
				var s2: Stall = park.stalls.stall(stalls[_rnd(stalls.size(), d, 4, 135)])
				if s2 != null and s2.def.kind != "restroom" and _rnd(3, d, 5, 136) == 0:
					_do(park, RideArea.stall_open(s2.id, false))
		4:
			if not rides.is_empty():
				var r: Ride = park.rides.ride(rides[_rnd(rides.size(), d, 6, 137)])
				if r != null:
					_do(park, RideArea.ride_rename(r.id, "Ride %d" % (d % 97)))
		5:
			_extend_path(park, d)
		6:
			_remove_stub(park, d)
		7:
			if park.finance.admission != "rides":
				_do(park, ParkArea.entrance_fee(50 * _rnd(21, d, 1, 139)))
		8:
			if _rnd(8, d, 7, 138) == 0:
				_do(park, ParkArea.park_rename("Park %d" % (d % 53)))
		9:
			_try_scenery_remove(park, d)
		10:
			_try_item_remove(park, d)
		11:
			_try_demolish(park, d)
		12:
			_fireworks_edit(park, d)
		13:
			_try_trains(park, d)
		_:
			pass


func _ride_setting(park: Park, id: int, d: int) -> void:
	var r: Ride = park.rides.ride(id)
	if r == null:
		return
	var def: RideDef = r.def
	match _rnd(8, d, id, 141):
		0:
			_do(park, RideArea.ride_set(id, "price", clampi(r.price + 10 * (_rnd(7, d, id, 142) - 3), 0, 3000)))
		1:
			if def.duration_max > def.duration_min:
				_do(park, RideArea.ride_set(id, "duration_s", def.duration_min + _rnd(def.duration_max - def.duration_min + 1, d, id, 143)))
		2:
			_do(park, RideArea.ride_set(id, "power", 1 + _rnd(5, d, id, 144)))
		3:
			_do(park, RideArea.ride_set(id, "laps", 1 + _rnd(3, d, id, 145)))
		4:
			_do(park, RideArea.ride_set(id, "min_wait_s", 5 * _rnd(13, d, id, 146)))
			_do(park, RideArea.ride_set(id, "max_wait_s", 10 * _rnd(13, d, id, 147)))
		5:
			_do(park, RideArea.ride_set(id, "load_rule", _rnd(5, d, id, 148)))
		6:
			_do(park, RideArea.ride_set(id, "inspect_days", RideStore.INSPECT_CHOICES[_rnd(RideStore.INSPECT_CHOICES.size(), d, id, 149)]))
		_:
			if r.boats != null:
				var span: Vector2i = BoatHire.count_range(def)
				_do(park, RideArea.ride_set(id, "boats", span.x + _rnd(span.y - span.x + 1, d, id, 150)))


## A short branch off the network, in a random style. Now and then themed.
func _extend_path(park: Park, d: int) -> void:
	if park.finance.cash < KEEP * 2:
		return
	var net: Array[Vector2i] = _net_tiles(park)
	if net.is_empty():
		return
	var styles: Array = ["gravel", "paved", "brick", "boardwalk"]
	styles.append_array(WorldArea.THEMED_STYLES)
	var style: String = str(styles[_rnd(styles.size(), d, 0, 151)])
	var n: Vector2i = net[_rnd(net.size(), d, 1, 152)]
	var dir: int = _rnd(4, d, 2, 153)
	var tiles: Array = []
	for i: int in 2 + _rnd(5, d, 3, 154):
		var t: Vector2i = n + World.DIRS[dir] * (i + 1)
		if not _tile_free(park, t):
			break
		tiles.append(t)
	if tiles.is_empty():
		return
	_lay(park, tiles, PathNode.KIND_PATH, style)


## Takes away a dead end piece now and then.
func _remove_stub(park: Park, d: int) -> void:
	if _rnd(5, d, 0, 161) != 0:
		return
	var ids: PackedInt32Array = park.world.paths.ids
	var gates: Dictionary[Vector2i, bool] = _gate_tiles(park)
	for i: int in 12:
		var n: PathNode = park.world.paths.node(ids[_rnd(ids.size(), d, i, 162)])
		if n == null or n.kind != PathNode.KIND_PATH or n.link_count() != 1 or n.id == park.world.gate_node:
			continue
		# A piece beside a ride's gate is that ride's way out: leave it. (A cut
		# exit is a finding of its own, see the QA report.)
		var beside: bool = false
		for dir: int in 4:
			beside = beside or gates.has(n.tile + World.DIRS[dir])
		if not beside:
			_do(park, WorldArea.path_remove([n.id]))
			return


func _gate_tiles(park: Park) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		for s: int in park.rides.station_count(r):
			for which: String in ["entrance", "exit"]:
				var gate: Array = _gate_of(r, which, s)
				if not gate.is_empty():
					out[gate[0]] = true
	return out


func _try_scenery_remove(park: Park, d: int) -> void:
	var ids: PackedInt32Array = park.world.scenery_ids
	if ids.is_empty() or _rnd(4, d, 0, 171) != 0:
		return
	_do(park, WorldArea.scenery_remove(ids[_rnd(ids.size(), d, 1, 172)]))


func _try_item_remove(park: Park, d: int) -> void:
	if _rnd(6, d, 0, 173) != 0:
		return
	var ids: PackedInt32Array = park.world.paths.ids
	for i: int in 16:
		var n: PathNode = park.world.paths.node(ids[_rnd(ids.size(), d, i, 174)])
		if n == null:
			continue
		for edge: int in 4:
			if n.items[edge] != "":
				_do(park, WorldArea.item_remove(n.id, edge))
				return


## Takes away a ride now and then, when the park has plenty: the open ones go
## when they are empty (DESIGN 9.13).
func _try_demolish(park: Park, d: int) -> void:
	if park.rides.ids.size() < 8 or _rnd(10, d, 0, 181) != 0:
		return
	var r: Ride = park.rides.ride(park.rides.ids[_rnd(park.rides.ids.size(), d, 1, 182)])
	if r == null or r.scenario_placed:
		return
	if r.demolish_pending and _rnd(2, d, 2, 183) == 0:
		_do(park, RideArea.ride_demolish_cancel(r.id))
	else:
		_do(park, RideArea.ride_demolish(r.id))


func _fireworks_edit(park: Park, d: int) -> void:
	var fw: Fireworks = park.day_night.fireworks
	var slot: int = 0
	for s: int in range(1, Fireworks.MAX_SHOWS + 1):
		if fw.show_at(s) != null:
			slot = s
			break
	if slot == 0:
		return
	match _rnd(4, d, 0, 191):
		0:
			_do(park, FireworksArea.show_set(slot, {"schedule": Fireworks.SCHEDULES[_rnd(Fireworks.SCHEDULES.size(), d, 1, 192)]}))
		1:
			var pads: Array[int] = _pads(park)
			if not pads.is_empty():
				var cues: Array[Dictionary] = [FireworksArea.cue(_rnd(50000, d, 2, 193), pads[0], Fireworks.EFFECTS[_rnd(Fireworks.EFFECTS.size(), d, 3, 194)], "gold", "mid")]
				_do(park, FireworksArea.cue_add(slot, cues))
		2:
			var show: Fireworks.Show = fw.show_at(slot)
			if show != null and show.cues.size() > 4:
				var drop: Array[int] = [int(show.cues[0]["id"])]
				_do(park, FireworksArea.cue_delete(slot, drop))
		_:
			pass


## Edits a closed track ride: its trains, a speed, or the modifier of a piece.
func _try_trains(park: Park, d: int) -> void:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or not r.is_tracked() or r.state != Ride.State.CLOSED or (d + id) % 7 != 0:
			continue
		match _rnd(3, d, id, 201):
			0:
				var most: int = r.track.max_trains()
				_do(park, TrackArea.track_trains(id, 1 + _rnd(maxi(1, mini(most, 3)), d, id, 202), r.track.cars))
			1:
				var which: String = ["lift", "launch", "drive"][_rnd(3, d, id, 203)]
				var span: Vector2i = TrackArea.speed_limits(r.def, which)
				if span.y > 0:
					_do(park, TrackArea.track_speed(id, which, span.x + _rnd(span.y - span.x + 1, d, id, 204)))
			_:
				var count: int = r.track.segments.size()
				if count > 2:
					var modifier: String = ["", "brake", "block", "photo", "lift"][_rnd(5, d, id, 205)]
					_do(park, TrackArea.track_modify(id, 1 + _rnd(count - 1, d, id, 206), modifier, 80 if modifier == "brake" else 0))
		return


# The report -----------------------------------------------------------------------------------------------------------

func summary_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var kinds: Array = ok_counts.keys()
	kinds.sort()
	var parts: PackedStringArray = PackedStringArray()
	for k: String in kinds:
		parts.append("%s %d" % [k, ok_counts[k]])
	out.append("Commands that worked: " + ", ".join(parts))
	var made: Array = built.keys()
	made.sort()
	parts = PackedStringArray()
	for k: String in made:
		parts.append("%s x%d" % [k, built[k]])
	out.append("Built: " + ", ".join(parts))
	var failed: Array = failure_counts.keys()
	failed.sort()
	parts = PackedStringArray()
	for k: String in failed:
		parts.append("%s x%d" % [k, failure_counts[k]])
	out.append("Commands refused: " + ", ".join(parts))
	return out
