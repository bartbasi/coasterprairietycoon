# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ParkHistory
extends RefCounted
## The numbers behind the finance graphs (DESIGN 13.8) and park value (13.7).
##
## Monthly points, sampled at each month end: cash, loan, park value, company
## value, guests in park (the average of the month's daily samples), park
## rating, monthly profit, ride ticket income and the guests who came through
## the gate that month ("arrived"). Up to 240 are kept; older points are
## dropped. Daily points for the last 96 days: guests in park, park
## rating and cash. Each series is a list, oldest first; "month" and "day"
## say which month (SimClock.month_count) or day (SimClock.day_count) each
## point belongs to. Money is in cents.
##
## Nothing in the simulation reads this back, so recording it changes no
## future tick. A save older than format 4 loads with empty lists, which fill
## from then on.
##
## "arrived" came later than the other monthly series. A save from before it
## loads with it empty while the others keep their points, so it may be
## shorter than "month": its points are always the latest months, the last one
## the same month as the last "month" point. A graph lines it up from the end
## and shows nothing for the months before it, never a zero.
@warning_ignore_start("integer_division")

## 2: "arrived" added (it may be missing or shorter than the others).
const SAVE_VERSION: int = 2
const MAX_MONTHS: int = 240
const MAX_DAYS: int = 96
const MONTH_SERIES: PackedStringArray = ["month", "cash", "loan", "park_value", "company_value", "guests", "rating", "profit", "ride_income", "arrived"]
## Monthly series an older save may lack, or have fewer points of: they line up
## with the others from the end.
const LATE_SERIES: PackedStringArray = ["arrived"]
const DAY_SERIES: PackedStringArray = ["day", "guests", "rating", "cash"]
## Ledger category for ride tickets (DESIGN 13.2).
const L_RIDE_TICKETS: String = "L11"

## Series name to its points, oldest first. Read them through monthly() and
## daily(), which return copies.
var _months: Dictionary[String, PackedInt64Array] = {}
var _days: Dictionary[String, PackedInt64Array] = {}
## The running month's daily guest samples, for its average.
var month_guest_sum: int = 0
var month_guest_days: int = 0
## Park value kept for the rest of one tick's day and month ends
## (begin_ends to end_ends): the scenario's goals and the month's record read
## it there, and nothing those steps do changes it. Never saved.
var _value_on: bool = false
var _value_tick: int = -1
var _value: int = 0


func _init() -> void:
	for name: String in MONTH_SERIES:
		_months[name] = PackedInt64Array()
	for name: String in DAY_SERIES:
		_days[name] = PackedInt64Array()


# ---------------------------------------------------------------- reads


## Points kept in each monthly series. Pure.
func month_count() -> int:
	return _months["month"].size()


## Points kept in each daily series. Pure.
func day_count() -> int:
	return _days["day"].size()


## One monthly series by name (MONTH_SERIES), oldest first, as a copy, or
## empty for an unknown name. Pure.
func monthly(series: String) -> PackedInt64Array:
	if not _months.has(series):
		return PackedInt64Array()
	return _months[series].duplicate()


## One daily series by name (DAY_SERIES), oldest first, as a copy. Pure.
func daily(series: String) -> PackedInt64Array:
	if not _days.has(series):
		return PackedInt64Array()
	return _days[series].duplicate()


## Park value now in cents, rounded to whole dollars (DESIGN 13.7). Pure. It
## walks every ride, stall, path piece and scenery item, so call it for a
## panel or a month end, not every frame. In a tick's day and month ends it
## is worked out once.
static func park_value(park: Park) -> int:
	var h: ParkHistory = park.history
	if h != null and h._value_on and h._value_tick == park.clock.tick:
		return h._value
	var value: int = _value_now(park)
	if h != null and h._value_on:
		h._value_tick = park.clock.tick
		h._value = value
	return value


## Park.tick() around a day end and its month end: see _value_on.
func begin_ends() -> void:
	_value_on = true
	_value_tick = -1


func end_ends() -> void:
	_value_on = false
	_value_tick = -1


static func _value_now(park: Park) -> int:
	var now: int = park.clock.tick
	var built: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		var cost: int = r.paid
		if r.scenario_placed and cost <= 0 and r.def != null:
			cost = r.def.build_cost
		built += _aged(cost, r.age_months(now))
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		var cost: int = s.paid
		if s.scenario_placed and cost <= 0 and s.def != null:
			cost = s.def.build_cost
		built += _aged(cost, maxi(0, now - s.built_tick) / SimClock.TICKS_PER_MONTH)
	var half: int = 0
	var world: World = park.world
	for id: int in world.paths.ids:
		var n: PathNode = world.paths.node(id)
		if n.kind == PathNode.KIND_ROAD:
			continue
		# A scenario's paths count at their list cost (13.7).
		half += WorldArea.piece_cost(park, n.tile, n.z, n.slope, n.kind, n.style) if n.by_scenario else n.paid
		for edge: int in 4:
			if n.items[edge] != "":
				half += n.item_paid[edge]
	for id: int in world.scenery_ids:
		var item: Dictionary = world.scenery_item(id)
		if bool(item.get("scen", false)):
			# Scenario scenery counts at list cost on owned land, else nothing.
			var def: SceneryDef = park.defs.scenery_item(str(item.get("def", "")))
			if def != null and world.is_owned(item.get("tile", Vector2i(-1, -1))):
				half += def.build_cost
		else:
			half += int(item.get("paid", 0))
	var total: int = built + half / 2
	return (total + 50) / 100 * 100


## Park value + cash - loan (DESIGN 13.7). Pure.
static func company_value(park: Park) -> int:
	return park_value(park) + park.finance.cash - park.finance.loan


## What was paid times max(0.4, 1 - 0.01 x age in months).
static func _aged(cost: int, age_months: int) -> int:
	return cost * maxi(40, 100 - age_months) / 100


# ---------------------------------------------------------------- sampling


## After the day's rating and charges: one daily point.
func end_day(park: Park) -> void:
	var guests: int = park.guests.in_park
	month_guest_sum += guests
	month_guest_days += 1
	_push(_days, DAY_SERIES, [park.clock.day_count(), guests, park.rating.value, park.finance.cash], MAX_DAYS)


## After the month's ledger is closed: one monthly point. GuestStore.end_day
## has already moved the month's gate count to arrivals_last_month.
func end_month(park: Park) -> void:
	var month: int = park.clock.month_count()
	var value: int = park_value(park)
	var f: Finance = park.finance
	var guests: int = month_guest_sum / month_guest_days if month_guest_days > 0 else park.guests.in_park
	var income: int = int(f.totals_of(month).get(L_RIDE_TICKETS, 0))
	_push(_months, MONTH_SERIES, [month, f.cash, f.loan, value, value + f.cash - f.loan, guests, park.rating.value, f.profit_of(month), income, park.guests.arrivals_last_month], MAX_MONTHS)
	month_guest_sum = 0
	month_guest_days = 0


func _push(table: Dictionary[String, PackedInt64Array], names: PackedStringArray, values: Array, cap: int) -> void:
	for i: int in names.size():
		var list: PackedInt64Array = table[names[i]]
		list.append(int(values[i]))
		if list.size() > cap:
			list.remove_at(0)
		table[names[i]] = list


# ---------------------------------------------------------------- save


## The tables as copies a save thread can read while the park goes on:
## dict_from_pack() turns them into what to_dict() writes. Main thread.
func pack() -> Dictionary:
	var months: Array = []
	for name: String in MONTH_SERIES:
		months.append(_months[name].duplicate())
	var days: Array = []
	for name: String in DAY_SERIES:
		days.append(_days[name].duplicate())
	return {"monthly": months, "daily": days, "sum": month_guest_sum, "days": month_guest_days}


## What to_dict() writes, made from pack(). It reads nothing else, so a save
## thread may call it.
static func dict_from_pack(p: Dictionary) -> Dictionary:
	var months: Array = p["monthly"]
	var days: Array = p["daily"]
	var months_out: Dictionary = {}
	for i: int in MONTH_SERIES.size():
		var list: PackedInt64Array = months[i]
		months_out[MONTH_SERIES[i]] = Array(list)
	var days_out: Dictionary = {}
	for i: int in DAY_SERIES.size():
		var list: PackedInt64Array = days[i]
		days_out[DAY_SERIES[i]] = Array(list)
	return {
		"version": SAVE_VERSION, "monthly": months_out, "daily": days_out,
		"month_guest_sum": p["sum"], "month_guest_days": p["days"],
	}


func to_dict() -> Dictionary:
	return dict_from_pack(pack())


## A bad or missing series empties that table, so every series in it keeps
## the same length. A late series (LATE_SERIES) that is missing, bad, longer
## than "month" or below zero empties alone. Never refuses the load: history
## is only for graphs.
func from_dict(_park: Park, data: Dictionary) -> bool:
	var monthly: Dictionary = SimRead.dict_at(data, "monthly")
	_months = _read_table(monthly, _early_series(), MAX_MONTHS)
	var size: int = _months["month"].size()
	for name: String in LATE_SERIES:
		_months[name] = _read_late(monthly.get(name), size)
	_days = _read_table(SimRead.dict_at(data, "daily"), DAY_SERIES, MAX_DAYS)
	month_guest_days = SimRead.int_at(data, "month_guest_days", 0, 1000000, 0)
	month_guest_sum = SimRead.int_at(data, "month_guest_sum", 0, 1000000000000, 0) if month_guest_days > 0 else 0
	return true


## The monthly series every save since format 4 has.
static func _early_series() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for name: String in MONTH_SERIES:
		if not LATE_SERIES.has(name):
			out.append(name)
	return out


## A late series: whole numbers 0 or more, no more points than the others
## have (most), else empty.
static func _read_late(raw: Variant, most: int) -> PackedInt64Array:
	var list: PackedInt64Array = PackedInt64Array()
	if not (raw is Array) or (raw as Array).size() > most:
		return list
	for v: Variant in raw:
		if not SimRead.is_int_in(v, 0, SimRead.MAX_CENTS):
			return PackedInt64Array()
		list.append(int(v))
	return list


static func _read_table(data: Dictionary, names: PackedStringArray, cap: int) -> Dictionary[String, PackedInt64Array]:
	var out: Dictionary[String, PackedInt64Array] = {}
	var size: int = -1
	var good: bool = true
	for name: String in names:
		var list: PackedInt64Array = PackedInt64Array()
		var raw: Variant = data.get(name)
		if not (raw is Array) or (raw as Array).size() > cap:
			good = false
		else:
			for v: Variant in raw:
				if not SimRead.is_int_in(v, -SimRead.MAX_CENTS, SimRead.MAX_CENTS):
					good = false
					break
				list.append(int(v))
		if size >= 0 and list.size() != size:
			good = false
		size = list.size()
		out[name] = list
	if not good:
		for name: String in names:
			out[name] = PackedInt64Array()
	return out
