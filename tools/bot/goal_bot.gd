# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bot/care_bot.gd"
## The campaign bot. It plays a park for the goal on its goal page, with the
## commands a player has and nothing else. It keeps no state: every choice
## comes from the park and the seed, so a saved and loaded park goes on the
## same.
##
## What it does that the careful bot does not:
##   - it builds ahead of its guests, as many rides as the goal needs, and picks
##     the next ride by guest room per dollar (the "slots" line of a ride card);
##   - for a coaster goal it builds the ready-made designs that reach the goal;
##   - for a loan goal it builds up to the value asked, then repays the loan;
##   - it takes every staff zone back to the whole park;
##   - it borrows to build while the park earns.
## It never reads a thing a player could not read on the goal page, the money
## page, the rides page or the build menu.

## Guests the park holds for each slot of guest room (rating about 600, a
## normal season; DESIGN 7.4).
const GUESTS_PER_SLOT: float = 0.62
## Rides the park may have at most.
const MAX_RIDES_GOAL: int = 60
## Build attempts in a day (the all-parks bot makes 6).
const TRIES_A_DAY: int = 14

## True: a park value goal is rushed on the first day by spending the cash and the
## whole loan on rides, with no reserve. A way to measure the goal, not a way to play.
var rush: bool = false


func _init() -> void:
	care_mix = false
	design_probes = 400
	design_tries = 120
	ride_wish_depth = 14


# The goal ------------------------------------------------------------------------

func _objective(park: Park) -> Dictionary:
	if park.scenario.def == null:
		return {}
	return park.scenario.def.objective


func _kind(park: Park) -> String:
	return str(_objective(park).get("kind", ""))


func _num(o: Dictionary, key: String) -> int:
	return int(o.get(key, 0))


## Guests the goal asks for at one time, 0 when it does not ask.
func _goal_guests(park: Park) -> int:
	var o: Dictionary = _objective(park)
	match _kind(park):
		"guests":
			return _num(o, "target")
		"rescue":
			return _num(o, "guests")
		"repay_loan":
			return _num(o, "guests")
		"ride_income":
			# About $3.50 of tickets for each guest in the park in a month.
			return _num(o, "target") / 350
	return 0


## Guest room (slots) the park should have by now.
func _slots_wanted(park: Park) -> int:
	var g: int = _goal_guests(park)
	if g <= 0:
		return 100000
	return int(float(g) * 1.3 / GUESTS_PER_SLOT)


func _slots_have(park: Park) -> int:
	var total: int = 50
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null:
			total += park.rides.guest_slots(park, r)
	return total


## True while a loan goal waits for the loan to be paid: value is reached.
func _saving(park: Park) -> bool:
	if _kind(park) != "repay_loan" or park.finance.loan <= 0:
		return false
	var v: int = _num(_objective(park), "value")
	var g: int = _num(_objective(park), "guests")
	if v <= 0 and g <= 0:
		return false
	if v > 0 and ParkHistory.park_value(park) < v * 102 / 100:
		return false
	# A guest goal: once the park has the room for the guests, every dollar goes to the loan.
	if g > 0 and park.guests.in_park < g * 102 / 100:
		return park.clock.month_count() >= 4 and _slots_have(park) >= _slots_wanted(park)
	return true


## A coaster goal that is not met yet, in the first eight months: the coasters come first, before flat rides and stalls
## take up the flat land they need.
func _coaster_first(park: Park) -> bool:
	if _kind(park) != "coasters" or park.clock.month_count() >= 8:
		return false
	var o: Dictionary = _objective(park)
	return Objectives.good_coasters(park, _num(o, "excitement"), _num(o, "length"), bool(o.get("different", false))) < _num(o, "target")


func _value_goal(park: Park) -> int:
	match _kind(park):
		"park_value":
			return _num(_objective(park), "target")
		"repay_loan":
			return _num(_objective(park), "value")
	return 0


# The day -------------------------------------------------------------------------------

func _day(park: Park) -> void:
	var d: int = park.clock.day_count()
	_caretaker_plain(park, d)
	_money(park)
	if park.clock.day() == 1:
		_prices(park)
		_zones(park)
	_build_pass(park, d)
	if _kind(park) == "coasters" and d % 6 == 2:
		_grow_paths(park, d)
	if park.clock.day() == 2 and _kind(park) == "coasters":
		_research_coasters(park)
	if park.clock.day() == 2:
		# Research and advertising cost money every month: only a park that earns pays for them.
		if _last_profit(park) > 0 and park.finance.cash > 6 * _reserve(park) and not _saving(park):
			if park.clock.month_count() % 4 == 0:
				_research(park)
			_campaigns(park, d)
		elif _last_profit(park) <= 0 and park.research.funding > 0 and _kind(park) != "coasters":
			_do(park, ParkArea.set_research(0))
	if d % 10 == 3:
		_replace_worn(park)
	if d % 12 == 5:
		_trim_staff(park)


## A coaster goal that names more types than the park has opens its next type by research: only the
## coasters category on, and the funding one step up when the cash allows. The switches change only
## when they differ, so this costs no commands in the long run.
func _research_coasters(park: Park) -> void:
	for i: int in Research.CATEGORIES.size():
		var want: bool = Research.CATEGORIES[i] == "coasters"
		if park.research.priorities[i] != want:
			_do(park, ParkArea.set_research_priority(Research.CATEGORIES[i], want))
	var level: int = 1
	if park.finance.cash > 1500000:
		level = 2
	if park.finance.cash > 1000000 and park.research.funding < level:
		_do(park, ParkArea.set_research(level))


## A player drags a path out into free land when the park is full along its paths. The longest free
## straight run from a path tile, up to 16 tiles, out of 60 tries. A coaster goal fills the land beside
## the paths with track, and without new path the flat rides and the next coaster have nowhere to join.
func _grow_paths(park: Park, d: int) -> void:
	if park.finance.cash < KEEP * 2:
		return
	var net: Array[Vector2i] = _net_tiles(park)
	if net.is_empty():
		return
	var best: Array = []
	for probe: int in 60:
		var n: Vector2i = net[_rnd(net.size(), d, probe, 171)]
		var dir: int = _rnd(4, d, probe, 172)
		var run: Array = []
		for i: int in 16:
			var t: Vector2i = n + World.DIRS[dir] * (i + 1)
			if not _tile_free(park, t) or not park.world.is_owned(t):
				break
			run.append(t)
		if run.size() > best.size():
			best = run
	if best.size() >= 5:
		_lay(park, best, PathNode.KIND_PATH, "paved")


## Every handyman and mechanic works the whole park.
func _zones(park: Park) -> void:
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		if m != null and not m.zone.is_empty():
			_do(park, StaffArea.staff_zone(id, []))
			return


# Money --------------------------------------------------------------------------------------

func _reserve(park: Park) -> int:
	if rush and _kind(park) == "park_value":
		return 30000
	return super._reserve(park)


func _money(park: Park) -> void:
	var f: Finance = park.finance
	if not f.enabled:
		return
	if _kind(park) == "repay_loan":
		_money_repay(park)
		_cash_card_loan(park)
		return
	if _kind(park) == "park_value":
		_money_value(park)
		_cash_card_loan(park)
		return
	super._money(park)


## A park value goal: a loan costs interest but does not lower the value, so borrow
## whenever the next ride is out of reach and never repay before the goal is met.
func _money_value(park: Park) -> void:
	var f: Finance = park.finance
	var room: int = f.max_loan - f.loan
	var cost: int = _next_wish_cost(park)
	if cost > 0 and f.cash < cost + _reserve(park) and room >= 100000 and (_last_profit(park) >= 0 or park.clock.month_count() < 4):
		_do(park, ParkArea.take_loan(mini(room, (cost + _reserve(park) - f.cash + 99999) / 100000 * 100000)))
	elif f.cash < 100000 and room >= 100000:
		_do(park, ParkArea.take_loan(mini(room, 500000) / 100000 * 100000))


## A loan goal: build to the value asked, borrow nothing new unless cash would
## run out, then pay the loan back in one go as soon as there is the cash.
func _money_repay(park: Park) -> void:
	var f: Finance = park.finance
	if f.loan > 0:
		var v: int = _num(_objective(park), "value")
		var g: int = _num(_objective(park), "guests")
		var value_ok: bool = (v <= 0 or ParkHistory.park_value(park) >= v) and (g <= 0 or park.guests.in_park >= g)
		var keep: int = maxi(300000, _reserve(park) / 2)
		if value_ok and f.cash >= f.loan + keep:
			_do(park, ParkArea.repay_loan(f.loan))
			return
		if f.cash < 100000 and f.max_loan > f.loan and _last_profit(park) < 0:
			_do(park, ParkArea.take_loan(mini(f.max_loan - f.loan, 300000) / 100000 * 100000))


## What a ready-made design costs to place and join: its price and two thousand for the
## gates, the queue and the exit path.
func _design_price(park: Park, design_id: String) -> int:
	var design: TrackDesign = park.defs.designs.get(design_id)
	return (design.flat_cost if design != null else TRACKED_CASH) + 200000


## The next thing the park saves or borrows for: the coaster of a coaster goal first.
func _next_wish_cost(park: Park) -> int:
	if _kind(park) == "coasters":
		for w: Dictionary in _coaster_wishes(park):
			return _wish_cost(park, w)
	return super._next_wish_cost(park)


func _wish_cost(park: Park, w: Dictionary) -> int:
	if str(w["kind"]) == "design":
		return _design_price(park, str(w["def"]))
	return super._wish_cost(park, w)


func _afford(park: Park, w: Dictionary) -> bool:
	if (str(w["kind"]) == "ride" or str(w["kind"]) == "tracked") and _waits_for_coaster(park):
		return false
	if str(w["kind"]) == "design" and not _saving(park):
		return park.finance.cash >= _design_price(park, str(w["def"])) + _reserve(park) / 2
	if _saving(park):
		match str(w["kind"]):
			"ride", "tracked", "design", "scenery", "land", "terrain", "fireworks", "stall":
				return false
	return super._afford(park, w)


## A player who needs one more coaster and has the money for none yet keeps the cash and builds no
## more flat rides (stalls, staff and paths go on). Only when a coaster design is on the list and the
## park already has three rides.
func _waits_for_coaster(park: Park) -> bool:
	if _kind(park) != "coasters" or park.clock.month_count() < 2 or park.rides.ids.size() < 3:
		return false
	var c: Array[Dictionary] = _coaster_wishes(park)
	if c.is_empty():
		return false
	var cheapest: int = 1 << 60
	for w: Dictionary in c:
		cheapest = mini(cheapest, _design_price(park, str(w["def"])))
	return park.finance.cash < cheapest + _reserve(park) / 2


# Rides -------------------------------------------------------------------------------------

## Guest slots a new ride of this kind would add, from its card.
func _def_slots(def: RideDef) -> int:
	if def.kind == "tracked":
		return 120 if def.category == "coaster" else 60
	var capacity: int = 450 * maxi(1, def.seats) / maxi(20, def.cycle_s)
	if def.is_boat_hire():
		capacity = 400
	return RideMath.slots(def.category, def.excitement, capacity, false)


## Rides the park wants next, the best guest room for the money first. Empty
## when the park has the room the goal needs.
func _ride_wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rides: int = park.rides.ids.size()
	if rides >= MAX_RIDES_GOAL or (rides >= 3 and _coaster_first(park)):
		return out
	var guests: int = park.guests.in_park
	var kind: String = _kind(park)
	var value_goal: int = _value_goal(park)
	var enough: bool = false
	if value_goal > 0:
		# Park value: keep building until the value is there.
		enough = ParkHistory.park_value(park) >= value_goal * 11 / 10 and kind == "repay_loan"
	else:
		enough = _slots_have(park) >= _slots_wanted(park)
	# A park whose rides stand empty does not build more of them.
	if rides >= 6 and guests < 12 * rides and _goal_guests(park) <= 0 and value_goal <= 0:
		enough = true
	if enough and rides >= 3:
		return out
	var defs: Array[RideDef] = []
	for def: RideDef in _flat_defs(park):
		defs.append(def)
	# A coaster goal builds coasters from the goal wishes only: a coaster that does not count is money lost.
	if rides >= 3 and kind != "coasters":
		for id: String in _tracked_ids(park):
			defs.append(park.defs.ride(id))
	var have: Dictionary[String, int] = {}
	for id: int in park.rides.ids:
		var k: String = park.rides.ride(id).def.id
		have[k] = int(have.get(k, 0)) + 1
	var scored: Array[Dictionary] = []
	for def: RideDef in defs:
		var n: int = int(have.get(def.id, 0))
		# A park value goal counts what was paid, so more of the same ride is fine.
		if n >= (6 if value_goal > 0 else 3) or (def.is_boat_hire() and n >= 1):
			continue
		var cost: int = BoatHire.list_cost(def, BoatHire.default_count(def)) if def.is_boat_hire() else def.build_cost
		var slots: int = maxi(1, _def_slots(def))
		# Cents per slot, dearer for a second and third of a kind, and for a ride most guests find too rough.
		var score: int = cost * 100 / slots * (10 + 4 * n) / 10
		if def.intensity > 700:
			score = score * 3 / 2
		if def.kind == "tracked":
			# A coaster only comes up every fifteenth day, and one that fits the land is the exception.
			if park.clock.day_count() % 15 != 0:
				score += 300000000
		if value_goal > 0:
			# Value counts what was paid: the dearer ride first.
			score = 1000000000 - cost
		scored.append({"kind": "tracked" if def.kind == "tracked" else "ride", "def": def.id, "want": n + 1, "score": score})
	if rides >= 3 and kind != "coasters":
		for design_id: String in park.defs.design_ids():
			var design: TrackDesign = park.defs.designs.get(design_id)
			if design != null and design.availability(park).is_empty() and not _design_ride_exists(park, design_id):
				var dscore: int = design.flat_cost * 100 / maxi(1, _def_slots(design.ride_def)) if design.ride_def != null else 1000000
				if value_goal > 0:
					dscore = 1000000000 - design.flat_cost
				scored.append({"kind": "design", "def": design_id, "want": 1, "score": dscore})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) < int(b["score"]) or (int(a["score"]) == int(b["score"]) and str(a["def"]) < str(b["def"])))
	for w: Dictionary in scored:
		out.append({"kind": w["kind"], "def": w["def"], "want": w["want"]})
	return out


## Coaster goals: the designs that reach the goal come first.
func _coaster_wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var o: Dictionary = _objective(park)
	var want: int = _num(o, "target")
	var exc: int = _num(o, "excitement")
	var length: int = _num(o, "length")
	var different: bool = bool(o.get("different", false))
	if Objectives.good_coasters(park, exc, length, different) >= want:
		return out
	var types: PackedStringArray = PackedStringArray()
	if different:
		for id: int in park.rides.ids:
			var r: Ride = park.rides.ride(id)
			if r.def != null and r.def.category == "coaster" and (not Objectives.is_open(r) or r.excitement >= exc):
				types.append(r.def.id)
	var scored: Array[Dictionary] = []
	for design_id: String in park.defs.design_ids():
		var design: TrackDesign = park.defs.designs.get(design_id)
		if design == null or design.excitement < exc + 10 or not design.availability(park).is_empty():
			continue
		if length > 0 and design.stats.get("length", 0) < length * 100:
			continue
		if different and types.has(design.ride):
			continue
		scored.append({"kind": "design", "def": design_id, "want": _design_count(park, design_id) + 1, "score": design.flat_cost})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) < int(b["score"]) or (int(a["score"]) == int(b["score"]) and str(a["def"]) < str(b["def"])))
	for w: Dictionary in scored:
		out.append({"kind": w["kind"], "def": w["def"], "want": w["want"]})
	return out


func _wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = super._wishes(park)
	if _kind(park) == "coasters":
		var c: Array[Dictionary] = _coaster_wishes(park)
		if not c.is_empty():
			# A player reads the goal: the coaster comes first while the goal is new, and after
			# the first food, drink and restroom later on.
			var at: int = 0 if _coaster_first(park) else mini(out.size(), 7)
			# A design that does not fit the land must not hold up the others: the list turns by one each day.
			var turn: int = park.clock.day_count() % c.size()
			for i: int in mini(c.size(), 2):
				out.insert(at + i, c[(turn + i) % c.size()])
			# The land a coaster needs is bought in blocks: a coaster is long and the start land is small.
			if park.clock.month_count() >= 2:
				out.insert(at + mini(c.size(), 2), {"kind": "land", "def": "block", "want": 1})
	return out


## A coaster goal buys land a block at a time, 14 by 14 tiles beside what the park owns. Other goals buy the small patches of the all-parks bot.
func _try_land(park: Park, d: int) -> bool:
	if _kind(park) != "coasters":
		return super._try_land(park, d)
	var w: World = park.world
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
		for dy: int in 14:
			for dx: int in 14:
				var u: Vector2i = t + Vector2i(dx, dy)
				if w.in_map(u) and w.is_for_sale(u) and not w.is_owned(u):
					list.append(u)
					cost += w.sale_price(u)
		if list.size() >= 60 and cost + KEEP <= park.finance.cash:
			var bought: CommandResult = _do(park, LandArea.buy(list))
			if not bought.ok:
				_why = "land: %s" % str(bought.code)
			return bought.ok
	_why = "no block of land to buy beside the park"
	return false


## Rides standing from one saved design. A coaster goal may use the same design twice.
func _design_count(park: Park, design_id: String) -> int:
	var design: TrackDesign = park.defs.designs.get(design_id)
	var count: int = 0
	if design == null:
		return 0
	for id: int in park.rides.ids:
		if park.rides.ride(id).name.begins_with(design.name):
			count += 1
	return count


func _have(park: Park, w: Dictionary, d: int) -> int:
	if str(w["kind"]) == "design":
		return _design_count(park, str(w["def"]))
	return super._have(park, w, d)


## A design with a gate that does not fit is refused by the attach step and taken back,
## so the check lets every design through.
func _design_fits(_checked: CommandResult) -> bool:
	return true


## A player drops a ready-made design near the paths or anywhere on the land: every
## second try is near the paths.
func _design_spot(park: Park, d: int, probe: int) -> Vector2i:
	var net: Array[Vector2i] = _net_tiles(park)
	# A coaster goal places only where the entrance can reach a path (the Connect step then checks it).
	if net.is_empty() or (probe % 2 == 1 and _kind(park) != "coasters"):
		return super._design_spot(park, d, probe)
	var n: Vector2i = net[_rnd(net.size(), d, probe, 64)]
	var reach: int = 3 + _rnd(9, d, probe, 65)
	return n + World.DIRS[_rnd(4, d, probe, 66)] * reach + World.DIRS[_rnd(4, d, probe, 67)] * _rnd(5, d, probe, 68)


## The build pass of the day. Coasters and designs are looked for on every
## fourth day and two a day at most: the search for a spot is slow, and a try
## that cannot work must not use up the tries of the flat rides behind it.
func _build_pass(park: Park, d: int) -> void:
	var tried: int = 0
	var done: int = 0
	var heavy_tries: int = 0
	var first: bool = _coaster_first(park)
	for w: Dictionary in _wishes(park):
		if tried >= TRIES_A_DAY:
			break
		if _have(park, w, d) >= int(w["want"]):
			continue
		var heavy: bool = str(w["kind"]) == "design" or str(w["kind"]) == "tracked"
		if str(w["kind"]) == "ride" and park.defs.ride(str(w["def"])).is_boat_hire():
			heavy = true
		if heavy and ((d % 4 != 0 and not first) or heavy_tries >= 2):
			continue
		if not _afford(park, w):
			continue
		tried += 1
		if heavy:
			heavy_tries += 1
		if _attempt(park, w, d):
			done += 1
			if done >= 2:
				return
