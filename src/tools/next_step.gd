# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name NextStep
extends RefCounted
## The one next useful thing (UX 7.7). It looks at the park and lists what
## keeps it standing still, most useful first: a ride that is almost running,
## then the park's basics. Each entry is short, with a button that does it.
## Pure: it only reads the park. act() runs an entry's button through the
## tools, the same way the player's own taps would.
##
## An entry is {"id": String (stable while the problem lasts, so the screen
## can tell it is the same one), "text": String, "button": String,
## "action": String, "target": int (a ride id, or 0), "def": String (for
## "place")}.
##
## Actions: "open", "connect", "test", "edit_track", "close_circuit",
## "add_lift", "add_brakes" and "panel" for a ride;
## "build", "hire", "place", "place_item", "place_ride", "ready_coasters",
## "faster", "open_park", "paths" and "finance" for the park.

## Guests before the park's basics are worth a word.
const GUESTS_FOR_BASICS: int = 15

## Open rides before the park counts as running: below this, and with no
## ride waiting on the player, the next step is another ride.
const RIDES_WANTED: int = 3

## Litter, sick and full bin thoughts, and the crowded one (Thoughts).
const LITTER_THOUGHTS: PackedStringArray = ["T34", "T35", "T36"]
const CROWD_THOUGHTS: PackedStringArray = ["T47"]
## Such thoughts in the summary's last 10 days per guest in the park before
## they are worth a word. A share, so a big park needs more than a small one.
const LITTER_SHARE: float = 0.25
const CROWD_SHARE: float = 0.25
## An open ride with fewer riders than this share of the guests over half a
## month, in a park with at least GUESTS_FOR_FEW_RIDERS guests, gets a hint
## naming why (GuestStore.why_not). Never in its first half month open.
const GUESTS_FOR_FEW_RIDERS: int = 30
const FEW_RIDERS_SHARE: float = 0.05
## The reasons GuestStore.why_not() counts, in its own order, which is also
## the order a tie goes. "rain" and "fits" have nothing to act on.
const WHY_REASONS: PackedStringArray = ["unknown", "no_way", "too_intense", "too_sickening", "afraid", "too_dear"]
## How near a food or drink stall a bin must be, in tiles.
const BIN_REACH: int = 4

## The quiet stretch (idle_steps): while the park has nothing else to say and the
## player has money, a short ladder keeps something worth doing lit: a ride of a
## kind the park has not got, a stall guests will need soon, a ready made coaster,
## then speed. It ends by itself: once the park has this many rides, the player
## is doing their own thing.
const IDLE_RIDES: int = 6
## "Try 2x" stays up for the first game days only: at 1x a day takes about a minute.
const FASTER_DAYS: int = 30
## Hiring: the cash a hire line needs, in months of the wage after the fee, so it is
## never lit for a park that could not carry the wage; how long a new hire has to
## work before the same line comes back; and how many path tiles one handyman is
## wanted for.
const HIRE_MONTHS: int = 3
const HIRE_QUIET_DAYS: int = 7
const PATHS_PER_HANDYMAN: int = 60
const MAX_HANDYMEN: int = 8
## Guests before a food stall, then a restroom, is worth a word ahead of the basics.
const GUESTS_FOR_FOOD_SOON: int = 6
const GUESTS_FOR_RESTROOM_SOON: int = 10
## Cash a suggestion leaves untouched, in cents, for paths and stalls ($2,000).
const SPARE_CENTS: int = 200000
## How many of the cheapest rides are tried for room, and how far from the gate.
const FIT_TRIES: int = 4
const FIT_RADIUS: int = 14
## Checks one read of the room search may make (a check costs up to 0.3 ms in a big
## park): a longer search goes on in the next reads.
const FIT_BUDGET: int = 64
const FIT_BUDGET_SMALL: int = 40
const FIT_SMALL_PARK: int = 20

## Ride stages, the nearest to running first.
const STAGE_READY: int = 0
const STAGE_CONNECT: int = 1
const STAGE_TEST: int = 2
const STAGE_OTHER: int = 3

## Every sentence the line says, with its button: [key, text, button]. %s is
## a ride's name (litter_bins: a stall's). The steps and sample_lines() read
## them from here only, so a test and the layout audit see what the game
## says. At most about 70 characters besides the name, and never what the
## button says (the layout must fit at 200 % text beside the goal card).
## test_failed has no fixed text (fail_words) and few_dear and the repair
## buttons carry a price.
const LINES: Array = [
	["money", "Money is short. A loan can help.", "Finance"],
	["first_ride", "Guests come to ride. Your park has no rides yet.", "Build"],
	["park_closed", "The park is closed. Guests can't come in.", "Open park"],
	["mechanic", "Rides break down, and nobody can fix them.", "Hire a mechanic"],
	["more_rides", "Guests want more to ride.", "Build"],
	["different_ride", "Guests like variety. Try the %s.", "Build"],
	["food_soon", "Guests will be hungry soon. A snack stall helps.", "Build one"],
	["restroom_soon", "Guests will want a restroom soon.", "Build one"],
	["goal_stall", "Goal: open a %s stall.", "Build one"],
	["goal_ride", "Goal: open the %s.", "Build"],
	["first_coaster", "Your first coaster: pick a ready made one.", "Pick one"],
	["faster", "Nothing to do? Try 2x.", "2x"],
	["free", "%s is free. Guests pay nothing.", "Set price"],
	["restroom", "Guests need a restroom.", "Build one"],
	["food", "Guests are hungry. There is nothing to eat.", "Build one"],
	["handyman", "Paths need sweeping.", "Hire a handyman"],
	["litter_bins", "Guests mind the litter. %s has no bin near it.", "Bins"],
	["litter", "Guests mind the litter. The sweepers can't keep up.", "Hire a handyman"],
	["crowded", "The paths are too crowded.", "Paths"],
	["broken", "%s broke down, and nobody can fix it.", "Hire a mechanic"],
	["close", "%s is near its station.", "Finish it for me"],
	["unfinished", "%s: its track doesn't reach the station yet.", "Keep building"],
	["test_failed", "%s failed its test.", "Fix track"],
	["no_lift", "%s: the train won't get up its first climb.", "Add lift"],
	["test", "%s needs a test run.", "Test"],
	["no_way_in", "%s: no way in.", "Connect"],
	["no_way_in_or_out", "%s has no way in or out.", "Connect"],
	["no_way_out", "%s: no way out.", "Connect"],
	["cut_off", "%s: its path doesn't reach the park gate.", "Connect"],
	["calm", "%s passed, but almost no guest would ride it.", "Park engineer"],
	["ready", "%s is ready.", "Open"],
	["few_unknown", "Few guests know %s.", "Info kiosk"],
	["few_unknown_paths", "Few guests know %s. Rides by busy paths get noticed.", "Ride panel"],
	["few_wild", "Most guests find %s too wild.", "Build"],
	["few_sick", "%s makes most guests feel sick.", "Build"],
	["few_dear", "The price of %s is too high for most guests.", "Set %s"],
	["dear", "%s costs more than guests will pay.", "Set %s"],
	["few_no_way", "Many guests can't get to %s.", "Connect"],
	["few_afraid", "Guests still fear %s after the crash. It passes.", ""],
]


## The line's button for a failed coaster the park engineer can look at.
const ENGINEER_BUTTON: String = "Park engineer"
## A passed coaster that fewer than this many percent of guests would ride is
## not worth opening as it is (the same limit as UiTestCard.NOBODY_PERCENT).
const NOBODY_PERCENT: int = 10

## Work counters, for the tests that bound what one read of the next step
## line costs (NextStepWatch spreads its reads over frames). Only counted.
static var counted_ride_steps: int = 0
static var counted_why_not: int = 0

## The park's basics come in parts, so a reader can make one part at a time:
## 0 restroom, food and handyman, 1 litter, 2 crowding (basics_part()).
const BASICS_PARTS: int = 3


## Every next step, most useful first. Empty when the park is running. Pure.
static func all(park: Park) -> Array[Dictionary]:
	if park == null or park.rides == null:
		return [] as Array[Dictionary]
	var steps: Dictionary[int, Dictionary] = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.demolish_pending:
			continue
		steps[id] = ride_step(park, r)
	var guests: int = park.guests.ids.size() if park.guests != null else 0
	var basics: Array[Dictionary] = []
	if guests >= GUESTS_FOR_BASICS:
		for part: int in BASICS_PARTS:
			basics.append_array(basics_part(park, part, guests))
	var few: Dictionary = {}
	if guests >= GUESTS_FOR_FEW_RIDERS:
		few = _few_riders(park, guests, not is_sandbox(park))
	return assemble(park, steps, basics, few)


## The list all() makes, from parts made before: each ride's ride_step() by
## id (a ride missing here counts as having no step), the basics_part()s in
## order, and the few riders step or {}. Equal parts give an equal list. Pure.
static func assemble(park: Park, steps: Dictionary[int, Dictionary], basics: Array[Dictionary], few: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if park == null or park.rides == null:
		return out
	var rides: Array[Dictionary] = []
	var unfinished: Array[Dictionary] = []
	var any_ride: bool = false
	var any_open: bool = false
	var open_count: int = 0
	var any_broken: bool = false
	# A sandbox has no money worries (UX 7.7): no money steps there.
	var money: bool = not is_sandbox(park)
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.demolish_pending:
			continue
		any_ride = true
		if r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN:
			any_open = true
			open_count += 1
		if r.state == Ride.State.BROKEN:
			any_broken = true
		var step: Dictionary = steps.get(id, {})
		if step.is_empty():
			continue
		if bool(step.get("work", false)):
			unfinished.append(step)
		else:
			rides.append(step)
	rides.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["stage"]) < int(b["stage"]) or (int(a["stage"]) == int(b["stage"]) and int(a["target"]) < int(b["target"])))
	out.append_array(rides)
	if not any_ride:
		if money and _short_of_money(park):
			out.append(_entry("money", text("money"), button("money"), "finance"))
		out.append(_entry("first_ride", text("first_ride"), button("first_ride"), "build"))
	var guests: int = park.guests.ids.size() if park.guests != null else 0
	if any_open and park.scenario != null and not park.scenario.park_open:
		out.append(_entry("park_closed", text("park_closed"), button("park_closed"), "open_park"))
	# The first minutes are about fun: with one ride running and nothing
	# broken, another ride comes before the mechanic.
	var mechanic: Dictionary = {}
	if any_open and not _has_staff(park, "mechanic") and _can_carry(park, "mechanic"):
		mechanic = _entry("mechanic", text("mechanic"), button("mechanic"), "hire", 0, "mechanic")
	var more: Dictionary = {}
	if any_open and open_count < RIDES_WANTED and rides.is_empty() and unfinished.is_empty():
		more = _entry("more_rides", text("more_rides"), button("more_rides"), "build")
		# A ride of a kind the park has not got goes in the player's hand: the Build
		# sheet would offer the same first ride again.
		var fresh: String = suggest_ride(park)
		if not fresh.is_empty():
			more["action"] = "place_ride"
			more["def"] = fresh
	var fun_first: bool = open_count == 1 and not any_broken and not more.is_empty()
	if fun_first:
		out.append(more)
	# Quick wins come before a coaster that needs real work.
	if not mechanic.is_empty():
		out.append(mechanic)
	var free: Ride = _free_ride(park) if money else null
	if free != null:
		out.append(_entry("free:%d" % free.id, text("free") % free.name, button("free"), "panel", free.id))
	out.append_array(unfinished)
	if not fun_first and not more.is_empty():
		out.append(more)
	if guests >= GUESTS_FOR_BASICS:
		out.append_array(basics)
	# One open ride hardly anyone rides, with the main reason (at most one).
	if guests >= GUESTS_FOR_FEW_RIDERS and not few.is_empty():
		out.append(few)
	if out.is_empty() and any_open:
		out.append_array(idle_steps(park, open_count, guests))
	for i: int in out.size():
		out[i] = priced(park, out[i])
	return out


## What keeps the quiet stretch lit, in order (IDLE_RIDES): only asked when nothing
## else is listed and a ride is open. Pure.
static func idle_steps(park: Park, open_count: int, guests: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kinds: Dictionary[String, int] = _built_kinds(park)
	var total: int = 0
	for n: int in kinds.values():
		total += n
	if total < IDLE_RIDES:
		var fresh: String = suggest_ride(park)
		if not fresh.is_empty():
			var def: RideDef = park.defs.rides[fresh]
			out.append(_entry("different_ride", text("different_ride") % def.name, button("different_ride"), "place_ride", 0, fresh))
	if guests >= GUESTS_FOR_FOOD_SOON and not _has_stall(park, "food"):
		var food: String = _affordable_stall(park, "food")
		if not food.is_empty():
			out.append(_entry("food_soon", text("food_soon"), button("food_soon"), "place", 0, food))
	if guests >= GUESTS_FOR_RESTROOM_SOON and not _has_stall(park, "restroom"):
		var restroom: String = _affordable_stall(park, "restroom")
		if not restroom.is_empty():
			out.append(_entry("restroom_soon", text("restroom_soon"), button("restroom_soon"), "place", 0, restroom))
	var goal: Dictionary = GoalStep.step(park)
	if not goal.is_empty():
		out.append(goal)
	# The first coaster line stays out when the goal line already points to the ready made ones.
	if open_count >= 2 and not _has_coaster(park) and str(goal.get("action", "")) != "ready_coasters" and _ready_coaster_affordable(park):
		var first_words: String = text("first_coaster")
		if GoalStep.excitement_wanted(park) > 0:
			first_words = "Your first coaster: pick one that counts for the goal."
		out.append(_entry("first_coaster", first_words, button("first_coaster"), "ready_coasters"))
	if park.clock.tick < FASTER_DAYS * SimClock.TICKS_PER_DAY:
		out.append(_entry("faster", text("faster"), button("faster"), "faster"))
	return out


static func _has_open_stall(park: Park, kind: String) -> bool:
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if st != null and st.open and st.def != null and st.def.kind == kind:
			return true
	return false


## The rides of the park by def id, the demolished ones left out. Pure.
static func _built_kinds(park: Park) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.demolish_pending or r.def == null:
			continue
		out[r.def.id] = int(out.get(r.def.id, 0)) + 1
	return out


## A flat ride of a kind the park has not got, the cheapest the park may build with
## its cash less SPARE_CENTS, or "". Never a kind already built, so the line never
## offers the same ride twice. Pure.
static func suggest_ride(park: Park, dear_to: int = 0) -> String:
	# The dearest-first search of a value goal is a search of its own (_suggest_dear).
	if dear_to > 0:
		return _suggest_dear(park, dear_to)
	_asked_cheap = true
	var kinds: Dictionary[String, int] = _built_kinds(park)
	var money: bool = park.finance != null and park.finance.enabled and not is_sandbox(park)
	var ids: Array = park.defs.rides.keys()
	ids.sort()
	var found: Array[RideDef] = []
	for id: Variant in ids:
		var def: RideDef = park.defs.rides[id]
		if def == null or def.kind != "flat" or kinds.has(def.id) or not RideArea.is_available(park, def.id):
			continue
		if money and def.build_cost > park.finance.cash - SPARE_CENTS:
			continue
		found.append(def)
	# The cheapest first, by cost then id, and the first that has room near the gate.
	found.sort_custom(func(a: RideDef, b: RideDef) -> bool: return a.build_cost < b.build_cost or (a.build_cost == b.build_cost and a.id < b.id))
	var tries: int = mini(found.size(), FIT_TRIES)
	var names: PackedStringArray = PackedStringArray()
	for n: int in tries:
		names.append(found[n].id)
	# What the answer depends on: the candidates, and what stands near the gate (the
	# rides, stalls, paths, and the land and shape of the world). Not the items on the
	# paths: guests break them and handymen mend them all day, and no ride needs one.
	var w: World = park.world
	var key: String = "%d|%d|%d|%d|%d|%d|%s" % [park.get_instance_id(), park.rides.ids.size(), park.stalls.ids.size(), w.paths.ids.size(), w.shape_version, w.land_version, ",".join(names)]
	if key != _fit_key:
		# The last answer stays on the line while the new search runs, so it does not
		# go and come back. It never crosses over to another park.
		if not _fit_key.begins_with("%d|" % park.get_instance_id()):
			_fit_last = ""
		elif _fit_done:
			_fit_last = _fit_def
		_fit_key = key
		_fit_def = ""
		_fit_done = false
		_fit_k = 0
		_fit_p = 0
	# The search is shared over reads: a read does at most FIT_BUDGET checks, the
	# next goes on. Until it ends the last answer stays, if the park may still build
	# it. A failure is kept too.
	# A small park checks fast: more checks per read, so a young park gets its answer
	# in the first reads.
	var stop_at: int = fit_checks + (FIT_BUDGET if park.rides.ids.size() + park.stalls.ids.size() > FIT_SMALL_PARK else FIT_BUDGET_SMALL)
	while not _fit_done:
		if _fit_k >= tries:
			_fit_done = true
			break
		var step: int = _room_step(park, found[_fit_k], stop_at)
		if step > 0:
			_fit_def = found[_fit_k].id
			_fit_done = true
		elif step == 0:
			_fit_k += 1
			_fit_p = 0
		else:
			return _fit_last if names.has(_fit_last) else ""
	return _fit_def


## True while a room search that the last goal line read asked for has not found its
## answer: an answer made now has a gap. A search nobody asked in that read does not
## count, and is dropped at the next one (begin_asking).
static func fit_pending(park: Park) -> bool:
	var mine: String = "%d|" % park.get_instance_id()
	if _asked_cheap and _fit_key.begins_with(mine) and not _fit_done:
		return true
	return _asked_dear and _dear_key.begins_with(mine) and _dear_pending


## The goal line calls this at the start of every read it works out afresh: what was
## not asked in the read before is let go, and the asking starts again.
static func begin_asking() -> void:
	if _dear_pending and not _asked_dear:
		_dear_key = ""
		_dear_pending = false
	if not _fit_done and not _asked_cheap:
		_fit_key = ""
	_asked_cheap = false
	_asked_dear = false


## Forgets every room search (a test, or a new park).
static func reset_search() -> void:
	_fit_key = ""
	_fit_def = ""
	_fit_last = ""
	_fit_done = false
	_fit_k = 0
	_fit_p = 0
	_dear_key = ""
	_dear_res = {}
	_dear_cur = ""
	_dear_p = 0
	_dear_pending = false
	_dear_last = ""
	_asked_cheap = false
	_asked_dear = false


## What the dearest-first search (a value goal) knows. Its results belong to the
## world (the candidates, the rides, stalls, paths and land), never to the money:
## dear_to and the cash only choose among them, so a sale does not start it over.
static var _dear_key: String = ""
## Ride def id to 1 (has room) or 0 (no room), for this key.
static var _dear_res: Dictionary = {}
static var _dear_cur: String = ""
static var _dear_p: int = 0
static var _dear_pending: bool = false
static var _dear_last: String = ""
static var _asked_cheap: bool = false
static var _asked_dear: bool = false


## The dearest flat ride of a kind the park lacks that costs no more than dear_to (and
## than the cash less SPARE_CENTS) and has room near the gate, or "".
static func _suggest_dear(park: Park, dear_to: int) -> String:
	_asked_dear = true
	var kinds: Dictionary[String, int] = _built_kinds(park)
	var money: bool = park.finance != null and park.finance.enabled and not is_sandbox(park)
	var ids: Array = park.defs.rides.keys()
	ids.sort()
	var found: Array[RideDef] = []
	var names: PackedStringArray = PackedStringArray()
	for id: Variant in ids:
		var def: RideDef = park.defs.rides[id]
		if def == null or def.kind != "flat" or kinds.has(def.id) or not RideArea.is_available(park, def.id):
			continue
		found.append(def)
	found.sort_custom(func(a: RideDef, b: RideDef) -> bool: return a.build_cost > b.build_cost or (a.build_cost == b.build_cost and a.id < b.id))
	for def: RideDef in found:
		names.append(def.id)
	var limit: int = dear_to
	if money:
		limit = mini(limit, park.finance.cash - SPARE_CENTS)
	var w: World = park.world
	var key: String = "%d|%d|%d|%d|%d|%d|%s" % [park.get_instance_id(), park.rides.ids.size(), park.stalls.ids.size(), w.paths.ids.size(), w.shape_version, w.land_version, ",".join(names)]
	if key != _dear_key:
		if not _dear_key.begins_with("%d|" % park.get_instance_id()):
			_dear_last = ""
		_dear_key = key
		_dear_res = {}
		_dear_cur = ""
		_dear_p = 0
	_dear_pending = false
	var stop_at: int = fit_checks + (FIT_BUDGET if park.rides.ids.size() + park.stalls.ids.size() > FIT_SMALL_PARK else FIT_BUDGET_SMALL)
	var examined: int = 0
	for def: RideDef in found:
		if def.build_cost > limit:
			continue
		examined += 1
		if examined > FIT_TRIES:
			break
		var known: int = int(_dear_res.get(def.id, -1))
		if known == 1:
			_dear_last = def.id
			return def.id
		if known == 0:
			continue
		if _dear_cur != def.id:
			_dear_cur = def.id
			_dear_p = 0
		# _room_step walks from _fit_p: lend it this search's place.
		var kept_p: int = _fit_p
		_fit_p = _dear_p
		var step: int = _room_step(park, def, stop_at)
		_dear_p = _fit_p
		_fit_p = kept_p
		if step > 0:
			_dear_res[def.id] = 1
			_dear_cur = ""
			_dear_last = def.id
			return def.id
		if step == 0:
			_dear_res[def.id] = 0
			_dear_cur = ""
			_dear_p = 0
		else:
			# The budget ran out. The last answer stays while it is still within reach.
			_dear_pending = true
			return _dear_last if names.has(_dear_last) and park.defs.rides[_dear_last].build_cost <= limit else ""
	return ""


static var _fit_key: String = ""
static var _fit_def: String = ""
## The answer of the search before this one, shown while this one runs.
static var _fit_last: String = ""
static var _fit_done: bool = false
static var _fit_k: int = 0
static var _fit_p: int = 0
## Tests set this to stand for park.check on a ride place command: it gets the
## park, the ride def id and the tile and returns true when it fits.
static var fit_probe: Callable = Callable()
## Checks made by the room search since the program began, for tests to count.
static var fit_checks: int = 0


static var _fit_offsets: Array[Vector2i] = []


## The tiles looked at, as offsets from the gate, the nearest ring first: every
## second tile of every second row from 2 to FIT_RADIUS away (a ride is 2 tiles
## wide at least).
static func _fit_order() -> Array[Vector2i]:
	if _fit_offsets.is_empty():
		for r: int in range(2, FIT_RADIUS + 1, 2):
			for dy: int in range(-r, r + 1, 2):
				for dx: int in range(-r, r + 1, 2):
					if maxi(absi(dx), absi(dy)) == r:
						_fit_offsets.append(Vector2i(dx, dy))
	return _fit_offsets


## Looks for room for this ride within FIT_RADIUS of the gate, from tile number
## _fit_p on, until fit_checks reaches stop_at. Returns 1 when it fits, 0 when the
## whole area is searched and it does not, and -1 when the budget ran out first.
static func _room_step(park: Park, def: RideDef, stop_at: int) -> int:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	if gate == null:
		return 1
	var order: Array[Vector2i] = _fit_order()
	while _fit_p < order.size():
		if fit_checks >= stop_at:
			return -1
		var t: Vector2i = gate.tile + order[_fit_p]
		_fit_p += 1
		# Land not owned, water and paths are passed over without a check.
		if not park.world.in_map(t) or not park.world.is_owned(t) or park.world.is_water(t) or not park.world.paths.nodes_at(t).is_empty():
			continue
		fit_checks += 1
		var ok: bool = bool(fit_probe.call(park, def.id, t)) if fit_probe.is_valid() else park.check(RideArea.ride_place(def.id, t.x, t.y, 0)).ok
		if ok:
			return 1
	return 0


## The cheapest stall of a kind the park may build and can pay for, or "".
static func _affordable_stall(park: Park, kind: String) -> String:
	var def_id: String = _cheapest_stall(park, kind)
	if def_id.is_empty():
		return ""
	var def: StallDef = park.defs.stalls[def_id]
	if park.finance != null and park.finance.enabled and not is_sandbox(park) and def.build_cost > park.finance.cash:
		return ""
	return def_id


## True when the park has a tracked ride of any kind.
static func _has_coaster(park: Park) -> bool:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and not r.demolish_pending and r.is_tracked():
			return true
	return false


## True when a built-in ready made coaster can be placed here and paid for.
static func _ready_coaster_affordable(park: Park) -> bool:
	var money: bool = park.finance != null and park.finance.enabled and not is_sandbox(park)
	for id: String in park.defs.design_ids():
		var design: TrackDesign = park.defs.designs[id]
		# Not design.availability(): its first call builds the families table, about
		# half a second. The Build sheet tells the rest when it opens.
		if design == null or not design.problem.is_empty() or design.ride_def == null or park.research.is_locked(park, design.ride) or not RideArea.is_available(park, design.ride):
			continue
		if not money or design.flat_cost <= park.finance.cash:
			return true
	return false


## One part of the park's basics (BASICS_PARTS), for a park with at least
## GUESTS_FOR_BASICS guests: what all() lists there, in its order. Pure.
static func basics_part(park: Park, part: int, guests: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match part:
		0:
			if not _has_stall(park, "restroom"):
				var def: String = _cheapest_stall(park, "restroom")
				if not def.is_empty():
					out.append(_entry("restroom", text("restroom"), button("restroom"), "place", 0, def))
			if not _has_stall(park, "food"):
				var def: String = _cheapest_stall(park, "food")
				if not def.is_empty():
					out.append(_entry("food", text("food"), button("food"), "place", 0, def))
			if not _has_staff(park, "handyman") and _can_carry(park, "handyman"):
				out.append(_entry("handyman", text("handyman"), button("handyman"), "hire", 0, "handyman"))
		1:
			# What many guests have been thinking lately (DESIGN 8.3 summary).
			if _thought_share(park, LITTER_THOUGHTS, guests) >= LITTER_SHARE:
				var bare: Stall = _stall_without_bin(park)
				var bin: String = _cheapest_bin(park)
				if bare != null and not bin.is_empty():
					out.append(_entry("litter_bins", text("litter_bins") % bare.name, button("litter_bins"), "place_item", bare.id, bin))
				elif _has_staff(park, "handyman") and _wants_handyman(park):
					out.append(_entry("litter", text("litter"), button("litter"), "hire", 0, "handyman"))
		2:
			if _thought_share(park, CROWD_THOUGHTS, guests) >= CROWD_SHARE:
				out.append(_entry("crowded", text("crowded"), button("crowded"), "paths"))
	return out




## A line that hires gets the money on it: the fee on the button and "Then $200 a month."
## at the end of the line, both read from the sim. Any other line comes back as it was.
## Done once, so every place that builds a hire line may call it. Pure.
static func priced(park: Park, step: Dictionary) -> Dictionary:
	if step.is_empty() or str(step.get("action", "")) != "hire" or bool(step.get("priced", false)):
		return step
	var kind: String = str(step.get("def", ""))
	if kind.is_empty() or park == null or park.staff == null:
		return step
	var out: Dictionary = step.duplicate()
	out["button"] = hire_button(park, kind)
	var then: String = hire_then(park, kind)
	if not then.is_empty():
		out["text"] = "%s %s" % [str(step.get("text", "")), then]
	out["priced"] = true
	return out


## The fee the hire command charges now, read from the sim: 0 without money.
static func hire_fee(park: Park, kind: String) -> int:
	return park.check(StaffArea.staff_hire(kind)).cost if park.finance.enabled else 0


## "Hire a mechanic, $50": what the button takes from the cash is on it.
static func hire_button(park: Park, kind: String) -> String:
	var fee: int = hire_fee(park, kind)
	return "Hire %s, %s" % [hire_name(kind), ToolText.money(fee)] if fee > 0 else "Hire %s" % hire_name(kind)


## Who a hire line hires, with the right article: "a mechanic", "a guard", "an entertainer".
static func hire_name(kind: String) -> String:
	match kind:
		"security":
			return "a guard"
		"entertainer":
			return "an entertainer"
	return "a %s" % kind


## "Then $200 a month.": what comes after the fee. Empty without money.
static func hire_then(park: Park, kind: String) -> String:
	if not park.finance.enabled or park.staff == null:
		return ""
	return "Then %s a month." % ToolText.money(park.staff.wage(kind, 1))


## True when the park can pay the hire fee and months of the wage (always without
## money). A hire line is never lit for a park that cannot.
static func _can_carry(park: Park, kind: String) -> bool:
	if park.finance == null or not park.finance.enabled or is_sandbox(park) or park.staff == null:
		return true
	return park.finance.cash >= StaffStore.HIRE_FEE + HIRE_MONTHS * park.staff.wage(kind, 1)


## How many handymen the paths call for: one, and one more for every
## PATHS_PER_HANDYMAN path tiles, at most MAX_HANDYMEN.
static func handymen_wanted(park: Park) -> int:
	return clampi(1 + park.world.paths.ids.size() / PATHS_PER_HANDYMAN, 1, MAX_HANDYMEN)


## True when another handyman is a sensible answer to the litter: fewer than the
## paths call for, none hired this past week (the new one has not had time to
## sweep), and the wage can be carried. Past that, bins are what helps (the bin
## line) or nothing. Pure.
static func _wants_handyman(park: Park) -> bool:
	if park.staff.count_of("handyman") >= handymen_wanted(park) or not _can_carry(park, "handyman"):
		return false
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		if m.kind == "handyman" and park.clock.tick - m.hired_tick < HIRE_QUIET_DAYS * SimClock.TICKS_PER_DAY:
			return false
	return true


## True in a sandbox park, where the money steps say nothing.
static func is_sandbox(park: Park) -> bool:
	return park.scenario != null and park.scenario.def != null and park.scenario.def.sandbox


## The first next step, or empty. Pure.
static func first(park: Park) -> Dictionary:
	var list: Array[Dictionary] = all(park)
	return list[0] if not list.is_empty() else {}


## What keeps one ride from guests, or empty when nothing does (or when it is
## busy: testing, broken, crashed or being demolished). Adds "stage". Pure.
static func ride_step(park: Park, r: Ride) -> Dictionary:
	counted_ride_steps += 1
	var name: String = r.name if not r.name.is_empty() else "This ride"
	if r.state == Ride.State.BROKEN and not _has_staff(park, "mechanic") and _can_carry(park, "mechanic"):
		var fix: Dictionary = _ride_entry(r, STAGE_READY, "broken", text("broken") % name, button("broken"), "hire")
		fix["def"] = "mechanic"
		# What the tap takes is on the button (the fee), and what comes after is in the line.
		# One tap hires, and a mechanic goes to the broken ride on their own.
		return priced(park, fix)
	if r.state == Ride.State.TESTING or r.state == Ride.State.BROKEN or r.state == Ride.State.CRASHED:
		return {}
	if r.is_tracked() and r.track != null and not r.track.is_circuit_complete():
		var work: Dictionary = {}
		if TrackQueries.new().may_close(park, r.id):
			work = _ride_entry(r, STAGE_OTHER, "close", text("close") % name, button("close"), "close_circuit")
		else:
			work = _ride_entry(r, STAGE_OTHER, "unfinished", text("unfinished") % name, button("unfinished"), "edit_track")
		work["work"] = true
		return work
	if r.is_tracked() and r.state != Ride.State.OPEN and (r.needs_test or r.excitement < 0):
		if not r.test_fail.is_empty():
			# The same test again would fail the same way: the track needs work.
			# The one tap repair, with its price, when the track has one; the
			# builder only when it has none.
			var fix: Dictionary = _ride_entry(r, STAGE_OTHER, "test_failed", fail_words(name, r.test_fail), button("test_failed"), "edit_track")
			var repair: Dictionary = TrackArea.repair(park, r.id)
			if not repair.is_empty():
				var cost: int = park.check(repair["command"]).cost
				fix["button"] = short_repair(str(repair["label"]))
				if park.finance != null and park.finance.enabled and cost > 0:
					fix["button"] = "%s, %s" % [fix["button"], ToolText.money(cost)]
				fix["action"] = "repair"
			# A finished track whose test failed as it stands: the park engineer
			# can look at it. The ride panel has his button, next to the repair
			# and Fix it myself, so the line points there.
			if TrackEngineer.can_help(park, r.id):
				fix["button"] = ENGINEER_BUTTON
				fix["action"] = "panel"
			fix["work"] = true
			return fix
		var climb: int = first_climb_without_lift(park, r)
		if climb >= 0:
			var lift: Dictionary = _ride_entry(r, STAGE_TEST, "no_lift", text("no_lift") % name, button("no_lift"), "add_lift")
			lift["def"] = str(climb)
			return lift
		return _ride_entry(r, STAGE_TEST, "test", text("test") % name, button("test"), "test")
	# A coaster that passed its test but almost nobody would ride: the engineer
	# can calm it. The ride panel has his button, so the line points there.
	if r.is_tracked() and r.state == Ride.State.CLOSED and r.track != null and r.track.test_state == TrackRide.TestState.PASSED \
			and park.rides.suits_percent(r) >= 0 and park.rides.suits_percent(r) < NOBODY_PERCENT and can_calm(park, r.id):
		var calm: Dictionary = _ride_entry(r, STAGE_OTHER, "calm", text("calm") % name, button("calm"), "panel")
		calm["work"] = true
		return calm
	var link: String = RideLink.problem(park, r)
	if not link.is_empty():
		var key: String = "no_way_in"
		if r.entrance.x < 0 and r.exit.x < 0:
			key = "no_way_in_or_out"
		elif link == "exit_not_connected":
			key = "no_way_out"
		elif link == "path_cut_off" or link == "exit_cut_off":
			key = "cut_off"
		return _ride_entry(r, STAGE_CONNECT, "connect", text(key) % name, button(key), "connect")
	if r.state == Ride.State.OPEN:
		return _dear_step(park, r, name)
	var open: CommandResult = park.check(RideArea.ride_open(r.id))
	if open.ok:
		return _ride_entry(r, STAGE_READY, "ready", text("ready") % name, button("ready"), "open")
	return _ride_entry(r, STAGE_OTHER, "other", "%s: %s" % [name, ToolText.reason(park, open)], "Show", "panel")


## An open ride priced over the line where guests start to refuse (the fair price
## the ride page names): the line sets the price guests like. Nothing in a sandbox,
## in an entrance fee park or while the ride's worth is not known. Pure.
static func _dear_step(park: Park, r: Ride, name: String) -> Dictionary:
	if park.finance == null or not park.finance.enabled or is_sandbox(park) or park.finance.admission == "entrance" or r.price <= 0:
		return {}
	var fair: int = park.rides.fair_price(park, r)
	var liked: int = park.rides.suggested_price(park, r)
	if fair <= 0 or liked <= 0 or r.price <= fair:
		return {}
	return _ride_entry(r, STAGE_OTHER, "dear", text("dear") % name, button("dear") % ToolText.money(liked), "set_price").merged({"def": str(liked)}, true)


## True when the park engineer can calm this ride (TrackEngineer.can_calm).
static func can_calm(park: Park, ride_id: int) -> bool:
	return TrackEngineer.can_calm(park, ride_id)


## A sentence from LINES by its key, or "" for an unknown key.
static func text(key: String) -> String:
	for row: Array in LINES:
		if str(row[0]) == key:
			return str(row[1])
	return ""


## A button label from LINES by its key, or "".
static func button(key: String) -> String:
	for row: Array in LINES:
		if str(row[0]) == key:
			return str(row[2])
	return ""


## Every line the next step line can say, as [text, button], with this name
## for the ride (and a stall named after it for the bin line), for the layout
## audit at every text size. A failed test comes with each way it can fail
## and each repair button, priced; the price line with a price.
static func sample_lines(name: String) -> Array:
	var out: Array = []
	var fails: PackedStringArray = [
		"The train came in too fast. Add brakes before the station.",
		"A train rolled back on piece 19. It climbs there without a chain lift. Make this climb a lift.",
		"A train went faster than this type allows on piece 19.",
		"The test did not finish."]
	for row: Array in LINES:
		var key: String = str(row[0])
		var words: String = str(row[1])
		if words.contains("%s"):
			words = words % ("%s Stall 12" % name if key == "litter_bins" else name)
		match key:
			"test_failed":
				for fail: String in fails:
					for label: String in ["Add brakes before the station", "Make this climb a lift", "Carry the lift over the top"]:
						out.append([fail_words(name, fail), "%s, %s" % [short_repair(label), ToolText.money(123400)]])
					out.append([fail_words(name, fail), str(row[2])])
					out.append([fail_words(name, fail), ENGINEER_BUTTON])
			"few_dear":
				out.append([words, str(row[2]) % ToolText.money(1250)])
			_:
				out.append([words, str(row[2])])
	return out


## The repair's label, short enough for the hint line's button at 200 % text
## (the test card shows the full one): "Add brakes before the station" is
## "Add brakes" there.
static func short_repair(label: String) -> String:
	match label:
		"Add brakes before the station":
			return "Add brakes"
		"Make this climb a lift":
			return "Add a lift"
		"Carry the lift over the top":
			return "Longer lift"
	return label


## The hint line for a failed test: the name and what happened, short, with
## the advice left to the button ("Looping Coaster 1: the train rolled back on
## piece 9."). From the first sentence of the ride's test_fail.
static func fail_words(name: String, fail: String) -> String:
	var first: String = fail.get_slice(". ", 0).trim_suffix(".").strip_edges()
	if first.is_empty():
		return text("test_failed") % name
	if first.begins_with("A train ") or first.begins_with("The train "):
		first = "the train " + first.get_slice("train ", 1)
	else:
		first = first.left(1).to_lower() + first.substr(1)
	return "%s: %s." % [name, first]


## The first piece that climbs, in train order, before any chain lift and
## before any drop, when it has no chain and the ride type can have one: the
## train leaves the station slowly and will not get up it. -1 when there is
## none. Pure.
static func first_climb_without_lift(park: Park, r: Ride) -> int:
	if r == null or r.track == null:
		return -1
	var t: TrackRide = r.track
	for i: int in range(1, t.segments.size()):
		var seg: TrackSegment = t.segments[i]
		if seg.flags & TrackSegment.FLAG_LIFT != 0 or seg.flags & TrackSegment.FLAG_LAUNCH != 0:
			return -1
		if seg.slope_in < 0 or seg.slope_out < 0:
			return -1
		if t.climbs_without_chain(i):
			return i if not TrackArea.lift_climb(park, r.id, i).is_empty() else -1
	return -1


## Runs an entry's button. Returns "" when the tools did it, or a word for the
## screen to do: "build" (the build menu), "finance", "paths" (the paths
## menu), "panel" (the ride's panel), "speed" (time must run, for a test) or
## a sentence when it failed.
static func act(step: Dictionary, host: ToolHost) -> String:
	if step.is_empty() or host == null or host.park == null:
		return ""
	var park: Park = host.park
	var id: int = int(step.get("target", 0))
	var r: Ride = park.rides.ride(id) if id != 0 else null
	match str(step.get("action", "")):
		"open":
			if r == null:
				return ""
			var result: CommandResult = host.run(RideArea.ride_open(id), "Open %s" % r.name, 0, false)
			if result.ok:
				host.notice.emit("%s is open." % r.name, true)
				return ""
			return ToolText.reason(park, result)
		"connect":
			# The Connect card has the price (the ground it levels too), and its button pays.
			# Nothing is built or paid by this tap.
			host.offer_queue(id)
			return ""
		"edit_track":
			host.edit_track(id)
			return ""
		"close_circuit":
			# The builder looks for the way back a slice a frame, with
			# "Looking for a way back..." on the strip, then shows it as one
			# ghost with its price; the player's Build lays it.
			host.edit_track(id)
			if host.track != null and host.track.context_action() == "close":
				host.track.close_circuit()
			return ""
		"add_brakes":
			var brakes: Array[Dictionary] = TrackArea.station_brakes(park, id)
			if brakes.is_empty():
				return "There's no straight before the station for brakes."
			if host.run_many(brakes, "Add brakes", id):
				host.notice.emit("Brakes added. Test it again.", true)
				return ""
			return "The brakes could not be added."
		"repair":
			# One action and one undo, then a new test at once (TrackArea.repair).
			var repair: Dictionary = TrackArea.repair(park, id)
			if repair.is_empty():
				host.edit_track(id)
				return ""
			host.edit_track(id)
			if host.track == null or not host.track.run_repair():
				return "The track could not be fixed that way."
			return "speed" if host.is_paused else ""
		"add_lift":
			var lift: Array[Dictionary] = TrackArea.lift_climb(park, id, int(str(step.get("def", "-1"))))
			if lift.is_empty():
				return "There's no climb here that can take a lift."
			if host.run_many(lift, "Add a lift", id):
				host.notice.emit("Lift added. Test it again.", true)
				return ""
			return "The lift could not be added."
		"test":
			host.edit_track(id)
			if host.track != null and host.track.context_action() == "test":
				host.track.run_context()
			return "speed" if host.is_paused else ""
		"hire":
			var kind: String = str(step.get("def", ""))
			var hired: CommandResult = host.run(StaffArea.staff_hire(kind), "Hire %s" % hire_name(kind), 0, false)
			if hired.ok:
				host.notice.emit("Hired a %s." % kind, true)
				return ""
			return ToolText.reason(park, hired)
		"place":
			host.start_place("stall", str(step.get("def", "")))
			if host.placer != null:
				host.placer.from_step = true
			return ""
		"set_price":
			var cents: int = int(str(step.get("def", "0")))
			var priced: CommandResult = host.run(RideArea.ride_set(id, "price", cents), "Set the price", 0, false)
			if priced.ok:
				host.notice.emit("Price set to %s." % ToolText.money(cents), true)
				return ""
			return ToolText.reason(park, priced)
		"place_ride":
			host.start_place("ride", str(step.get("def", "")))
			return ""
		"ready_coasters":
			return "ready"
		"manage":
			return "manage:%s" % str(step.get("def", "finance"))
		"land":
			return "land"
		"faster":
			return "faster"
		"place_item":
			# The stall the step names, in view, then the bin to place.
			var st: Stall = park.stalls.stall(id) if park.stalls != null else null
			if st != null:
				var at: Vector3 = Vector3(st.tile.x * World.TILE + 2.0, 0.0, st.tile.y * World.TILE + 2.0)
				at.y = park.world.ground_at(at.x, at.z)
				host.bring_into_view(at)
			host.start_place("item", str(step.get("def", "")))
			if host.placer != null:
				host.placer.from_step = true
			return ""
		"open_park":
			var opened: CommandResult = host.run(ParkArea.park_open(true), "Open the park", 0, false)
			if opened.ok:
				host.notice.emit("The park is open.", true)
				return ""
			return ToolText.reason(park, opened)
	return str(step.get("action", ""))


static func _ride_entry(r: Ride, stage: int, what: String, text: String, button: String, action: String) -> Dictionary:
	var out: Dictionary = _entry("%s:%d" % [what, r.id], text, button, action, r.id)
	out["stage"] = stage
	return out


static func _entry(id: String, text: String, button: String, action: String, target: int = 0, def: String = "") -> Dictionary:
	# A hire button names who: "Hire a mechanic", the staff kind it hires.
	if action == "hire" and not def.is_empty():
		button = "Hire %s" % hire_name(def)
	return {"id": id, "text": text, "button": button, "action": action, "target": target, "def": def, "stage": STAGE_OTHER}


static func _has_staff(park: Park, kind: String) -> bool:
	if park.staff == null:
		return false
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		if m != null and m.kind == kind:
			return true
	return false


## The first open ride that costs nothing where guests pay per ride, or null.
static func _free_ride(park: Park) -> Ride:
	if park.finance == null or not park.finance.enabled or park.finance.admission == "entrance":
		return null
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN and r.price <= 0 and not r.price_set_by_player:
			return r
	return null


## The first open ride, by id, that hardly anyone has ridden for half a
## month, as a step naming the main reason and what to do, or {}. Reads
## GuestStore.why_not(park, ride_id); with no reason a player can act on,
## nothing is said. Pure.
static func _few_riders(park: Park, guests: int, money: bool) -> Dictionary:
	if park.guests == null:
		return {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if not few_riders_due(park, r, guests):
			continue
		counted_why_not += 1
		var why: Dictionary = park.guests.why_not(park, id)
		var step: Dictionary = _few_riders_step(park, r, why, money)
		if not step.is_empty():
			return step
	return {}


## True when the few riders line looks at this ride: open for at least half
## a month, with fewer riders over that time than FEW_RIDERS_SHARE of the
## guests. Cheap, it reads no guest. Pure.
static func few_riders_due(park: Park, r: Ride, guests: int) -> bool:
	var now: int = park.clock.tick
	@warning_ignore("integer_division")
	var half: int = SimClock.TICKS_PER_MONTH / 2
	var into_month: int = now % SimClock.TICKS_PER_MONTH
	if r == null or r.state != Ride.State.OPEN or r.opened_tick < 0 or now - r.opened_tick < half:
		return false
	# Riders over at least half a month: this month once half of it is
	# gone, else this month and the last.
	var count: int = r.riders_this_month if into_month >= half else r.riders_this_month + r.riders_last_month
	return float(count) < float(guests) * FEW_RIDERS_SHARE


## The few riders step for one ride from its GuestStore.why_not() count, or
## {} when there is nothing a player can act on. Pure.
static func few_riders_step(park: Park, r: Ride, why: Dictionary, money: bool) -> Dictionary:
	return _few_riders_step(park, r, why, money)


## The words and the button for the biggest reason in a why_not() count.
static func _few_riders_step(park: Park, r: Ride, why: Dictionary, money: bool) -> Dictionary:
	# A closed or untested ride counts its guests as fits: nothing to say.
	if not bool(why.get("open", false)) or not bool(why.get("tested", false)):
		return {}
	var best: String = ""
	var most: int = 0
	for reason: String in WHY_REASONS:
		var n: int = int(why.get(reason, 0))
		if n > most:
			best = reason
			most = n
	var id: String = "few_riders:%d" % r.id
	match best:
		"unknown":
			if RideArea.is_available(park, "info_kiosk"):
				return _entry(id, text("few_unknown") % r.name, button("few_unknown"), "place", r.id, "info_kiosk")
			return _entry(id, text("few_unknown_paths") % r.name, button("few_unknown_paths"), "panel", r.id)
		"too_intense":
			return _entry(id, text("few_wild") % r.name, button("few_wild"), "build", r.id)
		"too_sickening":
			return _entry(id, text("few_sick") % r.name, button("few_sick"), "build", r.id)
		"too_dear":
			if not money:
				return {}
			var fair: int = park.rides.suggested_price(park, r)
			if fair <= 0 or fair >= r.price:
				return {}
			return _entry(id, text("few_dear") % r.name, button("few_dear") % ToolText.money(fair), "set_price", r.id, str(fair))
		"no_way":
			return _entry(id, text("few_no_way") % r.name, button("few_no_way"), "connect", r.id)
		"afraid":
			# It passes with time: words, no button.
			return _entry(id, text("few_afraid") % r.name, button("few_afraid"), "", r.id)
	return {}


## Thoughts of these ids in the summary's last 10 days, per guest. Pure.
static func _thought_share(park: Park, ids: PackedStringArray, guests: int) -> float:
	if park.guests == null or guests <= 0:
		return 0.0
	var total: int = 0
	for row: Dictionary in park.guests.thought_summary(park):
		if ids.has(str(row.get("id", ""))):
			total += int(row.get("count", 0))
	return float(total) / float(guests)


## The first food or drink stall, by id, with no litter bin on a path within
## BIN_REACH tiles, or null.
static func _stall_without_bin(park: Park) -> Stall:
	if park.stalls == null:
		return null
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if st == null or st.def == null or not (st.def.kind == "food" or st.def.kind == "drink"):
			continue
		if not _bin_near(park, st.tile):
			return st
	return null


static func _bin_near(park: Park, at: Vector2i) -> bool:
	for y: int in range(at.y - BIN_REACH, at.y + BIN_REACH + 1):
		for x: int in range(at.x - BIN_REACH, at.x + BIN_REACH + 1):
			for n: PathNode in park.world.paths.nodes_at(Vector2i(x, y)):
				for item: String in n.items:
					var def: SceneryDef = park.defs.scenery.get(item) if not item.is_empty() else null
					if def != null and def.role == "bin":
						return true
	return false


## The cheapest litter bin the park may build, by price then id, or "".
static func _cheapest_bin(park: Park) -> String:
	var ids: Array = park.defs.scenery.keys()
	ids.sort()
	var best: String = ""
	var best_cost: int = 0
	for id: Variant in ids:
		var def: SceneryDef = park.defs.scenery[id]
		if def == null or def.role != "bin" or not RideArea.is_available(park, def.id):
			continue
		if best.is_empty() or def.build_cost < best_cost:
			best = def.id
			best_cost = def.build_cost
	return best


static func _has_stall(park: Park, kind: String) -> bool:
	if park.stalls == null:
		return false
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if st != null and st.def != null and st.def.kind == kind:
			return true
	return false


## The cheapest stall of a kind the park may build, by price then id, or "".
static func _cheapest_stall(park: Park, kind: String) -> String:
	var ids: Array = park.defs.stalls.keys()
	ids.sort()
	var best: String = ""
	var best_cost: int = 0
	for id: Variant in ids:
		var def: StallDef = park.defs.stalls[id]
		if def == null or def.kind != kind or not RideArea.is_available(park, def.id):
			continue
		if best.is_empty() or def.build_cost < best_cost:
			best = def.id
			best_cost = def.build_cost
	return best


## True when money is on and the cheapest flat ride the park may build costs
## more than the cash.
static func _short_of_money(park: Park) -> bool:
	if park.finance == null or not park.finance.enabled:
		return false
	var cheapest: int = -1
	var ids: Array = park.defs.rides.keys()
	ids.sort()
	for id: Variant in ids:
		var def: RideDef = park.defs.rides[id]
		if def == null or def.kind != "flat" or not RideArea.is_available(park, def.id):
			continue
		if cheapest < 0 or def.build_cost < cheapest:
			cheapest = def.build_cost
	return cheapest >= 0 and park.finance.cash < cheapest
