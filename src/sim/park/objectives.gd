# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Objectives
extends RefCounted
## Every objective kind and milestone kind (DESIGN 20, SCENARIOS), as pure
## checks. ScenarioState decides when they run and keeps what must be saved;
## this file only reads the park. The words for each kind live in the UI
## (UiCampaignBook); a scenario file may give its own "text".
##
## Progress is a list of parts, one per condition: {"now": int, "target":
## int, "unit": String, "lower": bool}. unit is "guests", "rating", "money"
## (cents), "count", "months", "tiles", "intensity" (hundredths), "dirt"
## (thousandths per path tile) or "percent". lower true means the part is met
## at or under the target (see each kind), else at or over it.
##
## Objectives (one per scenario): every key below is optional unless named.
## - guests: target (guests), rating. End of any day.
## - park_value: target (cents). End of any day.
## - ride_income: target (cents), months 1 to 3 (default 1). End of any month:
##   ride tickets (L11) in each of the last months completed.
## - coasters: target (count), excitement (hundredths), length (meters),
##   different (bool, all of different types). End of any day.
## - repay_loan: value (park value, cents), guests. End of any day: the loan
##   is 0 and the extra condition holds.
## - rescue: rating, guests, months. End of any month: all three, and cash at
##   or over 0, at each of the last months month ends.
## Every objective may hold deadline_months (the start month is month 1, 0 for
## no deadline) and text.
##
## Milestones: kind, target, text, plus the keys below.
## open_rides; open_food_and_drink; guests; open_ride_type (def);
## open_ride_category (category, area [x0, y0, x1, y1] for the entrance);
## open_stall_type (def); coaster_excitement (excitement); coaster_trains;
## rating; park_value; monthly_profit (months: calendar months 0 to 11);
## ride_income; loan_repaid; research_done (def or category); staff (role);
## repair_ride (def); max_intensity (lower: no open ride over target);
## dirt_per_tile (lower: under target); lost_guests (lower: under target
## percent of the guests in the park, with one guest at least); award;
## cash_streak; land_bought (area); path_over_water; paths_join (from, to);
## vip_praise (VIP visits that ended in praise, 7.19).

@warning_ignore_start("integer_division")

const OBJECTIVE_KINDS: PackedStringArray = ["guests", "park_value", "ride_income", "coasters", "repay_loan", "rescue"]
## Objective kinds checked at the end of a month. The others run each day.
const MONTH_KINDS: PackedStringArray = ["ride_income", "rescue"]
const MILESTONE_KINDS: PackedStringArray = [
	"open_rides", "open_food_and_drink", "guests", "open_ride_type", "open_ride_category", "open_stall_type",
	"coaster_excitement", "coaster_trains", "rating", "park_value", "monthly_profit", "ride_income",
	"loan_repaid", "research_done", "staff", "repair_ride", "max_intensity", "dirt_per_tile",
	"lost_guests", "award", "cash_streak", "land_bought", "path_over_water", "paths_join", "vip_praise",
]
## Ride categories (RideDef.category) and staff roles a milestone may name.
const CATEGORIES: PackedStringArray = ["coaster", "thrill", "gentle", "water", "transport"]
const ROLES: PackedStringArray = ["handyman", "mechanic", "security", "entertainer"]
const L_RIDE_TICKETS: String = "L11"
## Far ceilings for validation.
const MAX_CENTS: int = 100000000000
const MAX_COUNT: int = 1000000
const MAX_MONTHS: int = 1200


# Validation -------------------------------------------------------------------

## What is wrong with an objective from a scenario file, or "". An empty
## objective is fine: no goal.
static func objective_problem(o: Dictionary) -> String:
	if o.is_empty():
		return ""
	var kind: String = str(o.get("kind", ""))
	if not OBJECTIVE_KINDS.has(kind):
		return "kind must be one of %s" % ", ".join(OBJECTIVE_KINDS)
	var rules: Dictionary = {"kind": [], "text": [], "deadline_months": [0, MAX_MONTHS]}
	match kind:
		"guests":
			rules["target"] = [1, 2000]
			rules["rating"] = [0, 1000]
		"park_value":
			rules["target"] = [1, MAX_CENTS]
		"ride_income":
			rules["target"] = [1, MAX_CENTS]
			rules["months"] = [1, 3]
		"coasters":
			rules["target"] = [1, 1000]
			rules["excitement"] = [0, 5000]
			rules["length"] = [0, 100000]
			rules["different"] = true
		"repay_loan":
			rules["value"] = [0, MAX_CENTS]
			rules["guests"] = [0, 2000]
		"rescue":
			rules["rating"] = [0, 1000]
			rules["guests"] = [0, 2000]
			rules["months"] = [1, 24]
	var needed: PackedStringArray = []
	if ["guests", "park_value", "ride_income", "coasters"].has(kind):
		needed.append("target")
	if kind == "rescue":
		needed.append("months")
	return keys_problem(o, rules, needed)


## What is wrong with one milestone, or "".
static func milestone_problem(m: Dictionary) -> String:
	var kind: String = str(m.get("kind", ""))
	if not MILESTONE_KINDS.has(kind):
		return "kind must be one of %s" % ", ".join(MILESTONE_KINDS)
	var rules: Dictionary = {"kind": [], "text": [], "target": [0, MAX_CENTS]}
	var needed: PackedStringArray = ["target"]
	match kind:
		"open_ride_type", "open_stall_type", "repair_ride":
			rules["def"] = ""
			needed.append("def")
		"open_ride_category":
			rules["category"] = CATEGORIES
			rules["area"] = "rect"
			needed.append("category")
		"coaster_excitement":
			rules["excitement"] = [0, 5000]
			needed.append("excitement")
		"monthly_profit":
			rules["months"] = "months"
		"research_done":
			rules["def"] = ""
			rules["category"] = PackedStringArray(Research.CATEGORIES)
		"staff":
			rules["role"] = ROLES
			needed.append("role")
		"land_bought":
			rules["area"] = "rect"
		"paths_join":
			rules["from"] = "tile"
			rules["to"] = "tile"
			needed.append("from")
			needed.append("to")
	if ["open_food_and_drink", "repair_ride", "paths_join"].has(kind):
		needed.remove_at(needed.find("target"))
	return keys_problem(m, rules, needed)


## Checks the keys against rules: [lo, hi] for a whole number, [] for text,
## true for a bool, "" for an id, a PackedStringArray for a fixed set, "rect",
## "tile", "months", or "skip" (allowed, checked by the caller). Every key
## must be known; needed keys must be there.
static func keys_problem(d: Dictionary, rules: Dictionary, needed: PackedStringArray) -> String:
	for key: String in needed:
		if not d.has(key):
			return "%s is missing" % key
	var keys: Array = d.keys()
	keys.sort()
	for key: Variant in keys:
		if not (key is String) or not rules.has(key):
			return "unknown key %s" % str(key)
		var rule: Variant = rules[key]
		var v: Variant = d[key]
		if rule is String and rule == "skip":
			continue
		if rule is Array and (rule as Array).size() == 2:
			if not SimRead.is_int_in(v, int(rule[0]), int(rule[1])):
				return "%s must be a whole number from %d to %d" % [key, int(rule[0]), int(rule[1])]
		elif rule is Array:
			if not (v is String) or (v as String).length() > 400:
				return "%s must be text" % key
		elif rule is bool:
			if not (v is bool):
				return "%s must be true or false" % key
		elif rule is PackedStringArray:
			if not (v is String) or not (rule as PackedStringArray).has(v):
				return "%s must be one of %s" % [key, ", ".join(rule)]
		elif rule is String and rule == "":
			if not (v is String) or not _good_id(v):
				return "%s must be a definition id" % key
		elif rule == "rect":
			var r: Variant = SimRead.ints(v, 0, World.MAX_SIZE, 4)
			if r == null or (r as PackedInt32Array).size() != 4 or r[0] > r[2] or r[1] > r[3]:
				return "%s must be [x0, y0, x1, y1] with x0 <= x1 and y0 <= y1" % key
		elif rule == "tile":
			var t: Variant = SimRead.ints(v, 0, World.MAX_SIZE, 2)
			if t == null or (t as PackedInt32Array).size() != 2:
				return "%s must be [x, y]" % key
		elif rule == "months":
			var list: Variant = SimRead.ints(v, 0, 11, 12)
			if list == null or (list as PackedInt32Array).is_empty():
				return "%s must be a list of months from 0 (January) to 11" % key
	return ""


# Objectives -------------------------------------------------------------------

static func is_month_kind(o: Dictionary) -> bool:
	return MONTH_KINDS.has(str(o.get("kind", "")))


## The parts of an objective now. streak is the rescue count of month ends in
## a row, kept by ScenarioState. Pure.
static func objective_parts(park: Park, def: ScenarioDef, o: Dictionary, streak: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match str(o.get("kind", "")):
		"guests":
			out.append(_part(park.guests.in_park, _int(o, "target", 1), "guests"))
			if _int(o, "rating", 0) > 0:
				out.append(_part(park.rating.goal_value(park), _int(o, "rating", 0), "rating"))
		"park_value":
			out.append(_part(ParkHistory.park_value(park), _int(o, "target", 1), "money"))
		"ride_income":
			out.append(_part(_month_income(park, park.clock.month_count()), _int(o, "target", 1), "money"))
			var months: int = clampi(_int(o, "months", 1), 1, 3)
			if months > 1:
				out.append(_part(_income_streak(park, _int(o, "target", 1), months), months, "months"))
		"coasters":
			out.append(_part(good_coasters(park, _int(o, "excitement", 0), _int(o, "length", 0), _bool(o, "different")), _int(o, "target", 1), "count"))
		"repay_loan":
			# Repaid of the starting loan; met only when nothing is owed.
			var start: int = def.loan if def != null else 0
			var whole: int = maxi(start, 1)
			out.append(_part(whole if park.finance.loan <= 0 else mini(maxi(0, start - park.finance.loan), whole - 1), whole, "money"))
			if _int(o, "value", 0) > 0:
				out.append(_part(ParkHistory.park_value(park), _int(o, "value", 0), "money"))
			if _int(o, "guests", 0) > 0:
				out.append(_part(park.guests.in_park, _int(o, "guests", 0), "guests"))
		"rescue":
			out.append(_part(park.rating.goal_value(park), _int(o, "rating", 0), "rating"))
			out.append(_part(park.guests.in_park, _int(o, "guests", 0), "guests"))
			out.append(_part(streak, maxi(1, _int(o, "months", 1)), "months"))
	return out


## The day check of a day kind: true when every part is met. Pure.
static func objective_met_today(park: Park, def: ScenarioDef, o: Dictionary) -> bool:
	if is_month_kind(o) or not OBJECTIVE_KINDS.has(str(o.get("kind", ""))):
		return false
	if str(o.get("kind", "")) == "repay_loan" and park.finance.loan > 0:
		return false
	return all_met(objective_parts(park, def, o, 0))


## True when the rescue conditions hold at this month end (DESIGN 20.1).
static func rescue_holds(park: Park, o: Dictionary) -> bool:
	return park.rating.goal_value(park) >= _int(o, "rating", 0) and park.guests.in_park >= _int(o, "guests", 0) and park.finance.cash >= 0


## The month check of ride_income at the end of month index month: ride
## tickets in each of the last K months, this one included. Pure.
static func income_met(park: Park, o: Dictionary, month: int) -> bool:
	var months: int = clampi(_int(o, "months", 1), 1, 3)
	var target: int = _int(o, "target", 1)
	for i: int in months:
		if month - i < 0 or _month_income(park, month - i) < target:
			return false
	return true


## Overall progress in thousandths: the weakest part. Pure.
static func progress(parts: Array[Dictionary]) -> int:
	var worst: int = 1000
	for p: Dictionary in parts:
		worst = mini(worst, part_progress(p))
	return worst if not parts.is_empty() else 0


static func part_progress(p: Dictionary) -> int:
	var now: int = int(p["now"])
	var target: int = int(p["target"])
	if bool(p["lower"]):
		if is_met(p):
			return 1000
		return clampi(target * 1000 / maxi(1, now), 0, 999)
	if target <= 0:
		return 1000
	return clampi(now * 1000 / target, 0, 1000) if now < target else 1000


static func is_met(p: Dictionary) -> bool:
	if bool(p["lower"]):
		return bool(p.get("met", false))
	return int(p["now"]) >= int(p["target"])


static func all_met(parts: Array[Dictionary]) -> bool:
	for p: Dictionary in parts:
		if not is_met(p):
			return false
	return not parts.is_empty()


# Milestones -------------------------------------------------------------------

## The one part of a milestone now. Pure. value is the park value, worked out
## once by the caller (or -1 to work it out here).
static func milestone_part(park: Park, def: ScenarioDef, m: Dictionary, value: int = -1) -> Dictionary:
	var target: int = _int(m, "target", 1)
	match str(m.get("kind", "")):
		"open_rides":
			var count: int = 0
			for id: int in park.rides.ids:
				if is_open(park.rides.ride(id)):
					count += 1
			return _part(count, target, "count")
		"open_food_and_drink":
			var food: bool = false
			var drink: bool = false
			for id: int in park.stalls.ids:
				var s: Stall = park.stalls.stall(id)
				if s.open and s.def.kind == "food":
					food = true
				elif s.open and s.def.kind == "drink":
					drink = true
			return _part(1 if food and drink else 0, 1, "count")
		"guests":
			return _part(park.guests.in_park, target, "guests")
		"open_ride_type":
			var wanted: String = str(m.get("def", ""))
			var count: int = 0
			for id: int in park.rides.ids:
				var r: Ride = park.rides.ride(id)
				if r.def != null and r.def.id == wanted and is_open(r):
					count += 1
			return _part(count, target, "count")
		"open_ride_category":
			return _part(_open_in_category(park, str(m.get("category", "")), SimRead.ints(m.get("area"), 0, World.MAX_SIZE, 4)), target, "count")
		"open_stall_type":
			var wanted: String = str(m.get("def", ""))
			var count: int = 0
			for id: int in park.stalls.ids:
				var s: Stall = park.stalls.stall(id)
				if s.open and s.def != null and s.def.id == wanted:
					count += 1
			return _part(count, target, "count")
		"coaster_excitement":
			return _part(good_coasters(park, _int(m, "excitement", 0), 0, false), target, "count")
		"coaster_trains":
			var most: int = 0
			for id: int in park.rides.ids:
				var r: Ride = park.rides.ride(id)
				if _is_coaster(r) and is_open(r):
					most = maxi(most, r.trains())
			return _part(most, target, "count")
		"rating":
			return _part(park.rating.goal_value(park), target, "rating")
		"park_value":
			return _part(value if value >= 0 else ParkHistory.park_value(park), target, "money")
		"monthly_profit":
			return _part(_best_month(park, false, SimRead.ints(m.get("months"), 0, 11, 12)), target, "money")
		"ride_income":
			return _part(_best_month(park, true, null), target, "money")
		"loan_repaid":
			var start: int = def.loan if def != null else 0
			return _part(maxi(0, start - park.finance.loan), target, "money")
		"research_done":
			return _part(_research_count(park, str(m.get("def", "")), str(m.get("category", ""))), target, "count")
		"staff":
			return _part(park.staff.count_of(str(m.get("role", ""))), target, "count")
		"repair_ride":
			var wanted: String = str(m.get("def", ""))
			var fixed: int = 0
			for id: int in park.rides.ids:
				var r: Ride = park.rides.ride(id)
				if r.def != null and r.def.id == wanted and r.state != Ride.State.BROKEN and r.state != Ride.State.CRASHED:
					fixed = 1
			return _part(fixed, 1, "count")
		"max_intensity":
			var highest: int = 0
			for id: int in park.rides.ids:
				var r: Ride = park.rides.ride(id)
				if is_open(r):
					highest = maxi(highest, r.intensity)
			return _lower(highest, target, "intensity", highest <= target)
		"dirt_per_tile":
			var counted: Array = [0, 0]
			ParkRating._dirt(park, counted)
			var tiles: int = int(counted[0])
			var dirt: int = int(counted[1])
			var per_tile: int = dirt * 1000 / tiles if tiles > 0 else 0
			return _lower(per_tile, target, "dirt", tiles > 0 and dirt * 1000 < target * tiles)
		"lost_guests":
			var inside: int = 0
			var lost: int = 0
			for id: int in park.guests.ids:
				var g: Guest = park.guests.by_id[id]
				if g.inside:
					inside += 1
					if g.lost_s > 0:
						lost += 1
			return _lower(lost * 100 / inside if inside > 0 else 0, target, "percent", inside > 0 and lost * 100 < target * inside)
		"vip_praise":
			return _part(park.vip.praised, target, "count")
		"award":
			var count: int = 0
			for a: Dictionary in park.rating.awards:
				if not ParkRating.is_warning(str(a.get("id", ""))):
					count += 1
			return _part(count, target, "count")
		"cash_streak":
			return _part(park.finance.nonnegative_month_ends(), target, "months")
		"land_bought":
			return _part(_land_bought(park.world, SimRead.ints(m.get("area"), 0, World.MAX_SIZE, 4)), target, "tiles")
		"path_over_water":
			var count: int = 0
			var w: World = park.world
			for id: int in w.paths.ids:
				var n: PathNode = w.paths.node(id)
				if n.kind != PathNode.KIND_ROAD and w.is_water(n.tile):
					count += 1
			return _part(count, target, "tiles")
		"paths_join":
			return _part(1 if _joined(park.world, SimRead.tile(m.get("from")), SimRead.tile(m.get("to"))) else 0, 1, "count")
	return _part(0, maxi(1, target), "count")


## Open or broken down: a ride the park runs (DESIGN 20.4 counts both).
static func is_open(r: Ride) -> bool:
	return r != null and (r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN)


static func _is_coaster(r: Ride) -> bool:
	return r != null and r.def != null and r.def.category == "coaster" and r.is_tracked()


## Coasters that count for the goal, with E at or over excitement and length
## at or over length meters. With different, one per coaster type. Pure.
static func good_coasters(park: Park, excitement: int, length: int, different: bool) -> int:
	var count: int = 0
	for row: Dictionary in coaster_rows(park, excitement, length, different):
		if bool(row["counts"]):
			count += 1
	return count


## Why a coaster counts for the coaster goal or not, "" when it counts. A
## coaster counts once its tested track has been open to guests
## (Ride.goal_counted), while it is broken, inspected or in overhaul too.
## Codes: "not_coaster", "needs_test" (never tested, or the track changed),
## "not_open" (tested, but not open to guests since its last test or since
## it was closed at a month's end), "too_dull" (E under excitement),
## "too_short" (under length meters).
## Pure.
static func coaster_reason(park: Park, r: Ride, excitement: int, length: int) -> String:
	if not _is_coaster(r):
		return "not_coaster"
	if r.needs_test or r.excitement < 0:
		return "needs_test"
	if not r.goal_counted:
		return "not_open"
	if r.excitement < excitement:
		return "too_dull"
	if length > 0 and (r.track.measurements == null or r.track.measurements.length < float(length)):
		return "too_short"
	return ""


## Every coaster in ride order, for the goal page: {"ride": id, "name",
## "counts": bool, "reason": coaster_reason(), or "same_type" when with
## different another coaster of its type counts already}. Pure.
static func coaster_rows(park: Park, excitement: int, length: int, different: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var types: PackedStringArray = PackedStringArray()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if not _is_coaster(r):
			continue
		var reason: String = coaster_reason(park, r, excitement, length)
		if reason == "" and different:
			if types.has(r.def.id):
				reason = "same_type"
			else:
				types.append(r.def.id)
		out.append({"ride": id, "name": r.name, "counts": reason == "", "reason": reason})
	return out


static func _open_in_category(park: Park, category: String, area: Variant) -> int:
	var count: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.def == null or r.def.category != category or not is_open(r):
			continue
		if area != null and (area as PackedInt32Array).size() == 4:
			var a: PackedInt32Array = area
			if r.entrance.x < a[0] or r.entrance.x > a[2] or r.entrance.y < a[1] or r.entrance.y > a[3]:
				continue
		count += 1
	return count


static func _month_income(park: Park, month: int) -> int:
	return int(park.finance.totals_of(month).get(L_RIDE_TICKETS, 0))


## Months in a row, ending with the last completed one, with ride tickets at
## or over target, up to most.
static func _income_streak(park: Park, target: int, most: int) -> int:
	var count: int = 0
	var month: int = park.clock.month_count() - 1
	while count < most and month >= 0 and _month_income(park, month) >= target:
		count += 1
		month -= 1
	return count


## The best completed month: ride tickets, or profit. months limits profit
## to those calendar months. 0 when no month qualifies.
static func _best_month(park: Park, tickets: bool, months: Variant) -> int:
	var best: int = 0
	var start: int = park.clock.start_month
	for month: int in park.clock.month_count():
		if months != null and not (months as PackedInt32Array).has((start + month) % 12):
			continue
		best = maxi(best, _month_income(park, month) if tickets else park.finance.profit_of(month))
	return best


static func _research_count(park: Park, id: String, category: String) -> int:
	if id != "":
		return 1 if park.research.is_done(id) else 0
	var count: int = 0
	for done_id: String in park.research.done:
		if category == "" or Research.category_of(park, done_id) == category:
			count += 1
	return count


## Tiles bought: owned now, and put up for sale by the scenario (DESIGN 5.5).
static func _land_bought(w: World, area: Variant) -> int:
	var x0: int = 0
	var y0: int = 0
	var x1: int = w.width - 1
	var y1: int = w.height - 1
	if area != null and (area as PackedInt32Array).size() == 4:
		var a: PackedInt32Array = area
		x0 = maxi(0, a[0])
		y0 = maxi(0, a[1])
		x1 = mini(x1, a[2])
		y1 = mini(y1, a[3])
	var count: int = 0
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var t: Vector2i = Vector2i(x, y)
			if w.is_owned(t) and w.sale_price(t) > 0:
				count += 1
	return count


## True when an ordinary path on one tile reaches one on the other along
## ordinary paths (no queue, no road).
static func _joined(w: World, from_value: Variant, to_value: Variant) -> bool:
	if from_value == null or to_value == null:
		return false
	var goal: Vector2i = to_value
	var seen: Dictionary[int, bool] = {}
	var todo: PackedInt32Array = PackedInt32Array()
	for n: PathNode in w.paths.nodes_at(from_value):
		if n.kind == PathNode.KIND_PATH:
			todo.append(n.id)
			seen[n.id] = true
	var head: int = 0
	while head < todo.size():
		var n: PathNode = w.paths.node(todo[head])
		head += 1
		if n.tile == goal:
			return true
		for d: int in 4:
			var link: int = n.links[d]
			if link == 0 or seen.has(link):
				continue
			var other: PathNode = w.paths.node(link)
			if other != null and other.kind == PathNode.KIND_PATH:
				seen[link] = true
				todo.append(link)
	return false


# Helpers ----------------------------------------------------------------------

static func _part(now: int, target: int, unit: String) -> Dictionary:
	return {"now": now, "target": target, "unit": unit, "lower": false}


static func _lower(now: int, target: int, unit: String, met: bool) -> Dictionary:
	return {"now": now, "target": target, "unit": unit, "lower": true, "met": met}


## Lower case letters, digits and _, 1 to 64 long, like every def id.
static func _good_id(id: String) -> bool:
	if id.is_empty() or id.length() > 64:
		return false
	for i: int in id.length():
		var c: int = id.unicode_at(i)
		if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95):
			return false
	return true


static func _int(d: Dictionary, key: String, fallback: int) -> int:
	return SimRead.int_at(d, key, 0, MAX_CENTS, fallback)


static func _bool(d: Dictionary, key: String) -> bool:
	return SimRead.bool_at(d, key, false)
