# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Marketing
extends RefCounted
## Marketing campaigns (DESIGN 14, ECONOMY 10).
##
## A campaign: {"id": int, "type": String, "ride": int (ride campaigns, else
## 0), "item": String (food vouchers: a stall def id, else ""), "start": tick,
## "end": tick, "months": int, "paid_months": int, "cost": cents a month}.
## Campaigns are kept in start order, which is id order.
##
## Voucher draws at spawn use the MISC stream, so a park with no voucher
## campaign draws exactly what it drew before marketing existed.
## Ledger entries for voucher use are zero amounts whose source is
## SOURCE_BASE + the campaign id, so they never mix with ride or stall ids.

@warning_ignore_start("integer_division")

const TYPES: PackedStringArray = ["park_ads", "ride_ads", "free_entry", "free_ride", "food_vouchers"]
const TYPE_NAMES: PackedStringArray = ["Park advertising", "Ride advertising", "Free entry vouchers",
	"Free ride vouchers", "Food vouchers"]
## Per type, in TYPES order (ECONOMY 10.1): minimum monthly cost in cents,
## rate per guest slot per month in cents, arrival boost in thousandths, the
## longest length in months, and how many may run at once (14.2).
const MIN_COST: PackedInt32Array = [40000, 25000, 20000, 15000, 12000]
const RATE: PackedInt32Array = [100, 60, 50, 35, 30]
const BOOST: PackedInt32Array = [250, 100, 200, 120, 80]
const MAX_MONTHS: PackedInt32Array = [4, 4, 3, 3, 3]
const MAX_RUNNING: PackedInt32Array = [1, 3, 1, 3, 2]
## f_market clamp, thousandths (ECONOMY 10.2).
const F_MIN: int = 500
const F_MAX: int = 1800
const SOURCE_BASE: int = 1000000
## Far ceiling for a save.
const MAX_CAMPAIGNS: int = 64

var campaigns: Array[Dictionary] = []
var next_id: int = 1
## A VIP's verdict on f_market (DESIGN 7.19), in thousandths, until a tick.
var vip_boost: int = 0
var vip_until: int = -1


# Reads, all pure -----------------------------------------------------------------

## The monthly cost a campaign of this type would have if started now.
static func month_cost(park: Park, type: String) -> int:
	var t: int = TYPES.find(type)
	if t < 0:
		return 0
	var by_size: int = RATE[t] * park.guests.park_capacity(park) / 100 * 100
	return maxi(MIN_COST[t], by_size)


static func type_name(type: String) -> String:
	var t: int = TYPES.find(type)
	return TYPE_NAMES[t] if t >= 0 else ""


## f_market in thousandths: 1000 plus the boosts of running campaigns,
## clamped 500 to 1800.
func f_market() -> int:
	var f: int = 1000 + vip_boost
	for c: Dictionary in campaigns:
		f += BOOST[TYPES.find(str(c["type"]))]
	return clampi(f, F_MIN, F_MAX)


## A VIP visit ended in praise or a snub: f_market changes by boost
## thousandths until the tick (VipVisit). A new verdict replaces the old.
func set_vip_boost(boost: int, until: int) -> void:
	vip_boost = boost
	vip_until = until


func running(type: String) -> int:
	var count: int = 0
	for c: Dictionary in campaigns:
		if c["type"] == type:
			count += 1
	return count


func campaign(id: int) -> Dictionary:
	for c: Dictionary in campaigns:
		if int(c["id"]) == id:
			return c
	return {}


## True when a ride advertising campaign for this ride runs and started at or
## before the tick the guest arrived (7.8: score × 1.5).
func advertised_to(ride_id: int, arrived_tick: int) -> bool:
	for c: Dictionary in campaigns:
		if c["type"] == "ride_ads" and int(c["ride"]) == ride_id and int(c["start"]) <= arrived_tick:
			return true
	return false


## For a panel: one row per running campaign, in start order:
## {"id", "type", "name", "ride", "item", "cost", "months", "paid_months",
## "start", "end", "days_left"}.
func list(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in campaigns:
		var row: Dictionary = c.duplicate()
		row["name"] = type_name(str(c["type"]))
		row["days_left"] = maxi(0, (int(c["end"]) - park.clock.tick + SimClock.TICKS_PER_DAY - 1) / SimClock.TICKS_PER_DAY)
		out.append(row)
	return out


# Commands --------------------------------------------------------------------------

## Pure. "" or an error: "bad_value", "too_many", "no_cash", "no_entry_fee",
## "no_ride_prices", "not_open" (the ride), "unknown_id", "not_sold" (the
## item). data gets "cost", the monthly charge. With money off (sandbox) a
## campaign runs and costs nothing.
func check_start(park: Park, type: String, months: int, ride_id: int, item: String, data: Dictionary) -> String:
	var t: int = TYPES.find(type)
	if t < 0 or months < 1 or months > MAX_MONTHS[t]:
		return "bad_value"
	if running(type) >= MAX_RUNNING[t]:
		return "too_many"
	match type:
		"ride_ads", "free_ride":
			var r: Ride = park.rides.ride(ride_id)
			if r == null:
				return "unknown_id"
			if r.state != Ride.State.OPEN:
				return "not_open"
			if type == "free_ride" and park.finance.admission == "entrance":
				return "no_ride_prices"
		"free_entry":
			if park.finance.admission == "rides" or park.finance.entrance_fee <= 0:
				return "no_entry_fee"
		"food_vouchers":
			var def: StallDef = park.defs.stall(item)
			if def == null or (def.kind != "food" and def.kind != "drink"):
				return "unknown_id"
			if not _sold(park, item):
				return "not_sold"
	var cost: int = month_cost(park, type)
	data["cost"] = cost
	if park.finance.enabled and (park.finance.cash < 0 or not park.finance.can_pay(cost)):
		return "no_cash"
	return ""


static func _sold(park: Park, item: String) -> bool:
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s.open and s.def != null and s.def.id == item:
			return true
	return false


## Starts a campaign that passed check_start(). Charges the first month.
## Returns the new id.
func start(park: Park, type: String, months: int, ride_id: int, item: String) -> int:
	var cost: int = month_cost(park, type)
	var id: int = next_id
	next_id += 1
	var uses_ride: bool = type == "ride_ads" or type == "free_ride"
	campaigns.append({"id": id, "type": type, "ride": ride_id if uses_ride else 0,
		"item": item if type == "food_vouchers" else "", "start": park.clock.tick,
		"end": park.clock.tick + months * SimClock.TICKS_PER_MONTH, "months": months, "paid_months": 1, "cost": cost})
	park.finance.add(park, "L30", -cost, SOURCE_BASE + id)
	park.events.push("park.campaign_started", {"id": id, "type": type, "name": type_name(type), "cost": cost, "months": months})
	return id


## Pure. "" or "unknown_id".
func check_stop(id: int) -> String:
	return "" if not campaign(id).is_empty() else "unknown_id"


## Ends a campaign early. Nothing is refunded.
func stop(park: Park, id: int) -> void:
	_end(park, id, "stopped")


# The tick ------------------------------------------------------------------------------

## End of day: campaigns that reach their end, or whose ride is gone, end.
func end_day(park: Park) -> void:
	var now: int = park.clock.tick + 1
	if vip_until >= 0 and vip_until <= now:
		vip_boost = 0
		vip_until = -1
	var ending: PackedInt32Array = PackedInt32Array()
	for c: Dictionary in campaigns:
		var gone: bool = int(c["ride"]) != 0 and park.rides.ride(int(c["ride"])) == null
		if int(c["end"]) <= now or gone:
			ending.append(int(c["id"]))
	for id: int in ending:
		var c: Dictionary = campaign(id)
		var gone: bool = int(c["ride"]) != 0 and park.rides.ride(int(c["ride"])) == null
		_end(park, id, "ride_gone" if gone else "done")


## Month end (DESIGN 6.4): each running campaign with months left is charged
## in advance for the next month. One that ends mid-month is not charged again.
func end_month(park: Park) -> void:
	for c: Dictionary in campaigns:
		if int(c["paid_months"]) < int(c["months"]):
			c["paid_months"] = int(c["paid_months"]) + 1
			park.finance.add(park, "L30", -int(c["cost"]), SOURCE_BASE + int(c["id"]))


func _end(park: Park, id: int, reason: String) -> void:
	for i: int in campaigns.size():
		if int(campaigns[i]["id"]) == id:
			var c: Dictionary = campaigns[i]
			campaigns.remove_at(i)
			park.events.push("park.campaign_ended", {"id": id, "type": c["type"], "name": type_name(str(c["type"])), "reason": reason})
			return


## A new guest's voucher, or "" (14.3). Running voucher campaigns are checked
## in start order; each gives its voucher with chance boost / f_market. A
## guest holds at most one. "entry:<id>", "ride:<ride>:<id>", "food:<item>:<id>".
func draw_voucher(park: Park) -> String:
	var f: int = f_market()
	for c: Dictionary in campaigns:
		var type: String = c["type"]
		if type != "free_entry" and type != "free_ride" and type != "food_vouchers":
			continue
		var boost: int = BOOST[TYPES.find(type)]
		if park.rng.stream(RngStreams.MISC).randi_range(0, f - 1) >= boost:
			continue
		match type:
			"free_entry":
				return "entry:%d" % int(c["id"])
			"free_ride":
				return "ride:%d:%d" % [int(c["ride"]), int(c["id"])]
			"food_vouchers":
				return "food:%s:%d" % [str(c["item"]), int(c["id"])]
	return ""


## True when there is any voucher campaign, so spawn skips the work otherwise.
func has_vouchers() -> bool:
	for c: Dictionary in campaigns:
		if c["type"] == "free_entry" or c["type"] == "free_ride" or c["type"] == "food_vouchers":
			return true
	return false


## The ledger source for a voucher's campaign, or 0.
static func voucher_source(voucher: String) -> int:
	var parts: PackedStringArray = voucher.split(":")
	if parts.size() < 2 or not parts[parts.size() - 1].is_valid_int():
		return 0
	return SOURCE_BASE + parts[parts.size() - 1].to_int()


## The ride a free ride voucher is for, or 0.
static func voucher_ride(voucher: String) -> int:
	var parts: PackedStringArray = voucher.split(":")
	if parts.size() != 3 or parts[0] != "ride" or not parts[1].is_valid_int():
		return 0
	return parts[1].to_int()


## The stall def id a food voucher is for, or "".
static func voucher_item(voucher: String) -> String:
	var parts: PackedStringArray = voucher.split(":")
	if parts.size() != 3 or parts[0] != "food":
		return ""
	return parts[1]


# Saving ---------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var list_out: Array = []
	for c: Dictionary in campaigns:
		list_out.append(c.duplicate())
	return {"campaigns": list_out, "next_id": next_id, "vip_boost": vip_boost, "vip_until": vip_until}


## A bad campaign is dropped; the rest load. Never refuses the load.
func from_dict(_park: Park, data: Dictionary) -> bool:
	campaigns = []
	next_id = SimRead.int_at(data, "next_id", 1, 1 << 40, 1)
	vip_boost = SimRead.int_at(data, "vip_boost", VipVisit.SNUB_BOOST, VipVisit.PRAISE_BOOST, 0)
	vip_until = SimRead.int_at(data, "vip_until", -1, 1 << 41, -1)
	if vip_until < 0:
		vip_boost = 0
	for item: Variant in SimRead.array_at(data, "campaigns", MAX_CAMPAIGNS):
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var type: String = SimRead.text_at(d, "type", "")
		var t: int = TYPES.find(type)
		var id: int = SimRead.int_at(d, "id", 1, 1 << 40, 0)
		var months: int = SimRead.int_at(d, "months", 1, 12, 0)
		var start: int = SimRead.int_at(d, "start", 0, 1 << 40, -1)
		var end: int = SimRead.int_at(d, "end", 0, 1 << 41, -1)
		if t < 0 or id == 0 or months == 0 or start < 0 or end <= start or id >= next_id or not campaign(id).is_empty():
			continue
		campaigns.append({"id": id, "type": type, "ride": SimRead.int_at(d, "ride", 0, 1 << 40, 0),
			"item": SimRead.text_at(d, "item", "", 64), "start": start, "end": end, "months": months,
			"paid_months": SimRead.int_at(d, "paid_months", 0, months, months),
			"cost": SimRead.int_at(d, "cost", 0, SimRead.MAX_CENTS, 0)})
	campaigns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	return true
